#!/usr/bin/env bash
# stale-pins.sh: list pins (pins/stable.pins, pins/edge.pins) and docs/QUICKSTART.md
# rows that are behind the newest version tag on GHCR (cl-stack#875).
#
#   scripts/stale-pins.sh            print "name pinned -> newest (files)"; exit 1 if any
#
# Needs cl-repo on PATH. Read-only: bump what it lists by hand, pins and
# QUICKSTART in one PR (docs/pins.md).
set -euo pipefail
cd "$(dirname "$0")/.."

exec cl-repo run -- sbcl --noinform --non-interactive \
  --eval '(asdf:load-system "cl-stack/pins")' \
  --eval '(let ((dir (asdf:system-source-directory "cl-stack")))
            (multiple-value-bind (stale unknown)
                (cl-stack:stale-pins
                 (list (merge-pathnames "pins/stable.pins" dir)
                       (merge-pathnames "pins/edge.pins" dir))
                 :quickstart-path (merge-pathnames "docs/QUICKSTART.md" dir))
              (format t "~&~:{~a ~a -> ~a (~{~a~^, ~})~%~}" stale)
              (format t "~:{; no tag list for ~a: ~a~%~}" unknown)
              (format t "~&~d stale~%" (length stale))
              (uiop:quit (if stale 1 0))))'
