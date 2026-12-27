# cl-stack-webview: system webview natives, a thin CFFI layer, the helper executable

**Issue:** [cl-stack#1074](https://github.com/egao1980/cl-stack/issues/1074) (slice U1 of [ui](ui.md))
**Repo:** [egao1980/cl-stack-webview](https://github.com/egao1980/cl-stack-webview)
**Serves:** `ui-backend-webview` (the U1 backend of ui-protocol 0.3.0). Apps do not call this binding.
**Status:** contract, 2026-12-24. The Rove tests in the repo's `tests/` and the C header `c/cl_stack_webview.h` are the sealed part; this file says what they mean.

A native window with the platform's web engine in it, for a Lisp image: create it on a URL, run its loop, dispatch thunks onto its thread from any thread, change title and size, navigate, capture the page as PNG, destroy it. Plus a small executable that opens such a window in its own process.

```text
ui-backend-webview
   │ :in-process                         │ :helper (process-protocol)
cl-stack-webview (Lisp, CFFI)        cl-stack-webview-helper (executable)
   │ c/cl_stack_webview.h: clsw_*        │ same shim
libcl-stack-webview  =  webview/webview 0.12.0 (MIT) + the shim in c/
   │
WebView2 (Windows) · WebKitGTK (Linux) · WKWebView (macOS)
```

## What is built, and from what

Nothing prebuilt from a third party is downloaded or run. Everything is compiled from pinned sources by `scripts/build-webview.ps1` (Windows) and `scripts/build-webview.sh` (Linux, macOS), which verify each SHA-256 before use and stop on a mismatch.

| Input | Where from | Version | Size (bytes) | SHA-256 |
|-------|-----------|---------|--------------|---------|
| webview/webview source | `https://github.com/webview/webview/archive/refs/tags/0.12.0.tar.gz` (tag `0.12.0`, commit `3ab4b5d722438fc8a13e6ca830c5e2372d19a01d`) | 0.12.0 | 165487 | `e2c8d0bed3fcd13e624074448b7d3b1d0b0d03546a15839f17ee0013f2cba1db` |
| WebView2 SDK (Windows only) | `https://api.nuget.org/v3-flatcontainer/microsoft.web.webview2/1.0.4402.50/microsoft.web.webview2.1.0.4402.50.nupkg` (Microsoft's NuGet package `Microsoft.Web.WebView2`) | 1.0.4402.50 | 9837338 | `ce932a5fc2e49a050839434eec3d31f8ff0b7cb8e2ffcc79cb541b256f4b1f2b` |

- From the WebView2 package only two things are used: `build/native/include/WebView2.h` (and `WebView2EnvironmentOptions.h`) and the static loader `build/native/<arch>/WebView2LoaderStatic.lib`, which is linked into the library. No `WebView2Loader.dll` is shipped. A `.nupkg` is a zip: it is fetched with `Invoke-WebRequest` and expanded; no `nuget.exe`.
- webview/webview is compiled with `WEBVIEW_STATIC`, `WEBVIEW_MSWEBVIEW2_BUILTIN_IMPL=0` and `WEBVIEW_MSWEBVIEW2_EXPLICIT_LINK=0`: Microsoft's loader, not webview's own reimplementation of it.
- The first-party shim (`c/`) adds what webview's C API lacks: runtime detection with an explicit directory, terminate from any thread (webview's `webview_terminate` is `PostQuitMessage` on Windows, which only works on the UI thread), and PNG capture.
- The Windows toolchain is MSVC (found with `vswhere`), x64, static CRT (`/MT`), so the overlay needs no VC redistributable.
- The WebView2 **runtime** (Evergreen) is not shipped and not installed by anything here. It is part of Windows 11 and of current Windows 10. Whether an app bundle ships the bootstrapper is U3's question.
- `README.md` and `NOTICE` in the repo repeat the table and carry the licenses: webview/webview MIT; the WebView2 SDK under Microsoft's license in the package (`LICENSE.txt`, BSD-style, redistribution of the loader allowed).

**Outputs**, in `lib/<os>-<arch>/` in a checkout and `native/` in an installed overlay:

| File | Windows | Linux | macOS |
|------|---------|-------|-------|
| the library | `cl-stack-webview.dll` | `libcl-stack-webview.so` | `libcl-stack-webview.dylib` |
| the helper | `cl-stack-webview-helper.exe` | `cl-stack-webview-helper` | `cl-stack-webview-helper` |

The library exports only the `clsw_*` functions of the header (Unix: `-fvisibility=hidden`). `webview_bind`, `webview_eval`, `webview_init` and `webview_return` are not exported and not bound: the transport is HTTP ([ui.md, "Webview transport"](ui.md#proposed-decisions-this-brief-for-review)).

## Versioning

As cl-stack-zstd: the system version is the webview/webview version plus a package revision, `0.12.0.N`, starting at `0.12.0.1`. `(library-version)` is the first three parts.

## Loading

`(asdf:load-system "cl-stack-webview")` is all a consumer does. The `.asd` has an asdf-native component `(:native-library "cl-stack-webview" :env "CL_STACK_WEBVIEW_NATIVE")`; the library is opened by absolute path at ASDF load. Search order (asdf-native's): `$CL_STACK_WEBVIEW_NATIVE`, `<system>/native/`, `<system>/lib/<os>-<arch>/`.

Owner rule, verbatim: **"A missing native library or runtime is an error at load that names the platform and what is missing."**

- **Library missing:** load signals `webview-library-missing` (platform, file name, the paths searched). Restarts: `use-value` (a pathname to load instead), `continue` (finish loading without it; every later call signals).
- **Runtime missing:** right after the library, load calls `(check-runtime)`, which signals `webview-runtime-missing` (platform, runtime name, directory). Restarts: `use-value` (a runtime directory, or NIL), `continue` (finish loading; `make-webview` will signal again).
- On Linux and macOS the web engine is a link-time dependency of the library, so its absence shows as the library failing to open: that is signalled as `webview-runtime-missing` naming the engine (`WebKitGTK`), not as a bare loader error.
- The same two steps are exported (`load-natives`, `check-runtime`) so tests and demos can exercise them. Consumers never call them.

**Exercising the missing-runtime path on a machine that has the runtime.** `*runtime-directory*` is NIL (the platform's discovery: the Evergreen runtime) or a directory holding a fixed-version engine. Its initial value is the environment variable `CL_STACK_WEBVIEW_RUNTIME`. Point either at an empty directory and the runtime is missing: `runtime-version`, `check-runtime`, `make-webview` and the load itself signal, and the helper exits with code 3. (Microsoft's loader also honours `WEBVIEW2_BROWSER_EXECUTABLE_FOLDER`, but it falls back to the installed runtime when that folder holds none, so it cannot be used for this; measured in the contract spike.)

## Lisp API

Package `cl-stack-webview`. Dependencies: `cffi`, `bordeaux-threads`, `float-features`, and `asdf-native` at defsystem time. No dependency on ui-protocol, process-protocol or image-protocol.

### Natives and versions

| Function | Returns |
|----------|---------|
| `(platform)` | the os-arch pair, as asdf-native's: `"windows-amd64"`, `"linux-amd64"`, `"linux-arm64"`, `"darwin-arm64"`, `"darwin-amd64"` |
| `(native-library-path)` | the absolute pathname of the library that was loaded, or NIL after `continue` |
| `(load-natives &key directory)` | loads the library and returns its pathname. With DIRECTORY only that directory is searched. This is the load-time step |
| `(bound-foreign-functions)` | the C names the binding binds, a list of strings. Every one is a `clsw_*` function of the header |
| `(library-version)` | `"0.12.0"`, from the library |
| `(runtime-name)` | `"Microsoft Edge WebView2 Runtime"`, `"WebKitGTK"`, `"WKWebView"` |
| `(runtime-version &key (directory *runtime-directory*))` | the engine's version string (`"159.0.4402.78"`); opens no window |
| `(check-runtime)` | `(runtime-version)` with the extra restart `continue` (returns NIL). This is the load-time step |
| `*runtime-directory*` | see above |
| `(webview-features)` | a list of keywords. `:capture` when `webview-capture` works on this platform |

### Windows

| Function | Thread | Does |
|----------|--------|------|
| `(make-webview &key url title (width 640) (height 480) debug)` → `webview` | becomes the UI thread | creates the window, sets title and size (logical pixels), starts loading URL when given. DEBUG enables the engine's developer tools |
| `(webview-run webview)` → T | UI | runs the toolkit loop until `webview-terminate` or until the user closes the window |
| `(webview-terminate webview)` → T, or NIL when destroyed | any | makes `webview-run` return. Before `webview-run`, it makes the next one return at once |
| `(webview-dispatch webview thunk)` → T | any | queues THUNK (a function of no arguments) for the UI thread. This is the backend's `backend-wake` and `backend-call` |
| `(webview-set-title webview title)` → T | UI | |
| `(webview-set-size webview width height &key (hint :none))` → T | UI | HINT is `:none`, `:min`, `:max` or `:fixed` |
| `(webview-navigate webview url)` → T | UI | starts loading; does not wait for the page |
| `(webview-capture webview &key (timeout 10))` → octets | UI | the page as PNG, a `(simple-array (unsigned-byte 8) (*))`. The backend makes an image-protocol image of it for `backend-capture` |
| `(webview-destroy webview)` → NIL | UI | closes the window and frees it. Idempotent |
| `(webview-alive-p webview)` | any | true until `webview-destroy` |
| `(webview-ui-thread-p webview)` | any | true on the thread that made it |
| `(with-webview (var &rest make-webview-args) &body body)` | | `make-webview`, BODY, `webview-destroy` on any exit |

Rules:

1. **The UI thread** is the thread that called `make-webview`. `webview-run`, `-set-title`, `-set-size`, `-navigate`, `-capture` and `-destroy` on another thread signal `webview-wrong-thread`. On macOS the UI thread must be the initial thread (ui.md, "Threading and the loop"); the binding does not hop for the caller. **On Linux (0.12.0.3) one thread makes every webview of the process:** WebKitGTK belongs to the thread that first used it for the life of the process, and aborts the process elsewhere, also after the first window or its thread is gone. The first `make-webview` that finds a display claims its thread; on another thread `make-webview` signals `webview-wrong-thread` with operation `:create` and webview NIL, before any call of GTK or WebKit. Windows one after the other on that thread work.
2. **Dispatch order.** Thunks dispatched from one thread run in the order they were dispatched, each once, on the UI thread, inside `webview-run`. Thunks still queued at `webview-destroy` are dropped.
3. **No thunk runs inside `webview-capture`.** A capture runs the toolkit loop while it waits. Thunks that come up meanwhile are held back and run after the capture has returned, order kept. So a backend's `ui-run-step` is never re-entered by a capture.
4. **Errors in thunks.** A thunk runs inside a `continue` restart ("return from the dispatched thunk"). A handler bound around `webview-run` sees the condition, since thunks run in its dynamic extent. A thunk must not unwind out of `webview-run` any other way: the frames between are C++.
5. **Float traps.** The binding masks `:invalid :divide-by-zero :overflow :inexact` (float-features) around creation, the loop, capture, destroy and every thunk. A thunk therefore runs with traps masked: `(/ 1.0 0.0)` is infinity there. This is the binding's own job; it does not need ui-protocol's `with-toolkit-float-traps`, and the backend's use of that macro around it is harmless.
6. **After `webview-run` returns** the webview is still alive: destroy it. A webview runs its loop once.
7. **After `webview-destroy`** every operation signals `webview-destroyed`, except `webview-destroy` (NIL), `webview-terminate` (NIL), `webview-alive-p` and `webview-ui-thread-p`.
8. **No C varargs** (ui.md): the header declares no variadic function and `tests/natives-test.lisp` checks each bound prototype against it.
9. Strings cross the FFI as UTF-8.

### Helper

| Function | Returns |
|----------|---------|
| `(helper-executable)` | the absolute pathname of the helper, beside the library. `webview-library-missing` when it is not there |
| `(helper-command url &key title width height token-field token-stdin debug)` | the argument list to launch it, program first: `("…/cl-stack-webview-helper.exe" "--url" URL "--title" … "--width" … "--height" … "--token-field" … "--token-stdin" "--debug")`, options in that order, absent ones left out. There is no token argument |

## Conditions and restarts

All are `webview-error` (an `error`).

| Condition | Readers | Signalled by | Restarts |
|-----------|---------|--------------|----------|
| `webview-library-missing` | `webview-error-platform`, `webview-error-library` (file name), `webview-error-searched` (pathnames) | load, `load-natives`, `helper-executable` | `use-value` (a pathname to load), `continue` (go on without it; returns NIL). `helper-executable` offers none |
| `webview-runtime-missing` | `webview-error-platform`, `webview-error-runtime`, `webview-error-directory` | load, `check-runtime`, `runtime-version`, `make-webview` | `use-value` (another runtime directory; NIL is the installed runtime; the call is retried); `check-runtime` and load also `continue` (NIL) |
| `webview-call-error` | `webview-error-operation` (a keyword), `webview-error-code` (the `CLSW_ERROR_` integer), `webview-error-message` | any native call that fails; a capture that times out or is cancelled by termination | none |
| `webview-wrong-thread` | `webview-error-operation`, `webview-error-webview` (NIL for `:create`) | the UI-thread-only operations; on Linux `make-webview` on another thread than the first one | none |
| `webview-destroyed` | `webview-error-operation`, `webview-error-webview` | operations on a destroyed webview | none |
| `webview-unsupported` | `webview-error-operation`, `webview-error-platform` | `webview-capture` where `:capture` is not a feature | none |

Operation keywords: `:create :run :terminate :dispatch :set-title :set-size :navigate :capture :destroy`. Both missing-conditions' reports name the platform and what is missing.

## The C ABI

`c/cl_stack_webview.h` in the repo is the specification: fifteen `clsw_*` functions, the error codes, the size hints and the feature bits. `CLSW_ABI_VERSION` is 1. The Lisp layer binds those functions and no others.

## The helper executable

For the backend's `:helper` mode ([ui.md, webview backend rule 5](ui.md#webview-backend-rules-u1)): a window in its own process, so the image's threads are untouched. The backend starts it with process-protocol, with pipes on its standard streams.

```text
cl-stack-webview-helper --url URL [--title TITLE] [--width N] [--height N]
                        [--token-field NAME] [--token-stdin] [--debug]
cl-stack-webview-helper --version
```

**Arguments**
- `--url` is required: `http`, host `127.0.0.1`, `localhost` or `[::1]`, any port and path. Anything else is refused: another scheme, another host, a host that only starts like loopback, userinfo (`user@`).
- `--title` (default empty), `--width`, `--height` (positive integers, logical pixels; default 640 x 480).
- `--debug` enables the engine's developer tools.
- `--version` prints `(library-version)` and a newline, exits 0, opens nothing.
- Any other option is a usage error. In particular there is no `--token`.

**The token**
- It never comes in the arguments. It comes from the environment variable `CL_STACK_WEBVIEW_TOKEN`, or, with `--token-stdin`, as the first line of standard input (with `--token-stdin` the variable is ignored).
- It must be 32 to 512 characters of `[A-Za-z0-9_-]`, which is middleware-token-gate's rule. No token is allowed: the URL is then loaded as given.
- It reaches the page as a query field, the way `token-gate-url` builds a bootstrap URL: `NAME=TOKEN` is appended to the URL's query (`?` or `&`, before any fragment). NAME is `--token-field`, default `token-gate` (1 to 64 characters of `[A-Za-z0-9_.-]`). The gate swaps it for a cookie and redirects; the helper does nothing else with it.
- The helper removes `CL_STACK_WEBVIEW_TOKEN` from its own environment after reading it, and never prints a token, in messages or replies.

**The runtime directory** comes from `CL_STACK_WEBVIEW_RUNTIME` (unset or empty: the installed runtime).

**Standard output** (UTF-8 lines ending in LF, flushed line by line)
- `ready <library-version> <runtime-version>` once, when the window exists and loading has started.
- One reply per command line: `ok <command>` with any result after it, or `error <command> <message>`.
- `closed` when the user closed the window; the helper then exits 0.

**Standard input** (after the token line, when there is one): one command per line, the word and its argument separated by one space. LF or CRLF.

| Command | Reply | Does |
|---------|-------|------|
| `title <text>` | `ok title` | sets the window title (the rest of the line) |
| `size <width> <height>` | `ok size` | sets the window size |
| `capture <absolute file>` | `ok capture <bytes>` | writes the page as a PNG file; the backend picks a temporary file and reads it |
| `close` | `ok close` | closes the window; the helper exits 0 |
| anything else | `error <word> unknown command` | nothing; the helper goes on |

End of file on standard input closes the window and ends the helper with code 0.

**Exit codes:** 0 normal end (standard input closed, `close`, the user closed the window, `--version`); 2 usage error (bad or missing arguments, a refused URL, a malformed token or field, `--token-stdin` with nothing to read); 3 the web engine is missing (standard error names the engine and the platform); 4 the window could not be created. Codes 2 and 3 are decided before any window opens, with nothing on standard output and a message on standard error.

**It binds no function into the page**, evaluates no script, and has no command that could.

## Tests

Rove, `cl-repo test --system cl-stack-webview`. 32 tests in five files (0.12.0.3).

| File | Tests | Needs a window |
|------|-------|----------------|
| `natives-test` | the library is loaded at ASDF load from the overlay; platform; versions (library `0.12.0`, system `0.12.0.N`, runtime); no variadic prototype is bound, only `clsw_*`, nothing that binds or evaluates; features; the helper is beside the library; `helper-command` | no |
| `conditions-test` | types and reports; `webview-library-missing` with `use-value` and `continue`; `*runtime-directory*` default; `webview-runtime-missing` from `runtime-version` and `check-runtime` with `use-value` and `continue` (Windows) | no |
| `window-test` | smoke (create on a `data:` URL, dispatch from another thread, title, size, navigate, capture a PNG of plausible size, terminate, then every operation after destroy); 120 thunks from three threads keep per-thread order; no thunk runs inside a capture; a thunk's error and `continue`, float traps masked; UI-thread-only operations; `make-webview` with a missing runtime opens no window and offers `use-value` | yes |
| `helper-test` | `--version`; thirteen refused argument lists, a malformed token, an empty `--token-stdin` (exit 2, nothing on stdout, no token in the message); missing runtime (exit 3, Windows); the helper loads a loopback URL with the token from the environment added to the query, answers `title`, `size`, `capture`, an unknown command, and exits 0 when stdin closes; token on stdin into a named field, `close` | the last two |

- **Opt-in:** tests that open a window run only when `CL_STACK_WEBVIEW_WINDOW_TESTS` is set (not empty, not `0`); otherwise they `skip` with that reason. Every window a test opens is destroyed by the test, also on failure, and a watchdog thread terminates a loop that does not end.
- Tests that need Windows `skip` elsewhere with the reason.
- The test system depends on process-protocol with process-backend-uiop (the helper) and http-server-protocol with the Hunchentoot backend (the loopback page), bordeaux-threads, usocket (a free port), cffi, Rove 0.15.1 and rove-fixtures 0.1.2.

## Scope per platform (U1)

| | Windows amd64 | Linux amd64, arm64 | macOS arm64 |
|---|---|---|---|
| Engine | WebView2 | WebKitGTK 4.1 (GTK 3) | WKWebView |
| Library, helper, load, versions, conditions | in U1, verified by the verdict on the Windows workstation | in U1: `build-webview.sh`, CI build and the tests without a window | in U1: the same |
| Window tests | in U1 (the verdict sets the opt-in variable) | opt-in; run by hand under Xvfb on amd64, not in CI yet | follow-up: they need the initial thread, which the test runner does not have |
| `webview-capture` | in U1 | since 0.12.0.3 (`webkit_web_view_get_snapshot`); the time limit also holds when the page never paints | follow-up issue (`takeSnapshotWithConfiguration:`); until then `:capture` is not a feature and the call signals `webview-unsupported` |
| Missing-runtime tests | in U1 | skipped: the engine is a link-time dependency | skipped: the engine is part of the OS |
| Overlay published | in U1 | in U1 if the CI build is green; else a follow-up issue, named in the PR | the same; darwin amd64 is a follow-up |

A platform that cannot be finished in U1 is filed as an issue on the repo and ranked; it is not left silently unbuilt.

## Decisions made by the contract

| # | Decision | Why |
|---|----------|-----|
| 1 | The Lisp layer binds only the shim (`clsw_*`), never `webview_*` | One header is the whole ABI; the library can hide webview's bind and eval; the varargs check has one file to read |
| 2 | Microsoft's static loader, not webview's built-in one | The lane's rule: headers and loader come from the official SDK. Static, so no loader DLL in the overlay |
| 3 | The runtime directory is explicit (`*runtime-directory*`, `CL_STACK_WEBVIEW_RUNTIME`) | `WEBVIEW2_BROWSER_EXECUTABLE_FOLDER` falls back to the installed runtime, so it cannot show a missing one |
| 4 | The binding masks float traps itself (float-features) | No ui-protocol dependency in a native binding; every consumer gets it |
| 5 | `webview-capture` is UI-thread-only, blocks, and holds dispatched thunks back | `backend-capture` is synchronous on the UI thread; a nested loop must not re-enter the run engine |
| 6 | `webview-terminate` hops to the UI thread inside the shim | webview 0.12.0's terminate is `PostQuitMessage`, per thread on Windows |
| 7 | The helper gets the token by environment or stdin and adds it as the token gate's query field | "Never in argv" (rule 5); it is how rpc-backend-htmx's one-time URL works, so the helper needs no cookie or header API |
| 8 | `capture` in the helper writes a file | No binary data and no base64 on the pipes |
| 9 | The helper refuses every non-loopback URL | It is a view of a local run; a remote page in a chromeless window is a phishing surface |
| 10 | `helper-command` builds the argument list | The backend does not repeat option names; there is no place to put a token |
| 11 | The test system uses process-protocol and http-server-protocol | Own stack first; no private process or HTTP code in tests |

## Follow-ups (file when U1 lands)

- Capture on macOS; window tests on macOS (initial thread); darwin amd64 overlay.
- The user data folder: webview 0.12.0 puts WebView2's profile in `%APPDATA%\<exe name>`, shared by every run of the same executable. A per-run or caller-given folder (`WEBVIEW2_USER_DATA_FOLDER`, or an environment option in the shim) should be decided with the backend's token-gate cookie in mind.
- A notification when the page has loaded, if the backend's probes need one (they talk HTTP, so probably not).
