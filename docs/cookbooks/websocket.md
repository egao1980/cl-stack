# Cookbook: WebSocket client (browser / websockets → ws-protocol)

**Audience:** people who know the browser `WebSocket`, or Python [`websockets`](https://websockets.readthedocs.io/) / [`websocket-client`](https://websocket-client.readthedocs.io/), and want the same recipes on the Lisp stack.

**Packages:**

| Layer | Analogue | Lisp |
|-------|----------|------|
| Protocol / facade | browser `WebSocket` | [`ws-protocol`](https://github.com/egao1980/ws-protocol) (`ws` nick) |
| H1 Upgrade backend | websocket-client | [`ws-backend-websocket-driver`](https://github.com/egao1980/ws-backend-websocket-driver) · [`http-backend-winhttp`](https://github.com/egao1980/http-backend-winhttp) |
| H2 Extended CONNECT | (rare in Python) | [`http-backend-async`](https://github.com/egao1980/http-backend-async) **0.2.3+** |
| Canary | websockets / `ws` echo | [`ws-parity`](https://github.com/egao1980/ws-parity) (H1 echo and close 1000) |

The capability brief, with the RFCs and the CLOS transport split, is [ws-protocol.md](../capabilities/ws-protocol.md). Pins are in [QUICKSTART](../QUICKSTART.md).

```lisp
(cl-repo:load-system "ws-protocol" :version "0.4.2")
;; H1 Upgrade + H2 CONNECT server:
(cl-repo:load-system "ws-backend-websocket-driver" :version "0.4.3")
;; or Windows native H1:
;; (cl-repo:load-system "http-backend-winhttp" :version "0.1.4")
;; H2 Extended CONNECT client (event-loop):
;; (cl-repo:load-system "http-backend-async" :version "0.2.19")
```

---

## Quickstart map

| Browser / Python | ws-protocol | Notes |
|------------------|-------------|--------|
| `new WebSocket(url)` | `(ws:connect url)` / `ws:with-connection` | Blocking. Bind `*ws-backend*` or pass `:backend` |
| `ws.send(text)` | `(ws:send conn text)` | Use `:type :binary` for octets |
| `ws.onmessage` | `(ws:on conn :message fn)` | Also `:open` `:close` `:error` `:pong` |
| `ws.close()` | `(ws:close conn)` | |
| `ws.readyState` | `(ws:ready-state conn)` | `:connecting` `:open` `:closing` `:closed` |
| subprotocols | `:protocols '("chat")` on connect / client | |
| headers / auth | `:headers` / `:auth` | Basic and Bearer go through `inject-auth-headers` |
| async connect | `(ws:connect-async url)` | Returns a Blackbird promise. The **async backend** is native to the event loop |
| HTTP/1.1 Upgrade | `:transport :http/1.1` | driver · WinHTTP |
| HTTP/2 Extended CONNECT | `:transport :http/2` | Async only. The peer must send `ENABLE_CONNECT_PROTOCOL` |
| auto | `:transport :auto` | Prefers `:http/2` when the backend lists it |

---

## 1. Local echo (H1 Upgrade)

A runnable demo that starts a Clack echo server and a client:

```bash
# from a ws-backend-websocket-driver checkout with deps installed
ros -l scripts/demo.lisp
```

The minimal shape of the API:

```lisp
(asdf:load-system "ws-backend-websocket-driver")
(let ((backend (ws-backend-websocket-driver:make-websocket-driver-backend)))
  (ws:with-connection (conn "ws://127.0.0.1:19000/echo"
                            :backend backend
                            :transport :http/1.1)
    (ws:on conn :message (lambda (msg) (format t "← ~A~%" msg)))
    (ws:send conn "hi")
    (sleep 0.2)))
```

`wss://` uses cl+ssl. For production TLS, use the `cl-stack-ssl` overlay (see QUICKSTART and the `#35` smoke test).

---

## 2. Transport preference

The work is split between CLOS layers, the same way `http-protocol` splits the HTTP version:

| Preference | Wire |
|------------|------|
| `:http/1.1` | RFC 6455 Upgrade |
| `:http/2` | RFC 8441 Extended CONNECT (`:method CONNECT`, `:protocol websocket`) |
| `:auto` | Prefer `:http/2` if `backend-ws-transports` lists it |

```lisp
(backend-ws-transports backend)           ; e.g. (:http/1.1) or (:http/2)
(backend-supports-ws-transport-p b :auto)
(make-http2-websocket-connect-headers "wss://ex/chat" nil :protocols '("chat"))
```

Asking a backend for a transport it does not have signals `ws-transport-not-available`. Examples: WinHTTP with `:http/2`, or async with `:http/1.1`.

---

## 3. Extended CONNECT (async, event-loop)

`http-backend-async` **0.2.3+** runs the handshake and the DATA frames on `register-io`, with the same TLS WANT_* handling and H2 pump as HTTP. There is no BT frame reader.

```lisp
(cl-repo:load-system "http-backend-async" :version "0.2.19")
(cl-repo:load-system "event-backend-libuv" :version "0.2.2")

(setf http-backend-async:*event-backend-maker*
      (lambda () (event-backend-libuv:make-libuv-backend)))

(let* ((backend (http-backend-async:make-async-backend))
       (client (ws-protocol:make-ws-client backend :transport :http/2))
       (conn (ws-protocol:connect backend client "wss://example.com/ws"
                                  :transport :http/2)))
  (ws-protocol:on-event conn :message #'print)
  (ws-protocol:send-text conn "hi")
  (ws-protocol:close-connection conn))
```

Prefer **`connect-async`** when you already own an event loop. Do **not** call the blocking `connect` on the loop thread.

The demo script:

```bash
HTTP_ASYNC_WS_H2_URL=wss://… ros -l scripts/demo-ws.lisp   # in http-backend-async
```

The peer must advertise `SETTINGS_ENABLE_CONNECT_PROTOCOL=1`. If it does not, you get `ws-transport-not-available`, which is acceptable for a smoke test.

The live tests are gated by `HTTP_ASYNC_WS_H2_LIVE=1` or `:http-async-ws-h2-live`, checked through `feature-or-env-enabled-p`.

---

## 4. WinHTTP (Windows H1)

```lisp
(cl-repo:load-system "http-backend-winhttp" :version "0.1.4")
(let* ((b (http-backend-winhttp:make-winhttp-backend))
       (c (ws-protocol:make-ws-client b :transport :http/1.1)))
  (ws-protocol:connect b c "wss://echo.websocket.events/"))
```

The live test is gated by `WINHTTP_WS_LIVE=1`. WinHTTP does the Upgrade only. It does not do RFC 8441.

---

## 5. Events & errors

| Event | Handler args (typical) |
|-------|-------------------------|
| `:open` | none |
| `:message` | text string or binary octets |
| `:pong` | payload octets |
| `:close` | `&key code reason` |
| `:error` | condition |

| Condition | When |
|-----------|------|
| `ws-handshake-error` | bad Upgrade / CONNECT status |
| `ws-connection-error` | I/O / TLS |
| `ws-transport-not-available` | backend/transport mismatch or no ENABLE_CONNECT |
| `unsupported-operation` | e.g. WinHTTP ping, proxy P2 |

---

## 6. H2 Extended CONNECT server (0.4.0)

`:transport :http/2` requires TLS. `:auto` stays H1, so WSS tests stay on Upgrade.

```lisp
(asdf:load-system "ws-backend-websocket-driver")
(let ((server (ws:make-server :transport :http/2
                              :host "127.0.0.1" :port 8443 :path "/echo"
                              :ssl-cert "cert.pem" :ssl-key "key.pem"
                              :on-connect
                              (lambda (conn)
                                (ws:on conn :message
                                       (lambda (msg) (ws:send conn msg)))))))
  (ws-protocol:start-ws-server server))
```

For the client, use `http-backend-async` **0.2.19** with `:transport :http/2` and `:verify nil` against a self-signed certificate. Do **not** bind `*event-loop*`: it deadlocks.

`http2/server/threaded` may fail to load on Windows. The tests skip in that case.

## 7. Out of scope (for now)

- permessage-deflate (P2)
- Proxy for Extended CONNECT (P2)
- Multiplexed app protocols (JSON-RPC, STOMP, …). They sit above `ws-protocol`

---

## Demos

| Script | Repo | What |
|--------|------|------|
| `scripts/demo.lisp` | [ws-backend-websocket-driver](https://github.com/egao1980/ws-backend-websocket-driver) | Local H1 echo round-trip |
| `scripts/demo-ws.lisp` | [http-backend-async](https://github.com/egao1980/http-backend-async) | Extended CONNECT open (env URL) |
