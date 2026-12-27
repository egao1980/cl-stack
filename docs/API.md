# cl-stack API conventions

This page holds the conventions that cl-stack protocols, backends and facades follow. After the rules it lists the protocol sets, each with a link to its brief.

**Install / first load:** see [QUICKSTART.md](QUICKSTART.md).

**Style:** CLOS protocols with a developer experience on the level of Python's. It is not Java SPI and not Boost policies.

## Layers

1. **`foo-protocol`** is a tiny ASDF system: generic functions, conditions and value types. It has almost no dependencies.
2. **The `cl-stack/foo` facade** holds keyword-heavy helpers with sane defaults. This is what the cookbooks teach.
3. **`foo-backend-*`** systems hold the `defmethod`s. ASDF and the pins select a backend. There is no plugin DSL.

## Rules

- User-facing APIs take keywords in preference to positional arguments. The exceptions are binary operations and the field and n arguments of `date-add`.
- Errors are conditions, with restarts where useful. Do not report errors through status codes only. See [conditions.md](capabilities/conditions.md).
- An application sees one async style: promises, callbacks or an await macro, and only one of them. Several **event-loop backends** are available through `event-protocol`.
- Resources use `with-` macros and `unwind-protect`.
- No god base classes.
- Experts get escape hatches: `raw-*` functions, or a way to inject upstream objects.

## Wave-1 protocol set

- `event-protocol` (OCI **0.5.0**): run, defer, cancel, sleep, register-io, wake-call, submit and close-event-loop. It has several backends and a default pin.  
  **Brief:** [capabilities/event-protocol.md](capabilities/event-protocol.md). The developer experience is **promises**. The default backend is **libuv** and the second is **libev**. The `:executor` of `submit` is a thunk runner, not a pool type. Backends may plug in [`cl-stack-executors`](https://github.com/egao1980/cl-stack-executors).
- `http-protocol` (OCI **0.5.2**): synchronous and asynchronous send, with request and response values.  
  **Brief:** [capabilities/http-protocol.md](capabilities/http-protocol.md)
- `http-backend-async` (OCI **0.4.0**): the async backend on `event-protocol` (libuv by default, or libev). A blocking `send` runs on a shared I/O thread (`async-io-group`, one long-lived loop per event backend class), and `:io-loop :own` gives a client its own. The in-flight limits are `*max-in-flight*` (64) and `*max-in-flight-per-host*` (16), and per client `:max-in-flight` / `:max-in-flight-per-host`. Closing a client fails waiting requests with `http-client-closed-error`, and a dead I/O thread fails them with `io-loop-error` (0.3.0, [http-backend-async#105](https://github.com/egao1980/http-backend-async/pull/105); several loops per group are pending as [http-backend-async#108](https://github.com/egao1980/http-backend-async/issues/108)).  
  **Brief:** [capabilities/http-protocol.md](capabilities/http-protocol.md#shared-io-loop-http-backend-async-03x)
- `ws-protocol` (OCI **0.6.0**): connect, send, on-message, ping and close.  
  **Brief:** [capabilities/ws-protocol.md](capabilities/ws-protocol.md)

## Wave-2 data protocol set

- `json-protocol` (OCI **0.3.0**): encode and decode (RFC 8259). A built-in backend is the default. **jzon** and **yason** are optional.  
  **Brief:** [capabilities/json-protocol.md](capabilities/json-protocol.md) · cookbook [json.md](cookbooks/json.md). Streaming is P2.
- `xml-protocol`: well-formed XML 1.0 with namespaces, as an Infoset, as pull events and through a writer. The default backend is **xml-backend-native**.  
  **Brief:** [capabilities/xml-protocol.md](capabilities/xml-protocol.md) · cookbook [xml.md](cookbooks/xml.md)
- `babel`: UTF-8 octets to strings and back. See [text-unicode.md](capabilities/text-unicode.md).
- `unicode-protocol`: the UCD, normalization, IDNA and breaks. See [unicode-protocol.md](capabilities/unicode-protocol.md).
- `locale-protocol`: locale identity, current locale, OS discovery, Accept-Language negotiation, locale parameters. See [locale.md](capabilities/locale.md).
- `i18n-protocol`: locales, MF2 templating and catalogs. See [i18n.md](capabilities/i18n.md).
- `l10n-protocol`: collation, and number and date formatting. See [l10n.md](capabilities/l10n.md).
- `concurrency-protocol` (`stack-concurrency`): threads, locks, semaphores, condition variables, per Lisp; `bordeaux-threads` (bt2) only for third-party code. See [concurrency.md](capabilities/concurrency.md).
- `cl-stack-config` (OCI **0.3.1**): environment variables and **TOML** (tomlet), `.env` files (python-dotenv), and `load-into` typed settings over schema-protocol. See [config.md](capabilities/config.md).
- `http-server-protocol` (OCI **0.5.0**): a CLOS server lifecycle. The app contract is the **Clack env**. Hunchentoot is the default backend, and Woo is there for Unix.  
  **Brief:** [capabilities/http-server.md](capabilities/http-server.md) · cookbook [http-server.md](cookbooks/http-server.md)
- `middleware-protocol` 0.4.0: the abstract middleware layer. It has one `handle` generic function. Middleware are mixin classes (`:around` / `:before` / `:after`), ordered by the class precedence list. `make-handler` builds run-time stacks. There are request property bags, and `map-response` covers immediate, Clack-streamed and promised responses. Adapters and middlewares are separate repos: `middleware-backend-clack` (Clack bridge), `middleware-backend-blackbird`, `middleware-timing`, `middleware-headers`, `middleware-cors`.  
  **Brief:** [capabilities/middleware.md](capabilities/middleware.md) (M0: [middleware-protocol#1](https://github.com/egao1980/middleware-protocol/pull/1))
- `session-protocol` (OCI **0.2.1**): anonymous server-side sessions for Clack apps (`stack-session`). It has JSON values, a store protocol over cache-protocol, `token-urlsafe 32` ids, a cookie policy, and `begin-session` / `finish-session` phases for middleware.  
  **Brief:** [capabilities/session.md](capabilities/session.md) ([#426](https://github.com/egao1980/cl-stack/issues/426))

## Wave-2 app tooling (briefs locked)

- `cli-protocol` (OCI **0.2.1**): command tree, parse and run. The default backend is **clingon** and the alternate is **adopt**.  
  **Brief:** [capabilities/cli.md](capabilities/cli.md) (#103)
- `io-protocol` (OCI **0.2.0**): a **CLOS shell** in the manner of ObjectInput/Output (`read-object` / `write-object`). It does **no serdes**.  
  **Brief:** [capabilities/io.md](capabilities/io.md) · **Cookbook:** [cookbooks/io.md](cookbooks/io.md)
- `serdes-protocol` (OCI **0.4.0**): format encode and decode, Gray / JSONL / events, and a media-type registry. It is **implemented by** `json-protocol`, `yaml-protocol` (`:yaml` **0.3.0**), sexp (**0.3.0**), `csv-protocol` **0.1.0**, `xml-protocol` **0.1.0**, `arrow-protocol` **0.5.1**, `protobuf-protocol` **0.3.0**, `mime-protocol` **0.3.7**, `cbor-protocol` **0.1.0**, `messagepack-protocol` **0.1.0**, `avro-protocol` **0.1.3** and `encoding-protocol` **0.6.2** (`/serdes`).  

  **Brief:** [capabilities/serdes.md](capabilities/serdes.md) · **Cookbook:** [cookbooks/serdes.md](cookbooks/serdes.md)
- `csv-protocol`: RFC 4180 dialects. It handles whole documents, row streams and events, and it implements serdes `:csv` / `:tsv`.  
  **Brief:** [capabilities/csv-protocol.md](capabilities/csv-protocol.md) · cookbook [csv.md](cookbooks/csv.md)
- `log-protocol`: **text** logging (log4j pattern) and **structured** logging (JSON/SEXP via serdes). The backends are [`log-backend-log4cl`](https://github.com/egao1980/log-backend-log4cl) and [`log-backend-vom`](https://github.com/egao1980/log-backend-vom), in separate repos.  
  **Brief:** [capabilities/logging.md](capabilities/logging.md) (#102)
- `schema-protocol`: CLOS interchange models (`defschema` / `defenum` / `:tag`). Schema documents go through `emit-schema` / `parse-schema` (`:json` / `:xsd` / `:arrow` / `:avro`).  
  **Brief:** [capabilities/schema.md](capabilities/schema.md) · cookbook [schema.md](cookbooks/schema.md)
- `datetime-protocol`: instant, duration, period, date and zone. IANA data is `cl-stack-tzdata`. Holidays are `cl-stack-calendars`. It is **not** a `local-time` pin.  
  **Brief:** [capabilities/datetime.md](capabilities/datetime.md) ([#105](https://github.com/egao1980/cl-stack/issues/105)) · cookbook [datetime.md](cookbooks/datetime.md)
- Conditions and restarts: CLHS 9. pathlib is the gold standard.  
  **Brief:** [capabilities/conditions.md](capabilities/conditions.md) ([#107](https://github.com/egao1980/cl-stack/issues/107)) · cookbook [conditions.md](cookbooks/conditions.md)
- SQL stack, in three layers: [capabilities/sql.md](capabilities/sql.md) (#101)  
  - `sql-protocol` (OCI **0.3.0**): connectivity and **pooling** over **cl-dbi** (sqlite3 / postgres).
  - `sql-query`: a composable **CLOS DSL** (SQLAlchemy Core checklist). **ANSI** is built in. `sql-query-sqlite3` / `sql-query-postgres` dialect backends (OCI **0.2.0**).
  - `sql-orm` (OCI **0.4.0**): a first-party lispy CLOS ORM (`defmodel`). It is **not** Mito. It has schema algebra and reflection. Cookbook: [sql.md](cookbooks/sql.md)
  - `sql-migrate` (`stack-sql-migrate`, OCI **0.2.1**): an Alembic-style revision runner. It is linear, and it versions sql-orm ops.
- `crypto-protocol`: recipes (`seal`/`unseal`, AES-256-GCM) and hazmat digest / HMAC / AEAD. The default backend is **Ironclad**.  
  **Brief:** [capabilities/crypto.md](capabilities/crypto.md) (#104) · cookbook [crypto.md](cookbooks/crypto.md)
- `secrets-protocol`: CSPRNG, tokens, compare, UUID and password KDF. Default: OS via Ironclad.  
  **Brief:** [capabilities/secrets.md](capabilities/secrets.md) (#104)
- `process-protocol` (OCI **0.4.2**): subprocess spawn and pipes (UIOP). It is **not** RPC.  
  **Brief:** [capabilities/process.md](capabilities/process.md) (#106)
- `rpc-protocol`: interaction modes (`:call-response` / `:notify` / `:call-stream` / `:client-stream` / `:bidi-stream`). JSON-RPC is `rpc-protocol-json`. The gRPC binding is `rpc-protocol-grpc`.  
  **Brief:** [capabilities/rpc.md](capabilities/rpc.md) (#170) · cookbook [rpc.md](cookbooks/rpc.md)
- `logic-protocol` / `sat-protocol` / `policy-protocol` (Track L; OCI **0.5.0** / **0.6.1** / **0.4.1**). The first is Datalog rules with incremental deltas and proofs (default `logic-backend-datalog` **0.5.0**; ASP and imported Prolog later). The second is propositional SAT (`sat-backend-dpll` **0.2.0**, `sat-backend-cdcl` **0.5.0**). The third is permit / forbid / ask policies with layers, obligations and SAT-based analysis.  
  **Brief:** [capabilities/logic.md](capabilities/logic.md)
- Agent policy (**draft**). The decision points of an agent run are `handle` requests. Wrapping concerns are middleware mixins. Decisions are conditions with a `use-decision` restart that enforces operator rules. Agent-written policies are Datalog, checked with SAT before they load. A spend cap reserves worst-case cost.  
  **Brief:** [capabilities/agent-policy.md](capabilities/agent-policy.md)

## Agent wire (P1 — MCP / A2A / AG-UI)

The HTTP client and server are done. Each wire codec and binding is a `*-protocol` plus `*-backend-*` in **its own GitHub repo**. Overview: [capabilities/agent-wire.md](capabilities/agent-wire.md). The implementation order is complete.

- `sse-protocol`: `text/event-stream` framing. Backends: http (client) and clack (server).  
  **Brief:** [capabilities/sse.md](capabilities/sse.md) (#184) · cookbook [sse.md](cookbooks/sse.md)
- `rpc-protocol-json` / `rpc-protocol-grpc`: the JSON-RPC codec and the gRPC binding (separate repos).
- `rpc-backend-stdio` / `rpc-backend-http` / `rpc-backend-sse`: JSON-RPC transports (#170) · cookbook [rpc.md](cookbooks/rpc.md)
- `protobuf-protocol`: serdes `:protobuf`, plus proto3 JSON and WKT. Backend: `protobuf-backend-cl-protobufs` **0.3.1** (cl-protobufs).  
  **Brief:** [capabilities/protobuf.md](capabilities/protobuf.md)
- `grpc-protocol`: the gRPC wire (channel / status). Calls go through `rpc-protocol-grpc`.  
  **Brief:** [capabilities/grpc.md](capabilities/grpc.md)
- `mcp-protocol`: MCP client and server. Backends: stdio and Streamable HTTP. Canary: [`mcp-parity`](https://github.com/egao1980/mcp-parity).  
  **Brief:** [capabilities/mcp.md](capabilities/mcp.md) (#185) · cookbook [mcp.md](cookbooks/mcp.md)
- `a2a-protocol`: Agent Card and Task. Backends: jsonrpc, **grpc/protobuf** and httpjson.  
  **Brief:** [capabilities/a2a.md](capabilities/a2a.md) (#186) · cookbook [a2a.md](cookbooks/a2a.md)
- `ag-ui-protocol`: typed UI events (not JSON-RPC). Backends: SSE, protobuf and a TUI sink. A `/client` reducer (`json-patch` for `STATE_DELTA`).  
  **Brief:** [capabilities/ag-ui.md](capabilities/ag-ui.md) (#187) · cookbook [ag-ui.md](cookbooks/ag-ui.md)
- `acp-protocol`: Agent Client Protocol (editor ↔ agent, v1 / schema 1.34.1). It has the model, the agent and client GFs, and permission restarts. Backend: stdio (ACP-1).  
  **Brief:** [capabilities/acp.md](capabilities/acp.md)

Capability issues must include a **Protocol surface** section before anyone codes backends.  
The implementation order for the wire was sse → rpc transports → protobuf/grpc → mcp → a2a → ag-ui. It is **done**.

## AI agent loop (P2 — above wire)

This is not agent-wire and it is not the blackboard. It is a CLOS loop over `llm-protocol`. **Do not** steal `ag-ui-protocol:run-agent`: that is the wire GF.

- `ai-agent-protocol` (OCI **0.20.0**): `run-ai-agent` / `run-ai-agent-async`. Function tools, nested agents and handoffs. `:memory` / `:steering`. Optional `/mcp` `/ag-ui` `/a2a`. The core has **zero** wire dependencies.
- `steer-protocol`: rules and `SKILL.md` (`stack-steer`). It is not the A2A `agent-skill`.  
  **Brief:** [capabilities/ai-agent.md](capabilities/ai-agent.md) · cookbook [ai-agent.md](cookbooks/ai-agent.md)
- `cl-stack-code` (OCI **0.19.0**): the coding agent product (`stack-code`). Headless `cl-stack-code -p` gives text, JSON or stream-JSON output. It has user, project and local settings, `AGENTS.md` discovery, and permission rules and modes over `ai-agent-protocol` and `agent-tools`. It also has an interactive TUI (H3b), sessions (H3c), and plan mode with projected diffs, approve / reject and drift restarts (H5a contract, 0.4.0).
  **Brief:** [capabilities/cl-stack-code.md](capabilities/cl-stack-code.md)
- `agent-eval` (Track E, OCI **0.2.0**): agent evals on `eval-protocol` (`stack-agent-eval`). An agent adapter protocol mirrors Harbor's `BaseAgent` (`nop`, `oracle`, `command`, and cl-stack-code `-p` stream-json first). There is a Terminal-Bench 2.x task loader. Task environments run on `compute-protocol`: a local one, and podman in `agent-eval/podman`. Grading goes through the task's `tests/test.sh` and reward file. `eval-run` records hold pass, tokens, cost, time and transcripts, with save / load and run comparisons. Later: `agent-eval-terminal-bench` (Harbor) and `agent-eval-cl-corpus` (CL issues and PRs from MIT / BSD repos).  
  **Brief:** [capabilities/evals.md](capabilities/evals.md)
- `llm-protocol` (OCI **0.10.0**): CLOS turns and typed parts, with `generate` / `stream-generate` / `respond` / `stream-respond` / `embed`. OpenAI-compat and llama.cpp are backends.  
  **Brief:** [capabilities/llm.md](capabilities/llm.md) ([#195](https://github.com/egao1980/cl-stack/issues/195)) · cookbook [llm.md](cookbooks/llm.md)

MCP sampling is `ai-agent-protocol/mcp:make-mcp-sampling-handler`. It is **not** `llm-protocol`.

## Terminal emulation (P2 — brief locked)

- `terminal-protocol`: a headless emulator. `terminal-feed` turns octets into frames, cells and the cursor. `encode-key` / `encode-mouse` / `encode-paste` encode input. Effects go through `terminal-host`. The default backend is **libghostty-vt 1.0** (`ghostty-vt` CFFI) and the second is pure Lisp. **No PTY** here: that is a separate brief, later.
  **Brief:** [capabilities/terminal.md](capabilities/terminal.md) ([#264](https://github.com/egao1980/cl-stack/issues/264))

- `pty-protocol`: spawn a program on a pseudo-terminal, then read and write octets, resize, signal and wait. It has one native backend over a small C ABI (forkpty-style on Unix, ConPTY on Windows).
  **Brief:** [capabilities/pty.md](capabilities/pty.md) ([#270](https://github.com/egao1980/cl-stack/issues/270))

- `tui-protocol` (OCI **0.8.0**): full-screen terminal programs. `init` / `update` / `view` work over a canvas of `terminal-protocol` cells. It has a diff renderer and an input decoder, and headless (`terminal-protocol`) and real-tty backends.
  **Brief:** [capabilities/tui.md](capabilities/tui.md) ([#274](https://github.com/egao1980/cl-stack/issues/274))

- `tui-markdown` (OCI **0.2.1**): markdown and diff rendering for `tui-protocol` (`stack-tui-md`). It has a CommonMark-subset parser (plain-list AST) and a renderer to styled runs, a `markdown-stream` whose completed blocks never re-render, and a unified / side-by-side diff renderer for `diff-protocol` values and unified text, with word-level highlighting. H1c contract.
  **Brief:** [capabilities/tui-markdown.md](capabilities/tui-markdown.md)

- `markdown-protocol` (OCI **0.5.0**): a CommonMark 0.31.2 (652/652) + GFM (tables, strikethrough, autolinks, task lists, footnotes; 23/23) parser and writer (`stack-markdown`). `parse-markdown` / `parse-markdown-document` take `:html`, `:titles`, `:extensions`, `:code-metadata` and `:max-nesting` and give a plain-list block / inline AST that is compared with `EQUAL`; `write-markdown` writes it back, keeping recorded code block style. No dependencies. Used by `tui-markdown`, `html-markdown` and `doc-extract-protocol`'s `parse-markup`.
  **Brief:** [capabilities/markdown.md](capabilities/markdown.md)

- `html-markdown` (OCI **0.1.0**): the markdown AST (from markdown or Org) as html-protocol nodes (`stack-html-markdown`). The HTML is CommonMark-shaped. It has a URL function (default `safe-url`), heading offsets and ids, and `unknown-markdown-node` with `continue` / `use-value`.
  **Brief:** [capabilities/html-markdown.md](capabilities/html-markdown.md)

- `org-markup` (OCI **0.1.1**): an Org-mode subset parser (`stack-org`). `parse-org` gives markdown-protocol's AST plus the `#+KEY: value` keywords. No dependencies.
  **Brief:** [capabilities/org-markup.md](capabilities/org-markup.md)

- `highlight-protocol` (OCI **0.1.0**): build-time syntax highlighting (`stack-highlight`). `tokenize` gives `(class . text)` tokens that round-trip the input, over a fixed class set. Lexers are CLOS objects in an alias registry (Common Lisp / Emacs Lisp / Scheme, Python, shell, console, JSON, YAML, diff), total and linear on any string. There are `highlight-nodes` / `highlight-html` (html-protocol `hl-` spans), `highlight-stylesheet` (css-protocol, light / dark `--hl-*` palettes) and `tokenize-lines` for styled-run renderers. Used by cl-blog; tui-markdown is next.
  **Brief:** [capabilities/highlight.md](capabilities/highlight.md)

- `image-protocol` (OCI **0.4.0**; `image-backend-stb` **0.3.1**, `image-backend-lisp` **0.1.0**): decode and encode PNG, JPEG, GIF and BMP (plus opt-in PSD, HDR, PNM, TGA) into straight-alpha pixels. It has several backends, by priority (stb native, pure Lisp). Limits apply before allocation. Metadata is read, not applied. Editing operations (0.2.0): resize (nearest / box / bilinear / bicubic / Lanczos3, premultiplied), thumbnail, fit, crop, rotate, flip, Porter-Duff over.
  **Brief:** [capabilities/image.md](capabilities/image.md) ([#275](https://github.com/egao1980/cl-stack/issues/275)) · research [image-libraries.md](research/image-libraries.md)

## Music notation, audio and recognition (P2)

General-purpose notation infrastructure for lead sheets and choral or small-ensemble scores: theory values, an immutable score model with stable ids and provenance, MusicXML / MIDI, engraving, batch audio, and recognisers that mark their guesses.

- `music-theory` (OCI **0.6.0**; key fit with a tuning offset): spelled pitch, interval, line of fifths, key, meter and metric weight, rational time, tempo / phrase-window arithmetic, chord-symbol grammar with dialects and essential-tone priorities, Roman numerals, spelling, key detection, transposition.
  **Brief:** [capabilities/music-theory.md](capabilities/music-theory.md)
- `score-protocol` **0.4.0** · `score-backend-musicxml` **0.1.1** · `score-parity` **0.1.0** · `midi-protocol` **0.1.0** · `score-backend-midi` **0.2.0**: an FSet-backed score model, an edit-operation algebra, condensed / unfold / part views, MusicXML 4.0 + `.mxl`, an SMF codec, and score ↔ MIDI with quantisation.
  **Brief:** [capabilities/score.md](capabilities/score.md)
- `engrave-protocol` (OCI **0.1.0**) · `engrave-backend-verovio` (planned): SVG pages as xml-protocol trees with an element id map, timemaps from the model (unfolded), PDF through a printer (`browser-protocol`), a reference `null-engine`, conformance checks.
  **Brief:** [capabilities/engrave.md](capabilities/engrave.md)
- `audio-protocol` (OCI **0.2.0**, DSP basics) · `audio-backend-fluidsynth` (AU1, feasibility checked) · `audio-backend-{ffmpeg,world,signalsmith}` (planned): PCM buffers, WAV, mixing and loops, resampling, MIDI → mixdown or stems, decoding, DSP, voice analysis / resynthesis, pitch and time stretch (batch).
  **Brief:** [capabilities/audio.md](capabilities/audio.md) (AU0: [audio-protocol#1](https://github.com/egao1980/audio-protocol/pull/1); AU3 contract: [audio-protocol#4](https://github.com/egao1980/audio-protocol/pull/4))
- `transcribe-protocol` (OCI **0.1.0**) · `transcribe-backend-pyin` (OCI **0.1.0**) · `transcribe-backend-basic-pitch` · `transcribe-parity` (later): monophonic audio-to-notes transcription of sung or hummed lines. It gives note events (rational seconds, MIDI pitch with cents, confidence) and the f0 contour with voicing. The protocol removes the take's tuning offset and per-phrase drift. There is a music-theory key fit against the key hint, the mir_eval note F-measure, test synthesis, an oracle and a YIN baseline.
  **Brief:** [capabilities/transcribe.md](capabilities/transcribe.md) ([#425](https://github.com/egao1980/cl-stack/issues/425); T0 contract: [transcribe-protocol#1](https://github.com/egao1980/transcribe-protocol/pull/1))
- `omr-protocol` · `omr-backend-{ensemble,audiveris,llm}` · parity suite: an OMR ensemble with Datalog fusion.
  **Brief (outline):** [capabilities/omr.md](capabilities/omr.md)

## Revision and diff (Track R — R0b / R1)

- `diff-protocol` (OCI **0.4.0**): diffs as values. A diff is a change tree (`:add` `:remove` `:modify` `:move`) with resource-string footprints and lazy content, and there are engines per content type. The operations are apply, invert, compose, rebase and three-way (conflicts as data). R0: the sexp engine, and `:summary` / `:sexp` render. No dependencies.
  **Brief:** [capabilities/diff.md](capabilities/diff.md)
- `revision-protocol` (OCI **0.4.0**): a revision DAG (`stack-rev`). It has immutable revisions with parents (merges), movable refs and immutable tags with compare-and-swap, designators (id prefix, ref, tag, as-of on `:recorded` / `:valid`, parent / ancestor), walks, merge-base, ranges, heads and a ref listener. R0a: a thread-safe in-memory store.
  **Brief:** [capabilities/revision.md](capabilities/revision.md)
- `revision-backend-git` (OCI **0.5.1**): a revision-protocol backend over the git CLI (`stack-rev-git`). V0 has commits as revisions, branches / tags with `update-ref` CAS, walks via `rev-list`, `state-diff` via `diff-tree` / `git diff` + `parse-diff`, working-copy drift and capture, and a read-only pathlib filesystem per revision. The V1 contract: projections (virtual trees + linked worktrees), `project-merge` via `merge-tree`, plans and `execute-plan`, worktrees, capability-gated `replay`.
  **Brief:** [capabilities/revision-backend-git.md](capabilities/revision-backend-git.md)
- `revision-backend-jj` (OCI **0.3.1**): a revision-protocol backend over the jj (Jujutsu) CLI (`stack-rev-jj`). Change ids are the revision ids (the commit id is in the provenance). Bookmarks / tags have CAS emulated over the operation log. `:recorded` as-of works via `--at-op`. Walks are revset walks. `state-diff` goes via `jj diff --git` + `parse-diff`. Committed conflicts are materialized files. @ is the working-copy target. There is a read-only pathlib filesystem per revision. V2 contract.
  **Brief:** [capabilities/revision-backend-jj.md](capabilities/revision-backend-jj.md)
- `diff-backend-lisp-source` (OCI **0.2.2**): the diff-protocol engine `:lisp` for Common Lisp source (`stack-diff-lisp`). Top-level forms are keyed like lisp-mcp locators (`defun foo`, `defmethod m :around (c t)`, `#+sbcl defun f`). It has form-level add / remove / modify / move (reorder, rename), nested structural leaves on the lisp-source-protocol CST, form-level three-way merge and rebase, and `unified-patch`. Comments and reader conditionals are kept byte for byte, and it never evaluates. R3 contract.
  **Brief:** [capabilities/diff-backend-lisp-source.md](capabilities/diff-backend-lisp-source.md)

## Blackboard core (P2 — AI-agnostic)

This is a sibling of agent-wire. It is **not** a layer on top of MCP. It is the Demiurge **core** extract: a KSAR event loop, COW workspaces and CLOS capabilities. It has zero `mcp-protocol` / `a2a-protocol` / `ag-ui-protocol` / `llm-protocol` dependencies. Shipped (OCI **0.3.0** / capability **0.3.0**).

- `blackboard-protocol`: sections, watchers, KSAR, `requeue-ksar`, serial-per-workspace, fork/merge/discard/cancel.  
  **Brief:** [capabilities/blackboard.md](capabilities/blackboard.md) ([#192](https://github.com/egao1980/cl-stack/issues/192), [#193](https://github.com/egao1980/cl-stack/issues/193)) · cookbook [blackboard.md](cookbooks/blackboard.md)
- `capability-protocol`: `defcapability` / `defcatalogue` plus query GFs. World I/O is **not** `mcp-tool`.  
  **Brief:** [capabilities/capability.md](capabilities/capability.md) ([#194](https://github.com/egao1980/cl-stack/issues/194))

The LLM, MCP, A2A and AG-UI adapters are **separate** systems that post to the board or implement capabilities. The product is `egao1980/demiurge`. The Cursor “agent infra” (skills, `/stack-status`) is a different thing from this Lisp runtime.

## More published systems

Each is its own repository and OCI package. Current versions: [QUICKSTART.md](QUICKSTART.md).

- Paths and files: `cl-stack-pathlib` (OCI **0.10.3**), see [pathlib.md](capabilities/pathlib.md); change journals `fs-backend-darwin` / `fs-backend-linux` / `fs-backend-windows` (OCI **0.2.0**), see [darwin](capabilities/fs-backend-darwin.md) · [linux](capabilities/fs-backend-linux.md) · [windows](capabilities/fs-backend-windows.md)
- Data formats on serdes: `arrow-protocol`, see [arrow.md](capabilities/arrow.md); `avro-protocol`, see [avro-protocol.md](capabilities/avro-protocol.md); `cbor-protocol`, see [cbor-protocol.md](capabilities/cbor-protocol.md); `messagepack-protocol`, see [messagepack-protocol.md](capabilities/messagepack-protocol.md); `binary-protocol` (OCI **0.1.1**), see [binary-protocol.md](capabilities/binary-protocol.md); `encoding-protocol` (OCI **0.6.2**), see [encoding-protocol.md](capabilities/encoding-protocol.md); `mime-protocol` (OCI **0.3.7**), see [mime-protocol.md](capabilities/mime-protocol.md); `asn1-protocol` (OCI **0.1.0**, DER / BER + X.509 schemas), see [asn1.md](capabilities/asn1.md)
- Web: `html-protocol` (OCI **0.1.2**), see [html-protocol.md](capabilities/html-protocol.md); `css-protocol` (OCI **0.1.0**), see [css.md](capabilities/css.md); `openapi-protocol` (OCI **0.1.0**), see [openapi-protocol.md](capabilities/openapi-protocol.md); `ip-protocol` (OCI **0.1.0**), see [ip-protocol.md](capabilities/ip-protocol.md); `dns-protocol` (OCI **0.1.0**; record queries, wire codec; backend `dns-backend-stub`), see [dns.md](capabilities/dns.md); `template-protocol` (OCI **0.2.4**), see [template.md](capabilities/template.md); `browser-protocol` (OCI **0.3.0**), see [browser.md](capabilities/browser.md)
- Messaging and storage: `mail-protocol` (OCI **0.4.0**), see [mail-protocol.md](capabilities/mail-protocol.md); `mq-protocol` (OCI **0.1.0**), see [mq.md](capabilities/mq.md); `cache-protocol` (OCI **0.2.0**), see [cache.md](capabilities/cache.md)
- Observability and system: `telemetry-protocol` (OCI **0.3.2**; traces, metrics, Prometheus text exposition; OTLP export in `telemetry-backend-otlp` **0.4.0**), see [telemetry.md](capabilities/telemetry.md); `sysinfo-protocol` (OCI **0.1.3**; CPU, memory, disks, network, processes; backends `sysinfo-backend-darwin` / `-linux` / `-windows`), see [sysinfo.md](capabilities/sysinfo.md); `supervisor-protocol` (OCI **0.5.0**), see [supervisor.md](capabilities/supervisor.md)
- Testing and specs: `rove` fork (OCI **0.13.3**; `deftest-parametrize`, property tests, mocks), see [testing.md](capabilities/testing.md); `spec-protocol` (OCI **0.1.2**; `defspec` → Quint, ITF trace replay)
- AI: `rag-protocol` (OCI **0.1.4**), see [rag.md](capabilities/rag.md); `conversation-protocol` (OCI **0.5.0**), see [conversation.md](capabilities/conversation.md); `steer-protocol` (OCI **0.4.0**), see [steer.md](capabilities/steer.md); `agent-tools` (OCI **0.4.1**), see [files](capabilities/agent-tools.md) · [shell](capabilities/agent-tools-shell.md) · [units](capabilities/agent-tools-units.md); `lisp-mcp` (OCI **0.8.1**), see [lisp-agent-tools.md](capabilities/lisp-agent-tools.md); `compute-protocol` (OCI **0.4.0**), see [confinement.md](capabilities/confinement.md)
- UI: `canvas-protocol` (OCI **0.16.0**; charts: `make-chart`, `make-chart-grid`; draw lists: `make-draw-list`, `chart-draw-list`; key chords above ASCII, `"Ctrl+é"`, `Mod`, `key-sequence`; the wider vocabulary: `heading`, `link`, `toolbar`, `split`, `slider`, `switch`, `radio-group`, `listbox`, `combobox`, `tree`; `field-error`, `key-chord-p`, `parse-sort-string`, `cell-text`), see [canvas.md](capabilities/canvas.md); `ui-protocol` (OCI **0.28.0**; declared commands: `ui-protocol/commands`; agent access: `ui-tree`, `ui-act`; views that go away and come back: `ui-attach-view`, `ui-deliver`, `ui-resync`; the fact base and stale rules: `ui-query`, `ui-explain`, `ui-changes-since`; windowed collections, alternatives, restoration and re-parenting: `collection`, `choose`, `ui-hand-off`, `run-key`; several views per run: `ui-view-as`, `ui-attach-view … :root`, `ui-audience-rules`, `ui-transport`, `ui-request-view`, `:view-access`; the wider vocabulary and node state: `listbox`, `tree`, `combobox`, `popover`, `ui-selection-rules`, `ui-node-state`, `node-owned-props`, `ui-reported-props`; rows by key: `table … :row-key`; a run whose thread has ended: `ui-dead-thread`, `adopt-run`, `start-headless-ui`), see [ui.md](capabilities/ui.md)
- Live runtimes: `repl-protocol` (OCI **0.4.1**; eval, debugger, inspector, trace behind per-connection capabilities; backends `repl-backend-swank` / `-slynk` **0.3.0**, `-python` **0.1.1**, `-shell` **0.2.0**, `-cdp` **0.1.0**, `-powershell` **0.1.0**), see [repl.md](capabilities/repl.md)
- Foreign runtimes: `java-backend-openldk` (OCI **0.2.0**), see [foreign-runtimes.md](capabilities/foreign-runtimes.md)
