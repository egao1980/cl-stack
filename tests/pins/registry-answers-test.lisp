(in-package #:cl-stack/pins-test)

;;; What the registry check makes of each kind of answer (#1474), against a
;;; scripted registry: an http-protocol backend that answers from a list.
;;; Every pin file here has one pin, so the client sends one request at a time.

(defclass scripted-registry (http-protocol:http-backend)
  ((statuses :initarg :statuses :accessor scripted-statuses
             :documentation "Answers to the manifest requests, in order; the last one repeats.")
   (tags :initarg :tags :reader scripted-tags
         :documentation "Body of the tag list, a JSON string.")
   (sent :initform 0 :accessor scripted-sent
         :documentation "Manifest requests so far."))
  (:default-initargs :name "scripted"))

(defun respond (status &key (body "") headers)
  (let ((table (make-hash-table :test #'equal)))
    (loop for (name . value) in headers do (setf (gethash name table) value))
    (make-instance 'http-protocol:http-response
                   :status status :headers table
                   :body (babel:string-to-octets body :encoding :utf-8))))

(defmethod http-protocol:send ((backend scripted-registry) client request &key)
  (declare (ignore client))
  (if (search "/tags/list" (http-protocol:http-request-url request))
      (respond 200 :body (scripted-tags backend))
      (let ((status (if (rest (scripted-statuses backend))
                        (pop (scripted-statuses backend))
                        (first (scripted-statuses backend)))))
        (incf (scripted-sent backend))
        (respond status :headers (when (eql 429 status) '(("retry-after" . "1")))))))

(defun check-against (statuses &key (tags "{\"name\":\"x\",\"tags\":[\"0.9.0\"]}") (attempts 3))
  "PINS-MISSING-ON-REGISTRY for one pin, alexandria 1.0.1, when the registry
   answers its manifest requests with STATUSES. Returns the result, or the
   PINS-REGISTRY-UNREACHABLE it signalled; then the requests sent."
  (uiop:with-temporary-file (:pathname path :stream out :type "pins")
    (write '((:pin-format 1)
             (:channel :edge)
             (:registry "https://registry.test" :namespace "ns")
             (:systems ("alexandria" "1.0.1")))
           :stream out)
    (finish-output out)
    (let* ((backend (make-instance 'scripted-registry :statuses statuses :tags tags))
           (http-protocol:*http-backend* backend)
           (cl-oci-client/http:*host-outcomes* (make-hash-table :test 'equal))
           (cl-oci-client/registry:*registry-retries* 1)
           (cl-oci-client/registry:*registry-retry-base-delay* 0)
           (*error-output* (make-broadcast-stream)))
      (values (handler-case (pins-missing-on-registry (list path) :attempts attempts
                                                                  :retry-delay 0)
                (pins-registry-unreachable (e) e))
              (scripted-sent backend)))))

(deftest a-stray-answer-is-asked-again
  (loop for (statuses what) in '(((404 200) "404 then 200")
                                 ((403 200) "403 then 200")
                                 ((401 401 200) "401, also after its challenge, then 200")
                                 ((404 403 200) "404, 403, then 200")
                                 ((429 200) "429 with Retry-After then 200")
                                 ((503 200) "503 then 200")
                                 ((503 503 200) "503 past the client's own retry, then 200"))
        do (ok (null (check-against statuses)) what)))

(deftest a-tag-that-stays-404-is-missing
  (multiple-value-bind (missing sent) (check-against '(404))
    (ok (equal '("alexandria" "1.0.1") (subseq (first missing) 0 2)))
    (ok (equal '("0.9.0") (fourth (first missing))) "with the tags there are")
    (ok (= 3 sent) "asked in every round"))
  (ok (typep (check-against '(404) :attempts 1) 'pins-registry-unreachable)
      "one 404 alone is not enough"))

(deftest a-listed-tag-is-not-missing
  ;; A 404 for a tag the registry's own tag list has: it contradicts itself.
  (let ((answer (check-against '(404) :tags "{\"name\":\"x\",\"tags\":[\"0.9.0\",\"1.0.1\"]}")))
    (ok (typep answer 'pins-registry-unreachable))
    (ok (equal '(("alexandria" "1.0.1")) (pins-registry-unreachable-pins answer)))))

(deftest a-registry-that-keeps-failing-is-unavailable
  (dolist (status '(401 403 429 500 503))
    (let* ((answer (check-against (list status) :attempts 2))
           (report (princ-to-string answer)))
      (ok (typep answer 'pins-registry-unreachable) (format nil "HTTP ~d" status))
      (ok (search "registry unavailable, not a missing pin" report) report)
      (ok (search "alexandria:1.0.1" report) "names the pin")
      (ok (search (format nil "HTTP ~d" status) report) "names the status")
      (ok (search "https://registry.test/v2/ns/alexandria/manifests/1.0.1" report)
          "names the request"))))
