# llm-protocol (P2)

**Issues:** [#195](https://github.com/egao1980/cl-stack/issues/195) · parent [#192](https://github.com/egao1980/cl-stack/issues/192)
**Current (2026-12-06):** `llm-protocol` **0.10.0**, `llm-protocol-openai` **0.8.0**, `llm-protocol-anthropic` **0.6.1**, `llm-backend-llama-cpp` **0.4.0**, `llm-backend-vllm-cpp` **0.4.1**.  
**Status:** shipped at `llm-protocol` **0.2.1**, [`llm-protocol-openai`](https://github.com/egao1980/llm-protocol-openai) **0.3.0**, [`llm-protocol-anthropic`](https://github.com/egao1980/llm-protocol-anthropic) **0.1.0** and [`llm-backend-llama-cpp`](https://github.com/egao1980/llm-backend-llama-cpp) **0.1.4**. What came after:

- `llm-protocol` **0.4.0**. 0.3 added `/router`, token counting and `/telemetry`. 0.4 added `retry-policy` by failure class, `llm-context-overflow`, cache-aware usage and `anchored-token-count`.
- OpenAI **0.3.2**.
- Anthropic **0.2.0**: prompt-cache breakpoints, API-side compaction, `Retry-After`.
- llama.cpp **0.1.5** over `llama-cpp` **0.2.1**.
- Cookbook: [llm.md](../cookbooks/llm.md).

`llm-protocol` is a CLOS protocol for text generation and embeddings. It is **not** a dependency of `blackboard-protocol`. **Demiurge is a consumer** of it and does not drive its design.

MCP sampling lives in [`ai-agent-protocol/mcp`](ai-agent.md), **not** here. There is no `llm-protocol/mcp`.

---

## Prior art (intersection, not a clone)

| Source | Took | Left |
|--------|------|------|
| Anthropic Messages, Gemini `Part`, OpenAI Responses Items, Vercel `LanguageModelV2` | Typed **parts**, and the **role on the turn** | Chat Completions “one message, glued concerns” as the *protocol* |
| Vercel `generateText`/`streamText`, Anthropic `messages.create`/`stream` | The `generate` and `stream-generate` generic functions | Agent `maxSteps`, `tool.execute`, UIMessage |
| OpenAI Responses | `respond` / `stream-respond` and `llm-item` | The server-side `previous_response_id` store |
| All provider SDKs | `llm-settings`, `llm-usage`, finish-reason keywords | Kwargs soup on the generic function |
| `quasi/cl-llm-provider` | `backend-supports-p` | Telos |
| OpenAI-compat / LM Studio | The first **HTTP** backend | The protocol is not the same thing as `/v1/chat/completions` |
| llama.cpp | A native CFFI backend (`libllamastack`) | Tools on that backend |
| PydanticAI | — | `ModelRequest` part-encodes-role, `ModelRetry` |

The product or agent loop, tool *execution* and UI transcripts stay out. Those belong to [ai-agent](ai-agent.md), blackboard, capability and ag-ui.

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | `llm-backend`, with `generate` / `stream-generate`, `respond` / `stream-respond` and `embed` / `embed-query`. Turns, parts and items. Tools are optional. |
| **Roles** | The keywords `:system` `:user` `:assistant` `:tool` on `llm-turn`. |
| **Parts** | `llm-text-part` `llm-image-part` `llm-tool-call-part` `llm-tool-result-part` `llm-thinking-part`. |
| **Settings** | `llm-settings` (or a plist). They are not flattened onto the generic function. |
| **Tools** | An `llm-tool` is a name, a description and JSON-schema parameters. It is **not** an executor. |
| **Finish** | `:stop` `:length` `:tool-use` `:content-filter`. |
| **Wire (HTTP)** | [`llm-protocol-openai`](https://github.com/egao1980/llm-protocol-openai) **0.3.0**: `POST {base}/chat/completions`, `/responses`, `/embeddings` and streaming. [`llm-protocol-anthropic`](https://github.com/egao1980/llm-protocol-anthropic) **0.1.0**: `POST {base}/messages` (official, vLLM or llama-server). HTTP runs on `http-backend-async` × libuv. |
| **Catalog** | `llm-provider-catalog` on the protocol (0.2.1). It maps a name to a backend. It is not LiteLLM. It is not a router. It is not `make-llm-catalogue` (capability `:llm`). |
| **Wire (native)** | [`llm-backend-llama-cpp`](https://github.com/egao1980/llm-backend-llama-cpp) **0.1.4** over [`llama-cpp`](https://github.com/egao1980/llama-cpp) **0.1.5**. CFFI binds `libllamastack` (`llama-stack.h`), **not** `llama.h`. GBNF tools and a Lisp `:chat-template` (`:auto` / `:chatml` / `:llama3`). |
| **Capability** | Optional `llm-protocol/capability`: the `:llm` catalogue (`make-llm-catalogue`), and `complete` → `generate` + `embed`. Lookup is `capability-supported-p`. |
| **Schema** | Optional `llm-protocol/schema`: `:output` is parsed by `schema-protocol`. |
| **MCP** | **Not here.** `ai-agent-protocol/mcp:make-mcp-sampling-handler`. |
| **Stream** | The generic function exists. Mock, OpenAI and llama.cpp all stream. `:on-part` receives `llm-part`s. |
| **Embed** | `embed` (a string or a sequence) returns an `llm-embed-result`. `embed-query` returns the first float vector. |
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

`turns` is a string, an `llm-turn` or a sequence. The result is an `llm-response` (`llm-response-text`, `llm-response-tool-calls`, `llm-response-thinking`, `llm-response-output`, `llm-usage`). Items are `llm-item`s (`llm-message-item`, `llm-function-call-item`, …). `embed-query` is sugar over `embed`.

| Layer | Repo | OCI |
|-------|------|-----|
| Protocol + mock + catalog | [`egao1980/llm-protocol`](https://github.com/egao1980/llm-protocol) | **0.2.1** |
| OpenAI-compat | [`egao1980/llm-protocol-openai`](https://github.com/egao1980/llm-protocol-openai) | **0.3.0** |
| Anthropic Messages | [`egao1980/llm-protocol-anthropic`](https://github.com/egao1980/llm-protocol-anthropic) | **0.1.0** |
| llama.cpp native | [`egao1980/llm-backend-llama-cpp`](https://github.com/egao1980/llm-backend-llama-cpp) | **0.1.4** |
| CFFI + overlays | [`egao1980/llama-cpp`](https://github.com/egao1980/llama-cpp) | **0.1.5** |
| Capability / schema / HTTP transport errors | `llm-protocol/capability`, `llm-protocol/schema`, `llm-protocol/http` | (same as protocol) |

Environment variables:

- `OPENAI_API_KEY` / `LM_API_TOKEN`
- `OPENAI_BASE_URL`
- `OPENAI_MODEL`
- `OPENAI_EMBEDDING_MODEL`
- `ANTHROPIC_API_KEY` / `ANTHROPIC_AUTH_TOKEN`
- `ANTHROPIC_BASE_URL`
- `ANTHROPIC_MODEL`
- `LLAMA_MODEL_PATH`

Tests inject a `request-fn` and use an async×libuv fixture. Live OpenAI tests run only with `LLM_OPENAI_LIVE=1`. The embed smoke test is `scripts/smoke-embed.lisp` in `cl-stack-llm-demo`, a local product that is **not** on GHCR.

HTTP backends type their transport failures through `llm-protocol/http` (llm-protocol 0.11.0): `with-transport-errors (:provider :url :redact)` turns a connect / reset / TLS / timeout failure into an `llm-transport-error` that is also the cause's http-protocol type (`llm-transport-timeout-error` is an `http-timeout-error` too). `without-transport-errors` wraps the caller's `on-part`, so its errors pass through. OpenAI-compat (0.9.0) and Anthropic (0.7.0) both use it.

Anthropic on vLLM or llama-server uses the same `anthropic-backend`. The constructors are `make-vllm-anthropic-backend` (`http://127.0.0.1:8000/v1`) and `make-llama-server-anthropic-backend` (`http://127.0.0.1:8080/v1`), both with **`:dialect :compat`**.

- Compat flattens native `type`s to `{name, input_schema}` and rewrites outbound `server_tool_use` to `tool_use`.
- `:native-tools` works with the official API only (`make-web-search-tool`, `make-bash-tool`, …).
- Server tools finish with `:stop`. A stream reports `:tool-use` only for client calls.
- This is not the CFFI `llm-backend-llama-cpp`.
- vLLM tools need `--enable-auto-tool-choice`.

---

## Telemetry

`llm-protocol/telemetry` 0.5.0 (llm-protocol **0.15.0**, [llm-protocol#26](https://github.com/egao1980/llm-protocol/issues/26)) puts a span around each model call and records metrics. Load the system and set a telemetry backend. Names follow the OpenTelemetry GenAI semantic conventions **v0.1.0** (2026-11-21); `llm.*` and `gen_ai.usage.cost` are our own. All names are in the [README](https://github.com/egao1980/llm-protocol#readme).

| Question | Metric |
|---|---|
| How long do calls take, and how many fail? | `gen_ai.client.inference.duration` (with `error.type`), `llm.client.errors` |
| How long until the first output? | `gen_ai.client.inference.time_to_first_chunk` |
| How many tokens? | `gen_ai.client.inference.usage.*`, `gen_ai.client.inference.operation.*` |
| What did it cost? | `llm.client.cost` (USD; absent when a price is unknown) |

- **Input tokens include cached ones** on spans and metrics; `cache_read` and `cache_write` are parts of them. `llm-usage-input-tokens` leaves cached tokens out: the Anthropic backend passes on the provider's count, the OpenAI backend subtracts the cached share. `llm-usage-prompt-tokens` is the sum for both.
- **One span per attempt**, `llm.request.attempt` from the second on. A call that passes through several spans (router, `stream-respond`) is counted once.
- **No error messages**, since a provider can echo the prompt. Failures are told apart by `llm-error-type`.
- **Prompts and answers are off by default.** `*capture-llm-content*` (`:event`, `:span`, `:both`) turns them on in the program; they go through the redaction policy, then `*llm-content-size-limit*` cuts them on a character boundary.
- A backend names its provider with `backend-provider-name`.

Demo: [`harness/llm-telemetry`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/llm-telemetry).

---

## Native llama.cpp

Lisp binds **`include/llama-stack.h`** (`libllamastack`). The overlay also stages `libllama` and `libggml*`. Never ship `libcuda` or a Vulkan ICD: the host provides those.

| Overlay | Backends |
|---------|----------|
| `linux/amd64` | CUDA + Vulkan |
| `windows/amd64` | CUDA + Vulkan |
| `darwin/arm64` | Metal |
| `linux/arm64` | CPU |

The ABI on **0.1.5** is below. Pin the Lisp tag: grammar, stream and `:parsed` need a matching overlay.

| ABI | Entry | Lisp |
|-----|-------|------|
| 1 | `llama_stack_complete` | `complete` (stays) |
| 2 | `llama_stack_complete_ex` | `:grammar` / `:grammar-root` |
| 3 | `llama_stack_complete_stream` | `:on-token` (a non-NIL return stops the stream) |
| 4 | `llama_stack_grammar_parse` | `parse-grammar` + `:parsed` (a clone; the engine outlives the handle) |

What the backend does:

- It implements `generate`, `stream-generate` and GBNF tools. `respond` calls `generate`.
- Chat turns go through `apply-chat-template`. With `:chat-template` `:auto` it infers ChatML or Llama-3 from the GGUF path. A lone user turn stays raw.
- `:output` (JSON Schema or `schema-protocol`) becomes GBNF through `json-schema-to-gbnf`.
- Raw GBNF and `:chat-template` are local to this backend (`llama-cpp-settings` / `llm-settings-extra`). They are **not** `llm-protocol` fields.
- An extra grammar **wins** over `:output` and over tools.
- `backend-supports-p` answers for `:structured-output` `:grammar` `:stream` `:tools`.
- `embed` calls `llama_stack_embed`. It works with the GGUF families llama.cpp loads: `bert`, `qwen3`, ….
- There is no GGUF Jinja. That needs ABI 5.

With an ABI 1 overlay against Lisp 0.1.5, `:grammar`, `:on-token` and `:parsed` are no-ops or fall back to a non-streaming complete. Rebuild the overlay with `publish-oci.yml` or the local `scripts/build-llama.sh`.

---

## Non-goals

- Blackboard / KSAR in this package
- MCP sampling (→ [ai-agent.md](ai-agent.md))
- Autolith fork
- Provider-side conversation store
- GGUF Jinja chat-template apply (ABI 5 / minja)
