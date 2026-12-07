# schema-protocol (P2)

**Current (2026-12-07):** `schema-protocol` **0.2.3**, `schema-protocol-json` **0.5.0**.  
**Status:** wave-1 **shipped** — CLOS interchange models (`defschema` / `defenum` / `:tag` unions). JSON Schema emit/parse is a **format implementor**, not this package. Cookbook: [schema.md](../cookbooks/schema.md)

Python Pydantic is the **feature checklist**. It is **not** the API.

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

**Not** [`sql-orm`](sql.md) `defmodel` (persistence). **Not** [`cl-stack-config`](config.md) (env/TOML settings). Use `defschema` for API / RPC / tool payloads.

Conventions: [API.md](../API.md). Used by [ag-ui.md](ag-ui.md), [llm.md](llm.md), [mcp.md](mcp.md).

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | `schema-class` metaclass + `defschema`. Lisp type specifiers on slots. |
| **Null** | JSON null = `:null` (same as `json-protocol`). Lisp `nil` is JSON **false**. |
| **Coercion** | Opt-in (`:coerce t`) + `coerce-field` methods. |
| **Extras** | `:extra :forbid` (default) / `:ignore` / `:allow` (bag in `schema-extras`). **Inherited** (`nil` → parent). |
| **Key style** | `:key-style :downcase` (default) / `:kebab` / `:snake` / `:camel` / `:preserve`. **Not inherited** — omit → `:downcase`. |
| **Unions** | CLOS subclasses + `:tag` slot. Not a parallel tagged-union DSL. |
| **Enums** | `defenum` with proto-style aliases (name / `TYPE_MEMBER` / number / `allow_alias`). |
| **Pattern** | Function designator, not a regex string. |
| **Schema documents** | `emit-schema` / `parse-schema` + `register-schema-format` (same shape as serdes). Default `*schema-format*` is `:json`. Unknown format → `schema-unknown-format`. |
| **JSON Schema** | [`schema-protocol-json`](https://github.com/egao1980/schema-protocol-json) **0.5.0** — `:json` backend. `json-schema` wraps `(emit-schema … :format :json)`. Also a full instance validator (drafts 2020-12 … 04); see [JSON Schema validation](#json-schema-validation). |
| **XSD** | [`schema-protocol-xsd`](https://github.com/egao1980/schema-protocol-xsd) **0.1.4** — `:xsd` backend; trees are `xml-protocol` `xml-element`; `decode-validating` = decode then `validate-instance`. 1.0 default, `:version :1.1` for alternatives / openContent / assert. Closed XPath subset. |
| **Arrow** | [`schema-protocol-arrow`](https://github.com/egao1980/schema-protocol-arrow) **0.1.2** — `:arrow` backend (emit + parse from `arrow-schema` / IPC / Parquet). Bytes stay in [`arrow-protocol`](arrow.md). |
| **Avro** | [`schema-protocol-avro`](https://github.com/egao1980/avro-protocol) **0.1.2** — `:avro` backend (`defschema` ↔ Avro JSON tree). Binary codec is [`avro-protocol`](avro-protocol.md) (`avro-protocol:parse-schema` is the writer schema, not this). |
| **Wire** | Default parse/dump speak hash-tables / plists / alists. `parse`/`dump` `:format` goes through `serdes-protocol` when loaded (instance values). Distinct from `emit-schema`/`parse-schema` `:format`. |
| **Restarts** | Per field, while that field is being parsed: `use-value`, `skip-field`, `use-default`. `schema-fail` signals immediately (restart still live). `schema-issue` collects; `%raise-issues` fires after. |

---

## Repos

| Layer | Repo | OCI |
|-------|------|-----|
| Protocol (`stack-schema`) | [`schema-protocol`](https://github.com/egao1980/schema-protocol) | **0.2.2** |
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
(defgeneric parse (schema source &key coerce extra format))   ; instance values
(defgeneric dump (object &key as include-computed format))
(defun emit-schema (schema &key format …))     ; schema document
(defun parse-schema (source &key format …))    ; document → schema-class
(defgeneric json-schema (schema &key draft))   ; (emit-schema schema :format :json)
(defgeneric xsd-schema (schema &key version))
(defgeneric arrow-schema (schema &key))
(defgeneric avro-schema (schema &key))
(defgeneric validate-object (object))
(defgeneric validate-field (schema-name slot-name value))
(defgeneric coerce-field (schema-name slot-name value))
(defun schema-issue (path message &key value slot))   ; collect
(defun schema-fail (path message &key value slot))    ; signal now
```

Conditions: `schema-error` → `schema-validation-error` (`schema-validation-error-issues`), `schema-unknown`, `schema-unknown-format`.

---

## Non-goals (0.1.0)

- Pydantic `model_validate` / decorator API
- Implicit coercion default
- Settings/env overlay
- ORM / tables
- ~~Full JSON Schema meta-schema / remote `$ref`~~: done in `schema-protocol-json` 0.2.0–0.5.0 (below)

## JSON Schema validation

`schema-protocol-json` validates JSON instances against JSON Schema documents. The fisxoj/json-schema route is dropped.

- **Drafts:** 2020-12 (default), 2019-09, draft-07, draft-06, draft-04, picked by `$schema`. `$vocabulary`, `$dynamicRef` / `$recursiveRef`, `unevaluated*`, `$id` / `$anchor`, bundled documents. The meta-schemas ship with the package, so nothing is fetched.
- **API:** `compile-validator` once, then `valid-instance-p`, `evaluate-instance` (`:flag` / `:basic` / `:detailed` output) or `validate-instance` (signals `json-schema-validation-error`, a `schema-validation-error`).
- **Refs:** registry chain (per call → `*schema-registry*` → meta-schemas). Remote refs are offline by default. `schema-protocol-json/http` adds `make-http-resolver` over http-protocol, with a host allow-list and a size cap.
- **Untrusted input:** `json-schema-ref-cycle`, `json-schema-limit-error` (depth 512), `json-schema-regex-error`; restarts `use-value` / `register-schema` / `continue`.
- **Regex:** ECMA-262 → cl-ppcre translation; `\p{…}` through unicode-protocol.
- **format:** annotation by default. With `:format-assertion t`, `schema-protocol-json/formats` checks through datetime-protocol, ip-protocol, cl-stack-idna, mail-protocol, quri and json-patch. The gaps are filed in those libraries (datetime-protocol#19, ip-protocol#5, mail-protocol#25, cl-stack-idna#6, cl-stack#672).
- **Compile to CLOS:** keywords a schema-class cannot hold (`oneOf`, `not`, `allOf`, `if`, `multipleOf`, `uniqueItems`, …) run through the validator after `parse`. `pattern` maps to `:pattern`. Emit is valid against each draft's meta-schema.
- **Compliance:** JSON-Schema-Test-Suite `e2a68a15`, required tests 100% on every draft, no skips (1319 / 1292 / 972 / 878 / 672). A Node check compares against @hyperjump/json-schema and ajv: every difference is listed in a gold file, and ours matches the suite in each. Speed: about 0.5 µs per validation on SBCL. ajv's generated code takes 0.06 µs, the hyperjump interpreter 1.06 µs.

```lisp
(let ((v (stack-schema-json:compile-validator
          (json-protocol:decode "{\"type\":\"object\",\"required\":[\"id\"]}"))))
  (stack-schema-json:valid-instance-p v (json-protocol:decode "{\"id\":1}"))   ; => T
  (stack-schema-json:evaluate-instance v (make-hash-table :test #'equal) :output :basic))
```
