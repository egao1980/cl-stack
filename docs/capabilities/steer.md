# steer-protocol (P3)

**Issues:** [#198](https://github.com/egao1980/cl-stack/issues/198)
**Current (2026-12-06):** `steer-protocol` **0.4.0**.  
**Status:** wave-1 shipped `steer-protocol` **0.1.0** and the `:steering` option in `ai-agent-protocol` **0.2.2**. Current **0.3.0** adds tool-bearing skills and a git-backed versioned store (0.2), then path-scoped `AGENTS.md` `instruction-discovery` and `build-system-prompt` (0.3; the agent's `:instructions-discovery`) · cookbook [steer.md](../cookbooks/steer.md)

CLOS **rules and skills** that are compiled into a system prompt. This is a different thing from the A2A `agent-skill`. It adds no generic functions to `llm-protocol`, and it is not RAG.

Comparable designs: Cursor/Codex `SKILL.md` and Autolith `skill.load`.

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Package** | Its own protocol (`stack-steer`). Do not hang generic functions on `llm-protocol` or `rag-protocol`. |
| **Name** | `steer-protocol`. Never `agent-skill`, which is an A2A card field. |
| **Type** | One `steer-directive`. Its `:kind` is `:rule` or `:skill`. |
| **Compile** | The enabled directives become one system-prompt string. |
| **Apply** | Merge into a `:system` turn (`coerce-turns`). |
| **Files** | Cursor/Codex `SKILL.md` with YAML frontmatter. `load-skills-from-directory`. |
| **In-tree** | `in-memory-steering`. |
| **Agent** | `:steering` runs after memory recall. In `defagent` it is `(:steering form)`. |
| **Not 0.1.0** | Tool-bearing skills (shipped in 0.2.0) and remote skill registries (still out). |

---

## Protocol surface

Package nick: `stack-steer`.

```lisp
(defgeneric list-directives (source &key))
(defgeneric find-directive (source name &key))
(defgeneric register-directive (source directive &key))
(defgeneric unregister-directive (source name &key))
(defgeneric compile-steering (source &key))
(defgeneric apply-steering (turns source &key))
```

| Layer | Repo | Ver |
|-------|------|-----|
| Protocol + in-memory + `SKILL.md` + discovery | [`egao1980/steer-protocol`](https://github.com/egao1980/steer-protocol) | **0.3.0** |
| Agent hook | [`egao1980/ai-agent-protocol`](https://github.com/egao1980/ai-agent-protocol) | **0.7.0** |

Conditions and their restarts: `steer-missing-source` (`use-value`), `steer-unknown-directive` (`use-value` / `continue`) and `steer-skill-not-found` (`use-value`).
