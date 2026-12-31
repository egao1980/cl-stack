(in-package #:cl-stack)

;;; Registry check: every pin names a tag its registry has. A pin whose tag is
;;; not on GHCR breaks apply-pins, and only the nightly metapackage E2E would
;;; see it. pins-unit asks the registry on every pull request instead.

(define-condition pins-registry-unreachable (error)
  ((pins :initarg :pins :reader pins-registry-unreachable-pins
         :documentation "(name version) of the pins that got no usable answer.")
   (causes :initarg :causes :reader pins-registry-unreachable-causes
           :documentation "One condition per pin in PINS, in the same order."))
  (:documentation
   "Some pins could not be checked: the registry gave no usable answer for
    them after the retries (no connection, timeout, 5xx, 429, 401, 403, or a
    404 it did not confirm). It does not say that those tags are missing.")
  (:report (lambda (c s)
             (let ((pins (pins-registry-unreachable-pins c))
                   (causes (pins-registry-unreachable-causes c)))
               (format s "Could not check ~d pin~:p: registry unavailable, not a missing pin:~
                          ~{~%  ~a~}~@[~%First failure: ~a~]~
                          ~:[~;~%(A 401 or 403 for the same pin on every run: the package is ~
                          private or does not exist.)~]"
                       (length pins)
                       (mapcar (lambda (p) (format nil "~a:~a" (first p) (second p)))
                               pins)
                       (first causes)
                       (some (lambda (cause)
                               (typep cause 'cl-oci-client/conditions:auth-error))
                             causes))))))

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

(defun %note-asked-again (failures)
  "Say on *ERROR-OUTPUT* which pins are asked again and what they got:
   FAILURES is an alist (entry . condition). The log of a green run then shows
   what the registry answered (#1474)."
  (format *error-output* "~&; pins: asking again for ~d pin~:p:~%~:{;   ~a:~a: ~a~%~}~@[;   ...~%~]"
          (length failures)
          (loop for ((name version) . condition) in failures
                repeat 5
                collect (list name version condition))
          (nthcdr 5 failures)))

(defun %signal-unreachable (failures)
  "Signal PINS-REGISTRY-UNREACHABLE for FAILURES, an alist (entry . condition)."
  (error 'pins-registry-unreachable
         :pins (mapcar (lambda (f) (list (first (car f)) (second (car f)))) failures)
         :causes (mapcar #'cdr failures)))

(defun %ask-registry (entries method attempts retry-delay)
  "Send METHOD (:head or :get) for the manifest of each pin entry of ENTRIES,
   in batches, up to ATTEMPTS rounds. Returns an alist (entry . answer) of
   the answered entries, ANSWER being REGISTRY-REQUEST's values as a list,
   and as a second value an alist (entry . condition) of the entries whose tag
   the registry does not have: 404 in the last two rounds. One 404 is asked
   again, as GHCR can answer it for a tag it has (#1474). So is every other
   failure, 401 and 403 included. Entries with no such answer after the last
   round signal PINS-REGISTRY-UNREACHABLE.
   The client itself retries 408, 429 and 5xx with a backoff that follows
   Retry-After. Round N starts N * RETRY-DELAY seconds after the one before,
   with fresh tokens."
  (flet ((not-found-p (answer)
           (typep answer 'cl-oci-client/conditions:not-found-error)))
    (let ((pending entries)
          (answered '())
          (failures '())
          (absent '()))
      (loop for attempt from 1 to attempts
            while pending
            do (when (> attempt 1)
                 (%note-asked-again failures)
                 (sleep (* attempt retry-delay))
                 (cl-oci-client/registry:clear-token-cache))
               (let ((answers (cl-oci-client/registry:registry-request-batch
                               (mapcar (lambda (e)
                                         (list (cl-repository-client/registry-auth:pull-registry
                                                (third e))
                                               method
                                               (format nil "/v2/~a/manifests/~a"
                                                       (%pin-repository e) (second e))
                                               :accept cl-oci-client/pull:*default-accept*))
                                       pending)))
                     (before failures))
                 (setf failures '()
                       absent '())
                 (loop for e in pending
                       for answer in answers
                       do (cond ((consp answer) (push (cons e answer) answered))
                                (t (push (cons e answer) failures)
                                   (when (and (not-found-p answer)
                                              (not-found-p (cdr (assoc e before))))
                                     (push (cons e answer) absent)))))
                 (setf failures (nreverse failures)
                       pending (mapcar #'car failures))))
      (let ((unknown (remove-if (lambda (f) (assoc (car f) absent)) failures)))
        (when unknown
          (%signal-unreachable unknown)))
      (values (nreverse answered) (nreverse absent)))))

(defun pins-missing-on-registry (paths &key (attempts 3) (recent 5) (retry-delay 1))
  "Ask the registry of each pin file in PATHS whether every pinned tag exists
   (a manifest HEAD per distinct name:tag, sent in batches by the
   cl-repository client). Pins are checked whatever their :platforms.
   Returns a list of (name version files tags) for the tags the registry
   does not have. TAGS is the RECENT newest tags it does have for that name,
   or a string when it has none to show. A tag is missing when its manifest
   is 404 in the last two of ATTEMPTS rounds (at least 2, RETRY-DELAY seconds
   and more apart) and the tag list does not have it. Pins with any other
   answer after the last round signal PINS-REGISTRY-UNREACHABLE, as a failed
   lookup is not a missing tag."
  (let ((absent (nth-value 1 (%ask-registry (%pin-entries paths) :head attempts retry-delay)))
        (tag-lists (make-hash-table :test 'equal))
        (missing '())
        (listed '()))
    (loop for (e . answer) in absent
          do (let* ((repo (%pin-repository e))
                    (tags (or (gethash repo tag-lists)
                              (setf (gethash repo tag-lists)
                                    (%registry-tags (third e) repo)))))
               (if (and (listp tags) (member (second e) tags :test #'string=))
                   (push (cons e answer) listed)
                   (push (list (first e) (second e) (fifth e)
                               (if (listp tags) (%newest-tags tags recent) tags))
                         missing))))
    (when listed
      (%signal-unreachable (nreverse listed)))
    (sort missing #'string< :key #'first)))

;;; Dependency minimums: a pin below the :version floor another pin of its
;;; file declares in its published depends-on.versioned annotation
;;; (cl-stack#1121: dns-protocol 0.7.0 needs ip-protocol >= 0.3.0).

(defun versioned-dependencies (annotation)
  "The (name . minimum) pairs of a dev.common-lisp.system.depends-on.versioned
   ANNOTATION (\"ip-protocol@>=0.3.0,split-sequence\"), names as registry
   packages (cl+ssl → cl-plus-ssl). Items with no minimum are left out."
  (loop for item in (and annotation (uiop:split-string annotation :separator ","))
        for at = (search "@>=" item)
        when (and at (plusp at))
          collect (cons (cl-oci/system-names:oci-package-name (subseq item 0 at))
                        (subseq item (+ at 3)))))

(defun %published-minimums (answer)
  "Versioned dependencies of the manifest or image index in registry ANSWER."
  (let ((m (cl-oci-client/pull:parse-manifest-body (first answer) (third answer))))
    (versioned-dependencies
     (typecase m
       (cl-oci/image-index:image-index
        (cl-oci/image-index:image-index-annotation
         m cl-oci/annotations:+cl-depends-on-versioned+))
       (t (cl-oci/manifest:manifest-annotation
           m cl-oci/annotations:+cl-depends-on-versioned+))))))

(defun pins-below-dependency-minimums (paths &key (attempts 3) (retry-delay 1))
  "Pins of the files at PATHS below the minimum version another pin of the
   same file requires, read from the depends-on.versioned annotation of that
   pin's tag on its registry. Returns a list of
   (name pinned minimum dependent dependent-version file), sorted by name,
   then dependent. Commit-tag pins are not compared; tags the registry lacks
   are left to PINS-MISSING-ON-REGISTRY. Pins with no usable answer after
   ATTEMPTS rounds, RETRY-DELAY seconds and more apart, signal
   PINS-REGISTRY-UNREACHABLE."
  (let ((entries (%pin-entries paths))
        (below '()))
    (loop for (dependent . answer) in (%ask-registry entries :get attempts retry-delay)
          do (loop for (dep . minimum) in (%published-minimums answer)
                   do (dolist (file (fifth dependent))
                        (let ((pin (find-if (lambda (e)
                                              (and (string-equal dep (cl-oci/system-names:oci-package-name
                                                                      (first e)))
                                                   (member file (fifth e) :test #'string=)))
                                            entries)))
                          (when (and pin
                                     (dotted-version-p (second pin))
                                     (dotted-version-p minimum)
                                     (uiop:version< (second pin) minimum))
                            (push (list (first pin) (second pin) minimum
                                        (first dependent) (second dependent) file)
                                  below))))))
    (sort below (lambda (a b)
                  (or (string< (first a) (first b))
                      (and (string= (first a) (first b))
                           (string< (format nil "~a ~a" (fourth a) (sixth a))
                                    (format nil "~a ~a" (fourth b) (sixth b)))))))))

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
