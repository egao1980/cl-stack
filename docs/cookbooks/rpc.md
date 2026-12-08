# Cookbook: RPC (`rpc-protocol`)

**Audience:** you want JSON-RPC 2.0 over in-process calls, stdio, HTTP POST or SSE. This is the wire that MCP, A2A and similar protocols sit on.

| Piece | Package | OCI |
|-------|---------|-----|
| Protocol (`stack-rpc`) | [`rpc-protocol`](https://github.com/egao1980/rpc-protocol) | **0.2.0** |
| JSON-RPC 2.0 codec | [`rpc-protocol-json`](https://github.com/egao1980/rpc-protocol-json) | **0.1.0** |
| In-process | [`rpc-backend-inprocess`](https://github.com/egao1980/rpc-backend-inprocess) | **0.1.0** |
| stdio | [`rpc-backend-stdio`](https://github.com/egao1980/rpc-backend-stdio) | **0.1.2** |
| HTTP POST | [`rpc-backend-http`](https://github.com/egao1980/rpc-backend-http) | **0.1.2** |
| SSE | [`rpc-backend-sse`](https://github.com/egao1980/rpc-backend-sse) | **0.1.2** |
| gRPC binding | [`rpc-protocol-grpc`](https://github.com/egao1980/rpc-protocol-grpc) | **0.2.0** |
| gRPC canary | [`grpc-parity`](https://github.com/egao1980/grpc-parity) | Lisp calls grpcio (CI-only) |

The brief is [rpc.md](../capabilities/rpc.md) (#170). The modes live on the protocol, JSON-RPC is a **codec**, and transports are backends. This is **not** AG-UI, which sends typed events and never a JSON-RPC envelope.

```lisp
(cl-repo:load-system "rpc-protocol" :version "0.2.0")
(cl-repo:load-system "rpc-protocol-json" :version "0.1.0")
(cl-repo:load-system "rpc-backend-inprocess" :version "0.1.0")
```

---

## 1. In-process (tests / same image)

```lisp
(asdf:load-system "rpc-backend-inprocess")

(rpc-protocol:rpc-serve
 (lambda (method params)
   (cond ((equal method "echo") params)
         (t (error 'rpc-protocol:rpc-method-not-found)))))

(rpc-protocol:rpc-call "echo" "hi")
;; ⇒ "hi"
```

Loading the system binds `*rpc-transport*`. `rpc-notify` is fire-and-forget on the same handler.

---

## 2. Stdio (newline JSON-RPC over a subprocess)

This is MCP’s local default. The framing is **newline-delimited** JSON-RPC, not length-prefix.

```lisp
(asdf:load-system "rpc-backend-stdio")
(asdf:load-system "process-backend-uiop")

(let ((tx (rpc-backend-stdio:make-stdio-rpc-transport
           :command '("sbcl" "--script" "scripts/echo-server.lisp"))))
  (rpc-protocol:rpc-call "echo" "hi" :transport tx))
```

To serve on `*standard-input*` / `*standard-output*` (or on `:input` / `:output` streams):

```lisp
(rpc-protocol:rpc-serve
 (lambda (method params)
   (if (equal method "echo") params
       (error 'rpc-protocol:rpc-method-not-found)))
 :transport (rpc-backend-stdio:make-stdio-rpc-transport))
```

With `:command` you need `process-protocol:*process-backend*` bound.

---

## 3. HTTP POST

The client goes through `http-protocol`. The server is a Clack app.

```lisp
(asdf:load-system "rpc-backend-http")
(asdf:load-system "http-backend-dexador")
(asdf:load-system "http-server-backend-hunchentoot")

(http-server-backend-hunchentoot:use-hunchentoot-backend)
(setf http-protocol:*http-backend*
      (http-backend-dexador:make-dexador-backend))

(http-server-protocol:with-server
    (s (rpc-backend-http:make-rpc-app
        (lambda (method params) (declare (ignore method)) params)
        :path "/rpc")
       :host "127.0.0.1" :port 8080)
  (rpc-protocol:rpc-call "echo" "hi"
    :transport (rpc-backend-http:make-http-rpc-transport
                :url "http://127.0.0.1:8080/rpc")))
```

You can also call `rpc-serve` on an `http-rpc-transport`. It binds Hunchentoot if `*http-server-backend*` is nil.

---

## 4. JSON-RPC-over-SSE

You POST a JSON-RPC request. The reply is one SSE `message` event whose `data:` is the JSON-RPC response. MCP Streamable HTTP and A2A `message/stream` use this.

```lisp
(asdf:load-system "rpc-backend-sse")
(asdf:load-system "sse-backend-http")
(asdf:load-system "sse-backend-clack")
(asdf:load-system "http-backend-dexador")
(asdf:load-system "http-server-backend-hunchentoot")

(http-server-backend-hunchentoot:use-hunchentoot-backend)
(setf http-protocol:*http-backend*
      (http-backend-dexador:make-dexador-backend))

(http-server-protocol:with-server
    (s (rpc-backend-sse:make-rpc-sse-app
        (lambda (method params) (declare (ignore method)) params)
        :path "/")
       :host "127.0.0.1" :port 8080)
  (rpc-protocol:rpc-call "echo" "hi"
    :transport (rpc-backend-sse:make-sse-rpc-transport
                :url "http://127.0.0.1:8080/")))
```

The client needs `sse-protocol:*sse-backend*` bound (`sse-backend-http`). `rpc-serve` does not forward `:host` / `:port`. Use `make-rpc-sse-app`, or `backend-rpc-serve` with those keys.

---

## Modes

| Mode | GF | Wave-1 transports |
|------|----|-------------------|
| `:call-response` | `rpc-call` | All four |
| `:notify` | `rpc-notify` | All four |
| `:call-stream` / `:client-stream` / `:bidi-stream` | `rpc-call-stream` / … | The default methods signal unimplemented |

`rpc-invoke` dispatches on `:mode`. gRPC maps 1:1, except for `:notify`, which has no wire equivalent. From an agent-wire backend, go through [`rpc-protocol-grpc`](https://github.com/egao1980/rpc-protocol-grpc), not `grpc-protocol`.

---

## What not to do

- Don’t wrap AG-UI in JSON-RPC. The official HTTP shape is `POST RunAgentInput`, answered with an SSE stream of typed events.
- Don’t copy a second JSON-RPC codec into MCP/A2A backends. Call the `rpc-protocol` generic functions.
- Don’t put framing in `process-protocol`. Framing belongs to this layer.
- Don’t call `grpc-protocol` from an agent-wire backend. `rpc-protocol-grpc` is the adapter.
