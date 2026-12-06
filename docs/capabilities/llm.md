# llm-protocol (P2)

**Issues:** [#195](https://github.com/egao1980/cl-stack/issues/195) · parent [#192](https://github.com/egao1980/cl-stack/issues/192)
**Current (2026-12-06):** `llm-protocol` **0.10.0**, `llm-protocol-openai` **0.8.0**, `llm-protocol-anthropic` **0.6.1**, `llm-backend-llama-cpp` **0.4.0**, `llm-backend-vllm-cpp` **0.4.1**.  
**Status:** shipped at `llm-protocol` **0.2.1** + [`llm-protocol-openai`](https://github.com/egao1980/llm-protocol-openai) **0.3.0** + [`llm-protocol-anthropic`](https://github.com/egao1980/llm-protocol-anthropic) **0.1.0** + [`llm-backend-llama-cpp`](https://github.com/egao1980/llm-backend-llama-cpp) **0.1.4**. Current: `llm-protocol` **0.4.0** (`/router`, token counting, `/telemetry` in 0.3; `retry-policy` by failure class, `llm-context-overflow`, cache-aware usage, `anchored-token-count` in 0.4) · OpenAI **0.3.2** · Anthropic **0.2.0** (prompt-cache breakpoints, API-side compaction, `Retry-After`) · llama.cpp **0.1.5** over `llama-cpp` **0.2.1** · cookbook [llm.md](../cookbooks/llm.md)

CLOS generation + embeddings protocol. **Not** a `blackboard-protocol` dependency. **Demiurge is a consumer**, not the driver.

MCP sampling is [`ai-agent-protocol/mcp`](ai-agent.md) — **not** here. There is no `llm-protocol/mcp`.

---

## Prior art (intersection, not a clone)

| Source | Took | Left |
|--------|------|------|
| Anthropic Messages, Gemini `Part`, OpenAI Responses Items, Vercel `LanguageModelV2` | Typed **parts**; **role on the turn** | Chat Completions “one message, glued concerns” as the *protocol* |
| Vercel `generateText`/`streamText`, Anthropic `messages.create`/`stream` | `generate` + `stream-generate` GFs | Agent `maxSteps`, `tool.execute`, UIMessage |
| OpenAI Responses | `respond` / `stream-respond` + `llm-item` | Server-side `previous_response_id` store |
| All provider SDKs | `llm-settings`, `llm-usage`, finish-reason keywords | Kwargs soup on the GF |
| `quasi/cl-llm-provider` | `backend-supports-p` | Telos |
| OpenAI-compat / LM Studio | First **HTTP** backend | Protocol ≠ `/v1/chat/completions` |
| llama.cpp | Native CFFI backend (`libllamastack`) | Tools on that backend |
| PydanticAI | — | `ModelRequest` part-encodes-role, `ModelRetry` |

Product/agent loop, tool *execution*, UI transcripts stay out. Those are [ai-agent](ai-agent.md) / blackboard / capability / ag-ui.

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | `llm-backend` + `generate` / `stream-generate` + `respond` / `stream-respond` + `embed` / `embed-query`. Turns + parts + items. Tools optional. |
| **Roles** | Keywords `:system` `:user` `:assistant` `:tool` on `llm-turn`. |
| **Parts** | `llm-text-part` `llm-image-part` `llm-tool-call-part` `llm-tool-result-part` `llm-thinking-part`. |
| **Settings** | `llm-settings` (or a plist). Not flattened onto the GF. |
| **Tools** | `llm-tool` = name / description / JSON-schema parameters. **Not** an executor. |
| **Finish** | `:stop` `:length` `:tool-use` `:content-filter`. |
| **Wire (HTTP)** | [`llm-protocol-openai`](https://github.com/egao1980/llm-protocol-openai) **0.3.0**: `POST {base}/chat/completions` + `/responses` + `/embeddings` + streaming. [`llm-protocol-anthropic`](https://github.com/egao1980/llm-protocol-anthropic) **0.1.0**: `POST {base}/messages` (official / vLLM / llama-server). HTTP = `http-backend-async` × libuv. |
| **Catalog** | `llm-provider-catalog` on the protocol (0.2.1). Name → backend. Not LiteLLM. Not a router. Not `make-llm-catalogue` (capability `:llm`). |
| **Wire (native)** | [`llm-backend-llama-cpp`](https://github.com/egao1980/llm-backend-llama-cpp) **0.1.4** over [`llama-cpp`](https://github.com/egao1980/llama-cpp) **0.1.5**. CFFI to `libllamastack` (`llama-stack.h`), **not** `llama.h`. GBNF tools + Lisp `:chat-template` (`:auto` / `:chatml` / `:llama3`). |
| **Capability** | Optional `llm-protocol/capability` — `:llm` catalogue (`make-llm-catalogue`) + `complete` → `generate` + `embed`. Lookup is `capability-supported-p`. |
| **Schema** | Optional `llm-protocol/schema` — `:output` → `schema-protocol` parse. |
| **MCP** | **Not here.** `ai-agent-protocol/mcp:make-mcp-sampling-handler`. |
| **Stream** | GF exists. Mock + OpenAI + llama.cpp all stream. `:on-part` gets `llm-part`s. |
| **Embed** | `embed` (string or sequence) → `llm-embed-result`. `embed-query` → first float vector. |
| **Autolith** | Do not fork `cl-llm-provider-api`. |

---

## Protocol surface

```lisp
(defclass llm-backend () ())
(defgeneric generate (backend turns &key model settings tools tool-choice output))
(defgeneric stream-generate (backend turns &key model settings tools tool-choice output on-part))
(defgeneric respond (backend items &key model settings tools tool-choice output))
(defgeneric stream-respond (backend items &key model settings tools tool-choice output on-part))
(defgeneric embed (backend inputs &key model dimensions encoding-format))
(defgeneric list-models (backend &key))
(defgeneric backend-supports-p (backend feature))
(defgeneric register-provider (catalog name backend &key models))
(defgeneric resolve-backend (catalog designator))
```

`turns`: string, `llm-turn`, or a sequence. Result is `llm-response` (`llm-response-text`, `llm-response-tool-calls`, `llm-response-thinking`, `llm-response-output`, `llm-usage`). Items: `llm-item` (`llm-message-item`, `llm-function-call-item`, …). `embed-query` is sugar over `embed`.

| Layer | Repo | OCI |
|-------|------|-----|
| Protocol + mock + catalog | [`egao1980/llm-protocol`](https://github.com/egao1980/llm-protocol) | **0.2.1** |
| OpenAI-compat | [`egao1980/llm-protocol-openai`](https://github.com/egao1980/llm-protocol-openai) | **0.3.0** |
| Anthropic Messages | [`egao1980/llm-protocol-anthropic`](https://github.com/egao1980/llm-protocol-anthropic) | **0.1.0** |
| llama.cpp native | [`egao1980/llm-backend-llama-cpp`](https://github.com/egao1980/llm-backend-llama-cpp) | **0.1.4** |
| CFFI + overlays | [`egao1980/llama-cpp`](https://github.com/egao1980/llama-cpp) | **0.1.5** |
| Capability / schema | `llm-protocol/capability`, `llm-protocol/schema` | (same as protocol) |

Env: `OPENAI_API_KEY` / `LM_API_TOKEN` · `OPENAI_BASE_URL` · `OPENAI_MODEL` · `OPENAI_EMBEDDING_MODEL` · `ANTHROPIC_API_KEY` / `ANTHROPIC_AUTH_TOKEN` · `ANTHROPIC_BASE_URL` · `ANTHROPIC_MODEL` · `LLAMA_MODEL_PATH`. Tests inject `request-fn` plus an async×libuv fixture; live OpenAI behind `LLM_OPENAI_LIVE=1`. Embed smoke: `cl-stack-llm-demo` `scripts/smoke-embed.lisp` (local product, **not** on GHCR).

vLLM / llama-server Anthropic: same `anthropic-backend`, `make-vllm-anthropic-backend` (`http://127.0.0.1:8000/v1`) / `make-llama-server-anthropic-backend` (`http://127.0.0.1:8080/v1`), **`:dialect :compat`**. Compat flattens native `type`s to `{name, input_schema}` and rewrites outbound `server_tool_use` → `tool_use`. `:native-tools` is official only (`make-web-search-tool`, `make-bash-tool`, …). Server tools finish `:stop`; stream `:tool-use` only for client calls. Not CFFI `llm-backend-llama-cpp`. vLLM tools need `--enable-auto-tool-choice`.

---

## Native llama.cpp

Lisp binds **`include/llama-stack.h`** (`libllamastack`). Overlay also stages `libllama` + `libggml*`. Never ship `libcuda` / Vulkan ICD — host provides those.

| Overlay | Backends |
|---------|----------|
| `linux/amd64` | CUDA + Vulkan |
| `windows/amd64` | CUDA + Vulkan |
| `darwin/arm64` | Metal |
| `linux/arm64` | CPU |

ABI on **0.1.5** (pin the Lisp tag; grammar / stream / `:parsed` need a matching overlay):

| ABI | Entry | Lisp |
|-----|-------|------|
| 1 | `llama_stack_complete` | `complete` (stays) |
| 2 | `llama_stack_complete_ex` | `:grammar` / `:grammar-root` |
| 3 | `llama_stack_complete_stream` | `:on-token` (non-NIL stops) |
| 4 | `llama_stack_grammar_parse` | `parse-grammar` + `:parsed` (clone; engine outlives handle) |

Backend: `generate` / `stream-generate` / GBNF tools. `respond` → `generate`. Chat turns use `apply-chat-template` (`:chat-template` `:auto` infers ChatML / Llama-3 from the GGUF path; lone user stays raw). `:output` (JSON Schema / `schema-protocol`) → GBNF via `json-schema-to-gbnf`. Raw GBNF / `:chat-template` are backend-local (`llama-cpp-settings` / `llm-settings-extra`) — **not** `llm-protocol` fields. Extra grammar **wins** over `:output` and over tools. `backend-supports-p`: `:structured-output` `:grammar` `:stream` `:tools`. `embed` → `llama_stack_embed` (GGUF families llama.cpp loads: `bert`, `qwen3`, …). No GGUF Jinja (needs ABI 5).

An ABI 1 overlay against Lisp 0.1.5: `:grammar` / `:on-token` / `:parsed` are no-ops or fall back to non-streaming complete. Rebuild the overlay (`publish-oci.yml` / local `scripts/build-llama.sh`).

---

## Non-goals

- Blackboard / KSAR in this package
- MCP sampling (→ [ai-agent.md](ai-agent.md))
- Autolith fork
- Provider-side conversation store
- GGUF Jinja chat-template apply (ABI 5 / minja)
