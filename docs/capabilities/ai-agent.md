# ai-agent-protocol (P2)

**Issues:** what is left of [#195](https://github.com/egao1980/cl-stack/issues/195). The parent is [#192](https://github.com/egao1980/cl-stack/issues/192).
**Current (2026-12-06):** `ai-agent-protocol` **0.20.0**.  
**Status:** wave-1 shipped as `ai-agent-protocol` **0.2.2** with `/mcp` **0.1.0**, `/ag-ui` **0.2.0** and `/a2a` **0.1.0**. Current **0.7.0** adds `:durability` and `/telemetry` (0.3), retries, compaction, a max-steps wrap-up and typed tool failures (0.4), permissions and background subagents (0.5), and `AGENTS.md` discovery (0.6). See the cookbook [ai-agent.md](../cookbooks/ai-agent.md) and the tutorial [agent-harness.md](../tutorials/agent-harness.md).

This is an **agent loop**: it calls a model, runs the tools the model asks for, and repeats until the model is done. It is written in CLOS, is async-first and sits on top of [`llm-protocol`](llm.md). It is not the blackboard core. It is also not `ag-ui-protocol:run-agent`: use `run-ai-agent` or `run-ai-agent-async`.

```
AG-UI  ── expose ──┐
A2A    ── expose ──┼──► ai-agent-protocol (async-first)
MCP    ── call  ───┘
                    ├── function-tool (CL handler)
                    ├── nested ai-agent as tool (manager keeps control)
                    ├── handoff (specialist takes the run)
                    └── llm-protocol ──► models
```

**The core has zero MCP/A2A/AG-UI/task-protocol/telemetry-protocol deps.** Those live in optional systems: `ai-agent-protocol/mcp`, `/ag-ui`, `/a2a`, `/durability`, `/telemetry`.

The `on-event` callback receives these kinds: `:started` `:step` `:part` `:response` `:invocation` `:handoff` `:finished`. Versions 0.4–0.6 added `:retry` `:compacted` `:wrap-up` `:permission` `:subagent` `:waiting` `:inbox` `:instructions`. `%do-generate` uses `stream-generate`, and `:on-part` hops onto the event loop. `ai-agent-protocol/ag-ui` encodes the events as AG-UI events through `*ag-ui-emit*`.

---

## Locked decisions

| Decision | Choice |
|----------|--------|
| **Shape** | `ai-agent` with `run-ai-agent-async` and `run-ai-agent`. The primitive is a callback plus a cancel token, as in http `send-async`. |
| **Name** | Do **not** steal `run-agent` (`ag-ui-protocol`). |
| **Loop** | Uses the bound `event-protocol` `*event-backend*` / `*event-loop*`. Sync generate calls and tool handlers run **off-loop**. |
| **Tools** | `function-tool` (a CL handler). A nested `ai-agent` on `:tools` is one peer tool. |
| **Handoff** | `:handoffs`: the specialist **takes the run**. |
| **`defagent`** | `defclass` plus `:default-initargs`. |
| **MCP sampling** | `ai-agent-protocol/mcp:make-mcp-sampling-handler`. It is **not** part of `llm-protocol`. |
| **Approvals** | The run pauses with `:approval`. Call `invoke-approve` or `invoke-deny`, then `resume-ai-agent*`. |
| **Memory** | Optional `conversation-protocol` `:memory` / `:session`. Recall happens on prepare, remember on terminal finish. This is not RAG. |
| **Steering** | `steer-protocol` `:steering`. Rules and `SKILL.md` are applied after recall. This is not the A2A `agent-skill`. `:instructions-discovery` injects path-scoped `AGENTS.md` files as tool calls reach them (0.6). |
| **Long runs** | Set through `:extra`. `:retry-policy` works by `llm-retry-class`. `:compaction` / `:compact-at` use `compact-turns`, and compaction runs once on `llm-context-overflow`. `:max-steps` ends with a wrap-up step that uses `tool-choice :none`. Tool errors: `tool-failure` subtypes become results the model can read (0.4). |
| **Permissions** | Rules are `{action, resource, effect}`. The last match wins, and a deny on any resource wins. `:permission-policy` only tightens. `:ask` pauses with `:approval`. A deny returns feedback and does not abort the run (0.5). A tool that reports `("*")` or nothing may touch anything: deny and ask rules on specific resources apply to it. One that reports known resources and `"*"` (a shell for `sh -c …`) is denied for a known one; a deny that may concern the rest asks, an allow on `"*"` or not, and `agent-invocation-ask-reason` names the rule (0.29.0, [rule order](https://github.com/egao1980/ai-agent-protocol#permissions-rules-last-match-wins)). |
| **Subagents** | `make-subagent-tool` starts background children. A child's reply is injected before the parent's next generate. Only one level is allowed. `:subagents-on-finish` takes `:wait`, `:cancel` or `:detach` (0.5). |
| **Promises** | A later facade. No Blackbird in the protocol. |

---

## Protocol surface

```lisp
(defgeneric run-ai-agent-async (agent turns &key settings tools on-event on-part
                                callback error-callback))
(defgeneric run-ai-agent (agent turns &key settings tools on-event))
(defgeneric resume-ai-agent-async (run &key callback error-callback on-event))
```

| Layer | Repo |
|-------|------|
| Protocol | [`egao1980/ai-agent-protocol`](https://github.com/egao1980/ai-agent-protocol) **0.7.0** (wave-1: 0.2.2) |
| MCP sampling + peer tools | `ai-agent-protocol/mcp` **0.1.0** |
| AG-UI encoder | `ai-agent-protocol/ag-ui` **0.2.0** |
| A2A expose | `ai-agent-protocol/a2a` **0.1.0** |

Products: [`cl-stack-llm-tui`](https://github.com/egao1980/cl-stack-llm-tui) is a desk chat. The local canary is [`cl-stack-llm-demo`](https://github.com/egao1980/cl-stack-llm-demo), which is not on GHCR.

---

## Non-goals (wave-1)

- Blackboard / KSAR in this package
- PydanticAI toolsets
- Promises / Blackbird
- Colocating OpenAI or any product backend

## 0.15.0 — tool-source combinators (locked)

Tool sources are objects that supply tools to an agent. This release adds combinators that wrap and combine them.

The issue is [ai-agent-protocol#37](https://github.com/egao1980/ai-agent-protocol/issues/37) and the contract is [ai-agent-protocol#38](https://github.com/egao1980/ai-agent-protocol/pull/38) (branch `agent/h3e2-ai-agent-protocol-contract-c7cd`, team-solve). It comes after mcp-protocol 0.4.0. The rules are in the headers of `src/toolsets.lisp`, `src/policy/policy.lisp` and `src/mcp/source.lisp`. Prior art: pydantic-ai's toolsets and `MCPServer` (pydantic.dev/docs/ai/tools-toolsets/toolsets, …/mcp/client).

| Topic | Rule |
|-------|------|
| **Combinators** | CLOS sources with methods on `list-agent-tools`, `tool-executable-p`, `tool-needs-approval-p` and `invoke-tool-async`, so they nest. `wrapper-tool-source` delegates; subclass it for logging, metrics or timeouts. `combined` merges sources; duplicate names signal `tool-name-conflict`, and the restart `continue` keeps the first. `prefixed` adds a prefix. `renamed` takes an alist of new → old. `filtered` applies a predicate on context and tool at every step. `prepared` rewrites definitions per step; adding or renaming a tool there signals `agent-error`. `approval-required` applies a predicate on context, tool and arguments. |
| **Predicates** | `tool-predicate-p` accepts a function. With the new system `ai-agent-protocol/policy` it also accepts a policy-protocol `policy` or `layered-policy`, evaluated with the tool name as the action and the `*tool-policy-context*` facts. As a filter, `:forbid` hides the tool. As an approval, `:ask` or `:forbid` asks. Rules that decide tools are policies (the rules-and-logic rule). |
| **Rich output** | A callback may receive `agent-tool-output` (text, parts, structured). The invocation keeps the text as its result, plus `agent-invocation-parts` and `agent-invocation-structured`. When a step's invocations carry parts, the next generate gets one :user turn after the tool results with `[output of tool NAME (ID)]` and the parts. llm-protocol tool results stay text. |
| **MCP source (ai-agent-protocol/mcp 0.2.0)** | There is one source per peer, and it is unprefixed (hosts wrap it in `prefixed`). The tool list is fetched with `list-all-tools` and cached until the client's tools generation changes (`:cache-tools nil` turns the cache off). App-only tools are hidden. Results: text items joined by LF, placeholders for images, audio and blobs, image parts, and `structuredContent`. On `isError`, `:tool-error-behavior` decides: `:retry` (the default) gives `mcp-tool-result-error`, retryable; `:failed` is not retryable; `:error` gives `mcp-tool-run-error`, whose `tool-failure-kind` is `:fatal`: unhandled, it fails the run (ai-agent-protocol 0.23.0, #41). An `agent-tool-error` handler can still pick `skip-tool` or `use-value`; its `abort` restart fails the run for any kind. Transport and protocol errors are passed through as themselves. Other options: `:process-tool-call (context call-fn name args)` and a per-call `:timeout`. |
| **Later** | Deferred tool loading is locked as [0.17.0](#0170--deferred-tool-loading-locked). 0.16.0 went to H3f's resilience. |

## 0.17.0 — deferred tool loading (locked)

With many tools, sending every definition to the model on every step is wasteful. A deferred source hides most tools behind one search tool and loads them when the model asks.

The issue is [ai-agent-protocol#44](https://github.com/egao1980/ai-agent-protocol/issues/44) and the contract is [ai-agent-protocol#45](https://github.com/egao1980/ai-agent-protocol/pull/45) (branch `agent/h3e2b-ai-agent-protocol-contract-344b`, team-solve). It comes after 0.16.0 ([#39](https://github.com/egao1980/ai-agent-protocol/issues/39); renumber in merge order). The rules are in the headers of `src/deferred.lisp` and `src/mcp/adapter.lisp`. cl-stack-code H3e-2b needs it ([cl-stack-code.md](cl-stack-code.md#h3e-2b--locked)). Prior art: pydantic-ai's deferred loading and Claude Code's ToolSearch.

| Topic | Rule |
|-------|------|
| **The source** | `make-deferred-tool-source inner &key (mode :auto) (threshold 40) keep (search-tool-name "tool_search") (max-results 5) on-load` builds a wrapper. Deferrable tools are INNER's tools that KEEP (a `tool-predicate-p` predicate) does not hold for. The source is active under `:always` with one deferrable tool, under `:auto` with more than THRESHOLD, and never under `:never` (`deferred-tool-source-active-p`). |
| **Listing** | Inactive: INNER's list. Active: INNER's order without the deferred tools not loaded, then the search tool. The search tool's description is `+tool-search-description+` and the deferred names. Its parameters are `query` (required) and `max_results` (1..20). `deferred-tool-source-deferred` returns the names not loaded. |
| **The search tool** | It is executable while the source is active, never needs approval, and has resources `("*")`. `select:A,B` loads those names and reports missing ones. Other text goes to `tool-search-matches`: per word, 2 for a name hit, else 1 for a description hit; ties keep INNER's order; at most `max_results`. Matches join the loaded set. ON-LOAD gets the new names and `:via :search`. The result is "Loaded N tools; they can be called from the next step:" followed by `- NAME: DESCRIPTION` lines, or "No deferred tool matches …". Bad arguments give an `agent-error` tool error. |
| **Deferred calls (auto-load; decided by the user, 2026-11-23)** | A deferred tool not loaded is still executable by its exact name, since a skill or instructions may name it. `tool-needs-approval-p` is INNER's, so the host's permission path applies. `invoke-tool-async` (a call that path let run) loads the tool (ON-LOAD `(NAME)` `:via :call`) and delegates to INNER. The tool is listed from the next step on. A denied call loads nothing. A name INNER lacks stays an unknown tool. The loop's `%find-source` sends a name no source lists to the first source whose `tool-executable-p` is true. |
| **The loaded set** | `deferred-tool-source-loaded` returns it in load order. `setf` replaces it, for a host restoring a revision; names INNER no longer lists are skipped and kept. The set is per source, so a per-session source keeps it across runs. It is guarded by a lock. |
| **Sampling handler (ai-agent-protocol/mcp 0.3.0)** | `make-mcp-sampling-handler &key backend model max-tokens`. MODEL is GENERATE's `:model`; modelPreferences never are (0.2 passed the first hint). `maxTokens` = min(request, MAX-TOKENS). Image content becomes `llm-image-part`, audio becomes "[audio omitted]". includeContext is ignored. The result's `model` is the response's, else MODEL. |
| **Tests** | `tests/deferred-test.lisp` and `tests/sampling-handler-test.lisp` hold 30 cases. 28 fail on the stubs. Two max-tokens rows that pass a request's value through hold already. |
