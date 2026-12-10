# conversation-protocol (P1)

**Current (2026-12-06):** `conversation-protocol` **0.5.0**, `conversation-backend-sql` **0.1.0**.  
**Status:** wave-1 shipped `conversation-protocol` **0.1.0** and the `:memory` option in `ai-agent-protocol` **0.2.2**. Current **0.3.0** adds `summary-memory` / `token-window-memory` (0.2) and `compact-turns` (0.3; the agent's `:compaction`). The SQL store is in [`conversation-backend-sql`](https://github.com/egao1980/conversation-backend-sql) **0.1.0** · cookbook [conversation.md](../cookbooks/conversation.md)

CLOS **conversation memory** over [`llm-turn`](llm.md): it keeps the turns of a chat and decides which of them go back to the model. It is not RAG, and it does not add generic functions to `llm-protocol`.

Comparable designs: LangChain buffer / window / summary memory, Spring `ChatMemory`, and PydanticAI message history.

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Package** | Its own protocol (`stack-conversation`). Do not hang generic functions on `rag-protocol` or `llm-protocol`. |
| **Turns** | `llm-turn` / `coerce-turns`. There is no parallel message type. |
| **Store vs policy** | A `conversation-store` persists. A `conversation-memory` recalls and remembers. |
| **Window** | Counted in turns, not tokens (`llm-usage` is known only after the fact). All `:system` turns are kept. |
| **remember** | Appends. `:replace t` takes a snapshot (the agent's finish uses this). |
| **In-tree** | `in-memory-conversation-store`, `buffer-memory`, `window-memory`. |
| **Not 0.1.0** | LLM summary-memory, SQL persistence and a token window were left out of 0.1.0. They have shipped since: summary and token-window in 0.2.0, SQL in `conversation-backend-sql` 0.1.0, and `compact-turns` in 0.3.0. `compact-turns` makes a templated summary plus a verbatim token tail, and never splits a tool call from its result. |
| **Agent** | `:memory` / `:session` are optional. `prepare-agent-turns` recalls. A terminal finish remembers. Approval and deferred results do not persist. |

---

## Protocol surface

Package nick: `stack-conversation`.

```lisp
(defgeneric load-session (store session))
(defgeneric save-session (store session turns))
(defgeneric delete-session (store session))
(defgeneric recall (memory incoming &key session))
(defgeneric remember (memory turns &key session replace))
(defgeneric clear-memory (memory &key session))
```

| Layer | Repo | Ver |
|-------|------|-----|
| Protocol + in-process store / buffer / window / summary / token-window | [`egao1980/conversation-protocol`](https://github.com/egao1980/conversation-protocol) | **0.3.0** |
| SQL store | [`egao1980/conversation-backend-sql`](https://github.com/egao1980/conversation-backend-sql) | **0.1.0** |
| Agent hook (`:memory`, `:compaction`) | [`egao1980/ai-agent-protocol`](https://github.com/egao1980/ai-agent-protocol) | **0.7.0** |

Conditions: `conversation-missing-backend` (with a `use-value` restart) and `conversation-session-not-found` (with a `continue` restart).
