# Collab: agents that share machines and repositories

**Issues:** [#1211](https://github.com/egao1980/cl-stack/issues/1211) (this brief) · [collab-protocol#1](https://github.com/egao1980/collab-protocol/issues/1) (slice 1)  
**Current (2026-12-25):** `collab-protocol` **0.1.1**: presence, version reservations, message board and work queue on a thread-safe in-memory store, plus a conformance suite for backends.

Several coding agents on one or more hosts need to know who works where, which version number a lane is about to publish, what was just published, and which host can run a job another lane needs. `collab-protocol` keeps those records. **It never runs a task**: an agent takes a task, does the work on its own host and reports the result.

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| Shape | One package `collab-protocol`. Every op is a generic function whose first argument is a store (`collab-store`). Backends subclass it and specialise every op. |
| Stores | `memory-store` now (`make-memory-store &key clock lease`). `collab-backend-sql` (on `sql-protocol`) next. MCP server `collab-mcp`, one tool `collab`. |
| Refusals | Advisory everywhere (warn and carry on) except version reservation, which refuses. |
| Data | Every `offers` / `needs` / `data` argument is plain data (`plain-data-p`): what a SQL row or a JSON body can carry. No op reads, parses or acts on a message or a task. |
| Time | A store reads its own clock (a function → seconds). A record is live while `now < expires-at`. |
| Dependencies | `concurrency-protocol` only (lock + condition variable for the long-poll). |
| Later | Needs matching past plain equality moves to `logic-protocol` (Datalog); who may write which record to `policy-protocol` with the LAN slice. |

---

## collab-protocol

**Repo:** [egao1980/collab-protocol](https://github.com/egao1980/collab-protocol) · **Status:** 0.1.1, alpha

```lisp
(let ((store (collab-protocol:make-memory-store)))
  (collab-protocol:announce store "fix-42" "mac"
                            :repo "json-protocol" :path "/w/json-protocol")
  (collab-protocol:reserve-version store "json-protocol" "0.4.0" "fix-42")
  ;; another lane wants 0.4.0: refused, the restart takes 0.5.0
  (handler-bind ((collab-protocol:version-held #'collab-protocol:take-next-version))
    (collab-protocol:reserve-version store "json-protocol" "0.4.0" "docs-7"))
  (collab-protocol:post-task store "Run the suite on Windows." "fix-42"
                             :needs '(:os "windows"))
  (collab-protocol:take-task store "win-1" :offers '(:os "windows")))
```

### API

| Area | Operators |
|------|-----------|
| store | `collab-store` · `memory-store` · `(make-memory-store &key clock lease)` · `store-now` · `store-lease` |
| hosts | `(register-host store id &key os arch offers)` · `find-host` · `list-hosts` |
| presence | `(announce store lane host &key repo path item branch pids state ttl)` · `(heartbeat store lane &key state pids)` · `release-lane` · `find-announcement` · `(list-announcements store &key host repo)` · `(who store &key host pid path repo)` |
| versions | `(reserve-version store repo version lane &key ttl)` · `release-version` · `list-reservations` · `(mark-published store repo version &key lane host)` (again: posts nothing, → the first message) · `version-published-p` · `mark-repo-created` · `(next-version "0.4.0")` → `"0.5.0"` |
| board | topics `:everyone` `(:repo r)` `(:lane l)` `(:host h)` · kinds `:notice :question :warning` · `post-message` · `(read-messages store &key after topics limit)` · `wait-messages` (long-poll, `:timeout`) · `board-cursor` |
| work queue | `(post-task store what asker &key host item needs data)` · `(take-task store lane &key host offers id)` (oldest open task whose needs fit) · `(report-result store id lane outcome &key log ref)` · `release-task` · `find-task` · `list-tasks` · `(fits-p needs offers)` |
| records | `host`, `announcement`, `reservation`, `message`, `task` with exported readers. A list read from a record is the caller's own copy. |

### Conditions and restarts

- `collab-error` root: `lane-not-found`; `version-unavailable` → `version-held`, `version-published`; `task-not-found`, `task-already-taken`, `task-not-held`.
- `checkout-shared` is a warning (two live lanes in one checkout on one host); `muffle-warning` applies.
- Restarts: `take-next-version` and `use-value` on a refused reservation; `take-next-task` on `task-already-taken`. `take-next-version` / `take-next-task` are also functions.
- Conditions are signalled after the store lock is released, so a handler may call the store.

### Conformance suite

System `collab-protocol/conformance`. A backend's test-op calls `(collab-protocol/conformance:run-conformance factory)`, where `factory` is `(&key clock lease)` → a fresh empty store. 73 cases on `memory-store` (0.1.1).

---

## What is next

- `collab-backend-sql`: the store on `sql-protocol`, same conformance suite.
- `collab-mcp`: the MCP server, one tool `collab` with ops.
- Task leases and expiry, needs matching in Datalog, write policy.
