# cl-stack-web-worker: the facade for an app that runs as a Lisp image in a web worker

**Issues:** [#1478](https://github.com/egao1980/cl-stack/issues/1478) (design). Study: [wasm-pwa.md](wasm-pwa.md).
**Status:** **published**. [`egao1980/cl-stack-web-worker`](https://github.com/egao1980/cl-stack-web-worker) OCI **0.4.2**, package `cl-stack-web-worker`, nickname `stack-web-worker`. Demo: [cl-stack-demos `harness/web-worker-app/`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/web-worker-app). Tested on SBCL, CCL and ABCL against the loopback bridge, and in a browser on Miser by the demo ([#1505](https://github.com/egao1980/cl-stack/issues/1505)): 0.9 MB to download, first answer after about 140 ms, 24 MiB of WebAssembly memory, 0.4 ms for a call.

A Common Lisp application with a web UI, packed as a PWA: every backend call of the page goes to a web worker that runs the Lisp image in WebAssembly. The application depends on `cl-stack-web-worker` and gets the protocols such a program needs, each with a backend that works there. It is the counterpart of [`cl-stack-http`](http-protocol.md) and [`cl-stack-cli`](cl-stack-cli.md): library systems depend on protocols only, and the facade is the place that names backends.

The one VM-specific piece is the bridge backend, [`js-bridge-backend-miser`](js-bridge.md#js-bridge-backend-miser): a dependency on Miser only (`:feature :miser`), and `ensure-backends` sets its bridge there. ECL is the backup. On any other Lisp the facade loads and runs against the loopback bridge, which is how it is tested.

Conventions: [API.md](../API.md).

---

## What it names

| Concern | Protocol | Backend in a worker | Notes |
|---|---|---|---|
| Calls between page and Lisp, Lisp and JavaScript | [`js-bridge-protocol`](js-bridge.md) | `js-bridge-backend-miser` on Miser; the loopback bridge elsewhere | the facade wraps the entry |
| Event loop, timers | [`event-protocol`](event-protocol.md) | `worker-event-backend`, in the facade | the worker's own loop is the loop |
| Threads, locks | [`concurrency-protocol`](concurrency.md) | the Lisp's own | locks work; there are no threads (below) |
| Configuration | [`cl-stack-config`](config.md) | the app's file, then the page | file < page < explicit |
| Logging | [`log-protocol`](logging.md) | `console-log-backend`, in the facade | structured records to the console; to the page on request |
| JSON | `json-protocol` | its built-in backend | no backend system to load |
| HTTP client | `http-protocol` | [`http-backend-fetch`](http-protocol.md#in-a-web-worker-http-backend-fetch), since 0.4.0 | `http:get` blocks the worker; `send-async` streams and can be canceled |
| Files | the CL file API, `cl-stack-pathlib` | the VM's in-memory file system, and below a mount [`web-worker-storage`](web-worker-storage.md) (OPFS, or IndexedDB), since 0.3.0 | `start-app` with `:storage t` mounts it |
| What may load | `policy-protocol` | rules in `cl-stack-web-worker/load-policy` | a build-time check, not in the world |

## Decisions

| Decision | Choice | Reason |
|---|---|---|
| **Name** | `cl-stack-web-worker` | as `cl-stack-http`, `cl-stack-cli`; "worker" alone would read as a job worker |
| **The bridge is a protocol of its own** | `js-bridge-protocol` | `http-backend-fetch` needs the bridge and the facade names `http-backend-fetch`: no circle |
| **Event and log backends live in the facade** | two classes in this system, no repositories of their own | Each is under a hundred lines, has only protocol dependencies and no use outside a worker. `cl-stack-cli` holds its glue the same way; `log-protocol` holds its stream backend. They move out when a second user appears |
| **One thread, run to completion** | A message runs until it returns. A timer or a finished request is a later message | It is what a worker gives; the VM has no threads |
| **Blocking is refused, not faked** | `run` with timers outstanding signals `event-would-block` | Waiting inside a message would wait forever: the timer can only fire after the message returns |
| **Configuration** | `cl-stack-config:load-config` with the page's values as its `:environ` layer | Public interface only; the page is this target's environment |
| **Config file** | required in 0.1 | cl-stack-config has no file-less load yet ([cl-stack-config#21](https://github.com/egao1980/cl-stack-config/issues/21)) |
| **Logging never breaks the app** | a failing console call falls back to a line on `*error-output*` | the VM's print callback still reaches the page |
| **Load rules** | a `defpolicy`, in a separate system | Workspace rule: such rules go through the logic family. The check runs when the world is built, on the host; a stripped world has no ASDF |
| **UI transport** | not here | [ui-wire#47](https://github.com/egao1980/ui-wire/issues/47), the owner's choice |

## API

```lisp
(cl-stack-web-worker:start-app config-file &key prefix overrides log-level page-log storage bridge)  ; → the config
(cl-stack-web-worker:serve-message text)        ; the entry the VM glue calls → text
(cl-stack-web-worker:ensure-backends &key bridge)   ; fill what is unset → (backends)
(cl-stack-web-worker:backends)                  ; (:bridge … :events … :logging … :http …)
```

- `start-app`: `ensure-backends`, `setup-logging`, `load-page-config`, binds `cl-stack-config:*config*` globally to the result and returns it. With `:storage t` it then mounts the persistent files; `storage-unavailable` passes through, with its restart `continue`.
- `serve-message`: `js-bridge-protocol:handle-message` on the current bridge, with an `*operation-error-hook*` that logs the condition at `:error` (logger `"cl-stack-web-worker"`, fields `:condition` the type name), then runs the event loop's ready work, then returns the answer. It never signals an `error`.
- Operations are `js-bridge-protocol:define-operation`; the facade adds no second API over the protocols.

### Event loop

```lisp
(make-worker-event-backend &key bridge)   ; → worker-event-backend, an event-protocol:event-backend
```

| `event-protocol` operation | In a worker |
|---|---|
| `backend-name` | `"web-worker"` |
| `make-event-loop`, `close-event-loop`, `event-loop-closed-p` | honoured. Closing cancels what is scheduled |
| `defer`, `call-soon`, `wake-call` | honoured: the function runs, in order, when the current message has been answered (`serve-message`) or in `run` |
| `wake` | honoured: nothing to do on one thread |
| `sleep*` | honoured: JavaScript function `timer.set` (`{"ms": N}`, rounded up) through `js-call-async`; the callback runs in a later message |
| `cancel` | honoured, for deferred functions and timers |
| `run` | runs what is ready, also what that schedules. With timers outstanding it signals **`event-would-block`**; restart `continue` returns from `run` and leaves the timers to later messages |
| `stop` | honoured as the protocol says. Inside a timer callback it ends the next run ([cl-stack-web-worker#2](https://github.com/egao1980/cl-stack-web-worker/issues/2)) |
| `register-io` | `event-protocol:unsupported-operation`: no descriptors |
| `submit` | `event-protocol:unsupported-operation`: no thread to hop to. Restart `continue` runs the thunk on the loop as deferred work and then its callback (or error callback) |

`event-protocol/promises` on top: `defer-promise` and `sleep-promise` work; `await` on a promise that needs a later message meets `event-would-block`.

| `concurrency-protocol` | In a worker |
|---|---|
| locks, recursive locks, `with-lock`, `current-thread`, weak tables, `call-with-stack-guard` | honoured by the Lisp |
| `make-thread` | the Lisp refuses (Miser: "A thread cannot be made"). A condition of the protocol with restarts is asked for in [concurrency-protocol#21](https://github.com/egao1980/concurrency-protocol/issues/21) |
| waits with no timeout (`condition-wait`, `wait-on-semaphore`, `join-thread`) | would never return: nothing else runs. Same issue |

### Configuration

```lisp
(load-page-config file &key (prefix "APP") overrides bridge)   ; → cl-stack-config config
(page-environ &key (prefix "APP") bridge)                       ; → ((name . value) …), sorted by name
(storage-settings &optional (config cl-stack-config:*config*))  ; → (:mount #p"/data/" :kind "opfs")
```

- Layers: FILE (the app's TOML, staged with the app by the packager) < the page < OVERRIDES.
- The page's values come from the JavaScript function `config.get` (no arguments, returns an object; the page hands the object to the worker when it starts it). A nested object is a table: `{"api": {"url": "u"}, "debug": true}` gives `APP_API__URL=u` and `APP_DEBUG=true`, read by cl-stack-config as its environment layer. Strings as they are, numbers printed, `true` / `false` as those words, `null` left out.
- An array is not carried in 0.1: warning `page-value-ignored` (reader `page-value-ignored-key`, the dotted key), and the value is left out.
- No `config.get` on the JavaScript side (`js-function-missing`): the page layer is empty. An empty page layer does not fall back to the process environment ([cl-stack-config#22](https://github.com/egao1980/cl-stack-config/issues/22)).
- **Storage ([#1480](https://github.com/egao1980/cl-stack/issues/1480)):** the mount is configured by `storage.mount` (default `/data`, returned as a directory pathname) and `storage.kind` (default `"opfs"`; `"idbfs"`, `"memory"`). `storage-settings` gives the arguments of [`web-worker-storage:mount-storage`](web-worker-storage.md), which `start-app` calls with `:storage t`.

### Logging

```lisp
(make-console-log-backend &key bridge page)   ; → console-log-backend, a log-protocol:log-backend
(setup-logging &key level page bridge)        ; console backend + level (default *default-log-level*, :info)
```

One record is one call of the JavaScript function `console.log` with `{"level": "info", "logger": L, "msg": M, "fields": {…}, "page": B}`: the JavaScript side picks `console.debug` / `info` / `warn` / `error` by level and, when `page` is true, also posts the record to the page. Field names are lower-case strings; a value JSON cannot carry is printed with `princ`. A failed call writes `LEVEL logger - message` to `*error-output*` and signals nothing.

### What may load (`cl-stack-web-worker/load-policy`)

Package `cl-stack-web-worker/load-policy`. Depends on `policy-protocol` and `logic-backend-datalog`; not part of the facade system, so a world does not carry the logic stack.

```lisp
web-worker-load                               ; the defpolicy
(system-needs name)                           ; → (:processes :sockets :native-libraries :threads), a subset, sorted
(declare-system-needs name &rest needs)       ; → the needs; replaces
(check-system name &key provides)             ; → policy-protocol decision
(check-closure system &key provides)          ; → ((name . decision) …) for each refused system SYSTEM depends on, itself included
(assert-loadable system &key provides)        ; → T, or system-not-loadable
```

- A request is action `"load"`, the system as resource, a fact `(needs N)` for each need and `(provides N)` for each thing the target has. The policy forbids a need the target does not provide (rule ids `"processes"`, `"sockets"`, `"native-libraries"`, `"threads"`, each with feedback) and permits the rest (`"allowed"`). A web worker provides none today; a VM with threads passes `:provides '(:threads)`.
- Needs are facts: declared for the stack's systems that are known to need them (`process-backend-uiop` processes; `event-backend-libuv`, `event-backend-libev` native libraries and threads; `http-backend-async`, `usocket` sockets; `cl-stack-executors` threads; `cl-stack-ssl`, `sql-backend-sqlite3` native libraries), and derived: a system with an `asdf-native` `:native-library` component needs native libraries.
- Loading alone is not refused for `cffi` or `bordeaux-threads`: they load on the wasm VM and fail only when used, and half the stack's closure contains them.
- `system-not-loadable` (`-system`, `-refused`): an `error`; restart `continue` returns T. Its report has `policy-explain` of each refusal.
- The closure is the one ASDF resolves on the Lisp that runs the check. `cl-repo sync --target emscripten/wasm32` (0.58.0) resolves it for the browser and refuses packages with natives.

### Conditions

```text
event-would-block (event-protocol:event-error)   ; RUN with timers outstanding; CONTINUE
page-value-ignored (warning)                     ; an array in the page's configuration
system-not-loadable (error)                      ; load-policy; CONTINUE
```

## JavaScript functions the facade calls

`timer.set` (asynchronous, `{"ms"}`), `console.log`, `config.get`. They are in `js/web-worker.js` of [`js-bridge-backend-miser`](js-bridge.md#js-bridge-backend-miser); the loopback stands in for them in tests. HTTP requests need `js/http-fetch.js` of `http-backend-fetch`, and `jsBridge.attach(miser)` in the worker's script so that bodies do not travel as base64.

## Tests

- The dependency closure: a protocol and a backend for each concern; nothing in it depends on the facade; no system the load policy refuses.
- The event backend against the loopback bridge: order of deferred work, timers as later messages, cancel, `run` and `event-would-block`, the unsupported operations and their restarts.
- Configuration layers, logging records and the fallback, `serve-message`, the load policy with its explanations.
- All on SBCL (and CCL, ABCL in CI) with no browser. The demo runs the same application on the wasm VM under Node.js and in headless Edge.

## Non-goals

- UI transport, the page side, PWA packaging ([#1481](https://github.com/egao1980/cl-stack/issues/1481)).
- Faking threads or blocking waits.
