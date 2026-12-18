# ag-ui-protocol (P1)

**Issues:** [#187](https://github.com/egao1980/cl-stack/issues/187)
**Current (2026-12-06):** `ag-ui-protocol` **0.4.1**, protobuf backend **0.4.0**.  
**Status:** shipped at `ag-ui-protocol` **0.3.0** with SSE **0.2.1**, protobuf **0.3.0** and TUI **0.1.0**. The current `ag-ui-protocol` **0.4.1** and protobuf **0.4.0** add the official `@ag-ui/proto` `Event` oneof (`ag-ui-protocol/proto`). The events are typed. This is **not** JSON-RPC.

[AG-UI](https://docs.ag-ui.com/concepts/events) is a protocol between an agent and a UI. The client POSTs a `RunAgentInput` and the server streams events back. All **36** upstream event types decode (`every-upstream-event-type-is-modelled`).

The **agent loop** is described in [ai-agent.md](ai-agent.md) (`run-ai-agent`). This package owns the **wire generic function** `run-agent`.

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | Events are `schema-protocol` `defschema` classes, plus the `run-agent` generic function. Transports are backends. |
| **JSON Schema** | `schema-protocol-json`. It emits draft-07 (`ag-ui-json-schema`), validates incoming JSON (`validate-ag-ui-json`) and validates tool `parameters` (`validate-tool-arguments`). |
| **Default backend (A)** | `ag-ui-backend-sse` **0.2.1**: sse-protocol over http-server-protocol. |
| **Second backend (B)** | `ag-ui-backend-protobuf` **0.4.0**. It sends JSON as well-known types (`google.protobuf.Value` via serdes `:wkt`), length-prefixed, as `application/vnd.ag-ui.event+proto`. The official `Event` oneof has its own media type, `application/vnd.ag-ui.event+oneof` (`encode-ag-ui-event-oneof` / `decode-ag-ui-event-oneof` in `ag-ui-protocol/proto`). This backend does **not** put JSON octets in SSE. |
| **TUI sink** | `ag-ui-backend-tui` **0.1.0** folds events into a transcript. It is not a wire client. Painting is optional (`/tuition`). |
| **Client reducer** | `ag-ui-protocol/client` provides `verify-events` and `apply-event` / `reduce-events`. `STATE_DELTA` is applied with [`json-patch`](https://github.com/egao1980/json-patch) **0.1.0**, bounded by `*max-patch-operations*` / `*max-patch-nodes*`; a rejected patch is `state-patch-error` and leaves the state as it was (ag-ui-protocol 0.5.0). |
| **Chunks** | `*_CHUNK` is a convenience for producers. `expand-ag-ui-chunks` (or a `chunk-expander`) rewrites chunks to START/CONTENT/END. |
| **Unknown events** | `decode-ag-ui-event` returns an `unknown-ag-ui-event`, which keeps the table and re-encodes it verbatim. With `:strict t` it signals. `validate-ag-ui-json` stays strict. |
| **Interrupts** | `RUN_FINISHED` with `outcome: "interrupt"` and `interrupts[]`. Resume goes through `RunAgentInput.resume`, checked by `validate-resume`. |
| **Accept** | `make-ag-ui-app` negotiates: a proto media type gets binary, anything else gets SSE. A GET on the agent path returns `AgentCapabilities`. |
| **Not JSON-RPC** | Do not route through `rpc-protocol-json`. The official HTTP shape is `POST RunAgentInput`, answered with SSE events. |
| **`:key-style`** | Does **not** inherit. Every event subclass must repeat `(:key-style :camel)`. |

The reasoning, activity and subagent families are **shipped**. They are no longer wave-2 non-goals.

---

## Repo layout

| Layer | Repo | OCI |
|-------|------|-----|
| Protocol | [`egao1980/ag-ui-protocol`](https://github.com/egao1980/ag-ui-protocol) | **0.3.0** |
| Client reducer | `ag-ui-protocol/client` | (same) |
| SSE (A) | [`egao1980/ag-ui-backend-sse`](https://github.com/egao1980/ag-ui-backend-sse) | **0.2.1** |
| Protobuf (B) | [`egao1980/ag-ui-backend-protobuf`](https://github.com/egao1980/ag-ui-backend-protobuf) | **0.3.0** |
| TUI sink | [`egao1980/ag-ui-backend-tui`](https://github.com/egao1980/ag-ui-backend-tui) | **0.1.0** |
| Canary | [`egao1980/ag-ui-parity`](https://github.com/egao1980/ag-ui-parity) | SSE JSON is covered in full. WKT is Lisp-only. |

---

## Protocol surface

```lisp
;; defschema ag-ui-event (:tag event-type :key-style :camel)
;; slot is EVENT-TYPE with wire key "type" (CL:TYPE is package-locked)
(defclass run-agent-input ()
  (thread-id run-id parent-run-id state messages tools context
   forwarded-props resume))
(defclass ag-ui-agent () ())   ; local handler; default = echo last user text
(defclass ag-ui-backend () ())
(defvar *ag-ui-backend* nil)
(defvar *ag-ui-emit* nil)

(defgeneric run-agent (backend input &key on-event))
(defgeneric encode-ag-ui-event (event &key format))   ; :json | :protobuf (WKT)
(defgeneric decode-ag-ui-event (source &key format strict))
(defgeneric serve-ag-ui (backend &key path host port))
(defun make-ag-ui-app (agent &key path event-format
                         allowed-hosts allowed-origins max-body-bytes))  ; Clack: POST → SSE / proto
(defun expand-ag-ui-chunks (events))
```

Guard (0.6.0): `make-ag-ui-app` answers 403 to a Host / Origin that does not name the server (`middleware-cors:wrap-origin-guard`, GET too), 415 to a POST that is not `application/json`, 413 to a body over `:max-body-bytes` (default `http-server-protocol:*max-request-body-bytes*`; NIL = no limit).

`STATE_DELTA` is an RFC 6902 JSON Patch. The client reducer applies it with `json-patch`.

---

## Event types (all 36)

| Family | Types |
|--------|--------|
| Run | `RUN_STARTED` `RUN_FINISHED` `RUN_ERROR` |
| Step | `STEP_STARTED` `STEP_FINISHED` |
| Text | `TEXT_MESSAGE_START` `TEXT_MESSAGE_CONTENT` `TEXT_MESSAGE_END` `TEXT_MESSAGE_CHUNK` |
| Tools | `TOOL_CALL_START` `TOOL_CALL_ARGS` `TOOL_CALL_END` `TOOL_CALL_RESULT` `TOOL_CALL_CHUNK` |
| State | `STATE_SNAPSHOT` `STATE_DELTA` `MESSAGES_SNAPSHOT` |
| Activity | `ACTIVITY_SNAPSHOT` `ACTIVITY_DELTA` |
| Subagent | `SUBAGENT_STARTED` `SUBAGENT_FINISHED` `SUBAGENT_ERROR` |
| Reasoning | `REASONING_START` `REASONING_END` `REASONING_MESSAGE_START` `REASONING_MESSAGE_CONTENT` `REASONING_MESSAGE_END` `REASONING_MESSAGE_CHUNK` `REASONING_ENCRYPTED_VALUE` |
| Thinking (deprecated upstream) | `THINKING_START` `THINKING_END` `THINKING_TEXT_MESSAGE_START` `THINKING_TEXT_MESSAGE_CONTENT` `THINKING_TEXT_MESSAGE_END` |
| Ext | `RAW` `CUSTOM` |

The test `every-upstream-event-type-is-modelled` pins this list.

---

## Non-goals

- CopilotKit React kit
- Putting `run-ai-agent` in this package
