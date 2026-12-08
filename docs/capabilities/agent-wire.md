# Agent wire layer (MCP / A2A / AG-UI)

This brief covers how agents talk to each other and to their tools: the wire codecs, the RPC bindings, and the three agent protocols (MCP, A2A, AG-UI) built on them.

**Issues:** [#170](https://github.com/egao1980/cl-stack/issues/170) rpc · [#184](https://github.com/egao1980/cl-stack/issues/184) sse · [#185](https://github.com/egao1980/cl-stack/issues/185) mcp · [#186](https://github.com/egao1980/cl-stack/issues/186) a2a · [#187](https://github.com/egao1980/cl-stack/issues/187) ag-ui · sibling [#192](https://github.com/egao1980/cl-stack/issues/192) blackboard  
**Status:** the implementation order is **done**.

- Cookbooks: [sse](../cookbooks/sse.md) · [rpc](../cookbooks/rpc.md) · [mcp](../cookbooks/mcp.md) · [a2a](../cookbooks/a2a.md) · [ag-ui](../cookbooks/ag-ui.md).
- The loop that sits above the wire: [ai-agent](../cookbooks/ai-agent.md) **0.7.0**.
- The sibling core: [blackboard](../cookbooks/blackboard.md) **0.2.3**.
- The LLM adapter: [llm](../cookbooks/llm.md) **0.4.0** ([#195](https://github.com/egao1980/cl-stack/issues/195)).
- Leftover P2 work: [#196](https://github.com/egao1980/cl-stack/issues/196)–[#197](https://github.com/egao1980/cl-stack/issues/197).

The HTTP client ([http-protocol](http-protocol.md)) and the HTTP server ([http-server.md](http-server.md)) are done. This wave adds the wire codecs and RPC bindings that those stacks do not own, and then puts the three agent-interop protocols on top. The think/act loop is described in [ai-agent.md](ai-agent.md). It is not part of this layer.

```text
          ai-agent-protocol     ← loop (not wire; zero MCP/A2A/AG-UI deps)
                    │
MCP / A2A / AG-UI   ← agent protocols (domain CLOS)
        │
 rpc-protocol              sse-protocol   protobuf-protocol
    ├── rpc-protocol-json                         │
    └── rpc-protocol-grpc ── grpc-protocol        │
            │                    │                │
      transports            http2/native     cl-protobufs
            │
 http-protocol / http-server-protocol / process-protocol / event-protocol
```

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | `foo-protocol` holds the generics. `foo-backend-*` holds the `defmethod`s. Each layer has one GitHub repo. |
| **No colocated backends** | This differs from `json-protocol`, which keeps jzon and yason in-tree. Natives, HTTP attach and agent bindings have different CI and dependencies. |
| **Selection DX** | You pick a backend by loading it with ASDF and setting `*foo-backend*` or `*rpc-transport*`. There is no plugin registry. |
| **Codecs** | JSON goes through [serdes](serdes.md) `:json`. Protobuf implements serdes `:protobuf`. SSE is **framing**, not a serdes format. |
| **RPC modes** | [`rpc-protocol`](rpc.md) owns `:call-response`, `:notify`, `:call-stream`, `:client-stream` and `:bidi-stream`. |
| **JSON-RPC** | It lives in a separate repo, [`rpc-protocol-json`](https://github.com/egao1980/rpc-protocol-json). Transports stay `rpc-backend-*`. Do not wrap AG-UI. |
| **gRPC** | The binding is [`rpc-protocol-grpc`](https://github.com/egao1980/rpc-protocol-grpc). The wire and channel stay in [`grpc-protocol`](grpc.md) and `grpc-backend-*`. A2A protobuf is a **backend** of `a2a-protocol`. |
| **cl-mcp** | It is a Lisp-tools *product*. It does **not** become `mcp-protocol`. It may consume `mcp-protocol` later. |

## Repo matrix

### Wire (do first)

| Repo | Role | Depends on (done) |
|------|------|-------------------|
| [`sse-protocol`](https://github.com/egao1980/sse-protocol) | `sse-event`, encode and decode, read and write generic functions | — |
| [`sse-backend-http`](https://github.com/egao1980/sse-backend-http) | The client reads events from an http-protocol stream body | http-protocol, event-protocol |
| [`sse-backend-clack`](https://github.com/egao1980/sse-backend-clack) | The server emits events as Clack `text/event-stream` | http-server-protocol |
| [`rpc-protocol-json`](https://github.com/egao1980/rpc-protocol-json) | JSON-RPC 2.0 codec | rpc-protocol |
| [`rpc-protocol-grpc`](https://github.com/egao1980/rpc-protocol-grpc) | gRPC binding (`rpc-transport` over grpc-protocol) | rpc-protocol, grpc-protocol |
| [`rpc-backend-stdio`](https://github.com/egao1980/rpc-backend-stdio) | Newline-delimited JSON-RPC over process-protocol | rpc-protocol, rpc-protocol-json, process-protocol |
| [`rpc-backend-http`](https://github.com/egao1980/rpc-backend-http) | JSON-RPC POST (client and Clack app) | rpc-protocol, rpc-protocol-json, http-protocol, http-server-protocol |
| [`rpc-backend-sse`](https://github.com/egao1980/rpc-backend-sse) | JSON-RPC messages as SSE events | rpc-protocol, rpc-protocol-json, sse-protocol |
| [`protobuf-protocol`](https://github.com/egao1980/protobuf-protocol) | serdes `:protobuf` and the proto message generic functions | serdes-protocol |
| [`protobuf-backend-cl-protobufs`](https://github.com/egao1980/protobuf-backend-cl-protobufs) | The default backend, on egao1980/cl-protobufs | WKT vendored (`2.0-rc2+`); unix plugin overlay |
| [`grpc-protocol`](https://github.com/egao1980/grpc-protocol) | gRPC wire: channel, status, connect | — |
| [`grpc-backend-http2`](https://github.com/egao1980/grpc-backend-http2) | Unary calls, interleaved bidi, and gzip/deflate frames over H2. Safe on Windows. | grpc-protocol, http-protocol |
| [`grpc-backend-native`](https://github.com/egao1980/grpc-backend-native) | The qitab/grpc C-core (linux and darwin) | grpc-protocol |

Already shipped: [`rpc-protocol`](https://github.com/egao1980/rpc-protocol), [`rpc-backend-inprocess`](https://github.com/egao1980/rpc-backend-inprocess).

### Agent protocols (after wire)

| Repo | Role | Backends |
|------|------|----------|
| [`mcp-protocol`](https://github.com/egao1980/mcp-protocol) **0.3.1** | MCP for both eras. Modern is `2026-07-28` (`server/discover`, `_meta`, and SEP-2549 `ttlMs`/`cacheScope`). Legacy is `2025-11-25` (`initialize`). It covers tools, resources and prompts. Cookbook: [mcp.md](../cookbooks/mcp.md). Canary: [`mcp-parity`](https://github.com/egao1980/mcp-parity) | [`mcp-backend-stdio`](https://github.com/egao1980/mcp-backend-stdio) **0.2.0**, [`mcp-backend-streamable-http`](https://github.com/egao1980/mcp-backend-streamable-http) **0.3.0** |
| [`a2a-protocol`](https://github.com/egao1980/a2a-protocol) **0.2.0** | Agent Card, Task, Message, Artifact. Cookbook: [a2a.md](../cookbooks/a2a.md) | [`a2a-backend-jsonrpc`](https://github.com/egao1980/a2a-backend-jsonrpc) **0.2.2**, [`a2a-backend-grpc`](https://github.com/egao1980/a2a-backend-grpc) **0.2.0**, [`a2a-backend-httpjson`](https://github.com/egao1980/a2a-backend-httpjson) **0.2.1** |
| [`ag-ui-protocol`](https://github.com/egao1980/ag-ui-protocol) **0.4.1** | `RunAgentInput` and **all 36** event types. `expand-ag-ui-chunks`. Interrupts and resume. A `/client` reducer that uses `json-patch` for `STATE_DELTA`. Cookbook: [ag-ui.md](../cookbooks/ag-ui.md). Canary: [`ag-ui-parity`](https://github.com/egao1980/ag-ui-parity) | [`ag-ui-backend-sse`](https://github.com/egao1980/ag-ui-backend-sse) **0.2.1**, [`ag-ui-backend-protobuf`](https://github.com/egao1980/ag-ui-backend-protobuf) **0.4.0** (JSON-as-WKT `google.protobuf.Value`, **not** the official `Event` oneof), [`ag-ui-backend-tui`](https://github.com/egao1980/ag-ui-backend-tui) **0.1.0** (a sink, not a wire client) |

Each domain has one application-facing API. To change the wire, load a different backend system.

## Impl order (complete)

1. `sse-protocol` (framing is self-contained) with the http and clack backends: **done** · [sse.md](../cookbooks/sse.md)  
2. `rpc-backend-stdio`, `rpc-backend-http` and `rpc-backend-sse`: **done** · [rpc.md](../cookbooks/rpc.md)  
3. `protobuf-protocol` with the cl-protobufs backend (serdes `:protobuf`): **done**  
4. `grpc-protocol` with the native backend: **done**  
5. `mcp-protocol` with stdio and Streamable HTTP: **done** · [mcp.md](../cookbooks/mcp.md)  
6. `a2a-protocol` with jsonrpc (then grpc, then REST): **done** · [a2a.md](../cookbooks/a2a.md)  
7. `ag-ui-protocol` with SSE (the protobuf transport came after): **done** · [ag-ui.md](../cookbooks/ag-ui.md)

## Loop above this layer (not inside it)

How a single agent **runs a turn** is covered in [ai-agent.md](ai-agent.md): `run-ai-agent` over `llm-protocol`. The core `.asd` has **zero** MCP, A2A or AG-UI dependencies. The optional systems (`/mcp` `/ag-ui` `/a2a`) sit on top of this wire.

How an agent **thinks on a board** is covered in [blackboard.md](blackboard.md) and [capability.md](capability.md): the KSAR loop, COW workspaces and CLOS capabilities. They have **zero** agent-wire dependencies.

This file stays about **how agents talk**. Adapters may project capabilities as MCP tools, write an A2A `send-message` as a `:pending-task`, or stream AG-UI events from the board or from `ai-agent-protocol`. Those adapters do not live in `blackboard-protocol`.

The product that composes both is `egao1980/demiurge`. It takes the same stance as `cl-mcp` towards `mcp-protocol`.

## Non-goals

- Extracting a protocol from `cl-ai-project/cl-mcp`
- Colocating backends under the protocol repo
- Colocating JSON-RPC or gRPC inside `rpc-protocol`
- JSON-RPC-over-gRPC
- Implementing MCP/A2A/AG-UI before SSE + JSON-RPC transports exist
- Putting an LLM turn loop or `agent-protocol` inside agent-wire
- Making blackboard-protocol depend on MCP / A2A / AG-UI
