# optimize: linear and quadratic programming (Track L, OP0–OP6)

**Issue:** [cl-stack#1063](https://github.com/egao1980/cl-stack/issues/1063) (this brief)
**Requested (user, 2026-12-24):** "we have sat / logic solver add linear / quadric programming / optimization to implement layout constraints and other similar problem solving (as protocol with backends)".
**Builds on:** the [logic family](logic.md) (same conventions: problems as data, cores, certificates, sessions, exact rationals) · [conditions](conditions.md) · [API.md](../API.md)
**First consumer:** layout constraints in [ui-protocol](ui.md#layout-constraints) (decision 27).
**Status:** brief **draft**, for review. Nothing is built. Everything below the request line is this brief's proposal. Each slice is a **team-solve** run from this brief, in its own repository.

The logic family answers questions over facts (Datalog) and over Booleans (SAT, with pseudo-Boolean objectives). It has no numbers to solve for. This brief adds them: find values for real variables under linear constraints that minimise a linear or convex quadratic objective.

| System | Repo | Role | Slice |
|--------|------|------|-------|
| `optimize-protocol` (nick `stack-optimize`) | new `egao1980/optimize-protocol` | Variables, linear expressions, constraints with strengths, linear and quadratic objectives, `solve`, sessions, infeasibility cores, certificates and their checker. A brute-force reference backend for tests. No real backend inside | **OP0** |
| `optimize-backend-simplex` | new `egao1980/optimize-backend-simplex` | The default: pure Lisp, exact rational arithmetic, primal and dual simplex, warm starts. Linear problems | **OP0** |
| `optimize-backend-cassowary` | new `egao1980/optimize-backend-cassowary` | Incremental solving for interactive use: add and remove constraints, suggest values for edit variables, strengths; returns only what changed. The layout backend | **OP1** |
| `optimize-backend-qp` | new `egao1980/optimize-backend-qp` | Convex quadratic objectives: active-set method, pure Lisp | **OP2** |
| integer variables | in `optimize-backend-simplex` | Branch and bound over the simplex; `:integer` and `:boolean` variables | **OP3** |
| `optimize-protocol/sat` | in `egao1980/optimize-protocol` (separate system) | The bridge to [sat-protocol](logic.md): a 0–1 problem as a pseudo-Boolean `minimize`, and back | **OP3** |
| `logic-protocol/optimize` | in `egao1980/logic-protocol` (separate system) | The bridge to Datalog: variables, constraints and objective terms derived as facts; the delta of facts becomes add and remove in a session | **OP4** |
| native backends | a binding and a backend repo per library, see [Native libraries](#native-libraries) | Existing solvers wrapped behind the same protocol (user, 2026-12-24: "wrap existing native optimization libraries too"): HiGHS first, then OSQP; Clarabel, SCIP, Ipopt and NLopt after | **OP5a–OP5f** |
| ui-protocol layout | [ui.md](ui.md#layout-constraints) | Layout constraints as data, solved here | **UY** in ui.md |

---

## Why

- **Layout.** "This panel is at least 200 wide, the two columns are equal, the label sits 8 after the field, and if all that cannot hold, drop the equal widths first" is a set of linear constraints with priorities. Apple's Auto Layout and GTK's constraint layout solve exactly this with the Cassowary algorithm, an incremental simplex. The stack has nothing to say it with or solve it.
- **Other problems of the same shape** (candidates, none committed here): spacing in music engraving ([engrave](engrave.md)); placing labels and axes in charts; splitting a token or time budget between agents; schedules and timetables; packing a context window by value per token.
- **SAT is the wrong tool for numbers.** sat-protocol's `minimize` handles weighted Boolean choices. Encoding a width in bits is possible and slow. The two meet at 0–1 problems, where the bridge lets either solve.
- **Lisp has exact rationals.** A simplex over rationals gives exact answers, exact ties and certificates anyone can check, with no tolerance to tune. That is the default; doubles are a backend's choice for size.

---

## The problem as data

Like formulas in sat-protocol and rules in logic-protocol, a problem is plain data: it can be built with backquote, printed, stored, derived from facts, shown to an agent and checked.

```lisp
;; variables: a symbol, or (name &key lower upper kind)   kind: :real (default) :integer :boolean
;; expressions: numbers, variables, (+ e…) (- e…) (* number e) (/ e number)   ; linear only
;; constraints: (<= e e) (>= e e) (= e e), optionally named and given a strength
;;              (:constraint ID (<= e e) :strength S)
;; strength:    :required (default) | a level name | (level weight)
;; objective:   (:minimize e) (:maximize e) | (:lex o1 o2 …) | quadratic: (:minimize (+ (* 1/2 (square e)) …))

(make-problem
  :variables   '(left (width :lower 0) gap)
  :constraints '((:constraint min-width (>= width 200))
                 (:constraint fits      (<= (+ left width) 800))
                 (:constraint centred   (= (+ left (/ width 2)) 400) :strength :strong)
                 (:constraint wide      (= width 600) :strength :weak))
  :objective   nil)
```

- **Numbers are exact.** Rationals are taken as they are. A float is read as `(rational x)`, the rule logic-protocol 0.6.0 already uses, so `0.5d0` and `1/2` are one number. NaN and infinities are refused.
- **Strengths are the soft constraints.** A required constraint must hold. The others are satisfied as well as possible, level by level: no amount of a weaker level outweighs a stronger one. The default levels are Cassowary's `:strong`, `:medium`, `:weak`; a problem may declare its own ordered levels. Inside a level, weights compare. This is the `(:lex …)` objective of sat-protocol, applied to violations.
- **How a soft constraint is violated** is a per-problem choice: by absolute error (linear; puts the error on as few constraints as possible) or by squared error (quadratic; spreads it evenly). Layout wants the first for alignment and the second for "share the space".

---

## Surface sketch

```lisp
;; building
(make-problem &key variables constraints objective levels (violation :absolute)) → problem
(problem-variables p) (problem-constraints p) (problem-objective p)
(read-problem form) (problem-form p)                       ; data in, data out; round trip is equal
(linear-form e) → alist of (variable . coefficient), constant ; normalised expression

;; solving
(solve problem &key backend budget timeout hint) → solution
(solution-status s)      ; :optimal :infeasible :unbounded :budget
(solution-value s var)   (solution-values s)               ; rationals, or doubles from a float backend
(solution-objective s)   ; a number, or a list for :lex
(solution-violations s)  ; soft constraints not met exactly: ((id . amount) …)
(solution-duals s)       ; ((constraint-id . dual) …): what a unit of slack is worth
(solution-exact-p s)

;; why not
(infeasible-core problem &key backend (minimal t)) → list of constraint ids
   ;; a smallest set of required constraints that cannot hold together
(solution-certificate s) → certificate                     ; optimality, infeasibility or unboundedness
(check-certificate problem certificate) → boolean          ; in the protocol; no backend, no search

;; sessions: interactive and incremental
(make-session problem &key backend) → session
(add-constraint session constraint)   (remove-constraint session id)
(add-variable session variable)       (remove-variable session name)
(add-edit-variable session name strength)   (suggest-value session name number)
(update session) → delta ((variable old new) …), status     ; only what changed
(session-problem session) → the problem as it stands (data)

;; backends
(backend-solve backend problem &key …) (backend-session backend problem)
(backend-capabilities backend)  ; subset of (:linear :quadratic :integer :exact :sessions :duals :core :certificate)
(default-backend)               ; picks by what the problem needs; a problem a backend cannot take is refused, not approximated

;; conditions
optimize-error, optimize-syntax-error (a non-linear term, an unknown variable),
optimize-unsupported (a backend lacks a capability; restart USE-BACKEND),
optimize-budget-exceeded (restart STORE-VALUE, as in sat-protocol)
```

- **Statuses are values, not errors.** An infeasible layout is a normal answer with a core, as an unsatisfiable formula is in sat-protocol.
- **`update` returns a delta**, like `update` in logic-protocol. A consumer re-renders only the rectangles that moved.
- **Certificates.** Optimal: a dual solution (by duality the two objectives are equal). Infeasible: Farkas multipliers (a combination of the constraints that reads `0 <= -1`). `check-certificate` is a few sums over rationals. This is the counterpart of sat-protocol's DRAT proofs and certificates: an answer from any backend, native ones included, can be checked without trusting it.
- **Explanations.** The core names constraints by id. A consumer with its own names (ui-protocol: "the minimum width of `sidebar`") maps ids to text. With `logic-protocol/optimize` the ids are facts, so `explain` continues into the rules that produced the constraint.

---

## Backends

| Backend | Method | Numbers | Has | For |
|---------|--------|---------|-----|-----|
| reference (in the protocol's tests) | enumerate the vertices of small problems | exact | everything, slowly | the test oracle, as `reference-backend` is for sat-protocol |
| `optimize-backend-simplex` | revised simplex, primal and dual, Bland's rule against cycling; warm start from the last basis | exact rationals; a float mode later if measured need | `:linear :exact :duals :core :certificate`, `:integer` from OP3 | the default; one-shot problems up to some thousands of constraints (to be measured) |
| `optimize-backend-cassowary` | Cassowary: an incremental dual simplex over a tableau with error variables per strength | exact rationals, doubles as an option | `:linear :sessions`, strengths natively | layout and anything dragged with a pointer: one `suggest-value` and `update` per frame |
| `optimize-backend-qp` | active-set for convex problems, on the simplex backend's linear algebra | exact where the problem is; doubles as an option | `:linear :quadratic :duals :certificate` | squared-error soft constraints, least-squares fits, even spacing |
| native backends | see [Native libraries](#native-libraries) | doubles | per library | size, speed, and problem classes the Lisp backends do not cover |

Each backend passes the protocol's conformance tests for the capabilities it declares. A float backend is tested within a stated tolerance and against the exact backend's status.

---

## Native libraries

Decided (user, 2026-12-24): existing native optimization libraries are wrapped too, as backends of the same protocol. The pure Lisp backends stay the default: they need no native library, run on every Lisp and give exact answers. The native ones add size, speed and problem classes. The choice of libraries and the order below are this brief's proposal.

Licence and activity were read from each project's GitHub repository on 2026-12-24.

| Library | Licence | Written in | Gives | Backend | Slice |
|---------|---------|-----------|-------|---------|-------|
| [HiGHS](https://github.com/ERGO-Code/HiGHS) | MIT | C++, with a C API | linear, mixed-integer and convex quadratic problems; simplex, interior point, branch and cut; a basis and duals back | `optimize-backend-highs` | **OP5a**, right after OP0 |
| [OSQP](https://github.com/osqp/osqp) | Apache-2.0 | C | convex quadratic problems; warm starts and in-place updates of bounds and costs, which fit sessions | `optimize-backend-osqp` | **OP5b**, with OP2 |
| [Clarabel](https://github.com/oxfordcontrol/Clarabel.rs) | Apache-2.0 | Rust; its C interface is **(unverified)** | conic problems: second-order cones, semidefinite, exponential cones; also quadratic objectives | `optimize-backend-clarabel` | **OP5c**, with a `:conic` capability, when a consumer has a cone |
| [SCIP](https://github.com/scipopt/scip) | Apache-2.0 | C | mixed-integer and mixed-integer non-linear problems, constraint integer programming | `optimize-backend-scip` | **OP5d**, when OP3's branch and bound or HiGHS is not enough |
| [Ipopt](https://github.com/coin-or/Ipopt) | EPL-2.0 | C++, with a C interface | smooth non-linear problems, local optima | `optimize-backend-ipopt` | **OP5e**, with a `:nonlinear` capability |
| [NLopt](https://github.com/stevengj/nlopt) | mixed; MIT and LGPL parts **(unverified)**, to be checked per algorithm | C | non-linear problems, derivative-free and gradient methods, global and local | `optimize-backend-nlopt` | **OP5f**, as Ipopt |

Looked at and left out for now:
- **CLP and CBC** (COIN-OR; licence not detected by GitHub, EPL **(unverified)**): linear and mixed-integer; HiGHS covers both.
- **SCS** (MIT, C): conic; Clarabel first, SCS if its first-order method is needed for size.
- **OR-Tools** (Apache-2.0, C++): a large C++ suite with no small C API; its solvers of interest are reachable directly.
- **kiwi** (C++ Cassowary; licence not detected by GitHub): no C API, and `optimize-backend-cassowary` is the same algorithm in Lisp, with exact numbers.
- **ECOS and GLPK**: GPL-3.0. Not wrapped by a stack library; a user may write a backend outside the stack.

### Shape of a native backend

- **Two repositories each**, as for IUP and webview in [ui.md](ui.md): a binding (`cl-stack-highs`) that holds the CFFI definitions and the native overlays per platform, and the backend (`optimize-backend-highs`) that implements the protocol on it. The binding is loaded at ASDF load; a consumer writes `(asdf:load-system "optimize-backend-highs")` and nothing else.
- **Only fixed-prototype C functions are bound** (the no-varargs rule of ui.md). A library with only a C++ interface gets a small C shim in the overlay, or is left out.
- **Loading a native backend registers it; it does not make it the default.** `default-backend` prefers an exact Lisp backend when the problem is within its measured size, and a native one beyond that or for a capability only it has. A caller can always name the backend.
- **A missing native library is an error at load**, with the platform and the overlay it looked for. No silent fall-back to another backend.

### Trust and exactness

A native solver works in doubles and is code we did not write. The protocol's certificates are what make its answers safe to use:
- **Checked answers.** A native backend returns a certificate like any other (duals for an optimum, Farkas multipliers for infeasibility). `check-certificate` runs in Lisp on the rational images of those doubles, within a tolerance the caller sets. `solution-exact-p` is false.
- **Exact repair** (proposal). Where the library returns a basis (HiGHS does), the exact simplex backend starts from that basis and finishes in rationals, usually in a few pivots. The result is an exact answer with an exact certificate at close to native speed: `(solve problem :backend :highs :exact t)`.
- **Statuses agree.** In the conformance suite a native backend's status on every generated problem equals the exact backend's; a disagreement within tolerance of a boundary is reported as such, not hidden.
- **Non-linear backends** (Ipopt, NLopt) have no such certificate. Their answers are local optima and are marked so (`:local-optimum`); the problem model gains non-linear expressions only when OP5e starts, behind the `:nonlinear` capability, and no Lisp backend takes them.

---

## With the rest of the logic family

- **Datalog builds the problem** (`logic-protocol/optimize`, OP4). Rules derive `(variable …)`, `(constraint …)` and `(objective-term …)` facts from the application's facts: which panels are visible, which mode is on, which parts are composed. When facts change, the delta of derived constraints is applied to a session as add and remove. So "when the sidebar is hidden the editor takes its space" is a rule, not code that rebuilds a constraint list.
- **SAT chooses, this solves.** A problem with alternatives (the toolbar goes on one row if it fits, else two) is a choice over Booleans with a numeric problem inside. OP3's bridge covers the 0–1 case in both directions. The general combination is branch and bound (OP3), or SAT proposing a choice and a session checking it, with the infeasible core returned to SAT as a learned clause. The second is a later slice, built when a consumer needs it.
- **policy-protocol** is unchanged. A numeric answer may be a context fact for a policy, as a decision's probability is.

---

## Slices

| Slice | Delivers | Needs |
|-------|----------|-------|
| **OP0** | `optimize-protocol` 0.1.0: the problem model, `solve`, statuses, duals, `infeasible-core`, certificates and `check-certificate`, conditions, the reference backend in tests. `optimize-backend-simplex` 0.1.0: exact LP. Demo | — |
| **OP1** | protocol 0.2.0: strengths and levels, `:lex` objectives, sessions with `update` deltas and edit variables. `optimize-backend-cassowary` 0.1.0. Sessions on the simplex backend by warm start. Demo: a resizable layout in the terminal | OP0 |
| **OP2** | protocol 0.3.0: quadratic objectives, `:violation :squared`. `optimize-backend-qp` 0.1.0 | OP0 |
| **OP3** | `:integer` and `:boolean` variables by branch and bound; `optimize-protocol/sat` | OP0; sat-protocol |
| **OP4** | `logic-protocol/optimize`: problems from facts, deltas into sessions, `explain` through a core | OP1; logic-protocol |
| **OP5a** | `cl-stack-highs` (binding, native overlays) and `optimize-backend-highs`: linear problems first, then integer and quadratic as OP3 and OP2 add them to the protocol; exact repair | OP0 |
| **OP5b** | `cl-stack-osqp` and `optimize-backend-osqp`; sessions through OSQP's updates | OP2; OP1 for sessions |
| **OP5c–OP5f** | Clarabel (`:conic`), SCIP, Ipopt and NLopt (`:nonlinear`), each with its binding | the protocol minor that adds the capability; a consumer |
| **OP6** | a Quint model of sessions (add, remove, suggest, update) replayed against the Cassowary backend, as sat-protocol has for its sessions | OP1; spec-protocol |

OP1 is what ui-protocol's layout slice (UY) needs. OP2 and OP3 are independent of it.

### Tests per slice (Rove)

- **The oracle.** The reference backend enumerates vertices on small problems. Every backend's status and optimum must equal it on generated problems (`deftest-parametrize` over seeds).
- **Certificates.** Every `:optimal` and `:infeasible` answer in the suite carries a certificate that `check-certificate` accepts; a tampered one is refused.
- **Cores.** Removing any one constraint of a minimal core makes the rest feasible.
- **Degenerate and cycling cases**: the classic cycling examples (Beale's) terminate.
- **Sessions.** A session after any sequence of add, remove and suggest equals a fresh solve of `session-problem`. `update` deltas list exactly the variables whose value changed.
- **Strengths.** A stronger level is never traded for a weaker one, whatever the weights.
- **Exactness.** Problems whose optimum is a ratio no double holds (`1/3`) come back exact.
- **Round trip.** `(read-problem (problem-form p))` is equal to `p`.

### Demos

`cl-stack-demos/harness/optimize/`: OP0 a small planning problem with its certificate and an infeasible variant with its core; OP1 a layout that re-solves as the terminal is resized, printing the delta.

---

## Non-goals

- A non-linear or non-convex solver of our own, global search, automatic differentiation. Non-linear problems are reachable only through the native backends (OP5e, OP5f).
- SMT. Linear arithmetic combined with full Boolean structure stays out, as [logic.md](logic.md#non-goals) says; OP3's bridge and branch and bound cover the cases in sight.
- An interior-point or large-scale solver of our own. Size is the native backends' job.
- Wrapping GPL solvers in a stack library.
- Constraint programming over finite domains (all-different, global constraints). That is SAT's side, or a later brief.
- A layout engine. This solves constraints; what the variables mean is the consumer's.

---

## Open questions

1. **The name:** `optimize-protocol`, or `lp-protocol`, or `constraint-protocol`?
2. **Exact by default:** rationals in the default backends, doubles only as an option or in the native backend. Right for layout sizes (small problems, exact ties), to be measured for speed at 60 updates a second.
3. **Cassowary as its own backend**, or as the session mode of the simplex backend? Separate here because its tableau and error variables differ from a one-shot simplex.
4. **Squared-error soft constraints in OP1 or OP2?** Even distribution of space is a layout need; if it waits for OP2, layout starts with weights only.
5. **Integer layout values:** pixels are integers. Round in the consumer, or ask for `:integer` variables (OP3)?
6. **The first consumers after layout:** which of the candidates in "Why" is real?
7. **Native libraries:** is the list and order right (HiGHS, OSQP, then Clarabel, SCIP, Ipopt, NLopt)? Are EPL-2.0 (Ipopt) and LGPL parts (NLopt) acceptable for a binding that loads the library dynamically?
8. **Native overlays:** build each library from source in the binding's CI for every platform, or take upstream release binaries where they exist?
9. **Exact repair:** in OP5a, or a later minor?
