# In-memory octet streams

`buffer-protocol` 0.4.0 exports binary streams through the `stack-buffer`
nickname. They let an octet vector supply a stream reader or collect the
bytes written by a stream writer.

```lisp
(stack-buffer:with-output-to-octets (out)
  (write-byte 255 out)
  (write-byte 0 out))
```

## Stream contract

- `(make-octet-input-stream octets &key (start 0) end)` reads the specified
  range of a vector of unsigned bytes, starting at `start` and stopping
  before `end`. The default end is the length. The stream borrows the vector.
  An empty range is valid. Reject reversed and out-of-range bounds at
  construction. Use the normal Common Lisp rules for `listen`, `read-byte`,
  EOF and the index returned by `read-sequence`.
- `(make-octet-output-stream)` collects `write-byte` and `write-sequence`
  output, including arbitrary binary data. `(get-output-stream-octets stream)`
  returns a simple `(unsigned-byte 8)` vector and empties the stream.
  Subsequent writes must leave previous results intact.
- `(with-input-from-octets (stream octets &key start end) ...)` returns
  the values of its body. `(with-output-to-octets (stream) ...)` returns the
  collected bytes on normal exit. Both macros evaluate arguments once,
  allow declarations and close the stream even on a nonlocal exit.
- The classes `octet-input-stream` and `octet-output-stream` are exported for
  type dispatch (0.5.0): `(defmethod foo ((s stack-buffer:octet-input-stream)) …)`.
  Reading the input stream never waits, so a method may read in bulk.
- `(read-stream-octets stream &key max on-max)` reads the rest of any binary
  stream. With more than `max` octets, `:on-max :error` (the default) signals
  `buffer-limit-exceeded`. `:truncate` (0.6.0) returns the first `max` octets
  and `t`, and takes at most one more octet from the stream.
- A library that needs only these depends on `"buffer-protocol/octets"` (0.7.0):
  same package, no cffi.
- Use ordinary binary stream operations and conditions. Reading past the
  end signals `end-of-file` unless the caller provides an EOF value with
  `eof-error-p` false. No new condition or restart is needed.
