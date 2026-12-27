# ws-protocol (wave-1)

**Issues:** [#4](https://github.com/egao1980/cl-stack/issues/4) · [#33](https://github.com/egao1980/cl-stack/issues/33) · [#34](https://github.com/egao1980/cl-stack/issues/34) · [#35](https://github.com/egao1980/cl-stack/issues/35)  
**Status:** wave-1 is **complete** ([#4](https://github.com/egao1980/cl-stack/issues/4) is closed).

- The brief was `#33`.
- [`egao1980/ws-protocol`](https://github.com/egao1980/ws-protocol) got cleartext in `#34` and WSS through `cl-stack-ssl` in `#35`.
- The hub corpus is `tests/corpus/ws/echo-frames/`.
- The H1 server canary is [`ws-parity`](https://github.com/egao1980/ws-parity).

`ws-protocol` is a WebSocket **client** facade (RFC 6455). It is separate from `http-protocol` (API.md). Java puts WebSocket on `HttpClient`. We keep a dedicated protocol so that the HTTP backends stay thin.

Conventions: [API.md](../API.md). Event DX: [event-protocol.md](event-protocol.md). TLS overlays: [overlays.md](../overlays.md). Pins: [pins.md](../pins.md).

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **DX target** | The shape of **websockets** and the browser `WebSocket` | A familiar connect / send / on-message / close. httpx has no first-class WebSocket |
| **Wave-1 backend** | **[`websocket-driver`](https://github.com/fukamachi/websocket-driver)** (`websocket-driver-client`) | The de-facto CL client. It uses usocket and cl+ssl, is BSD-2, and belongs to the Clack ecosystem |
| **Async DX** | **Promises** (the same as the event and http facades) | `connect-async` returns a promise of a connection. Handlers stay callbacks. It composes with HTTP |
| **Event loop** | Prefer operations that can be scheduled on `event-protocol` | In wave-1 the driver may use BT threads internally. The facade must not block the loop thread on `send`/`close` without documenting the thread affinity |
| **TLS / WSS** | **cl+ssl** with the `cl-stack-ssl` overlay | The same as HTTPS (#12 / #35). There is no second TLS stack. Load `cl-stack-ssl` before cl+ssl so that it opens the overlay's OpenSSL |
| **Windows** | **Primary** | Uses the usocket path. The client needs no libev or Woo |
| **Server** | **H1 + H2 shipped** (`accept` / `make-ws-server` `:transport`) | Protocol **0.4.0** has `:auto` / `:http/1.1` / `:http/2`. Driver **0.4.0** does the H1 Upgrade and RFC 8441 CONNECT (TLS, `ENABLE_CONNECT_PROTOCOL`). `:auto` stays H1 so that WSS tests see no surprises |
| **Extensions** | **permessage-deflate** = **P2** | RFC 7692. Ship it only if the backend exposes it cheaply |
| **Subprotocols** | A pass-through `:protocols` list | Negotiated through the handshake headers |

Selection: ASDF and `*ws-backend*`, with no plugin registry. This is the same as for http and event.

---

## Normative RFCs

| RFC | Role |
|-----|------|
| **[RFC 6455](https://www.rfc-editor.org/rfc/rfc6455.html)** | WebSocket protocol (HTTP/1.1 Upgrade) |
| **[RFC 8441](https://www.rfc-editor.org/rfc/rfc8441.html)** | Bootstrapping WebSockets with HTTP/2 (Extended CONNECT) |
| **[RFC 7692](https://www.rfc-editor.org/rfc/rfc7692.html)** | permessage-deflate. This is **P2** |
| **[RFC 2818](https://www.rfc-editor.org/rfc/rfc2818.html)** | TLS for `wss://` |

---

## Transport preference (0.2.0+)

The work is split between CLOS layers, the same way `http-protocol` splits the HTTP version:

| Layer | Owns |
|-------|------|
| **ws-protocol** | The `:transport` preference (`:auto` / `:http/1.1` / `:http/2`), `backend-ws-transports` / `backend-supports-ws-transport-p`, and the RFC 8441 header policy (`make-http2-websocket-connect-headers`) |
| **backends** | The wire: the RFC 6455 Upgrade **or** H2 Extended CONNECT with RFC 6455 framing on the stream |

| Keyword | Meaning |
|---------|---------|
| `:http/1.1` | RFC 6455 Upgrade (`websocket-driver`, WinHTTP `WinHttpWebSocket*`) |
| `:http/2` | RFC 8441 Extended CONNECT (`:method CONNECT`, `:protocol websocket`) |
| `:auto` | Prefer `:http/2` when the backend lists it, else `:http/1.1` |

| Backend | Transports | Notes |
|---------|------------|-------|
| [`ws-backend-websocket-driver`](https://github.com/egao1980/ws-backend-websocket-driver) **0.4.4** | `:http/1.1` (client+server) · `:http/2` (server) | Listening on H2 needs `:ssl-cert` / `:ssl-key`. The H2 client stays in `http-backend-async`. Closing a client is cooperative: `shutdown(2)` and a bounded join (`*read-thread-join-timeout*`, warning `read-thread-join-timeout`). It never calls `destroy-thread` ([#11](https://github.com/egao1980/ws-backend-websocket-driver/issues/11)) |
| `http-backend-winhttp` **0.1.3+** | `:http/1.1` | The native WinHTTP WebSocket upgrade. Live tests run with `WINHTTP_WS_LIVE` |
| `http-backend-async` **0.2.8+** | `:http/2` | RFC 8441 Extended CONNECT with `fast-websocket`. HPACK `":protocol"` string. Live tests run with `HTTP_ASYNC_WS_H2_LIVE` |

`ws-protocol` **0.2.2+** has `feature-or-env-enabled-p` for the live and smoke gates. It checks `*features*` ∪ truthy env. The cookbook is [websocket.md](../cookbooks/websocket.md). The demos are `ws-backend-websocket-driver/scripts/demo.lisp` and `http-backend-async/scripts/demo-ws.lisp`.

---

## Protocol surface

### Types

| Type | Role |
|------|------|
| `ws-backend` | Backend marker (the websocket-driver wrapper) |
| `ws-client` | Defaults: headers, protocols, proxy, verify, cookie-jar (optional) |
| `ws-connection` | An open socket, with its ready-state and close code/reason |
| `ws-message` | A text or binary payload (plus an optional opcode) |

### Generics / ops

```lisp
(defgeneric connect (backend client url &key))          ; → ws-connection (blocking)
(defgeneric connect-async (backend client url &key callback error-callback))
(defgeneric send-text (connection text &key))
(defgeneric send-binary (connection octets &key))
(defgeneric ping (connection &optional payload &key))
(defgeneric close-connection (connection &key code reason))
(defgeneric on-event (connection event handler))        ; :open :message :close :error :pong
```

The `EVENT` keywords mirror websocket-driver: `:open`, `:message`, `:close`, `:error`, and `:pong` when it is available.

### Facade sketch (`ws` package)

```lisp
(ws:connect url &key protocols headers auth proxy verify cookie-jar backend client)
(ws:connect-async url &key …)          ; → promise of connection

(ws:send conn message &key type)       ; :text | :binary
(ws:ping conn &optional payload)
(ws:close conn &key code reason)

(ws:on conn :message (lambda (msg) …))
(ws:on conn :close (lambda (&key code reason) …))

(ws:with-connection ((conn url &key …)) …)   ; unwind-protect close
```

`:auth` reuses the http-protocol shapes where that is useful: `(:basic u p)` / `(:bearer tok)` become handshake headers.

### Conditions

| Condition | When |
|-----------|------|
| `ws-error` | Base |
| `ws-handshake-error` | Non-101 / bad Upgrade. `ws-handshake-error-status` and `ws-handshake-error-answer` (0.10.0) are the HTTP status and body of the refusal, or NIL. The report has the status and not the body, which is the server's text |
| `ws-connection-error` | TCP / TLS failure |
| `ws-timeout-error` | Connect / idle policy |
| `ws-protocol-error` | Framing / unexpected close |
| `unsupported-operation` | Backend stub (e.g. deflate P2) |

---

## Client options and handshake checks (0.8.0)

- `make-ws-client … :max-message-octets N :close-timeout S` (readers `ws-client-max-message-octets`, `ws-client-close-timeout`); NIL = the backend's default. Backends read them (http-backend-async#157, ws-backend-websocket-driver#39).
- `check-ws-handshake-fields`: token header names, no CR/LF/NUL in values or Authorization, token subprotocols. Run by `make-ws-client`, `connect` and `make-http2-websocket-connect-headers`.
- `ws:connect` keys go over a bound `*ws-client*` in a copy (`copy-ws-client`).
- Backends set the ready state with `(setf ready-state)`; `%connection-ready-state` goes after 0.8.x.

## Idle connections and closing (ws-backend-websocket-driver 0.13.0, 0.14.0)

- An upgraded connection may be idle. In 0.11.0 to 0.12.0 the read timeout of the HTTP server (20 s) ended it ([#53](https://github.com/egao1980/ws-backend-websocket-driver/issues/53)). Since 0.13.0 a connection that has been silent for `:ping-interval` (30 s, NIL for never) is sent a Ping, and a peer that says nothing for as long again is given up.
- A server's close drops the socket after `:close-timeout` (5 s) when the peer does not answer or cannot be written to (0.14.0).

## Backpressure

The **minimum** for wave-1:

1. `send` may signal, or reject the promise, when the socket write buffer is full or the driver signals congestion.
2. Document whether `send` is synchronous to the wire or queued.
3. There is no full reactive streams API in wave-1. Applications throttle by chaining promises, or pause reading if the driver exposes that.

P2: high-water marks, and explicit `drain` / `pause` / `resume` that mirror Node `stream` and browser backpressure.

---

## Backend plan

| Layer | Repo | Notes |
|-------|------|-------|
| Protocol | [`egao1980/ws-protocol`](https://github.com/egao1980/ws-protocol) | generics, conditions and the `ws` facade |
| Client backend | [`egao1980/ws-backend-websocket-driver`](https://github.com/egao1980/ws-backend-websocket-driver) | wraps `websocket-driver-client` |
| TLS | `cl-stack-ssl` | `#35` WSS Done-when |

---

## Relationship to HTTP / event

- The handshake is an HTTP/1.1 Upgrade. It is **not** routed through `http-protocol` `send`: the driver owns the Upgrade. The shared concerns are the URI (`quri`/`cl-idna`), cookies, TLS verify, and the proxy (P2 if the driver has gaps).
- Async composition uses the same **promise** API as `http:*-async`. When running beside `event-protocol` loops, do not call the blocking `connect` on the loop thread. Use `connect-async` / `defer`.

---

## Implementation order

1. `#33`, this brief: **done**
2. `#34`, `ws-protocol` with the websocket-driver backend and cleartext `ws://` Rove tests: **done**
3. `#35`, `wss://` through the `cl-stack-ssl` overlay: **done** (linux/amd64 `wss-openssl` CI; `scripts/smoke-wss-clean-container.sh`; the windows matrix is P2)
4. A corpus slice under `tests/corpus/ws/` (MIT synthetic echo vectors) with PROVENANCE: **done** (`ws/echo-frames` + `cl-stack/corpus-smoke`)

---

## Out of scope (wave-1)

- WebSocket **server**
- Multiplexed subprotocol frameworks (JSON-RPC, STOMP, …). They belong to the app layer
- Browser cookie ITP edge cases
- permessage-deflate (unless free with driver)

## Extended CONNECT status

- **Client**: `http-backend-async` **0.2.8+** (event-loop I/O and the HPACK `":protocol"` string).
- **Server**: `ws-backend-websocket-driver` **0.4.0+** (`:transport :http/2`, advertises `ENABLE_CONNECT_PROTOCOL`). Generic Clack H2 is `http-server-backend-http2` **0.2.0**. The H1 echo/close canary is [`ws-parity`](https://github.com/egao1980/ws-parity) (Python `websockets` / Node `ws`).
- WinHTTP stays Upgrade-only (OS API).
