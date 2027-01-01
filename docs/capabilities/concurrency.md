# Concurrency

**Issues:** [#95](https://github.com/egao1980/cl-stack/issues/95) (bt2 import) · epic [#882](https://github.com/egao1980/cl-stack/issues/882) · [#883](https://github.com/egao1980/cl-stack/issues/883) (concurrency-protocol)  
**Current (2027-01-01):** `concurrency-protocol` **0.5.0** (demos: `cl-stack-demos/harness/concurrency/`, and `harness/wasm-threads/fibers/` for the fiber kernel); `cl-stack-executors` **0.2.0** adds futures, `pmap`, `wait-all` and `as-completed`.

First-party code uses **concurrency-protocol** for threads, locks, semaphores and condition variables, and **atomic-protocol** for atomics and CAS. Both are written per Lisp. Bordeaux-Threads stays an import for third-party code that needs it.

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| Threads, locks, semaphores, condition variables | **[concurrency-protocol](https://github.com/egao1980/concurrency-protocol)** (package `concurrency-protocol`, nickname `stack-concurrency`) |
| Atomics, CAS, memory barriers | [**atomic-protocol**](#atomics-atomic-protocol). concurrency-protocol may depend on it and does not re-export it. |
| Implementation | Written directly per Lisp: SBCL, CCL, ECL, ABCL, Miser. Every other Lisp signals `unsupported-implementation`. No bordeaux-threads wrapper, no interim bt backend. |
| bordeaux-threads | Stays an import (`v0.9.4`, bt2 API) for third-party code. First-party code migrates to concurrency-protocol (epic #882). No new first-party `bt2:` uses. |
| Exit hooks, Ctrl-C, signals | process-protocol. Deadlines and `io-timeout`: io-protocol. |
| Non-goal | lparallel bakeoff, actor runtime, thread pools (see cl-stack-executors) |

---

## concurrency-protocol

**Repo:** [egao1980/concurrency-protocol](https://github.com/egao1980/concurrency-protocol) · **Status:** 0.5.0

```lisp
(defvar *lock* (stack-concurrency:make-lock :name "jobs"))
(defvar *jobs* (stack-concurrency:make-condition-variable))

(stack-concurrency:make-thread
 (lambda () (stack-concurrency:with-lock (*lock* :timeout 5) …))
 :name "worker" :initial-bindings `((*standard-output* . ,*standard-output*)))
(stack-concurrency:join-thread thread :timeout 10)   ; → the function's values
```

### API

| Area | Operators |
|------|-----------|
| implementation | `(concurrency-implementation)` → `:sbcl` `:ccl` `:ecl` `:abcl` `:miser` · `(concurrency-features)` → a plist of `:locks`, `:semaphores`, `:condition-variables` and `:joins`, each `:native` (the Lisp's own object) or `:tokens` (this library's grant tokens) |
| threads | `thread` (type) · `threadp` · `(make-thread function &key name initial-bindings)` (starts it; `function` is a function or symbol, `name` a string) · `(join-thread thread &key timeout)` → all values the function returned, every time it is called, from any number of threads · `thread-name` (a string) · `current-thread` (one object per thread, also for threads not made here; inside a new thread it is `eq` to what `make-thread` returned) · `all-threads` (live threads) · `thread-alive-p` (false once `join-thread` has returned) · `(interrupt-thread thread function)` → `thread`, or NIL when it is not alive · `thread-yield` · `destroy-thread` (unwinds: `unwind-protect` cleanups run) |
| special bindings | New threads see global values, not the parent's dynamic bindings. `*default-special-bindings*` and `:initial-bindings` are alists `(symbol . value)` (values, not forms), bound in the new thread; `:initial-bindings` win. The defaults are read when `make-thread` is called. |
| locks | `lock`, `recursive-lock` (a subtype of `lock`) · `lockp` · `recursive-lock-p` · `(make-lock &key name)` · `(make-recursive-lock &key name)` · `lock-name` · `(acquire-lock lock &key (wait t) timeout)` → T, or NIL when `:wait nil` or `:timeout` ran out (`:timeout 0` does not wait) · `release-lock` · `(with-lock (lock &key timeout) &body body)` → body's values; releases on any exit. A recursive lock is released as many times as it was taken. |
| semaphores | `semaphore` · `semaphorep` · `(make-semaphore &key name (count 0))` · `semaphore-name` · `semaphore-count` · `(signal-semaphore semaphore &key (count 1))` · `(wait-on-semaphore semaphore &key timeout)` → T, or NIL on timeout |
| condition variables | `condition-variable` · `condition-variable-p` · `(make-condition-variable &key name)` · `condition-variable-name` · `(condition-wait cv lock &key timeout)` → T when woken (spurious wake-ups allowed), NIL on timeout; the lock is held again in both cases · `condition-notify` (wakes at least one waiter) · `condition-broadcast` (wakes all). Notify and broadcast do not need the lock. |
| weak hash tables | `(make-weak-hash-table &key (weakness :value) test)` → a CL hash table, used with `gethash`, `maphash` and the rest. An entry goes at some collection after nothing else references its value (`:value`; test `eq`, `eql` (default), `equal`, `equalp`) or its key (`:key`; test `eq` only). An entry whose key references its value, or the other way round, may stay. The table has no lock: threads that share it need one. ABCL 1.9.3: `remhash` on a weak-value table removes the entry and returns NIL. |
| stack exhaustion | `(call-with-stack-guard function)` (0.4.0) → all values of `function`. A stack overflow inside reaches the caller's handlers as a `storage-condition` and the thread stays usable. Needed on ABCL 1.9.3 ([armedbear/abcl#807](https://github.com/armedbear/abcl/issues/807)); a plain call on SBCL, CCL and Miser |

Timeouts are non-negative reals in seconds, NIL = no limit. Anything else is a `type-error`, as are a negative or fractional semaphore count, a signal count below 1, a non-function to `make-thread`, a non-string name, and a weak table with an unknown `:weakness` or an unsupported `:test`.

### Conditions and restarts

| Condition | Parent | When | Restarts |
|-----------|--------|------|----------|
| `concurrency-error` | `error` | root | — |
| `unsupported-implementation` (`operation`, `implementation`) | `concurrency-error` | any operator on a Lisp with no implementation | — |
| `concurrency-timeout` (`seconds`, as given) | `concurrency-error` | root of the signalling timeouts | — |
| `join-timeout` (`thread`) | `concurrency-timeout` | `join-thread :timeout` ran out; the thread keeps running | `retry` (wait again, same timeout), `use-value` (`join-thread` returns it) |
| `thread-failed` (`thread`, `cause`) | `concurrency-error` | `join-thread` on a thread that did not return: `cause` is the unhandled error object itself (`eq`), or NIL when the thread was destroyed. Every later join signals again. | `use-value` |
| `lock-error` (`lock`) | `concurrency-error` | root of the lock conditions | — |
| `lock-timeout` | `concurrency-timeout`, `lock-error` | `with-lock :timeout` ran out; the body did not run | `retry`, `use-value` (`with-lock` returns it) |
| `lock-not-owned` | `lock-error` | `release-lock` or `condition-wait` on a lock this thread does not hold | — |
| `lock-already-owned` | `lock-error` | `acquire-lock` / `with-lock` on a non-recursive lock this thread holds | — |

`retry` is exported from `concurrency-protocol`; `use-value` is the CLHS one. `acquire-lock`, `wait-on-semaphore` and `condition-wait` return NIL on timeout and signal nothing: polling with a timeout is normal use there.

An unhandled `error` in a thread ends that thread and is kept for `join-thread`. Warnings and other signals pass through.

### The fiber kernel (images with no native threads)

**Issue:** [concurrency-protocol#20](https://github.com/egao1980/concurrency-protocol/issues/20) · research: [wasm-threads.md](wasm-threads.md)

On Miser's single-threaded WebAssembly VM no thread can be made. There a *thread* of this library is a Miser fiber, and every wait parks the fiber, so locks, semaphores, condition variables and joins keep their meaning, and with them futures (`cl-stack-executors`) and promises (`event-protocol/promises`). The **host** is the stack that is not such a thread: the function that JavaScript calls, a REPL, a test run.

```lisp
;; what JavaScript calls for each message and each timer
(defun on-message (text)
  (deliver text)                       ; signals a semaphore, settles a future, makes a thread
  (multiple-value-bind (status seconds) (stack-concurrency:run-scheduler :time-limit 0.01)
    (ecase status
      (:runnable "0")                  ; more to run: call again after other messages
      (:waiting  (format nil "~,3F" seconds)) ; call again in SECONDS (setTimeout)
      ((:parked :idle :native) ""))))  ; only a message can go on / no thread left / no host needed
```

| API | |
|--|--|
| `(run-scheduler &key time-limit)` → status, seconds | Runs runnable threads, each until it parks, yields or ends, until none is runnable or `time-limit` seconds are over (checked between switches; 0 still makes one switch). Call it from the host only. |
| `(scheduler-status)` → status, seconds | The same two values, running nothing. Any caller. |
| `(thread-sleep seconds)` → NIL | `cl:sleep` on native threads. In a fiber it parks; `cl:sleep` there stops the whole image. |
| `(concurrency-kernel)` → `:threads` / `:fibers` | The kernel in use. |
| `(select-concurrency-kernel kernel)` → the kernel in use | `:automatic` (default), `:threads` or `:fibers`. |

**Status:** `:runnable` (a thread can run now), `:waiting` with the seconds (a positive real) to the next deadline, `:parked` (threads are left, and only the host can wake one), `:idle` (no thread is left), `:native` (threads run by themselves; nothing to drive). The second value is NIL except with `:waiting`. An elapsed deadline counts as runnable.

**Which kernel.** `:automatic` is decided in the running process, at the first operation that needs to know, and again when a saved world starts: worlds are saved by the native VM and run on both WebAssembly VMs, so neither a feature at load nor a value in the saved world can tell. Rule: `:threads`, except on a WebAssembly VM (`machine-type`) that cannot make a thread, which is tried once. A native image that fails to make a thread gets that error; it never turns into fibers. An explicit choice stays, also in a saved world. Objects made before the choice, at load for example, work under either kernel.

`concurrency-features` has six more keys:

| Key | `:threads` | `:fibers` | Meaning |
|--|--|--|--|
| `:kernel` | `:threads` | `:fibers` | |
| `:parallelism` | T | NIL | two threads can run at once |
| `:preemption` | T | NIL | a thread that computes can be stopped for another one |
| `:interrupts` | `:any-time` | `:at-switch` | when `interrupt-thread` and `destroy-thread` act |
| `:host-bindings` | `:hidden` | `:visible` | what a new thread sees of the host's dynamic bindings |
| `:unhandled-signal` | `:returns` | `:fails` | `(signal <error>)` in a thread with no handler |

`:locks` and `:semaphores` are `:fibers` there.

**Rules of the fiber kernel**

- `make-thread`, `signal-semaphore`, `condition-notify`, `release-lock` and the other waking operations never switch. Switches happen in waits, `thread-sleep` and `thread-yield`, and when a thread ends. Threads run first come, first served; one that yields goes to the end. Deadlines are looked at before each switch, so they pass while others yield.
- A wait on the host runs the other threads until it can end. With no runnable thread it sleeps to the next deadline, its own or a thread's (on a worker this holds the worker). With neither, nothing in the image can end it: `unwakeable-wait`.
- A wait in a thread is never an error: a later message may end it. Threads that deadlock with each other show as `:parked`.
- An interrupt for a parked thread makes it runnable and runs in it before its wait goes on; for the host, when the host runs again (in a wait, or before `run-scheduler` returns); for the calling thread, at once. A destroyed thread that never started never runs.
- An error in a thread is kept for `join-thread`. It does not reach `run-scheduler`.
- A fiber that the program itself makes and resumes inside a thread (a generator) may use free locks and permits. Where it would have to park it gets `cannot-park`: Miser can only return it to the scheduler, not to the fiber that resumed it.
- The kernel belongs to the one native thread of the image.

**Not honoured, and said so**

- *Preemption.* A thread that computes holds the image; `thread-yield` in the loop is the way to share. `interrupt-thread`, `destroy-thread` and the `:time-limit` cannot reach it meanwhile.
- *The host's dynamic bindings are visible* in threads that run while the host waits: a Miser fiber runs on top of them. Between two threads nothing leaks. Code that must not see them runs its program in a thread, with only `run-scheduler` on the host.
- *`(signal <error>)` with no handler* fails the thread (`thread-failed` with the cause), because Miser catches it at the bottom of every fiber. Handled signals, warnings and other conditions are as everywhere.

| Condition | Parent | When | Restarts |
|--|--|--|--|
| `unwakeable-wait` (`object`) | `concurrency-error` | A host wait that nothing in the image can end. `object` is the lock, semaphore, condition variable or thread. The waiter is gone from its queue, and `condition-wait` holds the lock again. | `retry` (look again, for a handler that woke something) |
| `cannot-park` (`object`) | `concurrency-error` | See above. `object` as above, or the thread for `thread-sleep` and `thread-yield` | — |
| `scheduler-busy` | `concurrency-error` | `run-scheduler` called from a thread | — |
| `kernel-not-available` (`kernel`, `reason`) | `concurrency-error` | `select-concurrency-kernel`: `:unsupported` (this Lisp or this VM cannot), `:threads-alive` (a change while threads are alive) | — |

**Why so**

| Decision | Reason |
|--|--|
| The scheduler lives here, the host drives it | The kernel knows who is runnable and when; only the host knows about messages and timers. One call returns all a host needs, so the facade (#1478), an event backend (#1500) and a test drive it alike. |
| The hook exists on every kernel | The same host code runs on the VM with threads and on SBCL, and gets `:native`. |
| Choice at run time, not by a feature | One world runs on both VMs. |
| Not "when `make-thread` fails" | A lock may be held by then, and a native process at its thread limit would change its semantics in silence. |
| A time limit | A worker has to return to JavaScript to get messages. |
| A host wait signals only when nothing can end it | The host cannot be parked: the call from JavaScript has to return. Tests and a REPL can still join threads. |

### Tests

- `concurrency-protocol/conformance`: the behaviour cases, portable (no reader conditionals), reusable by any later implementation: `(rove:run "concurrency-protocol/conformance")`. Mutual exclusion under 8 threads (plain, recursive, acquire/release, with timeout), semaphore counts and bounding, condition-variable wake-ups and a bounded queue, join values, errors and timeouts with their restarts, interrupt delivery into running and sleeping threads, destroy with cleanup, special bindings.
- `concurrency-protocol/tests`: implementation keyword, condition tree, reports. Its test-op runs both.

### Out of scope

`without-interrupts` / `with-interrupts`, timers, thread priorities, thread pools (cl-stack-executors), LispWorks and Allegro.

---

## bordeaux-threads (import)

`cl-stack-systems/imports/bordeaux-threads` (`v0.9.4`, plus `global-vars` and `trivial-garbage`) stays for third-party systems that depend on it. New first-party code does not use it.

---

## Atomics (atomic-protocol)

**Repo:** [egao1980/atomic-protocol](https://github.com/egao1980/atomic-protocol) · **Status:** 0.2.0 · tracking [#748](https://github.com/egao1980/cl-stack/issues/748)

Portable atomic operations with a real implementation per Lisp, ABCL included. It replaces the third-party `atomics` library (no ABCL) in first-party code.

```lisp
(defvar *queue* (stack-atomic:make-atomic-reference :value '()))
(stack-atomic:atomic-push item *queue*)          ; any thread, finalizers too
(stack-atomic:atomic-pop-all *queue*)            ; → the whole list, newest first
```

| API (package `atomic-protocol`, nickname `stack-atomic`) | |
|--|--|
| `make-atomic-reference` · `atomic-reference-value` (setf) · `-compare-and-set` (`eq`) · `-swap` · `-update` | any object |
| `atomic-push` · `atomic-pop` · `atomic-pop-all` | lock-free stack on a reference |
| `make-atomic-integer` · `atomic-integer-value` (setf) · `-incf` · `-decf` · `-compare-and-set` · `-swap` | signed 64-bit, wraps on every Lisp |
| `make-atomic-flag` · `atomic-flag-test-and-set` · `atomic-flag-clear` · `atomic-flag-value` | boolean |
| `(cas place old new)` · `atomic-place-supported-p` | car, cdr, svref, symbol-value / special variables, struct slots, where the Lisp has native CAS; `unsupported-place` otherwise |
| `atomic-implementation` | `:sbcl` `:ccl` `:ecl` `:abcl` (lock-free) or `:locks` |
| `(memory-barrier &optional (kind :full))` | Order memory accesses on the calling thread. Returns one value, `nil`. |

### Memory barriers

Use `stack-atomic:memory-barrier` as a function. A `:write` barrier orders earlier writes before later writes. A `:read` barrier orders earlier reads before later reads. A `:full` barrier orders both reads and writes across the call. Omitting the argument requests a full barrier. A Lisp may provide a stronger fence.

For example, write the payload, issue a write barrier, then publish an atomic flag. After observing the flag, a reader issues a read barrier before reading the payload. A barrier alone neither makes a compound operation atomic nor waits for another thread.

The kind may be computed at runtime. Any other value, including explicit `nil`, signals `type-error` with the offending datum. There are no additional restarts. SBCL, CCL, ECL, ABCL and the lock fallback share this contract.

| Lisp | Backed by | `cas` places |
|------|-----------|--------------|
| SBCL | `sb-ext:compare-and-swap`, `sb-ext:atomic-incf` on a word | all five |
| CCL | `ccl::conditional-store`, `%rplaca-conditional` | all five |
| ECL | `mp:compare-and-swap` | all five |
| ABCL | `java.util.concurrent.atomic.AtomicReference` / `AtomicLong` (~90 ns read, ~170 ns CAS through `jcall`) | none |
| other | one bordeaux-threads lock per object | none |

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

The bridge to promises is a secondary system, `cl-stack-executors/promises` (package `cl-stack-executors/promises`). That way the core depends only on `concurrency-protocol` and `atomic-protocol` (on `bordeaux-threads` before 0.3.0):

```lisp
(future-promise future loop &key (backend event-protocol:*event-backend*))
                                            ; Blackbird promise, settled on LOOP via WAKE-CALL
(submit-promise executor loop thunk &key backend)
                                            ; (future-promise (executor-submit executor thunk) loop)
```

`event-protocol/promises:submit-promise` (loop thunk &key executor) stays as it is. `(executor-runner pool)` still plugs a pool into it.

### Blocking sections

**Issue:** [cl-stack-executors#4](https://github.com/egao1980/cl-stack-executors/issues/4) · since 0.3.0

A task that waits for other tasks of its own pool holds a worker meanwhile. Nested deeper than the pool has workers, a fixed pool deadlocks. With `:max-workers` above `:workers`, the pool starts another thread for a queued task while a worker is blocked.

```lisp
(make-thread-pool :workers 4 :max-workers 32 :keep-alive 60)
(call-blocking thunk)                       ; THUNK waits; → its values
(with-blocking-section (&body body))        ; the same, as a macro
(thread-pool-stats pool)                    ; → (:threads n :idle n :blocked n :queued n :peak n)
```

**Rule: when to use a section**

- Use one around a wait that ends only when another task of the same pool has run: a queue, a promise, a latch or a condition variable that another task feeds.
- Not needed on futures: `future-value`, `future-condition`, `pmap`, `wait-all` and `as-completed` are sections already.
- Not for computing. That is work, and `:workers` limits it on purpose.
- Optional for slow I/O: it keeps `:workers` tasks running meanwhile and costs threads.
- Hold no lock in a section that the other tasks need. More threads don't help there.

**What holds**

- At most `:workers` tasks run side by side, blocked ones aside. Right after a section ends there can be one more until a task finishes.
- `:max-workers` counts every thread, blocked ones too. Threads beyond `:workers` leave after `:keep-alive` idle seconds.
- At the cap `thread-pool-saturated` is signalled: on entry to a section that would leave queued tasks with every thread blocked, and by `executor-submit` when every thread is blocked already. `continue` waits, or queues, all the same.
- The default is `:max-workers` = `:workers`: a fixed pool as before, nothing is signalled.
- Nested sections count once, any exit ends the section, and outside a pool thread `call-blocking` is `funcall`.

### Conditions and restarts

| Condition | Parent | When | Restarts |
|-----------|--------|------|----------|
| `thread-pool-saturated` | `executor-error` | A section or a submit at the cap of a growing pool | `continue` |
| task's own condition | its own class | `future-value` is called on a failed future. The **same object** (`eq`) is re-signalled with `error`. | `use-value` |
| `future-timeout` (`future`, `seconds`) | `executor-error` | `future-value`, `future-condition` or `as-completed` ran out of time | `keep-waiting` (&optional seconds; NIL means no limit), `give-up` (returns NIL), `use-value` |
| `future-cancelled` (`future`) | `executor-error` | Waiting on a cancelled future | `use-value` |
| `executor-shutdown-error` | `executor-error` | Submit after shutdown (as now) | — |

`wait-all` never signals on timeout. It returns what is done, like Python `wait`.

### Locked decisions

- `future` is a plain class guarded by a lock. Its state is an atomic reference, so reading a finished future takes no lock.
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
