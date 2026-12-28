# event-protocol (wave-1)

**Issues:** [#2](https://github.com/egao1980/cl-stack/issues/2) · [#13](https://github.com/egao1980/cl-stack/issues/13) · [#14](https://github.com/egao1980/cl-stack/issues/14)  
**Pinned versions (2026-12-26)** `event-protocol` **0.10.0**, `event-backend-libuv` **0.2.17**, `event-backend-libev` **0.2.9**, `event-backend-nio` **0.1.5**.
**Status:** the brief is locked. `#15`–`#17` are done: the libuv and libev backends, their OCI overlays and a clean-container smoke test. The `#18` conformance suite lives in this repo and runs in backend CI.

`event-protocol` is the event loop of the stack, and the loop is pluggable, in the way asyncio policies and the NIO `SelectorProvider` are. Applications get one async interface. Several native backends sit behind it.

Conventions are in [API.md](../API.md). How overlays ship is in [overlays.md](../overlays.md).

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **App-level async DX** | **Promises** (Blackbird-shaped) | HTTP and WS calls compose as in httpx. `attach`/`catcher`/`finally` map to conditions. Await-macros can come later as P2 sugar |
| **Protocol primitive** | Callbacks and cancel tokens | Backends stay thin. The facade wraps protocol operations in promises |
| **Default backend (A)** | **libuv** | **Windows is primary** (IOCP, the same as Node). It also runs on linux/darwin, and it matches how the OpenSSL overlay ships |
| **Second backend (B)** | **libev** | The Woo/Clack server stack uses it. **Unix-only** (libev has no Windows support) |
| **ABCL backend (C)** | **NIO `Selector`** | Native to the JVM, with no JNA/libuv. The repo is `event-backend-nio`. Pair it with `http-backend-java` |
| **Not wave-1 second** | iolib | Strong on Unix/epoll, weaker on Windows, and less to reuse from Woo. Revisit in P2 |
| **CFFI grovel** | Overlay build time | The grovel runs on the CI builder for each os/arch, and the `cffi-grovel-output` ships into `grovel-cache/`. Consumers need no C toolchain (incl. Windows). |
| **Loop affinity** | One loop per thread; operations go to the “current” loop | Another thread schedules work through a notifier/wake, which is backend-specific |
| **Selection DX** | An ASDF system plus a pin, or `*event-backend*` | The default pin loads A. Apps swap the backend with `asdf:load-system` and by binding the special variable (no plugin DSL) |

---

## Backend scorecard (#14)

Each backend is scored from **1** (poor) to **5** (excellent) against what cl-stack needs in wave-1.

| Criterion | libuv (+ cl-async lineage) | libev (+ Woo) | iolib |
|-----------|----------------------------|---------------|-------|
| Platform coverage (win+linux+darwin) | **5** (IOCP) | **3** (POSIX-only) | **2** (Unix-centric) |
| Overlay pain (ship `.so`/`.dylib`/`.dll` + grovel) | **4** | **4** (no win row) | **5** |
| Existing CL stack fit | **4** (cl-async, drivers, blackbird) | **5** (Woo = de-facto fast server) | **3** (Conserv/teepeedee2 niche) |
| Maintenance / liveliness | **3** (mature, slower churn) | **4** (Fukamachi ecosystem active) | **3** |
| Windows (primary) | **5** | **1** (unsupported) | **1** |
| Conformance surface (timers/IO/wake) | **5** | **4** | **3** |
| **Wave-1 role** | **Default (A)** | **Second (B)** | Stretch / not B |

**Woo coupling:** backend B does **not** require running Woo. We use libev (and optionally patterns from Woo’s ev bindings) so that a future Clack/Woo deploy shares the same native overlay. The async HTTP client (#31) targets `event-protocol`, not Woo’s accept loop.

**Implementation note:** prefer a thin `event-backend-libuv` / `event-backend-libev` that calls the C APIs through CFFI (or wraps the minimal subset of cl-async / lev). Do **not** pull the whole set of cl-async drivers into the protocol system.

**Repo layout (locked):** one GitHub project per layer. The backends are not colocated under `event-protocol`.

| Layer | Repo |
|-------|------|
| Protocol + shared conformance suite | [`egao1980/event-protocol`](https://github.com/egao1980/event-protocol) |
| Default backend A | [`egao1980/event-backend-libuv`](https://github.com/egao1980/event-backend-libuv) |
| Second backend B (Unix) | [`egao1980/event-backend-libev`](https://github.com/egao1980/event-backend-libev) |
| ABCL / JVM (C) | [`egao1980/event-backend-nio`](https://github.com/egao1980/event-backend-nio) |
| Optional thread pools (not on the protocol) | [`egao1980/cl-stack-executors`](https://github.com/egao1980/cl-stack-executors) |

---

## Async DX (#13)

### Chosen: promises

The facade returns **promises** (resolve / reject). A rejected promise signals or carries an `event-error` condition (see below).

```lisp
;; illustrative — final names in event-protocol / cl-stack/event
(event:run
  (lambda ()
    (bb:attach (event:sleep 0.1)
      (lambda (_)
        (bb:attach (http:get-async "https://example.com")
          (lambda (res) (print (http-protocol:response-status res))))))))
```

Blackbird (or a protocol-local promise type with the same shape) is the wave-1 pin for the composition macros (`alet*`, `catcher`, `finally`). Protocol code must not hard-depend on Blackbird internals. Only the facade may.

**Shipped (event-protocol 0.3.0, `event-protocol/promises`, nick `stack-event-promises`):**

| Python asyncio | Lisp |
|----------------|------|
| `asyncio.run(main())` | `(run-promise thunk &key backend timeout)` binds a fresh loop, awaits the result and closes the loop on every exit. An explicit backend takes precedence over a dynamic binding and the registered constructor. |
| `await aw` / `run_until_complete` | `(await promise &key timeout)` takes a Blackbird promise or a `(lambda (resolve reject))` starter. It returns the value(s) or re-signals the rejection, and stops the loop when PROMISE settles (pending idle work does not hold it) |
| `asyncio.gather(*aws)` | `(gather &rest promises)` returns a promise of the values in argument order. The first rejection wins |
| `wait_for` timeout | `await-timeout` (an `event-error`, `await-timeout-seconds`) |

The system also exports `defer-promise`, `sleep-promise`, `submit-promise` and `cancel-promise`.

### Cancel tokens and task groups (event-protocol 0.5.0, #32)

This is structured concurrency: a group of tasks that start together, finish together and can be canceled together. The models are Python `asyncio.TaskGroup` / `asyncio.timeout`, Java `StructuredTaskScope` and Node `AbortController`.

| Python / Node | Lisp |
|---------------|------|
| `AbortController` / `.abort(reason)` | `(make-cancel-token &key parent timeout)` / `(request-cancel tok reason)` (core `event-protocol`) |
| `signal.addEventListener("abort", f)` / `throwIfAborted()` | `(on-cancel tok f)` returns a registration, which `remove-on-cancel` removes / `(check-cancel tok)` |
| `AbortSignal.timeout` / `asyncio.timeout` | `:timeout` or `(cancel-after tok s)`. The reason is `event-timeout` (an `event-canceled`) |
| `async with TaskGroup() as tg` | `(with-task-group (g &key token timeout) …)` is sync and awaits / `(task-group fn …)` returns a promise, for nesting |
| `tg.create_task(coro)` | `(spawn-task g (lambda (tok) …))`. The task gets a child token and starts on the next tick, in spawn order |
| `ExceptionGroup` | `task-group-error` / `task-group-errors` (in failure order; a nested group is one entry) |

```lisp
(with-task-group (g :timeout 5)
  (spawn-task g (lambda (tok) (sleep-promise *event-loop* 1 :token tok)))
  (spawn-task g (lambda (tok) (declare (ignore tok)) (error "boom"))))
;; → TASK-GROUP-ERROR (boom); the sleeping child is canceled
```

- The first failure cancels the siblings. Failures in the same tick are all kept. A canceled child does not count as a failure.
- `defer-promise`, `sleep-promise`, `submit-promise` and `await` accept `:token`. There is also `link-cancel-token`, and `cancel-promise` takes a reason.
- From any thread (0.10.0, #53): `on-cancel`, `remove-on-cancel`, `check-cancel` and the readers. A worker blocked in a read registers its own way out and needs only the token. The function runs once, on the thread that cancels; on a token already canceled it runs at once on the registering thread. `remove-on-cancel` returns true when the function has not run and never will.
- `request-cancel` runs the callbacks on its caller's thread, so it belongs on the loop's: another thread calls `request-cancel-on-loop`.
- The group's states are a `defspec` in the repository (`event-protocol/spec`, #38): traces are replayed on the real `task-group`, and TLC checks every reachable state.
- Gold files: `event-protocol/tests/conformance/gold/` (recorded from Python 3.13 `asyncio.TaskGroup`). The shared conformance suite replays them on every backend.
- Next: io-protocol#28 (sockets take the token).

### Rejected alternatives

| Option | Why not for wave-1 app DX |
|--------|---------------------------|
| Raw callbacks only | Hard to compose for HTTP/WS. Still fine *inside* backends |
| await-macro / delimited continuations | Powerful, but fragile across implementations. Add as P2 sugar over promises |
| Green threads only (Bordeaux + block) | The wrong concurrency model for 10k sockets. Can coexist later |

---

## Protocol surface

`event-protocol` is a tiny ASDF system: generics, conditions and value types. It has almost no dependencies.

### Types

| Type | Role |
|------|------|
| `event-loop` | An opaque loop handle bound to a backend |
| `event-handle` | A registration you can cancel (timer, IO, idle, signal) |
| `event-backend` | A class. Backends specialize methods on it |

### Dynamics

| Symbol | Role |
|--------|------|
| `*event-backend*` | The current backend object (required when running) |
| `*event-loop*` | The current loop (bound inside `run`) |

### Generics (minimum)

```lisp
(defgeneric backend-name (backend))           ; "libuv" | "libev" | …
(defgeneric make-event-loop (backend &key))
(defgeneric run (backend loop &key stop-when-idle))
(defgeneric stop (backend loop))              ; any thread
(defgeneric close-event-loop (backend loop))  ; 0.2.2: pending handles canceled; idempotent. Any thread (0.11.0)
(defun event-loop-closed-p (loop))            ; 0.11.0: true from the start of the close

(defgeneric defer (backend loop function &key))           ; next tick
(defgeneric call-soon (backend loop function &key))       ; alias / alias policy
(defgeneric sleep* (backend loop seconds &key))           ; → promise in facade; handle at protocol
(defgeneric cancel (backend handle))

;; IO interest — gray-stream / fd based; exact FD type backend-defined
(defgeneric register-io (backend loop fd direction callback &key))
;; direction: :read | :write | :read-write

(defgeneric wake (backend loop))              ; kick the loop (no enqueue)
(defgeneric wake-call (backend loop function)) ; asyncio call_soon_threadsafe
(defgeneric submit (backend loop thunk &key callback error-callback executor))
;; THUNK off the loop thread. CALLBACK/ERROR-CALLBACK on LOOP via wake-call.
;; :executor = function of one thunk (hop-off runner), or NIL → backend default.
;; Protocol has no pool type. Backends typically plug in cl-stack-executors.
(defun event-loop-work-pending-p (loop))      ; 0.11.0: for a backend's idle check
```

### When `run` returns

With `:stop-when-idle t` (the default), `run` returns on `stop` or when the loop
is idle. With `nil`, only `stop` or a close ends it. A loop is idle when none of these are
left (0.9.0, [event-protocol#54](https://github.com/egao1980/event-protocol/issues/54)):

- a deferred function, a timer or an IO handle that is not canceled
- a queued `wake-call`
- a `submit` task: until its thunk has finished, normally or by an error, and
  its callback has run

| Case | What happens |
|------|--------------|
| The thunk signals an error | `:error-callback` gets it on the loop. Without one it is a warning on the worker thread. The task is done either way |
| A callback submits more work | That work counts too |
| `stop` with work outstanding | `run` returns without waiting. The thunk runs on, and its callback is kept for the next `run`. `close-event-loop` drops it |
| The thunk never returns | A default `run` goes on. This is intended; use `stop` |
| The `:executor` signals before it ran the task | The task was refused and is not waited for |

An `:executor` must run every task it takes. All three backends pass the same
conformance tests for this (`tests/conformance/idle.lisp`).

A facade (`cl-stack/event`, later) will wrap these with keywords and promises.
The names that have shipped are on `event-protocol`: `with-event-loop-var`, `sleep*`, `defer`, `cancel`.

```lisp
(event-protocol:with-event-loop-var (el) …)
(event-protocol:sleep* eb el 1.0)
(event-protocol:defer eb el #'fn)
(event-protocol:cancel eb handle)
```

### Conditions

| Condition | When |
|-----------|------|
| `event-error` | The base condition |
| `event-loop-error` | The loop crashed or is already running |
| `event-canceled` | A handle was canceled before it fired (optional restart: `ignore`) |
| `event-io-error` | A registration or fd failure |
| `unsupported-operation` | The backend is missing a method |

Restarts, where they are useful: `retry`, `abort-loop` and `use-value` (for sleep/defer results in tests).

### Threading rules

1. **Affinity:** callbacks run on the loop thread.
2. **Foreign threads** must use `wake-call` to enter the loop. Never touch libuv/libev handles from another thread. `submit` hops off the loop and back. Do not call `bt:make-thread` per task.
3. **No sibling pool protocol.** There is one generic function, `submit`. The protocol has **no BT / no pool type**. `:executor` is a function of one thunk, or `NIL` for the backend default. Shared thread pools live in [`cl-stack-executors`](https://github.com/egao1980/cl-stack-executors). Backends *may* use that library (the same relationship as `concurrent.futures` next to asyncio). They can also use a JVM `ExecutorService` or another runner. Do not specialize libuv `submit` onto `uv_queue_work` for blocking I/O (the ForkJoinPool.commonPool footgun). Do not share one process-global pool across loops.
4. **Stop and close** (0.11.0, [event-protocol#61](https://github.com/egao1980/event-protocol/issues/61)) work from any thread. `stop` wakes a blocked loop. `close-event-loop` ends a `run` on another thread and waits until that thread has freed the loop. In a callback it returns at once, no other callback runs, and `run` frees the loop. A close does not wait for `submit` thunks still running; their late results are dropped. A second `run` while one is going is `event-loop-error`.
5. A backend writes no code for this: it gives `signal-event-loop`, `break-event-loop`, `cancel-event-handles` and `release-event-loop`, and runs inside `with-event-loop-run`. The shared suite tests it (`close-stop.lisp`, `callbacks.lisp`).
6. Protocol tests may use a single-threaded model only for wave-1 conformance (#18).

---

## Backend selection DX

Loading a supported backend registers its constructor without opening a loop.
Libuv takes priority. Otherwise the first backend loaded supplies the default.
Use `*event-backend*` to override that choice for a dynamic scope.

```lisp
(asdf:load-system "event-protocol/promises")
(asdf:load-system "event-backend-libuv")
(stack-event-promises:run-promise
 (lambda ()
   (stack-event-promises:defer-promise event-protocol:*event-loop*
                                        (lambda () (+ 20 22)))))
;; => 42
```

Without a bound loop, `await` makes a temporary one for a starter or an
existing promise. It closes that loop even on timeout. If another loop owns
pending work, that loop must still run. A caller can manage a loop directly
when several operations need to share it.

```lisp
;; default pin — event-backend-libuv
(asdf:load-system "event-backend-libuv")
(let* ((eb (event-backend-libuv:make-libuv-backend))
       (el (event-protocol:make-event-loop eb)))
  (unwind-protect
       (event-protocol:with-event-backend (eb)
         (event-protocol:with-event-loop-var (el)
           …))
    ;; the maker owns the loop: an unclosed libuv loop keeps its kqueue/epoll fd
    (event-protocol:close-event-loop eb el)))

;; swap for conformance / Woo-adjacent deploy
(asdf:load-system "event-backend-libev")
(let ((eb (event-backend-libev:make-libev-backend)))
  …)
```

There is no central plugin registry. The metapackage (#21) may depend on the default backend only.

---

## Overlay plan (feeds #16 / #17)

| Backend | Native | GHCR | Matrix |
|---------|--------|------|--------|
| A libuv | `libuv` + grovel | `ghcr.io/egao1980/cl-systems/event-backend-libuv:<ver>` | linux/amd64+arm64, darwin/arm64, **windows/amd64** |
| B libev | `libev` + grovel | `ghcr.io/egao1980/cl-systems/event-backend-libev:<ver>` | linux/amd64+arm64, darwin/arm64 (**no Windows**) |

Each os/arch gets two overlays: `native-library` and `cffi-grovel-output` ([overlays.md](../overlays.md)). The grovel runs on the builder only. A checkout without `grovel-cache/` runs the grovel locally. Since 0.2.0 the library is an [`asdf-native`](https://github.com/egao1980/asdf-native) component, `(:native-library "uv" :versions ("1") :env "EVENT_PROTOCOL_NATIVE" :system t)` (libev: `"ev"`, `("4")`). It loads at ASDF load from `$EVENT_PROTOCOL_NATIVE`, the overlay's `native/`, `lib/<os>-<arch>/`, then the system library. Publish derives the native overlays from the component.

---

## Implementation order

1. `#15`: the `event-protocol` generics and conditions (no natives). **Done** (PR merged)
2. `#16`: the libuv backend, its overlay and a smoke test, in the repo `event-backend-libuv`
3. `#17`: the libev backend, its overlay and a smoke test, in the repo `event-backend-libev`
4. `#18`: a shared Rove suite in `event-protocol/conformance`. Backends set `*test-backend-maker*`

HTTP async (#31) and WSS (#35) **depend on** `#15`+`#16` at minimum.

---

## Out of scope (wave-1)

- The full cl-async driver set (DNS/HTTP/redis/…) inside the protocol
- await-macro / delimited continuations
- iolib as a shipped backend
- Multi-loop-per-process orchestration
