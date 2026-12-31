# JFFI, upstream's proposed JavaScript FFI, against the fork's worker VM

**Issue:** [miser#90](https://github.com/egao1980/miser/issues/90). **Status:** evaluation, 2026-12-31. Nothing was merged, and nothing was posted upstream.
**Subject:** [pull request 95](https://github.com/coalton-lang/miser/pull/95) of `coalton-lang/miser`, "JFFI: JavaScript FFI for wasm build", by li-yiyang, at commit `085956a`. It is open, conflicts with upstream's main, and has a review by the maintainer that is not answered yet, so what lands may differ from what was measured here.
**Compared with:** `make wasm-worker` and `miser-sys:host-call` in the fork (`egao1980/miser`, `cl-stack` at `123eb7f`), described in [wasm-pwa.md](wasm-pwa.md) and [js-bridge.md](js-bridge.md).

**Measured** below means run for this note. **Read** means taken from the source and not run.

## Recommendation

**Keep `host-call`.** JFFI is a good general bridge, and it works in a web worker. But the stack's boundary is one string in and one string out, and for that JFFI adds nothing we use: it is not faster where it matters, it carries no octets either, and its way into Lisp cannot resume a parked fiber, which our plan for waiting relies on.

The two can live in one VM. When a version of JFFI is on upstream's main, the fork takes it in beside `host-call` ([miser#91](https://github.com/egao1980/miser/issues/91)) and the question is asked again. What would change the answer: something in the stack that needs references to JavaScript objects, or JavaScript that has to call Lisp *during* a call from Lisp.

## The comparison

| | JFFI (pull request 95) | `host-call` and `miser.call` (fork) |
|---|---|---|
| Lisp calls JavaScript | any function, method, property, constructor, `eval` | functions registered by name |
| JavaScript calls Lisp | any closure, as a JavaScript function, also during a call from Lisp | an exported function by name, never during a call |
| Values | numbers, booleans, strings; everything else is a reference | strings |
| References to JavaScript values | yes, released by a finalizer or by hand | no |
| Promises | `then` with a Lisp closure | an envelope and a later message (`js-bridge-protocol`) |
| Octet vectors | no (an error) | by address, beside the string ([Octets](#4-octets)) |
| World kept between calls | yes: callbacks work after the program's start has returned | yes |
| Unhandled Lisp error | a JavaScript `Error` with the text of the condition | a JavaScript `Error` with the type and the text |
| JavaScript exception | `js-error` with one string | `host-call-error`; the bridge above keeps name and message apart |
| Throw or restart across JavaScript | refused with an error; the VM goes on | cannot arise |
| Fiber parked in one call, resumed in the next | no (read) | yes, tested in the fork |
| Main thread | yes | worker (and Node.js) only |
| Asyncify | only for its web build's files and time slices | not used |
| Persistent files | in the web build, per file, on `close` | [`web-worker-storage`](web-worker-storage.md) |

## Measurements

Headless Edge 159 on the Windows workstation, Emscripten 4.0.20, `-O2`, in a dedicated worker. The same Lisp source ran in four VMs, five rounds in turn. The table has the median over the rounds (each round's figure is itself a median of 25 runs for the sum, 9 for `fib` and the octets, or a mean over 20,000 and 100,000 calls).

| | Fork, `make wasm-worker` | Fork + Asyncify | JFFI, no Asyncify | JFFI, its web build (Asyncify) |
|---|---:|---:|---:|---:|
| `.wasm`, raw | 254,518 | 306,708 | 223,110 | 269,517 |
| `.wasm`, brotli | 100,606 | 115,412 | 90,983 | 104,011 |
| JavaScript glue, raw | 98,952 | 104,097 | 99,183 | 113,469 |
| JavaScript glue, brotli | 23,598 | 24,874 | 23,899 | 27,707 |
| Sum of a 100,000-element list | 34 ms | 57 ms | 53 ms | 101 ms |
| `(fib 24)` | 6.0 ms | 9.8 ms | 5.9 ms | 13.3 ms |
| JavaScript calls Lisp, a short string each way | 11 µs | 18 µs | 3.2 µs | 4.3 µs |
| Lisp calls JavaScript, a short string each way | 3.5 µs | 3.7 µs | 3.4 µs | 4.0 µs |
| 1 MiB of octets by address, either way | 0.3 ms | 0.3 ms | 0.2 to 0.3 ms | 0.3 to 0.4 ms |
| First answer, from the start of loading | 44 ms | 46 ms | 151 ms | 168 ms |
| WebAssembly memory at the first answer | 23 MiB | 23 MiB | 51 MiB | 51 MiB (66 with its default stacks) |

How to read it:

- **The columns to compare for Asyncify are 1 with 2, and 3 with 4.** The fork and the pull request start from different upstream commits, so a difference between them (the list sum, the size) is not JFFI's doing.
- Column 2 is the fork's worker VM linked with `-sASYNCIFY` and `host_call` as the import that may suspend. It is an experiment, not a target.
- Column 3 is not one of the pull request's targets either: its bridge compiled for the browser without its file system, its yield and Asyncify. Column 4 therefore has those three on top of column 3, not Asyncify alone.
- Stacks are 4 MiB in all columns. The pull request's own default is 16 MiB.
- Start and memory compare two ways of packing as well: the fork loads one saved world, the other loads a world and then compiled files. The cause of the difference in memory was not looked for.
- Everything came from a server on the same machine, so there is no network time in the start.

**The bridge itself is small:** 223,110 bytes against 220,640 for the plain `make wasm` of the same commit.

**Asyncify costs a fifth of the `.wasm` (21 % raw in both pairs, 14 to 15 % with brotli) and 1.6 to 2.3 times the running time.** On an interpreter that is already the slow part, that is the main argument against it.

## The seven questions

### 1. A worker, or only the main thread?

**It works in a worker** (measured). The web build started in a dedicated worker, ran the bridge, and wrote and read its persistent directory there. The same script gave the same answers on a page. Nothing had to be changed.

Read: the bridge uses `globalThis`, and the web build is linked for `web,worker`. The one part that needs a document is the loader of `<script type="text/common-lisp">`, which is skipped without one. The DOM module needs a page, naturally, and is a separate file.

### 2. Asyncify

The numbers are above. What matters more: **the bridge does not need it** (measured: every step of the spike below passes in column 3). It is there for two features of the web build: files that are read and written in OPFS while Lisp waits, and an optional time slice for long callbacks on the main thread.

It also changes the interface. While Lisp is suspended, a call from JavaScript returns a promise in place of its value (measured, for both features). A caller that expects a string has to be ready for either.

### 3. The bridge backend on JFFI

**It can be done.** A spike of about ten lines of Lisp, with the published `js-bridge.js` unchanged, passed on both JFFI builds (measured):

| Step | Result |
|---|---|
| A synchronous call | the envelope comes back |
| A function that is missing | the `FunctionMissing` envelope |
| A result that arrives later, and a stream of two | delivered to Lisp as messages, in order |
| JavaScript calls Lisp while Lisp waits for it | works |
| `then` on a promise, with a Lisp closure | works, without `js-bridge.js` |
| A non-local exit out of a callback, across JavaScript | an error; Lisp goes on |

| Gained | Lost |
|---|---|
| Lisp can be called during a call | the rule that this never happens, on which the protocol and the facade are built |
| References and promises without a JavaScript file per backend | the registry: which functions exist, and which are missing, is known by name today |
| 3 µs instead of 11 µs per message | nothing noticeable: a message from the page takes 300 µs |
| Works on the main thread | fibers across messages: next paragraph |

**Fibers** (read, in the fork and in upstream's main): JFFI enters Lisp through the VM's callback path, and the VM refuses to switch stacks inside a callback. So a fiber parked by one message could not be resumed by the next. `miser.call` was built to allow just that ([miser#85](https://github.com/egao1980/miser/issues/85)), and it is the first step in [wasm-threads.md](wasm-threads.md).

### 4. Octets

**JFFI does not carry them** (measured: a byte vector is refused with an error). A `Uint8Array` arrives as a reference; reading it element by element takes 0.9 s per MiB without Asyncify, 1.6 s with it.

**Neither side needs base64, though.** Miser's public `miser-ffi:with-vector-data-pointer` gives the address of an octet vector on WebAssembly too, and JavaScript copies from or to the VM's memory at that address. On both VMs 1 MiB takes about 0.3 ms each way (measured, contents checked). In the fork the memory is `miser.HEAPU8`, which the worker build exports, so [js-bridge-protocol#4](https://github.com/egao1980/js-bridge-protocol/issues/4) needed no change to the VM. It is done since: [js-bridge.md, Octets](js-bridge.md#octets), and the effect on HTTP bodies is in [http-protocol.md](http-protocol.md#in-a-web-worker-http-backend-fetch).

### 5. Its OPFS file system and `web-worker-storage`

| | JFFI's web build | `web-worker-storage` 0.1.1 |
|---|---|---|
| When a file is stored | each file, when it is closed | everything that changed, as one unit, at a flush |
| Call of Lisp meanwhile | suspended (Asyncify); the caller gets a promise | runs to its end; OPFS is written synchronously |
| Reading | names at the start, contents when opened | everything at the start |
| Written during a nested callback | fails with an I/O error (measured) | no such case |
| A crash between two files | can leave one new and one old (read) | the last flush, whole |
| Two tabs | no lock found (read) | the second is refused |
| No OPFS | the directory is read-only (read) | IndexedDB |
| Main thread | yes | worker only |
| Emscripten | replaces operations inside `MEMFS` (read); the review asks for a public interface | public `FS` functions |
| Also | caches the VM's own files by content hash | |

Loading contents on demand is the better idea for a large directory. For what the stack stores, one consistent unit and no Asyncify matter more. No change is proposed to `web-worker-storage`.

The review suggests IDBFS or WasmFS in place of the patched `MEMFS`. Our own finding on those is in [web-worker-storage.md](web-worker-storage.md#what-else-was-looked-at): without pthreads, WasmFS with OPFS needs JSPI.

### 6. Where the two collide

Checked with `git merge-tree`; no merge was made.

| Place | Finding |
|---|---|
| `src/layout.lisp`, primitives | no conflict today: the pull request adds none. The review asks for one, which will then compete with `HOST-CALL` (191) for a number. Upstream's goes first, and worlds are rebuilt |
| `Makefile` | one conflict, the flags for WebAssembly. The targets have different names |
| `src/vm/ffi.c` | one conflict, one line of ours against its hook |
| `src/vm/os_posix.c` | two conflicts in `os_close`: the read lock was rewritten here |
| `src/vm/interp.c` | merges |
| Start-up files | separate: `src/worker/` and `src/wasm/` |

So JFFI itself is a small piece of work. The fork is also 20 commits behind upstream's main, with nine files in conflict, and that refresh is the larger part. **They can coexist**: JFFI stays an option of the build, and `make wasm-worker` stays without it and without Asyncify.

### 7. The review as the bar for anything of ours

Whether the worker build is proposed upstream is still the owner's decision ([wasm-pwa.md](wasm-pwa.md#open-with-the-owner)). The review shows what it would be measured by. The points in our words, and where the worker build, `host-call` and the smaller stacks stand:

| The review asks for | Ours today |
|---|---|
| Constants shared by Lisp and C in `src/layout.lisp` | met |
| A primitive of its own, no agreed string | met (`HOST-CALL`) |
| No short global package nicknames | met: one function in `miser-sys` |
| Loading changes no readtable | met |
| No application library in the VM | met: the bridge and the browser backends are separate repositories |
| Documented Emscripten interfaces only | met as far as read: `--js-library`, `--post-js`, `FS`, exported heap |
| Tests in the existing CI job | met: `make test-wasm-worker` |
| The cost in size and time | **partly**: the worker build's `.wasm` is 5 KB smaller than the fork's plain `make wasm` (254,518 against 259,766 bytes); the figures on upstream's main are missing |
| The file layout explained | **partly**: the manual says files are in memory, not where the world is put |
| The dependency on the callback table noted | does not apply |
| House style | **not audited** |
| Documentation a person wrote and stands behind | **not met**: ours was written by an agent |
| Logical commits | **partly**: four clean commits, but on the fork's base; they need upstream's main, without the fork's other changes |

Before the review, the maintainer also asked what the use is, being reluctant to maintain WebAssembly support without a good case. The two published pages would be ours.

## How it was run

The pull request's code was built and run only in a container with no network, and its browser build in a headless browser with a temporary profile, served from this machine; the browser requested nothing from any other host. The base world came from upstream's commit `4882b89`, on which the pull request is based, because the container has no Lisp to build one. Its own Node.js test file passes. Its browser test was not run, since it needs Playwright, which was not there. The spike and the benchmark were deleted: the code under test is not ours to publish.

Not tried: Firefox, Safari, wasm64, JFFI with a stripped world, and any of this on upstream's main.
