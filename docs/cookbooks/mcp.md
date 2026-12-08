# Cookbook: MCP (tools / resources / prompts)

**Audience:** you want to speak [MCP](https://modelcontextprotocol.io/specification/2026-07-28/) as a host or as a server. For the Common Lisp tools server built on it, see [lisp-mcp.md](lisp-mcp.md).

| Piece | Package | OCI |
|-------|---------|-----|
| Protocol | [`mcp-protocol`](https://github.com/egao1980/mcp-protocol) | **0.3.1** |
| stdio | [`mcp-backend-stdio`](https://github.com/egao1980/mcp-backend-stdio) | **0.2.0** |
| Streamable HTTP | [`mcp-backend-streamable-http`](https://github.com/egao1980/mcp-backend-streamable-http) | **0.3.0** |

The brief is [mcp.md](../capabilities/mcp.md) (#185). JSON-RPC comes from [`rpc-protocol`](rpc.md), so do not invent a second codec. The library speaks two eras: modern **`2026-07-28`** (the default) and legacy **`2025-11-25`**. Do **not** treat `2025-06-18` as supported.

```lisp
(cl-repo:load-system "mcp-protocol" :version "0.3.1")
(cl-repo:load-system "rpc-backend-inprocess" :version "0.1.0")
```

---

## 1. Minimal tools server (in-process)

```lisp
(asdf:load-system "mcp-protocol")
(asdf:load-system "rpc-backend-inprocess")

(let* ((server (make-instance 'mcp-protocol:mcp-server
                              :name "demo" :version "0.1.0"))
       (transport (rpc-backend-inprocess:make-inprocess-rpc-transport))
       (client (make-instance 'mcp-protocol:mcp-client :transport transport)))
  (mcp-protocol:register-tool
   server (mcp-protocol:make-mcp-tool
           "ping"
           :description "pong"
           :handler (lambda (args)
                      (declare (ignore args))
                      "pong")))
  (mcp-protocol:serve-mcp server :transport transport)
  (mcp-protocol:mcp-initialize client)   ; discover; non-retryable error → initialize
  (mcp-protocol:call-tool client "ping" (mcp-protocol:json-object)))
```

Calling `call-tool` on the **server** object skips the wire and goes straight to the catalog and the handler. When a handler returns a string, it becomes a `tool-result` with `text` content.

Resources and prompts work the same way:

```lisp
(mcp-protocol:register-resource
 server (mcp-protocol:make-mcp-resource
         "memo://hi" :name "hi"
         :handler (lambda (res) (declare (ignore res)) "hello")))
(mcp-protocol:read-resource client "memo://hi")
```

A tool's `input-schema` is a JSON object. `validate-tool-arguments` goes through `schema-protocol-json` **≥0.1.1**.

---

## 2. Stdio (Inspector-compatible)

The stdio backend speaks newline-delimited JSON-RPC on stdin/stdout. A client can also spawn the server through `process-protocol`.

```lisp
(asdf:load-system "mcp-backend-stdio")
(asdf:load-system "process-backend-uiop")
(mcp-backend-stdio:use-stdio-mcp-backend)

;; client — :probe t runs mcp-initialize (discover, then legacy if needed)
(let ((client (mcp-protocol:mcp-connect
               :command '("my-mcp-server") :probe t)))
  (mcp-protocol:list-tools client)
  (mcp-protocol:call-tool client "ping" (mcp-protocol:json-object)))

;; server on *standard-input* / *standard-output*
(let ((server (make-instance 'mcp-protocol:mcp-server :name "demo" :version "0.1.0")))
  (mcp-protocol:register-tool
   server (mcp-protocol:make-mcp-tool "ping" :handler (lambda (args)
                                                        (declare (ignore args))
                                                        "pong")))
  (mcp-protocol:mcp-serve server))
```

---

## 3. Streamable HTTP

There is a single MCP endpoint.

- The client POSTs JSON-RPC. With `Accept: text/event-stream`, the JSON body comes back wrapped as an SSE `message` event.
- GET answers **405**, which the spec allows.
- The client sends `MCP-Protocol-Version`, `Mcp-Method` and `Mcp-Name` (the tool or prompt name, or the resource URI).
- A legacy `Mcp-Session-Id` is echoed.

```lisp
(asdf:load-system "mcp-backend-streamable-http")
(asdf:load-system "http-backend-dexador")
(asdf:load-system "http-server-backend-hunchentoot")
(mcp-backend-streamable-http:use-streamable-http-mcp-backend)
(http-server-backend-hunchentoot:use-hunchentoot-backend)
(setf http-protocol:*http-backend*
      (http-backend-dexador:make-dexador-backend))

(let ((server (make-instance 'mcp-protocol:mcp-server :name "demo" :version "0.1.0")))
  (mcp-protocol:register-tool
   server (mcp-protocol:make-mcp-tool "ping" :handler (lambda (args)
                                                        (declare (ignore args))
                                                        "pong")))
  (mcp-protocol:mcp-serve server :host "127.0.0.1" :port 8080))

(let ((client (mcp-protocol:mcp-connect :url "http://127.0.0.1:8080/" :probe t)))
  (mcp-protocol:call-tool client "ping" (mcp-protocol:json-object)))
```

The MUST rules of the spec that are covered:

- An `Origin` header that is present and not allowed gets **403**. Set `:allowed-origins` on `make-mcp-app`. The default matches `Host`.
- A mismatch between the headers and the body gets JSON-RPC **`-32020`** with HTTP **400**.
- A notification POST (one with no `id`) gets **202** with an empty body.

---

## 4. Server notifications, templated resources (0.3.0)

A server sends notifications through whatever path its backend gives it. On stdio that is the serving stream, from any thread. Over HTTP it is the SSE response of the current request.

```lisp
;; inside a tool handler: progress for the request's _meta.progressToken
(mcp-protocol:send-progress server 1 :total 3 :message "indexing")
;; log messages, filtered by the level the client set with logging/setLevel
(mcp-protocol:mcp-log server "warning" "image entered the debugger" :logger "repl")
;; sent only if the client subscribed (resources/subscribe or subscriptions/listen)
(mcp-protocol:notify-resources-updated server "memo://7/body")
```

A resource template with a `:handler` serves `resources/read` for every URI that matches it. `{var}` matches no `/`, `{+var}` matches anything, and values are percent-decoded:

```lisp
(mcp-protocol:register-resource-template
 server (mcp-protocol:make-mcp-resource-template
         "memo://{id}/body" :name "memo" :mime-type "text/plain"
         :handler (lambda (uri vars)
                    (declare (ignore uri))
                    (format nil "memo ~A" (cdr (assoc "id" vars :test #'string=))))))
```

| Backend | Out-of-request notifications | In-request notifications |
|---------|------------------------------|--------------------------|
| `mcp-backend-stdio` ≥ 0.2.0 | yes (`mcp-server-notifier`; lines are written under one lock) | yes |
| `mcp-backend-streamable-http` ≥ 0.3.0 | no (no GET stream) | SSE `message` events before the result. They are dropped for a JSON response |

Your own backend sets `mcp-server-notifier` while it serves, or binds `*mcp-notifier*` around one request.

---

## Dual-era

| Era | Revision | Handshake |
|-----|----------|-----------|
| **Modern** (default) | `2026-07-28` | stateless `_meta` and `server/discover`, with `resultType` |
| **Legacy** | `2025-11-25` | `initialize` and `notifications/initialized` |

The client prefers discover. On a retryable `-32022` `UnsupportedProtocolVersion` it retries with a listed version. On **any** other discover error (FastMCP 3 uses `-32602`) it sends `initialize`. It caches the era for the lifetime of the process or origin.

---

## Spec GFs (protocol, even if I/O is thin)

The protocol has generic functions for all of these: tools / resources / prompts / templates · completions · subscriptions · sampling · elicitation · roots · logging · progress · MRTR `input_required`.

- OAuth stays at the transport level.
- The sampling host is `ai-agent-protocol/mcp:make-mcp-sampling-handler`. See the [ai-agent cookbook](ai-agent.md).
- The canary is [`mcp-parity`](https://github.com/egao1980/mcp-parity): Lisp ↔ FastMCP 3 and the official Node SDK v2, over stdio and Streamable HTTP.

---

## What not to do

- Don’t wrap `cl-mcp`. This protocol is the reusable wire. The Lisp tools server is [`lisp-mcp`](lisp-mcp.md), built on it.
- Don’t invent a second JSON-RPC. Use `rpc-protocol` and `rpc-backend-*`.
- Don’t treat `2025-06-18` as a supported era.
- Don’t put blackboard, KSAR or workspaces here. See [blackboard.md](../capabilities/blackboard.md).
- Don’t load `llm-protocol/mcp`. Sampling lives in `ai-agent-protocol/mcp`.
