(defpackage #:cl-stack/oci-corpus
  (:use #:cl #:rove #:rove-fixtures)
  (:import-from #:http-protocol
                #:decode-content-coding
                #:response-status
                #:response-body
                #:*http-backend*)
  (:import-from #:http-backend-dexador
                #:dexador-backend))

(in-package #:cl-stack/oci-corpus)
