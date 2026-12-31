# A Common Lisp app as a PWA: the Lisp side in WebAssembly, in a web worker

**Issue:** [#1473](https://github.com/egao1980/cl-stack/issues/1473) (design record). **Status:** feasibility study, 2026-12-31. No protocol, no backend and no repository came out of it; the gaps are filed (list at the end).
**Demo and evidence:** [cl-stack-demos `harness/wasm-worker`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/wasm-worker): sources, build script, `demo-output.txt`, `measurements/*.json`, a video. Every number below is from the study's build unless it says otherwise.

**Since then** ([miser#80](https://github.com/egao1980/miser/issues/80), done in the fork on 2026-12-31): Miser has its own build for a web worker, `make wasm-worker`, with an entry that keeps the world loaded, calls from Lisp to JavaScript, and a start of 23 MiB instead of 66. The demo uses it, and its shim is gone. The paragraphs below that this changes say so.

**What the first slice gives you** ([#1510](https://github.com/egao1980/cl-stack/issues/1510), 2026-12-31): an installable web application whose program is a Common Lisp image, built from published systems. It makes HTTP requests with `http-protocol`, keeps files that survive a reload, can have a `ui-protocol` interface over `ui-wire`, and starts with no server; a request then fails as an ordinary condition. The demo [cl-stack-demos `harness/web-worker-pwa`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/web-worker-pwa) does all of it in one departures board: 2.0 MB on the first visit, then a start in about 350 ms with or without the server (headless Edge). Its README says what the service worker caches, how an update reaches a visitor and what a deployment needs. The manifest, the service worker and the build are still written by hand: [#1481](https://github.com/egao1980/cl-stack/issues/1481), [cl-repository#657](https://github.com/egao1980/cl-repository/issues/657).

The owner's idea: "packing common Lisp application with web UI as a PWA application where every backend call goes into local web worker, which runs WASM code, which is actually our Miser image running in WASM", with "we don't rely on Miser, we can use other compatible implementations like ECL if it works" for the study, and then: "prefer miser if possible"; "ecl is mature but it is slow and does not accept AI contributions - I don't have time to adapt to it but keep it as a backup plan".

**Result: it works with Miser today.** A page whose web worker loads the Miser VM (WebAssembly) and a saved world answers calls from the page, starts offline as a PWA, and the world can hold stack libraries, a `ui-protocol` run and both ends of `ui-wire`. What is missing is engineering, listed below, not research.

---

## 1. Which Common Lisp runs in a browser worker today

| Candidate | Verdict | Evidence |
|---|---|---|
| **Miser** (`egao1980/miser` at `b4d2ae8`) | **Works.** The first choice | Its own `make wasm` (Emscripten 4.0.20) builds the VM in 6 s and passes its Node smoke test; upstream CI has a wasm32 and wasm64 job. The VM is ISO C11 and needs only the C library. On WebAssembly it is the interpreter (the JIT is x64 / ARM64 only), single-threaded, without libffi. Worlds are portable between 32- and 64-bit VMs. Not there upstream: a browser build (the make target is Node with Node's file system) and an entry that keeps the world loaded; the demo adds both in 80 lines of C outside the checkout |
| **ECL** (`egao1980/cl-stack-mobile`, ECL 26.5.5 at `74780fa2`, emsdk 4.0.12) | **Backup plan.** Builds and runs under Node; not tried in a worker in this study | `scripts/build-ecl-wasm.sh` cross-builds `libecl.a` and a `hello.{html,js,wasm}`; `cross.yml` verifies the wasm32 hello with `node hello.js` and is green at the pin. No threads, no TCP, no native compiler in that build (bytecode only on the target; code is compiled to C on a host ECL of the same version). Upstream's own browser work (WECL, an NLnet grant) is in progress. Owner: mature, but slow, and its project does not accept AI contributions |
| **JSCL** | **No.** | A Common Lisp to JavaScript compiler that is, by its own README, a subset of Common Lisp; no ASDF-level compatibility with the stack |
| Others | None found | SBCL, CCL and ABCL have no WebAssembly target; a search turned up no other ANSI implementation running in a browser in 2026 |

Why Miser fits better than its age suggests: the whole runtime is a 255 KB `.wasm`, the image is a file the VM maps, start-up is tens of milliseconds, and stripping (`save-the-world :level 3`) is built in. The risk is the other side of the same coin: it is a new implementation, the fork carries fixes found by the stack's sweeps, and an interpreter in WebAssembly is slow for heavy computation (measure before promising anything CPU-bound).

## 2. Hello world in a worker: measured

Headless Edge 159 on the Windows workstation, a static server on 127.0.0.1 serving brotli. "First answer" is from the start of the page script to the answer of the first call, which includes starting the worker, compiling the VM, fetching and loading the world, and the call.

**Download**

| File | Raw | gzip | brotli |
|---|---:|---:|---:|
| `miser.wasm` (the VM) | 255,159 | 117,582 | 100,876 |
| `miser.js` (Emscripten glue) | 98,061 | 26,231 | 23,406 |
| world: hello, no libraries, compiler kept (`app.mir`) | 3,786,507 | 1,044,095 | 786,915 |
| world: JSON app, ten stack libraries, stripped level 3 (`app-json.mir`) | 4,978,476 | 1,306,022 | 885,316 |
| world: ten libraries + ASDF + compiler, unstripped | 30,256,579 | 6,808,538 | 4,736,831 |
| the same at level 1 / level 2 | 27.5 MB / 24.8 MB | | 4.20 MB / 3.69 MB |

A small app is about **1 MB over the wire**; an app that keeps the compiler and every library whole is about 5 MB.

**Start-up, memory, calls**

| World | First answer, cold | From the service worker cache | Server stopped (offline) | WebAssembly memory | Round trip per call (median of 50) |
|---|---:|---:|---:|---:|---:|
| hello (3.8 MB) | 135 ms | 72 ms | 75 ms | 66.2 MiB | 0.3 ms |
| JSON app (5.0 MB) | 136 ms | 73 ms | 72 ms | 67.4 MiB | 0.6 ms |
| unstripped (30 MB) | 473 ms | 128 ms | 120 ms | 96.5 MiB | 0.3 ms |

- Cold is on localhost, so it has no network latency; other runs of the same build gave 123 to 176 ms for the small worlds. Over a real link add the transfer of 1 MB (or 5 MB) once; after that the service worker serves everything.
- The world stays loaded between calls (a counter in the image goes up), an error answers as its condition and the worker goes on, bignums, hash tables, `format` and Unicode behave.
- 66 MiB is what the VM reserves at start for a 3.8 MB world; it did not grow during the calls. It was three stacks of 16 MiB each, which WebAssembly pays for at once, plus the world. Since miser#80 the default is 4 MiB each, and `save-the-world :control-stack-size` (in MiB) sets it:

  | World | The study | Default now (4) | Size 2 | Size 1 |
  |---|---:|---:|---:|---:|
  | hello | 66.2 MiB | 23.0 | 15.9 | 12.8 |
  | JSON app, ten libraries, stripped | 67.4 MiB | 24.3 | 17.6 | 14.6 |
  | ten libraries, unstripped | 96.5 MiB | 48.0 | 40.0 | 40.0 |

  This is the memory after the world is loaded, measured under Node; memory grows in steps, so some worlds end up with the same number, and a call that allocates can add a step. The calls of the demo work at size 1 too. Deep recursion needs more; running out of stack is a Lisp error, and the world goes on.
- A CPU-bound call: summing a 100,000-element list built by `loop` takes about 40 ms.

**How the call crosses.** `miser.boot(bytes)` loads a world once. `miser.call('my-app:answer', text)` calls any exported function of the world by name, a string in and a string out, and the heap is kept. `(miser-sys:host-call name text)` is the other direction: it calls the JavaScript function registered under that name in `miser.hostFunctions`, synchronously, and signals `miser-sys:host-call-error` if there is none or it fails. An unhandled Lisp error makes `miser.call` throw, and the world can be called again. A fiber suspended in one call can be resumed in a later one ([miser#85](https://github.com/egao1980/miser/issues/85)). The fork's `docs/manual.md` describes it under "Running in a web worker". Upstream's proposed JavaScript FFI (JFFI) was compared with it: [wasm-jffi.md](wasm-jffi.md); the recommendation is to keep `host-call`. (The study itself used a shim in C and two files in Emscripten's file system.)

## 3. What a real app would need

**What loads as is.** Built on the wasm VM itself under Node, through ASDF (so read-time features are the target's: `:wasm32 :emscripten :unix`, no `:linux`): `json-protocol`, `json-backend-jzon`, `log-protocol`, `html-protocol`, `toml-protocol`, `cl-stack-pathlib`, `datetime-protocol`, `event-protocol`, `policy-protocol`, `http-protocol`, then `ui-protocol` 0.29.1, `ui-protocol/headless`, `ui-wire` 0.15.0 and `ui-wire/conformance`, with their closures (about 80 systems, among them `cl-ppcre`, `ironclad`, `bordeaux-threads`, `cffi`, `local-time`). All loaded; none needed a patch. `json-protocol` was exercised from the page (decode, dispatch, encode, a `JSON-SYNTAX-ERROR` with its position) in a world stripped to level 3.

Build cost: ASDF compiles on the wasm VM in 11 s; the ten libraries load in 149 to 173 s from source and in 72 s with compiled files cached; `ui-protocol` and its closure add about 170 s.

**What the operating-system side does there** (probes in the demo):

| Thing | On the wasm VM |
|---|---|
| Time, `sleep`, `get-internal-real-time` | work |
| Files | work, against an in-memory file system; nothing persists by itself, [`web-worker-storage`](web-worker-storage.md) keeps a directory |
| Locks (`bt:make-lock`, `with-lock-held`) | work |
| Threads (`bt:make-thread`) | `A thread cannot be made: Resource temporarily unavailable` |
| Programs (`uiop:run-program`) | `PROGRAM-NOT-FOUND` |
| Sockets | the module loads; there is nothing to connect to |
| Environment | Emscripten's fixed one (`HOME=/home/web_user`, `PATH=/`), not the host's |
| Foreign calls | none: the wasm VM is built without FFI, so CFFI natives (libuv, OpenSSL, sqlite3, ICU) are out |
| Fibers (`miser-fiber`) | the module loads; not exercised |

**Browser backends that would have to exist**, against the protocols the stack has:

| Need | Stack protocol | In the worker | Issue |
|---|---|---|---|
| Calls between page and Lisp, Lisp and JavaScript | (none; the bridge) | both directions are in the VM since miser#80, one string in and one out: `miser.call` and `miser-sys:host-call`. The bridge above them is #1478 | [#1478](https://github.com/egao1980/cl-stack/issues/1478), [miser#80](https://github.com/egao1980/miser/issues/80) |
| HTTP client | `http-protocol` (loads) | a `fetch` backend: synchronous XHR for blocking calls (allowed in workers), `fetch` for streaming; CORS and forbidden headers are the browser's | [#1479](https://github.com/egao1980/cl-stack/issues/1479) |
| Storage, paths | `cl-stack-pathlib` (loads), the CL file API | done: [`web-worker-storage`](web-worker-storage.md) keeps a directory in OPFS or IndexedDB; no backend of its own is needed | [#1480](https://github.com/egao1980/cl-stack/issues/1480) |
| Event loop, timers | `event-protocol` (loads), `concurrency-protocol` | the worker's own loop: Lisp runs to completion per message, a timer or a finished request is another message. No libuv | #1478 |
| Environment, configuration | `cl-stack-config` | from the app description and the page, not `getenv` | #1478 |
| Logging | `log-protocol` (loads) | standard output already reaches the page through the VM's print callback; a console backend for structured records | #1478 |
| Processes | `process-protocol` | not possible; signal, do not pretend | (rule, #1478) |
| Threads | `concurrency-protocol`, `atomic-protocol` | not in this build. Researched since: fibers in one image, more images in more workers, and pthreads as an opt-in build. See [wasm-threads.md](wasm-threads.md) | [#1499](https://github.com/egao1980/cl-stack/issues/1499) |
| TLS, crypto | `crypto-protocol` | `ironclad` loads (pure Lisp, slow in an interpreter); WebCrypto through the bridge is the better backend | not filed |
| SQL | `sql-protocol` | SQLite would have to be compiled into the VM | not filed |
| Which libraries an app may use | `policy-protocol` (loads) | a rule set for this target | #1478 |
| Building the world | `cl-repo` | resolve for the target, hand over the closure, save a Miser world | [cl-repository#657](https://github.com/egao1980/cl-repository/issues/657) |

The facade that picks these (as `cl-stack-http` does for HTTP and `cl-stack-cli` for command-line apps) is [`cl-stack-web-worker`](web-worker.md), over [`js-bridge-protocol`](js-bridge.md) (#1478); the VM glue that puts them in a browser is [`js-bridge-backend-miser`](js-bridge.md#js-bridge-backend-miser) (#1505).

## 4. The UI transport

Read only; nothing in the UI repositories was changed.

- **The wire is separate from its socket.** `ui-wire` has `wire-channel` with four generic functions (`channel-send`, `channel-receive`, `channel-close`, `channel-open-p`); the memory and stream channels are in the core system and the WebSocket is in the separate system `ui-wire/ws`. `ui-protocol` itself has `ui-transport` (two generic functions) per view. A `postMessage` channel is one more subclass.
- **It runs on the wasm VM.** The exchange of ui-wire's README (a conformance run, a view, hello, welcome and the tree, an event, the run stepped with `ui-step`, results, commit 2) gives the README's values in a Miser world on wasm32, over a memory channel pair, with no thread. `wire-serve` (a reader thread per connection) cannot be used there; `wire-pump` per message can.
- **The view end is the gap.** The only view end that is not Lisp is the Flutter shell, and it dials a WebSocket. A page that talks to a worker needs either a `postMessage` channel in that shell (and its CanvasKit download) or a small JavaScript view end that renders the wire's tree as DOM, tested by ui-wire's `view/*.json` scripts.
- **The other route.** `ui-backend-webview` speaks HTTP (htmx, SSE) to a page. A service worker can answer that page's requests from the Lisp worker, so the backend would run unchanged on an in-process HTTP server backend. It needs no new view end, and needs the HTTP server stack to run without sockets and threads, which was not checked.

Filed: [ui-wire#47](https://github.com/egao1980/ui-wire/issues/47). The owner's follow-up request, a Miser REPL as a web app over `ui-protocol` in a worker, as a PWA, published on cl-blog, is [#1483](https://github.com/egao1980/cl-stack/issues/1483); it needs the choice of view end and the word that UI work may start.

## 5. PWA packaging

The demo is a hand-made PWA (manifest, icon, service worker). `app-package-backend-pwa` ([#1481](https://github.com/egao1980/cl-stack/issues/1481)) would stage, from the app description of [#1465](https://github.com/egao1980/cl-stack/issues/1465):

- `manifest.webmanifest` (name, short name, description, start URL, scope, display mode, colours) and the icons (PNG 192 and 512, a maskable one) from the description's one icon source;
- the page and the app's static assets;
- the VM (`miser-worker.js`, `miser-worker.wasm`), the world built on the wasm VM and stripped, and a fixed `worker.js`;
- a generated `sw.js`: the file list and a cache name derived from the content hash;
- optionally precompressed copies and a zip.

Update flow, as the demo does it: a new build is a new cache name; the new service worker installs beside the old one, fills its cache, and takes over at the next start, dropping the old cache. One trap found: a worker script answered from the cache has the URL of the cached response, without its query, so nothing may be passed to the worker in its URL.

What #1465's description must leave open for this target (commented there): an entry point that is a system and a toplevel, not an executable; a target with no installer and no install tree, whose output is a directory; identity fields that map to a manifest (short name, display mode, colours, scope); services that the target cannot express (a worker lives while a page is open); and the unsupported-feature report for autostart, file associations, install steps, OS dependencies and signing.

## Recommendation

**Miser, in a web worker, with the world built on the wasm VM and stripped.** ECL stays the backup: its wasm build is green in `cl-stack-mobile`, and the packaging backend and the page do not depend on which implementation is in the `.wasm`.

**First slice** (shows a real app, not a hello): the VM entry and JavaScript import table in the fork (miser#80), the bridge and facade (#1478), `http-backend-fetch` (#1479) and persistent storage (#1480), proved by one small app that fetches, stores and survives a reload. Then `app-package-backend-pwa` (#1481) once #1465 has its contract, and the UI over the wire (ui-wire#47, #1483) when the UI lanes resume.

**Cost**, in lane sessions (one session is one lane working one item to a merged PR):

| Piece | Size |
|---|---|
| miser#80: worker build target, call entry, import table, memory reservation | done, in the fork; the upstream proposal is the owner's call |
| #1478: bridge and facade (team-solve: a new meta system with a contract) | L |
| #1479 `http-backend-fetch` | done |
| #1480 storage | M |
| cl-repository#657: target platform, closure export, Miser world | L |
| #1481 `app-package-backend-pwa` | M, after #1465 |
| ui-wire#47 and #1483: channel, view end, the REPL app | L, after the owner's choice |

**What it costs to run:** about 1 MB of download for a small app and 23 MiB of memory (66 before miser#80); first answer in 0.14 s cold on a fast link and 0.07 s afterwards; under a millisecond per call. Building a world with ten libraries takes about three minutes from source.

## The owner decides

1. Go on with the first slice, or leave the study as the record.
2. Miser upstream: whether the worker entry (miser#80) is proposed to `coalton-lang/miser`, and when. Nothing was posted.
3. The UI in the worker (#1483): the view end (a small JavaScript view end, or the Flutter web shell with a `postMessage` channel), or the service-worker route with `ui-backend-webview`; and that UI work may start while the UI lanes are paused.
4. cl-blog: publish today's page (a one-line REPL against a world with the compiler, about 1 MB) now, or wait for the `ui-protocol` REPL.
5. Threads: whether any planned app needs them. Without them a plain static host is enough; with them the host must send COOP / COEP headers and Miser's wasm build has to grow pthreads. Researched in [wasm-threads.md](wasm-threads.md): the recommendation is fibers in one image and more images for parallelism, with threads as an opt-in build.


## Two published pages

Built 2026-12-31 ([#1483](https://github.com/egao1980/cl-stack/issues/1483), [ui-wire#47](https://github.com/egao1980/ui-wire/issues/47)); the project is [harness/wasm-pages](https://github.com/egao1980/cl-stack-demos/tree/main/harness/wasm-pages) in cl-stack-demos, and the post is [Common Lisp in a web worker](https://egao1980.github.io/cl-blog/posts/lisp-in-a-web-worker.html). Both use the study's shim `worker_main.c` and the pinned fork commit; neither waits for miser#80 or #1478.

- [wasm-repl](https://egao1980.github.io/cl-blog/wasm-repl/): the one-line REPL, with what a form prints and all its values. The world keeps the evaluator.
- [wasm-todo](https://egao1980.github.io/cl-blog/wasm-todo/): a `ui-protocol` program on a headless run behind the run end of `ui-wire` 0.16.0, on a post channel, stepped once per message. The page is the view end in JavaScript (`wire-view.js`, which passes the 49 view scripts) with a DOM drawer for a part of the vocabulary. This is choice 3 of the list above, taken as the small JavaScript view end.

Measured in headless Edge against a local static server (the committed run of the project):

| | REPL | To-do |
|---|---|---|
| Download, first visit | 1.17 MB | 2.28 MB |
| World, gzip, unpacked in the worker | 1.04 MB (3.8 MB) | 2.14 MB (9.6 MB, level 3; 34.7 MB unstripped) |
| First answer or tree: cold, from the cache, server stopped | 120, 89, 84 ms | 484, 389, 410 ms |
| WebAssembly memory | 66.2 MiB | 72.7 MiB |
| One call | 0.3 ms | 20 ms for an event (median of 16) |

From GitHub Pages, the same script: the REPL answers 1.1 s after page start on the first visit and 96 ms from the service worker's cache; the to-do list shows its tree after 2.8 s and 483 ms. A static host sends a world uncompressed (it knows no type for it), so the build gzips it and the worker unpacks it.

Left open: the REPL as a `ui-protocol` program (#1483, point 3); tables, trees, menus, tabs, dialogs and layout rectangles in the DOM drawer; anything that needs a timer or a thread in the run.

## Gaps filed

| Issue | What |
|---|---|
| [miser#80](https://github.com/egao1980/miser/issues/80) | done: a browser-worker build and an entry that keeps the world loaded; Lisp to JavaScript calls; the 66 MiB start |
| [#1478](https://github.com/egao1980/cl-stack/issues/1478) | design: facade and bridge (calls, event loop, environment, logging, what may load) |
| [#1479](https://github.com/egao1980/cl-stack/issues/1479) | done: [`http-backend-fetch`](http-protocol.md#in-a-web-worker-http-backend-fetch) |
| [#1480](https://github.com/egao1980/cl-stack/issues/1480) | persistent storage (OPFS / IndexedDB) |
| [#1481](https://github.com/egao1980/cl-stack/issues/1481) | `app-package-backend-pwa` |
| [ui-wire#47](https://github.com/egao1980/ui-wire/issues/47) | a `postMessage` channel, a thread-free pump, a view end for a page |
| [#1483](https://github.com/egao1980/cl-stack/issues/1483) | the Miser REPL as a web app over `ui-protocol`, PWA, cl-blog page |
| [cl-repository#657](https://github.com/egao1980/cl-repository/issues/657) | resolve for a target platform, export the closure, bundle a Miser world |
| [cl-repository#656](https://github.com/egao1980/cl-repository/issues/656) | bug: a later `sync` writes a lock of only the newly installed packages |
