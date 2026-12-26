# wasm: WebAssembly modules, text, binary and an engine

**Epic:** [cl-stack#946](https://github.com/egao1980/cl-stack/issues/946). **3.0 features:** [wasm-protocol#4](https://github.com/egao1980/wasm-protocol/issues/4).
**Status:** slice 1 shipped as `wasm-protocol` 0.1.0 ([wasm-protocol#1](https://github.com/egao1980/wasm-protocol/issues/1)), slice 2 as 0.2.0 ([wasm-protocol#2](https://github.com/egao1980/wasm-protocol/issues/2)), slice 3 (validation) as 0.3.0 ([wasm-protocol#3](https://github.com/egao1980/wasm-protocol/issues/3)); slice 1 follow-ups: 0.3.2 `use-value` takes the target's name ([wasm-protocol#16](https://github.com/egao1980/wasm-protocol/pull/16)), 0.4.1 `read-wat-input :redefine` ([wasm-protocol#17](https://github.com/egao1980/wasm-protocol/pull/17)). Slice 4 (engine protocol, conformance runner) as 0.4.0 ([wasm-protocol#13](https://github.com/egao1980/wasm-protocol/issues/13)); slice 4b (the interpreter) as `wasm-backend-lisp` 0.1.0 ([wasm-backend-lisp#1](https://github.com/egao1980/wasm-backend-lisp/issues/1)): the whole wg-2.0 suite passes. Slice 5 (the debugger) as `wasm-protocol` 0.5.0 ([wasm-protocol#19](https://github.com/egao1980/wasm-protocol/issues/19), [#18](https://github.com/egao1980/wasm-protocol/issues/18)) and `wasm-backend-lisp` 0.2.0 ([wasm-backend-lisp#2](https://github.com/egao1980/wasm-backend-lisp/issues/2)). Slice 6 (snapshots) as `wasm-protocol` 0.6.0 and `wasm-backend-lisp` 0.3.0 ([wasm-backend-lisp#3](https://github.com/egao1980/wasm-backend-lisp/issues/3)). Slice 7 (the REPL) as `repl-backend-wasm` 0.1.0 ([#981](https://github.com/egao1980/cl-stack/issues/981)), save as `.wasm` in 0.2.0 ([repl-backend-wasm#2](https://github.com/egao1980/repl-backend-wasm/issues/2)). Slice 8 (WAT mode of the micro harness) as `cl-stack-micro` 0.10.0 ([cl-stack-micro#33](https://github.com/egao1980/cl-stack-micro/issues/33)), with `split-wat-input` in `wasm-protocol` 0.7.0. WebAssembly 3.0 complete in `wasm-protocol` 0.17.0 and `wasm-backend-lisp` 0.10.0 ([wasm-protocol#44](https://github.com/egao1980/wasm-protocol/issues/44)): all 258 frozen wg-3.0 files pass. Slice 9 (WAT as Lisp forms) as `wasm-protocol` 0.18.0 ([wasm-protocol#56](https://github.com/egao1980/wasm-protocol/issues/56)). Demo: [cl-stack-demos `harness/wasm`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/wasm).

A WebAssembly session behind [`repl-protocol`](repl.md), so `cl-stack-micro` can run a loop where the model's reply is annotated WAT. The engine is our own interpreter, in-process, with no native library and no helper process. A session saves as a standard `.wasm` file.

| Repo | What |
|------|------|
| [`wasm-protocol`](https://github.com/egao1980/wasm-protocol) | Module model, WAT reader and printer (comments kept), binary reader and writer, validator, engine generic functions. Package `wasm-protocol`, nickname `stack-wasm`. |
| `wasm-backend-lisp` | The interpreter: traps as conditions with restarts, frames, locals, stepping, fuel. |
| [`repl-backend-wasm`](https://github.com/egao1980/repl-backend-wasm) | The `repl-protocol` backend on top of both. |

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
(read-wat-input source &key module redefine) → (values object kind replaces)
  ;; kind :module → a wasm-module
  ;; kind :fields → list of fields, ids resolved as if appended to MODULE
  ;; kind :instructions → list of instructions (folded or flat), ids resolved against MODULE
  ;; REDEFINE T (0.4.1): a field whose $name MODULE defines in the same index space and
  ;; class redefines it and takes its index (adds none); an import is not redefined by
  ;; a definition, and a name defined twice in SOURCE is still a duplicate.
  ;; An import after MODULE's definitions is read (0.22.0, #25): VALIDATE-FIELDS
  ;; refuses one that would renumber a definition, REDEFINE-FIELDS any import.
  ;; Third value for :fields: the alist ((new . old) ...) in input order, NEW the field
  ;; read and OLD MODULE's field, ready for VALIDATE-FIELDS :REPLACES; NIL when nothing
  ;; is redefined (always NIL for :module and :instructions).
(read-wast source) → list of wast-command

;;; printing
(write-wat object &key stream (style :folded)) → string when STREAM is NIL, else OBJECT
  ;; OBJECT: wasm-module, a field, an instruction, or a list of fields or instructions
  ;; STYLE: :folded, :flat or :source (0.23.0): folded as typed. An instruction read
  ;; from text takes the operands its parentheses held; when the instructions around
  ;; it changed and no longer line up it prints without; one without a source folds
  ;; as in :folded.

;;; where a node was read from (0.23.0)
(node-position node) → line column, or NIL NIL (from forms, a binary, by hand)
  ;; Module, field (each type of a rec group too) or instruction; a folded one starts
  ;; at its "(". No part of WASM-EQUAL. The report of a wasm-validation-error ends
  ;; with "(line L, column C)" of the instruction, else of the field.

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
- `use-value` resolves the unknown identifier to the entry at the given index, taking that entry's name (or none, printed as the number); the printed WAT reads back (0.3.2, [wasm-protocol#16](https://github.com/egao1980/wasm-protocol/pull/16)).
- Malformed `.wast` command structure is a `wat-syntax-error` too.

### Check

- Hand-written Rove cases for every item above.
- Round trip, `:folded` and `:flat`: `read → write → read` is `wasm-equal` for every text module and every quote module outside `assert_malformed` in the spec suite fixtures (WebAssembly/spec `wg-2.0`, 90 core `.wast` files, no SIMD; `tests/fixtures/spec/SOURCE`).
- Every `assert_malformed (module quote …)` in the fixtures signals `wat-syntax-error`.

---

## Slice 2: binary format, name section, comments section

Scope: the WebAssembly **2.0** core binary format without SIMD ([wasm-protocol#2](https://github.com/egao1980/wasm-protocol/issues/2)). A module saves as a standard `.wasm` that Wasmtime, Node and browsers load, and loads back with its `$names` (the standard `name` section) and its comments (a custom section of ours, which other runtimes ignore). Not here: validation (slice 3), 3.0 encodings ([#4](https://github.com/egao1980/wasm-protocol/issues/4)).

### Surface

```lisp
(write-wasm module &key stream (names t) (comments t))
  ;; STREAM NIL → a fresh (simple-array (unsigned-byte 8) (*)).
  ;; STREAM a binary output stream, or a pathname (file created or superseded) → MODULE.
  ;; NAMES: write the name section. COMMENTS: write the comments section.
(read-wasm source &key (names t) (comments t)) → wasm-module
  ;; SOURCE: any (vector (unsigned-byte 8)), a binary input stream (read to its end) or a pathname.
  ;; NAMES NIL / COMMENTS NIL: that section stays a plain custom-section field.
(module-binary-form module &key (names t) (comments t)) → wasm-module
  ;; A fresh module, wasm-equal to (read-wasm (write-wasm MODULE :names N :comments C) :names N :comments C).
  ;; MODULE is not modified.
```

Example:

```lisp
(defvar *m* (stack-wasm:read-wat "(module
  ;;@think 1
  (func $add (export \"add\") (param $a i32) (param $b i32) (result i32)
    (i32.add (local.get $a) (local.get $b))))"))

(stack-wasm:write-wasm *m* :stream #p"add.wasm")    ; runs under wasmtime, node
(stack-wasm:read-wasm #p"add.wasm")                 ; $add, $a, $b and ";;@think 1" are back
(stack-wasm:wasm-equal (stack-wasm:read-wasm #p"add.wasm")
                       (stack-wasm:module-binary-form *m*))   ; → T
(stack-wasm:write-wasm *m* :names nil :comments nil)          ; the bare module
```

### What a save normalises (`module-binary-form`)

`module-binary-form` states what `read-wasm ∘ write-wasm` gives back. Each rule is locked:

| Rule | Choice |
|------|--------|
| **Field order** | Binary section order, stable within a kind: types (explicit, then implicit ones), imports, funcs, tables, memories, globals, exports, start, elems, datas. Index spaces keep their order. Custom sections sit at their placement (below). |
| **Implicit types** | The spec's text rule: a type use without an index (function, imported function, `call_indirect`, a block type that does not fit the short form) takes the first type definition with the same params and results (names ignored), else a new `type-def` (no name, `final` T, no supertypes) appended after all types. Type uses are visited in `module-fields` order; within a func, its own type use first, then its body in instruction order (preorder: a block's type before its body, then-arm before else-arm). Same order as the `wat` crate. |
| **Type uses** | Every function, imported function and `call_indirect` type use gets its index (an `idx` with the type's name) and the params and results of that type. Function and imported-function param names come from the name section's local names; other param names are NIL. An index that names no type gives empty params and results. |
| **Block types** | A block type with an index keeps it (written as that type index). Without an index: no params and at most one result → written short, index stays NIL; else the implicit type's index, params and results from it. |
| **Names** | With `:names t` every name the name section holds survives: module, functions (imported too), locals and params (imported functions' params too), labels, types, tables, memories, globals, elems, datas, and the params of type definitions. Every `idx` gets the name of what it refers to (function, local, label, type, table, memory, global, elem, data) when that has one, also where the text wrote a number; a label idx that targets the function body has no name. A name an index space has twice (Rust builds do) becomes `name.1`, `name.2` where it repeats, and a branch past a nearer block with the same label keeps its number, so printed text reads back (0.23.0, [#76](https://github.com/egao1980/wasm-protocol/issues/76)). With `:names nil` every name is NIL. |
| **Locals** | One `(name . val-type)` per local, as in the text model; the binary groups runs. |
| **Element segments** | Items stay instruction lists (`func $f` reads as `((ref.func $f))`). An active segment always has its table idx (0 when the binary used a short form), a passive or declarative one NIL. |
| **Data segments** | An active segment always has its memory idx. |
| **Else arms** | An empty else arm reads as NIL (the writer emits `else` only for a non-empty arm). |
| **Comments** | With `:comments t` every comment survives (module, fields, instructions, else arms; leading and trailing). With `:comments nil` all are NIL. |
| **Custom sections** | Bytes kept. Placement as the reader reports it: NIL when no standard section follows it in the binary; `(:before :type)` when none precedes it; else `(:after S)`, S the nearest standard section before it (`:type :import :func :table :memory :global :export :start :elem :datacount :code :data`). |

### Writer encoding (canonical)

The output is canonical, and octet-equal to the `wat` crate (`wasm-tools parse`) wherever the model keeps what the text said:

- Minimal LEB128 everywhere (u32, s32, s33, s64). Sections in standard order, empty sections omitted; no padding.
- Data count section exactly when a function body uses `memory.init` or `data.drop` (the `wat` crate's rule), with the number of data segments.
- Locals grouped into runs of the same type, in order.
- Block types: `0x40` / one value type / s33 type index, per the rule above.
- Element segments (flags): active, table idx 0, funcref, every item one `ref.func` → 0 (function indices); passive / declarative with the same items → 1 / 3 (elemkind `0x00`); active on another table with those items → 2; active on table 0 with expressions and ref type funcref → 4; passive / declarative with expressions → 5 / 7 (with the ref type); any other active segment → 6. The model does not keep whether the text wrote `funcref (ref.func $f)` or `func $f`, or an explicit `(table 0)`; the reference keeps those, so its flags can differ there (fixture `normalised.wat`).
- Data segments: active on memory 0 → 0, passive → 1, active on another memory → 2.
- Memarg: alignment written as its log2 (a non-power of two is a `wasm-encode-error`), then the offset. Memory instructions in 2.0 have no memory index: `memory.size` / `memory.grow` / `memory.fill` write the reserved `0x00`, `memory.copy` two, `memory.init` the data idx then `0x00`. A memarg or memory instruction whose memory idx is not 0 is a `wasm-encode-error` (multi-memory encodings are 3.0, #4). This differs from the multi-memory flag bit on purpose: the 2.0 spec suite marks memarg flags ≥ 32 as "malformed memop flags" and a non-zero reserved byte as "zero byte expected", and the reader follows the 2.0 suite.
- `select` with a type list → `0x1C` vec; without → `0x1B`. `ref.null` → `0xD0` + `0x70` / `0x6F`.
- Start: at most one; two `start` fields are a `wasm-encode-error`.
- Custom sections at their placement, as the `wat` crate places `@custom`: for each standard section slot in order (also when that section is absent), the `(:before S)` customs, the section, the `(:after S)` customs, in field order; `(:before :type)` first of all; NIL placement after the last standard section. Then the `name` section, then the comments section.
- A model the binary cannot hold signals `wasm-encode-error` with the node: an op with no 2.0 encoding (`ref.extern`, a `.wast` NaN pattern), a non-power-of-two alignment, a non-zero memory idx in an instruction, a second start, a string that is not Unicode scalar values.

### The `name` section

Standard layout, written when `:names t` and something has a name; nothing is written for a module with no names. Subsections in id order, only non-empty ones, entries by increasing index: 0 module, 1 function, 2 local (indirect: function → local), 3 label, 4 type, 5 table, 6 memory, 7 global, 8 elem, 9 data, 12 type parameter names (indirect: type → param; the `wasm-tools` extension, which the `wat` crate writes). Labels are numbered per function in instruction order (preorder) over every `block`, `loop` and `if`, named or not. The reader skips subsections it does not know (10, 11, 13 and others), ignores names for indices outside their space, and signals `wasm-custom-section-error` for a malformed section (truncated, sizes that do not match, bad UTF-8, a known subsection twice or out of order).

A custom-section field named `name` in the model (one kept opaque by `:names nil`) is written as is, and then no name section is generated.

### The comments section

A custom section named **`cl-stack.comments`**, written after the `name` section when `:comments t` and the module has a comment. Other runtimes ignore it. Layout (u32 = unsigned LEB128, `name` = u32 length + UTF-8 bytes, `vec(x)` = u32 count + items):

```
content  ::= version:u32 (= 1)  vec(entry)
entry    ::= target  slot:byte  vec(comment)          ; a non-empty vec
target   ::= 0x00                                     ; the module
           | 0x01 section:byte index:u32              ; a field
           | 0x02 section:byte index:u32 expr insn:u32 ; an instruction
section  ::= 0x00 custom | 0x01 type | 0x02 import | 0x03 func | 0x04 table | 0x05 memory
           | 0x06 global | 0x07 export | 0x08 start | 0x09 elem | 0x0B data
expr     ::= 0x00 function body | 0x01 global init | 0x02 elem offset
           | 0x03 k:u32 (elem item k) | 0x04 data offset
slot     ::= 0x00 leading | 0x01 trailing | 0x02 else-trailing (an if only)
comment  ::= kind:byte (0x00 line, 0x01 block)  text:name
```

- `index` is the field's ordinal within its section's entries as written: imports among imports, funcs among defined funcs (the function section), customs among the custom-section fields written (the generated `name` and comments sections are not counted; start is 0).
- `insn` is the instruction's preorder ordinal within that expression, from 0: an instruction, then its body, then its else arm, then the next one.
- Entries are written sorted by their encoded target and slot (tag, section, index, expr, k, insn, slot), each target and slot once; comments in model order. Implicit type definitions carry no comments.
- The reader signals `wasm-custom-section-error` for a malformed section: another version, an unknown tag, section, expr, slot or kind, an index or ordinal with no node, `else-trailing` on a non-`if`, an expr that does not belong to the section, a repeated target and slot, bad UTF-8, trailing or missing bytes.
- A custom-section field named `cl-stack.comments` in the model is written as is, and then no comments section is generated.

Example: `;; m` + `(module ;; f` + `(func ;; i` + `nop (block ;; b` + `) …) (; end ;))`: entries module/leading `" m"`, module/trailing block `" end "`, func 0/leading `" f"`, func 0 body insn 0/leading `" i"`, func 0 body insn 1/trailing `" b"`. The test `comments-section-layout` pins one such module octet for octet.

### Reader

- Strict 2.0 binary: everything the spec suite's `assert_malformed (module binary …)` cases reject signals `wasm-binary-error`, including non-minimal LEB128 past the type's byte limit or with unused bits set, section order and sizes, function/code count mismatch, data count mismatch or a data count section missing where `memory.init` / `data.drop` need it, too many locals, malformed import kinds, reference types and section ids, memarg flags ≥ 32, a non-zero reserved memory byte, illegal opcodes, invalid UTF-8 in names. Nothing else is checked (types and indices are slice 3).
- Unknown custom sections pass through as `custom-section` fields with their bytes and placement.
- Reads the whole input; offsets count octets from the start of the input.

### Conditions and restarts

| Condition | Parent | Readers | Restarts |
|-----------|--------|---------|----------|
| `wasm-binary-error` | `wasm-error` | `wasm-binary-error-offset` (integer, the octet offset in the input where the offending item starts; at most the input length), `wasm-binary-error-message` (string) | — |
| `wasm-custom-section-error` | `wasm-binary-error` | `wasm-custom-section-error-name` (`"name"` or `"cl-stack.comments"`) | `skip-section` |
| `wasm-encode-error` | `wasm-error` | `wasm-encode-error-node` (the model object), `wasm-encode-error-message` | — |

- Initargs: `:offset :message`, `:name`, `:node :message`.
- `skip-section` keeps that custom section as a plain `custom-section` field (its bytes and placement) and reading goes on; nothing from it is applied. The function `skip-section` (optional condition) invokes it, like `skip-field`.
- Magic (`\0asm`) wrong → offset 0; version not 1 → offset 4; an unknown section id → the offset of that id.

### Locked decisions

| Decision | Choice |
|----------|--------|
| **Dependencies** | `encoding-protocol` for UTF-8 (already a dependency). No `buffer-protocol` (it pulls cffi and static-vectors; the epic says lightweight): plain CL octet vectors and binary streams. |
| **LEB128** | The stack has none: wasm-protocol carries its own reader and writer for now (u32, s32, s33, s64, with the spec's length limits). The move to `encoding-protocol` is filed separately; when it lands, wasm-protocol uses it. |
| **Implementations** | SBCL, CCL, ECL, ABCL. Float constants stay bit patterns: no host floats. |
| **Canonical writer** | One output per model (rules above). `write-wasm` never reorders what the model orders, and the reader reports what lets the writer reproduce the positions. |
| **2.0 reader** | 2.0 suite semantics, including the single reserved memory byte and memarg flags < 32. 3.0 changes them (#4). |
| **3.0 room** ([#4](https://github.com/egao1980/wasm-protocol/issues/4)) | Opcode and section tables are data keyed by byte, so 3.0 adds entries: heap types read and written as s33 (negative = abstract heap type, non-negative = type idx), so `ref-type` with an `idx` heap type fits; the type section reads `rec` (0x4E) groups and `sub` / `sub final` (0x50 / 0x4F) entries into `type-def` final / supertypes and a rec-group field; the tag section (13) sits between memory and global and joins the comments section's section byte list as 0x0D; multi-memory moves the memory idx into memarg flag bit 6 and the reserved bytes become memory indices; memory64 uses limits flags 0x04–0x07 for `limits-address-type :i64`; name subsections 10 (fields), 11 (tags) and 13 (tag params) join the reader and writer. Implicit types then match only a final, supertype-free type in a single-type rec group. |

### Check

- Curated fixtures `tests/fixtures/binary/*.wat` with their reference `.wasm` from the `wat` crate (wasmtime-py 51.0.0 `wat2wasm`, generator `tests/fixtures/gen_reference.py`): every section, every 2.0 instruction family including the 0xFC ops, names in every subsection including labels, imports and exports of each kind, every elem and data form, custom placements. `(write-wasm (read-wat wat) :comments nil)` is octet-equal to the reference for every file but `normalised.wat` (forms the model does not keep, above). Reading each reference gives a module `wasm-equal` to `(module-binary-form (read-wat wat) :comments nil)`.
- Reference binaries for every text module (and quote module outside `assert_malformed`) of the 90 spec fixtures, keyed by file and `wast-command-line` (`tests/fixtures/reference/*.txt`; the `wat` crate refuses one, recorded): `(wasm-equal (read-wasm (write-wasm m)) (read-wasm reference))`.
- Round trip over the same modules: `(wasm-equal (read-wasm (write-wasm m)) (module-binary-form m))`, also with `:names nil :comments nil`.
- Every `(module binary …)` of the fixtures outside `assert_malformed` reads; every `assert_malformed (module binary …)` signals `wasm-binary-error` with an offset within the input.
- Hand-written cases: LEB128 edges, NaN payloads and -0, names per subsection, comments per slot, the comments section octet for octet, implicit types, custom placement, `:names nil` / `:comments nil`, the conditions and `skip-section`, streams and pathnames, `module-binary-form` not modifying its argument.

---

## Slice 3: validation

Scope: the WebAssembly **2.0** core validation algorithm without SIMD ([wasm-protocol#3](https://github.com/egao1980/wasm-protocol/issues/3)), over the slice-1 model. Three entry points: a whole module; a bare instruction sequence typed against a module (the REPL runs `(i32.add (i32.const 1) (i32.const 2))` as an anonymous function and prints its results); new or redefined fields checked against a module without checking the rest again (the REPL adds and redefines one function at a time). Not here: execution (slice 4), REPL input rules (slice 7), 3.0 rules ([#4](https://github.com/egao1980/wasm-protocol/issues/4); the room is below).

### Surface

```lisp
(validate-module module) → MODULE
  ;; Signals wasm-validation-error for the first error, in the order below.
  ;; With a handler that invokes skip-field, goes on and returns MODULE
  ;; (one condition per refused field: this is how to collect every error).

(type-instructions instructions &key module (results nil results-p))
  → (values results params polymorphic)
  ;; INSTRUCTIONS: a list of instruction nodes as (read-wat-input text :module MODULE)
  ;;   returns for kind :instructions (folded or flat; the model is flat). No text here:
  ;;   the caller reads first, so id errors stay wat-syntax-errors of the reader.
  ;; MODULE: the context (functions, globals, memories, tables, types, elems, datas,
  ;;   declared references). NIL = an empty module. Assumed valid; not checked again.
  ;; Typed as the body of a function with no params and no locals.
  ;; RESULTS: when given (a list of val-types), the sequence is typed as a function body
  ;;   with these results (br to the outermost label and return check against them),
  ;;   and the first value is RESULTS. When not given, the results are what is left on
  ;;   the stack, and a br / br_if / br_table to the outermost label or a return
  ;;   is a wasm-validation-error (the sequence's result type is not known).
  ;; RESULTS (value): list of val-types left on the stack, bottom first.
  ;; PARAMS: list of val-types the sequence takes from an empty stack, deepest first.
  ;; POLYMORPHIC: true when the end of the sequence is unreachable (after unreachable,
  ;;   br, br_table, return in the outermost frame); RESULTS are then the known top.

(validate-fields fields module &key replaces) → FIELDS
  ;; FIELDS: one field, or a list of fields in order, as (read-wat-input text :module MODULE)
  ;;   returns for kind :fields (a func with an inline export is two fields). With
  ;;   REDEFINE T (0.4.1) a same-name, same-class field replaces MODULE's field and takes
  ;;   its index; read-wat-input's third value is then REPLACES.
  ;; MODULE: the context, not modified, assumed valid (validate-module ran on it).
  ;; REPLACES: alist ((new . old) …): NEW (a member of FIELDS) redefines OLD (a member of
  ;;   (module-fields MODULE), same class): NEW takes OLD's place and index. Other fields
  ;;   are appended after MODULE's fields, in order.
  ;; Signals wasm-validation-error like validate-module; skip-field goes on likewise.

(val-type-matches-p actual expected &optional module) → boolean   ; generic function
  ;; ACTUAL matches EXPECTED (a subtype check; 2.0: same type). MODULE gives the type
  ;; definitions that 3.0 heap-type indices refer to. Never EQ: types are fresh objects.
```

Example:

```lisp
(defvar *m* (stack-wasm:read-wat "(module
  (func $add (param i32 i32) (result i32) (i32.add (local.get 0) (local.get 1)))
  (global $g i64 (i64.const 7)))"))

(stack-wasm:validate-module *m*)                                  ; → *m*
(stack-wasm:type-instructions
  (stack-wasm:read-wat-input "(i32.add (i32.const 1) (i32.const 2))"))
                                        ; → (#<num-type i32>), NIL, NIL
(stack-wasm:type-instructions (stack-wasm:read-wat-input "i32.add"))
                                        ; → (i32), (i32 i32), NIL
(stack-wasm:type-instructions
  (stack-wasm:read-wat-input "(call $add (i32.const 1)) (global.get $g)" :module *m*)
  :module *m*)                          ; → (i32 i64), (i32), NIL
(stack-wasm:validate-fields
  (stack-wasm:read-wat-input "(func $bad (result i32) (i32.add (i32.const 1) (f32.const 2)))"
                             :module *m*)
  *m*)
;; signals: func 1 $bad: i32.add (body 2): type mismatch: expected [i32 i32], got [i32 f32]
```

### Typing a bare sequence

- The outermost frame of the sequence starts empty. An instruction that pops an operand of a known type from that empty frame (not polymorphic) takes it as a param: the type is prepended to PARAMS, so the first value taken is the last param. `i64.eqz i32.add` → params `(i32 i64)`, results `(i32)`.
- Untyped `select` takes its second operand's type from the first one when only one of them is on the stack: `(i32.const 1) (i32.const 0) select` → params `(i32)`, results `(i32)`.
- An operand needed from the empty frame whose type the instruction does not fix (`drop`, `select` with neither value operand on the stack, `ref.is_null`) is a wasm-validation-error on that instruction (message starts `"type of operand unknown"`, expected `(:any)` / `(:ref)`, actual `()`).
- Inside a `block` / `loop` / `if` nothing is inferred: the block type says what it takes, as in a function.
- After `unreachable`, `br`, `br_table` or `return` the frame is polymorphic (the spec's bottom type): pops of missing operands succeed and are not params. `unreachable` → `() () T`; `unreachable i32.add` → `(i32) () T`; `(i32.const 1) unreachable` → `() () T`. A branch inside a block makes only that block polymorphic.
- Index lookups (`call 7`, `local.get 0`, `i32.load` with no memory) use MODULE's index spaces and no locals: `"unknown function 7"`, `"unknown local 0"`, `"unknown memory 0"`.
- The REPL (slice 7) runs the sequence as a function of type `[PARAMS] → [RESULTS]`; it decides what to do with params (refuse, or take them from a stack it keeps).

### What is checked (`validate-module`)

The spec's validation rules for 2.0 (appendix "Validation Algorithm" for instructions), in the order of the reference interpreter (`valid.ml`), so the first error found is the one the spec suite names:

1. Imports, in field order (their types: type uses, limits, global types).
2. Function type uses (`"unknown type N"`).
3. Globals (init: a constant expression of the global's type; in 2.0 `global.get` in a constant expression sees only imported globals), tables, memories (limits: min ≤ max, memory ≤ 65536 pages, table ≤ 2³²−1), elem segments (items constant expressions of the segment's ref type; active: table exists, table ref type matches, offset `i32`), data segments (active: memory exists, offset `i32`).
4. Function bodies, in index order: locals and body against `[params] → [results]` with operand and control stacks; per instruction the immediates first (indices, alignment ≤ natural, typed `select` arity), then the operands.
5. Start (exists, type `[] → []`), exports (index exists, names unique), then at most one memory (2.0).

Rules the algorithm needs beyond types: `ref.func x` in a body requires `x` declared (C.refs: function indices referenced in elem segments, global inits or exports); `memory.init` / `data.drop` need the data index (the data count section is the binary writer's business, slice 2); `global.set` needs a mutable global; `local.get` etc. need the local.

Messages are the reference interpreter's wording, so the spec suite's `assert_invalid` text is a prefix of `wasm-validation-error-message`: `"type mismatch"`, `"unknown <space> N"` (always with the index: `"unknown memory 0"`, `"unknown global 1"`, `"unknown function 7"`, also `local`, `label`, `type`, `table`, `elem segment`, `data segment`), `"alignment must not be larger than natural"`, `"constant expression required"`, `"global is immutable"`, `"duplicate export name"`, `"start function"`, `"multiple memories"`, `"undeclared function reference"`, `"invalid result arity"`, `"size minimum must not be greater than maximum"`, `"memory size must be at most 65536 pages (4GiB)"`, `"table size must be at most 2^32-1"`. Our own cases: `"type of operand unknown"`, `"unknown result type"` (outermost branch without `:results`), `"import after <kind>"`, `"multiple start sections"`.

### Checking new and redefined fields (`validate-fields`)

- Context: MODULE's index spaces with FIELDS added: appended in order, or in OLD's place for a replacement. Each field may refer to itself, to MODULE and to the other FIELDS (the reader resolved the ids so).
- Checked: every field of FIELDS by the rules above for its kind (func: type use and body; global: type and init; memory / table: limits, and at most one memory; elem / data: segment rules; type: nothing more in 2.0; import: its description; export: the index exists and the name is unique among MODULE's exports (a replaced export excluded) and FIELDS; start: exists, `[] → []`, and no other start unless it replaces it: `"multiple start sections"`). Declared references (C.refs) come from MODULE and FIELDS.
- An import of kind K when MODULE (or an earlier field of FIELDS) defines a K: `"import after function"` (`table`, `memory`, `global`): an import would renumber the defined ones. The text reader refuses imports after any definition of the text itself, and of MODULE without `:redefine t`.
- Not checked again: the rest of MODULE, except after a redefinition that changes OLD's type (function type; global value type or mutability; table ref type or limits; memory limits; a type definition's function type). Then every field of MODULE that refers to OLD's index (bodies, inits, offsets, elem items, call_indirect / block type uses, exports, start) is checked again in the new context, and an error there names that field (e.g. the caller whose `call $f` no longer fits). A redefinition with the same type checks NEW only.
- NEW and OLD of different classes: a plain `error` (a caller bug, not a validation result).

### Types in results and conditions

- Value types are the model's `val-type` objects (`num-type`, `ref-type`), fresh or shared, never to be modified; compare them with `val-type-matches-p` or `wasm-equal`, never `EQ`.
- In `expected`, where the rule takes any type of a class: `:any` (any value type), `:num` (any number type, untyped `select`), `:ref` (any reference type).
- Printed as WAT: `[i32 f32]`, `[]`, `funcref`, `externref`.

### Conditions and restarts

| Condition | Parent | Readers | Restarts |
|-----------|--------|---------|----------|
| `wasm-validation-error` | `wasm-error` | `wasm-validation-error-message`, `-field`, `-index`, `-instruction`, `-path`, `-expected`, `-actual` | `skip-field` |

- Initargs `:message :field :index :instruction :path :expected :actual`.
- `field`: the field node checked when the error was found (for a revalidated dependent, that dependent); NIL in a bare sequence and for module-level rules with no field (`"multiple memories"` names the second memory).
- `index`: an `idx` naming the field in its index space: value and `$name` (func, table, memory, global, elem, data, type; an export its ordinal among exports, a start NIL); NIL in a bare sequence.
- `instruction`: the instruction node (EQ to the one in the body), or NIL for an error at the end of an expression (results do not fit) or outside instructions.
- `path`: where in the field: a list, first an expression keyword `:body`, `:init` (global), `:offset` (elem or data), `:item` k (elem item k), or `:instructions` (bare sequence); then indices into the flat instruction list, descending into a block's body, with `:else` before an index into an if's else arm. `(:body 2)`, `(:body 1 :else 2)`, `(:body 0 2)`. At the end of an expression the last index is its length: `(:body 1)` for a one-instruction body whose result is wrong. NIL when the error is not in an expression.
- `expected` / `actual`: for type errors, the instruction's operand types (or the frame's result types at an end) and what the stack holds for them, bottom first; `actual` is shorter when the frame has fewer known values. NIL for other errors.
- Report: `<where>: <message>[: expected [..], got [..]]`. `<where>` is `func 1 $bad` / `global 0 $x` / `export "a"` / `start` / `module`, then `, <op> (<path>)` when there is an instruction or a path (the path written without parentheses and keywords as words: `body 1 else 2`). Example: `func 1 $bad: i32.add (body 2): type mismatch: expected [i32 i32], got [i32 f32]`. Bare sequence: `instructions: i32.add (instructions 2): …`.
- `skip-field` (the existing restart and function): stop checking the current field, go on with the next one; the field keeps its place in the index spaces with its declared type. Visible with the condition (`(find-restart 'skip-field c)`). It is the only restart: collecting all errors is a handler that records and skips. No second error dialect: errors of the reader stay `wat-syntax-error`, the validator never signals them.

### Locked decisions

| Decision | Choice |
|----------|--------|
| **Algorithm** | The spec's validation algorithm: an operand stack and a control stack (label types, start types for `loop`, height, unreachable flag) walked over the flat model, one pass per expression. It is an algorithm, so it is code, not a rule table, and not `logic-protocol` (rules-and-logic is for permissions, precedence and selection; validation has none: every instruction has one typing rule). |
| **Signature table** | Instructions with a fixed signature (numeric, comparisons, conversions, loads and stores, `memory.*`, constants) take it from a data table in `ops.lisp` next to `add-op`: `(op params results)` with `:addr` for the address operand (the memory's or table's address type). Data, keyed by op keyword, not `cond` chains or `case` per opcode; the 3.0 opcodes (#4) add rows. Not `logic-protocol`: a lookup of facts, no rules over them. Instructions with index or block immediates (control, variables, references, `call*`, `table.*`, `select`) are code. |
| **Type matching** | Every check that one type fits another goes through `val-type-matches-p` (pointwise over lists), never `EQUAL` / `EQ` on type objects. Function types for `call_indirect` and block types are compared with a function-type equivalence over the module's type definitions (2.0: same params and results). |
| **No module state** | The validator keeps no state in the module: no slots added, nothing cached on nodes. `validate-fields` builds its context from MODULE and FIELDS; the REPL keeps nothing beyond its module. |
| **2.0 only** | No feature flags. The 2.0-only rules (one memory, `global.get` in constant expressions only for imports, constant expressions without `i32.add` etc.) are single checks that #4 removes when the target becomes 3.0; the spec-suite cases that then become valid move to the skip list with that reason. |
| **3.0 room** ([#4](https://github.com/egao1980/wasm-protocol/issues/4)) | Value types stay the model's objects, so `(ref null $t)` (an `idx` heap type) is one more `ref-type`; `val-type-matches-p` grows a subtype method (heap types, nullability, declared supertypes from `type-def-supertypes`) and takes MODULE for that, and type equivalence becomes rec-group equivalence (a rec-group field on type definitions). Memory instructions already carry their memory idx: every lookup goes through it (multi-memory), and the address operand is the memory's `limits-address-type` (memory64), never a hard-coded `i32`; tables likewise. Tags join the context as one more index space (`:tag`), `try_table` / `throw` are control-stack code; tail calls check the callee's results against the function's; `v128` is one more number kind in the signature table. The bottom type of a polymorphic stack stays internal (never in results). |
| **Dependencies** | None new. |

### Check

- Every `assert_invalid` module of the 90 spec fixtures (wg-2.0, no SIMD): 1471 text, 6 `(module binary …)` read with `read-wasm`, none quote. `validate-module` signals `wasm-validation-error`; the message starts with the fixture's text. The text reader refuses none of them: slice 1 keeps numeric out-of-range indices and type uses that name no type, so they reach the validator (an assert_invalid module refused by the reader would count as not refused). Skip list (file, line, reason) for cases that need a feature outside 2.0 without SIMD: empty for wg-2.0. The test output reports `invalid refused N of 1477` and the message matches.
- Every valid module passes, from text and after `read-wasm ∘ write-wasm`: 1243 = 1068 `module` text + 57 `module binary` + 1 `module quote` + 34 `assert_trap` modules + 83 `assert_unlinkable` modules (there are no `assert_uninstantiable` modules in 2.0). Output: `valid passed N of 1243`.
- Cross-check done when the contract was written: `wasm-tools validate --features=wasm2,-simd` (1.264.0) refuses all 1477 invalid modules as written by `write-wasm` and accepts all 1243 valid ones, and agrees with every hand-written case. Not a test dependency.
- Hand-written cases: bare-sequence typing (constants, params and their order, `select`, module calls and globals, memory, polymorphic stacks, unresolvable needs, `:results`), `validate-module` slots, paths and report text, `skip-field` collecting, the message list above, `validate-fields` (add, inline export, body error, unknown indices, declared references, start, import after definition, redefinition with the same and a changed type), `val-type-matches-p`.

---

## Slice 4: engine protocol and conformance runner

Scope: the generic functions and classes an engine implements, the values that cross between Lisp and wasm, the conditions of running code, and a conformance system that runs the spec suite's `.wast` scripts against any engine ([wasm-protocol#13](https://github.com/egao1980/wasm-protocol/issues/13)). The first engine is the interpreter in `wasm-backend-lisp` ([wasm-backend-lisp#1](https://github.com/egao1980/wasm-backend-lisp/issues/1)); a second one (Wasmtime) may come later, so the engine surface is small and everything that can be checked once lives in the protocol. Not here: the interpreter; frames, restarts of traps, stepping, interrupt, redefinition ([wasm-backend-lisp#2](https://github.com/egao1980/wasm-backend-lisp/issues/2)); snapshots ([wasm-backend-lisp#3](https://github.com/egao1980/wasm-backend-lisp/issues/3)); 3.0 execution ([#4](https://github.com/egao1980/wasm-protocol/issues/4); the room is below).

### Surface

```lisp
;;; engines and instances
(defclass wasm-engine () …)       ; initargs :max-depth (default 10000) :fuel (default NIL = none)
  ;; accessors engine-max-depth, engine-fuel: the defaults of every call
(defclass wasm-instance () …)     ; initargs :engine :module; readers instance-engine, instance-module

(instantiate engine module &key imports (validate t)) → wasm-instance          ; protocol
  ;; MODULE: a wasm-module. VALIDATE: run validate-module first (its errors pass through).
  ;; IMPORTS: alist (module-name . provider); a provider is a wasm-instance (its exports)
  ;;   or an alist (name . extern). Strings compare with STRING=; the first entry wins.
  ;; Resolves every import in module-imports order (wasm-link-error), then calls
  ;; ENGINE-INSTANTIATE. Traps and host errors of segment initialisation and the start
  ;; function are signalled from here.
(engine-instantiate engine module externs) → wasm-instance                     ; engine
  ;; EXTERNS: one extern per import, in import order, already checked.

(invoke instance function args &key fuel max-depth) → list of values          ; protocol
  ;; FUNCTION: an export name (string), a function index (integer; imports first)
  ;;   or a function-extern (any instance's, or a host-function).
  ;; ARGS: list of Lisp values, converted with TO-WASM-VALUE against the params.
  ;; FUEL, MAX-DEPTH: this call's bounds; NIL = the engine's. FUEL non-NIL on an engine
  ;;   without :fuel signals wasm-not-supported (operation INVOKE, capability :fuel).
(call-function function args &key fuel max-depth on-start) → list of values   ; engine
  ;; ON-START (0.22.0), also of INVOKE and STEP-CALL: a function the engine calls in
  ;; the calling thread with the wasm-call the function runs in (a new one or the
  ;; running one it joins), before the first instruction. Ignored by host functions
  ;; and by engines without wasm-calls.
  ;; ARGS already wasm values (no conversion). A call made while another call of the same
  ;; engine runs on this thread (a host function calling back) counts toward that call's
  ;; depth and fuel; its own FUEL and MAX-DEPTH are then ignored.

;;; exports and internal state
(instance-exports instance) → list of (name . extern), in export order          ; engine
(instance-export instance name) → extern or NIL                                ; protocol default
(instance-extern instance kind index) → extern or NIL                          ; engine
  ;; KIND :func :table :memory :global; INDEX in that index space, imports first.
  ;; An imported extern is returned as linked (EQ). NIL when INDEX is out of range.

(defclass wasm-extern () …)       ; abstract; subclasses function-extern, global-extern,
                                  ; memory-extern, table-extern. Engines subclass these.
(extern-kind extern) → :func | :table | :memory | :global                      ; protocol
(extern-type extern) → func-type | table | memory | global                     ; engine
  ;; The model's nodes as extern types: a func-type; a table / memory whose limits
  ;; minimum is the current size (pages for memory), maximum the declared one; a global
  ;; with val-type and mutable (no init). Fresh objects; compare, never modify.

(global-value global) → value                                                  ; engine
(setf (global-value global) value)                                             ; engine + protocol :around
  ;; Protocol: VALUE converted with TO-WASM-VALUE; immutable → wasm-access-error.
(memory-size memory) → pages                                                   ; engine
(memory-grow memory delta) → old size in pages, or NIL when it cannot grow     ; engine
(memory-read memory address length) → fresh (simple-array (unsigned-byte 8) (*)) ; engine
(memory-write memory address octets) → OCTETS                                  ; engine
  ;; Protocol :before on read and write: ADDRESS + LENGTH beyond the memory → wasm-access-error.
(table-size table) → elements                                                  ; engine
(table-grow table delta &optional (init :null)) → old size, or NIL             ; engine + protocol :around (INIT converted)
(table-ref table index) → reference                                            ; engine
(setf (table-ref table index) reference)                                       ; engine + protocol :around (converted)
  ;; Protocol: INDEX out of range → wasm-access-error.

;;; host functions
(make-host-function type function &key name) → host-function                   ; protocol
  ;; TYPE: a func-type, or a list (params results) of val-type designators:
  ;;   '((:i32 :i32) (:i32)). FUNCTION: called with the wasm values of the arguments,
  ;;   returns the results as multiple values. NAME: a string for reports, or NIL.
  ;; host-function is a function-extern: readers host-function-type (a func-type),
  ;; host-function-function, host-function-name. CALL-FUNCTION on it is the protocol's.

;;; values
(to-wasm-value value type) → value                                             ; protocol
(to-wasm-values values types &key context (noun "value")) → list of values     ; protocol
  ;; Each by TO-WASM-VALUE; a wrong count (0.22.0) is a wasm-value-error
  ;; "arity mismatch: 1 value, expected 2".
(module-index-space module kind) → simple-vector, number of imports            ; protocol
  ;; The declarations of KIND in index order, imports first (0.22.0). KIND: :func
  ;; :table :memory :global :tag :elem :data :type. (position node …) is a node's index.
  ;; TYPE: a val-type or :i32 :i64 :f32 :f64 :funcref :externref; any other designator
  ;;   signals an error. Used by invoke (args), host results, setf of globals and tables.
(wasm-value-equal a b) → boolean
(wasm-signed integer bits) / (wasm-unsigned integer bits) → integer           ; BITS 32 or 64
(make-wasm-float kind bits) → wasm-float     ; struct; readers wasm-float-kind, wasm-float-bits; wasm-float-p
(wasm-float kind number) → wasm-float        ; NUMBER a real, :infinity, :-infinity or :nan
(wasm-float-number float) → single-float | double-float | :infinity | :-infinity | :nan
(wasm-float-nan-p float), (wasm-float-canonical-nan-p float), (wasm-float-arithmetic-nan-p float)

;;; capabilities
*engine-capabilities*                         ; ((keyword description . operations) …)
(known-capabilities) (capability-description c) (capability-operations c) (operation-capability op)
(engine-capabilities engine) → list of keywords                                ; engine, default ()
(engine-capability-p engine capability) → boolean
(require-capability engine capability &optional operation) → NIL
  ;; signals wasm-not-supported unless ENGINE has CAPABILITY; OPERATION defaults to CAPABILITY
```

Example:

```lisp
(defvar *m* (stack-wasm:read-wat "(module
  (import \"host\" \"log\" (func $log (param i32)))
  (memory (export \"mem\") 1)
  (global $n (export \"n\") (mut i32) (i32.const 0))
  (func (export \"add\") (param i32 i32) (result i32)
    (call $log (local.get 0))
    (i32.add (local.get 0) (local.get 1))))"))

(defvar *i* (stack-wasm:instantiate *engine* *m*   ; *engine*: e.g. a wasm-backend-lisp engine
              :imports `(("host" . (("log" . ,(stack-wasm:make-host-function
                                               '((:i32) ()) (lambda (x) (print x) (values))))))))))

(stack-wasm:invoke *i* "add" '(#xFFFFFFFF 2))                 ; → (1)   unsigned in, signed out
(stack-wasm:invoke *i* "add" '(1 2) :fuel 100)                ; on an engine with :fuel
(setf (stack-wasm:global-value (stack-wasm:instance-export *i* "n")) 5)
(stack-wasm:memory-write (stack-wasm:instance-export *i* "mem") 0 #(1 2 3))
(stack-wasm:memory-read (stack-wasm:instance-export *i* "mem") 0 3)   ; → #(1 2 3)
(handler-case (stack-wasm:invoke *i* "add" '(1))
  (stack-wasm:wasm-value-error (c) (stack-wasm:wasm-value-error-message c)))  ; → "arity mismatch…"
```

### Values

| Wasm type | Lisp value in (args, `setf`, host results) | Lisp value out (results, state, host args) |
|-----------|---------------------------------------------|---------------------------------------------|
| `i32` / `i64` | an integer in the signed or the unsigned range (−2³¹ … 2³²−1, −2⁶³ … 2⁶⁴−1) | the signed integer, as the model stores `i32.const` |
| `f32` / `f64` | a `wasm-float` of that kind (bits kept as they are), or any real, rounded to nearest-even from its exact rational value (overflow gives ±infinity; a float `-0.0` stays negative zero) | a `wasm-float` of that kind, always |
| `funcref` | `:null`, or a `function-extern` (an instance's function or a host-function) | the same |
| `externref` | `:null`, or any other Lisp object (kept as it is, EQ) | the same |

- `wasm-float` is a structure: `kind` (`:f32` / `:f64`) and `bits` (the IEEE pattern as an unsigned integer, as the model stores `f32.const`). Two of them are `EQUALP` exactly when kind and bits are equal. `wasm-float-number` gives the host float for finite values (`-0.0` included) and a keyword for infinities and NaNs, so no NaN payload ever passes through a host float.
- Canonical NaN: exponent all ones, payload exactly the quiet bit (`#x7FC00000` / `#xFFC00000`, f64 alike); arithmetic NaN: exponent all ones and the quiet bit set. Sign ignored, as in the spec.
- A value that does not fit signals `wasm-value-error` ("type mismatch"); a wrong number of arguments or host results signals it with "arity mismatch". No rounding of integers, no float for an integer type, no `wasm-float` of the other kind.
- `wasm-value-equal`: integers by `=`, wasm-floats by kind and bits, everything else by `EQL`.
- Results are a list, not multiple values: a function may return more values than `multiple-values-limit` guarantees (20). Host functions return multiple values (their result lists are short and written by hand).

### Conditions and restarts

| Condition | Parent | Readers | Restarts |
|-----------|--------|---------|----------|
| `wasm-trap` | `wasm-error` | `wasm-trap-message`, `-instance`, `-field`, `-index`, `-instruction`, `-path` | none in this slice (#2) |
| `wasm-unreachable` | `wasm-trap` | message `"unreachable executed"` | |
| `wasm-out-of-bounds` | `wasm-trap` | — | |
| `wasm-memory-out-of-bounds` | `wasm-out-of-bounds` | `"out of bounds memory access"` | |
| `wasm-table-out-of-bounds` | `wasm-out-of-bounds` | `"out of bounds table access"` | |
| `wasm-integer-divide-by-zero` | `wasm-trap` | `"integer divide by zero"` | |
| `wasm-integer-overflow` | `wasm-trap` | `"integer overflow"` | |
| `wasm-invalid-conversion` | `wasm-trap` | `"invalid conversion to integer"` | |
| `wasm-indirect-call-type-mismatch` | `wasm-trap` | `"indirect call type mismatch"` | |
| `wasm-undefined-element` | `wasm-trap` | `wasm-trap-element`; `"undefined element N"` | |
| `wasm-uninitialized-element` | `wasm-trap` | `wasm-trap-element`; `"uninitialized element N"` | |
| `wasm-exhaustion` | `wasm-trap` | — | |
| `wasm-call-stack-exhausted` | `wasm-exhaustion` | `"call stack exhausted"` | |
| `wasm-fuel-exhausted` | `wasm-exhaustion` | `"fuel exhausted"` | |
| `wasm-host-error` | `wasm-error` | `wasm-host-error-cause`, `-function`, `-arguments` | `use-value` (a list of results) |
| `wasm-link-error` | `wasm-error` | `wasm-link-error-message`, `-import`, `-extern` | `use-value` (an extern) |
| `wasm-value-error` | `wasm-error` | `wasm-value-error-message`, `-value`, `-type` | — |
| `wasm-access-error` | `wasm-error` | `wasm-access-error-message`, `-object` | — |
| `wasm-not-supported` | `wasm-error` | `wasm-not-supported-operation`, `-capability` | — |

- Trap initargs: `:instance :field :index :instruction :path :message`, and `:element` (an integer) for the two element traps. `field`, `index`, `instruction` and `path` say where, as in `wasm-validation-error`: the field running (a `func`, or the `data-segment` / `element-segment` being applied at instantiation, EQ to the module's node), an `idx` naming it (value and `$name`), the instruction node (EQ to the one in the body) and its path (`(:body 2)`, `(:body 1 :else 0)`). Each is NIL when not known.
- `wasm-trap-message` is the `:message` given, else the class's text above; for the element traps followed by a space and the element index when `:element` is given (`"uninitialized element 2"`). The spec suite's `assert_trap` and `assert_exhaustion` texts are prefixes of these messages: `"unreachable"`, `"out of bounds memory access"`, `"out of bounds table access"`, `"integer divide by zero"`, `"integer overflow"`, `"invalid conversion to integer"`, `"indirect call type mismatch"`, `"undefined element"`, `"uninitialized element"`, `"uninitialized element 2"`, `"call stack exhausted"`. The report starts with the message, then where (`func 1 $f, unreachable (body 3)` as in slice 3) when known.
- **A trap is signalled at the trap site**, with `error`, while the wasm stack is in place: handlers run before anything unwinds. Restarts of a trap (abort, retry, return from or restart a frame, use a value) and the frames of the stopped call are #2's; until then a trap has no restarts.
- **Host errors.** A host function's Lisp `error` that is not a `wasm-trap`, `wasm-host-error` or `wasm-not-supported` (those pass through as they are, from a nested call) is signalled again as `wasm-host-error` from a handler of the original, so the host function's own restarts stay available to a handler of `wasm-host-error`. `cause` is the original condition, `function` the host-function, `arguments` its wasm values. `use-value` (results, a list, converted against the host function's result types) returns those from the host function instead, visible with the condition (`(find-restart 'use-value c)`).
- Host results are converted with `to-wasm-value` against the host function's result types (a real for an `f32` becomes a `wasm-float`); results that do not fit signal `wasm-value-error`.
- **Link errors.** `message` is exactly `"unknown import"` (no such module or name) or `"incompatible import type"` (kind or type does not match), the spec's `assert_unlinkable` texts; the report adds `"module" "name"`. `import` is the `wasm-import` field (EQ to the module's), `extern` what the provider had (NIL for an unknown import). Matching is the spec's extern subtyping: functions with equal types; tables with equal ref types and limits matching; memories with limits matching (provider min ≥ import min; when the import has a max, the provider has one and it is ≤); globals with equal mutability and value type. `use-value` (an extern) uses that extern for the import, checked again.
- **Access errors** are a host's misuse of an instance, not traps: `"unknown export"`, `"unknown function N"`, `"not a function"`, `"global is immutable"`, `"out of bounds memory access"`, `"out of bounds table access"` (message prefixes). `object` is the instance or extern.
- `wasm-not-supported`: report `This engine does not support <operation>`; `operation` the function symbol, `capability` the keyword.

### Capabilities

| Capability | Description | Operations |
|------------|-------------|------------|
| `:fuel` | Calls take a fuel bound (`:fuel` of `invoke` / `call-function`, `engine-fuel`); running out signals `wasm-fuel-exhausted` | — |
| `:live-frames` | A trap or host error leaves the frames of the stopped call readable while it is signalled (#2) | `call-frames` |
| `:step` | Step into, over, out; breakpoints (#2) | `step-call` |
| `:interrupt` | Stop a running call from another thread; it stops as a trap does (#2) | `interrupt-call` |
| `:redefine` | Add or redefine fields of a live instance; running callers see a redefined function (#2) | `redefine-fields` |
| `:snapshot` | Save an idle instance as a standard module (#3) | `snapshot-instance` |

- Same shape as `repl-protocol`: `*engine-capabilities*` holds `(keyword description . operations)`; `known-capabilities` lists the keywords in table order; `operation-capability` maps an operation back.
- `call-frames`, `step-call`, `interrupt-call`, `redefine-fields`, `snapshot-instance` are **reserved**: exported generic functions with lambda list `(object &rest args)` and a default method (on T) that signals `wasm-not-supported` with the operation and its capability. Their real lambda lists, values and semantics belong to #2 and #3, which may change these lambda lists.
- Stack depth has no capability: every engine bounds it.

### Limits

- Every call is bounded in depth: at most `max-depth` wasm frames (of the outermost `invoke` / `call-function` and its nested calls); the call that would go deeper signals `wasm-call-stack-exhausted`. Never a Lisp stack overflow.
- Fuel, on engines with `:fuel`: at least one unit per instruction executed, so every loop and recursion consumes it; a call that runs out signals `wasm-fuel-exhausted`. `NIL` = no fuel bound.
- Per engine (`:max-depth`, `:fuel` initargs, `setf`-able accessors) and per call (`invoke` / `call-function` keywords, which win). Default depth 10000, default fuel NIL.

### Conformance system

`wasm-protocol/conformance` (secondary system in `wasm-protocol.asd`, package `wasm-protocol/conformance`), for any engine:

```lisp
(run-wast source engine &key name registry output) → wast-report
  ;; SOURCE: a pathname, a string (script text) or a list of wast-command.
  ;; NAME: for the report; default the file name ("i32.wast"), else "wast".
  ;; REGISTRY: alist (name . instance) of more modules to import from.
  ;; OUTPUT: stream for the spectest print functions (default: discarded).
(run-wast-files files engine &key registry output) → list of wast-report    ; one per file
(make-spectest engine &key output) → wasm-instance                        ; the spectest module
(spec-fixture-directory) → pathname     ; the frozen wg-2.0 suite shipped in this repo (tests/fixtures/spec/)
(spec-fixture-files) → list of the 90 .wast pathnames, sorted by name

wast-report: wast-report-name, wast-report-kinds (command kinds in order of first appearance),
  (wast-report-passed report kind), (wast-report-total report kind),
  wast-report-failures (list of wast-failure, in script order), wast-report-summary
wast-failure: wast-failure-line, wast-failure-kind, wast-failure-reason (a string)
```

- Commands, each counted under its kind (`wast-command-kind`): `module` passes when it instantiates (validated; named by its `$id`; becomes the current module); `register` when its instance exists (later modules import from it by that name); `invoke` / `get` when the action returns; `assert_return` when the results equal the expected values (`i32` / `i64` by value, floats by bits, `nan:canonical` / `nan:arithmetic` by the predicates, `ref.null` by `:null`, `ref.extern N` by `EQL` to N); `assert_trap` when the action or the module's instantiation signals a `wasm-trap` whose message starts with the text; `assert_exhaustion` the same with `wasm-call-stack-exhausted`; `assert_uninstantiable` like `assert_trap` on a module; `assert_unlinkable` when instantiation signals `wasm-link-error` whose message starts with the text; `assert_invalid` when the module (text, or binary read with `read-wasm`) signals `wasm-validation-error` from `validate-module` whose message starts with the text; `assert_malformed` when `read-wat` (quote) or `read-wasm` (binary) signals `wat-syntax-error` / `wasm-binary-error` (message not compared).
- `assert_malformed` and `assert_invalid` never touch the engine. Modules of assertions never become current or named.
- Action arguments: `i32.const` / `i64.const` the integer, floats `make-wasm-float` of the bits, `ref.null` `:null`, `ref.extern N` the integer N as the host value.
- A module that fails leaves no current module: later actions without a module name fail with reason "no module".
- Any error or other serious condition of one command (an engine bug, an unsupported instruction) is a failure of that command with the condition's text as reason; the run goes on. A script that does not read is one failure of kind `:script` and an otherwise empty report. Nothing in a file aborts the run. Time and fuel bounds are the caller's: an engine made with `:fuel` (and `:max-depth`) bounds every call.
- Summary: `"<name>: <kind> <passed>/<total>, …"`, kinds in `wast-report-kinds` order, spelled as in the script (`assert_return`): `"i32.wast: module 1/1, assert_return 374/374, assert_trap 10/10"`.
- `spectest` (registered as `"spectest"` in every run, fresh per file): `print`, `print_i32` `[i32]`, `print_i64` `[i64]`, `print_f32` `[f32]`, `print_f64` `[f64]`, `print_i32_f32` `[i32 f32]`, `print_f64_f64` `[f64 f64]` (no results; with OUTPUT each call writes one line that starts with the function's name), immutable globals `global_i32` 666, `global_i64` 666, `global_f32` 666.6 (bits `#x4426A666`), `global_f64` 666.6 (bits `#x4084D4CCCCCCCCCD`), `table` 10 20 `funcref`, `memory` 1 2, as the reference interpreter's `spectest.ml`. Built with `instantiate` on ENGINE (a module plus host functions), so an engine needs nothing more for it.

### Default methods and the engine's part

| Who | What |
|-----|------|
| Protocol | `instantiate` (validation, import resolution and link errors), `invoke` (designators, argument conversion and arity, the `:fuel` capability check), `instance-export`, `extern-kind`, host functions and their `call-function`, value conversion, checks around state access (`setf` conversion and mutability, bounds), conditions, capabilities table and reserved operations, the conformance system |
| Engine | `engine-instantiate`, `call-function` on its functions, `instance-exports`, `instance-extern`, `extern-type`, `global-value` and its `setf`, `memory-size/-grow/-read/-write`, `table-size/-grow/-ref` and its `setf`, `engine-capabilities`, signalling traps, honouring depth and fuel |

### Locked decisions

| Decision | Choice |
|----------|--------|
| **Implementations** | Portable Common Lisp on SBCL, CCL, ECL and ABCL, protocol and engines (wasm-backend-lisp#1). No native library. |
| **Values** | Integers in signed or unsigned range, results signed; floats are `wasm-float` bit patterns on every Lisp (no host float carries a NaN payload); `:null` for null references; externrefs are any Lisp object; funcrefs are function externs. Results are lists, host results multiple values. |
| **Frames as data** | The state of a running call (frames, locals, operand stack, position) is plain data owned by the engine, never the Lisp stack: wasm calls do not recurse on the Lisp stack (wasm-backend-lisp#1). The protocol names no frame class in this slice; `call-frames` (#2) returns them. |
| **Calls through a cell** | A function is called through its cell, so a redefinition (#2, `redefine-fields`) is seen by running callers and by every export and table entry. Externs are handles to the cell, not to one body. |
| **Trap at the site** | Traps are signalled where they happen, with `error`, the wasm stack still in place; no engine catches its own trap to signal it again after unwinding. Host errors likewise, from a handler of the original error. Restarts of traps come with #2. |
| **Bounded depth and fuel** | Stack depth and fuel are bounded and configurable per engine and per call; running out is `wasm-call-stack-exhausted` / `wasm-fuel-exhausted`, never a Lisp stack overflow or a hang. |
| **Small engine surface** | The engine implements only the "Engine" row above; everything that can be checked once (links, conversion, arity, mutability, bounds) is the protocol's, so a second engine (Wasmtime) adds the same few methods. |
| **Instances grow** | An instance is a CLOS object the engine subclasses; nothing in the protocol fixes its index spaces' sizes, so #2 adds and redefines fields of a live instance and #3 reads them back through `instance-extern`. |
| **Reserved names** | `call-frames`, `step-call`, `interrupt-call`, `redefine-fields`, `snapshot-instance` and the capabilities `:live-frames :step :interrupt :redefine :snapshot` are taken; #2 and #3 specify them. |
| **3.0 room** ([#4](https://github.com/egao1980/wasm-protocol/issues/4)) | Tail calls replace the top frame (depth does not grow); exceptions unwind the engine's frame stack to a handler, and an uncaught one becomes a new `wasm-error` subclass carrying the tag and values; GC references are Lisp objects passed as they are (like externrefs), `i31` an integer; `v128` gets a value struct like `wasm-float` (kind `:v128`, bits an integer); several memories and tables are already addressed by index through `instance-extern`, memory64 addresses are integers. New kinds (`:tag`) join `extern-kind`. |
| **Conformance** | The protocol owns the runner and `spectest`; `assert_malformed` and `assert_invalid` are decided by `read-wat` / `read-wasm` / `validate-module`, never the engine. A command never aborts a file. The fixtures ship in the package (`spec-fixture-files`) so engines test through the public interface. |
| **Dependencies** | None new. |

### Check

- Hand-written Rove cases for every item above, run against a small test engine in `tests/test-engine.lisp` (a tree-walking test double over a few instructions; the real interpreter is wasm-backend-lisp's): values and conversions, instantiation and each link error, calls, state access, every trap class and its message, host errors and their restarts, capabilities and not-supported, limits, `spectest`, the runner's counts and report over hand-written scripts in `tests/fixtures/engine/`.
- The runner over all 90 spec fixtures with the test engine: every file reports (no abort), every `assert_malformed` (1300) and `assert_invalid` (1477) passes, and each kind's total equals the number of such commands in the file.
- The interpreter (wasm-backend-lisp#1) is the runner's first real user: every `assert_return`, `assert_trap`, `assert_exhaustion` and `assert_unlinkable` of the suite.
- Tests: 67 `deftest`s in package `wasm-protocol/engine-tests` (files `tests/engine-*.lisp`, test double `tests/test-engine.lisp`), part of `wasm-protocol/tests`. Cross-check done when the contract was written: a throwaway prototype of this section (not committed) passed all 67, the whole suite over the 90 fixtures in under a second.

---

### Telemetry (0.23.0)

`read-wasm`, `validate-module`, `instantiate` and `snapshot-instance` open a `telemetry-protocol` span, kind `:internal`: `wasm.read` (`wasm.octets`, `wasm.compact`; not the time to get the octets), `wasm.validate` (`wasm.fields`), `wasm.instantiate` (`wasm.imports`; the validation span is its child), `wasm.snapshot`. An error ends the span as `:error`. Calls and memory access have none. Without a backend a span costs under 1 us.

## Slice 4b: the interpreter (wasm-backend-lisp)

Scope: [wasm-backend-lisp#1](https://github.com/egao1980/wasm-backend-lisp/issues/1). An engine for the slice-4 protocol that runs WebAssembly **2.0 without SIMD**: every instruction the slice-3 validator accepts, imports and exports of every kind, segments and start, traps, depth and fuel. Not here: frames, restarts of traps, stepping, interrupt, redefinition ([#2](https://github.com/egao1980/wasm-backend-lisp/issues/2)); snapshots ([#3](https://github.com/egao1980/wasm-backend-lisp/issues/3)); 3.0 instructions ([wasm-protocol#4](https://github.com/egao1980/wasm-protocol/issues/4)); SIMD; speed. The design must not shut out any of these (locked rows below).

### Surface

The package `wasm-backend-lisp` exports one symbol in this slice:

```lisp
(defclass lisp-engine (wasm-engine) ())
  ;; initargs :max-depth (default 10000) :fuel (default NIL), inherited; accessors
  ;; engine-max-depth, engine-fuel (setf-able) as in slice 4.
(engine-capabilities (make-instance 'lisp-engine)) → (:fuel)
```

Everything else is the protocol: `instantiate`, `invoke`, `call-function`, `instance-exports` / `-export` / `-extern`, `extern-type`, `global-value`, `memory-*`, `table-*`, host functions, the conditions. The engine's instance and extern classes subclass `wasm-instance`, `function-extern`, `global-extern`, `memory-extern`, `table-extern` and stay internal; a test or a caller never names them.

```lisp
(defvar *e* (make-instance 'wasm-backend-lisp:lisp-engine :max-depth 100000))
(defvar *i* (stack-wasm:instantiate *e* (stack-wasm:read-wat "(module
  (func $down (export \"down\") (param i32) (result i32)
    (if (result i32) (i32.eqz (local.get 0)) (then (i32.const 0))
      (else (call $down (i32.sub (local.get 0) (i32.const 1)))))))")))
(stack-wasm:invoke *i* "down" '(50000))              ; → (0), 50 001 wasm frames, no Lisp recursion
(stack-wasm:invoke *i* "down" '(200000))             ; signals wasm-call-stack-exhausted
(stack-wasm:invoke *i* "down" '(3) :fuel 10)         ; signals wasm-fuel-exhausted
```

`call-frames`, `step-call`, `interrupt-call`, `redefine-fields`, `snapshot-instance` keep the protocol's default (`wasm-not-supported`) until #2 and #3.

### Execution model

- **Frame stack as data.** A running call is a stack of frame records, each with its function (the cell, below), its locals (a vector), its operand values and its position (the instruction node and its path, as traps report it), plus the label (control) entries of its open blocks. `call` pushes a frame and the interpreter loop goes on with it; `return` and the end of a body pop it. No wasm call is a Lisp call: the depth of the Lisp stack does not grow with wasm depth (only a host function, a Lisp function, adds Lisp frames, and a call back into wasm from it starts one more interpreter loop on top). The loop's state is reachable from one object per running call, so #2 can read and change it while a trap is signalled, and #3 can check that no call is running.
- **Cells.** Each function of an instance (defined or imported) has one cell: the object `instance-extern`, `instance-export`, `ref.func`, table elements and imports hand out (EQ every time). `call`, `call_indirect`, exports and tables reach the body through the cell at the moment of the call, never a body or a closure captured earlier. #2 redefines a function by changing its cell.
- **Nested calls.** A host function that calls into wasm (`invoke` / `call-function` on the same thread while a call of the same engine runs) runs on top of the running call: its frames count toward that call's depth, its instructions toward that call's fuel, and its own `:fuel` / `:max-depth` are ignored (slice 4). A host function is not a wasm frame. The same holds for a call made from a handler of a trap: the stopped call's frames are still there and count.
- **Traps.** Signalled with `error` from the interpreter loop at the instruction that traps, before any frame is popped (handlers run with the wasm stack and every host frame between in place). Initargs: `:instance`, `:field` (the `func` node running, EQ to the module's; for segments and start at instantiation the `data-segment`, `element-segment` or start `func`), `:index` (an `idx`: index in its space, imports first, and `$name`), `:instruction` (the node, EQ to the body's), `:path` (`(:body 2)`, `(:body 1 :else 0)`), `:element` for the two element traps. No `:message`: the class text is the message (`"undefined element 5"`). A trap unwinds the frames of the call only when the handler stack lets it go past the call.
- **Depth.** At most `max-depth` wasm frames in a call and its nested calls. The call that would push one more frame signals `wasm-call-stack-exhausted` with the caller as field and the `call` / `call_indirect` as instruction (the outermost call itself over the bound: the callee, no instruction). `max-depth` 10 runs `down(9)` (10 frames) and not `down(10)`.
- **Fuel.** One unit per instruction node executed: every instruction of the flat model counts once when it starts, including `block`, `loop`, `if`, `br`, `call` and `nop`; the end of a block or body and a branch back to a `loop` (which restarts the loop's body without executing `loop` again) cost nothing; entering a callee costs nothing beyond its `call`; a host function costs nothing beyond the `call`; bulk instructions (`memory.fill`, `table.copy` …) are one unit each. With fuel N exactly N instructions run; the next one signals `wasm-fuel-exhausted` before it runs (field, instruction and path are that instruction's). Fuel is per call: each outermost `invoke` / `call-function` starts with its own bound (`:fuel`, else `engine-fuel`), not a running total over the engine's life.
- **Instantiation.** In the spec's order: imports placed first in each index space, globals (constant expressions), tables, memories, exports, active element segments then active data segments in module order (an out-of-bounds segment traps with that segment as field and its index; segments applied before it stay applied), declarative element segments dropped, then the start function. Traps there are signalled from `instantiate`.

### Numbers

- **Integers.** `i32` / `i64` values are Lisp integers kept signed (as the protocol's values); every operation wraps modulo 2³² / 2⁶⁴ (`wasm-signed`), shift and rotate counts are taken modulo the width, division and remainder truncate toward zero; `i32.rem_s` of −2³¹ by −1 is 0, `i32.div_s` of it traps `integer overflow`.
- **Floats.** `f32` / `f64` values are the protocol's `wasm-float` structures (bit patterns) everywhere a value lives: operand stack, locals, globals, host arguments and results. Loads, stores, `local.*`, `global.*`, `select`, calls, `reinterpret`, `neg`, `abs` and `copysign` move bits unchanged (a signalling NaN stays signalling, its payload and sign kept).
- **Arithmetic** (`add sub mul div sqrt min max ceil floor trunc nearest`, `promote`, `demote`, `convert`) is IEEE 754 binary32 / binary64 with round-to-nearest-even in the operator's own precision, results bit-exact as the spec suite asserts them, the same on SBCL, CCL, ECL and ABCL. Signed zeros as IEEE: `-0 + -0 = -0`, `-0 + 0 = 0`, `min(0, -0) = -0`, `nearest(-0.5) = -0`, `sqrt(-0) = -0`. Overflow gives ±infinity, division by zero ±infinity, underflow subnormals or a signed zero; no host float trap (overflow, division by zero, invalid, inexact, underflow) ever escapes. How is the implementer's choice: special values (NaN, infinities, zeros) decided on the bits before any host arithmetic, and the rest either exact rationals rounded with the protocol's rounding, or host floats only where they cannot trap and give the correctly rounded result, or a per-Lisp float-trap mask in this repository (`#+sbcl` …, one function). No third-party float library.
- **NaN results (locked, deterministic).** When an arithmetic operator's result is NaN: if an operand is a NaN, the result is the first NaN operand (left to right) with its quiet bit set, sign and payload otherwise kept (`f32.add nan:0x200001 1.0` → `nan:0x600001`); if no operand is a NaN (`0/0`, `inf − inf`, `0 × inf`, `sqrt(−1)`) the result is the positive canonical NaN (`#x7FC00000` / `#x7FF8000000000000`). This satisfies the spec (canonical in → canonical out, else arithmetic) and makes results the same on every Lisp, which #3's saved state relies on. `f64.promote_f32` of a NaN: sign kept, quiet bit set, the 23-bit payload in the top of the 52-bit one; `f32.demote_f64`: sign kept, quiet bit set, the top 23 bits of the payload. Canonical stays canonical both ways.
- **Comparisons** with a NaN are false (`ne` true); `0 = -0`.
- **Conversions to integers.** `trunc` of a NaN traps `invalid conversion to integer`, out of range (after truncation) `integer overflow`; `trunc_sat` saturates and maps NaN to 0.
- **Memory** is a vector of octets, little-endian for every load and store, `memory-read` / `memory-write` see the same octets; a page is 65536 octets, at most 65536 pages, new pages zero. An access is in bounds when `address + offset + width ≤ size` with the address taken as unsigned 32-bit.

### Conditions and restarts

None new. The engine signals the protocol's traps and `wasm-call-stack-exhausted` / `wasm-fuel-exhausted` as above; host errors, link errors, value and access errors are the protocol's. Traps have no restarts in this slice (#2).

### Locked decisions

| Decision | Choice |
|----------|--------|
| **Implementations** | Portable Common Lisp on SBCL, CCL, ECL and ABCL (CI runs all four). No native library, no helper process. Per-Lisp code only behind reader conditionals in one place per concern (float traps), never `sb-*` in shared code paths. |
| **Own frame stack** | Wasm calls never recurse on the Lisp stack. The state of a running call (frames, locals, operand stack, position, open labels) is plain data owned by the interpreter: #2 (frames, eval in frame, return from / restart a frame, stepping, interrupt) and #3 (saving an idle instance) build on it. Blocks and branches inside one function do not recurse either: a branch is a jump in the loop, never a Lisp `throw` per branch through a nest of Lisp frames per block. |
| **Calls through a cell** | Every function is reached through its cell at the moment of the call (`call`, `call_indirect`, exports, tables, imports), so a redefinition (#2) is seen by running callers and by every extern. One extern per function, EQ everywhere it is handed out. |
| **Trap at the site** | A trap is signalled by `error` with the wasm stack and the host frames between still in place; the interpreter never catches its own trap to signal it again later. A call from a handler runs on top of the stopped call (depth and fuel count). |
| **Bounded depth and fuel** | Depth and fuel bounded and configurable per engine and per call (slice 4). Running out is `wasm-call-stack-exhausted` / `wasm-fuel-exhausted`, never a Lisp stack overflow, a heap exhaustion from runaway recursion within `max-depth`, or a hang. Fuel counting as in the execution model, exact. |
| **Exact numbers** | Integers wrap; floats are bit patterns; arithmetic is correctly rounded IEEE in the operator's precision; the NaN rule above; no host float trap escapes; little-endian memory. Results agree bit for bit with the spec suite on all four Lisps. |
| **Capabilities** | `(:fuel)` in this slice. `:live-frames`, `:step`, `:interrupt`, `:redefine` come with #2, `:snapshot` with #3. |
| **Atomics** | Anything shared between threads (#2's interrupt flag, a stop request) goes through [`atomic-protocol`](https://github.com/egao1980/atomic-protocol) / `concurrency-protocol`, never `sb-*` or bordeaux-threads. This slice has no shared state. |
| **3.0 room** ([wasm-protocol#4](https://github.com/egao1980/wasm-protocol/issues/4)) | Tail calls replace the top frame in place (depth does not grow). Exceptions unwind the frame stack to the frame with a matching `try_table` handler; an uncaught one leaves the call as the protocol's new condition. GC objects (structs, arrays) are Lisp objects on the operand stack and in locals, collected by the Lisp GC; `i31` an integer. `v128` is one more value struct. Every memory and table instruction already goes through its memory / table index (several memories), and the address width comes from the limits' address type (memory64). Opcode dispatch is data keyed by op (new opcodes add entries). |
| **Speed** | Not a goal. No precompilation is required; the interpreter may walk the model's nodes. Report the numbers of a simple benchmark (e.g. `fac` and a loop of 10⁶ iterations on each Lisp) in the PR, without a target. |
| **Dependencies** | `wasm-protocol` ≥ 0.4.0 only; the tests add `wasm-protocol/conformance` and `rove`. No third-party systems. |

### Check

Rove, `wasm-backend-lisp/tests` (package `wasm-backend-lisp/tests`), public interface only:

- `tests/engine.lisp` (8): the class and its capabilities; instantiate and invoke (by name, index, extern; several results; i32 / i64 wrap; externref EQ); exports in order with kinds, EQ externs, imports as linked, funcref results and table elements EQ to the export, `extern-type` of each kind with current sizes; state (globals both ways, immutable refused, memory read / write / grow from host and wasm, bounds, new pages zero, past the maximum NIL / −1, tables get / set / grow, a host function in a table called by `call_indirect`); host functions calling back into wasm (50 alternations); host errors and `use-value` through wasm; linking between two instances (shared function, mutable global, memory, table; link errors against the provider's current memory size); start, active and passive data.
- `tests/traps.lisp` (5): every trap class with exact message, instance, field (EQ), index (value and `$name`), instruction (EQ) and path, inside blocks and else arms and in a callee; traps of instantiation (data, element segment, start); a trap of nested wasm passes through a host function unchanged; **at the site**: inside the handler the host function between is still running (its special binding in effect, its `unwind-protect` cleanup not yet run), and a call made from the handler of a trap 50 frames deep with `:max-depth 60` has exactly 10 frames left.
- `tests/limits.lisp` (6): 50 001 frames complete with `:max-depth 100000` and 200 001 signal `wasm-call-stack-exhausted` (no Lisp stack overflow, all four Lisps); the depth bound exact (10 frames in 10, the 11th signals, caller and `call` named); per-call bounds win and `setf` of the engine's; depth and fuel count through host callbacks with the nested call's own bounds ignored; fuel exact (`count(3)` = 16 instructions: 16 units run it, 15 stop at its last `br_if`; a call adds its `call` and argument); endless loops and recursion stop; per-call fuel, not a running total.
- `tests/numbers.lisp` (2 + 91 rows): NaN payloads, signalling NaNs, −0, infinities and subnormals through params, locals, globals, memory, `select`, `call`, `call_indirect`, host functions and constants; little-endian stores and loads; `numeric-operators/0..90`: one row per case of the NaN rule, bitwise sign operators, signed zeros, round-to-even in f32 and f64, overflow / underflow / division by zero, conversions (promote, demote with the overflow tie, convert, trunc_sat, reinterpret) and integer wraparound.
- `tests/spec.lisp` (90): `spec-suite/<file>` runs `run-wast` with `(make-instance 'lisp-engine :fuel 100000000)` over each of the 90 frozen wg-2.0 files (`spec-fixture-files`); every kind passes N of N and the report has no failures. Each file prints `<file>: <kind> N of M`. Totals over the suite: module 1126, register 21, invoke 155, assert_return 21453, assert_trap 2388, assert_exhaustion 15, assert_unlinkable 83, assert_malformed 1300, assert_invalid 1477 (no assert_uninstantiable in 2.0). Skip list (`*spec-skips*`): empty; any future entry is a row with its reason. The fuel bound is a hang guard only: no spec call comes near 10⁸ instructions, and a `wasm-fuel-exhausted` fails its command.
- Contract state: 196 of 202 tests fail for the missing interpreter (no `engine-instantiate` method; the capabilities assertion). The 7 spec files with only `assert_malformed` / `assert_invalid` (obsolete-keywords, table-sub, unreached-invalid, utf8-custom-section-id, utf8-import-field, utf8-import-module, utf8-invalid-encoding) pass already: the protocol decides them. A throwaway prototype (Lisp-recursive, not committed) passed every hand-written test except the 50 000-frame one, which overflowed its Lisp stack as intended.
- **Time.** The prototype ran the whole suite in 2.4 s on SBCL; the heaviest files were `memory_grow`, `skip-stack-guard-page` (10 assertions, each 10 000 frames of 1 056 `i64` locals: about 10⁷ local slots live at once, 10⁸ allocated over the file), `memory_fill`, `memory_copy`, `call_indirect`. Expect ABCL to be 10–50× slower and `skip-stack-guard-page` to take the longest there (tens of seconds; nothing is dropped for it). Frame locals should be allocated per frame and freed with it, so `skip-stack-guard-page` stays within the default heap of each Lisp.

---

## Slice 5: the debugger (protocol)

Scope: the engine operations a live debugger needs, so `repl-backend-wasm` (slice 7) maps them onto [`repl-protocol`](repl.md) without glue: a stop with the stack live, backtrace, frame locals, eval in frame, restarts (abort, retry, return from a frame, restart a frame, use a value), stepping and breakpoints, interrupt, and redefinition of a live instance ([wasm-protocol#19](https://github.com/egao1980/wasm-protocol/issues/19), protocol part of [wasm-backend-lisp#2](https://github.com/egao1980/wasm-backend-lisp/issues/2)). Also the module's type index space ([wasm-protocol#18](https://github.com/egao1980/wasm-protocol/issues/18)), which redefinition needs. The reserved names of slice 4 get their real lambda lists here. Not here: the interpreter's part (slice 5b), snapshots ([wasm-backend-lisp#3](https://github.com/egao1980/wasm-backend-lisp/issues/3)), REPL input rules (slice 7).

### Surface

```lisp
;;; running calls                                                     capability
(defclass wasm-call () …)            ; abstract; engines subclass it. One per outermost
                                     ; invoke / call-function / step-call; a nested call
                                     ; (host function calling back) joins it.
(call-engine call) → engine                                            ; engine
(call-fuel call) → fuel left or NIL; (setf (call-fuel call) n)         ; engine
(call-max-depth call) → bound; (setf (call-max-depth call) n)          ; engine
(call-depth call) → wasm frames now on the call's stack                ; engine
*current-call*                       ; the innermost call running on this thread, or NIL.
                                     ; Engines bind it while their code runs.
(engine-calls engine) → list of the calls running now, all threads    ; engine, default ()
(call-frames call &key (start 0) end) → list of wasm-frame, innermost first   :live-frames

;;; frames: views of one activation, owned by the engine
(defclass wasm-frame () …)           ; abstract; engines subclass it
(frame-call frame) (frame-instance frame)                              ; engine
(frame-function frame) → the function extern (the cell)                ; engine
(frame-func frame) → the func node this activation runs (EQ to the module's
                     field it entered with; a later redefinition does not change it)
(frame-instruction frame) → the instruction node about to run (EQ to the body's),
                            or NIL at the end of the body              ; engine
(frame-path frame) → its path, as wasm-trap-path: (:body 2), (:body 1 :else 0)   ; engine
(frame-locals frame) → fresh list of values, params first              ; engine
(frame-local frame local) → value; (setf (frame-local frame local) value)
  ;; Engine methods on an integer LOCAL; protocol :around: LOCAL may be a name string
  ;; ("x" for $x); unknown → wasm-access-error "unknown local"; setf converts VALUE with
  ;; to-wasm-value against the local's type.
(frame-local-names frame) → list, one name string or NIL per local, params first  ; protocol
(frame-local-types frame) → list of val-types, params first             ; protocol
(frame-operands frame) → fresh list of the frame's operand values, bottom first   ; engine
(frame-entry-p frame) → true for a frame entered from Lisp (the outermost, or a host
                        function calling back)                          ; engine
(frame-live-p frame) → true while the activation is on its call's stack ; engine
(frame-description frame) → "func 1 $f, i32.div_s (body 3)"           ; protocol
(eval-in-frame frame source) → list of values                          :live-frames
  ;; SOURCE: WAT instructions (string) or a list of instruction nodes. Protocol: reads
  ;; the string with read-wat-input :module (instance-module …) :func (frame-func …)
  ;; (kind :instructions, else wasm-access-error "not instructions"), types it with
  ;; type-instructions :module … :locals (frame-local-types …); a sequence that takes
  ;; operands signals wasm-validation-error "type mismatch" (expected the params,
  ;; actual ()). Then ENGINE-EVAL-IN-FRAME.
(engine-eval-in-frame frame instructions) → list of wasm values        ; engine
  ;; Runs INSTRUCTIONS on top of the call, in the thread of the call (else
  ;; wasm-access-error "not the call's thread"), as a body with FRAME's locals:
  ;; local.get / local.set / local.tee read and write them. Depth and fuel count toward
  ;; the call; a trap inside is a nested stop with its own restarts.

;;; restarts, invoked through these functions (CL style: name = restart name)
(retry-instruction &optional condition)       ; run the stopped instruction again
(restart-frame frame &optional condition)     ; re-enter FRAME with its original arguments
(return-from-frame frame values &optional condition)  ; VALUES: Lisp values, converted
(step-into &optional condition) (step-over &optional condition) (step-out &optional condition)
;; plus CL's use-value and continue. Each signals control-error when the restart is absent.

;;; stepping and breakpoints                                           :step
(step-call function args &key fuel max-depth on-start) → list of values ; engine
  ;; As call-function (ARGS wasm values), but the call stops (wasm-stepped) before its
  ;; first instruction. invoke takes :step t to call it with converted arguments.
(defclass wasm-breakpoint () …)      ; readers breakpoint-function, breakpoint-instruction
(add-breakpoint function &optional instruction) → wasm-breakpoint      ; engine
  ;; FUNCTION: a function extern of the engine. INSTRUCTION: a node of its current body
  ;; (EQ) or a path; NIL = before the first instruction of every call. No such node →
  ;; wasm-access-error "unknown instruction".
(remove-breakpoint breakpoint) → true when it was set                  ; engine
(engine-breakpoints engine) → list                                     ; engine, default ()

;;; interrupt                                                          :interrupt
(interrupt-call call) → true when CALL was running and will stop; NIL when it has
                        finished. Any thread.                          ; engine

;;; redefinition                                                       :redefine
(redefine-fields instance source &key replaces) → list of the fields read   ; protocol
  ;; SOURCE: WAT module fields (string), or a list of fields read with read-wat-input
  ;; :module (instance-module INSTANCE) :redefine t, REPLACES then its third value.
  ;; Then ENGINE-REDEFINE-FIELDS, and (instance-module INSTANCE) becomes a fresh module
  ;; with the merged fields (the old module object is not modified).
(engine-redefine-fields instance fields replaces module) → instance    ; engine

;;; type index space (#18)
(module-type-space module) → simple-vector of func-type, in index order  ; protocol
  ;; Declared types, then the implicit types the text format adds for inline type uses
  ;; that match none, in field order (function imports and functions, block types with
  ;; params or several results, call_indirect). The validator and binary writer use it.

;;; additions to slice 1 and 3
(read-wat-input source &key module redefine func)   ; FUNC (0.5.0): ids of locals ($x) resolve
                                                    ; against FUNC's params and locals. REDEFINE
                                                    ; and the third value are slice 1's (0.4.1):
                                                    ; ((new . old) ...) goes to validate-fields
                                                    ; :replaces
(type-instructions instructions &key module results locals)  ; LOCALS: list of val-types
                                                    ; the sequence's local.* see
(invoke instance function args &key fuel max-depth step)  ; STEP: call STEP-CALL
```

### Example: fix and continue

```lisp
(defvar *i* (stack-wasm:instantiate *e* (stack-wasm:read-wat "(module
  (func $avg (export \"avg\") (param $sum i32) (param $n i32) (result i32)
    (i32.div_s (local.get $sum) (local.get $n))))")))

(handler-bind ((stack-wasm:wasm-trap
                 (lambda (c)
                   (let ((frame (first (stack-wasm:call-frames (stack-wasm:wasm-stop-call c)))))
                     (stack-wasm:frame-description frame)   ; → "func 0 $avg, i32.div_s (body 2)"
                     (stack-wasm:frame-locals frame)        ; → (10 0)
                     (stack-wasm:frame-operands frame)      ; → (10 0)
                     (stack-wasm:eval-in-frame frame "(local.get $sum)")   ; → (10)
                     (stack-wasm:redefine-fields (stack-wasm:frame-instance frame)
                       "(func $avg (param $sum i32) (param $n i32) (result i32)
                          (if (result i32) (i32.eqz (local.get $n)) (then (i32.const 0))
                            (else (i32.div_s (local.get $sum) (local.get $n)))))")
                     (stack-wasm:restart-frame frame)))))
  (stack-wasm:invoke *i* "avg" '(10 0)))                  ; → (0)
```

### Stops

A **stop** is a condition signalled while the call's frames are in place. Its class has the `wasm-stop` mixin: reader `wasm-stop-call` (initarg `:call`), the `wasm-call` stopped, NIL when there is none (a trap of a segment at instantiation, or an engine without `:live-frames`).

| Condition | Parent | Signalled with | Restarts (with the condition) |
|-----------|--------|----------------|-------------------------------|
| `wasm-trap` (slice 4, now also `wasm-stop`) | `wasm-error`, `wasm-stop` | `error` | `retry-instruction`; `use-value` (a list of values for the instruction's results) except for `wasm-unreachable`, `wasm-fuel-exhausted`, `wasm-interrupted`; `restart-frame`, `return-from-frame` |
| `wasm-interrupted` | `wasm-trap` | `error` | `continue`, `step-into`, `step-over`, `step-out`, `restart-frame`, `return-from-frame` |
| `wasm-host-error` (slice 4, now also `wasm-stop`) | `wasm-error`, `wasm-stop` | `error`, from a handler of the original | `use-value` (host results, as before), `retry-instruction` (call the host function again), `restart-frame`, `return-from-frame` |
| `wasm-break` | `condition`, `wasm-stop` | `signal` | `continue`, `step-into`, `step-over`, `step-out`, `restart-frame`, `return-from-frame` |
| `wasm-stepped` | `wasm-break` | | |
| `wasm-breakpoint-reached` | `wasm-break` | | reader `wasm-break-breakpoint` |

- `wasm-interrupted` message `"interrupted"`. `wasm-break` report: `"stepped: <frame-description>"` / `"breakpoint: <frame-description>"`.
- A trap with no call (a segment at instantiation or applied by `redefine-fields`) has no restarts.
- **Restarts** are established by the engine around the signal and associated with the condition (`(find-restart 'restart-frame c)` finds them). Their names are exported by `wasm-protocol`, apart from CL's `use-value` and `continue`. ABORT is the caller's: unwinding past the call (CL `abort`, a `handler-case`, any non-local exit) ends it and leaves the engine and instance usable.
- `retry-instruction`: run the instruction that stopped again, from its operands (they are still on the stack). After a fix (memory grown, a global or local set, `(setf call-fuel)`, `(setf call-max-depth)`) the call goes on.
- `use-value` (VALUES, a list): the instruction is skipped, its operands popped, VALUES pushed as its results (converted against its result types; `wasm-value-error` before control leaves the stop when they do not fit).
- `restart-frame` (FRAME): every frame above FRAME is unwound (host functions between them too, their cleanups run); FRAME starts again with the arguments it was entered with, running the body its function's cell holds now (a redefinition is picked up). Fuel is not refunded.
- `return-from-frame` (FRAME VALUES): FRAME and everything above it are unwound; VALUES (Lisp values, converted against the function's results before anything unwinds) are FRAME's results. The caller goes past its call; for an entry frame the `call-function` / `invoke` that pushed it returns them.
- `continue`: the call goes on (a break or an interrupt), not stepping. `step-into`: stop (`wasm-stepped`) before the next instruction run in any frame. `step-over`: before the next instruction run in this frame or a frame below it (a call runs to its end). `step-out`: before the next instruction run in a frame below this one. Ends of blocks and bodies are not instructions. When no such instruction comes, the call finishes without a stop.
- A `wasm-break` nobody handles: `signal` returns and the call goes on as with `continue`. A break and a breakpoint at the same instruction: one stop, `wasm-breakpoint-reached`.
- A restart, a step or the handler returning resumes the call; frames stay live while their activations are on the stack (`frame-live-p`). A frame that has returned or unwound: its readers and `restart-frame` / `return-from-frame` signal `wasm-access-error` `"frame is not live"`.
- Readers of frames and calls work from any thread while the call is stopped (a debugger serving requests from other threads). Restarts and `eval-in-frame` run in the call's thread.

### Running calls, interrupt

- `*current-call*` is bound by the engine while it runs a call, including inside host functions it calls; the protocol's host-function `call-function` gives it as `:call` of `wasm-host-error`.
- `engine-calls` lists the calls running now (stopped ones included), so another thread finds what to interrupt.
- `interrupt-call` from any thread: the call stops with `wasm-interrupted` soon (before its next loop iteration or call at the latest), in its own thread, with its frames live. Inside a host function the stop comes when control is back in wasm. `continue` resumes.
- `(setf call-fuel)` / `(setf call-max-depth)` change the bounds of the running call (e.g. at a `wasm-fuel-exhausted` stop, then `retry-instruction`).

### Redefinition

`redefine-fields` (the protocol; capability `:redefine`, else `wasm-not-supported`):

1. Reads SOURCE with `read-wat-input :module (instance-module instance) :redefine t`; kind `:fields` (else `wasm-access-error` `"not module fields"`), and its third value is the `((new . old) ...)` alist passed as `:replaces` in step 3.
2. Refuses with `wasm-access-error`: an import (`"cannot add an import to a live instance"`), a start (`"cannot add a start to a live instance"`), and a redefinition that changes a type: function type (params and results, compared as the validator compares function types), global value type or mutability, table ref type (`"type of a live field cannot change"`). Other instances may be linked to the field; frames run it.
3. `validate-fields fields module :replaces replaces` (`wasm-validation-error` as in slice 3).
4. `engine-redefine-fields instance fields replaces merged-module`, then the instance's module is MERGED-MODULE: MODULE's fields with each OLD replaced by its NEW, the other fields appended.

What the engine does per kind:

| Field | Added | Redefined |
|-------|-------|-----------|
| `func` | a new function index and cell | the same cell (EQ extern) runs the new body from the next call; frames running the old body keep it until they return or are restarted |
| `global` | a new global, value from its init | the same global (EQ), value set from the new init |
| `memory` / `table` | a new one | the same extern; grown to the new minimum when larger; the maximum becomes the new one (smaller than the current size: `wasm-access-error` `"maximum below current size"`); contents kept |
| `data` / `elem` | a new segment | its contents replaced (no longer dropped) |
| | Active segments of the fields are applied as at instantiation, in field order (out of bounds: the trap, signalled from `redefine-fields`, segments before it applied; from the trap's signal on, `instance-module` is the merged module: the engine installed the functions and globals first ([wasm-protocol#22](https://github.com/egao1980/wasm-protocol/issues/22)). Any other error from the engine leaves the old module). | |
| `export` | added to `instance-exports` | — |
| `type` | the type space grows (implicit types of new fields too) | same type only |

### Capabilities

The slice-4 rows, with their operations now:

| Capability | Operations |
|------------|------------|
| `:live-frames` | `call-frames`, `eval-in-frame`, `restart-frame`, `return-from-frame` |
| `:step` | `step-call`, `add-breakpoint`, `remove-breakpoint` |
| `:interrupt` | `interrupt-call` |
| `:redefine` | `redefine-fields` |

- Each is a generic function whose default method signals `wasm-not-supported` with the operation and its capability (`eval-in-frame` and `redefine-fields` check the capability of the frame's or instance's engine first). `restart-frame` / `return-from-frame` are functions that invoke the restart; without it, `control-error`.
- `invoke … :step t` on an engine without `:step`: `wasm-not-supported` (operation `invoke`, capability `:step`).

### Locked decisions

| Decision | Choice |
|----------|--------|
| **Stops are conditions** | Every stop (trap, host error, interrupt, step, breakpoint) is a condition signalled where it happens with the frames in place; restarts are how the call goes on. No callback API, no stop queue, no second dialect. Errors stop with `error`, breaks with `signal` (an unhandled break goes on). |
| **Frames are views** | `wasm-frame` and `wasm-call` are classes engines subclass; their readers are generic functions. A frame is live while its activation is on the stack; nothing copies the stack. |
| **Restart names** | `retry-instruction`, `restart-frame`, `return-from-frame`, `step-into`, `step-over`, `step-out` exported from `wasm-protocol`; CL's `use-value`, `continue`; abort is the caller's. They map onto repl-protocol's restarts, `repl-restart-frame`, `repl-return-from-frame` and `repl-step` (`:into` / `:next` / `:out`). |
| **Types stay** | A redefinition keeps the field's type; adding a function with another type is how a signature changes. Running frames keep the body they entered with; restart picks up the new one. |
| **Protocol reads, engine runs** | Reading, validating and type checks of `eval-in-frame` and `redefine-fields`, value conversion, local names and descriptions are the protocol's; the engine runs code and changes its state (`engine-eval-in-frame`, `engine-redefine-fields`). |
| **Threads** | Interrupt flags and the list of running calls go through `atomic-protocol` / `concurrency-protocol`; never `sb-*` or bordeaux-threads. |
| **Dependencies** | None new in `wasm-protocol`. |

### Check

Rove, package `wasm-protocol/debug-tests` (files `tests/debug-*.lisp`, part of `wasm-protocol/tests`), against stub engines in the test files (an engine with canned calls and frames that records what the engine generic functions receive; the bare engine for not-supported): exports; capability rows and `operation-capability` of every operation; every default method's `wasm-not-supported`; condition classes, parents, readers and reports; restart functions find and invoke the restart with their arguments and signal `control-error` without it; `frame-local` by name, unknown local, setf conversion; `frame-local-names` / `-types` (inline params, a type use by index, locals); `frame-description`; `eval-in-frame` reading (locals by name), typing with locals, operands refused, not instructions, wrong thread passed to the engine untouched; `redefine-fields` (string and list input, each refusal, validation errors, the merged module, the old module untouched, the engine receiving fields and replaces); `invoke :step`; `wasm-host-error` carrying `*current-call*` and `retry-instruction`; `module-type-space` (declared, implicit, block types, call_indirect, imports) and the validator / writer unchanged on the spec fixtures; `read-wat-input :func`, `type-instructions :locals`.

---

## Slice 5b: the debugger in the interpreter (wasm-backend-lisp)

Scope: [wasm-backend-lisp#2](https://github.com/egao1980/wasm-backend-lisp/issues/2). `lisp-engine` implements slice 5 on its own frame stack. Not here: snapshots (#3), 3.0.

### Surface

No new exports. `(engine-capabilities (make-instance 'lisp-engine))` → `(:fuel :live-frames :step :interrupt :redefine)`. Everything is slice 5's protocol.

### Execution model

- A `wasm-call` per outermost call (the engine's subclass, over its run state); `*current-call*` bound for it; registered in `engine-calls` while it runs (atomic-protocol / concurrency-protocol).
- Frames keep the arguments they were entered with, for `restart-frame`.
- `restart-frame` and `return-from-frame` work for any frame of the call, also below host functions that called back into wasm: control goes to the interpreter loop that owns the frame, and the Lisp frames in between unwind.
- `use-value` and `retry-instruction` at the instruction that trapped; the operands are still on the stack when a trap is signalled (an instruction pops them only when it does not trap), or the engine restores them first.
- Breakpoints, stepping and interrupt cost a plain run one check per instruction at most (folded into the fuel check). The benchmark (recursive `fac(20)` per call, a 10⁶-iteration loop) is reported before and after in the PR; no more than 10% slower.
- Redefinition as slice 5's table; the instance's type space (`module-type-space`, from the protocol now: the copy in `store.lisp` goes) grows with the merged module.

### Locked decisions

| Decision | Choice |
|----------|--------|
| **Slice 4b rows** | All stay: own frame stack, calls through cells, trap at the site, bounded depth and fuel, exact numbers, portable on four Lisps. |
| **Spec suite** | The wg-2.0 conformance stays green on SBCL, CCL, ECL and ABCL. |
| **Threads** | Interrupt and the call registry through `atomic-protocol` / `concurrency-protocol` (dependencies of this system now), no `sb-*`. |
| **Speed** | A plain run (no breakpoints, not stepping, no interrupt) at most 10% slower than 0.1.0 on the benchmark. |

### Check

Rove, `wasm-backend-lisp/tests`, public interface only, new files `tests/debug-*.lisp`: capabilities; frames at a trap (function, func, instruction, path, locals, operands, entry-p, order, `call-depth`) inside blocks, an else arm, a callee, below a host function; frame liveness; locals by index and name, setf; eval in frame (read, write, call, trap inside, depth and fuel); each restart at each stop kind (retry after a fix, use-value, restart-frame of the top, a middle and an entry frame, return-from-frame of each, across a host function); `continue`; stepping sequences (into, over, out across calls and blocks; from `step-call` and `invoke :step`); breakpoints (entry, instruction, path, removal, after redefinition); interrupt of an endless loop from another thread, `continue` after it, `engine-calls`; redefinition of each field kind (add and replace, segments applied, exports, refusals pass through), cells EQ; fix-and-continue (trap, frames and locals, redefine, restart frame, the call finishes); a plain run after each stop kind leaves the engine usable.

### Shipped (0.2.0)

- Arguments stay on the operand stack below the callee's frame: `restart-frame` costs no copy per call; a caller's `frame-operands` end where the callee's arguments begin.
- One countdown per instruction covers fuel, interrupt, steps and breakpoints: an interrupt is seen within 4096 instructions (1 while stepping or with breakpoints set). Benchmark unchanged: `fac(20)` about 9 µs per call, the 10⁶ loop about 0.2 s (SBCL 2.6.11).
- The activation `eval-in-frame` runs in counts toward `call-depth` but is not listed by `call-frames`.
- Follow-ups: [wasm-protocol#22](https://github.com/egao1980/wasm-protocol/issues/22) (module after a segment trap in a redefinition), [#23](https://github.com/egao1980/wasm-protocol/issues/23) (export the value-list conversion; the backend keeps a 4-line copy), [#21](https://github.com/egao1980/wasm-protocol/issues/21) (two docstrings).

---

## Slice 6: snapshots (save an idle instance as a standard module)

Scope: [wasm-backend-lisp#3](https://github.com/egao1980/wasm-backend-lisp/issues/3). The user's words: "we should be able to save our wasm as reusable core / binary - preferably compatible with other runtimes". `snapshot-instance` turns a live, idle instance into a plain `wasm-module` that holds its current state; `write-wasm` saves it. The file is a standard 2.0 module: no custom section is needed to load it, `wasm-tools validate` passes, Node and Wasmtime run it as far as its imports allow; loaded back into an engine (`instantiate` with the same imports) it is an equal session. Names and comments travel in the `name` and `cl-stack.comments` sections as before. Not here: 3.0 (GC objects as global initialisers, a generated start for shared or cyclic ones, [#4](https://github.com/egao1980/wasm-protocol/issues/4)). **Shipped:** `wasm-protocol` 0.6.0 ([#24](https://github.com/egao1980/wasm-protocol/pull/24), with [#22](https://github.com/egao1980/wasm-protocol/issues/22)) and `wasm-backend-lisp` 0.3.0 ([#6](https://github.com/egao1980/wasm-backend-lisp/pull/6)): dropped state is kept apart from segment contents, so an empty passive segment is not dropped; the saved file passes `wasm-tools validate` and runs under Node and Wasmtime in the backend's tests.

### Surface

```lisp
(snapshot-instance instance) → wasm-module                                   ; protocol
  ;; Checks the engine's :snapshot (else wasm-not-supported, operation snapshot-instance),
  ;; then that no call runs on the engine (wasm-call-running), then builds the module
  ;; from the public engine interface below. INSTANCE and its module are not modified.
  ;; Generic: the protocol's method is on wasm-instance; the default (on T) signals
  ;; wasm-not-supported. The slice-4 reserved lambda list (object &rest args) goes.
(segment-dropped-p instance kind index) → generalized boolean                ; engine (:snapshot)
  ;; KIND :data or :elem, INDEX in that index space. True when the segment is dropped
  ;; (data.drop / elem.drop ran, or an active segment was applied at instantiation or
  ;; by redefine-fields). No default method.
(use-null &optional condition)                                               ; restart function
```

Example:

```lisp
(defvar *i* (stack-wasm:instantiate engine (stack-wasm:read-wat "(module
  (global $n (export \"n\") (mut i32) (i32.const 0))
  (memory (export \"mem\") 1)
  (func (export \"bump\") (result i32)
    (global.set $n (i32.add (global.get $n) (i32.const 1)))
    (i32.store (i32.const 16) (global.get $n))
    (global.get $n)))")))
(stack-wasm:invoke *i* "bump" '())                         ; → (1)
(stack-wasm:write-wasm (stack-wasm:snapshot-instance *i*) :stream #p"session.wasm")
;; session.wasm: global $n (mut i32) (i32.const 1); (data (i32.const 16) "\01")
(stack-wasm:invoke (stack-wasm:instantiate engine (stack-wasm:read-wasm #p"session.wasm"))
                   "bump" '())                               ; → (2)
```

### What the snapshot holds

The result's fields are the instance's module fields (`instance-module`, so redefinitions are in) in their order, each changed as below, then the generated segments appended. Field order of the original fields, and so every index space and every `$name`, is kept.

| Field | In the snapshot |
|-------|-----------------|
| types, imports, functions, exports, custom sections | as in `instance-module` (functions with their current bodies, comments and names) |
| `start` | dropped: it ran at instantiation and its effects are in the state |
| defined global, mutable | init replaced by one constant instruction of `global-value`: `i32.const` / `i64.const` (signed), `f32.const` / `f64.const` (the bit pattern, NaN payloads kept), `ref.null <type>`, `ref.func <idx>` (the index of that function-extern in the instance's function space, imports first, found with `instance-extern`; with its name) |
| defined global, immutable | unchanged (its value is what its init gives with the same imports) |
| defined memory | limits min = `memory-size` now, max kept |
| defined table | limits min = `table-size` now, max kept |
| data segment | passive (mode `:passive`, memory and offset NIL); bytes kept, or empty when `segment-dropped-p` (an applied active segment is dropped, so it becomes an empty passive one; `memory.init` / `data.drop` behave the same) |
| element segment | dropped (`segment-dropped-p`): declarative, items kept (keeps `ref.func` declarations; behaves as dropped); not dropped: passive, items kept. Table and offset NIL |
| imported memory, table, global | stays an import; its state belongs to its provider and is not saved |

Generated segments, appended after all original fields, with no names and no comments:

- **Memory contents**: per defined memory, in memory index order, one active data segment (memory idx, offset `i32.const`, the address as a signed 32-bit value) per stretch of the memory that starts and ends with a non-zero octet and holds no run of 16 or more zero octets; in address order. A memory of zeros gives none.
- **Table contents**: per defined table, in table index order, one active element segment (table idx, offset `i32.const`, ref type the table's) per maximal run of non-null elements; items `((ref.func <idx>))` as for globals. Null elements are skipped (a table starts null).

`write-wasm` of the result needs nothing new: generated nodes use the existing model. The result validates (`validate-module`).

### Values with no constant form

A value has no constant form when it is a non-null `externref` (a host reference), or a function-extern that is not in the instance's function index space (a function of another instance that was never imported, a host function that is not an import). For each, in order (mutable globals by index, then defined tables by index, elements by index), `snapshot-instance` signals `wasm-snapshot-value-error`:

| Condition | Parent | Readers | Restarts |
|-----------|--------|---------|----------|
| `wasm-snapshot-error` | `wasm-error` | `wasm-snapshot-error-instance`, `wasm-snapshot-error-message` | — |
| `wasm-call-running` | `wasm-snapshot-error` | `wasm-call-running-calls` (the engine's running calls) | — |
| `wasm-snapshot-value-error` | `wasm-snapshot-error` | `wasm-snapshot-value-error-extern` (the global-extern or table-extern), `wasm-snapshot-value-error-index` (the table element index; NIL for a global), `wasm-snapshot-value-error-value` | `use-null` |

- Initargs: `:instance :message`; `:calls`; `:extern :index :value`.
- Messages (the report): `wasm-call-running` "cannot save an instance while a call runs" (a call stopped in the debugger is a running call; abort or finish it first); `wasm-snapshot-value-error` "no constant form for a value" followed by `: global <i>` or `: table <t> element <e>`.
- `use-null` writes `ref.null` of the global's or table's ref type there (a table element: skipped, as null) and the snapshot goes on. The function `use-null` (optional condition) invokes it; without the restart, `control-error`. Unhandled, the error unwinds and nothing is returned.
- `wasm-call-running` is checked with `engine-calls` of the instance's engine: any running call on that engine refuses, whatever instance it runs in (an import can link them).

### Capabilities

`:snapshot` row: operations `snapshot-instance`, `segment-dropped-p`.

### Locked decisions

| Decision | Choice |
|----------|--------|
| **Standard file** | The snapshot is an ordinary module; no custom section carries state. Other runtimes load it as they load any module. |
| **Protocol builds, engine reports** | The protocol builds the module from `instance-module`, `instance-extern`, `global-value`, `memory-size` / `memory-read`, `table-size` / `table-ref`, `engine-calls`; the engine adds only `segment-dropped-p` and the `:snapshot` capability. |
| **Idle only** | No running or stopped call: a frame's state has no standard form. |
| **Indices kept** | Original fields keep their positions; state goes into appended segments, so function bodies, exports and names refer to the same things. |
| **Zero runs** | 16 octets or more of zeros end a data segment. |
| **Dependencies** | None new. |

### Check

Rove, `wasm-protocol/tests`, new files `tests/snapshot-*.lisp`, against the test engine of `tests/test-engine.lisp` (given `:snapshot`, and a `segment-dropped-p` method with a settable dropped set) and the stub engine for running calls: capability row and `operation-capability`; `wasm-not-supported` on an engine without `:snapshot` and from the default method; `wasm-call-running` with the calls; globals of every value type (negative integers, NaN payloads, `ref.null`, `ref.func` with its name, imported functions), immutable ones unchanged; memory and table limits; data segments (none for zeros, the 16-zero rule at 15 and 16, a run at the end of memory, addresses at or above 2³¹ as negative `i32.const`); element runs and null gaps; segment modes per dropped state; start dropped; imports kept and not read; names and comments kept; field order; `validate-module` passes; `write-wasm` / `read-wasm` round trip; the instance's module not modified; each value with no constant form, its readers and report, `use-null` and its function, unhandled; load back on the test engine gives the same globals, memory octets and table entries.

The backend (`wasm-backend-lisp`): `segment-dropped-p` for every way a segment is dropped, `:snapshot` in its capabilities, and the checks of #3: save, load back, compare state (after definitions, memory writes, redefinitions, `memory.grow`, `table.set`); the file passes `wasm-tools validate` and runs under Node and Wasmtime (`uv run --with wasmtime`) where installed, skipped where not.

---

## WebAssembly 3.0, slice 1: multiple memories, 64-bit memories and tables

[wasm-protocol#30](https://github.com/egao1980/wasm-protocol/issues/30) (formats, validator, runner), [wasm-backend-lisp#7](https://github.com/egao1980/wasm-backend-lisp/issues/7) (interpreter). First of six 3.0 slices ([wasm-protocol#4](https://github.com/egao1980/wasm-protocol/issues/4)): 1 multiple memories + memory64/table64, 2 tail calls, 3 typed function references, 4 exceptions, 5 SIMD, 6 GC.

### Surface

No new model classes. What changes:

- Text: a memory index after load and store mnemonics (`i32.load $m offset=4`, `i64.store 1`), on `memory.size` / `memory.grow` / `memory.fill` (`$m`), `memory.copy $dst $src`, `memory.init $m $data`; omitted means memory 0. An address type after the memory or table id: `(memory $m i64 1 2)`, `(table i64 10 funcref)`, imports `(memory i64 1)`, inline `(memory i64 (data "…"))` (offset `(i64.const 0)`), inline `(table i64 funcref (elem …))`. Data and element offsets of an i64 memory or table are i64 expressions.
- Model: `limits-address-type` is `:i32` or `:i64`; `limits-min` / `limits-max` up to 2⁶⁴−1 where the reader takes them (validation bounds them). `memarg-memory` is the idx as written (name kept). `memarg-offset` up to 2⁶⁴−1. `memory.size/grow/fill` args `(memory-idx)`, `memory.copy` `(dst src)`, `memory.init` `(memory-idx data-idx)`, all as written (idx 0 when omitted). The printer omits memory index 0 written without a name, and writes `i64` for an i64 address type.
- Binary: memarg alignment field bit 6 set means a memory index follows (u32; index 0 is accepted), written only for a memory index other than 0; flags of 0x80 and up are malformed; `memory.size` / `memory.grow` / `memory.fill` take a memidx, `memory.copy` two, `memory.init` data then memidx; limits flags `0x04` / `0x05` mark i64 limits (u64 min and max) for memories and tables; flags with the shared bit (`0x02`, `0x03`, `0x06`, `0x07`) are malformed. The writer no longer refuses memory indices.
- Validation: any number of memories. Loads, stores, `memory.size/grow/fill` use the memory's address type for addresses and sizes; `memory.copy` takes the destination's type for the destination, the source's for the source, and i32 for the length when either is i32 (i64 only when both are i64); `memory.init` takes the memory's type for the destination and i32 for source and length. Tables: `table.get/set/size/grow/fill`, `call_indirect`, `table.init` (destination), `table.copy` (as `memory.copy`) use the table's address type. Data and element offsets have the address type of their memory or table. Bounds and messages as the reference interpreter: i32 memories at most 65536 pages, i64 memories at most 2⁴⁸ pages (messages start `"memory size"`), i64 tables up to 2⁶⁴−1; `"size minimum must not be greater than maximum"`, `"unknown memory"`, `"alignment must not be larger than natural"`, `"type mismatch"` for an operand of the wrong address type. A memarg offset of an i32 memory above 2³²−1 is invalid.
- Snapshots: every memory and table of the instance; contents of an i64 memory or table as segments with `i64.const` offsets.
- `.wast` (3.0 script syntax): `(module definition $M? …)` is a command of kind `:module-definition` (module parsed, `wast-command-module-name` "M"); `(module instance $I? $M?)` is kind `:module-instance`, `wast-command-module-name` "I" (or NIL), `wast-command-name` "M" (or NIL: the last definition).

### Conformance

```lisp
(spec-fixture-directory &key (suite :wg-2.0)) → pathname
(spec-fixture-files &key (suite :wg-2.0)) → list of pathnames
  ;; :wg-2.0  tests/fixtures/spec/      the 90 files, sorted by name (as before)
  ;; :wg-3.0  tests/fixtures/spec-3.0/  every .wast under it, subdirectories too,
  ;;          sorted by path relative to that directory ("memory64/address64.wast" …)
(spec-superseded-commands path) → list of (line . reason)
  ;; commands of a wg-2.0 file that WebAssembly 3.0 changed; NIL for other files
(wast-report-skipped report) → list of (line kind reason), in script order
```

- `tests/fixtures/spec-3.0/` mirrors `test/core/` of WebAssembly/spec tag `wg-3.0` (commit `9d36019973201a19f9c9ebb0f10828b2fe2374aa`), filled one slice at a time; `SOURCE` lists what each slice added. Slice 1: `multi-memory/*.wast` (41), `memory64/*.wast` (25). Every file in it passes every check, in this repo and in each engine's suite.
- `tests/fixtures/reference-3.0/<path>.txt`: the `wat` crate's encodings, as `reference/` for 2.0 (`gen_reference.py` writes both).
- `run-wast` names a fixture file by its path relative to its suite directory (`"multi-memory/load0.wast"`; 2.0 files keep their bare name). It skips the commands `spec-superseded-commands` lists for the file: they are neither passed nor counted in any total, and `wast-report-skipped` lists them with the reason. Slice 1 supersedes 22 commands, each because 3.0 makes the module valid or well-formed: `memory.wast` 10, 11 and `imports.wast` 487, 491, 495 (`"multiple memories"`), `binary.wast` 145, 165, 184, 203, 242, 261, 279, 297 (`"zero byte expected"`: now a memory index) and 125, 223 (a memory index past the memories: invalid in 3.0, not malformed), `binary-leb128.wast` 217, 225 (limits flags of 64-bit memories), `align.wast` 891, 910, 929 (alignment bits up to 63 are well-formed, the validator refuses them) and 948, 967 (`"malformed memop flags"`: bit 6 now means a memory index follows).
- New commands: `module-definition` passes when the module validates (it is named by its `$id`, never instantiated, never current); `module-instance` passes when the named (or last) definition instantiates; the instance is named `$I` and becomes current.
- `spectest` adds `table64`: an i64 table, 10 20, `funcref`.

### Locked decisions

- No feature switches: the reader, writer and validator implement 3.0 for these features; 2.0 suite assertions that 3.0 contradicts are skipped by the runner with a reason, never edited.
- Fixture files are unmodified copies; a file joins `spec-3.0/` with the slice that makes it pass.
- Addresses and sizes cross the engine protocol as integers. `memory-read` / `memory-write` / `table-ref` take unsigned addresses for either address type; `invoke` results stay signed.

### Check

Rove, `wasm-protocol/tests`, new `tests/spec-3.lisp` (one row per `spec-3.0` file: reads; folded and flat round trips; quote `assert_malformed` refused; text modules against `reference-3.0`; binary round trip with and without names and comments; binary modules read stably; binary `assert_malformed` refused; every `assert_invalid` refused with the spec's message; every valid module validates, also after a binary round trip) and `tests/memory64.lisp` (model, printer, binary and validator examples, snapshot of an instance with two memories, one i64). The 2.0 suite tests subtract the superseded commands (1477 → 1472 invalid, 719 → 702 binary malformed, 1300 → 1283 runner malformed). Engine side (wasm-backend-lisp#7): its spec suite runs both `:wg-2.0` and `:wg-3.0` files; every command passes.

## WebAssembly 3.0, slice 2: tail calls

[wasm-protocol#31](https://github.com/egao1980/wasm-protocol/issues/31), [wasm-backend-lisp#8](https://github.com/egao1980/wasm-backend-lisp/issues/8).

- Text and model: `return_call $f` (args `(func-idx)`), `return_call_indirect $t? (type …)` (args `(table-idx type-use)`, as `call_indirect`).
- Binary: `0x12` funcidx, `0x13` typeidx tableidx.
- Validation: the callee's results match the function's results (`"type mismatch"`); its params are popped; the rest of the block is unreachable.
- Engine (wasm-backend-lisp): a tail call to a function of the same engine replaces the top frame: its arguments move down to the caller's, the depth stays. The debugger lists the callee where the caller was. A host callee is called and the frame returns its results.
- Conformance: `return_call.wast`, `return_call_indirect.wast` join `spec-3.0/` (68 files).

## WebAssembly 3.0, slice 3: typed function references

[wasm-protocol#32](https://github.com/egao1980/wasm-protocol/issues/32), [wasm-backend-lisp#9](https://github.com/egao1980/wasm-backend-lisp/issues/9).

### Surface

- Model: `ref-type-heap-type` is `:func`, `:extern` or an `idx` (a type index as written, name kept); `ref-type-nullable` as before. `funcref` / `externref` stay the nullable abstract types. `table-init`: new slot, the table's init expression (a list of instructions) or NIL (null). `ref.null` args `(heap-type)`, the same three kinds.
- Text: `(ref null? func|extern|$t|N)` anywhere a value type goes; `(table $t? limits reftype expr?)` and `(table limits reftype expr)` inline; `call_ref $t`, `return_call_ref $t` (args `(type-idx)`), `ref.as_non_null`, `br_on_null l`, `br_on_non_null l` (args `(label-idx)`), `ref.null $t`. The printer writes `funcref` / `externref` for the nullable abstract types and `(ref null? …)` for the rest.
- Binary: `0x63` heaptype (nullable), `0x64` heaptype (non-null); a heap type is an s33: `0x70` func, `0x6F` extern, a non-negative type index. The writer uses the short `0x70` / `0x6F` for `funcref` / `externref`. A table with an init expression: `0x40 0x00` reftype limits expr. `call_ref` `0x14` typeidx, `return_call_ref` `0x15` typeidx, `ref.as_non_null` `0xD4`, `br_on_null` `0xD5` labelidx, `br_on_non_null` `0xD6` labelidx; `ref.null` takes a heap type.
- Validation: subtyping `(ref $t) <: (ref func)`, non-null `<:` nullable; function types compared structurally. `ref.func` gives `(ref $t)` (the function's type, non-null). Non-defaultable locals (`(ref …)` non-null) must be set before `local.get` (`"uninitialized local"`), tracked per block as the spec. A table of a non-null type needs an init expression (`"type mismatch"`). `call_ref` / `return_call_ref` pop `(ref null $t)`; `br_on_null` keeps `(ref ht)` on fall-through; `br_on_non_null` passes `(ref ht)` to the label. `select` without a type annotation only for number types and the 2.0 reference rules; `"unknown type"` for a heap type index out of range.
- Engine protocol: new traps `wasm-null-reference` ("null reference": `ref.as_non_null`, `br_on_non_null` never traps) and `wasm-null-function-reference` ("null function reference": `call_ref`, `return_call_ref` on null), both under `wasm-trap`. Reference values cross the protocol as before: `:null` or a function / extern object. `extern-type` of a table gives its ref type; import matching uses subtyping for globals (immutable), tables (exact) and functions (exact type).
- Snapshots: a table of non-null references keeps its init expression. A nullable one drops it, and its elements come from segments: an element set to null stays null (0.22.0, [#69](https://github.com/egao1980/wasm-protocol/issues/69)).

### Conformance

- Joining `spec-3.0/`: `br_on_null`, `br_on_non_null`, `br_table`, `call_ref`, `linking`, `local_init`, `ref`, `ref_as_non_null`, `ref_is_null`, `return_call_ref`, `table`, `unreached-valid` (`.wast`) and `bulk-memory/table-sub.wast` (81 files).
- Superseded by this slice: wg-2.0 `table.wast` 27, 31, 35 (`"i32 constant out of range"`: 3.0 reads a table size above 2³²−1 and the validator refuses it with `"table size"`). Totals: 25 superseded, 1280 runner malformed; the text `assert_malformed` check skips superseded commands too.

### Locked decisions

- No feature switches.
- Heap types other than `func`, `extern` and type indices (GC's `any`, `eq`, `none`, … ) are slice 6.

### Check

Rove, `wasm-protocol/tests`: `tests/spec-3.lisp` over the 81 files, `tests/typed-refs.lisp` (model, printer, binary, validator), engine-tests trap classes. Engine side (wasm-backend-lisp#9): the 81 files pass; `call_ref` on null traps `wasm-null-function-reference`; a snapshot of an instance with a typed table reloads; the benchmark does not get slower.

---

## WebAssembly 3.0, slice 4: exceptions

[wasm-protocol#33](https://github.com/egao1980/wasm-protocol/issues/33), [wasm-backend-lisp#10](https://github.com/egao1980/wasm-backend-lisp/issues/10).

### Surface

- Model: new field class `tag` (`tag-name`, `tag-type-use`: a `type-use`, params only); `module-tags` (defined tags, in order), tags in `module-fields` in source order. Imports and exports of kind `:tag` (an import's description is a `tag` node, as for the other kinds: its `$name` and `type-use`). The tag index space is imports then definitions, as for functions. Heap type `:exn` (`exnref` = `(ref null exn)`).
- Instructions: `throw` args `(tag-idx)`; `throw_ref` no args; `try_table` a block (block type and body as `block`) whose args are `(catches)`: a list of catch clauses, each a list `(:catch tag-idx label-idx)`, `(:catch_ref tag-idx label-idx)`, `(:catch_all label-idx)` or `(:catch_all_ref label-idx)`, in written order.
- Text: `(tag $t? (export "n")* (import "m" "n")? type-use)`, `(import "m" "n" (tag $t? type-use))`, `(export "n" (tag $t))`; `exnref`, `(ref null? exn)`; `throw $t`, `throw_ref`, `try_table $l? blocktype? catch* instr* end` with catches `(catch $t $l)`, `(catch_ref $t $l)`, `(catch_all $l)`, `(catch_all_ref $l)` in any order; folded `(try_table $l? blocktype? catch* instr*)` (no `do`: that is the legacy `try`). Catch labels resolve outside the `try_table`. The printer writes `exnref` for `(ref null exn)`.
- Binary: tag section id 13, between memory and global: vec of `0x00 typeidx`. Import / export description `0x04 0x00 typeidx` / `0x04 tagidx`. `exnref` `0x69` (heap type `exn` `0x69`). `throw` `0x08` tagidx, `throw_ref` `0x0A`, `try_table` `0x1F` blocktype vec(catch) instr* `0x0B`; catch `0x00` tagidx labelidx, `0x01` tagidx labelidx, `0x02` labelidx, `0x03` labelidx. Name section: tag names (subsection 11). The comments section anchors tags by tag index.
- Validation: a tag type has no results (`"non-empty tag result type"`); `"unknown tag"` (a prefix: the spec writes `"unknown tag 0"`) for a tag index out of range. `throw $t` pops the tag's params, then the rest of the block is unreachable; `throw_ref` pops `exnref`, then unreachable. `try_table` checks its body as `block`; each catch's label takes: `catch` the tag's params, `catch_ref` the params and `(ref exn)`, `catch_all` nothing, `catch_all_ref` `(ref exn)` (`"type mismatch"` when the label's types differ). Import matching: tags match when their function types are equal.
- Engine protocol:
  - `tag-extern` (a class engines may subclass; `tag-extern-name`, the `$name` without `$` or NIL; `extern-kind` `:tag`; `extern-type` gives the tag's `func-type`); `instance-extern instance :tag i`; exports of kind `:tag`. `make-host-tag params` makes a fresh tag a host can link (`params` a list of `val-type` objects, as `make-val-type` gives). Tags compare by identity (`EQ`): two instances of one module have different tags.
  - Exception values: `exnref` crosses the protocol as `:null` or an `exception-object` (`exception-object-tag`: the `tag-extern`; `exception-object-values`: the payload, a list of wasm values as `invoke` gives them). `make-exception-object tag values` converts the values against the tag's params.
  - `wasm-exception` (parent `wasm-error`, not a trap): an exception no wasm handler catches. Readers `wasm-exception-object`, and `wasm-exception-tag` / `wasm-exception-values` of that object. Report `"uncaught exception"` followed by the tag (`$name` when known) and the values. Initargs `:object` and where (`:instance :field :index :instruction :path`, as traps).
  - Like a trap, an uncaught exception is signalled at the throw site, with `error`, while the wasm stack is in place (handlers run before anything unwinds; the debugger stops on it as on a trap, with the same restarts). An exception that a `try_table` catches never reaches Lisp.
  - Host functions: a `wasm-exception` signalled from a host function passes through as it is (as traps do) and a wasm `try_table` above it can catch it; `throw-exception tag &rest values` signals one from Lisp.
- Snapshots: tags are module fields (kept, names too). A non-null `exnref` in a mutable global or a table has no constant form: `wasm-snapshot-value-error` as for a host `externref` (`use-null` writes `ref.null exn`).
- `.wast`: `(assert_exception action)` is a command of kind `:assert-exception`; the runner passes it when the action signals `wasm-exception`.
- REPL (`repl-backend-wasm`): an `exnref` result prints as `(ref.null exn)` or as a comment form `;; exn $tag (i32.const 1)…` that does not read back; an uncaught exception is a stop like a trap.

### Conformance

- Joining `spec-3.0/`: `exceptions/throw.wast`, `exceptions/throw_ref.wast`, `exceptions/try_table.wast`, and the 3.0 `exports.wast`, `imports.wast`, `instance.wast` (87 files).
- `exceptions/tag.wast` (its link-time typing uses GC `rec` groups) and `ref_null.wast` (GC's bottom types) wait for slice 6.

### Locked decisions

- No feature switches. The legacy exception instructions (`try`, `catch`, `delegate`, `rethrow`) are not part of 3.0 and stay unsupported (malformed).
- An uncaught exception is its own condition under `wasm-error`, never a `wasm-trap`: `assert_trap` does not accept it.
- Catch clauses are plain lists in the model (no new class): the printer, writer and validator read them positionally.

### Check

Rove, `wasm-protocol/tests`: `tests/spec-3.lisp` over the 87 files, `tests/exceptions.lisp` (model, printer, binary, name section, validator, `.wast` command), engine-tests condition rows (`wasm-exception` is not a `wasm-trap`), conformance `assert_exception`. Engine side (wasm-backend-lisp#10): the 87 files pass; a throw caught across frames and across a host function; an uncaught exception from `invoke` signals `wasm-exception` with the payload; the debugger stops on it; a snapshot of an instance with tags reloads; the benchmark does not get slower.

## WebAssembly 3.0, slice 5: SIMD

[wasm-protocol#34](https://github.com/egao1980/wasm-protocol/issues/34), [wasm-backend-lisp#11](https://github.com/egao1980/wasm-backend-lisp/issues/11). Fixed-width SIMD (128-bit) and relaxed SIMD.

### Surface

- Model: number type `v128` (`num-type-kind` `:v128`; designator `:v128`). `v128.const` args `(bits)`: the 128-bit pattern as an unsigned integer, lane 0 in the low bits (little-endian, as in memory). The written lane shape is not kept; the printer writes `v128.const i32x4 0x… 0x… 0x… 0x…` (four unsigned hex lanes, padding free).
- Instructions (the spec's names as keywords, e.g. `:i8x16.add`, `:v128.load32_lane`): lane index args `(lane)` for `extract_lane` / `replace_lane`; `i8x16.shuffle` args `(lanes)` (a list of 16 integers 0–31); memory ops as the other loads and stores (`(memarg)`, a memory index lives in the memarg), the lane loads and stores `(memarg lane)` (text `v128.load8_lane $m? offset=… align=… lane`: with two bare numbers the first is the memory index). Relaxed SIMD instructions (`i8x16.relaxed_swizzle`, `i32x4.relaxed_trunc_f32x4_s`, `f32x4.relaxed_madd`, `i8x16.relaxed_laneselect`, `f32x4.relaxed_min`, `i16x8.relaxed_q15mulr_s`, `i16x8.relaxed_dot_i8x16_i7x16_s`, `i32x4.relaxed_dot_i8x16_i7x16_add_s`, …) are ordinary instructions.
- Text: `v128.const` with any shape (`i8x16`, `i16x8`, `i32x4`, `i64x2`, `f32x4`, `f64x2`) and the lane literal rules of the spec (signed or unsigned integers in range, float literals incl. `nan:0x…`, `inf`); lane indices and shuffle lanes as plain integers.
- Binary: prefix `0xFD` followed by the u32 opcode (the spec's table, relaxed SIMD `0x100`–`0x113`); `v128.const` 16 bytes; shuffle 16 bytes; lane index one byte; value type `0x7B`.
- Validation: the spec's typing for every instruction; lane indices in range (`"invalid lane index"`); alignment no larger than natural (`"alignment must not be larger than natural"`) for every SIMD memory op, the lane loads/stores by their lane size; `v128` in params, results, locals, globals, `select` (with or without type annotation, a number type), blocks.
- Engine protocol: a `v128` value crosses the protocol as an unsigned integer 0 … 2¹²⁸−1 (in: also a negative integer down to −2¹²⁷, taken modulo 2¹²⁸). `wasm-value-equal` compares them with `=`. Host functions take and give them the same way.
- Relaxed SIMD: an engine may give any result the spec allows; the interpreter gives the deterministic profile's results (the spec's "deterministic" choice for each instruction). Results are deterministic for a given engine.
- Snapshots: a `v128` global or a `v128.const` in an init expression saves as `v128.const`.
- `.wast`: `(v128.const shape lane…)` in actions and results; in results each lane may be `nan:canonical` / `nan:arithmetic` for float shapes, checked lane by lane (an expected-result `v128.const` keeps its shape and lanes; how the reader stores them is the implementation's choice). `(either result…)` in `assert_return` passes when any one of the alternatives matches (relaxed SIMD files use it); its representation in the command is the implementation's choice, the runner's behaviour is the contract.
- REPL (`repl-backend-wasm`): a `v128` result prints as `(v128.const i32x4 …)` and reads back.

### Conformance

- Joining `spec-3.0/`: `simd/*.wast` (59 files; not `simd/meta/`, the generator scripts) and `relaxed-simd/*.wast` (7 files): 153 files.
- Superseded by this slice: wg-2.0 `address.wast` 213 (`"i32 constant"`: 3.0 reads a memarg offset above 2³²−1 and the validator refuses it with `"offset out of range"`, as wg-3.0 `address.wast` and `simd/simd_address.wast` do). Totals: 26 superseded, 1279 runner malformed.

### Locked decisions

- No feature switches; relaxed SIMD is part of 3.0.
- A `v128` is one unsigned integer everywhere in Lisp (model, protocol values, host functions). No lane vector type in the protocol; the conformance runner splits it into lanes for result patterns.
- The printer writes `i32x4` hex lanes; a text round trip keeps the bits, not the written shape.

### Check

Rove, `wasm-protocol/tests`: `tests/spec-3.lisp` over the 153 files, `tests/simd.lisp` (model, printer, binary encodings against wasmtime's `wat2wasm`, validator messages, `.wast` `v128.const` patterns and `either`), engine-tests rows for `v128` values (`to-wasm-value`, `wasm-value-equal`, host functions), conformance rows for lane patterns and `either`. Engine side (wasm-backend-lisp#11): the 153 files pass; a `v128` global survives a snapshot; the benchmark (non-SIMD code) does not get slower.
## WebAssembly 3.0, slice 6: garbage collection

[wasm-protocol#35](https://github.com/egao1980/wasm-protocol/issues/35), [wasm-backend-lisp#12](https://github.com/egao1980/wasm-backend-lisp/issues/12). Structs, arrays, `i31`, recursive types and subtyping, casts. GC objects are Lisp objects: the host's garbage collector owns them.

### Surface

- Model:
  - Composite types: `type-def-type` is a `func-type`, a `struct-type` (`struct-type-fields`: a list of `field-type`) or an `array-type` (`array-type-field`: one `field-type`). `field-type`: `field-type-name` (or NIL), `field-type-storage` (a val-type, or `:i8` / `:i16` for packed fields), `field-type-mutable`.
  - Subtyping: `type-def-final` (T for a plain `(type …)` and `(sub final …)`, NIL for `(sub …)`), `type-def-supertypes` (a list of idx, at most one).
  - Recursion groups: field class `rec-group` (`rec-group-types`: its `type-def`s). `module-types` lists every `type-def` in index order, flattened; `module-fields` holds the `rec-group` node for a written `(rec …)` and the bare `type-def` otherwise.
  - Heap types: `:func :extern :exn :any :eq :i31 :struct :array :none :nofunc :noextern :noexn`, or an idx. `ref-type` as before. Shorthands `anyref eqref i31ref structref arrayref nullref nullfuncref nullexternref nullexnref` read and print.
- Instructions (the spec's names as keywords): `struct.new` / `struct.new_default` args `(type-idx)`; `struct.get` / `_s` / `_u` / `struct.set` `(type-idx field-idx)` (a field idx keeps its `$name`); `array.new`, `array.new_default` `(type-idx)`, `array.new_fixed` `(type-idx n)`, `array.new_data` `(type-idx data-idx)`, `array.new_elem` `(type-idx elem-idx)`, `array.get` / `_s` / `_u` / `array.set` / `array.fill` `(type-idx)`, `array.len` `()`, `array.copy` `(dst-type-idx src-type-idx)`, `array.init_data` `(type-idx data-idx)`, `array.init_elem` `(type-idx elem-idx)`; `ref.i31`, `i31.get_s`, `i31.get_u`; `ref.test` / `ref.cast` `(ref-type)`; `br_on_cast` / `br_on_cast_fail` `(label-idx ref-type ref-type)`; `any.convert_extern`, `extern.convert_any`; `ref.eq`.
- Text: `(type $t (struct (field $x (mut i32)) …))`, `(array (mut i8))`, `(sub final? $super? comptype)`, `(rec (type …)*)`; the instructions above in flat and folded forms.
- Binary: `0x4E` rec group, `0x50` sub, `0x4F` sub final, `0x5F` struct, `0x5E` array, `0x60` func; storage `0x78` i8, `0x77` i16; abstract heap types `0x6E` any, `0x6D` eq, `0x6C` i31, `0x6B` struct, `0x6A` array, `0x71` none, `0x73` nofunc, `0x72` noextern, `0x74` noexn; the GC instructions under prefix `0xFB` with the spec's u32 opcodes. Name section: field names (subsection 10) and type names as before.
- Validation: iso-recursive type equivalence (a type is identified by its rec group and position, groups compared structurally after substitution), the spec's subtyping for heap, ref and composite types (declared supertypes, finality, field mutability and storage), casts within a hierarchy, packed field access (`_s` / `_u` only for packed, plain `get` only for unpacked), mutability for `set`, defaultable types for `_default`, constant expressions with `struct.new`, `struct.new_default`, `array.new`, `array.new_default`, `array.new_fixed`, `ref.i31`, `any.convert_extern`, `extern.convert_any` (not `array.new_data` / `array.new_elem`: `"constant expression required"`, as the reference interpreter). Messages as the reference interpreter's `valid.ml` at wg-3.0: `"type mismatch"`, `"unknown type"`, `"unknown field N"`, `"sub type 1 has final super type 0"`, `"sub type 1 does not match super type 0"`, `"field is packed"` / `"field is unpacked"`, `"array is packed"` / `"array is unpacked"`, `"field is immutable"`, `"array is immutable"`, `"field type is not defaultable"`, `"array type is not defaultable"`, `"array types do not match"`, `"array type is not numeric or vector"`, `"constant expression required"`. Two supertypes in the binary format are refused (reader or validator). Constant expressions reading earlier defined globals (3.0 extended constants) are not part of this slice.
- Engine protocol:
  - Values: `anyref` / `eqref` / `structref` / `arrayref` / `i31ref` and the typed refs cross as `:null`, a `gc-struct`, a `gc-array`, an `i31` (`make-i31` takes an integer and keeps its low 31 bits, `i31-value`: the signed 31-bit value), or a host object that wasm turned into `anyref` with `any.convert_extern` (kept as it is, EQ). `extern.convert_any` of a GC object gives the same Lisp object as an `externref`.
  - `gc-struct`: `gc-struct-type` (the instance's `type-def`), `gc-struct-field object i` (field values as `invoke` gives them; a packed field gives its stored bits as an unsigned integer), `(setf gc-struct-field)` (mutable fields only, converted, else `wasm-access-error`). `gc-array`: `gc-array-type`, `gc-array-length`, `gc-array-element`, `(setf gc-array-element)`. Objects are compared by `EQ` (`ref.eq`).
  - New traps under `wasm-trap`: `wasm-cast-failure` ("cast failure"), `wasm-array-out-of-bounds` ("out of bounds array access", under `wasm-out-of-bounds`); `wasm-null-reference` keeps its class with the spec's messages "null structure reference", "null array reference", "null i31 reference" where they apply.
  - Import matching uses the full subtyping (functions by declared subtype, globals and tables as the spec).
- Snapshots: GC objects reachable from mutable globals and tables are written as constant expressions (`struct.new`, `array.new_fixed`, `ref.i31`) when the reachable objects form a tree; an object reached twice (shared or cyclic) has no constant form: `wasm-snapshot-value-error` (`use-null`).
- `.wast`: `(ref.host N)` arguments and results are the same Lisp object as `(ref.extern N)`; result patterns `(ref.i31)`, `(ref.struct)`, `(ref.array)`, `(ref.eq)`, `(ref.any)`, `(ref.func)` match any non-null value of that kind, and `(ref.extern)` with no number any non-null externref.
- REPL (`repl-backend-wasm`): a GC result prints as a constant expression when it has one, else a comment form `;; (ref $t) struct …`.

### Conformance

- Joining `spec-3.0/`: `gc/*.wast` (17), `type-canon.wast`, `type-equivalence.wast`, `type-rec.wast`, `exceptions/tag.wast`, `ref_null.wast` (175 files; 258 with the rest of 3.0).
- wg-2.0 commands that 3.0 GC changes are superseded only after a check with the runner's command lines and the coordinator's approval.

### Locked decisions

- No feature switches.
- GC objects are Lisp objects (structure instances in the interpreter); no wasm-side heap, no handles.
- Type identity is the rec group's canonical form: two modules defining the same group get equal types for linking and casts.

### Check

Rove, `wasm-protocol/tests`: `tests/spec-3.lisp` over the 175 files, `tests/gc.lisp` (model, printer, binary against wasmtime's `wat2wasm`, validator incl. iso-recursive equivalence and subtyping), engine-tests rows for GC values and the new traps. Engine side (wasm-backend-lisp#12): the 175 files pass; GC objects cross to Lisp and back; a snapshot with a tree of structs reloads; the benchmark does not get slower.

### Canonical type identity (wasm-protocol 0.14.0)

[wasm-protocol#45](https://github.com/egao1980/wasm-protocol/issues/45). Engines compare GC and function types across modules: casts, `call_indirect`, import matching. The protocol owns type equivalence. An engine keeps no private copy of it.

- `canonical-type`: an opaque interned object; two types are `EQ` exactly when they have the same rec-group key and position, in any module, engine or thread. Readers: `canonical-type-kind` (`:func` / `:struct` / `:array`), `canonical-type-final`, `canonical-type-supertype` (a `canonical-type` or NIL), `canonical-type-depth` (0 when there is no supertype).
- `module-type-identities (context)`: a fresh simple vector, index-aligned with `module-type-space`. Rec groups are flattened, and inline type uses are included. CONTEXT is a module or a type-def vector. A reference out of range gives `wasm-validation-error` ("unknown type") and interns nothing.
- `func-type-identity (func-type &optional context)`: the identity of a host function's type, a singleton final group. `(type (func …))` and `(sub final (func …))` are the same identity; `(sub (func …))` is a different one.
- `canonical-subtype-p (a b)`: declared subtyping, reflexive and transitive, constant time.
- `canonical-heap-type (heap identities)`: a keyword stays itself, an idx becomes its identity. `heap-type-subtype-p (a b)`: the full heap-type order over keywords and identities, including the bottom types (`:none`, `:nofunc`, `:noextern`, `:noexn`).
- `extern-type-identity (extern)`: a generic giving the identity of a function or tag extern, or NIL (the default). The protocol's `host-function` and its host tags (`make-host-tag`) have methods; an engine adds methods for its own functions and tags, so tag imports link by identity too.
- `value-type-identity (value)`: a generic giving the identity of a GC object or function reference, or NIL (the default); engines add methods for their own objects. `ref-value-matches-p (value heap)`: a non-null Lisp value against a heap type (keyword or identity). It uses `value-type-identity`, i31 values, host objects (`:extern`, and `:any` after `any.convert_extern`) and the heap-type order; casts and `invoke` argument checks use it.
- Linking compares identities whenever both sides have one, inline import types included. A side with no identity (an engine without the method) keeps the structural comparison. Interning is linear in a group's size: no tree walk across modules ([#41](https://github.com/egao1980/wasm-protocol/issues/41)).
- Interning is process-global and thread-safe (`concurrency-protocol` lock). The table is weak (0.22.0, [#46](https://github.com/egao1980/wasm-protocol/issues/46)): a type that no module, value or other type uses is collected.

Check: Rove `tests/type-identity.lisp` covers:
- identities across modules, the `gc` validation pairs included;
- finality and inline uses;
- subtyping and the heap order;
- host functions;
- a 60-struct chain with two references to the previous struct per step, in under 2 s;
- linking: declared subtype, inline versus non-final, tags;
- host tags: one type gives one identity, a final singleton like `func-type-identity`;
- `ref-value-matches-p` for engine objects, i31 values and host objects;
- 4 threads;
- errors: a reference out of range, or forward out of its group, gives "unknown type".

An inline import type is final. A non-final `(sub (func …))` export does not satisfy it, and neither does a supertype export for a subtype import.

The protocol's own validator and linker switch to it, and every existing test stays green.

## WebAssembly 3.0, the rest: the whole wg-3.0 core suite

[wasm-protocol#44](https://github.com/egao1980/wasm-protocol/issues/44), [#49](https://github.com/egao1980/wasm-protocol/issues/49); `wasm-protocol` 0.17.0, `wasm-backend-lisp` 0.10.0 ([#19](https://github.com/egao1980/wasm-backend-lisp/issues/19), [#20](https://github.com/egao1980/wasm-backend-lisp/issues/20)). Closes [wasm-protocol#4](https://github.com/egao1980/wasm-protocol/issues/4).

### What 3.0 adds here

- Extended constant expressions: `i32/i64.add`, `sub`, `mul` and `global.get` in constants. A global's init reads imports and earlier immutable globals; element and data segments read any immutable global; a table's init reads imports only. A later global gives "unknown global"; `global.set` on an immutable one gives "immutable global".
- Annotations: `(@id …)` is read and dropped wherever it stands (balanced, strings and nested groups included); `(@)` is a syntax error. `(@custom …)` is left to the custom-section reader.
- Quoted identifiers: `$"…"` (UTF-8, escapes); the printer quotes a name only when it needs it.
- Limits are u64 in text and binary for every memory and table; `align` is parsed as u64.
- A bare element function list (`func $f …`, an inline table's `(elem $f …)`, binary element kind 0) has type `(ref func)`, non-null.
- An empty module text reads as `(module)`.

### Conformance

- `spec-fixture-files :suite :wg-3.0`: all 258 files of the frozen wg-3.0 core suite (83 joined here: `annotations.wast`, `id.wast`, `bulk-memory/*`, and the files that 2.0 shares with 3.0).
- `spec-superseded-commands`: 41 wg-2.0 commands that 3.0 changes (memory64 limits, `binary-leb128` limits, extended constants in `data`, `elem` and `global`), each with its reason.
- The interpreter needed no change for the 3.0 text; its GC entry points gained checks.

### Interpreter (wasm-backend-lisp 0.10.0)

- Values set from Lisp are checked against their exact type by canonical identity: `(setf global-value)`, `(setf table-ref)`, `table-grow`'s init, `(setf gc-struct-field)` and `(setf gc-array-element)` on reference fields. A wrong struct or array gives `wasm-value-error`. `invoke` arguments were already checked.
- `array.new`, `array.new_default` past `:max-array-length` (an engine initarg, accessor `engine-max-array-length`, default 2^26 elements) trap `wasm-exhaustion` "out of memory", with the usual restarts. `array.new` of 2^32-1 elements no longer fills the Lisp heap.
- Follow-up: objects made before a type redefinition keep the old layout ([wasm-backend-lisp#22](https://github.com/egao1980/wasm-backend-lisp/issues/22)).

### Check

Rove, `wasm-protocol/tests`: `tests/wasm3-core.lisp` (extended constants, quoted identifiers, annotations, u64 limits), `tests/spec-3.lisp` over the 258 files (read, round trip, binary against the wat crate's reference, malformed, invalid, valid). `wasm-backend-lisp/tests`: the 258 files run with no failures; `tests/gc-checks.lisp`. Demo section 16: extended constants evaluated the same by the interpreter, Node and Wasmtime.

### Value constants and type text (wasm-protocol 0.16.0)

[wasm-protocol#53](https://github.com/egao1980/wasm-protocol/issues/53), [#29](https://github.com/egao1980/wasm-protocol/issues/29). What snapshots use to write a value, public, so the REPL and the micro harness print values and types without copies of their own.

```lisp
(value-constant value val-type instance) → list of instructions, or NIL
  ;; VALUE as INVOKE gives it. i32/i64/f32/f64/v128 .const, ref.null, ref.func of a
  ;; function in INSTANCE (by $name), ref.i31, struct.new / array.new_fixed over a
  ;; tree of GC objects whose type INSTANCE's module has (by $name), extern.convert_any
  ;; of one as an externref. NIL: host externref / anyref, exnref, a function not in
  ;; INSTANCE, a GC object reached twice (shared or cyclic), a type the module lacks.
(write-wat object &key stream style module)
  ;; OBJECT may also be a val-type ("i32", "(ref null $t)"), a func-type, struct-type
  ;; or array-type ("(func (param i32) (result i32))", "(struct (field $x i32))") or a
  ;; type-use ("(param $n i32) (result i32)"), on one line. MODULE: the module whose
  ;; functions and types instructions printed outside it refer to, so call and
  ;; struct.new fold. Anything else: a type-error.
```

- Each `value-constant` call starts with no object seen: the same object in two calls gives the same list. Snapshots keep one seen set over the whole snapshot.
- Packed fields give their stored bits (`(i32.const 255)` for an i8 of -1); reading the constant back stores the same bits.

## Slice 7: the REPL backend (repl-backend-wasm)

Scope: [cl-stack#981](https://github.com/egao1980/cl-stack/issues/981). A [`repl-protocol`](repl.md) backend whose session is one live instance in `wasm-backend-lisp`, in this Lisp (no helper process). Input is annotated WAT. Not here: saving the session as `.wasm` (after [wasm-backend-lisp#3](https://github.com/egao1980/wasm-backend-lisp/issues/3)), the `cl-stack-micro` WAT mode (slice 8), `lisp-mcp` registration.

### Surface

Package `repl-backend-wasm`. Everything else is `repl-protocol`.

```lisp
(make-wasm-backend &key module imports fuel max-depth) → wasm-backend
  ;; MODULE: the session's first module: WAT text (a string), a wasm-module, or NIL
  ;;   (an empty module). Only here may the session have imports and a start.
  ;; IMPORTS: as instantiate's :imports, e.g. host functions that print.
  ;; FUEL, MAX-DEPTH: bounds of every call the session runs (NIL: the engine's defaults).
(repl-spawn backend) → wasm-connection     ; in-process; :command :directory :env ignored
(repl-connect backend …)                   ; repl-not-supported: a session is always spawned
(connection-instance conn) → the live wasm-instance (a new one after a (module …) input)
(connection-engine conn)   → its lisp-engine
```

Example:

```lisp
(defvar *w* (stack-repl:repl-spawn (repl-backend-wasm:make-wasm-backend)))
(stack-repl:repl-eval *w* ";; mean of two numbers
(func $avg (param $sum i32) (param $n i32) (result i32)
  (i32.div_s (local.get $sum) (local.get $n)))")       ; values ("added func 0 $avg")
(stack-repl:repl-eval *w* "(call $avg (i32.const 10) (i32.const 2))")   ; ("(i32.const 5)")
(stack-repl:repl-eval *w* "(call $avg (i32.const 10) (i32.const 0))")   ; a debugger-state
(stack-repl:repl-backtrace *w*)       ; "func 0 $avg, i32.div_s (body 2)", "func 1 $repl:i32, call (body 2)"
(stack-repl:repl-eval *w* "(func $avg (param $sum i32) (param $n i32) (result i32)
  (if (result i32) (i32.eqz (local.get $n)) (then (i32.const 0))
    (else (i32.div_s (local.get $sum) (local.get $n)))))")   ; ("redefined func 0 $avg")
(stack-repl:repl-restart-frame *w* 0)                        ; eval-result ("(i32.const 0)")
```

### Input rules (settled)

One `repl-eval` string is read with `read-wat-input :module (instance-module …) :redefine t`. Its kind decides:

| Input | What happens | Values |
|-------|--------------|--------|
| Module fields (`func global memory table data elem type export`) | `redefine-fields` on the live instance: a field whose `$name` the module has redefines it, the others are added. Calls go through the function's cell, so running callers see a redefinition; frames running the old body keep it until they return or are restarted. | one per field read, in order: `"added func 1 $add"`, `"redefined func 0 $avg"`, `"added memory 0"`, `"added export \"add\""` (kind, index in its space, `$name` when there is one; an export by its name) |
| `(module …)` | A new instance of that module, made with the backend's IMPORTS (start runs, imports allowed). It replaces the session's instance; the old one is dropped. | one `"added …"` per field of the module |
| Instructions, folded or flat | Typed with `type-instructions :module`. They run as the body of a function of type `[] → [results]`, added to the session module on first use and redefined for each run: `$repl` for no results, else `$repl:` and the result types joined by `:` (`$repl:i32`, `$repl:i32:i64`). It is not exported. It is the bottom frame of every backtrace of the run. | one per result: `"(i32.const 42)"`, `"(i64.const -1)"`, `"(f32.const …)"` (any WAT that reads back to the same bits), `"(ref.null func)"`, `"(ref.null extern)"`, `"(ref.func $f)"` |
| Nothing but comments or blanks | Nothing runs. | none |

- Comments (`;;` and `(; ;)`, `;;@think n` included) are kept with the node they precede, as the reader keeps them: a field's comments stay in the session module (`repl-describe`, `repl-documentation`), an instruction's in the body of the `$repl…` function.
- A leading `;;@step` comment on the first instruction runs the instructions with `invoke :step t`: the call stops (`wasm-stepped`) before its first instruction.
- Refused before anything runs, as an **aborted** `eval-result` whose reason is the condition's text (no debugger level): a read error (`wat-syntax-error`, also for input that mixes fields and instructions); a validation error (`wasm-validation-error`); an `import` or `start` field and a redefinition that changes a type (`wasm-access-error` from `redefine-fields`: "cannot add an import to a live instance", "type of a live field cannot change"); instructions that take operands from an empty stack (reason starts `"instructions take operands: "` and the param types, `[i32 i32]`).
- Output: what host functions write to `*standard-output*` during a request is its `eval-result-output`; text written before a stop goes to `repl-output`.

### Stops

A stop of the running call (`wasm-trap`, `wasm-host-error`, `wasm-interrupted`, `wasm-break` / `wasm-stepped`) is a `debugger-state`, returned by the call that was waiting (`repl-eval`, `repl-invoke-restart`, `repl-step`, …). The call stays stopped, its frames live, in its own thread, until a restart or `repl-disconnect`.

- `debugger-state-condition`: the condition's report (`"integer divide by zero …"`, `"interrupted"`, `"stepped: …"`). `condition-type`: the class name as a string (`"WASM-INTEGER-DIVIDE-BY-ZERO"`). `thread`: an integer naming the request. `level`: 1 + the levels pending below it.
- Restarts: the wasm restarts the condition offers, by name (`RETRY-INSTRUCTION`, `USE-VALUE`, `RESTART-FRAME`, `RETURN-FROM-FRAME`, `CONTINUE`, `STEP-INTO`, `STEP-OVER`, `STEP-OUT`), then `ABORT` last, on every level. `restart-info-arguments`: `:some` for `USE-VALUE` and `RETURN-FROM-FRAME`, `:none` for the others. `restart-info-interactive-p`: NIL.
- `repl-invoke-restart`: returns what the resumed call gives next (an `eval-result` or another `debugger-state`). `ABORT` leaves the level: the call unwinds (the instance keeps its state) and the result is an aborted `eval-result`; at a nested level (a stop inside `repl-eval-in-frame`) only that level ends and the outer stop stays pending. A restart of an outer level (`:level`) first aborts the levels above it. `:arguments`: WAT instruction strings, each run in frame 0 (`eval-in-frame`); their values, in order, are the restart's values (`USE-VALUE`: the instruction's results; `RETURN-FROM-FRAME`: frame 0's results). `RESTART-FRAME` restarts frame 0. A restart that takes values invoked without `:arguments` passes none (a type error then comes back as an aborted result).
- `repl-backtrace`: `call-frames` of the stopped call, innermost first; description `frame-description` (`"func 0 $avg, i32.div_s (body 2)"`), restartable.
- `repl-frame-locals`: params, then locals: name `"$sum"`, or `"local 2"` without one; id the local index; value printed as a value above.
- `repl-eval-in-frame frame string`: WAT instructions with the frame's locals (`local.get $sum`, `local.set`). Values printed and joined by one space (`""` for none). A trap inside is a nested stop (the returned `debugger-state`, one level deeper); a read or validation error signals `repl-remote-error`.
- `repl-restart-frame frame`, `repl-return-from-frame frame string` (STRING: WAT instructions run in that frame, their values returned from it): the result of the resumed call.
- `repl-step frame :mode` (`:into` / `:next` / `:out` → `step-into` / `step-over` / `step-out`) at a stop that offers them; at a stop without them it signals a `repl-error`.
- `repl-interrupt`: `interrupt-call` on the latest request's call when it runs, else on the newest running call of the session. The call stops with `wasm-interrupted` (restarts `CONTINUE`, the steps, `ABORT` …).
- `repl-eval :timeout` (default `*repl-timeout*`): no result in time signals `repl-timeout` with restarts `keep-waiting` (wait as long again) and `interrupt` (interrupt the call and return what it gives: its stop). A caller that unwinds abandons the request; the call runs on, and a later stop is recorded (`repl-debugger-states`, a `:debug` event).
- Requests run one at a time (`repl-concurrent-p` NIL); a stopped request gives its turn back, so other requests (a redefinition, a memory grow) run while it waits. Each request runs in its own thread (`concurrency-protocol`).
- `repl-disconnect`: aborts every pending stop, interrupts running calls; the connection is closed (`repl-connected-p` NIL) and later calls signal a `repl-error`.

### Look-up and compile

- `repl-describe name`: the WAT (`write-wat`, comments included) of every field named NAME (`$avg` or `avg`) in any index space; `""` when none.
- `repl-documentation name`: the leading comment texts of that field, each trimmed, joined by newlines; NIL when none.
- `repl-arglist name`: a function's type as WAT, `"(param $sum i32) (param $n i32) (result i32)"`; NIL for no function.
- `repl-completions prefix`: `$names` of the module's fields that start with PREFIX (with or without `$`), sorted, no duplicates.
- `repl-apropos pattern`: `"func $avg"`, `"global $g"` … for the named fields whose name contains PATTERN (case ignored), sorted.
- `repl-macroexpand string`: the input read and printed `:flat` (folded forms unfolded, abbreviations expanded); nothing runs.
- `repl-compile-string string`: module fields only, as a `repl-eval` of fields. A `compile-result`: success and no notes, or not successful with one note of severity `:error` whose message is the condition's text and, for a read error, a `source-location` with the line. Instructions: not successful, note `"not module fields"`.

### Capabilities

`(:eval :output :interrupt :compile-string :compiler-notes :redefine-function :patch-live-frame :break-on-error :backtrace :frame-locals :eval-in-frame :step :restart-arguments :restart-frame :return-from-frame :describe :documentation :arglist :completions :apropos :macroexpand)`. `repl-capability-gaps`: none. Not claimed: `:eval-context` and `:namespaces` (one module per session), `:load-unit`, `:reload-unit`, `:compile-file`, `:frame-source` (no source files), `:redefine-class-in-place`, `:restarts` (wasm code defines none), the inspector, `:find-definitions`, `:xref`, trace, threads, channels. `repl-connection-info`: language `:wasm`, implementation `"wasm-backend-lisp"`, version its ASDF version, features the engine's capabilities as lower-case strings (`"live-frames"`).

### Locked decisions

| Decision | Choice |
|----------|--------|
| **Public interfaces only** | `repl-protocol`, `wasm-protocol`, `wasm-backend-lisp` exports (and the model classes' keyword initargs). What is missing is an issue on the owner. |
| **Debugger is the engine's** | Stops, restarts, frames, stepping and interrupt are `wasm-protocol` slice 5 as `lisp-engine` implements it; the backend maps them, it never re-implements them. |
| **Threads** | One thread per request, locks and waits through `concurrency-protocol`; no `sb-*`, no direct bordeaux-threads (repl-protocol's own bookkeeping aside). |
| **Values** | Printed as WAT constants by `write-wat` of a constant instruction; never a host float. |
| **No helper process** | The instance lives in this Lisp. `connection-info-pid` NIL. |
| **Dependencies** | `repl-protocol` ≥ 0.14.1, `wasm-protocol` ≥ 0.16.0, `wasm-backend-lisp` ≥ 0.9.0 (0.3.0), `concurrency-protocol`; tests add `repl-protocol/conformance` and `rove`. |

### Check

Rove, `repl-backend-wasm/tests` (package `repl-backend-wasm/tests`), public interface only: input rules (each row, comments kept, refusals), values of each type, several results, the `$repl…` function; output and `repl-output`; stops (trap, host error, fuel, interrupt, step), backtrace, locals, eval in frame (nested stop), each restart (retry after a fix, use-value with arguments, restart-frame after a redefinition, return-from-frame), abort at each level; timeout and its restarts; look-ups, macroexpand, compile-string notes; connection info, capabilities, connect refused, disconnect with a pending stop; `run-capability-conformance` with WAT phrases.

### Shipped (0.1.0)

- All 21 contract deftests (283 assertions) pass, `run-capability-conformance` with WAT phrases included; CI green on Linux, macOS and Windows.
- A stop parks the request's own thread in the stop handler; debugger calls run as closures in that thread. Levels follow the Lisp stack, so ABORT and outer restarts are plain unwinding.
- `repl-interrupt` finds the request's call by `invoke … :on-start` (0.5.0, [wasm-protocol#26](https://github.com/egao1980/wasm-protocol/issues/26)).
- `redefine-fields` refuses an `(import …)` input ([wasm-protocol#25](https://github.com/egao1980/wasm-protocol/issues/25)).
- Folded input unfolds, so `;;@step` sits on the folded head (`call`): the backend steps when the first commented instruction carries `@step`.
- Follow-ups: save as `.wasm` ([repl-backend-wasm#2](https://github.com/egao1980/repl-backend-wasm/issues/2), after wasm-backend-lisp#3); `repl-spawn` backend `wasm` in lisp-mcp ([lisp-mcp#131](https://github.com/egao1980/lisp-mcp/issues/131): in-process runtime, needs a decision).

### Printed values (repl-backend-wasm 0.3.0)

[repl-backend-wasm#6](https://github.com/egao1980/repl-backend-wasm/issues/6). How every value prints: `repl-eval` results, `repl-frame-locals`, `repl-eval-in-frame`. Each value is one string on one line.

**A value with a constant form** prints as that constant expression, folded (`value-constant`, `write-wat :module` of the session module, its lines joined by one space, no space before `)`). Read back as input in the same session it gives an equal value: numbers the same bits, a GC object a new object with equal fields (`ref.eq` tells the two apart).

| Result | Prints as |
|--------|-----------|
| numbers | `(i32.const -1)`, `(i64.const 7)`, `(f32.const …)` (any WAT that reads back to the same bits) |
| `v128` | `(v128.const i32x4 0x1 0x2 0x3 0x4)`: four unsigned hex lanes, lane 0 first, whatever shape made it |
| null | `(ref.null func)`, `(ref.null exn)`, `(ref.null any)`, `(ref.null $point)` (the result type's heap type) |
| a function of the session | `(ref.func $f)` |
| `i31` | `(ref.i31 (i32.const -5))` |
| struct / array tree | `(struct.new $point (i32.const 1) (i32.const 2))`, `(array.new_fixed $bytes 2 (i32.const 104) (i32.const 105))`; nested objects nest; packed fields as stored bits (`(i32.const 255)`) |
| a GC object as `externref` | `(extern.convert_any (struct.new $point (i32.const 1) (i32.const 2)))` |

**A value with no constant form** prints as a line comment that starts with `;; `. The reader skips it, so pasting it back runs nothing. It says what the value is:

| Result | Prints as |
|--------|-----------|
| exception (`exnref`) | `;; exn $oops (i32.const 7)`: the tag (`$name`, else `tag N`, its index in the session, else `host`), then each payload value |
| shared or cyclic struct | `;; (ref $node) struct (i32.const 1) <struct $node>`: its type, then each field |
| shared or cyclic array | `;; (ref $points) array 2 (struct.new $point …) (struct.new $point …)`: type, length, then the first 16 elements and `…` when there are more |
| host `externref` / `anyref` | `;; (ref extern) host (:HOST)`, `;; (ref any) host …`: the Lisp object as `prin1` writes it, on one line, cut to 80 characters with `…` |
| a function not in the session | `;; (ref func) not in this session` |

- Type in a comment: the object's own type in the session module (`(ref $node)`; its index when it has no `$name`), else the result's static type.
- Fields, elements and payload values inside a comment print as their constant form when they have one on their own, else as `<struct $t>`, `<array $t N>`, `<exn $tag>`, `<extern host>`, `<any host>`, `<func>`.
- What to do with such a value: keep it in wasm. The input that makes it stores it itself (`(global.set $keep (call $make))`, `table.set`), and later inputs use it from there (`(struct.get $node $v (global.get $keep))`). The REPL keeps no hidden copies. `save-session` of a session that holds one in a global or table signals `wasm-snapshot-value-error` (restart `use-null`).
- Types in messages and look-ups (`repl-arglist`, `"instructions take operands: [(ref null $point)]"`) are `write-wat` of the type; the backend keeps no type printer of its own.
- Dependencies: `wasm-protocol` ≥ 0.16.0, `wasm-backend-lisp` ≥ 0.9.0.

Check: `tests/values-test.lisp` (v128, GC trees, i31, externref of a GC object, null types; each read back; shared, cyclic, exception and host values as comments that run nothing; frame locals; arglist and refusal types).

Shipped: wasm-protocol 0.16.0 ([#54](https://github.com/egao1980/wasm-protocol/pull/54)), repl-backend-wasm 0.3.0 ([#8](https://github.com/egao1980/repl-backend-wasm/pull/8)): 28 deftests pass, the 5 contract deftests built with team-solve. Demo: [cl-stack-demos `harness/wasm`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/wasm), section 16.

---

## Slice 8: WAT mode of cl-stack-micro

Scope: [cl-stack-micro#33](https://github.com/egao1980/cl-stack-micro/issues/33). The micro harness with a different language: the model's whole reply is annotated WAT, run through `repl-backend-wasm` with repl-protocol only. Full text: the cl-stack-micro README, section "WAT mode". Demo: [cl-stack-demos `harness/micro`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/micro

### Surface

```lisp
(micro:make-session :language :wat :host-imports alist …)   ; or bin/micro --wat
(micro:session-language s)        ; :lisp (default) or :wat
micro:+wat-start-module+          ; the session's first module
micro:+wat-system-prompt+         ; the WAT input rules for the model
(stack-wasm:split-wat-input text) ; wasm-protocol 0.7.0: (kind start end) per top-level item
(repl-backend-wasm:save-session conn destination)   ; repl-backend-wasm 0.2.0: standard .wasm
```

### Locked decisions

| Decision | Choice |
|----------|--------|
| **Reply** | Cut with `split-wat-input`; consecutive items of one kind are one run (fields, instructions, or one `(module …)`), one `repl-eval` each. A refused run stops the reply. Only comments: the turn ends. |
| **Harness state** | `*system*` and `*history*` stay in the harness; the session reaches them through host imports from module `"micro"`: `print`, `print_i32/i64/f64`, `read_line`, `system_length/read/write`, `history_length/kind/read/delete`. |
| **Strings** | UTF-8 in the exported memory `"memory"`, `(ptr, len)`; a function that hands text back takes `(ptr, cap)` and returns the full length. The harness never allocates in wasm memory. |
| **Bounds** | `timeout`, `value_cap`, `output_cap` are exported mutable i32 globals, read at the start of each reply; a bad value is put back with a note. |
| **Debugger** | As in Lisp mode: a lone integer picks a restart, a `[value]` restart takes the next reply as WAT instructions, frame operations by name with WAT strings. |
| **Look-ups** | `(describe $f)`, `(documentation $f)`, `(arglist $f)`, `(apropos "x")`: repl-protocol, answer to the model alone. |
| **Save** | `--save` writes `session.wasm` (`save-session`) and `session-state.lisp` (system, history, thinking); `--wat --resume DIR` starts from them. 0.11.0: `--replay DIR` (`replay-session`) re-runs the `session.wat` log against the current model, `:definitions` runs only field and module runs; divergences are counted and the user can stop ([cl-stack-micro#34](https://github.com/egao1980/cl-stack-micro/issues/34)). |

### Check

`cl-stack-micro/tests`, `tests/wat-test.lisp`: 22 deftests with a scripted model (turns, runs, printed output, thinking, refusals, each debugger path, host imports, globals and timeout, look-ups, `:host-imports`, `(module …)`, save and resume).
`tests/wat-replay-test.lisp`: 7 deftests (log marks, rebuild, `with-session`, definitions only, divergence and stop, missing log, printed values in the prompt).


---

## Slice 9: WAT as Lisp forms

Scope: [wasm-protocol#56](https://github.com/egao1980/wasm-protocol/issues/56). A second front end onto the same model: WAT written as Lisp lists, built with backquote, read and printed by the Lisp reader and printer. WAT strings stay. An opt-in reader macro embeds exact literal WAT in Lisp source. Wasm-level macros (`define-wat-macro`) are a later issue.

### Surface

```lisp
(read-wat-forms items &key module redefine func) → (values object kind replaces)
  ;; ITEMS: a list of top-level items, as many as WAT text would have.
  ;; Same keys, kinds (:module :fields :instructions) and values as read-wat-input.
(wat &body items) → (values object kind replaces)          ; macro over read-wat-forms
(wat-forms object &key (style :folded) module (package *package*)) → list of top-level items
  ;; OBJECT as for write-wat. (read-wat-forms (wat-forms x)) reads back wasm-equal.
(wat-readtable &key (readtable *readtable*) (sub-char #\w)) → a new readtable with #w
wat-reader-error                                            ; reader-error and wat-syntax-error
```

Forms are accepted wherever WAT text is: `read-wat` and `read-wat-input` take a list as forms; `eval-in-frame` and `redefine-fields` take forms as well as a list of nodes; `instantiate` takes a module, WAT text or forms.

```lisp
(wat (module
       (func $add (export "add") (param i32 i32) (result i32)
         (:comment "@think 1")
         (i32.add (local.get 0) (local.get 1)))))      ; → #<wasm-module>, :module, NIL

(let ((n 42))
  (read-wat-forms `((func $k (result i32) (i32.const ,n)))))            ; :fields

(wat `(module ,@(loop for i below 3
                      collect `(func (export ,(format nil "f~D" i)) (result i32)
                                 (i32.const ,i)))))

(wat (func (:id "Add") (result f32) (f32.const |nan:0x200000|)))       ; exact id, NaN payload

(wat-forms (read-wat "(module (func $f (result f64) (f64.const 1.5)))") :package p)
  ;; → ((module (func $f (result f64) (f64.const 1.5d0)))) with symbols interned in P

(setf *readtable* (wat-readtable))   ; opt in, e.g. in a file's (eval-when (…) …)
#w(func $Add (param $X i32) ;; a comment, kept
     (f32.const 0x1.8p+1) drop)      ; → a form: the same module as the text gives
```

### Forms

| Lisp | WAT |
|------|-----|
| list | a parenthesised group. NIL (an empty group) is malformed |
| list headed by a keyword | a directive, below; any other keyword head is malformed |
| symbol | one token whose text is the symbol name, downcased when the name has no lower-case letter, exact when it has one (`i32.add`, `$sum`, `offset=4`, `inf`, `0x10`, `\|nan:0x200000\|`, `\|$Add\|`). Package does not matter. Text that is not exactly one token (blanks, parens, `;`, `"`) is malformed |
| integer | its decimal text |
| float | its exact value (as `rational` gives it, written as an exact hex float), rounded to nearest-even to the constant's width, as the engine rounds a real argument. Only finite floats. `-0.0` keeps its sign. Write `0.1d0` for an `f64` 0.1: a `single-float` 0.1 is 0.100000001490116… |
| string | a WAT string of the string's UTF-8 octets |
| vector of octets (not a string) | a WAT string of those octets |
| `(:id "text")` | the id token `$text`, text exact (any case, any characters: a 3.0 quoted id `$"a b"` is `(:id "a b")`) |
| list headed by a symbol `@x` (not `@custom`) | a 3.0 annotation: dropped, as the lexer drops `(@x …)` |
| `(:token "text")` | exactly one token, as the lexer reads TEXT |
| `(:comment "text")` | the line comment `;;text`. TEXT has no newline |
| `(:block-comment "text")` | the block comment `(;text;)`. TEXT balances its `(;` and `;)` |
| anything else (ratio, character, NIL as an item, other objects) | malformed |

Comments sit where they would in text and attach to nodes by the same rules (§ Slice 1, Comments).

### `wat`

- Leading keyword–value pairs are options, evaluated, passed to `read-wat-forms`: `:module`, `:redefine`, `:func`.
- Each other argument is a WAT item, taken as written, when it is an atom, a directive, or a list headed by a WAT word: `module`, a module field keyword (`type`, `rec`, `import`, `func`, `table`, `memory`, `global`, `export`, `start`, `elem`, `data`, `tag`, an `@` annotation) or an instruction name.
- Any other list is Lisp code, evaluated at run time: a backquote template, a function call. Its value is one item when it is an atom or a list headed by a symbol, otherwise a list of items spliced in place; NIL adds nothing.
- Bare commas are not Lisp outside a backquote: Lisp values go in through a backquoted argument or through `read-wat-forms`.

### Macros (`define-wat-macro`, 0.23.0)

```lisp
(define-wat-macro name lambda-list &body body)
(wat-macroexpand form) → list of items
```

- A group headed by the symbol NAME, at any depth of the forms `read-wat-forms` and `wat` read, is replaced by what BODY returns: one item when an atom or a list headed by a symbol, otherwise a list of items spliced in, NIL for nothing. LAMBDA-LIST destructures the unevaluated rest of the group.
- NAME is the Lisp symbol itself; a WAT word (field keyword, instruction, `param`, `then`, …), a keyword or NIL is a `type-error`. WAT text never calls a macro.
- Outer calls expand first; expansions are expanded again, at most 200 deep (`wat-syntax-error`).
- The model holds the expansion only, so `wat-forms` shows that.

### Forms out (`wat-forms`)

- One list of top-level items: a module is `((module …))` with its leading comments before it; a field is one item; instructions are their items (`:flat` gives `i32.const 1` as two items).
- Symbols are interned in PACKAGE under the up-cased token text, so the standard printer writes them without escapes where it can. PACKAGE must not be the keyword package.
- A symbol only for a run of idchars that reads back the same. An id with an upper-case letter, a blank or a non-ASCII character is `(:id "text")`; any other such token is `(:token "text")`, and so is a group head `@x` that is no annotation.
- Integers: Lisp integers. `f32` / `f64` constants and float lanes: a `single-float` / `double-float` of the same value, finite ones only; infinities and NaNs are symbols whose text is `inf`, `-inf`, `nan:0x…` or `-nan:0x…`. `-0.0` keeps its sign.
- Strings: a Lisp string when the octets are valid UTF-8 with no control character other than tab and newline; otherwise a simple-vector of octets.
- Comments: `(:comment …)` and `(:block-comment …)`.
- The result prints with `prin1` under `with-standard-io-syntax` (`*package*` bound to PACKAGE) and reads back, in any package, to forms that read to an equal object.

### Reader macro

- `wat-readtable` returns a new readtable: a copy of READTABLE (NIL: the standard readtable) with `#` SUB-CHAR (`#w` and `#W` by default). The standard readtable and `*readtable*` are not changed. cl-stack has no named-readtable facility; use it with `(eval-when (:compile-toplevel :load-toplevel :execute) (setf *readtable* (wasm-protocol:wat-readtable)))` at the top of a file (compile-file and load rebind `*readtable*` per file) or bind `*readtable*` around `read`.
- `#w` skips blanks, then reads one parenthesised WAT group from the stream with the WAT lexer: strings with their escapes, `;;` line comments, nested `(; ;)` block comments, case-sensitive ids, WAT number syntax. It returns that group as a form: tokens as in forms out, except that a number token is a Lisp integer only when its text is the integer's plain decimal (`42`, `-7`), otherwise a symbol with its exact text (or `(:token …)` when the text has an upper-case letter), so nothing is rounded or normalised.
- `(read-wat-forms (list #w(…)) …)` gives what `(read-wat-input "(…)" …)` gives, errors included.
- Unbalanced or unterminated text, end of file, or no `(` after `#w`: `wat-reader-error` at read time. Under `*read-suppress*` the group is skipped and NIL returned.

### Conditions and restarts

| Condition | Parent | Notes |
|-----------|--------|-------|
| `wat-syntax-error` | `wasm-error` | Malformed forms. Line and column are NIL for forms; the message names the offending form. `skip-field` as for text. |
| `wat-unknown-identifier` | `wat-syntax-error` | As for text, with `use-value`. |
| `wat-reader-error` | `reader-error`, `wat-syntax-error` | From `#w`. Line and column count from the `(` after `#w` (line 1, column 1). |

### Locked decisions

| Decision | Choice |
|----------|--------|
| **One model** | Forms are a front end onto the same reader: forms and text that spell the same tokens give `wasm-equal` objects, comments included. Nothing new in the model. |
| **No interning on read** | `read-wat-forms` reads symbol names only; it interns and evaluates nothing. `wat-forms` interns in PACKAGE only. |
| **Strings vs ids** | A Lisp string is always a WAT string. Ids are symbols, or `(:id …)` for exact text. |
| **Floats** | A Lisp float stands for its exact value, as a real passed to the engine does; exact text through a symbol or `(:token …)`; no host NaN or infinity. Out: floats of the constant's width, built exactly from the bits; non-finite values as symbols. |
| **Readtable** | Opt-in function, no global change, no third-party named-readtables. Default dispatch `#w`. |
| **Lists of nodes** | Where a list of nodes was accepted (`eval-in-frame`, `redefine-fields`) it still is: a list whose elements are all `wasm-node`s is nodes, any other list is forms. |

### Check

`wasm-protocol/tests`: `tests/forms.lisp` (forms in: tokens, numbers, strings, directives, comments, splicing, the `wat` macro, errors, entry points), `tests/forms-out.lisp` (forms out, printing), `tests/wat-reader.lisp` (the reader macro), `tests/forms-spec.lisp`: every module of the wg-2.0 and wg-3.0 suites goes model → forms → model `wasm-equal` (`:folded` and `:flat`, and through `prin1` / `read` in a fresh package), and through `#w` on its printed text; every quote module's source through `#w` reads like `read-wat`, and every `assert_malformed` quote module is refused through `#w` as through text.
