# cl-stack-cli: the facade for command-line programs

**Issues:** [#1469](https://github.com/egao1980/cl-stack/issues/1469)
**Status:** **published**. [`egao1980/cl-stack-cli`](https://github.com/egao1980/cl-stack-cli) OCI **0.1.0**. Demo: [cl-stack-demos `harness/cli-facade/`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/cli-facade).

A command-line application depends on `cl-stack-cli` and gets the protocols a terminal program needs, each with a backend that works on its Lisp. It is the counterpart of [`cl-stack-http`](http-protocol.md) (HTTP clients) and `cl-stack-unicode` ([text-unicode.md](text-unicode.md)).

The rule behind it: library systems depend on protocols only, and the application chooses the backends. Without a facade every program names each backend itself, or meets an unset `*…-backend*` variable (`process-protocol`: "`*process-backend*` is nil — load process-backend-uiop") or a warning (`http-protocol:system-proxy-unavailable`). A facade is an explicit backend chooser: naming backends is its purpose.

Conventions: [API.md](../API.md).

---

## What it names

| Concern | Protocol | Backend | Notes |
|---|---|---|---|
| Child processes, signals, exit hooks, Ctrl-C | [`process-protocol`](process.md) 0.20.0 | `process-backend-uiop` 0.10.0 | one backend for every Lisp, with its own code for SBCL (Unix and Windows), Miser and ABCL |
| Environment variables | `process-protocol`: `environment-variable`, its `setf`, `unset-environment-variable`, `environment` | none | the per-Lisp code is in the protocol (SBCL, CCL, ECL, ABCL, Miser). There is no separate environment protocol |
| Logging | [`log-protocol`](logging.md) 0.4.1 | its own `stream-log-backend`, on standard error | no third-party logger |
| Configuration | [`cl-stack-config`](config.md) 0.3.2 | `toml-backend-tomlet` (named by cl-stack-config) | file < `.env` < environment < explicit |
| Arguments, subcommands, help, completions | [`cli-protocol`](cli.md) 0.9.0 | `cli-backend-clingon` 0.6.0 | POSIX, PowerShell and CMD styles |
| Paths and filesystems | [`cl-stack-pathlib`](pathlib.md) 0.30.1 | its local filesystem | |

The same set on every Lisp and OS, so the `.asd` is a plain `:depends-on` list with no feature expressions. A better backend for one platform would be chosen there, as `cl-stack-unicode` does.

No backend the facade names depends back on it; a test walks the closure.

## Decisions (for review)

| Decision | Choice | Reason |
|---|---|---|
| **Shape** | One system, plain `:depends-on`, a small package of glue | As `cl-stack-http`. `process-backend-uiop` and `cli-backend-clingon` already set their protocol's variable when they load |
| **Default log backend** | log-protocol's stream backend on `*error-output*` | A terminal program needs lines on standard error. `log-backend-log4cl` and `log-backend-vom` bring a third-party logger and stay opt-in |
| **Default log level** | `:warn` (`*default-log-level*`) | Standard error is read by the person at the terminal |
| **Where the level comes from** | `--log-level` (the option `log-level-option` makes), then the option's environment variable, then the default | cli-protocol options carry `:env`, so one option covers both |
| **Arguments backend** | clingon | cli-protocol's default: subcommands, option kinds, completions. `cli-backend-adopt` is opt-in |
| **`command-protocol`** | not in | Declared commands as data, for palettes and agents. `cli-protocol` reads `argv` |
| **`terminal-protocol`, `tui-protocol`** | not in | A terminal emulator and a TUI toolkit: an application that draws adds `tui-backend-tty` |
| **HTTP** | not in | An application that needs it adds `cl-stack-http` |
| **Unicode** | not in | `cl-stack-unicode` |
| **Entry point** | `run-app` returns the exit code, `main` leaves the process with it | The mapping can be tested in-process |
| **Exit codes** | 0; a `cli-exit`'s own; 2 for a wrong command line; 130 after Ctrl-C; otherwise `condition-exit-code` (1 by default) | Shell conventions; an application adds methods for its own conditions |
| **Standard streams and their encoding** | not touched | No public call exists yet: [process-protocol#72](https://github.com/egao1980/process-protocol/issues/72). No private per-Lisp code in a facade. On ABCL `*error-output*` is the process's standard output, so log lines and messages go there until then |

## Glue

All of it uses exported symbols of the protocols.

```lisp
(cl-stack-cli:main command &key argv styles log-level)     ; run-app, then exit with its code
(cl-stack-cli:run-app command &key argv styles log-level)  ; → exit code
(cl-stack-cli:condition-exit-code condition)               ; generic; default 1, usage errors 2
(cl-stack-cli:log-level-option &key env name)              ; --log-level LEVEL for the root command
(cl-stack-cli:setup-logging &key level)                    ; backend + level by hand
(cl-stack-cli:parse-log-level name)                        ; "debug" → :DEBUG
(cl-stack-cli:ensure-backends)                             ; fill what is unset; → (backends)
(cl-stack-cli:backends)                                    ; (:process … :arguments … :logging …)
cl-stack-cli:*default-log-level*                           ; :WARN
```

```lisp
(defun toplevel ()
  (cl-stack-cli:main
   (stack-cli:make-command
    :name "tiny" :version "1.0.0"
    :options (list (cl-stack-cli:log-level-option :env "TINY_LOG_LEVEL"))
    :subcommands (list …))))
```

| What happened | Exit code | Standard error |
|---|---|---|
| the handler returned | 0 | |
| `--help`, `--version`, any `cli-exit` | the `cli-exit`'s code | its message, when the code is not 0 |
| `cli-parse-error`, `cli-usage-error` | 2 | `name: message`, then a hint to `--help` |
| `process-protocol:user-interrupt` (Ctrl-C) | 130 | `name: interrupted` |
| any other `error` | `condition-exit-code` | `name: message` |

### Conditions

```text
unknown-log-level (cli-protocol:cli-usage-error)   ; :name; USE-VALUE takes a level
```

## Gaps found, filed on their owners

- [cl-stack-config#19](https://github.com/egao1980/cl-stack-config/issues/19): on Windows a string path with a drive letter is looked up as `D:D:/…`.
- [cl-stack-config#20](https://github.com/egao1980/cl-stack-config/issues/20): the environment layer reads the environment by itself on SBCL only; it should use `process-protocol:environment`.
- [cl-stack-config#21](https://github.com/egao1980/cl-stack-config/issues/21): no configuration without a file.
- [cli-protocol#47](https://github.com/egao1980/cli-protocol/issues/47): Ctrl-C, the exit code as a value, `condition-exit-code` and the `name: message` line belong in `cli-protocol:main`. When they are there the facade keeps only what crosses protocols.
- [process-protocol#72](https://github.com/egao1980/process-protocol/issues/72): reading and setting the encoding of the standard streams.

## Tests

- The dependency closure holds a protocol and a backend for each concern, nothing opt-in, and nothing in it depends on the facade.
- `run-app` in the image: exit codes, messages, the log level.
- A tiny application started as a real process in a fresh image of the same Lisp: every backend variable set, nothing on standard error, arguments, a config file with an environment override, a log line, a child process, exit codes; on Unix SIGINT gives 130.
- CI: SBCL on Linux, macOS and Windows; CCL; ABCL.

## Non-goals

- A second API over the protocols: applications call `stack-cli`, `stack-log`, `stack-config`, `stack-process` and `stack-pathlib` directly.
- Packaging an executable: [#1465](https://github.com/egao1980/cl-stack/issues/1465). A packaged console application is a `cl-stack-cli` application.
