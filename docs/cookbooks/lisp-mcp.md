# Cookbook: lisp-mcp (static analysis, structural edits, live images)

lisp-mcp is an MCP server that lets an agent read, edit and run Common Lisp code safely. This cookbook is for an agent (or its operator) working on Common Lisp code through MCP. For writing your own MCP server or client, see [mcp.md](mcp.md).

| Piece | Package | OCI |
|-------|---------|-----|
| Server | [`lisp-mcp`](https://github.com/egao1980/lisp-mcp) | **0.7.4** |
| Source CST, lint, edits, indentation | [`lisp-source-protocol`](https://github.com/egao1980/lisp-source-protocol) | **0.2.7** |
| Live image protocol | [`repl-protocol`](https://github.com/egao1980/repl-protocol) | **0.4.1** |
| SLIME Swank wire | [`repl-backend-swank`](https://github.com/egao1980/repl-backend-swank) | **0.3.0** |
| Sly Slynk wire | [`repl-backend-slynk`](https://github.com/egao1980/repl-backend-slynk) | **0.3.0** |
| MCP | [`mcp-protocol`](https://github.com/egao1980/mcp-protocol) / [`mcp-backend-stdio`](https://github.com/egao1980/mcp-backend-stdio) / [`mcp-backend-streamable-http`](https://github.com/egao1980/mcp-backend-streamable-http) | **0.3.1** / **0.2.0** / **0.3.0** |

Since 0.4.0 `repl-protocol` also has backends for Python, JavaScript, shells and PowerShell ([brief](../capabilities/repl.md)). The Swank/Slynk shared code is the `repl-protocol/swank-family` system. lisp-mcp uses the two Lisp backends only.

| If you know | Here |
|-------------|------|
| Jedi / rope / a language server (outline, references, rename) | The `source-*` tools and the `edit` op `rename-symbol`. They are static and never load the code |
| paredit / parinfer | The `edit` tool and its ops. Every step is re-read and refused if it is unbalanced |
| `pdb` / a debugger attached to a process | `repl-*`, `debug-*` and `inspect-*` against a Swank/Slynk image |
| IPython kernels | Slynk channels (`repl-channel-open`) with `#v` value history |

Three rules hold throughout:

- **The server never evaluates project code.** Source tools read with an Eclector client that refuses `#.` and never interns. Evaluation happens in a separate image over Swank or Slynk.
- **There is no raw text write for `.lisp` files.** Edits are operations on forms. The result is re-read before it is written, and refused if it adds a reader error or paren imbalance, or if the file changed since you read it.
- **The debugger is an answer, not a hang.** An error in the image returns its condition, restarts and backtrace. You decide what to do next.

---

## 1. Install and register

```bash
ros install egao1980/lisp-mcp                  # or: cl-repo sync in a checkout
claude mcp add lisp-mcp -- lisp-mcp --root "$PWD"
```

For other hosts, put this in `.mcp.json`:

```json
{ "mcpServers": { "lisp-mcp": { "command": "lisp-mcp", "args": ["--root", "."] } } }
```

| Flag | Effect |
|------|--------|
| `--root DIR` (or `MCP_PROJECT_ROOT`) | Every path is resolved inside DIR. `..` and symlinks that lead out are refused |
| `--spawn swank` / `--spawn slynk` | Start with a fresh SBCL image attached. The image runs as `ros +Q run`, with no Quicklisp. Swank/Slynk load with ASDF from the server's cl-repo tree: GHCR `swank` 2.32 / `slynk` 1.0.43, installed as `:ci :with` roots |
| `--attach 127.0.0.1:4005 [--backend slynk]` | Attach to your running SLIME / Sly |
| `--transport http --port 3000` | Use Streamable HTTP as the transport (the default is stdio) |

stdout carries JSON-RPC only. The launcher sends load output to stderr.

---

## 2. Read before you edit

Tool calls below are written as `tool {arguments}`.

```text
source-outline {"path": "src/stats.lisp"}
→ src/stats.lisp (hash 609d73583a2b33f1, 3 forms)
     L1  defpackage stats  [path:0]
     L4  defun average (list)  [path:2] "Mean of LIST."

source-read {"path": "src/stats.lisp", "locator": "(defun average ___)"}
→ src/stats.lisp path:2 lines 4-6 (file hash 609d73583a2b33f1)
  (defun average (list) …)
```

A locator names a form. Since lisp-mcp 0.11.0 the main form is a pattern: an S-expression with holes, read without evaluation. `_` is one form, `__` one or more, `___` zero or more; symbols match by name in any package. `(defun average ___)` is the definition, `(setf total _)` any such `setf`, `(defun average ___ (:deep (:target (let ___))))` the `let` inside it: `(:target P)` marks the node to return, `(:deep P)` matches at any depth. Roles `(:args)`, `(:doc)`, `(:decls)` and `(:body)` stand for those forms of a definition or a `&body` macro, so `(defun average (:args) (:target (:body)))` with `where: last` appends to the body. Context and pick: `(:in C P)` looks for P only inside the one node C finds, `(:near LINE P)` takes the match nearest LINE (still right after earlier edits moved lines), `(:nth N P)` the Nth (negative from the end). They nest inside out: `(:in (defun average ___) (:nth 2 (let ___)))`, `(:near 40 (:in (defun average ___) (setf total _)))`. A definition inside a wrapper macro such as ASDF's `with-upgradability` is found as is: `(defun upgrade-asdf ___)`. A miss says how far the closest form matched and lists close matches; an ambiguity lists the candidates. Results print each node's shortest pattern next to its `path:`; copy it as the next locator.

Shorthand, still accepted: `defun average`, `defmethod print-object (point t)`, `path:2.3.1` (top-level index, then child indices), `line:12` or `line:12:4`, `offset:120`, `hash:<form hash>`, and string selectors such as `defun average//let` or `//defun upgrade-asdf` (`/` child, `//` any depth). Selectors have no `[n]` or `~L` since 0.11.0: wrap a pattern in `(:nth N …)` or `(:near LINE …)`.

`source-check` reads the whole file without evaluating it. It reports reader errors, paren imbalances with a suggested fix position, and lint: unused variables, missing `in-package`, exports never defined, public definitions without a docstring, missing ASDF components, and `#.` forms. `rules` narrows the lint (`"unused-variable,undefined-export"`, or `"none"`).

Three more tools work across the whole project and are still static: `source-find-definitions`, `source-find-references` (through `:use`, `:import-from`, nicknames and `:local-nicknames`) and `source-packages`.

---

## 3. A file that does not read

One missing `)` would usually swallow every form after it. Here the damage stays in one form, and the fix comes with a position:

```text
source-check {"path": "src/broken.lisp", "rules": "none"}
→ imbalance missing-close: 1 closing parenthesis missing — suggested fix at 3:13 (confidence high)

edit {"path": "src/broken.lisp", "edits": [{"op": "repair"}]}   ; fixes imbalance 0 ("index" picks another); refused unless problems drop
source-check {"path": "src/broken.lisp", "rules": "none"}
→ … clean
```

Outside MCP, the same reader backs the workspace script: `ros scripts/static-eclector.lisp src/` prints `path:line:column: message; 1 closing parenthesis missing (fix at 3:13)`.

---

## 4. Structural edits

```text
edit {"path": "src/stats.lisp", "dry_run": true,
      "edits": [{"op": "replace", "locator": "(defun average ___)", "expected_hash": "609d73583a2b33f1",
                 "code": "(defun average (list)\n\"Mean of LIST; 0 when empty.\"\n(if (null list)\n0\n(/ (reduce #'+ list) (length list))))"}]}
→ Dry run …
  +(defun average (list)
  +  "Mean of LIST; 0 when empty."
  +  (if (null list)
  +      0
  +      (/ (reduce #'+ list) (length list))))
```

- The input must read as balanced Lisp, or it is refused before the file is touched: `Edit input does not read as balanced Lisp: While reading list, expected the character )…`.
- Inserted code keeps its comments where they were written, and is re-indented in Emacs/SLIME style as part of the forms around it: a replaced `labels` binding indents as a local function, `cond` clauses go 2 in, and a form inserted first or last next to siblings on their own lines gets its own line. The rules come from the standard table, from the indentation hints a connected image sends, and from the `&body` of each `defmacro` in the project. So `(define-widget w (:size 1) …)` indents its body like the macro says.
- A comment block between forms (own-line `;` or `#| |#` lines, no blank line between) is addressed by `comment:N` (the block starting on line N; `comment:N-M` stops at line M), or by `line:N` on a top-level comment. Op `replace` writes comments or forms in its place and `delete` removes it, with the same balance check and `expected_hash` guard as form edits. `source-outline` lists top-level comment blocks as `comment … [comment:N]` (lisp-mcp ≥ 0.7.4).
- `expected_hash` (from `source-read` / `source-outline`, on an item) refuses the call if the file changed since you read it. The error shows the form as it is now and the hash to retry with.
- `dry_run` shows one unified diff per file without writing.

Since lisp-mcp 0.10.0 one tool, `edit`, does every change. It takes `edits`, a list of `{"op": …}` items, and `path` as the items' default. The items run in order, each on the text the ones before it left, so a later item can address a form an earlier one inserted. Every file is verified before the first write, and one failing item writes nothing: its error names it (`edits[2] replace "(defun nope ___)": No form matches …`) with the usual retry information.

```text
edit {"path": "src/stats.lisp",
      "edits": [{"op": "insert", "locator": "(defun average ___)", "code": "(defun median (list) (nth (floor (length list) 2) (sort (copy-list list) #'<)))"},
                {"op": "add-export", "package": "stats", "symbol": "median"},
                {"op": "delete", "path": "src/old.lisp", "locator": "(defun median ___)"}]}
→ 0 insert "(defun average ___)" src/stats.lisp
  1 add-export median src/stats.lisp
  2 delete "(defun median ___)" src/old.lisp
  Wrote src/stats.lisp; new file hash … (+a -b lines)
  Wrote src/old.lisp; new file hash … (+0 -b lines)
```

| Op | Does |
|----|------|
| `replace` (`locator`, `code`) | Replaces a form or a comment block |
| `insert` (`locator`, `code`, `where` before/after, or first/last inside the target), `delete` (`locator`) | Adds or removes a sibling, together with the separating whitespace. `where: last` on `(defun f (:args) (:target (:body)))` appends a body form; on a plain list, `first` goes right after its head |
| `wrap` (`head` e.g. `"when (ready-p)"`), `splice`, `raise` | The paredit wrap / splice / raise operations |
| `slurp`, `barf` (`direction` `forward` / `backward`) | Grows or shrinks a list |
| `transpose`, `move` (`target_locator`, optional `target_path`, `where`) | Reorders forms, or moves a form across files |
| `repair` (`index`) | Applies `source-check`'s fix for an imbalance |
| `rename-symbol` (`symbol` `pkg:name`, `new_name`, optional `path`) | Renames every reference that resolves to the symbol, keeping prefixes and case |
| `add-export` (`package`, `symbol`) | Appends to the `defpackage` `:export` in its designator style |
| `new-file` (`path`, `code`) | Creates a new file whose content reads clean. It never overwrites |

Each file is written atomically. Across files the call checks every file against the disk before the first write, but it is not a transaction: a disk failure between two writes keeps the files already written.

Before 0.10.0 these were seven tools (`edit-replace`, `edit-insert`, `edit-delete`, `edit-structure` with an `op`, `edit-rename-symbol`, `edit-add-export`, `edit-new-file`); before 0.5.0 each `edit-structure` op was its own tool too. Put one item per old call in `edits`, with `op` set to the old name without `edit-`.

These are refused, with a reason: sibling edits under `#+`/`#-`, quote or backquote prefixes, the consing dot, dotted lists, and forms rebuilt by recovery (repair the file first).

---

## 5. The live loop

```text
repl-spawn {}                                       ; or {"backend": "slynk"}, or repl-connect {"port": 4005}
→ swank-1: SBCL 2.6.7, pid 7645, package COMMON-LISP-USER (spawned)

repl-compile {"path": "src/stats.lisp"}            ; whole file: compile-file + load
→ src/stats.lisp ok (0 notes), loaded
repl-compile {"path": "src/stats.lisp", "locator": "(defun average ___)"}
→ notes point at file positions: "warning at src/stats.lisp:5:7: undefined variable: LIZT"

repl-eval {"code": "(stats:average '(1 2 3 4))"}
→ => 5/2
  (result id 1; inspect it with inspect {"result": 1})

repl-eval {"code": "(stats:average '(1 :x))"}
→ DEBUGGER level 1 (thread 9747): The value :X is not of type NUMBER
  Restarts:
    0: [*ABORT] Return to SLIME's top level.
  Backtrace: …
```

In the debugger:

```text
debug-backtrace {"end": 10}
debug-frame-locals {"frame": 1}
debug-eval-in-frame {"frame": 1, "code": "(length list)"}
inspect-condition {}                 ; then inspect-part {"index": n}, inspect-back {}
debug-invoke-restart {"restart": 0}  ; returns how the evaluation ended: values, abort, or a new level
```

An index the debugger does not have is refused immediately: `No restart 2: the debugger has 2 restarts (0..1)`.

**Stepping.** Compile the code with `(declare (optimize (debug 3)))`, enter with `(step …)`, then `debug-step {"mode": "into" | "next" | "out"}`. Each call returns the next stop or the final values.

Other live tools: `repl-load-system`, `repl-run-tests` (ASDF `test-op`), `repl-interrupt` (a running evaluation enters the debugger), `repl-describe`, `repl-arglist`, `repl-apropos`, `repl-complete`, `repl-macroexpand`, `repl-xref` (`calls`, `references`, `binds`, `sets`, `macroexpands`, `specializes`), `repl-find-definitions`, `repl-threads`.

---

## 6. Static and live together

```text
source-outline {"path": "src/stats.lisp", "live": true}
→  L4  defun average (list)  [path:2] [image: defined]
   L9  defun median (list)   [path:3] [image: not loaded]      ; edited but not compiled yet

source-find-references {"symbol": "stats:average", "live": true}
→ 3 references to STATS::AVERAGE  (static, with file positions)
  [image] who-calls: …                                       ; includes calls made by macro expansions
```

The image is only asked through `find-symbol`, `fboundp` and Swank xref. Nothing is interned or loaded for the check.

---

## 7. Several REPLs (Slynk)

```text
repl-spawn {"backend": "slynk"}
repl-channel-open {"package": "stats"}
→ Channel channel-1 open (package STATS)
repl-eval {"channel": "channel-1", "code": "(list 1 2 3)"}
→ => (1 2 3)   #v0:0
repl-eval {"channel": "channel-1", "code": "(length #v0:0)"}
→ => 3   #v1:0
inspect-history {"channel": "channel-1", "entry": 0}
repl-channel-close {"channel": "channel-1"}
```

Each channel has its own thread, package and history. A long evaluation in one does not block another. Swank connections have no channels and say so.

---

## 8. Resources and notifications

| URI | |
|-----|--|
| `lisp-source:///{+path}` | The file outline (with path completion) |
| `repl://{connection}/output` | Image output outside eval results. Subscribable |
| `repl://{connection}/debugger` | The innermost debugger level. Subscribable |
| `repl://connections` | The live connections |

The client also receives:

- a `warning` log message (logger `repl/<connection>`) when an image enters the debugger;
- `notifications/resources/updated` for subscribed URIs;
- progress for project scans, `repl-load-system`, `repl-run-tests` and whole-file compiles, when the request carries a `progressToken`.

On stdio these arrive at any time. Over HTTP they arrive in the SSE response of the request that caused them.

---

## 9. Keeping the context small (0.3.1+)

For a walkthrough, see [tutorials/lisp-mcp-session.md](../tutorials/lisp-mcp-session.md).

| Feature | What the agent sees |
|---------|---------------------|
| **Terse by default** (0.3.2) | Written edits show `(+a -b lines)`; dry runs still show the diff. The debugger shows 4 frames and no next-step hints. Rove's passing checks are dropped. `"verbose": true` on one call, or `--verbose`, brings the full output back (and 4× the output limits). |
| **Long output stored** (0.3.1) | Results over 120 lines or 10,000 characters are cut to head and tail, with a note: `Stored as oN: output-read id=oN offset=… or grep=…`. `output-read` pages through it (`offset`/`limit`) or greps it (`grep`, `context`). |
| **Edit hints** (0.3.1) | A missed locator lists the closest definitions. A stale hash shows the current form and the hash to retry with. `"compile": true` compiles the changed forms and appends the notes. |
| **Argument repair** (mcp-protocol 0.3.1) | Another spelling of an argument name (camelCase, snake_case, kebab-case) is renamed, and `"20"` or `"false"` is coerced to the schema type. Anything with more than one reading is still rejected. |
| **Short catalog** (0.4.0) | Every tool description is 120 characters or fewer. The workflow is in the server instructions once. |

---

## 10. Long runs become jobs (0.4.0)

`repl-eval`, `repl-compile`, `repl-load-system`, `repl-run-tests`, `debug-invoke-restart` and `debug-step` wait up to `timeout`: 60 s by default, 300 s for load-system and 600 s for run-tests. After that the evaluation keeps running and the call returns:

```text
Still running as job j1; do not start another copy while it is running;
the result is reported when done (or call job-status / job-wait).
```

| Tool | |
|------|--|
| `job-list` | All jobs with their status |
| `job-status {"id": "j1"}` | The result once done, cut to the output limits like any result |
| `job-wait {"id": "j1", "timeout": 120}` | Blocks up to 300 s (default 60) |
| `job-cancel {"id": "j1"}` | Runs `repl-interrupt`. The job then reports the debugger state |

- **No duplicates.** The same tool with the same arguments, ignoring `timeout` and `verbose`, returns the running job's id and starts no copy.
- **Completion.** When a job ends, the server sends a log message (logger `lisp-mcp/jobs`).
- **One connection, several requests.** repl-protocol 0.2.6 gives each debugger level to the request it belongs to, so a job and another call can share one connection.

---

## 11. The libraries without MCP

```lisp
(asdf:load-system "lisp-source-protocol")
(let* ((ps (stack-lisp-source:read-source-file "src/stats.lisp"))
       (node (stack-lisp-source:locate ps '(:definition "defun" "average"))))
  (stack-lisp-source:commit-plan
   (stack-lisp-source:wrap-node ps node "eval-when (:compile-toplevel :load-toplevel :execute)")
   :expected-hash (stack-lisp-source:parsed-source-hash ps)
   :dry-run t))                                  ; → EDIT-RESULT with a unified diff

(asdf:load-system "repl-backend-slynk")
(asdf:load-system "process-backend-uiop")
(process-backend-uiop:use-uiop-process-backend)
(let ((conn (stack-repl:repl-spawn (repl-backend-slynk:make-slynk-backend))))
  (unwind-protect
       (let ((r (stack-repl:repl-eval conn "(error \"boom\")")))
         (when (typep r 'stack-repl:debugger-state)
           (stack-repl:repl-invoke-restart conn 0)))
    (stack-repl:repl-disconnect conn :kill t)))
```

Conditions to handle: `edit-input-unreadable`, `edit-would-unbalance`, `stale-source` (`continue` restart), `edit-not-applicable`, `ambiguous-locator` (`use-value`). On the live side: `repl-timeout` (`keep-waiting`, `interrupt`), `repl-connection-error`, `repl-spawn-error` (with the image's output), `repl-invalid-restart` and `repl-not-supported`.
