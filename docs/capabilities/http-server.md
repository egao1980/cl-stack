# http-server-protocol (wave-2)

**Issues:** [#93](https://github.com/egao1980/cl-stack/issues/93) · [#100](https://github.com/egao1980/cl-stack/issues/100)  
**Current (2026-12-26):** `http-server-protocol` **0.13.0**, Hunchentoot **0.9.0**, Woo **0.9.0**, HTTP/2 **0.12.1**, async **0.3.0**, `http-server-http1` **0.1.0**. Middleware is covered in [middleware.md](middleware.md).  
**Status:** the brief is **locked** (#100). It is a CLOS protocol with backends (not “pin Clack alone”).

`http-server-protocol` is the HTTP **server** side of the stack. Applications get one interface, and several accept-loop backends can run behind it. The client side stays in [`http-protocol`](http-protocol.md) / [`cl-stack-http`](https://github.com/egao1980/cl-stack-http).

Conventions are in [API.md](../API.md). Event loops: [event-protocol.md](event-protocol.md). JSON: [json-protocol.md](json-protocol.md).

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Shape** | **CLOS protocol plus backends** (same as http/event/json) | The issue started as “pin Clack only” and was upgraded. The stack rule is protocol → backend → facade |
| **App contract** | **[Clack](https://github.com/fukamachi/clack) env** (Lack-compatible) | Clack is the de-facto WSGI of Common Lisp, so we do not invent a second app plist. The protocol **owns the lifecycle and the CLOS types**. Apps are still `(lambda (env) → response)` Clack functions |
| **Middleware** | **[middleware-protocol](middleware.md)** (amended by [#427](https://github.com/egao1980/cl-stack/issues/427)): mixin classes with `:around` methods on `handle`. `middleware-backend-clack` turns a handler into a Clack app (`clack-app`) | Stack middleware (sessions, headers, timing, error mapping) is written once and applies to any handler, Clack app or otherwise. Lack stays importable for apps that want it: a Lack app or a Lack-built stack can be the primary of a `clack-handler` |
| **Default backend (A)** | **[Hunchentoot](https://github.com/edicl/hunchentoot)** through the Clack adapter | **Windows primary**, plus linux/darwin. It needs no libev, is mature, and suits development and portable production |
| **Second backend (B)** | **[Woo](https://github.com/fukamachi/woo)** | A fast Unix accept loop on **libev**. It shares its native library with `event-backend-libev` |
| **HTTP/2 backend** | **`http-server-backend-http2` 0.2.0** (same repo; zellerin `http2`) | TLS, or cleartext since 0.12.0 (below). It advertises `ENABLE_CONNECT_PROTOCOL`. CONNECT is dispatched on `process-end-headers` (not `peer-ends-http-stream`) |
| **Not wave-2 default** | Bare Clack without the protocol | Apps that want raw Clack can still use it. The stack's own interface goes through the protocol |
| **Selection DX** | ASDF plus `*http-server-backend*` | Load `http-server-backend-hunchentoot` (the default) or `…-woo`. There is no plugin registry |
| **JSON APIs** | `json-protocol` / `stack-json` in handlers | The cookbook shows a minimal JSON API over the protocol |
| **TLS terminate** | Backend-specific in wave-2; cookbooks prefer a reverse proxy | Full TLS accept is a follow-on (the cl-stack-ssl server path) |
| **WebSocket upgrade** | Outside this protocol: it belongs to `ws-protocol` / `ws-backend-websocket-driver` **0.4.4** | H1 Upgrade and H2 CONNECT live there. This backend is generic Clack |

This **supersedes** the wording of epic #93, “Non-goals: new server protocol reinventing Clack.” We **do not reinvent the Clack env**. We **do** add a thin CLOS server protocol, so that backends swap the way they do in the client stack.

---

## Bakeoff scorecard (#100)

Each option is scored from **1** (poor) to **5** (excellent) against what cl-stack needs.

| Criterion | Hunchentoot | Woo | “Clack pin only” |
|-----------|-------------|-----|------------------|
| Windows primary | **5** | **1** (libev) | **3** (depends on handler) |
| Unix perf / accept | **3** | **5** | n/a |
| Clack/Lack ecosystem | **5** (clack.handler.hunchentoot) | **5** (native Clack handler) | **5** |
| Overlay / native cost | **5** (pure Lisp + usocket) | **3** (libev overlay) | **4** |
| Aligns with event-backend-libev | **2** | **5** | **2** |
| Maintenance | **4** | **4** | **4** |
| **Wave-2 role** | **Default (A)** | **Second (B)** | reject as sole story |

**Verdict:** a protocol with **Hunchentoot as the default** and **Woo second (Unix)**. Clack is pinned as the app layer both backends speak. Middleware is [middleware-protocol](middleware.md) (Lack stays importable).

---

## Repo layout (locked)

Each layer has its own repo, following the event/http precedent:

| Layer | Repo |
|-------|------|
| Protocol + shared conformance | `egao1980/http-server-protocol` |
| Default backend A | `egao1980/http-server-backend-hunchentoot` |
| Second backend B (Unix) | `egao1980/http-server-backend-woo` |
| Optional thin facade (later) | `egao1980/cl-stack-http-server`, only if cookbooks need more than the protocol offers |

The wave-2 MVP may ship A and the protocol in one repo with two ASDF systems **only if** publishing stays simple. Prefer the split before the metapackage pin.

**Third-party imports** (`cl-stack-systems`): `clack`, `lack` (and the lack modules needed), `hunchentoot`, `woo` (and its deps). The first-party protocol and backends publish from their owning repos.

---

## Protocol surface

The package nickname is `stack-http-server` (system `http-server-protocol`).

### Value types

```lisp
;; App = Clack application
;;   (lambda (env) → (status headers body))   ; body = list of octets/strings | path | stream

(defclass http-server () ())          ; backend instance (listener)
(defvar *http-server-backend* nil)    ; factory / current backend object
```

The Clack `env` keys remain normative (`:request-method`, `:script-name`, `:path-info`, `:query-string`, `:headers`, `:raw-body`, `:remote-addr`, …). The protocol may expose thin accessors that read and write that plist. It must **not** define a parallel env schema.

### Generics / DX

```lisp
(defgeneric backend-make-server (backend &key host port app ssl-cert ssl-key backlog)
  (:documentation "Return a stopped HTTP-SERVER ready to START."))

(defgeneric start (server &key background)
  (:documentation "Bind/listen/accept. BACKGROUND T → return immediately (thread/loop)."))

(defgeneric stop (server &key soft)
  (:documentation "Stop accepting; SOFT drains when backend supports it."))

;; 0.11.0: one flag, the accessor RUNNING-P; backends set it with
;; (setf (running-p server) t) (no server-running-p / mark-running)
(running-p server)

;; Facade helpers (functions)
(defun serve (app &key (host "127.0.0.1") (port 8080) background
                       (backend *http-server-backend*))
  "Make + start. Returns SERVER.")

(defmacro with-server ((server app &rest keys) &body body)
  "START around BODY; STOP with unwind-protect.")
```

### Conditions

```text
http-server-error               ; http-server-error-message, http-server-error-cause
├── http-server-bind-error      ; address in use / permission
├── http-server-start-error
├── routing-error               ; router: 404 / 405 / 308 / 400 (below)
├── route-template-error, url-build-error
└── request-body-error          ; 413 / 400 / 415
```

0.11.0: one `cause` slot on the root, read with `http-server-error-cause` (`route-error-cause` and `request-body-cause` are gone). `http-server-not-running` is gone: it was never signalled.

### Conformance (shared tests)

- Start on an ephemeral port, then a `cl-stack-http` / `http-protocol` GET of `/` returns 200  
- POST a JSON body, the handler uses `stack-json:decode` / `encode`, and the data round-trips  
- `stop` is idempotent, and a second `start` after a stop works  
- Woo tests **skip on Windows** and on non-Unix CI
- Request body (#41): `check-echo-body` (14 B and 2 MiB, with Content-Length and chunked) on Hunchentoot and Woo. On HTTP/2: JSON, 1 MiB past the flow-control windows, an unread 1 MiB body, and an empty body  
- Mutual TLS per route (#42) on all three backends

---

## Backend notes

### A — Hunchentoot

- Implement it through `clack:clackup` / `clack.handler.hunchentoot`, **or** through a direct Hunchentoot easy-handler bridge that still accepts a Clack app. Prefer the Clack handler, so there is one app shape.
- It needs no libev. Windows CI must run A.

### B — Woo

- Use `clack.handler.woo`, or Woo directly with a Clack app.
- It depends on libev (a system package, or later an overlay shared with `event-backend-libev`).
- Document that it is Unix-only and is not the Windows default.

### Escape hatch

```lisp
;; Raw Clack still fine:
(clack:clackup #'my-app :server :hunchentoot :port 8080)
```

The protocol is the **stack default** for the cookbooks and the metapackage. It does not ban Clack.

---

## Cookbook (with impl)

A minimal JSON API:

```lisp
(asdf:load-system "http-server-backend-hunchentoot")
(asdf:load-system "json-protocol")

(defun app (env)
  (let* ((method (getf env :request-method))
         (path (getf env :path-info)))
    (cond
      ((and (eq method :get) (string= path "/health"))
       '(200 (:content-type "text/plain") ("ok")))
      ((and (eq method :post) (string= path "/echo"))
       (let* ((raw (alexandria:read-stream-content-into-string
                    (getf env :raw-body)))
              (data (stack-json:decode raw)))
         (list 200 '(:content-type "application/json")
               (list (stack-json:encode data)))))
      (t '(404 (:content-type "text/plain") ("nope"))))))

(stack-http-server:with-server (s #'app :port 8080)
  …)  ; hit with stack-http:get / post :json
```

---

## Named routes (0.5.0, http-server-protocol#15)

A router maps URL templates to handlers, and it is itself a Clack app. This is part of the gap-check epic #587. openapi-protocol#2 builds request binding on it.

```lisp
(let ((r (stack-http-server:make-router)))
  (stack-http-server:add-route r "/users/{id:int}" #'show-user :name "user")
  (stack-http-server:add-route r "/users/{id:int}" #'update-user :name "user-put" :method :put)
  (stack-http-server:url-for r "user" :id 42)      ; → "/users/42"
  (stack-http-server:serve (stack-http-server:router-app r) :port 8080))
```

| Decision | Choice |
|----------|--------|
| Template | `{name}`, `{name:int}`, and the converters `float`, `uuid`, `path`. A parameter is a whole segment (Starlette / OpenAPI braces). Converters are CLOS (`parse-route-value`, `format-route-value`, `register-route-converter`) |
| Match order | Werkzeug's order: static, then int / float / uuid, then string, then path, then mounts, with backtracking. This is a fixed per-segment order with no layered rules, so it is a trie walk outside the logic family. Per-route access rules are middleware on policy-protocol |
| Methods | A keyword, a list, or `T`. GET answers HEAD. A 405 carries `Allow` |
| Trailing slash | Werkzeug strict slashes: `/users/` answers `/users` with a 308, and `/about` does not answer `/about/` |
| Percent-encoding | Split the raw `:request-uri` path, then decode each segment (encoding-protocol). `%2F` stays in its segment. Werkzeug decodes first: that is the one difference |
| Mounts | `mount` a router (with a namespace, `url-for "ns:name"`) or a Clack app (`:script-name` / `:path-info`) under a prefix template |
| Handler env | `:route`, `:route.template`, `:route.params`, `:route.router`, and an `:on-match` hook (e.g. the middleware `:route` property for metrics and rate limits) |
| Upper layers | The `route-properties` plist, `map-routes` (full template and qualified name), `route-parameters` (name, key, converter) |
| Errors | The `routing-error` tree, `route-conflict` (restart `replace-route`), `route-template-error`, `url-build-error`. `use-value` is offered on `match-route` / `url-for`. `router-app` answers through the generic `routing-error-response (condition env)` (0.11.0, http-server-protocol#84): specialise it for your own response or condition class |
| Parity | Werkzeug 3.1 gold: 46 matches and 11 builds (`tests/parity/werkzeug_gold.py`) |

---

## Request body and mutual TLS (0.7.0, http-server-protocol#41, #42)

| Decision | Choice |
|----------|--------|
| Request body | Every backend provides `:raw-body` (a binary stream that ends at the body's end, chunked too), `:content-length` (NIL when chunked) and `:content-type`. HTTP/2 collects the stream's DATA frames before the app runs |
| Client certificate | Each TLS backend takes `:ssl-client-ca` and `:ssl-client-verify` (`:required` by default, or `:optional`). The env gets `:ssl-client-cert` (DER octets) and `:ssl-client-verified`. The accessors are `env-client-cert` and `client-cert-verified-p`. The certificate is not parsed: there is no X.509 in crypto-protocol yet (crypto-protocol#16) |
| Per route | Pass `:client-cert :required` to `add-route` / `mount`. A missing or unverified certificate gets a 403 `application/problem+json` (RFC 9457). It is one flag per route, so no policy-protocol. Richer rules (by subject, issuer) go through policy-protocol middleware |
| Known gaps | Woo: a body whose first write is exactly 1 MiB gets no reply (#43). A request pipelined after a chunked body is dropped (fast-http, #36) |

## Reading the request body (0.8.0, http-server-protocol#12)

| Decision | Choice |
|----------|--------|
| API | `request-body-octets` (simple octet vector) and `request-body-text` (string) read `:raw-body` once: `:content-length` octets when known, else to the end (chunked). Transports call these; no copied readers |
| Limit | `:max-bytes`, default `*max-request-body-bytes*` (8 MiB), NIL = none. A known length past it fails before reading; a chunked body stops at limit + 1 |
| Charset | `:encoding`, else the Content-Type charset (`request-charset`, mime-protocol), else UTF-8; decoded by encoding-protocol |
| Errors | `request-body-error` (an `http-server-error`) with a status slot: `request-body-too-large` 413, `request-body-incomplete` 400, `request-body-decode-error` 400 (`use-value`), `request-body-unknown-charset` 415. `request-body-error-response` builds the plain-text reply |
| Users | rpc-backend-http, rpc-backend-sse, a2a-backend-jsonrpc, a2a-backend-httpjson, mcp-backend-streamable-http |

## Request media type check (0.10.0, http-server-protocol#64)

| Decision | Choice |
|----------|--------|
| Predicate | `(request-media-type-p env pattern)`: `:content-type` parsed by `mime-protocol:parse-media-type`, matched by `mime-protocol:media-type-match-p`. Case-insensitive, request parameters ignored, pattern parameters must match, `type/*` and `*/*`, no `+json` suffix match. Missing, empty or unparsable → NIL. Body not read |
| Readers | `:require-type pattern` on `request-body-octets` / `request-body-text`; a mismatch signals before the body is read |
| Condition | `request-body-unsupported-media-type` (a `request-body-error`, status 415): `request-body-expected-media-type`, `request-body-content-type`. Restart `continue` reads the body anyway. `request-body-error-response` builds the 415 reply |
| Users | rpc-backend-http 0.3.1, rpc-backend-sse 0.3.1, mcp-backend-streamable-http 0.6.0 (415 on any POST that is not `application/json`) |

## Async backend (http-server-backend-async 0.1.0, http-server-protocol#49)

A first-party HTTP/1.1 backend on the stack's own I/O: `(serve app :backend (make-async-backend))`.

| Decision | Choice |
|----------|--------|
| API | `make-async-backend (&key ssl-client-ca ssl-client-verify max-workers read-timeout)` → `async-backend`; server class `async-server`. Defaults: 100 workers, 20 s read / write timeout, backlog 128 |
| I/O | io-socket `socket-listen` / `socket-accept`, one acceptor thread; one libuv loop per server (event-backend-libuv) as its lifetime anchor; each connection is one `event-protocol:submit` task on a concurrency-protocol thread, running its whole keep-alive life with blocking stream I/O |
| Wire | http-protocol 0.12.0: `read-request-head`, `request-body-framing`, length / chunked body streams, `make-chunked-output-stream`, `write-response-head`. No parser in the backend (one exception: repeated `Content-Length`, until http-protocol#114) |
| Cap | A semaphore of `max-workers` permits. Over the cap the acceptor waits and new connections queue in the kernel backlog; no 503 |
| TLS | `cl+ssl` context + `cl-stack-ssl:apply-tls-defaults`; handshake inside the connection task. Missing cert / key files → `http-server-start-error` at `start` |
| Errors | Head / framing errors → the codec's status (400, 431, 501, 505), `Connection: close`, app not called. App error before the head → 500; after it → no last chunk, connection closed, one log line. Bind → `http-server-bind-error` |
| Stop | `stop` closes the listener and shuts down every connection; `:soft t` lets busy ones finish their reply first |
| Gaps | `:remote-addr` / `:remote-port` NIL (io-protocol#82); `:path-info` not decoded (http-server-protocol#98); mutual TLS test and default-backend decision (#99) |
| Demo | `cl-stack-demos/harness/http-server-async` |

---

## Request span, cleartext HTTP/2, read timeout (0.13.0, http-server-protocol#128, #97, #62, #112)

| Decision | Choice |
|----------|--------|
| Request span | Every backend opens one `http.server.request` span (telemetry-protocol) around the app, delayed responses included: `with-request-span`, `note-response-status`. An app's own spans are its children |
| Text of an app error (0.18.0, [#154](https://github.com/egao1980/http-server-protocol/issues/154)) | Not in the span (`exception.type` only) and not in the log line (`error=<type>`): it can hold a token or content of the request. `(setf *log-app-error-text* t)` adds it to the log, redacted and at most 1000 characters; `*record-exception-messages*` NIL wins. `url.path` has no query string, and neither has `target` in the log lines since 0.19.0 ([#156](https://github.com/egao1980/http-server-protocol/issues/156)): dropped, not masked. An app that wants it in the log writes `:query-string` itself |
| Log | log-protocol lines from every backend, same text and fields (peer, method, target, trace and span id): `log-app-error`, `log-refused-request`, `log-server-event`. `:log` in `serve` is the stream; NIL = the global log backend |
| Cleartext | HTTP/2 backend with neither `:ssl-cert` nor `:ssl-key`; one of the two alone is an error. The first octets decide: HTTP/2 preface (prior knowledge) or HTTP/1.1. No `Upgrade: h2c` (gone in RFC 9113) |
| HTTP/1.1 code | System `http-server-http1`, `serve-connection`: any binary stream, no threads or sockets of its own. Used by the async backend and the cleartext port |
| Read timeout | `make-http2-server-backend :read-timeout` (20 s, NIL = none): time without data in a request body. The stalled stream gets `RST_STREAM CANCEL`; a connection that is silent as a whole is closed |
| HTTP/2 flow control (0.16.0, [#157](https://github.com/egao1980/http-server-protocol/issues/157)) | The app's write waits until the client's window lets it out, under `:write-timeout`; meanwhile the connection's other frames are read and later requests queue. A tunnel, or an app writing from its own thread, does not wait yet ([#166](https://github.com/egao1980/http-server-protocol/issues/166)) |
| HTTP/2 stream limit (0.16.0, [#167](https://github.com/egao1980/http-server-protocol/issues/167)) | `make-http2-server-backend :max-concurrent-streams` (100, NIL = none); one more gets `REFUSED_STREAM` |
| TLS context | Hunchentoot, Woo and async take theirs from `cl-stack-ssl:make-tls-server-context`; it sets the session id context, so a client with a certificate can resume its session |
| Helpers (0.12.0) | `response-body-length` (Content-Length of a Clack body, or NIL), `wait-until-stopped` |
| Stopped body | A request body the client stops sending is `request-body-timeout` in the app, 408 when the app does not handle it (0.14.0, #132): async, Hunchentoot (`:read-timeout`, 20 s), HTTP/1.1 on the cleartext listener |
| Host | `host` in the env's `:headers` is the `:authority` over HTTP/2; a differing or missing name is 400. `:server-port` is the listener's port on every backend (#134) |
| Gaps | Over TLS: Hunchentoot has no read timeout (#140), async closes without the 408 (#141). Woo's TLS ends without close_notify (#137) |
| Demo | `cl-stack-demos/harness/http-server-cleartext` |

---

## Whose trace? (0.17.0, http-server-protocol#150)

| Decision | Choice |
|----------|--------|
| Default | An incoming `traceparent` is ignored: anyone can send one. Each request is a trace of its own |
| Turn it on | `(serve app :trust-trace-context t)` for every client, or a function of the request (`:remote-addr`, `:request-uri`, `:headers`), such as "comes from our proxy". An error in it counts as no |
| Baggage | `(request-baggage env)` → what the client claims. The server uses it for nothing |
| Backends | All four |
| Demo | `cl-stack-demos/harness/trace-propagation` |

---

## Has the client gone? (0.16.0, http-server-protocol#147)

`(request-peer-closed-p env)` → whether the client has closed its connection, and as second value whether the server can tell. For long work whose result nobody would read.

- http-server-backend-async 0.5.0 answers, over TLS too. Hunchentoot, Woo and HTTP/2 say "not known".
- A client that closes only its sending side counts as gone, as in Go's `net/http`.
- User: mcp-backend-streamable-http 0.11.0 (a hang-up cancels a 2026-07-28 request).

## Non-goals (this wave)

- A full ASGI/HTTP2 server stack  
- Production Woo hardening and multi-worker supervisors  
- Replacing the Clack env with a new app DSL  
- Server-side WebSocket framing (owned by `ws-protocol`)  
- Built-in TLS as the default deploy story (proxy-first)

---

## Implementation tasks

- [x] #100 Brief and bakeoff (this doc)
- [x] Import Clack/Lack/Hunchentoot/(Woo) into `cl-stack-systems` (#114)
- [x] `http-server-protocol`, the Hunchentoot backend, GHCR and pins (#115)
- [x] Woo backend (Unix) with CI that skips on Windows (#116)
- [x] Cookbook and smoke test (SBCL × Hunchentoot; a Woo Ubuntu job): [http-server.md](../cookbooks/http-server.md)

The child issues are #114 / #115 / #116 under #93.
