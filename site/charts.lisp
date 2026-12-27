;;;; The charts of a progress report: data/D.json -> static/images/progress/D-*.svg.
;;;; Called by bin/progress.py, which writes the report's text and tables.

(defpackage #:cl-stack-site
  (:use #:cl)
  (:export #:draw-charts))

(in-package #:cl-stack-site)

;;; Colours: fixed order for the states; the tiers are one blue ramp (darker =
;;; more urgent); "closed, not merged" is neutral grey.
(defparameter *blue* "#257de0")
(defparameter *orange* "#f47230")
(defparameter *aqua* "#00b894")
(defparameter *grey* "#b4b4b4")
(defparameter *tiers*
  '(("P0" . "#0b3c7a") ("P1" . "#257de0") ("P2" . "#7fb3ee") ("P3" . "#c9def7")))

(defun short-week (week)
  "The day WEEK (YYYY-MM-DD) as \"Oct 26\", with a star while the week is not finished."
  (let ((iso (gethash "week" week))
        (months #("Jan" "Feb" "Mar" "Apr" "May" "Jun" "Jul" "Aug" "Sep" "Oct" "Nov" "Dec")))
    (format nil "~A ~D~:[~;*~]"
            (aref months (1- (parse-integer iso :start 5 :end 7)))
            (parse-integer iso :start 8)
            (gethash "partial" week))))

(defun total (counts keys)
  (loop for key in keys sum (gethash key counts 0)))

(defun series (rows states)
  "One series for each (KEY LABEL COLOUR) of STATES over ROWS, a list of (NAME . COUNTS)."
  (loop for (key label colour) in states
        collect (canvas-protocol:make-series
                 label
                 (loop for (name . counts) in rows
                       collect (cons name (gethash key counts 0)))
                 :color colour)))

(defun stacked-rows (title description rows states)
  "A stacked bar for each of ROWS, its total at the end."
  (canvas-protocol:make-chart :stacked-bar
                              :orientation :horizontal
                              :title title :description description
                              :width 760 :value-labels t :value-lines t
                              :series (series rows states)))

(defun weekly-chart (weeks)
  (canvas-protocol:make-chart
   :bar
   :title "Weekly activity, public repositories"
   :description "Pull requests merged, issues opened and issues closed per week."
   :width 760 :height 340 :value-labels t :value-lines t
   :x-axis (when (some (lambda (week) (gethash "partial" week)) weeks)
             (canvas-protocol:make-axis :label "* week not finished"))
   :series (series (map 'list (lambda (week) (cons (short-week week) week)) weeks)
                   `(("prs_merged" "PRs merged" ,*blue*)
                     ("issues_opened" "issues opened" ,*orange*)
                     ("issues_closed" "issues closed" ,*aqua*)))))

(defun streams-chart (streams days)
  (stacked-rows (format nil "Work streams, last ~D days" days)
                "Queue items per lane: done, in progress, ready."
                (map 'list (lambda (lane) (cons (gethash "lane" lane) lane)) streams)
                `(("done" "done" ,*blue*)
                  ("claimed" "in progress" ,*orange*)
                  ("ready" "ready" ,*aqua*))))

(defun backlog-chart (backlog)
  (let ((tiers (mapcar #'car *tiers*)))
    (stacked-rows "Open queue items by kind and tier"
                  "Open items per kind, split by priority tier P0 (most urgent) to P3."
                  (stable-sort (sort (loop for kind being the hash-keys of backlog
                                             using (hash-value counts)
                                           collect (cons kind counts))
                                     #'string< :key #'car)
                               #'> :key (lambda (row) (total (cdr row) tiers)))
                  (loop for (tier . colour) in *tiers* collect (list tier tier colour)))))

(defun upstream-chart (prs since)
  (let ((projects (make-hash-table :test 'equal))
        (states '("merged" "open" "closed")))
    (loop for pr across prs
          for counts = (or (gethash (gethash "repo" pr) projects)
                           (setf (gethash (gethash "repo" pr) projects)
                                 (make-hash-table :test 'equal)))
          do (incf (gethash (gethash "state" pr) counts 0)))
    (stacked-rows (format nil "Upstream pull requests since ~A" since)
                  "Pull requests to third-party projects, per project: merged, open, closed without merge."
                  (stable-sort (sort (loop for repo being the hash-keys of projects
                                             using (hash-value counts)
                                           collect (cons repo counts))
                                     #'string-lessp :key #'car)
                               #'> :key (lambda (row) (total (cdr row) states)))
                  `(("merged" "merged" ,*blue*)
                    ("open" "open" ,*orange*)
                    ("closed" "closed, not merged" ,*grey*)))))

(defun draw-charts (date &key stream-days streams upstream-since)
  "Draw the charts of the snapshot of DATE (YYYY-MM-DD) and return their files.
STREAMS is how many work streams to draw. DATE and UPSTREAM-SINCE are string
designators. One file serves light and dark: the page and the picture both
follow the reader's system."
  (let* ((snapshot (json-protocol:decode
                    (uiop:read-file-string
                     (asdf:system-relative-pathname
                      "cl-stack-site" (format nil "data/~A.json" date))
                     :external-format :utf-8)))
         (queue (gethash "queue" snapshot)))
    (flet ((save (name chart)
             (let ((file (asdf:system-relative-pathname
                          "cl-stack-site"
                          (format nil "static/images/progress/~A-~A.svg" date name))))
               (ensure-directories-exist file)
               (with-open-file (out file :direction :output :if-exists :supersede
                                         :external-format :utf-8)
                 (write-line (canvas-backend-svg:chart-document chart) out))
               file)))
      (append
       (list (save "weekly" (weekly-chart (gethash "weekly" snapshot)))
             (save "upstream" (upstream-chart (gethash "upstream_prs" snapshot) upstream-since)))
       (when queue
         (let ((lanes (gethash "streams" queue)))
           (append
            (when (plusp (length lanes))
              (list (save "streams" (streams-chart (subseq lanes 0 (min streams (length lanes)))
                                                   stream-days))))
            (list (save "backlog" (backlog-chart (gethash "backlog" queue)))))))))))
