# Cookbook: blackboard + capabilities

**Audience:** you want to host an agent loop **without** MCP/A2A/AG-UI/LLM in the core. The model is a BB1-lite blackboard: watchers create KSARs (knowledge-source activation records), and workspaces are copy-on-write (COW).

| Piece | Package | OCI |
|-------|---------|-----|
| Board (`stack-blackboard`) | [`blackboard-protocol`](https://github.com/egao1980/blackboard-protocol) | **0.2.3** |
| Caps (`stack-capability`) | [`capability-protocol`](https://github.com/egao1980/blackboard-protocol) (colocated) | **0.2.3** |

The briefs are [blackboard.md](../capabilities/blackboard.md) (#193) and [capability.md](../capabilities/capability.md) (#194). This is **not** an agent wire protocol. World I/O is **not** `mcp-tool`.

```lisp
(cl-repo:load-system "blackboard-protocol" :version "0.2.3")
(cl-repo:load-system "capability-protocol" :version "0.2.3")
```

---

## 1. Watcher → KSAR

```lisp
(use-package :stack-blackboard)

(let ((bb (make-blackboard :max-concurrency 2)))
  (watch bb :id 'echo :requires '(:ping)
        :handler (lambda (board ksar)
                   (declare (ignore ksar))
                   (write-section board :pong (read-section board :ping))))
  (write-section bb :ping 1)
  (run-scheduler bb :until-empty t)
  (read-section bb :pong))
;; ⇒ 1
```

A watcher fires only when the triggered key is in `requires` **and** every required key is present. The test is presence, not a predicate. A `watch` whose requirements are already met enqueues at once (`triggered-key :initial`).

---

## 2. COW workspace + `requeue-ksar`

```lisp
(let* ((bb (make-blackboard))
       (ws (fork-workspace bb "job")))
  (watch (workspace-blackboard ws) :id 'steps :requires '(:go)
         :handler (lambda (board ksar)
                    (let ((n (read-section board :n :default 0)))
                      (write-section board :n (1+ n))
                      (when (< n 2)
                        (requeue-ksar board ksar)))))
  (write-section (workspace-blackboard ws) :go t)
  (run-scheduler bb :until-empty t)
  (read-section (workspace-blackboard ws) :n))
;; ⇒ 3
```

| Op | Effect |
|----|--------|
| `fork-workspace` | Starts with empty overrides. Reads go up the parent chain. The **root agenda is shared**. The capability and KS registries are shared by pointer. |
| `requeue-ksar` | Runs the next step in the same workspace, with no trigger-key flicker. |
| `merge-workspace` | `:overwrite` / `:union` / `:fail-on-conflict` |
| `discard-workspace` | Drops the overrides and local watchers, and unregisters the workspace. |
| `cancel-workspace` | Stops further requeues. |

Each workspace runs serially (≤1 running KSAR). `max-concurrency` caps how many **workspaces** run in parallel.

---

## 3. Stub capabilities (mock coding-agent)

```lisp
(asdf:load-system "capability-protocol")

(defclass mock-edit (stack-capability:code-editing-capability)
  ((files :initform (make-hash-table :test 'equal) :accessor mock-files)))

(defmethod stack-capability:write-file ((cap mock-edit) path content &key)
  (setf (gethash path (mock-files cap)) content))

(let ((bb (make-blackboard)))
  (stack-capability:register-capability bb (make-instance 'mock-edit))
  (stack-capability:invoke-operation
   (stack-capability:get-capability bb :code-editing)
   'stack-capability:write-file "src/foo.lisp" "(+ 1 2)"))
```

Capability domains are generic functions only. There are two catalogues: `:world` (compute/edit/vcs/search/comms) and `:llm` (generation plus modalities). `defcatalogue` defines the vocabulary, and `make-catalogue` or a blackboard is the live host. `:llm-generation` has `complete` / `stream-complete`, with no provider types here. `invoke-operation` is portable (no SBCL eql-specializer).

```lisp
(stack-capability:catalogue-defines-p :llm :llm-vision)  ; T
(stack-capability:capability-supported-p bb :llm-vision) ; T only if registered
```

The wave-1 proof is a mock coding-agent KS with no LLM or MCP. It edits, calls `requeue-ksar`, “tests”, requeues again and finishes. See `tests/coding-agent-test.lisp` in `blackboard-protocol`.

---

## What not to do

- Don’t depend on `mcp-protocol` / `a2a-protocol` / `ag-ui-protocol` / `llm-protocol` in this core.
- Don’t add `agent-protocol` as the brain. Fix the board if a mock coding-agent test is awkward.
- Don’t scan `find-eligible-ks` every tick. Activation goes from watcher to KSAR.
- Don’t copy Demiurge bugs. Nested COW `requires` must use the **read path**, and the KSAR carries the workspace and the handler.
