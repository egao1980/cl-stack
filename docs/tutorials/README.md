# Tutorials

Step-by-step walkthroughs that build one thing end to end. For short task recipes, see the [cookbooks](../cookbooks/README.md).

| Tutorial | Builds | Runnable code |
|----------|--------|---------------|
| [An agent that survives long runs](agent-harness.md) | An agent on `ai-agent-protocol` **0.7.0**+ (current **0.20.0**), with retries, compaction (agent and API side), a max-steps wrap-up, typed tool failures, permissions, background subagents and `AGENTS.md` discovery | [`examples/agents/`](../../examples/agents/) · `cl-repo test --system cl-stack/examples` |
| [A token-thrifty lisp-mcp session](lisp-mcp-session.md) | A fix for a failing test through `lisp-mcp` **0.5.0**+ (current **0.7.7**), with terse output, stored long output, edit + compile and background jobs | MCP transcript |
