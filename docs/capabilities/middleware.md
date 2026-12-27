# middleware-protocol (P2): middleware for any handler, through method combination

**Issues:** [#427](https://github.com/egao1980/cl-stack/issues/427) is this brief; the analysis and D1 to D11 are recorded there. The consumers are [#426](https://github.com/egao1980/cl-stack/issues/426) (session-protocol) and [rpc-backend-htmx#19](https://github.com/egao1980/rpc-backend-htmx/issues/19).

**Status:**

- 0.4.0 (2026-12-06): M2 is done. It covers errors in deferred responses (`map-response-errors`) and the dispatch benchmark ([#2](https://github.com/egao1980/middleware-protocol/issues/2), [PR #17](https://github.com/egao1980/middleware-protocol/pull/17)). The adapters middleware-backend-clack 0.2.0 and middleware-backend-blackbird 0.2.0 implement it.
- 0.3.0 (2026-12-05): `middleware-protocol` is the abstract layer only. Adapters and middlewares moved to their own repos, one per middleware, with no behaviour change.
- M0 is **implemented and published**: [`middleware-protocol`](https://github.com/egao1980/middleware-protocol) 0.1.0, [PR #1](https://github.com/egao1980/middleware-protocol/pull/1) (merged; team-solve, 112 tests, 356 assertions, green on ubuntu, macOS and Windows). 0.1.1 fixes [#3](https://github.com/egao1980/middleware-protocol/issues/3). M2 is [#2](https://github.com/egao1980/middleware-protocol/issues/2). The M3 (CORS) contract is [#9](https://github.com/egao1980/middleware-protocol/pull/9).
- Contract history: `%m0-pending` stubs; a reference implementation passes all 356 assertions.
- M1 and later: decisions below, contracts written when each run starts.

**Repos:** one per piece. Each depends on `middleware-protocol`.

| Repo | Package (nick) | What |
|------|----------------|------|
| [middleware-protocol](https://github.com/egao1980/middleware-protocol) | `middleware-protocol` (`stack-middleware`) | `handle`, `handler`, hooks, `make-handler`, `request`, `map-response`, `error-handler` |
| [middleware-backend-clack](https://github.com/egao1980/middleware-backend-clack) | `middleware-backend-clack` (`stack-middleware-clack`) | Clack bridge, Clack streaming responses |
| [middleware-backend-blackbird](https://github.com/egao1980/middleware-backend-blackbird) | `middleware-backend-blackbird` (`stack-middleware-blackbird`) | `map-response` on promises |
| [middleware-timing](https://github.com/egao1980/middleware-timing) | `middleware-timing` (`stack-middleware-timing`) | `timing-handler` |
| [middleware-headers](https://github.com/egao1980/middleware-headers) | `middleware-headers` (`stack-middleware-headers`) | `response-headers-handler` |
| [middleware-cors](https://github.com/egao1980/middleware-cors) | `middleware-cors` (`stack-middleware-cors`) | `cors-handler`, `cors-headers` |
| [middleware-metrics](https://github.com/egao1980/middleware-metrics) | `middleware-metrics` (`stack-middleware-metrics`) | `metrics-handler` (`/metrics`), `health-handler` (`/healthz`, `/readyz`) |
| [middleware-rate-limit](https://github.com/egao1980/middleware-rate-limit) | `middleware-rate-limit` (`stack-middleware-rate-limit`) | `rate-limit-handler`, `check-rate-limit` |
| [middleware-token-gate](https://github.com/egao1980/middleware-token-gate) | `middleware-token-gate` (`stack-middleware-token-gate`) | `token-gate-handler`, `token-gate-url`, `token-gate-decision` |
| [middleware-cross-origin](https://github.com/egao1980/middleware-cross-origin) | `middleware-cross-origin` (`stack-middleware-cross-origin`) | `cross-origin-handler`, `wrap-cross-origin`, `cross-origin-decision` |
| [middleware-static](https://github.com/egao1980/middleware-static) | `middleware-static` (`stack-middleware-static`) | `static-files-handler`, `static-files-app`, `static-files-decision` (0.2.0) |

HTTP request accessors in headers, CORS, metrics, rate limits and the token gate are Clack-specific (they need `middleware-backend-clack`) until a later slice.

**Builds on:** closer-mop and bordeaux-threads (core); [http-server-protocol](http-server.md)'s app contract, the Clack env (middleware-backend-clack, which loads no Clack system); blackbird (middleware-backend-blackbird, already a stack dependency through http-protocol)

Cross-cutting concerns of request handlers, such as sessions, request context, rate limits, auth, timing and logging, error mapping and security headers, are written once and applied to any handler: a Clack app, an rpc-protocol handler, an MCP or A2A server, the htmx transport.

The protocol is CLOS method combination:

- **One generic function**, `(handle handler request) → response`.
- **A middleware is a mixin class.** Its `:around` methods on `handle` take control: short-circuit, rewrite the request, map errors, transform the response. Its `:before` / `:after` methods only observe.
- **The class precedence list orders the layers.** The leftmost mixin is the outermost.

---

## Problem

The stack has no middleware protocol, so every server grows its own wrappers:

- **The http-server brief** pinned Lack as the middleware layer, which covers Clack apps only.
- **The http client** has named hooks and `:around` methods on `send` (cookbook [http-client §12](../cookbooks/http-client.md#12-hooks-via-clos-prepare-request--handle-response)), for outbound requests only.
- **rpc-backend-htmx's `htmx-app`** hard-codes a token gate, then the handler, then a CSP header added to whatever either answered.
- **rpc-protocol handlers, MCP and A2A servers** each map errors their own way.

Two consumers are waiting:

- [session-protocol](https://github.com/egao1980/session-protocol) needs a session middleware that loads the session before the handler and commits it on the way out, also when the response is streamed.
- rpc-backend-htmx#19 needs sessions, the client address and rate limits per request.

The stack's rule applies: reuse existing protocols, and extract one reusable protocol instead of depending on a third-party middleware layer.

---

## Why method combination, not a chain

Tower, Ring, Rack, ASGI and gRPC interceptors build an onion out of objects or closures because their languages have no method combination. CL has it:

- an `:around` method that calls `call-next-method` is exactly a middleware layer;
- `:before` / `:after` methods are observers;
- the class precedence list orders the layers.

The stack already works this way:

- **The http client** (cookbook §12): "specialize generic functions on a client mixin". The hooks are `prepare-request` / `handle-response`, extra `:around` methods on `send` compose through `call-next-method`, and the cookbook's "don't" list rejects `add-method` as public API and `hooks=[fn …]` lists.
- **llm-protocol and ai-agent-protocol telemetry**: `:around` methods on `generate`, `respond`, `stream-respond` and `embed` (`llm-protocol/src/telemetry/instrument.lisp`).
- **llm-protocol's router**: `select-backend :around` (`llm-protocol/src/router/router.lisp`).

**What method combination gives for free:**

- No chain data structure, and no closure per layer per request: the effective method is computed once and cached.
- Short-circuit: don't call `call-next-method`.
- Rewrite the request: `(call-next-method handler new-request)`.
- Specialization on the request type by multiple dispatch. A middleware that has no method for a request type simply doesn't apply, so it is a pass-through with no fallback rule.
- One mixin can serve several protocols by specializing each one's generic function (`handle` on servers, `send` on the http client).
- Introspection through `class-precedence-list` and `compute-applicable-methods`.

**What it costs, and the answers:**

| Cost | Answer |
|---|---|
| The order is fixed when the class is defined | The order is the CPL, written once in the `defclass`; tests assert it |
| Stacks chosen at run time (from configuration, per route) | `make-handler mixins &rest initargs` builds an anonymous class with those direct superclasses through closer-mop `ensure-class`, cached per mixin list. No runtime `add-method` |
| The same middleware twice with two configurations | Not supported: a mixin appears once in a CPL. A middleware that needs several configurations takes a list in one slot |
| Plain functions cannot carry mixins | `function-handler` wraps a function. Adapters turn any handler into the transport's shape: a Clack app is `(clack-app handler)` |
| Context for inner layers: dynamic variables end with the `:around`'s extent, before a streamed or asynchronous body runs | The canonical place for context is the request object |

---

## Prior art (intersection, not a clone)

| Source | Took | Left |
|--------|------|------|
| Rust Tower (`Service`, `Layer`) | Middleware generic over the request type; responses that complete later (a `Service` returns a future), handled here by `map-response`; one middleware applies to many services | The `Service` / `Layer` object chain and `ServiceBuilder` (method combination does this); `poll_ready` back-pressure (no slice yet); boxed futures |
| Clojure Ring | The handler as a plain function of the request; context added to the request (Ring assocs keys onto the request map; here, `request-property`); "transform the response on the way out" | Higher-order closures per layer (`wrap-*` returns a new function); the composition order of `->` threading, which reads innermost first |
| Rack / Lack (`call(env)`, `builder`) | The Clack env stays normative; any Lack app, including a Lack-built stack, can be the primary of a `clack-handler`; namespaced env keys (`:middleware.request`, like `:lack.session`) | Lack as the stack's middleware layer. It stays importable for apps that want it (D11) |
| ASGI middleware (Starlette) | Pass-through for request kinds a middleware does not handle (`if scope["type"] != "http": await self.app(...)`), which dispatch now does; headers added to a streamed response by wrapping its start message, which is the Clack responder wrapped by `map-response` | The scope dict as the only request shape |
| gRPC interceptors | Separate treatment of unary and streamed responses (here, response shapes under `map-response`); metadata carried with the call (the request's properties) | Interceptor chains registered as data; Go's `context.Context` as the only channel |
| Python requests `hooks=` / httpx `event_hooks` | Named hooks for the common cases (`prepare-request` / `finish-response`, as cl-stack-http's `prepare-request` / `handle-response`) | Callback lists |
| CLOS (CLHS 7.6.6, AMOP) | Standard method combination, the class precedence list, `ensure-class` for anonymous classes | A custom `define-method-combination` (D10) |

---

## Locked decisions

### D1 to D11 (#427)

| # | Decision |
|---|---|
| D1 | The protocol is one generic function, `(handle handler request) → response`, with standard method combination. A **middleware is a mixin class** whose methods on `handle` are `:around` (control: short-circuit, rewrite the request, map errors, transform the response) or `:before` / `:after` (observation only). There is no `call-middleware`, no `next` and no chain object. |
| D2 | **Order = class precedence list**: the leftmost mixin's `:around` runs outermost, as in `(defclass app (error-handler session-handler timing-handler clack-handler) ())`. A mixin that must sit outside another says so by inheriting from it, not by convention. |
| D3 | **Run-time composition**: `make-handler mixins &rest initargs` (closer-mop `ensure-class`, an anonymous class cached per mixin list) is the only dynamic API. No `add-method` as public API (the http-client rule). |
| D4 | **Configuration lives in slots** with initargs, slot names being symbols of the mixin's own package. A handler has one instance of a given mixin; several configurations go into one slot as a list. |
| D5 | **Request objects are classes** so middleware can dispatch on them: a `request` base class with a property bag, which adapters subclass (`clack-request` holds the Clack env, and the env stays normative). Inapplicable methods are the pass-through: there is no "unknown request type" rule. |
| D6 | **Context goes on the request** (`request-property` and its `setf`), visible to inner layers and to deferred bodies. A middleware may also bind a documented special variable for synchronous code, never as the only channel. |
| D7 | **Deferred responses**: `map-response response fn`, a generic function that adapters specialize (Clack responder functions, blackbird promises). An `:around` that transforms a response on the way out always goes through it, so it works for streamed and asynchronous responses. |
| D8 | **Named hooks for the common cases**, as in the http client: the base method calls `(prepare-request handler request) → request` before the primary and `(finish-response handler request response) → response` through `map-response` after it. Mixins specialize the hooks and chain with `call-next-method`. Raw `:around` stays for control flow. |
| D9 | **Errors**: inner conditions propagate unchanged by default. An `error-handler` mixin wraps the call with `handler-bind`, not `handler-case`, so the restarts and the backtrace survive until it decides, and it turns a condition into a response through `(handle-error handler request condition)`. CLHS 9 restarts where meaningful. |
| D10 | **Standard method combination only.** A custom `define-method-combination` (for example `:middleware` qualifiers with priorities) was considered and rejected: it is non-standard and surprises readers and tools, and the CPL already orders the layers. |
| D11 | Existing patterns are not replaced. The http client keeps its mixins and `:around` on `send`: outbound middleware is the same idea on its own generic function. Lack apps can be the primary of a `clack-handler`. Later slices: an rpc-protocol adapter, and moving rpc-backend-htmx's token gate and CSP header into mixins. |

### M0 contract decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Base method** | `handle :around` on `handler`, the innermost `:around` because `handler` is last among the protocol classes in every CPL. It calls `prepare-request`, then `(call-next-method handler request*)` (`:before`, primary, `:after`), then returns `(map-response response (lambda (r) (finish-response handler request* r)))` | D8, with the hooks around exactly the methods that answer the request |
| **Order** | Mixin `:around` enter (left to right) → `prepare-request` (left to right) → `:before` (left to right) → primary → `:after` (right to left) → `finish-response` (right to left) → `:around` exit (right to left) | Standard method combination; the tests assert it against the CPL |
| **Hooks and short-circuit** | A short-circuiting `:around` skips the base method, so **no** mixin's hooks run, those of outer mixins included. A layer that must see every response (timing, security headers) is an `:around` that maps the response | Hooks belong to requests that reach the primary. This matches rpc-backend-htmx, whose CSP header also goes on the gate's 403 |
| **Rewriting** | `(call-next-method handler new-request)`, or a `prepare-request` method that returns another request. CLOS requires the same applicable methods, so the new request is normally of the same class | CLHS `call-next-method` |
| **Plain functions** | `handle` on `function` is `funcall`, with no hooks. `function-handler` (`:function`, a function designator resolved on every call, so a redefinition applies to the next request) is the terminal for mixins | Ring's "a handler is a function", without losing mixins |
| **`make-handler` / `handler-class`** | MIXINS is a non-empty proper list of class designators, outermost first. The result is a finalized `standard-class` whose direct superclasses are exactly those classes; its name is NIL or an uninterned symbol. It is cached per list of classes under a lock, so equal lists give the `eq` class, also across threads. `invalid-mixins` for an empty or improper list, a non-designator or a duplicate. An inconsistent precedence order signals an `error` and caches nothing. No method is added to any generic function | D3; a redefined mixin keeps its class object, so cached classes follow it (image-first) |
| **Slot names** | A mixin's slot names are symbols of its own package, never shared names, and its initargs are keywords named after the mixin (`:timing-report`, `:error-function`, `:response-headers`) | Slots with the same name merge in CLOS. The M0 reference first had `function-handler` and `error-handler` sharing a `%function` slot, so `:function` and `:error-function` overwrote each other. A test now pins it |
| **Property bag** | `request` with `:properties` (copied at initialization). `request-property` (EQL keys; it returns the value and whether the key is present), `setf`, `remove-request-property`, `request-properties` (a fresh plist). Not synchronized. Requests of other types have no bag | D6. One object travels through every layer and into `finish-response`, also later for a deferred response |
| **Deferred shapes** | `map-response` on `t` calls FUNCTION now. middleware-backend-clack claims `function` as the Clack streaming response: FUNCTION sees the list given to the responder, and the writer comes back unchanged. No other adapter may claim `function`. middleware-backend-blackbird maps a promise to a new promise of `(map-response value fn)`, which is recursive, so a promise of a streaming response is mapped as streaming; a rejection passes through without calling FUNCTION | D7. Clack apps return raw functions, so wrapping them in objects would break every short-circuit that streams |
| **`error-handler`** | `:error-type` (default `error`), `:error-function` (request, condition → response). `handler-bind` on `condition` filtered by `:error-type`. `handle-error` runs inside the handler, so inner restarts such as `use-value` work and cleanup runs after the decision. When `handle-error` returns, that value is the layer's response. The `decline` restart (and function) lets the same condition go on; `decline` with no restart active signals `control-error`, as `muffle-warning` does. With no `:error-function`, the handler declines. Conditions from `handle-error` itself are not handled. Since 0.4.0 (M2) conditions raised while a deferred response is produced get the same treatment through `map-response-errors` | D9; CLHS 9 names first (`use-value`, `control-error`), one domain restart for the one decision that is the handler's |
| **`timing-handler`** (middleware-timing) | `:timing-report` (request, response, seconds) and `:timing-clock` (default: internal real time in seconds). The clock is read on entry and when the response is produced (for streaming, at the head; for a promise, at resolution). There is no report and no clock reading when the report is NIL. Errors are not reported; put it outside `error-handler` to time mapped errors | Logging and metrics to a function, with no logging dependency in the core |
| **Clack bridge** (middleware-backend-clack) | `clack-app handler &key request-class` → `(lambda (env) …)`, a fresh `clack-request` per call, and the response returned as it is. `clack-handler` (`:app`) calls the app with `(list* :middleware.request request env)`; `env-request` reads it back. Layers that change the env install a new plist with `(setf clack-request-env)`. middleware-backend-clack loads no Clack system | http-server-protocol's app contract. Inner Clack apps reach the request's properties (a session) |
| **`response-headers-handler`** (middleware-headers) | An `:around` on `(response-headers-handler clack-request)`: it adds each configured header whose name (STRING-EQUAL) the response lacks, in order, to a new list, also to streamed heads and to short-circuit answers. It does not apply to other request classes. Since 0.2.0 it is a subclass of `error-handler`, so it sits outside it in every handler and 500s mapped from conditions carry the headers (listing `error-handler` first is a class precedence error). `:response-headers` with CR, LF or NUL, or not a plist of names and strings / integers, signals `invalid-response-header` | Security headers on every response, like htmx-app's CSP |
| **Dependencies** | Core: closer-mop, bordeaux-threads. middleware-backend-clack: none. middleware-backend-blackbird: blackbird. headers, CORS: middleware-backend-clack. Core tests: rove, bordeaux-threads, closer-mop | "Nearly dependency-free"; promise support stays optional |

---

## Protocol surface (M0)

```lisp
;; middleware-protocol (stack-middleware)
(defgeneric handle (handler request))                      ; method on FUNCTION
(defclass handler () ())                                   ; base :around = hooks + MAP-RESPONSE
(defgeneric prepare-request (handler request))             ; → request
(defgeneric finish-response (handler request response))    ; → response
(defclass function-handler (handler) ())                   ; :function, HANDLER-FUNCTION
(defun handler-class (mixins))                             ; → cached anonymous class
(defun make-handler (mixins &rest initargs))

(defclass request () ())                                   ; :properties
(defgeneric request-property (request key &optional default)) ; → value, present-p; SETF
(defgeneric remove-request-property (request key))
(defgeneric request-properties (request))                  ; → fresh plist

(defgeneric map-response (response function))              ; T: now; adapters: deferred shapes
(defgeneric map-response-errors (response function))       ; 0.4.0. T: unchanged; adapters: error path

(defclass error-handler (handler) ())                      ; :error-type :error-function
(defgeneric handle-error (handler request condition))      ; → response; may DECLINE
(defun decline (&optional condition))                      ; also the restart's name

;; middleware-backend-clack (stack-middleware-clack)
(defclass clack-request (request) ())                      ; :env, CLACK-REQUEST-ENV
(defclass clack-handler (handler) ())                      ; :app, CLACK-HANDLER-APP
(defun clack-app (handler &key (request-class 'clack-request)))
(defun env-request (env))                                  ; :MIDDLEWARE.REQUEST
;; + MAP-RESPONSE, MAP-RESPONSE-ERRORS on FUNCTION (Clack streaming)

;; middleware-backend-blackbird: + MAP-RESPONSE, MAP-RESPONSE-ERRORS on BLACKBIRD:PROMISE
;; middleware-timing (stack-middleware-timing)
(defclass timing-handler (handler) ())                     ; :timing-report :timing-clock
;; middleware-headers (stack-middleware-headers)
(defclass response-headers-handler (handler) ())           ; :response-headers
```

A handler built two ways:

```lisp
(defclass app (stack-middleware-headers:response-headers-handler
               stack-middleware-timing:timing-handler
               stack-middleware:error-handler
               stack-middleware-clack:clack-handler)
  ())

(stack-http-server:serve
 (stack-middleware-clack:clack-app
  (make-instance 'app :app #'my-clack-app
                      :response-headers '(:x-frame-options "DENY")
                      :timing-report #'log-request
                      :error-function #'error-page)))

;; or, chosen at run time:
(stack-middleware:make-handler '(response-headers-handler timing-handler
                                 error-handler clack-handler)
                               :app #'my-clack-app …)
```

A middleware, written once for immediate and streamed responses:

```lisp
(defclass session-handler (stack-middleware:handler)
  ((%store :initarg :session-store :reader session-store)))

(defmethod stack-middleware:prepare-request ((h session-handler) (r clack-request))
  (setf (stack-middleware:request-property r :session) (begin-session (session-store h) r))
  (call-next-method))

(defmethod stack-middleware:finish-response ((h session-handler) (r clack-request) response)
  ;; RESPONSE is the immediate response, or the head of a streamed one
  (finish-session (session-store h) (stack-middleware:request-property r :session)
                  (call-next-method)))
```

This is a sketch of the pattern. The real mixin is `session-handler` in `session-protocol/middleware` ([session.md](session.md), S0b). It takes `:session-manager`, calls `begin-session` on the request's Clack env and installs the env that `begin-session` returns.

### Conditions

```text
middleware-error (error)
└── invalid-mixins          ; slots: mixins, reason — HANDLER-CLASS / MAKE-HANDLER; restart USE-VALUE (0.1.1)
control-error
└── decline-unavailable     ; slot: condition — DECLINE with no restart (0.1.1)
restart: decline            ; established by ERROR-HANDLER around HANDLE-ERROR
```

Conditions from handlers and middleware are never wrapped: they reach outer layers and the caller as the same object.

### Cost

Dispatch is CLOS's cached effective method, with no chain object and no closure per layer. Per `handle` call on a `handler`:

- the base method makes one closure, FINISH-RESPONSE's continuation for `map-response`;
- each mixin `:around` that maps the response makes one more;
- the Clack bridge allocates one request object and two conses for `:middleware.request`.

`make-handler` builds a class once per mixin list (under a lock) and an instance per call.

Measured (M2, `cl-repo test middleware-protocol/bench`, SBCL 2.6.11, Apple M4, best of 5 × 1,000,000 calls, ns per call):

| Layers | pass-through mixin | mapping mixin | closure chain | mapping closure chain |
|---:|---:|---:|---:|---:|
| 0 | 20.2 | 20.8 | 5.7 | 5.7 |
| 1 | 22.1 | 27.7 | 5.5 | 6.8 |
| 4 | 25.2 | 48.9 | 5.6 | 11.0 |
| 16 | 36.8 | 134.4 | 9.0 | 32.0 |

- Fixed cost of `handle` on a `handler`: about 20 ns (hooks, the base method's closure, `map-response`), against 6 ns for a bare closure call.
- Per layer: a pass-through `:around` adds 1.0 ns; one that maps the response adds 7.0 ns (a `map-response` call and a closure). A closure chain adds 0.2 ns (tail call) or 1.7 ns (mapping its value).
- For a server handler these are noise next to I/O; a hot in-process path with many mapping layers pays about 4× a hand-written chain.

---

## Slices

### M0: the protocol, the Clack and blackbird adapters (middleware-protocol 0.1.0)

**Given:** package and exports, the conditions, the classes with their slots, initargs and accessors, the generic functions.

**Stubbed:**

- the base method and the default hooks;
- `handle` on `function` and `function-handler`;
- `handler-class` and `make-handler`;
- the property bag;
- `map-response` (immediate, Clack streaming, promises);
- `timing-handler`;
- `error-handler`, `handle-error` and `decline`;
- the Clack bridge (`clack-handler`, `clack-app`, `env-request`) and `response-headers-handler`.

**Tests (112, Rove, `deftest-parametrize` for the tables):**

- **Handlers:** functions, stateful objects, `function-handler` with a late-bound symbol.
- **Order:** the onion of a `defclass` handler and of `make-handler` lists, asserted against the CPL; the order of hooks, `:before` and `:after`; short-circuit skipping every hook; rewriting by `:around` and by `prepare-request`; placement by inheritance.
- **Composition:** class caching (symbols and class objects), anonymity, direct superclasses, no added methods, thread safety, mixin redefinition, `invalid-mixins` cases, an inconsistent precedence order, no slot merging.
- **Dispatch:** pass-through for other request classes and for non-`request` requests, including the adapter's mixin.
- **Properties:** the bag; visibility in and out of inner layers, for immediate, streamed and promised responses.
- **`map-response`:** five shapes; laziness, the writer, a rejection, and an error in FUNCTION.
- **Timing:** clock order, the head of a stream, the resolution of a promise, errors.
- **Errors:** propagation unchanged, mapping, `:error-type`, `decline` to an outer handler, inner restarts before unwinding, cleanup after the decision, errors in inner hooks, `handle-error` specialization, warnings untouched.
- **The Clack round trip:**
  - immediate and streamed responses through the header and timing mixins (in both orders);
  - an error mapped inside the headers;
  - a gate's 403 still gets the headers;
  - env rewriting;
  - a Lack-style app as the primary;
  - the request read from inside the app;
  - the header merge table.

### M1: rpc-protocol adapter (middleware-protocol/rpc)

- An `rpc-request` (method, params, id, metadata) and a terminal around rpc-protocol's handler shape `(lambda (method params) → result)`.
- `rpc-handler handler` returns that shape for `rpc-serve`.
- An error mapping onto `rpc-error` codes through `handle-error`.
- Streaming handlers (`rpc-serve-stream`) follow the unary ones, with the stream as a deferred response shape.
- Unblocks the MCP and A2A servers' error mapping.

### M2: errors in deferred responses

**Done** (0.4.0, [PR #17](https://github.com/egao1980/middleware-protocol/pull/17)).

- `map-response-errors (response function)`: the error path of a deferred shape. FUNCTION gets a condition and returns `(values response handled-p)`. The method on T returns the response unchanged; a shape with no method keeps the 0.3.0 behaviour.
- `error-handler` returns `(map-response-errors inner-response fn)`. A condition of its type raised while the response is produced gets `handle-error` with the layer's request and the `decline` restart, as an immediate one. Its own replacement is not mapped again.
- middleware-backend-clack 0.2.0: a streaming body that fails before its head is answered with the replacement; after the head, conditions go on to the server.
- middleware-backend-blackbird 0.2.0: a rejected promise resolves with the replacement (`bb:catcher`); `decline` keeps the rejection. A promise of a streaming response gets the streaming path.
- Benchmark: system `middleware-protocol/bench`; results in Cost above.

### M3: CORS (`cors-handler`, middleware-cors)

**Gap:** no CORS anywhere in the stack. Flask-CORS, Spring `@CrossOrigin` and the npm `cors` package cover it. 0.1.0 (moved from middleware-protocol 0.2.0) left the spec in places ([middleware-cors#1](https://github.com/egao1980/middleware-cors/issues/1) to [#6](https://github.com/egao1980/middleware-cors/issues/6), [cl-stack#608](https://github.com/egao1980/cl-stack/issues/608)). 0.2.0 fixes them and moves the decisions onto `policy-protocol` (rule **rules-and-logic**, [logic.md](logic.md)).

**Yardstick:** the [WHATWG Fetch Standard](https://fetch.spec.whatwg.org/): 3.3 CORS protocol, 4.8 CORS-preflight fetch, 4.10 CORS check, and "CORS protocol and HTTP caches". Checklist (19 rows) and browser-side oracle: [cl-stack-demos `harness/middleware`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/middleware) (README, `src/oracle.lisp`). Flask-CORS parity is dropped.

**API** (`middleware-cors` 0.2.0, `src/cors.lisp`; the file header is the spec):

```lisp
(defclass cors-handler (handler) ())
;; initargs (accessor CORS-HANDLER-<name>), defaults:
;;   :cors-origins        :all       ; :all, a string or a list of strings
;;   :cors-methods        ("GET" "HEAD" "POST" "OPTIONS" "PUT" "PATCH" "DELETE")
;;   :cors-allow-headers  :all       ; or a list of names; "*" = spec wildcard
;;   :cors-expose-headers nil
;;   :cors-credentials    nil
;;   :cors-max-age        nil        ; seconds
;;   :cors-send-wildcard  nil        ; "*" for :all origins, never with credentials
;;   :cors-policy         nil        ; extra inner policy layer (policy-protocol)
;; Any value may be a function of the request.
(defgeneric cors-headers (handler request origin preflight-p)) ; → plist
(defgeneric cors-policy (handler request))   ; → policy-protocol policy / layered-policy
(defun cors-decision (handler request))      ; → CORS-DECISION
(defun explain-cors (handler request &optional stream)) ; → text (string or NIL)
;; CORS-DECISION readers: -origin -preflight-p -allowed-p
;;   -refusal (NIL :origin :method :headers) -allow-origin ("*", the origin, NIL)
;;   -vary-origin-p -policy -policy-decisions ((check . policy-protocol:decision) …)
```

**Policy vocabulary** (what `cors-policy` builds from the options, and what a `:cors-policy` layer may use; JSON / TOML through `policy-protocol/settings` `load-policy`, same model):

| Action | Resources | Context facts |
|---|---|---|
| `"origin"` | the `Origin` value, scheme and host lowercased | `(credentials)` when credentials are on; `(preflight)` on a preflight |
| `"method"` | `Access-Control-Request-Method` as sent (case-sensitive) | same |
| `"header"` | `Access-Control-Request-Headers` names, lowercased | same |

The options make the outer layer; `:cors-policy` is an inner layer, so it can only tighten (a forbid there refuses; its permits change nothing). Header formatting, list splitting, `Vary` merging and type checks stay plain Lisp.

**Behaviour** (Fetch section in brackets):

- It is an `:around` on `(cors-handler clack-request)`. Other request classes pass through.
- Origin: it is echoed as sent when allowed. An `Origin` that is not one serialized origin or `null` (two values, a space list, a path) is refused (3.3.4, RFC 6454 7.3). Another scheme or port is another origin.
- Methods compare byte for byte. GET, HEAD and POST pass unlisted. `Allow-Methods` lists the configured methods as written, with no upcasing (4.8 step 7.5, 2.2.1).
- `"*"` in methods / allow-headers is the wildcard when credentials are off and a plain name when they are on. `Authorization` needs listing by name (`:all` echoes it) (3.3.4, 3.3.5, 4.8 steps 7.5-7.7).
- Never `Allow-Origin: *` with credentials (4.10 step 3).
- Caches: a static `*` configuration (plain `:all`, `:cors-send-wildcard t`, no credentials) sends `*` on every response, `Origin` or not, with no `Vary`. Any other configuration sends `Vary: Origin` on every response that is not a preflight answer: allowed, refused, no `Origin`. Function values make the configuration dynamic; without `Origin` they are not called.
- A preflight (`OPTIONS` with `Origin` and `Access-Control-Request-Method`) is answered at once with 200, and the app does not run. A refused origin gets no CORS headers. A refused method gets the origin headers only. Max-Age goes only on preflight answers.
- A response that already has `Access-Control-Allow-Origin` is left alone. An existing `Vary` gets `, Origin` appended.
- A refused CORS request (origin, method or headers) signals `cors-request-refused` (a plain `condition`, `signal`). A `handler-bind` around `handle` can log `explain-cors` or the decision. Unhandled, nothing happens.

**Conditions:** `cors-option-error` is a `type-error`. Its readers are `cors-option-error-option` (the initarg, e.g. `:cors-max-age`) and `cors-option-error-function-p`. `type-error-expected-type` is a readable type (`(or null (integer 0))`), never an internal deftype, and the report names the option. At `make-instance` the restart is `store-value` (store a new value, checked again). For a function's value per request it is `use-value` (this request only). A circular option list is a `cors-option-error`, never a hang. `policy-protocol` / `logic-protocol` conditions pass through unwrapped.

**Locked:**

- Clack only, like `response-headers-handler`. Another transport gets its own method.
- Preflight status 200 (Flask-CORS and Spring; npm `cors` uses 204; the spec allows any ok status).
- Decisions (origin, method, headers, Allow-Origin form) go through `policy-protocol` on the default Datalog backend (`logic-backend-datalog` loads it).

**Out of scope:**

- the preflight cache (`Access-Control-Max-Age` is only passed on);
- Private Network Access (`Access-Control-Allow-Private-Network`);
- checking that configured origins are serialized origins (`"https://a.example/"` matches nothing);
- regex origins (use a glob in a `:cors-policy` or a function);
- per-route options (compose per route with `make-handler`);
- `(setf cors-handler-…)` checks.

**Tests:** a spec table (the demo's cases, each row names its Fetch section) plus the issue tests and one explanation test (refused origin and refused method).

**Contract:** [middleware-cors#7](https://github.com/egao1980/middleware-cors/pull/7) (draft): stubs, a 36-row spec table, issue and explanation tests. Upstream: [policy-protocol#2](https://github.com/egao1980/policy-protocol/issues/2) (`evaluate-policy` not thread-safe: lock for now), [policy-protocol#6](https://github.com/egao1980/policy-protocol/issues/6) (no literal pattern).

### Host / Origin guard (`origin-guard-handler`, middleware-cors 0.4.0)

**Gap:** every local HTTP server app (MCP Streamable HTTP, JSON-RPC over HTTP / SSE) needs a DNS-rebinding guard; mcp-backend-streamable-http had its own copy ([middleware-cors#18](https://github.com/egao1980/middleware-cors/issues/18)). Moved here with its test table; decisions on `policy-protocol`.

```lisp
(defclass origin-guard-handler (handler) ())
;; initargs: :origin-guard-allowed-hosts   names beyond localhost / 127.0.0.1 / [::1], or :any
;;           :origin-guard-allowed-origins exact origins; default: Origin must name the Host
;;           :origin-guard-policy          extra inner layer (only tightens)
(defun wrap-origin-guard (app &key allowed-hosts allowed-origins policy)) ; → Clack app
(defgeneric origin-guard-policy (handler request))   ; → layered policy
(defun origin-guard-decision (handler request))     ; → ORIGIN-GUARD-DECISION
;; readers: -allowed-p -refusal (NIL :host :origin) -reason -policy-decisions
;; conditions: origin-guard-refused (signalled, then 403), origin-guard-option-error (STORE-VALUE)
```

Refused: missing or malformed Host, a Host not in the list (with the bound port when the server has one), an Origin that is malformed, `null` or names another host. No Origin passes (non-browser clients). Used by rpc-backend-http 0.2.0 and rpc-backend-sse 0.2.0; mcp-backend-streamable-http moves to it ([#20](https://github.com/egao1980/mcp-backend-streamable-http/issues/20)).

**Credentials (0.4.0, [#17](https://github.com/egao1980/middleware-cors/issues/17)):** `:cors-credentials t` with `:cors-origins :all` is a `cors-credentials-origins-error`. `:all-with-credentials` opts in and never covers `null`.

### Metrics and health (`metrics-handler`, `health-handler`, middleware-metrics)

**Gap:** no `/metrics` or health endpoint ([middleware-protocol#7](https://github.com/egao1980/middleware-protocol/issues/7)). prometheus_client, Micrometer + Actuator and prom-client cover it. Done in [middleware-metrics](https://github.com/egao1980/middleware-metrics) 0.1.0 ([PR #1](https://github.com/egao1980/middleware-metrics/pull/1)).

```lisp
(make-handler '(metrics-handler health-handler error-handler clack-handler)
              :app #'app
              :metrics-backend backend      ; telemetry-protocol aggregating backend
              :metrics-route #'request-route ; default: the :route request property
              :ready-checks (list (cons "db" #'db-ok-p)))
(register-health-check handler "disk" #'disk-ok-p :kind :live)
```

- There is one histogram, `http.server.request.duration` (OTel HTTP conventions) → `http_server_request_duration_seconds{http_request_method, http_response_status_code, http_route}`. Its `_count` is the request count. Unknown methods are `_OTHER`. There is no route label when the route is unknown (never the raw path: unbounded series).
- `/metrics` is telemetry-protocol's `render-prometheus` on that backend (text 0.0.4; OpenMetrics when `Accept` asks). The default backend is `*telemetry-backend*` when it aggregates, so app instruments show up too.
- `/healthz` runs the liveness checks, and `/readyz` runs liveness then readiness. The answer is 200 or 503, with `[+]name ok` / `[-]name failed: reason` lines (Kubernetes style). NIL or an error fails a check, and each failure signals `health-check-failed`.
- Put `metrics-handler` outside `error-handler` so mapped 500s count. Conditions passing through are not recorded.

### Rate limits (`rate-limit-handler`, middleware-rate-limit)

**Gap:** no request rate limiting ([middleware-protocol#5](https://github.com/egao1980/middleware-protocol/issues/5)). slowapi, Resilience4j / Bucket4j and express-rate-limit cover it. Done in [middleware-rate-limit](https://github.com/egao1980/middleware-rate-limit) 0.1.0 ([PR #1](https://github.com/egao1980/middleware-rate-limit/pull/1)).

```lisp
(make-handler '(rate-limit-handler clack-handler)
              :app #'app
              :rate-limit '(100 60)          ; N per SECONDS per key, burst N
              :rate-limit-key #'client-address
              :rate-limit-store cache        ; any cache-protocol backend
              :rate-limit-policy 'extra-limits)
(check-rate-limit handler request)  ; → rate-limit-decision (takes tokens)
(explain-rate-limit decision)       ; → text
```

- Buckets are GCRA (a token bucket kept as one number) in the cache, updated with `cache-get` + `cache-cas` and a TTL on every write. That means no over-admit under concurrency, no leaked keys, and buckets that are Redis-shared across instances. The default clock is Unix time (datetime-protocol).
- Decisions go through policy-protocol, with two actions: `"limit"` (resource: route or path), whose permits carry `(limit N SECONDS)` obligations (all enforced), and `"request"` (resource: the key), forbidden on `(over-limit)`. The context facts are `(method m) (client a) (key k) (route r) (user u)`. The options make the outer layer; `:rate-limit-policy` is an inner layer that adds limits or forbids.
- A refused request gets 429 and `Retry-After`, and `rate-limited` is signalled. Counted responses get `RateLimit-Limit / -Remaining / -Reset / -Policy` (draft 06).

### Token gate (`token-gate-handler`, middleware-token-gate)

**Gap:** a local web app (a canvas, a notebook, a dev tool on 127.0.0.1) must answer only the person who started it. Jupyter's token login and VS Code server's connection token cover it. Moved out of rpc-backend-htmx 0.6.1 into [middleware-token-gate](https://github.com/egao1980/middleware-token-gate) 0.1.0 ([rpc-backend-htmx#20](https://github.com/egao1980/rpc-backend-htmx/issues/20)); rpc-backend-htmx 0.7.0 uses it.

```lisp
(make-handler '(token-gate-handler clack-handler)
              :app #'app
              :token-gate-token token        ; 32-512 chars of [A-Za-z0-9_-], once per run
              :token-gate-name "run-7")      ; cookie name + URL field
(token-gate-url "http://127.0.0.1:8080/" token :name "run-7")  ; open once
(token-gate-decision handler request)        ; → decision, location (uses nothing up)
```

- Two secrets: the bootstrap token travels in the one-time URL and is good for one exchange (303 to the clean URL); the cookie holds a separate 256-bit session secret (secrets-protocol), HttpOnly, SameSite=Strict. Constant-time compares; the bootstrap use is a locked test-and-set, so of concurrent exchanges exactly one wins.
- The rules are the policy `token-gate-policy` (rules `exchange`, `session-cookie`, `bad-exchange`, default `no-session`); a permitted exchange carries the `use-bootstrap` obligation.
- `token-gate-forbidden` (the 403) and `token-gate-answer` (the gate step) are generic: rpc-backend-htmx gives its error fragment and wraps the step in its request boundary so the gate fails closed. A request that is not a `clack-request` signals an error and never passes.
- **0.2.0, a URL that others can read** (the process list shows what a browser was started with). `:token-gate-lifetime` is the seconds the token is good for. With it, a token used a second time without a valid cookie ends the session: the cookie stops working and `token-gate-replayed` is called once. The gate cannot tell which of the two users is the right one (RFC 6749, 4.1.2). Without a lifetime a second use is a 403 as before. Users: rpc-backend-htmx 0.12.0 (`:token-lifetime`, `:on-token-replay`), ui-backend-webview 0.3.0.
- The CSP header did not move: rpc-backend-htmx entries may each set their own policy (#13), known only after the inner request ran, which a fixed `response-headers-handler` cannot carry.

### Cross-origin requests (`cross-origin-handler`, middleware-cross-origin)

**Status:** 0.1.0 published 2026-12-26 ([middleware-token-gate#2](https://github.com/egao1980/middleware-token-gate/issues/2), [rpc-backend-htmx#45](https://github.com/egao1980/rpc-backend-htmx/issues/45)). The Origin rule and its tests moved out of rpc-backend-htmx 0.9.0; the Host rule is new. 0.2.0 adds the rule for GET ([rpc-backend-htmx#43](https://github.com/egao1980/rpc-backend-htmx/issues/43)).

**Gap:** a page the user visits can post to any address the browser reaches. SameSite cookies do not separate ports or sibling subdomains, so neither the token gate nor a session cookie stops `http://localhost:3000`. DNS rebinding makes a foreign page same-origin.

```lisp
(defclass cross-origin-handler (handler) ())
;; initargs: :cross-origin-trusted-origins  NIL, a list of origins, or T (no Origin rule)
;;           :cross-origin-allowed-hosts    NIL (loopback names for a loopback peer), a list of names, or :any
;;           :cross-origin-public-paths     NIL, or paths other sites may GET: "/logo.png", "/assets/" (0.2.0)
(defun wrap-cross-origin (app &key trusted-origins allowed-hosts public-paths)) ; → Clack app
(defun cross-origin-decision (handler request))      ; → policy decision
(defun cross-origin-refusal (decision))              ; → NIL, :host or :origin
(defgeneric cross-origin-forbidden (handler request decision))     ; → the 403
(defgeneric cross-origin-answer (handler request))   ; → NIL or a response
```

- **Host**, every method: the name must be the server's. The app cannot learn the listen address (`:server-name` is the Host header), so the default looks at the peer: a server on loopback has only loopback peers.
- **Origin**, not GET / HEAD / OPTIONS: Go 1.25's `CrossOriginProtection`, Sec-Fetch-Site first, then Origin against Host.
- **GET and HEAD** (0.2.0, rule `cross-origin-fetch`): refused when Sec-Fetch-Mode is present and not `navigate`, and Sec-Fetch-Site is neither `same-origin` nor `none`. That is an `<img>`, a script's `fetch` or a WebSocket on another page, which until 0.1.0 ran any handler that answers GET. Links, `window.open`, GET forms and `<iframe>` are navigations and pass, so a handler that changes something still must not answer a GET. No Sec-Fetch headers: passes as before. A trusted origin and a public path are let through; an `<img>` sends no Origin, so images for other sites need a public path.
- **Who owns what.** Host names stay with `origin-guard-handler` (middleware-cors), which decides them here through its exported decision: one list of rules, four servers already on it. The Origin rule is this mixin's: it needs no names, so it works for any deployment. An API server with known names takes the guard; a web app takes this.
- **Users:** rpc-backend-htmx 0.11.0 (every app, `:trusted-origins`, `:allowed-hosts`; its assets are public paths) and session-protocol 0.3.0 (`session-handler` is a subclass).

**Demo:** cl-stack-demos `harness/htmx-context`, sections 6 and 8 to 10.

### Static files (`static-files-handler`, middleware-static)

**Gap:** no stack server can serve a directory ([middleware-protocol#6](https://github.com/egao1980/middleware-protocol/issues/6)). Starlette `StaticFiles`, Spring resource handlers and `express.static` cover it. First consumer: ui-flutter's `serve-shell` ([cl-stack#1200](https://github.com/egao1980/cl-stack/issues/1200)), which serves a Flutter web build from the listener that carries the wire. It is a general feature: a Flutter build is one tree among others.

**API** (`middleware-static` 0.2.0, `src/static.lisp`; the file header is the spec):

```lisp
(defclass static-files-handler (handler) ())
;; initargs (reader STATIC-FILES-HANDLER-<name>), defaults:
;;   :static-root           required   ; a pathlib PATH (local, memory, zip), a pathname or a string
;;   :static-prefix         "/"        ; "/static/" is "/static"
;;   :static-index          ("index.html") ; a name, a list tried in order, or NIL
;;   :static-hidden         nil        ; true: names that start with "." may be served
;;   :static-policy         nil        ; extra inner policy layer (policy-protocol)
;;   :static-cache-control  "no-cache" ; a string, NIL, or a function of the served name
;;   :static-etag           :content   ; :content (strong, SHA-256), :stat (weak, mtime-size), NIL
;;   :static-chunk-size     65536      ; largest octet vector in a body
(defun static-files-app (root &key app prefix index hidden policy cache-control etag chunk-size))
                                             ; → Clack app; no APP: 404, or 405 + Allow: GET, HEAD
(defgeneric static-files-answer (handler request))       ; → Clack response, or NIL (not served)
(defgeneric static-files-content-type (handler name))    ; → Content-Type value
(defgeneric static-files-policy (handler request))       ; → layered policy
(defun static-files-decision (handler request))          ; → STATIC-DECISION, or NIL
(defun explain-static-files (handler request &optional stream)) ; → text (string or NIL)
;; STATIC-DECISION readers: -name -allowed-p -refusal (NIL :malformed :traversal :policy)
;;   -policy-decision (policy-protocol:decision, NIL for a syntax refusal)
```

Three forms:

```lisp
;; a mixin in a stack: files under /static, the app for the rest
(make-handler '(response-headers-handler error-handler static-files-handler clack-handler)
              :app #'api-app
              :static-root #p"/srv/www/" :static-prefix "/static"
              :response-headers '(:x-frame-options "DENY"))

;; a plain Clack app
(stack-http-server:serve (static-files-app #p"/srv/www/"))

;; beside the wire: every path but the listener's own goes to the app
(make-wire-listener … :app (static-files-app build-directory
                                             :cache-control #'shell-cache-control))
```

**Policy vocabulary:** action `"serve"`, resource the root-relative name (`"assets/app.js"`, `"assets/"` for a directory, `""` for the root), context fact `(hidden)` when a segment starts with `.`. The options make the outer layer: default `(permit :id "served")` and, unless `:static-hidden`, `(forbid :id "hidden" :when (hidden))`. `:static-policy` is an inner layer, so it can only tighten. Path syntax and header parsing stay plain Lisp.

**Behaviour:**

- An `:around` on `(static-files-handler clack-request)`: the static answer when there is one, else the inner layers. GET and HEAD only; any other method, another request class, a path outside the prefix: passed on untouched.
- The path is the raw `:request-uri` up to `?`, never `:path-info` (each backend decodes that its own way). It is split at `/`, then each segment is percent-decoded once, as http-server-protocol's router does. The prefix matches by segments: `/static` does not cover `/staticfoo`.
- Refused before any filesystem call, on every OS and filesystem: a segment that does not decode (bad escape, invalid UTF-8, raw non-ASCII) or holds a control character (`:malformed`); an empty segment that is not the last, `.`, `..`, a decoded `/`, `\` or `:`, a trailing dot or space (`:traversal`). Nothing is normalised into a servable name.
- Then the policy (`:policy`), then the filesystem, only through pathlib's beneath operations: a link out of the root is `:escape`; a segment that is not the directory entry's own name, character for character, is `:alias` (another case, an 8.3 short name; on Windows also a device name or one of `* ? " < > |`, which elsewhere is a missing file). Pathlib's `path-escape-reason` decides: about the name (`:alias :device :character :trailing :colon :separator :nul`) is `:alias`; about the place (`:link :parent :absolute :outside`) or any other is `:escape`.
- A refused request signals `static-request-refused` and is then not served; its response is the one a missing file gets.
- A directory with a trailing `/` serves its first permitted index file; without one it is not served, and there is never a listing. Without the trailing `/`, and with an index file, the answer is 308 to the path plus `/`, rebuilt from the decoded segments, so it always starts with one `/`.
- A file: 200 with `Content-Type`, `Content-Length`, `ETag`, `Last-Modified`, `Accept-Ranges: bytes`, `Cache-Control`, `X-Content-Type-Options: nosniff`, in that order. `If-None-Match` (weak comparison, `*`) comes before `If-Modified-Since` (RFC 9110 13.2.2); the 304 carries the validators and `Cache-Control`. One byte range (`A-B`, `A-`, `-L`) gives 206 with `Content-Range`; an unsatisfiable one 416 with `bytes */N`; several ranges or a malformed value are ignored. `If-Range` takes a strong entity-tag or the exact date. HEAD is the GET without the body.
- Bodies are octet vectors. More than `:static-chunk-size` octets go out as a Clack streaming response in chunks of that size, read as they are sent.
- Content type: mime-protocol's `guess-type`; unknown is `application/octet-stream`; a compressed file (`app.js.gz`) is served as the compressed file it is, with no `Content-Encoding`; text types, JSON, XML and SVG get `; charset=utf-8` (canvas-protocol's rule). No type table here.

**Conditions:** `static-option-error` is a `type-error` with `static-option-error-option` (the initarg); the report names the option; restart `store-value` at `make-instance` and in `static-files-app`, the new value checked again. `static-request-refused` is a plain `condition` (`signal`) with `-request`, `-path` (raw), `-reason` (`:malformed :traversal :policy :escape :alias`) and `-decision`; its report never repeats the path. Filesystem errors other than "no such file" propagate (an `error-handler` outside maps them); policy-protocol, logic-protocol and pathlib conditions are not wrapped.

**Locked:**

| Decision | Choice | From |
|---|---|---|
| Home | new repo `middleware-static`, package `middleware-static` (`stack-middleware-static`), first release 0.1.0 | coordinator (owner's comment on the issue) |
| Requests | Clack requests (middleware-backend-clack); other classes pass through | coordinator |
| Forms | a mixin and a function returning a plain Clack app | coordinator (issue comment) |
| Filesystems | any pathlib directory: local, memory, zip | issue |
| Media types | mime-protocol `guess-type`, no local table | issue |
| ETag, Last-Modified, conditional GET, Range, HEAD | as above | issue |
| Traversal refused, dotfiles hidden by default | as above | issue |
| Path source | raw `:request-uri`, split then decoded once | contract author's reading (Hunchentoot's `:path-info` turns `%2f` into `/` and `%00` into NUL) |
| Refuse, never normalise | `.`, `..`, `//`, `\`, `:`, trailing dot or space are refusals on every OS | contract author's reading |
| Entry-name rule | each segment must be the directory entry's own name | contract author's reading (pathlib's beneath operations on Windows reached files under other spellings before 0.27.0; from then on only another case does, and the resolved path has the name on disk) |
| Hide / allow | policy-protocol, options' layer outside, `:static-policy` inside | contract author's reading of the rules-and-logic rule |
| Refusal | signalled as a plain condition, answered like a missing file | contract author's reading (as `cors-request-refused`) |
| What is not served | the mixin passes it to the inner layers; the app form answers 404, or 405 with `Allow` | contract author's reading |
| Directories | index files only, never a listing; 308 to the `/` form | contract author's reading (308 as the router) |
| ETag | strong, SHA-256 of the content (pathlib's hash); `:stat` and NIL as options | contract author's reading (canvas-protocol's asset ETag) |
| Cache-Control | `no-cache` by default; a function of the name for per-file rules | contract author's reading |
| `nosniff` | always sent | contract author's reading |
| Preconditions | `If-None-Match` before `If-Modified-Since`; `If-Match` and `If-Unmodified-Since` not evaluated | contract author's reading (RFC 9110 13.2.2) |
| Ranges | one range; several are ignored (the full 200) | contract author's reading |
| Bodies | one octet vector up to the chunk size, else streamed; the empty vector for no body | contract author's reading (what the Hunchentoot backend accepts) |
| Compressed files | served as they are, never `Content-Encoding` | contract author's reading |

**Out of scope (0.1.0):** directory listings; a fallback file for unknown paths (a single-page app gives `:app` an app that answers them); precompressed siblings and `Content-Encoding`; several ranges in one request; `If-Match` and `If-Unmodified-Since`; a cache of hashes (each response with a `:content` ETag hashes the file); `(setf static-files-handler-…)` checks.

**Tests** (584, Rove, tables with `deftest-parametrize`; each table runs on a memory, a local and a zip tree where the filesystem matters):

- **Paths (201):** served names and escapes; 116 hostile paths (`..` plain and escaped, single decoding, `%2f`, backslashes, `//`, drives and streams, trailing dot and space, malformed escapes and UTF-8, hidden names, missing names next to the root's siblings), each asserting the 404, no secret marker in the answer and the refusal reason; names a memory tree can hold and Windows cannot; device names; aliases and a junction or symlink out of the root on a real directory; the prefix table.
- **Serving (79):** media types (a Flutter web build's files), the 200's headers and their order, body shapes and chunking, a 3 MiB file whole and ranged, HEAD, other methods, directories, index files and the redirect, hidden names and the option, Cache-Control forms, ETag modes, files that vanish, concurrent requests.
- **Conditional and range (96):** `If-None-Match` and `If-Modified-Since` tables, their order, the 304's shape, the range tables (satisfiable, unsatisfiable, ignored), `If-Range`.
- **Handler (125):** option defaults, normal forms, 41 bad options, `store-value`; what reaches the inner app; the mixin with `response-headers-handler` and `error-handler`; a failing filesystem; refusals signalled and unhandled; decisions, the layered policy, explanations.
- **Sockets (83):** the app behind `http-server-protocol:serve` on the Hunchentoot backend, beside a second handler as `make-wire-listener … :app` mounts it; raw request lines for 58 hostile targets; headers on the wire, HEAD's `Content-Length`, 304, 206, 416, 308, 405; a 3 MiB file; keep-alive; the stack's HTTP client (http-backend-async on libuv); concurrent connections. A per-run token proves the server answering is the test's own ([http-server-protocol#105](https://github.com/egao1980/http-server-protocol/issues/105)).

Not run: http-server-backend-async (not installed where the contract was written), Woo (Unix only) and HTTP/2 (TLS). On Windows one test is skipped with its reason: pathlib cannot create a file symlink there, and a junction covers links. The symlink branch has not been run.

### Not a slice: the http client

The http client keeps `prepare-request` / `handle-response` and `:around` on `send` (D11). A mixin that serves both inbound and outbound specializes `handle` and `send` (a cookbook note, no adapter).

### Consumers

- **session-protocol S0b** (contract: [session-protocol#4](https://github.com/egao1980/session-protocol/pull/4)): `session-handler` is a mixin. `prepare-request` begins the session (request property `:session`). `finish-response` commits it and sets the cookie through `map-response`, so a streamed response commits before its body. The two-phase functions (`begin-session` / `finish-session`) stay the transport-neutral core.
- **rpc-backend-htmx#19:** the app becomes a `clack-handler`. Sessions, the client address (#15) and rate limits are mixins, inside the token gate.
- **Migration** ([rpc-backend-htmx#20](https://github.com/egao1980/rpc-backend-htmx/issues/20), done in rpc-backend-htmx 0.7.0): `htmx-app`'s token gate is middleware-token-gate's mixin. The CSP header stays the app's own outermost layer, since each entry may set its own policy (#13).

---

## Progress

### In progress

| Slice | Package | Notes |
|-------|---------|-------|
| M0 | middleware-protocol 0.1.0 | **Implemented, published 0.1.0** ([#1](https://github.com/egao1980/middleware-protocol/pull/1) merged; team-solve: 112 tests, 356 assertions). Contract, 112 tests. On the stubs, 108 tests fail; the 4 that pass cover the given parts (the condition tree, a user-defined CLOS handler, the required `:function` initarg). A throwaway reference implementation passes all 356 assertions, and ten mutations of it are each caught (2 to 16 failing assertions each) |
| M3 | middleware-cors | 0.1.0 published (moved from middleware-protocol 0.2.0). **0.2.0 contract** (draft): Fetch-spec conformant, decisions on policy-protocol, explanation API; fixes middleware-cors#1 to #6 and cl-stack#608 |
| Static files | middleware-static 0.2.0 | **Implemented, published 0.1.0, then 0.2.0** (as built below) ([middleware-protocol#6](https://github.com/egao1980/middleware-protocol/issues/6), [PR #1](https://github.com/egao1980/middleware-static/pull/1); team-solve). Contract: stubs, 584 tests. On the stubs 582 tests fail, each on the stub's "not implemented" error; the 2 that pass cover the given condition tree and a test skipped on Windows. Proof and mutation table below. An independent review and a test-first pass added 87 tests (671 in all): review notes below. Demo: [cl-stack-demos `harness/middleware-static`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/middleware-static) |

**Static files, proof of the contract** (SBCL 2.6.11, Windows 11; cl-stack-pathlib 0.26.0, mime-protocol 0.6.0, policy-protocol 0.6.1, http-server-backend-hunchentoot 0.6.5, http-backend-async 0.8.1, event-backend-libuv 0.2.14, rove 0.15.1). Before sealing, every assertion was seen to pass on the published stack: 582 of 584 tests, and all 584 (5171 assertions) once `.map` and `.otf` were registered in the image with `mime-protocol:add-type`. mime-protocol 0.6.1 has both types ([mime-protocol#39](https://github.com/egao1980/mime-protocol/issues/39)) and is the contract's floor. Found on the way: [cl-stack-pathlib#157](https://github.com/egao1980/cl-stack-pathlib/issues/157) (beneath operations on Windows), [http-server-protocol#107](https://github.com/egao1980/http-server-protocol/issues/107) (body shapes on Hunchentoot), [http-protocol#116](https://github.com/egao1980/http-protocol/issues/116) (no server-side parsers for `Range` and entity tags). Then one defect at a time was put in, and each is caught:

| Defect | Failing tests | Caught by (first) |
|---|---:|---|
| `..` and `.` not refused | 38 | `hostile-paths` ×26, `prefix`, `decisions` |
| Check on the raw text, decode after | 33 | `hostile-paths` ×24, `odd-names-are-never-served` |
| Segments decoded twice | 8 | `served-names` ×3, `hostile-paths` ×4 |
| `%2f` taken as a separator | 13 | `hostile-paths` ×8, `hostile-request-lines` |
| Backslash not hostile | 15 | `hostile-paths` ×10, `odd-names-are-never-served` ×3 |
| `:` not refused (drives, streams, devices) | 16 | `hostile-paths` ×12, `odd-names-are-never-served` ×2 |
| Trailing dot or space not refused | 15 | `hostile-paths` ×10, `odd-names-are-never-served` ×3 |
| Prefix matched as a string (`/static` ~ `/staticfoo`) | 20 | `prefix` ×6, `hostile-paths` ×6 |
| Root joined as a string (`/srv/www` ~ `/srv/www-secret`) | 4 | `hostile-paths` ×2, `hostile-request-lines` ×2 |
| Hidden check on the last segment only | 11 | `hostile-paths` ×6, `hidden-names-are-shown-on-request` |
| Entry-name check dropped (case, 8.3, `::$DATA`) | 17 | `aliases-of-a-name` ×11, `hostile-request-lines` ×5 |
| Links followed (plain operations, not beneath) | 18 | `a-link-out-of-the-root-is-not-followed`, `aliases-of-a-name` ×11 |
| ETag does not follow the content | 58 | `the-content-etag-follows-the-content`, `if-none-match` ×8 |
| 304 with a body | 18 | `if-none-match` ×8, `conditional-requests-over-the-wire` |
| `If-None-Match` strong comparison | 3 | `if-none-match` ×2, `conditions-with-the-stat-etag` |
| `If-None-Match: *` ignored | 6 | `if-none-match` ×2, `conditions-without-an-etag` |
| `If-Modified-Since` wins over `If-None-Match` | 1 | `if-none-match-comes-before-if-modified-since` |
| Range start off by one | 22 | `single-ranges` ×13, `ranges-over-the-wire` |
| Range end off by one | 17 | `single-ranges` ×8, `ranges-over-the-wire` |
| Suffix range wrong | 6 | `single-ranges` ×4, `a-large-file` |
| 416 without `Content-Range` | 9 | `unsatisfiable-ranges` ×7 |
| `If-Range` ignored | 11 | `if-range` ×9 |
| Whole file in one vector (no chunks) | 8 | `chunks` ×4, `a-large-file` |
| HEAD with a body | 6 | `head` ×4, `head-of-a-file-larger-than-a-chunk` |
| HEAD with `Content-Length: 0` | 9 | `head` ×4, `head-over-the-wire` |
| Directory listed | 10 | `directories` ×2, `a-directory-that-loses-its-index` |
| Redirect that starts with `//` | 9 | `a-redirect-never-leaves-the-site`, `directories` ×5 |
| Other methods served as GET | 17 | `other-methods-are-not-served` ×8 |
| Wrong type for `.wasm` | 4 | `media-types`, `a-flutter-web-build-over-the-wire` |
| Inner app not reached | 30 | `what-reaches-the-inner-app` ×16 |
| Inner app reached first | 346 | `what-reaches-the-inner-app` ×5, most serving tests |

A case-sensitive hidden check has no mutation: the rule is "starts with a dot", which has no case. The rows `/.ENV`, `/.Git/config` and `/SECRET~1` pin the neighbouring cases (a dot name under another case stays hidden; an 8.3 alias of a dot name is an alias).

**Static files, the review after verify** (an independent reviewer with a live image and real sockets; no request served content from outside the root or a hidden name). Fixed test-first in 0.1.0, 87 tests in `tests/review-test.lisp`, no sealed test changed:

- A streamed file that turns out shorter than the `Content-Length` already sent is an error, so the server closes the connection (before: the body ended short on a connection kept alive, and a pipelined answer was read as file content).
- Validators and body come from one view of the file: a file up to the chunk size is read once and its `:content` ETag is the hash of the octets sent; a larger one is stat, hash, first chunk, stat again, with one retry and then not served.
- A 416 is decided from the stat alone, unless the request carries an entity-tag (`If-None-Match`, `If-Range`), which a sealed test requires.
- The redirect copies the query only when it is a legal URI query in visible ASCII; otherwise there is no redirect.
- A relative `:static-root` is made absolute once, at `make-instance`.
- Options: a circular index list, the value of a `:static-cache-control` function (checked per use, `use-value`), header strings limited to visible ASCII, `reinitialize-instance` checked like `make-instance`, a root pathlib cannot read as a path is a `static-option-error`.

Open, the owner's to decide (0.1.0 keeps the contract's behaviour): `If-Modified-Since` takes the IMF-fixdate only, though RFC 9110 5.6.7 asks for all three date forms; `If-Range` with the `Last-Modified` date gives 206, though a one-second date is not a strong validator (13.1.5); a refused request is handed to the inner app with its raw path, so with a file-serving inner app the refusal is not final. Known costs: the `:content` ETag hashes the file for each response that needs a validator (100 MiB: 1.1 s): `:stat` for large files.

**As built in 0.2.0** ([middleware-static#2](https://github.com/egao1980/middleware-static/issues/2), on cl-stack-pathlib 0.27.0; 704 tests):

- The refusal reason of a `path-escape` follows `path-escape-reason` (rule above), at the stat, the open and the second stat. An 8.3 short name stays `:alias`.
- On Windows a device name or a character no name may hold now signals `:alias`; in 0.1.0 it was a 404 with nothing signalled.
- On SBCL on Windows the entry-name check is a `string=` with the resolved path, and no directory is listed. Elsewhere, and in memory and zip trees, the listing stays: macOS answers with the case asked for, and a followed link answers with its target.
- The hash of a `stat-beneath` result is a beneath read (pathlib 0.27.0).
- The syntax check on the request path still comes first and is unchanged.

**As built in 0.2.1** ([middleware-static#5](https://github.com/egao1980/middleware-static/issues/5); 705 tests): a link that stays in the root is followed only when the policy also permits the target's own name. Refused: reason `:policy`, and an index file is passed over. 0.1.0 and 0.2.0 asked about the requested name only, so a link served a hidden or forbidden file.

**As built in 0.2.2** ([middleware-static#7](https://github.com/egao1980/middleware-static/issues/7); 707 tests): entity-tags and byte ranges are read by http-protocol 0.14.0. A malformed member of `If-None-Match` is dropped and the rest still counts; white space around a range is allowed.

### Follow-ups

- [rpc-backend-htmx#20](https://github.com/egao1980/rpc-backend-htmx/issues/20): the token gate moved to middleware-token-gate 0.1.0 (rpc-backend-htmx 0.7.0); the CSP stays per entry in rpc-backend-htmx.
- [middleware-protocol#2](https://github.com/egao1980/middleware-protocol/issues/2): M2, errors in deferred responses, and the dispatch benchmark. Done in 0.4.0 ([#17](https://github.com/egao1980/middleware-protocol/pull/17)).
- [middleware-protocol#3](https://github.com/egao1980/middleware-protocol/issues/3): M0 follow-ups, done in 0.1.1 ([#8](https://github.com/egao1980/middleware-protocol/pull/8)): `decline-unavailable` (a reported `control-error`), `invalid-mixins` prints circular lists, a `use-value` restart on `invalid-mixins` (retries `handler-class` / `make-handler`), build errors signalled after the cache lock is released.
- [middleware-protocol#4](https://github.com/egao1980/middleware-protocol/issues/4): CORS (M3), contract [#9](https://github.com/egao1980/middleware-protocol/pull/9). CORS issues moved to middleware-cors ([#1](https://github.com/egao1980/middleware-cors/issues/1) to [#6](https://github.com/egao1980/middleware-cors/issues/6)); 0.2.0 on policy-protocol: M3 above.
