# Threads and processes for a Lisp image in WebAssembly

**Issue:** [#1499](https://github.com/egao1980/cl-stack/issues/1499) (research). **Status:** design note, 2026-12-31. Built since: the VM with threads, `make wasm-worker-threads` in the Miser fork ([miser#92](https://github.com/egao1980/miser/pull/92)), see [section 2](#2-threads-inside-one-image-emscripten-pthreads). Nothing else was built into the facade ([#1478](https://github.com/egao1980/cl-stack/issues/1478)) or a protocol; the follow-ups are filed (list at the end).
**Follows:** [wasm-pwa.md](wasm-pwa.md), the study that put a Miser image in a web worker.
**Experiments:** [cl-stack-demos `harness/wasm-threads`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/wasm-threads): scripts, `demo-output.txt`, `measurements.json`. The measured numbers below are from its first version (Miser fork at `b4d2ae8`, Emscripten 4.0.20, Node 22.16, headless Edge 159, the Windows workstation), except those of the built VM with threads, which are from the fork at `ef29d48` ([cl-stack-demos#745](https://github.com/egao1980/cl-stack-demos/pull/745)). Since `make wasm-worker` an image starts with 23 MiB, not 66.

The owner's question: "take a look into threading implementation. If we need to use web workers as process backend or some other ways of implementing that on WASM, please research."

Each claim below is marked **measured** (an experiment of this note), **source** (read in the code named) or **inference** (reasoned, not tried). Browser and toolchain facts carry the page they came from; all pages were read on 2026-12-31.

---

## Recommendation

1. **Default: one single-threaded image per worker, on any static host.** Concurrency inside the image is Miser's **fibers**: they already run on the stock WebAssembly VM, need no Asyncify, no JSPI and no special headers, and a fiber stays parked between calls from JavaScript (measured). Blocking-style code (`await`, `future-value`, a blocking HTTP call) is a fiber that parks until a later message.
2. **Parallelism is more images in more workers, with messages between them.** A second image starts in 48 ms and a message from image to image and back costs under a millisecond (measured). The price is 66 MiB of WebAssembly memory per image and no shared heap.
3. **Threads inside one image (Emscripten pthreads) stay an opt-in build.** The VM is thread-safe by design and its wasm build links with pthreads after one flag; four threads then run in one image in the browser (measured). It is a make target of the fork now, and our concurrency libraries pass their suites on it. It needs a cross-origin isolated page, which GitHub Pages cannot serve, so it cannot be the default.
4. **Workers as a `process-protocol` backend: build it last, and small.** It can honour `launch`, streams, exit code and `kill`; it cannot run a program that is not a Lisp world, and a blocking `run` needs the fiber work of step 1 first.
5. **Not now:** Asyncify (Miser does not need it), JSPI and wasm stack switching (nothing here waits for them), SharedWorker (one image for several tabs; a later optimisation), ECL threads (not tried; its collector makes it harder).

**Order to build in:** the facade's event-loop contract with room for fibers (#1478) → a fiber kernel for `concurrency-protocol` on single-threaded Miser → the event backend on the worker's loop → an executor whose workers are images → the opt-in pthreads build → `process-backend-worker`. Sizes are in [Cost](#cost-and-order).

## The options against what each honours and needs

| Option | Gives | Host needs | VM needs | Stack protocols | Browsers | Verdict |
|---|---|---|---|---|---|---|
| **A. Fibers in one image** | Concurrency without parallelism: many tasks, blocking-style waits | Nothing: any static host | Nothing new in Miser's VM. A way for Lisp to call JavaScript (miser#80) and an entry that runs "until every fiber is parked" | All of `concurrency-protocol` except preemption and `interrupt-thread` of a running fiber, once it has a fiber kernel; `event-protocol` on the worker loop; futures and promises | All that run wasm | **First** |
| **B. One image per worker, messages** | Parallelism, isolation, a crash kills one image | Nothing | Nothing | An executor of images (tasks named, not closures); actors; futures resolved by later messages | All; nested workers too | **Second** |
| **C. pthreads in one image** | Shared-heap threads, real parallelism, blocking waits | Cross-origin isolation (COOP + COEP) | `make wasm-worker-threads` (built) | All of `concurrency-protocol`, the thread pool, `submit` as they are | All current ones, when isolated | **Opt-in** |
| **D. Workers as processes** | `launch` / `run` of another Lisp world | Nothing | As B | Part of `process-protocol`: see below | As B | **Last, small** |
| **E. Asyncify** | Pause C code at any call | Nothing | A rebuild that is larger and slower | Would let a C primitive block | All | **No**: fibers do it |
| **F. JSPI** | A wasm call that suspends on a promise | Nothing | A build with `-sJSPI`, an entry called through a promising export | As E | Chrome 137, Firefox 153, Safari 27 | **No need yet** |
| **G. Wasm stack switching** | Native stack switching | | | | Chrome behind a flag only | **Wait** |
| **H. SharedWorker** | One image shared by all tabs of the site | Nothing | Nothing | Same as B; the image outlives a tab | Safari 16, Firefox, desktop Chrome; Chrome on Android only from 148 | **Later** |

---

## 1. Web workers as a process backend

"Run a program" would start another worker with its own Lisp image, with standard streams and the exit code carried by messages.

**What a worker with an image is, measured** (two images in two workers, a `MessageChannel` between them):

| Measure | Value |
|---|---:|
| First image ready, from the page (worker, VM compiled, 4.0 MB world fetched and loaded) | 93 ms |
| Second image ready, started when the first is up | 48 ms |
| Four more images started together, all ready | 69 ms |
| WebAssembly memory of each image | 66.4 MiB |
| Round trip page to worker and back, no Lisp | under 0.1 ms |
| Round trip page to image, `(+ 1 2)` | 0.4 ms |
| Round trip worker to worker, no Lisp | 0.1 ms |
| Page to image A, A asks image B, B answers, A answers the page (three runs of Lisp) | 0.8 ms |
| CPU-bound work twice in one image, against once in each of two images at the same time | 131 ms against 64 ms |
| The same work once in each of six images at the same time | 69 ms |

So a "process" costs 50 ms and 66 MiB, and talking to it costs less than a millisecond. The 66 MiB is the VM's reservation at start for a 4.0 MB world ([miser#80](https://github.com/egao1980/miser/issues/80) already asks whether a world can ask for less); it is the cost that limits how many images a page should start. Memory outside the wasm heap (the worker itself, compiled code) was not measured.

**`process-protocol`, operation by operation** (exports read in `src/package.lisp` and `src/protocol.lisp` at 0.20.0):

| Operation | On a worker backend |
|---|---|
| `launch` | **Can honour.** Start a worker, load a world, return a handle. The command is not a command line: it names a world (a URL) and a toplevel, with the rest as arguments. A program that is not a Lisp world (`git`, `sh`) cannot run: `process-error`, as today |
| `stdin` / `stdout` / `stderr` of the handle | **Can honour as streams over messages.** The child's standard output already leaves the VM line by line through the print callback (wasm-pwa.md). Reading from them in the parent blocks: see `wait` |
| `:input` (string, octets), `:output :string` / `:octets`, `:external-format`, `:output-limit` | **Can honour.** The parent holds the bytes; a limit closes the port |
| `:input` / `:output` as a pathname, `:directory` | **Only with shared storage.** Each image has its own in-memory file system. OPFS mounted in both ([#1480](https://github.com/egao1980/cl-stack/issues/1480)) would give a shared tree; a synchronous OPFS handle is exclusive to one worker at a time (inference from the API's design; check when #1480 is built) |
| `:env`, `:env-mode` | **Can honour.** The environment is a table handed to the child at start (the VM's own is Emscripten's fixed one) |
| `exit-code` | **Can honour.** The toplevel's value, or the status the VM exits with |
| `alive-p` | **Can honour**, from the last message |
| `kill` | **Can honour, force only.** `Worker.terminate()` stops it at once: no unwinding, no exit hooks. A polite stop is a message the child must be idle to read, because a running image does not look at its queue |
| `kill :signal`, `process-send-signal`, `signal-pid`, `pid-alive-p`, `set-signal` | **Cannot.** No signals. `process-not-supported`, as the protocol already has for Windows child signals |
| `pid`, `:process-group`, `kill :tree t` | **Cannot** as defined (`supports-p :pid`, `:process-group` are NIL). A nested worker dies with its parent, which is what `:tree` wants, but there is no group to address |
| `:inherit` stdio | **Cannot** (`supports-p :inherit-stdio` NIL): there is no terminal |
| `wait`, and `run` (which waits) | **Not on the stock VM as it is.** The parent's Lisp runs to completion per message and cannot block until a child message arrives. Three ways: (a) the caller is a fiber and `wait` parks it (option A; the natural fit); (b) the page is cross-origin isolated and the wait is `Atomics.wait` on shared memory (blocks a worker, never the main thread: [MDN, Atomics.wait](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Atomics/wait), modified 2026-08-31); (c) only the asynchronous half is offered: `launch` plus a promise of the exit |
| `:timeout` on `run` / `wait` | **Can honour** with (a): a timer message resumes the fiber |
| `find-program`, `open-url`, `fresh-image-command`, `lisp-runtime` | `find-program`: NIL. `open-url`: `window.open` through the page, a different mechanism. `fresh-image-command`: would name the world, which is the useful one here |

**Verdict.** A worker is a good *image*, and a poor *process*: no command line, no signals, no shared files, no blocking wait without more work. Most uses of "run a program" in the stack are real programs (`git`, a compiler, `xdg-open`) that a browser cannot run anyway. The valuable part, starting another image and talking to it, is option B and fits `cl-stack-executors` better than `process-protocol`. A `process-backend-worker` is worth having for code that is already written against `stack-process:launch` with a Lisp child (`fresh-image-command`); it is small once B exists.

## 2. Threads inside one image: Emscripten pthreads

**What it needs from the host.**

- A worker can share memory only on a page that is in a secure context and cross-origin isolated; otherwise the `SharedArrayBuffer` constructor is hidden and posting one throws ([MDN, SharedArrayBuffer](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/SharedArrayBuffer), modified 2026-10-28; Baseline since December 2021).
- Isolation is two response headers on the document: `Cross-Origin-Opener-Policy: same-origin` and `Cross-Origin-Embedder-Policy: require-corp` ([web.dev, coop-coep](https://web.dev/articles/coop-coep), updated 2022-06-21). With `require-corp`, every cross-origin subresource must opt in (a `Cross-Origin-Resource-Policy` header, or CORS); `credentialless` relaxes that by dropping credentials ([MDN, Cross-Origin-Embedder-Policy](https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/Cross-Origin-Embedder-Policy), modified 2026-09-04) but is in Chrome 96 and Firefox 119 only, not Safari ([browser-compat-data](https://github.com/mdn/browser-compat-data/blob/main/http/headers/Cross-Origin-Embedder-Policy.json)). `same-origin` also cuts the page off from windows it opens, which breaks sign-in popups.
- **GitHub Pages does not send them and cannot be told to.** The request is [community discussion 13309](https://github.com/orgs/community/discussions/13309), open since 2022-03-23; the one reply from GitHub (2023-07-10) says custom headers are something they would support, with no date; the latest comments are from October and December 2026. So cl-blog and the cl-stack site cannot host a threaded image directly.
- **The service-worker workaround** ([coi-serviceworker](https://github.com/gzuidhof/coi-serviceworker)): a service worker answers the page's own requests again with the two headers added. Its limits, from its README and from how service workers work: the first visit reloads the page once; the script must be its own file on the site's origin, not bundled and not from a CDN; it needs HTTPS or localhost; it is one more service worker to reconcile with the PWA's own (the demo's `sw.js` would have to add the headers itself); it does nothing where service workers are off; and one user in the GitHub discussion reports it stopped working in Firefox in August 2025 (unverified here). Not tried in this study (inference: it would work in Edge, since the headers are what the measured run used).
- Measured: the same page and files from a plain server and from one that sends the two headers. Plain: `crossOriginIsolated` is false, there is no `SharedArrayBuffer`, and the hand-linked pthreads VM never became ready (no error, it hung). The built one fails at once with an error that names the two headers. With the headers: four threads run in one image.

**What it needs from Miser's VM.**

- *Source:* the VM is multi-threaded by design on native builds. `src/vm/thread.c` stops the world through a per-thread `pending` flag and safepoints, parks threads on its own buckets, and provides the atomic primitives; `src/vm/os_posix.c` makes threads with `pthread_create` and has mutexes and condition variables; values are loaded and stored through C11 atomics (`src/vm/value.h`). The collector is precise and traces the VM's own stacks, not the C stack (`docs/design.md`, "The mapped heap"), so it does not need the pointer-spilling pass that a conservative collector needs in WebAssembly.
- *Source:* the wasm build is single-threaded only because it is linked without `-pthread`. Emscripten then provides a `pthread_create` that fails, which is the "A thread cannot be made: Resource temporarily unavailable" that the first study saw.
- *Measured:* `make wasm CFLAGS="-O2 -pthread" LDFLAGS="-pthread -sPROXY_TO_PTHREAD -sPTHREAD_POOL_SIZE=8"` fails on one thing: `-pthread + ALLOW_MEMORY_GROWTH may run non-wasm code slowly [-Wpthreads-mem-growth] [-Werror]`. With `-Wno-pthreads-mem-growth` it links (276 KB of wasm against 260 KB; 127 KB of JavaScript against 106 KB), and under Node Miser's own `miser-thread` then passes every probe: four threads, 80,000 atomic increments, 80,000 increments under a mutex, 2,000 semaphore round trips between two threads in 105 ms, allocation in four threads with collections, and the same CPU-bound work in 115 ms on four threads against 779 ms on one. The last ratio is more than four, so the one-thread figure has some other cost in it; read it as "the threads run in parallel", not as a speed-up factor.
- *Measured:* in headless Edge, with the VM itself in a worker and its threads as nested workers, `(spin-in-threads 4 …)` takes 96 ms against 245 ms for the same work in one thread. The image still reports 66.4 MiB: threads share one heap, where four images would hold 265 MiB.
- Emscripten's rules that shape the build (same page): the main browser thread cannot block, so the image has to live in a worker or use `PROXY_TO_PTHREAD` (ours already lives in a worker); without `PTHREAD_POOL_SIZE` a new thread starts only after a return to the event loop, so a pool is needed for `make-thread` followed by `join-thread`; signals are not supported.
- One thing found: an unhandled error in a Miser thread ends the whole process under Node. In the VM for a web worker it now ends that thread only (below); `concurrency-protocol`'s trampoline catches errors for threads it makes anyway (source: `%trampoline` in `src/api.lisp`).

**What is built** (`make wasm-worker-threads`, fork at `ef29d48`; manual: "Threads in a web worker"). Measured under Node 22 and in headless Edge 159 on the Windows workstation (32 hardware threads), unless another machine is named.

- **Flags**: those of `make wasm-worker` and `-pthread -Wno-pthreads-mem-growth -sPTHREAD_POOL_SIZE_STRICT=2 -sPTHREAD_POOL_SIZE=Module["threads"]??8`. The VM without threads is byte for byte what it was. Both run the same worlds.
- **Loader.** On a page that is not isolated `createMiser` rejects at once and names the two headers; a page can then load `miser-worker.js`.
- **How many threads.** As many at once as were started with the VM (option `threads`, default 8); one more signals an error, because a browser cannot start a worker while Lisp runs. A finished thread leaves its worker to the next: 100 in turn within one call work with 8.
- **Memory growth stays on.** Emscripten calls growth with pthreads "especially tricky" ([Emscripten, pthreads](https://emscripten.org/docs/porting/pthreads.html), read 2026-12-31): JavaScript has to look for a grown memory at each access, which is slow where JavaScript does much of it (here it does not), and its old views are too short. Growth while four threads allocate is tested, during a call and between calls. The rule for JavaScript: read `miser.HEAPU8` for each use, and give browser functions a copy (`slice`), since `TextDecoder`, `Blob`, `WebSocket.send` and others refuse shared memory. A fixed maximum would have cost every page that memory at the start.
- **`miser.call` and `host-call`.** A call runs in Lisp's main thread. Threads go on when it returns. `host-call` from another thread is run by the VM's worker, where the host functions are, as soon as that worker is idle or its Lisp thread waits; the caller waits. Fibers work in every thread.
- **Errors.** An unhandled error or `exit` in a thread is reported through `printErr` and ends that thread only; `join-thread` signals. `(exit :abort t)` ends the VM.
- **Our suites** pass under Node and in Edge: `concurrency-protocol` 0.5.0 98 conformance and 31 protocol tests, `cl-stack-executors` 65 and 4, as on native Miser. `concurrency-protocol` uses its own Miser backend, on `miser-thread`. In a browser they need more than 8 threads ready (16 used). One conformance case failed once in 15 runs, because `atomic-protocol` has only its lock fallback on Miser ([atomic-protocol#9](https://github.com/egao1980/atomic-protocol/issues/9)).
- **Long run** in Edge: ten minutes of mixed work in four threads, 616,680 rounds without an error; 710.5 MiB of memory at 10 and 20 s, 905.5 MiB from 30 s to the end.
- **Speed.** Arithmetic on 1, 2, 4, 8 threads: 2504, 1268, 869, 478 ms (2.9 times as fast on four). Allocation: 2433, 2123, 1264, 1056 ms (1.9 times). Code that makes no thread ran 2% faster (arithmetic) and 1% slower (allocation) than on the VM without threads; in three earlier runs, at `a7d6b02`, between 2% faster and 20% slower.
- **Cost.** 36 KB more to download, 10 KB with brotli. Ready in 75 ms with 8 threads, against 46 ms. Each thread at once adds 15 MiB, 12.4 of them Lisp's three stacks. That is from an Apple silicon Mac, under Node 26, on a VM linked to grow its memory by exactly what it needs (fork at `68c2d43`; 1, 2, 4 and 8 threads, 14.9 to 15.0 MiB each). The memory is used again by later threads.
- **No warm-up.** A thread that started right after the image was ready used to run 4 to 8 times slower than a later one, for as long as it ran, because V8 left it in its first, quick compilation. Fixed in the fork at `ef29d48` ([miser#94](https://github.com/egao1980/miser/issues/94)): four threads started at once now do as much in 15 s as after a warm-up (15,337 and 15,596 rounds; 2,168 and 15,249 before the fix). On an Apple silicon Mac, headless Chrome 160: 33,480 and 33,636 rounds; 7,525 and 32,964 before.
- *Not tried:* wasm64, the service-worker workaround, Firefox and Safari.

**ECL as the backup.** *Source:* ECL's `INSTALL` (develop branch, WebAssembly section) builds with `--disable-shared`, `--with-tcp=no`, `--with-cmp=no`, says nothing about threads, and requires the Binaryen pass `--spill-pointers` and `-O0` so that the collector can find roots on the stack. `cl-stack-mobile` builds it without threads (wasm-pwa.md). *Inference:* threads there mean Boehm's collector stopping and scanning several wasm stacks under pthreads, which nobody has reported working; an [open question on ECL's tracker](https://gitlab.com/embeddable-common-lisp/ecl/-/issues/740) asks for emulated threads and sockets and shows no answer. ECL also has no fibers. For threads and for fibers, Miser is ahead; ECL remains the backup for the single-threaded case only.

## 3. Other ways

### Fibers in the VM (the recommended base)

- *Source:* "Because Lisp calls do not recurse in C, a thread can swap the four stacks and interpreter registers it runs on for another fiber's" (`docs/design.md`). A fiber is a heap object with its own VM stacks; switching is a primitive, not a C stack switch. `miser-fiber` (`src/threads/fibers.lisp`) has `make-fiber`, `resume-fiber`, `yield-fiber`, `join-fiber`, `interrupt-fiber`, pinning, and special bindings per fiber.
- *Measured, stock wasm VM under Node:* a generator; three tasks that each make two blocking-style calls, interleaved on one thread by a ten-line loop; `FIBER-STATE-ERROR` for a dead fiber; an error handled inside a fiber; 100,000 switches there and back in 331 ms (3.3 microseconds each); 1,000 fibers made and parked in 0.4 s.
- *Measured, in the browser:* `blocking-style-sum` is straight-line code with two waits on the other image. The fiber parks, the image's toplevel returns to JavaScript, and a later call of the toplevel resumes the fiber with the value. 1.3 ms for the whole exchange (five runs of Lisp in two images). **A fiber survives between calls from JavaScript.** That is the property everything else rests on.
- What this gives: the worker's own event loop stays the loop. An entry from JavaScript resumes whatever the message is for and returns when every fiber is parked. `sleep`, a blocking read of a `fetch`, `future-value`, `wait` on a child image are all "park until a message".
- What it does not give: parallelism, and preemption. A fiber that computes for a second holds the worker for a second; messages queue. A long computation belongs in another image (B).
- Limits read in the source: a fiber cannot switch away while a foreign callback is on its stack (`fiber-callback-error`; no FFI in the wasm build, so it does not arise) or while pinned.

### One image per worker with message passing

Measured above. Notes for the design:

- **No shared heap, so no closures.** `executor-submit` takes a thunk (source: `cl-stack-executors` `src/executor.lisp`). A thunk cannot cross to another image. A task for an image executor is a function name with arguments that print and read (or a form), as Python's `ProcessPoolExecutor` needs picklable callables. That is the protocol gap on `cl-stack-executors`.
- **Futures fit as they are** once waiting is fiber-aware: the future is settled by the message that brings the result; `future-value` parks the caller.
- **Every image loads the same world**, so the same functions exist on both sides; the browser caches the compiled VM, which is why the second image starts in half the time of the first.
- Image to image without the page in between works (a `MessageChannel` port handed to each, measured). A worker can also start workers of its own; Emscripten's threads did so in the measured run.

### Asyncify, JSPI, wasm stack switching

- **Asyncify** rewrites the compiled code so that C can pause and resume; Emscripten puts its cost at "something like 50% or so" in size and speed ([Emscripten, Asynchronous Code](https://emscripten.org/docs/porting/asyncify.html), 7.0.6-git docs). Miser needs it only if a *C primitive* must block on a JavaScript promise. With fibers the wait happens in Lisp, between primitives, so it is not needed. No.
- **JSPI** does the same in the engine with no code growth (same page). The proposal is at phase 5, standardized ([WebAssembly proposals](https://github.com/WebAssembly/proposals)); it is in Chrome 137, Firefox 153, Safari 27, Node 26 ([webassembly.org features](https://webassembly.org/features/), data file read 2026-12-31). It would make one thing simpler: a truly blocking call from deep inside Lisp code that is not written for fibers (a library that calls `read-line` on a stream backed by a message port). Worth a second look when such a library shows up; Safari 27 is too new to depend on.
- **Stack switching** (typed continuations) is at phase 3 and in Chrome behind a flag only (same sources). Miser's fibers already are what it would provide. Wait.
- **Shared-everything threads** (threads over shared wasm GC objects) is at phase 1 with no implementations (same sources). Not relevant to a VM with its own heap.

### SharedWorker

One worker shared by every tab of the site: one image, one 66 MiB, state shared between tabs, and the image lives while any tab is open. In Safari since 16, Firefox since 29, desktop Chrome since 5, but **Chrome on Android only since 148** ([browser-compat-data, SharedWorker](https://github.com/mdn/browser-compat-data/blob/main/api/SharedWorker.json)). It changes the bridge (ports per tab, no single owner page) and nothing in the image. A later optimisation for apps that people keep open in several tabs; a dedicated worker per tab is the fallback either way. Not tried.

## 4. What the stack's protocols need

### `concurrency-protocol` (0.1.x; exports from `src/package.lisp`, Miser kernel `src/impl/miser.lisp`)

The Miser kernel maps everything onto `miser-thread`: `%spawn` is `miser-thread:make-thread`, `%park` is `wait-on-semaphore`.

**Built:** `concurrency-protocol` 0.5.0 has the fiber kernel ([the brief](concurrency.md#the-fiber-kernel-images-with-no-native-threads)). Its suites pass on the VM without threads, and so do those of `cl-stack-executors` and `event-protocol` with their own sources unchanged (their tests call `thread-sleep` in place of `cl:sleep` there). The same saved world chooses native threads on the VM that has them.

| Operation | Stock VM before | With the fiber kernel (A) | pthreads build (C) |
|---|---|---|---|
| `make-lock`, `make-recursive-lock`, `acquire-lock`, `release-lock`, `with-lock` | Work (first study: locks work); never contended | Work; a contended lock parks the fiber | Work (measured through `miser-thread`) |
| `make-semaphore`, `signal-semaphore`, `wait-on-semaphore` | Work while a permit is there; a wait with none never returns (inference: nothing else can run) | Work: the wait parks the fiber | Work (measured) |
| `condition-wait`, `condition-notify`, `condition-broadcast` | As semaphores: a wait never returns | Work | Work (measured) |
| `make-thread` | Signals ("A thread cannot be made") | A new fiber, scheduled cooperatively | Works (measured) |
| `join-thread`, `thread-alive-p`, `all-threads`, `current-thread`, `thread-name` | Only the main thread exists | Work | Work |
| `thread-yield` | No-op | Switches to the next runnable fiber: this is how a long loop lets others run | Works |
| `interrupt-thread`, `destroy-thread` | Nothing to interrupt | At the target's next switch (`interrupt-fiber`); not while it computes | Work at a safepoint (measured) |
| `:timeout` on waits, `join-timeout`, `lock-timeout` | Never fires in a wait that cannot return | Work: `run-scheduler` returns the seconds to the next deadline, and the host sets a timer | Work (measured) |
| `*default-special-bindings*`, per-thread specials | n/a | Work: a fiber has its own bindings (source) | Work |
| `make-weak-hash-table`, `call-with-stack-guard` | Work | Work | Work |

The gap is one seam: a second kernel for Miser where a "thread" is a fiber and parking yields to a scheduler. Everything above it (`cl-stack-executors` futures wait on a semaphore, `event-protocol/promises` `wait-promise` waits on a condition variable: both read in the source) then works unchanged. `bordeaux-threads` users get the same only if Miser's own `bt` port is given the same treatment, or if they move to `concurrency-protocol`; that is one more reason for the latter.

### `event-protocol` (0.11.0; `src/protocol.lisp`)

| Operation | On the worker's loop |
|---|---|
| `defer`, `call-soon` | Can honour: a queue drained before the entry returns to JavaScript |
| `sleep*` | Can honour: `setTimeout` through the Lisp to JavaScript bridge; the timer's message runs the callback |
| `cancel`, cancel tokens, `cancel-after` | Can honour |
| `wake`, `wake-call` | Can honour: with one thread it is `defer`; from another image it is a message |
| `register-io`, `update-io` | Cannot as defined: there are no descriptors. `unsupported-operation`. What stands in its place is a message source (a port, a `fetch` body, a WebSocket), which is a backend-specific registration |
| `submit` | With an executor that runs a thunk in a fiber: honoured, without parallelism. With an image executor: only for named tasks. `unsupported-operation` otherwise, as the default method already does without an executor |
| `run` | **The one that needs a decision.** It blocks until idle or `stop`. With fibers: `run` called in a fiber parks it and the entry returns to JavaScript; messages run callbacks; `stop` resumes it. Called on the main stack with nothing to return to, it signals. `:stop-when-idle` is well defined: no timers, no pending requests, no parked work |
| `await`, `run-promise`, `wait-promise` | Same as `run`: honoured in a fiber |
| `make-event-loop`, `close-event-loop` | One loop per image is natural; more are bookkeeping |

### `cl-stack-executors` (`src/package.lisp`)

| Operation | A, fibers | B, images | C, pthreads |
|---|---|---|---|
| `make-inline-executor` | Works today | | |
| `make-thread-pool`, `thread-pool-*` | Works over the fiber kernel, without parallelism | Not this class: a new executor of images | Works (measured) |
| `executor-submit` with a thunk | Works | **Cannot**: tasks must be named | Works |
| `future-value`, `future-condition`, `wait-all`, `as-completed`, `pmap` | Work once waits park fibers | Work, same condition | Work |
| `future-cancel` | Works | Before start only; a running task ends with `terminate` of the image | Works |
| `call-blocking`, `with-blocking-section` | No meaning with one thread; harmless | | Work |

### Which first-party libraries start a thread

From the sources checked out in this workspace on 2026-12-31 (references to `concurrency-protocol:make-thread`, `bordeaux-threads:make-thread` and `cl-stack-executors:make-thread-pool` outside tests and demos; repositories not checked out here were not searched):

- **At load: none found.** Supporting evidence from the first study: about 80 systems, `event-protocol`, `http-protocol`, `ui-protocol` and `ui-wire` among them, loaded on the wasm VM, where `make-thread` signals.
- **In ordinary use:**
  - `cl-stack-executors`: `make-thread-pool` (that is what it is).
  - `event-backend-libuv`: a thread pool per backend for `submit` (`src/backend.lisp`). Not usable in a browser anyway (CFFI).
  - `http-server-protocol`: the async backend's acceptor and connection threads, the woo backend, the HTTP/2 read-timeout watcher (`src/backend-async/backend.lisp`, `connection.lisp`, `src/backend-woo/backend.lisp`, `src/http2-read-timeout.lisp`). This is what the "service worker answers HTTP from the Lisp worker" route of wasm-pwa.md would have to run without.
  - `mcp-backend-streamable-http` (`src/backend.lisp`), `a2a-protocol` (`src/protocol.lisp`): one thread each for a stream or a call.
  - `ws-protocol` (`src/protocol.lisp`), `ui-wire` (`src/endpoint.lisp`: `wire-serve`'s reader thread per connection; `wire-pump` is the thread-free path), `ui-protocol` (`src/run.lisp`, two places, and the debugger tool and gallery), `ui-backend-webview` (`src/loop.lisp`, `window/window.lisp`), `ui-flutter` (`src/harness.lisp`, `src/launch.lisp`): through `bordeaux-threads`.
- So for a UI app in a worker the thread users that matter are `ui-protocol`'s run loop and `ui-wire`'s `wire-serve`. Both have a stepped, thread-free path today (wasm-pwa.md, section 4), and both would work unchanged over a fiber kernel if they used `concurrency-protocol`.

---

## Browser support, in one place

| Feature | Support | Source |
|---|---|---|
| Dedicated workers, `MessageChannel`, nested workers | Everywhere; measured in Edge 159 | this study |
| `SharedArrayBuffer`, `Atomics.wait` in a worker | Baseline since December 2021, only when cross-origin isolated | MDN, modified 2026-10-28 and 2026-08-31 |
| Wasm threads (shared memory, atomics) | Chrome 74, Firefox 79, Safari 14.1, Node 16.4; phase 4 | webassembly.org features; WebAssembly proposals |
| COEP `credentialless` | Chrome 96, Firefox 119; not Safari, not Firefox for Android | browser-compat-data |
| JSPI | Chrome 137, Firefox 153, Safari 27, Node 26; phase 5 | webassembly.org features; WebAssembly proposals |
| Stack switching | Chrome behind a flag; phase 3 | same |
| SharedWorker | Chrome 5 (Android: 148), Firefox 29, Safari 16 | browser-compat-data |
| Custom headers on GitHub Pages | No | community discussion 13309, latest comment 2026-12-28 |

## Cost and order

In lane sessions (one session is one lane working one item to a merged PR). S under an hour, M one session, L several or team-solve.

| # | Piece | Size | Depends on |
|---|---|---|---|
| 1 | #1478's event-loop contract leaves room for fibers (see below) | part of #1478 | |
| 2 | **Done** (0.5.0). `concurrency-protocol`: a fiber kernel for single-threaded Miser, chosen when the image has no threads ([concurrency-protocol#20](https://github.com/egao1980/concurrency-protocol/issues/20)) | L | the scheduler lives in `concurrency-protocol`; the host drives it with `run-scheduler` |
| 3 | An event backend on the worker's loop ([#1500](https://github.com/egao1980/cl-stack/issues/1500)) | M | miser#80's import table, 2 |
| 4 | `cl-stack-executors`: named tasks and an executor whose workers are images ([cl-stack-executors#10](https://github.com/egao1980/cl-stack-executors/issues/10)) | L | 1, 2 |
| 5 | **Built.** Miser: `make wasm-worker-threads`, the loader's isolation check, its tests ([miser#84](https://github.com/egao1980/miser/issues/84)) | M | none; independent of 1 to 4 |
| 6 | `process-backend-worker` ([process-protocol#75](https://github.com/egao1980/process-protocol/issues/75)) | M | 2, 4 |

What it costs to run: fibers are free in download and need no headers. Each extra image is 66 MiB and 50 ms (23 MiB on the built worker VMs). The VM with threads is 36 KB larger raw (10 KB with brotli) and needs an isolated page; each thread at once adds about 15 MiB of stacks.

## What #1478 should leave room for

The facade's event-loop contract is being sealed now. From this study:

1. **The entry is "deliver one message, run until nothing is runnable, return"**, not "call one function and return its value". A call from the page may end with no answer yet (its fiber is parked on a `fetch`, a timer or another image) and be answered by a later entry. The demo's `ask` / `:resume` exchange is that shape by hand.
2. **Answers are correlated by id, and may arrive out of order.**
3. **The Lisp to JavaScript import table carries messages to other workers too** (post to a port, start a worker, terminate one), not only `fetch`, timers and storage.
4. **`run`, `await` and other blocking calls are legal inside a task and signal outside one**; the contract should say which condition.
5. **The loader checks `crossOriginIsolated` and picks the VM** (stock, or with threads). The contract should not assume which.
6. **Nothing may be assumed shared between images**: no heap, no files until #1480.

## The owner decides

1. **The default.** This note recommends single-threaded images with fibers, parallelism by more images. The alternative is to make the threaded VM the default and require an isolated host everywhere (not GitHub Pages, or GitHub Pages with the service-worker workaround).
2. **Hosting for threaded apps.** If an app needs shared-heap threads: a host that sends headers (Cloudflare Pages, Netlify, the owner's own server), or the service-worker workaround on GitHub Pages with its first-load reload.
3. **Miser upstream.** The `wasm-worker-threads` target and the fibers-across-entries use are natural to propose to `coalton-lang/miser` together with miser#80's worker entry. Nothing was posted.
4. **`bordeaux-threads` users.** Move the UI libraries' thread use to `concurrency-protocol` (so one fiber kernel covers them), or give Miser's `bt` port the same kernel in the fork.
5. **How far to take `process-backend-worker`.** Only `launch` with a promise of the exit, or the blocking `run` / `wait` too (which waits for piece 2).
6. **The 66 MiB per image** decides how many images a page may start; miser#80 has the question of a smaller reservation. It becomes more important with option B.

## Follow-ups filed

| Issue | What |
|---|---|
| [concurrency-protocol#20](https://github.com/egao1980/concurrency-protocol/issues/20) | a fiber kernel for single-threaded Miser; done in 0.5.0 |
| [#1500](https://github.com/egao1980/cl-stack/issues/1500) | an event backend on the worker's own loop |
| [cl-stack-executors#10](https://github.com/egao1980/cl-stack-executors/issues/10) | design: named tasks, an executor of images |
| [miser#84](https://github.com/egao1980/miser/issues/84) | a wasm build target with pthreads; built as `make wasm-worker-threads` |
| [miser#94](https://github.com/egao1980/miser/issues/94) | a thread or call that starts right after loading stays slow; fixed in `ef29d48` |
| [process-protocol#75](https://github.com/egao1980/process-protocol/issues/75) | `process-backend-worker`: what it can honour |
