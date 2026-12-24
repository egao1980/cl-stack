# serdes-protocol (P2)

**Issues:** [#132](https://github.com/egao1980/cl-stack/issues/132) · impl [#133](https://github.com/egao1980/cl-stack/issues/133)  
**Current (2026-12-24):** `serdes-protocol` **0.6.0** (reference events, partial documents), `sexp-protocol` **0.7.0** (safe read by default, bounded), `json-protocol` **0.16.0** (partial documents), `yaml-protocol` **0.12.0** (reference events, partial documents).  
**Status:** wave-1 has **shipped**. It was `serdes-protocol` OCI **0.2.2** (media-type registry) and `sexp-protocol` **0.2.2**. The implementors at that point:

- `json-protocol` OCI **0.2.1** implements `:json` (JSONL + event pull).
- [`yaml-protocol`](https://github.com/egao1980/yaml-protocol) **0.2.1** (own repo) implements `:yaml` (JSON⊂YAML).
- [`csv-protocol`](csv-protocol.md) OCI **0.1.0** implements `:csv` / `:tsv`.
- [`xml-protocol`](xml-protocol.md) OCI **0.1.0** implements `:xml`.
- [`arrow-protocol`](arrow.md) OCI **0.1.1** implements `:arrow` / `:parquet`.
- [`protobuf-protocol`](protobuf.md) OCI **0.2.0** implements `:protobuf`.
- [`mime-protocol`](mime-protocol.md) **0.1.5** implements `:mime` / `:multipart`.
- [`cbor-protocol`](cbor-protocol.md) **0.1.0** implements `:cbor`.
- [`messagepack-protocol`](messagepack-protocol.md) **0.1.0** implements `:messagepack` / `:msgpack`.
- [`avro-protocol`](avro-protocol.md) **0.1.2** implements `:avro`.
- [`encoding-protocol`](encoding-protocol.md) **0.2.0** (`/serdes`) implements `:base64` / `:base64url` / `:base32` / `:base32hex` / `:base16` / `:quoted-printable` / `:rle`.


`serdes-protocol` is a generic way to **ser**ialize and **des**erialize Lisp values. A value goes to or comes from a string, octets, or a **stream**, and the format is picked with a keyword.

**Layering (locked):** `serdes-protocol` is the **format** interface (whole values, plus Gray streams, JSONL and events). Format stacks **implement** it. They are not wrapped *by* a `serdes-backend-*` shim.

**Not ObjectInput/Output:** Java-like object streams live in [`io-protocol`](io.md), which is a **CLOS shell with no serdes reference**. Adapters that bridge the two are optional and stay out of both cores.

```text
serdes-protocol              ← GFs + Gray stream classes + format registry
    ▲ implemented by (wave-1)
json-protocol (+ jzon/yason) ← :json (+ JSONL streams)
yaml-protocol                ← :yaml (JSON⊂YAML; same Lisp mapping)
sexp-protocol                ← :sexp (+ stream-*-value)
csv-protocol                 ← :csv / :tsv (dialects + row streams + events)
xml-protocol (+ native)      ← :xml (Infoset + events + writer)
arrow-protocol               ← :arrow (IPC) + :parquet
protobuf-protocol            ← :protobuf (octets + proto3 JSON / WKT)
mime-protocol                ← :mime / :multipart
cbor-protocol                ← :cbor
messagepack-protocol         ← :messagepack / :msgpack
avro-protocol                ← :avro
encoding-protocol/serdes     ← :base64 / :base64url / :base32 / :base32hex / :base16 / :quoted-printable / :rle
    ▲ used by
log-protocol / cl-stack-http / …
```

Conventions: [API.md](../API.md). JSON details: [json-protocol.md](json-protocol.md). Logging: [logging.md](logging.md).  
**Cookbook:** [cookbooks/serdes.md](../cookbooks/serdes.md).

---

## Why

| Need | Approach |
|------|----------|
| One call site for “encode as JSON or SEXP” | `(serdes:encode v :format :json|:sexp)` |
| JSON value rules stay coherent | Still owned by **`json-protocol`**, which **implements** serdes |
| SEXP without bloating json-* | A separate implementor of serdes |
| Logging structured layouts | Depend on **serdes-protocol** only, and load the json/sexp implementors |
| MIME / CBOR / MessagePack / Avro | **Shipped** as implementors. They reuse the wave-1 Gray GFs |
| Streaming / pipes | **Gray streams from day one**, **JSONL**, and **event/pull JSON** for large files |

**Rejected:** a `serdes-backend-json` shim, and deferring streams “until Arrow.”  
**Accepted:** json-protocol **implements** serdes (values, character Gray streams and JSONL).

---

## Prior art

| Ecosystem | Analogue |
|-----------|----------|
| **Rust** | The `serde` traits. `serde_json` and other crates **implement** them |
| **Java** | Jackson `JsonSerializer` modules implement a shared API |
| **Python** | codecs / format plugins behind one encode/decode surface |
| **CL stack** | The same as `http-protocol` and its backends. Here the format protocols **are** the backends |

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Shape** | A tiny **serdes-protocol** plus **implementors** | An interface is not a wrapper layer |
| **JSON implementor** | **[`json-protocol`](json-protocol.md)** (+ existing jzon/yason backends) | Already shipped. It owns `:null` / string keys and adds `defmethod`s on the serdes GFs |
| **SEXP implementor** | **`sexp-protocol`** (new, small), or a colocated `serdes` sexp system that still **implements** the GFs | A Lisp-native wire. It is not a child of json |
| **No** | No separate `serdes-backend-json` package that depends on json-protocol and re-exports it | That is the wrong direction of dependency |
| **DX** | `(serdes:encode value :format :json)` / `:sexp` | The format keyword resolves to the implementor's backend object |
| **Registration** | Loading the implementor's ASDF system installs it into the format table and sets methods on the backend class | The same “load backend” DX as http/json |
| **json-protocol public API** | **Keep** `stack-json:encode` / `decode` | Serdes is the generic façade. The json API remains for JSON-only call sites |
| **Dependency direction** | `json-protocol` **depends on** `serdes-protocol` and implements it | Never the reverse |
| **SEXP policies** | `*read-eval* nil` on decode. A package policy on encode. Circularity is an error | Safe-ish logs/IPC |
| **SEXP value subset** | Prefer json-shaped data (hash-tables, vectors, … `:null`) | Round-trip parity with JSON logs |
| **Octets** | UTF-8 through Babel for text formats | |
| **Gray streams** | **In protocol wave-1**: binary and character base classes, `backend-make-*-stream`, and `stream-encode-value` / `stream-decode-value` | The http-protocol precedent. Arrow/protobuf specialize later |
| **Wave-1 formats** | `:json`, `:sexp` | Character streams and `stream-*-value` are required |
| **Future implementors** | EDN / Cap’n Proto only if there is demand | § Future implementors |
| **Selection** | `:format` / `*serdes-backend*` | Load json-protocol / sexp-protocol |

---

## Repo layout

| Layer | Repo / system | Role |
|-------|----------------|------|
| Interface | `egao1980/serdes-protocol` (`stack-serdes`) | GFs, Gray stream classes, format registry, conditions |
| JSON implementor | existing `egao1980/json-protocol` | `depends-on` serdes-protocol. Whole-value and stream methods |
| SEXP implementor | `egao1980/sexp-protocol` (or colocated implementor system) | The same pattern |

Bump the `json-protocol` minor version when it gains the serdes dependency and methods.

---

## Protocol surface (`serdes-protocol`)

The one dependency is **`trivial-gray-streams`**, pinned through cl-stack-systems (already in the tree).

### Whole-value

```lisp
(defclass serdes-backend () ())
(defvar *serdes-format* :json)
(defvar *serdes-backend* nil)

(defgeneric backend-encode (backend value &key stream)
  (:documentation "Encode VALUE. If STREAM given, write there (character or binary per backend); else → string or octets."))
(defgeneric backend-decode (backend source &key)
  (:documentation "SOURCE = string | octets | stream → Lisp value."))

(defun register-format (format backend) …)
(defun find-backend (format) …)

(defun encode (value &key (format *serdes-format*) stream (backend (find-backend format))) …)
(defun decode (source &key (format *serdes-format*) (backend (find-backend format))) …)
(defun encode-to-octets (value &key format) …)
(defun decode-octets (octets &key format) …)
```

### Gray streams (wave-1 — required)

The protocol owns the base classes and the factory and value-stream GFs. Implementors specialize the Gray methods that apply (`stream-read-byte`, `stream-write-byte`, `stream-read-sequence`, `stream-write-sequence`, `stream-read-char`, …) and the value GFs.

```lisp
;;; Binary (protobuf / Arrow / msgpack later; also UTF-8 octet pipes)
(defclass serdes-binary-input-stream
    (trivial-gray-streams:fundamental-binary-input-stream) …)
(defclass serdes-binary-output-stream
    (trivial-gray-streams:fundamental-binary-output-stream) …)

;;; Character (JSON / SEXP text)
(defclass serdes-character-input-stream
    (trivial-gray-streams:fundamental-character-input-stream) …)
(defclass serdes-character-output-stream
    (trivial-gray-streams:fundamental-character-output-stream) …)

(defgeneric backend-make-input-stream (backend underlying &key element-type)
  (:documentation "Wrap UNDERLYING input stream; element-type :character | '(unsigned-byte 8)."))
(defgeneric backend-make-output-stream (backend underlying &key element-type)
  (:documentation "Wrap UNDERLYING output stream for encoded writes."))

;;; Value-at-a-time (JSONL / one-sexp-per-line / framed records)
(defgeneric stream-encode-value (stream value &key)
  (:documentation "Write one VALUE (e.g. one JSON line + newline)."))
(defgeneric stream-decode-value (stream &key)
  (:documentation "Read one complete value, or :eof. JSONL = one JSON value per line."))

;; Façade
(defun make-input-stream (underlying &key (format *serdes-format*) element-type) …)
(defun make-output-stream (underlying &key (format *serdes-format*) element-type) …)

;;; JSONL convenience (format :json — required for json implementor)
(defun map-jsonl (function source &key (format :json) max-line-length)
  "Call FUNCTION with each decoded top-level value from a JSONL SOURCE (stream/path/string).
Blank lines are skipped; a line past MAX-LINE-LENGTH characters is a SERDES-DECODE-ERROR.")
(defmacro do-jsonl ((var source &key format max-line-length) &body body) …)
```

### Event / pull parse (large single documents) — protocol GFs, json implements

Whole-value `decode` is the wrong tool when **one** JSON value (an array or object) is several GB. For that case the protocol owns a SAX-like pull API. **json-protocol** implements it through jzon `parse-next`, which already streams.

```lisp
(defclass serdes-event-parser () ())

(defgeneric backend-make-event-parser (backend source &key max-depth max-string-length)
  (:documentation "SOURCE = stream | pathname | octets | string."))
(defgeneric parse-next-event (parser)
  (:documentation "→ (values event value). EVENT nil at EOF.
Events (JSON, jzon-aligned): :begin-array :end-array :begin-object :end-object
  :object-key :value  (value carries string/number/bool/null for scalars)."))
(defgeneric parse-next-element (parser &key)
  (:documentation "Optional: consume next complete sub-value as one Lisp object (jzon:parse-next-element)."))

(defun make-event-parser (source &key (format *serdes-format*) &allow-other-keys) …)
(defmacro with-event-parser ((var source &key format max-depth max-string-length) &body body) …)
(defun map-events (function source &key format max-depth max-string-length) …)
```

**Wave-1 vs follow-on:**

| Capability | Wave-1 (#133) | Follow-on (event JSON / large files) |
|------------|---------------|--------------------------------------|
| Whole-value encode/decode | required | — |
| Gray character streams | required | — |
| **JSONL** `stream-*-value` + `map-jsonl` / `do-jsonl` | **required** (json) | Harden pathnames, add backpressure notes |
| **Event/pull** `parse-next-event` | GFs **in protocol** (stubs OK) | **json implementor required**, on the jzon parser |
| Event writer (streaming encode) | optional | jzon writer / symmetric API |

The binary Gray classes ship in the protocol even though json and sexp only use character streams. That way protobuf and Arrow plug in without moving the base classes.

### JSON implementor (in `json-protocol`)

```lisp
;; json-protocol.asd :depends-on ("serdes-protocol" …)
(defclass json-serdes-backend (serdes:serdes-backend) ())
(defmethod serdes:backend-encode ((b json-serdes-backend) value &key stream) …)
(defmethod serdes:backend-decode ((b json-serdes-backend) source &key) …)
(defmethod serdes:backend-make-output-stream ((b json-serdes-backend) underlying &key element-type) …)
(defmethod serdes:backend-make-input-stream ((b json-serdes-backend) underlying &key element-type) …)
;; Gray methods + stream-encode-value / stream-decode-value for JSONL
(serdes:register-format :json (make-instance 'json-serdes-backend))
```

### YAML events (`yaml-protocol` 0.11.0, yaml-protocol#47)

`:yaml` has an event parser (`yaml-protocol:yaml-event-parser`), so `map-events` / `with-event-parser` / `parse-next-event` work as for `:json`. A JSON document and the same document as YAML give the same events.

```lisp
(serdes:map-events (lambda (event value) (print (list event value)))
                   (format nil "a: &x [1, ~~]~%b: *x~%") :format :yaml :max-depth 10)
;; (:begin-object nil) (:object-key "a") (:begin-array nil) (:value 1) (:value :null)
;; (:end-array nil) (:object-key "b") (:begin-array nil) … (:end-object nil)
```

- Events: the json set only. Keys are strings as `decode` gives them; a collection key is `yaml-parse-error`.
- Aliases replay the anchored node; a recursive alias is `yaml-parse-error`. `<<` gives the merged mapping.
- Several documents: their events back to back, no document events. Non-core tags are dropped, as in RAW.
- `:max-depth` binds `*yaml-max-depth*` → `yaml-parse-limit-error` (also `json-parse-limit-error`). `:max-string-length` → the same condition, limit `:max-string-length`.
- The text is composed when the parser is made; events are walked from that tree.
- Demo: cl-stack-demos `harness/serdes-events/`.

### Reference events and partial documents (`serdes-protocol` 0.6.0, serdes-protocol#47, #48)

```lisp
(serdes:map-events fn source :format f :aliases :reference) ; + :anchor / :reference events
(serdes:decode source :format f :partial t)          ; → (values value incomplete)
(serdes:decode-octets octets :format f :partial t)   ; same
(serdes:with-event-parser (p source :format f :partial t) …)
(serdes:event-parser-incomplete p)                   ; after EOF: the closed condition or NIL
(serdes:close-document &optional condition)          ; restart function, as CL:CONTINUE
```

- `:aliases` is `:replay` (default, the 0.5.0 events) or `:reference`; anything else is a `type-error`. `:anchor` (value: the name) comes right before the node it names; `:reference` (the name) stands where a whole node would. Latest anchor of that name wins; anchors reset per root. The façade passes the events through untouched.
- `:aliases :reference` and `:partial t` reach `backend-make-event-parser` only when asked; its lambda list is unchanged. A backend that supports them adds the keys to its method; one that does not fails with an unknown-keyword `program-error`.
- `serdes-parse-error` (position 0-based, line 1-based, column 0-based) → `serdes-syntax-error` (`eof-p`), both `serdes-decode-error`s, so `decode` passes them untranslated.
- A parser that signals a `serdes-syntax-error` and has begun a value offers `close-document`, associated with the condition: it returns what was read, open strings and collections closed at the cut. Never offered for limits, duplicates, unknown aliases, or a cut before any value.
- `decode :partial t` is a `handler-bind` over that restart, no backend key; a backend without it fails as strict. One knob: closes at end of input and at the first syntax error.
- `:partial t` event parsers emit the end events of the open collections, then EOF; the events are those of the partial `decode` value.
- Format sides: json-protocol#93, yaml-protocol#63, #64. Brief with prior art: serdes-protocol `docs/refs-partial.md`. Demo: cl-stack-demos `harness/serdes-partial/`.

### JSON partial documents (`json-protocol` 0.16.0, `json-backend-jzon` 0.13.0, json-protocol#93)

```lisp
(json:decode "{\"a\": [1, 2" :partial t)   ; → {"a": [1, 2]}, #<json-syntax-error … end of input>
(json:decode-octets octets :partial t)       ; same; UTF-8 cut at the end = truncation
(json:close-json-text source)                ; → (values closed-text incomplete)
```

- `json-syntax-error` = `json-parse-error` + `serdes-syntax-error`; cause = the backend's condition. Every backend (jzon, yason) signals it for malformed text.
- Closing is one first-party grammar pass in `decode`, before the backend (jzon cannot resume; yason accepted `-`, `[1,]`, `2.`). No recursion; it also enforces the source limits.
- Rules: strings kept as read; trailing comma, key without value, cut escape, half literal, number not complete in the grammar dropped; cut at the first rejected character.
- jzon event parser: `:aliases` (no effect) and `:partial t` (reads the whole source).
- Brief: json-protocol `docs/refs-partial.md`. Demo: cl-stack-demos `harness/json-partial/`.

### YAML reference events and partial documents (`yaml-protocol` 0.12.0, yaml-protocol#63, #64)

```lisp
(serdes:map-events fn "&a [*a]" :format :yaml :aliases :reference)
;; (:anchor "a") (:begin-array nil) (:reference "a") (:end-array nil)
(yaml-protocol:decode "a: [1, 2" :partial t)   ; → typed, raw, #<yaml-syntax-error>
(yaml-protocol:decode-all text :partial t)      ; → docs, raws, incomplete
(handler-bind ((yaml-protocol:yaml-syntax-error #'serdes:close-document))
  (yaml-protocol:decode "[1, 2"))               ; → #(1 2)
```

- `:aliases :reference`: `(:anchor name)` before every anchored node, `(:reference name)` at each alias, a recursive one too. Latest anchor wins; anchors per document.
- Keys stay `:object-key` strings: key anchors not announced, aliases to them replayed. `<<` merges stay expanded.
- Rebuilding from the events (name table, same object at each reference) gives what `decode` gives, cycles included.
- `yaml-syntax-error` = `yaml-parse-error` + `json-syntax-error` (so `serdes-syntax-error`, shared position readers, `eof-p`). An undefined tag handle is a plain `yaml-parse-error`.
- Closing follows YAML rules: `{a: 1, b` → `{a: 1, b: null}`, `[tru` → `["tru"]`, cut escape dropped, complete documents kept. Nothing began (`]`): no restart. Unknown aliases, duplicates, tags, limits never close.
- `:partial t` adds a third value INCOMPLETE to `decode` / `decode-all` / `decode-octets`; the event parser takes it with `:aliases` too.
- Brief: yaml-protocol `docs/refs-partial.md`. Demo: cl-stack-demos `harness/serdes-events/` (sections 5, 6).

### SEXP implementor (sketch)

```lisp
(defclass sexp-serdes-backend (serdes:serdes-backend) ())
;; prin1/read policies + character Gray streams + stream-*-value
(serdes:register-format :sexp …)
```

### SEXP safe read (`sexp-protocol` 0.4.0, serdes-protocol#10; 0.5.0 #20; 0.7.0 #37, #38)

Plain `:sexp` decode is `read` with `*read-eval*` NIL. That is fine for trusted text only: `pkg::x` interns, `#S(...)` runs constructors, `#+`/`#-` consult `*features*`, other dispatch macros run reader code. The safe mode is for untrusted text (settings files, policies, request bodies).

```lisp
(sexp-protocol:safe-read-sexp source &key symbols (unknown-symbol :string) (max-depth 1000)
                                     (max-digits 10000) (eof-error-p t) eof-value)
  ;; => one datum
(sexp-protocol:make-sexp-backend &key safe symbols unknown-symbol max-depth max-digits)
(sexp-protocol:use-sexp-backend &key safe symbols unknown-symbol max-depth max-digits)
(serdes:backend-decode backend source &key safe symbols unknown-symbol max-depth max-digits)
  ;; keys given here override the backend's
```

**Locked decisions**

| Topic | Decision |
|-------|----------|
| Reader | Built on **Eclector** (cl-stack-systems import `eclector`), with a client that never interns and never evaluates. No hand-written reader. |
| Source | A string, an octet vector (UTF-8) or a character input stream. From a stream it reads one datum and leaves the stream right after it. |
| Data that reads as usual | Integers, ratios, floats, strings, characters (`#\a`, `#\Space`), proper and dotted lists, `'x` as `(quote x)`, vectors `#(...)`, bit vectors `#*`, radix `#x #b #o #nR`, comments `;` and `#\| \|#`. |
| `T`, `NIL`, `()` | Always `T` and `NIL`. |
| Symbols | Never interned, in any package. A token is compared, after standard case conversion, with the `:symbols` allowlist (a list of symbols): a keyword token (`:foo`) matches only a keyword entry of that name; an unqualified token (`foo`) matches only a non-keyword entry of that name (first in the list wins). A match reads as that symbol. |
| Unknown symbols | `:unknown-symbol :string` (default): the token reads as a string, its name as the standard reader would make it (`foo` and `:foo` → `"FOO"`, `\|Foo\|` → `"Foo"`). `:error`: `sexp-unsafe-syntax`, reason `:unknown-symbol`. A function (0.5.0, serdes-protocol#20): called as `(funcall f name keywordp)` with the converted name and `t` for `:foo`; its value is the datum (`(lambda (n k) (declare (ignore k)) (string-downcase n))` reads `plan-mode` as `"plan-mode"` and leaves the string `"MyPolicy"` alone). An error in it is a `serdes-decode-error`. Same key on the backend. |
| Refused | `sexp-unsafe-syntax` with a reason: `pkg:x` / `pkg::x` (package existing or not) `:qualified-symbol`; `#.` `:read-eval`; `#S` `:structure`; `#+` / `#-` `:feature-expression`; `#:` `:uninterned-symbol`; `#n=` / `#n#` `:label`; any other dispatch macro (`#'`, `#P`, `#C`, `#A`, …) and backquote / comma `:dispatch-macro`; lists or vectors nested deeper than `:max-depth` `:depth`. Nothing is evaluated and no constructor runs before the condition is signalled. |
| Depth | The number of enclosing open lists, vectors and `'` quotes (so `'(1)` needs 2). `:max-depth 3` accepts `(((1)))` and refuses `((((1))))`. Checked when a list opens, so deep input never exhausts the stack. |
| Condition | `sexp-protocol:sexp-unsafe-syntax`, a subclass of `serdes-decode-error`, so `decode` passes it through untranslated. Reader: `sexp-unsafe-syntax-reason` (a keyword above). |
| Restart | `use-value` (associated with the condition) for every reason except `:depth` and `:numeric-argument`: the value takes the place of the refused datum (the token, or the whole `#S(...)`, `#.(...)`, `#+f x` form) and reading goes on. |
| Other bad input | Empty input, end of file inside a datum, an unbalanced `)`, a malformed token: `serdes-decode-error`. `safe-read-sexp` signals no other error class. |
| Backend | `(make-sexp-backend :safe t)` decodes through the safe reader, then converts as the plain backend does (`(:object ...)` → hash table). Its allowlist is `:symbols` plus `:object :null :true :false`, so its own `encode` output decodes. Encode is unchanged. Since 0.6.0 (serdes-protocol#34) `:safe t` is the default and the backend registered at load is safe; `(make-sexp-backend :safe nil)` is the plain reader, for trusted text only. Loading `sexp-protocol` registers `:sexp` and selects nothing; `(use-sexp-backend)` selects it. |
| Float exponents | 0.6.0 (serdes-protocol#32): an exponent past 1000 (`1e1000000000`) is `sexp-unsafe-syntax`, reason `:exponent`, before any arithmetic. |
| Linear cost | 0.7.0 (serdes-protocol#38): no input costs more than linear time or memory. A `#(` / `#*` length prefix must equal the element count (`#2(1 2)` reads; `#3000000(0)` is `:vector-length`, before any allocation past the elements read). A number token or `#b` / `#o` / `#x` / `#r` digits past `:max-digits` (default 10000) are `:digits`; a `#` numeric argument past it is `:numeric-argument` (no `use-value`). Escaped tokens (`\|123\|`) are symbols and not counted. A character stream has no total cap yet (serdes-protocol#40): the caller frames it. |
| End of input | 0.7.0 (serdes-protocol#37): `:eof-error-p nil` returns `:eof-value` when only whitespace and comments (`;`, `#\| \|#`) are left, as `cl:read`. Input that ends inside a datum still signals `serdes-decode-error`, its cause an `end-of-file`. |
| Lists | 0.6.0 (serdes-protocol#33): plists are lists, as in JSON. Hash tables and alists encode as `(:object …)`; only `(:object …)` decodes to a hash table. |

### Conditions

```text
serdes-error
├── serdes-encode-error
├── serdes-decode-error
│   └── serdes-parse-error        position line column (0.6.0)
│       └── serdes-syntax-error   eof-p; close-document restart
└── serdes-unsupported-format
```

The JSON implementor may wrap and resignal `json-error` as `serdes-*-error`, or let both be visible. Prefer **wrap with cause**, for log and http callers that only handle serdes.

---

## Consumers

```text
log-protocol     → serdes:encode event :format :json|:sexp
                   (asdf depends on serdes-protocol; app loads json-protocol and/or sexp)
cl-stack-http    → migrate :json / :sexp onto serdes (optional follow-on)
```

---

## Future implementors (explicitly in scope later)

These follow the same contract as json and sexp: **implement** serdes, don’t wrap it.

| Format | Notes |
|--------|-------|
| **YAML** | **Shipped**: [`yaml-protocol`](https://github.com/egao1980/yaml-protocol) **0.2.1** (own repo; same Lisp mapping as [`json-protocol`](json-protocol.md)); serdes `:yaml` |
| **CSV** | **Shipped**: [`csv-protocol`](csv-protocol.md) OCI **0.1.0**; dialects; row streams; events |
| **XML** | **Shipped**: [`xml-protocol`](xml-protocol.md) **0.1.0** + `xml-backend-native` (Infoset + events + writer) |
| **Protobuf** | **Shipped**: [`protobuf-protocol`](protobuf.md) **0.2.0** + `protobuf-backend-cl-protobufs` **0.2.0**; octets + proto3 JSON / WKT |
| **Apache Arrow** | **Shipped**: [`arrow-protocol`](arrow.md) (`stack-arrow`) native IPC + Parquet subset; serdes `:arrow` / `:parquet`. Flight / C Data Interface later. |
| **MIME** | **Shipped**: [`mime-protocol`](mime-protocol.md) **0.1.5**; serdes `:mime` / `:multipart` |
| **CBOR** | **Shipped**: [`cbor-protocol`](cbor-protocol.md) **0.1.0**; serdes `:cbor` |
| **MessagePack** | **Shipped**: [`messagepack-protocol`](messagepack-protocol.md) **0.1.0**; serdes `:messagepack` / `:msgpack` |
| **Avro** | **Shipped**: [`avro-protocol`](avro-protocol.md) **0.1.2** + `schema-protocol-avro`; serdes `:avro` |
| **Encodings** | **Shipped**: [`encoding-protocol`](encoding-protocol.md) **0.2.0**; `/serdes` registers RFC 4648 / QP / RLE |
| EDN / Cap’n Proto | Only if there is demand. Same registration pattern |

There is no second streaming façade. Arrow and protobuf **specialize** the wave-1 Gray GFs.

## Non-goals (wave-1)

- Replacing json-protocol’s public API  
- Shipping EDN / Cap’n Proto implementors (CSV / XML / Arrow / protobuf / MIME / CBOR / MessagePack / Avro have their own briefs)  
- Building a full in-memory DOM for huge files (use events / JSONL for those)  
- cl-store object graphs  
- Config TOML as a serdes format (stays [`cl-stack-config`](config.md))  

---

## Implementation tasks

- [x] Brief lock: [#132](https://github.com/egao1980/cl-stack/issues/132)
- [x] `serdes-protocol` whole-value + format registry + Gray streams: [#133](https://github.com/egao1980/cl-stack/issues/133) ([repo](https://github.com/egao1980/serdes-protocol) **0.2.2**)
- [x] media-type / binary registry (`format-media-type` / `find-format-for-media-type`)
- [x] **MIME / CBOR / MessagePack / Avro implementors**: **0.1.0**
- [x] **encoding-protocol**: **0.1.2** (`/serdes` RFC 4648 / QP / RLE)
- [x] **JSONL helpers** + **event-parser GFs**: `map-jsonl` / `do-jsonl` / `stream-*-value`
- [x] **`json-protocol` hard-depends / implements serdes** (value + JSONL): **0.2.0**
- [x] **YAML implementor**: `yaml-protocol` **0.1.0** (serdes `:yaml`)
- [x] **json event/pull parser** (jzon `parse-next`): [#138](https://github.com/egao1980/cl-stack/issues/138)
- [x] SEXP implementor (whole-value + line streams): `sexp-protocol` **0.2.0**
- [x] **CSV implementor**: `csv-protocol` **0.1.0** (`:csv` / `:tsv`)
- [x] **XML implementor**: `xml-protocol` **0.1.0** + `xml-backend-native` (Infoset + events + writer)
- [x] **Protobuf implementor**: `protobuf-protocol` **0.2.0** + `protobuf-backend-cl-protobufs` **0.2.0**
- [x] Wire `log-protocol` structured layouts: [#124](https://github.com/egao1980/cl-stack/issues/124)
