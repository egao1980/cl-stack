# Cookbook: CLI (argparse / Click / picocli)

**Audience:** Python argparse/Click or Java picocli users who want one Lisp command tree with Windows-friendly argv.

**Packages:**

| Layer | Role |
|-------|------|
| [`cli-protocol`](https://github.com/egao1980/cli-protocol) (`stack-cli`) | `make-command` / `parse` / `run` / `normalize-argv` |
| `cli-backend-clingon` | The **default**. Supports subcommands. |
| `cli-backend-adopt` | The alternate. A flat interface (`use-adopt-backend`). |

The brief is [cli.md](../capabilities/cli.md). The protocol accepts the POSIX, PowerShell and CMD argument styles together, and normalizes them before the backend sees them.

```lisp
(cl-repo:load-system "cli-backend-clingon" :version "0.1.0")
;; nick: stack-cli
```

---

## 1. Subcommand tool (clingon)

```lisp
(asdf:load-system "cli-backend-clingon")  ; sets *cli-backend*

(defparameter *greet*
  (stack-cli:make-command
   :name "greet"
   :description "greet someone"
   :options (list (stack-cli:make-option
                   :name "count" :short #\c :long "count"
                   :kind :integer :default 1 :help "times" :key :count))
   :handler (lambda (opts free)
              (dotimes (_ (stack-cli:get-option opts :count 1))
                (format t "hello ~{~a~^ ~}~%" free)))))

(defparameter *app*
  (stack-cli:make-command
   :name "demo"
   :description "demo CLI"
   :version "0.1.0"
   :subcommands (list *greet*)))

;; Same command, three wires (all succeed on Windows):
(stack-cli:run *app* :argv '("greet" "--count" "2" "ada"))   ; POSIX
(stack-cli:run *app* :argv '("greet" "-Count" "2" "ada"))    ; PowerShell
(stack-cli:run *app* :argv '("greet" "/Count:2" "ada"))      ; CMD
```

The entry point for a binary maps the outcome to an exit code: a parse error exits with 2, a handler error with 1, and success with 0.

```lisp
(stack-cli:main *app*)  ; uses uiop:command-line-arguments
```

---

## 2. Flat tool (adopt)

```lisp
(asdf:load-system "cli-backend-adopt")
(cli-backend-adopt:use-adopt-backend)

(defparameter *app*
  (stack-cli:make-command
   :name "greet"
   :description "greet"
   :options (list (stack-cli:make-option
                   :name "count" :short #\c :long "count"
                   :kind :integer :default 1 :help "times" :key :count))
   :handler (lambda (opts free)
              (format t "~a × ~s~%" (stack-cli:get-option opts :count) free))))

(stack-cli:run *app* :argv '("-Count" "3" "bob"))
```

Adopt does **not** support nested subcommands. Use clingon for command trees.

---

## 3. Strict POSIX only

```lisp
(stack-cli:run *app* :argv … :styles '(:posix))
```

The default is `:auto`. On Windows it accepts the POSIX, PowerShell and CMD styles. On Unix it accepts POSIX and PowerShell.
