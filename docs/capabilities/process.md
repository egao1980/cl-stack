# process-protocol (P2) — subprocess

**Issues:** [#106](https://github.com/egao1980/cl-stack/issues/106)  
**Current (2026-12-06):** `process-protocol` **0.4.2**, `process-backend-uiop` **0.3.5**.  
**Status:** brief **locked**. The CLOS protocol and the UIOP backend are **shipped** (OCI protocol **0.3.0** / uiop **0.2.0**). Versions **0.4.0** / **0.3.0** add process groups and tree kill ([process-protocol#9](https://github.com/egao1980/process-protocol/issues/9)). Cookbook: [process.md](../cookbooks/process.md)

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

```lisp
(defclass process-backend () ())
(defvar *process-backend* nil)

(defgeneric backend-run (backend command &key input output error directory env
                          timeout discard-stderr))
;; → (values exit-code stdout-octets stderr-octets)

(defgeneric backend-launch (backend command &key …) → process-handle)
(defgeneric process-wait (handle &key timeout) → exit-code)
(defgeneric process-kill (handle &key force tree))   ; tree: 0.4.0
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
- [ ] Move the users over (cl-stack#882): supervisor-protocol, browser-protocol, http-backend-async, llama-cpp and tui-backend-tty to `add-exit-hook`; cl-stack-micro, cl-stack-code and lisp-mcp to `user-interrupt`.
