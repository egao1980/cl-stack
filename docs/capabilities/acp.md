# acp-protocol (ACP-0 … ACP-3): the Agent Client Protocol family

**Status:** ACP-0 is **published**: [`egao1980/acp-protocol`](https://github.com/egao1980/acp-protocol) OCI **0.1.0** (codec, capabilities, dispatcher, loopback). ACP-1 is **published**: `acp-backend-stdio` **0.1.1**. For ACP-2 and ACP-3 see [Slices](#slices).

[ACP](https://agentclientprotocol.com) is the protocol between an editor and a coding agent. Zed, JetBrains, Emacs agent-shell and others launch a coding agent as a subprocess and talk JSON-RPC 2.0 to it over stdio. The editor is the **client**: it owns the files, the terminals and the user. The agent runs prompt turns and streams their progress back.

Our agent is [cl-stack-code](cl-stack-code.md), through a new `cl-stack-code/acp` system over its SDK. Our client side is for tests, conformance, and later a Lisp editor front end.

---

## Spec pin

| | |
|--|--|
| **Protocol version** | **1**. This is the integer `protocolVersion` of `initialize`. It is only bumped on breaking changes. |
| **Schema release** | **`schema-v1.34.1`** (2026-11-21) of [`agentclientprotocol/agent-client-protocol`](https://github.com/agentclientprotocol/agent-client-protocol). The repository moved from `zed-industries/` and is Apache-2.0. Files: `schema/v1/schema.json` (stable) and `schema/v1/meta.json` (stable method names). |
| **Implemented** | Everything in the **stable** v1 schema, nothing else. |
| **Unstable v1** | `schema/v1/schema.unstable.json` / `meta.unstable.json`. Deferred (below). |
| **v2** | In **Preview** since 2026-11-20 (schema `2.0.0-beta.3`). Its changes: prompts no longer own the turn, idle `state_update`, updates patched by id, background work, `tool_call/cancel` / `terminal/cancel`, `auth/login` / `auth/logout`, no `fs/*` / `terminal/*` client methods. Deferred: v2 changes the core lifecycle, so it is its own slice once it leaves Preview. Version negotiation already makes room for it: the agent answers `initialize` with the highest version it speaks. |

### Stable v1 methods

The Dir column is the direction. **C→A** means the client sends and the agent handles (an agent-side GF). **A→C** means the agent sends and the client handles (a client-side GF).

The Gate column is the capability the receiver must advertise at `initialize`. A sender refuses an unadvertised method locally (`acp-unsupported`, nothing sent).

| Method | Dir | Kind | Gate | GF |
|--------|-----|------|------|----|
| `initialize` | C→A | request | — | `acp-initialize` |
| `authenticate` | C→A | request | — | `acp-authenticate` |
| `logout` | C→A | request | `auth.logout` | `acp-logout` |
| `session/new` | C→A | request | — | `acp-new-session` |
| `session/load` | C→A | request | `loadSession` | `acp-load-session` |
| `session/list` | C→A | request | `sessionCapabilities.list` | `acp-list-sessions` |
| `session/delete` | C→A | request | `sessionCapabilities.delete` | `acp-delete-session` |
| `session/resume` | C→A | request | `sessionCapabilities.resume` | `acp-resume-session` |
| `session/close` | C→A | request | `sessionCapabilities.close` | `acp-close-session` |
| `session/set_mode` | C→A | request | — | `acp-set-session-mode` |
| `session/set_config_option` | C→A | request | — | `acp-set-session-config-option` |
| `session/prompt` | C→A | request | — | `acp-prompt` |
| `session/cancel` | C→A | notification | — | `acp-cancel` |
| `session/request_permission` | A→C | request | — | `acp-request-permission` |
| `session/update` | A→C | notification | (`plan_update` / `plan_removed`: `plan`) | `acp-session-update` |
| `fs/read_text_file` / `fs/write_text_file` | A→C | request | `fs.readTextFile` / `fs.writeTextFile` | `acp-read-text-file` / `acp-write-text-file` |
| `terminal/create` · `/output` · `/release` · `/wait_for_exit` · `/kill` | A→C | request | `terminal` | `acp-create-terminal` … `acp-kill-terminal` |
| `elicitation/create` | A→C | request | `elicitation.form` or `.url` | `acp-create-elicitation` |
| `elicitation/complete` | A→C | notification | — | `acp-complete-elicitation` |
| `$/cancel_request` | both | notification | — (optional to honour) | `acp-cancel-request` |
| `_…` (extension methods) | both | either | advertised in `_meta` | `acp-ext-method` / `acp-ext-notification` |

The `session/update` kinds, all stable, are: `user_message_chunk`, `agent_message_chunk`, `agent_thought_chunk`, `tool_call`, `tool_call_update`, `plan`, `plan_update`, `plan_removed`, `available_commands_update`, `current_mode_update`, `config_option_update`, `session_info_update`, `usage_update`, `notice`, `compaction_update`, `compaction_summary_chunk`, `subagent_update`, `session_message`, `session_message_chunk`.

### Deferred (unstable v1, draft, v2)

| Item | Where |
|------|-------|
| `providers/list` · `providers/set` · `providers/disable`, `auth/status`, `auth/status_update` | unstable v1 |
| `session/fork` · `/archive` · `/unarchive` · `/status` · `/options` · `/set_title`; session cursors | unstable v1 |
| `mcp/message` (MCP over ACP), `proxy/initialize` · `proxy/successor` | unstable v1 |
| `cursor_update`, `prompt_suggestions_update` session updates and their capabilities | unstable v1 |
| Streamable HTTP / WebSocket transport | Draft ([transport RFD](https://agentclientprotocol.com/rfds/streamable-http-websocket-transport)). Our ws / http backends follow it when it lands (ACP-4). |
| The schema's `x-deserialize-default-on-error` / skip-invalid-items hints (malformed optional values → default) | Not normative since 1.34.0 removed the text. ACP-0 answers malformed known fields with -32602. |
| ACP v2 | Preview |

## Prior art (intersection, not a clone)

| Source | Took | Left |
|--------|------|------|
| **ACP spec + SDKs** (Rust `agent-client-protocol`, TypeScript, Python, Kotlin) | The schema as the source of truth. The split into an `Agent` and a `Client` interface with one method per protocol method. The connection type that turns each into a proxy of the other. | Generated code. Our model is `schema-protocol` classes written against the schema and checked by round trips of the official examples. |
| **Zed** (reference client) | What a client advertises in practice (`fs`, `terminal`). The permission dialog as `allow_once` / `allow_always` / `reject_once` / `reject_always` options. `session/load` replay before the response. | Its UI concepts |
| **Emacs agent-shell** (`acp.el`) | A second, smaller client: unknown updates are ignored, and it has no `terminal` capability. This is the "client without X keeps working" case. | — |
| **Autolith** (`lambda-symbolics/autolith`, its `agentcomms` library; ISC) | Symmetric JSON-RPC. A permission offered to **every attached client with the first answer winning**, and everyone told how it was settled. A client declaring capabilities at `initialize`, with unknown fields / kinds being ignored. Extensions as `_name/…` methods returning a typed outcome (`ok` / unavailable / unsupported …). Replay before following live events. | Its world-server channels, durable replay store and reconnect protocol (cl-stack-code has H3c sessions). Extension names without a reverse-DNS prefix. |
| **MCP** ([mcp.md](mcp.md)) | JSON-RPC through [`rpc-protocol`](rpc.md), newline-delimited stdio, protocol GFs + transport backends. The reverse-DNS `_meta` naming ACP adopts. | Its era dance (ACP has one integer version) |
| **cl-stack-code `--rpc`** ([H3d](cl-stack-code.md#h3d--locked)) | The SDK as the one core. `--rpc`'s methods map onto SDK functions, and so will ACP's. | Its own method set and `event` notifications. ACP is a second protocol over the same SDK, and `--rpc` does not change. |

## Locked decisions

These are locked by the user unless marked *(ACP-0)*. Those were decided when contracting ACP-0 and are locked with it.

| Decision | Choice | Reason |
|----------|--------|--------|
| **Shape** | A CLOS protocol plus backends, the same shape as the mcp-* / ag-ui-* families. `egao1980/acp-protocol` holds the model, GFs and conditions, and no transport. Then `egao1980/acp-backend-stdio`, later `acp-backend-ws` / `-http`, and `egao1980/acp-parity`. | Same as every wire family in the stack |
| **Model** | CLOS classes for the ACP schema: initialize and capabilities, auth, sessions, prompt, cancel, every `session/update` kind, permission, modes, config options, fs, terminals, elicitation. | — |
| **Scope** *(ACP-0)* | **All** of the stable v1 schema is modelled and has GFs. This is a superset of the list the user named: it adds logout, session list / delete / resume / close, config options, elicitation, `$/cancel_request` and the newer update kinds. Unstable v1 and v2 are deferred. | "Implement only the stable parts": the stable schema is the unit the conformance suite checks, the official examples cover it, and a class + a GF per method is cheap. A harness implements what it advertises. The rest answers -32601. |
| **GFs, both roles** | Agent-side GFs that a harness implements (`acp-initialize`, `acp-new-session`, `acp-prompt`, `acp-cancel`, …). Client-side GFs that the agent calls (`acp-request-permission`, `acp-session-update`, `acp-read-text-file`, `acp-create-terminal`, …). | — |
| **Proxies** *(ACP-0)* | The same GFs work on both ends. `remote-agent` / `remote-client` are proxies of the other role, and their methods send JSON-RPC. So an agent streams with `(acp-session-update remote-client n)`. While an agent GF runs, `*acp-remote*` is the client proxy. | One vocabulary covers calling and sending, with no separate send API. It is the official SDKs' connection shape. |
| **JSON / JSON-RPC** | JSON goes through json-protocol and schema-protocol (`defschema`, camelCase keys, a `_meta` slot everywhere). JSON-RPC goes through `rpc-protocol` / `rpc-protocol-json`: the codec GFs with `*jsonrpc-codec*`, and `rpc-call` / `rpc-notify` on an `rpc-transport`. **No second JSON-RPC.** | — |
| **Conditions** | One condition per ACP error code: `acp-invalid-request` -32600, `acp-method-not-found` -32601 (`acp-unsupported` for an unadvertised capability, raised locally), `acp-invalid-params` -32602, `acp-internal-error` -32603, `acp-request-cancelled` -32800, `acp-auth-required` -32000, `acp-resource-not-found` -32002. An unknown code gives a plain `acp-error` with that code. A calling proxy re-signals the answer's condition inside `retry` / `use-value` restarts. | CLHS 9; the spec's "unknown code = generic failure" |
| **Permission = restarts** | The default client method for `session/request_permission` signals `acp-permission-required` (not an error). Its restarts are `allow-once`, `allow-always`, `reject-once`, `reject-always` (each visible only when such an option is offered), `select-permission-option` and `cancel-permission`. Unhandled → `cancelled`. The agent asks with `acp-ask-permission` → `(values kind option-id)`. | Like ai-agent-protocol's `agent-approval-required` with `approve` / `approve-always` / `deny` / `deny-all`. ACP-2 maps one onto the other. |
| **Cancellation** *(ACP-0)* | `session/cancel` → `acp-cancel`. An `acp-request-cancelled` out of `acp-prompt` is answered `stopReason: "cancelled"`, not an error. When the client cancels a session while a permission request of that session is pending, the request is answered `cancelled`, whatever the handler returned. `$/cancel_request` reaches `acp-cancel-request`. Its default ignores it, because cancellation is optional. | The spec's prompt-turn cancellation rules |
| **Capabilities (Autolith)** | A client declares its capabilities at `initialize`. Omitted = unsupported, `{}` = on (`client-supports-p` / `agent-supports-p`). The sender refuses a method gated on an unadvertised capability. | Spec MUST. A client without fs / terminal keeps working. |
| **Tolerance (Autolith)** | Unknown fields are kept (`:extra :allow`) and re-emitted. Unknown `session/update` kinds, content block types, tool-call content and plan content types decode to `unknown-…` classes and round-trip verbatim. Open enums are strings. Unknown notifications are ignored. Unknown requests answer -32601. Requests before `initialize` answer -32600. | Forward compatibility is the spec's extension model. A newer peer must never break an older one. |
| **Version** *(ACP-0)* | This build speaks protocolVersion 1 and answers 1 to any `initialize`. A client that receives another version signals `acp-version-mismatch`. | Spec version negotiation |
| **Loopback** *(ACP-0)* | `make-acp-loopback agent client` → `(values remote-agent remote-client)`. These are two connections over an in-memory `loopback-rpc-transport` that crosses every message as JSON-RPC text through `rpc-protocol-json`. It is synchronous and nested (a handler calls back on the same thread), and it has a wire log. | Deterministic end-to-end tests with no threads and no backend, and with the real JSON on the wire |
| **stdio backend** | `acp-backend-stdio`: newline-delimited JSON-RPC over stdio via `rpc-backend-stdio`. | The transport editors use |
| **Peer transport** *(ACP-0, for ACP-1)* | ACP is symmetric: the agent calls the client back while it handles `session/prompt`. `rpc-backend-stdio` 0.2.0 runs `:on-request` on its reader thread, so a handler that calls back deadlocks. **0.3.0** adds opt-in worker-thread request dispatch and a wait-for-close ([rpc-backend-stdio#11](https://github.com/egao1980/rpc-backend-stdio/issues/11)). ACP-1 ships it first. | A stack gap is fixed in the stack |
| **Remote backends** | WebSocket and HTTP come later, for remote clients: a bearer token, refusing plaintext off loopback. | — |
| **Extensions** | Extensions go through `_meta` and extension methods. Names start with `_` (spec) and are reverse-DNS: ours are `_io.github.egao1980/<name>` *(ACP-0: the prefix)*, advertised as `_meta` capability keys `io.github.egao1980/<name>`. Each extension is more GFs in acp-protocol (e.g. an image-session list, unit views) returning a typed outcome: `ok`, `condition`, `busy`, `unsupported` or `cancelled`. Clients without the extension keep working. ACP-0 has the hooks (`acp-ext-method`, `acp-ext-notification`, `acp-call-ext`, `acp-notify-ext`, `capability-meta`). The outcome type and the first extensions are ACP-5. | Spec Extensibility; Autolith's typed outcomes |
| **Multi-client (Autolith)** | Later (ACP-M). A permission request is offered to every attached client and the first answer wins. The others get the settled outcome. | Needs several connections per session, which ACP-0 to ACP-2 do not have |
| **Consumer** | cl-stack-code consumes it through a new `cl-stack-code/acp` system that implements the agent-side GFs over its SDK. The agent core never depends on ACP. | H3d's one-core rule |

## Repo layout

| Layer | Repo | Version |
|-------|------|---------|
| Protocol | [`egao1980/acp-protocol`](https://github.com/egao1980/acp-protocol) | 0.0.0 skeleton on `main`; **0.1.0** contracted (ACP-0) |
| stdio | [`egao1980/acp-backend-stdio`](https://github.com/egao1980/acp-backend-stdio) | 0.0.0 skeleton; 0.1.0 = ACP-1 |
| RPC dependency | [`egao1980/rpc-backend-stdio`](https://github.com/egao1980/rpc-backend-stdio) | 0.2.0 → **0.3.0** (ACP-1) |
| Agent | `cl-stack-code/acp` in [`egao1980/cl-stack-code`](https://github.com/egao1980/cl-stack-code) | minor bump (ACP-2) |
| Conformance | `egao1980/acp-parity` | Created **at ACP-3**, with its first tree, the same day, per the first-party rule. Until a stdio agent exists there is nothing for it to run against. |

## Protocol surface (ACP-0)

```lisp
;; model: one class per schema def (kebab-case), :key-style :camel, :extra :allow, _meta → META
initialize-request initialize-response client-capabilities agent-capabilities …
session-notification session-update            ; :tag sessionUpdate, UPDATE-<tag> variants
update-agent-message-chunk update-tool-call update-tool-call-update update-plan … unknown-session-update
content-block text-content … unknown-content-block   tool-call-content diff terminal … 
request-permission-request request-permission-response selected-permission-outcome cancelled-permission-outcome
(make-acp class &rest initargs)

;; codec (rpc-protocol-json underneath)
(parse-acp-object class source) (acp-object-table object) (encode-acp-object object)
acp-message (decode-acp-message source &key method) (encode-acp-message message)
(acp-error-for condition) → (values code message data)   (acp-condition-for code message &optional data)
(client-supports-p caps feature) (agent-supports-p caps feature) (capability-meta caps key)

;; peers
acp-agent acp-client remote-agent remote-client acp-connection (make-acp-connection &key role local transport)
(acp-connection-handler connection) → (lambda (method params))   (acp-handle-message connection text)
(remote-call remote method request &key timeout) (remote-notify remote method notification)
*acp-connection* *acp-remote* *acp-incoming-kind*
;; agent side
acp-initialize acp-authenticate acp-logout acp-new-session acp-load-session acp-list-sessions
acp-delete-session acp-resume-session acp-close-session acp-set-session-mode
acp-set-session-config-option acp-prompt acp-cancel
;; client side
acp-request-permission acp-session-update acp-read-text-file acp-write-text-file acp-create-terminal
acp-terminal-output acp-release-terminal acp-wait-for-terminal-exit acp-kill-terminal
acp-create-elicitation acp-complete-elicitation
;; both
acp-cancel-request acp-ext-method acp-ext-notification
(acp-send-update remote-client session-id update) (acp-ask-permission remote-client session-id tool-call options)
(acp-call-ext remote method params) (acp-notify-ext remote method params)
(make-acp-loopback agent client) → (values remote-agent remote-client)   (acp-loopback-log remote)
;; conditions
acp-error acp-invalid-request acp-method-not-found acp-unsupported acp-invalid-params acp-internal-error
acp-request-cancelled acp-auth-required acp-resource-not-found acp-version-mismatch acp-permission-required
```

The rules are in the headers of `src/model.lisp`, `src/codec.lisp`, `src/capabilities.lisp`, `src/peer.lisp` and `src/loopback.lisp` on the contract branch.

## Slices

The proposed split held, with one change: **ACP-1 starts with rpc-backend-stdio 0.3.0** (the peer transport). The research showed that the stack's stdio transport cannot carry a symmetric protocol (see *Peer transport*). ACP-0 is self-contained (an in-memory loopback over `rpc-protocol-json`) and does not wait for it.

### ACP-0 — acp-protocol 0.1.0 (contracted)

This slice is the model, the GFs and the conditions, a JSON round trip of every stable message against the official examples, and the loopback pair.

**Given:** package and exports, the model (127 classes), constants and the method table, conditions and restart helpers, the GFs and their trivial defaults, the proxy methods.

**Stubbed** (`%acp0-pending`): the codec, `acp-error-for` / `acp-condition-for`, the capability queries, the connection dispatcher, `acp-handle-message`, `remote-call` / `remote-notify` and the proxies' bookkeeping, the default permission method, the helpers, the loopback transport.

**Fixtures:** every JSON-RPC example of the v1 docs at `schema-v1.34.1` (100 messages, all valid against `schema.json`) plus 16 typed fragments. They are vendored under `tests/fixtures/v1/` with the upstream Apache-2.0 license and a `VENDOR.md`.

**Tests:** 233 Rove cases (66 deftests and 8 parametrized ones with 167 rows; 288 `ok` / `ng` forms).

| File | Covers |
|------|--------|
| `support` | Fixtures, `json-equal`, a scripted test agent and a recording test client, pair helpers. |
| `model-test` | Constants. The method table against the vendored `meta.json`. **Round trip of all 100 examples** (kind, typed payload class, JSON-equal re-encode) and **16 fragments**. Typed fields of decoded initialize / prompt / tool calls / permission / errors / extensions. Building every update kind, protocol notifications, outcomes, `_meta`, JSON null and false booleans from Lisp. Envelope encoding. Raw results without a method. Absent params. Bad envelopes (-32600) and bad params (-32602 with `issues`). |
| `tolerance-test` | Unknown root and nested fields are kept. An unknown `session/update` kind, content block, tool-call content and plan content → `unknown-…`, with a verbatim round trip. Unknown enum values are kept. Unknown capabilities and `_meta` capability keys. At the connection: unknown notifications ignored, unknown requests -32601, a client method sent to the agent -32601, extension notifications and requests, unknown fields in a live request, parse errors -32700 / non-objects -32600 with `id: null`, requests before `initialize` -32600. |
| `capability-test` | `client-supports-p` (12 features) and `agent-supports-p` (13) against rich, empty and absent capabilities. Every listed feature. An unknown feature is a `type-error`. `capability-meta`. |
| `error-test` | Condition defaults. `acp-error-for` for every condition, other errors (-32603) and `rpc-error`s. `acp-condition-for` for every code and unknown ones. |
| `loopback-test` | Initialize records both sides (capabilities, info, version, `*acp-connection*` / `*acp-remote*`). The wire. Version negotiation and mismatch. Requests before initialize. **Initialize → session/new → a prompt that streams message / thought / tool call / tool call update with diff and terminal content / plan / commands, asks permission, reads and writes files and runs a terminal.** Updates come before the prompt response on the wire. The six permission restarts, unhandled → cancelled, restarts follow the options, an unknown option id, option lists. **Cancel while a permission is pending → `cancelled` outcome and stop reason**, per-session cancel. `acp-request-cancelled` → stop reason. `$/cancel_request`. set_mode's update. Load replays before its response. New-session modes. Authenticate / -32000. Elicitation. Unadvertised client (fs, terminal, plan operations) and agent (load, list) capabilities refused locally. Plan operations with the capability. Resource-not-found with data, internal errors, method-not-found, invalid params, -32800 from other methods. `retry` / `use-value` restarts. Extension calls. |

On the stubs, **5 of 233 pass** (the given constants, method table and condition defaults) and **228 fail, every one on a `%acp0-pending` error** or an assertion downstream of one. The system loads with no warnings (measured locally with `cl-repo test`).

The model was checked once against the fixtures with a throwaway codec: all 100 examples and 16 fragments round-trip. That prototype is not committed. The dispatcher / loopback tests have not been run against an implementation, so the solver may find test bugs. Those go through a contract-fix commit.

### ACP-1 — rpc-backend-stdio 0.3.0, then acp-backend-stdio 0.1.0

- **rpc-backend-stdio 0.3.0** ([#11](https://github.com/egao1980/rpc-backend-stdio/issues/11)):
  - opt-in `:request-dispatch :thread` for client-mode transports: each incoming request's handler runs on a worker and the answer is written when it returns, while notifications stay ordered;
  - `rpc-call` from inside a handler;
  - wait-until-closed;
  - the request id visible to the handler (for `$/cancel_request`).

  0.2.0 behaviour stays the default.
- **acp-backend-stdio 0.1.0**:
  - `serve-acp-stdio agent &key input output` is the agent process: both directions on its stdin / stdout, and it returns at EOF;
  - `connect-acp-stdio client &key command` launches an agent child, → `remote-agent`;
  - `$/cancel_request` is routed to the running handler;
  - stderr is left for logs, and nothing but ACP goes on stdout.
- **Tests:**
  - rpc-backend-stdio: a handler calling back, concurrent requests, notification order, close while a handler runs, the 0.2.0 suite unchanged.
  - acp-backend-stdio: the ACP-0 loopback scenarios re-run over a `make-stdio-pipe` pair; a child SBCL agent driven over real pipes (initialize → new → prompt with updates and permission → cancel → EOF exit 0); a client that advertises nothing; garbage lines answered and survived.

### ACP-2 — `cl-stack-code/acp` (cl-stack-code minor, 0.10.0 at today's 0.9.1)

An ACP agent over the SDK: a `code-acp-agent` with methods on the agent GFs. They map one-to-one onto the SDK:

- `make-client`;
- `client-new-session` / `client-resume-session` (`session/load` replays the record as updates);
- `client-turn`, whose events become `session/update`: `text_delta` → `agent_message_chunk`, thinking → `agent_thought_chunk`, `tool_use` / `tool_result` → `tool_call` / `tool_call_update` with diffs for edits, plan objects → `plan`;
- `client-interrupt` (`session/cancel`);
- the approval events → `acp-ask-permission` (allow-once / allow-always / reject-once / reject-always ↔ `:once` / `:always` / `:reject` / `:reject-all`);
- permission modes as ACP session modes (`session/set_mode`).

File reads / writes and the shell go through the client's `fs/*` / `terminal/*` when it advertises them, else the local tools. A `--acp` flag (beside `--rpc`) serves it on stdio. It advertises `loadSession`, `promptCapabilities.embeddedContext`, `sessionCapabilities.list` / `close`, and no auth methods.

- **Tests:** a headless e2e with a scripted Lisp ACP client (acp-protocol's client side + acp-backend-stdio) over stdio against a child `cl-stack-code --acp` with the **mock LLM**. It covers: initialize, new, a turn with streamed chunks and a tool call that needs permission (each answer), cancel mid-turn, set_mode, load of a finished session, a client without fs / terminal (local tools used), the record on disk, exit 0 at EOF. There are in-process variants over the loopback for the mapping tables. A demo goes in `cl-stack-demos` (`harness/acp/`, `cl-repo run`) with its output committed.

### ACP-3 — acp-parity (created at this slice)

Conformance against the official schema and examples, plus a run against real clients.

- **Schema:** every message ACP-0 emits in the ACP-2 e2e is validated against `schema/v1/schema.json` (the vendored copy) with `schema-protocol-json`. Every vendored example is decoded and re-encoded (ACP-0's suite, run against the pinned release, plus a refresh script for the next release).
- **Real clients, headless:** the official TypeScript SDK's example client and the Python SDK's client (`uv run`) drive `cl-stack-code --acp` with the mock LLM. This is the mcp-parity pattern. Zed has no headless mode. An **Emacs batch** run of agent-shell / `acp.el` (`emacs --batch`) is attempted and kept if it runs in CI on Linux, otherwise documented as a manual check.

### Later

| Row | Content |
|-----|---------|
| **ACP-4** | `acp-backend-ws` (ws-protocol) and `acp-backend-http` (http-server-protocol; Streamable HTTP when the transport RFD lands): bearer token, refuse plaintext off loopback, one connection per token. |
| **ACP-5** | Extensions: the typed outcome (`ok` / `condition` / `busy` / `unsupported` / `cancelled`) as a class, and `define-acp-extension`. The first ones: image sessions (H4b's Lisp image: list, events), unit views (H8d's `units/*`), steering (H3c). |
| **ACP-M** | Multi-client sessions: several connections attached to one session. Permission is offered to all, the first answer wins, and the rest are told the outcome. Replay on attach. |
| **ACP-v2** | Protocol version 2 once it leaves Preview: negotiation of 1 and 2 side by side. |

## Non-goals (ACP-0)

- Any transport but the in-memory loopback; threads.
- Unstable v1, v2, and the transport RFD.
- Mapping to cl-stack-code (ACP-2), multi-client (ACP-M), extension outcomes (ACP-5).
- Validating outgoing messages against the JSON Schema at run time (ACP-3 does it in tests).
