# repl-protocol (P2) — a session with a live runtime

**Issues:** [repl-protocol#19](https://github.com/egao1980/repl-protocol/issues/19) · [#20](https://github.com/egao1980/repl-protocol/issues/20) · [#21](https://github.com/egao1980/repl-protocol/issues/21)
**Current (2026-12-06):** `repl-protocol` **0.4.1**, `repl-backend-swank` **0.3.0**, `repl-backend-slynk` **0.3.0**, `repl-backend-python` **0.1.1**, `repl-backend-shell` **0.2.0**, `repl-backend-cdp` **0.1.0**, `repl-backend-powershell` **0.1.0**.  
**Status:** shipped, alpha. The Lisp backends have run under [`lisp-mcp`](../cookbooks/lisp-mcp.md) since November. The four other backends are days old. Demo with a transcript and a recording: [cl-stack-demos `harness/repl`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/repl).

One CLOS API for a session with a running program: eval with state, output, interrupt, debugger, inspector, compiler notes, look-up, trace, threads. Package nick: `stack-repl`.

- It started as the live-image side of `lisp-mcp`, with Swank and Slynk backends.
- Since 0.4.0 the core knows nothing about Lisp. A connection reports its **capabilities**, and a backend implements only what its runtime can do.
- The same calls now drive a Lisp image, CPython, Node.js, a browser page, bash / zsh / sh and PowerShell.

Conventions: [API.md](../API.md). Errors: [conditions.md](conditions.md). Subprocesses: [process.md](process.md).

---

## Systems

| System | Ver | What |
|--------|-----|------|
| [`repl-protocol`](https://github.com/egao1980/repl-protocol) | **0.20.0** | Core: types, generic functions, capabilities, `session-connection`. Depends on alexandria and bordeaux-threads only. |
| `repl-protocol/swank-family` | (same repo) | Shared layer of the two Lisp backends: wire format, socket connection, image spawn. It was part of the core before 0.4.0. |
| `repl-protocol/conformance` | (same repo) | `run-capability-conformance` for any runtime, `run-conformance` for Lisp images. |
| [`repl-backend-swank`](https://github.com/egao1980/repl-backend-swank) | **0.5.0** | A Lisp image over SLIME Swank. |
| [`repl-backend-slynk`](https://github.com/egao1980/repl-backend-slynk) | **0.5.0** | A Lisp image over Sly Slynk, with mrepl channels. |
| [`repl-backend-python`](https://github.com/egao1980/repl-backend-python) | **0.5.0** | CPython 3.9 and newer. |
| [`repl-backend-shell`](https://github.com/egao1980/repl-backend-shell) | **0.4.2** | bash ≥ 4.1, bash 3.2, zsh, POSIX `sh`. |
| [`repl-backend-cdp`](https://github.com/egao1980/repl-backend-cdp) | **0.4.0** | JavaScript in Node.js and in a Chrome / Chromium / Edge page. |
| [`repl-backend-powershell`](https://github.com/egao1980/repl-backend-powershell) | **0.4.0** | PowerShell 7. Windows PowerShell 5.1 without the debugger. |

`repl-spawn` needs a `process-protocol` backend loaded, as in the snippet.

```lisp
(asdf:load-system "repl-backend-python")
(asdf:load-system "process-backend-uiop")
(process-backend-uiop:use-uiop-process-backend)

(defvar *py* (stack-repl:repl-spawn (repl-backend-python:make-python-backend)))

(stack-repl:repl-eval *py* "x = 41")
(stack-repl:repl-eval *py* "x + 1")              ; → #<EVAL-RESULT 42>
(stack-repl:repl-capability-p *py* :step)        ; → true
(stack-repl:repl-disconnect *py* :kill t)
```

---

## Capability model

- `(repl-capabilities conn)` gives a list of keywords. `repl-capability-p conn :step` asks for one. `(known-capabilities)` lists all 43.
- Capabilities belong to a **connection**. Two sessions of one backend can differ: bash 5 and dash, Node and a browser page, PowerShell 7 and 5.1.
- `operation-capability` says which capability a protocol function needs. `capability-operations` goes the other way.
- Every protocol function has a default method that signals `repl-not-supported`. A backend defines methods only for what its runtime can do.
- A runtime without `:break-on-error` returns an error as an aborted `eval-result` with the message as its reason.
- A runtime with it returns a `debugger-state`. Every `debugger-state` offers a restart whose name contains `ABORT`.

| Group | Keywords |
|-------|----------|
| Eval | `:eval` `:output` `:interrupt` `:eval-context` `:namespaces` |
| Load | `:load-unit` `:reload-unit` |
| Redefine | `:compile-string` `:compile-file` `:compiler-notes` `:redefine-function` `:redefine-class-in-place` `:patch-live-frame` |
| Debug | `:break-on-error` `:backtrace` `:frame-locals` `:frame-source` `:eval-in-frame` `:step` |
| Resume | `:restarts` `:restart-arguments` `:restart-frame` `:return-from-frame` |
| Inspect | `:inspect` `:inspect-actions` `:inspect-frame-var` `:inspect-condition` |
| Look-up | `:describe` `:documentation` `:arglist` `:completions` `:apropos` `:find-definitions` `:xref` `:macroexpand` |
| Trace | `:trace-function` `:trace-all` `:trace-values` |
| Runtime | `:threads` `:kill-thread` `:channels` `:image-events` `:save-image` `:close-listener` |

New in 0.19.0 and 0.20.0 (Swank, Slynk), for a host that owns its images:

- **Who starts the process.** `*image-launcher*` is a function of the argv and `:output`, `:directory`, `:env` that starts the image and returns a handle with methods on `process-protocol`'s `process-alive-p`, `process-pid` and `process-kill`. Bind it around `repl-spawn`, for instance to start the image as a unit of a `supervisor-protocol` scope.
- **Nobody else connects.** `(repl-close-listener conn)` closes the port of the image; the open connections go on. Swank and Slynk ask nobody who they are, so do this when the image may do more than its neighbours. Used by the Lisp console of demiurge, whose image acts as a member of a space.

New in 0.18.0:

- **Saving an image (Swank, Slynk).** `(repl-save-image conn "work.image")` writes a spawned SBCL or CCL image to a file, ends its process and gives the command that starts it again: `(repl-spawn backend :command command)`. Definitions, variables and open foreign libraries are kept; threads, sockets and open files are gone. Not on Windows, ECL and ABCL: there `:save-image` is a capability gap with its reason. A refused save signals `repl-save-error`, which says whether the image still runs.
- **Output before a stop (every backend with a debugger).** `debugger-state-output` is what the evaluation wrote before it stopped.
- ABCL: a definition after a comment gets its own line, not the comment's.

New in 0.16.0 and 0.17.0 (Swank, Slynk):

- **Image events (0.17.0).** `(repl-image-events conn)` gives the name of a function in the image, `"REPL-PROTOCOL.IMAGE:NOTIFY"`. Code in any thread there calls it with a kind and data: strings, integers, keywords, `t`, `nil`, lists of those. Every connection that asked gets `:image` with `(kind data)`. Other data is an error in the image.
- **`repl-interrupt conn :request r`** stops the request it names and no other: an id (`repl-timeout-request`), or the thread that waits for it. `nil` when it is not running.
- **Results belong to their connection.** The image keeps the last `*kept-results*` of each one, and drops them when it closes.
- **Large messages.** A request over the wire's 16 MB is refused before it is sent. A reply is cut in the image, with a note of how much is missing.
- **Nothing left behind.** `repl-disconnect conn :kill t` ends the image and deletes its log (`connection-log-file`), also when a start fails half-way.
- **Logs** through `log-protocol`, at debug level: spawn, connect, close and its reason, each request. No source text or values.

Also new in 0.10.0 (Swank, Slynk):

- **`restart-info-interactive-p`**: `t`, `nil` or `:unknown`, whether a restart has its own `:interactive` reader. A plain `repl-invoke-restart` runs it, and it asks with the restart's own prompt (`:read-from-minibuffer`, answered by `wire-prompt-function`). A restart with required arguments and no reader needs `:arguments`.
- **`restart-info-arguments`** is `:some` only for a required parameter or a reader; `&optional` / `&rest` only (Slynk's ABORT) is `:none`.
- **Re-sent levels.** Slynk sends a level again after an ABORT back to it. It keeps its `debugger-state`, so a value given there comes back.

Also new in 0.9.0 (Swank, Slynk):

- **Restarts with arguments.** `(repl-invoke-restart conn i :arguments '("(+ 40 2)") :package "CL-USER")` evaluates the forms in the debugger's thread and calls the restart with their values. No interactive prompt. A failing form opens a deeper level. Needs `:restart-arguments`; other backends signal `repl-not-supported`.
- **`restart-info-arguments`**: `:none`, `:some` or `:unknown`. SBCL reads the lambda list; elsewhere an `:interactive` reader or the CLHS standard restarts decide.
- **Resumed requests.** `repl-restart-frame` and `repl-return-from-frame` return what the interrupted request gives next, like `repl-invoke-restart`. So does frame code (`repl-eval-in-frame`, or `repl-eval` with a debugger's `:thread`) that restarts or returns from a frame.
- **`repl-debugger-states conn`**: every pending level, innermost first.

Also new in 0.4.x:

- **`:readtable`** on `repl-compile-string` (0.15.0, Swank and Slynk): the text of a form that gives the readtable the code is written for, `"(named-readtables:find-readtable :x)"`. It is evaluated in the image, in the package of the call, and used for that compile only. A value that is no readtable is an error in the image. Other runtimes ignore it.
- **`:context`** next to `:package` on every operation that takes one. It is the place names resolve in for one call: a package in Lisp, a module in Python, an execution context in JavaScript, a directory in a shell. `connection-info-language` and `connection-info-context` say what the session is.
- **`repl-trace conn "name"`** / **`repl-untrace`** (or `:all`). Entries come as `:trace` events where the runtime keeps them apart, else in the output.
- **`session-connection`**: a mixin for backend writers. It keeps buffered output, queued events, the listener and the debugger stack.

---

## The measured matrix

Copied from the [demo README](https://github.com/egao1980/cl-stack-demos/blob/main/harness/repl/README.md#the-matrix-of-this-run). Rows are `(known-capabilities)`. Each cell is `repl-capability-p` of a live connection in that run. Nobody typed the cells by hand.

```
capability                  Lisp  Python  Node  page  bash  bash3  zsh  sh   pwsh
--------------------------  ----  ------  ----  ----  ----  -----  ---  ---  ----
Eval
  :eval                     yes    yes    yes   yes   yes    yes   yes  yes  yes
  :output                   yes    yes    yes   yes   yes    yes   yes  yes  yes
  :interrupt                yes    yes    yes   yes   yes    yes   yes   ·   yes
  :eval-context             yes    yes    yes   yes   yes    yes   yes  yes  yes
  :namespaces               yes    yes    yes    ·     ·      ·     ·    ·   yes
Load
  :load-unit                yes    yes    yes   yes   yes    yes   yes  yes  yes
  :reload-unit              yes    yes    yes    ·    yes    yes   yes  yes  yes
Redefine
  :compile-string           yes    yes    yes   yes   yes    yes   yes  yes  yes
  :compile-file             yes    yes    yes   yes   yes    yes   yes  yes  yes
  :compiler-notes           yes    yes    yes   yes   yes    yes   yes  yes  yes
  :redefine-function        yes    yes    yes   yes   yes    yes   yes  yes  yes
  :redefine-class-in-place  yes    yes     ·     ·     ·      ·     ·    ·    ·
  :patch-live-frame         yes     ·     yes    ·     ·      ·     ·    ·    ·
Debug
  :break-on-error           yes    yes    yes   yes    ·      ·     ·    ·   yes
  :backtrace                yes    yes    yes   yes    ·      ·     ·    ·   yes
  :frame-locals             yes    yes    yes   yes    ·      ·     ·    ·   yes
  :frame-source             yes    yes    yes   yes    ·      ·     ·    ·   yes
  :eval-in-frame            yes    yes    yes   yes    ·      ·     ·    ·   yes
  :step                     yes    yes    yes   yes    ·      ·     ·    ·   yes
Resume
  :restarts                 yes     ·      ·     ·     ·      ·     ·    ·    ·
  :restart-frame            yes     ·     yes   yes    ·      ·     ·    ·    ·
  :return-from-frame        yes     ·      ·     ·     ·      ·     ·    ·    ·
Inspect
  :inspect                  yes    yes    yes   yes   yes    yes   yes   ·   yes
  :inspect-actions          yes     ·      ·     ·     ·      ·     ·    ·    ·
  :inspect-frame-var        yes    yes    yes   yes    ·      ·     ·    ·   yes
  :inspect-condition        yes    yes    yes   yes    ·      ·     ·    ·   yes
Look-up
  :describe                 yes    yes    yes   yes   yes    yes   yes  yes  yes
  :documentation            yes    yes     ·     ·    yes    yes    ·    ·   yes
  :arglist                  yes    yes    yes   yes   yes    yes    ·    ·   yes
  :completions              yes    yes    yes   yes   yes    yes   yes   ·   yes
  :apropos                  yes    yes    yes   yes   yes    yes   yes   ·   yes
  :find-definitions         yes    yes    yes   yes   yes    yes   yes   ·   yes
  :xref                     yes     ·      ·     ·     ·      ·     ·    ·    ·
  :macroexpand              yes     ·      ·     ·    yes    yes   yes   ·   yes
Trace
  :trace-function           yes    yes    yes   yes   yes    yes   yes   ·   yes
  :trace-all                 ·     yes     ·     ·    yes    yes   yes  yes  yes
  :trace-values              ·     yes    yes   yes   yes    yes   yes   ·   yes
Runtime
  :threads                  yes    yes    yes   yes   yes    yes   yes   ·   yes
  :kill-thread              yes     ·      ·     ·    yes    yes   yes   ·   yes
  :channels                  ·      ·      ·     ·     ·      ·     ·    ·    ·
of 40                        37     31     30    27    23    23    21   11    32
```

Lisp = SBCL 2.6.11, Python = CPython 3.13.7, Node = Node.js v26.12.1 (live edit on), page = Chrome 158, bash = 5.3.20, bash3 = 3.2.57, zsh = 5.9, sh = dash, pwsh = PowerShell 7.7.0.

Notes on reading it:

- The Lisp column is a **Swank** connection. The run had no Slynk session, so `:channels` is empty in every column. The repl-protocol README says Slynk claims it.
- The run was on one Mac. Other versions can claim other sets: a Node without `--inspector-live-edit` has no `:patch-live-frame`, Windows PowerShell 5.1 has no debugger group.
- The demo run: 67 checks, 0 mismatches, exit status 0. Recording: 313 s, [`recording/repl-demo.mp4`](https://github.com/egao1980/cl-stack-demos/blob/main/harness/repl/recording/repl-demo.mp4). Transcript: [`demo-output.txt`](https://github.com/egao1980/cl-stack-demos/blob/main/harness/repl/demo-output.txt).

---

## How each backend talks to its runtime

| Backend | Wire |
|---------|------|
| swank | The Swank wire over TCP. `repl-spawn` starts `ros +Q run`, loads Swank with ASDF from the cl-repo tree and calls `swank:start-server`. `repl-connect :port` attaches to a running SLIME server. |
| slynk | The same for Slynk, plus the `slynk/mrepl` contrib for channels. Each channel has its own thread, package and `#v` history. |
| python | One helper file, `python/repl_server.py`, standard library only. Lisp and the helper talk over a loopback TCP socket, one JSON object per line. A token guards the socket. `repl-connect :port :token` attaches to a helper you started. |
| shell | One shell process stays alive. Each evaluation's code is written to a file in a private temp directory and sourced at the top level. User output goes to per-call files, and the shell's own stdout carries only the helper's "done" lines. `repl-connect` is refused: a session is always spawned. |
| cdp | The Chrome DevTools Protocol over a websocket. `repl-spawn` starts Node.js with `--inspect`. `repl-connect :url` attaches to any CDP endpoint: a `node --inspect` process or a browser page. `:port` (0.3.0, with `:host`, default `127.0.0.1`) asks `/json/list` for the target; it needs an http-protocol backend. |
| powershell | One helper file, `powershell/repl-server.ps1`, no modules. Loopback TCP, one JSON object per line, a token in the first message. User code runs in its own runspace inside the helper. |

Runtime-specific behaviour (values, output, what stops, limits) is in each backend's README.

---

## Locked decisions

As they stand in the READMEs today.

| Decision | Choice |
|----------|--------|
| **Shape** | CLOS protocol + one backend per wire. The core has no Lisp-image code and depends on alexandria and bordeaux-threads only. |
| **Capabilities** | Keywords per connection. An operation without its capability signals `repl-not-supported`. |
| **The debugger is a value** | `repl-eval` returns an `eval-result` or a `debugger-state`. `repl-invoke-restart` resumes the request and returns its outcome. |
| **ABORT everywhere** | Every `debugger-state` offers a restart whose name contains `ABORT`, also in runtimes with no restarts of their own. |
| **No client-side eval** | The client never evaluates or interns anything the runtime sends. The Swank-family reader is a small parser that refuses `#.`. The other backends read JSON. |
| **Context** | `:context` is one argument with a per-runtime meaning. `:package` stays as the same argument. |
| **Trace** | `:trace` events where the runtime keeps trace entries apart, else the entries are in the output. |
| **Timeouts** | `repl-timeout` with restarts `keep-waiting` and `interrupt`. A caller that unwinds abandons the request. |
| **One evaluation at a time** | Python, shell and PowerShell queue requests from several threads. Lisp requests each claim their own debugger level. |
| **Helpers** | Python and PowerShell helpers are one file with no dependencies beyond the runtime. They listen on loopback and need a token. |
| **Shell output** | Per-call files. Nothing scans user output for markers. |
| **Missing on purpose** | Each backend README lists the capabilities its runtime has no real equivalent for. They stay unclaimed. |

---

## What is tested where

- Every backend's suite runs `repl-protocol/conformance:run-capability-conformance` with phrases in its own language. A claimed capability that does not deliver fails. An operation without its capability must refuse.
- The Lisp backends also run `run-conformance` (restarts, nested levels, channels) against a spawned SBCL.
- All seven repos use the shared test workflow with Linux, macOS and Windows legs. The latest `main` runs were green on 2026-12-06.
- A test whose runtime is not installed is skipped. A green leg covers only the tests that could run on that machine.

What each README states:

| Backend | Tested |
|---------|--------|
| swank, slynk | The shared conformance suite against a spawned SBCL. |
| python | Python 3.9, 3.12, 3.13 and 3.14 on macOS. The README still says Windows is untested. |
| shell | macOS with bash 5.3 and 3.2.57 in one run, zsh 5.9, dash, and `/bin/sh` (bash in POSIX mode). CI runs Linux, macOS and Windows. On Windows the shell is the bash of Git for Windows. |
| cdp | Node 22 and 26, and Chrome on macOS. The browser test runs only when Chrome, Chromium or Edge is found. |
| powershell | PowerShell 7 on macOS, Linux and Windows. Where both `pwsh` and `powershell` exist (Windows), the conformance runs against both. |

---

## Open

| Issue | What |
|-------|------|
| [repl-protocol#19](https://github.com/egao1980/repl-protocol/issues/19) | `&key` on `repl-load-system`, `repl-compile-file` and `repl-restart-frame`, so they can take `:context` and `:timeout`. Every backend must release with it. |
| [repl-backend-shell#11](https://github.com/egao1980/repl-backend-shell/issues/11) | Interrupt the shell's process group with process-protocol 0.13.0 `kill :signal :int` / `:cont` instead of a second `sh` today. |

Also known:

- `lisp-mcp` still exposes only the Lisp backends.
- The shell backend has no debugger.
- `pins/stable.pins` moves to these versions in the same change as this brief. The nightly metapackage run has not yet run with them.
