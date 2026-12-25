(defpackage #:cl-stack
  (:use #:cl)
  (:export #:apply-pins
           #:read-pins
           #:pin-systems
           #:pin-channel
           #:pin-registry
           #:platforms-match-p
           #:parse-system-entry
           #:quickstart-versions
           #:pins-quickstart-drift
           #:edge-behind-stable
           #:*quickstart-pin-exceptions*
           #:pins-missing-on-registry
           #:pins-registry-unreachable
           #:pins-registry-unreachable-pins
           #:pins-registry-unreachable-causes
           #:*default-pins-path*
           #:stale-pins
           #:pins-below-dependency-minimums
           #:versioned-dependencies))

(in-package #:cl-stack)

(defparameter *default-pins-path*
  nil
  "Set after ASDF load to pins/stable.pins under this system.")
