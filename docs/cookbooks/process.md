# Cookbook: subprocess (`process-protocol`)

**Audience:** people who know Python `subprocess` or Java `ProcessBuilder` and want portable spawn, capture and pipes.

| Piece | Package | OCI |
|-------|---------|-----|
| Protocol (`stack-process`) | [`process-protocol`](https://github.com/egao1980/process-protocol) | **0.2.0** |
| Default backend | [`process-backend-uiop`](https://github.com/egao1980/process-backend-uiop) | **0.1.0** |

Capability brief: [process.md](../capabilities/process.md) (#106). This is **not** RPC. For that see [rpc.md](../capabilities/rpc.md).

```lisp
(cl-repo:load-system "process-backend-uiop" :version "0.1.0")
;; binds *process-backend*; nick stack-process via process-protocol 0.2.0
```

The default pins hold no competing process libraries. UIOP is the only one.

---

## 1. Sync `run` (capture)

```lisp
(use-package :stack-process)

(multiple-value-bind (code out err)
    (run '("uname" "-s"))
  (list code
        (babel:octets-to-string out :encoding :utf-8)
        (babel:octets-to-string err :encoding :utf-8)))
;; ⇒ (0 "Darwin\n" "")
```

| Kwarg | Meaning |
|-------|---------|
| `:input` | A string, octets or a stream, sent to stdin. |
| `:directory` | The working directory (cwd). |
| `:env` | An alist of extra environment variables. |
| `:timeout` | Seconds. When they run out, `process-timeout-error` is signalled. |
| `:discard-stderr` | Drops stderr. |
| `:shell t` | Runs a string command through the shell (**discouraged**; an argv list is preferred). |

On Windows the argv is a list of strings and UIOP does the quoting. Prefer the list form over `:shell t`.

---

## 2. Async `launch` / `wait` / `kill`

```lisp
(let ((h (launch '("sleep" "2"))))
  (alive-p h)          ; ⇒ T
  (wait h :timeout 5)  ; ⇒ 0
  (exit-code h))
```

You can use the streams while the process is alive:

```lisp
(let ((h (launch '("cat") :input :stream :output :stream)))
  (write-line "hi" (stdin h))
  (finish-output (stdin h))
  (close (stdin h))
  (read-line (stdout h))   ; ⇒ "hi"
  (wait h))
```

`kill` and `kill … :force t` map to UIOP's terminate and force-kill.

---

## 3. Errors

| Condition | When |
|-----------|------|
| `process-error` | No backend, or a bad command shape |
| `process-timeout-error` | `:timeout` exceeded on `run` / `wait` |
| `process-signal-error` | An unknown or uncatchable signal |

`set-signal` / `raise-signal` / `valid-signals` work with signals. On Unix these are OS signals. On Windows they are in-process (CRT `:int` `:term` `:break` `:abrt`). Killing a child stays `kill`.

---

## 4. What not to do

- Don’t pull `external-program` / `inferior-shell` into the default pins. Use this protocol.
- Don’t put JSON-RPC framing here. It belongs in [rpc.md](rpc.md) (`rpc-backend-stdio` over this protocol).
- Don’t pass shell strings without `:shell t`. That signals `process-error`.
