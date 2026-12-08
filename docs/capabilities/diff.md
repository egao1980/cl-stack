# diff-protocol (R0 + R1) — diffs as values

**Plan:** the harness plan (not public), Track R. MBT [#283](https://github.com/egao1980/cl-stack/issues/283).
**Current (2026-12-06):** `diff-protocol` **0.4.0**.  
**Status:** the brief is **locked for R0** (shipped, diff-protocol 0.1.0) and **locked for R1** (text engine, tree engine, `:unified`, the diff-protocol#2 fix: see [R1 — locked](#r1--locked)). Version **0.3.0** exports the [engine extension API](#engine-extension-api-030) ([diff-protocol#6](https://github.com/egao1980/diff-protocol/issues/6), [#7](https://github.com/egao1980/diff-protocol/issues/7)). The contract is `diff-protocol/tests` (Rove) in [`egao1980/diff-protocol`](https://github.com/egao1980/diff-protocol). The implementation goes through **team-solve**.

diff-protocol treats a diff as a **value**: a tree of `change`s computed by an engine for one content type. Diffs are applied, inverted, composed, rebased and three-way merged without touching any store. `revision-protocol` (the other R0 half) depends on this repo. This repo depends on nothing in the stack.

R0 ships the core values, the sexp / plist engine, and `render-diff` / `parse-diff` for `:summary` and `:sexp`. The text, tree, lisp-form, JSON and schema engines and the `:unified` / `:json` formats are later milestones (R1, R3, R2).

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Package** | The package is `diff-protocol`, with the nickname `stack-diff`. The test system is `diff-protocol/tests` (Rove from OCI). |
| **Dependencies** | None at R0 (no `revision-protocol`, `cl-stack-pathlib`, git, SQL, serdes). |
| **Value** | A `diff` holds changes, a level and an engine. A `change` holds kind, path, footprint, before, after and children. Both are immutable by contract: no GF mutates a diff or a state. |
| **Kinds** | `:add` `:remove` `:modify` `:move` (type `change-kind`). Anything else is a `type-error` from `make-change`. |
| **Footprint** | A list of resource strings (`"sexp:/a/b"`, later `"path:src/x.lisp"`, `"table:widgets"`). These are the same strings that permissions and `revision-protocol` use. |
| **Levels** | `:summary` `:changes` `:content` (type `diff-level`). The default is `:changes`. |
| **Lazy content** | `before` / `after` are a value or a thunk (`:before-fn` / `:after-fn`). A thunk is forced once on first read and cached. |
| **Opaque** | An `opaque-change` has a known footprint and unknown content (a migration step with arbitrary code). |
| **Engines** | One CLOS class per content type, a subclass of `diff-engine`. R0 has `sexp-diff-engine`, named `:sexp`. |
| **Conflicts** | `rebase-diff` and `three-way-diff` return conflicts as **data** (`diff-conflict`) and never signal. `apply-diff` **signals** `apply-conflict`. |
| **Errors** | `diff-error` is the parent of `irreversible-change`, `apply-conflict` and `unsupported-content`. These are CLHS 9 conditions with restarts. |
| **Serialization** | The `:sexp` render is the canonical, complete, plain-data form (keywords, strings, numbers, lists), which makes it serdes-friendly. A `serdes-protocol` adapter system comes later. The core does not depend on serdes. |

---

## Values

```lisp
(make-change kind &key path from footprint before after before-fn after-fn children) ; → change
(make-opaque-change kind &key footprint description)                                 ; → opaque-change
(make-diff changes &key engine (level :changes))                                     ; → diff

(change-kind c) (change-path c) (change-from c) (change-footprint c) (change-children c)
(change-before c) (change-after c)                ; force + cache the thunk
(change-before-loaded-p c) (change-after-loaded-p c)
(opaque-change-description c)
(diff-changes d) (diff-level d) (diff-engine d)
(diff-footprint d)                                ; union over all changes and children, deduped, sorted string<
(diff-empty-p d)                                  ; no changes
(footprint-overlap-p f1 f2)                       ; string=, or one is a prefix of the other ending at "/" (the prefix ends in "/" or the next char is "/")
```

- `path` is a list of steps from the state root. A step is a keyword (plist key) or a non-negative integer (list index). The root is `NIL`. `from` is the source path of a `:move`.
- An `:add` has no before (it reads `NIL`), and a `:remove` has no after.
- An `opaque-change` has a kind and a footprint. Its before and after read `NIL`, and loaded-p is `NIL`.

## Protocol

```lisp
(compute-diff engine a b &key (level :changes))   ; → diff
(state-equal engine a b)                          ; → boolean; the equality every law uses
(apply-diff state d)                              ; pure → (values new-state skipped)
(invert-diff d)                                   ; → diff | signals irreversible-change
(compose-diffs d1 d2)                             ; → diff: apply d1 then d2
(rebase-diff d onto base)                         ; → (values diff conflicts)
(three-way-diff engine base ours theirs)          ; → (values merged-diff conflicts)
(render-diff d format stream)                     ; :summary | :sexp; stream NIL → string, T → *standard-output*
(parse-diff format input)                         ; :sexp; input string or stream → diff
(engine-name engine)                              ; → keyword
(find-diff-engine name)                           ; → engine instance | NIL
```

All are generic functions except `make-*`, `footprint-overlap-p` and `find-diff-engine`. `diff-changes`, `diff-footprint` and `diff-empty-p` are GFs so that other engines and lazy diffs can specialize them.

`three-way-diff` takes the engine first, as `compute-diff` does, because states are plain Lisp data and cannot carry dispatch. `rebase-diff` takes `d` and `onto`, both computed against `base`. Its result applies to `(apply-diff base onto)`.

## The sexp engine

States are atoms (numbers, strings, characters, symbols), **plists**, and **lists**. Anything else (hash tables, non-string vectors, structures, standard objects) signals `unsupported-content`.

- **Plist:** a non-empty proper list of even length, with keywords at even positions and no duplicate keys. Plists are compared **by key, order-insensitive**. `NIL` is the empty plist next to a plist and the empty list next to a list.
- **List:** any other proper list, compared **by position**.
- `state-equal` compares plists as key sets (recursively), lists by position and atoms by `equal`.

`compute-diff` builds the **content tree** first, then shapes it for the level:

1. Equal states (`state-equal`) give no change. When both are plists, the engine goes key by key: a key only in `a` gives `:remove`, a key only in `b` gives `:add`, and a key in both with unequal values gives `:modify` at path + key. A removed and an added key whose values are `state-equal` pair up as one `:move` (`from` = old path, `path` = new path). Pairs are matched in `a`'s key order against `b`'s key order, and the first unused match wins.
2. When both are lists: a `:modify` per differing common index, then a `:remove` of `a`'s extra tail **highest index first**, then an `:add` of `b`'s extra tail **lowest index first**. There are no moves in lists at R0.
3. Otherwise (atom vs anything, plist vs list): a `:modify` of the whole value at that path.
4. A `:modify` whose two sides are both plists or both lists carries `children`: the changes of its sub-values, with **absolute** paths.

Within a plist the change order is `a`'s key order for modifies, removes and moves, then `b`'s key order for adds. Order matters because `apply-diff` applies changes in list order.

| Level | `diff-changes` | Content |
|-------|----------------|---------|
| `:summary` | The roots of the content tree, `children` empty | Lazy: `before` / `after` are thunks, **not forced** by `compute-diff` |
| `:changes` | The **leaves** of the content tree, depth-first, flattened | Loaded |
| `:content` | The roots, each with its `children` tree | Loaded |

The footprint of a sexp change is `"sexp:"` + `/` + each step, where a keyword step is its lowercased symbol name and an integer step is its decimal form. The root gives `"sexp:/"`, and `(:a 2)` gives `"sexp:/a/2"`. A `:move` has two strings, `from` first.

## Apply, invert, compose, merge

- `apply-diff` returns new structure and never mutates `state`. Changes apply in order, and a change with children applies its children. A plist add appends the key at the end, and the existing key order is kept. A list add requires index = current length.
- Each change checks the state first. `:modify` and `:remove` need the path present and its value `state-equal` to `before`. `:add` needs the path absent (plist key) or at the tail (list). `:move` needs `from` present with `before`, and `path` absent. A missing parent fails. A failure signals **`apply-conflict`** inside `restart-case`, with these restarts:
  - `skip-change`: leave that location and continue. The change is collected into the **second value**.
  - `use-value v`: put `v` at the change's path (for a `:remove` too) and continue.
  - `abort`: `apply-diff` returns `(values state :aborted)`, where `state` is the original object (`eq`).
- The sexp engine cannot apply an `opaque-change`. It signals `unsupported-content`.
- `invert-diff` turns `:add` into `:remove` and back, swaps before and after of a `:modify`, and swaps `from` and `path` of a `:move`. Children are inverted, and the **change order is reversed**, which keeps list-index order valid. Laziness is kept: swapped thunks are not forced. An `opaque-change` signals **`irreversible-change`** with the restarts `skip-change` (omit it from the inverse) and `use-value change` (use that change as its inverse).
- `compose-diffs d1 d2`: applying the result equals applying `d1` then `d2`. Concatenation is a valid implementation. Squashing is allowed if the law holds. Composing two empty diffs gives an empty diff.
- `three-way-diff` merges at **leaf** granularity (level `:changes`): `ours` = the leaves of `diff(base, ours)`, and `theirs` likewise. Non-overlapping changes from both sides go in the merged diff (ours first). Two changes whose footprints overlap (`footprint-overlap-p` on any pair of strings) are a conflict, unless they are the same kind at the same path with `state-equal` after values. In that case the change is kept once. Conflicting changes stay out of the merged diff (the base value is kept there).
- A `diff-conflict` has `conflict-ours` and `conflict-theirs` (one change each) and `conflict-footprint` (the union of the two footprints, deduped, sorted `string<`). There is one conflict per overlapping pair.
- `rebase-diff d onto base`: leaves of `d` that overlap no leaf of `onto` are kept. Identical ones (as above) are dropped, because they are already applied. The rest are conflicts (`conflict-ours` = from `d`, `conflict-theirs` = from `onto`).

## Laws (Rove `deftest-parametrize` over a fixed corpus; later the `defspec` invariants)

For every corpus pair `(a b)` and every level:

1. `(state-equal e (apply-diff a (compute-diff e a b :level L)) b)`
2. `(state-equal e (apply-diff b (invert-diff (compute-diff e a b :level L))) a)`
3. `(diff-empty-p (compute-diff e a a :level L))`
4. Compose: for corpus triples `(a b c)`, `(compose-diffs (diff a b) (diff b c))` applied to `a` = `c`; `(compose-diffs (compose-diffs d1 d2) d3)` and `(compose-diffs d1 (compose-diffs d2 d3))` give `state-equal` results on `a`.
5. Three-way symmetry: swapping `ours` / `theirs` gives a `state-equal` merged result on `base` and the same set of conflict footprints.

## Render / parse

- `:summary` writes one line per element of `diff-changes`: a letter (`A` add, `D` remove, `M` modify, `R` move), a space, the change's footprint strings joined by spaces, and a newline. An empty diff gives `""`.
- `:sexp` writes one form, printed inside `with-standard-io-syntax` with `*package*` = `KEYWORD` and `*print-pretty*` NIL:

  ```lisp
  (:diff :version 1 :engine :sexp :level :changes
   :changes ((:change :kind :modify :path (:a) :footprint ("sexp:/a") :before 1 :after 2)
             (:change :kind :move :path (:y) :from (:x) :footprint ("sexp:/x" "sexp:/y") :before 3 :after 3)
             (:opaque :kind :modify :footprint ("table:widgets") :description "backfill")))
  ```

  The key order is fixed: `:kind :path [:from] :footprint [:before] [:after] [:children]`. For an opaque change it is `:kind :footprint :description`. `:before` is omitted for `:add` and `:after` for `:remove`. `:from` appears only on `:move`, and `:children` only when non-empty. Lazy content is forced. `parse-diff :sexp` reads with `*read-eval*` NIL and rebuilds the diff (the engine comes from `find-diff-engine`). The round trip render → parse → render is `string=`.

## Conditions

| Condition | Parent | Slots (readers) | Restarts |
|-----------|--------|-----------------|----------|
| `diff-error` | `error` | `diff-error-diff`, `diff-error-change` | none |
| `irreversible-change` | `diff-error` | none | `skip-change`, `use-value` (in `invert-diff`) |
| `apply-conflict` | `diff-error` | `apply-conflict-actual` (value found at the path, or `NIL`), `apply-conflict-reason` (`:missing` `:exists` `:before-mismatch`) | `skip-change`, `use-value`, `abort` (in `apply-diff`) |
| `unsupported-content` | `diff-error` | `unsupported-content-engine`, `unsupported-content-content` | none |

`skip-change` is exported as a restart name and as a function `(skip-change &optional condition)`, like `continue`.

---

## R1 — locked

R1 adds the **text engine** (Myers, histogram, diff3), the **tree engine** (named nodes, leaf dispatch by type, rename detection) and the **`:unified`** format (render and parse, including real `git diff` output). It also fixes [diff-protocol#2](https://github.com/egao1980/diff-protocol/issues/2) in the sexp engine. There are still no dependencies: no pathlib, git or `revision-protocol`. Everything in R0 stays as locked above unless this section says otherwise.

### R1 decisions

| Decision | Choice |
|----------|--------|
| **Text state** | A CL string. Lines are split after each `#\Newline`, and a last line without one is kept as is. `#\Return` is part of the line, so `"a\r\n"` ≠ `"a\n"` (CRLF is lossless). `state-equal` = `string=`. A non-string signals `unsupported-content`. |
| **Hunk** | A plain `change`. Its `path` is `(p)`, where `p` is the 0-based line index **in the state the change is applied to** (sequential, like R0 list indices). `before` / `after` are lists of line strings with terminators. The kind is `:add` when before is empty, `:remove` when after is empty, and `:modify` otherwise. |
| **Hunk order** | `compute-diff` emits hunks **descending** by `p`, so every `p` is a base coordinate. `invert-diff` (R0 rule: reverse order) makes them ascending. Positions stay valid in both orders. |
| **Text footprint** | `"text:/<p>-<p+len(before)>"`: the half-open 0-based line range the change replaces in the state it applies to. A pure insert is `"text:/3-3"`. The whole text is `"text:/"`. `invert-diff` **recomputes** a hunk footprint from the inverse's path and before (`text:…/<s>-<e>` strings only), so a double inverse restores it. Nothing lazy is forced. |
| **Histogram** | Selected with `(make-instance 'text-diff-engine :algorithm :histogram)`. The default is `:myers`, and anything else is a `type-error`. Histogram is git's algorithm: anchor on the lowest-occurrence common line, extend the match both ways, recurse, and fall back to Myers in a region with no unique-enough line. Myers is minimal. |
| **Tree value** | Plain data, so `:sexp` renders it unchanged. A directory is `(:dir (name node) …)`, sorted `string<`. A file is `(:file :type t :content c :mode m)`. They are built by `make-tree` / `make-tree-file`. Empty subdirectories are not represented. Mode `NIL` reads as `#o100644`. |
| **Tree paths** | A file-level change has a list of names (`("src" "x.lisp")`). A leaf change appends the leaf engine's steps (text: line index; sexp: keywords / indices). A mode change appends the symbol `tree-mode`. The tree part of a path is its leading strings. |
| **Tree footprints** | A file-level change has `"tree:/src/x.lisp"`. A leaf change has `"tree:/<file>"` followed by the leaf engine's strings, with the file path spliced in after the scheme: `"text:/3-5"` becomes `"text:/src/x.lisp/3-5"`, `"sexp:/a/b"` becomes `"sexp:/cfg/a/b"`, and `"sexp:/"` becomes `"sexp:/cfg"`. A `:move` has `(from to)` tree strings (R0 order). |
| **Rename detection** | Exact matches come first (same type, `state-equal` content). Then text files are matched by line similarity: `2·LCS / (lines(a) + lines(b))` ≥ `rename-threshold` (default 0.5). Empty files are never rename candidates. |
| **Unified** | Text diffs render bare `@@` hunks, and tree diffs render `diff --git` sections. `parse-diff :unified` returns a text diff for bare hunks and a tree diff when file headers are present. Rendering writes no `index` lines. |
| **#2 fix** | Merges **transform indices**; footprints are not widened. Adds are re-indexed past the other side's removes, and list tail runs are atomic in conflicts. |

### Exports (new in R1)

```lisp
;; conditions
diff-parse-error diff-parse-error-line          ; subclass of diff-error; LINE 1-based
;; text
text-diff-engine text-engine-algorithm          ; class; :myers | :histogram
(split-lines string)                            ; → fresh list of lines (terminators kept); "" → NIL
(merge-texts base ours theirs &key engine (style :merge)
             (ours-label "ours") (base-label "base") (theirs-label "theirs"))
                                                ; → (values merged-string conflicts)
;; tree values
(make-tree &rest name node …) (make-tree-file content &key type mode)
(tree-dir-p x) (tree-file-p x) (tree-entries dir) (tree-get tree path)   ; tree-get → (values node found-p)
(tree-file-type f) (tree-file-content f) (tree-file-mode f)
tree-mode                                        ; the path step of a mode change
;; tree engine
tree-diff-engine tree-engine-rename-threshold tree-engine-detect-renames tree-engine-leaf-engines
```

`(find-diff-engine :text)` returns a `text-diff-engine` (Myers), and `(find-diff-engine :tree)` returns a `tree-diff-engine` with defaults. Both are what `parse-diff` uses.

### Text engine

`(compute-diff text-engine a b &key (level :changes) (context 0))`

- **`:changes`**: the hunks, descending. With `:context 0` the hunks are minimal: each is a maximal run of changed lines, and hunks are separated by at least one unchanged line.
- **`:context n`**: each hunk also covers up to `n` unchanged lines before and after (clipped at the text's edges). Two hunks merge when the unchanged gap between their changes is ≤ `2n` (git's rule). Context lines are part of `before` and `after` (and of the footprint range).
- **`:summary`**: one root `:modify` with path `NIL` and footprint `("text:/")`. Its before / after are the whole strings as **thunks, not forced**. It has no children.
- **`:content`**: the same root, loaded, with `children` = the hunks.
- Equal texts give an empty diff at every level.
- **Apply** (`%apply-change`): a hunk at `(p)` checks that the state's lines `[p, p+len(before))` exist (else `apply-conflict :missing`) and are `string=` to `before` (else `:before-mismatch`, `actual` = the lines found). Then it replaces them with `after`. A root change (path `NIL`) checks the whole string. `use-value v` (a list of lines) replaces the hunk's range, clipped to the text. A non-string state signals `unsupported-content`.
- **`render-diff … :sexp` / `parse-diff :sexp`** work unchanged (engine `:text`).

### diff3 (`three-way-diff` on the text engine)

- The merge starts from the hunks `base→ours` and `base→theirs` (context 0). Two hunks with base ranges `[s1,e1)` and `[s2,e2)` **interact** when no unchanged base line separates them: `s1 ≤ e2` and `s2 ≤ e1`. So two inserts at the same point interact, and so do an insert and an edit that touch. Interacting hunks are grouped transitively into **regions** (the union of their base ranges).
- A region changed by one side only takes that side's change. When both sides give the same resulting lines, the change is kept once. Anything else is a **conflict**, and the region keeps base in the merged diff.
- The merged diff is at level `:changes`, with one hunk per merged region, descending, in base coordinates (so the R1 hunk invariants hold against `base`).
- There is one `diff-conflict` per conflicting region. `conflict-ours` is a change at `(s)` with `before` = the base lines of the region and `after` = ours's lines for it (the kind follows from emptiness). `conflict-theirs` is built likewise. `conflict-footprint` = `("text:/s-e")`.
- The merge is symmetric in ours / theirs (law 4). When one side is unchanged, or both are equal, there are no conflicts.

`merge-texts` returns `(values merged-string conflicts)`: the merged text, with each conflict region written as

```
<<<<<<< ours
…ours lines…
||||||| base          ← only with :style :diff3
…base lines…
=======
…theirs lines…
>>>>>>> theirs
```

Labels follow the marker after one space. Marker lines always end in `#\Newline`, and a side whose last line has none gets one before the next marker. With no conflicts the values are the merged text and `NIL`.

**`rebase-diff d onto base`** for text and tree diffs is `(three-way-diff e base (apply-diff base d) (apply-diff base onto))`. Its conflicts have `conflict-ours` from `d` and `conflict-theirs` from `onto` (the R0 sides), and conflict regions are resolved to `onto`'s version. The result is `(compute-diff e onto-state merged-state)` and applies to `(apply-diff base onto)`.

### Tree values

- `make-tree` takes alternating name / node arguments. A name is a non-empty string without `/`, and a node is a directory or a file node. Anything else is a `type-error`. An odd argument count or duplicate names is an `error`. Entries are sorted `string<`, and subdirectories with no files are dropped. `(make-tree)` = `(:dir)`, the empty tree.
- `make-tree-file content &key type mode`: `type` defaults to `:text` (string), `:binary` (`(unsigned-byte 8)` vector), `:sexp` (anything else). `mode` is `NIL` or an integer (`#o100644`, `#o100755`, `#o120000`).
- `tree-get tree path` returns `(values node found-p)`. A `NIL` path returns the tree. A path through a file returns `(values nil nil)`.
- Values print and read back `equal` (when no octet vectors are inside), and construction is deterministic.

### Tree engine

The engine is made with `(make-instance 'tree-diff-engine &key (rename-threshold 0.5) (detect-renames t) (leaf-engines '((:text . :text) (:sexp . :sexp))))`. `leaf-engines` maps a file type to an engine name (`find-diff-engine`) or instance. Types without an engine (`:binary`, …) are diffed as whole values (`equalp`).

In `(compute-diff tree-engine a b &key (level :changes) (context 0))` both sides must be directory nodes, else `unsupported-content`. `context` is passed to text leaves.

- **File-level changes:** `:add` (after = file node), `:remove` (before = file node), `:move` (from / path, before = old node, after = new node, no children; the content may differ for a similarity rename), `:modify` (before / after = file nodes).
- **Leaves of a `:modify`** (its `children` at `:content`; the change list at `:changes`): when both sides have the same type and that type has a leaf engine, these are the leaf engine's `:changes` (nested paths, spliced footprints), plus a mode change `(… tree-mode)` with before / after modes (`NIL` normalized to `#o100644`) when modes differ. A mode-only change is a `:modify` whose only child is the mode change. With different types, or with no leaf engine, it is a `:modify` with no children (the whole node).
- **Levels:** `:summary` = file-level changes, lazy, no children; `:content` = file-level changes with children; `:changes` = leaves (file-level changes without children + nested leaf changes).
- **Canonical order:** `:remove`, then `:move`, then modifies, then `:add`. Modifies go by file in path order, and per file the mode change comes first, then its leaves in the leaf engine's order (text hunks descending). Each group is ordered by path (names joined with `/`, `string<`; a move by its destination). The inverse is the reversed order (R0).
- **Rename detection** (when `detect-renames`): candidates are non-empty files only in `a` (removed) and only in `b` (added). (1) Exact: removed files in path order each take the first unused added file (path order) of the same type with `state-equal` content. Modes may differ, and the move's `after` carries the new one. (2) Similarity, text files only: every pair with similarity ≥ threshold, taken highest first, with ties broken by removed path and then added path.
- **Apply:** `:add` creates missing parent directories. A file in the way of a parent or of the path itself signals `apply-conflict :exists` (`actual` = that node). `:remove` / `:modify` need the file (else `:missing`) and a `state-equal` before (else `:before-mismatch`). `:remove` prunes directories left empty. `:move` needs `from` (checked against `before` only when `before` is loaded) and an absent `path`. A move with unloaded sides (from `parse-diff`) moves the node unchanged. Leaf changes are applied by the file's leaf engine to its content, and a mode change sets the mode. An `opaque-change` signals `unsupported-content`, with `use-value` (a file node, put at the change's path) and `skip-change` available.
- **`state-equal`:** the same set of file paths, and per file the same type, modes equal after reading `NIL` as `#o100644`, and contents equal under the leaf engine's `state-equal` (`equalp` without one).
- **Three-way:** the merge works per file, from the leaves of both sides.
  - A path touched by one side only is taken. Identical changes are taken once.
  - When both sides change the content of a file that is present in base with the same type and a leaf engine, the leaf engine's `three-way-diff` runs on the three contents. Merged and conflicting leaf changes come back nested (paths, footprints).
  - Mode and content changes merge independently. Two different mode changes conflict.
  - Anything else whose tree footprints overlap (`footprint-overlap-p`: same file, or a file vs a path under it) gives one `diff-conflict` per overlapping pair. In particular: modify / delete, add / add with different content, rename vs any change of its source or target, file vs directory.
  - Conflicting paths keep base. The merged diff is at `:changes`, in canonical order. The merge is symmetric.

### Unified format

**Hunks** (text diffs, and the hunks inside tree sections):

- The header is `@@ -os[,oc] +ns[,nc] @@`. Starts are 1-based. For a count of 0 the start is the line before (as git does), and a count of 1 is omitted. Old starts and new starts come from the hunk sequence. In a descending sequence the paths are old 0-based starts. In an ascending one (an inverted diff) the paths are new starts. A single hunk is both. Any other order (e.g. a composed diff) signals `unsupported-content`.
- The body is the hunk's lines from the engine's own line diff of `before` against `after`: common lines `" "`, and for each change block the `-` lines then the `+` lines. A minimal hunk is all `-` then all `+`. Lines are written raw (a CRLF line keeps its `\r`). A line without a terminator is followed by `\n\ No newline at end of file\n`.
- Hunks are written in ascending order. An empty diff gives `""`. A text root change without children (`:summary`) is rendered from a context-0 diff of its before / after. Diffs of other engines signal `unsupported-content`.

**Tree sections** (`diff --git a/P b/P`), sorted by path (a move by its destination), one per file:

| Change | Lines after `diff --git` |
|--------|--------------------------|
| modify (text) | `--- a/P`, `+++ b/P`, hunks |
| add | `new file mode 100644` (or the file's mode), then `--- /dev/null`, `+++ b/P`, one hunk of the whole file (none for an empty file) |
| remove | `deleted file mode …`, `--- a/P`, `+++ /dev/null`, one hunk (none for an empty file) |
| move | `diff --git a/OLD b/NEW`, `similarity index N%` (N = ⌊100 × similarity⌋, only when both sides are loaded), `rename from OLD`, `rename to NEW`, then `--- a/OLD`, `+++ b/NEW` and hunks when the content differs |
| mode | `old mode 100644`, `new mode 100755` (before any `---` lines of the same file) |
| non-text content (binary, sexp, any type change) | `Binary files a/P and b/P differ` (`/dev/null` for an add / remove side) |
| non-text leaf type whose engine has a unified form (0.3.0, e.g. `:lisp`) | `--- a/P`, `+++ b/P` and the hunks that `render-unified-content` writes ([below](#engine-extension-api-030)). `Binary files …` when it returns NIL |

A file `:modify` without children is rendered from a context-0 diff of its contents. The text is the same at every level of the same diff.

**Parse** (`parse-diff :unified input`, string or stream):

- With no file headers the result is a text diff (engine `:text`, level `:changes`, hunks descending). `""` gives an empty text diff.
- With file headers the result is a tree diff (engine `:tree`, level `:changes`, canonical order).
  - A section starts at `diff --git` or at a `---` / `+++` pair.
  - In `---` / `+++` paths, text after a TAB is dropped (timestamps of `diff -u`), `/dev/null` means absent, and one leading component is stripped (`a/`, `b/`, `before/`, like `patch -p1`).
  - `rename from` / `rename to`, `new file mode`, `deleted file mode`, `old mode` / `new mode` are used. `index`, `similarity index`, `dissimilarity index` and any other line outside a hunk (mail preamble, `diff -r` command lines) are ignored.
  - Quoted paths (`core.quotePath`) and copies are out of scope at R1.
  - **0.2.1** ([diff-protocol#4](https://github.com/egao1980/diff-protocol/issues/4)): C-quoted paths are unquoted in `diff --git` (either side quoted alone), `---` / `+++`, `rename from` / `to` and `copy from` / `to`. The escapes `\a \b \t \n \v \f \r \" \\` and `\ooo` octets are decoded as UTF-8 (Latin-1 when not valid UTF-8). A malformed quoted path signals `diff-parse-error` at its line. Render quotes as git with `core.quotePath=off` (control characters, DEL, `"`, `\`). A copy section is an opaque `:add` of the destination (`change-from` = source, footprint both; `use-value` supplies the node) that renders back as `copy from` / `copy to`.
- A parsed hunk keeps its context lines in `before` and `after`. `p` = old start − 1 (old start when the old count is 0). In a tree, hunks get the file path and spliced footprints.
- A new file becomes an `:add` with a file node built from the `+` lines (mode from the header). A deleted file becomes a `:remove` with a node from the `-` lines. An empty new / deleted file (header only) has content `""`. A rename becomes a `:move` with **unloaded** before / after, followed by its hunks at the new path. A mode change becomes a `(… tree-mode)` `:modify` from / to the integer modes. `Binary files … differ` becomes an `opaque-change` (kind `:add` / `:remove` / `:modify`) with `change-path` = the file path, footprint `("tree:/P")`, description = that line.
- Errors signal `diff-parse-error` with the 1-based `line`. The cases are: a malformed `@@` header, a body line not starting with `" "`, `-`, `+` or `\` while the counts are unfinished, a `\ No newline` line with no line before it, and a hunk cut short (line = the one after the last line read).
- Round trip: render → parse → render is `string=` for text diffs and for tree diffs without renames. `render ∘ parse` is idempotent for all tree diffs (a parsed rename loses its similarity line). A parsed diff applies to the old state and gives the new one (fixtures from real `git diff`).

### Sexp lists in merges (diff-protocol#2)

R0 list edits are tail edits: `:remove`s of the tail (highest index first) and `:add`s at the tail. Their footprints are unchanged. R1 fixes the merges:

- **Re-index:** in a merged (or rebased) diff, an `:add` at index `i` of a list `L` whose list has `k` `:remove`s earlier in the merged diff, coming from the other side, is re-indexed to `i − k`. Footprints follow the new path.
- **Atomic tail runs:** for one side and one list, the tail removes form one run and the tail adds another. When any member of a run is in a conflict, every member of the run stays out of the merged diff. Members with no conflict of their own are reported as a `diff-conflict` paired with the opposite change of the run's first (in diff order) conflict.
- **`use-value`** in `apply-diff` that cannot place its value (an unreachable list path) signals `apply-conflict` again **with `skip-change`, `use-value` and `abort` available**, not only `abort`.

### Laws (R1)

The tests cover laws 3–4 of the plan. For the text engine (both algorithms, all levels) they run over every ordered pair of a fixed corpus (empty, no trailing newline, CRLF and mixed line ends, identical, all-different, blank and repeated lines) plus 40 deterministic random pairs and 45 triples. For the tree engine they run over a tree corpus (renames, similarity renames, mode, sexp / binary leaves, file ↔ directory) plus 25 random pairs and triples. Extra properties: hunk invariants (descending, separated, `before` = the base lines, footprint), Myers minimality (`removed + added = |a| + |b| − 2·LCS`), and a three-way merge with one side unchanged or both equal has no conflicts.

---

## Engine extension API (0.3.0)

[diff-protocol#6](https://github.com/egao1980/diff-protocol/issues/6). An engine in another repo (the first is [diff-backend-lisp-source](diff-backend-lisp-source.md), `:lisp`) subclasses `diff-engine`, registers one shared instance and specializes **exported** GFs only. Then `apply-diff` (with its `skip-change` / `use-value` / `abort` restarts), `invert-diff`, `compose-diffs`, `three-way-diff`, `rebase-diff`, `parse-diff :sexp`, the tree engine's per-file nesting and the renders work unchanged.

```lisp
(register-diff-engine name engine)                 ; → the registered instance; a name registers once (reload keeps it)
;; an engine specializes:
(engine-name engine)                               ; → keyword = footprint scheme ("lisp:/…")
(compute-diff engine a b &key level context &allow-other-keys)
(state-equal engine a b)
(apply-change engine state change diff)            ; → new state; signals apply-conflict / unsupported-content
(put-value engine state change value diff)         ; → new state (apply-diff's use-value)
(invert-change change diff)                        ; default: swap kind / sides / move paths; specialize on a change subclass
(merge-states engine base ours theirs resolve)     ; → (values merged-diff conflicts); resolve :base | :theirs
(rebase-states engine diff onto base)              ; → (values diff conflicts)
(rebase-by-merge engine diff onto base)            ; helper: rebase in state space (paths that shift: text, tree, lisp)
(render-unified-content engine before after changes stream) ; → true after writing @@ hunks, NIL = no unified form
```

| Hook | Called by | Default (`diff-engine`) |
|------|-----------|--------------------------|
| `apply-change` | `apply-diff` per leaf, the tree engine per file | none |
| `put-value` | `apply-diff`'s `use-value` restart | none |
| `invert-change` | `invert-diff` | swaps; `"text:…/s-e"` ranges recomputed, other footprints kept |
| `merge-states` | `three-way-diff`, `rebase-by-merge`, the tree's per-file merge on leaf engines | leaf pairing: identical changes once, overlapping footprints conflict |
| `rebase-states` | `rebase-diff` | leaves with absolute paths (sexp) |
| `render-unified-content` | `render-diff :unified` on the engine's diffs and on tree files of its type | NIL |

**Footprints** are a convention, not a hook: `"<scheme>:/…"`, where the scheme is the engine name. The tree engine splices the file path in after the scheme (`"lisp:/src/r.lisp/defun a"`). At `:unified` render time it finds a leaf change's engine by that scheme.

**`render-unified-content`** ([#7](https://github.com/egao1980/diff-protocol/issues/7)) writes `@@` hunks only. The tree writes the `diff --git` / `---` / `+++` lines.
- `before` / `after` are the contents when the diff carries them, otherwise NIL. An add has no before and a remove no after. A `:changes`-level tree diff carries neither, only the leaf changes.
- `changes` are the engine's own changes for that content, with paths relative to it. They are NIL for a whole-file section (add / remove / move / `:summary` modify).
- The text engine's method renders line hunks: its own changes, or a context-0 line diff of the sides, with NIL read as `""`. A string-content engine can delegate to `(find-diff-engine :text)`.
- An engine that cannot render, e.g. form-level changes without a base, returns NIL. The file stays `Binary files … differ`, and a diff of the engine itself signals `unsupported-content`.

**0.2 names.** `%apply-change`, `%put-value`, `%invert-change`, `%three-way`, `%rebase`, `%rebase-by-merge` and `%register-engine` are the same function objects as the exported names. Methods defined on either name form one method set, so engines written against 0.2 internals keep compiling. New code uses the exported names.

---

## Non-goals (R0)

- Text (Myers, histogram, diff3), tree, lisp-form, JSON-patch, schema-op engines; `:unified` / `:json` formats (R1–R3)
- Move detection in lists; similarity-based rename detection
- `revision-protocol` (separate repo, the other R0 half)

## Non-goals (R1)

- Rename-aware merges (a rename on one side and an edit of its source on the other is a conflict at R1). Copy detection (a parsed copy is opaque, 0.2.1)
- `git apply`-style fuzz or offset search when context does not match
- Binary patches (`GIT binary patch`); git blob hashes on `index` lines
- `:json` format, serdes adapter, lisp-form / JSON-patch / schema engines (R2, R3)

## Implementation tasks

- [x] Brief: this doc
- [x] Contract: `egao1980/diff-protocol` skeleton + `diff-protocol/tests`
- [x] team-solve R0: values, sexp engine, apply / invert / compose / rebase / three-way, render + parse `:summary` / `:sexp`
- [x] R1 contract: text / tree engine stubs, `:unified` tests, `git diff` fixtures, diff-protocol#2 regressions (branch `agent/diff-r1-f7bb`)
- [ ] team-solve R1: text engine, diff3, `merge-texts`, tree values + engine, `:unified` render / parse, #2 fix
- [ ] `defspec` model of the laws → Quint (with `revision-protocol` R0)
- [ ] GHCR publish 0.1.0
