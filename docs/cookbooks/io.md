# Cookbook: object streams (`io-protocol`)

**Audience:** people who know Java `ObjectInput` / `ObjectOutput`, or who want to “write Lisp values to a stream”. JSON and other format codecs are a different topic.

**Package:** [`io-protocol`](https://github.com/egao1980/io-protocol) (`stack-io`) · OCI **0.1.0**

Capability brief: [io.md](../capabilities/io.md). For format codecs see the [serdes cookbook](serdes.md).

```lisp
(cl-repo:load-system "io-protocol" :version "0.1.0")
;; nick: stack-io
```

There is no serdes dependency. The default wire form is CL `prin1` / `read`, the shape you see at the REPL. Specialize `read-object` / `write-object` elsewhere when you need another representation.

---

## 1. Character streams

```lisp
(asdf:load-system "io-protocol")

(with-output-to-string (raw)
  (let ((out (stack-io:make-object-output-stream raw)))
    (stack-io:write-object out '(:a 1))
    (stack-io:write-object out "hi")))
;; ⇒ "(:A 1) \"hi\" "

(with-input-from-string (raw "(:A 1) \"hi\"")
  (let ((in (stack-io:make-object-input-stream raw)))
    (list (stack-io:read-object in)
          (stack-io:read-object in)
          (stack-io:read-object in))))
;; ⇒ ((:A 1) "hi" :EOF)
```

| Call | Behavior |
|------|----------|
| `write-object` | `prin1` plus a trailing space. |
| `read-object` | Plain `read`. At EOF it returns `:eof`. |
| Package / `*read-eval*` | **Ambient.** The caller owns the dynamic bindings. |

Gray stream calls pass through: `read-char` / `write-char` / … go to the underlying stream.

---

## 2. Binary streams

Binary streams carry the same printed text, encoded as UTF-8 through Babel:

```lisp
(let ((out (stack-io:make-object-output-stream binary-stream
                                               :element-type '(unsigned-byte 8))))
  (stack-io:write-object out 42))

(let ((in (stack-io:make-object-input-stream binary-stream
                                             :element-type '(unsigned-byte 8))))
  (stack-io:read-object in))
```

---

## 3. Opt out of default print/read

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
