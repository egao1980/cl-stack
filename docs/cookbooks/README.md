# Cookbooks

Recipes organised by task. Each one shows which stack packages do the job you would use a Python or Java library for.

**New here?** The install path and the pins are in [QUICKSTART.md](../QUICKSTART.md). End-to-end walkthroughs are in the [tutorials](../tutorials/README.md).

| Cookbook | Package(s) |
|----------|------------|
| [HTTP client](http-client.md) | `cl-stack-http` / `http-protocol` (requests · httpx) |
| [JSON](json.md) | `json-protocol` (built in) · jzon · yason · `cl-stack-http` |
| [XML](xml.md) | `xml-protocol` / `xml-backend-native` (Infoset · events · `:xml`) |
| [CSV](csv.md) | `csv-protocol` (`:csv` / `:tsv` · dialects) |
| [Serdes](serdes.md) | `serdes-protocol` / formats incl. MIME · CBOR · msgpack · Avro · `encoding-protocol` (JSONL · events) |
| [Object streams](io.md) | `io-protocol` (ObjectInput/Output · prin1/read) |
| [Config](config.md) | `cl-stack-config` (TOML + env) |
| [WebSocket](websocket.md) | `ws-protocol` / async · winhttp · websocket-driver |
| [HTTP server](http-server.md) | `http-server-protocol` / Hunchentoot · Woo · Clack env |
| [CLI](cli.md) | `cli-protocol` / clingon · adopt · Windows dialects |
| [Logging](logging.md) | `log-protocol` / `log-backend-log4cl` · `log-backend-vom` · text + structured |
| [SQL](sql.md) | `sql-protocol` / `sql-query` / `sql-orm` / `sql-migrate` (Engine · Core · ORM · Alembic) |
| [Crypto & secrets](crypto.md) | `crypto-protocol` / `secrets-protocol` (seal · digest · tokens · Argon2) |
| [Subprocess](process.md) | `process-protocol` / `process-backend-uiop` (`run` · `launch`) |
| [Headless terminals](terminal.md) | `terminal-protocol` (ghostty / pure-Lisp backends) + `pty-protocol` (`with-terminal` · `with-pty`) |
| [RPC](rpc.md) | `rpc-protocol` / JSON-RPC · in-process · stdio · HTTP · SSE |
| [SSE](sse.md) | `sse-protocol` / http client · Clack server (`text/event-stream`) |
| [MCP](mcp.md) | `mcp-protocol` **0.6.0** / stdio · Streamable HTTP (tools / resources / prompts / notifications) |
| [lisp-mcp](lisp-mcp.md) | `lisp-mcp` **0.7.7** / `lisp-source-protocol` / `repl-protocol` (static analysis · structural edits · Swank/Slynk images) |
| [AG-UI](ag-ui.md) | `ag-ui-protocol` **0.4.1** / SSE · WKT proto · TUI sink (`RunAgentInput` → 36 events) |
| [A2A](a2a.md) | `a2a-protocol` / JSON-RPC · REST · gRPC (Agent Card + tasks) |
| [AI agent](ai-agent.md) | `ai-agent-protocol` **0.20.0** (`run-ai-agent`; `:memory` + `:steering`; retries · compaction · permissions · subagents; `/mcp` sampling; not `run-agent`) |
| [Blackboard](blackboard.md) | `blackboard-protocol` / `capability-protocol` (KSAR + COW, no AI wire) |
| [LLM](llm.md) | `llm-protocol` **0.10.0** / OpenAI **0.8.0** / Anthropic **0.6.1** / llama.cpp (generate · stream · embed) |
| [Conversation memory](conversation.md) | `conversation-protocol` **0.5.0** (buffer · window · summary + `compact-turns`) + agent `:memory` |
| [Steer](steer.md) | `steer-protocol` **0.4.0** (rules · `SKILL.md` · `AGENTS.md` discovery · base prompt) + agent `:steering` |
| [RAG](rag.md) | `rag-protocol` **0.1.3** / memory · sql · pgvector · hybrid · tsvector · splade · CE / text splitter |
| [Schema](schema.md) | `schema-protocol` / `schema-protocol-json` / `schema-protocol-xsd` (`defschema` · JSON Schema · XSD) |
| [Date / time / TZ](datetime.md) | `datetime-protocol` / `cl-stack-tzdata` / `cl-stack-calendars` |
| [Conditions / restarts](conditions.md) | CLHS 9 — HTTP / FS / subprocess |
| [Unicode / i18n / l10n](unicode.md) | `unicode-protocol` / `i18n-protocol` / `l10n-protocol` (+ ICU · ICU4J · sb-unicode) |
