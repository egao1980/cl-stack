# revision-protocol (P1) — revision DAG, refs, tags, as-of

**Plan:** the harness plan (not public), Track R. MBT: [#283](https://github.com/egao1980/cl-stack/issues/283).
**Current (2026-12-06):** `revision-protocol` **0.4.0**.
**Status:** the brief is a **draft**. Milestone **R0a (graph layer)** is locked and implemented (0.1.0). Milestone **R0b (content, targets, plans, projections, composite revisions)** is **locked**: see [R0b — locked](#r0b--locked). The repo is [`egao1980/revision-protocol`](https://github.com/egao1980/revision-protocol) (`stack-rev`). Implementation runs through **team-solve**.

This is a CLOS protocol for versioned things, and files are only one kind of them. A store holds an immutable revision DAG with movable refs and immutable tags. Designators name revisions by id, ref, tag, time (on a recorded or a valid axis) and graph position. Backends: an in-memory store (in repo), git and jj over their CLIs (`revision-backend-git`, `revision-backend-jj`), `sql-migrate` script directories, agent sessions, Lisp images.

It replaces the ad-hoc version models already in the stack. Those are `steer-protocol`'s `skill-version` / `skill-versions` / `rollback-skill` (`src/store.lisp`) and `sql-migrate`'s `script-directory` / `head-revision` / `history` (`src/directory.lisp`). They move onto it in R5 / S2 as thin wrappers, with their own tests unchanged.

---

## Prior art (intersection, not a clone)

| Source | Took | Left |
|--------|------|------|
| git | Commit DAG, refs vs tags, `update-ref <new> <old>` CAS, `^n` / `~n`, `merge-base [--all]`, `rev-list A ^B`, `--topo-order` / `--date-order` / `--first-parent`, `rev-list --before` as-of | Revspec mini-language as the core designator (a git backend may accept it), packs, index |
| jj | Change ids stable across rewrites, operation log as the recorded-time axis, committed conflicts | Working copy as a commit (a backend concern) |
| Alembic / `sql-migrate` | Branch + merge revisions, heads, "down to merge-base, up to target" plans | Revision ids as file names |
| Bitemporal databases (XTDB, SQL:2011) | Two axes: recorded (transaction) time and valid time | Full bitemporal queries over content |

---

## Layers (overview — R0b and later)

| Layer | What | Milestone |
|-------|------|-----------|
| **Graph** | Revisions, parents, refs, tags, CAS, designators, walks, merge-base, ranges, heads, ref listener | **R0a (this contract)** |
| **Content** | A revision carries a state, a delta, or both. A backend declares `:primary :state \| :delta` and derives the other. The functions are `revision-state`, `revision-delta`, `delta-inverse`, `delta-footprint` and `state-diff`. Diffs are [`diff-protocol`](https://github.com/egao1980/diff-protocol) values | R0b |
| **Target** | Where a revision is realized: a working copy, a DB connection, a run or an image. The functions are `target-revisions`, `target-stamp`, `target-drift`, `capture-revision`, `plan-transition` (gives a plan value), `describe-plan`, `execute-plan` (stamps per step, resumable), `verify-revision` and `with-target-transaction` | R0b |
| **Projection** | The state at a revision, after a plan or after a merge, without touching the target. The functions are `project-state`, `project-plan`, `project-merge`, `projection-fidelity` (`:exact :model :shadow`), `projection-view` (the domain's normal read API: a pathlib filesystem, a `sql-orm` schema, a read-only connection, a REPL connection), `commit-projection` and `discard-projection` | R0b |
| **Composite revisions** | The content is a manifest of revisions in other stores (`:conversation :files :db :image`). A restore plans one transition per part, in dependency order. `skip-part` / `rebuild-from-recipe` | R0b / H5 |

R0b adds the rest of the condition tree. Each condition is listed here with its restarts:

- `merge-conflict`: `take-ours`, `take-theirs`, `use-merged`, `abort`
- `irreversible-step`: `skip-step`, `stamp-only`, `abort-transition`
- `target-drift-detected`: `capture-and-continue`, `discard-drift`, `abort`
- `step-failed`: `retry-step`, `skip-step`, `rollback-to-start`
- `projection-unsupported`: `use-shadow`, `accept-model-fidelity`, `apply-for-real`
- `projection-stale`

R0b also adds the `force` restart on `ref-conflict`, which is permission-gated.

**Capabilities** (R0b) are declared through [`capability-protocol`](capability.md). There is no flag object. The capabilities are `:merges`, `:children-index`, `:valid-time`, `:atomic-multi-ref`, `:ref-cas`, `:gc`, `:signed`, `:transactional-apply`, `:projection` (fidelity list), `:primary` and `:conflicted-revisions` (jj). R0a does **not** depend on `capability-protocol`: that system is colocated with `blackboard-protocol` (the KSAR runtime) and is not a light dependency for a graph library. R0b keeps it that way. Each capability is a query GF (`content-primary`, `target-fidelities`, `target-transactional-p`, `permit-force-p`; 0.3.0 adds `ref-cas-p` and `conflicted-revisions-p`). A `capability-protocol` adapter maps them once that protocol splits out of `blackboard-protocol`.

**Laws.** Every backend runs these as property tests. Later they become the `defspec` invariants, Quint-checked, with ITF replay on the in-memory store.

1. The graph is acyclic. Revisions never change. Tags never move. Ref CAS is linearizable. **(R0a)**
2. `as-of` is monotonic along its line. **(R0a)**
3. `apply-diff(state(a), diff(a, b)) = state(b)`. Inverses round-trip. `diff(a, a)` is empty. `compose-diffs` is associative. (R0b)
4. `three-way-diff` is symmetric in ours/theirs. (R1)
5. After `execute-plan` without error, `target-revisions` = plan goal, and each stamp names the revision reached. (R0b)
6. An `:exact` projection equals execution. A `:model` projection is equal on the modelled part. (R0b)

---

## R0a — locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Package** | `revision-protocol`, nickname `stack-rev`. Local nickname `dt` → `datetime-protocol` | Stack naming |
| **Dependencies** | `datetime-protocol` 0.1.3 and `bordeaux-threads` 0.9.4 (bt2). No `diff-protocol`, no `capability-protocol`, no pathlib, git or SQL | Graph only. Diffs arrive with content in R0b |
| **Revision** | An immutable CLOS object with readers only: `revision-id`, `revision-parent-ids` (a fresh list, first parent first; two or more parents mean a merge), `revision-recorded-at`, `revision-valid-at` (or NIL), `revision-provenance` (a fresh plist), `revision-message`, `revision-content` (an opaque handle, stored as given) | Law 1. Callers can't alias store state |
| **Ids** | Strings chosen by the store. The in-memory default is 40 lowercase hex characters, unique in the store. `commit-revision :id` lets the caller choose (imports, migration scripts, tests) | git, jj and Alembic ids all fit a string |
| **Bare strings** | A string designator is an **id**, never a ref name. An exact match comes first, then a unique prefix of at least `+minimum-id-prefix+` (4) characters. Several matches signal `ambiguous-revision` with the candidate ids. No match, or a shorter non-exact string, signals `revision-not-found` | No ref/id ambiguity in the core. A git backend may also accept revspecs |
| **Recorded time** | `recorded-at` is `(dt:now)` at commit, so `dt:*clock*` / `dt:with-fixed-clock` controls it | Deterministic tests. One clock protocol |
| **Valid time** | An optional `commit-revision :valid-at` instant. `(revision-time rev :valid)` falls back to `recorded-at` when it is absent | A revision without a claim is valid from when it was recorded |
| **Refs** | One namespace. The kinds are `:movable` (branches, `head`, `current`, `candidate`) and `:tag`. `revision-ref` values are snapshots: `ref-name`, `ref-kind`, `ref-target` (an id), `ref-annotation` | git-like. A snapshot never changes |
| **CAS** | With `:expected` omitted, the update is unconditional. With `:expected nil`, the ref must be absent. Otherwise the ref must point at that designator. A failure signals `ref-conflict` (name, expected id, actual id) with the restarts `use-current` and `retry` | Linearizable compare-and-swap |
| **commit-revision** | `(commit-revision store content &key parents ref expected message provenance valid-at id)`. When `:parents` is omitted and `:ref` exists, the parent is the ref tip. Otherwise the revision is a root. An explicit `:parents nil` is a root. When `:expected` is omitted with `:ref`, it is the tip read at the start. The call is atomic: on any condition nothing is stored and no ref is moved | Commit-on-branch is one CAS |
| **Restarts** | `use-current`: `move-ref` returns the current ref unchanged (NIL if absent). `commit-revision` returns the current tip and commits nothing. `delete-ref` returns NIL and the ref is kept. `retry`: redo with `:expected` = current (and re-read defaulted parents) | Established at the operation (CLHS 9 / ASDF `retry` convention) |
| **Tags** | `tag-revision` creates a tag. The same target and annotation again is a no-op that returns the tag. Anything else on an existing tag signals `tag-immutable` with the restart `create-new-tag` (new name). `move-ref` / `commit-revision :ref` on a tag signals `tag-immutable` (`move-ref` offers `create-new-tag`). `delete-ref` on a tag signals `tag-immutable`. `tag-revision` over a movable ref signals `ref-conflict` | Tags never move or disappear (GC is a later capability) |
| **Caller ids (0.3.0)** | Every committing operation (`commit-revision`, `commit-composite`, `commit-projection`, `capture-revision`) takes `:id`, `:valid-at` and `:provenance` with the same meaning. A backend that chooses ids itself (git, jj) refuses `:id` with `revision-error` before anything is written. The in-memory store accepts it | Stable, caller-chosen checkpoint ids where the store allows them |
| **VC tools (0.3.0)** | `vc-tool-version-error` (`tool` `found` `required`, a `revision-error`). The CLI backends' store constructors signal it when their program is too old or cannot start (FOUND NIL). git and jj re-export the symbol | One condition, not one per backend |
| **Cycles** | Fresh ids cannot cycle. A caller `:id` that is an ancestor-or-self of a parent signals `cycle-refused`. Any other existing `:id` signals `revision-error` (revisions never change) | Law 1 for caller-chosen ids |
| **Designators** | The values are `rev-ref`, `rev-tag`, `rev-as-of`, `rev-parent` and `rev-ancestor` (classes `ref-designator`, `tag-designator`, `as-of-designator`, `parent-designator`, `ancestor-designator`; readers `designator-name/-time/-on/-axis/-base/-n`), plus string ids and `revision` objects. Constructors check types (`type-error`) | Composable, printable, backend-dispatchable |
| **rev-ref / rev-tag** | `rev-ref` matches any ref kind. `rev-tag` matches only tags | `main` vs `v1.0` |
| **rev-as-of** | `(rev-as-of instant &key on (axis :recorded))`. `on` is required, and a string `on` is a ref name. The walk follows first parents from `on`, newest first, and takes the first revision whose time on `axis` is ≤ instant. When there is none, it signals `revision-not-found` | git `rev-list -1 --first-parent --before`. Monotonic by construction (law 2) |
| **rev-parent / rev-ancestor** | `(rev-parent d &optional (n 1))` is the nth parent, 1-based (git `^n`). `(rev-ancestor d n)` is the nth first-parent ancestor, and `n = 0` is `d` (git `~n`). Out of range signals `revision-not-found` | |
| **Walks** | `(walk-revisions store from &key (order :topo) until reverse)`. `from` and `until` are designators or lists. All orders list **parents before children**. `:time` is ascending `recorded-at`, still parents-first under clock skew. `:first-parent` is the first-parent chain, root first. `until` excludes itself and its ancestors. `:reverse t` puts children first (git log). Each revision appears once | Replay / migration order by default |
| **Queries** | `revision-parents` (ordered), `revision-children` (any order), `heads` (every childless revision), `ancestor-p a b` (reflexive), `revision-range include exclude` (topo order; `exclude` may be NIL), `merge-base a b &key all` (best common ancestors; one deterministic revision or NIL; `:all t` → list) | git semantics |
| **Listener** | `(setf (ref-listener store) fn)`. `fn` gets `(:ref-moved name old-id new-id)` after each successful ref change. A creation (tags too) has `old-id` NIL, and a deletion has `new-id` NIL. Failed or abandoned (`use-current`) updates are silent. The listener is called outside the store lock | UI / journaling hook |
| **In-memory store** | `make-in-memory-store`. It is thread-safe with one bt2 lock, and its CAS is linearizable | Reference backend, law suite, later ITF replay |

### Condition tree (R0a)

```
revision-error (message)
├── revision-not-found (designator)
├── ambiguous-revision (designator candidates)
├── ref-conflict (name expected actual)      restarts: use-current, retry
├── tag-immutable (name target)              restart:  create-new-tag (new-name)
└── cycle-refused (id parents)
```

Restart names are exported symbols (`stack-rev:use-current`, `stack-rev:retry`, `stack-rev:create-new-tag`). Handlers call `invoke-restart` from `handler-bind`.

---

## Protocol surface (R0a)

```lisp
;;; Values
(defclass revision () …)          ; readers above; no writers
(defclass revision-ref () …)      ; ref-name ref-kind ref-target ref-annotation
(revision-time revision axis)     ; :recorded | :valid (falls back to recorded)
(rev-ref name) (rev-tag name)
(rev-as-of instant :on "main" :axis :recorded)   ; or :valid
(rev-parent d 2) (rev-ancestor d 3)

;;; Store
(defclass revision-store () ())
(defgeneric resolve-revision (store designator))                 ; → revision
(defgeneric commit-revision (store content &key parents ref expected
                                                 message provenance valid-at id))
(defgeneric move-ref (store name designator &key expected))      ; → revision-ref
(defgeneric tag-revision (store name designator &key annotation)); → revision-ref
(defgeneric delete-ref (store name &key expected))               ; → T
(defgeneric find-ref (store name))                               ; → revision-ref | NIL
(defgeneric list-refs (store &key kind prefix))                  ; sorted by name
(defgeneric revision-parents (store designator))
(defgeneric revision-children (store designator))
(defgeneric walk-revisions (store from &key order until reverse))
(defgeneric merge-base (store a b &key all))
(defgeneric ancestor-p (store a b))
(defgeneric revision-range (store include exclude))
(defgeneric heads (store))
(defgeneric ref-listener (store))  (defgeneric (setf ref-listener) (fn store))

(make-in-memory-store)
```

R0b extends `walk-revisions` with `:footprint` and accepts time phrases through `dt:parse-time-range`. The R0a lambda lists stay valid.

---

## Contract tests (R0a)

The suite is `revision-protocol/tests` (Rove, with `deftest-parametrize` from `egao1980/rove`). Every test runs against the in-memory store. There are 78 tests, including parametrized rows:

| File | Covers |
|------|--------|
| `graph-test` | commit + resolve by id / ref / tag, default id format, caller ids, valid time, parents and merges, children, atomic failure on a missing parent, short id prefixes (`ambiguous-revision`, minimum length), heads |
| `walk-test` | `:topo` parents-first on criss-cross and merge graphs, `:reverse`, `:first-parent`, `:time` incl. clock skew, `:until`; `merge-base` simple fork / ancestor / criss-cross (`:all`) / unrelated; `ancestor-p`; `revision-range` |
| `as-of-test` | both axes as parametrized tables (backdated valid times, side branches skipped, valid falling back to recorded), `:on` tags / revisions, not-found; **law 2** monotonicity rows |
| `designator-test` | designator values and type checks, `rev-parent n` on merges, `rev-ancestor n` of a ref, composition |
| `ref-test` | create / move / snapshots / `list-refs` filters; CAS with stale `:expected` → `ref-conflict` slots; `use-current` and `retry` via `handler-bind` for `move-ref`, `commit-revision`, `delete-ref`; tags never move; `create-new-tag` from `tag-revision` and `move-ref`; `cycle-refused`; duplicate ids; listener event sequence |
| `law-test` | **law 1**: revisions unchanged after later commits and ref moves, returned lists not shared, no writers; CAS linearizable under 2 × 50 and 8 × 25 concurrent committers with `retry` |

---

## R0b — locked

The contract is on branch `agent/revision-r0b-7b30` of [`egao1980/revision-protocol`](https://github.com/egao1980/revision-protocol). It holds the exports, conditions, classes, GFs with docstrings, stub methods on `in-memory-store` and a new `in-memory-target`, and the Rove suites that specify them. Version 0.2.0. Implementation runs through **team-solve**.

### Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Dependencies** | Adds `diff-protocol` 0.1.0 (local nickname `diff`). Still no `capability-protocol`, pathlib, git or SQL | Diffs are the content values |
| **R0a behaviour** | Unchanged, including the two choices in [revision-protocol#2](https://github.com/egao1980/revision-protocol/issues/2): `:expected` without `:ref` is ignored, and re-tagging with another annotation signals `tag-immutable`. R0b adds keys and a restart. It changes no R0a lambda list except for the new `walk-revisions :footprint` key | The 78 R0a tests are the regression suite |
| **Content classification** | The CONTENT of `commit-revision` is classified like this. A `diff-protocol:diff` is a delta against the first parent's state (for a root: against NIL, the empty state). A `revision-payload` (`make-payload :state :delta`) is either or both. Anything else is a state. `revision-content` still returns CONTENT as given | One commit GF for state, delta and opaque-migration stores |
| **Primary** | `(content-primary store)` → `:state` \| `:delta`. In memory: `(make-in-memory-store :primary :delta)`. The other form is derived. `revision-state` folds deltas along first parents from NIL. `revision-delta` diffs the first parent's state (merges: first parent). A stored or payload delta is returned as stored (`eq`). A payload state wins over its delta | The plan's `:primary` capability |
| **Engine** | `(content-engine store)`. In memory: `:engine`, default `sexp-diff-engine`. All state equality is the engine's `state-equal` | |
| **delta-inverse / delta-footprint** | `delta-inverse` → a diff, or NIL when there is no inverse (e.g. an `opaque-change`). It never signals `irreversible-change`. `delta-footprint` = `diff-footprint`, and NIL for NIL | Plans ask "reversible?" as data |
| **state-diff** | `(state-diff store a b &key footprint level)`. A and B are revision designators, targets (`target-state`), plans (state of the goal) or projections (`projection-state`). `level` defaults to `:changes`. `:footprint` keeps the top-level changes that overlap one of the strings (`footprint-overlap-p`) | Same resource strings as diffs and permissions |
| **walk :footprint** | `walk-revisions … :footprint list` keeps the revisions whose `revision-delta` footprint overlaps. The order is unchanged | "Which revisions touched `table:widgets`?" |
| **Capabilities** | No `capability-protocol` dependency yet. Each capability R0b needs is a query GF: `content-primary` (`:primary`), `target-fidelities` (`:projection`), `target-transactional-p` (`:transactional-apply`), `permit-force-p` (the `force` gate). 0.3.0 ([#5](https://github.com/egao1980/revision-protocol/issues/5)) adds `ref-cas-p` (`:ref-cas`; default method and in-memory T, jj NIL) and `conflicted-revisions-p` (`:conflicted-revisions`; default and in-memory NIL, jj T). A `capability-protocol` adapter maps them once that protocol splits out of `blackboard-protocol` | Keeps the graph library light. The plan wording still holds through the adapter |
| **force** | The restart `force` on `ref-conflict` in `move-ref`, `commit-revision` and `delete-ref`. It is established only when `(permit-force-p store name)` (default NIL; in-memory `:permit-force` NIL / T / predicate of the ref name). It redoes the operation with `:expected` omitted | "Permission-gated": absent restart, not a refusal at invoke time |
| **Targets** | `revision-target`. Stamps are revision **ids** (targets know no store). `target-stamp target revs`: revisions or ids, deduped, in order; NIL clears. `target-state` / `(setf target-state)`: an out-of-band write is drift. `target-drift target store`: the diff from stamped to actual, NIL when they are equal; an unstamped target compares with NIL; several stamps → `revision-error`. `capture-revision`: parents default to the stamp, and it stamps the new revision (0.3.0: `:id` `:valid-at` `:provenance` as in `commit-revision`) | |
| **Transactions** | `(with-target-transaction (target) …)` → `call-with-target-transaction`. A non-local exit restores the state and the stamp. A target that is not `target-transactional-p` signals `revision-error`, and the body is not run | No silent non-atomic fallback |
| **Plans** | `plan-transition store target to` → a `transition-plan` value (pure): `plan-store`, `plan-start`, `plan-goal` (one id), `plan-base` (the merge-base id; NIL = the empty state for fresh targets and unrelated lines), `plan-steps`. The steps go `:down` to the base, then `:up` to TO, one parent edge each. At a merge the path takes the first parent that is or reaches the base. A `plan-step` has `step-direction`, `step-from`, `step-to` (id or NIL), `step-diff` (= `state-diff` of from/to), `step-footprint` and `step-reversible-p` (NIL for a `:down` step undoing a revision whose delta has no inverse). Several stamped revisions signal `revision-error` | Alembic "down to merge-base, up to target". Multi-head plans are R2 |
| **describe-plan** | One line per step: `<up\|down> <from\|-> -> <to\|->[ footprint…][ (irreversible)]`, newline-terminated. NIL stream → string, T → `*standard-output*`, else NIL | Dry run / approval text |
| **execute-plan** | `(execute-plan target plan)` → `(values target-revisions skipped-steps)`. It stamps `(step-to)` (or NIL) after each step. It resumes after the step whose TO matches the stamp. A stamp that is neither the start nor any TO signals `revision-error`. Drift is checked before the first step | Law 5 |
| **Projections** | `projection`. `project-state` (in memory: always `:exact`; `:writable` allows `(setf projection-state)`). `project-plan target plan &key fidelity`. `project-merge store a b` → `(values projection conflicts)`: three-way on the merge-base, conflicts as data, base value kept. `projection-fidelity`. `projection-view` (the domain read API; sexp: a fresh copy). `projection-state`. `projection-parents` (commit defaults). `projection-conflicts`, `projection-writable-p`, `projection-discarded-p`. `commit-projection store p &key parents message ref provenance valid-at id`. `discard-projection` is idempotent, and later reads and commits signal `revision-error` | |
| **Fidelity** | Best first: `:exact :shadow :model`. The `project-plan` default is the first of `target-fidelities`. In memory, `:exact` / `:shadow` apply the step diffs to a copy, and `:model` is the goal revision's stored state. A target projection that is read or committed after the target's stamp or state changed signals `projection-stale` | Law 6 |
| **Composite revisions** | `make-manifest-part role store designator &key depends-on recipe`: resolved when made; a NIL store keeps an id string (a store not available in this image). `make-manifest parts`: a duplicate role, an unknown dependency or a cycle signals `revision-error`. `commit-composite store parts &key parents ref expected message provenance valid-at id`: the content and the `revision-state` are the manifest. `composite-manifest`: NIL for other revisions. `plan-composite store d targets` → `((role . plan-or-nil) …)`, dependencies first. `restore-composite store d targets` → plist role → stamp or `:skipped`. `targets` is a plist role → target. No atomicity across stores | One transition per part |
| **In-memory target** | `make-in-memory-target &key state revisions engine transactional fidelities fail-step stamp-hook`. `fail-step (step attempt)` injects failures. `stamp-hook (target ids)` observes each stamp | Reference target for the law suite |
| **Deferred** | `verify-revision`, multi-head plans, `parse-time-range` phrases, the `capability-protocol` adapter, `defspec` / Quint / ITF | Out of R0b scope |

### Condition tree (R0b additions)

```
revision-error
├── … R0a …                       ref-conflict gains restart: force (gated)
├── merge-conflict (conflicts projection)        commit-projection:  take-ours, take-theirs, use-merged, abort
├── irreversible-step (step)                     execute-plan:       skip-step, stamp-only, abort-transition
├── target-drift-detected (target drift)         execute-plan:       capture-and-continue, discard-drift, abort
├── step-failed (step cause attempt)             execute-plan:       retry-step, skip-step, rollback-to-start
├── projection-unsupported (fidelity supported)  project-plan:       use-shadow, accept-model-fidelity, apply-for-real (applicable only)
├── projection-stale (projection)
└── composite-part-unavailable (part reason)     restore-composite:  skip-part, rebuild-from-recipe (with recipe + target)
```

`abort` is `cl:abort`. What the restarts do:

- `capture-and-continue` (`&key id message`, 0.3.0): capture the drift as a child of the stamp (the message defaults to "captured drift"), re-plan from it to the goal, and run. `discard-drift`: reset to the stamped state, then run. `abort`: return NIL, with nothing changed.
- `skip-step`: no change and no stamp. The step is returned in the second value, and the run continues. `stamp-only`: stamp TO without changing the state (the target now drifts). `abort-transition`: return NIL and keep the last stamp.
- `retry-step`: apply again with `attempt` + 1. `rollback-to-start`: restore the state and the stamp from before the call, and return NIL. An unhandled `step-failed` propagates. The stamp then names the last completed step, and re-running the plan resumes.
- `use-shadow` / `accept-model-fidelity`: a projection at that fidelity. `apply-for-real`: execute the plan and return an `:exact` projection of the result.
- `take-ours` / `take-theirs`: resolve every conflict to that side. `use-merged`: commit with base values at the conflicts. `abort`: commit nothing and return NIL.
- `skip-part`: the result is `:skipped`. `rebuild-from-recipe`: call `(recipe part target)` and stamp the part's id. The reasons are `:no-store`, `:no-target` and `:not-found`.

### Protocol surface (R0b)

```lisp
;;; Content
(make-payload &key state delta)        ; revision-payload: payload-state payload-state-p payload-delta
(content-primary store) (content-engine store) (permit-force-p store name)
(ref-cas-p store) (conflicted-revisions-p store)                         ; 0.3.0
(revision-state store d) (revision-delta store d)
(delta-inverse delta) (delta-footprint delta)
(state-diff store a b &key footprint level)
(walk-revisions store from &key order until reverse footprint)

;;; Targets
(target-revisions target) (target-stamp target revisions)
(target-state target) (setf (target-state target) state)
(target-drift target store) (capture-revision target store &key parents message provenance valid-at id)
(target-fidelities target) (target-transactional-p target)
(with-target-transaction (target) …) (call-with-target-transaction target thunk)

;;; Plans
(plan-transition store target to)      ; transition-plan: plan-store plan-start plan-goal plan-base plan-steps
                                       ; plan-step: step-direction step-from step-to step-diff step-footprint step-reversible-p
(describe-plan plan stream) (execute-plan target plan)

;;; Projections
(project-state store d &key fidelity writable) (project-plan target plan &key fidelity)
(project-merge store a b)
(projection-fidelity p) (projection-view p) (projection-state p) (setf (projection-state p) s)
(projection-parents p) (projection-conflicts p) (projection-writable-p p) (projection-discarded-p p)
(commit-projection store p &key parents message ref provenance valid-at id) (discard-projection p)

;;; Composite revisions
(make-manifest-part role store d &key depends-on recipe)  ; part-role part-store part-revision-id part-depends-on part-recipe
(make-manifest parts) (manifest-parts m)
(commit-composite store parts &key parents ref expected message provenance valid-at id)
(composite-manifest store d) (plan-composite store d targets) (restore-composite store d targets)

;;; In memory
(make-in-memory-store &key primary engine permit-force)
(make-in-memory-target &key state revisions engine transactional fidelities fail-step stamp-hook)
```

### Contract tests (R0b)

The new files are in `revision-protocol/tests`. There are 239 tests, including parametrized rows. All of them fail against the stubs, while the 78 R0a tests pass.

| File | Covers |
|------|--------|
| `r0b-fixtures` | Sexp corpus committed as a DAG (main, feature, a merge with an explicit state, an unrelated line of lists / atoms / strings); transitions with expected step shapes; merge and opaque-payload fixtures; fault-injection hooks |
| `content-test` | primary / engine, `revision-state` and `revision-delta` for both primaries, diffs and payloads as content, `delta-inverse` / `delta-footprint`, `state-diff` levels and `:footprint`, over targets / plans / projections, `walk-revisions :footprint` |
| `target-test` | in-memory target values and copies, stamps, drift, `capture-revision`, `with-target-transaction` rollback and refusal |
| `plan-test` | plan shapes (down to the merge-base, through the empty state, merges), purity, `describe-plan` format, `execute-plan` stamps, foreign stamps, drift / irreversible / step-failed restarts via `handler-bind`, resume after an unhandled failure |
| `projection-test` | `project-state`, writable commits, `project-plan` defaults, fidelity restarts (only applicable ones offered), staleness, `project-merge` clean and conflicting with all `merge-conflict` restarts, discard |
| `composite-test` | parts and manifest validation, `commit-composite`, dependency order, restore, `skip-part`, `rebuild-from-recipe` |
| `force-test` | the gate (NIL / T / predicate), `force` on `move-ref`, `commit-revision`, `delete-ref` |
| `law-r0b-test` | **law 3** (apply / inverse / self-diff / revision deltas / compose associativity, both primaries, three levels), **law 5** (goal reached, one stamp per step naming its TO, state at each stamp), **law 6** (`:exact` and `:shadow` equal execution; `:model` equal on `sexp:/cfg`) |

---

## Repo layout

| Repo / system | Role |
|---------------|------|
| [`revision-protocol`](https://github.com/egao1980/revision-protocol) (`stack-rev`) | Protocol, conditions, designators, in-memory store, law suite; later the `defspec` model |
| `diff-protocol` (`stack-diff`) | Diffs as values; `revision-protocol` depends on it from R0b (0.1.0) |
| `revision-backend-git`, `revision-backend-jj` | CLI backends (Track V). The git V0 brief is [revision-backend-git.md](revision-backend-git.md) and the jj V2 brief is [revision-backend-jj.md](revision-backend-jj.md) |

---

## Non-goals (R0a, R0b)

- git, jj, SQL and filesystem backends (Tracks V, R2, R4)
- `capability-protocol` declarations (query GFs in R0b; adapter later)
- `verify-revision`, multi-head plans, time phrases through `parse-time-range`
- `defspec` model, Quint checks, ITF replay (R0 after R0b)
- Persistence of the in-memory store, GC, signed revisions, multi-ref atomic updates

---

## Implementation tasks

- [x] R0a contract: brief, `egao1980/revision-protocol` skeleton, Rove suite
- [x] R0a implementation through team-solve (revision-protocol#1, 0.1.0)
- [x] R0b contract: brief section, skeleton and Rove suites on `agent/revision-r0b-7b30`
- [ ] R0b implementation through team-solve (`.team-solve/task.md` in the worktree)
- [x] 0.3.0: caller `:id` / `:valid-at` / `:provenance` on `commit-composite`, `commit-projection`, `capture-revision` ([#6](https://github.com/egao1980/revision-protocol/issues/6)); `vc-tool-version-error` hosted here for the git and jj backends ([#4](https://github.com/egao1980/revision-protocol/issues/4)); `ref-cas-p`, `conflicted-revisions-p` ([#5](https://github.com/egao1980/revision-protocol/issues/5))
- [ ] R0b follow-ups: `verify-revision`, multi-head plans (R2), `capability-protocol` adapter, `parse-time-range` phrases
- [ ] `defspec` model → Quint, ITF replay against the in-memory store
- [ ] Cookbook `cookbooks/revision.md`
