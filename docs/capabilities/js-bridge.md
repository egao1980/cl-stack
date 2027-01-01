# js-bridge-protocol: calls between a Lisp image and its JavaScript host

**Issues:** [#1478](https://github.com/egao1980/cl-stack/issues/1478) (design), [miser#80](https://github.com/egao1980/miser/issues/80) (the VM side)
**Status:** **published**. [`egao1980/js-bridge-protocol`](https://github.com/egao1980/js-bridge-protocol) OCI **0.2.0**, package `js-bridge-protocol`, nickname `stack-js-bridge`. Demo: [cl-stack-demos `harness/web-worker-app/`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/web-worker-app). 0.2.0: [octets](#octets) beside the JSON value ([js-bridge-protocol#4](https://github.com/egao1980/js-bridge-protocol/issues/4)). Open: a reader for a pending call's bridge ([js-bridge-protocol#2](https://github.com/egao1980/js-bridge-protocol/issues/2)); a failure that `bridge-call` itself signals has no restarts ([js-bridge-protocol#3](https://github.com/egao1980/js-bridge-protocol/issues/3)). VM backend: [`js-bridge-backend-miser`](#js-bridge-backend-miser) **0.2.0** ([#1505](https://github.com/egao1980/cl-stack/issues/1505)).
**Used by:** the facade [`cl-stack-web-worker`](web-worker.md), [`http-backend-fetch`](http-protocol.md#in-a-web-worker-http-backend-fetch), [`web-worker-storage`](web-worker-storage.md), [`canvas-backend-html`](canvas-backend-html.md).

A Common Lisp image that runs in a web worker (WebAssembly) has no FFI, no sockets and no threads. Everything it wants from the browser (timers, `fetch`, storage, the console) is a JavaScript function, and everything the page wants from it is a message. This protocol is that boundary, and nothing else: it knows no VM and no browser API.

It is a protocol of its own, not part of the facade, because browser backends (`http-backend-fetch`) depend on it and the facade names those backends: a backend that depended on the facade would close a circle.

Conventions: [API.md](../API.md). Conditions: [conditions.md](conditions.md).

---

## Locked decisions

| Decision | Choice | Reason |
|---|---|---|
| **The primitive** | One generic function, `(bridge-call bridge name payload)`: two strings in, a string out, synchronous | It is what a VM without FFI can offer (Miser: `miser-sys:host-call`). One method is the whole VM glue, so Miser can be replaced (ECL is the backup) |
| **Encoding** | JSON text through `json-protocol`, with its value mapping: object = `equal` hash table, array = vector, `true` = `T`, `false` = `NIL`, `null` = `:NULL` | No private encoding. `json-protocol` decodes and encodes with no backend loaded |
| **Octets** | Since 0.2.0 a list of octet vectors beside the JSON value, both ways. Three optional generics move them natively; without them they are base64 in the envelope | Base64 on Miser's wasm VM took 1 to 2 s per MiB. A caller writes the same code for either bridge |
| **Results that arrive later** | A call with an id; the JavaScript side answers at once and sends `result` messages for that id afterwards. `"more": true` keeps the call open (a stream) | The image runs one message to completion and never waits. A timer and a finished `fetch` are the same thing |
| **No re-entry** | JavaScript never calls Lisp during a `bridge-call` | Same rule as the VM's |
| **The entry** | One function, `(handle-message text)`, text in, text out, that never signals an `error` | The VM glue needs no error channel |
| **Operations** | A global table of named functions of one argument | A world holds one application |
| **Errors at the entry** | An unhandled `error` is answered as a failure; `*operation-error-hook*` sees it first, before unwinding | The page gets the condition's type and report; the facade logs through the hook |
| **Loopback bridge** | In this system, plain Lisp | Tests and development on any Lisp need no browser. It is the reference for a real JavaScript side |
| **VM backends** | Separate repositories, `js-bridge-backend-<vm>` | The stack's layout: a backend is not in its protocol's repository |

## API

### Lisp to JavaScript

```lisp
(defclass js-bridge () …)                 ; a VM glue subclasses it
(defvar *js-bridge* nil)
(with-js-bridge (bridge) &body body)

(bridge-call bridge name payload)         ; generic, the primitive: JSON text → JSON text
(bridge-name bridge)                      ; generic → "loopback", "miser"

(js-call name payload &key octets bridge) ; → the decoded value, a list of octet vectors
(js-call-async name payload callback &key octets error-callback bridge)   ; → pending-call
(bridge-octets-p bridge)                  ; generic → true when it moves octets natively
(pending-call-id pending)                 ; a positive integer, unique per bridge
(pending-call-function pending)           ; the name
(pending-calls &key bridge)               ; → a fresh list
(cancel-js-call pending &key bridge)      ; → T when it was still pending
(js-functions &key bridge)                ; → the names the JavaScript side has, sorted
```

- PAYLOAD is any value `json-protocol` encodes; `:null` for none. BRIDGE defaults to `*js-bridge*`.
- `js-call` sends `{"fn": NAME, "args": PAYLOAD}` and expects `{"ok": true, "value": V}` (a missing `value` is `:NULL`) or `{"ok": false, "error": {"name": N, "message": M}}`.
- `js-call-async` sends the same with `"id": N`. The answer must be `ok`; a failure is signalled as for `js-call` and nothing stays pending. CALLBACK gets each result value. A failed result goes to ERROR-CALLBACK as a `js-call-error` object; with no ERROR-CALLBACK it is signalled inside `handle-message`.
- The call stops being pending before its last callback runs.
- `cancel-js-call` forgets the call and tells the JavaScript side (`bridge.cancel`, `{"id": N}`). Later results for it are dropped.
- Names starting with `bridge.` are the protocol's: `bridge.functions` (→ array of names), `bridge.cancel`.

### Octets

```lisp
(js-call "image.invert" args :octets (list pixels))      ; → value, (inverted)
(js-call-async "file.read" "/log" (lambda (value &optional octets) …))
```

- `:octets` is a list of `(unsigned-byte 8)` vectors, of any length and number. Anything else is a `type-error` before the call.
- The second value of `js-call` is a list of fresh vectors, `NIL` when the answer brings none. The callback of `js-call-async` gets the list as a second argument, and only when that result brings octets: a function of one argument still serves for calls without them. Each result of a stream has its own.
- Both sides have copies. Nothing is shared, and a caller frees nothing.
- `define-operation` has no octets: what the host sends to Lisp by itself is JSON.

### Host to Lisp

```lisp
(handle-message text &key bridge)         ; → text; *js-bridge* is bound to BRIDGE meanwhile

(define-operation name (argument) &body body)
(register-operation name function)        ; → NAME; replaces
(find-operation name)                     ; → function or NIL; names are case sensitive
(remove-operation name)                   ; → T when there was one
(operation-names)                         ; → sorted
(defvar *operation-error-hook* nil)       ; function of the condition
```

| Message | Does | Answer |
|---|---|---|
| `{"kind": "call", "id": X, "op": NAME, "args": V}` | calls the operation NAME with V (`:NULL` when absent) | `{"id": X, "ok": true, "value": R}`. `id` is echoed as it came, and absent when it was |
| `{"kind": "result", "id": N, "ok": true, "value": V, "more": B}` | calls the pending call's callback with V | `{"ok": true}`; `{"ok": true, "stale": true}` when no call N is pending |
| `{"kind": "result", "id": N, "ok": false, "error": {…}}` | the error callback, or the condition is signalled | `{"ok": true}`, or the failure |
| anything else: not JSON, not an object, no or unknown `kind`, a call with no `op` | `bad-message` | the failure |

A failure is `{"id": X, "ok": false, "error": {"name": TYPE, "message": REPORT}}`: TYPE is `(symbol-name (type-of condition))`, REPORT its `princ`. It answers an unknown operation, an `error` from an operation or a callback, a value JSON cannot carry, and a bad message alike.

### The JavaScript half of a system

```lisp
(register-js-module name &key pathname provides)   ; → js-module; replaces
(js-modules)  (find-js-module name)
(js-module-name m)  (js-module-pathname m)  (js-module-provides m)
(missing-js-functions &key bridge)        ; provided by modules, absent in (js-functions); sorted
```

A backend that needs JavaScript ships one file and registers it with the names it provides. A packager ([#1481](https://github.com/egao1980/cl-stack/issues/1481)) stages the files of `(js-modules)`; the facade compares at start. PATHNAME is evaluated where the system is loaded, so a world needs no ASDF.

### Conditions and restarts

| Condition | Parent | When | Restarts |
|---|---|---|---|
| `js-bridge-error` | `error` | root | |
| `no-js-bridge` | `js-bridge-error` | a call with no bridge | `use-value` (a bridge; the call goes on) |
| `js-call-error` (`-function`, `-name`, `-message`) | `js-bridge-error` | the JavaScript function failed | `retry`, `use-value` (the value `js-call` returns) |
| `js-function-missing` | `js-call-error` | error name `FunctionMissing`: no such function | the same |
| `bad-answer` (`-text`) | `js-bridge-error` | the answer is not an envelope | |
| `bad-message` (`-text`) | `js-bridge-error` | inside `handle-message` only | |
| `unknown-operation` (`-name`) | `js-bridge-error` | inside `handle-message` only | `use-value` |

Inside `handle-message`, `use-value` answers the message with that value. `retry` is exported; `use-value` is the CLHS one. A VM backend turns its VM's failures into `js-call-error` or `js-function-missing`.

### The loopback bridge

```lisp
(make-loopback-bridge &key (octets t))              ; → loopback-bridge; NIL: octets go as base64
(loopback-register bridge name function &key async) ; → NAME
(loopback-pump bridge &key limit)                   ; → the number of messages delivered
(loopback-calls bridge)                             ; → ((name . args) …), oldest first
```

- A synchronous FUNCTION takes the args and returns the value. An `error` it signals is the failure, with the type name as error name.
- An asynchronous FUNCTION takes the args and EMIT. `(funcall emit value &key octets more error)` queues a `result` message for that call, during the call or any time later; ERROR is a message string (error name `Error`).
- When a call brings octets, FUNCTION gets the list of them as one more argument. It returns octets as its second value, or gives them to EMIT.
- `loopback-pump` delivers the queue through `handle-message`, oldest first, what is queued meanwhile included, until it is empty or LIMIT messages went. A failure answer does not stop it.
- `bridge.functions` and `bridge.cancel` are built in, not listed and not recorded. A canceled call's queued and later results are dropped.

## What a VM glue supplies

1. A subclass of `js-bridge` with a `bridge-call` method (Miser: `(miser-sys:host-call "js-bridge" payload)`; the name argument is also in the payload as `fn`, so one host function is enough) and a `bridge-name`.
2. The entry: each message from the host calls a Lisp function with its text and returns that function's string (Miser: `miser.call('<package>:<function>', text)`). The function is `handle-message`, or the facade's wrapper of it.
3. The JavaScript side of the envelope: one host function that looks the `fn` up in a table of registered functions, catches what they throw, turns a returned promise into `result` messages, and has `bridge.functions` and `bridge.cancel`. The loopback bridge is its reference.

Optional, to move octets natively:

4. `bridge-octets-p`, true. `(bridge-call-octets bridge name payload octets)`: `bridge-call` with vectors that the host copies before it returns.
5. `(bridge-take-octets bridge parcel vectors)`: the host announces the octets of an answer or a result as `"octets": {"parcel": K, "lengths": [N, …]}`. Lisp makes vectors of these lengths and calls this, and the host fills them and forgets the parcel. With no vectors it only forgets: that is what Lisp does when making them failed.
6. The host forgets by itself what was not taken when its message has been answered. `bridge.octets` → true says that the JavaScript side can do this.

Without 4 to 6, `"octets"` is an array of base64 strings, in calls, answers and results. The host needs to handle both.

Named backends: [`js-bridge-backend-miser`](#js-bridge-backend-miser). ECL would be `js-bridge-backend-ecl`.

## js-bridge-backend-miser

[`egao1980/js-bridge-backend-miser`](https://github.com/egao1980/js-bridge-backend-miser) OCI **0.3.0**, package `js-bridge-backend-miser`. It depends on `js-bridge-protocol` only; `cl-stack-web-worker` names it, on Miser.

```lisp
(make-miser-bridge &key host-call)   ; → miser-bridge; HOST-CALL is for tests, default MISER-SYS:HOST-CALL
```

A `miser-sys:host-call-error` (no `js-bridge.js`, or no host) is a `js-call-error` with the name `HOST-CALL-ERROR`.

Two JavaScript modules, classic scripts for a worker or Node.js:

| Module | File | Provides |
|---|---|---|
| `js-bridge` | `js/js-bridge.js` | the global `jsBridge`: the one host function and the registry. Load it first |
| `web-worker` | `js/web-worker.js` | `timer.set`, `console.log`, `config.get`; the global `webWorkerHost` (`config`, `postRecord`) |

```js
jsBridge.register(name, fn, { async })   // fn(args) → value; fn(args, call) for js-call-async
jsBridge.vmOptions(options)               // createMiser(jsBridge.vmOptions({ print })): the host functions, and the bridge knows the VM
jsBridge.hostFunctions                    // the same by hand, for createMiser, with
jsBridge.attach(miser)                    // octets go through the VM's memory; returns miser
jsBridge.withOctets(value, [bytes, ...])  // what fn returns to send octets along
jsBridge.keptOctets()                     // how many octets still wait for Lisp
jsBridge.connect(deliver)                 // deliver(text): give Lisp a later result
jsBridge.openCalls()                      // ids of the calls with results to come
call.octets                               // an array of Uint8Array; also for js-call
call.emit(value, { more, octets })  call.fail(error)  call.signal   // an AbortSignal: Lisp canceled the call
```

- FN may return a promise: it is the last result. `{ async: true }` marks a function that only answers later; a `js-call` of it fails and says so. A `js-call` of a function that returns a promise fails the same way.
- Results go to Lisp from a later task, in order, never during a call of Lisp.
- An error thrown before FN returns fails the start of the call: nothing is pending.

**How octets move.** Lisp gives the addresses of its vectors (`miser-ffi:with-vector-data-pointer`), and JavaScript copies from or to `miser.HEAPU8`. No change to the VM was needed ([miser#89](https://github.com/egao1980/miser/issues/89)).

| Concern | Answer |
|---|---|
| Who allocates | Lisp, always, as ordinary vectors. No `malloc`, so nothing to free after an error |
| A vector stays where it is | the pointer form keeps it alive for the copy, and vector data does not move on Miser |
| The memory grows | `HEAPU8` is then a new array and old views are empty. The bridge reads `miser.HEAPU8` at each copy, after Lisp made its vectors |
| The VM with threads ([miser#92](https://github.com/egao1980/miser/pull/92)) | the memory is shared, and browser functions refuse views of it. A function gets `slice` copies, so the same script fits; this backend was not run on that VM |
| What a function sends | is read when Lisp takes it, not before: leave it unchanged until then |
| An error in between | the parcel is forgotten; `jsBridge.keptOctets()` is 0 |
| Limits | one vector of 768 MiB went both ways (the largest tried), in 2 GiB of memory in all. An answer with no room is a `storage-condition`; the world goes on |
| Without `vmOptions` or `attach` | base64, so a worker's script from before 0.2.0 works, slowly; `console.warn` says so once, when octets first cross |

Tests under Node.js, in a whole world and in one stripped to level 3, cover growth, a full heap, errors in between and both routes; the largest vector is from a separate probe.

**Adding a JavaScript module** (`http-backend-fetch`, storage): the backend ships one classic script that calls `jsBridge.register`, and registers the file with `register-js-module` and the names it provides. A build copies the files of `(js-modules)`, evaluated in the world it builds, beside the worker and loads them after `js-bridge.js` ([`web/build-site.sh`](https://github.com/egao1980/cl-stack-demos/blob/main/harness/web-worker-app/web/build-site.sh) of the demo writes them to `js/` with a `js/modules.js` that loads them). `(missing-js-functions)` in the running worker names what was forgotten.

## What #1479 and #1480 build on

- `http-backend-fetch`: `js-call` for a blocking request (synchronous XHR behind one JavaScript function), `js-call-async` with `"more"` results for streaming, octets for the bodies, `cancel-js-call` for cancellation, `register-js-module` for its JavaScript file. It depends on `http-protocol` and this protocol, not on the facade.
- Storage: `js-call` to mount and flush; where the mount is configured is the facade's ([web-worker.md](web-worker.md)).

## Tests

`js-bridge-protocol/tests` (Rove), on any Lisp, no browser: calls, failures and their restarts, the wire text, results as later messages, streams, cancel, octets natively and as base64, the entry and its failures, operations, modules.

## Non-goals

- Browser APIs (timers, fetch, storage, console): their backends own them.
- The event loop, configuration, logging, the page protocol: the facade.
- A JavaScript object model in Lisp, handles to JavaScript values, callbacks from JavaScript into running Lisp.
