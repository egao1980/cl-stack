# AI protocol / backend gaps vs Python / Node / Java

This document compares the LLM and agent layer of cl-stack with what Python, Node and Java offer. It is the companion to [STDLIB-GAP.md](STDLIB-GAP.md): that file covers the ANSI batteries, this one covers LLMs and agents.

The scores date from 2026-09-14. They were taken against GitHub `main` and the GHCR pins after Tracks A / B / C1–C4. The long-run agent rows were refreshed on 2026-11-18, and the versions were refreshed on 2026-12-05 against GHCR tags. The plan of record is the Demiurge plan, which is not public. Draft issue bodies are in [DEMIURGE-EPICS.md](DEMIURGE-EPICS.md). The latest gap check is [GAP-CHECK-2026-12-05.md](GAP-CHECK-2026-12-05.md).

**Comparators**

| Ecosystem | Generation | Agents | Wire | RAG / memory |
|-----------|------------|--------|------|--------------|
| Python | OpenAI / Anthropic / Google SDKs, LiteLLM | PydanticAI, LangGraph, CrewAI / AG2, OpenAI Agents SDK | FastMCP 3, official MCP, A2A Python | LlamaIndex, LangChain, Instructor |
| Node | Vercel AI SDK 6, LangChain.js | AI SDK `Agent` / `DurableAgent`, Mastra | official MCP TS, CopilotKit / AG-UI | Mastra, LlamaIndex.TS |
| Java | Spring AI 2.0, LangChain4j | Spring advisors, `langchain4j-agentic` | Spring MCP starters, LangChain4j MCP + A2A | Spring advisors, LangChain4j stores |

Do **not** clone LangChain. The split is locked: protocol generic functions, thin backends, and the product (`demiurge`) above them. A gap here means a missing *protocol or backend*. A kitchen-sink facade is not a goal.

---

## Verdict

**Wire is competitive.** cl-stack has dual-era MCP, three A2A bindings, AG-UI with all 36 events plus `/client` and a TUI, and a CLOS agent loop with HITL, handoffs, parallel tools, permissions and background subagents. That is on par with the 2026 Java and TypeScript agent kits.

**Generation shipped past wave-1.**

- `llm-protocol` 0.3.0 added `/router` (fallback, budget and latency policies), `count-tokens` / `context-window` / `fit-turns`, and `/telemetry` (`gen_ai.*` spans, A7b).
- 0.4.0 adds `retry-policy` by failure class (`llm-retry-class`), `llm-context-overflow`, cache-aware `llm-usage` and `anchored-token-count`. The library is now at 0.9.0. The catalog, `embed` and streaming stay.
- OpenAI-compat 0.8.0 streams chat and Responses and calls `/embeddings`. The image-input wire shipped.
- Anthropic Messages 0.6.1 serves official, vLLM and llama-server endpoints with the same class. Native tools work on the official endpoint only, and `:compat` flattens them. It also has the image-input wire, prompt-cache breakpoints, API-side compaction and `Retry-After`.
- Native `llama-cpp` 0.2.7 is at ABI 6. Its natives come through `asdf-native`. GBNF grammars no longer abort the image. The ABI 5 `model-chat-template` call reads the GGUF template.
- `llm-backend-llama-cpp` 0.4.0 covers generate, stream, embed and GBNF tools. `:chat-template :auto` renders the GGUF's own Jinja template (`template-backend-jinja`). When the file has none, it falls back to the model-path heuristic (`:chatml` / `:llama3`).

**RAG P0 shipped.** `rag-protocol` 0.1.3 has `ingest`, `retrieve` with time and kind filters, `analyze`, `fuse` and `encode-sparse`. Around it are the memory and SQL cosine stores, pgvector ANN, hybrid BM25, tsvector, SPLADE, a cross-encoder, and `rag-backend-text` 0.2.0 (`block-tree-chunker`). Embeddings stay on `llm-protocol`.

**Conversation memory shipped.** `conversation-protocol` 0.5.0 has buffer, window, `summary-memory` and `token-window-memory`. Its `compact-turns` produces a templated summary plus a verbatim token tail. [`conversation-backend-sql`](https://github.com/egao1980/conversation-backend-sql) 0.1.0 stores it in SQL. The agent's `:memory` is unchanged, and the agent's `:compaction` uses `compact-turns`.

**Steering shipped.** `steer-protocol` 0.4.0 has `SKILL.md`, tool-bearing skills and a git-backed versioned store. It also has path-scoped `AGENTS.md` discovery (`instruction-discovery`) and `build-system-prompt`. The agent takes `:steering` and `:instructions-discovery`. This is a different thing from the A2A `agent-skill`. [#198](https://github.com/egao1980/cl-stack/issues/198) was closed into 0.1.0.

**Evals shipped.** [`eval-protocol`](https://github.com/egao1980/eval-protocol) 0.3.0 has datasets (roles, paired trials, promotion stages), scorers, `/judge`, gate policies, calibration metrics (Brier / ECE) and drift reports. It is not LangGraph.

**Long runs shipped.** `ai-agent-protocol` 0.20.0 covers long runs. Its `:durability` has journaled subagents, the inbox and injected instructions since 0.7.0. It also has:

- retries by failure class,
- agent-side compaction, which also runs once on context overflow,
- a max-steps wrap-up,
- typed tool failures (`tool-input-error` / `tool-unavailable` / `tool-timeout`),
- permission rules (`:allow` / `:deny` / `:ask`, last match wins, policy layer),
- background subagents,
- lazily discovered `AGENTS.md`.

The walkthrough is the [agent harness tutorial](tutorials/agent-harness.md).

**Still missing as protocols:** speech and realtime (A11 / P2). These are no longer gaps: router, budget and tokens, OpenAI `prompt_cache_key` and cached-token usage, `llm-audio-part`, durability, GenAI spans, Anthropic prompt cache, and the corporate profile.

Blackboard KSAR is a *different* orchestration model. It is not a missing LangGraph.
The wire adapters of [#196](https://github.com/egao1980/cl-stack/issues/196) shipped as [`blackboard-wire`](https://github.com/egao1980/blackboard-wire) 0.1.0.
The product rewrite of [#197](https://github.com/egao1980/cl-stack/issues/197) has shipped B1–B6 and C4 (`demiurge` 0.4.2, with the decision KS and the memory chronicle adapter, published). What remains is wrap-up: B7c S9-corporate and the B8 v2 demos. That is no longer the product hole.

**Shipped leftovers:** A6b durability, A6d CI, A7b GenAI spans, C2b parity canaries, and C3b pdfium source plus native overlays (`doc-extract-backend-pdf` 0.2.1, an optional `asdf-native` component, for linux amd64/arm64, darwin arm64 and windows amd64). **C5 is on HOLD** (GraphQL, SCIM, ssh/sftp, WebDAV/CalDAV, OpenSearch, webhooks). Do not spec it further.

---

## Inventory (what exists)

Each row names a layer, its repository and version, what it does, and the hole that is left.

| Layer | Repo | Ver | Role | Hole |
|-------|------|-----|------|------|
| Generate | [`llm-protocol`](https://github.com/egao1980/llm-protocol) | **0.10.0** | Turns, parts and items. `generate`, stream and `embed`. A provider catalog. `retry-policy` with `llm-retry-class`. `llm-context-overflow`. Cache-aware usage. `/router`. `count-tokens` / `context-window` / `fit-turns`. `/telemetry` (`gen_ai.*`). A mock backend. Schema `:output`. `/capability`. `llm-audio-part` (0.8.0). Streams never fall back after a part (0.10.0). | No file/video parts (A11) |
| OpenAI wire | [`llm-protocol-openai`](https://github.com/egao1980/llm-protocol-openai) | **0.8.0** | `/chat/completions`, `/responses`, `/embeddings` and streaming. Image-input parts. `prompt_cache_key` and cached-token usage. Typed errors, `Retry-After` and context windows (0.8.0). | No audio output, realtime, batches, files or vector stores |
| Anthropic wire | [`llm-protocol-anthropic`](https://github.com/egao1980/llm-protocol-anthropic) | **0.6.1** | `POST /v1/messages` with SSE. Works with official, vLLM and llama-server endpoints. Native tools (`:dialect :compat` flattens them). Image-input parts. `:prompt-cache` breakpoints (`cache_control`), `:server-compaction` and `Retry-After`. An overflow becomes `llm-context-overflow`. | No embeddings. vLLM tools need `--enable-auto-tool-choice` |
| Native GGUF | [`llama-cpp`](https://github.com/egao1980/llama-cpp) **0.2.7** + [`llm-backend-llama-cpp`](https://github.com/egao1980/llm-backend-llama-cpp) **0.4.0** | `libllamastack` ABI 6 through `asdf-native` (optional CUDA libs). Generate, stream and embed. GBNF tools. `:chat-template :auto` renders the GGUF's own template. | Grammar/stream/` :parsed` need matching overlay |
| vLLM (native) | [`vllm-cpp`](https://github.com/egao1980/vllm-cpp) **0.2.4** + [`llm-backend-vllm-cpp`](https://github.com/egao1980/llm-backend-vllm-cpp) **0.4.1** | The vllm.cpp C ABI (`libvllm`) through native overlays, as an llm-protocol backend | The linux/amd64 overlay is CUDA |
| Agent loop | [`ai-agent-protocol`](https://github.com/egao1980/ai-agent-protocol) | **0.20.0** | `run-ai-agent(-async)`, function tools, nested agent-as-tool, `:handoffs`, HITL, `:memory`, `:steering`, `:durability` (A6b/A6d) and `/telemetry`. Also retries, compaction, max-steps wrap-up, typed tool failures, permissions, background subagents and `:instructions-discovery`. | Evals live in `eval-protocol`, which is not a graph |
| Conversation | [`conversation-protocol`](https://github.com/egao1980/conversation-protocol) **0.5.0** + [`conversation-backend-sql`](https://github.com/egao1980/conversation-backend-sql) **0.1.0** | A session with buffer, window, summary and token-window memory. `compact-turns`. A SQL store. | — |
| Steering | [`steer-protocol`](https://github.com/egao1980/steer-protocol) | **0.4.0** | `SKILL.md`, tool-bearing skills and a git versioned store. `instruction-discovery` (`AGENTS.md`). `build-system-prompt`. | Not A2A `agent-skill` |
| MCP sampling + tools | `ai-agent-protocol/mcp` | **0.1.0** | `create-message` calls `generate`. `make-mcp-tool-source`. | **Not** `llm-protocol/mcp` (does not exist) |
| AG-UI encode | `ai-agent-protocol/ag-ui` | **0.2.0** | Turns `on-event` into AG-UI events | — |
| A2A expose | `ai-agent-protocol/a2a` | **0.1.0** | A synchronous `run-ai-agent` becomes a completed task with a text artifact | No stream, no input-required, no artifacts beyond text |
| MCP | [`mcp-protocol`](https://github.com/egao1980/mcp-protocol) **0.6.0** + stdio **0.3.0** + Streamable HTTP **0.4.0** | Dual-era. Tools, resources and prompts, plus sampling generic functions. Tool annotations, server notifications, templated resources with `resources/subscribe`, and tool-argument repair. | Auth / OAuth / Tasks = non-goal |
| A2A | [`a2a-protocol`](https://github.com/egao1980/a2a-protocol) **0.2.1** + jsonrpc **0.2.2** + httpjson **0.2.1** + grpc **0.2.0** | Card, tasks and stream | Push notifications are refused |
| AG-UI | [`ag-ui-protocol`](https://github.com/egao1980/ag-ui-protocol) **0.4.1** + SSE **0.2.1** + protobuf **0.4.0** (WKT + official `Event` oneof, `ag-ui-protocol/proto`) + TUI **0.1.1** + `/client` (`json-patch`) | All 36 events, chunks and interrupts | WKT is Lisp-only in the canary |
| Blackboard | [`blackboard-protocol`](https://github.com/egao1980/blackboard-protocol) **0.3.0** + [`blackboard-journal`](https://github.com/egao1980/blackboard-journal) **0.1.0** + `capability-protocol` **0.3.0** | KSAR and COW. The `:llm` / `:world` vocabulary. Journal persistence (A6b). Policy and decision interceptors. | Zero LLM/wire deps (locked) |
| Wire adapters | [`blackboard-wire`](https://github.com/egao1980/blackboard-wire) | **0.1.0** | Connects MCP, A2A and AG-UI to the board and projects capabilities ([#196](https://github.com/egao1980/cl-stack/issues/196)) | The core asd is still wire-free |
| Evals | [`eval-protocol`](https://github.com/egao1980/eval-protocol) | **0.3.0** | Datasets (versioned, feedback ingest, roles), paired trials, promotion stages, scorers, `/judge`, gate policies, calibration (Brier / ECE) and drift | Not LangGraph |
| Durable tasks | [`task-protocol`](https://github.com/egao1980/task-protocol) **0.3.0** + [`task-backend-sql`](https://github.com/egao1980/task-backend-sql) **0.2.0** | Journal, replay, timers and cron, trees, compact and redact. A versioned event schema, activation identity and effect receipts. `/telemetry` **0.1.0**. | Agent `:durability` and the blackboard journal shipped (A6b) |
| Telemetry | [`telemetry-protocol`](https://github.com/egao1980/telemetry-protocol) **0.2.0** + `llm-protocol/telemetry` **0.3.0** | Traces and metrics. OTLP and redaction. GenAI semconv spans (A7b). | — |
| Web search | [`websearch-protocol`](https://github.com/egao1980/websearch-protocol) | **0.1.1** | `search-web` / `fetch-page`. A SearXNG backend with HTTP timeouts that skips binary pages. A `:world` op. | — |
| Compute | [`compute-protocol`](https://github.com/egao1980/compute-protocol) **0.4.0** + [`compute-backend-podman`](https://github.com/egao1980/compute-backend-podman) **0.3.0** | Sandboxed runs with limits and network control. `egress-rule` / `sandbox-network-policy`. `:compute` ops. | — |
| Browser | [`browser-protocol`](https://github.com/egao1980/browser-protocol) | **0.3.0** | CDP: replies by id, events, handlers that send commands, threads, `navigate :wait-until` and RemoteObject values. `browser-protocol/launch` (`launch-browser` / `with-browser` / `connect-cdp`) for Chrome, Chromium and Edge. A computer-use loop with image input. JSON goes through json-protocol and base64 through encoding-protocol. See the [brief](capabilities/browser.md). | OS desktop use = wave 2 |
| LDAP | [`ldap-protocol`](https://github.com/egao1980/ldap-protocol) | **0.1.0** | Bind, search and modify. OIDC on `cl-stack-oauth2`. An OpenLDAP canary (C2b). | SCIM = C5 HOLD |
| MQ | [`mq-protocol`](https://github.com/egao1980/mq-protocol) **0.1.0** + amqp / kafka | Publish, subscribe and ack. AMQP 0-9-1 and librdkafka. RabbitMQ and Redpanda canaries (C2b). | — |
| Object store | [`object-store-protocol`](https://github.com/egao1980/object-store-protocol) **0.1.0** + s3 **0.3.0** | Put, get, list and presign with SigV4. `head-object` returns size and Last-Modified (0.2.1). A MinIO canary (C2b). The s3 backend sends through http-protocol by default. It follows the botocore credential chain: env, `~/.aws/credentials` / config, profiles and session tokens. An explicit `:profile` skips the env keys. The files are read the way botocore's configparser reads them (cl-stack-config **0.3.1** `parse-ini`: a secret may hold `#` / `;`, and key names are lowercased). A live MinIO demo is in cl-stack-demos `harness/s3-minio`. | Container / IMDS / SSO credentials ([object-store-backend-s3#6](https://github.com/egao1980/object-store-backend-s3/issues/6)) |
| IMAP | `mail-protocol` **0.4.0** | SELECT / FETCH / SEARCH / IDLE + MIME | SMTP already shipped |
| Doc extract | [`doc-extract-protocol`](https://github.com/egao1980/doc-extract-protocol) **0.5.0** (DOCX / XLSX through xml-protocol, sheets and tables as table blocks) + pdf **0.2.1** + docling/unstructured/libreoffice/render/render-pdf **0.1.0** | A block tree with ids and markup. HTML and OOXML. pdfium over CFFI with native overlays (C3b). | — |
| Cache | [`cache-protocol`](https://github.com/egao1980/cache-protocol) **0.2.0** + redis **0.3.0** | Get, put, ttl and cas. In-memory and RESP3 backends. A Valkey canary (C2b). | — |
| RAG | [`rag-protocol`](https://github.com/egao1980/rag-protocol) **0.1.3** + memory / sql / pgvector **0.1.0** / hybrid **0.1.1** / tsvector / splade / cross-encoder / text **0.2.0** | Chunk, store, rerank, `ingest` and `retrieve`. ANN, BM25, FTS and sparse. `block-tree-chunker` (C3d2). | The cross-encoder default is token overlap. It is not a CE model |
| Product TUI | [`cl-stack-llm-tui`](https://github.com/egao1980/cl-stack-llm-tui) **0.1.0**, [`ag-ui-backend-tui`](https://github.com/egao1980/ag-ui-backend-tui) **0.1.1** | Desk chat and a transcript sink | Not a protocol. `cl-stack-llm-demo` is local (no GHCR) |
| Product | [`demiurge`](https://github.com/egao1980/demiurge) **0.4.2** + [`demiurge-parity`](https://github.com/egao1980/demiurge-parity) **0.1.10** | Core, improve, observe, serve, ingest, workflows and bundle, plus C4 corporate. S1–S8 run. Decision KS and memory chronicle adapter, published. | B7c S9-corporate is still skipped. B8 v2 demos |
| Leftover | [#196](https://github.com/egao1980/cl-stack/issues/196) shipped (`blackboard-wire`); [#197](https://github.com/egao1980/cl-stack/issues/197) wrap-up | B7c / B8 (`demiurge` **0.4.2** published) | C5 HOLD. A11 P2 (audio/realtime; OpenAI prompt-cache usage) | [#198](https://github.com/egao1980/cl-stack/issues/198) → `steer-protocol` **0.3.0** |

Parity canaries: [`mcp-parity`](https://github.com/egao1980/mcp-parity), [`a2a-parity`](https://github.com/egao1980/a2a-parity), [`ag-ui-parity`](https://github.com/egao1980/ag-ui-parity) (SSE JSON in full; WKT is Lisp-only).

---

## Scorecard

Status is one of **ahead**, **on-par**, **thin**, **gap** or **leave** (an intentional non-goal).

| Capability | cl-stack | Status |
|------------|----------|--------|
| Typed turns + parts | `llm-turn` / `llm-part` | **on-par** |
| Chat + Responses dual grain | `generate` + `respond` | **on-par** |
| HTTP streaming | OpenAI `stream-generate` / `stream-respond`; Anthropic Messages SSE; llama.cpp `stream-generate` | **on-par** (shipped) |
| Embeddings | `embed` / `embed-query`; OpenAI `/embeddings`; llama.cpp GGUF | **on-par** (shipped) |
| Structured output | `:output` + `schema-protocol`; llama.cpp → GBNF | **thin**: parse + `use-value`; no `ModelRetry` (locked) |
| Native GGUF | `llama-cpp` ABI 6 + backend; GGUF Jinja templates (`:chat-template :auto`) | **thin**: tools go through GBNF-constrained `{name,arguments}` (the ABI has no native tool API) |
| Provider catalog | `register-provider` / `resolve-backend` on `llm-protocol` **0.10.0** + Anthropic Messages **0.6.1** | **thin**: in-memory only; not LiteLLM |
| Fallback / router / budget | `llm-protocol/router` **0.3.0**: fallback-chain / budget / least-latency | **on-par** (shipped) |
| RAG / vector / chunk / rerank | `rag-protocol` **0.1.3** + memory / sql / pgvector / hybrid / tsvector / splade / CE / text **0.2.0** | **on-par**: ANN + BM25/RRF + FTS + sparse; `block-tree-chunker`; the CE hook is `:score-fn` |
| Conversation memory / window | `conversation-protocol` **0.5.0** + SQL store + agent `:memory` / `:compaction` | **on-par**: SQL / summary / token-window / `compact-turns` shipped |
| Token count / context mgmt | `count-tokens` / `context-window` / `fit-turns` / `anchored-token-count`; compaction on overflow; provider compaction on demand (`server-compact`, `:llm-compaction`) | **on-par** (shipped) |
| Retries / backoff | `retry-policy` by failure class; `Retry-After`; agent `:retry-policy` | **on-par** (shipped 0.4.0) |
| Prompt cache | Anthropic `cache_control` breakpoints (`:prompt-cache :auto`) + cache-read/write usage; OpenAI `prompt_cache_key` + cached-token usage | **on-par**: Anthropic (0.2.0) and OpenAI (llm-protocol-openai 0.8.0) shipped |
| Image / audio / speech / realtime | image-input wire (OpenAI + Anthropic); `llm-image-part`; `llm-audio-part` (llm-protocol 0.8.0) | **thin**: speech / realtime still P2 |
| Batch / files / vector stores | no | **leave**: hosted OpenAI vector stores are still out; the in-process store is `rag-backend-memory` |
| Agent loop (HITL / handoff / nested) | `ai-agent-protocol` **0.20.0** | **on-par**: `:durability` shipped (A6b/A6d); retries, compaction, wrap-up, permissions and background subagents shipped |
| Durable execution | `task-protocol` **0.3.0** + SQL journal + agent/board persist | **on-par** (A6b) |
| MCP / A2A / AG-UI wire | dual-era + 3 A2A + 36-event AG-UI + `blackboard-wire` **0.1.0** | **on-par** / **ahead** on AG-UI typing |
| Skills / `SKILL.md` / `AGENTS.md` | `steer-protocol` **0.4.0** + agent `:steering` / `:instructions-discovery` | **on-par**: tool-bearing + versioned store + path-scoped discovery; not A2A `agent-skill` |
| Evals / graph | `eval-protocol` **0.3.0** | **on-par** on evals. It is not LangGraph (leave) |
| GenAI spans | `llm-protocol/telemetry` **0.3.0** + agent/task `/telemetry` | **on-par** (A7b) |
| Identity / MQ / S3 / IMAP / cache / extract | ldap / mq / object-store + s3 **0.3.0** / mail **0.4.0** / cache **0.2.0** / doc-extract **0.5.0** + pdfium **0.2.1** | **on-par**: C2b canaries + C3b source and pdfium overlays shipped |
| Demiurge product | [`demiurge`](https://github.com/egao1980/demiurge) **0.4.2** ([#197](https://github.com/egao1980/cl-stack/issues/197)) | **on-par**: B1–B6 + C4 shipped; decision KS + memory chronicle adapter, published; wrap-up = B7c S9 + B8 v2 |
| Corporate profile / tier 2 | C4 shipped in 0.3.5; C5 HOLD | **thin**: S9 live-corporate still skipped; C5 not started |

Tutorial: [agent harness](tutorials/agent-harness.md). Hub cookbooks: [llm](cookbooks/llm.md) · [conversation](cookbooks/conversation.md) · [steer](cookbooks/steer.md) · [rag](cookbooks/rag.md) · [ai-agent](cookbooks/ai-agent.md) · [mcp](cookbooks/mcp.md) · [a2a](cookbooks/a2a.md) · [ag-ui](cookbooks/ag-ui.md).
