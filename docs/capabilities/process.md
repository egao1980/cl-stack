# process-protocol (P2) — subprocess

**Issues:** [#106](https://github.com/egao1980/cl-stack/issues/106)  
**Current (2026-12-21):** `process-protocol` **0.13.0**, `process-backend-uiop` **0.5.0**.  
**Status:** brief **locked**. The CLOS protocol and the UIOP backend are **shipped** (OCI protocol **0.13.0** / uiop **0.5.0**). Versions **0.4.0** / **0.3.0** add process groups and tree kill ([process-protocol#9](https://github.com/egao1980/process-protocol/issues/9)); **0.13.0** / **0.5.0** add explicit child signals ([process-protocol#14](https://github.com/egao1980/process-protocol/issues/14)). Cookbook: [process.md](../cookbooks/process.md)

A portable way to spawn a process, talk to it through pipes, wait for it and kill it. Python has `subprocess`, Java has `ProcessBuilder`, and UIOP has `run-program`. This protocol gives apps one interface. Backends wrap UIOP (the default) or implementation-private escapes.

**RPC** is a **separate** capability: see [rpc.md](rpc.md). A process may be an RPC *transport*, but process-protocol does not define request/response framing.

Conventions: [API.md](../API.md).

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Shape** | CLOS protocol plus backends | Matches the stack and allows an async backend later |
| **Default (A)** | **UIOP** `launch-program` / `run-program` | Portable and already everywhere |
| **Watchlist (B)** | SBCL `sb-ext:run-program` / Windows CreateProcess details | Only if UIOP gaps hurt |
| **DX** | `run` (sync capture) and `launch` (async handle) | Python `run` vs `Popen` |
| **I/O** | Octet streams plus optional UTF-8 string helpers | No silent external-format footguns |
| **Windows** | Required | UIOP path. The argv quoting is documented. |
| **Process tree** (0.4.0) | Opt-in `:process-group t` and `kill :tree t`. On Unix this is a process group (`killpg`). On Windows it is `taskkill /T /F`. | The default behaviour is unchanged. A shell's grandchildren die with it. |
| **Windows tree** | `taskkill /T`, not a job object | UIOP / SBCL cannot create the child suspended, and a job assigned later races the first grandchildren. There is no CFFI native. A backend may switch later without an API change. |
| **Not here** | JSON-RPC / sexp-RPC / gRPC | These belong to rpc-protocol |
| **Exit hooks** (0.8.0) | One process-protocol list run by one native entry per Lisp. Newest first; `eql` duplicates ignored; an error in a hook is reported and the rest still run. | Same order and error rules everywhere. CCL and ABCL hang on a failing native hook, and ECL skips symbols. |
| **User interrupt** (0.8.0) | `user-interrupt` is a `deftype` over the native class, plus `user-interrupt-supported-p`. The `continue` restart resumes. | Existing `handler-case` code keeps working. SBCL and CCL need a handler to get there, and ABCL a SIGINT handler. |
| **Unsupported Lisp** | `add-exit-hook` signals `process-error`; the `-supported-p` predicates say NIL | Never a silent no-op (cl-stack#882) |
| **Command lines** (0.12.0) | One pure `parse-command-line` turns a command string into the argv list `run` / `launch` take. Two grammars: `:posix` (shell words, no expansion) and `:windows` (MSVC CRT rules), plus `command-line-words` with each word's span and quoted flag. No file probes: the CreateProcess program search is cl-stack-pathlib's `resolve-command-line`, which depends on process-protocol. | Callers split strings on spaces themselves and break on `C:/Program Files/…` (lisp-mcp#129). The string → argv step belongs next to the argv API, once. |
| **Explicit child signals** (0.13.0) | `kill :signal` sends a chosen signal (name or number via `signal-number`), takes precedence over `:force`, and never falls back to termination. `process-send-signal` is a separate generic with a default `process-not-supported` method. `:tree t` targets the process group, with `process-group-error` and a `continue` restart for a handle launched without one. | `kill` only sent TERM or KILL, so a REPL shell backend had to send SIGINT and SIGCONT through a second `sh -c 'kill -INT -PGID'` (process-protocol#14). A separate generic keeps older backends that ignore extra `process-kill` keywords from turning an explicit signal into a termination. |

```lisp
(defclass process-backend () ())
(defvar *process-backend* nil)

(defgeneric backend-run (backend command &key input output error directory env
                          timeout discard-stderr))
;; → (values exit-code stdout-octets stderr-octets)

(defgeneric backend-launch (backend command &key …) → process-handle)
(defgeneric process-wait (handle &key timeout) → exit-code)
(defgeneric process-kill (handle &key force tree))   ; tree: 0.4.0
(defgeneric process-send-signal (handle signum &key tree &allow-other-keys)) ; 0.13.0 → T
(defgeneric process-alive-p (handle))
(defgeneric process-stdin (handle))
(defgeneric process-stdout (handle))
(defgeneric process-stderr (handle))
(defgeneric process-pid (handle))                   ; 0.4.0 → OS pid or NIL
(defgeneric backend-supports-p (backend capability)) ; 0.4.0 → :process-group, :pid

(defun run (command &rest keys)
  (apply #'backend-run *process-backend* command keys))
(defun launch (command &rest keys)
  (apply #'backend-launch *process-backend* command keys))
```

`command` is a list of strings (preferred) or a single string. A string runs through the shell, which needs the opt-in `:shell t` and is discouraged.

### Process trees (0.4.0)

- `launch` / `run` with `:process-group t` start the child so that a tree kill reaches its descendants.
  - On Unix the child leads a new process group. SBCL already does this when stdin is not inherited. `:input :interactive` is refused.
  - The default `nil` keeps the 0.3 behaviour.
  - A backend or platform that cannot honour the option signals **`process-group-error`** (a `process-error`). It does not launch a lone child.
- `kill h :tree t` kills the whole tree.
  - On Unix it calls `killpg` (SIGTERM, or SIGKILL with `:force`). This also works after the shell has exited. Descendants that left the group (`setsid`, pty) are not reached.
  - On Windows it runs `taskkill /T /F /PID`. Parent pids are walked at kill time, so orphans are missed.
  - A handle without a group signals `process-group-error` with a **`continue`** restart, which kills the direct child only.
- `run … :process-group t :timeout n`: leaving `run` early (timeout, unwind) kills the whole tree.
- `pid` / `process-pid` return the OS pid of the direct child, or `nil` if it is unknown. On Unix with `:process-group t` this is also the group id.
- `supports-p cap` / `backend-supports-p` answer for `:process-group` and `:pid`. An unknown capability gives `nil`. The UIOP backend supports `:pid` always, and `:process-group` on SBCL and Windows.
- Consumers: the agent-tools `:process` executor (timeouts, `job_kill`). See [agent-tools-shell.md](agent-tools-shell.md).

### Exit hooks and user interrupt (0.8.0)

[process-protocol#23](https://github.com/egao1980/process-protocol/issues/23), part of [cl-stack#882](https://github.com/egao1980/cl-stack/issues/882). Today's users push onto `sb-ext:*exit-hooks*` under `#+sbcl` and do nothing elsewhere: supervisor-protocol, browser-protocol, http-backend-async, llama-cpp, tui-backend-tty. cl-stack-micro, cl-stack-code and lisp-mcp catch Ctrl-C with `sb-sys:interactive-interrupt` or a private `deftype`.

```lisp
(add-exit-hook hook)       ; → hook. HOOK: function or symbol, called with no arguments
(remove-exit-hook hook)    ; → T if it was registered, else NIL
(exit-hooks)               ; → fresh list, in run order (newest first)
(exit-hooks-supported-p)   ; → T on SBCL, CCL, ECL, ABCL

(deftype user-interrupt () …)   ; the condition type Ctrl-C (SIGINT) signals
(user-interrupt-supported-p)    ; → T on SBCL, CCL, ECL, ABCL

;; example
(add-exit-hook 'shutdown-io-groups)
(handler-case (serve)
  (user-interrupt () (stop-server)))
```

**Exit hooks**

- Run at a normal exit: `uiop:quit` and the Lisp's own exit (`sb-ext:exit`, `ccl:quit`, `ext:quit`) with any code. They do not run on an abort exit (`sb-ext:exit :abort t`, `kill -9`, a crash). On ABCL they run at any JVM shutdown, SIGTERM too.
- Each hook runs once, newest first (like `atexit`). Adding a hook that is already there (`eql`) does nothing and keeps its place. A removed hook does not run.
- A hook that signals a `serious-condition` gets one line on `*error-output*`. The other hooks still run and the exit code stays the same. A hook never lands in the debugger, so exit never hangs. (CCL and ABCL hang today when a native hook errors.)
- Anything that is not a function or a non-NIL symbol is a `type-error`. On a Lisp with no support, `add-exit-hook` signals `process-error`; it never does nothing silently.
- Order relative to hooks other code put on the native lists directly is not specified.
- Hooks run in the exiting thread. On ABCL they run in a JVM shutdown thread.

**User interrupt**

- `handler-case` / `handler-bind` on `user-interrupt` see Ctrl-C (SIGINT) in the main thread.
- While it is signalled, a **`continue`** restart is there, and invoking it resumes the interrupted code. cl-stack-micro and cl-stack-code rely on this.
- If no handler takes it, the Lisp does what it did before: SBCL, CCL and ECL enter the debugger (in batch mode they exit), and ABCL exits with status 130.
- Windows: the type is defined. The tests skip there, since SIGINT is not an OS signal on Windows.
- `set-signal :int` replaces this. Back to normal only with a reload or a restart of the image.

**Per Lisp** (checked in live images 2026-12-16: SBCL 2.6.11, CCL 1.14, ECL 26.5.5, ABCL 1.9.3)

| Lisp | Native exit hooks | Native Ctrl-C | Work for the backend |
|------|-------------------|---------------|----------------------|
| SBCL | `sb-ext:*exit-hooks*`: list order, an error is a warning | `sb-sys:interactive-interrupt` is signalled *before* any restart exists. A `continue` found then belongs to someone else, e.g. `--load`'s. | Own SIGINT handler (`sb-sys:enable-interrupt`): signal it on `sb-thread:main-thread` inside a `continue` restart, then `invoke-debugger` |
| CCL | `ccl:*lisp-cleanup-functions*` (external): list order. An error enters the debugger at exit and hangs. | `ccl:interrupt-signal-condition` is never signalled; SIGINT goes straight to the break loop. | `ccl:*break-hook*` (external, called inside the break's `continue` restart): signal the condition, chain any previous hook |
| ECL | `si:*exit-hooks*` (external in SI): list order, errors dropped silently. **Symbols are skipped**: only function objects run. | `ext:interactive-interrupt`, signalled with `continue`. Works as is. | Push a function object |
| ABCL | No variable. `Runtime.addShutdownHook`: each hook is its own thread, all run at once, and an error lands in the debugger. | None: the JVM exits on SIGINT. | One shutdown hook that runs the list. A `sun.misc.Signal` INT handler that runs `threads:interrupt-thread` on the main (`interpreter`) thread. It must clear the Java interrupt flag (`Thread.interrupted`) before it signals, or the handler's file I/O fails with `ClosedByInterruptException`. ABCL 1.9.3 `subtypep` gets a `deftype` that names a class wrong (`NIL T`), so expand to `(or <class>)`. |

Internals used: `si:*exit-hooks*` (ECL has no exported name), the JVM classes above. Everything else is exported by its Lisp.

**Tests** (`tests/exit-test.lisp`): the registry runs in-process. Running at exit and Ctrl-C run in a child Lisp of the same implementation, started without init files, that loads process-protocol from the checkout. A child that cannot be found is a `skip` with the reason.

### Command lines (0.12.0)

[process-protocol#37](https://github.com/egao1980/process-protocol/issues/37). Callers that take a command as one string (lisp-mcp `repl-spawn`, launchers, config files) split it on spaces. An unquoted `C:/Program Files/Git/bin/sh.exe x` then runs `C:/Program`.

process-protocol owns the **grammar** only: it never touches the filesystem. The Windows CreateProcess search for an unquoted program path with spaces needs file probes and PATHEXT, which [cl-stack-pathlib](pathlib.md) already has (`file-p`, `which`), and pathlib depends on process-protocol, so the search is pathlib's `resolve-command-line` (pathlib.md, "Command lines"). process-protocol exports the word spans it needs.

```lisp
(parse-command-line string &key syntax)  ; → list of strings
(command-line-words string &key syntax)  ; → list of command-line-word, in order

(defclass command-line-word () ())       ; readers below
(command-line-word-text w)      ; the argument, as parse-command-line returns it
(command-line-word-start w)     ; index in STRING of the word's first character (an opening quote included)
(command-line-word-end w)       ; index after its last character (a closing quote included; an open quote: (length string))
(command-line-word-quoted-p w)  ; true when the word's text holds a quoting or escaping character of SYNTAX

(define-condition command-line-syntax-error (process-error)
  ((string   :reader command-line-syntax-error-string)     ; the whole input
   (position :reader command-line-syntax-error-position))) ; index of the opening quote

;; examples
(parse-command-line "ros +Q run --")                        ; → ("ros" "+Q" "run" "--")
(parse-command-line "\"C:/Program Files/Git/bin/sh.exe\" x") ; → ("C:/Program Files/Git/bin/sh.exe" "x")
```

Pure. `parse-command-line` is `(mapcar #'command-line-word-text (command-line-words …))` and signals the same conditions. Returns a fresh list of fresh strings; a blank string gives NIL. Not a shell: no expansion of `$`, `~`, globs; `| ; > &` are ordinary characters. A non-string STRING, or a SYNTAX other than `:posix` / `:windows`, is a `type-error`.

**`:syntax :posix`** (default when `(windows-p)` is false)

- Space, tab, newline and return separate words. Quoted and unquoted parts next to each other make one word (`a'b c'd` → `ab cd`). An empty quoted part is an empty argument (`''`, `""`).
- `'…'`: everything literal, backslashes too.
- `"…"`: `\` escapes `"` `\` `$` `` ` `` and newline; before any other character the backslash stays.
- Outside quotes `\` escapes the next character; backslash-newline is removed; a trailing lone `\` stays.
- An unterminated `'` or `"` signals `command-line-syntax-error` with the string and the opening quote's index (also the `command` slot of `process-error` holds the string).

**`:syntax :windows`** (default when `(windows-p)`): the MSVC CRT / `CommandLineToArgvW` rules, applied to every word (argv[0] included).

- Only space and tab separate words.
- 2n backslashes then `"` → n backslashes, and the quote toggles quoting. 2n+1 backslashes then `"` → n backslashes and a literal `"`. Backslashes before anything else are literal (`C:\x\` stays).
- Inside quotes `""` is a literal `"`, and quoting goes on.
- The end of the string closes an open quote: never an error. `'` is an ordinary character.

**Quoted words**: `:posix` counts `'`, `"` and `\`; `:windows` counts `"` only (a backslash not before a quote is a literal path character, so `C:\Program` is unquoted).

**Tests** (`tests/command-line-test.lisp`): both grammars and the word spans on every platform.

### Explicit child signals (0.13.0)

[process-protocol#14](https://github.com/egao1980/process-protocol/issues/14). `kill` only sent TERM or KILL (`:force`). A REPL shell backend that needs SIGINT (and SIGCONT) for the session's process group did it through a second `sh -c 'kill -INT -PGID; kill -CONT -PGID'`.

```lisp
(kill handle :signal :int)             ; → T, the direct child
(kill handle :signal :cont :tree t)    ; → T, the process group
(kill handle :signal 15)               ; explicit signal numbers too

(define-condition process-not-supported (process-error) ())  ; unsupported delivery
(defgeneric process-send-signal (handle signum &key tree &allow-other-keys)) ; → T
```

`kill` accepts an explicit `:signal`: the names and numbers `signal-number` understands (an unknown name signals `process-signal-error` with its `use-value` restart). It takes precedence over `:force` and never falls back to termination: the signal is delivered once through `process-send-signal`. Omitting `:signal` keeps the existing `process-kill` behaviour unchanged.

- `process-send-signal` is the separate backend operation, taking a numeric signal as `signal-number` returns. Its default method signals `process-not-supported`, a `process-error`. Backends implement it apart from `process-kill`, so an older backend that ignores extra keywords to `process-kill` never treats an explicit signal as a termination request.
- `:tree t` targets the process group created by `:process-group t`. A handle launched without a group signals `process-group-error` with a `continue` restart that sends the same signal to the direct child only.
- UIOP backend (0.5.0): Unix SBCL, ECL and CCL deliver the signal to the direct child with `kill(2)`; SBCL with `:tree t` sends to the group with `killpg(2)`, also after the leader exited, using the same group-lifetime check as tree kill. Signaling a child already reaped does nothing and returns T. Windows: UIOP / SBCL cannot yet launch a child in a new console process group, so delivery signals `process-not-supported`; targeted Ctrl+Break as `:signal :break :tree t` waits for that group. Ctrl+C cannot be targeted.
- Tests (`process-protocol/tests/tree-test.lisp`: numeric and named signals, force precedence, restart reuse, zero kills on unsupported delivery; `process-backend-uiop/tests/signal-test.lisp`: direct delivery, ignored signal stays alive, grandchild isolation, group delivery live and after leader exit, missing-group continue, signal after reap, Windows unsupported).

### Targeted Ctrl+Break on Windows (process-backend-uiop#45)

Contract, not built yet. [process-backend-uiop#45](https://github.com/egao1980/process-backend-uiop/issues/45).

```lisp
(let ((h (launch '("waitfor" "/t" "60" "Never") :process-group t)))
  (kill h :signal :break :tree t)   ; → T, Ctrl+Break to the child's console process group
  (wait h))                         ; → 3221225786 (#xC000013A), the default handler's exit code
```

Locked decisions, UIOP backend, SBCL on Windows:

- `:process-group t` starts the child as leader of a new console process group and of a job object. The API gets no new option or capability. As on Unix, Ctrl+C typed at the parent's console no longer reaches such a child.
- `kill :signal :break :tree t` is `GenerateConsoleCtrlEvent(CTRL_BREAK_EVENT, pid)`. It returns T once the event is sent, `:force` changes nothing, and it never falls back to termination: a program that handles Ctrl+Break goes on.
- Any other signal, or `:break` without `:tree t`, signals `process-not-supported` and sends nothing. Windows can target a group only, and Ctrl+C cannot be targeted.
- A handle launched without `:process-group t` signals `process-group-error`. Its `continue` restart asks for the direct child only, which is `process-not-supported` here.
- Once the child was reaped nothing is sent and the answer is T: its pid may name another group.
- When Windows refuses the event (the parent has no console), `process-signal-error` with the `continue` restart, as for a refused signal on Unix.
- UIOP and `sb-ext:run-program` cannot pass creation flags. The backend starts these children itself with `CreateProcessW` through `sb-alien`: `CREATE_NEW_PROCESS_GROUP`, `CREATE_SUSPENDED`, `CREATE_UNICODE_ENVIRONMENT` and `EXTENDED_STARTUPINFO_PRESENT`.
  - The job is assigned while the child is suspended, then the child is resumed. No grandchild can start outside the job.
  - `PROC_THREAD_ATTRIBUTE_HANDLE_LIST` names the three stdio handles, so the child inherits nothing else.
  - Pipes, `:env`, `:directory`, `:inherit`, `cmd.exe` and batch command lines behave as they do for a child without a group.
  - A program that cannot be started is a `process-error`; no process, pipe or job is left behind.
- Children without `:process-group t`, and other Lisps on Windows, keep the UIOP path.

Tests: `process-backend-uiop/tests/ctrl-break-test.lisp`. The exit codes were measured on Windows Server (GitHub `windows-latest`) with SBCL 2.6.7: `waitfor`, `cmd /c waitfor` and `sleep` end with 3221225786, `ping` goes on.

### Own environment list, inherited stdio (0.15.0)

[process-protocol#47](https://github.com/egao1980/process-protocol/issues/47), [#15](https://github.com/egao1980/process-protocol/issues/15).

```lisp
(environment)                         ; → ("PATH=/usr/bin:…" "HOME=…" …), fresh list
(run cmd :env (cons "TOKEN=x" (environment)) :env-mode :replace)  ; exactly this list
(run '("vi" "notes.txt") :input :inherit :output :inherit :error-output :inherit)
(supports-p :inherit-stdio)           ; T where the backend passes the parent's fds through
```

- `environment`: this process's `NAME=VALUE` strings, the `:base` that `merge-environment` takes. SBCL `sb-ext:posix-environ`, CCL the C `environ`, ECL `ext:environ`, ABCL `System.getenv()`, Miser `miser-sys:environment`; elsewhere `environment-unsupported-error` (operation `:read`, no name).
- `:inherit` for `:input` / `:output` / `:error-output` (`run`, `launch`): the child gets this process's own stream, a terminal stays a terminal; nothing is captured (`nil` for that stream). Only with `backend-supports-p :inherit-stdio`; `normalize-capture` refuses `:inherit`, so an older backend fails instead of capturing. Backend half: process-backend-uiop#62.
- Exit hooks are safe from several threads (a concurrency-protocol lock, #26). process-protocol now depends on `uiop` and `concurrency-protocol`.

### Explicit runtime, core and home (0.16.0)

[process-protocol#50](https://github.com/egao1980/process-protocol/issues/50). In a saved SBCL executable runtime and core are the image file: `fresh-image-command` and `lisp-home` give NIL.

```lisp
(use-lisp-runtime :runtime #p"/opt/sbcl/bin/sbcl" :core #p"/opt/sbcl/lib/sbcl/sbcl.core"
                  :home "/opt/sbcl/lib/sbcl")   ; → T
(lisp-runtime)       ; → (:runtime #p"…" :core #p"…" :home #p"/opt/sbcl/lib/sbcl/")
(use-lisp-runtime)   ; no keys: back to discovery
```

- Process-wide; each call replaces all three. Values: NIL, a physical pathname or a native namestring, absolute, not wild; else `process-error`, nothing changes. Existence checked at use.
- `fresh-image-command` / `lisp-home` take no arguments and read these. An explicit part replaces the discovered one; a missing explicit file gives NIL, no fallback. SBCL without an explicit home: beside the effective core, then the runtime.
- Per Lisp: SBCL runtime + core; CCL kernel + heap image; ECL executable (core ignored); ABCL `java` + ABCL jar.
- `sb-ext:*runtime-pathname*`, `*core-pathname*`, `SBCL_HOME`, `CLASSPATH`, module providers untouched; a contrib provider stays with the caller (cl-repository#577).

### A pid with no handle; keyword check (0.18.0)

[process-protocol#62](https://github.com/egao1980/process-protocol/issues/62), [#63](https://github.com/egao1980/process-protocol/issues/63). Demo: cl-stack-demos `harness/process-pid/`.

```lisp
(pid-alive-p pid)          ; → T while a process has PID (another user's too)
(signal-pid pid :term)     ; → T sent, NIL no such process
(launch '("cat") :stdin :stream)   ; process-error: unknown keyword :STDIN
```

- `signal-pid pid signal`: `signal` as `signal-number`. Refused → `process-signal-error`; bad pid → `type-error`. Unix kill(2); Windows SBCL `:term` / `:kill` → TerminateProcess (exit code 1), others `process-not-supported`; ABCL JVM `ProcessHandle`, `:term` / `:kill` only.
- `pid-alive-p`: an unreaped child counts as alive. ECL / Miser give no errno: another user's process reads as NIL there.
- `run` / `launch` refuse keywords outside their documented options (was: ignored).

---

## Non-goals

- Job control / ptys as wave-1
- Container runtimes
- Embedding an RPC codec

---

## Implementation tasks

- [x] Brief lock: this doc (#106)
- [x] `process-protocol` + `process-backend-uiop` + Rove
- [x] Cookbook: [cookbooks/process.md](../cookbooks/process.md)
- [x] OCI publish: `process-protocol` **0.2.0** / `process-backend-uiop` **0.1.0**
- [x] P1 `signal`: `set-signal` / `get-signal` / `raise-signal` / `valid-signals`. On Unix these are OS signals. On Windows they are in-process (no `enable-interrupt`).
- [ ] Process trees: `:process-group` / `kill :tree` / `process-pid` / `supports-p` ([process-protocol#9](https://github.com/egao1980/process-protocol/issues/9)). Protocol **0.4.0** ([#10](https://github.com/egao1980/process-protocol/pull/10)) comes first, then uiop **0.3.0** ([#12](https://github.com/egao1980/process-backend-uiop/pull/12)).
- [ ] Exit hooks + `user-interrupt` on SBCL, CCL, ECL and ABCL ([process-protocol#23](https://github.com/egao1980/process-protocol/issues/23)). The contract is `tests/exit-test.lisp`.
- [ ] `parse-command-line` + `command-line-words` + `command-line-syntax-error` ([process-protocol#37](https://github.com/egao1980/process-protocol/issues/37)). The contract is `tests/command-line-test.lisp`. Then pathlib's `resolve-command-line`, then lisp-mcp `repl-spawn` ([lisp-mcp#129](https://github.com/egao1980/lisp-mcp/issues/129)).
- [x] Explicit child signals: `kill :signal`, `process-send-signal` and `process-not-supported` ([process-protocol#14](https://github.com/egao1980/process-protocol/issues/14)) — protocol **0.13.0** ([#41](https://github.com/egao1980/process-protocol/pull/41)), then UIOP **0.5.0** ([process-backend-uiop#44](https://github.com/egao1980/process-backend-uiop/pull/44)).
- [ ] Move the users over (cl-stack#882): supervisor-protocol, browser-protocol, http-backend-async, llama-cpp and tui-backend-tty to `add-exit-hook`; cl-stack-micro, cl-stack-code and lisp-mcp to `user-interrupt`.
