(in-package #:cl-stack)

(setf *default-pins-path*
      (merge-pathnames "pins/stable.pins"
                       (asdf:system-source-directory "cl-stack")))

(defun read-pins (path)
  "Read a cl-stack.pins S-expression from PATH. Returns the top-level list."
  (with-open-file (in path)
    (let ((*read-eval* nil))
      (read in))))

(defun pin-section (pins key)
  "Return the body of section KEY in PINS (e.g. :systems → list of entries)."
  (let ((cell (assoc key pins :test #'eq)))
    (when cell (rest cell))))

(defun pin-channel (pins)
  (first (pin-section pins :channel)))

(defun pin-systems (pins)
  (pin-section pins :systems))

(defun pin-registry (pins)
  "Values: registry URL and :namespace string from the pin file."
  (let ((sec (assoc :registry pins :test #'eq)))
    (values (second sec)
            (getf (cddr sec) :namespace))))

(defun platforms-match-p (platforms)
  "T when PLATFORMS is NIL (all) or matches the current OS."
  (cond ((null platforms) t)
        ((and (member :unix platforms) (not (uiop:os-windows-p))) t)
        ((and (member :windows platforms) (uiop:os-windows-p)) t)
        (t nil)))

(defun parse-system-entry (entry)
  "ENTRY → (values name version platforms). Platforms may be NIL."
  (destructuring-bind (name version &rest opts) entry
    (values (string-downcase (string name))
            (princ-to-string version)
            (getf opts :platforms))))

;;; QUICKSTART drift check (#571). Releases bump the docs/QUICKSTART.md row;
;;; the pin files have to move with it.

(defparameter *quickstart-pin-exceptions*
  '()
  "Systems whose stable pin may differ from their QUICKSTART row on purpose.
   Each entry is (NAME REASON); keep the reason short and current.")

(defun quickstart-row-version (line)
  "LINE \"| `name` | **ver** | ...\" → (values name ver), else NIL."
  (let ((prefix "| `"))
    (when (and (> (length line) (length prefix))
               (string= prefix line :end2 (length prefix)))
      (let* ((name-end (position #\` line :start (length prefix)))
             (ver-mark (and name-end (search "` | **" line :start2 name-end)))
             (ver-start (and ver-mark (+ ver-mark (length "` | **"))))
             (ver-end (and ver-start (search "**" line :start2 ver-start))))
        (when (and ver-mark (= ver-mark name-end) ver-end (< ver-start ver-end))
          (values (subseq line (length prefix) name-end)
                  (subseq line ver-start ver-end)))))))

(defun quickstart-versions (path)
  "Read the system table rows of QUICKSTART at PATH: list of (name . version)
   in file order. Only rows whose version cell is bold count."
  (with-open-file (in path :external-format :utf-8)
    (let ((rows '()))
      (loop for line = (read-line in nil)
            while line
            do (multiple-value-bind (name ver) (quickstart-row-version line)
                 (when name (push (cons name ver) rows))))
      (nreverse rows))))

(defun pins-quickstart-drift (pins-path quickstart-path
                              &key (exceptions *quickstart-pin-exceptions*))
  "Pinned systems whose version differs from a QUICKSTART row for the same
   name. Systems with no QUICKSTART row and names in EXCEPTIONS are skipped.
   Returns a list of (name pinned-version quickstart-version)."
  (let ((rows (quickstart-versions quickstart-path))
        (drift '()))
    (dolist (entry (pin-systems (read-pins pins-path)) (nreverse drift))
      (multiple-value-bind (name version) (parse-system-entry entry)
        (unless (assoc name exceptions :test #'string-equal)
          (dolist (row rows)
            (when (and (string-equal name (car row))
                       (string/= version (cdr row)))
              (push (list name version (cdr row)) drift))))))))

(defun dotted-version-p (string)
  (and (plusp (length string))
       (every (lambda (c) (or (digit-char-p c) (char= c #\.))) string)))

(defun edge-behind-stable (stable-path edge-path)
  "Stable systems that edge lacks or pins older. Edge moves first, so it may
   be ahead; non-dotted tags (commit pins) must match exactly.
   Returns a list of (name stable-version edge-version-or-nil)."
  (let ((edge (mapcar (lambda (e)
                        (multiple-value-bind (n v) (parse-system-entry e)
                          (cons n v)))
                      (pin-systems (read-pins edge-path))))
        (behind '()))
    (dolist (entry (pin-systems (read-pins stable-path)) (nreverse behind))
      (multiple-value-bind (name version) (parse-system-entry entry)
        (let ((ev (cdr (assoc name edge :test #'string-equal))))
          (when (or (null ev)
                    (if (and (dotted-version-p version) (dotted-version-p ev))
                        (uiop:version< ev version)
                        (string/= ev version)))
            (push (list name version ev) behind)))))))
