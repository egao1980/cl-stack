# Cookbook: object streams (`io-protocol`)

**Audience:** people who know Java `ObjectInput` / `ObjectOutput`, or who want to “write Lisp values to a stream”. JSON and other format codecs are a different topic.

**Package:** [`io-protocol`](https://github.com/egao1980/io-protocol) (`stack-io`) · OCI **0.3.1**

Capability brief: [io.md](../capabilities/io.md). For format codecs see the [serdes cookbook](serdes.md).

```lisp
(cl-repo:load-system "io-protocol" :version "0.3.1")
;; nick: stack-io
```

`write-object` prints a Lisp value with `prin1`. `read-object` uses the safe S-expression reader. It never interns symbols or evaluates input.

---

## 1. Character streams

```lisp
(asdf:load-system "io-protocol")

(with-output-to-string (raw)
  (let ((out (stack-io:make-object-output-stream raw)))
    (stack-io:write-object out '(:a 1))
    (stack-io:write-object out "hi")))
;; ⇒ "(:A 1) \"hi\" "

(with-input-from-string (raw "(:A 1) \"hi\" #| done |#")
  (let ((in (stack-io:make-object-input-stream raw)))
    (list (stack-io:read-object in)
          (stack-io:read-object in)
          (stack-io:read-object in))))
;; ⇒ ((:A 1) "hi" :EOF)
```

| Call | Behavior |
|------|----------|
| `write-object` | `prin1` plus a trailing space. |
| `read-object` | Returns `:eof` after whitespace or complete comments. Truncated objects and unfinished block comments signal `io-read-error`. |
| Symbols | `nil`, `t`, existing keywords and symbols listed in `make-object-input-stream :symbols` are accepted. |

Gray stream calls pass through: `read-char` / `write-char` / … go to the underlying stream.

---

## 2. Binary streams

Binary streams carry the same text in UTF-8. Input is decoded in one pass as the reader requests characters. A peer may send a complete list or quoted string and wait for a reply. End a number or symbol with a separator so the reader knows the token is complete.

```lisp
(let ((out (stack-io:make-object-output-stream binary-stream
                                               :element-type '(unsigned-byte 8))))
  (stack-io:write-object out 42))

(let ((in (stack-io:make-object-input-stream binary-stream
                                             :element-type '(unsigned-byte 8))))
  (stack-io:read-object in))
```

---

## 3. Specialize the default methods

Subclass and signal `io-unimplemented` (or provide your own methods):

```lisp
(defclass sealed-out (stack-io:character-object-output-stream) ())

(defmethod stack-io:write-object ((s sealed-out) object &key)
  (declare (ignore object))
  (error 'stack-io:io-unimplemented :message "sealed"))
```

Conditions: `io-error` is the base, with `io-read-error` and `io-unimplemented` under it.

---

## Layer pick

| Need | Use |
|------|-----|
| Lisp-readable object stream | **`io-protocol`** |
| JSON / SEXP / JSONL / event pull | **`serdes-protocol`** (+ json/sexp) |
| Both | Keep them separate. An optional adapter can live outside both cores. |
