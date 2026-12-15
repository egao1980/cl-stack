(in-package #:cl-stack)

;;; Registry check: every pin names a tag its registry has. A pin whose tag is
;;; not on GHCR breaks apply-pins, and only the nightly metapackage E2E would
;;; see it. pins-unit asks the registry on every pull request instead.

(define-condition pins-registry-unreachable (error)
  ((pins :initarg :pins :reader pins-registry-unreachable-pins
         :documentation "(name version) of the pins that got no answer.")
   (causes :initarg :causes :reader pins-registry-unreachable-causes
           :documentation "One condition per pin in PINS, in the same order."))
  (:documentation
   "Some pins could not be checked: the registry gave no usable answer for
    them after the retries (no connection, timeout, 5xx, 429, refused
    credentials). It says nothing about whether those tags exist.")
  (:report (lambda (c s)
             (let ((pins (pins-registry-unreachable-pins c))
                   (causes (pins-registry-unreachable-causes c)))
               (format s "Could not check ~d pin~:p against the registry ~
                          (network or registry failure, not a missing tag):~
                          ~{~%  ~a~}~@[~%First failure: ~a~]"
                       (length pins)
                       (mapcar (lambda (p) (format nil "~a:~a" (first p) (second p)))
                               pins)
                       (first causes))))))

(defun %pin-entries (paths)
  "Pins of the files at PATHS, one per (name version) with the files that
   list it: list of (name version registry-url namespace files)."
  (let ((entries '()))
    (dolist (path paths (nreverse entries))
      (let ((pins (read-pins path))
            (file (file-namestring path)))
        (multiple-value-bind (registry namespace) (pin-registry pins)
          (unless (and registry namespace)
            (error "Pin file ~a missing :registry / :namespace" path))
          (dolist (entry (pin-systems pins))
            (multiple-value-bind (name version) (parse-system-entry entry)
              (let ((known (find-if (lambda (e)
                                      (and (string-equal name (first e))
                                           (string= version (second e))
                                           (string= registry (third e))
                                           (string= namespace (fourth e))))
                                    entries)))
                (if known
                    (pushnew file (fifth known) :test #'string=)
                    (push (list name version registry namespace (list file))
                          entries))))))))))

(defun %pin-repository (entry)
  "The registry repository of pin ENTRY, as the client names it
   (cl+ssl → cl-plus-ssl, foo/bar → foo)."
  (format nil "~a/~a" (fourth entry)
          (cl-oci/system-names:oci-package-name (first entry))))

(defun %tag-absent-p (answer)
  "True when ANSWER (a REGISTRY-REQUEST-BATCH result) says the tag is not
   there: 404, or GHCR's 401/403 for a repository it does not have. Transient
   errors, transport errors and refused credentials are not answers."
  (and (typep answer 'cl-oci-client/conditions:registry-error)
       (not (typep answer 'cl-oci-client/conditions:registry-transient-error))
       (not (typep answer 'cl-oci-client/conditions:credentials-rejected))
       (member (cl-oci-client/conditions:registry-error-status answer)
               '(401 403 404))))

(defun %newest-tags (tags count)
  "The COUNT newest of TAGS, newest first: version tags by version, then the
   rest (commit tags) as listed. `latest` is left out."
  (let* ((tags (remove "latest" tags :test #'string=))
         (versions (sort (remove-if-not #'dotted-version-p tags)
                         (lambda (a b) (uiop:version< b a))))
         (others (remove-if #'dotted-version-p tags)))
    (subseq (append versions others)
            0 (min count (+ (length versions) (length others))))))

(defun %registry-tags (registry-url repository)
  "Tags of REPOSITORY, or a string saying why there are none to show."
  (handler-case
      (or (cl-repository-client/constraint-builder:list-tags/retry
           (cl-repository-client/registry-auth:pull-registry registry-url)
           repository)
          "no such repository")
    (error (e) (format nil "tag list unavailable: ~a" e))))

(defun pins-missing-on-registry (paths &key (attempts 3) (recent 5))
  "Ask the registry of each pin file in PATHS whether every pinned tag exists
   (a manifest HEAD per distinct name:tag, sent in batches by the
   cl-repository client). Pins are checked whatever their :platforms.
   Returns a list of (name version files tags) for the tags the registry
   does not have. TAGS is the RECENT newest tags it does have for that name,
   or a string when it has none to show. Pins with no answer after ATTEMPTS
   rounds signal PINS-REGISTRY-UNREACHABLE, as a failed lookup is not a
   missing tag."
  (let ((pending (%pin-entries paths))
        (absent '())
        (failures '()))
    (loop for attempt from 1 to attempts
          while pending
          do (when (> attempt 1) (sleep attempt))
             (let ((answers (cl-oci-client/registry:registry-request-batch
                             (mapcar (lambda (e)
                                       (list (cl-repository-client/registry-auth:pull-registry
                                              (third e))
                                             :head
                                             (format nil "/v2/~a/manifests/~a"
                                                     (%pin-repository e) (second e))
                                             :accept cl-oci-client/pull:*default-accept*))
                                     pending)))
                   (again '()))
               (setf failures '())
               (loop for e in pending
                     for answer in answers
                     do (cond ((consp answer))
                              ((%tag-absent-p answer) (push e absent))
                              (t (push e again)
                                 (push answer failures))))
               (setf pending (nreverse again)
                     failures (nreverse failures))))
    (when pending
      (error 'pins-registry-unreachable
             :pins (mapcar (lambda (e) (list (first e) (second e))) pending)
             :causes failures))
    (let ((tag-lists (make-hash-table :test 'equal)))
      (mapcar (lambda (e)
                (let* ((repo (%pin-repository e))
                       (tags (or (gethash repo tag-lists)
                                 (setf (gethash repo tag-lists)
                                       (%registry-tags (third e) repo)))))
                  (list (first e) (second e) (fifth e)
                        (if (listp tags) (%newest-tags tags recent) tags))))
              (sort absent #'string< :key #'first)))))

;;; Stale check: a pin or QUICKSTART row behind the newest version tag its
;;; registry has (cl-stack#875). Not a pins-unit test: a sibling publish would
;;; turn every open PR red. Run scripts/stale-pins.sh instead.

(defun stale-pins (paths &key quickstart-path)
  "Pins of the files at PATHS whose version is below the newest version tag
   on their registry, plus the rows of the QUICKSTART at QUICKSTART-PATH that
   no pin lists (looked up on the first pin file's registry). Commit-tag pins
   are skipped. Returns a list of (name version newest files), sorted by name,
   and as a second value (name reason) for the names with no tag list."
  (let* ((entries (%pin-entries paths))
         (rows (when (and quickstart-path entries)
                 (loop with e0 = (first entries)
                       for (name . version) in (quickstart-versions quickstart-path)
                       unless (find name entries :key #'first :test #'string-equal)
                         collect (list name version (third e0) (fourth e0)
                                       (list (file-namestring quickstart-path))))))
         (tag-lists (make-hash-table :test 'equal))
         (stale '())
         (unknown '()))
    (dolist (e (append entries rows))
      (let* ((repo (%pin-repository e))
             (tags (or (gethash repo tag-lists)
                       (setf (gethash repo tag-lists)
                             (%registry-tags (third e) repo))))
             (newest (when (listp tags)
                       (first (%newest-tags
                               (remove-if-not #'dotted-version-p tags) 1)))))
        (cond ((stringp tags)
               (pushnew (list (first e) tags) unknown
                        :test #'string-equal :key #'first))
              ((and newest (dotted-version-p (second e))
                    (uiop:version< (second e) newest))
               (push (list (first e) (second e) newest (fifth e)) stale)))))
    (values (sort stale #'string< :key #'first)
            (sort unknown #'string< :key #'first))))
