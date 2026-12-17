# sse-protocol (P1)

**Issues:** [#184](https://github.com/egao1980/cl-stack/issues/184)  
**Current (2026-12-17):** `sse-protocol` **0.2.0**, `sse-backend-http` **0.2.0**, `sse-backend-clack` **0.1.1**.  
**Status:** wave-1 is **done** (`sse-protocol` **0.1.1** and the http/clack backends **0.1.1**). The cookbook is [sse.md](../cookbooks/sse.md).

`sse-protocol` implements W3C / WHATWG Server-Sent Events (`text/event-stream`): a server pushes a stream of events to a client over one HTTP response. MCP Streamable HTTP, A2A `message/stream` and the AG-UI default transport all share it.

SSE is not a [serdes](serdes.md) format. It is **framing** around `data:` payloads that are already encoded (JSON-RPC, AG-UI events, …).

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Shape** | CLOS protocol plus backends | Same as http/event. The protocol owns the event value and its encoding and decoding. |
| **Default backend (A)** | `sse-backend-http` | The client side: it consumes a GET/POST through the [http-protocol](http-protocol.md) Gray or async body |
| **Second backend (B)** | `sse-backend-clack` | The server side: it emits events from a Clack app on [http-server-protocol](http-server.md) |
| **Framing** | In the protocol, not in the backends | `id` / `event` / `data` (multi-line) / `retry` / comments / `Last-Event-ID` |
| **Async** | Promises on event-protocol | Matches the http-protocol interface for a long-lived GET |

## Repo layout

| Layer | Repo |
|-------|------|
| Protocol + framing + conformance | [`egao1980/sse-protocol`](https://github.com/egao1980/sse-protocol) **0.1.1** |
| Client (A) | [`egao1980/sse-backend-http`](https://github.com/egao1980/sse-backend-http) **0.1.1** |
| Server (B) | [`egao1980/sse-backend-clack`](https://github.com/egao1980/sse-backend-clack) **0.1.1** |

## Protocol surface

The package nickname is `stack-sse`.

```lisp
(defclass sse-event ()
  ((id :initarg :id :initform nil :accessor sse-event-id)
   (event :initarg :event :initform nil :accessor sse-event-type)
   (data :initarg :data :initform "" :accessor sse-event-data)
   (retry :initarg :retry :initform nil :accessor sse-event-retry)))

(defclass sse-backend () ())
(defvar *sse-backend* nil)

(defgeneric encode-sse-event (event &key))
(defgeneric decode-sse-block (string &key))
(defgeneric backend-read-sse-event (backend stream &key))
(defgeneric backend-write-sse-event (backend stream event &key flush))
(defgeneric backend-open-sse (backend url &key last-event-id headers timeout))
(defgeneric backend-serve-sse (backend handler &key))

(defun read-sse-event (stream &key (backend *sse-backend*)) …)
(defun write-sse-event (stream event &key (backend *sse-backend*) flush) …)
(defun open-sse (url &key last-event-id headers timeout (backend *sse-backend*)) …)
```

Conditions: `sse-error` is the base, with `sse-decode-error` and `sse-protocol-error` under it.

## Limits and reconnect (sse-protocol 0.2.0, sse-backend-http 0.2.0)

- Reader limits: `*sse-max-line-length*` (8 MiB), `*sse-max-event-size*` (16 MiB), `*sse-max-data-size*` (16 MiB). Each is a special, a `make-sse-reader` option and a `read-sse-event` key; NIL = no limit. Past one: `sse-parse-limit-error` (an `sse-decode-error` and an `sse-limit-error`), restart `skip-event`.
- A binary stream is decoded as UTF-8 with replacement (encoding-protocol). `retry:` takes ASCII digits only.
- `write-sse-event-with-keepalive`: an app write under the keepalive lock.
- Backends swap the reader and close hook with `(setf sse-connection-reader)` / `(setf sse-connection-closer)`.
- Client: only 200 + `text/event-stream` is a stream; 204 ends it; reconnect delay within `*sse-reconnect-min-ms*` .. `*sse-reconnect-max-ms*`, with backoff; `close-sse` wakes a waiting reader.

## Non-goals

- WebSocket EventSource polyfill
- AG-UI protobuf *payload* encoding (that is protobuf-protocol + ag-ui-backend-protobuf)
- Owning JSON-RPC message types (rpc-protocol)
