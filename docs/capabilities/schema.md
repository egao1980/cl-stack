# schema-protocol (P2)

**Current (2026-12-07):** `schema-protocol` **0.2.3**, `schema-protocol-json` **0.5.0**.  
**Status:** wave-1 is **shipped**. It provides CLOS interchange models (`defschema`, `defenum`, `:tag` unions). Emitting and parsing JSON Schema is done by a **format implementor**, not by this package. Cookbook: [schema.md](../cookbooks/schema.md)

`schema-protocol` describes the shape of data that crosses a boundary, then parses, validates and dumps values of that shape. Python's Pydantic is the **feature checklist**. It is **not** the API.

```text
schema-protocol            ← metaclass + parse / validate / dump
                           ← emit-schema / parse-schema (:format :json/:xsd/:arrow/:avro)
schema-protocol-json       ← registers :json
schema-protocol-xsd        ← registers :xsd
schema-protocol-arrow      ← registers :arrow (emit + parse)
schema-protocol-avro       ← registers :avro
        │
serdes-protocol / json-protocol / xml-protocol / arrow-protocol / avro-protocol   ← instance bytes
```

This is **not** the [`sql-orm`](sql.md) `defmodel`, which is for persistence. It is **not** [`cl-stack-config`](config.md), which is for env and TOML settings. Use `defschema` for API, RPC and tool payloads.

Conventions: [API.md](../API.md). Used by [ag-ui.md](ag-ui.md), [llm.md](llm.md), [mcp.md](mcp.md).

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | The `schema-class` metaclass and `defschema`. Slots carry Lisp type specifiers. |
| **Null** | JSON null is `:null` (the same as in `json-protocol`). Lisp `nil` is JSON **false**, except in a `list` / `(list X)` slot, where it dumps as `[]` (0.4.0). |
| **NIL as absent** | Class option `(:nil-is-absent t)` (0.5.0, [#35](https://github.com/egao1980/schema-protocol/issues/35)), default off, **inherited** like `:extra`; `(:nil-is-absent nil)` turns it off. On: `nil` in an `:optional` slot is absent. `dump` leaves the key out (no `dump-field` call, so a list slot gives no `[]`), `validate` skips it, `parse` of `false` stores `nil`. `:null` and required slots are unchanged. Query with `schema-nil-is-absent-p`. |
| **One value** | `(validate-value type value &key coerce min-length max-length minimum maximum pattern format)` (0.6.0, [#31](https://github.com/egao1980/schema-protocol/issues/31)) checks one value as a slot of TYPE with those options would, with no schema class. Returns the parsed value (an instance for a schema type) or signals `schema-validation-error`; issue paths are relative to the value. Restart `use-value`. `value-valid-p` answers `t` / `nil`. An unknown TYPE signals `schema-unknown-type` (a `schema-error`). Demo: [schema-values](https://github.com/egao1980/cl-stack-demos/tree/main/harness/schema-values). |
| **Coercion** | Opt-in (`:coerce t`), with `coerce-field` methods. A vector for a `list` slot is taken without `:coerce` (0.4.1). |
| **Dump** | Type-directed, one `dump-field` call per written slot (0.4.0): `list` / `(list X)` slots dump as vectors (JSON arrays), other slots as before. `eql` methods give wire names; `call-next-method` is the default. |
| **Extras** | `:extra :forbid` (the default), `:ignore` or `:allow` (the bag is in `schema-extras`). **Inherited**: `nil` means take the parent's setting. |
| **Key style** | `:key-style :downcase` (the default), `:kebab`, `:snake`, `:camel` or `:preserve`. **Not inherited**: when omitted it is `:downcase`. |
| **Unions** | CLOS subclasses and a `:tag` slot. There is no parallel tagged-union DSL. |
| **Enums** | `defenum` with proto-style aliases (name / `TYPE_MEMBER` / number / `allow_alias`). |
| **Pattern** | A function designator, not a regex string. |
| **Schema documents** | `emit-schema` / `parse-schema` and `register-schema-format` (the same shape as serdes). The default `*schema-format*` is `:json`. An unknown format signals `schema-unknown-format`. |
| **JSON Schema** | [`schema-protocol-json`](https://github.com/egao1980/schema-protocol-json) **0.5.0** is the `:json` backend. `json-schema` wraps `(emit-schema … :format :json)`. It is also a full instance validator (drafts 2020-12 … 04). See [JSON Schema validation](#json-schema-validation). |
| **XSD** | [`schema-protocol-xsd`](https://github.com/egao1980/schema-protocol-xsd) **0.1.4** is the `:xsd` backend. Trees are `xml-protocol` `xml-element`s. `decode-validating` decodes and then calls `validate-instance`. 1.0 is the default, and `:version :1.1` adds alternatives, openContent and assert. It supports a closed XPath subset. |
| **Arrow** | [`schema-protocol-arrow`](https://github.com/egao1980/schema-protocol-arrow) **0.1.2** is the `:arrow` backend (emit, and parse from `arrow-schema`, IPC or Parquet). The bytes stay in [`arrow-protocol`](arrow.md). |
| **Avro** | [`schema-protocol-avro`](https://github.com/egao1980/avro-protocol) **0.1.2** is the `:avro` backend (`defschema` ↔ Avro JSON tree). The binary codec is [`avro-protocol`](avro-protocol.md). Its `avro-protocol:parse-schema` reads the writer schema and is a different function from this one. |
| **Wire** | By default, parse and dump speak hash-tables, plists and alists. The `:format` of `parse`/`dump` goes through `serdes-protocol` when it is loaded, and it concerns instance values. It is distinct from the `:format` of `emit-schema`/`parse-schema`. |
| **Restarts** | Per field, while that field is being parsed: `use-value`, `skip-field`, `use-default`. `schema-fail` signals immediately (the restart is still live). `schema-issue` collects, and `%raise-issues` fires afterwards. |

---

## Repos

| Layer | Repo | OCI |
|-------|------|-----|
| Protocol (`stack-schema`) | [`schema-protocol`](https://github.com/egao1980/schema-protocol) | **0.6.0** |
| JSON Schema (`stack-schema-json`) | [`schema-protocol-json`](https://github.com/egao1980/schema-protocol-json) | **0.5.0** |
| XSD (`stack-schema-xsd`) | [`schema-protocol-xsd`](https://github.com/egao1980/schema-protocol-xsd) | **0.1.4** |
| Arrow (`stack-schema-arrow`) | [`schema-protocol-arrow`](https://github.com/egao1980/schema-protocol-arrow) | **0.1.2** |
| Avro (`stack-schema-avro`) | [`schema-protocol-avro`](https://github.com/egao1980/avro-protocol) | **0.1.2** |

---

## Protocol surface

```lisp
(defgeneric schema-of (designator))
(defgeneric validate (schema value &key coerce extra format))
(defun validp (schema value &key coerce extra format))
(defun validate-value (type value &key coerce min-length max-length minimum maximum pattern format)) ; 0.6.0
(defun value-valid-p (type value &key …))             ; 0.6.0, same keys
(defgeneric parse (schema source &key coerce extra format))   ; instance values
(defgeneric dump (object &key as include-computed format))
(defun emit-schema (schema &key format …))     ; schema document
(defun parse-schema (source &key format …))    ; document → schema-class
(defgeneric json-schema (schema &key draft))   ; (emit-schema schema :format :json)
(defgeneric xsd-schema (schema &key version))
(defgeneric arrow-schema (schema &key))
(defgeneric avro-schema (schema &key))
(defgeneric validate-object (object))
(defgeneric validate-object-as (schema object))       ; 0.10.0, checks of the class the caller named
(defgeneric validate-field (schema-name slot-name value))
(defgeneric coerce-field (schema-name slot-name value))
(defgeneric dump-field (schema-name slot-name value))  ; 0.4.0, one call per dumped slot
(defun schema-nil-is-absent-p (schema))               ; 0.5.0, resolved (:nil-is-absent …)
(defun make-schema (name slots &key superclasses documentation
                    extra key-style tag annotations nil-is-absent)) ; 0.7.0, run-time class, no functions
(defun remove-schema (name))                          ; 0.7.0, T if NAME was a schema
(defun schema-issue (path message &key value slot))   ; collect
(defun schema-fail (path message &key value slot))    ; signal now
```

Conditions: `schema-error` → `schema-validation-error` (`schema-validation-error-issues`), `schema-unknown`, `schema-unknown-format`, `schema-unknown-type` (0.6.0, `schema-unknown-type-spec`). `schema-type-warning` (0.7.0, a `style-warning`; readers `-schema`, `-slot`, `-type`). `schema-field-invalid` (0.8.0, a plain condition; reader `schema-field-invalid-issue`).

### Run-time schemas and accessors (0.7.0, schema-protocol#32)

- `defschema` option `(:accessors nil)`: no default accessors; slot `:accessor nil` drops one. Slots may then use locked names (`cl:count`, `type`).
- `make-schema` takes `defschema` slot forms and defines no functions (`:accessor` / `:reader` / `:writer` → `schema-error`). NAME NIL: anonymous, not in `list-schemas`; pass the class to `parse` / `dump`.
- `remove-schema` drops the registry entry and the `find-class` name. Old instances keep working.
- Unknown slot type at definition → one `schema-type-warning` per slot. Forward references stay legal; `muffle-warning` keeps the class. SBCL, CCL and ABCL (0.8.0, #46) detect.
- `(remove-schema 'schema-object)` signals `schema-error` (0.8.0, #47).

```lisp
(let ((c (stack-schema:make-schema nil '((count integer) (type string :optional t)))))
  (stack-schema:dump (stack-schema:parse c '(:count 2))))  ; count, type: no accessors, no lock
```

### Field restarts (0.8.0, schema-protocol#43)

- `parse` signals `schema-field-invalid` (with `signal`) for each field issue: type mismatch, constraint, missing required field. The field's `use-value`, `skip-field`, `use-default` are active (`skip-field`, `use-default` exported).
- Taking one drops that field's issues. Declining: every issue goes into the one `schema-validation-error` after the last field, as before. `(or …)` alternatives do not signal.
- Demo: cl-stack-demos `harness/schema-dump`, section 6.

### Checks of the named class (0.10.0, schema-protocol#58)

- `(validate-object-as schema object)` runs once per object, right after `validate-object`, in `parse`, `validate` and `validate-value`. SCHEMA is the class object the caller named, or the slot / element type's for a nested value.
- For a tagged union that is the union, while OBJECT is an instance of a variant: a check of the union does not run for a variant parsed on its own. `validate-object` cannot tell the two apart.
- The default does nothing. Specialize on `(eql (find-class 'name))`, or on `schema-class` for a backend; report with `schema-issue`.
- `schema-protocol-json` 0.8.7 uses it for the keywords beside `oneOf` + `discriminator`.
- Demo: cl-stack-demos `harness/schema-union`.

---

## Non-goals (0.1.0)

- Pydantic `model_validate` / decorator API
- Implicit coercion default
- Settings/env overlay
- ORM / tables
- ~~Full JSON Schema meta-schema / remote `$ref`~~: done in `schema-protocol-json` 0.2.0–0.5.0 (below)

## JSON Schema validation

`schema-protocol-json` validates JSON instances against JSON Schema documents. The fisxoj/json-schema route is dropped.

- **Drafts:** 2020-12 (the default), 2019-09, draft-07, draft-06 and draft-04, picked by `$schema`. It supports `$vocabulary`, `$dynamicRef` / `$recursiveRef`, `unevaluated*`, `$id` / `$anchor` and bundled documents. The meta-schemas ship with the package, so nothing is fetched.
- **API:** call `compile-validator` once. Then use `valid-instance-p`, `evaluate-instance` (with `:flag`, `:basic` or `:detailed` output) or `validate-instance`. The last one signals `json-schema-validation-error`, which is a `schema-validation-error`.
- **Emitted definitions** (0.8.0, [schema-protocol-json#46](https://github.com/egao1980/schema-protocol-json/issues/46)): every class has its own key: its downcased name, or `package.name` (then `package.name-2`) when another class in the document has that name.
- **Refs:** references are looked up through a chain of registries (per call → `*schema-registry*` → meta-schemas). Remote refs are offline by default. `schema-protocol-json/http` adds `make-http-resolver` over http-protocol, with a host allow-list and a size cap.
- **Untrusted input:** the conditions are `json-schema-ref-cycle`, `json-schema-limit-error` (depth 512) and `json-schema-regex-error`. The restarts are `use-value`, `register-schema` and `continue`.
- **Regex:** ECMA-262 patterns are translated to cl-ppcre. `\p{…}` goes through unicode-protocol.
- **Unicode backend** (0.9.0, [schema-protocol-json#54](https://github.com/egao1980/schema-protocol-json/issues/54)): the library depends on `unicode-protocol` only; the application loads `cl-stack-unicode` or a `unicode-backend-*`. Without one, `\p{…}` patterns and non-ASCII or `xn--` host names signal `json-schema-unicode-unavailable` (restart `use-value`), never a silent answer.
- **format:** an annotation by default. With `:format-assertion t`, `schema-protocol-json/formats` checks through datetime-protocol, ip-protocol, cl-stack-idna, mail-protocol, quri and json-patch. The gaps are filed in those libraries (datetime-protocol#19, ip-protocol#5, mail-protocol#25, cl-stack#672; IDNA: schema-protocol-json#20, cl-stack-idna#7).
- **Compile to CLOS:** keywords that a schema-class cannot hold (`oneOf`, `not`, `allOf`, `if`, `multipleOf`, `uniqueItems`, …) run through the validator after `parse`. `pattern` maps to `:pattern`. The emitted schema is valid against each draft's meta-schema.
- **Compliance:** JSON-Schema-Test-Suite `e2a68a15`. The required tests pass 100% on every draft, with no skips (1319 / 1292 / 972 / 878 / 672). A Node check compares against @hyperjump/json-schema and ajv: every difference is listed in a gold file, and ours matches the suite in each. Speed: about 0.5 µs per validation on SBCL. ajv's generated code takes 0.06 µs, and the hyperjump interpreter takes 1.06 µs.

```lisp
(let ((v (stack-schema-json:compile-validator
          (json-protocol:decode "{\"type\":\"object\",\"required\":[\"id\"]}"))))
  (stack-schema-json:valid-instance-p v (json-protocol:decode "{\"id\":1}"))   ; => T
  (stack-schema-json:evaluate-instance v (make-hash-table :test #'equal) :output :basic))
```
