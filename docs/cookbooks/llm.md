# Cookbook: LLM generate / stream / embed

This cookbook shows how to call a language model from Lisp: generate text, stream it and compute embeddings. It keeps the provider out of the blackboard core.

| Piece | Package | OCI |
|-------|---------|-----|
| Protocol + mock + catalog (`stack-llm`) | [`llm-protocol`](https://github.com/egao1980/llm-protocol) | **0.4.0** |
| OpenAI-compat (`stack-llm-openai`) | [`llm-protocol-openai`](https://github.com/egao1980/llm-protocol-openai) | **0.3.2** |
| Anthropic Messages (`stack-llm-anthropic`) | [`llm-protocol-anthropic`](https://github.com/egao1980/llm-protocol-anthropic) | **0.2.0** |
| llama.cpp native | [`llm-backend-llama-cpp`](https://github.com/egao1980/llm-backend-llama-cpp) | **0.1.5** |
| CFFI + overlays | [`llama-cpp`](https://github.com/egao1980/llama-cpp) | **0.2.1** |

The brief is [llm.md](../capabilities/llm.md) (#195). `llm-protocol` is an adapter and is **not** a dependency of `blackboard-protocol`. Demiurge consumes it. Related cookbooks:

- Sampling: [ai-agent.md](ai-agent.md).
- Conversation memory: [conversation.md](conversation.md).
- Rules and skills: [steer.md](steer.md).
- RAG, chunking and retrieval: [rag.md](rag.md).

```lisp
(cl-repo:load-system "llm-protocol" :version "0.4.0")
(cl-repo:load-system "llm-protocol-openai" :version "0.3.2")
(cl-repo:load-system "llm-protocol-anthropic" :version "0.2.0")
```

---

## 1. Mock

```lisp
(asdf:load-system "llm-protocol")

(let ((b (stack-llm:make-mock-llm-backend)))
  (stack-llm:llm-response-text (stack-llm:generate b "hi")))
;; ⇒ "echo: hi"
(stack-llm:llm-response-text (stack-llm:respond b "hi"))
;; ⇒ "echo: hi"  ; items→turns then generate
(stack-llm:embed-query b "hi" :dimensions 8)
```

With turns and parts:

```lisp
(stack-llm:generate b (list (stack-llm:system-turn "be brief")
                            (stack-llm:user-turn "ping")))
```

`stream-generate` and `stream-respond` take `:on-part`, a function of an `llm-part`. Settings are given as `(make-llm-settings :temperature 0)` or as the plist `'(:temperature 0)`.

---

## 2. OpenAI-compatible (LM Studio / OpenRouter)

Bind **`http-backend-async` × libuv** as the HTTP client (dexador is in maintenance). The default base URL is LM Studio's, `http://127.0.0.1:1234/v1`.

```lisp
(asdf:load-system "llm-protocol-openai")
(asdf:load-system "event-backend-libuv")
(asdf:load-system "http-backend-async")

(setf http-backend-async:*event-backend-maker*
      #'event-backend-libuv:make-libuv-backend)
(setf http-protocol:*http-backend*
      (http-backend-async:make-async-backend))

(let ((b (stack-llm-openai:make-openai-compat-backend)))
  (stack-llm:llm-response-text
   (stack-llm:generate b "ping"
                       :settings '(:temperature 0 :max-tokens 32)))
  (stack-llm:llm-response-text
   (stack-llm:respond b "ping"
                     :settings '(:temperature 0 :max-tokens 32)))
  (stack-llm:stream-generate b "ping" :on-part #'print)
  (stack-llm:stream-respond b "ping" :on-part #'print)
  (stack-llm:embed-query b "ping"))
```

The environment variables `OPENAI_API_KEY` / `LM_API_TOKEN` / `OPENAI_BASE_URL` / `OPENAI_MODEL` / `OPENAI_EMBEDDING_MODEL` fill in omitted initargs. The default chat model is `gpt-4o-mini`, and the default embedding model is `text-embedding-3-small`.

Each call maps to one endpoint:

- `list-models` → `GET {base}/models`.
- `respond` → `POST {base}/responses`.
- `embed` → `POST {base}/embeddings` (float only).
- `stream-generate` → `/chat/completions` with `stream: true` (chat.completion.chunk SSE, ended by `[DONE]`).
- `stream-respond` → `/responses` with `stream: true` (`response.output_text.delta`, reasoning deltas, `response.function_call_arguments.*`, `response.completed` / `failed`). Compat servers that stream `/responses` as chat chunks are accepted.

`:on-part` gets the text and thinking deltas. The assembled `llm-response` is returned at EOF.

```lisp
(stack-llm:generate b "add 1 and 2"
  :tools (list (stack-llm:make-llm-tool :name "sum")))
;; finish-reason :tool-use → llm-response-tool-calls
```

`llm-settings-extra` is merged onto the JSON body after the first-class fields. Set `LLM_OPENAI_LIVE=1` to run the live HTTP tests.

---

## 3. Anthropic Messages (official / vLLM / llama-server)

One backend class covers all three servers. The default base URL is the official one, `https://api.anthropic.com/v1`. Bind async × libuv as above. `max_tokens` is required (default 4096). The backend sends both headers: `x-api-key` **and** `Authorization: Bearer`.

```lisp
(asdf:load-system "llm-protocol-anthropic")

(let ((b (stack-llm-anthropic:make-anthropic-backend)))
  (stack-llm:llm-response-text
   (stack-llm:generate b "ping" :settings '(:temperature 0 :max-tokens 32)))
  (stack-llm:stream-generate b "ping" :on-part #'print))

(stack-llm-anthropic:make-vllm-anthropic-backend)          ; http://127.0.0.1:8000/v1
(stack-llm-anthropic:make-llama-server-anthropic-backend)  ; http://127.0.0.1:8080/v1
```

Notes:

- vLLM and llama-server use `:dialect :compat`. Native Anthropic `type`s are flattened to `{name, input_schema}`, and an outbound `server_tool_use` becomes `tool_use`.
- `:native-tools` works with the **official API only**.
- vLLM tools need `--enable-auto-tool-choice`.
- Environment: `ANTHROPIC_API_KEY` / `ANTHROPIC_AUTH_TOKEN` / `ANTHROPIC_BASE_URL` / `ANTHROPIC_MODEL` / `ANTHROPIC_VERSION` / `ANTHROPIC_BETA`.
- When `list-models` gets a 404, it returns the default model.
- Thinking blocks and their `signature` round-trip.
- This talks to llama-server over HTTP. It is not the CFFI backend `llm-backend-llama-cpp`.

The official API has native tools. `web_search` / `web_fetch` / `code_execution` are **server** tools. `bash` / `text_editor` / `computer` / `memory` are **client** tools: you execute the `tool_use` yourself.

```lisp
(stack-llm-anthropic:make-web-search-tool :max-uses 3)
(stack-llm-anthropic:make-bash-tool)
```

Server tools arrive as `server_tool_use` plus `*_tool_result` in the same assistant message, and the finish reason is usually `:stop`. A stream finishes with `:tool-use` **only** for a client call. `tool_choice` takes `:auto`, `:none`, `:required` (sent as `any`) or a string (sent as `{type:tool,name}`).

The provider catalog maps a name to a backend. It is not LiteLLM and not a router:

```lisp
(let ((cat (stack-llm:make-in-memory-provider-catalog)))
  (stack-llm:register-provider cat "anthropic"
                               (stack-llm-anthropic:make-anthropic-backend))
  (stack-llm:register-provider cat "vllm"
                               (stack-llm-anthropic:make-vllm-anthropic-backend))
  (multiple-value-bind (b model)
      (stack-llm:resolve-backend cat "anthropic:claude-sonnet-5-5")
    (stack-llm:generate b "ping" :model model)))
```

A reference can be written as `"anthropic:claude"`, `:vllm` or `("openai" "gpt-4o")`. A missing name signals `llm-unknown-provider`, with a `use-value` restart.

**Long runs (Anthropic 0.2.0):**

```lisp
(stack-llm-anthropic:make-anthropic-backend
 :prompt-cache :auto          ; 4 breakpoints: last tool, system, last two messages (official API)
 :server-compaction 150000)   ; API-side compaction (beta compact-2026-01-12); t, an integer ≥ 50000, or a plist
```

- **Cache usage.** `llm-usage-cache-read-tokens` and `llm-usage-cache-write-tokens` report it. `llm-usage-prompt-tokens` is input plus cache read plus cache write.
- **Context overflow.** A 400 or 413 "prompt is too long" signals `llm-context-overflow`.
- **Retry-After.** The header reaches `llm-http-error-retry-after`.
- **Mid-stream errors.** A mid-stream `overloaded_error` is a retryable 529.

---

## 3b. Retries and token counts (`llm-protocol` 0.4)

```lisp
(stack-llm:llm-retry-class c)        ; → :rate-limit | :overloaded | :transient | :context-overflow | NIL
(stack-llm:with-retry-policy (:policy (stack-llm:make-retry-policy :max-attempts 5 :base-delay 2 :max-delay 30))
  (stack-llm:generate b "ping"))     ; sleeps per retry-delay between attempts
(stack-llm:anchored-token-count b turns :usage last-usage :anchor-count n)
;; measured usage for the first N turns + count-tokens estimate for the rest
```

`retry-delay` is `min(max-delay, Retry-After or base·2^(attempt-1), doubled when :overloaded)`. The agent loop uses the same policy without blocking the event loop. See [ai-agent.md](ai-agent.md) §6.

---

## 4. Native llama.cpp

This backend runs the model in-process. It binds `libllamastack` through CFFI (not `llama.h`).

- **Overlays.** linux/amd64 and windows/amd64 ship CUDA+Vulkan, darwin ships Metal, linux/arm64 is CPU. The host supplies `libcuda` or the Vulkan ICD.
- **Loading.** The natives load at ASDF load through `asdf-native` (0.2.0). Every library is optional, so a checkout without natives still loads and `llama-available-p` is NIL. `$LLAMA_CPP_NATIVE` overrides the location. `LLAMA_CPP_FLAVOR=cpu|cuda|vulkan` picks a local `lib/<os>-<arch>-<flavor>/` build.
- **Pins.** Pin the Lisp side at **0.2.0** (backend **0.1.5**). Grammar, streaming and `:parsed` need an ABI 2+ overlay. ABI 1 is the fallback.

```lisp
(asdf:load-system "llm-backend-llama-cpp")

(let ((b (stack-llm-llama-cpp:make-llama-cpp-backend
          :model-path (uiop:getenv "LLAMA_MODEL_PATH"))))
  (stack-llm:llm-response-text (stack-llm:generate b "ping"))
  (stack-llm:stream-generate b "ping" :on-part #'print)
  (stack-llm:embed-query b "ping"))
```

`respond` calls `generate`. `:tools` are turned into a GBNF grammar for `{name,arguments}` / `{content}`. Chat turns are formatted with the extra setting `:chat-template` (`:auto` / `:chatml` / `:llama3`); a lone user turn stays raw. `LLAMA_MODEL_PATH` fills in an omitted `:model-path`.

For GBNF, `:output` (JSON Schema / `schema-protocol`) goes through `json-schema-to-gbnf`. Raw GBNF is local to this backend: it is **not** an `llm-protocol` field. It wins over `:output`:

```lisp
(stack-llm:generate b "Oslo" :output schema)

(stack-llm:generate b "move"
  :settings (stack-llm-llama-cpp:llama-cpp-settings
             :grammar "root ::= [a-h] [1-8]"))

(stack-llm:generate b (list (stack-llm:system-turn "Be brief.")
                            (stack-llm:user-turn "hi"))
  :settings (stack-llm-llama-cpp:llama-cpp-settings
             :chat-template :chatml))
```

At the CFFI level (same overlay), `llama-cpp:complete` takes `:grammar` / `:grammar-root` (ABI 2), `:on-token` (ABI 3; a non-NIL return stops generation) and `:parsed` from `parse-grammar` (ABI 4; clone, engine outlives handle).

`backend-supports-p` reports `:structured-output` `:grammar` `:stream` `:tools`. An embedding smoke test is in [`cl-stack-llm-demo`](https://github.com/egao1980/cl-stack-llm-demo), `scripts/smoke-embed.lisp` (not on GHCR).

---

## 5. Structured output (`schema-protocol` + `schema-protocol-json`)

Structured output asks the model for JSON that matches a schema and parses the reply into a Lisp object. `defschema` defines the model, `schema-protocol-json` emits the JSON Schema, and `schema-protocol:parse` parses the reply. This is not a PydanticAI `Agent` or a retry loop.

```lisp
(asdf:load-system "llm-protocol/schema")

(stack-schema:defschema city ()
  (name string)
  (country string))

(let ((r (stack-llm:generate b "Capital of Norway as JSON."
                             :output 'city
                             :settings '(:temperature 0 :max-tokens 256))))
  (stack-llm:llm-response-text r)          ; raw JSON string
  (slot-value (stack-llm:llm-response-output r) 'name))  ; "Oslo"
```

Pass `:output` to `generate` / `respond`, or set `llm-settings-output`. On the OpenAI wire this is `response_format.json_schema`, or `text.format` for Responses. A reply that does not parse signals `llm-output-error`. There is no automatic retry.

To read the content, use `llm-response-content` (the parts), `llm-response-text` or `llm-response-thinking`.

---

## 6. Capability `complete` + catalogue lookup

```lisp
(asdf:load-system "llm-protocol/capability")
(let* ((b (stack-llm:make-mock-llm-backend))
       (cat (stack-llm:make-llm-catalogue b)))
  (stack-capability:capability-supported-p cat :llm-tools)        ; T
  (stack-capability:capability-supported-p cat :llm-embeddings)   ; T (mock)
  (stack-capability:capability-supported-p cat :llm-vision)       ; NIL
  (stack-llm:llm-response-text
   (stack-capability:complete
    (stack-capability:get-capability cat :llm-generation) "hi")))
```

Vocabulary (`catalogue-defines-p :llm :llm-video`) is not the same as an instance (`capability-supported-p cat :llm-video`). `register-llm-backend` copies the live catalogue onto a blackboard. This capability catalogue is **not** `llm-provider-catalog`.

For an MCP host: do **not** add a second `create-message`. Sampling is `ai-agent-protocol/mcp:make-mcp-sampling-handler`. See the [ai-agent cookbook](ai-agent.md).

---

## What not to do

- Don’t add `llm-protocol` to `blackboard-protocol` `:depends-on`.
- Don’t treat `/v1/chat/completions` as the protocol. That’s one backend.
- Don’t colocate the OpenAI, Anthropic, or llama.cpp wire in `llm-protocol`.
- Don’t treat the provider catalog as LiteLLM or a router. It only maps a name to a backend.
- Don’t load `llm-protocol/mcp`. It does not exist.
- Don’t default the HTTP client to dexador. Bind async × libuv.
- Don’t clone PydanticAI `Agent` / output-tools / `ModelRetry`. `:output` with `schema-protocol` is enough.
- Don’t put tool *execution* here. It belongs to the capability, [ai-agent](ai-agent.md) or the product.
- Don’t put RAG / chunk / vector-store generic functions here. They belong to [rag-protocol](rag.md).
- Don’t put conversation memory generic functions here. They belong to [conversation-protocol](conversation.md).
- Don’t put rules / `SKILL.md` generic functions here. They belong to [steer-protocol](steer.md).
- Don’t put raw GBNF on `llm-protocol`. Use `llama-cpp-settings` only.
- Don’t fork Autolith `cl-llm-provider-api`.
- Don’t copy Demiurge’s `generate-text` / `generate-with-tools` split.
