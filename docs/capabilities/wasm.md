# wasm: WebAssembly modules, text, binary and an engine

**Epic:** [cl-stack#946](https://github.com/egao1980/cl-stack/issues/946). **3.0 features:** [wasm-protocol#4](https://github.com/egao1980/wasm-protocol/issues/4).
**Status:** slice 1 shipped as `wasm-protocol` 0.1.0 ([wasm-protocol#1](https://github.com/egao1980/wasm-protocol/issues/1)), slice 2 as 0.2.0 ([wasm-protocol#2](https://github.com/egao1980/wasm-protocol/issues/2)), slice 3 (validation) as 0.3.0 ([wasm-protocol#3](https://github.com/egao1980/wasm-protocol/issues/3)). Demo: [cl-stack-demos `harness/wasm`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/wasm).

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
| **Names** | With `:names t` every name the name section holds survives: module, functions (imported too), locals and params (imported functions' params too), labels, types, tables, memories, globals, elems, datas, and the params of type definitions. Every `idx` gets the name of what it refers to (function, local, label, type, table, memory, global, elem, data) when that has one, also where the text wrote a number; a label idx that targets the function body has no name. With `:names nil` every name is NIL. |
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
  ;;   returns for kind :fields (a func with an inline export is two fields).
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
- An import of kind K when MODULE (or an earlier field of FIELDS) defines a K: `"import after function"` (`table`, `memory`, `global`): an import would renumber the defined ones. The text reader refuses imports after any definition; the REPL reads such input on its own (slice 7).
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
