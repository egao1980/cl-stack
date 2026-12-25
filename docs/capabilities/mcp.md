# mcp-protocol (P1)

**Issues:** [#185](https://github.com/egao1980/cl-stack/issues/185)  
**Current (2026-12-06):** `mcp-protocol` **0.6.0**, stdio **0.3.0**, Streamable HTTP **0.4.0**.  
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
| Streamable HTTP (B) | [`egao1980/mcp-backend-streamable-http`](https://github.com/egao1980/mcp-backend-streamable-http) **0.7.0** |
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
