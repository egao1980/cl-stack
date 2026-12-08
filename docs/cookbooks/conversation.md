# Cookbook: conversation memory

**Audience:** you want to keep chat turns across `generate` / `run-ai-agent` calls. This is **not** RAG. For that see [rag.md](rag.md).

| Piece | Package | OCI |
|-------|---------|-----|
| Protocol + buffer / window (`stack-conversation`) | [`conversation-protocol`](https://github.com/egao1980/conversation-protocol) | **0.3.0** |
| Agent hook | [`ai-agent-protocol`](https://github.com/egao1980/ai-agent-protocol) | **0.7.0** |
| Turns | [`llm-protocol`](https://github.com/egao1980/llm-protocol) | **0.4.0** |

The brief is [conversation.md](../capabilities/conversation.md).

```lisp
(cl-repo:load-system "conversation-protocol" :version "0.3.0")
```

---

## 1. Buffer / window

```lisp
(asdf:load-system "conversation-protocol")

(let ((mem (stack-conversation:make-window-memory :window-size 6 :session "chat-1")))
  (stack-conversation:remember mem
                               (list (stack-llm:user-turn "hi")
                                     (stack-llm:assistant-turn "hello")))
  (stack-conversation:recall mem "again" :session "chat-1"))
```

`recall` returns the stored turns plus the incoming ones. The incoming turns are not persisted. `remember` appends, and with `:replace t` it stores a snapshot. A window is the last N **non-system** turns plus all `:system` turns.

You can share one store across policies:

```lisp
(let ((store (stack-conversation:make-in-memory-conversation-store)))
  (stack-conversation:make-buffer-memory :store store :session "a")
  (stack-conversation:make-window-memory :store store :session "b" :window-size 4))
```

---

## 2. Agent `:memory`

```lisp
(asdf:load-system "ai-agent-protocol")

(make-ai-agent :name "echo" :backend backend
               :memory (stack-conversation:make-window-memory :window-size 8)
               :session "chat-1")
```

`prepare-agent-turns` does the recall. When the run finishes for good, the agent remembers the full run (`:replace t`). A `:session` passed to `run-ai-agent` overrides the agent's. Approval and deferred pauses do not persist.

To wire it by hand without the slot:

```lisp
(run-ai-agent agent (stack-conversation:recall mem incoming :session "s1"))
(stack-conversation:remember mem (agent-run-turns run) :session "s1" :replace t)
```

---

## 3. Compaction: summary + verbatim tail (0.3)

```lisp
(asdf:load-system "conversation-protocol/summary")

(let ((mem (stack-conversation:make-summary-memory :backend backend :tail-tokens 15000)))
  (stack-conversation:compact-turns mem turns :backend backend))
;; → (values new-turns compacted-p): system turns, one summary turn, the newest ~15k tokens verbatim
```

- **Prompt.** `+compaction-prompt+` asks for fixed headings: Objective, Requirements, Decisions, Work State, Next Move, Relevant Files, Important Context. An earlier summary is merged into the new one.
- **Transcript.** The history goes as one plain-text transcript (`render-transcript`). Tool results are clipped to `*summary-part-chars*` and thinking is dropped.
- **Tool pairs.** The cut never leaves a tool result without its call.
- **In the agent loop.** Settings `:extra (list :compaction mem)` compacts before a step over the threshold and once on context overflow ([ai-agent.md](ai-agent.md) §6). API-side compaction is a separate backend option ([llm.md](llm.md) §3).

---

## What not to do

- Don’t put this on `rag-protocol` or `llm-protocol`.
- Don’t window by tokens with `window-memory`: windows count turns. Use `summary-memory` `:tail-tokens`, which uses the backend's `count-tokens`.
- Don’t treat `remember` of a full `agent-run-turns` as append (use `:replace t`).
- Don’t put rules or `SKILL.md` here. They belong in [steer.md](steer.md).
