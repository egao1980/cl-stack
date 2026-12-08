# Cookbook: serdes (JSON / YAML / SEXP / CSV / XML / Arrow / protobuf / MIME / CBOR / MessagePack / Avro / encodings / JSONL / events)

**Audience:** you want one call site for “encode as JSON or SEXP”, you ship logs as JSONL, or you need a SAX-like pull parser over large JSON or XML.

**Packages:**

| Layer | Role | OCI |
|-------|------|-----|
| [`serdes-protocol`](https://github.com/egao1980/serdes-protocol) (`stack-serdes`) | The format registry (GCF), Gray streams, JSONL, the event generic functions, media types | **0.2.2** |
| `sexp-protocol` (same repo) | The `:sexp` implementor | **0.2.2** |
| [`json-protocol`](https://github.com/egao1980/json-protocol) + `json-backend-jzon` | The `:json` implementor (values, JSONL and events) | **0.2.1** |
| `yaml-protocol` (same repo) | `:yaml` (JSON⊂YAML, the same Lisp mapping) | **0.2.1** |
| [`csv-protocol`](https://github.com/egao1980/csv-protocol) (`stack-csv`) | `:csv` / `:tsv` (dialects, row streams, events) | **0.1.0** |
| [`xml-protocol`](https://github.com/egao1980/xml-protocol) + `xml-backend-native` | The `:xml` implementor (Infoset, events and a writer) | **0.1.0** |
| [`protobuf-protocol`](https://github.com/egao1980/protobuf-protocol) | `:protobuf` (octets, and proto3 JSON / WKT) | **0.2.0** |
| [`arrow-protocol`](https://github.com/egao1980/arrow-protocol) (`stack-arrow`) | `:arrow` / `:parquet` | **0.1.1** |
| [`mime-protocol`](https://github.com/egao1980/mime-protocol) (`stack-mime`) | `:mime` / `:multipart` | **0.1.5** |
| [`cbor-protocol`](https://github.com/egao1980/cbor-protocol) (`stack-cbor`) | `:cbor` | **0.1.0** |
| [`messagepack-protocol`](https://github.com/egao1980/messagepack-protocol) | `:messagepack` / `:msgpack` | **0.1.0** |
| [`avro-protocol`](https://github.com/egao1980/avro-protocol) (`stack-avro`) | `:avro` (a writer schema is required) | **0.1.2** |
| [`encoding-protocol`](https://github.com/egao1980/encoding-protocol) (`stack-encoding`) | RFC 4648 / QP / RLE. Its `/serdes` system registers `:base64` … | **0.2.0** |

The capability brief is [serdes.md](../capabilities/serdes.md). For the JSON-only API see the [json cookbook](json.md). For the XML-only API see the [xml cookbook](xml.md). For object streams with no formats see the [io cookbook](io.md).

```lisp
(cl-repo:load-system "json-backend-jzon" :version "0.2.1")  ; pulls json-protocol + serdes
;; optional:
(cl-repo:load-system "yaml-protocol" :version "0.2.1")
(cl-repo:load-system "sexp-protocol" :version "0.2.2")
(cl-repo:load-system "csv-protocol" :version "0.1.0")
(cl-repo:load-system "xml-backend-native" :version "0.1.0")
(cl-repo:load-system "arrow-protocol" :version "0.1.1")
(cl-repo:load-system "protobuf-backend-cl-protobufs" :version "0.2.0")
(cl-repo:load-system "mime-protocol" :version "0.1.5")
(cl-repo:load-system "cbor-protocol" :version "0.1.0")
(cl-repo:load-system "messagepack-protocol" :version "0.1.0")
(cl-repo:load-system "avro-protocol" :version "0.1.2")
(cl-repo:load-system "encoding-protocol" :version "0.2.0")
(asdf:load-system "encoding-protocol/serdes")
```

Loading an implementor with ASDF registers its formats: `:json` / `:yaml` / `:sexp` / `:csv` / `:tsv` / `:xml` / `:arrow` / `:parquet` / `:protobuf` / `:mime` / `:multipart` / `:cbor` / `:messagepack` / `:avro` / `:base64` / `:base64url` / `:base32` / `:base32hex` / `:base16` / `:quoted-printable` / `:rle`.

The structured path of logging depends on `serdes-protocol` only. The application loads the format it wants. CSV dialects are in the [csv cookbook](csv.md). Encodings are in [encoding-protocol](../capabilities/encoding-protocol.md).

---

## Value mapping (JSON-shaped)

| Wire | Lisp |
|------|------|
| object | hash-table (`equal`), **string** keys |
| array | vector |
| `null` | `:null` |
| `false` / `true` | `nil` / `t` |

SEXP uses the same shape, with `:object` lists under the hood. Decoding binds `*read-eval*` to `nil`.

---

## 1. Whole-value encode / decode

```lisp
(asdf:load-system "json-backend-jzon")

(let ((ht (make-hash-table :test 'equal)))
  (setf (gethash "msg" ht) "hi"
        (gethash "n" ht) :null)
  (stack-serdes:encode ht :format :json))
;; ⇒ "{\"msg\":\"hi\",\"n\":null}"

(stack-serdes:decode "{\"ok\":false}" :format :json)
;; ⇒ hash-table, "ok" → NIL

(asdf:load-system "yaml-protocol")
(stack-serdes:encode ht :format :yaml)
;; ⇒ "msg: hi\nn: null\n"  ; JSON is a subset — same Lisp mapping

(asdf:load-system "sexp-protocol")
(stack-serdes:encode ht :format :sexp)
(stack-serdes:decode-octets (stack-serdes:encode-to-octets ht :format :json)
                            :format :json)
```

| Call | Notes |
|------|-------|
| `encode` / `decode` | `:format` picks the registered backend (`*serdes-format*` defaults to `:json`) |
| `encode-to-octets` / `decode-octets` | UTF-8 through Babel |
| `register-format` / `find-backend` | Implementors install themselves at load time |

Call sites that only need JSON can keep using `stack-json:encode` / `decode`. Serdes is the generic façade.

---

## 2. JSONL (one value per line)

```lisp
(asdf:load-system "json-backend-jzon")

(let ((raw (with-output-to-string (o)
             (let ((out (stack-serdes:make-output-stream o :format :json)))
               (stack-serdes:stream-encode-value out 1)
               (let ((ht (make-hash-table :test 'equal)))
                 (setf (gethash "k" ht) "v")
                 (stack-serdes:stream-encode-value out ht))))))
  ;; raw => "1\n{\"k\":\"v\"}\n"
  (stack-serdes:map-jsonl #'print raw :format :json))

(stack-serdes:do-jsonl (v raw :format :json)
  (format t "~&got ~S~%" v))
```

This works for `:sexp` too, with one readable form per line. The source may be a stream, a string, octets or a pathname.

---

## 3. Event / pull parse (large single JSON)

Never build a full DOM for multi‑GB arrays or objects. Walk the tokens:

```lisp
(asdf:load-system "json-backend-jzon")

(let ((parser (stack-serdes:make-event-parser "[1,null,true]" :format :json)))
  (loop
    (multiple-value-bind (event value) (stack-serdes:parse-next-event parser)
      (unless event (return))
      ;; event: :begin-array :end-array :begin-object :end-object
      ;;        :object-key :value  (nil at EOF)
      (format t "~&~S ~S~%" event value))))

(stack-serdes:map-events
 (lambda (event value) …)
 "[{\"a\":1}]"
 :format :json)
```

Optional: `parse-next-element` returns the next complete sub-value as one Lisp object (jzon).  
`:sexp` does not implement events. It signals `serdes-error`.

---

## 4. Gray streams

```lisp
(let ((out (stack-serdes:make-output-stream some-char-stream :format :json)))
  (stack-serdes:stream-encode-value out payload)
  (write-char #\Space out))   ; pass-through to underlying
```

About binary Gray classes: json and sexp use character streams. [`arrow-protocol`](../capabilities/arrow.md) uses binary streams (an `:arrow` IPC stream or a `:parquet` file).

---

## 5. Arrow / Parquet

```lisp
(cl-repo:load-system "arrow-protocol" :version "0.1.1")

(let* ((schema (stack-arrow:make-arrow-schema
                (list (stack-arrow:make-arrow-field :name "n" :type :int32)
                      (stack-arrow:make-arrow-field :name "s" :type :utf8))))
       (table (stack-arrow:table-from-rows
               (list (alexandria:plist-hash-table '("n" 1 "s" "a") :test #'equal))
               :schema schema)))
  (stack-serdes:encode table :format :arrow)
  (stack-serdes:encode table :format :parquet))
```

A whole-value `:arrow` encode produces an IPC **file**. `stream-*-value` produces an IPC **stream**: the schema on the first write, one record batch per value, and EOS on close. `:parquet` is file-only, and `stream-*-value` signals for it.

To get an Arrow schema from a `defschema`, and to convert between tables and objects, load [`schema-protocol-arrow`](https://github.com/egao1980/schema-protocol-arrow) and call `table-from-objects` / `objects-from-table`. Do not rely on `dump obj :format :arrow` to wrap a single object as a 1-row table.

---

## Layer pick

| Need | Use |
|------|-----|
| JSON only, existing API | `stack-json:encode` / `decode` |
| CSV / TSV / dialects | [`csv-protocol`](csv.md) (`:csv` / `:tsv`) |
| Format keyword / logging / multi-format | **`serdes-protocol`** |
| Line-oriented records | JSONL `stream-*-value` / `map-jsonl` |
| Huge single JSON | event parser |
| Lisp object streams (no format) | [`io-protocol`](io.md) |
