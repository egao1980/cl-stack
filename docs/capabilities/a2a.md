# a2a-protocol (P1)

**Issues:** [#186](https://github.com/egao1980/cl-stack/issues/186)  
**Current (2026-12-06):** `a2a-protocol` **0.2.0**, jsonrpc **0.2.2**, httpjson **0.2.1**.  
**Status:** wave-1 **done**. It shipped as `a2a-protocol` **0.2.0** + jsonrpc **0.2.1** + httpjson **0.2.0** + grpc **0.2.0**; the current versions are jsonrpc **0.2.2** and httpjson **0.2.1**. It has a CLOS Agent Card and Task, and three binding backends.

[A2A](https://a2a-protocol.org/latest/specification/) is a Linux Foundation protocol for agents talking to other agents. It complements MCP, which covers tools and data, and AG-UI, which covers the user.

The official bindings are JSON-RPC 2.0 over HTTP+SSE, gRPC (protobuf) and HTTP+JSON REST.

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | One `a2a-protocol` developer experience. The bindings are backends. |
| **Default backend (A)** | `a2a-backend-jsonrpc`. It uses rpc-protocol over HTTP and sse-protocol. |
| **Backend (B)** | `a2a-backend-grpc`. It uses `rpc-protocol-grpc` on the path `/lf.a2a.v1.A2AService/*`. In wave-1 the payloads are JSON objects: the official proto is not compiled. |
| **Backend (C)** | `a2a-backend-httpjson`. It is REST/JSON on http-protocol. |
| **Card** | Served at `/.well-known/agent-card.json`, with the alias `agent.json`. Over gRPC the card comes from a local `:agent` / `:card`, or from `GetExtendedAgentCard`. |

## Repo layout

| Layer | Repo |
|-------|------|
| Protocol | [`egao1980/a2a-protocol`](https://github.com/egao1980/a2a-protocol) |
| JSON-RPC (A) | [`egao1980/a2a-backend-jsonrpc`](https://github.com/egao1980/a2a-backend-jsonrpc) |
| gRPC / protobuf (B) | [`egao1980/a2a-backend-grpc`](https://github.com/egao1980/a2a-backend-grpc) |
| HTTP+JSON (C) | [`egao1980/a2a-backend-httpjson`](https://github.com/egao1980/a2a-backend-httpjson) |

## Protocol surface

```lisp
(defclass a2a-backend () ())
(defclass agent-card () ())
(defclass a2a-task () ())
(defclass a2a-message () ())    ; parts: text / file / data
(defclass a2a-artifact () ())
(defvar *a2a-backend* nil)

(defgeneric fetch-agent-card (backend url &key))
(defgeneric serve-agent-card (backend card &key))
(defgeneric send-message (backend message &key task-id blocking))
(defgeneric stream-message (backend message &key on-event))
(defgeneric get-task (backend task-id &key))
(defgeneric cancel-task (backend task-id &key))
(defgeneric resubscribe-task (backend task-id &key on-event))
```

A task moves from `submitted` to `working`, and then ends in one of `completed`, `failed`, `canceled`, `rejected` or `input-required`.

Callers (a2a-protocol 0.3.0): a binding passes the authenticated caller as `dispatch-a2a-method … :principal`. A local agent shows a task only to its creator and serves the extended card only to an authenticated caller. The task store is locked and capped. `returnImmediately` runs the handler in the background (`:executor`). 0.4.0: `make-a2a-agent :task-ttl` drops terminal tasks that old on access and insert (NIL = keep). 0.5.0: `serve-a2a` runs each call as `rpc-protocol:*rpc-principal*` (bound by the transport's `:authenticate`) and passes its options to `rpc-serve`; a2a-backend-jsonrpc / a2a-backend-httpjson 0.3.0 take `:authenticate` on their apps and client `:headers`. a2a-backend-grpc 0.3.0: `serve-a2a` on `grpc-a2a-listen` takes the same `:authenticate` (a function of the gRPC call), clients send credentials with `make-grpc-a2a-backend :metadata`; the wire is the A2A JSON as UTF-8 octets (not the a2a.proto messages yet), A2A errors travel as gRPC statuses, unary methods only ([rpc-protocol-grpc#8](https://github.com/egao1980/rpc-protocol-grpc/issues/8)).

## Restarts and retry (a2a-protocol 0.6.0)

Every operation offers `use-value`. `a2a-protocol:retry` is offered only where `(a2a-backend-retryable-p backend)` is true: a transport backend, where the request may not have arrived. The in-memory `a2a-agent` gets none, because a second call would run its handler again.

`with-auto-retry` follows `*a2a-retry-policy*` (`make-a2a-retry-policy :max-attempts :delay :retryable-p`). The default is three attempts, no delay, and only errors `a2a-retryable-p` accepts: `a2a-transport-error`. An answer from the agent (task not found, unsupported) is not retried. After the last attempt the error reaches the caller. A backend signals `a2a-transport-error` (transport condition as `:cause`) or adds an `a2a-retryable-p` method for its transport's conditions.

A handler's error leaves the task `failed` with the condition's text as its status message, in blocking, streaming and background mode. A blocking or streaming caller still gets the error; in the background it is a warning. `use-value` around the handler supplies a result in its place.

Demo: [`cl-stack-demos` `harness/a2a-retry`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/a2a-retry).

## Wire types (a2a-protocol 0.8.0)

The wire types are `stack-schema:defschema` classes ([schema-protocol](schema.md) 0.3.6): one slot list per type gives the wire name, legacy aliases and omit rule. `encode-*` / `decode-*` are `dump` / `parse` over them. The JSON is the same as 0.7.0.

- Parts are three classes under `a2a-part`: `a2a-text-part`, `a2a-file-part`, `a2a-data-part`. `make-text-part`, `make-file-part`, `make-data-part` keep their keywords. `a2a-part-text` and the other readers answer NIL on another part kind.
- `encode-part` is a generic function; `decode-part` is exported. A caller's own part kind is a `defschema` subclass with an `encode-part` method.
- A part has exactly one of `text`, `raw`, `url`, `data`, else `a2a-error` -32602. A data part holding JSON `false` (NIL) or `null` (`:null`) round-trips.
- A wrong-typed field in a decoded object is -32602 too, with the schema error as `:cause`.
- Pre-1.0 names still decode: `message_id`, `context_id`, `task_id`, `reference_task_ids`, `mimeType`, `"kind":"text"`, role `"user"`.

Demo: [`cl-stack-demos` `harness/a2a-wire`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/a2a-wire).

## Non-goals (wave-1)

- Push-notification webhooks
- A second public API per binding. All backends implement the same generic functions.
