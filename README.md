# cl-stack

A curated set of Common Lisp libraries, in the spirit of Anaconda: the everyday things Python, Java and Node.js programmers take for granted, packaged so they install the same way on Linux, macOS and Windows.

I want to build fun things in Common Lisp without rebuilding the infrastructure every time. For years each project of mine stopped at the same kind of wall: an HTTP client that fails behind a corporate proxy, a native library that needs a full C toolchain on Windows, no standard way to ship binaries. cl-stack is my attempt to close those gaps.

**Status: alpha, beta in places.** Most of the code is written by LLM agents. I set the architecture, write the contracts and check the results. Expect bugs, and please report them.

## How it is put together

- **Protocols and backends.** Each capability is a thin CLOS protocol (classes and generic functions). Implementations live in separate backend libraries. One interface can run on an existing Lisp library, on native code or on the JVM: `http-protocol` has backends on Dexador, libuv / libev, WinHTTP and Java.
- **Reuse first.** Writing everything from scratch is not a goal. Wherever a good open-source library exists, cl-stack wraps it as a backend, and I report the issues I find and send fixes upstream as pull requests.
- **Facades.** `cl-stack-*` libraries add a friendly API on top, close to what you know from `requests` or `pathlib`.
- **Packages over OCI.** [cl-repository](https://github.com/egao1980/cl-repository) (`cl-repo`) installs everything from any OCI registry. The default, `ghcr.io/egao1980`, is just a development-time convenience for me: you can publish to and install from any OCI registry, including one you host yourself. Native libraries ship prebuilt per OS and architecture, so users need no C compiler. Versions and digests go into a lock file. It builds on plain ASDF and stays out of your project.
- **Small libraries.** Every protocol and backend is its own repository under [`egao1980`](https://github.com/egao1980), usable without the rest of the stack.

This repository is the hub: docs, the backlog, version pins and the `cl-stack/meta` metapackage. It holds no library code.

## Try it

You need [Roswell](https://roswell.github.io/) with SBCL, [`oras`](https://oras.land/docs/installation) and python3.

```sh
curl -fsSL https://raw.githubusercontent.com/egao1980/cl-repository/main/install.sh | bash
```

Then, in a directory with an `.asd` or a `qlfile`:

```sh
cl-repo sync    # resolve and install dependencies
cl-repo test    # run the tests in a clean image
```

Or from a REPL:

```lisp
(cl-repo:load-system "cl-stack-http")
(stack-http:response-json (stack-http:get "https://httpbingo.org/get"))
```

The full five-minute path and the current versions are in **[docs/QUICKSTART.md](docs/QUICKSTART.md)**.

## What is inside

| Area | Briefs |
|------|--------|
| Network | [HTTP client](docs/capabilities/http-protocol.md) (HTTP/2, proxies, streaming) · [HTTP server](docs/capabilities/http-server.md) · [WebSocket](docs/capabilities/ws-protocol.md) · [SSE](docs/capabilities/sse.md) · [gRPC](docs/capabilities/grpc.md) · [DNS](docs/capabilities/dns.md) · [event loop](docs/capabilities/event-protocol.md) |
| Data | [JSON](docs/capabilities/json-protocol.md) · [XML](docs/capabilities/xml-protocol.md) · [CSV](docs/capabilities/csv-protocol.md) · [schemas](docs/capabilities/schema.md) · [SQL](docs/capabilities/sql.md) · [serdes](docs/capabilities/serdes.md) |
| System | [paths and files](docs/capabilities/pathlib.md) · [processes](docs/capabilities/process.md) · [terminals](docs/capabilities/terminal.md) · [crypto](docs/capabilities/crypto.md) · [logging](docs/capabilities/logging.md) · [redaction](docs/capabilities/redaction.md) · [config](docs/capabilities/config.md) |
| Text and time | [Unicode](docs/capabilities/unicode-protocol.md) · [locale](docs/capabilities/locale.md) · [i18n](docs/capabilities/i18n.md) · [date and time](docs/capabilities/datetime.md) |
| Logic | [Datalog, ASP, Prolog](docs/capabilities/logic.md) · SAT ([sat-protocol](https://github.com/egao1980/sat-protocol)) |
| AI | [LLM](docs/capabilities/llm.md) (cloud providers, local llama.cpp) · [agent loop](docs/capabilities/ai-agent.md) · [MCP](docs/capabilities/mcp.md) · [A2A](docs/capabilities/a2a.md) · [ACP](docs/capabilities/acp.md) · [RAG](docs/capabilities/rag.md) · [cl-stack-code](docs/capabilities/cl-stack-code.md) (a coding agent) · [collab](docs/capabilities/collab.md) (agents sharing machines and repos) |
| Live Lisp | [REPL sessions](docs/capabilities/repl.md) · [WebAssembly](docs/capabilities/wasm.md) (modules, WAT, an engine in Lisp) · [lisp-mcp](https://github.com/egao1980/lisp-mcp) (structural edits and a live image for agents) |
| UI and media | [canvas](docs/capabilities/canvas.md) · [TUI](docs/capabilities/tui.md) · [desktop UI](docs/capabilities/ui.md) (draft) · [theme](docs/capabilities/theme.md) · [images](docs/capabilities/image.md) · [music scores](docs/capabilities/score.md) |

All briefs: [docs/capabilities/](docs/capabilities/). Task recipes: [docs/cookbooks/](docs/cookbooks/README.md). Walkthroughs: [docs/tutorials/](docs/tutorials/README.md).

Runnable demos with real output are in [cl-stack-demos](https://github.com/egao1980/cl-stack-demos): an agent in [Zed over ACP](https://github.com/egao1980/cl-stack-demos/tree/main/harness/zed-sample), a [terminal agent](https://github.com/egao1980/cl-stack-demos/tree/main/harness/terminal-sample), [streaming LLM replies](https://github.com/egao1980/cl-stack-demos/tree/main/harness/llm-live-stream), and [canvas](https://github.com/egao1980/cl-stack-demos/tree/main/harness/canvas) forms and charts driven from a live image.

## What is missing

I track the gaps against Python, Java and Node.js in the open:

- [Python to Common Lisp](https://egao1980.github.io/python-to-cl/): library-by-library parity, updated with each release.
- [Gap check, December 2026](docs/GAP-CHECK-2026-12-05.md) ([ru](docs/GAP-CHECK-2026-12-05.ru.md)): what is missing at module level, and the plan.
- [STDLIB-GAP](docs/STDLIB-GAP.md) · [STDLIB-MODULES](docs/STDLIB-MODULES.md) · [AI-GAP](docs/AI-GAP.md): the longer matrices.

Next on my list: portable UI and easy deployment of finished apps.

## How the work is done

1. Find a gap and write a capability brief. The brief is the contract.
2. An agent writes the implementation and the tests.
3. Every feature gets a runnable demo with its real output committed.
4. When an agent gets something wrong, the mistake goes into an issue or into the agents' rules.
5. Another model reviews the result from time to time.
6. Fixes to third-party libraries go back upstream as pull requests.

The agent setup I use (rules, skills, lessons learned) is public in [lisp-workspace](https://github.com/egao1980/lisp-workspace).

## For contributors

| Doc | What it covers |
|-----|----------------|
| [API.md](docs/API.md) | Conventions for protocols, backends and facades |
| [pins.md](docs/pins.md) | Pin files, stable and edge channels ([`pins/stable.pins`](pins/stable.pins)) |
| [overlays.md](docs/overlays.md) · [overlay-ci.md](docs/overlay-ci.md) | Native library packages per platform and their CI |
| [multi-impl.md](docs/multi-impl.md) | SBCL, ECL and ABCL test matrix |
| [foreign-runtimes.md](docs/capabilities/foreign-runtimes.md) | Using Java and Python from Lisp |
| [LICENSE-POLICY.md](docs/LICENSE-POLICY.md) | MIT, and which licenses dependencies may have |
| [ROVE-GAPS.md](docs/ROVE-GAPS.md) · [ROVE-PARAMETRIZE.md](docs/ROVE-PARAMETRIZE.md) | Testing with Rove |
| [tests/corpus/](tests/corpus/README.md) | Test corpus layout and provenance (`cl-repo test --system cl-stack/corpus-smoke`) |

Issues in this repository are capabilities and epics. Library pull requests link back with `Refs egao1980/cl-stack#N`. The **Metapackage E2E** workflow installs the whole stable channel on clean Linux, macOS and Windows runners every night.

## License

MIT. See [LICENSE](LICENSE).
