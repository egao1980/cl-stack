;;;; Not a library: the site's build dependencies, so cl-repo installs cl-blog
;;;; and its dependency closure for bin/build and the site workflow.
(defsystem "cl-stack-site"
  :description "The cl-stack site: build dependencies (site/bin/build) and the charts of the progress reports"
  :author "Nikolai Matiushev"
  :license "MIT"
  :depends-on ((:version "cl-blog" "1.3.0")
               (:version "canvas-protocol" "0.19.0")
               (:version "canvas-backend-svg" "0.6.0")
               (:version "json-protocol" "0.22.0"))
  :components ((:file "charts")))
