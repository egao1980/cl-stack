# json-protocol (wave-2 data)

**Issues:** [#91](https://github.com/egao1980/cl-stack/issues/91) · [#96](https://github.com/egao1980/cl-stack/issues/96) · [#97](https://github.com/egao1980/cl-stack/issues/97)  
**Current** `json-protocol`, `json-backend-jzon` and `json-backend-yason` are at **0.6.0**.
[`yaml-protocol`](https://github.com/egao1980/yaml-protocol) is a **separate repo** that **extends** JSON (`yaml-backend` ⊆ `json-backend`). YAML is emitted in **block** style by default, and `:style :json` is optional. JSON backends are optional for YAML. The cookbook is [json.md](../cookbooks/json.md). `cl-stack-http` **0.1.11** uses jzon through the protocol.

`json-protocol` is the CLOS contract for encoding and decoding JSON (RFC 8259). Applications get one interface, and the backends are swappable. YAML is `yaml-protocol`. XML is [`xml-protocol`](xml-protocol.md). CSV is [`csv-protocol`](csv-protocol.md).

**Serdes:** `json-protocol` **implements** [`serdes-protocol`](serdes.md) for `:format :json`. It depends on the serdes interface and registers methods itself; there is no separate serdes-backend-json wrapping it. A follow-on bump comes when serdes ships (#133).

Conventions are in [API.md](../API.md). Pins: [pins.md](../pins.md). The gap row is in [STDLIB-GAP.md](../STDLIB-GAP.md) (JSON / CSV / XML → protocol and pin).

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **DX target** | The shape of Python `json` / httpx `r.json()` | `encode` / `decode`. The cookbooks teach one API |
| **Default pin (backend A)** | **[com.inuoe.jzon](https://github.com/Zulu-Inuoe/jzon)** (ASDF `com.inuoe.jzon`), OCI `1.1.4.1` through [`cl-stack-systems`](https://github.com/egao1980/cl-stack-systems): fork [`egao1980/jzon`](https://github.com/egao1980/jzon) branch `cl-stack` = v1.1.4 + surrogate pair fix ([json-protocol#37](https://github.com/egao1980/json-protocol/issues/37)); back to upstream once it takes the fix | It puts RFC 8259 first, is MIT, takes its options at the call site (no ambient specials), has parse depth limits, and scores well on JSONTestSuite and in reviews |
| **Alternate (backend B)** | **[yason](https://github.com/phmarek/yason)** | Already wired into [`cl-stack-http`](https://github.com/egao1980/cl-stack-http). Kept as an escape hatch and a migration path |
| **Not default** | **jonathan** | Fast on tiny payloads, but weak on large JSON and with a safety-0 history. Unsuitable as the stack default |
| **Also considered** | **shasht** | A strong modern contender (symmetry). Revisit it if the jzon pin causes friction. It is not a second default for wave-2 |
| **Object type** | **hash-table**, with **string** keys | Matches the jzon defaults and the current `cl-stack-http` decode (`:object-as :hash-table`) |
| **Array type** | **vector** | The protocol normalizes. Backends map lists↔vectors as needed |
| **`null`** | The keyword **`:null`** | Distinct from `nil` / false. Backends map to and from the library's native null |
| **`false` / `true`** | **`nil` / `t`** | JSON boolean false ≠ the empty list. Encoders must not emit `null` for boolean false |
| **Numbers** | CL reals; prefer **double-float** for JSON floats | Set `*read-default-float-format*` to `double-float` in the backend's decode path where relevant |
| **Symbols on encode** | As object keys, the symbol name is **downcased**. As values, they are an error unless the backend documents a coercion | Avoids silent keyword/`null` mistakes |
| **Streaming** | Through [`serdes-protocol`](serdes.md): **JSONL** (`stream-*-value` / `map-jsonl`) and **event/pull** parsing (`parse-next-event`, aligned with jzon) for large files | Whole-value calls remain the default. Streaming is a first-class feature |
| **Errors** | Conditions (the `json-error` tree), not bare `error` | Parse / encode / type / limit |
| **HTTP integration** | The protocol owns the codecs. `http-protocol` `*json-encoder*` / `*json-decoder*` bind to them | `cl-stack-http` moves off direct yason calls |

A backend is selected with ASDF and `*json-backend*` (no plugin registry), the same as in http/event.

---

## Bakeoff scorecard (#96)

Each library is scored from **1** (poor) to **5** (excellent) against what cl-stack needs. Sources: the [Sabra Crolleton JSON review](https://sabracrolleton.github.io/json-review) (2023-05), the jzon README and JSONTestSuite notes, and use in the stack.

| Criterion | yason | jzon | jonathan | shasht |
|-----------|-------|------|----------|--------|
| RFC 8259 / test-suite posture | **4** | **5** | **2** | **5** |
| null / false / nil distinction | **3** (tunable) | **5** | **3** | **5** |
| Safety (depth limits, hostile input) | **3** | **5** | **1** | **4** |
| Call-site purity (no ambient specials) | **2** | **5** | **2** | **3** |
| Perf (typical API JSON) | **3** | **4** | **3**† | **4** |
| License | BSD | **MIT** | MIT | MIT |
| Already in stack | **5** (`cl-stack-http`) | **2** | **1** | **1** |
| Maintenance / liveliness | **3** | **4** | **2** | **4** |
| **Wave-2 role** | **Alternate (B)** | **Default (A)** | reject | watchlist |

† jonathan is excellent on &lt;~200 B and collapses on large documents. That disqualifies it as the default.

**Verdict:** default pin = **jzon**. Keep **yason** as backend B so `cl-stack-http` can switch via protocol without a big-bang rewrite. Do **not** pin jonathan.

---

## Repo layout (locked)

| Layer | Repo |
|-------|------|
| Protocol + shared tests | `egao1980/json-protocol` |
| Default backend A | `egao1980/json-backend-jzon` (or colocated as `json-protocol/jzon` **only if** publishing stays simple; prefer a separate repo, matching event/http) |
| Alternate backend B | `egao1980/json-backend-yason` (thin; may start inside `json-protocol` as a secondary system) |

Prefer **separate repos per layer** (the event/http precedent) once A ships. The wave-2 MVP may ship the `json-protocol` and `json-backend-jzon` systems in one repo with two ASDF systems if that speeds up `#97`. Split them before the metapackage pin if CI or publishing becomes painful.

---

## Protocol surface

The package nickname is `stack-json` (system `json-protocol`). It is not `json`, because that clashes with other libraries.

### Value mapping (normative)

| JSON | Lisp (decode) | Encode accepts |
|------|---------------|----------------|
| object | hash-table (test `equal`), string keys | hash-table; alist of string/symbol keys |
| array | vector | vector or proper list |
| string | string | string |
| number | integer or float | integer / float / ratio (ratio → float) |
| `true` | `t` | `t` |
| `false` | `nil` | `nil` **as boolean** (see below) |
| `null` | `:null` | `:null` |

**Deterministic encoding (normative, every backend and implementation; json-protocol 0.2.2+, egao1980/json-protocol#23):** the same value always encodes to the same bytes, for content hashes and ids, LLM prompt-cache prefixes (tool schemas, request bodies) and golden / demo outputs.

- **Ordered inputs:** an **alist** encodes as an object with its members **in alist order**, nested alists included. Keys: strings as is, symbols downcased. On a **duplicate key the first occurrence wins** (`assoc` semantics). Backends must not route alists through a hash-table.
- **Unordered inputs:** a **hash-table** encodes with its keys **sorted by `string<`** on the key strings, never in `maphash` order. Keys that name the same member (`:a` and `"a"`) signal `json-encode-error`.
- A **plist** is a list, so it encodes as an array, not an object.
- Output is **compact** (no whitespace between tokens).
- Conformance: `json-protocol/tests` `conformance-test.lisp` runs the same exact-string cases on every backend.

**Values outside the mapping (json-protocol 0.14.0, egao1980/json-protocol#83):** every writer (jzon, yason, `:style :python`) writes any other value as its `json-value`, a generic in the protocol. The defaults are what jzon wrote:

| Value | Written as |
|-------|------------|
| `cl:null` | `null` |
| other symbol | its name, case kept, package dropped (`:foo` → `"FOO"`) |
| character | one-character string |
| pathname | native namestring |
| array of rank 0 or ≥ 2 | nested arrays |
| structure, standard object | object of its bound slots, `closer-mop:class-slots` order; name downcased unless it has a lower-case letter; NIL by slot type: `boolean` → `false`, `list` → `[]`, else `null` |
| complex number | `json-complex-value` (0.15.0, egao1980/json-protocol#89): no default method; until a caller defines one, `json-unsupported-value-error`, restart `use-value` |
| anything else (dotted list, function) | `json-unsupported-value-error`, restart `use-value` |

```lisp
(defmethod stack-json:json-value ((m money))
  `(("amount" . ,(money-text m)) ("currency" . ,(money-currency m))))
```

JSON has no form for a complex number, so the protocol picks none: a caller defines it, and every writer then writes the same bytes.

```lisp
(defmethod stack-json:json-complex-value ((n complex))
  (vector (realpart n) (imagpart n)))   ; #c(3 -4) -> [3,-4]
```

A method's result may again be outside the mapping. An object that contains itself signals `json-circular-value-error`. Backends write through `with-json-value` / `call-with-json-value`. Demo: [harness/json](https://github.com/egao1980/cl-stack-demos/tree/main/harness/json).

**Boolean false vs empty:** encoding `(encode nil)` is **ambiguous** in CL. The locked rule:

- `(encode nil :false-nil t)` or dedicated `(encode-false)` — **prefer** keyword arg on encode: `:null-nil` default **nil** meaning `nil` → JSON `false`; pass `:null` for JSON null.
- Decoding never maps `null` → `nil`.

### Duplicate object names

```lisp
(stack-json:decode text :duplicate-keys :error)
(let ((stack-json:*json-duplicate-keys* :first))
  (stack-json:decode-octets bytes))
```

Use `:first` or `:last` to select a value. With `:error`, repeated names
signal `json-parse-error` with the name in `json-error-message`. Comparison
is case sensitive and uses decoded names within each object. The default
`:backend` preserves existing behavior. Jzon keeps the last value and
Yason rejects duplicates. An explicit keyword overrides a dynamic binding.

The [demo](https://github.com/egao1980/cl-stack-demos/tree/main/harness/json)
runs the same document through both backends. Custom `backend-decode`
methods must accept `:duplicate-keys` or `&allow-other-keys`.

### Generics / functions

```lisp
;; Primary DX (functions or generics — impl choice in #97; keep call shape stable)
(json:encode value &key stream false-nil)   ; → string, or write to stream
(stack-json:decode source :duplicate-keys :error)                  ; source = string | octet-vector | stream
                                            ; → Lisp value per table above

;; Backend selection
(defvar *json-backend*)                     ; keyword or backend object
(defgeneric json:backend-encode (backend value &key stream false-nil))
(defgeneric stack-json:backend-decode (backend source &key max-string-length max-depth duplicate-keys))

;; Predicates / helpers
(json:null-p object)                        ; eq :null
(json:true-p object) (json:false-p object)  ; for decoded values
```

The UTF-8 helpers `encode-to-octets` and `decode-octets` use `encoding-protocol`.

### Conditions

```text
json-error
├── json-parse-error          ; malformed / truncated / depth
├── json-encode-error         ; unencodable Lisp value
└── json-limit-error          ; depth / size cap exceeded
```

Restarts: `use-value` where it is cheap. Otherwise signal and let callers handle it.

### Non-goals (this capability)

- JSON Schema / JSON Pointer / JSON Patch
- Automatic CLOS mop→JSON mapping (json-mop etc. belong to the app layer)
- CSV / XML
- Streaming parsers (P2)
- ICU / i18n

---

## Built-in backend (json-protocol 0.17.0)

[json-protocol#98](https://github.com/egao1980/json-protocol/issues/98), slice of [yaml-protocol#34](https://github.com/egao1980/yaml-protocol/issues/34). Brief: `json-protocol/docs/builtin-backend.md`.

| Point | Choice |
|-------|--------|
| **API** | `builtin-backend` (a `json-backend`), `make-builtin-backend`, `use-builtin-backend` (sets `*json-backend*`, installs the serdes hooks) |
| **Default** | `*json-backend*` NIL: `decode`, `decode-octets`, `encode`, `encode-to-octets` use the built-in backend and leave the variable NIL. Loading `json-backend-jzon` still selects jzon. serdes `:json` is registered when json-protocol loads (0.22.0) |
| **Where** | Inside the `json-protocol` system. No new system, no new dependency |
| **Limits** | `:max-depth` (512), `:max-number-length` (4300), `:max-string-length` (member names count) → `json-parse-limit-error`, through `decode` and `backend-decode` |
| **Duplicates** | `:first` / `:last` / `:error` through `store-member`; its own `:backend` policy is `:last` |
| **Reference** | jzon: same values (numbers `eql`), same text, same condition kinds. Floats are `double-float`, `-0` → `-0.0d0`, out of range (`1e400`, `1e-400`) → `json-parse-error`; written as jzon (`1.0e300`, `4.9e-324`). Malformed text → `json-syntax-error` with no cause |
| **Speed** | `decode` of a 3.6 MB document: 38 ms, jzon 83 ms (SBCL 2.6.11, arm64) |
| **Not covered** | The serdes event parser stays jzon's |
| **Dependency rule** | A protocol or library depends on `json-protocol` only and never names a backend system (cl-stack#1289). The application chooses the backend. Code must not read `*json-backend*` NIL as "no JSON": NIL is the built-in backend |

Demo: [`cl-stack-demos/harness/json-builtin`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/json-builtin).

## Several texts: decode-all (json-protocol 0.18.0)

[json-protocol#88](https://github.com/egao1980/json-protocol/issues/88), for [yaml-protocol#53](https://github.com/egao1980/yaml-protocol/issues/53) (yaml-test-suite `in.json` files). Brief: `json-protocol/docs/decode-all.md`.

| Point | Choice |
|-------|--------|
| **API** | `(decode-all source &key max-string-length max-depth max-number-length duplicate-keys)` → fresh simple-vector in source order, `#()` for a blank source. Sources as `decode`. No new generic function, no `:partial` |
| **Separators** | JSON whitespace or nothing: `{}[1]"a"` is three texts, `12` one number. Comma, BOM, record separator: syntax error |
| **Values** | Each element is what `decode` gives for that text on the same backend (built-in, jzon, yason; `*json-backend*` NIL stays NIL) |
| **Limits, duplicates** | Per text, as `decode` |
| **Errors** | `json-syntax-error`, position / line / column in the whole source, `eof-p` when cut inside a text; trailing garbage is an error; no `close-document` restart |
| **Not covered** | Lazy reader (`do-json-values`), RFC 7464, serdes `:json` input stream (one value per line) |

Demo: [`cl-stack-demos/harness/json`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/json) (`decode-all.lisp`).

## HTTP / stack integration

1. `json-protocol` and `json-backend-jzon` publish to GHCR and are added to `pins/stable.pins`.
2. `cl-stack-http` `encode-json` / `decode-json` become thin wrappers over `json:encode` / `json:decode` (default backend jzon).
3. `http-protocol` `*json-encoder*` / `*json-decoder*` are set from a json-protocol install hook (the same shape as today’s yason install).
4. Apps that need yason semantics load `json-backend-yason` and bind `*json-backend*`.

---

## Queries: json-path

[`json-path`](https://github.com/egao1980/json-path) **0.1.0** is RFC 9535 JSONPath over this mapping (json-protocol#33). Its own repo: json-patch maps null and false both to NIL, JSONPath must tell them apart. An algorithm, not a protocol: no backends.

```lisp
(json-path:query "$.store.book[?@.price < 10].title" doc)  ; values, document's own objects
(json-path:query-paths "$..book[?@.isbn]" doc)             ; ("$['store']['book'][2]" ...)
(json-path:query-nodes "$.store.bicycle.*" doc)            ; ((path . value) ...)
(json-path:compile-path "$..price")                        ; a json-path, reusable
```

- Full RFC 9535: segments, selectors, filters, the five functions (`length`, `count`, `match`, `search`, `value`). Well-typedness checked by `compile-path`.
- `match` / `search`: I-Regexp (RFC 9485) → cl-ppcre parse tree; `\p{…}` via unicode-protocol. Not an I-Regexp → LogicalFalse, no error.
- Objects in `json-members` order (hash tables by code point). Numbers by `=` / `<`.
- Errors: `json-path-syntax-error` (`json-path-error`) with the query and a 0-based position. No restarts.
- Tests: the JSONPath Compliance Test Suite (753 cases) plus API tests. Demo: [cl-stack-demos `harness/json-path`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/json-path).

---

## Implementation tasks

- [x] #96 Brief and bakeoff (this doc)
- [x] #97 Implement the protocol, the jzon backend and the GHCR pin (plus the yason alternate)

## Cookbook (follow-on)

A minimal slice goes into `docs/cookbooks/` once `#97` lands: encode an alist and POST it as JSON, then pass the `response` body to `json:decode`.
