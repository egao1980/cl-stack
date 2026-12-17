# capability-protocol (P2)

**Issues:** [#194](https://github.com/egao1980/cl-stack/issues/194) · parent [#192](https://github.com/egao1980/cl-stack/issues/192) · board [#193](https://github.com/egao1980/cl-stack/issues/193)  
**Current (2026-12-06):** `capability-protocol` **0.3.0**.  
**Status:** wave-1 **done** (`capability-protocol` **0.2.1**, colocated in [`blackboard-protocol`](https://github.com/egao1980/blackboard-protocol)); current **0.2.3** (policy interceptors) · cookbook [blackboard.md](../cookbooks/blackboard.md)

A capability is a named set of operations registered on a host (a board or a live catalogue). This protocol is an extract of the Demiurge `defcapability` macro and its registry.

The core `.asd` has **zero** AI-wire dependencies. MCP *projects* a capability as an `mcp-tool`, and that happens in an adapter ([`blackboard-wire`](https://github.com/egao1980/blackboard-wire)).

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | An abstract `capability`, plus `defcapability`, `defcatalogue` and query generic functions on a host. The host is a board or a live catalogue. |
| **Dispatch** | Typed generic functions and a portable `invoke-operation`. No SBCL eql-specializer. Only declared operations run (`unknown-operation` otherwise, before any interceptor). An unanswered `:ask` is denied in `:enforce` and proceeds in `:log-only` (capability-protocol 0.5.0). |
| **Not MCP** | Do not map world I/O onto `mcp-tool` in this layer. |
| **COW** | The capability and KS registries are **shared by pointer** across `fork-workspace`. Sandboxed I/O is an adapter (for example a workspace-local compute env). |
| **Catalogues** | A catalogue separates vocabulary from instances. Vocabulary is `defcatalogue` / `catalogue-defines-p`. Instances are `register-capability` / `get-capability` / `capability-supported-p`. The interned spec is read-only, and `make-catalogue` copies it for live registration. Registering a name that is not in the vocabulary signals `unknown-capability`. |
| **Domains (GFs only)** | `:world` holds `:compute` `:code-editing` `:version-control` `:web-search` `:communication`. `:llm` holds `:llm-generation` (complete / stream-complete) plus modality names (`:llm-vision` `:llm-audio` `:llm-video` `:llm-files` `:llm-speech` …). **No** provider types here. |
| **Schema** | Optional `schema-protocol` on op descriptors. Not required in wave-1. |

---

## Protocol surface

```lisp
(defclass capability () ())
(defgeneric capability-name (cap))
(defgeneric capability-operations (cap))
(defgeneric invoke-operation (cap op-name &rest args))
(defgeneric register-capability (host cap))
(defgeneric get-capability (host name))
(defgeneric capability-supported-p (host name))
(defmacro defcapability (name doc &body operations) …)
(defmacro defcatalogue (name doc &body capability-names) …)
(defun make-catalogue (name))
```

Concrete backends (`llm-protocol` / `llm-protocol-openai`, compute via `process-protocol`) live in separate repos. They implement these generic functions and do not pull MCP or A2A into `capability-protocol`. Demiurge consumes the protocol. It does not define it.

---

## Non-goals (wave-1)

- Provider HTTP clients
- MCP / A2A / AG-UI
- A plugin DSL beyond `defcapability`
- Worktree / git isolation (a capability *may* take a workspace argument)
