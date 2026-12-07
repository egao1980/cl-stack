# cl-stack API conventions

**Install / first load:** [QUICKSTART.md](QUICKSTART.md).

**Style:** CLOS protocols + Python-grade DX. Not Java SPI, not Boost policies.

## Layers

1. **`foo-protocol`** — tiny ASDF system: generic functions, conditions, value types. Almost no deps.
2. **`cl-stack/foo` facade** — keyword-heavy helpers with sane defaults. What cookbooks teach.
3. **`foo-backend-*`** — `defmethod`s; selected by ASDF / pins, not a plugin DSL.

## Rules

- Keywords over positionals for user-facing APIs (exceptions: binary ops, `date-add` field+n).
- Conditions (+ restarts where useful), not status-code-only errors. See [conditions.md](capabilities/conditions.md).
- One app-level async DX (promise xor callback xor await-macro); **multiple event-loop backends** via `event-protocol`.
- `with-` macros + `unwind-protect` for resources.
- No god base classes.
- Escape hatches for experts (`raw-*` or inject upstream objects).

## Wave-1 protocol set

- `event-protocol` (OCI **0.5.0**) — run / defer / cancel / sleep / register-io / wake-call / submit / close-event-loop; multi-backend + default pin  
  **Brief:** [capabilities/event-protocol.md](capabilities/event-protocol.md) — DX = **promises**; default **libuv**, second **libev**. `submit` `:executor` is a thunk runner, not a pool type — backends may plug in [`cl-stack-executors`](https://github.com/egao1980/cl-stack-executors).
- `http-protocol` (OCI **0.5.2**) — sync + async send; request/response values  
  **Brief:** [capabilities/http-protocol.md](capabilities/http-protocol.md)
- `http-backend-async` (OCI **0.4.0**) — async backend on `event-protocol` (libuv default, libev); a blocking `send` runs on a shared I/O thread (`async-io-group`, one long-lived loop per event backend class), `:io-loop :own` gives a client its own; in-flight limits `*max-in-flight*` (64) and `*max-in-flight-per-host*` (16), per client `:max-in-flight` / `:max-in-flight-per-host`; closing a client fails waiting requests with `http-client-closed-error`, a dead I/O thread with `io-loop-error` (0.3.0, [http-backend-async#105](https://github.com/egao1980/http-backend-async/pull/105); several loops per group pending as [http-backend-async#108](https://github.com/egao1980/http-backend-async/issues/108))  
  **Brief:** [capabilities/http-protocol.md](capabilities/http-protocol.md#shared-io-loop-http-backend-async-03x)
- `ws-protocol` (OCI **0.6.0**) — connect, send, on-message, ping, close  
  **Brief:** [capabilities/ws-protocol.md](capabilities/ws-protocol.md)

## Wave-2 data protocol set

- `json-protocol` (OCI **0.3.0**) — encode/decode (RFC 8259); default **jzon**, alternate **yason**  
  **Brief:** [capabilities/json-protocol.md](capabilities/json-protocol.md) · cookbook [json.md](cookbooks/json.md) — streaming = P2
- `xml-protocol` — well-formed XML 1.0 + NS Infoset / pull events / writer; default **xml-backend-native**  
  **Brief:** [capabilities/xml-protocol.md](capabilities/xml-protocol.md) · cookbook [xml.md](cookbooks/xml.md)
- `babel` — UTF-8 octets ↔ string — [text-unicode.md](capabilities/text-unicode.md)
- `unicode-protocol` — UCD / normalize / IDNA / breaks — [unicode-protocol.md](capabilities/unicode-protocol.md)
- `i18n-protocol` — locale / MF2 templating / catalogs — [i18n.md](capabilities/i18n.md)
- `l10n-protocol` — collation / number·date format — [l10n.md](capabilities/l10n.md)
- `bordeaux-threads` (bt2) — portable threads — [concurrency.md](capabilities/concurrency.md)
- `cl-stack-config` — env + **TOML** (tomlet) (OCI **0.3.1**); `.env` files (python-dotenv) and `load-into` typed settings over schema-protocol — [config.md](capabilities/config.md)
- `http-server-protocol` (OCI **0.5.0**) — CLOS server lifecycle; **Clack env** app contract; Hunchentoot default / Woo Unix  
  **Brief:** [capabilities/http-server.md](capabilities/http-server.md) · cookbook [http-server.md](cookbooks/http-server.md)
- `middleware-protocol` 0.4.0 — the abstract middleware layer: one `handle` generic function, middleware as mixin classes (`:around` / `:before` / `:after`) ordered by the class precedence list, `make-handler` for run-time stacks, request property bags, `map-response` for immediate, Clack-streamed and promised responses. Adapters and middlewares are separate repos: `middleware-backend-clack` (Clack bridge), `middleware-backend-blackbird`, `middleware-timing`, `middleware-headers`, `middleware-cors`  
  **Brief:** [capabilities/middleware.md](capabilities/middleware.md) (M0: [middleware-protocol#1](https://github.com/egao1980/middleware-protocol/pull/1))
- `session-protocol` (OCI **0.2.1**) — anonymous server-side sessions for Clack apps (`stack-session`): JSON values, a store protocol over cache-protocol, `token-urlsafe 32` ids, a cookie policy, `begin-session` / `finish-session` phases for middleware  
  **Brief:** [capabilities/session.md](capabilities/session.md) ([#426](https://github.com/egao1980/cl-stack/issues/426))

## Wave-2 app tooling (briefs locked)

- `cli-protocol` (OCI **0.2.1**) — command tree / parse / run; default **clingon**, alternate **adopt**  
  **Brief:** [capabilities/cli.md](capabilities/cli.md) (#103)
- `io-protocol` — ObjectInput/Output–like **CLOS shell** (`read-object` / `write-object`); **no serdes**; OCI **0.2.0**  
  **Brief:** [capabilities/io.md](capabilities/io.md) · **Cookbook:** [cookbooks/io.md](cookbooks/io.md)
- `serdes-protocol` — format encode/decode + Gray/JSONL/events + media-type registry (OCI **0.4.0**); **implemented by** `json-protocol` + `yaml-protocol` (`:yaml` **0.3.0**) + sexp (**0.3.0**) + `csv-protocol` **0.1.0** + `xml-protocol` **0.1.0** + `arrow-protocol` **0.5.1** + `protobuf-protocol` **0.3.0** + `mime-protocol` **0.3.7** + `cbor-protocol` **0.1.0** + `messagepack-protocol` **0.1.0** + `avro-protocol` **0.1.3** + `encoding-protocol` **0.6.2** (`/serdes`)  

  **Brief:** [capabilities/serdes.md](capabilities/serdes.md) · **Cookbook:** [cookbooks/serdes.md](cookbooks/serdes.md)
- `csv-protocol` — RFC 4180 dialects; whole-document + row streams + events; implements serdes `:csv` / `:tsv`  
  **Brief:** [capabilities/csv-protocol.md](capabilities/csv-protocol.md) · cookbook [csv.md](cookbooks/csv.md)
- `log-protocol` — **text** (log4j pattern) + **structured** (JSON/SEXP via serdes); backends **[`log-backend-log4cl`](https://github.com/egao1980/log-backend-log4cl)** / **[`log-backend-vom`](https://github.com/egao1980/log-backend-vom)** (separate repos)  
  **Brief:** [capabilities/logging.md](capabilities/logging.md) (#102)
- `schema-protocol` — CLOS interchange models (`defschema` / `defenum` / `:tag`). Schema documents: `emit-schema` / `parse-schema` (`:json` / `:xsd` / `:arrow` / `:avro`).  
  **Brief:** [capabilities/schema.md](capabilities/schema.md) · cookbook [schema.md](cookbooks/schema.md)
- `datetime-protocol` — instant / duration / period / date / zone. IANA data is `cl-stack-tzdata`. Holidays are `cl-stack-calendars`. **Not** a `local-time` pin.  
  **Brief:** [capabilities/datetime.md](capabilities/datetime.md) ([#105](https://github.com/egao1980/cl-stack/issues/105)) · cookbook [datetime.md](cookbooks/datetime.md)
- Conditions / restarts — CLHS 9; pathlib is the gold standard.  
  **Brief:** [capabilities/conditions.md](capabilities/conditions.md) ([#107](https://github.com/egao1980/cl-stack/issues/107)) · cookbook [conditions.md](cookbooks/conditions.md)
- SQL stack (three layers) — [capabilities/sql.md](capabilities/sql.md) (#101)  
  - `sql-protocol` (OCI **0.3.0**) — connectivity + **pooling** over **cl-dbi** (sqlite3 / postgres)  
  - `sql-query` — composable **CLOS DSL** (SQLAlchemy Core checklist); **ANSI** builtin; `sql-query-sqlite3` / `sql-query-postgres` dialect backends (OCI **0.2.0**)  
  - `sql-orm` — first-party lispy CLOS ORM (`defmodel`; **not** Mito; OCI **0.4.0**; schema algebra + reflection) — cookbook [sql.md](cookbooks/sql.md)
  - `sql-migrate` — Alembic-style revision runner (`stack-sql-migrate`; OCI **0.2.1**; linear; versions sql-orm ops)
- `crypto-protocol` — recipes (`seal`/`unseal` AES-256-GCM) + hazmat digest/HMAC/AEAD; default **Ironclad**  
  **Brief:** [capabilities/crypto.md](capabilities/crypto.md) (#104) · cookbook [crypto.md](cookbooks/crypto.md)
- `secrets-protocol` — CSPRNG / tokens / compare / UUID / password KDF; default OS via Ironclad  
  **Brief:** [capabilities/secrets.md](capabilities/secrets.md) (#104)
- `process-protocol` (OCI **0.4.2**) — subprocess spawn/pipes (UIOP); **not** RPC  
  **Brief:** [capabilities/process.md](capabilities/process.md) (#106)
- `rpc-protocol` — interaction modes (`:call-response` / `:notify` / `:call-stream` / `:client-stream` / `:bidi-stream`); JSON-RPC is `rpc-protocol-json`; gRPC binding is `rpc-protocol-grpc`  
  **Brief:** [capabilities/rpc.md](capabilities/rpc.md) (#170) · cookbook [rpc.md](cookbooks/rpc.md)
- `logic-protocol` / `sat-protocol` / `policy-protocol` (Track L; OCI **0.5.0** / **0.6.1** / **0.4.1**) — Datalog rules with incremental deltas and proofs (default `logic-backend-datalog` **0.5.0**; ASP and imported Prolog later); propositional SAT (`sat-backend-dpll` **0.2.0**, `sat-backend-cdcl` **0.5.0**); permit / forbid / ask policies with layers, obligations and SAT-based analysis  
  **Brief:** [capabilities/logic.md](capabilities/logic.md)
- Agent policy (**draft**) — decision points of an agent run as `handle` requests: wrapping concerns as middleware mixins, decisions as conditions with a `use-decision` restart that enforces operator rules; agent-written policies as Datalog, checked with SAT before they load; a spend cap that reserves worst-case cost  
  **Brief:** [capabilities/agent-policy.md](capabilities/agent-policy.md)

## Agent wire (P1 — MCP / A2A / AG-UI)

HTTP client + server are done. Wire codecs + bindings are each `*-protocol` + `*-backend-*` in **its own GitHub repo**. Overview: [capabilities/agent-wire.md](capabilities/agent-wire.md). **Impl order complete.**

- `sse-protocol` — `text/event-stream` framing; backends http (client) / clack (server)  
  **Brief:** [capabilities/sse.md](capabilities/sse.md) (#184) · cookbook [sse.md](cookbooks/sse.md)
- `rpc-protocol-json` / `rpc-protocol-grpc` — JSON-RPC codec and gRPC binding (separate repos)
- `rpc-backend-stdio` / `rpc-backend-http` / `rpc-backend-sse` — JSON-RPC transports (#170) · cookbook [rpc.md](cookbooks/rpc.md)
- `protobuf-protocol` — serdes `:protobuf` + proto3 JSON / WKT; backend `protobuf-backend-cl-protobufs` **0.3.1** (cl-protobufs)  
  **Brief:** [capabilities/protobuf.md](capabilities/protobuf.md)
- `grpc-protocol` — gRPC wire (channel / status); call via `rpc-protocol-grpc`  
  **Brief:** [capabilities/grpc.md](capabilities/grpc.md)
- `mcp-protocol` — MCP client/server; backends stdio + Streamable HTTP; canary [`mcp-parity`](https://github.com/egao1980/mcp-parity)  
  **Brief:** [capabilities/mcp.md](capabilities/mcp.md) (#185) · cookbook [mcp.md](cookbooks/mcp.md)
- `a2a-protocol` — Agent Card / Task; backends jsonrpc + **grpc/protobuf** + httpjson  
  **Brief:** [capabilities/a2a.md](capabilities/a2a.md) (#186) · cookbook [a2a.md](cookbooks/a2a.md)
- `ag-ui-protocol` — typed UI events (not JSON-RPC); backends SSE + protobuf + TUI sink; `/client` reducer (`json-patch` for `STATE_DELTA`)  
  **Brief:** [capabilities/ag-ui.md](capabilities/ag-ui.md) (#187) · cookbook [ag-ui.md](cookbooks/ag-ui.md)
- `acp-protocol` — Agent Client Protocol (editor ↔ agent, v1 / schema 1.34.1): model, agent + client GFs, permission restarts; backend stdio (ACP-1)  
  **Brief:** [capabilities/acp.md](capabilities/acp.md)

Capability issues must include a **Protocol surface** section before coding backends.  
Impl order (wire): **sse → rpc transports → protobuf/grpc → mcp → a2a → ag-ui** — **done**.

## AI agent loop (P2 — above wire)

Not agent-wire. Not blackboard. CLOS loop over `llm-protocol`. **Do not** steal `ag-ui-protocol:run-agent` — that is the wire GF.

- `ai-agent-protocol` (OCI **0.20.0**) — `run-ai-agent` / `run-ai-agent-async`; function-tool / nested agent / handoff; `:memory` / `:steering`; optional `/mcp` `/ag-ui` `/a2a`. Core has **zero** wire deps.
- `steer-protocol` — rules / `SKILL.md` (`stack-steer`). Not A2A `agent-skill`.  
  **Brief:** [capabilities/ai-agent.md](capabilities/ai-agent.md) · cookbook [ai-agent.md](cookbooks/ai-agent.md)
- `cl-stack-code` (OCI **0.19.0**) — the coding agent product (`stack-code`): headless `cl-stack-code -p` with text / JSON / stream-JSON output, user / project / local settings, `AGENTS.md` discovery, permission rules and modes over `ai-agent-protocol` and `agent-tools`; an interactive TUI (H3b), sessions (H3c), and plan mode with projected diffs, approve / reject and drift restarts (H5a contract, 0.4.0).
  **Brief:** [capabilities/cl-stack-code.md](capabilities/cl-stack-code.md)
- `agent-eval` (Track E, OCI **0.2.0**) — agent evals on `eval-protocol` (`stack-agent-eval`): an agent adapter protocol mirroring Harbor's `BaseAgent` (`nop`, `oracle`, `command`, and cl-stack-code `-p` stream-json first), a Terminal-Bench 2.x task loader, task environments on `compute-protocol` (a local one, and podman in `agent-eval/podman`), grading through the task's `tests/test.sh` and reward file, `eval-run` records with pass, tokens, cost, time and transcripts, save / load, and run comparisons; later `agent-eval-terminal-bench` (Harbor) and `agent-eval-cl-corpus` (CL issues and PRs from MIT / BSD repos)  
  **Brief:** [capabilities/evals.md](capabilities/evals.md)
- `llm-protocol` (OCI **0.10.0**) — CLOS turns + typed parts; `generate` / `stream-generate` / `respond` / `stream-respond` / `embed`. OpenAI-compat + llama.cpp are backends.  
  **Brief:** [capabilities/llm.md](capabilities/llm.md) ([#195](https://github.com/egao1980/cl-stack/issues/195)) · cookbook [llm.md](cookbooks/llm.md)

MCP sampling is `ai-agent-protocol/mcp:make-mcp-sampling-handler` — **not** `llm-protocol`.

## Terminal emulation (P2 — brief locked)

- `terminal-protocol` — headless emulator: `terminal-feed` octets → frames / cells / cursor; `encode-key` / `encode-mouse` / `encode-paste`; effects via `terminal-host`. Default **libghostty-vt 1.0** (`ghostty-vt` CFFI), second pure-Lisp. **No PTY** — separate brief later.
  **Brief:** [capabilities/terminal.md](capabilities/terminal.md) ([#264](https://github.com/egao1980/cl-stack/issues/264))

- `pty-protocol` — spawn a program on a pseudo-terminal: read / write octets, resize, signal, wait. One native backend over a small C ABI (forkpty-style on Unix, ConPTY on Windows).
  **Brief:** [capabilities/pty.md](capabilities/pty.md) ([#270](https://github.com/egao1980/cl-stack/issues/270))

- `tui-protocol` (OCI **0.2.0**) — full-screen terminal programs: `init` / `update` / `view` over a canvas of `terminal-protocol` cells; diff renderer and input decoder; headless (`terminal-protocol`) and real-tty backends.
  **Brief:** [capabilities/tui.md](capabilities/tui.md) ([#274](https://github.com/egao1980/cl-stack/issues/274))

- `tui-markdown` (OCI **0.2.1**) — markdown and diff rendering for `tui-protocol` (`stack-tui-md`): a CommonMark-subset parser (plain-list AST) and renderer to styled runs, a `markdown-stream` whose completed blocks never re-render, and a unified / side-by-side diff renderer for `diff-protocol` values and unified text with word-level highlighting. H1c contract.
  **Brief:** [capabilities/tui-markdown.md](capabilities/tui-markdown.md)

- `markdown-protocol` (OCI **0.2.0**) — CommonMark-subset markdown parser (`stack-markdown`) with GFM tables, `~~strike~~` and images: `parse-markdown` → a plain-list block / inline AST compared with `EQUAL`. No dependencies. Used by `tui-markdown`, `html-markdown` and `doc-extract-protocol`'s `parse-markup`.
  **Brief:** [capabilities/markdown.md](capabilities/markdown.md)

- `html-markdown` (OCI **0.1.0**) — the markdown AST (from markdown or Org) as html-protocol nodes (`stack-html-markdown`): CommonMark-shaped HTML, a URL function (default `safe-url`), heading offsets and ids, `unknown-markdown-node` with `continue` / `use-value`.
  **Brief:** [capabilities/html-markdown.md](capabilities/html-markdown.md)

- `org-markup` (OCI **0.1.1**) — Org-mode subset parser (`stack-org`): `parse-org` → markdown-protocol's AST plus the `#+KEY: value` keywords. No dependencies.
  **Brief:** [capabilities/org-markup.md](capabilities/org-markup.md)

- `highlight-protocol` (OCI **0.1.0**) — build-time syntax highlighting (`stack-highlight`): `tokenize` → `(class . text)` tokens that round-trip the input, over a fixed class set; lexers as CLOS objects in an alias registry (Common Lisp / Emacs Lisp / Scheme, Python, shell, console, JSON, YAML, diff), total and linear on any string; `highlight-nodes` / `highlight-html` (html-protocol `hl-` spans); `highlight-stylesheet` (css-protocol, light / dark `--hl-*` palettes); `tokenize-lines` for styled-run renderers. Used by cl-blog; tui-markdown next.
  **Brief:** [capabilities/highlight.md](capabilities/highlight.md)

- `image-protocol` (OCI **0.4.0**; `image-backend-stb` **0.3.1**, `image-backend-lisp` **0.1.0**) — decode / encode PNG, JPEG, GIF, BMP (+ opt-in PSD, HDR, PNM, TGA) into straight-alpha pixels; several backends by priority (stb native, pure Lisp); limits before allocation; metadata read, not applied; editing operations (0.2.0): resize (nearest / box / bilinear / bicubic / Lanczos3, premultiplied), thumbnail, fit, crop, rotate, flip, Porter-Duff over.
  **Brief:** [capabilities/image.md](capabilities/image.md) ([#275](https://github.com/egao1980/cl-stack/issues/275)) · research [image-libraries.md](research/image-libraries.md)

## Music notation, audio and recognition (P2)

General-purpose notation infrastructure for lead sheets and choral or small-ensemble scores: theory values, an immutable score model with stable ids and provenance, MusicXML / MIDI, engraving, batch audio, and recognisers that mark their guesses.

- `music-theory` (OCI **0.6.0**; key fit with a tuning offset) — spelled pitch, interval, line of fifths, key, meter and metric weight, rational time, tempo / phrase-window arithmetic, chord-symbol grammar with dialects and essential-tone priorities, Roman numerals, spelling, key detection, transposition.
  **Brief:** [capabilities/music-theory.md](capabilities/music-theory.md)
- `score-protocol` **0.4.0** · `score-backend-musicxml` **0.1.1** · `score-parity` **0.1.0** · `midi-protocol` **0.1.0** · `score-backend-midi` **0.2.0** — FSet-backed score model, edit-operation algebra, condensed / unfold / part views, MusicXML 4.0 + `.mxl`, SMF codec and score ↔ MIDI with quantisation.
  **Brief:** [capabilities/score.md](capabilities/score.md)
- `engrave-protocol` (OCI **0.1.0**) · `engrave-backend-verovio` (planned) — SVG pages as xml-protocol trees with an element id map, timemaps from the model (unfolded), PDF through a printer (`browser-protocol`), a reference `null-engine`, conformance checks.
  **Brief:** [capabilities/engrave.md](capabilities/engrave.md)
- `audio-protocol` (OCI **0.2.0**, DSP basics) · `audio-backend-fluidsynth` (AU1, feasibility checked) · `audio-backend-{ffmpeg,world,signalsmith}` (planned) — PCM buffers, WAV, mixing and loops, resampling, MIDI → mixdown or stems, decoding, DSP, voice analysis / resynthesis, pitch and time stretch (batch).
  **Brief:** [capabilities/audio.md](capabilities/audio.md) (AU0: [audio-protocol#1](https://github.com/egao1980/audio-protocol/pull/1); AU3 contract: [audio-protocol#4](https://github.com/egao1980/audio-protocol/pull/4))
- `transcribe-protocol` (OCI **0.1.0**) · `transcribe-backend-pyin` (OCI **0.1.0**) · `transcribe-backend-basic-pitch` · `transcribe-parity` (later) — monophonic audio-to-notes transcription of sung or hummed lines: note events (rational seconds, MIDI pitch with cents, confidence), the f0 contour with voicing, the take's tuning offset and per-phrase drift removed by the protocol, a music-theory key fit against the key hint, mir_eval note F-measure, test synthesis, an oracle and a YIN baseline.
  **Brief:** [capabilities/transcribe.md](capabilities/transcribe.md) ([#425](https://github.com/egao1980/cl-stack/issues/425); T0 contract: [transcribe-protocol#1](https://github.com/egao1980/transcribe-protocol/pull/1))
- `omr-protocol` · `omr-backend-{ensemble,audiveris,llm}` · parity suite — OMR ensemble with Datalog fusion.
  **Brief (outline):** [capabilities/omr.md](capabilities/omr.md)

## Revision and diff (Track R — R0b / R1)

- `diff-protocol` (OCI **0.4.0**) — diffs as values: change trees (`:add` `:remove` `:modify` `:move`), resource-string footprints, lazy content, engines per content type; apply / invert / compose / rebase / three-way (conflicts as data). R0: sexp engine, `:summary` / `:sexp` render. No dependencies.
  **Brief:** [capabilities/diff.md](capabilities/diff.md)
- `revision-protocol` (OCI **0.4.0**) — revision DAG (`stack-rev`): immutable revisions with parents (merges), movable refs and immutable tags with compare-and-swap, designators (id prefix, ref, tag, as-of on `:recorded` / `:valid`, parent / ancestor), walks, merge-base, ranges, heads, ref listener. R0a: thread-safe in-memory store.
  **Brief:** [capabilities/revision.md](capabilities/revision.md)
- `revision-backend-git` (OCI **0.5.1**) — revision-protocol backend over the git CLI (`stack-rev-git`): commits as revisions, branches / tags with `update-ref` CAS, walks via `rev-list`, `state-diff` via `diff-tree` / `git diff` + `parse-diff`, working-copy drift and capture, read-only pathlib filesystem per revision (V0); V1 contract: projections (virtual trees + linked worktrees), `project-merge` via `merge-tree`, plans and `execute-plan`, worktrees, capability-gated `replay`.
  **Brief:** [capabilities/revision-backend-git.md](capabilities/revision-backend-git.md)
- `revision-backend-jj` (OCI **0.3.1**) — revision-protocol backend over the jj (Jujutsu) CLI (`stack-rev-jj`): change ids as revision ids (commit id in provenance), bookmarks / tags with CAS emulated over the operation log, `:recorded` as-of via `--at-op`, revset walks, `state-diff` via `jj diff --git` + `parse-diff`, committed conflicts as materialized files, @ as the working-copy target, read-only pathlib filesystem per revision. V2 contract.
  **Brief:** [capabilities/revision-backend-jj.md](capabilities/revision-backend-jj.md)
- `diff-backend-lisp-source` (OCI **0.2.2**) — diff-protocol engine `:lisp` for Common Lisp source (`stack-diff-lisp`): top-level forms keyed like lisp-mcp locators (`defun foo`, `defmethod m :around (c t)`, `#+sbcl defun f`), form-level add / remove / modify / move (reorder, rename), nested structural leaves on the lisp-source-protocol CST, form-level three-way merge and rebase, `unified-patch`; comments and reader conditionals kept byte for byte, never evaluates. R3 contract.
  **Brief:** [capabilities/diff-backend-lisp-source.md](capabilities/diff-backend-lisp-source.md)

## Blackboard core (P2 — AI-agnostic)

Sibling of agent-wire, **not** a layer on top of MCP. Demiurge **core** extract: KSAR event loop + COW workspaces + CLOS capabilities. Zero `mcp-protocol` / `a2a-protocol` / `ag-ui-protocol` / `llm-protocol` deps. Shipped (OCI **0.3.0** / capability **0.3.0**).

- `blackboard-protocol` — sections, watchers, KSAR, `requeue-ksar`, serial-per-workspace, fork/merge/discard/cancel  
  **Brief:** [capabilities/blackboard.md](capabilities/blackboard.md) ([#192](https://github.com/egao1980/cl-stack/issues/192), [#193](https://github.com/egao1980/cl-stack/issues/193)) · cookbook [blackboard.md](cookbooks/blackboard.md)
- `capability-protocol` — `defcapability` / `defcatalogue` + query GFs; world I/O is **not** `mcp-tool`  
  **Brief:** [capabilities/capability.md](capabilities/capability.md) ([#194](https://github.com/egao1980/cl-stack/issues/194))

LLM / MCP / A2A / AG-UI adapters are **separate** systems that post to the board or implement capabilities. Product: `egao1980/demiurge`. Cursor “agent infra” (skills, `/stack-status`) ≠ this Lisp runtime.

## More published systems

Each is its own repository and OCI package. Current versions: [QUICKSTART.md](QUICKSTART.md).

- Paths and files: `cl-stack-pathlib` (OCI **0.10.3**) — [pathlib.md](capabilities/pathlib.md); change journals `fs-backend-darwin` / `fs-backend-linux` / `fs-backend-windows` (OCI **0.2.0**) — [darwin](capabilities/fs-backend-darwin.md) · [linux](capabilities/fs-backend-linux.md) · [windows](capabilities/fs-backend-windows.md)
- Data formats on serdes: `arrow-protocol` — [arrow.md](capabilities/arrow.md); `avro-protocol` — [avro-protocol.md](capabilities/avro-protocol.md); `cbor-protocol` — [cbor-protocol.md](capabilities/cbor-protocol.md); `messagepack-protocol` — [messagepack-protocol.md](capabilities/messagepack-protocol.md); `binary-protocol` (OCI **0.1.1**) — [binary-protocol.md](capabilities/binary-protocol.md); `encoding-protocol` (OCI **0.6.2**) — [encoding-protocol.md](capabilities/encoding-protocol.md); `mime-protocol` (OCI **0.3.7**) — [mime-protocol.md](capabilities/mime-protocol.md); `asn1-protocol` (OCI **0.1.0**, DER / BER + X.509 schemas) — [asn1.md](capabilities/asn1.md)
- Web: `html-protocol` (OCI **0.1.2**) — [html-protocol.md](capabilities/html-protocol.md); `css-protocol` (OCI **0.1.0**) — [css.md](capabilities/css.md); `openapi-protocol` (OCI **0.1.0**) — [openapi-protocol.md](capabilities/openapi-protocol.md); `ip-protocol` (OCI **0.1.0**) — [ip-protocol.md](capabilities/ip-protocol.md); `dns-protocol` (OCI **0.1.0**; record queries, wire codec; backend `dns-backend-stub`) — [dns.md](capabilities/dns.md); `template-protocol` (OCI **0.2.4**) — [template.md](capabilities/template.md); `browser-protocol` (OCI **0.3.0**) — [browser.md](capabilities/browser.md)
- Messaging and storage: `mail-protocol` (OCI **0.4.0**) — [mail-protocol.md](capabilities/mail-protocol.md); `mq-protocol` (OCI **0.1.0**) — [mq.md](capabilities/mq.md); `cache-protocol` (OCI **0.2.0**) — [cache.md](capabilities/cache.md)
- Observability and system: `telemetry-protocol` (OCI **0.3.2**; traces, metrics, Prometheus text exposition; OTLP export in `telemetry-backend-otlp` **0.4.0**) — [telemetry.md](capabilities/telemetry.md); `sysinfo-protocol` (OCI **0.1.3**; CPU, memory, disks, network, processes; backends `sysinfo-backend-darwin` / `-linux` / `-windows`) — [sysinfo.md](capabilities/sysinfo.md); `supervisor-protocol` (OCI **0.5.0**) — [supervisor.md](capabilities/supervisor.md)
- Testing and specs: `rove` fork (OCI **0.13.3**; `deftest-parametrize`, property tests, mocks) — [testing.md](capabilities/testing.md); `spec-protocol` (OCI **0.1.2**; `defspec` → Quint, ITF trace replay)
- AI: `rag-protocol` (OCI **0.1.4**) — [rag.md](capabilities/rag.md); `conversation-protocol` (OCI **0.5.0**) — [conversation.md](capabilities/conversation.md); `steer-protocol` (OCI **0.4.0**) — [steer.md](capabilities/steer.md); `agent-tools` (OCI **0.4.1**) — [files](capabilities/agent-tools.md) · [shell](capabilities/agent-tools-shell.md) · [units](capabilities/agent-tools-units.md); `lisp-mcp` (OCI **0.8.1**) — [lisp-agent-tools.md](capabilities/lisp-agent-tools.md); `compute-protocol` (OCI **0.4.0**) — [confinement.md](capabilities/confinement.md)
- UI: `canvas-protocol` (OCI **0.4.0**) — [canvas.md](capabilities/canvas.md); `ui-protocol` (OCI **0.2.2**)
- Live runtimes: `repl-protocol` (OCI **0.4.1**; eval, debugger, inspector, trace behind per-connection capabilities; backends `repl-backend-swank` / `-slynk` **0.3.0**, `-python` **0.1.1**, `-shell` **0.2.0**, `-cdp` **0.1.0**, `-powershell` **0.1.0**) — [repl.md](capabilities/repl.md)
- Foreign runtimes: `java-backend-openldk` (OCI **0.1.1**) — [foreign-runtimes.md](capabilities/foreign-runtimes.md)
