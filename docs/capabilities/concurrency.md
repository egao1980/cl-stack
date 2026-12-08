# Concurrency (bordeaux-threads / bt2)

**Issues:** [#95](https://github.com/egao1980/cl-stack/issues/95)  
**Current (2026-12-06):** `cl-stack-executors` **0.2.0** adds futures, `pmap`, `wait-all` and `as-completed`.  
**Status:** pin **locked** at Bordeaux-Threads **v0.9.4** (bt2 API)

Bordeaux-Threads is the default portable threads library for the stack. Actor frameworks and lparallel may come later as options.

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| Default | **[bordeaux-threads](https://github.com/sionescu/bordeaux-threads)** `v0.9.4`, published to OCI as `0.9.4` |
| API | **bt2** (`bordeaux-threads:make-thread`, locks, condition variables, atomics where provided) |
| Transitives | `global-vars`, `trivial-garbage`, `alexandria`, `trivial-features` (all on GHCR) |
| Non-goal | lparallel bakeoff, actor runtime |

---

## DX

```lisp
(cl-repo:load-system "bordeaux-threads" :version "0.9.4")
(bt2:make-thread (lambda () …) :name "worker")
```

The package nickname and the API are the upstream **bt2** surface that 0.9.x ships.

The import lives in `cl-stack-systems/imports/bordeaux-threads` (plus `global-vars` and `trivial-garbage`).

---

## Futures and pmap (cl-stack-executors)

**Issue:** [cl-stack-executors#2](https://github.com/egao1980/cl-stack-executors/issues/2) · epic [#587](https://github.com/egao1980/cl-stack/issues/587)  
**Status:** contract

### Gap

`executor-submit` runs a thunk and returns nothing to wait on. Python `concurrent.futures`, Java `CompletableFuture` and JS `Promise.all` all give a handle with the result, the error, a timeout and cancel.

### API (package `cl-stack-executors`)

```lisp
(executor-submit executor thunk)            ; → future (callers may ignore it)
(executor-shutdown executor &key (wait t) cancel-futures)

(future-p x)
(future-value future &key timeout)          ; → thunk's values; re-signals its error
(future-condition future &key timeout)      ; → the stored condition or NIL
(future-done-p future)                      ; done, failed or cancelled
(future-cancelled-p future)
(future-state future)                       ; :pending :running :done :failed :cancelled
(future-cancel future)                      ; → T only when it was still :pending
(future-add-done-callback future function)  ; (funcall function future), once

(pmap executor function list &key timeout)  ; executor.map → list, input order
(wait-all futures &key timeout (return-when :all-completed))
                                            ; → (values done not-done)
                                            ; :first-completed / :first-exception too
(as-completed function futures &key timeout); FUNCTION on each future as it finishes
```

The bridge to promises is a secondary system, `cl-stack-executors/promises` (package `cl-stack-executors/promises`). That way the core depends only on `bordeaux-threads`:

```lisp
(future-promise future loop &key (backend event-protocol:*event-backend*))
                                            ; Blackbird promise, settled on LOOP via WAKE-CALL
(submit-promise executor loop thunk &key backend)
                                            ; (future-promise (executor-submit executor thunk) loop)
```

`event-protocol/promises:submit-promise` (loop thunk &key executor) stays as it is. `(executor-runner pool)` still plugs a pool into it.

### Conditions and restarts

| Condition | Parent | When | Restarts |
|-----------|--------|------|----------|
| task's own condition | its own class | `future-value` is called on a failed future. The **same object** (`eq`) is re-signalled with `error`. | `use-value` |
| `future-timeout` (`future`, `seconds`) | `executor-error` | `future-value`, `future-condition` or `as-completed` ran out of time | `keep-waiting` (&optional seconds; NIL means no limit), `give-up` (returns NIL), `use-value` |
| `future-cancelled` (`future`) | `executor-error` | Waiting on a cancelled future | `use-value` |
| `executor-shutdown-error` | `executor-error` | Submit after shutdown (as now) | — |

`wait-all` never signals on timeout. It returns what is done, like Python `wait`.

### Locked decisions

- `future` is a plain class guarded by a BT lock and a condition variable. The core system gets no new dependencies.
- Only `error` is caught and stored. Warnings and other signals pass through. The pool worker no longer `warn`s: the error lives in the future.
- `inline-executor` stores errors in the future too, so it returns a done or failed future. The error no longer escapes from `executor-submit`.
- Cancel works only before start. A running task is never interrupted: `future-cancel` returns NIL and the task finishes normally.
- `executor-shutdown` drains queued tasks by default, as Python does. `:cancel-futures t` cancels the queued ones, and running ones finish. Today's pool drops the queue on shutdown. This change fixes that.
- `pmap`: on the first failing item (in input order) it cancels the futures that have not started, then re-signals.
- `as-completed`: each future is visited once (duplicates are dropped). Completion order is not part of the contract.
- Done callbacks run on the thread that finishes the future, or right away when the future is already done. An error in a callback is `warn`ed and ignored.

### Out of scope

Interrupting running tasks, process pools, `CompletableFuture` chaining (`then`/`compose`: use Blackbird via the bridge), priorities, bounded queues.

### Parity

- `tests/parity/gen_futures_gold.py` runs the scenarios on Python `ThreadPoolExecutor` (stdlib only, `uv run`) and writes `tests/parity/futures-gold.sexp`.
- Scenarios: value, error identity, timeout then keep waiting, cancel pending / running / done, `map` order, `map` error cancels the rest, `as_completed` sets and timeout, `wait` modes, shutdown drain / cancel / submit-after, done callbacks.
- The gold file holds outcomes and sets only, never orders. Tests synchronise with latches. Short timeouts appear only in the timeout scenarios.
