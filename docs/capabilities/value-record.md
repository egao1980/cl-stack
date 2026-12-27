# value-record — immutable value records with flat storage

**Issue:** [#732](https://github.com/egao1980/cl-stack/issues/732)  
**Repos:** [`value-protocol`](https://github.com/egao1980/value-protocol)  
**Current (2026-12-27)** value-protocol **0.3.1**: constructors check on every Lisp, `define-checked-struct`.
**Demo:** [cl-stack-demos `harness/value-records`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/value-records).  
**Status (2026-12-10):** shipped, alpha. CI on SBCL (Linux, macOS, Windows), ECL, CCL and ABCL. No separate backend repos: the SBCL and ABCL work came out as findings (see Backends). The measurements in the first sections were taken before the library existed, with throwaway scripts.

A value record is a small immutable struct that has no identity, like a number. Two records with the same fields are the same value. That rule lets a library store them flat in arrays, and lets a compiler keep them in registers, without the program being able to tell.

SBCL already has one type that works this way: `(complex double-float)`. It is immutable, `eql` by value, unboxed in registers and struct slots, and has a specialised array. This brief is about letting users define more such types, on every implementation.

Conventions: [API.md](../API.md).

---

## The request

From an outside user:

- Read-only structs could get extra optimisations.
- If they are `eq` like numbers, they could have array specialisations.
- There should be gains in GC, untagged representation and elimination when inlining.
- It should not be limited to SBCL.

## What SBCL does today

Measured on SBCL 2.6.11, arm64 macOS. The record is three `double-float` slots, all `:read-only`, with an inline constructor, compiled at `(speed 3) (safety 0)`.

### Allocation and inlining

| Case | Heap bytes per call |
|------|---------------------|
| Build a record, read two fields, drop it | 48 |
| Same, with `dynamic-extent` (record with `double-float` slots) | 48 here; 32 for a two-slot record. Not stack-allocated |
| Same, with `dynamic-extent` (record with `fixnum` slots) | 0 |
| Two nested calls of an inlined `v+`, read one field | 96 (both intermediate records are built) |
| Full call that returns a record | 48 |
| Full call that returns three doubles as multiple values | 32 (two new boxed doubles; the third value was already boxed) |

- SBCL does not remove a record that never escapes. Inlining the constructor and the accessors is not enough.
- `dynamic-extent` did nothing for the record with raw double slots in this build. I did not find out why.
- Across a full call, doubles passed as multiple values are boxed too. Multiple values only win inside one compilation unit, with local calls.

### Slot reads

- A `:read-only` slot is read again after an unknown call. The first read is not reused.
- A field of a literal read-only record is loaded at run time. It is not folded to a constant.

So SBCL does not use `:read-only` for optimisation in these two cases.

### GC

2,000,000 records held in a `simple-vector`, against one flat `double-float` array with the same data.

| Case | Vector of records | Flat array |
|------|-------------------|------------|
| Build | 83 ms | 4 ms |
| Sum all fields, 20 passes, allocation order | 49 ms | 31 ms |
| Same after shuffling the vector | 251 ms | 31 ms |
| Full GC, allocation order | 33 ms | 6 ms |
| Full GC after shuffling the vector | 192 ms | 6 ms |
| Minor GC, nothing changed | 1 ms | 1 ms |
| Replace every element with an updated copy | 26 ms | 3 ms |
| Minor GC after that | 12 ms | 1 ms |

- Records with raw slots cost the same in a full GC as records with boxed slots (33 ms against 34 ms). The cost is per object.
- Old records cost nothing in a minor GC as long as nothing writes to the vector.
- Functional update of a boxed vector is where immutable records hurt most: each update allocates, and the old vector then points at young objects, so the next minor GC has to scan it.
- The flat array avoids all three costs.

## What needs the implementation, and what a library can do

| Gain | Library | Needs compiler or runtime work |
|------|---------|--------------------------------|
| Flat arrays of records | Yes, as a generated vector type over specialised arrays | `(make-array n :element-type 'point)` |
| No per-element GC cost | Yes, it follows from flat storage | |
| Field read from an array without allocation | Yes, compiler macros rewrite `(point-x (vref v i))` to one `aref` | |
| Records nested flat in other records | Yes, the macro expands the fields in place | |
| No allocation for a local record | Partly: a binding macro that keeps the fields in variables | General removal of non-escaping records |
| No allocation across calls | Partly: a generated entry point that takes the fields as arguments | An unboxed calling convention |
| `eql` by value | No. Opt-in interning makes equal records `eq` | Yes |
| Reuse and folding of read-only slot reads | No | Yes (small in SBCL: mark the accessors foldable and flushable) |
| No write barrier, read-only pages, deduplication in the GC | No | Yes |

## Decisions

| Decision | Choice |
|----------|--------|
| **Contract** | The identity of a value record is unspecified. `eq` on two records has no defined result, and an implementation or this library may copy a record at any time. This matches the `:unboxable` proposal by Bike (see prior art), so a record can map to a native feature later. |
| **Definition** | A macro, `define-value-record`, that expands to `defstruct`. Every slot is typed and read-only. No copier, no inheritance, no `:type` option. |
| **Type checks** | A constructor signals `type-error` for a value that is not of its field's type, on every Lisp (0.3.0). CLHS leaves that open for `defstruct`: SBCL, CCL and ECL check (CCL not a slot whose type names the structure being defined), ABCL and Miser do not; the generated constructor covers the gaps (0.3.1). `define-checked-struct` gives plain structures the same guarantee; use it in place of `check-type` in each constructor. |
| **Why not a metaclass** | A CLOS metaclass can enforce the rules, but standard objects get no layout gain and slower access. A metaclass can be added later for people who want `defclass` syntax. |
| **Equality** | Generated `value=` and `value-hash`, field by field, using `eql` on leaf fields and `value=` on nested records. Registered as a hash table test where the implementation allows it. |
| **Interning** | `:intern t` keeps a weak table, so equal records are `eq` and work as `eql` keys and in `case`. Off by default: it costs a lookup per construction. |
| **Flat fields** | A field is flat when its type is a float, a bounded integer, a character, or a flat value record. A record is flat when all its fields are. |
| **Flat storage** | `value-vector` for flat records. One specialised array when all fields share a type, one array per field otherwise. |
| **Element access** | `(vref v i)` builds a record. Compiler macros turn field reads and field writes on a `vref` form into single array accesses. A write to one field is defined as replacing the element with an updated copy. |
| **Update** | `(with record :field value …)` returns a new record. |
| **Redefinition** | A record type is sealed. Redefining it with other fields signals an error with restarts, since live flat vectors depend on the layout. |
| **Threads** | Records are safe to share. A flat element wider than one word can be seen half-written by another thread. This is documented; the library adds no locks. |
| **Printing and literals** | Generated `print-object` and `make-load-form`, so records print readably and can appear in compiled files. |
| **Errors** | Conditions and restarts, as elsewhere in the stack. |

## Surface

```lisp
(define-value-record point
  (x 0d0 :type double-float)
  (y 0d0 :type double-float))

(point 1d0 2d0)   (make-point :y 2d0)   ; constructors
(point-x p)                             ; reader, no writer function
(point-with p :x 3d0)   (with p :x 3d0) ; updated copy
(point= p q)   (value= p q)   (value-hash p)
(setf (point-x p) 3d0)                  ; stores an updated copy in the place P

(let ((v (make-point-vector 1000000)))
  (setf (point-vref v 0) (point 1d0 2d0))
  (point-x (point-vref v 0))            ; one aref, no allocation
  (incf (point-y (point-vref v 0)) 1d0) ; one read, one write
  (with-value (point x y) (point-vref v 0) (+ x y))
  (point-vset v 1 3d0 4d0)              ; store by fields, no record is built
  (do-value-vector ((point x y) v :index i)
    (setf x (float i 1d0))              ; X and Y are places in the vector
    (incf y x)))

(define-value-record (token :intern t) (kind :word :type symbol))
(eq (token :word) (token :word))        ; → T
```

What shipped differs from the first sketch in three places:

- Vectors are typed per record (`point-vector`, `point-vref`). The generic `vref` and `make-value-vector` work but build records.
- `setf` of a field works on any place and stores an updated copy there.
- Value tables are the library's own (`make-value-table`, `value-table-get`), the same on every implementation.

Added after 0.1.0:

- `point-vset` stores an element by its field values. A nested constructor call in its arguments is opened, so nothing is built (0.2.0, 0.2.2).
- `do-value-vector` binds fields as places (0.2.0).
- Fusion looks through macros and symbol macros. A local function named like an accessor is respected on SBCL and CCL (0.2.0).
- A field read from a literal record or a `defconstant` is done at compile time (0.2.1).
- Fused writes check the declared field type before anything is stored (0.2.2).

Library benchmark (SBCL 2.6.11, 2M records of three doubles; `bench/RESULTS.md` in the repo):

| | Vector of records | `p3-vector` |
|---|---|---|
| Fill | 23 ms | 3 ms |
| Sum all fields, 20 passes | 35 ms | 33 ms |
| Update one field of each | 24 ms | 1 ms |
| Full GC with the data live | 44 ms | 8 ms |

Demo, a million notes with a nested pitch (records / flat): fill 40 ms and 92 MB / 2 ms and 0 MB; every note an octave up 29 ms and 92 MB / 1 ms and 0 MB; full GC 40 / 5 ms; reads level.

What still builds a record: an element passed through a variable or a function call. Removing that needs scalar replacement in the compiler.

## Backends

### Probe (2026-12-09, darwin/arm64)

One script, run on each installed implementation. 1,000,000 records of three doubles.

| | SBCL 2.6.11 | CCL 1.14 | ECL 26.5.5 | ABCL 1.9.2 | CLISP 2.49.92 |
|---|---|---|---|---|---|
| Specialised array for `double-float`, `single-float` | yes | yes | yes | **no** | **no** |
| For `(unsigned-byte 8/16/32)`, `character` | yes | yes | yes | yes | yes |
| For `(unsigned-byte 64)`, `(signed-byte 32/64)`, `fixnum` | yes | yes | yes | **no** | **no** |
| `make-hash-table` with a test function and `:hash-function` | yes | yes | yes | no | no |
| Weak table keyword | `:weakness` | `:weak` | `:weakness` | `:weakness` | `:weak` |
| Sum of all fields, 10 passes: records / flat | 10 / 7 ms | 34 / 37 ms | 665 / 607 ms | 60 / 99 ms | 3853 / 4160 ms |
| Full GC with the data live: records / flat | 20 / 6 ms | 31 / 8 ms | 8 / 1 ms | 719 / 701 ms | 46 / 19 ms |

- ABCL's GC figure is mostly the fixed cost of `System.gc()`.
- LispWorks, Allegro and Clasp are not installed here and were not probed.

What the probe changes in the design:

- Flat storage is a clear win on SBCL, CCL and ECL.
- On ABCL and CLISP a "flat" array of doubles is a plain boxed array, and it was slower than a vector of records. The portable layer must not assume that flat is faster.
- Hash tables with a user test work on SBCL, CCL and ECL only, so the library needs its own fallback.

### What a backend supplies

The portable layer asks four questions. Each has a default that works everywhere.

| Hook | Question | Portable default |
|------|----------|------------------|
| **Leaf storage** | Which array holds values of this leaf type? | `upgraded-array-element-type` at macro-expansion time. If it answers `T`, the field is not flat on this implementation. |
| **Value tables** | How to make a hash table keyed by `value=`? | An `eql` table keyed by `value-hash`, with a short list per key. |
| **Weak tables** | How to make the intern table weak? | Feature-conditional keyword (see the probe). A strong table with an explicit `clear` where none exists. |
| **Hints** | Extra declarations for accessors and constructors | None. |

Rules:

- The API is the same on every implementation. `value-vector` falls back to a `simple-vector` of records when a record is not flat there. `flat-p` reports which one you got.
- Simple feature-conditional code lives in `value-protocol`. A backend gets its own repo only when it needs compiler internals or foreign code.
- Every backend runs the same Rove suite, plus a per-implementation allocation budget.

### Per implementation

**SBCL** (required gate) — repo `value-backend-sbcl`
- `freeze-type` on every record type.
- Value tables through `:test` + `:hash-function`.
- Accessors marked foldable and flushable, so a read-only slot is read once and literal records fold.
- Find out why `dynamic-extent` skips records with raw double slots, and report it upstream if it is a bug.
- Later, if wanted: interleaved mixed-type layout in one byte vector, read through `sb-sys:sap-ref-*`.
- Out of scope: `eql` by value and `make-array :element-type`. Those are patches to SBCL.

**CCL** (recommended) — in `value-protocol`
- Leaf storage and value tables work as they are (`:test` + `:hash-function`, `:weak`).
- Struct slots are boxed, so a record with float fields costs one object per field. Flat vectors remove that; the full GC went from 31 to 8 ms.
- In 0.2.7, `do-value-vector` exposes the field type to CCL outside the local optimization declarations. Ten passes over two million three-double records took 79.8 and 94.2 ms in two [benchmark runs](https://github.com/egao1980/value-protocol/blob/main/bench/RESULTS.md), down from 1284.6 ms on 0.2.6. These figures measure flat reads on one machine.

**ECL** (required smoke) — in `value-protocol`, native part optional
- Leaf storage, value tables and `:weakness` all work.
- The collector does not scan pointer-free arrays, so flat storage helps the GC (8 to 1 ms).
- Field loops were about 60 times slower than SBCL in both layouts. First step: find the declarations that make ECL keep doubles unboxed in the C it generates. If that is not enough, accessors through `ffi:c-inline`.

**ABCL** (required smoke) — repo `value-backend-abcl`
- No specialised arrays for floats or 64-bit integers. Leaf storage needs Java primitive arrays (`double[]`, `long[]`) through the `java` package.
- That has to be measured first. If access through the Java interface is slower than a boxed vector, ABCL keeps the `simple-vector` fallback and only gets V1.
- No user hash tests: it uses the portable value-table default.
- Later: map records to JVM value classes when JEP 401 leaves preview.

**CLISP** (stretch, no CI) — portable defaults only
- Same array gaps as ABCL, and byte-compiled code. Records and `value=` work; flat storage falls back.
- No dedicated work planned.

**LispWorks, Allegro, Clasp** — portable defaults only, not probed
- No backend until someone can run the suite there.
- Clasp: unboxed struct slots are an open issue upstream (#1448).

### Outcome (2026-12-10)

- **SBCL:** no backend repo. Done in the library: compile-time folding of literal fields. Findings: an unused record is deleted; a record that is built, read and dropped is still allocated; `dynamic-extent` does not stack-allocate a struct with raw slots on arm64 (x86-64 not checked); SBCL has no common-subexpression pass, so reader flags would not make a slot read happen once ([value-protocol#2](https://github.com/egao1980/value-protocol/issues/2)).
- **ABCL:** in CI. Java `double[]` through the `java` package was 30 times slower than a vector of records (1075 ms against 35 ms for 10 sums of 1M records), so ABCL keeps the fallback and there is no backend repo ([value-protocol#3](https://github.com/egao1980/value-protocol/issues/3)).
- **CCL, ECL:** in CI, no changes needed. The ECL float-unboxing work is not started.

### Order (as planned on 2026-12-09)

1. SBCL, with V1 and V2.
2. CCL and ECL: run the suite and the benchmark in CI, fix what the numbers show.
3. ABCL: measure Java arrays, then decide.
4. Others on request.

## Prior art

Searched on 2026-12-09. No Common Lisp library was found that combines an immutable record definition, generated flat vectors and fused accessors.

**Common Lisp**

- **Bike, "DEFSTRUCT stuff"** (gist, last active 2022): a spec-style proposal for an `:unboxable` defstruct option. Such records are `eql` when their class and fields are `eql`, `eq` is not guaranteed, slots are read-only, and the option is not inherited. It names the `eql` rule as the obstacle to unboxed arrays. A proposal only. It is the closest match to this brief's contract. <https://gist.github.com/Bike/168c37f74ddd67eebda1719e33759c13>
- **Philipp Marek, `sb-udef-immediate`** (sbcl-devel, 2024 and June 2026): column-oriented structs for SBCL. An object is an immediate that carries a type tag and a row index. Built for an in-memory database with over 10M small structs; reports roughly half the heap. SBCL only, rows are not garbage collected yet, and it was proposed as a contrib. An earlier question about new immediate types got the reply "don't do that" from an SBCL maintainer. <https://sourceforge.net/p/sbcl/mailman/message/59344394/>
- **no-defun-allowed, "An immodest proposal for array-of-structs"** (gist, 2021): packs structs in one vector and hands out interior pointers or handles. It keeps reference semantics and mutation, the opposite choice to this brief. A design note only. <https://gist.github.com/no-defun-allowed/d66146c4768a17feddc01763bc4a3f7e>
- **unboxables** (digikar99): arrays of structs in foreign memory through CFFI. Mutable, each element read allocates a wrapper, and the README calls it a proof of concept. <https://github.com/digikar99/unboxables>
- **immutable-struct** (guicho271828, 2015): a `defstruct` variant with read-only slots and pattern-matching support. No equality, hashing or flat storage. <https://github.com/guicho271828/immutable-struct>
- **ucons** (marcoheisig): hash-consed conses, so equal trees are `eql`. Conses only. <https://github.com/marcoheisig/ucons>
- **Clasp issue #1448**: unboxed struct slots; the runtime work has not started. <https://github.com/clasp-developers/clasp/issues/1448>
- **ACL2 `hons`**: hash-consing in production use.
- **Standard CL:** `(defstruct (p (:type (vector double-float))))` gives an unboxed homogeneous record everywhere, without a type of its own.

**Other languages**

- **Henry Baker, "Equal Rights for Functional Objects"** (OOPS Messenger, 1993): immutable objects should be compared by value; defines `egal`.
- **Julia:** `===` compares immutable values by content and is called egal in its documentation. Immutable structs without references are plain data and are stored inline. <https://docs.julialang.org/en/v1/devdocs/object/>
- **Java, JEP 401** (Valhalla): value classes give up identity and may be flattened. It is a preview feature targeted at JDK 28. Its notes cover torn reads and nullability. <https://openjdk.org/jeps/401>
- **Haskell `Data.Vector.Unboxed`:** stores a vector of tuples as one array per field, as a library. The same idea as `value-vector`.
- **C#, Swift, Go, OCaml:** value structs and unboxed types built into the language.

## Phases

1. **V1, records:** done in 0.1.0. `define-value-record`, `value=`, `value-hash`, `with`, `with-value`, printing, load forms, interning.
2. **V2, flat storage:** done in 0.1.0. Typed value vectors, fused field reads and writes, nested flat records.
3. **V3, proof** ([value-protocol#5](https://github.com/egao1980/value-protocol/issues/5)): done. Demo `harness/value-records`. music-theory 0.7.0 keeps `spelled-pitch`, `pitch-class-name` and `interval` as value records, with bounded fields (octave one byte, interval sizes ±32767). Numbers for SBCL, CCL, ECL and ABCL: [value-protocol bench/RESULTS.md](https://github.com/egao1980/value-protocol/blob/main/bench/RESULTS.md). On SBCL and CCL fills and updates are 9 to 60 times faster with no allocation, a full GC 5 to 7 times faster, reads level or a little slower. On ABCL flat storage is slower ([value-protocol#11](https://github.com/egao1980/value-protocol/issues/11)). The move needed one library change, 0.2.3: `with-value` and `do-value-vector` take field names from any package.
4. **V4, backends:** closed as findings for SBCL ([#2](https://github.com/egao1980/value-protocol/issues/2)) and ABCL ([#3](https://github.com/egao1980/value-protocol/issues/3)) (see Backends, Outcome). Decide then whether to raise `eql` and array work upstream.

## Tests

- Rove suite, run on SBCL, CCL and ECL.
- Property tests: a `value-vector` behaves like a `simple-vector` of records under any sequence of reads, writes and updates, compared with `value=`.
- Allocation checks: field reads and writes through `vref` allocate nothing (measured, per implementation).
- A benchmark system that reproduces the tables above, with the output committed.

## Open questions

- Should `vref` on a non-flat record type be an error, or fall back to a `simple-vector`?
- Array-of-fields or one interleaved array when the fields share a type? Interleaved is better for whole-record access, separate arrays for scans over one field.
- Multi-dimensional flat arrays and displaced views: first version or later?
- Does the user who asked want `eql` semantics enough to carry an SBCL patch? The mailing-list history suggests upstream interest is low.
