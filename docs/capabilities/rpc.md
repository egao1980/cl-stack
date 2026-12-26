# rpc-protocol (P1)

**Issues:** [#170](https://github.com/egao1980/cl-stack/issues/170) · related [#106](https://github.com/egao1980/cl-stack/issues/106)  
**Current** `rpc-protocol` **0.4.0**, `rpc-protocol-json` **0.2.0**, stdio **0.9.0**, http **0.3.0**, sse **0.3.0**.
**Status:** wave-1 **done**: modes **0.2.0**, JSON-RPC codec **0.1.0**, in-process **0.1.0**, stdio/http/sse **0.1.1**. Cookbook: [rpc.md](../cookbooks/rpc.md)

`rpc-protocol` defines the shapes a remote call can take (its modes). Codecs and transports are separate packages:

```text
rpc-protocol          modes: call-response / notify / call-stream / client-stream / bidi-stream
    ├── rpc-protocol-json     JSON-RPC 2.0 codec
    ├── rpc-protocol-grpc     gRPC binding (rpc-transport over grpc-protocol)
    └── rpc-backend-*         JSON-RPC transports (inprocess / stdio / http / sse)
```

The gRPC **wire** (channel / status / HTTP/2 / C-core) stays in [`grpc-protocol`](grpc.md). Call it through `rpc-protocol-grpc`.

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Separation** | Modes ≠ codec ≠ process ≠ gRPC wire | Process owns the OS side. The protocol owns call shapes. Encodings are format packages. |
| **Modes** | `:call-response` `:notify` `:call-stream` `:client-stream` `:bidi-stream` | AG-UI, A2A streams and gRPC map onto these. `rpc-invoke` dispatches. |
| **JSON-RPC** | [`rpc-protocol-json`](https://github.com/egao1980/rpc-protocol-json) | `{jsonrpc:"2.0",…}` only. Do not wrap AG-UI. |
| **gRPC** | [`rpc-protocol-grpc`](https://github.com/egao1980/rpc-protocol-grpc) | An adapter. The backends stay `grpc-backend-http2` / `grpc-backend-native`. |
| **Default transport (A)** | `rpc-backend-inprocess` — **done** | Tests and same-image unary calls |
| **Transport (B)** | `rpc-backend-stdio` | The MCP default: newline-delimited JSON-RPC over [process-protocol](process.md) |
| **Transport (C)** | `rpc-backend-http` | POST `application/json`. The client uses http-protocol, the server uses Clack. |
| **Transport (D)** | `rpc-backend-sse` | JSON-RPC messages as SSE `data:` lines, for MCP Streamable HTTP and A2A streams |
| **Async** | Promises on event-protocol | Matches the http-protocol DX |

The default stream methods on `rpc-transport` signal unimplemented, so unary transports keep working.

## Repo layout

| Layer | Repo |
|-------|------|
| Protocol (modes + codec GFs) | [`egao1980/rpc-protocol`](https://github.com/egao1980/rpc-protocol) **0.2.0** |
| JSON-RPC 2.0 codec | [`egao1980/rpc-protocol-json`](https://github.com/egao1980/rpc-protocol-json) **0.1.0** |
| gRPC binding | [`egao1980/rpc-protocol-grpc`](https://github.com/egao1980/rpc-protocol-grpc) **0.2.0** |
| In-process (A) | [`egao1980/rpc-backend-inprocess`](https://github.com/egao1980/rpc-backend-inprocess) **0.1.0** |
| stdio (B) | [`egao1980/rpc-backend-stdio`](https://github.com/egao1980/rpc-backend-stdio) **0.1.2**. **0.2.0 locked** ([H3d](cl-stack-code.md#h3d--locked)): the server answers parse errors, bad envelopes and batches and keeps serving. The client reads on a thread (responses by id, notifications, server requests, timeouts). `make-stdio-pipe` / `make-stdio-rpc-pair` give in-process round trips. |
| HTTP POST (C) | [`egao1980/rpc-backend-http`](https://github.com/egao1980/rpc-backend-http) **0.1.2** |
| SSE (D) | [`egao1980/rpc-backend-sse`](https://github.com/egao1980/rpc-backend-sse) **0.1.2** |

## Protocol surface

```lisp
(defclass rpc-transport () ())
(defclass rpc-codec () ())
(defclass rpc-stream () ())
(defvar *rpc-transport* nil)
(defvar *rpc-codec* nil)

(defparameter +rpc-interaction-modes+
  '(:call-response :notify :call-stream :client-stream :bidi-stream))

(defun rpc-call (method params &key timeout id transport) …)
(defun rpc-notify (method params &key transport) …)
(defun rpc-call-stream (method params &key timeout id metadata transport) …)
(defun rpc-client-stream (method &key timeout id metadata transport) …)
(defun rpc-bidi-stream (method &key timeout id metadata transport) …)
(defun rpc-send (stream message &key) …)
(defun rpc-recv (stream &key timeout) …)   ; :eof when peer is done
(defun rpc-close (stream-or-transport &key) …)
(defun rpc-invoke (method params &key mode timeout id metadata transport) …)

(defun rpc-serve (handler &rest options &key transport &allow-other-keys) …)        ; 0.3.0: options → backend
(defun rpc-serve-stream (handler &rest options &key transport &allow-other-keys) …)
(defvar *rpc-principal* nil)   ; 0.3.0: the caller, bound by the serving transport

;; codec GFs — methods live in rpc-protocol-json (and later codecs)
(defun encode-request (method params &key id codec) …)
(defun encode-notification (method params &key codec) …)
(defun encode-response (result &key id codec) …)
(defun encode-error-response (code message &key id data codec) …)
(defun decode-message (source &key codec) …)
```

Stdio framing (backend B) is **newline-delimited** JSON-RPC, as in MCP. Length-prefix framing is an optional escape hatch.

## Shared JSON-RPC checks (rpc-protocol-json 0.2.0)

Transports classify bodies and replies through one place ([rpc-protocol-json#9](https://github.com/egao1980/rpc-protocol-json/issues/9)):

```lisp
(defun classify-request (text &key (batch t) (params :any))) ; → (values kind value code)
;; kind :request / :notification / :batch (list of (kind value)) / :error (wire answer, -32700 / -32600)
;; params :any | :structured (object or array, JSON-RPC 4.2) | :object
(defun response-result (message))          ; result, or RPC-ERROR for any other shape
(defun encode-condition-response (condition &key id)) ; RPC-ERROR keeps its code; else -32603
(defvar *expose-internal-errors* nil)      ; T: condition text on the wire
```

Server apps of rpc-backend-http / rpc-backend-sse 0.2.0 also refuse (before the handler) a Host / Origin that does not name the server (403, `middleware-cors:wrap-origin-guard`, keys `:allowed-hosts` / `:allowed-origins`) and a Content-Type other than `application/json` (415). stdio follows in [rpc-backend-stdio#33](https://github.com/egao1980/rpc-backend-stdio/issues/33).

## Transport failures (rpc-protocol 0.4.0)

Handle the most specific condition first.

```lisp
(handler-case (stack-rpc:rpc-call "list" nil :transport client :timeout 5)
  (stack-rpc:rpc-timeout () :timeout)
  (stack-rpc:rpc-transport-error () :disconnected)
  (stack-rpc:rpc-error (condition) (stack-rpc:rpc-error-code condition)))
```

A timeout is a transport error. Both inherit the message, code and data
from `rpc-error`. An error response sent by the peer stays outside the
transport hierarchy. A timeout alone cannot tell you whether the peer
executed the request, so check that repeating the call is safe.

Stdio 0.8.0 keeps its existing condition names. `stdio-rpc-timeout`
inherits from `rpc-timeout` and `stdio-rpc-peer-closed` inherits from
`rpc-transport-error`. The [stdio demo](https://github.com/egao1980/cl-stack-demos/tree/main/harness/rpc-stdio-serve) exercises all three handlers.

Stdio 0.9.0: `rpc-notify` to a peer that is gone signals
`stdio-rpc-peer-closed`, as `rpc-call` does. Under `rpc-serve :dispatch
:reader` an `rpc-call` on the same transport is refused at once, from any
thread; use `:serial` or `:concurrent`. Failing handlers, refused lines and
read or write failures are logged through `log-protocol`, without params or
line text.

## Who is calling (rpc-protocol 0.3.0)

- `*rpc-principal*`: the caller as the serving transport authenticated them (opaque, `equal`-comparable; never the raw credential). `NIL` = anonymous.
- The transport binds it around each handler call, in the handler's thread, from its own auth step only. rpc-backend-http / rpc-backend-sse 0.3.0: `:authenticate`, a function of the Clack env → principal or `NIL`, called once per request after the checks. `NIL` is served anonymously; refusing is a gate's job (middleware in front).
- Handlers read it and never take a principal from the payload. A handler that hands work to another thread captures it first.
- `rpc-serve` passes its other options to `backend-rpc-serve`. Backend generic lambda lists are unchanged; an option a backend does not take is an error.
- rpc-protocol-grpc 0.3.0: the same `:authenticate`, a function of the incoming call (`grpc-protocol:grpc-accept-stream`; read its metadata) → principal or `NIL`, called once per call in the handler's thread. Its `rpc-serve` returns the stop function and the `grpc-server`.
- Not yet: stdio and in-process do not authenticate.

## Non-goals

- Colocating JSON-RPC or gRPC inside `rpc-protocol`
- JSON-RPC-over-gRPC
- Absorbing `grpc-backend-*` into `rpc-protocol-grpc`
- Service discovery / IDL compiler
