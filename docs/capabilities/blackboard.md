# blackboard-protocol (P2)

A blackboard is a shared store of named sections. Code writes a section, watchers notice the write, and the scheduler runs the handlers that were waiting for it. This brief is the contract for that loop and for the copy-on-write (COW) workspaces that branch off the board.

**Issues:** [#192](https://github.com/egao1980/cl-stack/issues/192) epic · [#193](https://github.com/egao1980/cl-stack/issues/193) protocol · [#194](https://github.com/egao1980/cl-stack/issues/194) capabilities · adapters [#195](https://github.com/egao1980/cl-stack/issues/195) llm · [#196](https://github.com/egao1980/cl-stack/issues/196) wire · product [#197](https://github.com/egao1980/cl-stack/issues/197)  
**Current (2027-01-01):** `blackboard-protocol` **0.8.0**, `capability-protocol` **0.6.1**, `blackboard-journal` **0.8.0**, `blackboard-wire` **0.3.0**.  
**Status:** wave-1 is **done** (`blackboard-protocol` **0.1.1** with the colocated `capability-protocol` **0.2.1**). `blackboard-protocol` **0.2.3** and `capability-protocol` **0.2.3** add policy interceptors and a decision interceptor. The journal is in [`blackboard-journal`](https://github.com/egao1980/blackboard-journal) **0.1.0**. The MCP, A2A and AG-UI adapters are in [`blackboard-wire`](https://github.com/egao1980/blackboard-wire) **0.1.1**. The cookbook is [blackboard.md](../cookbooks/blackboard.md).

The sibling brief is [capability.md](capability.md). This is **not** agent-wire. MCP, A2A, AG-UI and `llm-protocol` are optional adapters that post to the board or implement capabilities. The core `.asd` must not depend on them.

Conventions are in [API.md](../API.md). The product that composes the core and the adapters is `egao1980/demiurge`.

```text
write-section → watchers → KSAR → priority agenda → bounded workers
                     │
              fork-workspace (COW) ── requeue-ksar / merge / discard / cancel
```

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | `blackboard-protocol` generic functions, with an in-memory/BT2 default. |
| **Control** | Path A only: watcher → KSAR → agenda → handler. No eligible-KS scan. No LLM turn loop in core. |
| **KS** | A named, versionable object. Activation still goes through the watcher and the KSAR. `ks-precondition` gates the handler. It does not scan the registry every tick. |
| **Continue** | `requeue-ksar` runs the next step for the same workspace. No trigger-key flicker. |
| **Concurrency** | **Serial-per-workspace**: at most one KSAR (≤1) runs in a workspace. The global `max-concurrency` caps how many *workspaces* run in parallel. |
| **KSAR** | Carries the workspace and the handler. The root scheduler must not call `get-watcher` on the root and miss local watchers. |
| **Workspace** | A named COW branch. What is isolated is the **sections**, not the capabilities or the scheduler. The capability and KS registries are shared by pointer (document). |
| **Merge** | `:overwrite`, `:union` and `:fail-on-conflict`. Implement all three. |
| **Discard / cancel** | Reclaim the overrides and the local watchers, then unregister. `cancel-workspace` stops further requeues. `:max-steps` is optional. |
| **Nested COW** | `requires` checks use the **read path**, which is the full parent chain. |
| **AI deps** | **Forbidden** in core: `mcp-protocol`, `a2a-protocol`, `ag-ui-protocol`, `llm-protocol`. Allowed: BT2, alexandria, closer-mop, lparallel (or event-protocol later), and optional log/schema. |
| **Portable** | No SBCL `invoke-operation` / eql-specializer. |

Do **not** copy these Demiurge bugs:

- `cow-all-requires-present-p` reads the parent's `blackboard-sections`, which breaks nested watchers.
- The agent loop registers watchers on the root.
- `merge` ignores `:strategy`.
- `discard` is only a status flag.

---

## Inner loop

1. `write-section` commits under a lock. It detects changes with `equal` and takes an optional `merge-fn`.
2. A watcher fires if and only if `triggered-key ∈ requires` **and** every required key is present. The test is presence, not a predicate.
3. A KSAR has an id, a watcher-id, a workspace, a handler, a triggered-key, a priority, a context snapshot and a status `:pending|:running|:completed|:failed`.
4. The agenda is ordered by priority, with FIFO as the tiebreak. The scheduler claims a slot and runs the handler. An error sets the status to `:failed` and goes on the root's capped error log, `blackboard-errors` (0.4.0; never a section). The loop never dies. `:max-steps` counts every handler run, watcher-triggered ones too: when spent, the workspace is `:exhausted`. `remove-section` in a workspace hides the inherited value and the merge removes it; a stopped workspace does not merge (`workspace-error`, restart `continue`).
5. A `watch` whose `requires` are already satisfied enqueues at once, with `triggered-key :initial`. One-shot watchers are removed when they fire.
6. A handler may call `requeue-ksar` to continue the same workspace.

Demiurge also has an unused synchronous KS scan (`find-eligible-ks`) and a bootstrap `execute-steps`. **Do not ship those as the loop.**

### Several sections in one step (0.6.0)

`(update-sections bb function)` calls `function` with an update object while the board's lock is held ([blackboard-protocol#35](https://github.com/egao1980/blackboard-protocol/issues/35)).

- `read-section`, `section-bound-p`, `list-sections`, `write-section` and `remove-section` on the update object read the board with the update's own writes on top, and stage writes and removals.
- When `function` returns, the staged changes are committed together and `update-sections` returns its values. A non-local exit commits nothing.
- No other thread reads or writes the board in between. Afterwards each watcher that requires a changed section fires once, with the first changed section it requires as the triggered key and a context read at the commit.
- `write-section`, `remove-section` and `merge-workspace` are each one update. Inside `function` use only the update object: a write to the board itself signals `blackboard-error`.
- `merge-workspace :strategy :fail-on-conflict` resolves its conflicts outside the lock (the handler may read the parent) and commits only while the parent still has the values the conflicts showed; otherwise the conflicts are raised again.
- `:merge-fn` is not called for an unbound section: the value is stored as it is.

`(update-sections bb '((:write key value) (:remove key)))` is the same with the changes as a list (0.7.0, [blackboard-protocol#39](https://github.com/egao1980/blackboard-protocol/issues/39)): one update, returns `T`. It also works on a board in another process, below.

**Section-write interceptors.** `(add-section-write-interceptor bb id function)` registers `function` on the root. It is called as `(function board changes)` once per update on the board or one of its workspaces, before the commit, with one `section-change` per section (`section-change-kind` `:write` or `:remove`, `-key`, `-value`, `-old-value`, `-old-bound-p`). It refuses by a non-local exit, usually `(error 'section-write-refused :changes … :message …)`: no section changes and no watcher fires. Interceptors run in the order added, under the board's lock: quick, and without touching the board. `remove-section-write-interceptor`, `list-section-write-interceptors`. Demo: [cl-stack-demos `harness/blackboard-update`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/blackboard-update).

### Choosing what runs next (0.8.0)

`(setf (blackboard-ksar-chooser bb) function)` puts the choice between waiting KSARs outside the scheduler ([blackboard-protocol#41](https://github.com/egao1980/blackboard-protocol/issues/41)).

- It is called as `(function board ksars)` with the root and the KSARs that can run now, in agenda order, and only when there is more than one. It returns one of them.
- Anything else it returns, or an error, means the agenda order. The error is in `blackboard-errors`.
- No lock is held, so it may read and write sections. Calls come one at a time. It must not run the scheduler.
- Consumer: the control board of demiurge spaces, where rules over sections choose and the choice is explained.

### The journal follows memory (blackboard-journal 0.2.0)

`enable-blackboard-journal` adds a section-write interceptor to the root ([blackboard-journal#3](https://github.com/egao1980/blackboard-journal/issues/3)).

- Every update is one journal event, appended inside the lock of the board written and before the commit: `write-section`, `remove-section`, a direct `update-sections`, the commit of `merge-workspace`. Replay of a board written by several threads gives the board memory had.
- An update the journal cannot record signals (for example `task-serialization-error`) and changes nothing. Add gate interceptors before `enable-blackboard-journal`: one added later can refuse an update that is already journaled.
- Events: `"write-section"` and `"remove-section"` for one section, `"update-sections"` (`:workspace`, `:changes`) for several. A merge is its parent's update followed by `"merge-workspace"` with `:committed t`; replay completes the workspace and does not merge again, so a `:fail-on-conflict` merge answered by a restart replays as answered. Journals of 0.1.0 still replay.
- Workspaces (0.5.0, [blackboard-journal#9](https://github.com/egao1980/blackboard-journal/issues/9)): the fork event names the workspace whose board was forked, and replay forks from it; `discard-workspace` and `cancel-workspace` are one event each. A fork event without that name replays as a child of the root, as before. The journal knows a workspace by its name: reused names, [blackboard-journal#12](https://github.com/egao1980/blackboard-journal/issues/12).

### Snapshots and compaction (blackboard-journal 0.4.0)

`(snapshot-blackboard bb &key compact)` appends one event, `"snapshot-blackboard"`, and returns it ([blackboard-journal#5](https://github.com/egao1980/blackboard-journal/issues/5)).

- The snapshot has the root's sections and the steps that make the rest: each fork, each update of a workspace, each merge, discard and cancel, each KSAR still on the agenda. It is taken under the root board's lock, so it is the board at its place in the journal.
- `replay-blackboard` starts from the newest snapshot and applies the events after it. A journal with no snapshot replays as before, every event.
- After a snapshot, replay puts back the KSARs that were on the agenda at the snapshot and the later ones, not every KSAR ever enqueued.
- `:compact t` removes the events before the snapshot (`task-protocol:delete-task-events-before`, task-protocol 0.10.0); the second value is their number. The SQL journal has no method yet (task-backend-sql#14): there `:compact` signals and the snapshot stays.
- A board task compacted with `task-protocol:compact-journal` replays too (0.2.0 gave an empty board), but that call does not shorten a board's history.
- Measured on the in-memory journal, 100 000 writes: replay 33 ms for the whole history, 3.9 ms from a snapshot, 0.05 ms after `:compact t`.

Demo: [cl-stack-demos `harness/blackboard-journal`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/blackboard-journal).

### The history of a section (blackboard-journal 0.8.0)

[blackboard-journal#15](https://github.com/egao1980/blackboard-journal/issues/15).

- `(section-changes bb &key after keys)` returns the changes of the root board's sections that the journal has, oldest first, as plists `(:event :time :kind :key :value :metadata)`. `:after` is an event number. A consumer does not parse the events itself.
- After a compaction the journal has of the time before the last change of each section and no more.
- `section-last-event` has a fourth value: the number of the event since which the section is there, its first write after it was removed last. So two versions with the same one have no removal between them, and this is still known after a compaction.
- It reads the whole journal of the task. An index for `:after` is open in the same issue.

### A board in another process (blackboard-wire 0.3.0)

One process owns the board. `(blackboard-wire/mcp:section-tool board :decide f)` is an MCP tool for its sections, `(blackboard-wire/mcp:make-remote-blackboard client)` stands for the board elsewhere ([blackboard-wire#4](https://github.com/egao1980/blackboard-wire/issues/4)).

- **Fail closed.** `f` gets the operation (`:list`, `:read`, `:write`, `:remove`) and the key, before the board is touched. Only the value `:permit` lets the request through. No function, an error in it or another value refuses. One refused change refuses the whole update.
- **A refusal gives nothing away.** It names the operations and keys the client sent, the same for a bound and an unbound section. A list leaves out the keys whose read is refused.
- **Remote board.** The section operations work on it, each in one call, `update-sections` with a list of changes. A refused write is `section-write-refused`, as on a local board; a refused read or list is `wire-refused`. Functions, interceptors, watchers, workspaces and the scheduler signal `wire-unsupported`.
- **Values** are S-expression text, read without evaluation: numbers, characters, strings, keywords, `T`, `NIL`, lists, vectors. No hash tables.

- **Extending it** (0.3.0). `:update` is the function that does a permitted change, `update-sections` by default. `section-key-name`, `section-value-text` and `parse-section-value` give another tool the same spelling of keys and values.

Demo with two processes: [cl-stack-demos `harness/blackboard-remote`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/blackboard-remote).

### A board for people and agents (demiurge spaces)

`egao1980/demiurge` puts members, a layered policy and a journal around a board and serves it over MCP. It is the product on top of these libraries, and the worked example of them.

- **Tool `space`** (demiurge 0.9.0): the section operations above, and history, watch, fork, merge, approvals and questions to an expert. The bearer token decides the member. Without tokens it is served on loopback only. [SPACE-S2.md](https://github.com/egao1980/demiurge/blob/main/docs/SPACE-S2.md), demo [serve-space](https://github.com/egao1980/demiurge/tree/main/demos/serve-space).
- **Approvals.** A policy rule that asks becomes a section, and the request waits until a person answers it or the deadline refuses it.
- **Tool `collab` on a space** (demiurge 0.10.0, system `demiurge/collab`): the tool of `collab-mcp` behind the gate of the space, its records as read-only sections. [SPACE-S3.md](https://github.com/egao1980/demiurge/blob/main/docs/SPACE-S3.md), demo [collab](https://github.com/egao1980/demiurge/tree/main/demos/collab). Since 0.23.0 a task can ask for bids: members bid with the tool, experts by deriving a section. [SPACE-S10.md](https://github.com/egao1980/demiurge/blob/main/docs/SPACE-S10.md), demo [bids](https://github.com/egao1980/demiurge/tree/main/demos/bids).
- **Rules experts** (demiurge 0.12.0): a Datalog program (`logic-protocol`) over the sections an expert watches. A conclusion names its rule and facts, and is retracted when a fact goes. [SPACE-S5C.md](https://github.com/egao1980/demiurge/blob/main/docs/SPACE-S5C.md), demo [rules](https://github.com/egao1980/demiurge/tree/main/demos/rules).
- **Control board** (demiurge 0.14.0): strategy, focus, handoff and rating rules are sections. They choose which waiting expert runs next, and `why-ran` says why. [SPACE-S5D.md](https://github.com/egao1980/demiurge/blob/main/docs/SPACE-S5D.md), demo [control](https://github.com/egao1980/demiurge/tree/main/demos/control).
- **Console** (demiurge 0.17.0, systems `demiurge/console` and `demiurge/console/terminal`): a `ui-protocol` program over the sections. Entries show their origin, and `how` and `why` explain them. An entry on the screen fills a command's argument with a click, and an agent names the same one. Each write passes the gate as the member the event comes from. [SPACE-S6.md](https://github.com/egao1980/demiurge/blob/main/docs/SPACE-S6.md), demo with a film [console](https://github.com/egao1980/demiurge/tree/main/demos/console).
- **Memory** (demiurge 0.27.0): blocks and the turns of agents are sections `memory/*` under the gate. A reflection expert condenses the journal of the sections it watches. The summary names the versions it was made from, also after a compaction, and is retracted when one of them is withdrawn. Recall is `memory-protocol` over the sections. [SPACE-S9.md](https://github.com/egao1980/demiurge/blob/main/docs/SPACE-S9.md), demo [memory](https://github.com/egao1980/demiurge/tree/main/demos/memory).
- **Learning through review** (demiurge 0.26.0): a correction or a resolved impasse is a case. A rule or a skill proposed from cases is tried on all of them, and nothing changes until somebody the policy trusts accepts it; an agent never accepts its own. Since 0.28.0 over the tool `space` and in the console. [SPACE-S11.md](https://github.com/egao1980/demiurge/blob/main/docs/SPACE-S11.md), demo with a film [lessons](https://github.com/egao1980/demiurge/tree/main/demos/lessons).

---

## Workspaces

| Op | Semantics |
|----|-----------|
| `fork-workspace` | Starts with empty overrides and empty local watchers. Reads go up the parent chain. It uses the **shared root agenda** and the shared capability and KS registries, and it is registered on the root. |
| `read-section` | Returns the override if there is one, else the parent's value (full COW chain). |
| `write-section` | Writes the override only. It fires the **local** watchers and enqueues the KSAR on the **root**, with the workspace and handler. |
| `merge-workspace` | Publishes the overrides and removals to the parent as one `update-sections` (0.6.0): all or none, and each parent watcher fires once. |
| `discard-workspace` | Drops the overrides, unwatches the locals and unregisters. Idempotent. The parent is unchanged. |
| `cancel-workspace` | Sets the status and stops requeues. A handler must see the cancel before it does any work. |
| Status | `:active` `:completed` `:failed` `:discarded` |

A blackboard workspace is **not** a git tree, an MCP resource or an Autolith `workspace:` URI. A capability may take `workspace` to scope cwd and env.

---

## Coding agent (wave-1 done-when)

The core stays AI-agnostic. A **mock** coding-agent KS (no LLM, no MCP) must run a multi-step edit/test loop on this loop. If that test is awkward to write, fix the protocol. Do not add `agent-protocol` to the core.

| Need | Lock |
|------|------|
| One step = one KSAR | The handler sees the **workspace** blackboard |
| Continue | `requeue-ksar` |
| No overlapping steps | Serial-per-workspace |
| Cancel / budget | `cancel-workspace` and optional `:max-steps` |
| Child (reviewer / scout) | A nested `fork-workspace`. The parent watches the child's status or `:ks-result` |
| Tools | `invoke-operation` on `:code-editing`, `:compute` and `:version-control` (generic functions only). Stub capabilities in tests. |
| Ingress | A KS watches `:pending-task`, forks, and requeues the first step |
| Transcript | Allowed as COW sections. Not required |

**Mock test:** stub `read-file`, `write-file` and `run-command`. Then fork → write → requeue → “test” → requeue → finish. Assert that the steps are serial, that a second workspace interleaves, that cancel sticks, that discard and merge work, and that a nested reviewer child works.

LLM and MCP adapters sit on the same generic functions, in [`blackboard-wire`](https://github.com/egao1980/blackboard-wire): the `:llm-generation` backend, the MCP tool projection, and A2A → `:pending-task`.

---

## Prior art

| System | Take | Leave |
|--------|------|-------|
| **BB1** (Hayes-Roth 1984) | The **KSAR** name and role, the agenda | Control blackboard, explain/learn |
| **HEARSAY-II** | Data-directed KS, interrupt not poll | **Levels**, hypotheses, credibility |
| **HEARSAY-III** | Activation records | Scheduling blackboard |
| **GBB / GBBopen** (Corkill; ANSI CL) | Event-on-write. This is *the* CL prior art | Do **not** import or fork it. Spaces/units are P3 |
| **Linda** | — | Tuple spaces |
| **Autolith** | An analogue for isolation: RLM frames / `task.run` | The LLM tool loop is an **adapter**, not core |
| **Demiurge core** | This extract | Bootstrap supervisor / `:MSG-N` / `cl-mcp-sdk` |

Wave-1 is a BB1-lite KSAR loop, plus GBB-lite event-on-write, plus COW workspaces. Sections are flat and keyed by keyword.

---

## Protocol surface

```lisp
(defclass blackboard () ())
(defclass workspace () ())
(defclass knowledge-source () ())
(defclass ksar () ())          ; workspace + handler, not just watcher-id

(defgeneric read-section (bb key &key default))
(defgeneric write-section (bb key value &key merge-fn))
(defgeneric watch (bb &key id requires handler priority one-shot))
(defgeneric enqueue-ksar (bb ksar))
(defgeneric requeue-ksar (bb ksar &key workspace))
(defgeneric run-scheduler (bb &key))
(defgeneric fork-workspace (bb name &key parent))
(defgeneric merge-workspace (ws &key strategy))   ; :overwrite :union :fail-on-conflict
(defgeneric discard-workspace (ws))
(defgeneric cancel-workspace (ws &key reason))
(defgeneric ks-precondition (ks blackboard))
(defgeneric ks-execute (ks blackboard))
(defgeneric ks-postcondition (ks blackboard result))
```

---

## Repo layout (target)

| Layer | Repo |
|-------|------|
| Protocol | `egao1980/blackboard-protocol` |
| Default | in-tree memory/BT2 or `blackboard-backend-memory` |

---

## Non-goals (wave-1)

- MCP / A2A / AG-UI / `llm-protocol` as core deps
- `agent-protocol` turn loop in core
- HEARSAY levels, GBBopen import, BB1 control blackboard, Linda
- Autolith live-image / generations
- Trigger-key toggle as the continue API
- Replacing `cl-mcp` tools product
