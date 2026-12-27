# cli-protocol (P2)

**Issues:** [#103](https://github.com/egao1980/cl-stack/issues/103)  
**Status:** the brief is **locked**. It is a CLOS protocol with backends, and **Windows / PowerShell option styles are required**.

`cli-protocol` gives command-line tools one API: define commands and options, parse `argv`, run handlers, print help and version. There are several parser backends, and the cookbooks teach the protocol. **Windows is a primary target.** It is not enough to be “POSIX argv only, works if you pass `--flags`.”

Conventions: [API.md](../API.md). Gap row: [STDLIB-GAP.md](../STDLIB-GAP.md) (CLI → protocol + pin). Platform: [overlays.md](../overlays.md) (Windows primary).

---

## Prior art (shape targets)

| Ecosystem | Library | What we steal |
|-----------|---------|---------------|
| **Python** | [`argparse`](https://docs.python.org/3/library/argparse.html) / Click | Typed options and arguments, help, exit codes. From Click: subcommands |
| **Java** | [picocli](https://picocli.info/) | Subcommands and types. Also picocli’s case-insensitive, Windows-like modes |
| **PowerShell** | [Command-line syntax](https://learn.microsoft.com/en-us/powershell/scripting/developer/cmdlet/strongly-encouraged-development-guidelines) | **Single-dash long names** (`-Verbose`, `-Count 3`), switches, case-insensitive matching |
| **Windows CMD** | Classic utilities (`ipconfig /all`) | **Slash** options such as `/Help` and `/Out:file`. Many Windows users still type these |
| **Go** | Cobra | Subcommand trees (the same mental model as clingon) |

Upstream **clingon and adopt use POSIX prefixes** (`-s`, `--long`). The stack rule is that the **protocol owns dialect normalization**, so the backends stay stock. Do **not** wait for clingon to grow `/flags`.

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Shape** | **CLOS protocol + backends** | #103 was upgraded from pin-only |
| **DX target** | A click/picocli **subcommand tree** with argparse-grade option kinds | Tools grow `serve` / `migrate` / `version` |
| **Default backend (A)** | **[clingon](https://github.com/dnaeon/clingon)** | Subcommands, option kinds, env init, man pages and completions (Unix), and `parse-command-line` for the REPL |
| **Alternate (B)** | **[adopt](https://github.com/sjl/adopt)** | A small argparse escape hatch |
| **Windows primary** | **Required** | The same bar as http-server and event: `windows-latest` CI and idiomatic Windows argv |
| **Option dialects** | The protocol accepts **POSIX ∪ PowerShell ∪ CMD** (see below) | Backends stay POSIX. The protocol normalizes argv **before** `backend-parse` |
| **Default dialect policy** | `:auto`. On Windows it enables all three. On Unix it enables POSIX, plus PowerShell single-dash long names for consistency | CMD `/` stays on by default on Windows only, because on Unix it is ambiguous with paths |
| **Case folding** | Option names match **case-insensitively** on Windows and case-sensitively on Unix (POSIX) | It is a PowerShell habit, and Unix scripts rely on case |
| **Help text** | Usage lists the spellings that are **relevant to the platform** | Windows help shows `-Name` / `/Name` / `--name`. Unix help shows `-n` / `--name` |
| **Completions** | Wave-1: clingon bash/zsh on Unix. A **PowerShell completer is a follow-on** | Don’t block the MVP. Document it as #121+ |
| **Selection DX** | ASDF + `*cli-backend*` | `cli-backend-clingon` is the default |
| **Argv source** | An explicit list **or** `uiop:command-line-arguments` | Fixture tests cover all dialects. Binaries use UIOP (fine on SBCL Windows) |
| **Exit** | Conditions map to exit codes | Parse error → 2; handler error → 1; success → 0 |
| **Config / logging** | Compose with `cl-stack-config` and `log-protocol` | Out of the CLI protocol |

This **supersedes** “Windows = pure Lisp only.” Pure Lisp is necessary but **not sufficient**. Dialect support is part of Done-when.

---

## Option dialects (normative)

In the protocol, the canonical identity of an option is its **long name** (a string, kebab-case or as defined) plus an optional **short** character. These wire spellings are accepted:

### POSIX (always)

| Wire | Maps to |
|------|---------|
| `-v` | short `v` |
| `--verbose` | long `verbose` |
| `--count=3` / `--count 3` | long `count` + value |
| `--` | end-of-options |

### PowerShell-style (Windows default; Unix optional)

| Wire | Maps to |
|------|---------|
| `-Verbose` / `-verbose` | long `verbose` (case-folded on Windows) |
| `-Count 3` / `-Count:3` | long `count` + value |
| `-Flag` / `-Flag:$true` / `-Flag:$false` | flag/boolean |
| Single-dash **multi-char** token | treated as a long name, **not** as clustered shorts |

Clustered shorts (`-xyz` = `-x -y -z`) remain POSIX-only. A token matching `-[A-Za-z][A-Za-z0-9_-]+` is **long**, never a cluster.

### CMD slash-style (Windows default; off on Unix unless `:styles` includes `:cmd`)

| Wire | Maps to |
|------|---------|
| `/v` | short `v` if defined, else long |
| `/Verbose` / `/verbose` | long `verbose` |
| `/Count:3` / `/Count 3` | long `count` + value |

### Normalization

```lisp
(defun normalize-argv (argv &key (styles :auto))
  "→ argv in POSIX form for the backend. STYLES = :auto | list of :posix :powershell :cmd")
```

`parse`, `run` and `main` call `normalize-argv` first. There is an escape hatch for strict GNU-only tools: `:styles '(:posix)`.

---

## Bakeoff scorecard (#103)

Scores run from **1** to **5** against cl-stack needs. The **Windows dialect** column scores the stock library without the protocol normalizer.

| Criterion | clingon | adopt | unix-opts |
|-----------|---------|-------|-----------|
| Subcommands / nesting | **5** | **2** | **1** |
| Option kinds | **5** | **3** | **3** |
| Help / man / completions | **5** | **4** | **2** |
| **Windows / PowerShell / CMD dialects** | **2**† | **2**† | **1** |
| Pure Lisp (runs on Windows) | **5** | **5** | **5** |
| Extensibility (CLOS) | **5** | **4** | **2** |
| Docs / liveliness | **5** | **4** | **3** |
| **Wave role** | **Default (A)** | **Alternate (B)** | reject |

† Raised to **5** for the **stack** by the protocol's `normalize-argv` and dual help. Clingon is not forked for this.

**Verdict:** clingon is the default and adopt is second. The **protocol owns the Windows, PowerShell and CMD wire formats**.

---

## Repo layout (locked)

| Layer | Repo / system |
|-------|----------------|
| Protocol + dialect normalizer + tests | `egao1980/cli-protocol` (nick `stack-cli`) |
| Default backend A | `cli-backend-clingon` |
| Alternate backend B | `cli-backend-adopt` |

**Third-party imports:** `clingon` and `adopt` (with their dependencies) come through `cl-stack-systems`.

---

## Protocol surface

The package nickname is `stack-cli` (system `cli-protocol`).

### Value types

```lisp
(defclass cli-backend () ())
(defvar *cli-backend* nil)
(defvar *cli-option-styles* :auto
  ":auto | (:posix) | (:posix :powershell) | (:posix :powershell :cmd) | …")
```

### Generics / DX

```lisp
(defgeneric backend-native-option (backend option)
  (:documentation "Native option for a finished CLI-OPTION (key, long name, help filled in)."))
(defgeneric backend-native-command (backend command)
  (:documentation "Native command for a finished CLI-COMMAND."))
(deftype option-kind ()
  '(member :string :integer :boolean :choice :enum :list
           :flag :boolean/true :boolean/false :counter))

(defun normalize-argv (argv &key (styles *cli-option-styles*))
  "Dialect → POSIX tokens for backends.")

(defgeneric parse (command argv &key styles)
  (:documentation "Normalize then backend-parse → (values options free-args subcommand-path)."))

(defgeneric run (command &key argv styles))
(defun main (command &key (argv (uiop:command-line-arguments))
                       (styles *cli-option-styles*))
  "Binary entry + exit codes.")

(defgeneric format-usage (command &key stream styles)
  (:documentation "Help listing spellings for STYLES / platform."))
```

### Conditions

```lisp
cli-error
├── cli-parse-error          ; :cause = the backend condition
│   ├── cli-missing-option   ; :option
│   └── cli-invalid-choice   ; :value :choices :option, use-value
└── cli-usage-error
    ├── cli-no-backend       ; use-value supplies a backend
    ├── cli-unknown-style    ; :styles
    └── cli-no-handler       ; :command
cli-exit (serious-condition) ; :code; cli-help-requested, cli-version-requested
```

### 0.7.0 completion model (#27)

The model the built-in writers read is exported, so a new shell needs no internals.

```lisp
(completion-nodes command &optional prog-name) ; → list of completion-node, depth first
(completion-node-path node)             ; "prog sub subsub"
(completion-node-command node)          ; the cli-command
(completion-node-entries node)          ; list of completion-entry
(completion-node-argument-kind node)    ; :command :file :directory :choice :none
(completion-node-argument-choices node) ; strings, or NIL
(completion-entry-names e)    ; ("--long" "-s")
(completion-entry-label e)    ; long name, or "value"
(completion-entry-help e)     ; first line of the help, trimmed
(completion-entry-value e)    ; :flag :any :choice :file :directory
(completion-entry-choices e)  ; strings
(completion-entry-repeat-p e) ; T for :list / :counter
(register-completion-shell :tcsh :aliases '(:csh)) ; → :TCSH
(defmethod write-completion ((shell (eql :tcsh)) command stream &key prog-name) ...)
```

- Classes with readers; constructors not exported. Entries: declared options, then `--help`, then `--version` when the command has one.
- `register-completion-shell` is a function. Registering a name again replaces its aliases and keeps its place.
- `completion-shells`: registered names in order, built-ins first `(:bash :zsh :fish :powershell)`, aliases not listed. `:powershell` has `:pwsh :ps :ps1`.
- `emit-completion` resolves names, then aliases (keyword or string, any case). Unknown shell: `cli-usage-error` listing `completion-shells`, `use-value` restart.
- Built-in static and dynamic writers use the readers; gold scripts byte-identical.
- Demo: [cl-stack-demos `harness/cli-completion/`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/cli-completion) section 12 (a `:lines` shell defined outside cli-protocol).

### 0.9.0 matched subcommand (#42)

- `parse` and `backend-parse` return a third value: the names of the matched subcommands, outermost first, as `("remote" "add")`. `NIL` is the command itself.
- A word that is no subcommand stays in the free arguments.
- cli-backend-clingon 0.6.0 fills it in. cli-backend-adopt has no subcommands.
- Demo: [cl-stack-demos `harness/cli-completion/`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/cli-completion) section 13.

### 0.8.1 closest-name (#43)

`(closest-name "lips" '("lisp" "system"))` → `"lisp"`: the name a user most likely meant. The name itself, else the shortest that begins with it, else the fewest edits (a swap counts as one). NIL when nothing is near. cl-repo uses it for unknown options.

### 0.6.0 dynamic completion (#17)

Values computed at TAB time, as Click's `shell_complete`.

```lisp
(make-option :name "branch" :long "branch"
             :complete (lambda (incomplete) (list "main" '("dev" . "work branch"))))
(complete-words app '("app" "--branch" "ma"))   ; → ((:plain "main" nil))
(emit-completion app :bash :dynamic t)          ; script calls the program back
```

- `complete-words (command words)`: WORDS = Click's COMP_WORDS (program name first, word being completed last). Items `(kind value help)`, kind `:plain` / `:file` / `:dir`. Click 8.5 parity: 23 of 23.
- Callbacks: option `:complete`, command `:arguments`: a function of the incomplete word → strings or `(value . help)`; prefix-filtered, callback order kept.
- Callback error → `cli-completion-error` (a `cli-error`, `cli-completion-error-cause`) with a `continue` restart that drops that source. 0.6.1: that `continue` comes before any the callback's own error offers (#39).
- `run` answers `_<PROG>_COMPLETE=<shell>` + `COMP_WORDS` + `COMP_CWORD`: `KIND<TAB>VALUE<TAB>HELP` lines, handler not called, `cli-completion-requested` (a `cli-exit`, code 0).
- `emit-completion … :dynamic t`: call-back scripts for bash, zsh, fish, PowerShell. Static scripts unchanged.
- Later: callback context (parsed options so far).
- Demo: [cl-stack-demos `harness/cli-completion/`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/cli-completion) (bash calling the program back on each TAB).

### 0.5.0 changes

- `cli-exit` is a `serious-condition`, not an `error`: an `(error …)` clause no longer catches `--help`.
- `make-option` checks `:kind` (`option-kind`); `option-takes-value-p` / `option-repeatable-p` take an option or a kind.
- Backends define `backend-native-option` / `backend-native-command` (they replace `backend-make-option` / `backend-make-command`); `format-usage` adds the dialect line. Choice values go through `check-choice`.
- Removed: `free-args`, the `cli-command` `parse-result` slot; `get-option` reads a plist only.

### 0.4.0 additions

- `cli-parse-error-cause`: the backend condition behind a parse error. `with-parse-errors` wraps a backend's parse step only; handler conditions pass through `run` unchanged (`main` exits 1).
- `cli-missing-option` (a `cli-parse-error`, reader `cli-missing-option-option`): a `:required` option got no value from argv, `:env` or `:default`. Backends call `check-required-options`; skipped on `--help` / `--version`.
- `:env` on a flag: `env-boolean` is the rule (`0`, `false`, `no`, `off`, empty → false). `option-env-value` reads the first set variable. Both backends honour `:env`.
- `option-takes-value-p` (kind), `option-help-text` (help, required): for backends.
- `normalize-token` (dialect token rest index): one method per style keyword; a new dialect is a method plus its keyword in `:styles`. `make-option-index` / `index-option` look options up by long name or short char.
- Both backends: built-in `--help` / `--version`, no-handler `cli-usage-error`; subcommand handlers see their parents' options.

---

## Cookbook (with impl)

The same command over three wire styles. All three succeed on Windows:

```lisp
(asdf:load-system "cli-backend-clingon")
;; define *app* with option long-name "count", short #\c …

(stack-cli:run *app* :argv '("greet" "--count" "2" "ada"))     ; POSIX
(stack-cli:run *app* :argv '("greet" "-Count" "2" "ada"))      ; PowerShell
(stack-cli:run *app* :argv '("greet" "/Count:2" "ada"))        ; CMD
```

---

## Non-goals (this wave)

- GUI / TUI  
- A full **PowerShell tab-completion** module (a follow-on; document a stub)  
- Forking clingon/adopt for dialect support  
- i18n of help strings  
- Treating `/` options as default on Unix (they collide with paths)  

---

## Implementation tasks

- [x] Brief lock: [#118](https://github.com/egao1980/cl-stack/issues/118)
- [x] Import clingon and adopt: [#119](https://github.com/egao1980/cl-stack/issues/119) (PR [cl-stack-systems#15](https://github.com/egao1980/cl-stack-systems/pull/15))
- [x] `cli-protocol` with **`normalize-argv`**, the clingon backend and dialect Rove fixtures: [#120](https://github.com/egao1980/cl-stack/issues/120) ([egao1980/cli-protocol](https://github.com/egao1980/cli-protocol) `0.1.0`)
- [x] adopt backend and cookbook: [#121](https://github.com/egao1980/cl-stack/issues/121) · [cookbooks/cli.md](../cookbooks/cli.md)

**#120 Done-when addendum:** green on `windows-latest` with PowerShell-style and CMD-style argv fixtures (not only `--posix`).

These are child issues under #103. The implementation order is **CLI → logging → SQL**.
