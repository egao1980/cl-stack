# mcp-protocol (P1)

**Issues:** [#185](https://github.com/egao1980/cl-stack/issues/185)  
**Current (2026-12-27):** `mcp-protocol` **0.13.1**, stdio **0.7.0**, Streamable HTTP **0.12.0**.  
**Status:** wave-1 is **done** (`mcp-protocol` **0.2.0**, stdio **0.1.1**, Streamable HTTP **0.2.0**). Current `mcp-protocol` **0.3.1**, stdio **0.2.0** and Streamable HTTP **0.3.0** add tool annotations, server notifications, templated resources with `resources/subscribe`, and tool-argument repair. The cookbook is [mcp.md](../cookbooks/mcp.md).

`mcp-protocol` implements the Model Context Protocol, for both servers and clients. The current revision of [MCP](https://modelcontextprotocol.io/specification/2026-07-28/) is **`2026-07-28`** (modern, stateless). The last revision with a handshake is **`2025-11-25`** (legacy). JSON-RPC 2.0 comes from [`rpc-protocol`](rpc.md). This is **not** a wrap of `cl-ai-project/cl-mcp`. Do **not** treat `2025-06-18` as a supported era.

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | `mcp-protocol` generic functions and transport backends |
| **RPC** | [`rpc-protocol`](rpc.md). Do not invent a second JSON-RPC |
| **Eras** | **Modern** is `2026-07-28`+ with per-request `_meta`. **Legacy** is the `2025-11-25` initialize handshake. Implement **both**. |
| **Default / preferred** | Modern: try `server/discover` first. On `-32022`, retry with a listed version. On any other discover error, or a timeout on stdio, send `initialize`. Cache the era for the lifetime of the process or origin. |
| **Default backend (A)** | `mcp-backend-stdio`: newline-delimited JSON-RPC through `rpc-backend-stdio` |
| **Second backend (B)** | `mcp-backend-streamable-http`: POST with a JSON or SSE reply. GET SSE is optional (wave-1 answers 405) |
| **Product** | `cl-mcp` stays a Lisp-tools product. It may consume this later |

## Dual-era wire

**Modern** (`2026-07-28`): there is no `initialize` / `initialized` and no `Mcp-Session-Id`. Every request describes itself through `params._meta`:

```
io.modelcontextprotocol/protocolVersion     = "2026-07-28"
io.modelcontextprotocol/clientInfo          = {name, version}
io.modelcontextprotocol/clientCapabilities
result._meta.io.modelcontextprotocol/serverInfo
```

`server/discover` is mandatory. Results **MUST** include `resultType` (`"complete"` | `"input_required"`). The HTTP headers are `MCP-Protocol-Version`, `Mcp-Method` and `Mcp-Name`. An unsupported version gets the JSON-RPC error `-32022` `UnsupportedProtocolVersion` with `{supported, requested}`.

**Legacy** (`2025-11-25`): `initialize` and `notifications/initialized`. It is session-scoped. The initialize result has **no** `resultType`.

A dual-era **server** works like this:

- A request with a protocolVersion in `_meta` is handled as stateless modern. An unknown version is rejected with `-32022`.
- The method `initialize` starts the legacy handshake.
- `server/discover` is always answered.

A dual-era **client** prefers modern. It falls back to legacy as described above.

## Repo layout

| Layer | Repo |
|-------|------|
| Protocol | [`egao1980/mcp-protocol`](https://github.com/egao1980/mcp-protocol) **0.2.0** |
| stdio (A) | [`egao1980/mcp-backend-stdio`](https://github.com/egao1980/mcp-backend-stdio) **0.1.1** |
| Streamable HTTP (B) | [`egao1980/mcp-backend-streamable-http`](https://github.com/egao1980/mcp-backend-streamable-http) **0.9.0** |
| Interop canary | [`egao1980/mcp-parity`](https://github.com/egao1980/mcp-parity): Lisp ↔ FastMCP 3 and the official Node SDK v2 (stdio and Streamable HTTP) |

## Protocol surface

```lisp
(defclass mcp-peer () ())
(defclass mcp-server (mcp-peer) ())
(defclass mcp-client (mcp-peer) ())
(defclass mcp-backend () ())
(defclass mcp-tool () ())
(defclass mcp-resource () ())
(defvar *mcp-backend* nil)

(defgeneric mcp-discover (peer &key protocol-version capabilities client-info))
(defgeneric mcp-initialize (peer &key protocol-version capabilities client-info server-info))
(defgeneric list-tools (peer &key cursor))
(defgeneric call-tool (peer name arguments &key))
(defgeneric list-resources (peer &key cursor))
(defgeneric read-resource (peer uri &key))
(defgeneric list-prompts (peer &key))
(defgeneric get-prompt (peer name &key arguments))
```

Wave-1 methods: `server/discover` · `initialize` / `initialized` · `ping` · `notifications/cancelled` · tools / resources / prompts.

On a dual-era client, `mcp-initialize` probes `server/discover` first (`era` `:unknown` / `:modern`). It sends `initialize` only when the peer is legacy (`era` `:legacy`, or discover failed).

**Spec surface.** These have generic functions and CLOS classes even where the backend I/O is thin: sampling (`create-message`, `mcp-sampling-request`), elicitation, roots, completions, subscriptions, logging, progress, and MRTR `input_required`. The host's `mcp-client-sampling-handler` is `ai-agent-protocol/mcp:make-mcp-sampling-handler`, **not** `llm-protocol`. That is **not** the [blackboard](blackboard.md) loop. See [ai-agent.md](ai-agent.md).

## Non-goals (wave-1)

- Auth / OAuth, Tasks extension
- Replacing cl-mcp tools
- Legacy HTTP+SSE (`2024-11-05`) except a cheap compat shim
- Blackboard / KSAR / workspaces (→ [blackboard.md](blackboard.md))

## 0.4.0 — the client side for hosts (locked)

The issue is [mcp-protocol#14](https://github.com/egao1980/mcp-protocol/issues/14) and the contract is [mcp-protocol#15](https://github.com/egao1980/mcp-protocol/pull/15) (branch `agent/h3e2-mcp-protocol-contract-0943`, team-solve). The rules are in the header of `src/client.lisp`. This release is needed by ai-agent-protocol/mcp 0.2.0 and by cl-stack-code's MCP servers ([cl-stack-code.md, H3e-2](cl-stack-code.md#h3e-2--locked)). Prior art: pydantic-ai's MCP client.

| Topic | Rule |
|-------|------|
| **Tool fields** | `%parse-tool` keeps title, outputSchema, annotations, icons and `_meta`. The server emits icons and `_meta` too. The accessors are `mcp-tool-annotation`, `mcp-tool-read-only-p` (true only when readOnlyHint is exactly true) and `mcp-tool-visible-to-model-p` (a `_meta.ui.visibility` without `"model"` means hidden). Hints are untrusted: hosts may lower a default with them, never raise trust. |
| **Pagination** | `list-tools` returns `(values tools next-cursor)`. `list-all-tools` follows the cursor. A repeated cursor, or more than `+max-tool-pages+` pages, signals `mcp-pagination-error` with the restart `continue`. |
| **Server messages** | `mcp-client-handle-notification` handles notifications. A list_changed bumps `mcp-client-tools-generation` and calls `on-tools-changed`. A message goes to the log handler. Progress goes to the progress handler. Then `notification-hook` runs. Handler errors are dropped. `mcp-client-handle-request` handles requests: ping, sampling, elicitation and roots, and -32601 for anything else. `mcp-client-transport-handlers` returns the two closures that rpc-backend-stdio's transport takes. mcp-backend-stdio 0.3.0 wires them ([#7](https://github.com/egao1980/mcp-backend-stdio/issues/7)). Modern-era servers notify only during a request, so hosts can turn caching off per server. |
| **Timeouts** | `call-tool` and `list-tools` take `:timeout` and use client ids `"mcp-N"`. On timeout the client sends `notifications/cancelled` (reason `timeout`) and signals `mcp-timeout` (code -32001). The elapsed time decides, since transports name their timeouts differently. |
| **Tests** | `tests/client-test.lisp` runs over rpc-backend-stdio's in-memory pipe pair: a real client transport and reader thread, with the server's serve loop in a thread. |

## 0.5.0 — host answers (locked)

The issue is [mcp-protocol#17](https://github.com/egao1980/mcp-protocol/issues/17) and the contract is [mcp-protocol#18](https://github.com/egao1980/mcp-protocol/pull/18) (branch `agent/h3e2b-mcp-protocol-contract-344b`, team-solve). The rules are in the header of `src/host.lisp`. This release is needed by cl-stack-code's sampling and elicitation ([cl-stack-code.md, H3e-2b](cl-stack-code.md#h3e-2b--locked)).

| Topic | Rule |
|-------|------|
| **Capabilities** | `mcp-client-default-capabilities client` returns `sampling: {}` (when there is a sampling handler), `elicitation: {form: {}}` (when there is an elicitation handler) and `roots: {}` (when there are roots), in that order. They are sent whenever `mcp-client-client-capabilities` is unset: as the `capabilities` of a 2025-11-25 initialize, and in the `_meta` of every 2026-07-28 request (0.4 sent `{}`). Explicit `:capabilities` replace them whole. Backends that probe need no change. |
| **MRTR, server side** | While `tools/call` is handled, `*mcp-input-responses*` (the request's `inputResponses`) and `*mcp-request-state*` are bound. `request-sampling`, `request-elicitation` and `request-roots` return a response that is already there, and signal only when it is missing (a handler re-runs from the top on every round). `mcp-input-response id` returns `(values value present-p)`. |
| **MRTR, client side** | `call-tool` loops while the result is `input_required`. Each round carries every answer given so far in the call (merged by id) and the latest `requestState`. It stops after `+max-input-rounds+` (10) rounds with an `mcp-error` "… still needs input after N rounds". (0.4 retried once and returned the second `input_required` as the result.) |
| **Unchanged** | A handler's `mcp-error` ends `call-tool` with it. A client without a handler answers -32601. |
| **Not in scope** | Server-initiated JSON-RPC requests for 2025-11-25 servers built on this library (a serve loop that routes responses), url-mode elicitation, sampling with tools. |
| **Tests** | `tests/host-test.lisp` runs over rpc-backend-stdio's in-memory pair, with the server loop recording every request's params. There are 10 cases: 8 fail on the stubs, and explicit capabilities and the no-handler error hold already. |

## Streamable HTTP server: caller authentication (mcp-backend-streamable-http 0.7.0)

Issues [#27](https://github.com/egao1980/mcp-backend-streamable-http/issues/27), [#26](https://github.com/egao1980/mcp-backend-streamable-http/issues/26). Demo: `cl-stack-demos/harness/mcp-http-auth`.

| Decision | Choice |
|----------|--------|
| **Hook** | `make-mcp-app` / `mcp-serve` `:authenticate`: env → principal, or NIL → 401 with `WWW-Authenticate: Bearer`. After the Host / Origin guard, before the session and the body. Without it every caller is anonymous |
| **Principal** | `rpc-protocol:*rpc-principal*` around the handler, as in rpc-backend-http and a2a-protocol. Never from the payload |
| **Sessions** | A session answers only the principal that opened it (`equal`); another gets 404 |
| **Stock helper** | `(bearer-authenticator tokens)`: alist or hash table, token → non-NIL principal, copied; every token compared with `secrets-protocol:constant-time-equal` |
| **Server backend** | `*http-server-backend*`, or http-server-backend-async (declared) when NIL. The `/hunchentoot` subsystem and `mcp-http-server-required` are gone |

## Streamable HTTP client: SSE as it arrives, GET stream, legacy HTTP+SSE (mcp-backend-streamable-http 0.8.0)

Issue [#11](https://github.com/egao1980/mcp-backend-streamable-http/issues/11). Shipped in 0.8.0 (PR [#29](https://github.com/egao1980/mcp-backend-streamable-http/pull/29)); tests `tests/stream-test.lisp`. Demo: `cl-stack-demos/harness/mcp-http-stream`. Needed by cl-stack-code H3e-2b (sampling / elicitation from HTTP servers).

| Topic | Rule |
|-------|------|
| **POST reading** | Every POST asks for `:want-stream t`. An SSE answer is read event by event with `sse-protocol:make-sse-reader`. Each event is routed when it arrives: a notification → `:on-notification`, a request → `:on-request` and its answer POSTed at once, while the stream stays open. At the response whose id is the call's, the client closes the stream and returns; later events are not waited for. A stream that ends without that response → `rpc-error` "no JSON-RPC response" (as 0.7). A JSON answer is read whole. A backend that returns a whole body (string or octets) for `:want-stream` is read as a whole (the loopback tests) |
| **GET stream** | `(open-server-stream client)` → a `server-stream`, or NIL when the GET is answered 405. The GET carries `Accept: text/event-stream`, `MCP-Protocol-Version`, `Mcp-Session-Id` (when there is one) and the caller's `:headers`. A reader thread routes its events like a POST stream's: notifications to the client's handlers, requests answered by POST. `server-stream-open-p` is true while the reader runs. `(close-server-stream s)` closes the body and joins the reader without waiting for the server; a second call is a no-op. Not in this slice: reconnects, `Last-Event-ID` resumption |
| **Legacy HTTP+SSE (2024-11-05)** | Before the first success, a POST answered 405 or 404 → GET the URL. When the first event is `endpoint`, its data is resolved against the URL (query kept) and the transport speaks HTTP+SSE from then on: requests and notifications are POSTed to the endpoint, responses arrive on the GET stream and are matched to their caller by id, notifications and server requests on it are routed as above (requests answered at the endpoint). The failed request is sent again. `(transport-kind transport)` → `:sse`, else `:streamable-http` |
| **Unsupported** | The probe finds no `endpoint` event after a 405 → `mcp-transport-unsupported` (`-status` 405, `-transport` `:sse`, `-url`), as 0.7. After a 404 → the original HTTP error. An `endpoint` event in a 2xx POST answer stays `mcp-transport-unsupported` |
| **Closing** | `rpc-protocol:rpc-close` on the transport closes the legacy GET stream and its reader |
| **Timeouts** | `:timeout` still reaches the POST (`call-tool-timeout-reaches-http-post`); on the legacy transport it bounds the wait for the response on the stream |
| **Tests** | `tests/stream-test.lisp`: real sockets, hand-written Clack apps on http-server-backend-async (a streamed body is `(lambda (responder) …)`), the client on http-backend-async. 11 cases; 9 fail on the contract stubs (`open-server-stream`, `close-server-stream`, `server-stream-open-p`, `transport-kind` signal "not implemented"); 2 hold already (a stream without the response, the 405 probe without an endpoint). `legacy-405-is-transport-unsupported` is removed: a server with an `endpoint` event is now spoken |

## Streamable HTTP 0.9.0

PR [#42](https://github.com/egao1980/mcp-backend-streamable-http/pull/42), with mcp-protocol 0.10.0 ([#36](https://github.com/egao1980/mcp-protocol/issues/36)). Demo: `cl-stack-demos/harness/mcp-http-stream`.

| Topic | Rule |
|-------|------|
| **Server streaming** (#38) | A notification goes out when the handler sends it; the first one opens the SSE answer. On in `mcp-serve`, `:stream t` on `make-mcp-app`. Off by default there: the app then returns a function and the handler runs after the app has returned, without specials bound around the call |
| **Principals** (#32) | `:principal-test`, default `equal`: is the caller the one who opened the session? For an `:authenticate` that builds a fresh object per request. An error in it refuses. Compare issuer and subject, not a display name, and return NIL when one is missing: `equal` on two missing claims lets strangers share a session (recipe in the README, [#48](https://github.com/egao1980/mcp-backend-streamable-http/issues/48)). The first mismatch of an app is logged as a warning that names the option (0.11.1, [#49](https://github.com/egao1980/mcp-backend-streamable-http/issues/49)); the client sees the 404 of an unknown id |
| **Sessions** (#37) | Client: a 404 forgets the session id, `mcp-initialize` opens a new one, `rpc-close` sends a DELETE. mcp-protocol: `(mcp-session-live-p server &optional session)`; a method on `mcp-session-ended (server session)` runs once per ended session |
| **Cancelled requests** (mcp-protocol 0.12.0, [#25](https://github.com/egao1980/mcp-protocol/issues/25)) | A running tool has an event-protocol token in `*mcp-cancel-token*`; `mcp-request-cancelled-p` asks, `check-mcp-cancelled` signals `mcp-request-cancelled`. The token fits `on-cancel`, `:token` and io-socket's `with-io-cancel`. Only the session that sent the request can cancel it. stdio 0.6.0 and streamable HTTP 0.10.0 bind the request id |
| **2026-07-28 headers** (#34) | `MCP-Protocol-Version`, `Mcp-Method`, `Mcp-Name` must be there and match the body exactly, else 400 / `-32020`; names that are not plain ASCII travel in the Base64 form. Decided by the body's `_meta` or the version header; `modern-protocol-version-p` tells the versions apart |
| **Tool parameters** (#41) | `x-mcp-header` in an `inputSchema` → `Mcp-Param-*`. The client learns the marks from `tools/list` and leaves out a tool with an invalid one; the server compares header and argument |
| **Error statuses** (#35) | Unknown method 404, unsupported version or missing capability 400 on 2026-07-28 requests; other errors 200 |
| **Logs and spans** (#39) | log-protocol and telemetry-protocol; never a token, principal, session id or params. Since 0.9.1 (#43) a failed method leaves the type of its error there, not its text |
| **A client that hangs up** (0.11.0, #46) | 2026-07-28: the request is cancelled, as the specification demands, within 0.2 s on http-server-backend-async; on other servers when a notification cannot be sent. 2025-11-25: nothing happens, as that version asks |

Not there yet: a GET stream on the server.

## mcp-protocol 0.13

PR [#52](https://github.com/egao1980/mcp-protocol/pull/52), with stdio 0.7.0 and Streamable HTTP 0.12.0. Demo: `cl-stack-demos/harness/mcp-client-info`.

| Topic | Rule |
|-------|------|
| **The client in a handler** (#39) | `mcp-session-client-info`, `mcp-session-client-capabilities`: from the 2026-07-28 request, else from `initialize`. The name is the client's own word: for display and logs |
| **Asking it** (#39) | `mcp-client-can-p`, then `request-elicitation` / `-sampling` / `-roots`. 2026-07-28: an input request in the result. 2025-11-25: a request through `*mcp-requester*`, which stdio binds; Streamable HTTP does not yet ([#52](https://github.com/egao1980/mcp-backend-streamable-http/issues/52)) |
| **Log messages** (#46) | A 2026-07-28 request gets them only with `logLevel` in its `_meta`; the client's `:log-level` sends it |
| **Trace context** (#45) | Client `:trace-context`, off by default: `traceparent` and `tracestate` in `_meta`, baggage items only when named. A server continues the trace |
| **Spans and logs** (#50) | One span per method on each side, over every transport. Types and names, never params or the text of an error |
| **Errors** (#44, #47, #49, #51) | A transport's `rpc-timeout` is an `mcp-timeout`; a failed connection does not fix the era; `provide-input` works through `call-tool` on a server; `with-mcp-errors-as-rpc-errors` |

Open: `subscriptions/listen` as 2026-07-28 has it ([#48](https://github.com/egao1980/mcp-protocol/issues/48)).
