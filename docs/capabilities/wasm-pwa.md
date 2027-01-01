# A Common Lisp app as a PWA

**Issue:** [#1473](https://github.com/egao1980/cl-stack/issues/1473). **Status, 2026-12-31:** it works, the first slice is built, and three pages are published.

The idea: pack a Common Lisp application with a web UI as a PWA. Every backend call goes to a local web worker. The worker runs WebAssembly, and that WebAssembly is a Miser image. No server.

## What you get today

An installable web application whose program is a Common Lisp image, built from published systems. It can:

- make HTTP requests with `http-protocol`;
- keep files that survive a reload;
- show a `ui-protocol` interface over `ui-wire`;
- start with no network. A request then fails as an ordinary condition.

The demo that does all of it is [`harness/web-worker-pwa`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/web-worker-pwa), a departures board ([#1510](https://github.com/egao1980/cl-stack/issues/1510)).

## Three published pages

The post is [Common Lisp in a web worker](https://egao1980.github.io/cl-blog/posts/lisp-in-a-web-worker.html).

| Page | What it is | First visit | Memory |
|---|---|---:|---:|
| [wasm-repl](https://egao1980.github.io/cl-blog/wasm-repl/) | a one-line REPL; the world keeps the evaluator | 1.17 MB | 66 MiB |
| [wasm-todo](https://egao1980.github.io/cl-blog/wasm-todo/) | a `ui-protocol` to-do list over `ui-wire`, drawn as DOM | 2.28 MB | 73 MiB |
| [wasm-pwa](https://egao1980.github.io/cl-blog/wasm-pwa/) | the departures board: fetches, stores, starts offline | 2.8 MB | 33 MiB |

- The first two were built for the study, on an older shim. That is why they use more memory. Their demos are built with the published VM and `cl-repo bundle` since 2027-01-01 and need 24 MiB (the REPL) and 30 to 36 MiB (the to-do list) in headless Chrome 160 on macOS arm64; the pages above have not been rebuilt.
- The third runs on the published libraries below. GitHub Pages only serves files, so its board is always edition 1.
- From GitHub Pages the REPL answers in about 1.1 s on the first visit and 0.1 s after. The board shows in about 2.4 s, then 0.4 s (single runs).
- Builds: [`harness/wasm-pages`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/wasm-pages) and `harness/web-worker-pwa`.

## The pieces

| Piece | Where | State |
|---|---|---|
| Worker VM: `make wasm-worker`, `miser.call`, `miser-sys:host-call` | the Miser fork ([miser#80](https://github.com/egao1980/miser/issues/80)) | done, not upstream |
| Bridge to JavaScript | [`js-bridge-protocol`, `js-bridge-backend-miser`](js-bridge.md) | done |
| Facade that picks the backends | [`cl-stack-web-worker`](web-worker.md) | done |
| HTTP | [`http-backend-fetch`](http-protocol.md#in-a-web-worker-http-backend-fetch) | done |
| Files that stay | [`web-worker-storage`](web-worker-storage.md) | done |
| UI over `postMessage`, a JavaScript view end | `ui-wire` 0.16.0 | done for part of the vocabulary |
| Manifest, service worker, icons | written by hand in the demo | [#1481](https://github.com/egao1980/cl-stack/issues/1481) |
| Building the world | `cl-repo bundle --target emscripten/wasm32 --miser <dir>` (cl-repo 0.59.0, [reference](https://github.com/egao1980/cl-repository/blob/main/docs/reference.md#a-miser-world-for-the-browser)) | done; `harness/web-worker-canvas` uses it, the other demos still have a script |
| The REPL as a `ui-protocol` program | [`harness/web-worker-repl`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/web-worker-repl): transcript, history, restarts as buttons, the image saved in the browser (8.2 MB) and started from after a reload; 10.5 MB | built; publishing is open ([#1483](https://github.com/egao1980/cl-stack/issues/1483)) |

Related notes: [threads](wasm-threads.md) (fibers in one image, more images for parallelism, threads in one image as an opt-in build) and [upstream's JavaScript FFI](wasm-jffi.md) (we keep `host-call`).

## Which Lisp

| Candidate | Verdict |
|---|---|
| **Miser** | Works. First choice. The VM is a 255 KB `.wasm`, the image is a file, start-up is tens of milliseconds, stripping is built in |
| **ECL** | Backup. Its wasm build is green in `cl-stack-mobile`; not tried in a worker. Mature but slow, and its project does not accept AI contributions |
| **JSCL** | No. A subset of Common Lisp |
| SBCL, CCL, ABCL | No WebAssembly target |

Miser on WebAssembly is the interpreter: one thread, no JIT, no FFI. It is slow for heavy computation. Summing a 100,000-element list takes about 40 ms. Measure before promising anything CPU-bound.

## Numbers

Headless Edge, local server with brotli. "First answer" counts from the start of the page script: worker, VM, world, and the call.

| | Small app | Departures board (with `ui-protocol`) |
|---|---:|---:|
| Download, first visit | about 1 MB | 2.0 MB |
| First answer | 0.12 to 0.18 s | about 0.35 to 0.5 s |
| From the service worker's cache | 0.07 s | the same |
| Memory | 23 MiB | 33 MiB |
| One call | under 1 ms | 20 ms for a UI event |

- The world is most of the download: 0.8 MB for hello, 0.9 MB for ten libraries stripped to level 3, 4.2 MB if you keep the compiler and every library whole (strip level 1).
- Memory was 66 MiB in the study. Three stacks of 16 MiB each; they are 4 MiB now, and `save-the-world :control-stack-size` sets it.
- Building a world with ten libraries takes about three minutes from source.
- The full tables are in [`harness/wasm-worker`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/wasm-worker).

## What works in the worker, and what does not

About 80 systems load on the wasm VM with no patch: the JSON, log, HTML, TOML, datetime, event, policy and HTTP protocols, `cl-stack-pathlib`, `ui-protocol`, `ui-wire`, and their closures.

| Thing | In the worker |
|---|---|
| Time, `sleep`, locks | work |
| Files | work in memory; `web-worker-storage` keeps a directory |
| Fibers | work, and stay parked between calls |
| Threads | not in this build; Miser's `make wasm-worker-threads` has them, for a page whose host sends COOP and COEP headers. See [wasm-threads.md](wasm-threads.md) |
| Programs, sockets | no. They signal, they do not pretend |
| Foreign libraries (libuv, OpenSSL, sqlite3, ICU) | no: the VM has no FFI |
| Environment | from the app's configuration, not `getenv` |

Known costs and gaps:

- A request or response body crosses the bridge as octets, about 10 ms per MiB ([measured](http-protocol.md#in-a-web-worker-http-backend-fetch)), if the worker's script makes the VM with `jsBridge.vmOptions`. A script that does not gets base64, 1 to 2 s per MiB.
- One tab at a time has the storage. A second tab works in memory and says so.
- No SQL, and crypto is `ironclad` in an interpreter. WebCrypto through the bridge would be the better backend. Neither is filed.
- The DOM view draws part of the UI vocabulary: no tables, trees, menus, tabs or dialogs yet.
- Not tested: Firefox, Safari, installing the app, a full storage quota.

## How a call crosses

- `miser.boot(bytes)` loads a world once.
- `miser.call('my-app:answer', text)` calls an exported function: a string in, a string out. The heap is kept between calls.
- `(miser-sys:host-call name text)` goes the other way, to a JavaScript function registered under that name.
- An unhandled Lisp error makes `miser.call` throw. The world can be called again.

Lisp runs to completion for each message. A timer or a finished request is another message.

## Packaging

`app-package-backend-pwa` ([#1481](https://github.com/egao1980/cl-stack/issues/1481)) writes the whole directory from the app description of [#1465](https://github.com/egao1980/cl-stack/issues/1465): manifest, icons, page, worker, VM, stripped world, and a service worker with its file list. See [app-package.md](app-package.md#backend-pwa-app-package-backend-pwa); [`harness/pwa-packaging`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/pwa-packaging) packages the departures board with it. The published `wasm-pwa` page is the earlier hand-made one.

How an update arrives: a new build has a new cache name. The new service worker fills its cache beside the old one and takes over when every tab of the old build is closed.

Two traps found:

- A worker script answered from the cache loses its query string. Pass nothing to the worker in its URL.
- A static host may let the browser cache a data request. Send `Cache-Control: no-cache`, or a refresh with no network looks like it worked.

## Open with the owner

1. Whether to propose the worker VM to `coalton-lang/miser`. Nothing was posted.
2. Whether any app needs threads. Without them any static host works; with them the host must send COOP and COEP headers.
3. Whether to publish the REPL of `harness/web-worker-repl` on cl-blog (#1483).
