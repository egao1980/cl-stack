(in-package #:cl-stack/pins-test)

(deftest stable-pins-parse
  (let* ((path (merge-pathnames "pins/stable.pins"
                                (asdf:system-source-directory "cl-stack")))
         (pins (read-pins path))
         (systems (pin-systems pins)))
    (ok (probe-file path) "stable.pins exists")
    (ok (eq :stable (pin-channel pins)))
    (ok (plusp (length systems)) "has systems")
    (multiple-value-bind (reg ns) (pin-registry pins)
      (ok (equal "https://ghcr.io" reg))
      (ok (equal "egao1980/cl-systems" ns)))
    (multiple-value-bind (name ver platforms)
        (parse-system-entry (find "http-protocol" systems
                                  :key #'first :test #'string-equal))
      (ok (equal "http-protocol" name))
      ;; Pins move on milestone PRs; assert the shape, not a frozen version.
      (ok (and (stringp ver) (every (lambda (c) (or (digit-char-p c) (char= c #\.))) ver)))
      (ok (null platforms)))
    (multiple-value-bind (name ver platforms)
        (parse-system-entry (find "event-backend-libev" systems
                                  :key #'first :test #'string-equal))
      (ok (equal "event-backend-libev" name))
      (ok (and (stringp ver) (every (lambda (c) (or (digit-char-p c) (char= c #\.))) ver)))
      (ok (equal '(:unix) platforms)))))

(deftest platforms-filter
  (ok (platforms-match-p nil))
  #+win32
  (progn
    (ok (platforms-match-p '(:windows)))
    (ng (platforms-match-p '(:unix))))
  #-win32
  (progn
    (ok (platforms-match-p '(:unix)))
    (ng (platforms-match-p '(:windows)))))

(deftest meta-system-registered
  (ok (asdf:find-system "cl-stack/meta" nil)
      "cl-stack/meta ASDF system is visible"))

(defun hub-file (relative)
  (merge-pathnames relative (asdf:system-source-directory "cl-stack")))

(deftest quickstart-rows-parse
  (let ((rows (quickstart-versions (hub-file "docs/QUICKSTART.md"))))
    (ok (< 100 (length rows)) "QUICKSTART has its system table")
    (ok (assoc "http-protocol" rows :test #'string=))
    (ng (assoc "cl-stack/meta" rows :test #'string=)
        "rows without a bold version (hub git) are not versions")))

(deftest stable-pins-match-quickstart
  ;; #571: a release bumps the QUICKSTART row; bump pins/stable.pins (and
  ;; edge.pins) in the same PR, or add the system to
  ;; cl-stack:*quickstart-pin-exceptions* with a reason.
  (let ((drift (pins-quickstart-drift (hub-file "pins/stable.pins")
                                      (hub-file "docs/QUICKSTART.md"))))
    (ok (null drift)
        (if (null drift) "pins/stable.pins matches docs/QUICKSTART.md"
            (format nil "pins/stable.pins disagrees with docs/QUICKSTART.md:~
                     ~:{~%  ~a: stable.pins ~a, QUICKSTART ~a~}~
                     ~@[~%Bump the pin (and edge.pins) to the released version, ~
                     or list the system in cl-stack:*quickstart-pin-exceptions*.~]"
                drift drift)))))

(deftest edge-not-behind-stable
  (let ((behind (edge-behind-stable (hub-file "pins/stable.pins")
                                    (hub-file "pins/edge.pins"))))
    (ok (null behind)
        (if (null behind) "pins/edge.pins is not behind pins/stable.pins"
            (format nil "pins/edge.pins is behind pins/stable.pins:~
                     ~:{~%  ~a: stable ~a, edge ~:[missing~;~:*~a~]~}"
                behind)))))

(deftest pinned-tags-on-ghcr
  ;; A pin whose tag GHCR lacks breaks apply-pins; before this test only the
  ;; nightly Metapackage E2E saw it (clack-handler-hunchentoot 2.1.0 vs 0.5.0,
  ;; after cl-stack-systems#102). A failed lookup signals
  ;; PINS-REGISTRY-UNREACHABLE and errors the test: it never reads as missing.
  (let ((missing (pins-missing-on-registry
                  (list (hub-file "pins/stable.pins") (hub-file "pins/edge.pins")))))
    (ok (null missing)
        (if (null missing) "every stable/edge pin names a tag GHCR has"
            (format nil "~d pin~:p name a tag ghcr.io/egao1980/cl-systems does not have:~
                     ~:{~%  ~a:~a (~{~a~^, ~}) - GHCR has ~:[~a~;~{~a~^, ~}~]~}~
                     ~%Pin a tag GHCR has, or publish the missing one first."
                    (length missing)
                    (mapcar (lambda (m)
                              (destructuring-bind (name version files tags) m
                                (list name version (reverse files)
                                      (listp tags) tags)))
                            missing))))))

(deftest pins-meet-dependency-minimums
  ;; #1121: dns-protocol 0.7.0 needs concurrency-protocol >= 0.2.0 and
  ;; ip-protocol >= 0.3.0 while the pins said 0.1.1 and 0.2.1. A pinned tag's
  ;; published minimums hold for the other pins of its file.
  (let ((below (pins-below-dependency-minimums
                (list (hub-file "pins/stable.pins") (hub-file "pins/edge.pins")))))
    (ok (null below)
        (if (null below) "every stable/edge pin meets its pinned dependents' minimums"
            (format nil "~d pin~:p below what a pinned dependent requires:~
                     ~:{~%  ~a ~a < ~a, needed by ~a ~a (~a)~}~
                     ~%Bump the pin (and QUICKSTART) to a version that meets it."
                    (length below) below)))))

(deftest dependency-minimums-reported
  ;; The #1121 pins: dns-protocol 0.7.0 published ip-protocol@>=0.3.0 and
  ;; concurrency-protocol@>=0.2.0. Commit-tag pins are not compared.
  (uiop:with-temporary-file (:pathname path :stream out :type "pins")
    (write '((:pin-format 1)
             (:channel :edge)
             (:registry "https://ghcr.io" :namespace "egao1980/cl-systems")
             (:systems ("dns-protocol" "0.7.0")
                       ("concurrency-protocol" "0.1.1")
                       ("ip-protocol" "0.2.1")
                       ("secrets-protocol" "not-a-version")))
           :stream out)
    (finish-output out)
    (let ((file (file-namestring path)))
      (ok (equal (list (list "concurrency-protocol" "0.1.1" "0.2.0" "dns-protocol" "0.7.0" file)
                       (list "ip-protocol" "0.2.1" "0.3.0" "dns-protocol" "0.7.0" file))
                 (pins-below-dependency-minimums (list path)))))))

(deftest versioned-dependencies-parse
  (ok (equal '(("ip-protocol" . "0.3.0") ("cl-plus-ssl" . "3.5"))
             (versioned-dependencies "ip-protocol@>=0.3.0,split-sequence,cl+ssl@>=3.5")))
  (ok (null (versioned-dependencies "")))
  (ok (null (versioned-dependencies nil))))

(deftest registry-failure-is-not-a-missing-tag
  ;; No registry listens on 127.0.0.1:9: the check must signal, not report
  ;; the pin as missing.
  (uiop:with-temporary-file (:pathname path :stream out :type "pins")
    (write '((:pin-format 1)
             (:channel :edge)
             (:registry "http://127.0.0.1:9" :namespace "egao1980/cl-systems")
             (:systems ("alexandria" "1.0.1")))
           :stream out)
    (finish-output out)
    (ok (signals (pins-missing-on-registry (list path) :attempts 1)
                 'pins-registry-unreachable))))

(deftest stale-pins-lists-older-versions
  ;; #875: process-backend-uiop sat at 0.3.7 while 0.3.11 was published.
  ;; Reports shape only: the hub pins themselves may lag (scripts/stale-pins.sh).
  (uiop:with-temporary-file (:pathname path :stream out :type "pins")
    (write '((:pin-format 1)
             (:channel :edge)
             (:registry "https://ghcr.io" :namespace "egao1980/cl-systems")
             (:systems ("process-backend-uiop" "0.3.7")
                       ("cl+ssl" "not-a-version")))
           :stream out)
    (finish-output out)
    (let* ((stale (stale-pins (list path)))
           (row (assoc "process-backend-uiop" stale :test #'string=)))
      (ok (= 1 (length stale)) "commit-tag pins are skipped")
      (ok row "an old pin is listed")
      (ok (equal "0.3.7" (second row)))
      (ok (uiop:version<= "0.3.11" (third row)) "with the newest tag")
      (ok (equal (list (file-namestring path)) (fourth row))))))
