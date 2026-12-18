# wasm: WebAssembly modules, text, binary and an engine

**Epic:** [cl-stack#946](https://github.com/egao1980/cl-stack/issues/946). **3.0 features:** [wasm-protocol#4](https://github.com/egao1980/wasm-protocol/issues/4).
**Status:** slice 1 in progress ([wasm-protocol#1](https://github.com/egao1980/wasm-protocol/issues/1)). Nothing published yet.

A WebAssembly session behind [`repl-protocol`](repl.md), so `cl-stack-micro` can run a loop where the model's reply is annotated WAT. The engine is our own interpreter, in-process, with no native library and no helper process. A session saves as a standard `.wasm` file.

| Repo | What |
|------|------|
| [`wasm-protocol`](https://github.com/egao1980/wasm-protocol) | Module model, WAT reader and printer (comments kept), binary reader and writer, validator, engine generic functions. Package `wasm-protocol`, nickname `stack-wasm`. |
| `wasm-backend-lisp` | The interpreter: traps as conditions with restarts, frames, locals, stepping, fuel. |
| `repl-backend-wasm` | The `repl-protocol` backend on top of both. |

Slices are listed in the epic. Conventions: [API.md](../API.md). Errors: [conditions.md](conditions.md).

---

## Slice 1: module model, WAT reader and printer

Scope: the WebAssembly **2.0** core text format without SIMD, plus `.wast` scripts. Not here: binary format (slice 2), validation (slice 3), execution (slice 4).

### Surface

```lisp
;;; reading
(read-wat source) → wasm-module
  ;; SOURCE: string, character stream, octet vector (UTF-8) or pathname (read as octets).
  ;; "(module …)" or bare module fields (an implicit module); anything else is malformed.
(read-wat-input source &key module) → (values object kind)
  ;; kind :module → a wasm-module
  ;; kind :fields → list of fields, ids resolved as if appended to MODULE
  ;; kind :instructions → list of instructions (folded or flat), ids resolved against MODULE
(read-wast source) → list of wast-command

;;; printing
(write-wat object &key stream (style :folded)) → string when STREAM is NIL, else OBJECT
  ;; OBJECT: wasm-module, a field, an instruction, or a list of fields or instructions
  ;; STYLE: :folded or :flat

;;; equality used by the round trip
(wasm-equal a b) → boolean
```

Example:

```lisp
(defvar *m* (stack-wasm:read-wat "(module
  ;;@think 1
  (func $add (export \"add\") (param $a i32) (param $b i32) (result i32)
    (i32.add (local.get $a) (local.get $b))))"))

(stack-wasm:module-funcs *m*)                  ; → (#<func add>)
(stack-wasm:module-exports *m*)                ; → (#<wasm-export "add" :func 0>)
(stack-wasm:node-comments (first (stack-wasm:module-funcs *m*)))
                                               ; → (#<comment :line "@think 1">)
(stack-wasm:write-wat *m* :style :flat)        ; local.get $a / local.get $b / i32.add
(stack-wasm:wasm-equal *m* (stack-wasm:read-wat (stack-wasm:write-wat *m*)))  ; → T
```

### Model

CLOS classes with readers. Every field, every instruction and the module are `wasm-node`s. Names are strings without the `$`, or NIL.

| Class | Readers |
|-------|---------|
| `wasm-node` | `node-comments` (leading), `node-trailing-comments` |
| `comment` | `comment-kind` (`:line` / `:block`), `comment-text`; `make-comment` |
| `idx` | `idx-value` (integer), `idx-name` (string or NIL); `make-idx value &key name` |
| `val-type` | abstract. `num-type` (`num-type-kind`: `:i32 :i64 :f32 :f64`), `ref-type` (`ref-type-nullable`, `ref-type-heap-type`: `:func` / `:extern`). `make-val-type` takes `:i32 :i64 :f32 :f64 :funcref :externref` |
| `limits` | `limits-min`, `limits-max` (or NIL), `limits-address-type` (`:i32`) |
| `func-type` | `func-type-params` (list of `(name . val-type)`), `func-type-results` (list of val-types) |
| `type-use` | `type-use-index` (idx or NIL), `type-use-params`, `type-use-results` |
| `wasm-module` | `module-name`, `module-fields`; filtered in field order: `module-types`, `module-imports`, `module-funcs`, `module-tables`, `module-memories`, `module-globals`, `module-exports`, `module-start` (a `start` or NIL), `module-elems`, `module-datas`, `module-customs` |
| `type-def` | `type-def-name`, `type-def-type` (a `func-type`), `type-def-final` (T), `type-def-supertypes` (NIL) |
| `func` | `func-name`, `func-type-use`, `func-locals` (list of `(name . val-type)`), `func-body` |
| `table` | `table-name`, `table-limits`, `table-ref-type` |
| `memory` | `memory-name`, `memory-limits` |
| `global` | `global-name`, `global-val-type`, `global-mutable`, `global-init` |
| `wasm-import` | `import-module`, `import-name` (strings), `import-desc` (a `func` with no body, `table`, `memory` or `global` with no init), `import-kind` |
| `wasm-export` | `export-name`, `export-kind` (`:func :table :memory :global`), `export-index` (idx) |
| `start` | `start-func` (idx) |
| `element-segment` | `elem-name`, `elem-mode` (`:active :passive :declarative`), `elem-table` (idx or NIL), `elem-offset` (instructions or NIL), `elem-ref-type`, `elem-items` (list of instruction lists) |
| `data-segment` | `data-name`, `data-mode` (`:active :passive`), `data-memory` (idx or NIL), `data-offset`, `data-bytes` (octet vector) |
| `custom-section` | `custom-name`, `custom-bytes`, `custom-placement` (NIL or `(:before\|:after section)`) |
| `instruction` | `instruction-op`, `instruction-args`, `instruction-label`, `instruction-block-type` (a type-use), `instruction-body`, `instruction-else`, `instruction-else-trailing-comments` |
| `memarg` | `memarg-offset`, `memarg-align` (bytes; the natural alignment when not written), `memarg-memory` (idx) |
| `wast-command` | `wast-command-kind` (`:module :register :invoke :get :assert-return :assert-trap :assert-exhaustion :assert-malformed :assert-invalid :assert-unlinkable :assert-uninstantiable`), `wast-command-line`, `wast-command-module` (parsed text module or NIL), `wast-command-module-form` (`:text :binary :quote` or NIL), `wast-command-module-source` (octets of `binary` / `quote`), `wast-command-module-name` (the module's `$id`, or the one a `register` / action names), `wast-command-name` (the `register` name), `wast-command-action`, `wast-command-expected` (instructions), `wast-command-message` |
| `wast-action` | `wast-action-kind` (`:invoke` / `:get`), `wast-action-module` (name or NIL), `wast-action-name`, `wast-action-args` (instructions) |

`instruction-op` is the keyword whose name is the upcased spec mnemonic (`:i32.add`, `:br_table`, `:local.get`), taken from a fixed table. `instruction-args`:

| Op | Args |
|----|------|
| `i32.const`, `i64.const` | `(integer)`, signed (`0xffffffff` reads as `-1`) |
| `f32.const`, `f64.const` | `(bits)`, the IEEE bit pattern as an unsigned integer. In `.wast` results also `:nan-canonical` / `:nan-arithmetic` |
| `local.*`, `global.*`, `call`, `br`, `br_if`, `ref.func`, `table.get/set/size/grow/fill`, `elem.drop`, `data.drop` | `(idx)`. Labels: the idx value is the relative depth |
| `br_table` | `(idx … default-idx)` |
| `call_indirect` | `(table-idx type-use)` |
| `table.copy` / `table.init` | `(dst-table src-table)` / `(table-idx elem-idx)`, omitted tables are idx 0 |
| `memory.size/grow/fill` | `(memory-idx)` (idx 0) |
| `memory.copy` / `memory.init` | `(dst-mem src-mem)` / `(memory-idx data-idx)` |
| loads, stores | `(memarg)` |
| `select` | `()` untyped, `((val-type …))` typed |
| `ref.null` | `(heap-type)`: `:func` / `:extern` |
| `ref.extern` (`.wast` only) | `(integer)` |
| `block`, `loop`, `if` | `()`; label, block type, body and else in their readers |
| everything else | `()` |

### Comments

- A comment is a leading comment of the next field or instruction that starts after it inside the same enclosing node (module, field or instruction). Folded operands are inside their instruction: `(i32.add ;; c` + `(i32.const 1) …)` attaches `c` to `i32.const 1`.
- A comment with no such next item: in a folded plain instruction it is a leading comment of that instruction; in the module, a field or a `block` / `loop` / then-branch it is a trailing comment of that node; in an else-branch it goes to `instruction-else-trailing-comments`.
- Comments before `(module` are the module's leading comments. Comments between `.wast` commands are dropped.
- Text is kept verbatim: `;;@think 3` is `(:line "@think 3")`, `(; a (; b ;) ;)` is `(:block " a (; b ;) ")`.
- The printer puts each line comment on its own line before its node, trailing comments before the node's `)` or `end` / `else`. A line comment after a form on the same line therefore moves to the line before the next form; the model does not change.

### Locked decisions

| Decision | Choice |
|----------|--------|
| **Parser** | Own lexer and parser over characters. Never the Lisp reader. Nothing from the input is interned or evaluated; op names and keywords come from fixed tables. |
| **Implementations** | SBCL, CCL, ECL and ABCL (CI runs all four). No float arithmetic on host floats for constants. |
| **Floats** | `f32` / `f64` constants are bit patterns (unsigned integers), so NaN payloads, signed zero and infinities are exact on every Lisp. Decimal and hex literals round to nearest-even with exact rationals. A literal that rounds to infinity, or a NaN payload of 0 or too wide, is malformed. Printer: any spec syntax that reads back to the same bits. |
| **Integers** | `i32` / `i64` constants accept the signed and unsigned ranges and are stored signed. Out of range is malformed. The printer writes signed decimal. |
| **Strings** | Byte strings. `\t \n \r \" \' \\`, `\hh`, `\u{…}` (a scalar value, encoded as UTF-8). UTF-8 comes from [`encoding-protocol`](encoding-protocol.md) (`encode` / `decode-utf-8-strict`); a gap there is fixed there. Names (imports, exports) must be valid UTF-8 and are Lisp strings; data and custom bytes are octet vectors. Printer: ASCII 0x20–0x7E except `"` and `\` as is, every other byte `\hh` lower case. |
| **Identifiers** | Every reference is an `idx` holding the resolved index and the name it was written with. Ids are resolved over the whole module (forward references work). An unknown or duplicate id is malformed. Numeric indices are not range-checked (validation, slice 3). Printer: `$name` when there is one, else the number. |
| **Abbreviations** | Expanded on read, in place in `module-fields`: inline exports become `wasm-export` fields right after their definition, inline imports become `wasm-import` fields, inline `(data …)` in a memory and `(elem …)` in a table become limits plus an active segment after it. Elem items are always expressions (`func $f` → `(ref.func $f)`), `(offset …)` and its short form are the same. The printer never abbreviates. |
| **Type uses** | `(type x)` fills params and results from the definition, keeping inline param names. Without `(type x)` the index is NIL: the reader adds no implicit types (slice 2 does). A `(type x)` with inline params or results that differ is malformed. When x names no definition (a numeric index out of range) the type use keeps what was written; the validator reports it. |
| **Instructions** | One model for folded and flat: a flat sequence, with `block` / `loop` / `if` nested. Folded forms are unfolded on read. `:style :folded` folds what it can from the module (fixed arities, function and type signatures) and prints the rest flat; `:flat` prints `block … end`. Either reads back equal. |
| **Equality** | `wasm-equal` compares classes and all slots recursively, including names, comments and the order of fields. Nothing else is in the model (no source positions in slice 1). |
| **Custom sections** | `(@custom "name" (after\|before section)? "bytes" …)` from the annotations proposal is read into `custom-section` and printed back, so slice 2 round-trips them. Any other `(@…)` is malformed. |
| **Scripts** | `read-wast` reads `.wast` files of the spec suite: `module` (text, `binary`, `quote`), `register`, `invoke`, `get`, `assert_return`, `assert_trap`, `assert_exhaustion`, `assert_malformed`, `assert_invalid`, `assert_unlinkable`, `assert_uninstantiable`. A script that starts with a module field is one inline module. Text modules are parsed; `binary` and `quote` modules keep their bytes (quote strings joined with no separator), unparsed. The protocol owns this because slices 2–4 read the same files. |
| **3.0 ready** ([#4](https://github.com/egao1980/wasm-protocol/issues/4)) | Slice 1 reads, prints and tests 2.0 only, but the model grows without redesign: value and reference types are objects (`ref-type` takes a nullable flag and a heap type that can later be an `idx`; `v128` is one more `num-type`-like class); a `type-def` carries `final` and supertypes and its type slot can hold struct and array types, with a rec-group field added later; kinds are an open keyword set (`:tag` joins imports, exports and definitions); `limits` has an address type (`:i64`) and every memory instruction carries its memory idx; immediates are idx objects or types, so type-index and heap-type immediates fit. |
| **Dependencies** | `encoding-protocol` (GHCR). No third-party systems. |

### Conditions and restarts

| Condition | Parent | Readers | Restarts |
|-----------|--------|---------|----------|
| `wasm-error` | `error` | — | — |
| `wat-syntax-error` | `wasm-error` | `wat-syntax-error-line`, `wat-syntax-error-column` (both from 1, at the offending token), `wat-syntax-error-message` | `skip-field` |
| `wat-unknown-identifier` | `wat-syntax-error` | `wat-unknown-identifier-name` (no `$`), `wat-unknown-identifier-space` (`:func :local :label :type :table :memory :global :elem :data`) | `use-value` (an integer index) |

- `skip-field` is offered for an error found while parsing a top-level module field whose parentheses balance (unexpected token, unknown operator, bad number or string): the field is dropped and reading goes on with the next field. Not offered for unbalanced parentheses, errors outside a field, or errors of identifier resolution and type-use checks, which need the whole module.
- `use-value` resolves the unknown identifier to the given index, keeping the name.
- Malformed `.wast` command structure is a `wat-syntax-error` too.

### Check

- Hand-written Rove cases for every item above.
- Round trip, `:folded` and `:flat`: `read → write → read` is `wasm-equal` for every text module and every quote module outside `assert_malformed` in the spec suite fixtures (WebAssembly/spec `wg-2.0`, 90 core `.wast` files, no SIMD; `tests/fixtures/spec/SOURCE`).
- Every `assert_malformed (module quote …)` in the fixtures signals `wat-syntax-error`.
