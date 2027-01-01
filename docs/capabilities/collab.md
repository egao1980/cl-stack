# Collab: agents that share machines and repositories

**Issues:** [#1211](https://github.com/egao1980/cl-stack/issues/1211) (this brief) · [collab-protocol#1](https://github.com/egao1980/collab-protocol/issues/1) (slice 1)  
**Current (2026-12-25):** `collab-protocol` **0.2.0**: presence, version reservations, message board and work queue on a thread-safe in-memory store, plus a conformance suite for backends. `collab-backend-sql` **0.1.0**: the same records in SQLite ([collab-backend-sql#1](https://github.com/egao1980/collab-backend-sql/issues/1)). `collab-mcp` **0.4.0**: the MCP server, one tool `collab` over streamable HTTP, no token by default, loopback plus named LAN addresses ([collab-mcp#1](https://github.com/egao1980/collab-mcp/issues/1), [#10](https://github.com/egao1980/collab-mcp/issues/10)).

Several coding agents on one or more hosts need to know who works where, which version number a lane is about to publish, what was just published, and which host can run a job another lane needs. `collab-protocol` keeps those records. **It never runs a task**: an agent takes a task, does the work on its own host and reports the result.

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| Shape | One package `collab-protocol`. Every op is a generic function whose first argument is a store (`collab-store`). Backends subclass it and specialise every op. |
| Stores | `memory-store` (`make-memory-store &key clock lease`). `sql-store` in `collab-backend-sql` (on `sql-protocol`, SQLite, plain tables). MCP server `collab-mcp`, one tool `collab`. |
| Refusals | Advisory everywhere (warn and carry on) except version reservation, which refuses. |
| Data | Every `offers` / `needs` / `data` argument is plain data (`plain-data-p`): what a SQL row or a JSON body can carry. No op reads, parses or acts on a message or a task. |
| Time | A store reads its own clock (a function → seconds). A record is live while `now < expires-at`. |
| Dependencies | `concurrency-protocol` (lock + condition variable for the long-poll); since 0.7.0 `logic-protocol` with `logic-backend-datalog`. |
| Rules (0.7.0) | What offers meet the needs of a task, and which bid gets it, are Datalog rules (`logic-protocol`). |
| Later | Who may write which record to `policy-protocol` with the LAN slice. |

---

## collab-protocol

**Repo:** [egao1980/collab-protocol](https://github.com/egao1980/collab-protocol) · **Status:** 0.7.0, alpha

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
| versions | `(reserve-version store repo version lane &key ttl)` · `release-version` · `list-reservations` · `(mark-published store repo version &key lane host)` (again: posts nothing, → the first message, or NIL once it was deleted) · `version-published-p` · `mark-repo-created` · `(next-version "0.4.0")` → `"0.5.0"` |
| board | topics `:everyone` `(:repo r)` `(:lane l)` `(:host h)` · kinds `:notice :question :warning` · `post-message` · `(read-messages store &key after topics limit)` · `wait-messages` (long-poll, `:timeout`) · `board-cursor` |
| work queue | `(post-task store what asker &key host item needs data)` · `(take-task store lane &key host offers id)` (oldest open task whose needs fit) · `(report-result store id lane outcome &key log ref)` · `release-task` · `find-task` · `list-tasks` · `(fits-p needs offers)` |
| deletes (0.4.0) | `(delete-message store cursor)` · `(delete-task store id)` (any state) · `(delete-reservation store repo version)` (whoever holds it). → T when a record was removed, else NIL; a bad argument is a `type-error`. Cursors and task ids are never reused; a deleted publish notice keeps the published mark. By id only, no authority check yet. |
| records | `host`, `announcement`, `reservation`, `message`, `task` with exported readers. A list read from a record is the caller's own copy. |

### Records as plain data (0.6.0)

- `(store-records store)` → everything a store holds, as rows `(kind key value)`: with cursors, task ids, read marks and the two counters. Every backend implements it (`collab-backend-sql` 0.5.0 in one read transaction). `(load-records store rows)` fills an empty `memory-store` with them, all or none (`store-not-empty`, `unknown-record`).
- A store that keeps its records in another place (a log, sections of a blackboard) subclasses `memory-store` and specialises `(commit-records store changes)`: called once per op, under the lock, with the rows that op changed. A non-local exit undoes the op. No op is written again.
- Conformance covers the move: a used store loaded into a fresh one gives the same answers.

### Bids (0.7.0)

A task can ask for bids instead of going to the first taker, which stays the default. The store runs nothing: somebody asks for the award.

```lisp
(collab-protocol:call-for-bids store "Render the film." "fix-42"
                               :needs '(:cores (:at-least 8)) :by '(:cost :ready) :within 600)
(collab-protocol:place-bid store 1 "mac-1" :offers '(:cores 12) :cost 3 :within 900)
(collab-protocol:place-bid store 1 "win-1" :offers '(:cores 4) :cost 1)
(collab-protocol:task-taker (collab-protocol:award-task store 1 "fix-42"))   ; => "mac-1"
(collab-protocol:explain-task store 1 "win-1")
;; => (:TASK 1 :STATE :TAKEN :TAKER "mac-1" :BID T :UNMET ((:KEY :CORES :NEED (:AT-LEAST 8) :OFFERED 4)))
```

- `(call-for-bids store what asker &key host item needs data by within)`: state `:bidding`. `by`: what counts, in order, from `:fit :cost :ready`. `(place-bid store id lane &key host offers fit cost within)`, `withdraw-bid`, `(award-task store id lane)` → the task or NIL when no bid fits, `(explain-task store id lane &key host offers)`.
- The award: bids whose offers meet the needs, then the best by each criterion, then the earlier bid, then the lane's name. The same bids give the same award. The asker may ask for it at any time, every lane from the deadline on.
- The winner's `release-task` takes its bid away and the task is `:bidding` again. `take-task` passes over such a task.
- Needs: a value, or `(:at-least 8)`, `(:at-most 64)`, `(:one-of ("sbcl" "ccl"))`, `(:has ("metal"))`. `(unmet-needs needs offers)` says what is missing.
- Conditions: `task-wants-bids` (a `task-already-taken`, with its restart `take-next-task`), `task-takes-no-bids`, `bids-open`.
- For backends: `make-call`, `make-bid`, `task-with-bid`, `task-without-bid`, `awarded-task`, `released-task`, `task-notice`, `bid-data`, `data-bid`, `choose-bid`.

### Conditions and restarts

- `collab-error` root: `lane-not-found`; `version-unavailable` → `version-held`, `version-published`; `task-not-found`, `task-already-taken`, `task-not-held`.
- `checkout-shared` is a warning (two live lanes in one checkout on one host); `muffle-warning` applies.
- Restarts: `take-next-version` and `use-value` on a refused reservation; `take-next-task` on `task-already-taken`. `take-next-version` / `take-next-task` are also functions.
- Conditions are signalled after the store lock is released, so a handler may call the store.

### Conformance suite

System `collab-protocol/conformance`. A backend's test-op calls `(collab-protocol/conformance:run-conformance factory)`, where `factory` is `(&key clock lease)` → a fresh empty store. 76 cases on `memory-store` (0.2.0). 0.4.0 adds 11 delete cases (`delete-test.lisp`); `collab-backend-sql` methods follow.

Helpers for backends (0.2.0), so every store keeps the same rules: `version-string-p` (type `version-string`), `version<`, `same-path-p`, `path-inside-p`.

---

## collab-backend-sql

**Repo:** [egao1980/collab-backend-sql](https://github.com/egao1980/collab-backend-sql) · **Status:** 0.6.0, alpha · **Demo:** [harness/collab](https://github.com/egao1980/cl-stack-demos/tree/main/harness/collab) sections 5 to 7

```lisp
(collab-backend-sql:with-sql-store (store :database-name "/w/collab.db")
  (collab-protocol:post-task store "Run the suite on Windows." "fix-42" :needs '(:os "windows")))
;; another process, same file
(collab-backend-sql:with-sql-store (store :database-name "/w/collab.db")
  (collab-protocol:take-task store "win-1" :offers '(:os "windows")))
```

- `(make-sql-store &key database-name connection clock lease busy-timeout poll-interval ensure-schema)`, `close-store`, `with-sql-store`. SQLite only in 0.1.0.
- Plain tables, one per record kind; `ensure-schema` is idempotent, the version is in `collab_schema` (`+schema-version+` = 5 since 0.6.0, `schema-version`). A newer database: `schema-version-mismatch`.
- Each write is one IMMEDIATE transaction; conditions come after the commit. Plain data is stored as sexp text and read back with `sexp-protocol`'s safe reader.
- `wait-messages` wakes at once for a post through the same object, within `poll-interval` (default 1/4 s) for one through another object or process.
- Passes the conformance suite (71 cases) plus 9 SQL cases.

---

## collab-mcp

**Repo:** [egao1980/collab-mcp](https://github.com/egao1980/collab-mcp) · **Status:** 0.8.0, alpha (slice 1 + LAN + board for agents) · **Demo:** [harness/collab-mcp](https://github.com/egao1980/cl-stack-demos/tree/main/harness/collab-mcp)

```lisp
(collab-mcp:start-server (collab-protocol:make-memory-store)
                         :port 0 :hosts '("192.168.1.5") :allow-hosts '("mini-me.local")
                         :state-dir #p"/w/state/")        ; no token: anyone who reaches the port reads and writes
;; an agent: tools/call collab {"op":"reserve","repo":"x","version":"0.2.0","lane":"a","next":true}
(collab-mcp:main '("status"))                                         ; 0 up, 3 down
;; shell: collab-mcp serve --host 192.168.1.5 --allow-host mini-me.local --db collab.sqlite
;;        COLLAB_URL=http://mini-me.local:7392/mcp collab-mcp call who
```

- One MCP tool `collab`, argument `op`: 31 ops over collab-protocol generics (`(collab-ops)`), any store. `make-collab-server` for an in-process server.
- **The tool alone (0.7.0):** system and package `collab-mcp/tool`, with no HTTP server, SQL or command line. `(mcp-protocol:register-tool server (collab-mcp/tool:make-collab-tool store))` mounts it on any MCP server (`:server-name`, `:server-version`: what `hello` reports). Also `call-collab`, `collab-ops` and the readings `inbox-text`, `message-text`, `unread-text`.
- Streamable HTTP at `/mcp`, port 7392. Listens on 127.0.0.1 plus each `:hosts` / `--host` address, never all interfaces by default (`collab-server-hosts`).
- **No token by default (0.4.0):** no principal; the lane and host a caller states are taken as given; anyone who can reach the port can read and write. `:tokens` / `:token-file` / `--token-file` turn on `bearer-authenticator` (`TOKEN PRINCIPAL` lines: `read-token-file`, `ensure-token-file`, `token-file-error`). `GET /health` tells only the version.
- The Host / Origin guard (`middleware-cors`) is on in every mode: it admits loopback names, each listen address and each `:allow-hosts` / `--allow-host` name (e.g. `NAME.local`); anything else is 403.
- `call`: no token needed; the server from `--url`, `--state-dir`, `COLLAB_URL`, or the default state dir.
- `offers` / `needs` / `data`: known member names (`os`, `arch`, `repo`, …) become keyword keys; other names stay strings under `:extra`, never interned ([collab-mcp#8](https://github.com/egao1980/collab-mcp/issues/8)).
- Errors are tool errors that list the ops: `unknown-op`, `bad-arguments` (unknown argument names refused), or the collab-protocol condition name. Restarts become arguments: `next: true` on `reserve` and `task-take`.
- **Bids (0.8.0):** ops `task-call`, `task-bid`, `task-unbid`, `task-award`, `task-why`; limits on needs as JSON, `{"cores":{"at-least":8}}`. Older clients work unchanged. `serve --db` brings the file to schema 5, which 0.7.1 refuses.
- `gap {host}`: idle when every live lane on the host is `idle`, to time a restart.
- Command line `main`: `serve` (`--db FILE` for SQLite), `status`, `stop`, `call`; usage error 2.
- The server never runs a task; board messages are data.

---

## What is next

- `collab-mcp`: policy on writes (who may write which record).
- Task leases and expiry, needs matching in Datalog, write policy.
