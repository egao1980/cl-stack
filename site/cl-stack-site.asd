;;;; Not a library: the site's build dependencies, so cl-repo installs cl-blog
;;;; and its dependency closure for bin/build and the site workflow.
(defsystem "cl-stack-site"
  :description "Build dependencies of the cl-stack site (site/bin/build); not a library"
  :author "Nikolai Matiushev"
  :license "MIT"
  :depends-on ((:version "cl-blog" "1.1.1")))
