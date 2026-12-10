# diff-backend-lisp-source (R3): form-level diffs of Common Lisp source

**Plan:** the harness plan (not public), Track R, milestone **R3** ("Round-trip on the workspace's own `.lisp` history; comments preserved"). The protocol brief is [diff.md](diff.md). The source tooling is [`lisp-source-protocol`](https://github.com/egao1980/lisp-source-protocol).
**Status:** R3 **published**: [`egao1980/diff-backend-lisp-source`](https://github.com/egao1980/diff-backend-lisp-source) (`stack-diff-lisp`) OCI **0.2.2**, with the Rove suite `diff-backend-lisp-source/tests`.

This is a `diff-protocol` engine whose states are Common Lisp source **strings**. It diffs at the level of top-level forms (`defun foo`, `defmethod m :around (c t)`, `defclass …`) and goes inside a form for structural edits. It merges three ways, form by form: edits to different forms merge cleanly, and two different edits to one form conflict. Text is never normalised: comments, blank lines, indentation, `#+`/`#-` and `#.` stay byte for byte. Nothing is evaluated.

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Package** | `diff-backend-lisp-source`, nickname `stack-diff-lisp`. Test system `diff-backend-lisp-source/tests` (Rove from OCI). | Stack naming (`diff-backend-*` beside `revision-backend-*`) |
| **Dependencies** | `(:version "diff-protocol" "0.2.0")` and `lisp-source-protocol` (0.2.4 on GHCR). Nothing else. | The engine sits on the stack's own reader. There is no second Lisp parser. |
| **Engine** | The class `lisp-source-diff-engine`, a subclass of `diff-protocol:diff-engine`. Its `engine-name` is **`:lisp`**, and it is registered so that `(find-diff-engine :lisp)` returns the shared instance. It takes the initarg `:detect-renames` (default T) and has the reader `lisp-engine-detect-renames`. | Same shape as `:text` / `:tree`. `parse-diff :sexp` finds the engine by name. |
| **State** | A CL string. `state-equal` is `string=`, so CRLF ≠ LF. Any other kind of state signals `unsupported-content`. | Lossless: the engine never rewrites text it did not change |
| **Reader** | `lisp-source-protocol:read-source` with **`:features '()`** (the empty feature list), never the host `*features*`. `#.` reads as a placeholder and is never evaluated. Symbols are tokens: they are never interned, and unknown packages are fine. | The result is the same on SBCL, on Windows and on any host. Nothing runs. |
| **CST reuse** | Yes. Units, keys and nested paths come from the lisp-source-protocol CST: the top-level `parsed-source-nodes`, the `node-forms` child indices (the `path:` locator of lisp-mcp), `node-head-name` and `node-text`. The method key format is lisp-mcp's locator (`defmethod m (c t)`). | The lisp-mcp server is built on the same tree, so a footprint names what `source-read` / `edit-replace` would address |
| **Clean input only** | A side that does not read clean (`parsed-source-clean-p` is false: reader errors or paren imbalances) signals `lisp-source-unreadable` with the restarts `use-text-diff` and `use-value`. There is no form diff over recovered nodes. | Recovery is a guess, and a guessed structure must not drive a merge |
| **Paths** | `(:form KEY . INDICES)`: the keyword `:form`, then the unit's key string, then the `node-forms` indices inside the form. The `from` of a `:move` is `(:form OLD-KEY)`. | The second step is not a string, which keeps the tree engine's rule "leading strings = file path" intact. So the engine nests under `:tree` unchanged. |
| **Footprints** | `"lisp:/" + escaped key [+ "/" i …]`. Escaping: `\` becomes `\\` and `/` becomes `\/`. A `:move` with a new key has `(from to)`. A pure reorder has one string. | The prefix rule of `footprint-overlap-p`: `defun foo` never overlaps `defun foo/bar`, and a leaf overlaps its form |
| **Form-level content** | The `before` / `after` of a form-level change are plists **`(:key K :anchor A :text T)`**: the key, the key of the unit it follows (NIL means the file start) and the unit text. Nested leaves carry node texts (strings). | This is plain data, so the `:sexp` render round trips. The anchor is what makes `:add` / `:move` positional without line numbers. |
| **Merge granularity** | The form. Two different changes to the same form conflict, and so do a change to a form and a change to something inside it. There is no merge inside a form at R3. | This is the R3 row of the plan. Text-level merge inside one form is the `:text` engine's job. |
| **Engine hooks** | Public behaviour goes only through the exported `diff-protocol` GFs. The implementation specializes diff-protocol's engine hooks `%apply-change`, `%put-value`, `%three-way` and `%rebase`, and registers through `%register-engine`. This is the same internal SPI that the in-repo text / tree engines use, so `apply-diff` restarts, `invert-diff`, `compose-diffs`, `rebase-diff` and tree nesting work unchanged. Exporting that SPI is tracked in [diff-protocol#6](https://github.com/egao1980/diff-protocol/issues/6). | 0.2.0 has no exported engine SPI, and reimplementing apply / invert / rebase would fork the restart contract |

---

## Surface

```lisp
(make-instance 'lisp-source-diff-engine &key (detect-renames t))
(find-diff-engine :lisp)                        ; the shared instance
(lisp-engine-detect-renames engine)

(source-units text)            ; → ((:key k :anchor prev-or-nil :text unit-text) …) in order
(unified-patch base diff &key path (context 3))  ; → string; "" when nothing changes

;; conditions / restarts
lisp-source-unreadable                          ; subclass of diff-protocol:unsupported-content
(lisp-source-unreadable-diagnostics c)          ; lisp-source-protocol DIAGNOSTIC (:error) + IMBALANCE objects
(use-text-diff &optional condition)             ; restart name and function, like CL:CONTINUE
```

Everything else is `diff-protocol`: `compute-diff`, `state-equal`, `apply-diff`, `invert-diff`, `compose-diffs`, `three-way-diff`, `rebase-diff`, `render-diff :summary | :sexp` and `parse-diff :sexp`. `compute-diff` takes `&key level context`. `context` is accepted and ignored so that the tree engine can pass it.

## Units

The file is cut into **units**. Their texts concatenate to the file exactly.

- **Heads** are the top-level nodes of the CST that are forms, which means every top-level expression node. Every `#+`/`#-` form is a head. With lisp-source-protocol ≥ 0.2.5 an excluded one (such as every `#+` form under the empty feature list) reads as a `:feature-conditional` expression with a CST of its branch. Older versions gave a `:feature-skipped` trivia node, which is a head too. Comments, block comments and whitespace are not heads.
- **A unit ends** after its head's last line. That covers the head, the spaces and tabs that follow, any comments that start on that line, and the newline (`LF` or `CR LF`) that ends that line. A `;` comment runs to its newline and includes it. After a `#|…|#` comment, more trailing material may follow. If the next head starts on the same line, the unit ends where that head starts: `(a) (b)` gives `"(a) "` and `"(b)\n"`.
- **The next unit starts** where the previous one ended, so blank lines, comments and whitespace before a form belong to that form. The first unit starts at offset 0, so a `#!` line and file header comments go with the first form.
- **Trailer:** any text after the last unit (`;; end` comments, blank lines) is one more unit with the key **`"eof"`**. A file with some text and no forms is a single `"eof"` unit. `""` has no units.

## Form keys

Each unit has a key string, unique in its file.

| Head | Key |
|------|-----|
| `(defmethod NAME QUAL* LAMBDA-LIST …)` | `defmethod NAME QUAL… (S1 S2 …)`. Qualifiers appear as normalised text. There is one specializer per required parameter (up to the first `&` keyword): a `(var spec)` parameter gives the normalised text of `spec`, and a plain symbol gives `t`. For example, `(defmethod m :around ((a pkg:cls) (b (eql :k)) c))` has the key `defmethod m :around (pkg:cls (eql :k) t)`. |
| `(in-package X)` | `in-package NAME` |
| `(OP NAME …)` where OP starts with `DEF` or contains `DEFINE-` (lisp-source-protocol's `definition-operator-p`) and a second form exists | `OP NAME`, for example `defun foo`, `define-condition oops`, `defsystem my-sys/tests`. `(defun)` alone gives `defun`. |
| any other list with a symbol head | the operator: `eval-when`, `setf` |
| anything else | the node kind, downcased: `list` (non-symbol head), `symbol`, `dispatch` (`#.(…)`), `string`, … |
| `#+F FORM` / `#-F FORM` | `#+F KEY` / `#-F KEY`: the guard (`#+` or `#-` plus the normalised feature expression), then the key of FORM read on its own. `#+(or sbcl ccl) (defvar *h* 1)` has the key `#+(or sbcl ccl) defvar *h*`. Guards nest (`#+a #-b defun k`). |

- **OP** is the head symbol's name with the package prefix dropped, downcased (`cl:defmacro` gives `defmacro`).
- **NAME** depends on what it is. A symbol gives its name without the package marker, downcased (`#:my-pkg`, `:my-pkg` and `My-Pkg` all give `my-pkg`). A string gives its characters as written (`"my-sys/tests"` gives `my-sys/tests`). Anything else gives its normalised text (`(setf foo)`).
- **Normalised text** is lisp-source-protocol's locator normalisation: trimmed, each run of whitespace turned into one space, downcased.
- **Duplicates:** the second unit with the same key gets `" #2"` and the third gets `" #3"`, in file order (`setf`, `setf #2`). `"eof"` is reserved for the trailer, so a top-level `(eof …)` form counts from `#2` (`eof #2`, `eof #3`), with or without a trailer (0.2.0, diff-backend-lisp-source#2).

## Changes

`compute-diff engine a b` reads both sides and compares their units by key. Each side must read clean, or the call signals `lisp-source-unreadable`.

**Anonymous units** (0.2.0). A head with no name node is anonymous: `setf`, `eval-when`, `progn` and the like. `in-package` and the trailer do not count as anonymous. Such a unit has no identity beyond its operator and ordinal. So before comparing, b's anonymous units are keyed in a's namespace by content, per base key. A b unit takes the key of the first unused a unit with the same text. The rest pair up in order between the same matched neighbours, so an edit stays a `:modify`. The others get fresh ordinals after a's. Inserting a `setf` before others is then one `:add`.

The changes are then renamed to **operational keys**. Applying them in order is simulated, and each key, `from` and anchor is the ordinal key that unit has in the state the change reads (before key, `from`, before anchor) or makes (key, after anchor). Only keys of duplicated bases differ. A merge keys ours and theirs in base's namespace the same way. New anonymous units of both sides share one numbering by text (sorted), so the same new form is a twin and different new forms never collide.

- **`:add`**: the key is only in b. `after` is b's unit plist, and the anchor is its predecessor in b.
- **`:remove`**: the key is only in a. `before` is a's unit plist, and the anchor is its predecessor in a.
- **`:modify`**: the key is in both, the unit has not moved, and the unit texts differ. The sides are the unit plists. Both anchors are the unit's predecessor (0.2.0: only `use-value` on a vanished unit uses them).
- **`:move` (reorder)**: the key is in both, but out of order. To find the **moved** keys, the diff-protocol `:text` engine (Myers) diffs the common keys of a (in a's order) against those of b (in b's order), one key per line. The keys it marks removed are the moved ones. A moved unit whose text also changed is still one `:move` (`before` text ≠ `after` text). `path` = `from` = `(:form K)`.
- **`:move` (rename)**, with `detect-renames`: a removed unit and an added unit, both with a **name node**, whose texts are `string=` once the **name node's text** is cut out of each. That means the same definition operator, the same body and comments, and a different name. A unit has a name node when its head is a `DEF…` / `DEFINE-…` / `defmethod` form, also under a `#-` guard. `in-package`, anonymous forms and `#+` units have none. Removed units, in a's order, each take the first unused match in b's order. `from` is `(:form OLD)`, `path` is `(:form NEW)` and the footprint is `("lisp:/OLD" "lisp:/NEW")`. A rename that also changes the body is a remove and an add.
- **Anchors** are what make apply and invert exact:
  - `after.anchor` of an `:add` / `:move` is the unit's predecessor in b.
  - `before.anchor` of a `:remove` is its predecessor in a.
  - `before.anchor` of a `:move` is the unit right before it in the state it moves from (with the apply order simulated), or NIL if there is none. The inverse puts it back exactly there, so every later inverse change sees the state the forward one left. (0.1.0 used the nearest predecessor in a that is stable or moved later in b's order. That skips an added unit in between and shifts ordinals for later inverse changes.)
- **Order** (`apply-diff` applies in list order): first removes in **descending** a order, then adds and moves in **b's order**, then modifies in b's order. The inverse is the reversed list (the diff-protocol rule), which keeps every anchor valid.

### Nested changes

A `:modify` of a unit has **children** when two things hold: the unit's text before its head and after its head is identical on both sides, and the two head nodes have the **same shape**. Two expression nodes have the same shape when they have the same node kind, the same number of children (trivia included), trivia children at the same positions, and identical **gaps**. The gaps are all the text of the node that no expression child covers: delimiters, whitespace, comments. Then each pair of expression children is compared by index `i`. Equal text gives nothing, the same shape means recurse, and anything else is a leaf. A **leaf** is a `:modify` with the path `(:form KEY i1 i2 …)`, the footprint `"lisp:/KEY/i1/i2"` and the node texts as `before` / `after`. Leaves are listed in node order (depth first).

So an edit of a literal, a call, a docstring or an argument list is a leaf. Adding or removing a body form, re-indenting, or editing a comment changes the gaps or the child count. The leaf is then the smallest list that contains the edit (the whole unit when that is the head). With lisp-source-protocol ≥ 0.2.5, a `#+x` unit and a `#-x` unit both have children (`1` is the guarded form). A branch that does not read as plain Lisp (another implementation's reader syntax) has none, so its changes are form level. Before 0.2.5 a `#+x` unit was skipped input under the empty feature list and was always form level.

### Levels

| Level | `diff-changes` |
|-------|----------------|
| `:summary` | form-level changes with before / after as **thunks** that `compute-diff` does not force, and no children |
| `:content` | form-level changes; a `:modify` with nested leaves carries them as `children` |
| `:changes` | the leaves: each form-level change without children, plus the nested leaves in place of their `:modify` |

Equal sources give an empty diff at every level.

## Apply

States are strings. Each change re-reads the current state and finds its unit **by key**. An unclean state signals `lisp-source-unreadable`, and a non-string state signals `unsupported-content`. So a change applies to any state where its unit still looks as it did, even when other forms have moved, changed or appeared.

| Change | Needs | Does |
|--------|-------|------|
| `:modify` / `:remove` (form) | the unit is present (else `:missing`) and its text is `string=` to before's text (else `:before-mismatch`, actual = the unit text found) | replaces its text / drops it |
| `:add` | the key is absent (else `:exists`, actual = that unit's text); the anchor is present unless it is NIL (else `:missing`) | inserts right after the anchor (NIL means at the start) |
| `:move` | `from` is present with before's text; the new key is absent unless it equals `from` (else `:exists`); the anchor is present | takes the unit out and inserts after's text after the anchor |
| leaf | the unit is present and the `node-forms` path is reachable (else `:missing`); the node text is `string=` to before (else `:before-mismatch`, actual = the node text) | replaces that node's text |

- 0.2.0: a state the engine itself just returned (found by identity, `EQ`) keeps the units that change placed instead of being re-cut. Re-cutting an intermediate state can move a comment onto a unit with no final newline and break a later change's before check.
- 0.2.0, anonymous units: when a unit found by key has a different text, or the key is not found, the unit is looked up by text among the anonymous units of the same base. An `:add` / `:move` onto a key held by an anonymous unit of the same base is not `:exists`: the new one shifts the ordinals of those after it.
- The restarts are diff-protocol's: `skip-change`, `use-value` and `abort` around every change, including a `lisp-source-unreadable` from an unclean state. With `use-value V` on a leaf, V is node text put at its path. On a form-level change, V is a unit text put at its key. It replaces the unit when the unit is present. Otherwise it is inserted after the change's anchor (after's, then before's) when that is present, and otherwise at the end of the file before the `"eof"` unit.
- `invert-diff` (the diff-protocol default): kinds swap, plists swap, the order is reversed and `:summary` laziness is kept. `compose-diffs` is concatenation.

## Three-way merge

`three-way-diff engine base ours theirs` returns `(values merged-diff conflicts)`. `merged-diff` is `(compute-diff engine base merged-text :level :changes)`, so it applies to `base`.

1. Take the form-level changes (`:content`) of `base→ours` and `base→theirs`. A change **touches** its key and, for a move, its `from` key.
2. Look at every pair (ours change, theirs change) that touches a common key:
   - **identical**: the same kind, path, from and after text, and for an add / move the same after-anchor. The change is kept once (a **twin**).
   - a **pure reorder** (a `:move` with `from` = `path` and before text = after text) against a **`:modify`**: both apply, so the form moves and gets the new text.
   - anything else is a **conflict**: modify / modify with different texts (also a comment edit against a body edit, nested or not), modify / remove, add / add with different text, rename / anything on its old or new key, two different moves of one form.
3. Conflicting changes leave the merge. The key keeps its **base** unit, or stays absent for add / add.
4. The merged text is built from the non-conflicting changes of both sides. Removed keys (removes, renames' old keys) drop out. A unit's text is the modifying side's (a twin's), else the positioning side's, else base's.
   - The **skeleton** is the base units, in base order, that no kept change removes or positions (adds / moves).
   - Each side's positioned units form **runs**. Walking the side's own file, a positioned unit joins the run of the last skeleton key seen before it (NIL means the file start). A twin is positioned by both sides.
   - Output: the run at NIL, then each skeleton unit followed by its runs. When both sides have a run at the same place, the run whose key list sorts first goes first (compared element by element with `string<`, a proper prefix first). A key that appears twice (a twin) keeps its first occurrence. The `"eof"` unit always ends the file.
5. **Conflicts** (`diff-conflict`, data): one per conflicting pair. `conflict-ours` / `conflict-theirs` are the form-level changes (`:content` level, with children). `conflict-footprint` is their footprints, deduped, `string<`.

Properties checked by the suite: the merge is symmetric in ours / theirs (same merged text, same conflict footprints). When one side equals base, or both sides are equal, the result is the other side with no conflicts. Two sides appending different forms at the same place give no conflict.

**Rebase:** `rebase-diff d onto base` is the merge above with every conflict resolved to **onto**: its change is kept and `d`'s is dropped. The result is `(compute-diff engine onto-state merged)`, which applies to `(apply-diff base onto)`. Conflicts come back as data, with `conflict-ours` from `d`.

## Render

- `:summary` / `:sexp`: diff-protocol's renders, unchanged (`A lisp:/defun c`, `M lisp:/defun a/3/2`). `parse-diff :sexp` rebuilds an applicable diff and finds the engine through `find-diff-engine :lisp`.
- `unified-patch base diff &key path (context 3)`: the unified diff of `base` → `(apply-diff base diff)`, rendered by diff-protocol (`:text` engine hunks with `:context`, `render-diff :unified`). Without `path` it gives bare `@@` hunks, which `parse-diff :unified` reads as a text diff that applies to `base`. With `path` it puts `--- a/PATH` and `+++ b/PATH` first, which `parse-diff :unified` reads as a tree diff. This is also what `patch -p1` / `git apply` take. Every level of the same diff gives the same patch. `render-diff … :unified` on a `:lisp` diff stays diff-protocol's `unsupported-content`, because it has no base text.

## Under the tree engine

Use `(make-instance 'tree-diff-engine :leaf-engines '((:text . :text) (:lisp . :lisp)))` with `(make-tree-file content :type :lisp)`. Leaf paths nest as `("src" "r.lisp" :form "defun a" 3 2)` and footprints splice to `"lisp:/src/r.lisp/defun a/3/2"`. Apply, invert and three-way per file go through this engine. Tree conflicts on one file carry the form-level footprint plus `"tree:/src/r.lisp"`. The tree's `:unified` render shows `:lisp` files as hunks since 0.2.1 (diff-protocol 0.3.0 `render-unified-content`, [diff-protocol#7](https://github.com/egao1980/diff-protocol/issues/7) closed, diff-backend-lisp-source#3). When the tree diff carries the file contents (`:summary`, `:content`), it renders the `:text` engine's line hunks, the same ones `unified-patch` gives. At `:changes` level it carries neither side, so it renders one section per change, `@@ lisp:/… @@` with the unit or node texts. That form is for reading. For `patch` / `git apply`, use `unified-patch` with the base text. The engine registers with `register-diff-engine` and specializes the exported hooks (`apply-change`, `put-value`, `merge-states`, `rebase-states`).

## Conditions and restarts

| Condition | Parent | Slots (readers) | Signalled by | Restarts |
|-----------|--------|-----------------|--------------|----------|
| `lisp-source-unreadable` | `diff-protocol:unsupported-content` (engine, content) | `lisp-source-unreadable-diagnostics`: lisp-source-protocol `:error` diagnostics and imbalances | `compute-diff`, `three-way-diff`, `rebase-diff`, `source-units`; `apply-diff` on an unclean state | In `compute-diff`: **`use-text-diff`** (gives the `:text` engine's diff of the same strings at the same level) and `use-value` (gives that value). In `three-way-diff`: `use-text-diff` (gives the `:text` engine's diff3 result) and `use-value`. In `apply-diff`: diff-protocol's `skip-change` / `use-value` / `abort`. |
| `diff-protocol:unsupported-content` | — | — | a non-string state; an `opaque-change` in `apply-diff` | apply-diff's restarts |
| `diff-protocol:apply-conflict` | — | reason `:missing` `:exists` `:before-mismatch`, actual | `apply-diff` | `skip-change`, `use-value`, `abort` |

`use-text-diff` is exported as a restart name and as a function `(use-text-diff &optional condition)`. The function returns NIL when no such restart is active, like `continue` and diff-protocol's `skip-change`. `read-time-eval-refused`, a non-error signal that lisp-source-protocol raises for each `#.`, is declined, so it never reaches the caller as an error.

## Laws and acceptance

- The diff-protocol laws hold for every level over a deterministic random corpus: apply, invert, empty, compose (and associativity on the result), three-way symmetry, one side unchanged, both equal, rebase applies. The corpus is a shuffled pool of units with variants (edits inside forms, comment edits, renames, `#+` / `#-`, `#.`, an unknown package, block comments), with an optional header and trailer.
- **The workspace's own history**, with fixtures committed byte for byte from git: lisp-source-protocol `src/indent.lisp` (3 revisions), `src/edit.lisp` (3), `src/reader.lisp`, `src/package.lisp`, diff-protocol `src/ops.lisp` (R0 → R1). For each pair: the units concatenate to the file, apply / invert work at every level, the `:sexp` round trip holds, `unified-patch` applies, every unit of the new side (comments included) is in the result, and the `:summary` renders are exact. Real concurrent edits: lisp-source-protocol PR #6 and PR #7, both from `indent.lisp`@caf719c, merge with no conflicts into the real `indent.lisp`@3b71bca and rebase to the same file.
- Also covered: CRLF sources, `#!` headers, unknown packages, `#.(error …)` (never runs), and host `*features*` with and without `:sbcl` / `:win32` (same result).

## Out of scope (R3)

- Merging two edits **inside** one form (nested three-way), and a textual fallback inside a conflicting form. Callers can run the `:text` engine on the two unit texts.
- Conflict markers in a merged file (`merge-sources` / a git merge driver). That is V-track work, on top of `conflict-ours` / `conflict-theirs`.
- Descending into top-level `progn` / `eval-when` / `locally` for identity. They are one unit keyed by the operator. (Anonymous forms are matched by content since 0.2.0.)
- Move detection for nested forms, similarity-based renames, and renames of a body that also references the old name.
- Recovery-based diffs of files that do not read clean. Use `use-text-diff` for those.
- `render-diff :unified` on a `:lisp` diff without a base, and `:lisp` leaves in the tree engine's `:unified` render.
- A `serdes-protocol` adapter and a `defspec` model.

## Follow-ups

- [diff-protocol#6](https://github.com/egao1980/diff-protocol/issues/6): export the engine SPI (`%apply-change`, `%put-value`, `%three-way`, `%rebase`, `%register-engine`) for engines that live in other repos.
- [diff-protocol#7](https://github.com/egao1980/diff-protocol/issues/7) (done in diff-protocol 0.3.0; used from 0.2.1): render non-`:text` leaves with a text form (`:lisp`) in the tree engine's `:unified` output.

## Implementation tasks

- [x] Brief (this doc)
- [x] Contract: the `egao1980/diff-backend-lisp-source` skeleton, stubs, `diff-backend-lisp-source/tests` and real history fixtures. Prototype-checked: the suite passes against a throwaway implementation.
- [ ] team-solve R3
- [ ] GHCR publish 0.1.0 and the QUICKSTART pin
