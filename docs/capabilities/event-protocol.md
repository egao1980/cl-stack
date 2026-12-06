# event-protocol (wave-1)

**Issues:** [#2](https://github.com/egao1980/cl-stack/issues/2) · [#13](https://github.com/egao1980/cl-stack/issues/13) · [#14](https://github.com/egao1980/cl-stack/issues/14)  
**Current (2026-12-06):** `event-protocol` **0.4.0**, `event-backend-libuv` **0.2.7**.  
**Status:** brief locked; `#15`–`#17` done (libuv/libev backends + OCI overlays + clean-container smoke); `#18` conformance lives in this repo + backend CI

Pluggable event loops (asyncio policies / NIO `SelectorProvider` shape). One app-level async DX; multiple native backends behind `event-protocol`.

Conventions: [API.md](../API.md). Overlay shipping: [overlays.md](../overlays.md).

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **App-level async DX** | **Promises** (Blackbird-shaped) | Compose HTTP/WS like httpx; `attach`/`catcher`/`finally` map to conditions; await-macros = P2 sugar later |
| **Protocol primitive** | Callbacks + cancel tokens | Backends stay thin; promises wrap protocol ops in the facade |
| **Default backend (A)** | **libuv** | **Windows is primary** (IOCP, same as Node); also linux/darwin; matches OpenSSL overlay story |
| **Second backend (B)** | **libev** | Woo/Clack server stack; **Unix-only** (libev has no Windows) |
| **ABCL backend (C)** | **NIO `Selector`** | JVM-native; no JNA/libuv. Repo: `event-backend-nio`. Pair with `http-backend-java` |
| **Not wave-1 second** | iolib | Unix/epoll-strong, weaker Windows + less Woo reuse; revisit P2 |
| **CFFI grovel** | Overlay build time | Grovel on CI/builder per os/arch; ship `cffi-grovel-output` → `grovel-cache/`. Consumers need no C toolchain (incl. Windows). |
| **Loop affinity** | One loop per thread; ops on “current” loop | Cross-thread schedule via notifier/wake (backend-specific) |
| **Selection DX** | ASDF system + pin / `*event-backend*` | Default pin loads A; apps swap with `asdf:load-system` + bind special (no plugin DSL) |

---

## Backend scorecard (#14)

Scores: **1** (poor) … **5** (excellent) for wave-1 cl-stack needs.

| Criterion | libuv (+ cl-async lineage) | libev (+ Woo) | iolib |
|-----------|----------------------------|---------------|-------|
| Platform coverage (win+linux+darwin) | **5** (IOCP) | **3** (POSIX-only) | **2** (Unix-centric) |
| Overlay pain (ship `.so`/`.dylib`/`.dll` + grovel) | **4** | **4** (no win row) | **5** |
| Existing CL stack fit | **4** (cl-async, drivers, blackbird) | **5** (Woo = de-facto fast server) | **3** (Conserv/teepeedee2 niche) |
| Maintenance / liveliness | **3** (mature, slower churn) | **4** (Fukamachi ecosystem active) | **3** |
| Windows (primary) | **5** | **1** (unsupported) | **1** |
| Conformance surface (timers/IO/wake) | **5** | **4** | **3** |
| **Wave-1 role** | **Default (A)** | **Second (B)** | Stretch / not B |

**Woo coupling:** Backend B does **not** require running Woo. We use libev (and optionally patterns from Woo’s ev bindings) so a future Clack/Woo deploy shares the same native overlay. HTTP client async (#31) targets `event-protocol`, not Woo’s accept loop.

**Implementation note:** Prefer thin `event-backend-libuv` / `event-backend-libev` that CFFI the C APIs (or wrap the minimal subset of cl-async / lev). Do **not** force the entire cl-async driver zoo into the protocol system.

**Repo layout (locked):** one GitHub project per layer — not colocated under `event-protocol`.

| Layer | Repo |
|-------|------|
| Protocol + shared conformance suite | [`egao1980/event-protocol`](https://github.com/egao1980/event-protocol) |
| Default backend A | [`egao1980/event-backend-libuv`](https://github.com/egao1980/event-backend-libuv) |
| Second backend B (Unix) | [`egao1980/event-backend-libev`](https://github.com/egao1980/event-backend-libev) |
| ABCL / JVM (C) | [`egao1980/event-backend-nio`](https://github.com/egao1980/event-backend-nio) |
| Optional BT pools (not on the protocol) | [`egao1980/cl-stack-executors`](https://github.com/egao1980/cl-stack-executors) |

---

## Async DX (#13)

### Chosen: promises

Facade returns **promises** (resolve / reject). Rejected promises signal or carry `event-error` conditions (see below).

```lisp
;; illustrative — final names in event-protocol / cl-stack/event
(event:run
  (lambda ()
    (bb:attach (event:sleep 0.1)
      (lambda (_)
        (bb:attach (http:get-async "https://example.com")
          (lambda (res) (print (http-protocol:response-status res))))))))
```

Blackbird (or a protocol-local promise type with the same shape) is the wave-1 pin for composition macros (`alet*`, `catcher`, `finally`). Protocol code must not hard-depend on Blackbird internals — only the facade.

**Shipped (event-protocol 0.3.0, `event-protocol/promises`, nick `stack-event-promises`):**

| Python asyncio | Lisp |
|----------------|------|
| `asyncio.run(main())` | `(run-promise thunk &key backend timeout)`: fresh loop on BACKEND (default `*event-backend*`), bound around THUNK, awaited, closed on every exit |
| `await aw` / `run_until_complete` | `(await promise &key timeout)`: a Blackbird promise or a `(lambda (resolve reject))` starter. It returns the value(s) or re-signals the rejection, and stops the loop when PROMISE settles (pending idle work does not hold it) |
| `asyncio.gather(*aws)` | `(gather &rest promises)`: promise of the values in argument order; the first rejection wins |
| `wait_for` timeout | `await-timeout` (an `event-error`, `await-timeout-seconds`) |

Also `defer-promise`, `sleep-promise`, `submit-promise`, `cancel-promise`.

### Cancel tokens and task groups (event-protocol 0.5.0, #32)

Structured concurrency. Models: Python `asyncio.TaskGroup` / `asyncio.timeout`, Java `StructuredTaskScope`, Node `AbortController`.

| Python / Node | Lisp |
|---------------|------|
| `AbortController` / `.abort(reason)` | `(make-cancel-token &key parent timeout)` / `(request-cancel tok reason)` (core `event-protocol`, no deps) |
| `signal.addEventListener("abort", f)` / `throwIfAborted()` | `(on-cancel tok f)` → registration, `remove-on-cancel` / `(check-cancel tok)` |
| `AbortSignal.timeout` / `asyncio.timeout` | `:timeout` or `(cancel-after tok s)`: reason `event-timeout` (an `event-canceled`) |
| `async with TaskGroup() as tg` | `(with-task-group (g &key token timeout) …)` (sync, awaits) / `(task-group fn …)` (promise, for nesting) |
| `tg.create_task(coro)` | `(spawn-task g (lambda (tok) …))`: child token, next tick, spawn order |
| `ExceptionGroup` | `task-group-error` / `task-group-errors` (failure order; a nested group is one entry) |

```lisp
(with-task-group (g :timeout 5)
  (spawn-task g (lambda (tok) (sleep-promise *event-loop* 1 :token tok)))
  (spawn-task g (lambda (tok) (declare (ignore tok)) (error "boom"))))
;; → TASK-GROUP-ERROR (boom); the sleeping child is canceled
```

- First failure cancels the siblings; failures in the same tick are all kept; a canceled child is no failure.
- `:token` on `defer-promise` / `sleep-promise` / `submit-promise` / `await`; `link-cancel-token`; `cancel-promise` takes a reason.
- Tokens are loop-confined: another thread cancels through `wake-call`.
- Gold: `event-protocol/tests/conformance/gold/` (Python 3.13 `asyncio.TaskGroup`), replayed by the shared conformance suite on every backend.
- Next: http-protocol#73, io-protocol#28 (requests and sockets take the token); event-protocol#38 (`defspec` model).

### Rejected alternatives

| Option | Why not for wave-1 app DX |
|--------|---------------------------|
| Raw callbacks only | Hostile for HTTP/WS composition; still OK *inside* backends |
| await-macro / delimited continuations | Powerful but impl-fragile; add as P2 sugar over promises |
| Green threads only (Bordeaux + block) | Wrong concurrency model for 10k sockets; can coexist later |

---

## Protocol surface

Tiny ASDF system `event-protocol`: generics, conditions, value types. Almost no deps.

### Types

| Type | Role |
|------|------|
| `event-loop` | Opaque loop handle bound to a backend |
| `event-handle` | Cancelable registration (timer, IO, idle, signal) |
| `event-backend` | Class; specialize methods |

### Dynamics

| Symbol | Role |
|--------|------|
| `*event-backend*` | Current backend object (required when running) |
| `*event-loop*` | Current loop (bound inside `run`) |

### Generics (minimum)

```lisp
(defgeneric backend-name (backend))           ; "libuv" | "libev" | …
(defgeneric make-event-loop (backend &key))
(defgeneric run (backend loop &key stop-when-idle))
(defgeneric stop (backend loop))
(defgeneric close-event-loop (backend loop))  ; 0.2.2: release natives after RUN; pending handles canceled; idempotent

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
```

Facade (`cl-stack/event` later) wraps these with keywords + promises.
**Shipped names** are on `event-protocol`: `with-event-loop-var`, `sleep*`, `defer`, `cancel`.

```lisp
(event-protocol:with-event-loop-var (el) …)
(event-protocol:sleep* eb el 1.0)
(event-protocol:defer eb el #'fn)
(event-protocol:cancel eb handle)
```

### Conditions

| Condition | When |
|-----------|------|
| `event-error` | Base |
| `event-loop-error` | Loop crashed / already running |
| `event-canceled` | Handle canceled before fire (optional restart: `ignore`) |
| `event-io-error` | Registration / fd failure |
| `unsupported-operation` | Backend missing a method |

Restarts (where useful): `retry`, `abort-loop`, `use-value` (for sleep/defer results in tests).

### Threading rules

1. **Affinity:** callbacks run on the loop thread.
2. **Foreign threads** must use `wake-call` to enter the loop (never touch libuv/libev handles off-thread). `submit` hops off + back; do not `bt:make-thread` per task.
3. **No sibling pool protocol.** One GF (`submit`). Protocol has **no BT / no pool type**. `:executor` is a function of one thunk (or `NIL` → backend default). Shared BT pools live in [`cl-stack-executors`](https://github.com/egao1980/cl-stack-executors) — backends *may* use that library (same relationship as `concurrent.futures` next to asyncio). They can also use a JVM `ExecutorService` or another runner. Do not specialize libuv `submit` onto `uv_queue_work` for blocking I/O (ForkJoinPool.commonPool footgun). Do not share one process-global pool across loops.
4. Protocol tests may use a single-threaded model only for wave-1 conformance (#18).

---

## Backend selection DX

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

No central plugin registry. Metapackage (#21) may depend on the default backend only.

---

## Overlay plan (feeds #16 / #17)

| Backend | Native | GHCR | Matrix |
|---------|--------|------|--------|
| A libuv | `libuv` + grovel | `ghcr.io/egao1980/cl-systems/event-backend-libuv:<ver>` | linux/amd64+arm64, darwin/arm64, **windows/amd64** |
| B libev | `libev` + grovel | `ghcr.io/egao1980/cl-systems/event-backend-libev:<ver>` | linux/amd64+arm64, darwin/arm64 (**no Windows**) |

Overlays per os/arch: `native-library` + `cffi-grovel-output` ([overlays.md](../overlays.md)). Grovel runs on the builder only; a checkout without `grovel-cache/` runs the grovel locally. Since 0.2.0 the library is an [`asdf-native`](https://github.com/egao1980/asdf-native) component, `(:native-library "uv" :versions ("1") :env "EVENT_PROTOCOL_NATIVE" :system t)` (libev: `"ev"`, `("4")`). It loads at ASDF load from `$EVENT_PROTOCOL_NATIVE`, the overlay's `native/`, `lib/<os>-<arch>/`, then the system library. Publish derives the native overlays from the component.

---

## Implementation order

1. `#15` — `event-protocol` generics + conditions (no natives) — **Done** (PR merged)
2. `#16` — libuv backend + overlay + smoke → repo `event-backend-libuv`
3. `#17` — libev backend + overlay + smoke → repo `event-backend-libev`
4. `#18` — shared Rove suite in `event-protocol/conformance`; backends set `*test-backend-maker*`

HTTP async (#31) and WSS (#35) **depend on** `#15`+`#16` at minimum.

---

## Out of scope (wave-1)

- Full cl-async driver set (DNS/HTTP/redis/…) inside protocol
- await-macro / delimited continuations
- iolib as a shipped backend
- Multi-loop-per-process orchestration
