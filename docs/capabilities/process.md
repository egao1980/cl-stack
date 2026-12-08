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
