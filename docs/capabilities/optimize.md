# optimize: linear and quadratic programming (Track L, OP0–OP6)

**Issue:** [cl-stack#1063](https://github.com/egao1980/cl-stack/issues/1063) (this brief)
**Requested (user, 2026-12-24):** "we have sat / logic solver add linear / quadric programming / optimization to implement layout constraints and other similar problem solving (as protocol with backends)".
**Builds on:** the [logic family](logic.md) (same conventions: problems as data, cores, certificates, sessions, exact rationals) · [conditions](conditions.md) · [API.md](../API.md)
**First consumer:** layout constraints in [ui-protocol](ui.md#layout-constraints) (decision 27).
**Status:** **OP0 and OP1 built** (2026-12-24, [cl-stack#1065](https://github.com/egao1980/cl-stack/issues/1065), [cl-stack#1081](https://github.com/egao1980/cl-stack/issues/1081)): `optimize-protocol` **0.2.0**, `optimize-backend-simplex` **0.1.1** and `optimize-backend-cassowary` **0.1.0**, with the demo [`harness/optimize`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/optimize). **OP5a built** (2026-12-24, [cl-stack#1068](https://github.com/egao1980/cl-stack/issues/1068)): `cl-stack-highs` **1.16.1.0** and `optimize-backend-highs` **0.1.0**, linear problems, with the demo [`harness/optimize/highs`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/optimize/highs). **OP2 built** (2026-12-24, [cl-stack#1111](https://github.com/egao1980/cl-stack/issues/1111)): `optimize-protocol` **0.3.0** (quadratic objectives, squared levels, KKT certificates) and `optimize-backend-qp` **0.1.0**, in the same demo (sections 11 to 15). **OP3 built** (2026-12-25, [cl-stack#1133](https://github.com/egao1980/cl-stack/issues/1133)): `optimize-protocol` **0.5.0** (integer and Boolean variables, the status `:feasible` with a bound and a gap, certificates for integer answers, coarseness relative to an estimate, the bridge `optimize-protocol/sat`) and `optimize-backend-simplex` **0.2.0** (branch and bound), in the same demo (sections 16 to 21). **OP4 built** (2026-12-25, [cl-stack#1135](https://github.com/egao1980/cl-stack/issues/1135)): `logic-protocol` **0.9.0** with the system `logic-protocol/optimize` (problems from facts, fact deltas into sessions, `explain-core`), with the demo [`harness/optimize/facts`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/optimize/facts). **OP7 built** (2026-12-25, [cl-stack#1143](https://github.com/egao1980/cl-stack/issues/1143)): `optimize-protocol` **0.6.0** (`implied-bounds`, `entails-p` with evidence and `check-entailment`, `project` in a canonical form, `problem-region`, on every `:linear` `:exact` backend) and `optimize-backend-simplex` **0.3.0** (its own bounds and entailment, `:bounds`), in the same demos (sections 22 to 27, and section 9 of the facts demo). **OP8 built** (2026-12-25, [cl-stack#1156](https://github.com/egao1980/cl-stack/issues/1156)): `optimize-protocol` **0.7.0**, then **0.7.1** (anytime runs, black-box objectives, seeds, hints, moves, `*bounded-criteria*`, the heuristic conformance suite) and `optimize-backend-local-search` **0.1.0**, with the demo [`harness/optimize/heuristic`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/optimize/heuristic). OP6 is a **draft**, for review: everything below the request line is this brief's proposal, except the OP0, OP1, OP2, OP3, OP4, OP5, OP7 and OP8 contract sections, which are what was built. Each slice is a **team-solve** run from this brief, in its own repository.

The logic family answers questions over facts (Datalog) and over Booleans (SAT, with pseudo-Boolean objectives). It has no numbers to solve for. This brief adds them: find values for real variables under linear constraints that minimise a linear or convex quadratic objective.

| System | Repo | Role | Slice |
|--------|------|------|-------|
| `optimize-protocol` (nick `stack-optimize`) | new `egao1980/optimize-protocol` | Variables, linear expressions, constraints with strengths, linear and quadratic objectives, `solve`, sessions, infeasibility cores, certificates and their checker. A brute-force reference backend for tests. No real backend inside | **OP0** |
| `optimize-backend-simplex` | new `egao1980/optimize-backend-simplex` | The default: pure Lisp, exact rational arithmetic, primal and dual simplex, warm starts. Linear problems | **OP0** |
| `optimize-backend-cassowary` | new `egao1980/optimize-backend-cassowary` | Incremental solving for interactive use: add and remove constraints, suggest values for edit variables, strengths; returns only what changed. The layout backend | **OP1** |
| `optimize-backend-qp` | `egao1980/optimize-backend-qp` | Convex quadratic objectives and squared levels: a primal active-set method, pure Lisp, exact | **OP2** |
| integer variables | in `optimize-backend-simplex` | Branch and bound over the simplex; `:integer` and `:boolean` variables. Built: `optimize-backend-simplex` 0.2.0 on `optimize-protocol` 0.5.0 | **OP3** |
| `optimize-protocol/sat` | in `egao1980/optimize-protocol` (separate system) | The bridge to [sat-protocol](logic.md): a 0–1 problem as a pseudo-Boolean `minimize`, and back. Built: in `optimize-protocol` 0.5.0, the backend `sat-bridge-backend` | **OP3** |
| `optimize-protocol/logic` | in `egao1980/optimize-protocol` (separate system; `logic-protocol/optimize` until 2026-12-26) | The bridge to Datalog: variables, constraints and objective terms derived as facts; the delta of facts becomes add and remove in a session | **OP4** |
| `optimize-backend-local-search` | `egao1980/optimize-backend-local-search` | Heuristic search as seeded anytime runs: hill climbing with restarts, simulated annealing, late acceptance; black-box objectives. Proves nothing. Built: 0.1.0 on `optimize-protocol` 0.7.0 | **OP8** |
| native backends | a binding and a backend repo per library, see [Native libraries](#native-libraries) | Existing solvers wrapped behind the same protocol (user, 2026-12-24: "wrap existing native optimization libraries too"): HiGHS first, then OSQP; Clarabel, SCIP, Ipopt and NLopt after. Built: `cl-stack-highs` 1.16.1.0 and `optimize-backend-highs` 0.1.0 (OP5a, linear problems) | **OP5a–OP5f** |
| ui-protocol layout | [ui.md](ui.md#layout-constraints) | Layout constraints as data, solved here | **UY** in ui.md |

---

## Why

- **Layout.** "This panel is at least 200 wide, the two columns are equal, the label sits 8 after the field, and if all that cannot hold, drop the equal widths first" is a set of linear constraints with priorities. Apple's Auto Layout and GTK's constraint layout solve exactly this with the Cassowary algorithm, an incremental simplex. The stack has nothing to say it with or solve it.
- **Other problems of the same shape** (candidates, none committed here): spacing in music engraving ([engrave](engrave.md)); placing labels and axes in charts; splitting a token or time budget between agents; schedules and timetables; packing a context window by value per token.
- **SAT is the wrong tool for numbers.** sat-protocol's `minimize` handles weighted Boolean choices. Encoding a width in bits is possible and slow. The two meet at 0–1 problems, where the bridge lets either solve. A weighted row with a weighted objective stays with branch and bound beyond about 30 Booleans ([the bridge's limit](#the-bridge-optimize-protocolsat)).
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
- **Explanations.** The core names constraints by id. A consumer with its own names (ui-protocol: "the minimum width of `sidebar`") maps ids to text. With `optimize-protocol/logic` the ids are facts, so `explain` continues into the rules that produced the constraint.

---

## OP0 contract: optimize-protocol 0.1.0, optimize-backend-simplex 0.1.0

This section is the contract for slice OP0 ([cl-stack#1065](https://github.com/egao1980/cl-stack/issues/1065)). Where it differs from the sketch above, this section decides for 0.1.0; the sketch stays the picture for OP1 and later. Everything here is a locked decision.

### Problem grammar (0.1.0)

```
variable    ::= name | (name &key lower upper kind)     ; kind :real (default) | :integer
name        ::= a symbol that is not NIL and not a keyword
constraint  ::= relation | (:constraint id relation)
relation    ::= (<= e e) | (>= e e) | (= e e)           ; exactly two expressions
id          ::= a non-NIL symbol | a non-negative integer
objective   ::= NIL | (:minimize e) | (:maximize e)
e           ::= real | name | (+ e…) | (- e e…) | (* e…) | (/ e d…)
```

- **Numbers.** A rational is taken as it is. A float is read as `(rational x)`. A float infinity or NaN, and a complex number, are an `optimize-syntax-error`.
- **Linear only.** `(* e…)` may have at most one factor that mentions a variable; every `d` in `(/ e d…)` must be constant and non-zero. `(+)` is 0, `(*)` is 1, `(- e)` negates, `(/ e)` is the reciprocal of a constant `e`, as in CL. Constant sub-expressions fold: `(* 2 (+ 1 1) x)` is `4x`. Anything else (a product of two variables, a variable in a divisor, an unknown operator, `(square e)`) is an `optimize-syntax-error`.
- **Variables are free** unless bounded: no implied `x >= 0`. `:lower` / `:upper` are real numbers or NIL (no bound). `lower > upper` is not a syntax error; the problem is infeasible. A duplicate name, a name used in an expression but not declared, an unknown key or an unknown kind is an `optimize-syntax-error`. `:kind :integer` is data in 0.1.0: no OP0 backend solves it (see `optimize-unsupported`). `:boolean` arrives with OP3.
- **Ids.** A constraint written `(:constraint id relation)` has that id. A bare relation has its 0-based position in `:constraints` as id. Ids must be distinct (`eql`), explicit and positional together; a clash is an `optimize-syntax-error`. A bound has the id `(:lower name)` or `(:upper name)`. Ids are compared with `equal`.
- **Not in 0.1.0** (each an `optimize-syntax-error` until its slice): `:strength` in a constraint, `(:lex …)`, quadratic terms, and the keys `:levels` and `:violation` in a `read-problem` form (as any key other than `:variables`, `:constraints`, `:objective`). `make-problem` has no such keyword arguments.

### Surface (0.1.0)

Package `optimize-protocol`, nickname `stack-optimize`. No dependencies.

```lisp
;; the problem (immutable)
(make-problem &key variables constraints objective) → problem   ; validates everything; optimize-syntax-error
(problem-variables p) (problem-constraints p) (problem-objective p)   ; the forms as given
(problem-form p)   → (:problem :variables V :constraints C :objective O) ; V C O as given
(read-problem form) → problem        ; the inverse; keys in any order, a missing key is NIL
(variable-name v) (variable-lower v) (variable-upper v) (variable-kind v)   ; of a variable form; bounds as rationals or NIL

;; normal forms
(linear-form e) → terms, constant    ; terms: ((name . coefficient) …), order of first occurrence, no zero coefficients
(problem-rows p) → ((id relation terms rhs) …)
   ;; one row per constraint, in order: lhs - rhs as a linear form, constant moved right: Σ terms REL rhs.
   ;; then, per variable in order, ((:lower x) >= ((x . 1)) L) and ((:upper x) <= ((x . 1)) U) where bounded.
(problem-objective-terms p) → sense, terms, constant   ; sense :minimize | :maximize | NIL (no objective: NIL NIL 0)
(problem-requirements p) → (:linear) | (:linear :integer)
(restrict-problem p ids) → problem   ; same variables, kinds and objective; its rows are exactly p's rows
                                     ; whose id is in IDS (equal), same ids, same order. Unknown ids are ignored.

;; solving
*optimize-backend*                   ; NIL until a backend system is loaded or the caller binds it
(default-backend) → *optimize-backend*
(solve problem &key backend budget) → solution
(infeasible-core problem &key backend (minimal t)) → ids, infeasible-p
(check-certificate problem certificate) → T | NIL, reason

;; solutions (immutable)
(solution-problem s) (solution-status s)       ; :optimal :infeasible :unbounded :budget
(solution-values s)      ; ((name . value) …) every variable, declaration order; NIL unless :optimal
(solution-value s name)  ; → value, T | NIL, NIL
(solution-objective s)   ; the objective at the values, its constant included; NIL unless :optimal with an objective
(solution-duals s)       ; ((row-id . dual) …) non-zero duals only, in row order; NIL unless :optimal
(solution-certificate s) ; data, see below; NIL when the backend gave none
(solution-exact-p s)

;; for backends
(backend-solve backend problem &key budget) → solution          ; GF
(backend-capabilities backend) → list                           ; GF; subset of (:linear :integer :exact :duals :certificate :core)
(backend-infeasible-core backend problem &key minimal) → ids, infeasible-p   ; GF with a default method
(make-solution problem status &key values duals multipliers ray (exact-p t)) → solution
(signal-budget-exceeded budget) → further steps | NIL
(use-backend backend &optional condition)                       ; invokes the restart, as cl:use-value does
```

**`solve`.** The backend is `:backend`, else `(default-backend)`; none is an `optimize-no-backend`. If `(problem-requirements p)` is not a subset of `(backend-capabilities b)`, `solve` signals `optimize-unsupported` before the backend runs. Both conditions offer the restart `use-backend` (one argument, a backend), and the checks run again on the backend it gives. `budget` is NIL or a non-negative integer. The value is what `backend-solve` returns. A problem with no objective is solved as a feasibility problem: any feasible point is `:optimal`, `solution-objective` is NIL.

**Statuses are values.** `:infeasible` and `:unbounded` are normal answers, not conditions.

**Budget.** A step is one iteration of the backend's main loop: one simplex iteration (the last one, which proves the answer, included), one candidate examined in the reference backend. Every solve takes at least one step, so `:budget 0` always runs out. Before a step that would pass the budget the backend calls `(signal-budget-exceeded budget)`. It signals `optimize-budget-exceeded` (a `condition`, not an error, with `signal`) inside a `store-value` restart. `(store-value n)` with a positive integer allows `n` further steps and the solve goes on; the function then returns `n`. With no handler it returns NIL and the backend returns a `:budget` solution (no values, no certificate). `timeout` and `hint` are not in 0.1.0.

**Duals.** The dual of a row is the rate of change of the optimal objective, in the problem's own sense, per unit of the row's right-hand side. With bounds as rows every variable is free, so for objective coefficients `c`, rows `a_i · x REL b_i` and duals `y`: `Σ y_i a_i = c` exactly, and `Σ y_i b_i + constant` is the optimal objective. Signs: under `:minimize`, `y >= 0` on `>=` rows and `y <= 0` on `<=` rows; under `:maximize` the reverse; free on `=` rows. No objective counts as minimising 0.

**Certificates** are plain data. Entries equal to zero may be left out of `:duals`, `:multipliers` and `:ray`; `:values` lists every variable.

```lisp
(:optimal    :values ((name . v) …) :duals ((row-id . y) …))
(:infeasible :multipliers ((row-id . y) …))                 ; Farkas
(:unbounded  :values ((name . v) …) :ray ((name . d) …))
```

`check-certificate` uses exact rational arithmetic, no backend and no search. It returns T, or NIL and a reason:

| Claim | Accepted when | Reasons |
|---|---|---|
| `:optimal` | the values satisfy every row (`:infeasible-point`); the dual signs are right (`:dual-sign`); `Σ y_i a_i = c` for every variable (`:stationarity`); `c · x = Σ y_i b_i` (`:duality-gap`) | in that order |
| `:infeasible` | `y >= 0` on `<=` rows, `y <= 0` on `>=` rows (`:dual-sign`); `Σ y_i a_i = 0` for every variable and `Σ y_i b_i < 0` (`:not-a-contradiction`) | |
| `:unbounded` | the values satisfy every row (`:infeasible-point`); the ray keeps every row: `a · d <= 0` on `<=`, `>= 0` on `>=`, `= 0` on `=` (`:not-a-ray`); `c · d < 0` under `:minimize`, `> 0` under `:maximize`, never without an objective (`:not-improving`) | |
| any | the data has that shape, names every variable once in `:values`, and uses only known variables and row ids, each once (`:malformed`); the problem needs only `:linear` (`:unsupported`) | checked first |

**`make-solution`** is how a backend answers. It normalises (values in declaration order; duals and multipliers in row order, zeros dropped; ray in declaration order, zeros dropped), computes `solution-objective` itself, and builds the certificate: `:optimal` when `:duals` is supplied (NIL included), `:infeasible` when `:multipliers` is supplied, `:unbounded` when both `:values` and `:ray` are. `:optimal` needs a value for every variable, else `optimize-error`. It does not check the answer; `check-certificate` does.

**`infeasible-core`** runs the same backend checks as `solve`. Feasible (`:optimal` or `:unbounded`): `NIL, NIL`. Infeasible: a list of row ids in row order and T, such that `(restrict-problem p ids)` is infeasible. With `:minimal t` (the default) the core is irreducible: without any one of its ids the rest is feasible. "A smallest set" in the sketch would be NP-hard; irreducible is the contract. With `:minimal nil` any infeasible subset will do. The default method of `backend-infeasible-core` starts from the rows with a non-zero Farkas multiplier (all rows when the backend gives no certificate) and, for `:minimal t`, drops rows one by one while the rest stays infeasible. A backend with `:core` has its own method.

**Capabilities.** `:linear` real variables and linear rows; `:integer` integer variables; `:exact` rational answers; `:duals` every `:optimal` answer has duals; `:certificate` every `:optimal`, `:infeasible` and `:unbounded` answer has a certificate; `:core` its own core method. `(default-backend)` is `*optimize-backend*` in 0.1.0; picking among registered backends by requirement waits for a second real backend.

### Conditions

| Condition | Is | Readers | Restart |
|---|---|---|---|
| `optimize-error` | `error` | | |
| `optimize-syntax-error` | `optimize-error` | `optimize-syntax-error-form` (the offending form), `optimize-syntax-error-reason` (a string) | |
| `optimize-no-backend` | `optimize-error` | | `use-backend` |
| `optimize-unsupported` | `optimize-error` | `optimize-unsupported-backend`, `optimize-unsupported-missing` (the capabilities it lacks) | `use-backend` |
| `optimize-budget-exceeded` | `condition` | `optimize-budget-exceeded-budget` | `store-value` |

### Systems and tests

- `optimize-protocol`: the above. Files under `src/`.
- `optimize-protocol/conformance` (package `optimize-protocol/conformance`, `tests/conformance/`): the suite every backend runs on itself, `(run-conformance backend) → boolean`, and `reference-backend`, the oracle. It uses only the protocol's exports. The reference backend turns the rows into standard form (`x = x⁺ - x⁻`, slacks) and enumerates basic solutions with exact Gaussian elimination: optimum, unboundedness (a second enumeration over the normalised recession cone), duals and Farkas multipliers (enumeration over the dual system). Capabilities `(:linear :exact :duals :certificate)`. Exponential; for problems of a few variables. Also exported for backend tests: `random-problem`.
- `optimize-protocol/tests`: the protocol's own tests, and the conformance suite on `reference-backend`.

The conformance suite checks, on the backend under test: statuses and optima of fixed problems; equality of status and optimal objective with the reference on generated problems (`deftest-parametrize` over seeds); every `:optimal`, `:infeasible` and `:unbounded` answer carries a certificate that `check-certificate` accepts when the backend declares `:certificate`; duals on non-degenerate problems when it declares `:duals`; irreducible cores; exact `1/3`; budget and `store-value`.

### optimize-backend-simplex 0.1.0

Package `optimize-backend-simplex`. Depends on `optimize-protocol` only.

```lisp
(make-instance 'simplex-backend)
(backend-capabilities b) → (:linear :exact :duals :certificate)
(simplex-backend-statistics b) → (:iterations n :pivots n)     ; of the last solve on B
```

- Exact rational arithmetic throughout: no floats, no tolerance.
- The method is the backend's choice (tableau or revised, two phases or big-M free), under these requirements: it terminates on degenerate problems (Bland's rule or a lexicographic rule; Beale's cycling example is in the tests), handles free variables, bounds, equalities, redundant and constant rows, and returns duals and a certificate with every `:optimal`, a Farkas certificate with every `:infeasible`, a point and a ray with every `:unbounded`.
- Budget: one step per simplex iteration, as above.
- Loading the system sets `*optimize-backend*` to a `simplex-backend` when it is NIL.
- Tests: the protocol's conformance suite on a `simplex-backend`; Beale's example; status and optimum equal to the reference backend on generated problems; larger generated problems (beyond the reference's reach) whose certificates `check-certificate` accepts; statistics.
- Warm starts, a dual simplex and sessions arrive with OP1; integer variables with OP3.

### As built (2026-12-24)

- Both repositories were built with team-solve from this section: the tests first (optimize-protocol: 266 protocol tests and 152 conformance tests; optimize-backend-simplex: 173 tests plus the conformance suite), then the implementations.
- The simplex backend keeps the protocol's form: one dictionary row per protocol row (bounds are rows, variables are free), no column splitting and no artificial variables. Feasibility uses the smallest-index rule of Dutertre and de Moura, then primal simplex with Bland's rule. `iterations = pivots + 1` on every answered solve.
- Measured by the demo (SBCL 2.6.11, Windows x86-64, generated feasible and bounded problems, variables x constraints): 10 x 10 in 0.2 ms, 20 x 20 in 12 ms, 30 x 40 in 0.09 s, 40 x 60 in 1.2 s, 60 x 80 (200 rows with bounds, 808 iterations) in 5.4 s. Checking a certificate takes at most 12 ms. This answers open question 2 for one-shot solves: exact rationals are fine up to about a hundred rows and too slow beyond, until [optimize-backend-simplex#3](https://github.com/egao1980/optimize-backend-simplex/issues/3). "Some thousands of constraints" in the Backends table is not reached.
- Open after OP0: [optimize-protocol#2](https://github.com/egao1980/optimize-protocol/issues/2) (the `use-backend` restart is not associated with its condition), [optimize-backend-simplex#2](https://github.com/egao1980/optimize-backend-simplex/issues/2) (statistics after a failed call).

### Where 0.1.0 departs from the sketch

| Sketch | 0.1.0 | Why |
|---|---|---|
| `make-problem … levels violation`, `:strength`, `(:lex …)`, quadratic objectives, `solution-violations`, sessions | absent; the syntax is refused | OP1 and OP2 |
| `solve … timeout hint` | `budget` only | a timeout and a warm-start hint belong with sessions (OP1) |
| `:kind :boolean` | `:real` and `:integer` | `:boolean` with the SAT bridge (OP3) |
| `(default-backend)` "picks by what the problem needs" | returns `*optimize-backend*` | one real backend exists; a registry waits for the second |
| `infeasible-core`: "a smallest set" | an irreducible set | smallest is NP-hard; irreducible is what the test asks ("removing any one makes the rest feasible") |
| core of "required constraints" | row ids, bounds included as `(:lower x)` / `(:upper x)` | a bound can be half of a conflict; Farkas multipliers need an id for it |
| `linear-form` → "alist, constant" | two values | |
| `problem-rows`, `problem-objective-terms`, `problem-requirements`, `restrict-problem`, `variable-*` | added | the normal form backends, the checker and core tests share |
| `make-solution`, `signal-budget-exceeded`, `backend-infeasible-core`, `use-backend`, `optimize-no-backend` | added | the backend side of the protocol |
| `optimize-budget-exceeded` | a non-error `condition`; unhandled, the answer is a `:budget` solution | statuses are values; as sat-protocol's `sat-budget-reached` |
| `backend-session`, capability `:sessions`, `:quadratic` | absent | OP1, OP2 |
| reference backend "in the protocol's tests" | in `optimize-protocol/conformance`, a published secondary system | backend repos run the suite and compare with the oracle, as with `sat-protocol/conformance` |

---

## OP1 contract: optimize-protocol 0.2.0, optimize-backend-cassowary 0.1.0

This section is the contract for slice OP1 ([cl-stack#1081](https://github.com/egao1980/cl-stack/issues/1081)). It adds to the OP0 contract; what OP0 fixed stays as it is unless a line here says otherwise. Where it differs from the sketch, this section decides for 0.2.0. Everything here is a locked decision.

### Problem grammar (0.2.0)

```
constraint  ::= relation | (:constraint id relation) | (:constraint id relation :strength strength)
strength    ::= :required | level | (level weight)      ; weight: a positive real, default 1
level       ::= one of the problem's levels
id          ::= a non-NIL symbol | a non-negative integer | (:edit name)   ; name: a declared variable
objective   ::= NIL | single | (:lex single single…)    ; at least one; no nesting
single      ::= (:minimize e) | (:maximize e)
levels      ::= NIL | a non-empty list of distinct non-NIL symbols, none of them :required, strongest first
```

- **Levels.** `make-problem` and `read-problem` take `:levels`. NIL means the default, `(:strong :medium :weak)`. A level a constraint names that the problem does not have, a weight that is not a positive real, `(level weight extra)`, a malformed `:levels` and any key after the relation other than `:strength` are an `optimize-syntax-error`. A float weight is read as `(rational x)`.
- **Required and soft.** A constraint with no strength, or `:strength :required`, is required, as in 0.1.0. Any other constraint is soft. Bounds are required.
- **Violation.** At a point `x` a soft row `a · x REL b` is violated by `|a · x - b|` for `=`, `max(0, a · x - b)` for `<=` and `max(0, b - a · x)` for `>=`. The total of a level is the sum of weight times violation over its rows.
- **Optimal.** Among the points that satisfy the required rows, an optimal point minimises, lexicographically: the total of the first level, then of each next level, then each objective in order in its own sense. So no amount of a weaker level outweighs a stronger one, soft constraints come before the objective, and inside a level weights compare. `:infeasible`: the required rows cannot hold together (soft rows never make a problem infeasible). `:unbounded`: an objective is unbounded on the points where everything before it is at its optimum.
- **`(:edit name)`** is an id like any other in a problem. Sessions use it for edit variables.
- **Not in 0.2.0** (each an `optimize-syntax-error` until its slice): quadratic terms, the key `:violation`, `:kind :boolean`.

### Surface added in 0.2.0

```lisp
;; the problem
(make-problem &key variables constraints objective levels) → problem
(problem-levels p)          ; the levels in force, strongest first: (:strong :medium :weak) when none were given
(problem-form p)            ; as 0.1.0; ends with :levels L only when levels were given
(read-problem form)         ; takes :levels

;; normal forms
(problem-rows p)            ; the required rows, then the bounds: no soft rows. Unchanged for a 0.1.0 problem
(problem-soft-rows p) → ((id relation terms rhs level weight) …)   ; the soft rows, in constraint order
(problem-objective-stages p) → ((sense terms constant) …)   ; one per objective in order; NIL without one
(problem-objective-terms p) ; as 0.1.0; of a :lex objective, its first
(problem-requirements p)    ; (:linear), then :integer, :strengths (a soft row), :lex (a :lex objective) as they apply
(restrict-problem p ids)    ; keeps a soft constraint whose id is in IDS, with its strength; keeps the levels
(problem-satisfied-p p values) → T | NIL, the id of the first row of (problem-rows p) that does not hold
(problem-violations p values) → ((id . amount) …)   ; soft rows with a positive violation, constraint order, unweighted
(problem-violation-totals p values) → (total …)     ; one per level, strongest first
   ;; VALUES: ((name . number) …) with every variable; a missing one is an optimize-error

;; solutions
(solution-violations s)     ; (problem-violations p values); NIL unless :optimal
(solution-objective s)      ; of a :lex objective: a list, one number per objective

;; sessions
(make-session problem &key backend) → session
(session-backend s)
(session-problem s) → problem           ; the problem as it stands, data
(add-constraint s constraint) → id      (remove-constraint s id) → T
(add-variable s variable) → name        (remove-variable s name) → T
(add-edit-variable s name &optional (strength :strong)) → name
(remove-edit-variable s name) → T
(session-edit-variables s) → ((name strength value) …)   ; in order of adding; value NIL until suggested
(suggest-value s name number) → the value as a rational
(update s &key budget) → delta, status  ; delta: ((name old new) …)
(session-status s)          ; the status of the last update; NIL before the first
(session-values s)          ; ((name . value) …), declaration order
(session-value s name)      ; → value, T | NIL, NIL
(session-solution s)        ; → solution of the last update; NIL before it and after a change (0.12.0)
(session-infeasible-core s &key (minimal t)) → ids, infeasible-p

;; for backends
session                                  ; class; a backend with :sessions subclasses it
(backend-session backend problem) → session   ; GF with a default method
(session-change session change)          ; GF
(session-solve session &key budget) → status, values [, solution]   ; GF; the solution since 0.12.0
;; capabilities gain :strengths :lex :sessions

;; conditions
optimize-session-error                   ; an optimize-error
   optimize-session-error-session, -reason (a keyword), -datum
```

**Solutions.** `make-solution` computes `solution-violations` and the `:lex` objective list from the values, as it computes the objective. For a problem that requires `:strengths` or `:lex`, an `:optimal` answer has no duals and no certificate in 0.2.0 (`make-solution` ignores `:duals` and `:ray` for it) and an `:unbounded` answer has no certificate; an `:infeasible` answer keeps its Farkas certificate, over the required rows and bounds. `check-certificate` on such a problem checks an `:infeasible` claim against `(problem-rows p)` and refuses the other claims with `:unsupported`. The capabilities `:duals` and `:certificate` promise what they did for problems that require only `:linear`, and the Farkas certificate for every `:infeasible` answer.

**`solve` and the stages.** The checks of 0.1.0 run with one change: `:strengths` and `:lex` are never missing. When the backend declares them it gets the problem as it is. When it lacks either one that the problem requires, the protocol solves the problem by stages through the same backend: it calls `backend-solve` on problems that require neither `:strengths` nor `:lex` (only `:linear` for a problem of real variables) (the required rows; then one stage per level that has soft rows, with error variables; then one per objective), each stage holding the earlier ones at their optimum. So every `:linear` backend, the reference and the 0.1.0 simplex included, answers problems with strengths and `:lex` objectives exactly. How many problems the backend sees, and their names, is the protocol's business. `budget` is passed to each stage; a stage that answers `:budget` ends the solve with `:budget`. The answer is a solution of the original problem: its status, values for its variables, `solution-exact-p` of the backend's answers, and the backend's Farkas certificate when the required rows are infeasible. `optimize-unsupported-missing` lists what is missing after that rule (`:integer` on a backend without it; never `:strengths` or `:lex`).

**`infeasible-core`** looks at the required rows and bounds only. `backend-infeasible-core` is called with the required part of the problem: the same variables, the required constraints, no soft constraints, no objective. The checks run on that part.

**Sessions.** A session is a problem that changes, and the last answer to it.

- **`make-session`** takes the backend as `solve` does (`optimize-no-backend`, `use-backend`). A backend that declares `:sessions` must itself declare everything the problem requires, `:strengths` and `:lex` included (the stages are not used inside a native session), else `optimize-unsupported` (restart `use-backend`). A backend without `:sessions` gets the protocol's re-solving session after the checks of `solve`: each `update` is a `solve` of `session-problem`. So sessions work on every backend; `:sessions` says they are incremental. `make-session` does not solve.
- **Changes are checked like the problem.** Whatever `make-problem` would refuse in the changed problem is an `optimize-syntax-error` (an unknown variable in a constraint, a duplicate id or name, an unknown level). Other misuse is an `optimize-session-error` with a reason: `:unknown-constraint`, `:unknown-variable`, `:variable-in-use`, `:not-an-edit-variable`, `:already-an-edit-variable`; the datum is the id or name given. A change that would need a capability a `:sessions` backend lacks is an `optimize-unsupported`. An operation that signals leaves the session as it was. A change never signals because the problem became infeasible: that is the status of the next `update`.
- **`add-constraint`** takes a constraint form and returns its id. A bare relation gets the smallest non-negative integer greater than every integer id the session has had (the initial problem's positional ids included). **`remove-constraint`** takes the id of a constraint (`equal`). The id of a bound, of an edit variable or of nothing is `:unknown-constraint`.
- **`add-variable`** takes a variable form, bounds included. **`remove-variable`**: `:unknown-variable`; `:variable-in-use` while a constraint or an objective mentions it or it is an edit variable.
- **Edit variables.** `(add-edit-variable s name strength)` says the consumer will suggest values for `name`. The strength is a level or `(level weight)`; `:required`, and a level the problem does not have (the default `:strong` under other levels included), is an `optimize-syntax-error`. A name that is not a variable of the session is `:unknown-variable`. `:already-an-edit-variable` when the id `(:edit name)` is in use, by an edit variable or a constraint. `(suggest-value s name number)` sets the wish: from then on the session's problem has the soft constraint `(:constraint (:edit name) (= name value) :strength S)`, and a later suggestion replaces the value. The number is read as constants are. Before the first suggestion an edit variable adds nothing. `remove-edit-variable` drops the wish.
- **`session-problem`** is a fresh problem, equal as `problem-form` data to the one a caller would write: the variable forms as given, in order of declaration and then of adding; every constraint written `(:constraint id relation)` with `:strength S` as given when it is soft, the initial ones in order, then the added ones in order of adding; then one constraint per edit variable with a wish, in order of `add-edit-variable`; the objective and the levels of the initial problem. The objective of a session does not change in 0.2.0.
- **`update`** solves the problem as it stands. When the status is `:optimal`, `session-values` becomes an optimal point of `session-problem`, and the delta lists `(name old new)` for exactly the variables whose value is not `=` to the one before, in declaration order; `old` is NIL for a variable that had no value (the first update, a variable added since). A removed variable leaves `session-values` at the change and is not in a delta. When the status is `:infeasible`, `:unbounded` or `:budget` the delta is NIL and the values stay: the last layout that worked is still there. `session-status` is the status of the last update. `session-values` is NIL before the first `:optimal` update, and is in the order of the session's variables whatever order the backend answered in. Which optimal point a session holds, when there are several, is the backend's choice and may depend on the history; what is promised is that an update right after an `:optimal` update, with no change between them, has an empty delta.
- **`session-solution`** (0.12.0) is the answer of the last `update` as a solution of the problem it solved, without another solve, so that `check-certificate` and the acceptance criteria look at what the session shows. It is the solution `session-solve` returned as its third value, or one made from the status and the values. `NIL` before the first `update` and after a change until the next.
- **`session-infeasible-core`** is `(infeasible-core (session-problem s) :backend (session-backend s) :minimal minimal)`.

**For a backend with `:sessions`.** `(backend-session backend problem)` returns a fresh instance of its subclass of `session`; the default method returns the re-solving session. The protocol keeps the problem, the wishes and the values in its own part of the session and does all the checking. The backend sees changes as data, after they were accepted, through `(session-change session change)`:

```lisp
(:add-variable name)                             ; its bounds follow as rows
(:remove-variable name)                          ; its bound rows were removed before
(:add-row id relation terms rhs level weight)    ; level NIL: required. Bounds: (:lower x) / (:upper x). A wish: ((:edit x) = ((x . 1)) value level weight)
(:remove-row id)
(:set-rhs id rhs)                                ; a new value for a wish that has a row
```

`make-session` sends the initial problem the same way: every variable in order, each followed by its bound rows (lower, then upper), then every constraint row in constraint order. Each later operation sends its changes when it is called, not at `update`. The weight of a required row is NIL. The objective stages and the levels are read from the problem given to `backend-session`. `session-change` does not signal for an infeasible problem. `(session-solve session &key budget)` is called by `update` and returns the status and, when `:optimal`, an alist with a value for every variable of the session; the protocol computes the delta. Budget: as in `solve`, with `signal-budget-exceeded`; after a `:budget` answer the session is still usable and the next `update` goes on.

### Conformance (0.2.0)

`run-conformance` gains, for every backend (through the stages and the re-solving session where the backend does not declare the capability): fixed problems with strengths worked out by hand (a level beats any weight below it; weights inside a level; custom levels; soft inequalities; a soft row that cannot be met; required rows infeasible under soft ones); `:lex` objectives; generated problems with strengths compared with the reference by status, violation totals and objectives; sessions (scripted and generated sequences of add, remove, suggest and update, each update compared with a fresh solve of `session-problem` by the reference in status, violation totals and objectives, with values that satisfy the required rows; deltas that agree with `session-values` before and after; an empty delta when nothing changed; values kept across an infeasible update; a session's core; budget in `update`). The reference backend stays `(:linear :exact :duals :certificate)`: the protocol's own tests thereby cover the stages and the re-solving session. Generators that backend tests need are exported from `optimize-protocol/conformance`.

### optimize-backend-cassowary 0.1.0

Package `optimize-backend-cassowary`. Depends on `optimize-protocol` 0.2.0 only.

```lisp
(make-instance 'cassowary-backend)
(backend-capabilities b) → (:linear :exact :strengths :lex :sessions)
(cassowary-session-statistics session) → (:pivots n :rows n :columns n)   ; pivots: all since the session was made
```

- The Cassowary method: one tableau kept across changes, error variables per soft row, an objective row whose coefficients are ordered per level (compared lexicographically, never folded into one large weight), a dual simplex step after a wish or a right-hand side changed, primal steps after a row was added. Exact rationals throughout. A level is never traded for a weaker one whatever the weights (a weight of `10^30` is in the tests).
- Adding and removing rows and variables and changing a wish do not rebuild the tableau. An `update` with nothing changed since an `:optimal` update makes no pivot.
- Required rows that cannot hold: the session answers `:infeasible` at `update`, keeps working, and answers `:optimal` again once a change removes the conflict.
- Objectives, single and `:lex`, come after the levels; an unbounded one is `:unbounded`.
- `backend-solve` is a session used once. No duals and no certificates in 0.1.0 (it does not declare them); the default core method serves `infeasible-core`.
- It terminates on degenerate problems (Beale's example is in the conformance suite's reach through `backend-solve`).
- `:rows` and `:columns` of the statistics are the size of the tableau as it stands; only their shape is contract. "No certificates" includes `:infeasible` answers in 0.1.0.
- Budget: one step per pivot, and at least one per `update` and per `backend-solve`.
- Loading the system sets `*optimize-backend*` to a `cassowary-backend` when it is NIL.
- Tests: the protocol's conformance suite on a `cassowary-backend`; layout sessions (a row of panels with required, `:strong`, `:medium` and `:weak` constraints, a divider dragged by `suggest-value`, a window width that changes, an impossible width and its core by constraint id); generated session scripts beyond the reference's reach compared with re-solving sessions on `optimize-backend-simplex` (a test dependency) in status, violation totals and objectives; statistics.

### Where 0.2.0 departs from the sketch and the OP1 row

| Sketch or slice table | 0.2.0 | Why |
|---|---|---|
| `make-problem … (violation :absolute)` | no `:violation` key | only absolute violation exists until OP2; the key arrives with its second value |
| the objective and soft constraints | soft levels first, then the objective(s) | a soft constraint is a constraint first; Cassowary has no other objective, and a layout has none |
| `solution-duals`, certificates | none for `:optimal` answers of problems with strengths or `:lex` | a lexicographic optimum has one dual solution per stage; a checkable form for it is not designed yet. Infeasibility keeps its Farkas certificate |
| `solve … timeout hint` | still `budget` only | a session is the warm start; a timeout waits for a consumer |
| "Sessions on the simplex backend by warm start" | sessions on every backend by re-solving, in the protocol; no change to the simplex backend's solver | a warm start needs the dual simplex and the speed work of [optimize-backend-simplex#3](https://github.com/egao1980/optimize-backend-simplex/issues/3); the re-solving session gives the same answers and is the oracle the Cassowary backend is tested against |
| strengths need a backend that has them | any `:linear` backend, by stages in the protocol | exact, and it makes the reference backend the oracle for strengths with no second implementation |
| `(add-edit-variable session name strength)` | strength optional, default `:strong`; `remove-edit-variable`, `session-edit-variables` added | Cassowary's default; a session must be able to end an edit and show its wishes |
| edit variables | data in the problem: `(:constraint (:edit x) (= x v) :strength S)` | `session-problem` must say everything `update` solves |
| `update` → delta, status | the same, with `old` NIL for a first value, and the values kept when the status is not `:optimal` | ui.md: "the last feasible layout stays" |
| `(default-backend)` picks by need | still `*optimize-backend*` | choosing between simplex and Cassowary by problem is the caller's knowledge (one-shot or interactive); a registry waits for the native backends |
| Cassowary "doubles as an option" | exact only | to be measured first |
| `backend-session` only | `session` class, `session-change`, `session-solve`; checking and deltas in the protocol | one validation and one delta rule for all backends |
| `problem-soft-rows`, `problem-objective-stages`, `problem-levels`, `problem-satisfied-p`, `problem-violations`, `problem-violation-totals`, `session-*` readers, `session-infeasible-core`, `optimize-session-error` | added | what backends, tests and the layout consumer need |
| Demo "as the terminal is resized" | a scripted sequence of sizes and a dragged divider | runs unattended and on every platform |
| the window width in a layout | a required constraint replaced at each size, not an edit variable | a wish is soft, so a window too narrow could never be `:infeasible` |

### As built (OP1, 2026-12-24)

- Both were built with team-solve from this section, tests first. optimize-protocol: 527 own tests (262 before) and 303 conformance tests (152 before). optimize-backend-cassowary: 143 own tests and the conformance suite. Four rows of 0.1.0 refusal tests were changed because 0.2.0 accepts those forms.
- **Stages.** Stage 0 is the required part under the caller's ids, so a Farkas certificate names the caller's rows. Then one stage per level that has soft rows (a pair of error variables per soft `=` row, one per inequality), then one per objective; each finished stage is held with an equality. A level whose total is 0 becomes required rows for the later stages.
- **Sessions in the protocol.** `add-constraint` and `add-variable` validate by building the changed problem ([optimize-protocol#4](https://github.com/egao1980/optimize-protocol/issues/4): O(size) per add); `suggest-value`, the removals and the bookkeeping of `update` do not. A change that needs a capability the backend lacks is an `optimize-unsupported` without the `use-backend` restart (a session keeps its backend). `remove-variable` also refuses a variable named by an `(:edit name)` id.
- **The Cassowary backend.** Every row carries a marker column and its twin; a required row's error costs 1 at an internal position ahead of the levels, and `:infeasible` is "that position is optimal and positive", so recovery needs no special case. Changes never pivot; all pivots happen in `update` (dual steps after a wish moved, primal steps by Bland's rule position by position after rows changed).
- **Measured** by the demo (SBCL 2.6.11, Windows x86-64) on a row of N panels (2N variables; 2N+1 required, N-1 `:medium`, N `:weak` constraints and one `:strong` wish), one `suggest-value` and `update` per pointer move:

  | panels | constraints | Cassowary, per move | pivots per move | simplex re-solving, per move |
  |---|---|---|---|---|
  | 3 | 13 | 0.007 ms | 0.13 | 0.15 ms |
  | 10 | 41 | 0.024 ms | 0.24 | 1.4 ms |
  | 30 | 121 | 0.097 ms | 0.31 | 21 ms |
  | 100 | 401 | 1.5 ms | 1.0 | 505 ms |

  This answers open question 2 for layout: exact rationals keep a 400-constraint layout far inside a 16 ms frame on the Cassowary backend. What is slow is opening and explaining: the first `update` of a 100-panel session takes 3.3 s ([optimize-backend-cassowary#1](https://github.com/egao1980/optimize-backend-cassowary/issues/1)) and `session-infeasible-core` 2.3 s at 201 required rows ([optimize-backend-cassowary#2](https://github.com/egao1980/optimize-backend-cassowary/issues/2)).
- Open after OP1: the two above; [optimize-protocol#4](https://github.com/egao1980/optimize-protocol/issues/4); [optimize-protocol#5](https://github.com/egao1980/optimize-protocol/issues/5) (the kind of a variable in the change stream; stage holds on a float backend, for OP3 and OP5a).

---

## OP2 contract: optimize-protocol 0.3.0, optimize-backend-qp 0.1.0

This section is the contract for slice OP2 ([cl-stack#1111](https://github.com/egao1980/cl-stack/issues/1111)). It adds to the OP0 and OP1 contracts; what they fixed stays as it is unless a line here says otherwise, and every 0.2.0 caller keeps working. Where it differs from the sketch, this section decides for 0.3.0. Everything here is a locked decision.

### Problem grammar (0.3.0)

```
single      ::= (:minimize q) | (:maximize q)
q           ::= real | name | (+ q…) | (- q q…) | (* q…) | (/ q d…) | (square q)   ; degree at most 2
relation    ::= (<= e e) | (>= e e) | (= e e)           ; e: a q whose normal form has no quadratic term
violation   ::= NIL | :absolute | :squared | ((level kind)…)   ; kind: :absolute | :squared
```

- **Degree.** A number has degree 0, a name degree 1. `+` and `-` have the largest degree of their arguments, `(* q…)` the sum, `(/ q d…)` that of `q` (every `d` is constant and non-zero, as before), `(square q)` twice that of `q`; it takes exactly one argument, and `square` is recognised by its name in any package. The degree is read off the form, before anything cancels. A degree above 2 (`(* x y z)`, `(square (square x))`, `(square (* x y))`, and `(* x y (- z z))` although its value is 0) and `(square)` or `(square a b)` are an `optimize-syntax-error`. So `(square (- x 3))`, `(* x y)`, `(* (+ x 1) (- y 2))` and `(* 1/2 (square x))` are quadratic expressions; `(square 3)` is the constant 9.
- **Normal form.** A quadratic expression is `Σ q_xy · x · y + Σ c_x · x + k`: the coefficient of `x · y` is the whole coefficient of that product (`(* x y)` and `(* y x)` are one term; `(square (+ x y))` has the coefficient 2 on `x · y`), and the coefficient of `x · x` is that of `x²`. There is no factor 1/2 in the convention. Terms that cancel are dropped: `(- (square x) (* x x))` is 0 and linear.
- **Quadratic terms are for objectives.** In `linear-form` and in each side of a relation, an expression whose normal form keeps a quadratic term is an `optimize-syntax-error`, as before; one whose quadratic terms cancel is now linear there (`(<= (- (square x) (* x x) y) 1)` is a row; `(<= (* x y) (* y x))` is refused, each side being read on its own). Quadratic constraints are not in 0.3.0.
- **Violation.** `make-problem` and `read-problem` take `:violation`. NIL and `:absolute` mean what 0.2.0 does. `:squared` makes every level squared. A list gives the kind per level, `((:weak :squared))`; a level it does not name is `:absolute`. A kind other than the two, a level the problem does not have, a level named twice and a malformed entry are an `optimize-syntax-error`.
- **The total of a squared level** is the sum of weight times the *square* of the violation over its rows; the violation of a row is what 0.2.0 defines. The total of an absolute level is as before. Nothing else in "Optimal" changes: the levels strongest first, then the objectives in order, compared lexicographically. So a squared level spreads its error over its rows (weights `w` leave errors in proportion `1/w` where the rows compete for one quantity), an absolute level puts it on as few rows as it can, and a problem may have both.
- **Convex.** A `:minimize` objective is convex when its quadratic part is positive semidefinite (`Σ q_xy d_x d_y >= 0` for every direction `d`); a `:maximize` objective when it is negative semidefinite. Linear objectives and the totals of levels are always convex. A problem with an objective that is not convex is still a problem: it can be built, printed and read. What it requires (`:nonconvex`) no backend of this slice has.
- **Not in 0.3.0** (each an `optimize-syntax-error` until its slice): quadratic terms in constraints, `(expt e n)`, `:kind :boolean`.

### Surface added in 0.3.0

```lisp
;; the problem
(make-problem &key variables constraints objective levels violation) → problem
(problem-violation p) → ((level . kind) …)   ; every level in force, strongest first; kind :absolute | :squared
(problem-form p)            ; as 0.2.0; ends with :violation V, as given, only when a non-NIL one was given (after :levels)
(read-problem form)         ; takes :violation

;; normal forms
(quadratic-form q) → quadratic, terms, constant
   ;; quadratic: (((x . y) . coefficient) …), no zero coefficients. Names are ranked by first occurrence in Q,
   ;; read left to right; a pair has its earlier name first; the pairs are sorted by the rank of their first
   ;; name, then of their second. terms: the linear part, ((name . coefficient) …) in rank order, no zero
   ;; coefficients. constant: the constant part.
   ;; Of an expression with no quadratic term left: NIL and the values of linear-form.
(linear-form e)             ; unchanged; a quadratic term left in the normal form is an optimize-syntax-error
(problem-objective-stages p) → ((sense terms constant) …) | ((sense terms constant quadratic) …)
   ;; a stage with quadratic terms has them as its fourth element; a linear stage has three, as in 0.2.0.
   ;; terms, constant and quadratic are the values of quadratic-form on the objective's expression.
(problem-objective-terms p) → sense, terms, constant [, quadratic]  ; of the first objective: three values as in 0.2.0
                                                                    ; when it is linear, a fourth when it has quadratic terms
(problem-requirements p)    ; as 0.2.0, then :quadratic, then :nonconvex, as they apply
(problem-convex-p p) → T | NIL, index, direction
   ;; NIL: the 0-based index of the first objective that is not convex, and a direction ((name . d) …)
   ;; (no zeros, declaration order) along which its quadratic part has the wrong sign:
   ;; Σ q_xy d_x d_y < 0 under :minimize, > 0 under :maximize.
(restrict-problem p ids)    ; keeps the violation
(problem-violations p values)        ; unchanged: the amounts, not squared, not weighted
(problem-violation-totals p values)  ; a squared level: Σ weight · amount²

;; conditions
optimize-non-convex         ; an optimize-unsupported
   optimize-non-convex-objective (the index), optimize-non-convex-direction (the direction)
;; capabilities gain :quadratic :nonconvex
```

**Requirements.** `:quadratic`: an objective has a quadratic term, or a level that has a soft row is squared. `:nonconvex`: an objective is not convex. The order is `(:linear)`, then `:integer`, `:strengths`, `:lex`, `:quadratic`, `:nonconvex` as they apply. A problem that 0.2.0 accepts has the requirements it had.

**Convexity is checked in the protocol**, exactly, when the problem is made: a symmetric elimination over rationals, no backend and no tolerance. `problem-convex-p` returns what was found; the direction is a certificate anyone can check by one sum.

**`solve`.** The checks of 0.2.0 run with the two new requirements. A backend without `:quadratic` is refused a problem that requires it with `optimize-unsupported` (missing `(:quadratic)`), never approximated. A problem that requires `:nonconvex`, on a backend that does not declare it, is refused with `optimize-non-convex`: an `optimize-unsupported` whose missing list has `:nonconvex` (and whatever else is missing), with the objective's index and the direction. Both come before the backend runs and offer `use-backend` as before; `optimize-non-convex` also offers `use-value` (one argument, a problem): `solve` goes on with that problem in place of the one given, and its checks run again. `make-session` signals the same conditions with `use-backend` only. `:strengths` and `:lex` are still never missing.

**Stages.** The protocol solves by stages as in 0.2.0, through any backend that lacks `:strengths` or `:lex`. A stage of a squared level, and a stage of an objective with quadratic terms, is a problem that requires `:quadratic` (and `:linear`, and `:integer` if the problem does); the other stages require what they did. So a backend with `:linear` and `:quadratic` answers problems with squared levels, with mixed levels and with quadratic objectives inside `:lex`, exactly, and a backend with `:strengths` and `:lex` of its own must declare `:quadratic` to be given such a problem (it then honours the kind of every level itself). Holding a quadratic stage at its optimum needs only linear rows, so the later stages are no harder than before. An objective that is not convex cannot be held that way: on a backend that declares `:nonconvex` and lacks `:lex`, a problem whose non-convex objective is not its last is refused with `optimize-unsupported`, missing `(:lex)`, the one case in which `:lex` is missing (no backend of this slice declares `:nonconvex`). What the stages are is still the protocol's business.

**The optimum of a squared level is one vector.** The violations of the rows of a squared level are the same at every optimal point, so `solution-violations` of such rows is determined by the problem; the values need not be.

**Solutions and certificates.** `make-solution` computes `solution-objective` with the quadratic part. For a problem that requires `:quadratic` and neither `:strengths` nor `:lex`, answers carry duals and certificates of the 0.1.0 shapes:

- **Duals** are still the rate of change of the optimal objective per unit of a row's right-hand side, with the 0.1.0 signs. With the gradient `g = c + H x` at the optimal point (`H`: `H_xx = 2 q_xx`, `H_xy = q_xy`): `Σ y_i a_i = g` exactly.
- **`check-certificate`** on a convex problem that requires `:quadratic`: an `:optimal` claim is accepted when the values satisfy every row (`:infeasible-point`), the dual signs are right (`:dual-sign`), `Σ y_i a_i = c + H x` for every variable (`:stationarity`) and `g · x = Σ y_i b_i` (`:duality-gap`; with stationarity this is complementary slackness). These are the KKT conditions, and for a convex problem they prove the optimum. For a linear problem they are the 0.1.0 checks. An `:unbounded` claim: as 0.1.0, and the ray must also have no curvature: `Σ q_xy d_x d_y = 0`, else `:not-improving`. An `:infeasible` claim: unchanged. A problem that requires `:nonconvex`: `:optimal` and `:unbounded` claims are refused with `:unsupported`.
- With `:strengths` or `:lex`: as 0.2.0 (no duals and no certificate for `:optimal` and `:unbounded`; Farkas for `:infeasible`).

**Sessions.** A session's problem keeps its `:violation`; `session-problem` has it. A wish follows the kind of its level. A backend with `:sessions` reads the kinds from the problem given to `backend-session`; the change stream is unchanged. A backend without `:quadratic`, with `:sessions` or re-solving, is refused at `make-session` when the problem requires `:quadratic`, and at the change that would make it required (`optimize-unsupported`, the session as it was), as for any capability; an edit variable at a squared level is such a change at `add-edit-variable`, as `:strengths` is in 0.2.0. On a backend with `:quadratic` and without `:sessions` the re-solving session works as it is. The objective of a session still does not change.

**Numbers.** Unchanged: everything is read as rationals, and a convex quadratic problem with rational data has a rational optimum, so exact backends stay exact. Tolerances for float backends are not in 0.3.0 ([optimize-protocol#5](https://github.com/egao1980/optimize-protocol/issues/5), [optimize-protocol#6](https://github.com/egao1980/optimize-protocol/issues/6)); what OP2 settles for them is that a quadratic stage is held by linear rows, so one slack rule will cover linear and quadratic stages alike.

### Conformance (0.3.0)

The reference backend gains `:quadratic`: `(:linear :quadratic :exact :duals :certificate)`. It answers a convex quadratic problem by enumeration (every set of rows taken as equalities, the KKT system solved exactly), with duals, a Farkas certificate or a point and a ray. It is still exponential and for problems of a few variables. Through the protocol's stages it is the oracle for squared levels as well.

`run-conformance` gains, for a backend that declares `:quadratic` (the tests are skipped for one that does not, which is refused instead: one test checks the refusal): fixed convex problems worked out by hand (a projection onto a line and onto a corner; an optimum inside the region; a singular quadratic part; a maximised concave objective; an unbounded direction with no curvature; an exact `1/3`); duals and certificates of those, accepted as given and refused when tampered with; generated convex problems compared with the reference by status and objective, their certificates checked; squared levels (space shared evenly; weights; a squared level under an absolute one and the reverse; violations equal to the reference's, row by row); a quadratic objective in `:lex`; a re-solving session with a squared level; budget. For every backend: a non-convex problem is refused with `optimize-non-convex`, and the direction it reports has the wrong sign. Generators that backend tests need (`random-quadratic-problem` among them) are exported from `optimize-protocol/conformance`.

### optimize-backend-qp 0.1.0

Package `optimize-backend-qp`. Depends on `optimize-protocol` 0.3.0, and may use `optimize-backend-simplex` through its public interface (a feasible starting point, the Farkas certificate of an infeasible problem). No other dependency.

```lisp
(make-instance 'qp-backend)
(backend-capabilities b) → (:linear :quadratic :exact :duals :certificate)
(qp-backend-statistics b) → (:iterations n …)     ; of the last solve on B; a plist, :iterations is contract
```

- A method for convex quadratic problems in exact rational arithmetic: no floats and no tolerance. The method is the backend's choice (a primal active-set method is the brief's proposal) under these requirements: it terminates on degenerate problems; it takes a quadratic part that is singular or zero (a linear problem is a quadratic one), free variables, bounds, equalities, redundant and constant rows; it returns duals and a certificate with every `:optimal` answer, a Farkas certificate with every `:infeasible` one, a point and a ray with every `:unbounded` one, each accepted by `check-certificate`.
- Strengths, squared levels, `:lex` and sessions come through the protocol (stages, the re-solving session). It declares none of them in 0.1.0.
- Budget: one step per iteration of its main loop, at least one per solve, with `signal-budget-exceeded` as every backend.
- Loading the system sets `*optimize-backend*` to a `qp-backend` when it is NIL at the time its own files load. If it depends on `optimize-backend-simplex`, that system loads first and the default is then a `simplex-backend`; choosing by requirement is [optimize-protocol#7](https://github.com/egao1980/optimize-protocol/issues/7).
- Statistics are those of the last `backend-solve` call on B (through the stages that is the last stage); `:iterations` is a non-negative integer.
- Tests: the protocol's conformance suite on a `qp-backend`; least-squares problems worked out by hand (a fit of a line through points; even spacing; a share of a width by squared weak wishes, with weights); status and objective equal to the reference backend on generated convex problems; larger generated problems (beyond the reference's reach) whose certificates `check-certificate` accepts; linear problems equal to `optimize-backend-simplex` in status and objective; statistics.
- Not in 0.1.0: doubles, warm starts, sessions of its own, `:strengths` and `:lex` of its own.

### Where 0.3.0 departs from the sketch and the OP2 row

| Sketch or slice table | 0.3.0 | Why |
|---|---|---|
| `(:minimize (+ (* 1/2 (square e)) …))` | `(square q)` and products up to degree 2, no implied 1/2 | the objective means what it says; `(* x y)` falls out of the degree rule |
| `(violation :absolute)` per problem | per problem or per level | a layout wants alignment absolute and "share the space" squared in the same problem |
| a non-convex objective | data that requires `:nonconvex`; refused at `solve` with `optimize-non-convex`, a direction as the witness, restarts `use-backend` and `use-value` | the heuristic and native non-linear slices (OP8, OP5e) need to be given such problems; refusing at `make-problem` would close that |
| convexity | on the whole space, not on the feasible region | one exact check in the protocol, the same for every backend; an objective convex only on the region is refused |
| `optimize-backend-qp` "on the simplex backend's linear algebra" | on the simplex backend's public interface only, or on none | the simplex backend exports no linear algebra, and internals are not shared between systems |
| "exact where the problem is; doubles as an option" | exact only | as for Cassowary: measure first |
| duals and certificates | the 0.1.0 shapes, checked by the KKT conditions | one checker for linear and quadratic answers |
| squared levels on the Cassowary backend | refused (`:quadratic` missing) | its tableau is linear; a quadratic session is OP5b's (OSQP) or a later slice of the QP backend |

### As built (OP2, 2026-12-24)

- Both were built with team-solve from this section, tests first, each with a throwaway prototype or the reference backend as the check that the sealed tests can pass. optimize-protocol: 868 own tests (527 before) and 457 conformance tests (303 before). optimize-backend-qp: 392 own tests and the conformance suite. Four 0.2.0 refusal tests were changed in the contract commit because 0.3.0 accepts those forms (`(square x)` and `(* x y)` in objectives, the key `:violation`). `optimize-backend-simplex` 0.1.1 and `optimize-backend-cassowary` 0.1.0 pass their suites unchanged on 0.3.0 (the quadratic conformance tests skip for them); neither needed a release.
- **No CI test leg ran**: the test workflows were disabled by the owner for the day. Everything above was run on SBCL 2.6.11, Windows x86-64. Linux, macOS, and CCL, ECL and ABCL were never run for 0.3.0 or for the QP backend.
- **The protocol.** One walk reads an expression into quadratic terms, linear terms, a constant and its degree; `linear-form` and relations refuse what keeps a quadratic term. One symmetric elimination (`src/convex.lisp`) gives, per objective, either its squares `Σ d · (L · x)²` or the witness direction, once, when the problem is made.
- **Stages.** A soft `=` row of a squared level costs `w · (a · x − b)²` in the caller's variables, with no error variable; a soft inequality has one error variable. A squared level is held by one linear row per soft row (`=`: `a · x = a · x*`; `<=`: `a · x <= max(b, a · x*)`; `>=` with `min`). A quadratic objective is given to the backend as written and held by `L · x = L · x*` per square plus `c · x = c · x*`.
- **`use-value`** checks that its argument is a problem; the answer's `solution-problem` is the replacement. `required-part` drops the violation. `add-edit-variable` on a backend that lacks them reports `:strengths`, then `:quadratic`.
- **The QP backend.** A primal active-set method in null-space form: stationary when the reduced gradient is zero; otherwise a Newton step or a direction of no curvature, a ratio test, and least-index (Bland) rules for the row that enters and the row that leaves, which is the termination argument for degenerate problems and for a singular or zero quadratic part. Phase 1 is elastic (minimise the largest violation from the origin) in the same loop, so one counter serves the budget. It depends on `optimize-protocol` only: delegating phase 1 to the simplex backend cannot be done under the caller's budget ([optimize-protocol#9](https://github.com/egao1980/optimize-protocol/issues/9)). Statistics: `(:iterations n :phase-1 k :phase-2 k)`.
- **Measured** by the demo (SBCL 2.6.11, Windows x86-64): N panels sharing a width, each with a weak wish; squared wishes on the QP backend through the stages, next to the same layout with absolute wishes on the linear backends (different problems: the comparison is of cost).

  | panels | squared, QP | iterations (phase 1) | absolute, simplex | absolute, Cassowary |
  |---|---|---|---|---|
  | 3 | 0.036 ms | 7 (5) | 0.039 ms | 0.028 ms |
  | 10 | 0.28 ms | 17 (12) | 0.14 ms | 0.21 ms |
  | 30 | 7.3 ms | 42 (32) | 0.64 ms | 0.83 ms |
  | 100 | 522 ms | 131 (102) | 4.4 ms | 5.7 ms |
  | 200 | 8.1 s | 257 (202) | 17 ms | 25 ms |

  A re-solving session with a squared level costs one such solve per move: 8 ms at 30 panels, 0.5 s at 100, against 0.06 ms and 0.25 ms per move of a Cassowary session with absolute wishes. A plain convex problem of 60 variables and 80 constraints (200 rows) solves in 0.1 s and its certificate checks in under 3 ms. So squared layouts are interactive to about 30 panels in 0.1.0; phase 1 and the repeated eliminations are the cost ([optimize-backend-qp#2](https://github.com/egao1980/optimize-backend-qp/issues/2)).
- Open after OP2: the one above; [optimize-protocol#11](https://github.com/egao1980/optimize-protocol/issues/11) (no certificate for answers by stages, squared levels included); [optimize-protocol#9](https://github.com/egao1980/optimize-protocol/issues/9); [cl-stack#1127](https://github.com/egao1980/cl-stack/issues/1127) (four private exact eliminations in the family); [optimize-protocol#5](https://github.com/egao1980/optimize-protocol/issues/5) and [#6](https://github.com/egao1980/optimize-protocol/issues/6) (float backends), unchanged apart from the hold rule above.
- **For the next slices.** OP5b (OSQP): declare `:quadratic` (and `:sessions`, then `:strengths` and `:lex` of its own, reading the kinds from `problem-violation`); it needs the tolerance of #5 and #6 before the conformance suite can pass in doubles, and its KKT duals fit the certificate as it is. OP3: `:integer` composes with `:quadratic` in the requirements and the stages already; branch and bound over the QP backend needs a warm start (qp#2). UY: `:violation ((:weak :squared))` gives "share the space" beside absolute alignment; on the Cassowary backend such a layout is refused, so UY either keeps absolute wishes for interactive layouts or solves squared ones on the QP backend up to about 30 panels until qp#2.

---

## Acceptance contract: optimize-protocol 0.4.0

This section is the contract for [optimize-protocol#6](https://github.com/egao1980/optimize-protocol/issues/6): how the answer of an inexact backend is judged. It adds to the OP0, OP1 and OP2 contracts; what they fixed stays, and every 0.3.0 caller keeps working. Everything here is a locked decision of this slice.

**What the owner said (2026-12-24), in order:**

1. "On inexact optimization - have logical checker for "good enough"".
2. "That could be simple interval of values as facts etc".
3. "The goal of optimization could be a datalog query etc, Boolean program", then: "Acceptance criteria".
4. "Usually numerical optimization engines optimise for a specific set of values to be maximum or minimum, they can give suboptimal solution but that solution can be still acceptable for original purpose of optimization".

**The reading this contract builds on** (the lane's and the coordinator's, for the owner's review; only the four sentences above are the owner's):

- Acceptance is about the **purpose** of the optimization, not about optimality. The question is "does this answer meet the criteria", which a suboptimal answer can do and an answer claimed optimal can fail. It replaces the `:tolerance` keyword #6 proposed.
- The **facts** of an answer are plain intervals: a value, a row or an objective lies in `[lo, hi]`, with rational ends. An exact answer is a point. So exact and inexact answers share one model.
- The **criteria** are data in the logic family: Datalog rules over those facts and a goal. The goal is a Datalog query, or a Boolean program (`and`, `or`, `not`) over such queries. The Boolean program is compiled to Datalog rules, so there is one evaluator ([logic-protocol](logic.md) with `logic-backend-datalog`) and one explanation.
- **Status and acceptance are two things**, both visible in the result. `check-certificate` stays what it is, exact, a proof of optimality or infeasibility, offered beside acceptance and not folded into it.
- Stating the *objective itself* in logic is not this slice: [cl-stack#1131](https://github.com/egao1980/cl-stack/issues/1131).

### Systems

- `optimize-protocol` 0.4.0: one addition, the accuracy of a solution. Still no dependencies.
- `optimize-protocol/acceptance` (new, package `optimize-protocol/acceptance`, `src/acceptance/`): the facts, the criteria, the judgement. Depends on `optimize-protocol`, `logic-protocol` 0.8.1 and `logic-backend-datalog` 0.8.1, and uses only what they export. A caller that never judges loads none of it.
- `optimize-protocol/conformance` depends on `optimize-protocol/acceptance`.

### Accuracy (optimize-protocol 0.4.0)

```lisp
(make-solution problem status &key values duals multipliers ray (exact-p t) accuracy) → solution
(solution-accuracy solution) → 0 | a non-negative rational | NIL
```

- `accuracy` is the backend's statement of how far a number of its answer may be from the number it stands for, **relative to `max(1, |number|)`**. NIL (the default) states nothing. A non-negative real; a float is read as `(rational x)`; anything else is a `type-error`.
- `solution-accuracy`: 0 when the solution is exact (`exact-p` true, whatever `accuracy` was given); otherwise the accuracy stated, as a rational; NIL when none was stated. Every status carries it.
- Nothing else of a solution changes: values, objective, duals and certificate are what 0.3.0 gives, and `check-certificate` does not read the accuracy.

### The facts of an answer

```lisp
(answer-facts solution &key accuracy) → facts
+default-accuracy+ → 1/1000000
```

Facts are ground atoms of logic-protocol: lists headed by a **keyword** relation, over constants (rationals, keywords, symbols). Keywords, so that facts and rules written in any package are the same data.

The accuracy `a` used is `:accuracy` when given (a non-negative real, read as a rational; else a `type-error`), else `(solution-accuracy solution)`, else `+default-accuracy+`. The interval of a number `v` of the answer is `[v - a·max(1,|v|), v + a·max(1,|v|)]`.

| Fact | When | Meaning |
|---|---|---|
| `(:status S)` | always | the solution's status |
| `(:accuracy A)` | always | the accuracy used |
| `(:exact)` | `solution-exact-p` | the backend answered in exact rationals |
| `(:measured :value X LO HI)` | `:optimal`, per variable | the interval of the value of `X` |
| `(:measured :row ID LO HI)` | `:optimal`, per constraint, required and soft | the interval of `Σ terms` of the row as `problem-rows` and `problem-soft-rows` give it (the constant on the right): the sum of coefficient times the variable's interval, end by end (a negative coefficient turns the interval). A row without terms measures `[0, 0]` |
| `(:measured :objective I LO HI)` | `:optimal`, per objective, `I` from 0 | the interval of the objective as `solution-objective` reports it, over the normal form of `problem-objective-stages`: the constant, plus coefficient times interval per linear term, plus per quadratic term the coefficient times the interval of the product. `x·x` is the square of the interval (from 0 when the interval holds 0); `x·y` is the least and the greatest of the four products of the ends |
| `(:at-least :value X L)`, `(:at-most :value X U)` | `:optimal`, per bound | the bounds of `X` |
| `(:at-least :row ID B)`, `(:at-most :row ID B)` | `:optimal`, per required constraint | `>=` gives the first, `<=` the second, `=` both |
| `(:soft :row ID)` | `:optimal`, per soft constraint | the row has a strength: it is measured and has no limit |

- An answer that is not `:optimal` has no values: its facts are the status, the accuracy and `(:exact)`.
- A constraint id is a symbol or an integer, so it is a constant. The protocol's bound rows `(:lower x)` and `(:upper x)` are not facts (a list is not a constant, [logic-protocol#30](https://github.com/egao1980/logic-protocol/issues/30)): a bound is a limit on `:value X`.
- The order of the facts is not specified.
- **The caller's purpose is more facts of the same kinds**: `(:at-least :objective 0 10)` ("worth at least 10"), `(:at-most :value sidebar 300)`. The kinds `:value`, `:row` and `:objective` and the relations `:measured`, `:at-least`, `:at-most`, `:soft`, `:status`, `:accuracy`, `:exact` are the vocabulary; it is stable from 0.4.0. Later slices add kinds, not shapes.
- A name that logic-protocol reads as a logic variable (a symbol starting with `?`) cannot be a constant; logic-protocol's error passes through.

### Criteria

```lisp
(make-criteria &key rules facts (goal '(and))) → criteria     ; type CRITERIA, immutable
(criteria-rules c) (criteria-facts c) (criteria-goal c)        ; as given
(extend-criteria criteria &key rules facts goal) → criteria    ; rules and facts appended after its own;
                                                               ; the goal replaced when given, else kept
*default-criteria*
```

- **Rules** are logic-protocol rules, `(rule HEAD :- BODY…)`, as data. **Facts** are ground atoms added to those of the answer: thresholds and switches.
- **The goal** is a Boolean program: `goal ::= atom | (and goal…) | (or goal…) | (not goal)`. An atom is a logic-protocol atom; it may have variables and holds when something matches it; each atom stands alone (a join is a rule's business). `and`, `or`, `not` are recognised by name in any package. `(and)` holds, `(or)` does not. A goal that is one atom is the plain Datalog query form. Anything else is an `optimize-syntax-error` (the goal as its form) from `make-criteria` and `extend-criteria`.
- The goal is compiled to Datalog rules, one relation per node, and evaluated with the rules and the facts by logic-protocol on `logic-backend-datalog`. Relations named `:criterion-N` are the checker's own.
- A rule or a fact that logic-protocol refuses (an unsafe rule, a fact that is not a ground atom over constants) is logic-protocol's own `logic-error`, from `make-criteria` or from `judge`.

**The default criteria** are the modest ones: there is an answer, and nothing the problem requires is contradicted by the interval facts.

```lisp
;; rules
(rule (:outside ?k ?s)  :- (:measured ?k ?s ?lo ?hi) (:at-least ?k ?s ?l) (< ?hi ?l))
(rule (:outside ?k ?s)  :- (:measured ?k ?s ?lo ?hi) (:at-most ?k ?s ?u) (> ?lo ?u))
(rule (:crossing ?k ?s) :- (:measured ?k ?s ?lo ?hi) (:at-least ?k ?s ?l) (< ?lo ?l) (>= ?hi ?l))
(rule (:crossing ?k ?s) :- (:measured ?k ?s ?lo ?hi) (:at-most ?k ?s ?u) (> ?hi ?u) (<= ?lo ?u))
(rule (:answered)     :- (:status :optimal))
(rule (:contradicted) :- (:outside ?k ?s))
(rule (:unsure)       :- (:strict ?k) (:crossing ?k ?s))
(rule (:coarse)       :- (:accuracy ?a) (:accuracy-limit ?l) (> ?a ?l))
;; facts: none
;; goal
(and (:answered) (not (:contradicted)) (not (:unsure)) (not (:coarse)))
```

- A quantity is **outside** when its whole interval misses a limit, and **crossing** when the limit lies inside its interval (a point on its limit is neither). Outside refuses; crossing is "good enough": within the stated accuracy the limit may hold.
- Two switches a caller turns on with a fact: `(:strict KIND)` makes crossing not good enough for that kind, and `(:accuracy-limit L)` refuses an answer whose accuracy is coarser than `L`. Without those facts the two criteria hold.
- Optimality is not among the default criteria. A caller that wants it states it: a limit on the objective (`(:at-least :objective 0 B)` for a bound it cares about, both limits for a known optimum), or the exact `check-certificate` beside the judgement.

### Judging

```lisp
(judge solution &key (criteria *default-criteria*) accuracy facts) → judgement   ; type JUDGEMENT, immutable
(judgement-accepted-p j) → T | NIL       ; the goal holds
(judgement-solution j) (judgement-status j) (judgement-criteria j)
(judgement-facts j)                      ; the base facts: the answer's, the criteria's, then FACTS
(judgement-results j) → ((goal . T|NIL) …)
   ;; of a goal (and g1 … gn): one entry per gi, in order. Of any other goal: one entry, the goal.
(judgement-query j pattern) → answers    ; logic-protocol's QUERY over the facts and everything derived
(judgement-explanation j) → string
(explain-judgement j &optional (stream *standard-output*)) → j   ; writes the explanation
```

- `judge` never signals for an answer that is not accepted: a judgement is a value, as a status is.
- `judgement-status` is the solution's status. It and `judgement-accepted-p` are independent.

**The explanation** is text, one line per result under a head line. Symbols are printed by name in lower case, without a package, keywords with their colon, numbers as rationals.

```
not accepted: status :optimal, accuracy 1/100
  held (:answered)
  failed (not (:contradicted))
    (:at-least :objective 0 12)
    (:measured :objective 0 109197/10000 111403/10000)
  held (not (:unsure))
  held (not (:coarse))
```

- The head line is `accepted` or `not accepted`, then `: status S, accuracy A`.
- A result line is two spaces, `held` or `failed`, and the goal.
- Under a failed `(not ATOM)`: the base facts of one proof of the atom (logic-protocol's `explain`), one per line, four spaces in: the facts that make the forbidden thing true. Which proof, when several quantities are outside, is not specified; `judgement-query` gives them all.
- Under a failed atom: `no LITERAL` per reason of logic-protocol's why-not, four spaces in: `no (:status :optimal)`.
- Under any other failed goal: nothing more.

### Accepting

```lisp
(accept solution &key criteria accuracy facts) → solution, judgement
optimize-not-accepted          ; an optimize-error; reader optimize-not-accepted-judgement
```

`accept` judges with the keys of `judge` and returns the solution and its judgement when it is accepted. Otherwise it signals `optimize-not-accepted`, whose report carries the explanation, with three restarts:

| Restart | Does |
|---|---|
| `continue` | accepts the answer as it is: returns the solution and its judgement, which says not accepted |
| `use-value` (a solution) | judges that solution in its place, with the same keys; if it fails too, the condition is signalled again |
| `use-backend` (a backend; the protocol's restart and function) | solves the solution's problem on that backend with `solve` and judges that answer, with the same keys |

### Conformance (0.4.0)

```lisp
(run-conformance backend &key suite) → boolean     ; suite :exact | :accepted | :both
```

- **The exact suite** is the 0.3.0 suite, unchanged: no test of it is weakened.
- **The accepted suite** (new, package `optimize-protocol/conformance/accepted`) holds a backend to this: on fixed and generated problems, linear and (when declared) quadratic, its status is the reference backend's, and each `:optimal` answer is accepted by the default criteria with two additions, an accuracy no coarser than `1/1000` and an objective interval that holds the reference backend's optimum. An answer without values is not accepted; an exact backend crosses no limit.
- **The default** is `:both` for a backend that declares `:exact` and `:accepted` for one that does not. A backend without `:exact` that passes the exact suite (HiGHS on problems with small denominators) asks for `:both`.
- Not in the accepted suite, and so still exact-only in 0.4.0: problems with strengths and `:lex`, sessions, duals, certificates, cores, budgets.
- The protocol's own tests run the accepted suite on stand-ins for a float backend: one whose noise is inside its stated accuracy must pass; one whose noise is beyond it, and one coarser than the suite's limit, must fail.

### What this settles for the neighbours, and what it leaves

- **[#5](https://github.com/egao1980/optimize-protocol/issues/5), stage holds on a float backend:** not built here. What 0.4.0 gives it is the stated accuracy of a solution: the slack of a hold is the interval of the held value. The rule itself stays in #5.
- **[#11](https://github.com/egao1980/optimize-protocol/issues/11), certificates for staged answers:** unchanged. Acceptance needs no certificate, so a staged answer is judged as any other: its required rows and bounds as limits, its soft rows measured, one objective fact per objective. Totals of levels are not facts in 0.4.0.
- **Heuristic answers (OP8):** an answer with no certificate is judged by the same criteria; "within a gap of a bound from a relaxation" is a limit on the objective. `(:answered)` is one rule, to which OP8 adds `(:status :feasible)`. The same criteria can serve as the stopping condition of an anytime run: judge the incumbent, stop when it is accepted. Not built here.
- **Integer answers (OP3):** an integrality gap is one more kind of measured quantity.
- **Widths and slacks in rules** need arithmetic in rule bodies, which logic-protocol does not have; until it does, vagueness is limited through the accuracy (`:accuracy-limit`).
- **Not judged:** duals, Farkas multipliers and rays have no facts. A caller who needs the proof uses `check-certificate`.

### As built (acceptance, 2026-12-24)

- **Published:** `optimize-protocol` 0.4.0 on GHCR, with the systems `optimize-protocol`, `optimize-protocol/acceptance` and `optimize-protocol/conformance` ([optimize-protocol#12](https://github.com/egao1980/optimize-protocol/pull/12), fixes #6). Built as a team-solve run: the contract (this section, failing tests and stubs) first, then the implementation.
- **Design chosen:** one logic-protocol program per judgement, made inside `judge` on its own `make-datalog-backend`; criteria are plain immutable data, so a rule the logic refuses surfaces at `judge`. The goal is compiled to one relation per node, each atom its own node. The verdict, every result and the explanation come from `holds-p`, `query` and `explain`; Lisp measures and prints.
- **Tests** (SBCL 2.6.11, Windows x86-64, `cl-repo test` in a fresh process): 911 own tests (868 at 0.3.0), 457 exact conformance tests (unchanged), 164 accepted conformance tests on the reference backend and on an inexact stand-in; the accepted suite fails, as it must, on a stand-in whose noise is beyond its stated accuracy and on one coarser than the suite's limit.
- **No CI test leg ran**: the test workflows were disabled by the owner. Linux, macOS, and CCL, ECL and ABCL were never run for 0.4.0.
- **Demo:** `cl-stack-demos/harness/optimize/highs`, section 9: the HiGHS answer `check-certificate` refuses, accepted by the default criteria with its explanation, refused with one added fact, and `accept` with `optimize-not-accepted` and `use-backend`.
- **Where the build departs from or adds to the contract:** only `(:lower x)` and `(:upper x)` are bound rows; a row with another list id, as a session's `(:edit x)`, gives a fact logic-protocol refuses, so judging it is logic-protocol's error ([optimize-protocol#14](https://github.com/egao1980/optimize-protocol/issues/14)).
- **Found, filed:** the interval ends of a float answer print as very long fractions ([optimize-protocol#13](https://github.com/egao1980/optimize-protocol/issues/13)); the types `solution` and `problem` and `read-backend` are not exported (#14); no arithmetic in rule bodies ([logic-protocol#34](https://github.com/egao1980/logic-protocol/issues/34)); `optimize-backend-highs` 0.1.0 states no accuracy and its `run-conformance` call now defaults to the accepted suite ([optimize-backend-highs#3](https://github.com/egao1980/optimize-backend-highs/issues/3)).

## OP3 contract: optimize-protocol 0.5.0, optimize-backend-simplex 0.2.0

Integer and Boolean variables, an honest status and a bound for an answer that is not proven, certificates for what can be checked of an integer answer, acceptance for the rest, branch and bound on the exact simplex backend, and a bridge to [sat-protocol](logic.md) both ways. Queue item [cl-stack#1133](https://github.com/egao1980/cl-stack/issues/1133). The tests in `optimize-protocol/tests`, `optimize-protocol/conformance` and `optimize-protocol/sat/tests` are the specification where this text is silent.

**What the owner said (2026-12-24), in order:**

1. "On inexact optimization - have logical checker for "good enough""
2. "That could be simple interval of values as facts etc"
3. "The goal of optimization could be a datalog query etc, Boolean program"
4. "Acceptance criteria"
5. "Usually numerical optimization engines optimise for a specific set of values to be maximum or minimum, they can give suboptimal solution but that solution can be still acceptable for original purpose of optimization"

**The reading this contract builds on** (the lane's and the coordinator's, for the owner's review; only the five sentences above are the owner's):

- A search that stops on a budget returns **its best integer answer with an honest status and a bound**. Whether that answer is good enough is decided by acceptance criteria, as the fifth sentence says, and not by a tolerance inside the solver. There is **no gap tolerance option anywhere** in this slice.
- So the status `:feasible` and the bound enter the protocol here, not in OP8. OP8 keeps the rest of its list (`solution-proven-p`, anytime runs, seeds, hints).
- A search tree is not a small certificate. `check-certificate` proves what has a small proof (a point is feasible and integral; a relaxation's optimum that happens to be integral; Farkas on the relaxation). The rest, how far an answer is from proven, is measured facts for acceptance.
- Every 0.4.0 caller keeps working. Nothing of the 0.4.0 vocabulary is renamed.

### Systems

- `optimize-protocol` 0.5.0: the grammar, the status, the bound, the certificates, stages and sessions. Still no dependencies.
- `optimize-protocol/acceptance` 0.5.0: four kinds and one default rule.
- `optimize-protocol/conformance` 0.5.0: the reference backend takes integer variables; integer parts of both suites; two generators.
- `optimize-protocol/sat` (new, package `optimize-protocol/sat`, `src/sat/`): the bridge. Depends on `optimize-protocol`, `sat-protocol` (0.6.1 or later) and `sat-backend-cdcl` (0.5.0 or later), and uses only what they export. A caller that never uses it loads none of it; loading it never changes `*optimize-backend*`.
- `optimize-protocol/sat/tests` (new, `tests/sat/`, a package of its own because sat-protocol and optimize-protocol both export `solve`, `minimize` and `use-backend`). `optimize-protocol/tests` depends on it, so one `asdf:test-system "optimize-protocol"` is the verdict over everything.
- `optimize-backend-simplex` 0.2.0: branch and bound (its own repository; contract below).

### Grammar (0.5.0)

```
kind ::= :real | :integer | :boolean
```

- A `:boolean` variable is an integer variable whose bounds are met with `[0, 1]`: `variable-kind` is `:boolean`; `variable-lower` is `(max 0 given)`, 0 when none is given; `variable-upper` is `(min 1 given)`, 1 when none. `(b :kind :boolean :lower 2)` has lower 2 and upper 1: an empty range is not a syntax error, the problem is infeasible.
- So `problem-rows` has the bound rows `((:lower b) >= ((b . 1)) L)` and `((:upper b) <= ((b . 1)) U)` for every Boolean, and every reader of rows sees a bounded variable.
- The variable form is kept as given by `problem-variables`, `problem-form` and `read-problem`.
- `problem-requirements` has `:integer` when any variable is `:integer` or `:boolean`. There is no `:boolean` requirement or capability.
- `:kind :boolean` is no longer an `optimize-syntax-error`; any other kind still is.
- **`restrict-problem` keeps the kind.** A Boolean in a restriction is still a Boolean: its range is `[0, 1]` whichever of its bound rows `ids` names, and a bound of its own (`:lower 1`) is kept only when its row id is in `ids`. This amends the 0.1.0 law "the rows are exactly those whose id is in `ids`" for Booleans: the two range rows of each Boolean are there as well. An `:integer` variable is unchanged: without its bound rows it is unbounded. (A core of a problem of Booleans therefore never names a row that only states the range.)

### Surface added to optimize-protocol

```lisp
(problem-integer-variables problem) → names          ; :integer and :boolean, in declaration order
(problem-integral-p problem values) → T | NIL, name   ; name: the first integer variable, in declaration
                                                      ; order, whose value is not an integer
(make-solution problem status &key values duals multipliers ray (exact-p t) accuracy bound) → solution
(solution-bound solution) → rational | NIL
(solution-gap solution)   → rational | NIL
;; status ::= :optimal | :feasible | :infeasible | :unbounded | :budget
;; certificate claim:  (:feasible :values ((name . number) …))
;; check-certificate reason:  :not-integral
;; change stream:  (:add-variable name kind)   for a variable that is not :real
```

### Rules

**Integral points.** `problem-integral-p` takes `values` as `problem-satisfied-p` does (every variable, any order; a missing one is an `optimize-error`). A value is integral when `(rational value)` is an integer, so `2.0d0` is. It reads no row and no bound. `problem-satisfied-p` is unchanged: rows and bounds, no integrality.

**`:feasible`.** The solution has values that satisfy every required row, every bound and integrality, the best the backend found, **not proven optimal**. `:optimal` keeps its meaning: proven.

- A `:feasible` solution has values, an objective and violations exactly as an `:optimal` one, and **no duals**. `solution-values`, `solution-value`, `solution-objective` and `solution-violations` are "NIL unless `:optimal` or `:feasible`".
- `make-solution … :feasible` needs a value for every variable (else `optimize-error`), ignores `:duals`, `:multipliers` and `:ray`, and always builds the certificate `(:feasible :values …)`, for any problem. As for every status, it does not check the answer.
- Any other status is a `type-error`.

**The bound.** `solution-bound` is the best **proven** bound on the optimal objective, in the problem's own sense (a lower bound under `:minimize`, an upper bound under `:maximize`), constant included, as a rational.

- `:bound` is NIL or a real; a float is read as `(rational x)`; anything else is a `type-error`. Any status may carry one (`:budget` too: the root relaxation's). It is the backend's word and is not checked.
- For a problem with **no objective, a `:lex` objective or a soft row** the bound is NIL whatever was given.
- For an `:optimal` answer of a problem with a single objective and no bound given, the bound is the objective (as a rational). Problems of real variables gain this too.
- `solution-gap` is `|objective − bound|` as a rational, NIL when either is missing (so NIL for `:budget`, `:infeasible`, `:unbounded`). There is no `solution-proven-p` in 0.5.0: the status says it.

**Budget.** The mechanism is unchanged (`signal-budget-exceeded`, `store-value`). New rule: when the budget runs out unhandled and the backend holds an incumbent, the answer is `:feasible` with its bound; with none it is `:budget` as before. A larger budget never gives a worse status (`:budget`, then `:feasible`, then `:optimal`).

**Stages** (strengths, `:lex`) with integer variables are built, through the same stages: each stage is a problem that also requires `:integer` and keeps the caller's variables with their kinds.

- A stage that answers `:feasible` ends the solve. The answer is `:feasible` with that stage's values for the caller's variables (they satisfy the required rows; the stages before it are at their optimum, this one is not proven, later ones were not optimised), its objective and violations computed as for any answer with values, the certificate `(:feasible :values …)`, and `solution-bound` NIL (a stage's bound is not the problem's).
- A stage that answers `:budget` ends it with `:budget`, as before.

**Sessions** with integer variables are built through the re-solving session, on any backend with `:integer`. `update` treats `:feasible` like `:optimal`: the values become the session's, the delta is computed, and the second value and `session-status` are `:feasible`. A `:sessions` backend without `:integer` is refused as for any capability, at `make-session` and at `add-variable`.

**The change stream** (the first half of [optimize-protocol#5](https://github.com/egao1980/optimize-protocol/issues/5)): `(:add-variable name)` for a `:real` variable, exactly as 0.4.0; `(:add-variable name kind)` for `:integer` and `:boolean`, the kind as declared. The bound rows follow as before, a Boolean's two range rows included. `(:remove-variable name)` carries no kind. **`session-change` must not signal**: a backend records a change it cannot serve and says so from `session-solve`. The second half of #5, the slack of a stage hold on a float backend, is not settled here: exact backends need none.

### Certificates for integer answers

`check-certificate` in 0.5.0, in order:

1. `:malformed`, as before. `(:feasible :values …)` is well formed when `:values` is its only key and names every variable once, with numbers.
2. A `:feasible` claim, for **any** problem (strengths, `:lex`, quadratic, convex or not): `:infeasible-point` unless the values satisfy every row of `problem-rows`; then `:not-integral` unless every integer variable has an integer; else accepted. It proves that the point is a point of the problem, and nothing about optimality.
3. `:unsupported` for an `:optimal` or `:unbounded` claim on a problem with a soft row, a `:lex` objective or an objective that is not convex, as before. **A problem that requires `:integer` is no longer `:unsupported`.**
4. An `:optimal` claim: `:infeasible-point`, then **`:not-integral`**, then `:dual-sign`, `:stationarity`, `:duality-gap` as in 0.1.0/0.3.0, on the relaxation. Accepted, it is a full proof: the relaxation's optimum is an integer point.
5. An `:infeasible` claim: as before, on the relaxation. Farkas there is a proof for the integer problem too. A relaxation that is feasible has no such certificate.
6. An `:unbounded` claim: `:infeasible-point`, then **`:not-integral`** (the point; the ray need not be integral, a rational ray scales to one that is), then `:not-a-ray`, `:not-improving`.

`make-solution`:

| Status | Problem | Certificate |
|---|---|---|
| `:feasible` | any | `(:feasible :values …)` |
| `:optimal` | requires `:integer`, no soft row, no `:lex`; `:duals` supplied (NIL included) | `(:optimal :values … :duals …)`, as before |
| `:optimal` | requires `:integer`, no soft row, no `:lex`; `:duals` not supplied | `(:feasible :values …)`: the checkable part of an optimum proven by search; no duals |
| `:optimal` | does not require `:integer`, or has a soft row or `:lex` | unchanged |
| `:infeasible`, `:unbounded`, `:budget` | any | unchanged |

What an integer backend returns: `:optimal` at the root (the relaxation's optimum is integral): duals and the `:optimal` certificate. `:optimal` by search, or `:feasible`: the `:feasible` certificate, no duals. `:infeasible` at the root: Farkas. `:infeasible` by search: **no certificate**. `:unbounded`: the certificate with an integer point. The capabilities `:duals` and `:certificate` promise what they did for problems that require only `:linear` (and `:quadratic`); for integer problems the promise is this list.

`infeasible-core` on an integer problem: the unchanged default method through `backend-solve`; the core is irreducible for the integer problem. No budget.

### Acceptance (optimize-protocol/acceptance 0.5.0)

No relation is added or changed. There are four new **kinds** and one new default rule.

| Fact | When | Meaning |
|---|---|---|
| `(:measured :integrality X LO HI)` | values, per integer variable | the interval of the distance of `X`'s value from the nearest integer, from the value's interval `[l, h]`: `LO` is 0 when the interval holds an integer, else the lesser distance of its two ends; `HI` is 1/2 when the interval holds a half-integer, else the greater distance of its two ends |
| `(:at-most :integrality X 0)` | values, per integer variable | the limit |
| `(:measured :bound I LO HI)` | `solution-bound` is not NIL; `I` is 0 | the interval of the bound, read with the accuracy used as any number of the answer. **Any status**: a `:budget` answer with a bound has this fact and no other measurement |
| `(:measured :gap I LO HI)` | a bound and values | the interval of the distance between the objective's interval `[ol, oh]` and the bound's `[bl, bh]`: `LO` is `max(0, ol − bh, bl − oh)`, `HI` is `max(|oh − bl|, |bh − ol|)`. For an `:optimal` answer exactly `[0, 0]` |
| `(:measured :relative-gap I LO HI)` | a bound and values | the gap over `max(1, |objective|)`: `LO` is the gap's `LO` over `max(1, max(|ol|, |oh|))`, `HI` is the gap's `HI` over `max(1, m)` with `m` the least `|objective|` in `[ol, oh]` (0 when it holds 0). For an `:optimal` answer exactly `[0, 0]` |

- "Values" means the status is `:optimal` or `:feasible`: a `:feasible` answer has every fact an `:optimal` one has.
- An exact integer measures `[0, 0]`: on its limit, neither outside nor crossing. A float near an integer crosses (good enough unless `(:strict :integrality)`); one that is far is outside, so the answer is contradicted.
- `:bound`, `:gap` and `:relative-gap` carry **no limit of their own**. The caller's purpose states one: `(:at-most :gap 0 5)`, `(:at-most :relative-gap 0 1/10)`.
- Default criteria: one rule is added after `(rule (:answered) :- (:status :optimal))`:

  ```lisp
  (rule (:answered) :- (:status :feasible))
  ```

  The goal and every other rule are those of 0.4.0. So a `:feasible` answer is accepted by default (there is an answer and nothing required is contradicted), and a purpose that needs more says so: a limit on `:gap` or `:relative-gap`, or the goal atom `(:status :optimal)`.
- **Caveat:** a limit on a quantity that was not measured contradicts nothing. A `:feasible` answer with no bound passes `(:at-most :gap 0 1)`. A purpose that needs the measurement adds `(:measured :gap 0 ?lo ?hi)` to its goal.
- **Facts of 0.4.0 answers gain three:** an `:optimal` answer to a problem with one objective and no soft row now has `(:measured :bound 0 …)`, `(:measured :gap 0 0 0)` and `(:measured :relative-gap 0 0 0)`. A caller that compares whole fact sets sees them.

The explanation of an answer that a purpose refuses:

```
not accepted: status :feasible, accuracy 0
  held (:answered)
  failed (not (:contradicted))
    (:at-most :gap 0 1)
    (:measured :gap 0 8/3 8/3)
  held (not (:unsure))
  held (not (:coarse))
```

### Accuracy of staged answers and coarseness relative to an estimate (optimize-protocol#15, #16)

Two additions to 0.5.0, made before it is published: [optimize-protocol#15](https://github.com/egao1980/optimize-protocol/issues/15) (a bug) and [optimize-protocol#16](https://github.com/egao1980/optimize-protocol/issues/16) (a design question the owner answered). They amend two sentences above: "No relation is added or changed" and "four kinds and one default rule" hold for the first part of 0.5.0; this subsection adds five relations, one default fact and two default rules. The tests `tests/staged-accuracy.lisp` and `tests/coarseness.lisp` of optimize-protocol are the specification where this text is silent.

**What the owner said (2026-12-25), on #16:** "Criteria for coarseness should be relative to expected estimate".

**The reading this subsection builds on** (the coordinator's and the lane's, for the owner's review; only the sentence above is the owner's):

- No fixed absolute accuracy limit enters the default criteria. Coarseness is judged **per quantity**: the width of its interval compared with an expected estimate of that quantity's size.
- The estimate is a fact: stated by the caller where they know it, otherwise derived from the problem.
- The default criteria refuse an answer with an interval that is wide compared with its estimate; the ratio limit is the one stated number.
- The comparison is computed in Lisp when the facts are made, because logic-protocol has no arithmetic in rule bodies ([logic-protocol#34](https://github.com/egao1980/logic-protocol/issues/34)). The rule stays a plain comparison of facts.

#### A staged solution states the accuracy of its stages (#15)

- A solution the protocol builds by stages (strengths, `:lex`, on a backend that does not declare them) has as `solution-accuracy` the **coarsest** (largest) `solution-accuracy` over the stage answers it was built from, the answer that ended the solve included.
- If any of those answers was inexact and stated none (NIL), the staged solution states none (NIL): the protocol invents no accuracy. An exact stage answer counts as 0. When every stage answer was exact the solution is exact and its accuracy is 0, as before.
- This holds for every status a staged solve returns: `:optimal`, `:feasible`, `:infeasible`, `:unbounded`, `:budget`.
- Nothing else of a staged solution changes. `answer-facts`' fallback to `+default-accuracy+` for an inexact answer that states none is unchanged (0.4.0): so the facts of a staged answer now carry the accuracy its stages stated, `(:accuracy 1/1000)` in the issue's reproduction, where they said `(:accuracy 1/1000000)`.

#### The facts (#16)

Five relations are added to the vocabulary. No 0.4.0 relation or kind changes meaning.

| Fact | When | Meaning |
|---|---|---|
| `(:expected KIND SUBJECT E)` | values; per measured quantity of the kinds `:value`, `:row`, `:objective` that has an estimate | `E`, a positive rational: the expected size (magnitude) of the quantity |
| `(:coarseness KIND SUBJECT R)` | per `:expected` fact of a measured quantity | `R = (HI − LO) / (2·E)`: the half-width of the measured interval `[LO, HI]` over the estimate |
| `(:no-estimate KIND SUBJECT)` | values; per measured quantity of those three kinds that has no estimate | it is not judged for coarseness |
| `(:coarseness-limit L)` | a fact of the criteria, or of the caller | a quantity whose coarseness exceeds `L` is wide |
| `(:wide KIND SUBJECT)` | derived | the coarseness of the quantity exceeds a limit |

"Values" as above: the status is `:optimal` or `:feasible`. An answer without values has none of these facts. The kinds `:integrality`, `:bound`, `:gap` and `:relative-gap` are **not judged for coarseness** in 0.5.0: they have no `:expected`, `:coarseness` or `:no-estimate` fact.

**Derived estimates.** `answer-facts` derives them from the problem, through its public readers only. These three derivations ship:

| Quantity | Estimate | No estimate when |
|---|---|---|
| `:value X` | the larger of the absolute values of the two bounds of `X` (a Boolean: 1) | a bound is missing |
| `:row ID` | the absolute value of the right-hand side of the row as `problem-rows` (required) or `problem-soft-rows` (soft) gives it | never (but see 0) |
| `:objective I` | the larger absolute end of the range of objective `I` over the box of the bounds, by the interval arithmetic of the measurement (term by term; `x·x` from 0 when the range of `x` holds 0; `x·y` the least and the greatest of the four products). An objective that mentions no variable: the absolute value of its constant | a variable it mentions, in a linear or a quadratic term, has a bound missing |

A derived estimate of **0 is no estimate** (a variable bounded by `[0, 0]`, a row with right-hand side 0, an objective whose range is `[0, 0]`). So every measured quantity of the three kinds has, among the facts of `answer-facts`, either `(:expected …)` with `(:coarseness …)`, or `(:no-estimate …)`. An exact answer is a point: its coarseness is 0 wherever there is an estimate. `answer-facts … :accuracy a` reads the intervals with `a`, and the coarseness follows.

**Stated estimates.** The caller states an estimate as a fact `(:expected KIND SUBJECT E)` among the `:facts` of `judge` / `accept`, or among the facts of the criteria: `(:expected :value x 300)`, `(:expected :objective 0 12)` (a reference answer's optimum is stated this way).

- A stated estimate **replaces the derived one** for that quantity: the judgement's facts do not hold the derived `(:expected KIND SUBJECT …)`, its `(:coarseness …)` or the `(:no-estimate KIND SUBJECT)` of that quantity; they hold the stated fact and, when the quantity was measured and its kind is one of the three, `(:coarseness KIND SUBJECT R)` computed from it. So `judgement-facts` is: the answer's facts less those replaced, the criteria's, `FACTS`, and the coarseness of each stated estimate.
- **Every stated estimate is applied**: two stated for one quantity (one in the criteria, one from the caller) are both facts, with a coarseness each. As with limits, a fact can only make the judgement stricter.
- `E` is a positive real; a float is read as `(rational E)` for the ratio. An `E` that is not a positive real (0, negative, not a number) is **refused when the judgement is made**: `judge` and `accept` signal `optimize-syntax-error` with the fact as its form, whatever quantity it names and whatever the status of the answer. `make-criteria` and `extend-criteria` do not check it.
- An estimate stated for a quantity that was not measured, or for a kind that is not judged for coarseness, is only a fact: it makes no `:coarseness` fact and is not an error.

#### The default criteria (#16)

```lisp
+default-coarseness-limit+ → 1          ; exported from optimize-protocol/acceptance

;; rules: those of the first part of 0.5.0, and two more
(rule (:wide ?k ?s) :- (:coarseness ?k ?s ?r) (:coarseness-limit ?l) (> ?r ?l)
                       (:measured ?k ?s ?lo ?hi) (:expected ?k ?s ?e))
(rule (:coarse)     :- (:wide ?k ?s))
;; facts
(:coarseness-limit 1)
;; goal: unchanged
(and (:answered) (not (:contradicted)) (not (:unsure)) (not (:coarse)))
```

- The default limit is 1: an interval whose half-width exceeds the expected size of the quantity says nothing about it. A coarseness **equal** to the limit is not wide.
- The body of `:wide` carries the interval and the estimate so that the explanation names them; they decide nothing.
- **Stricter by a fact:** `(:coarseness-limit 1/100)` among the caller's facts or the criteria's. Every limit present is applied, so a looser fact loosens nothing. **Looser needs its own criteria** (`make-criteria` with its own `:coarseness-limit` fact, or none).
- The 0.4.0 rule `(:coarse) :- (:accuracy ?a) (:accuracy-limit ?l) (> ?a ?l)` and its switch `(:accuracy-limit L)` stay as they are. The accepted conformance suite keeps its stated `(:accuracy-limit 1/1000)`.
- **No estimate: not judged coarse**, and the judgement says so (the `:no-estimate` facts, `judgement-query`, and the explanation).
- The verdict is logic-protocol's, as in 0.4.0. Lisp measures, derives the estimates, computes the ratio and prints; nothing in Lisp decides acceptance.

#### The explanation (#16)

Under a failed `(not (:coarse))` the explanation has, as for any failed `(not ATOM)`, the base facts of one proof. For a wide quantity these are four: its coarseness, the limit, its interval and its estimate. Which wide quantity, and the order of the four lines, are not specified; `judgement-query` with `(:wide ?k ?s)` gives them all.

After the result lines, **one more line names the measured quantities that have no estimate**, when there are any, whether the answer is accepted or not:

```
  no estimate, not judged for coarseness: :value x, :value y, :objective 0
```

Two spaces, the words `no estimate, not judged for coarseness: `, then `KIND SUBJECT` per quantity, separated by a comma and a space, printed as every term of the explanation is. The order: the values in declaration order, the required rows in the order of `problem-rows`, the soft rows in the order of `problem-soft-rows`, the objectives by number. Nothing is added when every measured quantity has an estimate, and for an answer without values.

The reproduction of #16 (variables `x >= 0`, `y >= 0`, `0 <= z <= 1/2`; `edge: x + 2y <= 4`; `level: x + y + z = 7/2`; a quadratic objective; the answer x = 214/125, y = −293/1000, z = −1577/500 with a stated accuracy of 110000) is **refused by default**. `z` (346940 over 1/2), `edge` (408320 over 4) and `level` (645260 over 7/2) are wide; `x`, `y` and the objective have no estimate. One of its three possible explanations:

```
not accepted: status :optimal, accuracy 110000
  held (:answered)
  held (not (:contradicted))
  held (not (:unsure))
  failed (not (:coarse))
    (:coarseness :row edge 102080)
    (:coarseness-limit 1)
    (:expected :row edge 4)
    (:measured :row edge -204159437/500 204160563/500)
  no estimate, not judged for coarseness: :value x, :value y, :objective 0
```

A problem whose values are honestly of size 1e+6 (bounds `[0, 2000000]`, an accuracy of 1/1000000, so absolute errors of 1 and 2) is accepted: its coarseness is about 1e−6.

#### What 0.4.0 keeps, and what changed

- Every relation, kind, rule and switch of 0.4.0 and of the first part of 0.5.0 keeps its meaning. Criteria a caller wrote for 0.4.0 (their own rules and goal) judge as before: the new facts are among the judgement's facts and decide nothing there.
- `answer-facts`, `judge`, `accept` and `make-criteria` keep their lambda lists. One export is added: `+default-coarseness-limit+`.

| 0.4.0 said (default criteria) | 0.5.0 |
|---|---|
| "facts: none" | one fact, `(:coarseness-limit 1)` |
| eight rules (nine with `:feasible`) | two more: `:wide`, and `(:coarse) :- (:wide ?k ?s)` |
| "Two switches a caller turns on with a fact … Without those facts the two criteria hold": no answer is coarse unless the caller states `(:accuracy-limit L)` | an answer is also coarse, by default, when a quantity with an estimate has an interval whose half-width exceeds the estimate. `(:accuracy-limit L)` is unchanged |
| "Widths and slacks in rules need arithmetic in rule bodies …; until it does, vagueness is limited through the accuracy" | the width over the estimate is computed when the facts are made, and compared by a rule |
| an answer's facts: the status, the accuracy, `(:exact)`, the measurements and the limits | also, per value, row and objective, `(:expected …)` with `(:coarseness …)`, or `(:no-estimate …)`. A caller that compares whole fact sets sees them |
| `(judgement-facts j)`: the answer's, the criteria's, then `FACTS` | the same, less the derived estimates a stated one replaces, plus the coarseness of each stated estimate |
| the explanation: a head line and one line per result with its details | the same, and a last line for the quantities without an estimate. The 0.4.0 example above (`not accepted: status :optimal, accuracy 1/100 …`) ends with `  no estimate, not judged for coarseness: :value y, :objective 0` |
| a staged solution of an inexact backend: `solution-accuracy` NIL, facts read with `+default-accuracy+` | the coarsest accuracy its stages stated (#15) |

**Tests changed by this contract** (each pinned what this subsection changes): the whole fact sets of five answers in `tests/acceptance.lisp` and one in `tests/integer-acceptance.lisp`, which gain the estimate facts; the facts of the default criteria (none, now one) in two tests; `judgement-facts` of an exact answer, which gains the default fact. The list with test names, old and new, is in the contract commit of optimize-protocol.

**Recorded, not solved here:** a derived estimate can be small without the quantity being small (a row `x − y >= 1/1000000`, a variable bounded by `[0, 1/1000000]`): an honest answer is then wide by default, and the caller states an estimate or its own limit. The accepted conformance suite states no estimate of the objective; it may add `(:expected :objective 0 <the reference's optimum>)` where that optimum is not 0, if that changes no verdict.

### Conformance (0.5.0)

- **The reference backend** declares `(:linear :quadratic :integer :exact :duals :certificate)`. It solves the relaxation at the root, then enumerates the integer assignments inside the bounds and solves the rest as before. Every integer variable must be bounded both ways, else an `optimize-error`. One budget counts over the root and the enumeration: an incumbent gives `:feasible` with the root's bound, none gives `:budget`. Exponential in two ways (the relaxation is a vertex enumeration over the bound rows too): about five 0-1 variables is its limit. It is the oracle.
- **The exact suite** gains, for a backend that declares `:integer` (skipped otherwise; one test checks that such a backend is refused): fixed problems worked by hand (a knapsack whose relaxation is fractional; an integer problem whose relaxation's optimum is integral, with its duals and the `:optimal` certificate; a feasible relaxation with no integer point, no certificate; an infeasible relaxation, Farkas; unbounded with an integer point; Booleans and their bounds; a mixed problem with an exact 1/3; equalities; negative bounds; no objective); generated bounded integer, pure integer and 0-1 problems equal to the reference in status and objective, values feasible and integral, the `:feasible` certificate accepted and a tampered one refused; strengths and `:lex` with integer variables; a session with integer variables; under a budget a `:optimal`, `:feasible` or `:budget` answer whose objective and bound bracket the optimum, and `store-value` reaches `:optimal`. No test of the 0.4.0 exact suite is weakened.
- For an integer answer the suite asks what can be checked: the point (feasible, integral, its `:feasible` certificate accepted), a certificate when one is given, and `solution-bound` equal to the objective of a proven optimum. It does not ask for duals of an optimum found by search.
- **The accepted suite** gains integer problems for a backend that declares `:integer`: the status is the reference's, **`:feasible` counting as answered** where the reference proves an optimum; each answer with values is accepted by the suite's criteria (the default ones, which now hold every integer variable to an integer on its interval, and the accuracy limit), with an objective interval that holds the reference's optimum when the status is `:optimal`.
- The protocol's own tests run it on stand-ins for a float backend that declares `:integer`: one that returns integers with a noise inside its accuracy passes; one that returns 2.4 for 2 fails.
- **Generators exported** from `optimize-protocol/conformance` for backend tests: `(random-integer-problem seed &key (variables 3) (constraints 3) (reals 1))` (bounded integer and Boolean variables beside real ones) and `(random-zero-one-problem seed &key (variables 4) (constraints 3) lex (integers t))` (0-1 problems with rational coefficients).

### The backend: optimize-backend-simplex 0.2.0

Branch and bound over **LP relaxations in exact rationals**.

- **Capabilities** become `(:linear :integer :exact :duals :certificate)`. A problem with no integer variable behaves exactly as in 0.1.1: same answers, statistics and budget law.
- **QP nodes are refused.** `optimize-backend-qp` does not declare `:integer`, so a problem that requires `:integer` and `:quadratic` gets `optimize-unsupported` on both backends. The reason: a QP node solve has no warm start ([optimize-backend-qp#2](https://github.com/egao1980/optimize-backend-qp/issues/2)) and the QP backend is not this slice's repository.
- **Nodes are solved cold**: no dual simplex and no start from a basis yet ([optimize-backend-simplex#3](https://github.com/egao1980/optimize-backend-simplex/issues/3), [#4](https://github.com/egao1980/optimize-backend-simplex/issues/4)).
- **Node selection:** depth first until the first incumbent (the child on the side nearer the fractional value first; a tie goes down), then best bound first (ties: the deeper node, then the older). A node is solved when it is selected; a node that waits has its parent's relaxation bound. After an infeasible node in the depth-first phase, the newest open node.
- **Branching:** the integer variable whose value's fractional part is nearest 1/2, ties by declaration order; the children are `x <= floor(v)` and `x >= ceiling(v)`.
- **Deterministic:** the same problem gives the same tree, statistics and answer on every run.
- **Pruning is exact:** a node whose relaxation is infeasible, or whose bound is not better than the incumbent's objective. No tolerance.
- **Budget:** the protocol's `:budget` counts simplex iterations over all nodes (the unit of 0.1.0); `signal-budget-exceeded` with `store-value` resumes the same search. Two options end a search without a condition: `(make-instance 'simplex-backend :node-limit n :time-limit seconds)`, NIL for none, readers `simplex-backend-node-limit` and `simplex-backend-time-limit`. When any of the three ends the search: an incumbent gives `:feasible` with `solution-bound` the best bound over the open nodes (never better than the true optimum, never worse than the root's); none gives `:budget`, with the root's bound, or a tighter proven one, when the root was solved.
- **Limits:** both limits are checked before a node is solved, the root included, and apply to every solve. `:node-limit n` lets n nodes be solved; `:node-limit 0` and `:time-limit 0` give `:budget` with no bound and no iterations, for continuous problems too. A value that is neither NIL nor a non-negative integer (`:node-limit`) / non-negative real (`:time-limit`) is a `type-error` from `make-instance`.
- **Answers:** as the list under Certificates. At the root an integral relaxation gives `:optimal` with duals and the `:optimal` certificate.
- **An unbounded relaxation at the root:** the search goes on over the same rows with no objective. An integer point found gives `:unbounded` with the certificate (that point, the relaxation's ray); none gives `:infeasible`, with no certificate unless the root relaxation itself is infeasible. When the root's own point is an integer point, the answer is `:unbounded` with it, in one node. A `:budget` answer from that search has no bound.
- **Termination** is guaranteed when every integer variable is bounded. With unbounded integer variables the search may not end (`2x − 2y = 1` over free integers): the budgets are the answer.
- **Statistics:** `(simplex-backend-nodes b)`: the relaxations solved to an answer in the last solve (0 before any solve, 1 for an answered continuous problem; a node cut short by the budget is not counted). The plist of `simplex-backend-statistics` stays `(:iterations n :pivots n)`, summed over nodes: a 0.1.x test pins its shape.
- **Its tests:** the protocol's conformance (exact, with the integer tests) on a `simplex-backend`; a knapsack, an assignment, a small set cover and mixed integer problems by hand; equality with the reference on `random-integer-problem` and `random-zero-one-problem`; determinism; the node limit and the budget (`:feasible`, the bound on the right side of the optimum, `store-value` to `:optimal`); statistics.

### The bridge: optimize-protocol/sat

```lisp
;; package optimize-protocol/sat
(make-instance 'sat-bridge-backend &key sat-backend strategy)
(sat-bridge-backend-sat-backend b)      ; default: a fresh sat-backend-cdcl:cdcl-backend per bridge
(sat-bridge-backend-strategy b)         ; sat-protocol's MINIMIZE strategy; NIL: its default
(backend-capabilities b) → (:linear :integer :exact :lex :core)

optimize-not-zero-one                   ; an optimize-unsupported (missing: NIL)
(optimize-not-zero-one-variable c)      ; the first variable, in declaration order, that is not 0-1
(optimize-not-zero-one-reason c)        ; a string

(problem-pseudo-boolean problem) → pseudo-boolean          ; type PSEUDO-BOOLEAN
(pseudo-boolean-formula pb)   → a sat-protocol formula
(pseudo-boolean-named pb)     → ((row-id . formula) …)      ; every row of problem-rows, in row order
(pseudo-boolean-objective pb) → NIL | ((weight . literal) …) | (:lex part…)
(pseudo-boolean-values pb model) → ((name . 0|1) …)         ; declaration order
(pseudo-boolean-cost pb cost) → the problem's objective     ; a list of costs for :lex

(pseudo-boolean-problem formula objective) → problem
```

**It is a backend.** It takes **0-1 problems**: every variable is `:boolean`, or `:integer` with both bounds inside `[0, 1]`. Rows and objectives are linear with rational coefficients; each row and each objective is scaled by the lcm of its denominators, exactly.

- Anything else signals `optimize-not-zero-one` from `backend-solve` (so after the capability check of `solve`), with the restart `use-backend` (a backend: the problem is solved there with `solve`, same budget), and from `problem-pseudo-boolean`. The reasons: a `:real` variable; an integer with a wider range or none.
- The bridge declares no `:strengths`: the stages add an error variable per soft row, which is not a 0-1 variable, so a problem with soft rows is refused. It declares `:lex` and gets a `:lex` problem as it is.

**Mapping.** One SAT variable per problem variable, named by the variable's name (`(sat-var name)`), true for 1.

- A row `Σ aᵢxᵢ <= b`: a term with `aᵢ < 0` is rewritten on the negated literal (`a·x = a + |a|·(not x)`), which gives a pseudo-Boolean at-most over literals with positive integer weights (`sat-pb-at-most`). `>=` is the negation, `=` is both. The bound rows are rows like any other.
- `pseudo-boolean-formula` is true of an assignment exactly when the 0/1 values satisfy the problem; each formula of `pseudo-boolean-named` is true exactly when its row holds. The form of the formulas is not specified (sat-protocol folds trivial ones to constants).
- The objective is `((weight . literal) …)` with positive integer weights, as `minimize` takes it; `:maximize` is the negation; an offset and a scale are kept so that `pseudo-boolean-cost` maps a SAT cost back to the objective **exactly**; a `:lex` objective maps to `(:lex part…)`. NIL when there is nothing to minimise (no objective, or a constant one): then `(pseudo-boolean-cost pb 0)` is the objective (NIL without one).

**Results back.** A model gives the values 0 and 1, exact.

| sat-protocol | Answer |
|---|---|
| a model, `optimal-p` true (or a plain `solve`) | `:optimal`; the `(:feasible :values …)` certificate (none for a `:lex` problem, as `make-solution` has it); no duals; `solution-bound` the objective |
| an incumbent, `optimal-p` NIL (the anytime answer under a budget) | `:feasible`; the certificate; `solution-bound` the **trivial bound** `(pseudo-boolean-cost pb 0)`: the objective's best value over the box, rows ignored, always finite |
| UNSAT | `:infeasible`, **no certificate** (a DRAT proof is sat-protocol's, not a Farkas certificate) |

**Cores back.** `backend-infeasible-core` has its own method: sat-protocol's `unsat-core` over `pseudo-boolean-named`, the names back as row ids in row order; `:minimal t` gives an irreducible core. **For problems whose variables are all `:boolean`.** With an `:integer` variable it signals `optimize-not-zero-one` (that variable): the range of an `:integer` variable is two rows a core may need, and sat-protocol cannot leave a range out.

**Budget.** `solve … :budget n` is `minimize`'s `:budget` (SAT decisions: the bridge's step).

- Out of budget, the bridge calls `signal-budget-exceeded` with the budget. Unhandled: `:feasible` when sat-protocol returned an incumbent, `:budget` when it had no answer at all. `store-value n` goes on with `n` more decisions.
- **Limitation, recorded:** sat-protocol's `minimize` front end offers `continue` (double the budget) and `use-value` on its "no answer at all" condition, and no `store-value`; a run with an incumbent returns and cannot be resumed. So "goes on" may be a new `minimize` with the larger budget and the incumbent as `:hint`: the answer is the same, the work is not shared. The tests ask only for the statuses and that `store-value` reaches the optimum.

**Limit** (decided by the owner 2026-12-26, [optimize-protocol#18](https://github.com/egao1980/optimize-protocol/issues/18): documented, no change of behaviour or API). A weighted row together with a weighted objective (a knapsack) belongs to branch and bound beyond about 30 Booleans.

- Choose it in the call: `(solve p :backend (make-instance 'optimize-backend-simplex:simplex-backend))`.
- Staying on the bridge: `(solve p :backend bridge :budget n)` answers `:feasible` with the best point found, or `:budget` without one.
- Seconds to the proof, the knapsack of the [README](https://github.com/egao1980/optimize-protocol#when-to-use-branch-and-bound-instead), bridge and branch and bound: 20 items 0.05 and 0.001; 25 items 0.92 and 0.013; 30 items 23.9 and 0.006. Apple M4, macOS arm64, SBCL 2.6.11, optimize-protocol 0.10.0, optimize-backend-simplex 0.4.0, sat-protocol 0.8.0, sat-backend-cdcl 0.5.1. Another knapsack of 35 items had no proof on the bridge after 90 s.

**And back.** `(pseudo-boolean-problem formula objective)` is the 0-1 problem of a sat-protocol formula and a `((weight . literal) …)` objective (NIL: none), so a pseudo-Boolean `minimize` can be solved by branch and bound.

- One `:boolean` variable per SAT variable of the formula or of the objective. A SAT variable's name must be a name of the grammar (a symbol), else `optimize-syntax-error`.
- The formula subset: the constants, a literal, a clause (`:or` of literals, the row `Σ literals >= 1`), an at-most node, cardinality or pseudo-Boolean (the row `Σ wᵢ·literalᵢ <= k`), and a conjunction of those. A negated literal is `1 − x`. Anything else (`:not` of a compound, `:iff`, `:implies`, a clause over compounds) is an `optimize-syntax-error` with the formula's sexp as its form.
- The objective: weights are positive integers and each term is a literal, else `optimize-syntax-error`. The problem minimises `Σ wᵢ·literalᵢ`, so its objective **is** the SAT cost.
- The problem is satisfied by 0/1 values exactly when the formula is true of them. The form of its rows is not specified.

### Where 0.5.0 departs from the sketch and the OP3 row

| The sketch or the roadmap said | 0.5.0 | Why |
|---|---|---|
| `:feasible` and the bound arrive with OP8 | they arrive here | branch and bound under a budget has an incumbent on the first day; the owner's fifth sentence |
| a gap tolerance option on the solver | none anywhere; the gap is a measured fact | "good enough" is the caller's purpose, stated as acceptance criteria |
| certificates for integer optima | `(:feasible :values …)`, and the `:optimal` certificate only when the relaxation's optimum is integral | a search tree is not a small certificate |
| `check-certificate` answers `:unsupported` for integer problems | it checks them | the relaxation's proofs carry over; a point's feasibility and integrality are checkable |
| a restriction has exactly the rows named | a Boolean keeps its range | a Boolean without its range is not a Boolean; the bridge and cores need it |
| the bridge resumes a SAT search under `store-value` | a new `minimize` with a hint | sat-protocol's `minimize` has no `store-value` and cannot resume a run that returned |
| the bridge finds cores of every 0-1 problem | of problems of `:boolean` variables | the range of an `:integer` variable is rows; SAT cannot drop them |
| HiGHS solves MIP in this slice | not built; an issue on `optimize-backend-highs` | the binding's safe layer covers LP only. To do there: declare `:integer` through the raw layer (`highs-pass-mip` / `highs-change-col-integrality`); a run stopped by a limit with an incumbent is `:feasible` with HiGHS's dual bound as `solution-bound`; state an accuracy; no duals or certificates for MIP beyond `(:feasible :values …)`; pass the accepted suite's integer tests |

**0.4.0 tests changed by the contract** (each pinned what 0.5.0 accepts or adds): `:kind :boolean` as a syntax error (`make-problem`, and `add-variable` on a session); `(:feasible …)` as a malformed certificate; `:unsupported` for certificates of integer problems (linear and quadratic); the reference backend as a backend without `:integer`; the two whole fact sets of `:optimal` answers, which gain the bound and gap facts. The list with file and test names is in the contract commit of optimize-protocol.

### As built (OP3, 2026-12-25)

- **Published:** `optimize-protocol` 0.5.0 on GHCR, with the systems `optimize-protocol`, `optimize-protocol/acceptance`, `optimize-protocol/conformance` and the new `optimize-protocol/sat` ([optimize-protocol#17](https://github.com/egao1980/optimize-protocol/pull/17), fixes [#15](https://github.com/egao1980/optimize-protocol/issues/15) and [#16](https://github.com/egao1980/optimize-protocol/issues/16)); `optimize-backend-simplex` 0.2.0 ([optimize-backend-simplex#7](https://github.com/egao1980/optimize-backend-simplex/pull/7)). Three team-solve runs, the contract (this section, failing tests and stubs) first each time: two on the protocol (integer variables and the bridge; then staged accuracy and coarseness), one on the backend.
- **Tests** (SBCL 2.6.11, Windows x86-64, `cl-repo test` in a fresh process): optimize-protocol 1146 own tests (911 at 0.4.0), 574 exact conformance tests (457), 237 accepted conformance tests (164) and 205 tests of the bridge. optimize-backend-simplex: 488 own tests (173 at 0.1.1) and the 574 and 237 conformance tests. The published `optimize-backend-cassowary` 0.1.0, `optimize-backend-qp` 0.1.0, `optimize-backend-highs` 0.1.0 and `optimize-backend-osqp` 0.1.0 pass their own suites on 0.5.0 unchanged: none declares `:integer`, so the integer conformance tests skip for them.
- **No CI test leg ran**: the test workflows were disabled by the owner. Linux, macOS, and CCL, ECL and ABCL were never run for 0.5.0 or for the simplex backend 0.2.0.
- **0.4.0 and 0.1.x tests changed in the contract commits:**
  - `tests/grammar.lisp`: `make-problem-refuses-variables` (the row `:kind :boolean` removed).
  - `tests/sessions.lisp`: `changes-are-checked-like-the-problem` (that row removed); `make-session-checks-the-backend-as-solve-does` (the backend that lacks `:integer` is now a staging backend with `:linear` only).
  - `tests/certificate.lisp`: `malformed-certificate` (the `(:feasible …)` row removed); `unsupported-problem`, renamed `an-integer-problem-is-checked` (three `:unsupported` become real verdicts).
  - `tests/kkt.lisp`: `certificates-of-quadratic-problems-the-checker-does-not-know` (two `:unsupported` become verdicts).
  - `tests/acceptance.lisp`: whole fact sets gain the `:bound`, `:gap` and `:relative-gap` facts (first run) and the `:expected`, `:coarseness` and `:no-estimate` facts (second run); `the-default-criteria-are-data`, `an-exact-answer-is-accepted` and `extending-criteria` gain the fact `(:coarseness-limit 1)`.
  - `tests/integer-acceptance.lisp`: `facts-of-an-unproven-integer-answer` gains the estimate facts (second run).
  - `tests/main.lisp`: the verdict also runs the integer stand-ins and the bridge tests.
  - optimize-backend-simplex, `tests/simplex.lisp`: `capabilities` (the new list).
- **The protocol.** Each rule of a variable and of a solution is decided once, in `parse-variable` and in `make-solution`. `check-certificate` is one ordered check: the `:feasible` claim before `:unsupported`, `:not-integral` after `:infeasible-point`. The stages gain one exit, for `:feasible`. The kind enters the change stream in one place.
- **Acceptance.** Three pure interval functions, the new facts, and the rules as data; the estimates and the ratio are computed when the facts are made. The verdict is logic-protocol's, as in 0.4.0.
- **The bridge.** Two one-way translations, problem to pseudo-Boolean and formula to problem, with no shared normal form. The budget is a loop of `minimize` calls under a cumulative allowance, the bridge keeping the best model between them and passing it as the hint: sat-protocol's `minimize` cannot resume a run that returned ([sat-protocol#25](https://github.com/egao1980/sat-protocol/issues/25)). Cores are `unsat-core` over the named rows. `use-backend` is a `restart-case` around the refusal. Run on sat-protocol 0.7.1 and sat-backend-cdcl 0.5.1; the declared floors are 0.6.1 and 0.5.0.
- **The simplex backend.** A node is the caller's rows plus a few branch rows; a new branch replaces the older one on the same variable and side. Each node is solved cold by the simplex of 0.1.x with one iteration counter shared over the search, so `store-value` resumes in place. One agenda list: its head is popped until the first incumbent, then it is scanned for the best bound, then the deeper node, then the older. A continuous problem is one root node. The statistics plist keeps its shape; `simplex-backend-nodes` is added.
- **Demo:** [`cl-stack-demos/harness/optimize`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/optimize), sections 16 to 21: an integer problem to its proof; a budgeted `:feasible` run judged for a loose and for a strict purpose; the SAT bridge; coarseness; conditions and restarts; times.
- **Measured** by the demo (SBCL 2.6.11, Windows x86-64, the machine busy with other lanes): branch and bound on the simplex backend, to proof, next to the bridge on the same problem.

  | problem | variables | rows | nodes | iterations | branch and bound | bridge |
  |---|---|---|---|---|---|---|
  | knapsack, 10 items | 10 | 21 | 39 | 523 | 0.7 ms | 2.0 ms |
  | knapsack, 20 items | 20 | 41 | 207 | 7323 | 29 ms | 1.2 s |
  | knapsack, 30 items | 30 | 61 | 55 | 2649 | 12 ms | not finished: `:feasible`, 636 of 661, under a budget of 100000 decisions, 4.2 s ([optimize-protocol#18](https://github.com/egao1980/optimize-protocol/issues/18)); with sat-protocol 0.8.0 proven in 25 s (macOS arm64) |
  | assignment, 4 by 4 with a side row | 16 | 41 | 20 | 481 | 4.0 ms | 1.4 ms |
  | set cover, 12 by 10 | 10 | 32 | 1 | 19 | 0.1 ms | 0.2 ms |
  | set cover, 30 by 20 | 20 | 70 | 21 | 3049 | 276 ms | 5.9 ms |

  A 25-item knapsack stopped at 40 nodes answers `:feasible` with the objective 507, the bound 11980/23 and the gap 319/23; run to proof it gives 519 in 483 nodes and 18779 iterations. So neither is ahead on every problem: weighted knapsacks go to branch and bound, the larger set cover to the bridge. No comparison with HiGHS was run: `optimize-backend-highs` does not declare `:integer`.
- **Where the build departs from or adds to the contract.** Each is the lane's reading, for the owner's review; the subsections above already carry them.
  - `:feasible`, `solution-bound` and `solution-gap` enter here and not in OP8.
  - No gap tolerance anywhere: acceptance decides.
  - An `:optimal` answer gains the gap facts `[0, 0]` (and the bound), so whole fact sets of 0.4.0 grew.
  - Node and time limits are initargs of the backend, not keys of the protocol.
  - The certificate of an integer answer is `(:feasible :values …)`, except at the root.
  - An infeasibility found by search has no certificate.
  - QP nodes are refused.
  - The bridge's budget is emulated (the loop above).
  - The bridge gives cores only when every variable is `:boolean`.
  - A Boolean keeps `[0, 1]` in `restrict-problem`.
  - A `:lex` answer of the bridge has no certificate.
  - The accepted suite does not hold a `:feasible` answer to the reference's optimum.
  - Coarseness: the default ratio limit is 1; the derivations are three (bounds, right-hand side, objective range); two estimates stated for one quantity both apply; the "no estimate" line appears for accepted answers too; a tiny right-hand side or bound makes an honest answer wide (recorded above, not solved).
  - Untouched: the second half of [optimize-protocol#5](https://github.com/egao1980/optimize-protocol/issues/5) (the slack of a stage hold on a float backend) and [#11](https://github.com/egao1980/optimize-protocol/issues/11) (certificates for staged answers).
- **Found, filed:** `minimize` has no `store-value` and cannot resume ([sat-protocol#25](https://github.com/egao1980/sat-protocol/issues/25)); HiGHS should declare `:integer` ([optimize-backend-highs#4](https://github.com/egao1980/optimize-backend-highs/issues/4)); the bridge does not finish a 30-item knapsack ([optimize-protocol#18](https://github.com/egao1980/optimize-protocol/issues/18)); review leftovers ([optimize-protocol#19](https://github.com/egao1980/optimize-protocol/issues/19)).
- **Open after OP3:** the four above; optimize-protocol [#5](https://github.com/egao1980/optimize-protocol/issues/5) (second half), [#11](https://github.com/egao1980/optimize-protocol/issues/11), [#13](https://github.com/egao1980/optimize-protocol/issues/13), [#14](https://github.com/egao1980/optimize-protocol/issues/14); optimize-backend-simplex [#3](https://github.com/egao1980/optimize-backend-simplex/issues/3), [#4](https://github.com/egao1980/optimize-backend-simplex/issues/4), [#6](https://github.com/egao1980/optimize-backend-simplex/issues/6); [optimize-backend-qp#2](https://github.com/egao1980/optimize-backend-qp/issues/2); [optimize-backend-highs#3](https://github.com/egao1980/optimize-backend-highs/issues/3); [cl-stack#1127](https://github.com/egao1980/cl-stack/issues/1127); [cl-stack#1131](https://github.com/egao1980/cl-stack/issues/1131).
- **For the next slices.**
  - **OP4** (`logic-protocol/optimize`): variable facts carry a kind (`:integer`, `:boolean`); a session with integer variables re-solves on the simplex backend; `:feasible` is an answered status for `update`.
  - **OP7** (`project`, `entails-p`, `implied-bounds`): defined on real variables. With integer variables they hold for the relaxation only, and OP7's contract must say so; `problem-integer-variables` tells.
  - **OP8:** `:feasible`, `solution-bound`, `solution-gap`, the `(:feasible …)` certificate and the `(:answered)` rule are here. OP8 adds `solution-proven-p`, anytime `:on-improve`, `:seed`, `:hint` and a protocol `:timeout`, and may use acceptance as the stopping rule. A `:feasible` answer with no bound has no gap facts.
  - **CL3** ([constraint-logic](constraint-logic.md), integer and Boolean variables): can start. `:integer` on the simplex backend, 0-1 problems on the bridge; cores of integer problems are irreducible through the default method, at one search per dropped row.
  - **OSQP:** nothing is required. Staged answers now carry its stated accuracy (#15); the default criteria now refuse its unconverged answers by coarseness (#16).
  - **HiGHS:** [optimize-backend-highs#4](https://github.com/egao1980/optimize-backend-highs/issues/4).

---

## OP4 contract: logic-protocol/optimize (logic-protocol 0.9.0)

> **Moved (2026-12-26, [cl-stack#1281](https://github.com/egao1980/cl-stack/issues/1281)).** The system is `optimize-protocol/logic` since optimize-protocol 0.10.0 (package `optimize-protocol/logic`, nickname `stack-optimize-logic`, same symbols), and its tests are `optimize-backend-cassowary/logic/tests`. logic-protocol 0.10.0 depends on no optimize system. `optimize-protocol/acceptance` loads no logic backend since 0.10.0: it runs on `logic-protocol:*logic-backend*`, so a system that judges depends on logic-backend-datalog itself. The contract below is unchanged otherwise.

Problems from facts, fact deltas into sessions, an infeasible core explained back to the rules and facts that produced it. Queue item [cl-stack#1135](https://github.com/egao1980/cl-stack/issues/1135). It adds a system; nothing of logic-protocol 0.8.1 or optimize-protocol 0.5.0 changes. The tests in `logic-protocol/optimize/tests` are the specification where this text is silent. Everything here is a locked decision of this slice.

**What the owner said** (2026-12-24): "use full power of Lisp, datalog, sat etc"; "steer towards recomposable dynamic applications and AI agent interaction"; asked "can constraints be datalog?", then "yes add as an extension protocol that builds on top of logic and optimization" (that protocol is [constraint-logic](constraint-logic.md); this bridge is the simple half); "we can include optimization based on heuristics too into the design of both protocol"; and on acceptance the sentences quoted in the [acceptance contract](#acceptance-contract-optimize-protocol-040).

**The reading this contract builds on** (the lane's, for the owner's review; only the sentences above are the owner's):

- **The problem is facts.** A fixed vocabulary of three relations in a logic program's model (`:variable`, `:row`, `:term`) is the problem. Rules derive them from the application's facts; nothing else is needed to say which constraints hold now.
- **Names are two constants.** A rule cannot build a symbol and a constant cannot be a list ([logic-protocol#30](https://github.com/egao1980/logic-protocol/issues/30)), so a variable is named by a pair, *what* and *of whom* (`width sidebar`), and so is a row (`min-width sidebar`). One rule then states a constraint for every panel. The bridge keeps the map between pairs and optimize-protocol's symbols.
- **No arithmetic in rules** ([logic-protocol#34](https://github.com/egao1980/logic-protocol/issues/34)): a row is a right-hand side and a set of term facts, each a coefficient on one variable. Numbers that need computing are computed in Lisp and stated as facts.
- **The objective is not a fact.** Stating the objective in logic is the open question [cl-stack#1131](https://github.com/egao1980/cl-stack/issues/1131). Here it is an argument, given once; that argument is the seam. Soft rows (strengths) are facts.
- **Acceptance is reused, not rebuilt.** `optimize-protocol/acceptance` judges the answer. This bridge adds only the facts that tie its symbols back to the pairs.
- **Everything is data** an agent can read and produce: the vocabulary, the changes a delta made, the values as facts, the explanation.

### Systems

- `logic-protocol/optimize` (new; package `logic-protocol/optimize`, nickname `stack-logic-optimize`; `src/optimize/`). Depends on `logic-protocol` and `optimize-protocol` (0.5.0 or later) and uses only what they export. No backend of either family is loaded by it: the logic backend is the program's, the optimize backend is `:backend` or `optimize-protocol:*optimize-backend*`. A caller that never uses it loads none of it.
- `logic-protocol/optimize/tests` (new; `tests/optimize/`). Depends on `logic-backend-datalog`, `optimize-backend-simplex`, `optimize-backend-cassowary` and `optimize-protocol/acceptance`. `logic-protocol/tests` depends on it, so one `asdf:test-system "logic-protocol"` is the verdict.
- `logic-protocol` itself is unchanged apart from its version, 0.9.0.

### The vocabulary

Facts of a logic program's model, base or derived. The relations are keywords. `N`, `K`, `F` are constants of logic-protocol (symbols, keywords, strings, rationals).

| Fact | Meaning |
|---|---|
| `(:variable N K)` | a real variable named by the pair `N K` |
| `(:variable N K KIND)` | `KIND` is `:real`, `:integer` or `:boolean` |
| `(:row F K REL RHS)` | a required row named by the pair `F K`: `Σ terms REL RHS`. `REL` is `:<=`, `:>=` or `:=`; `RHS` a rational |
| `(:row F K REL RHS LEVEL)` | the same with a strength: `LEVEL` is `:required` or a level in force; weight 1 |
| `(:row F K REL RHS LEVEL WEIGHT)` | `WEIGHT` a positive rational |
| `(:term F K N J C)` | row `F K` has the term `C` times the variable `N J`; `C` a rational |

- **Variables are free.** There are no bound facts: a bound is a row with one term, so it has a name and appears in a core like any row. A `:boolean` has its range `[0, 1]` from optimize-protocol.
- **Terms add.** The coefficient of a variable in a row is the sum of `C` over the row's `:term` facts for it. A coefficient of 0 is no term. A row with no terms is the constant row `0 REL RHS`.
- **One fact per name.** More than one `:variable` fact for a pair `N K` (`(:variable w a)` beside `(:variable w a :real)` included), or more than one `:row` fact for a pair `F K`, is a conflict.
- `+vocabulary+` is `(:variable :row :term)`. `(problem-facts program)` is the vocabulary facts in the program's model, sorted by `logic-protocol:fact<`.

**Checks**, in this order, each over the whole set of vocabulary facts; the first reason that has offending facts is signalled with all of them:

| Reason | Offending facts |
|---|---|
| `:malformed-fact` | a vocabulary fact of another shape: a wrong number of arguments, a `KIND` or `REL` not listed, an `RHS` or `C` that is not a rational, a `LEVEL` that is not a symbol, a `WEIGHT` that is not a positive rational |
| `:conflicting-variable` | every `:variable` fact of a pair that has more than one |
| `:conflicting-row` | every `:row` fact of a pair that has more than one |
| `:unknown-level` | a `:row` fact whose level is neither `:required` nor in force |
| `:unknown-row` | a `:term` fact whose row has no `:row` fact |
| `:unknown-variable` | a `:term` fact whose variable has no `:variable` fact |

### Surface

```lisp
+vocabulary+                                   ; (:variable :row :term)
(problem-facts program) → facts

;; a fact session: a program's vocabulary facts as an optimize-protocol session
(make-fact-session program &key backend objective levels violation) → fact-session
(fact-session-program fs) → program
(fact-session-session fs) → the optimize-protocol session
(fact-session-problem fs) → problem            ; (optimize-protocol:session-problem (fact-session-session fs))
(fact-session-facts fs)   → facts              ; the vocabulary facts the session reflects, sorted by fact<

;; names: pairs in logic, symbols in optimize-protocol
(variable-symbol fs n k) → symbol | NIL        (variable-key fs symbol) → (n k) | NIL
(row-symbol fs f k)      → symbol | NIL        (row-key fs id)          → (f k) | NIL
(name-facts fs) → ((:variable-name SYMBOL N K) … (:row-name SYMBOL F K) …)

;; deltas
(apply-delta fs delta) → changes               ; a logic-protocol delta, as update / add-rules / tick return it
(synchronize fs) → changes                     ; the same from the program's model, for a caller without the delta
(update-facts fs &key assert retract budget logic-budget) → value-delta, status, changes

;; values
(fact-values fs) → ((n k value) …)             (fact-value fs n k) → value, T | NIL, NIL
(value-facts fs) → ((:value n k value) …)      ; sorted by fact<

;; why not
(explain-core fs &key (minimal t)) → core-explanation | NIL
(core-explanation-ids ce)        ; the core as optimize-protocol gave it
(core-explanation-core ce)       ; the same as vocabulary facts, in that order
(core-explanation-facts ce)      ; the core facts and the :term facts of their rows, sorted by fact<
(core-explanation-proofs ce)     ; ((fact . proof) …), one per fact of core-explanation-facts, in that order
(core-explanation-base-facts ce) ; the base facts under those proofs, each once, sorted by fact<
(core-explanation-rules ce)      ; the rules those proofs apply, each once (eq)
(core-explanation-text ce) → string

;; conditions
logic-optimize-error             ; a logic-protocol:logic-error (logic-error-program: the program)
   logic-optimize-error-reason (a keyword), logic-optimize-error-facts (the offending facts, sorted by fact<)
;; restart CONTINUE on the six reasons above: go on without the offending facts
;; restart KEEP-REFLECTED (0.11.0), in a conflict with a variable or a row the session has: keep it, leave the new facts out
(keep-reflected &optional condition)           ; invokes the restart; NIL when it is not offered
(fact-session-left-out fs) → facts             ; what a restart left out, sorted by fact< (0.11.0)
```

The package uses neither protocol's package: `update`, `explain` and `use-backend` exist in both.

### Rules

**`make-fact-session`** reads `(problem-facts program)`, checks it, builds the problem and calls `optimize-protocol:make-session` with `:backend` as given (NIL: the default backend). It does not solve. optimize-protocol's own conditions (`optimize-no-backend`, `optimize-unsupported` with their restarts) pass through.

- **The problem.** Variables in `fact<` order of their facts, each `SYMBOL` or `(SYMBOL :kind KIND)` for a kind other than `:real`. Then one constraint per `:row` fact in `fact<` order: `(:constraint ID (REL (+ (* C SYMBOL) …) RHS))`, with `:strength LEVEL` or `:strength (LEVEL WEIGHT)` when the row is soft; `REL` is `<=`, `>=` or `=`; the terms in the order of the row's variables in the problem. How the form is spelt beyond its meaning is not contract; `optimize-protocol:problem-rows` and `problem-soft-rows` of it are.
- **Symbols.** The symbol of a pair is uninterned, its name the two constants printed with `~A` and joined by a dot (`WIDTH.SIDEBAR`). A variable and a row of the same pair have different symbols. A pair keeps its symbol for the life of the fact session, through removal and return. `variable-symbol` and `row-symbol` answer for the variables and rows the session has now, else NIL; `variable-key` and `row-key` are their inverses (`row-key` of any other id is NIL).
- **`:levels` and `:violation`** are given to `make-problem` as they are. The levels in force are `:levels`, or optimize-protocol's default.
- **`:objective`** is NIL or an optimize-protocol objective in which a variable is written as its pair, a list `(N K)`: `(:minimize (+ (cost a) (* 2 (cost b))))`. A two-element list whose head is not named `+`, `-`, `*`, `/` or `square` is a variable. A pair with no `:variable` fact is a `logic-optimize-error` with the reason `:unknown-variable` and the pair `(N K)` as its one "fact"; it has no `continue`. The objective is fixed for the life of the session, as in optimize-protocol.
- **`name-facts`** lists the session's variables, then its rows, each group in the session's order. They are ground atoms over constants: what a caller adds to `optimize-protocol/acceptance:judge … :facts` so that criteria can speak of pairs (`(rule (:too-wide) :- (:variable-name ?x width sidebar) (:measured :value ?x ?lo ?hi) (> ?lo 300))`).

**`apply-delta`** takes the vocabulary facts among `delta-added` and `delta-removed`, and nothing from the program's model: the facts the session reflects become those it reflected, less the removed, plus the added. A removed fact it does not reflect and an added fact it already reflects change nothing. The new set is checked as a whole. Then the optimize session is changed, and the changes made are returned as data, in the order they were made:

```lisp
(:remove-row F K)             ; every row that goes or changes, in fact< order of the old :row facts
(:remove-edit-variable N K)   ; before its variable is removed, when the caller made it an edit variable
(:remove-variable N K)        ; in fact< order
(:add-variable N K KIND)      ; in fact< order; KIND always given
(:add-row F K)                ; every row that comes or changed, in fact< order of the new :row facts
```

- A row **changes** when its `:row` fact or the sum of its terms does, or when one of its variables is removed or changes kind: it is removed and added. A variable whose kind changes is removed and added. A row and a variable that do not change are not touched and not listed.
- A delta with no vocabulary fact returns NIL and touches nothing.
- **Atomic.** A `logic-optimize-error` is signalled before the session is touched. Not handled, the fact session is as it was. `continue` goes on without the offending facts, which are then not reflected, and the remaining set is checked again from the first reason. The session remembers what was left out (0.11.0): every `apply-delta` tries those facts again together with its own. One that is still refused for the same reason stays out without a second condition; a new reason, or another fact of the same pair in a conflict, is signalled. In a conflict `continue` leaves out all the facts of the pair, the one the session had included; `keep-reflected` leaves out only the new ones. `synchronize` reads the model and starts over, so what is still wrong is signalled again. A refusal by optimize-protocol at a delta (`optimize-unsupported`) leaves the fact session as it was too.
- All `(:remove-edit-variable …)` changes come before the first `(:remove-variable …)`. The weight of a `:required` row is ignored.
- A variable of the `:objective` that goes, or changes kind, is a `logic-optimize-error` with the reason `:variable-in-use` and its `:variable` fact; no `continue`.
- `apply-delta` never solves, and never signals because the problem became infeasible.
- What the caller does to the optimize session directly (edit variables, suggested values) is the caller's. An edit variable is removed with its variable, as above. Constraints the caller adds directly are not this contract's.

**`synchronize`** does the same with `(problem-facts program)` as the new set. After it, and after an `apply-delta` given the delta of the one write since the session last reflected the model, `(fact-session-facts fs)` is `equal` to `(problem-facts program)` when `fact-session-left-out` is NIL, and a fresh `make-fact-session` on the program has the same rows and soft rows up to the symbols.

**`update-facts`** is the whole step: `(logic-protocol:update program :assert … :retract … :budget logic-budget)`, then `apply-delta` with its delta, then `(optimize-protocol:update session :budget budget)`. Values: the delta of values as `((n k old new) …)` in the order optimize-protocol gave it, the status, and the changes. With no facts it solves the problem as it stands. When `apply-delta` signals and nobody handles it, the program has the write and the session does not: `synchronize` catches up once the facts are right.

**Statuses** are optimize-protocol's. `:optimal` and `:feasible` give values; after `:infeasible`, `:unbounded` or `:budget` the last values stay. **`fact-values`** is `session-values` with pairs, in the session's order, NIL before the first answer; **`value-facts`** the same as ground atoms, for a caller that asserts the answer into a program (this one or another; the bridge never does).

**Integer and Boolean variables** need a backend with `:integer` (the simplex backend re-solving; the Cassowary backend refuses them, at `make-fact-session` or at the delta that brings one).

**`explain-core`** is NIL when `(optimize-protocol:session-infeasible-core session :minimal minimal)` says the required rows can hold. Otherwise a `core-explanation`:

- `core-explanation-core`: per id of the core, the `:row` fact of that row (the `:variable` fact for a bound id of a variable).
- `core-explanation-facts`: those and the `:term` facts of those rows.
- `core-explanation-proofs`: `(logic-protocol:explain program fact)` for each. The program must still hold the facts the session reflects; a fact that is no longer in the model is a `logic-optimize-error` with the reason `:not-in-model`.
- `core-explanation-base-facts`: `proof-base-facts` of all the proofs together: the application's facts behind the conflict. `core-explanation-rules`: `proof-rules` of all, in order of first use.
- With `:minimal t` the core is irreducible, as optimize-protocol promises: a program holding only the core's facts is infeasible, and feasible without any one of its rows.

**The text.** Symbols are printed by name in lower case, without a package, keywords with their colon, numbers as rationals, strings in double quotes.

```
infeasible: 2 rows cannot hold together
  (:row fits window :<= 500)
    (panel editor)
    (panel sidebar)
    (window-width 500)
  (:row min-width sidebar :>= 600)
    (min-width sidebar 600)
    (panel sidebar)
```

The example shows the format (with free widths those two rows alone can hold; a real panel program has a third row, a lower bound, in its core). The text has no trailing newline. The head line counts the ids of the core (`1 row cannot hold`, `N rows cannot hold together`). Then each fact of `core-explanation-core`, two spaces in, and under it, four spaces in, the base facts under its own proof and the proofs of its row's `:term` facts, each once, sorted by `fact<`, the fact itself left out.

### What the neighbours get

- **UY** (layout constraints): the seam for rules that produce constraints. A layout's variables are pairs (`width sidebar`), its constraints rows; view facts and rules decide which hold; `update-facts` is one step of facts in, moved values out; an impossible layout is explained down to view facts. Edit variables stay on the optimize session, by `variable-symbol`.
- **OP7** (`project`, `entails-p`, `implied-bounds`): `fact-session-problem` is an ordinary problem; `variable-symbol` and `row-key` translate what those functions take and return.
- **CL3 / constraint-logic**: nothing is taken from it. This bridge states which constraints exist; it does not reason about ranges.
- **cl-stack#1131** (the goal in logic): the `:objective` argument is the seam. A later vocabulary for objective terms fills it and needs sessions whose objective can change, which optimize-protocol does not have.
- **Heuristic backends (OP8)**: nothing here depends on the backend; `:feasible` is an answer.

### Not in 0.9.0

Objective terms as facts; bounds as facts; names of more or fewer than two constants (waits for logic-protocol#30); the answer asserted back into the program by the bridge; a session shared between threads.

### As built (OP4, 2026-12-25)

- **Published:** `logic-protocol` 0.9.0 on GHCR, providing `logic-protocol`, `logic-protocol/optimize` and `logic-protocol/conformance` ([logic-protocol#35](https://github.com/egao1980/logic-protocol/pull/35)). One team-solve run: this section, stubs and 153 failing tests first (checked against a throwaway prototype, and against seven deliberately wrong prototypes, each of which failed between 3 and 43 tests), then plan, two proposals, the implementation, review, verify; then an independent code review and a fix pass with 9 more tests.
- **Tests** (SBCL 2.6.11, Windows x86-64, `cl-repo.cmd test` in a fresh process): 291 tests of logic-protocol (unchanged) and 162 of `logic-protocol/optimize`. Published dependents run against the branch with the totals they have on 0.8.1: optimize-protocol 0.5.0 (1146 own, 574 and 237 conformance, 205 bridge), policy-protocol 0.6.1 (161), ui-protocol 0.9.0 (651).
- **No CI test leg ran**: the test workflows were disabled by the owner (the checks on the PR show as skipped). Linux, macOS, and CCL, ECL and ABCL were never run for 0.9.0.
- **A sealed test was fixed in shape** (its own test-only commit, approved by the run's coordinator): the helper that records whether `continue` is offered counted the `continue` restart `sbcl --eval` puts around a whole run, so three tests that expect none failed in a fresh process on a correct implementation. What the tests expect did not change.
- **Design chosen.** The fact session keeps the checked set of facts it reflects and a normal form derived from it; check, derive and diff are pure, and one pipeline serves `apply-delta` and `synchronize`. Every `logic-optimize-error` is signalled before the optimize session is touched, and the reflected set is assigned once, after the last change. Before a delta that can raise the problem's requirements (a variable that is not `:real`, a soft row) the target problem is tried on a scratch session of the same backend, so optimize-protocol's own refusal comes before the first removal.
- **Where the build adds to or departs from the contract** (each the lane's reading, for the owner's review):
  - A variable that a constraint the caller added directly still mentions cannot go or change kind: `:variable-in-use` with its `:variable` fact, before anything changes (from the review; the contract had left such constraints outside). A caller's constraint whose terms on the variable cancel to zero is not seen ([optimize-protocol#20](https://github.com/egao1980/optimize-protocol/issues/20)).
  - "The same rows and soft rows up to the symbols" holds up to order: a session appends what is added, a fresh one sorts.
  - A row is compared by its `:row` fact as written, so adding an explicit `:required` is a remove and an add.
  - Variables and constraints the caller added directly are not in `name-facts`, `fact-values` or the value delta.
  - The report of `logic-optimize-error` is a sentence per reason, then the facts, one per line, printed as the core text prints them.
  - The range of a Boolean never appears in a core (optimize-protocol keeps it in a restriction), so "a program holding only the core's facts is infeasible" holds with the `:variable` facts kept.
  - The `:feasible` test asserts the status, the shape and the feasibility of the incumbent, not which incumbent.
- **Measured** by the demo (same machine, busy with other lanes, one run each) on N panels with rules deriving the layout, Cassowary backend:

  | panels | vocabulary facts | `make-fact-session` | first `update-facts` | a one-fact delta, solved | `explain-core :minimal nil` | `explain-core` |
  |---|---|---|---|---|---|---|
  | 10 | 61 | 0.2 ms | 0.1 ms | 0.2 ms | 0.4 ms | 0.7 ms |
  | 100 | 601 | 1.7 ms | 2.7 ms | 1.2 ms | 4.4 ms | 119 ms |
  | 500 | 3001 | 9.6 ms | 70 ms | 11.5 ms | 31 ms | 11.2 s |

  The delta at 500 panels removes a variable and two rows and rebuilds a 499-term row. The irreducible core is the cost of `session-infeasible-core :minimal t` on the Cassowary backend ([optimize-backend-cassowary#2](https://github.com/egao1980/optimize-backend-cassowary/issues/2)), not of the bridge: the proofs of every fact take 3 to 12 ms.
- **Demo:** [`cl-stack-demos/harness/optimize/facts`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/optimize/facts) ([cl-stack-demos#435](https://github.com/egao1980/cl-stack-demos/pull/435)), run in a fresh process on the published versions, 90 checks: a layout as rules; a fact session and its names; four deltas with their changes and moved values; an impossible window explained down to 10 of 17 application facts and 5 of 8 rules, then recovery; a 0-1 choice with an objective on the simplex backend and the Cassowary backend's refusal; `judge` with `name-facts`; `logic-optimize-error` with `continue` and the answer as facts in a second program; times.
- **Found, filed:** sessions cannot be asked whether they would take a change, nor changed as a whole ([optimize-protocol#20](https://github.com/egao1980/optimize-protocol/issues/20)); facts left out by `continue` are forgotten by later deltas, and `continue` on a conflict drops the variable that was there ([logic-protocol#36](https://github.com/egao1980/logic-protocol/issues/36), fixed in optimize-protocol 0.11.0); a session's answer is not a solution, so it is judged by solving again ([optimize-protocol#21](https://github.com/egao1980/optimize-protocol/issues/21)); `make-session` was seen to refuse without `use-backend` ([optimize-protocol#22](https://github.com/egao1980/optimize-protocol/issues/22), to confirm). Not filed: `deftest-parametrize` evaluates `:ids` in one mode and not the other (egao1980/rove has issues disabled).
- **Open after OP4:** the four above; logic-protocol [#30](https://github.com/egao1980/logic-protocol/issues/30) (names would be one list) and [#34](https://github.com/egao1980/logic-protocol/issues/34) (coefficients would be computed in rules); [optimize-protocol#4](https://github.com/egao1980/optimize-protocol/issues/4) (O(size) per session change, which a delta pays per change); [cl-stack#1131](https://github.com/egao1980/cl-stack/issues/1131).

---

## OP7 contract: optimize-protocol 0.6.0, optimize-backend-simplex 0.3.0

Three questions about the region of a problem, the set of points its required rows allow: which values an expression takes there (`implied-bounds`), whether a constraint holds everywhere on it (`entails-p`, with evidence a checker reads), and what it says about some of its variables alone (`project`, as one canonical problem). Queue item [cl-stack#1143](https://github.com/egao1980/cl-stack/issues/1143). It is what [constraint-logic](constraint-logic.md) needs from this protocol. Nothing of 0.5.0 is renamed or changes its answers. The tests in `optimize-protocol/tests` and `optimize-protocol/conformance` are the specification where this text is silent.

**What the owner said** (2026-12-24): "use full power of Lisp, datalog, sat etc"; "steer towards recomposable dynamic applications and AI agent interaction"; "we have sat / logic solver add linear / quadric programming / optimization to implement layout constraints and other similar problem solving (as protocol with backends)"; constraints in rules are "an extension protocol that builds on top of logic and optimization"; and "On inexact optimization - have logical checker for "good enough"".

**The reading this contract builds on** (the lane's, for the owner's review; only the sentences above are the owner's):

- **Exact or not at all.** A wrong "entailed" makes a rule engine derive a false fact, and a projection that is nearly right is another set. Acceptance decides about inexact *answers* to an optimisation; there is no criterion that makes an inexact entailment true. So the three operations need a backend that declares `:exact`, and there is **no tolerance anywhere** in this slice. A float backend is refused, by name of what it lacks.
- **The questions are asked of the protocol, not of one backend.** The slice row says "on the simplex backend". Here every backend that declares `:linear` and `:exact` answers all three through default methods of the protocol, built on `backend-solve`; a backend may answer faster with methods of its own. That is "as protocol with backends".
- **Answers are data that can be checked and compared.** An entailment comes with multipliers over the problem's row ids, or a point; `check-entailment` reads them with rational sums and no solver, so an agent or a rule engine need not trust the backend. A projection is an ordinary problem in one canonical form: two problems have the same projection exactly when `problem-form` of the two results is `equal`. That is what a store of constraints needs to tell whether it has seen an answer before.
- **Real variables.** The region reads every variable as real. With integer or Boolean variables the three operations answer about the relaxation, as the OP3 section said they would; what that means for each is stated below.

### Systems

- `optimize-protocol` 0.6.0: `src/region.lisp`. Still no dependencies.
- `optimize-protocol/conformance` 0.6.0: `tests/conformance/region.lisp`, part of the exact suite, so `run-conformance` runs it for a backend that declares `:exact`. The reference backend passes it through the default methods.
- `optimize-protocol/acceptance`, `optimize-protocol/sat` and their test systems: unchanged apart from the version.
- `optimize-backend-simplex` 0.3.0 (its own repository; contract below).

### The region

The **region** of a problem is the set of points, over all its variables read as real, that satisfy every row of `problem-rows`: the required constraints and the bounds. The objective, the levels and the soft rows have no part in it. There are no strict inequalities. A quadratic objective does not matter; a problem's rows are always linear.

```lisp
(problem-region problem) → problem
```

- Its variables are those of `problem`, in order. A `:real` variable keeps its form as given. Any other variable is its name alone when it has no bound, else `(name :lower L :upper U)` with the bounds it has, as rationals: a Boolean `b` is `(b :lower 0 :upper 1)`, and an empty range is kept (`(x :lower 2 :upper 1)`).
- Its constraints are the required constraints of `problem` with their ids, in order. A soft constraint is not there, and the positional ids of the others do not move: in `(c0 soft c2)` the region has the ids 0 and 2.
- No `:levels`, no objective. `(problem-rows (problem-region p))` is `equal` to `(problem-rows p)`. `problem-requirements` of a region is `(:linear)`. The region of a region is `equal` to it by `problem-form`.
- A `problem` that is not a problem is a `type-error`, as for `solve`.

**With integer or Boolean variables** the region is the relaxation, and it contains every integer point of the problem. So: bounds are outer bounds (the integer points may leave a smaller range); an entailment that is true holds for every integer point, and one that is false may still hold for all of them (the counterexample need not be integral); a projection contains the projection of the integer points and may be larger. `problem-integer-variables` tells a caller which case it is in. Nothing in this slice enumerates integer points.

### Surface added in 0.6.0

```lisp
(problem-region problem) → problem

(implied-bounds problem expression &key backend budget) → lower, upper, status
;; status ::= :bounds | :infeasible | :budget

(entails-p problem constraint &key backend budget) → entailed-p, evidence, decided-p

(check-entailment problem constraint evidence) → T
                                               → NIL, reason

(project problem variables &key backend budget) → problem, status
;; status ::= :projected | :infeasible | :budget

;; the backend side: generic functions with default methods in the protocol
(backend-implied-bounds backend region expression &key budget) → lower, upper, status
(backend-entails-p      backend region relation   &key budget) → entailed-p, evidence, decided-p
(backend-project        backend region variables  &key budget) → problem, status

;; capabilities:  :bounds   the backend has its own backend-implied-bounds and backend-entails-p
;;                :project  the backend has its own backend-project
```

### Rules

**The backend.** The three operations first read their arguments (so a syntax error comes before any backend is looked for), then choose the backend as `solve` does: `:backend`, else `*optimize-backend*`, else `optimize-no-backend` with the restart `use-backend`. The backend must declare `:linear` and `:exact`; what it lacks is an `optimize-unsupported` naming the backend and the missing capabilities (`(:exact)` for a float backend), with the restart `use-backend`, and the backend given there is checked again. `:integer` is not needed, whatever the kinds of the variables: the backend is only ever given regions. `:duals` and `:certificate` are needed for evidence only. `budget` is `nil` or a non-negative integer.

**Bounds.** `(implied-bounds problem expression)` returns the least and the greatest value `expression` takes on the region, as rationals, with `:bounds`. `expression` is a linear expression over the problem's variables, as `linear-form` reads it; its constant is part of the bounds. A side on which the expression is not bounded is `nil`. A variable no row mentions is free: `nil`, `nil`, `:bounds`. A constant has itself as both bounds. On an empty region there are no bounds: `nil`, `nil`, `:infeasible`. When the budget runs out: `nil`, `nil`, `:budget`. An undeclared name is an `optimize-syntax-error` whose form is the name, also when it cancels (`(- q q)`); an expression that is not linear is refused as `linear-form` refuses it.

**Entailment.** `(entails-p problem constraint)` is true when every point of the region satisfies `constraint`. An empty region entails everything. `constraint` is a relation of the grammar (`<=`, `>=`, `=`, linear on both sides) or `(:constraint id relation)`, whose id must be an id of the grammar and has no other effect. Nothing may follow the relation: `(:constraint id relation :strength …)`, `:required` included, is an `optimize-syntax-error` whose form is the constraint, because a soft constraint is not something a region entails. The third value says whether the question was decided: `t` with either answer; when the budget runs out the three values are `nil`, `nil`, `nil`.

**Evidence** is the second value. It is given when the backend declares both `:duals` and `:certificate`, and is `nil` otherwise (the answer is as good; it is not checkable). `M` below is `((row-id . number) …)` over ids of `problem-rows`, each at most once, in any order; a row left out has the multiplier 0.

| Answer | Evidence | What it claims |
|---|---|---|
| true, `(<= a b)` | `(:entailed :at-most M)` | the rows, each times its multiplier, add up to an inequality with the constraint's coefficients and a right-hand side at least as tight: the constraint is a consequence of the rows |
| true, `(>= a b)` | `(:entailed :at-least M)` | the same for `>=` |
| true, `(= a b)` | `(:entailed :at-most M :at-least M')` | both |
| true, the region is empty | `(:infeasible :multipliers M)` | the rows contradict each other. It is the certificate `solve` gives for an infeasible problem and `check-certificate` accepts it too |
| false | `(:not-entailed :values ((name . number) …))` | a point of the region, every variable once, at which the constraint does not hold |

Signs, in the convention of 0.1.0 duals. For `:at-most` (a consequence of the form `… <= …`): a multiplier is `>= 0` on a `<=` row, `<= 0` on a `>=` row, of either sign on an `=` row. For `:at-least` the signs are the opposite. For `:infeasible`, as for `:at-most`, and the sum is `0 <= c` with `c < 0`. With the constraint written `Σ a·x REL b` (variables on the left, the constant on the right, as `problem-rows` writes a row): `Σ y·row` must have exactly the coefficients `a`, and its right-hand side must be `<= b` for `:at-most`, `>= b` for `:at-least`.

The default method gives, for `:at-most`, `solution-duals` of the maximisation of the constraint's left side minus its right side over the region (for `:at-least`, of the minimisation): row order, zeros left out. When that solve is unbounded, the point is the certificate's point moved along its ray until the constraint fails. A backend's own method may give any evidence the checker accepts; tests of a backend check evidence with `check-entailment`, not with `equal`.

**The checker.** `(check-entailment problem constraint evidence)` returns `t`, or `nil` and the first reason in this order. It uses `problem-rows` only: no backend, no solver, rational sums. Numbers are read with `rational`. A syntax error in `constraint` is signalled as by `entails-p`. It does not look at kinds: evidence is about the region.

| Evidence | Reason | When |
|---|---|---|
| any | `:malformed` | not a list starting with `:entailed`, `:infeasible` or `:not-entailed`; keys other than exactly those the relation needs, each once (`:at-most` for `<=`, `:at-least` for `>=`, both for `=`; `:multipliers`; `:values`); multipliers that are not a list of `(id . real)` over row ids, each at most once (an id of a soft row is not a row id); `:values` that does not name every variable exactly once with a real number |
| `(:infeasible …)` | `:dual-sign` | a multiplier of the wrong sign |
| | `:not-a-contradiction` | the sum has a coefficient left, or its right-hand side is not negative |
| `(:entailed …)` | `:dual-sign` | a multiplier of the wrong sign |
| | `:not-a-combination` | the sum does not have the coefficients of the constraint |
| | `:too-weak` | its right-hand side is on the wrong side of the constraint's |
| `(:not-entailed …)` | `:infeasible-point` | the point breaks a row |
| | `:not-violated` | the constraint holds at the point |

For an equality `:at-most` is checked through first, then `:at-least`. `(:infeasible …)` is accepted for any constraint. Evidence for one constraint is not evidence for another, nor for another problem: the checker says which reason.

**Projection.** `(project problem variables)` returns a problem over `variables` whose region is exactly the set of values of those variables for which the other variables have values that make a point of the region of `problem`. `variables` is a list of declared names, in any order; a name that is not declared, a name given twice or something that is not a name is an `optimize-syntax-error` whose form is that element (the whole argument when it is not a proper list). The empty list is allowed. The result has the kept variables in the declaration order of `problem`, each with its kind, and no objective. The other variables are eliminated as real variables.

**The canonical form** of the result, status `:projected`:

1. **The affine hull first.** Every equality that holds on the projection, written or not (two opposite inequalities, a cycle `x <= y <= z <= x`, bounds that meet), is found and written as equalities in reduced row echelon form over the kept variables in declaration order: each has a pivot, its earliest variable, with coefficient 1; a pivot is in no other row of the result. An equality is `(= (+ (* 1 xp) (* c xj) …) f)` with rational `c` and `f`. A pivot alone, `xp = f`, is not a constraint: the variable is fixed, `(xp :lower f :upper f)`.
2. **Then the inequalities**, with the pivots substituted out, so they are over the free variables only: exactly the rows that are needed (none follows from the others), each once, each scaled by the positive factor that makes its coefficients and its right-hand side coprime integers, written `(<= (+ (* c v) …) b)`, in ascending order of their coefficient vectors over the kept variables in declaration order (a variable not in the row counts 0; vectors are compared element by element from the first).
3. **A row with one variable is a bound**, not a constraint: `:lower` or `:upper` of that variable, as a rational. A pivot has no bounds of its own; its range is said through the free variables.
4. **Constraints** are bare relations, the equalities in pivot order and then the inequalities; their ids are positional. Terms are in declaration order and every term is `(* c v)`, a coefficient of 1 included.
5. **A variable** is its name, or `(name [:lower L] [:upper U] [:kind K])` with the keys it needs in that order; `:kind` only when it is not `:real`.
6. **An empty region** has one projection, status `:infeasible`: the kept variables with no bounds (`name` or `(name :kind K)`) and the one constraint `(<= 0 -1)`. A region with a point, projected onto no variable, is the problem with no variable and no constraint.

This is unique: reduced row echelon form is unique for a given order of variables, and after the substitution the set is full-dimensional in the free variables, where the rows that are needed are determined up to a positive factor, which the scaling fixes. So `equal` on `problem-form` (or on `problem-rows`) of two results decides whether two problems with the same variables in the same order have the same projection. Projecting a result onto its own variables returns it; projecting in two steps is projecting in one. The declaration order is part of the form: the same set with the variables declared in another order is another form.

A Boolean that is kept has the bounds the projection needs written like any variable's (`(b :lower 1/3 :upper 1 :kind :boolean)`); read back as a problem its kind adds the range `[0, 1]` again, which holds on the projection and changes no point of it.

There is no provenance in a projection. Why a row of the result holds is a question for `entails-p` on the original problem with that row: its evidence has the multipliers over the original ids.

**Budget.** `budget` bounds the work as it does for `solve`, and there is one way to run out: `optimize-budget-exceeded` is signalled with the caller's budget and the restart `store-value` (more steps); unhandled, the operation returns its `:budget` answer. It is not an error. Two things count:

- **Each solve the operation runs is given `budget` as it is**, as the stages of `solve-by-stages` are. A solve that answers `:budget` ends the operation with `:budget`. A solve that answers `:feasible` has decided nothing: the operation returns its `:budget` answer and nothing is signalled (added after the review; the lane's reading). One allowance shared by all the solves of an operation is not possible until a sub-solve can run under its caller's budget ([optimize-protocol#9](https://github.com/egao1980/optimize-protocol/issues/9)).
- **The default elimination counts, in one count over the operation, each row it makes by pairing** a row that bounds the eliminated variable from below with one that bounds it from above (a variable with p such rows below and q above counts p·q). A variable taken out through an equality counts nothing; a variable bounded on one side only makes no row. Before the row that would pass the budget, it signals; `(store-value n)` allows n more rows. So, given a budget, a projection whose intermediate rows multiply stops instead of filling memory. With no budget nothing stops it. The budget bounds the rows made and each solve separately, not the number of solves.

Every operation runs at least one solve, so with `:budget 0` on a backend that counts steps every operation runs out. What the tests pin of the row count: a variable between p lower and q upper rows needs a budget of p·q; one less signals once, before the last row; from 0 with one more row each time there are p·q signals. The count on other problems (the order of elimination, which duplicates are dropped before pairing, which redundant rows are removed between eliminations) is the implementation's.

**The backend side.** The three generic functions are called by the three operations after the checks, and by nothing else in the protocol except as said here. They are given the **region** (`problem-region`: real variables, no objective, no soft rows), so a backend never sees a kind. `backend-implied-bounds` gets the expression as written. `backend-entails-p` gets the relation, without the `(:constraint id …)` wrapper. `backend-project` gets the kept names in declaration order and returns the canonical problem of the region and `:projected`, or `:infeasible`, or `:budget` (its first value is then not used); `project` gives the kinds back and makes the canonical empty problem. Default methods, for any backend:

- `backend-implied-bounds`: a minimisation and a maximisation by `backend-solve`.
- `backend-entails-p`: one such solve for `<=` or `>=`, two for `=`, by `backend-solve`, which is where the duals come from.
- `backend-project`: elimination in the protocol, in exact rationals. Every question it has for a solver (is there a point, is this inequality an equality, is this row needed) it asks through `backend-implied-bounds`, never through `backend-solve` directly, so a backend with `:bounds` serves projection with its own method.

A backend declares `:bounds` or `:project` when it has methods of its own; the capabilities are information for a caller choosing a backend and are not required by any operation.

### Conditions

None is new. `optimize-syntax-error` (the offending form), `optimize-no-backend` and `optimize-unsupported` (both with `use-backend`), `optimize-budget-exceeded` (with `store-value`), and `type-error` for an argument that is not a problem.

### Conformance (0.6.0)

In the exact suite (`run-conformance` on a backend that declares `:exact`; the tests skip otherwise): bounds `equal` to hand-worked values on fixed problems (bounded, unbounded, empty, with integer variables) and to the reference backend's on generated problems, soft and integer ones included; entailment answers equal to the reference's, and evidence, which a backend with `:duals` and `:certificate` must give, of the right kind and accepted by `check-entailment`; projections `equal` by `problem-form` to hand-worked forms and to the reference's; with `:budget 0` each operation signals at least once with the caller's budget and returns its `:budget` answer, `store-value` goes on to the answer without a budget, and a budget that is enough is never reported. A backend that does not declare `:exact` is refused the three operations with `optimize-unsupported` and `use-backend`: the protocol's own tests show it on a stand-in, and the exact suite has the test for when it is run on such a backend (`:suite :exact`); the accepted suite has nothing about regions.

The backend's own row count is not in the suite: a backend with its own `backend-project` counts its own work.

### optimize-backend-simplex 0.3.0

Its own repository, after the protocol is published. Contract:

- It declares `:bounds` and has its own `backend-implied-bounds` and `backend-entails-p`: feasibility is reached once, and the minimum and the maximum are found from the same dictionary, instead of two solves from nothing. Evidence comes from its duals as in the default method.
- It does **not** declare `:project`. Projection is the protocol's elimination asking this backend for bounds; a private elimination in a backend is what [cl-stack#1127](https://github.com/egao1980/cl-stack/issues/1127) rules out.
- `backend-statistics`, where it reports them, cover an operation as they cover a solve.
- The laws its tests pin (the lane's readings, for the owner's review): `:bounds` is appended to the 0.2.0 capability list. The second optimisation starts from the dictionary at which the first became feasible; the feasibility pivots are counted once. `:iterations` and `:pivots` are summed over the operation, each optimisation ending with one answering pass; `simplex-backend-nodes` is 1 after an operation that answered and 0 otherwise; after `project` the statistics are those of its last question. **Budget (law 4, changed in 0.4.0 by the owner's decision of 2026-12-25, "fresh budget"; [optimize-backend-simplex#10](https://github.com/egao1980/optimize-backend-simplex/issues/10)):** each optimisation inside an operation is given `budget` anew, as "each solve is given `budget` as it is" above says of the default methods, and is charged what its own cold solve would take, the shared feasibility pivots included. With F the iterations of a solve of the region with no objective and Cmin, Cmax those of the two cold solves, `implied-bounds` needs a budget of max(Cmin, Cmax) and reports Cmin + Cmax - F + 1 iterations (the statistics law, unchanged). `store-value` resumes in place and allows steps to the optimisation that ran out only. So the same budget, under the same handler, gives the same answer after the same signals as the default methods. (0.3.0 counted `budget` once over the operation: bounds answered from a budget of 3 through the default methods needed 6.) Evidence is the same multipliers as the default method's, in the dictionary's order, not row order: compare evidence with `check-entailment`, never with `equal`. The two methods trust their arguments, which the three operations have read before calling them; a direct call with an undeclared name or a malformed relation is not refused as the default methods refuse it ([optimize-backend-simplex#8](https://github.com/egao1980/optimize-backend-simplex/issues/8)). `:node-limit 0` and `:time-limit 0` give the `:budget` answer without a step; other values do not stop an operation. The backend always gives evidence.
- It passes the 0.6.0 conformance suite, exact and accepted, and its own 0.2.0 tests unchanged.

### What the neighbours get

- **[constraint-logic](constraint-logic.md)** (CL0): a store's satisfiability is `implied-bounds` of a constant (or `solve`); `store-entails-p` is `entails-p`; answers are compared and tabled through `project` onto the variables of the head, by `equal`; evidence is what an explanation of a derived constraint shows.
- **OP4** (`logic-protocol/optimize`): `fact-session-problem` is an ordinary problem, so the three operations take it; `variable-symbol` and `row-key` translate names and the ids in evidence.
- **UY** (layout): the range a width can take under the current constraints is `implied-bounds`; "can this panel ever be wider than that" is `entails-p`.

### Where 0.6.0 departs from the sketch and the OP7 row

| The row or an earlier section said | 0.6.0 does | Why |
|---|---|---|
| "on the simplex backend" | the three operations are in the protocol for every backend with `:linear` and `:exact`; the simplex backend adds its own bounds and entailment and no projection | one elimination, not one per backend (cl-stack#1127); the reference backend and any future exact backend get them for nothing |
| `entails-p`, a predicate | three values: the answer, evidence, and whether it was decided | a `nil` that means "ran out of budget" must not read as "not entailed"; evidence makes the answer checkable |
| nothing about checking | `check-entailment`, `problem-region` | "logical checker"; the region is what the backend methods receive and what the integer caveat is about |
| nothing about the form of a projection | one canonical form | a consumer compares projections |
| one budget for an operation (the lane's first design) | `budget` per solve, and one count of elimination rows | optimize-protocol#9: a sub-solve cannot run under its caller's budget |
| OP3: "defined on real variables … OP7's contract must say so" | said, per operation | |

### Readings of the lane, for the owner's review

None of these is the owner's sentence; each is a decision this contract locks and the tests pin.

1. A backend without `:exact` is refused; there is no inexact or "accepted" variant of the three operations.
2. The region ignores soft rows, levels and the objective, and reads integer and Boolean variables as real; the operations answer about the relaxation and say so.
3. `problem-region` is exported and its variable forms are as written above.
4. `entails-p` takes one constraint, bare or `(:constraint id relation)`, and refuses any key after the relation; it returns three values; an empty region entails everything.
5. The evidence shapes, the keys `:at-most` and `:at-least`, the sign convention, and that `(:infeasible :multipliers …)` is the solve certificate.
6. Evidence is given only by a backend with `:duals` and `:certificate`, and is `nil` otherwise rather than an error.
7. The reasons of `check-entailment` and their order.
8. The canonical form of a projection in all its parts: reduced row echelon form with pivot coefficient 1 and rational coefficients for equalities; coprime integers and the lexicographic order for inequalities; single-variable rows as bounds; fixed variables as two equal bounds; every term written `(* c v)`; the one empty problem `(<= 0 -1)`; kinds kept; declaration order.
9. A projection carries no provenance.
10. The budget: per solve, plus the count of rows made by pairing, signalled before the row that would pass it.
11. Arguments are read before the backend is looked for.
12. The backend generic functions receive the region; `backend-project` returns the canonical problem and `project` restores kinds; the default projection asks only `backend-implied-bounds`.
13. The capabilities `:bounds` and `:project` are information and are required by nothing.
14. The simplex backend gets its own bounds and entailment and no projection of its own.
15. No strict inequalities, no disequalities, no projection of integer points, no session form of the three operations (a session's problem can be asked) in this slice.

### As built (OP7, 2026-12-25)

- **Published:** `optimize-protocol` 0.6.0 ([optimize-protocol#23](https://github.com/egao1980/optimize-protocol/pull/23)) and `optimize-backend-simplex` 0.3.0 ([optimize-backend-simplex#9](https://github.com/egao1980/optimize-backend-simplex/pull/9)) on GHCR. Two team-solve runs, the contract first each time (this section, failing tests, stubs), then an independent code review of each and a test-first fix pass on the protocol.
- **Tests** (SBCL 2.6.11, Windows x86-64, `cl-repo test` in a fresh process): optimize-protocol 1671 own tests (1146 at 0.5.0), 666 exact conformance tests (574), 237 accepted, 205 of the bridge. optimize-backend-simplex 855 own tests (488 at 0.2.0) and the 666 and 237. No 0.5.0 test of the protocol changed. One 0.2.0 test of the backend changed, in its own commit: `capabilities` (the list gains `:bounds`).
- **Dependents on 0.6.0, run before the publish** (each one's own test-op from its published source, the protocol from the branch): `optimize-backend-simplex` 0.2.0, `optimize-backend-cassowary` 0.1.0 and `optimize-backend-qp` 0.1.0 pass their suites and the new region conformance tests through the default methods, unchanged; `optimize-backend-highs` 0.1.0 and `optimize-backend-osqp` 0.1.0 pass theirs and are refused the three operations (`:exact`), checked by hand; `logic-protocol` 0.9.0 passes (`logic-protocol/optimize`: 162 tests).
- **No CI test leg ran**: the test workflows are disabled by the owner. Linux, macOS, CCL, ECL and ABCL were never run for 0.6.0 or 0.3.0.
- **The protocol.** One file, `src/region.lisp`. The backend check is the existing one with one more required capability. Bounds and entailment are `backend-solve` on the region with an objective, so duals are about the caller's row ids. Projection: feasibility first; written equalities by Gaussian substitution (no count); Fourier-Motzkin pairing under the one row count; an exact tidy with no solver (coprime scaling, one row per coefficient vector); then one bounds question per remaining row about the others, which both finds an implicit equality and drops a row that is not needed; then the canonical writer. Rows are sparse terms hashed over every term.
- **What the review found, and the fix pass** (no wrong answer in about 1000 projections against a membership oracle, 4000 entailments and 360 generated problems): rows multiplied unchecked between eliminations (8 variables by 8 dense rows onto 2 exhausted the heap; 7 by 7 took 283 s). Redundant rows are now removed between eliminations whenever a pairing leaves more rows than it found: 7 by 7 takes 4 ms (61 rows made, 154 solves; before 14639 and 26158), 8 by 8 answers in 26 ms. Sparse problems cost about n⁴ through hash collisions of coefficient lists and re-sorting: 200 boxed variables under one sum row went from 2.6 s to 7 ms. An impossible answer of a backend's bounds method is now an `optimize-error`. 1504 projections are `equal` before and after the pass.
- **The simplex backend.** Feasibility is reached on the region with a zero objective row; each optimisation is that dictionary (a copy for the second) with its objective installed by substitution. The 0.2.0 solve path is untouched. Its review (about 60 thousand differential cases against the default methods, plain solves and a membership oracle; every budget from 0 to the full count on 500 operations) found no wrong answer; what it found is recorded in the contract subsection above (the budget, counted once until 0.4.0; evidence order; trusted arguments).
- **Measured** (SBCL 2.6.11, Windows x86-64, a shared machine, single runs). The demo, on the published versions, a layout of n panels: `implied-bounds` 4.7 ms at 100 panels (201 rows; 203 iterations against 403 for two solves, 9.6 ms), `entails-p` 4.6 ms, `project` 8.8 ms. Dense n by n problems with two variables kept, `project`: 7 by 7 about 11 ms, 10 by 10 about 0.2 s; the growth is steep, so give a projection a budget. Own bounds cost about 0.55 of two cold solves where feasibility takes work (60 by 80: 46 s against 80 s, which is [optimize-backend-simplex#3](https://github.com/egao1980/optimize-backend-simplex/issues/3) showing through) and the same where the origin is feasible; on dense projections the backend's own methods save 3 to 28%.
- **Demo:** [`cl-stack-demos/harness/optimize`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/optimize), sections 22 to 27 (bounds of a layout; entailment with evidence, refused and tampered evidence, a counterexample; projections, equal forms, the integer caveat; why a row of a projection holds; conditions and restarts; times), and [`harness/optimize/facts`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/optimize/facts) section 9 (the region of a problem built from facts, an entailment explained down to the application facts).
- **Where the build departs from or adds to the lane's first design.** The budget is per solve plus one count of paired rows, not one allowance (optimize-protocol#9). The backend generic functions receive the region. `problem-region` is exported. A solve that answers `:feasible` gives the `:budget` answer. Between eliminations the default projection removes redundant rows (added by the fix pass). The simplex backend 0.3.0 counted its budget once over an operation; 0.4.0 gives it to each optimisation anew.
- **Not taken into this release:** [optimize-protocol#20](https://github.com/egao1980/optimize-protocol/issues/20), [#21](https://github.com/egao1980/optimize-protocol/issues/21), [#22](https://github.com/egao1980/optimize-protocol/issues/22) (sessions; they would widen the slice), [#18](https://github.com/egao1980/optimize-protocol/issues/18), [#19](https://github.com/egao1980/optimize-protocol/issues/19).
- **Found, filed:** [optimize-protocol#24](https://github.com/egao1980/optimize-protocol/issues/24) (a checked reader for backends, `:feasible` on a region, a budget over an operation, projection cost, the test stand-in), [optimize-backend-simplex#8](https://github.com/egao1980/optimize-backend-simplex/issues/8) (direct calls with malformed arguments), [logic-protocol#37](https://github.com/egao1980/logic-protocol/issues/37) (explain entailment evidence back to rules and facts; region questions on a fact session).
- **For the next slices.**
  - **OP8** (heuristics, `optimize-backend-local-search`): can start. Nothing in 0.6.0 changes `solve`, statuses, certificates or acceptance. A heuristic backend does not declare `:exact`, so it is refused the three operations by name; exact outer bounds of a variable or of the objective for a heuristic's gap or its moves are `implied-bounds` on an exact backend. If OP8 lets a region solve answer `:feasible`, the three operations read it as undecided (optimize-protocol#24, item 2).
  - **CL0** ([constraint-logic](constraint-logic.md)): `store-entails-p` is `entails-p`, `store-project` is `project` (tabling by `equal` on `problem-form`), bounds are `implied-bounds`, explanations read the evidence's row ids. **CL3:** all three answer about the relaxation; an entailment answered true stays true for the integer points.
  - **UY** (layout): the range a size can take under the required constraints is `(implied-bounds (session-problem s) 'width)`; "can this ever exceed that" is `entails-p`, with the rows that prove it. Soft constraints and the objective play no part in either. Cassowary gets both through the default methods (no evidence: it declares no duals).

---

## OP8 contract: optimize-protocol 0.7.0, optimize-backend-local-search 0.1.0

Heuristic optimization in the protocol: a search that can be watched, stopped and resumed (a **run**), objectives that are Lisp functions (a **black box**), seeds, hints, moves as data, a "good enough" that needs a bound, and a conformance suite for backends that search without proving. Queue item [cl-stack#1156](https://github.com/egao1980/cl-stack/issues/1156). Nothing exported at 0.6.0 is renamed, no lambda list loses a parameter, and no 0.6.0 test changes its expectation. The tests in `optimize-protocol/tests` and `optimize-protocol/conformance` are the specification where this text is silent.

**What the owner said** (2026-12-24):

1. "we can include optimization based on heuristics too into the design of both protocol"
2. "Usually numerical optimization engines optimise for a specific set of values to be maximum or minimum, they can give suboptimal solution but that solution can be still acceptable for original purpose of optimization"
3. "On inexact optimization - have logical checker for "good enough""; "That could be simple interval of values as facts etc"; "The goal of optimization could be a datalog query etc, Boolean program", which the owner then named: "Acceptance criteria"
4. "Criteria for coarseness should be relative to expected estimate"
5. "use full power of Lisp, datalog, sat etc"; "steer towards recomposable dynamic applications and AI agent interaction"

**The reading this contract builds on** (the lane's, for the owner's review; only the sentences above are the owner's):

- **A run is an object, on every backend.** Sentence 5 asks for applications and agents that take part in a search. So the search is not hidden inside `solve`: `make-run` gives an object, `advance` continues it, an observer sees each better answer and may stop it through a restart, and the same calls work on an exact backend, where the run is one solve. `solve` is a run advanced once.
- **An answer says no more than was shown** (sentence 2). A run of a heuristic backend answers `:feasible`, a point of the problem checked exactly by the protocol, or `:budget` when it found none. It never answers `:optimal`, `:infeasible` or `:unbounded`: it has no proof. Whether a `:feasible` answer is acceptable is the caller's purpose, not the backend's claim.
- **Good enough is the acceptance checker, used as the test that stops a run** (sentence 3). The criteria are the Datalog rules and the Boolean goal of 0.4.0, over interval facts. "How far from the optimum" is a fact only when there is a bound, so there are criteria that require one (`*bounded-criteria*`), and the limit itself is the caller's fact, relative to the objective (`:relative-gap`, sentence 4). The default criteria are not changed.
- **The full power of Lisp** (sentence 5): an objective may be any function. The protocol evaluates it in one place, reads the value exactly, and says what it can no longer check.
- **Everything random comes from a seed**, through one generator whose numbers this contract pins, so that a run can be repeated on any implementation and a test can state what a backend drew.
- **Moves are data**, and a source of moves is a keyword, a function or an object. A problem stays a form that can be printed and read; its neighbourhood is passed to the run, not stored in it.

### Systems

- `optimize-protocol` 0.7.0: `src/random.lisp`, `src/moves.lisp`, `src/run.lisp`; changes in `problem.lisp`, `solution.lisp`, `certificate.lisp`, `solve.lisp`, `conditions.lisp`. Still no dependencies.
- `optimize-protocol/acceptance` 0.7.0: `src/acceptance/anytime.lisp`, and the facts of a black-box objective. It uses only what `logic-protocol` 0.9.0 and `logic-backend-datalog` export.
- `optimize-protocol/conformance` 0.7.0: `tests/conformance/heuristic.lisp`, the suite `:heuristic`.
- `optimize-protocol/sat` and the test systems: unchanged apart from the version.
- `optimize-backend-local-search` 0.1.0 (its own repository; sketch below, its contract is its own team-solve run).

### Grammar added in 0.7.0

```
objective ::= …
            | (:minimize (:function f (name…)))
            | (:maximize (:function f (name…)))
f         ::= a symbol that is not NIL and not a keyword | a function object

move      ::= (:set name number) | (:step name number) | (:swap name name) | (:moves move…)
source    ::= :flip | :step | :swap | :nudge | a function of (problem values random) | an object with a PROPOSE-MOVE method
hint      ::= NIL | a solution | ((name . number)…)
reason    ::= :finished | :accepted | :timeout | :stopped | :budget
```

### Surface added in 0.7.0

```lisp
;; solutions and objectives
(solution-proven-p solution) → T | NIL
(solution-with-bound solution bound) → solution
(problem-objective-value problem values) → rational | (rational…) | NIL
(problem-objective-function problem) → f, names | NIL, NIL

;; the seeded generator (SplitMix64)
(make-random-source seed) → random-source          ; type RANDOM-SOURCE
(random-integer source n) → integer in [0, n)
(random-fraction source) → rational in [0, 1)
(copy-random-source source) → random-source

;; moves
(apply-move problem values move) → values
(propose-move source problem values random) → move | NIL        ; generic function
(default-moves problem) → (source…)

;; runs, the caller's side
(make-run problem &key backend seed hint bound moves on-improve until) → run
(advance run &key budget timeout until) → solution, reason
(run-solution run) → solution
(run-reason run) → reason | NIL
(run-steps run) → integer                                       ; generic function
(run-improvements run) → integer
(run-problem run)  (run-backend run)  (run-seed run)  (run-bound run)
(run-nearest run) → values, row-ids | NIL, NIL
(stop-run &optional condition)                                  ; invokes the restart STOP-RUN
*run-clock*                                                     ; a function of no arguments → seconds

(solve problem &key backend budget
                    timeout seed hint bound moves on-improve until) → solution

;; runs, the backend's side
anytime-run                                                     ; class
(backend-run backend problem &key seed hint moves) → run        ; generic function
(run-advance run &key budget) → :finished | :budget             ; generic function
(report-incumbent run values &key bound (exact-p t) accuracy objective) → stop-p
(report-nearest run values) → NIL
(run-deadline-passed-p run) → boolean

;; conditions
optimize-black-box-error   ; an optimize-error; readers -form, -value
optimize-unlimited-run     ; an optimize-error; reader -run; restart STORE-VALUE
optimize-refuted-bound     ; an optimize-error; readers -bound, -objective, -run; restarts USE-VALUE, CONTINUE

;; capabilities:  :black-box  :anytime  :moves  :heuristic

;; optimize-protocol/acceptance
(acceptance-test &key (criteria *default-criteria*) accuracy facts) → function of a solution
(advance-until-accepted run &key (criteria *default-criteria*) accuracy facts budget timeout)
  → solution, judgement, reason
*bounded-criteria*

;; optimize-protocol/conformance
(run-conformance backend &key suite relative-gap budget)        ; suite may be :HEURISTIC
*heuristic-relative-gap*   ; 1/10
*heuristic-budget*         ; 2000
```

### Rules

**Proven.** `(solution-proven-p s)` is `t` for `:optimal`, `:infeasible` and `:unbounded` and `nil` for `:feasible` and `:budget`; anything that is not a solution is a `type-error`. `(solution-with-bound s bound)` is for an answer that is not proven, of a problem with one objective and no soft row: a fresh solution equal to `s` (status, values, exactness, accuracy, certificate) whose bound is `bound` read with `rational`, replacing the one there was; `nil` removes it; the gap follows. A proven solution, and a solution of a problem with no objective, a `(:lex …)` objective or a soft row, is returned as it is (`eq`). `bound` that is neither `nil` nor a real is a `type-error`. The bound is the caller's word and is not compared with the objective of `s`, as the `:bound` of `make-solution` is not; a run does compare its bound with its incumbents ([Added after the review](#added-after-the-review)). (0.7.1: `solution-with-bound` compares too. An exact solution strictly better than the bound signals `optimize-refuted-bound`, with `use-value` and `continue`; `make-solution` still does not compare. See [As built](#as-built-op8-2026-12-25).)

**Black-box objectives.** `(:function f (name…))` is the whole objective: it does not nest in an expression and is not a stage of `(:lex …)`. Each name is a declared variable, at most once; the list may be empty or name only some variables; an undeclared name is an `optimize-syntax-error` whose form is the name. A problem with a black-box objective and a soft constraint is an `optimize-syntax-error`: stages are not made for a black box. A constraint is never a black box. A symbol is not resolved when the problem is made; a function object is kept as given (`eq`), so `problem-form` round-trips by `equal`, and through text when `f` is a symbol.

- `problem-requirements` ends in `:black-box`. Every backend of 0.6.0 is refused such a problem by `solve`, `make-run` and `make-session` with `optimize-unsupported` naming `(:black-box)`, before it runs.
- `problem-objective-terms` returns the sense, the form `(:function f (name…))` in place of the terms, and 0. `problem-objective-stages` is `((sense (:function f (name…))))`. A list headed by a keyword is not a list of terms: a backend that declares `:black-box` must look. `problem-objective-function` returns `f` and a fresh list of the names, and `nil`, `nil` for any other problem.
- **Evaluation.** `(problem-objective-value problem values)` is the one evaluator of every objective: `nil` without one, the number for a linear or quadratic one, the list of numbers for `(:lex …)`, and for a black box `f` applied once to the values of its names in their order, read with `rational`, so a float is its exact value. `values` names every variable. It is what `solution-objective` reports.
- **Errors.** A value of `f` that is not a finite real number (not a number, a complex one, an infinity, a NaN) is an `optimize-black-box-error` with the function form and the value. A condition `f` signals, and `undefined-function` for a symbol that names none, pass through unchanged.
- **Certificates.** A point is a point: `(:feasible :values …)` is checked as for any problem. Optimality of a black box has no certificate: `make-solution … :optimal` is allowed (a backend may enumerate), ignores `:duals` and carries the certificate `(:feasible :values …)`; `check-certificate` answers `nil`, `:unsupported` to an `(:optimal …)` or `(:unbounded …)` claim that is well formed. `(:infeasible :multipliers …)` is about the rows and is checked as ever.
- **Facts.** `answer-facts` gives `(:measured :objective 0 lo hi)`, the interval of the number the function gave at the accuracy the answer is read with (as a value is read), and `(:no-estimate :objective 0)`: the problem says nothing about the size of a black box, so it is not judged for coarseness unless the caller states `(:expected :objective 0 e)`. Bound, gap and relative gap are measured as for any objective.
- `problem-convex-p` of a black-box problem is not specified.

**The generator.** `(make-random-source seed)`: `seed` is a non-negative integer, read modulo 2^64. The source is SplitMix64: the state starts at the seed; each word adds `#x9E3779B97F4A7C15` to the state modulo 2^64, then `z = state`, `z = (z xor (z >> 30)) * #xBF58476D1CE4E5B9`, `z = (z xor (z >> 27)) * #x94D049BB133111EB`, both modulo 2^64, and the word is `z xor (z >> 31)`. The first words of seed 0 are 16294208416658607535 and 7960286522194355700. `(random-integer source n)` with `n` up to 2^64 draws one word `w` and returns `floor(w·n / 2^64)`; with a larger `n` it draws `k = ceiling(integer-length(n − 1) / 64)` words, the first the most significant, and returns `floor(w·n / 2^(64k))`. `(random-fraction source)` is one word over 2^64, an exact rational. `(copy-random-source source)` continues from the same state independently. No floats, no `cl:random`. A backend draws from a source made from the seed of its run and from nothing else.

**Moves.** `(apply-move problem values move)` returns a fresh point, in declaration order, with the move applied: `:set` gives the variable the number, `:step` adds it (both read with `rational`, the value stepped from included), `:swap` exchanges two values, `(:moves …)` applies its moves from left to right, and `(:moves)` changes nothing. A value no move touches is kept as it is. The move is checked, the point is not: bounds, rows and kinds are not looked at, since a search may pass through points the problem refuses. Something that is not a move (an undeclared name, a missing or extra argument, a number that is not a finite real) is an `optimize-syntax-error` whose form is that move, the inner one in a composition. `values` names every variable.

`(propose-move source problem values random)` returns a move or `nil` and changes nothing. The built-in sources are stateless, and their draws are pinned:

| Source | Draws, in order | Move |
|---|---|---|
| `:flip` | one over the Boolean variables, in declaration order | `(:set b 0)` when its value is 1, else `(:set b 1)` |
| `:step` | one over the `:integer` variables; then `(random-integer random 2)` | `(:step n 1)` for 0, `(:step n -1)` for 1 |
| `:swap` | `i` below `n` over the integer and Boolean variables in declaration order; `j` below `n − 1` over the others | `(:swap vi vj)` |
| `:nudge` | one over the real variables; `k` below 12; a sign below 2 | `(:step x ±span/2^k)`, plus for 0; `span` is upper − lower when the variable has both and they differ, else 1 |

A source with nothing to move (no Boolean, fewer than two for a swap, …) returns `nil` and draws nothing. Any other symbol is an `optimize-syntax-error` whose form is the symbol. A built-in source reads its arguments before it draws, in this order: the symbol, then the problem and the random source (a `type-error`), then the point, which names every variable (an `optimize-error`); an error leaves the random source as it was. A function is called with `(problem values random)` and its value is the move. An application gives its own neighbourhood as a function or as an object with a `propose-move` method. `(default-moves problem)` is a fresh list of `:flip`, `:step`, `:nudge`, each when the problem has a variable of its kind.

**Making a run.** `make-run` searches nothing. It reads its arguments first: `seed` is `nil` (the seed 0) or a non-negative integer; `bound` is `nil` or a real, read with `rational`, a bound on the objective the caller knows (from an exact relaxation, from `implied-bounds`); `on-improve` and `until` are `nil` or functions; `moves` is a list; anything else is a `type-error`. A hint is a start, not a constraint: `nil`, a solution (its values; none when it has none) or pairs over some or all variables, each at most once, with finite real numbers, which need not be a point of the problem. An undeclared name is an `optimize-syntax-error` whose form is the name, and so is a pair whose number is not a finite real, whose form is the pair. Then the backend is chosen and checked as `solve` does, with the same conditions and `use-backend`, and two additions:

- a backend that declares `:anytime` must itself declare everything the problem requires, `:strengths` and `:lex` included: the protocol does not solve by stages inside its run;
- `moves` that are not `nil` need a backend that declares `:moves`; one that does not is refused with `optimize-unsupported` naming `:moves` after what the problem requires.

The other keys are never refused. A backend without `:anytime` gets the **one-shot run**, in which seed, hint and moves have no effect.

**The backend's side.** A backend that declares `:anytime` has a `backend-run` method that returns a fresh instance of its own subclass of `anytime-run`, one `run-advance` has a method for; something else (a bare `anytime-run` included) is a `type-error`, and a run that `make-run` took before is an `optimize-error` and is left as it was. It is given the seed as an integer, the hint normalised (declaration order, rationals, only what was named; `nil` for none) and the sources of moves: the caller's list as given, or `(default-moves problem)`. The protocol fills in its own part of the run. `(run-advance run :budget b)` continues the search and returns `:finished` when it has nothing more to do, else `:budget`. One step of a backend counts one unit of budget; `run-steps` is the backend's count over all advances. In each step, in this order: when the steps of this advance are used up, `signal-budget-exceeded` as in `backend-solve` (more steps through `store-value`, or return `:budget`); then `(run-deadline-passed-p run)`, and return `:budget` when it is true; then the step. A backend keeps the whole state of its search in the run and has its state complete before it reports, so that it can be stopped after any step.

**Incumbents.** `(report-incumbent run values)` is how a point becomes an answer. It is for the run that is being advanced, from inside its `run-advance`: anywhere else (a run not yet advanced, between two advances, finished, a one-shot run, the advance of another run) it is an `optimize-error`, after the types of its arguments were read, and nothing is recorded.

- The protocol checks it exactly: a point that breaks a row or a bound, or has a fraction where an integer must be, is an `optimize-error` and nothing is recorded. The solution is exact when every value is a rational; a float among the values makes it inexact, checked as it is. With `:exact-p nil` (a float backend's point, with its `:accuracy`) it is not checked and the solution says it is inexact.
- `:objective`, when given and not `nil`, is the objective at the point as the backend already has it: a finite real (else a `type-error`), read with `rational`, the backend's word as `:bound` is. The protocol then does not evaluate the objective, so a black box is called once per point, by the backend. It is not looked at for a problem without an objective. Not given: the protocol evaluates, once.
- `:bound` is a proven bound of the backend's own. The bound of a run only tightens: it is the tightest of the caller's and those reported so far, whether or not the point that came with one became the incumbent, and it is the bound of the run's answer, until an incumbent refutes it (below).
- A point whose objective is not strictly better, in the problem's sense, than the incumbent's is ignored. Without an objective only the first point counts. The value is then `nil`, unless the report tightened the bound while there is an incumbent: the answer is then a fresh solution, that incumbent with the new bound, the `until` in force is asked about it (`on-improve` is not called: there is no new incumbent), and the value is true when it held or stopped the run.
- Otherwise it is the incumbent: `run-solution` is the `:feasible` solution of it, `run-improvements` grows by one, `on-improve` is called with that solution, and then, unless the run was stopped, the `until` in force is asked about it. The restart `stop-run` is available in both. The value is true when the backend must stop now.
- An error of an observer passes through, after the incumbent was recorded, and the run stays usable.

`(report-nearest run values)` records, while there is no incumbent, the point the search is at; like `report-incumbent` it is for the run that is being advanced, and an `optimize-error` anywhere else. `(run-nearest run)` returns the last one and the ids of the rows it breaks, in row order, and `nil`, `nil` once there is an incumbent. This is how a run that found no point says where it got to: its answer is `:budget`, never an infeasible point as a solution.

**Advancing.** `(advance run &key budget timeout until)` returns the answer as it stands and the reason, which `run-reason` keeps. `budget` is `nil` or a non-negative integer, `timeout` `nil` or a non-negative finite real, in seconds (an infinity or a NaN is a `type-error`); `until`, when the key is given (`nil` included), replaces the run's for this advance. Once the arguments are read `run-reason` is `nil` until the advance returns, so it is `nil` after an advance that was left by an error or a throw. In order:

1. A finished run returns `:finished` at once, whatever the keys, and its backend is not called again.
2. When there is an incumbent, the `until` in force is asked about it, with the restart `stop-run` available: when it holds, `:accepted`, no step; when it invokes `stop-run`, `:stopped`, no step.
3. A timeout of 0: `:timeout`, no step, the clock is not read.
4. A run of an `:anytime` backend with no budget, no timeout, no `until` in force and no `on-improve` has no end: `optimize-unlimited-run`, with the restart `store-value` (a budget).
5. The backend searches. The reason is then, first that applies: `:stopped` (the restart `stop-run` was invoked), `:accepted` (`until` held), `:timeout`, else what the backend returned, `:finished` or `:budget`.

`*run-clock*` is read once when an advance with a timeout that is not 0 starts, and once by each `run-deadline-passed-p` of that advance; the deadline has passed when the clock reads the start plus the timeout, or more. Without a timeout the clock is not read. The clock gives a finite real, a rational or a float, read with `rational`; any other value is a `type-error` of the call that read it, with the value as its datum. Tests bind it to a clock of their own; there are no sleeps.

`run-solution`: with an incumbent, the `:feasible` solution, the same object from call to call (and the one `on-improve` saw) until the incumbent or the bound changes; with none, a `:budget` solution with the bound of the run. `run-bound` is the bound of that answer, `(solution-bound (run-solution run))`: `nil` for a problem whose answers have no bound (no objective, a `(:lex …)` objective, a soft row), whatever `make-run` was given.

**The one-shot run** is the run of a backend without `:anytime`. Its step is one solve: `backend-solve` with the budget of the advance, or the staged solve of `solve` when the problem needs stages. A `:budget` answer leaves the run unfinished, with reason `:budget`, and the next advance solves again. Any other answer finishes the run; with values it is the one incumbent: `on-improve` once, then `until`. The reason of that advance is `:stopped`, `:accepted` or `:finished`; every later one is `:finished`. `run-solution` is the backend's own object, unless the caller's bound is tighter than the bound of an answer that is not proven: then that answer with the caller's bound, a fresh solution. `run-bound` is the bound of the answer: its own when it is proven or carries a tighter one. A timeout is honoured before the solve only (0); the solve is not interrupted. `run-steps` counts the solves.

**`solve`** is `make-run`, one `advance` with the budget and the timeout, and `run-solution`: one value. With none of the new keys given, or all of them `nil`, on a backend without `:anytime` it is the `solve` of 0.6.0: the same single call of `backend-solve` (or the same staged calls) and its value as it is. The restart `use-value` for a non-convex problem stays `solve`'s. On an `:anytime` backend `solve` needs an end like any advance.

**What a heuristic backend is refused.** It does not declare `:exact`, so `implied-bounds`, `entails-p` and `project` refuse it by name, as they refuse a float backend. A proof needs a prover. For the same reason `infeasible-core` (and `session-infeasible-core`) refuses a backend that declares `:heuristic` or `:anytime` with `optimize-unsupported` naming `(:core)`, unless it declares `:core` itself.

### Conditions and restarts

| Condition | When | Restarts |
|---|---|---|
| `optimize-black-box-error` (an `optimize-error`; `-form`, `-value`) | the function of a black-box objective returned something that is not a finite real | none |
| `optimize-unlimited-run` (an `optimize-error`; `-run`) | an advance of an `:anytime` run that nothing would end | `store-value` (a budget, a positive integer) |
| `optimize-refuted-bound` (an `optimize-error`; `-bound`, `-objective`, `-run`) | an exact incumbent of a run is strictly better than the bound of the run (0.7.1: also from `solution-with-bound`, for an exact solution strictly better than the bound it is given; `-run` is then `nil`) | `use-value` (another bound), `continue` (no bound) |
| `optimize-unsupported` | as before; also `:black-box`, `:moves`, what an `:anytime` backend must declare itself, and `:core` for a core from a backend that proves nothing | `use-backend` |
| `optimize-budget-exceeded` | as before, from `run-advance` | `store-value` |
| `optimize-error` | a reported incumbent is not a point of the problem; a report outside an advance of its run; a run `backend-run` gave twice | none |

The restart `stop-run` is available while an observer of a run is called, `on-improve` or `until`, and stops the advance that called it, the innermost one. `(stop-run)` invokes it and returns `nil` when there is none, as `cl:continue` does.

### Acceptance

- **The default criteria are unchanged.** They accept a `:feasible` answer without a bound, also under a limit on the gap: a limit on a quantity that is not measured contradicts nothing.
- **`*bounded-criteria*`** is the default criteria with the rule `(:bounded) :- (:measured :gap 0 ?lo ?hi)` and the goal `(and (:answered) (not (:contradicted)) (not (:unsure)) (not (:coarse)) (:bounded))`. An answer without a bound fails it, and the explanation says `failed (:bounded)` and `no (:measured :gap 0 ?lo ?hi)`. Any bound is a bound; how near is the caller's fact, relative to the objective: `(:at-most :relative-gap 0 1/10)`. (0.7.1: a second rule, `(:bounded) :- (:status :optimal)`: a proven `:optimal` answer needs no bound. The explanation of an unbounded `:feasible` answer has one more line, `no (:status :optimal)`.)
- **`(acceptance-test …)`** is a function of a solution that is `t` exactly when `judge` with the same keys accepts it: the `until` of a run. What `judge` would refuse whatever the solution is signalled when the test is made, as `judge` signals it: a `type-error` for criteria that are not criteria, an accuracy that is not `nil` or a non-negative real and facts that are not a list; `optimize-syntax-error` for an estimate that is not a positive real; logic-protocol's own condition for a rule or a fact it refuses.
- **`(advance-until-accepted run …)`** makes that test first, so what it refuses is signalled before the run is advanced and the run is as it was; then it advances with it and returns the answer, its judgement by the same criteria and facts, and the reason. A judgement that does not accept, with reason `:finished`, `:budget` or `:timeout`, says in its explanation what was missing. (0.7.1: the default of both, `*default-criteria*`, was confirmed by the owner. It accepts the first feasible answer; `*bounded-criteria*` is the stricter value.)

### Conformance: the heuristic suite

`(run-conformance backend :suite :heuristic)`; the default suite for a backend that declares `:heuristic`. It needs `:linear` and `:integer`: a backend that does not declare both is refused before any test, with one `optimize-unsupported` naming what it lacks and the restart `use-backend`. It does not ask for the optimum. It asks, on fixed problems worked by hand (a knapsack, a cover whose all-zero point is infeasible, a small integer problem, a box of reals, a problem with no point, a black-box bowl) and on generated ones against the reference backend:

- **honest answers**: values are a point of the problem; the objective is the problem's at that point; a status that says proven is the reference's, with its optimum; no incumbent for a problem without a point; no point better than the optimum; a bound not on the wrong side; the same after 0, 1, 2 and 5 steps;
- **good enough**: with the exact optimum as `:bound`, the answer after `*heuristic-budget*` steps is accepted by `*bounded-criteria*` under `(:at-most :relative-gap 0 *heuristic-relative-gap*)`, for three seeds;
- **seeds**: the same seed gives the same incumbents in the same order and the same answer; no seed is the seed 0;
- **a larger budget is never worse**;
- for `:anytime`: going on equals one longer advance (split budgets); incumbents strictly improve and each is feasible; a run proves nothing; `until` and `stop-run` stop at the first incumbent and the run goes on; the budget is the steps, and `store-value` extends it; a timeout of 0 takes no step; with a clock that ticks once a reading and a timeout of 3 a run takes 2 steps; **a feasible hint is the incumbent after the first step** and the answer is never worse; an infeasible hint is a start;
- for `:black-box`: the function is called, and the answer's objective is its value;
- for `:moves`: a source that is a function is asked, with the problem and a whole point;
- added after the review (`tests/conformance/heuristic-laws.lisp`): **stopping at each incumbent and going on changes nothing** (for `:anytime`; three seeds, the cover and the fixed problems, 80 steps: a run stopped at every incumbent, once by an `until` that holds once for each new answer and once by `stop-run` from `on-improve`, and advanced again each time, has the incumbents, answer, steps and improvements of the run of one advance); **a run leaves nothing in its backend** (on a knapsack no run was given before, the run of seed 1, then of seed 2, then of each again on the same backend object: the repeats equal the firsts); **a partial hint is where a run starts** (for `:anytime`; maximise `100y + x + z` over integers in [0, 9] with the hint `((y . 9))`: after one step there is an incumbent worth 900 or more); **an infeasible hint is where a run starts** (for `:anytime`; the cover with a hint that leaves one row open: after one step the run has an incumbent, or its `run-nearest`, when it reports one, breaks at most one row).

The protocol's own tests run the suite on stand-ins written with the public interface (`tests/climber.lisp`, `tests/review-climbers.lisp`): a seeded hill climber with restarts must pass, and nine wrong ones must each fail: one that reports a point the problem refuses, one that ignores the seed, one that says `:optimal` without a proof, one that loses its state between advances, one that stops at the first point, one that ignores the hint; and, after the review, one whose state is not complete before it reports, one that keeps what its runs found in the backend object, and one that uses a hint only when it is a whole point of the problem.

### Added after the review

An independent review of 0.7.0 (2026-12-25) found 18 holes; the coordinator of the lane decided each, and the rules below are what was built. They are the lane's readings, not the owner's sentences. The sentences of this section they made false were corrected in place; this is the list. No test of 0.6.0 and no contract test of 0.7.0 changed what it expects; two decisions were cut back for that reason and say so.

1. **A bound an incumbent refutes.** A bound is a claim about the optimum: no point is better. An exact incumbent of a run (a point the protocol checked, all values rational) whose objective is strictly better than the bound the answer would carry, in the problem's sense, refutes it. Then, in this order: the incumbent is recorded (`run-improvements` grows); the run loses its bound, all of it, the caller's and any reported (`run-bound` is `nil`, the answer carries none, so `*bounded-criteria*` does not accept it); `optimize-refuted-bound` is signalled with the bound, the objective and the run, before any observer is told. The restarts: `continue`, the search goes on without a bound; `use-value` with a real, read with `rational`, which is the bound of the run from then on and is compared in its turn. After either, `on-improve` and `until` are called with the answer as it then stands. A handler that leaves the advance leaves a usable run: the incumbent recorded, no bound, the observers not told of that incumbent, `run-reason` `nil`. The same holds when a report tightens the bound below the incumbent that stays, and for a one-shot answer that is `:feasible`: it is finished and recorded first; `continue` leaves the backend's own object when it had no bound. Not compared: an inexact incumbent (`:exact-p nil`, or a float among its values), an answer without values, and a proven one-shot answer (the contract test `the-bound-of-a-run-on-a-one-shot-answer` gives a proven optimum of 11 a caller's bound of 10 and expects no condition: the proof stands, the caller's bound is dropped as before). **Cut back:** `solution-with-bound` does not signal. The contract test `a-bound-is-read-as-a-rational` pins a bound on the wrong side there ("the caller's word, not checked"), so outside a run a bound stays unchecked, as `make-solution … :bound` and `solution-gap` are. (0.7.1: `solution-with-bound` signals; `make-solution … :bound` stays unchecked.)
2. **When `until` is asked.** After every report that changes the answer as it stands: a new incumbent (after `on-improve`), and a tighter bound alone while there is an incumbent (no `on-improve`: the incumbent is the same). Not after a report that changes nothing.
3. **Edit variables and a black box.** `add-edit-variable` on a session whose objective is a black box is an `optimize-syntax-error` at once, as a soft constraint is, and the session is as it was.
4. **The clock** may give any finite real; it is read with `rational`. Anything else is a `type-error` with the value as its datum.
5. **`run-bound`** is the bound the answer as it stands carries. `make-run` keeps no bound for a problem whose answers have none.
6. **What `backend-run` may give.** A fresh instance of a class `run-advance` has a method for; a bare `anytime-run` is a `type-error`; a run `make-run` took before is an `optimize-error`, and that run is as it was.
7. **Floats in a reported point** make the incumbent inexact, whatever `:exact-p` says; with `:exact-p t` the point is still checked.
8. **Numbers that are not finite.** An infinity or a NaN is: from a black box, an `optimize-black-box-error`; in a hint or a move, an `optimize-syntax-error` (the pair, the move); as a timeout or from the clock, a `type-error`. A `:bound` that is not finite is not specified.
9. **`stop-run`** stops the innermost advance in progress: the restart is established around every call of an observer, `on-improve` and `until`, the `until` asked before the search included; the reason is `:stopped`.
10. **Reports outside an advance** of their run are an `optimize-error` and record nothing; the types of the arguments are read first.
11. **A built-in source checks before it draws**: the symbol, the types, the point.
12. **Cores and sessions on a backend that proves nothing.** `infeasible-core` and `session-infeasible-core` refuse a backend that declares `:heuristic` or `:anytime` (and not `:core`) with `optimize-unsupported` naming `(:core)` and the restart `use-backend`. A session on an `:anytime` backend without `:sessions` is the re-solving session, and solves through a run: `update`'s `:budget` is the budget of the advance, the seed is 0, and with no budget `optimize-unlimited-run` is signalled with `store-value`, as from `solve`. No `backend-solve` is asked of an `:anytime` backend anywhere in the protocol. As in a run, such a backend gets no stages: it must itself declare `:strengths` and `:lex`, and is refused by name when the session is made, at the change that would need them, and by `add-edit-variable`.
13. **The suite** has four laws more and the protocol's tests three wrong stand-ins more, as said under [Conformance](#conformance-the-heuristic-suite). The honest climber keeps all four.
14. **`run-conformance … :suite :heuristic`** refuses a backend without `:linear` and `:integer` up front.
15. **Not built: a second rule of `*bounded-criteria*`** (`(:bounded) :- (:status :optimal)`, so that a proven answer of a problem without a bound passes). The contract tests `the-bounded-criteria-are-the-default-and-a-bound` (twelve rules) and `the-bounded-criteria-say-what-is-missing` (the text of the explanation) pin the one rule. A proven `:optimal` answer of a `(:lex …)`, soft or objective-less problem still fails `*bounded-criteria*`; a caller who wants it accepted adds the rule to criteria of its own. (0.7.1: built, on the owner's decision; 13 rules.)
16. **`:objective`** of `report-incumbent`: the backend's word for the objective at the point; the protocol does not evaluate again.
17. **`run-reason`** is `nil` after an advance that was left by an error or a throw.
18. **Smaller things.** `optimize-protocol/acceptance` depends on `logic-protocol` 0.9.0 (and `logic-backend-datalog` 0.8.1). The README's `walker` does not declare `:heuristic`: it does not pass the suite. A finished run still does not check the keys of an advance it will not use beyond their types. `acceptance-test` and `advance-until-accepted` read accuracy and facts when the test is made.

### optimize-backend-local-search 0.1.0

Package `optimize-backend-local-search`, its own repository ([egao1980/optimize-backend-local-search](https://github.com/egao1980/optimize-backend-local-search)) and its own team-solve run. Pure Lisp; depends on `optimize-protocol` 0.7.0 only. Three strategies of local search as seeded anytime runs: hill climbing with restarts, simulated annealing, late acceptance. The tests in `optimize-backend-local-search/tests` are the specification where this text is silent.

**What the owner said** applies as in the head of this contract (sentences 2 to 4): the backend searches, keeps its best point and says what it found. It has **no tolerance, no gap and no "good enough" option**: whether an answer will do is the caller's acceptance criteria, which are also what stops a run (`:until`, `acceptance-test`, `advance-until-accepted`, with `:bound` from an exact backend for a purpose that needs one).

```lisp
(make-local-search-backend &key (strategy :hill-climbing) (patience 50) (kick 4)
                                (temperature 1) (half-life 100) (history 20)) → backend
(make-instance 'local-search-backend …)             ; the same keys as initargs, the same defaults
(local-search-strategy b)     → :hill-climbing | :annealing | :late-acceptance
(local-search-patience b)     → a positive integer | NIL      ; hill climbing
(local-search-kick b)         → a positive integer            ; hill climbing
(local-search-temperature b)  → a positive rational           ; annealing
(local-search-half-life b)    → a positive integer            ; annealing
(local-search-history b)      → a positive integer            ; late acceptance

(backend-capabilities b) → (:linear :integer :quadratic :nonconvex :black-box :anytime :moves :heuristic)

local-search-run                                    ; class, an anytime-run: what MAKE-RUN returns on this backend
(local-search-statistics run) → (:steps n :accepted n :improvements n :restarts n)
```

**Options.** They are read when the backend is made, by the constructor and by `make-instance` alike: a value outside its type is a `type-error` there (a strategy that is not one of the three; a patience that is neither `nil` nor a positive integer; a kick, a half-life or a history that is not a positive integer; a temperature that is not a positive rational, **a float included**). Every option is kept as given and read back by its reader; an option of another strategy than the backend's has no effect on a run. A backend holds no search: one backend serves any number of runs, each with its own state.

**Capabilities.** The list above, fresh at each call, the same for every strategy. `:quadratic` and `:nonconvex` are declared because they are free: the backend evaluates every objective through `problem-objective-value` and never looks at its shape, so a formula that is not convex is searched as a linear one is. It declares none of `:exact`, `:duals`, `:certificate`, `:core`, `:bounds`, `:project`, `:strengths`, `:lex`, `:sessions`. Loading the system does **not** set `*optimize-backend*`: the default backend should be one that proves its answers; this one is named.

**A step is one point looked at**: the backend calls `problem-objective-value` once for it (the protocol calls it once more for a point reported as the incumbent, and for no other). `run-steps` counts the points looked at over all advances. In `run-advance`, per step and in the protocol's order: the budget (`signal-budget-exceeded` with the budget of the advance, `store-value` adds steps), the deadline (`run-deadline-passed-p`), then the step, which is the first of these that applies:

1. **Nothing more to do.** The problem has no objective and the run has an incumbent: the run is finished, no step is taken.
2. **The start.** The first step of a run looks at the start and the search stands there.
3. **A restart** (hill climbing only), when the patience has run out; below.
4. **A move step.** A move is asked for at the point the search stands at; the candidate is the point it leads to, put inside the bounds; it is looked at, and the strategy says whether the search moves to it.

**The start** is, per variable in declaration order, the hint's number when the hint names it, else 0, put inside the bounds. So without a hint each variable starts at the value nearest 0 it may have. A hint need not be a point of the problem; a feasible hint is inside its bounds, so it is looked at as it is and is the incumbent after the first step.

**Inside the bounds.** Bounds are kept, rows are searched through. Every point the search looks at was put inside the bounds first: the value of an `:integer` or `:boolean` variable is rounded to the nearest integer, a half to the even one (`cl:round`), then raised to `(ceiling lower)` when below it, then lowered to `(floor upper)` when above it; the value of a real variable is raised to its lower bound, then lowered to its upper bound. A bound that is absent does nothing. (A range that holds no integer leaves the value at `(floor upper)`, where the lower bound's row is broken: such a problem has no point and is searched like any other.)

**The score** of a point is two exact rationals, compared in this order:

1. **what it breaks**: the sum, over `(problem-rows problem)` (the bound rows are among them), of the amount each row is broken by: `left − right` for `<=`, `right − left` for `>=`, `|left − right|` for `=`, 0 when the row holds; `left` is the row's terms at the point. The amounts are the rows' own: not scaled, not counted, not the worst one;
2. **its cost**: the objective as `problem-objective-value` gives it, negated under `:maximize`, 0 without an objective.

A point is *better* than another when its score is less in that order, *as good* when the scores are equal, *worse* otherwise, and worse *by* the difference of what they break when that differs, else by the difference of the costs.

**Moves.** The sources are those the run was given (`:moves`, else `(default-moves problem)`). A move is found so: one draw `(random-integer random n)` below the number `n` of sources picks the source asked first, also when `n` is 1; `(propose-move source problem values random)` is asked with the problem, the whole point and the run's generator; a source that answers `nil` passes to the next source in the list, round to the first, without another draw. A source without a move costs no step. **When no source has a move** (also when there is no source: a problem without variables) the run is **finished**: `run-advance` returns `:finished` and that asking was no step. The move is applied with `apply-move`. The conditions of the two (`optimize-syntax-error` for what is no source or no move) pass through from the advance that asks.

**The strategies.** `k` counts the move steps of the run from 0. Every strategy moves to a candidate that is not worse than the point it stands at; they differ in what else they take.

- **`:hill-climbing`** (the default): first improvement. A candidate that is better or as good is taken; a worse one never. The search counts the move steps in a row that took nothing better (a candidate as good counts as nothing better); the count starts at 0 after the start, after a restart and after a better candidate. When `patience` is not `nil` and the count has reached it, the next step is a **restart**: `kick` moves in a row, each found as above at the point the one before led to and put inside the bounds, none of them looked at; the point they end at is looked at, and the search stands there, whatever its score. A restart is one step. With `:patience nil` there is no restart.
- **`:annealing`**: a worse candidate is taken by an exact chance. The temperature at move step `k` is `T = temperature · half-life / (half-life + k)`, a rational: the first is `temperature`, and after `half-life` move steps it is half that. For a candidate worse by `Δ`, one `(random-fraction random)` is drawn, `u`, after the candidate was looked at, and the candidate is taken exactly when `u · (T + Δ) < T`: with chance `T / (T + Δ)`. Nothing is drawn for a candidate that is not worse. No restarts.
- **`:late-acceptance`**: a history of `history` scores, all the score of the start after the first step. At move step `k` the slot is `k mod history`; a candidate is taken when it is not worse than the point the search stands at, or its score is not greater than the score in the slot; then the slot gets the score of the point the search stands at now. Nothing is drawn. No restarts. A history of 1 is hill climbing without restarts, step for step.

**Reporting.** After each step, once the whole state of the search is as the step leaves it, the point just looked at is reported, when it is news:

- it breaks nothing and its cost is less than that of every point reported before: `report-incumbent` (exact, no bound, no accuracy). A true value ends the advance: `run-advance` returns `:budget`;
- else, while nothing was reported as an incumbent, it breaks less than every point reported as the nearest before: `report-nearest`.

So an infeasible point is never an answer; a problem without a point ends as `:budget` with `run-nearest`, the least-violating point the search looked at first and the rows it breaks; a point as good as the incumbent is not reported again; and the backend reports no bound of its own.

**Exact and seeded.** Every number the search compares is an exact rational: values (the hint and every move are read with `rational` by the protocol), what a point breaks, its cost (a float of a black-box function is its exact value, by `problem-objective-value`), the temperature and the chance. No float, no `exp`, no tolerance in any decision. Every random choice is a draw from one `random-source` made from the seed of the run, in the order this text gives: per move, the source, then the source's own draws; for annealing, the fraction. Nothing else is drawn, `cl:random` is not used. All of the search's state is in the run. So the same problem, backend options, seed, hint and moves give the same run on every implementation, and a run stopped after any step and advanced again is the run of one longer advance: the same points, incumbents and statistics.

**Statistics.** `(local-search-statistics run)` is a fresh list of the run as it stands: `:steps`, the steps taken (`run-steps`); `:accepted`, the move steps after which the search stood at the candidate (the start and restarts are not among them); `:improvements`, the incumbents the run has had (`run-improvements`); `:restarts`. All 0 for a run that was not advanced; complete whenever an observer is called. `run` is a run `make-run` made on this backend; anything else is a `type-error`.

**Refused.** By the protocol, by name, with `use-backend`: a soft row (`:strengths`) and a `(:lex …)` objective, since an `:anytime` backend gets no stages; `implied-bounds`, `entails-p` and `project` (`:exact`). An advance without an end is `optimize-unlimited-run` with `store-value`, also through `solve`. Conditions of a black-box objective pass through: `optimize-black-box-error` for a value that is not a real, the function's own condition, `undefined-function`; the answer of the run is as it stood. `solve` on this backend is a run, as on any `:anytime` backend.

**Laws its tests pin**, beside the above: it passes `(run-conformance backend :suite :heuristic)` with the suite's own gap and budget on each strategy; the knapsack of the suite and a landscape with two valleys, on the built-in sources, by seed, to the step (trails of incumbents and statistics for three seeds per strategy); each rule on scripted moves worked by hand; on the two-valley landscape hill climbing without restarts stays in the first valley for every seed tried, restarts and annealing leave it, late acceptance leaves it for some seeds and stays for the others; a knapsack and an assignment judged against the exact optimum of `optimize-backend-simplex` given as `:bound`: accepted by `*bounded-criteria*` under a relative gap, refused under a stricter one with the explanation's text, and accepted again once the same run went on; a round trip of six towns by `:swap` moves with a black-box length, to the shortest by enumeration, every incumbent a permutation (the six variables have equal bounds); black boxes of integers and of reals stopped by `acceptance-test` and resumed; a clock, a budget with `store-value`, `stop-run`.

**Not in 0.1.0.** Tabu search; strengths, `(:lex …)` and sessions; a bound of its own; a `backend-solve` method, and so `infeasible-core` and `make-session` on this backend (the protocol's "Not in 0.7.0"; what they signal on an `:anytime` backend is the protocol's to say); adaptive step sizes and any other state outside the run; threads; advancing a run again after a condition of its objective passed through is not specified. Its demo is `cl-stack-demos/harness/optimize/heuristic`.

**Readings of the lane, for the owner's review.** None of these is the owner's sentence; each is a decision this contract locks and the tests pin.

1. Three strategies behind one class and a `:strategy` option; tabu search is left out of 0.1.0.
2. The options, their names and defaults: `patience` 50, `kick` 4, `temperature` 1, `half-life` 100, `history` 20; read when the backend is made; a float temperature is a `type-error`.
3. `:quadratic` and `:nonconvex` are declared, because one evaluator makes them free. `:strengths` and `:lex` are not: the protocol refuses them by name.
4. One step is one point looked at, one call of the evaluator by the backend; a restart is one step however long its kick; a source without a move costs no step.
5. Bounds are kept by putting every point inside them (an integer by `round`, a half to the even one); rows are searched through. The start is the hint, the rest at 0, put inside.
6. What a point breaks is the plain sum over the rows of the amounts, bound rows included; then the cost. No weights.
7. The source is one draw below the number of sources, also for one source; a source without a move passes to the next round the list; no move at all finishes the run.
8. Hill climbing takes a candidate as good as where it stands, and counts it as nothing better.
9. A restart is a walk of `kick` moves from the point the search stands at, taken whatever its score, and not a point drawn inside the bounds: drawing a point would break what the caller's moves keep, and a walk needs no bounds. A permutation under `:swap` is such a thing only when the swapped variables have equal bounds: with different ones a swapped value is put inside the bounds of its new variable, which breaks the permutation, in a restart and in any other move step alike.
10. Annealing's chance is `T / (T + Δ)`, decided by `u · (T + Δ) < T` in rationals, and the temperature falls as `temperature · half-life / (half-life + k)`, not by a constant factor: a factor makes the temperature a fraction whose size grows with every step, this one stays two small integers. `Δ` is in what is broken when that differs, else in the cost.
11. Late acceptance compares with the slot `k mod history` and then writes the score of where the search stands; the history starts as the start's score.
12. Restarts are hill climbing's alone: annealing and late acceptance have their own way out, and one way per strategy keeps each rule short.
13. A problem without an objective is finished at its first point.
14. Only news is reported: a strictly better point, or a strictly nearer one while there is no incumbent; so the nearest is the first of the least-violating points.
15. Statistics are the run's, not the backend's: a backend is shared by runs. `solve` gives no run; a caller that wants statistics makes one.
16. `*optimize-backend*` is not set on load. A `backend-solve` method is left out: the protocol calls it only for `infeasible-core` and for re-solving sessions, where a search that proves nothing would answer "no core" for a problem it merely found no point of. (As released, 0.7.0 asks no `backend-solve` of an `:anytime` backend anywhere: `infeasible-core` refuses this backend by name and a session solves through a run; [Added after the review](#added-after-the-review), 12.)

**Where it departs from the sketch that stood here.** Annealing is in 0.1.0, not "when a consumer needs it"; restarts are walks, where the protocol's stand-in climber draws a point; `:quadratic` and `:nonconvex` are declared.

### What the neighbours get

- **[constraint-logic](constraint-logic.md)** (CL3, CL4): an optimisation query may be answered by a heuristic backend as `:feasible`, with a gap when the store's exact relaxation gives the `:bound`; the query's "good enough" is criteria, which are Datalog. Entailment and projection stay exact: a heuristic backend is refused them by name. A rule engine's turn is `advance` with a budget; the run is resumed next turn.
- **UY** (layout): one run per layout, `:hint` the last frame, `:timeout` the frame's time, `on-improve` to paint; aesthetic costs as a black-box objective over the same constraints. The same calls on Cassowary are a one-shot run, so the layout code does not depend on which family answers.
- **`logic-protocol/optimize`** (OP4): `fact-session-problem` is a problem, so it takes `make-run`; hints and reported values go through `variable-symbol`; an agent watches through `on-improve`, stops through `stop-run`, and states its purpose as facts for `advance-until-accepted`.

### Not in 0.7.0

Black-box constraints; `:nonlinear` forms; `:permutation` and `:subset` variable kinds; portfolios; `optimize-backend-evolutionary` and `optimize-backend-direct`; a proof from an `:anytime` run (`:optimal`, `:infeasible`); soft rows and `(:lex …)` in an `:anytime` run unless the backend declares them (`report-incumbent` is not defined for such a problem); a core from a backend that proves nothing (`infeasible-core` refuses it by name); a session that keeps one run across updates (a session on an `:anytime` backend makes a run per `update`); a check of a bound outside a run (`solution-with-bound`, `make-solution`; 0.7.1: `solution-with-bound` checks); a bound found for the caller (give `:bound`); threads: a run is advanced by its caller, a timeout is cooperative and a one-shot solve is not interrupted; saving a run.

### Where 0.7.0 departs from the sketch and the OP8 row

| The sketch or the row said | 0.7.0 does | Why |
|---|---|---|
| keys of `solve` (`:seed`, `:on-improve`, `:hint`) | a run object, `make-run` and `advance`; `solve` takes the keys and is one advance | sentence 5: an application or an agent watches, stops and resumes |
| a class named `run` (the lane's first design) | `anytime-run` | `run` is exported by Rove, which every test package uses together with the protocol |
| `:black-box`: "an objective or constraint" | objectives only | a black-box constraint has no rows: no exact feasibility check, no violation to report |
| `:nonlinear`, `:permutation`, `:subset` | not in 0.7.0 | no consumer yet; each is its own minor |
| "a problem may name its own moves through a generic function" | `propose-move` is generic over sources, passed with `:moves` | a problem stays data that prints and reads back |
| "step a real" | `:nudge`, a random scale of the variable's span, stateless | an adaptive step would be state outside the run: the resume law |
| "swap two positions" | `:swap` exchanges the values of two integer or Boolean variables | there is no permutation kind yet |
| "returns the least-violating point with its violations" | a `:budget` answer and `run-nearest`: the point and the ids of the rows it breaks | an infeasible point is never a solution; the amounts are a subtraction away, the ids are what an explanation names |
| "`:budget` or `:timeout` running out returns it as `:feasible`" | as said; and the reason is a second value | |
| nothing about a run with no end | `optimize-unlimited-run` | an unbounded loop must be asked for |
| nothing about a criterion that needs a bound | `*bounded-criteria*`, beside the unchanged default | published tests pin that the default accepts an unbounded `:feasible` |
| "Branch and bound (OP3) uses rounding and diving" | corrected below: it does not | OP3 as built |

### Readings of the lane, for the owner's review

None of these is the owner's sentence; each is a decision this contract locks and the tests pin.

1. A run is an object on every backend, and `solve` is one advance of it; with no new key `solve` is unchanged, to the number of `backend-solve` calls.
2. A run of an `:anytime` backend never answers `:optimal`, `:infeasible` or `:unbounded`, also when its backend says it has finished.
3. The protocol checks every reported incumbent exactly; `:exact-p nil` is the way out for a float backend, and such an answer says it is inexact.
4. Only a strictly better point is an incumbent; `on-improve` first, then `until`; a stopped incumbent is not also asked of `until`.
5. The bound of a run only tightens and is carried on every answer, until an incumbent refutes it (24); `solution-with-bound`.
6. An advance with no end is a condition, `optimize-unlimited-run`; an `on-improve` counts as an end because it can stop the run.
7. Order in a backend's step: budget, deadline, step. The clock is a special variable, read once at the start and once a step.
8. The reasons and their priority: stopped, accepted, timeout, then the backend's.
9. A one-shot run finishes on any answer but `:budget`, a `:feasible` one included.
10. An `:anytime` backend gets no stages: it declares `:strengths` and `:lex` itself or is refused.
11. `:moves` need the capability; seed and hint are never refused.
12. A hint may be partial and need not be feasible; a feasible hint is the incumbent after the first step (a law of the suite, so of every heuristic backend).
13. A black box is an objective only, the whole of it, and excludes soft rows; its shapes in `problem-objective-terms` and `problem-objective-stages`; `problem-objective-function`.
14. One evaluator, `problem-objective-value`; values read with `rational`; a value that is not a finite real is `optimize-black-box-error`; other conditions pass through.
15. `make-solution … :optimal` on a black box is allowed and carries a `(:feasible …)` certificate; `check-certificate` answers `:unsupported` to an optimality claim.
16. A black-box objective has no estimate, so the default criteria do not judge its coarseness.
17. SplitMix64, and `random-integer` by multiplying and shifting, pinned to the number.
18. The four built-in sources, their draws and their order; `default-moves` leaves `:swap` out.
19. `apply-move` checks the move and not the point.
20. `run-nearest` gives the ids of the broken rows, not the amounts, and nothing once there is an incumbent.
21. `*bounded-criteria*` and its one rule; `advance-until-accepted` defaults to the default criteria, which take the first answer. (0.7.1: two rules; the default kept. Both decided by the owner.)
22. The suite `:heuristic`, its fixed problems, the default gap of 1/10 and budget of 2000, and that quality is asked on the fixed problems only.
23. `backend-run` is also the name of a function of `process-protocol`; a package that uses both must shadow one.

Added after the review (the coordinator's decisions on the independent review, and what building them settled):

24. A bound is a claim an exact incumbent can refute: `optimize-refuted-bound`, signalled in a run after the incumbent is recorded and the bound dropped, with `use-value` and `continue`; a refuted run has no bound at all, also not a looser one that came earlier.
25. Outside a run a bound is not checked: `solution-with-bound` keeps the contract test's "caller's word" (0.7.1: it checks an exact solution, on the owner's decision; `make-solution` does not). A proven one-shot answer is not compared with the caller's bound either.
26. The observers are told after the restart of a refuted bound, with the answer as it then stands, and not at all when the handler leaves the advance.
27. `until` is asked when a tighter bound alone changes the answer; `on-improve` is not.
28. `stop-run` belongs to the advance that called the observer, `until` included, the one asked before the search too.
29. `run-bound` is the bound of the answer as it stands.
30. A report outside an advance of its run is an `optimize-error`, and so is a run `backend-run` gave twice; both are conditions of the protocol's own, not exported as classes.
31. A float in a reported point makes the answer inexact; it is still checked when `:exact-p` is true.
32. `:objective` of `report-incumbent` is the backend's word and ranks the points; the protocol's evaluator is not called.
33. Infinities and NaNs are refused where they are read, by the condition of that place; a bound that is not finite is left unspecified.
34. A core is a proof: `:heuristic` **or `:anytime`** without `:core` is refused (the decision named `:heuristic`; a backend with runs and no `backend-solve` has the same nothing to prove with).
35. A session on an `:anytime` backend solves through a run and gets no stages, so `:strengths` and `:lex` are the backend's to declare, checked when the session is made and at each change (the decision said only "solves through a run"; the strictness is what `solve` on such a backend already does).
36. `*bounded-criteria*` keeps its one rule: the second rule the review asked for would change two contract tests. (0.7.1: the owner accepted the rule and the change of the two tests.)
37. The four laws added to the suite, their problems, seeds and the 80 steps; the hint laws ask about the state after one step, which every backend that starts at its hint keeps.
38. The suite refuses a backend without `:linear` and `:integer` with a condition, not with failures.

### Questions for the owner

The readings above that most need a word, in one list. Each is built as stated and pinned by tests; a different answer is a later version.

1. **The class name `anytime-run`.** `run` is the plain name; Rove exports it, and every test package uses Rove together with the protocol (reading 1 and the departures table).
2. **`backend-run` is also a function of `process-protocol`** (reading 23). A package that uses both must shadow one.
3. **Black-box constraints are left out** (reading 13): the objective only. A constraint given as a function needs a statement of what "checked" means for it ([optimize-protocol#25](https://github.com/egao1980/optimize-protocol/issues/25), item 1).
4. **`run-nearest` gives the ids of the broken rows, not the amounts** (reading 20; optimize-protocol#25, item 7).
5. **The values of an incumbent are kept as the backend gave them**, while the numbers of a hint are read with `rational`: a float in a reported point makes the answer inexact (reading 31) and is not turned into its exact value.
6. **Annealing is in 0.1.0, and it cools harmonically**: `temperature · half-life / (half-life + k)`, not by a constant factor (the backend's readings 1 and 10).
7. **A restart is a walk of `kick` moves** from where the search stands, not a new point drawn inside the bounds (the backend's reading 9).
8. **`:quadratic` and `:nonconvex` are declared by the local-search backend**, because one evaluator makes them free (the backend's reading 3).
9. **Items 4 to 10 of [optimize-protocol#27](https://github.com/egao1980/optimize-protocol/issues/27)**, open:
   - the amount a row is broken by is not exported, so the backend has a row evaluator of its own (4);
   - whether the backend should pass `:objective` to `report-incumbent`, which would save the second call of a black box per incumbent and change what its tests expect (5);
   - `run-nearest` answers `nil`, `nil` for the empty point of a problem without variables and a false row, the same as "nothing held" (6);
   - whether the heuristic suite should require the capability `:heuristic` (7);
   - a `:bound` that is not finite is unspecified (8);
   - `infeasible-core` of an integer problem on the reference backend signals that backend's own `unbounded-integer`; older than 0.7.0 (9);
   - the tests of non-finite numbers run on SBCL only (10).
10. **Answered** (the owner on optimize-protocol#27, 2026-12-25: "Accept 1, 2; keep 3"), in 0.7.1:
    - does a proven `:optimal` answer count as bounded under `*bounded-criteria*`? Yes;
    - does `solution-with-bound` signal a refuted bound? Yes, for an exact solution;
    - should `advance-until-accepted` default to `*bounded-criteria*`? No, it keeps `*default-criteria*`.

### As built (OP8, 2026-12-25)

- **Published:** `optimize-protocol` 0.7.0 ([optimize-protocol#26](https://github.com/egao1980/optimize-protocol/pull/26)) and `optimize-backend-local-search` 0.1.0 ([optimize-backend-local-search#2](https://github.com/egao1980/optimize-backend-local-search/pull/2), a new repository), both on GHCR. Two team-solve runs, the contract first each time: this section, failing tests and stubs, proved on a right prototype and on deliberately wrong ones (23 for the protocol, 33 for the backend; every one was caught). Then an independent review and a test-first fix pass of each.
- **Tests** (SBCL 2.6.11, Windows x86-64, `cl-repo test` in a fresh process): optimize-protocol 0.7.0: 2195 own tests (1671 at 0.6.0, none of them changed), 666 exact conformance tests and 237 accepted (both unchanged), 84 heuristic conformance tests on the stand-in climber, 205 of the bridge; 12 wrong stand-ins refused (3 by the accepted suite, 9 by the heuristic one). optimize-backend-local-search: 160 own tests, and the heuristic suite 84 of 84 on each of the three strategies. One sealed test file of the backend was fixed in shape only, in its own commit: `(:shadow #:run-tests)` in the tests package, because Rove exports the name.
- **Dependents on 0.7.0, run before the publish** (each one's own test-op from its published source, the protocol from the branch): `optimize-backend-simplex` 0.3.0 (855 own, 666, 237), `optimize-backend-cassowary` 0.1.0 (143), `optimize-backend-qp` 0.1.0 (392), `optimize-backend-highs` 0.1.0 (216), `optimize-backend-osqp` 0.1.0 (621) and `logic-protocol` 0.9.0 (453, of which 162 are `logic-protocol/optimize`) pass unchanged. `solve` with no new key gives the answers of 0.6.0 on all five backends, and a one-shot run on each answers `:optimal` with the reason `:finished`.
- **No CI test leg ran**: the test workflows are disabled by the owner, and the new repository has none yet ([optimize-backend-local-search#1](https://github.com/egao1980/optimize-backend-local-search/issues/1), item 8). Linux, macOS, CCL, ECL and ABCL were never run for either.
- **The protocol, design chosen.** A merge of two proposals.
  - **A run** has one slot of the protocol's own, under an internal name, holding a struct with the protocol's part: problem, backend, seed, bound, observers, the answer, the nearest point, counts, the reason. No slot of a backend's subclass can meet it, and `make-run` fills it after `backend-run` returned. The state of one advance (the `until` in force, the deadline, what stopped it) is a fresh struct, held in the run while `advance` works and restored by `unwind-protect`, so nothing is reset by hand and a nested advance finds its own. Not taken: a dozen slots on a class that backends subclass, and a special variable for the advance.
  - **The one-shot run** is what the default method of `backend-run` returns. It goes through the same recorder and observers as a backend's own run.
  - **`solve` forks in one place**, after the backend check: a backend without `:anytime` and all seven new keys `nil` is the path of 0.6.0; anything else is a run advanced once. The solve step itself is one function, called by the old path and by the one-shot run.
  - **One evaluator.** `problem-objective-value` replaced the internal one; solutions, runs, backends and the black box all go through it.
- **What the review of the protocol found, and the fix pass.** 18 findings. No wrong incumbent, no wrong direction of a bound and no half-changed run in 1000 runs stopped and resumed seven ways, 3900 reports against an independent model and 27000 draws of the generator. The three that mattered: a bound that the answer itself refutes gave a small gap, and `*bounded-criteria*` accepted it; `until` was not asked when only the bound tightened; an edit variable was accepted on a black-box session, which was then broken. Also: the heuristic suite passed three wrong backends (it has four laws more now, and the protocol's tests three stand-ins more). 16 findings were fixed in full and the first one in part; one was not built. The two parts left out of 0.7.0, a refuted bound in `solution-with-bound` and a proven answer under `*bounded-criteria*`, would have changed what the lane's own contract tests expect, and such a change is the owner's: they became items 2 and 1 of [optimize-protocol#27](https://github.com/egao1980/optimize-protocol/issues/27). The rules are in [Added after the review](#added-after-the-review).
- **0.7.1: decided by the owner (optimize-protocol#27).** "Accept 1, 2; keep 3" (2026-12-25). Released as `optimize-protocol` 0.7.1 ([optimize-protocol#28](https://github.com/egao1980/optimize-protocol/pull/28)), with `optimize-backend-local-search` 0.1.1 following it ([optimize-backend-local-search#3](https://github.com/egao1980/optimize-backend-local-search/pull/3): floor 0.7.1, no change of code).
  1. **A proven answer is bounded.** `*bounded-criteria*` has a second rule, `(:bounded) :- (:status :optimal)`, 13 rules in all. So a proven `:optimal` answer is accepted also for a `(:lex …)` objective, with soft rows and without an objective. The explanation of an unbounded `:feasible` answer now ends `failed (:bounded)`, `no (:measured :gap 0 ?lo ?hi)`, `no (:status :optimal)`.
  2. **`solution-with-bound` refuses a refuted bound.** An exact unproven solution strictly better than the bound signals `optimize-refuted-bound`, whose `-run` is `nil`, with the restarts `use-value` (another bound, compared again) and `continue` (no bound). An inexact solution, one without values and one without a single objective are not compared; a proven solution is returned as it is, as in 0.7.0. The `:bound` of `make-solution` is still not checked.
  3. **The default stays.** `advance-until-accepted` and `acceptance-test` default to `*default-criteria*`, which accepts the first feasible answer; `*bounded-criteria*` is the stricter value, and the README says so.
  - Four published tests changed what they expect, each in a disclosed commit: `the-bounded-criteria-are-the-default-and-a-bound` (12 rules, now 13), `the-bounded-criteria-say-what-is-missing` (one more line), `a-bound-is-read-as-a-rational` (the row with the bound on the wrong side) and `a-refuted-bound-is-an-optimize-error` (its last assertion; missed in the first list, approved afterwards). A fifth is in the backend: `without-a-bound-nothing-says-how-near` compares the same explanation text and gained the same line in 0.1.1, in its own commit; it was found by running the dependents and is a repeat of the second. Items 4 to 10 stay open.
  - Tests (fresh process, SBCL 2.6.11, Windows x86-64, no CI leg): 2226 own, 666 exact, 237 accepted on each of three stand-ins, 84 heuristic, 205 of the bridge, the 12 wrong stand-ins refused. `optimize-backend-local-search` 0.1.1 on the published 0.7.1: 160 own and the heuristic suite 84 of 84 on each strategy.
  - Dependents run on the 0.7.1 branch before the publish, each one's own test-op from its published source: `optimize-backend-simplex` 0.4.0 (896 own, 666, 237), `-cassowary` 0.1.0 (143, 666, 237), `-qp` 0.1.0 (392, 666, 237), `-highs` 0.1.0 (216, 237), `-osqp` 0.1.0 (621, 237), `logic-protocol` 0.9.0 (291 and 162), `ui-layout` 0.1.0 (206): all pass. `optimize-backend-local-search` 0.1.0 failed the one assertion above (159 of 160), hence 0.1.1.
- **The backend, design chosen.** One flat run class, the strategy a keyword, the rules plain functions; the options are copied into the run when it is made. A step decides, commits, then reports: nothing is written to the run before the point was scored, all of it is written in one block, and only then is the protocol called. That order is what makes a run stopped anywhere resume as if it had not been. Not taken: a subclass per strategy, an extension point that 0.1.0 has no use for.
- **What the review of the backend found, and the fix pass.** No wrong answer and no broken law. An independent simulation written from the contract's text matched the backend point for point on 4576 runs, and the resume, seed, hint and honesty laws held at volume (6318 resumed runs, 4230 hints, 2000 generated problems). Fixed, tests first: options are checked before any is stored, so a refused `reinitialize-instance` leaves the backend as it was; a condition that passes through the protocol's report of an incumbent no longer silences the run (its own record of the best is put back in step with the protocol's); a step was quadratic in the variables and is linear, by an index made once per run. The old and the new search were compared on 11424 runs, 1677509 steps: 0 differences. Time per step (Boolean variables, best of 3; timings vary by up to about 25%):

  | variables, rows × terms | no new incumbent: before | after | most steps an incumbent: before | after |
  |---|---|---|---|---|
  | 10, none | 9.6 µs | 7.7 µs | 9.5 µs | 9.3 µs |
  | 10, 10 × 5 | 11.5 µs | 8.3 µs | 10.1 µs | 7.1 µs |
  | 100, none | 96 µs | 72 µs | 97 µs | 56 µs |
  | 100, 100 × 10 | 211 µs | 61 µs | 217 µs | 71 µs |
  | 1000, none | 2.71 ms | 0.73 ms | 3.96 ms | 1.98 ms |
  | 1000, 1000 × 10 | 12.1 ms | 0.78 ms | 13.5 ms | 2.26 ms |

- **Limits of 0.1.0, stated and not changed** ([optimize-backend-local-search#1](https://github.com/egao1980/optimize-backend-local-search/issues/1)); the README says each.
  - **Equalities over real variables** are met only when a solution lies on the grid of `:nudge`. `c = 1/2` for `c` in `[0, 10]` is never found, by any strategy in 20000 steps; the run answers `:budget` with the nearest point 255/512. Of 84 generated real problems that have a point, hill climbing found one for 73 in 2000 steps; of the 42 with an `=` row, for 31.
  - **Late acceptance converges.** It gives the same answers at 1000 and at 10000 steps, and spends the rest of its budget without finishing.
  - **Annealing's temperature is absolute.** The default of 1 suits objectives whose differences are about 1: a landscape with two valleys is left by 8 of 20 seeds, and by none when its costs are multiplied by 1000 (hill climbing with restarts: 17 and 17).
  - **A caller's source that answers `nil` once ends the run** when no other source has a move: the contract, and a trap for a source that means "nothing this time".
  - **`:swap` keeps a permutation only under equal bounds** (the backend's reading 9, corrected).
- **Measured** (SBCL 2.6.11, Windows x86-64; from the two reviews). Mean relative gap to the exact optimum after 1000 and after 10000 steps, options at their defaults, 3 seeds on 5 generated problems of each kind (4 of the assignment):

  | problem | hill climbing | annealing | late acceptance |
  |---|---|---|---|
  | knapsack, 12 items | 0.053, 0.003 | 0.054, 0.028 | 0.101, 0.101 |
  | covering, 12 sets × 10 rows | 0.020, 0 | 0.028, 0.013 | 0.146, 0.146 |
  | assignment 4 × 4 (8 equalities) | 0.239, 0 | 0.109, 0.066 | 0.519, 0.519 |

  So the default, hill climbing with restarts, is the one to start with. The protocol's own cost: under 0.1 µs for a step that reports nothing, 1.1 µs for a reported point on 2 variables, 34 µs on 50 variables and 150 rows, of which 28 µs is the exact check of the point.
- **Demo:** [`cl-stack-demos/harness/optimize/heuristic`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/optimize/heuristic), eight sections that check themselves: a black-box objective refused by the simplex backend and solved by local search; an anytime run watched; a run stopped by acceptance criteria and resumed; a seeded run repeated; a heuristic answer judged against an exact bound; the three strategies; failure paths with their restarts; times.
- **Found by the demo.**
  - The fact `:relative-gap` is the gap over `max(1, |objective of the answer|)`, not over the optimum, so "within 10% of the optimum" is loose wording for `(:at-most :relative-gap 0 1/10)` (the README is corrected in 0.7.1).
  - The reports of the conditions print object addresses.
  - `check-certificate` given a solution instead of a certificate answers `nil`, `:malformed`, with no hint of what was wrong.
  - Hill climbing at its defaults does not reach the optimum of the demo's cart for every seed: 5 of 10 seeds in 20000 steps.
- **Where the build departs from or adds to the lane's first design.** The table above has the departures from the sketch. Beside them:
  - an exact incumbent refutes a false bound (`optimize-refuted-bound`), where the first design took any bound as given;
  - a tighter bound alone asks `until`;
  - a session on an `:anytime` backend solves through a run and gets no stages, and a core from a backend that proves nothing is refused, where the first design left both undefined;
  - `report-incumbent` takes `:objective`, and is refused outside an advance of its run;
  - the heuristic suite grew from 80 tests to 84;
  - in the backend, a step draws from the run's one generator and not from a copy: a contract test asks that every source gets the same generator. So after a condition of the objective the run is consistent and goes on, but its draws are spent, and it is no longer the run of its seed.
- **Not taken into this release.** None of these changed; each stays as its issue says.
  - [optimize-protocol#9](https://github.com/egao1980/optimize-protocol/issues/9) (a sub-solve under the caller's budget): portfolios will need it.
  - [#18](https://github.com/egao1980/optimize-protocol/issues/18) (a 30-item knapsack on the SAT bridge) and [#19](https://github.com/egao1980/optimize-protocol/issues/19) (leftovers of 0.5.0): the bridge and the estimates were not touched.
  - [#20](https://github.com/egao1980/optimize-protocol/issues/20), [#21](https://github.com/egao1980/optimize-protocol/issues/21), [#22](https://github.com/egao1980/optimize-protocol/issues/22) (sessions): they would widen the slice.
  - [#24](https://github.com/egao1980/optimize-protocol/issues/24) (leftovers of 0.6.0): its item 2, `:feasible` on a region, does not arise from heuristic backends, which are refused the region operations.
- **Found, filed:**
  - [optimize-protocol#25](https://github.com/egao1980/optimize-protocol/issues/25): what 0.7.0 left out (black-box constraints, non-linear forms, permutation and subset kinds, portfolios, runs in sessions, runs across threads, amounts in `run-nearest`);
  - [optimize-protocol#27](https://github.com/egao1980/optimize-protocol/issues/27): the questions of the reviews, three of them decided;
  - [optimize-backend-local-search#1](https://github.com/egao1980/optimize-backend-local-search/issues/1): the limits above, restarts for the other strategies, a relative temperature, tabu search;
  - [cl-stack#1193](https://github.com/egao1980/cl-stack/issues/1193): `optimize-backend-evolutionary`;
  - [cl-stack#1194](https://github.com/egao1980/cl-stack/issues/1194): a seeded random library for the stack, where the protocol's SplitMix64 source would move.
  - Known, not new: the published metadata of `optimize-protocol` lists no dependencies, because they belong to its secondary systems ([cl-repository#583](https://github.com/egao1980/cl-repository/issues/583)). The backend's lists `optimize-protocol@>=0.7.0`.
- **For the next slices.**
  - **CL3** ([constraint-logic](constraint-logic.md)): a heuristic for a store with integer variables that is too large to search exactly. The question is a run with a seed, criteria are its stop condition, and the answer is honest: `:feasible` with a checked point, or `:budget`, which never means "no solution". Entailment, bounds and projection stay with an exact backend: a heuristic one is refused them by name (`:exact`). An exact backend can give the run its `:bound`: `implied-bounds` of a linear objective on the relaxation, the upper end to maximise, the lower to minimise. Equality rows over real variables are the weak spot (the limits above).
  - **UY** (layout; `ui-layout` 0.1.0 uses nothing newer than protocol 0.4.0): a deadline, as a run with a `:timeout` or a `:budget` that gives the best layout so far, with `:hint` the last frame; and a black-box objective for a cost that is not linear. Two things to know first: local search refuses soft rows and `(:lex …)`, and a black-box objective excludes them, so a layout with strengths stays on Cassowary, where a run is one solve that a timeout does not interrupt; and a layout's equalities over real variables are what local search is bad at. From 0.7.1 a proven staged answer passes `*bounded-criteria*`, so the same criteria serve both.
  - **`logic-protocol/optimize`**: nothing in 0.9.0 changes. `fact-session-problem` is an ordinary problem, so `make-run` takes it, and the names of a hint go through `variable-symbol`. Acceptance criteria are already rules and facts, so a program can state when a search is good enough.
  - **The next heuristic backends:** [cl-stack#1193](https://github.com/egao1980/cl-stack/issues/1193) (genetic algorithm, differential evolution) stands on the same runs, seeds and conformance suite; the direct-search backend and portfolios after it.

---

## Backends

| Backend | Method | Numbers | Has | For |
|---------|--------|---------|-----|-----|
| reference (in the protocol's tests) | enumerate the vertices of small problems | exact | everything, slowly | the test oracle, as `reference-backend` is for sat-protocol |
| `optimize-backend-simplex` | simplex over a condensed dictionary, Bland's rule against cycling; a dual simplex and warm starts with [#3](https://github.com/egao1980/optimize-backend-simplex/issues/3) | exact rationals; a float mode later if measured need | `:linear :integer :exact :duals :certificate` (`:integer` by branch and bound, since 0.2.0, OP3); strengths, `:lex` and sessions through the protocol | the default; one-shot problems up to about a hundred rows as measured; integer problems as measured in [OP3 as built](#as-built-op3-2026-12-25) |
| `sat-bridge-backend` (system `optimize-protocol/sat`, OP3) | a 0–1 problem as a pseudo-Boolean `minimize` of sat-protocol, on `sat-backend-cdcl` by default | exact | `:linear :integer :exact :lex :core`; no strengths, no duals; cores through `unsat-core` when every variable is `:boolean` | 0–1 problems with much Boolean structure; a weighted row with a weighted objective only up to about 30 Booleans, then `simplex-backend`; the caller names the backend |
| `optimize-backend-cassowary` | Cassowary: an incremental dual simplex over a tableau with error variables per strength | exact rationals (doubles only if measured need) | `:linear :exact :strengths :lex :sessions` | layout and anything dragged with a pointer: one `suggest-value` and `update` per frame |
| `optimize-backend-qp` | primal active-set for convex problems (null-space form, least-index rules, its own phase 1) | exact rationals | `:linear :quadratic :exact :duals :certificate`; strengths, squared levels, `:lex` and sessions through the protocol | squared-error soft constraints, least-squares fits, even spacing; up to about 100 variables as measured |
| `optimize-backend-local-search` | seeded local search: hill climbing with restarts, simulated annealing, late acceptance | exact rationals; answers are checked points, never proven | `:linear :integer :quadratic :nonconvex :black-box :anytime :moves :heuristic`; no strengths, `:lex` or native sessions | black-box and non-convex objectives, combinatorial problems too large to prove, the best answer by a deadline; weak on equalities over real variables ([OP8 as built](#as-built-op8-2026-12-25)). The caller names the backend |
| native backends | see [Native libraries](#native-libraries) | doubles | per library | size, speed, and problem classes the Lisp backends do not cover |

Each backend passes the protocol's conformance tests for the capabilities it declares. A float backend is tested within a stated tolerance and against the exact backend's status. A heuristic backend has its own suite, `:heuristic`: honest answers, seeds, resumed runs, and a stated gap on small fixed problems.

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

### OP5a contract: cl-stack-highs 1.16.1.0

This section is the contract for the binding half of slice OP5a ([cl-stack#1068](https://github.com/egao1980/cl-stack/issues/1068)): the repository [`egao1980/cl-stack-highs`](https://github.com/egao1980/cl-stack-highs), system and package `cl-stack-highs`. Everything here is a locked decision. `optimize-backend-highs` is another system and uses only what this section exports.

**Pinned library.** HiGHS release tag `v1.16.1`, built from source by `scripts/build-highs.{sh,ps1}`: CMake, Release, `BUILD_SHARED_LIBS=ON`, `BUILD_SHARED_EXTRAS_LIB=OFF` (the `highs_extras` plugin is linked in: one library file), no executable, tests or examples, `ZLIB=OFF`, `HIPO` off, 32-bit `HighsInt`. The system version is the HiGHS version plus a package revision, `1.16.1.0`. The binding is written from `highs/interfaces/highs_c_api.h` at that tag.

**Platforms.** linux amd64 and arm64, darwin arm64 and amd64, windows amd64 (MSVC, static C runtime: `highs.dll` imports only `KERNEL32.dll`). Linux links the C++ runtime statically.

**Finding the library.** An asdf-native component, `(:native-library "highs" :versions ("1.16") :env "CL_STACK_HIGHS_NATIVE")`, loads it at ASDF load: from `$CL_STACK_HIGHS_NATIVE`, then `native/` (the installed overlay), then `lib/<os>-<arch>/` (a checkout). It is not optional and has no fall-back to a system HiGHS (another version would not match the binding). Missing, `(asdf:load-system "cl-stack-highs")` signals `asdf-native:native-library-not-found` (an `error`), whose report lists every path tried, the platform directory among them, and offers the restarts `use-value` (a pathname) and `continue`.

**Floating-point traps.** HiGHS computes with infinities and NaNs. Under a Lisp with traps enabled (SBCL) a raw call such as `Highs_run` then signals an `arithmetic-error` from inside C. Every call the safe layer makes runs with traps masked. Callers of the raw layer wrap their calls in `(without-float-traps …)`.

#### Raw layer

The C API one to one, for fixed-prototype functions only: no varargs, no callbacks in this version.

- **Names.** `Highs_fooBar` is `highs-foo-bar`; `kHighsFooBar` is the constant `+highs-foo-bar+`.
- **Arguments** are those of the header, in its order. `HighsInt` is the foreign type `highs-int` (32 bits); `double` is `:double`; `void* highs` and every array or out-parameter is `:pointer`; `const char*` arguments are `:string`. The functions return what C returns: a status integer, a `double`, or for `highs-version` and `highs-githash` a Lisp string. `highs-destroy` and `highs-reset-thread-scheduler` return nothing.
- **Statuses are returned, never signalled**: `+highs-status-error+` -1, `+highs-status-ok+` 0, `+highs-status-warning+` 1.
- `(highs-version)` is `"1.16.1"`.

Functions (71): `highs-lp-call`, `highs-create`, `highs-destroy`, `highs-version`, `highs-version-major`, `highs-version-minor`, `highs-version-patch`, `highs-githash`, `highs-read-model`, `highs-write-model`, `highs-clear`, `highs-clear-model`, `highs-clear-solver`, `highs-presolve`, `highs-run`, `highs-write-solution`, `highs-write-solution-pretty`, `highs-pass-lp`, `highs-pass-mip`, `highs-pass-model`, `highs-pass-hessian`, `highs-set-bool-option-value`, `highs-set-int-option-value`, `highs-set-double-option-value`, `highs-set-string-option-value`, `highs-get-bool-option-value`, `highs-get-int-option-value`, `highs-get-double-option-value`, `highs-get-string-option-value`, `highs-get-option-type`, `highs-reset-options`, `highs-get-int-info-value`, `highs-get-double-info-value`, `highs-get-int64-info-value`, `highs-get-info-type`, `highs-get-solution`, `highs-get-basis`, `highs-get-model-status`, `highs-get-dual-ray`, `highs-get-dual-unboundedness-direction`, `highs-get-primal-ray`, `highs-get-objective-value`, `highs-set-basis`, `highs-set-logical-basis`, `highs-set-solution`, `highs-get-run-time`, `highs-add-col`, `highs-add-cols`, `highs-add-var`, `highs-add-vars`, `highs-add-row`, `highs-add-rows`, `highs-change-objective-sense`, `highs-change-objective-offset`, `highs-change-col-integrality`, `highs-change-col-cost`, `highs-change-col-bounds`, `highs-change-row-bounds`, `highs-change-coeff`, `highs-get-objective-sense`, `highs-get-objective-offset`, `highs-delete-cols-by-range`, `highs-delete-rows-by-range`, `highs-get-infinity`, `highs-get-sizeof-highs-int`, `highs-get-num-col`, `highs-get-num-row`, `highs-get-num-nz`, `highs-get-hessian-num-nz`, `highs-reset-thread-scheduler`, `highs-get-thread-scheduler-num-threads`.

Constants: `+highs-maximum-string-length+` (512), and the groups `+highs-status-…+`, `+highs-var-type-…+`, `+highs-option-type-…+`, `+highs-info-type-…+`, `+highs-obj-sense-…+`, `+highs-matrix-format-…+`, `+highs-hessian-format-…+`, `+highs-solution-status-…+`, `+highs-basis-validity-…+`, `+highs-presolve-status-…+` (the eleven values up to `exception`), `+highs-model-status-…+` (all twenty) and `+highs-basis-status-…+`, with the header's values.

#### Safe layer

A handle that owns the solver, Lisp sequences in, fresh Lisp vectors out, conditions for failures. Reals of any kind are accepted and coerced; every double that comes back is a `double-float`, every vector of doubles a `(simple-array double-float (*))`.

```lisp
;; the handle
(make-highs &key output) → highs            ; type HIGHS. HiGHS's log is off (output_flag false) unless OUTPUT
(close-highs highs) → T | NIL               ; destroys the solver; NIL when already closed (harmless)
(highs-open-p highs) → T | NIL
(highs-pointer highs) → foreign pointer     ; for raw calls on a safe handle
(with-highs (var &key output) &body body)   ; a fresh handle, closed on any exit; the values of BODY
(call-with-highs function &key output)      ; what WITH-HIGHS expands into
(without-float-traps &body body)            ; for raw calls; the values of BODY
(call-without-float-traps function)

;; the model
(load-lp highs &key col-cost col-lower col-upper row-lower row-upper
                    a-start a-index a-value (format :colwise) (sense :minimize) (offset 0)) → highs
(num-col highs) (num-row highs) (num-nz highs) → integers
(infinity) → double-float                   ; HiGHS's infinity

;; options and info: NAME is HiGHS's own string, "presolve", "simplex_iteration_limit", …
(option-type highs name) → :bool | :int | :double | :string
(option highs name) → value, type           ; SETF-able; dispatches on the option's type
(bool-option highs name) (int-option highs name) (double-option highs name) (string-option highs name)   ; SETF-able
(info highs name) → value | NIL, type       ; type :int | :int64 | :double
(simplex-iteration-count highs) → integer | NIL     ; (info highs "simplex_iteration_count")
(objective-value highs) → double-float | NIL        ; (info highs "objective_function_value")

;; solving and answers
(run highs) → model status, :ok | :warning
(model-status highs) → keyword
(solution highs) → col-value, col-dual, row-value, row-dual
(basis highs) → col-status, row-status      ; simple-vectors of :lower :basic :upper :zero :nonbasic
(dual-ray highs) → ray | NIL, exists-p      ; one double per row; proves infeasibility
(primal-ray highs) → ray | NIL, exists-p    ; one double per column; proves unboundedness
(model-status-keyword code) (basis-status-keyword code) → keyword   ; for raw statuses
```

- **`load-lp`** replaces the model on the handle. The number of columns is the length of `col-cost`, of rows the length of `row-lower`, of non-zeros the length of `a-value`. Sequences are lists or vectors. A bound of NIL is no bound on that side (the infinity itself is accepted too). `format` is `:colwise` (compressed columns: `a-start` per column, `a-index` row indices) or `:rowwise`; `a-start` has one entry per column (row), or one more, the number of non-zeros. `sense` is `:minimize` or `:maximize`. A problem may have no rows.
- **Model statuses** are values: `:notset :load-error :model-error :presolve-error :solve-error :postsolve-error :model-empty :optimal :infeasible :unbounded-or-infeasible :unbounded :objective-bound :objective-target :time-limit :iteration-limit :unknown :solution-limit :interrupt :memory-limit :highs-interrupt` (codes 0 to 19). Running a handle with no model gives `:model-empty`.
- **A HiGHS warning is not an error.** The safe layer treats `kHighsStatusWarning` as success. `run` reports it as its second value: a run stopped by the iteration limit returns `:iteration-limit, :warning`. Nothing is signalled with `warn`.
- **Duals** are HiGHS's: a row dual is the rate of change of the optimal objective per unit of the row's tight bound, in the problem's own sense; a column dual is the reduced cost `c_j - Σ_i y_i a_ij`.
- **`solution` and `basis`** signal `highs-error` when HiGHS has none to give (before a run; after presolve alone proved infeasibility). The buffers of a failed call are never returned.
- **Rays.** `dual-ray` asks HiGHS only when the model status is `:infeasible`, `primal-ray` only when it is `:unbounded`; otherwise both return `NIL, NIL` without calling the C API (asked at another time HiGHS solves again and the model status is lost). The dual ray `r` is HiGHS's, in this sign: with `z = rᵀA`, `Σ_{r_i>0} r_i L_i + Σ_{r_i<0} r_i U_i > Σ_{z_j>0} z_j u_j + Σ_{z_j<0} z_j l_j` for row bounds `L, U` and column bounds `l, u`, every bound used being finite. For optimize-protocol's `:infeasible` certificate the multipliers of rows are `-r`. With `:unbounded`, `solution`'s column values are a feasible point and the primal ray keeps every bound and improves the objective.
- **Info** exists after a run; before one the value is NIL (HiGHS marks its info invalid). The simplex iteration count is the step count for optimize-protocol's budget; the limit is the option `simplex_iteration_limit`, and with presolve off a run stopped by it has made exactly that many iterations. A second `run` continues from where the first stopped.
- **Options.** The typed accessors are strict: one used on an option of another type signals `highs-error` and changes nothing (HiGHS itself would parse a string into a numeric option). `bool` takes a generalized boolean and returns T or NIL; `double` takes any real. `setf` returns the value given. For the backend: `"presolve"` (`"off"`), `"solver"` (`"simplex"`), `"simplex_iteration_limit"`, `"output_flag"`.
- **A closed handle** never reaches the C API: every operation on it signals `highs-closed-error`, except `close-highs` and `highs-open-p`.

#### Conditions

| Condition | Is | Readers | When |
|---|---|---|---|
| `highs-error` | `error` | `highs-error-status` (the C API status, -1; NIL when the C API was not called), `highs-error-operation` (a string, the C function that failed, e.g. `"Highs_passLp"`); the report names the operation | the C API answered `kHighsStatusError`: an unknown option or info name, a value HiGHS refuses, a model it refuses, no solution or basis |
| `highs-closed-error` | `highs-error` | | an operation on a closed handle |
| `highs-argument-error` | `highs-error` | status NIL | `load-lp` sequences whose lengths do not fit each other; the model on the handle is untouched |

An argument of the wrong Lisp type (a string for an int option, a non-real cost, an unknown `sense` or `format`) is a `type-error`, raised before the C API is reached. Model statuses, a warning from a run and missing rays are values, not conditions. There are no restarts in this version: none of these failures has a recovery the binding could perform.

#### Not bound in 1.16.1.0

Callbacks (`Highs_setCallback`, `Highs_startCallback`, `Highs_stopCallback`, the callback solution functions, `Highs_passHessianOracle`); the functions the header marks deprecated (`Highs_call`, `Highs_runQuiet`, `Highs_setHighsLogfile`, the `Highs_…Highs…` aliases); the `…ByMask` and `…BySet` variants and the range getters (`Highs_getColsByRange`, `Highs_getRowsByRange`, `Highs_getModel`, `Highs_getLp` and the presolved, fixed and IIS LP getters); names of rows, columns and the model; the basis inverse and solve functions; ranging; IIS; crossover; feasibility relaxation; multiple linear objectives; `Highs_postsolve`; options files; `Highs_initializeExtras`; `Highs_compilationDate`. The safe layer covers linear programs only: integrality, Hessians and incremental changes are reachable through the raw layer on `(highs-pointer h)`.

#### Tests

`cl-stack-highs/tests` (Rove, 302 cases): the stage-A smoke test; the version; every constant and every raw function against the library; a raw-layer solve; the handle and `with-highs` on normal, thrown, returned and error exits, 300 handles in a row; option round trips per type, unknown and mistyped options, refused values; info before and after a run; three small programs solved to hand-computed values, duals, objective and basis, by columns and by rows, with and without presolve; duals checked as rates of change by re-solving; two infeasible programs whose dual ray is checked as a Farkas certificate by arithmetic; an unbounded program with its ray; the iteration limit at 0, 1, 5 and 50; generated programs of 300 rows and 200 columns with an optimum known by construction, each solved in under a second.

### OP5a contract: optimize-backend-highs 0.1.0

This section is the contract for the backend half of slice OP5a ([cl-stack#1068](https://github.com/egao1980/cl-stack/issues/1068)): the repository [`egao1980/optimize-backend-highs`](https://github.com/egao1980/optimize-backend-highs), system and package `optimize-backend-highs`, version 0.1.0. It is a backend of `optimize-protocol` for linear problems, on the safe layer of `cl-stack-highs` 1.16.1.0. Everything here is a locked decision. Where it differs from "Shape of a native backend" and "Trust and exactness" above, this section decides for 0.1.0 (see the table at its end). The section was sealed against `optimize-protocol` 0.1.0 and amended after the build to what was built; the amendments are marked "as built".

#### Surface

Depends on `optimize-protocol` 0.2.0 (as built; sealed and built against 0.1.0) and `cl-stack-highs` 1.16.1.0, and uses only what they export.

```lisp
(make-instance 'highs-backend &key (tolerance 1d-9)) → backend
(highs-backend-tolerance b) → the tolerance as given
(highs-backend-statistics b) → (:iterations n :status keyword) | NIL   ; of the last solve on B
(backend-capabilities b) → (:linear :duals :certificate)
(simplest-rational number tolerance) → rational                  ; the reconstruction rule, below
```

- **Capabilities.** No `:exact` (HiGHS computes in doubles), no `:integer` (0.1.0 is linear; `solve` itself refuses an `:integer` variable with `optimize-unsupported` and its `use-backend` restart, before the backend runs), no `:core` (the protocol's default core method). `solution-exact-p` is false on every answer, `:budget` included: the backend passes `:exact-p nil` to `make-solution`.
- **Strengths, `:lex` and sessions (as built).** The backend declares none of them. Under `optimize-protocol` 0.2.0 they work through the protocol's defaults: the stages and the re-solving session.
- **`tolerance`** is a non-negative real; anything else is a `type-error` from `make-instance`. It is the caller's statement of how far a double from HiGHS may be from the number it stands for.
- **Loading never changes `*optimize-backend*`**, set or NIL. The caller names the backend with `:backend` or binds the variable.
- **The native library** is the binding's business: missing, `(asdf:load-system "optimize-backend-highs")` fails with the binding's `asdf-native:native-library-not-found`. The backend adds no fall-back.
- **One HiGHS handle per run**, closed on every exit from `backend-solve`, a non-local exit from a budget handler included. The backend object holds its tolerance and the last statistics, nothing native. HiGHS prints nothing.

#### Rational reconstruction

HiGHS answers in doubles; `make-solution` and `check-certificate` work in rationals. Every number the backend takes from HiGHS goes through one function:

`(simplest-rational number tolerance)`: NUMBER is a real (a float is read as `(rational x)`, as everywhere in the protocol), TOLERANCE a non-negative real, taken the same way; another type is a `type-error`. The value is the fraction with the **smallest denominator** in the closed interval `[number - tolerance, number + tolerance]`. Among several fractions with that denominator: the nearest to NUMBER, then the one of smaller absolute value. With tolerance 0 the value is the number itself. So `0.3333333333333333d0` at `1d-9` is `1/3`, `1d-17` is `0`, `3.14159d0` at `1/100` is `22/7`, `5/2` at `1/2` is `2`.

With τ the backend's tolerance:

| Number from HiGHS | Reconstructed as |
|---|---|
| a value `x_j` (an optimum, or the point of an unbounded answer) | `(simplest-rational x_j (* τ (max 1 (abs x_j))))` |
| the dual of a HiGHS row `y_i` | `(simplest-rational y_i (* τ (max 1 (abs y_i))))` |
| the dual ray `r` (one entry per HiGHS row) | scale-free, so first divided, in rationals, by its largest absolute entry; then each `(simplest-rational (- r_i/m) τ)` |
| the primal ray `d` (one entry per column) | likewise: `(simplest-rational d_j/m τ)` |

Duals and multipliers of **bounds** are not taken from HiGHS at all: they are computed exactly from the reconstructed row numbers (next section). The objective is computed by `make-solution` from the values.

What this gives, and no more: where the true answer has small denominators (below about `1/sqrt(2 τ |x|)`, some ten thousand at the default) the reconstruction is the exact answer, and the protocol's exact `check-certificate` accepts its certificate. Where it does not, the answer is still returned with its certificate, and `check-certificate` returns NIL and the reason. The backend never checks its own answer and never claims more than `solution-exact-p` false.

#### From the problem to HiGHS and back

The model, from `problem-rows` and `problem-objective-terms`:

- **Columns**: the variables in declaration order, with their bounds as HiGHS column bounds (NIL: none), and the objective coefficients as costs. No objective: zero costs, minimised.
- **Rows**: the constraint rows that have terms, in order: `<=` is `(-inf, rhs]`, `>=` is `[rhs, +inf)`, `=` is `[rhs, rhs]`. The protocol's bound rows `(:lower x)` / `(:upper x)` are not HiGHS rows.
- **Sense** as given. Numbers go to HiGHS as the nearest doubles, after the scaling below.

**Scaling (as built).** HiGHS treats costs of 1e20 and more as infinite, fails between about 1e18 and 1e20, and refuses row coefficients above 1e15 and right-hand sides of 1e20 and more. So the backend scales, exactly and in rationals, before the doubles are made:

- **Costs.** With m the largest absolute objective coefficient: no scaling when m = 0 or `1/10000 <= m <= 1000000`; otherwise every cost is divided by m.
- **Rows.** Each row is scaled the same way by its largest absolute coefficient: its coefficients and its right-hand side.
- **Back.** Row duals are scaled back exactly: times the cost scale, divided by the row scale. Duals of bounds are residuals over the caller's own numbers, as below. Farkas multipliers are divided by the row scale and normalised again. Values and rays are untouched.
- **Not handled.** A bound of 1e20 and more is no bound to HiGHS. Variables are not scaled. Coefficients more than `10^9` apart inside one row stay as they are.

**Cost range (as built).** If a non-zero cost, as given to HiGHS, is below `10^-7` of the largest (HiGHS's dual feasibility tolerance), `backend-solve` signals an `optimize-error` (its class, `highs-cost-range`, is not exported) before HiGHS runs: `10^30 x + y` is refused, `10^30 x + 10^23 y` is not. With such a spread HiGHS returned wrong optima, and an answer to a problem with soft constraints carries no certificate in 0.2.0 that would show it. The error is the only honest answer.

Answered **without HiGHS** (0 iterations, statistics status `:notset`), checked in this order:

1. A constraint row with no terms that is false. The first in row order answers `:infeasible` with the one multiplier `1` on a `<=` row, `-1` on a `>=` row, and on an `=` row `-1` when its right-hand side is positive, `1` when it is negative. A constant row that holds is dropped: it is not passed to HiGHS and its dual is 0.
2. A variable with `lower > upper`. The first in declaration order answers `:infeasible` with `((:lower x) . -1)` and `((:upper x) . 1)`.
3. No variables: `:optimal`, no values, no duals.

Back, per status:

- **`:optimal`.** Values: the column values, reconstructed. Duals of constraint rows: HiGHS's row duals, reconstructed; they already have the protocol's meaning and sign (rate of change of the optimum, in the problem's own sense, per unit of right-hand side). Duals of bounds: for each variable the residual `r_j = c_j - Σ_i y_i a_ij`, in exact arithmetic over the reconstructed row duals, so that `Σ y a = c` holds by construction. A non-zero residual goes to `(:lower x_j)` when it is positive under `:minimize` (or no objective) or negative under `:maximize`, to `(:upper x_j)` otherwise: the side whose sign rule it meets. If the variable has no such bound the residual is left out, and the certificate then fails `check-certificate`, as it should. HiGHS's column duals are not used.
- **`:infeasible`.** Multipliers of constraint rows: HiGHS's dual ray, normalised and negated as in the table. Multipliers of bounds: the residual `w_j = -Σ_i y_i a_ij` over those, to `(:upper x_j)` when positive and `(:lower x_j)` when negative; left out when the variable has no such bound. Multipliers of bounds can exceed 1: the scale is that of the rows.
- **`:unbounded`.** `:values` the column values, reconstructed (HiGHS's point is feasible); `:ray` the primal ray, normalised.
- Every answer goes through `(make-solution problem status … :exact-p nil)`: `:values` and `:duals` for an optimum, `:multipliers`, or `:values` and `:ray`.

#### HiGHS options and statuses

- `presolve` `"off"` and `solver` `"simplex"`: the answer is a vertex with a basic dual solution (an interior point would not reconstruct), rays come with infeasible and unbounded answers, and the iteration count and limit are the simplex's own. `simplex_iteration_limit` carries the budget. Output stays off. Any other option is the backend's choice, provided the iteration count of a problem stays the same from run to run.
- `:optimal`, `:infeasible` and `:unbounded` are answered as above. **A status HiGHS did not decide is resolved, never passed on as an answer:** on `:unbounded-or-infeasible` the backend runs the same rows with zero costs (feasible: the problem is unbounded, and a primal simplex run, `simplex_strategy` 4, gives the point and the ray; infeasible: that run's dual ray is the certificate). An `:infeasible` answer without a dual ray is run again with zero costs and the dual simplex (`simplex_strategy` 1): the rows and so the infeasibility are the same, the dual is trivially feasible, and the dual simplex ends with a ray. An `:unbounded` answer without a primal ray is run again with the primal simplex. The iterations of every run count.
- **Spanning row (as built).** A model with no rows that HiGHS ends `:unbounded` without a primal ray gets, in the resolution run only, one extra free row: the sum of all columns, with no bound on either side. With a row HiGHS runs its simplex and returns a point and a ray. The row constrains nothing and its dual is never returned.
- If HiGHS still gives no ray, or ends in any other status (`:solve-error`, `:unknown`, …), the backend signals `optimize-error` with the status in its report. It never returns an `:optimal`, `:infeasible` or `:unbounded` answer without its certificate.
- A `cl-stack-highs:highs-error` passes through as it is: not caught, not turned into a status.

#### Budget

A step is one HiGHS simplex iteration, plus one closing step. A solve whose HiGHS runs make N iterations in all takes **N + 1 steps**; an answer without HiGHS takes 1. N depends on the problem alone: not on the budget, and not on how the steps were allowed.

- The allowance A is the `budget`, plus every number given to `store-value`. With no budget there is no limit.
- The solve answers when `A >= N + 1`. Otherwise, when the allowance is used up (A iterations made and more needed, or the answer reached in exactly A iterations, so that the closing step would pass it; in particular at once when A is 0, without running HiGHS), the backend calls `(signal-budget-exceeded budget)` with the `budget` it was given. `(store-value n)` adds n to A and the solve goes on; unhandled, the answer is a `:budget` solution (no values, no certificate, not exact).
- Mapping onto HiGHS: a run is given `simplex_iteration_limit` = A less the iterations of earlier runs of this solve. With presolve off a run stopped by the limit has made exactly that many. After `store-value` the backend may start HiGHS again from the model (the plain way to keep N the same) or let it continue, as long as the law above holds: allowed one step at a time from 0 the condition is signalled exactly N + 1 times; a budget of N + 1 is never exceeded; a budget of N is exceeded exactly once.

#### Statistics

`(highs-backend-statistics b)` is NIL before the first solve on B, then a plist of exactly `:iterations` and `:status` for the last one: the simplex iterations HiGHS made for the answer (all runs; with a budget, those of the last attempt), and the HiGHS model status of the last run: `:optimal`, `:infeasible` or `:unbounded` when HiGHS gave the answer, `:notset` with 0 iterations when HiGHS was not run. The same problem gives the same statistics on every solve.

#### Where 0.1.0 departs from the sketch

| Sketch | 0.1.0 | Why, and the follow-up |
|---|---|---|
| `check-certificate` "within a tolerance the caller sets" | the tolerance is the backend's, used once, in the reconstruction; `check-certificate` stays exact | `check-certificate` 0.1.0 and 0.2.0 have no tolerance argument and the conformance suite is exact for every backend. A tolerance in the checker and a tolerance-aware suite are a protocol change: [optimize-protocol#6](https://github.com/egao1980/optimize-protocol/issues/6) |
| exact repair from HiGHS's basis, `(solve … :exact t)` | absent | optimize-backend-simplex exports no way to start from a basis and the protocol has no hint: [optimize-backend-simplex#4](https://github.com/egao1980/optimize-backend-simplex/issues/4). Until then: problems with small denominators are exact through the reconstruction, others are answered with a certificate the checker may refuse |
| "loading a native backend registers it"; `default-backend` picks by size and capability | loading does nothing to `*optimize-backend*` | the protocol has no registry: `(default-backend)` is `*optimize-backend*`. A registry is a protocol change: [optimize-protocol#7](https://github.com/egao1980/optimize-protocol/issues/7) |
| "a float backend is tested within a stated tolerance" | the published conformance suite passes unmodified, exactly; larger generated problems are compared with the exact simplex within `1/1000000` of the objective | the suite's problems have small denominators |
| numbers go to HiGHS as they are | costs and rows scaled, a cost range refused, a spanning row for a model with no rows (as built; see above) | HiGHS's limits on large numbers; an unbounded model with no rows gave no ray |

#### Tests

`optimize-backend-highs/tests` (Rove, 206 cases as sealed and 216 as built, then the protocol's conformance suite, unmodified, on `(make-instance 'highs-backend)`): `simplest-rational` on numbers whose answer was computed by trying every denominator; capabilities, tolerance, statistics, `:integer` refused with the restart; loading leaves `*optimize-backend*` alone; fixed problems with their values, duals of rows and of bounds, Farkas multipliers and rays, each certificate accepted by the exact checker and refused when tampered with; `1/3` reconstructed exactly, and not reached at tolerance 0, where the checker says why; status and objective equal to `optimize-backend-simplex` on generated 4 x 5 problems, status and objective within `1/1000000` on 8 x 10 and 12 x 14; transportation and assignment problems with the optimum, the only optimal point and a dual proof known by construction, from 12 to 15000 variables, each certificate accepted by the exact checker, in under 20 seconds up to 625 variables and under 60 above; the budget law on twelve problems.

Measured while writing them (SBCL 2.6.11, Windows x86-64): optimize-backend-simplex 0.1.0 solves these integral problems far beyond the hundred rows found for generated problems in "As built" above: 600 variables in 0.06 s, 2400 in 1.2 s, 6000 in 7.5 s. A 100 x 150 transportation problem (15000 variables) is the largest in the tests. Corrected after the build: the sealed text said the exact simplex "was not finished after 8 minutes" on it and called it beyond its reach. What stopped it was the heap, not the time. With SBCL's default 1 GB heap the exact simplex (0.1.1) dies of heap exhaustion after about 6 s; inside an image that shows as a solve that never returns. With an 8 GB heap it finishes in 37 s and 22254 iterations. So the problem is beyond its reach only at the default heap.

### OP5a as built (2026-12-24)

**The binding, [`cl-stack-highs`](https://github.com/egao1980/cl-stack-highs) 1.16.1.0** (published 2026-12-24):

- HiGHS is pinned at tag `v1.16.1` and built from source in the repository's CI. No prebuilt binaries are taken. Overlays: linux amd64, linux arm64, darwin arm64, darwin amd64, windows amd64.
- Tested in CI (302 tests) on linux amd64, linux arm64, darwin arm64 and windows amd64. darwin amd64 is built by cross-compiling and is not tested. The Windows library was also built and tested locally (MSVC 19.52, static runtime: `highs.dll` depends on KERNEL32 only).
- Build options: a shared library, `BUILD_SHARED_EXTRAS_LIB=OFF` (one file), no executable, no tests or examples, ZLIB off, HIPO off.
- 171 exports: the raw layer (71 fixed-prototype C functions, 63 constants) and the safe layer (`with-highs`, `load-lp`, typed options, `run`, `solution`, `basis`, `dual-ray`, `primal-ray`, `info`).
- Found on the real library and built into the binding: `Highs_run` trips SBCL's float traps, so traps are masked around calls, on SBCL only ([cl-stack-highs#3](https://github.com/egao1980/cl-stack-highs/issues/3)). `Highs_getDualRay` on a model that is not infeasible solves again and resets the model status, so rays are asked only in the matching status. The string option setter accepts a number for a double option, so the typed accessors check the type themselves.
- A missing native library is `asdf-native:native-library-not-found` at ASDF load. Its report lists the paths tried (`native/…`, `lib/<os>-<arch>/…`) and `CL_STACK_HIGHS_NATIVE`; the restarts are `use-value` and `continue`. The platform is named only inside those paths: [asdf-native#13](https://github.com/egao1980/asdf-native/issues/13).

**The backend, [`optimize-backend-highs`](https://github.com/egao1980/optimize-backend-highs) 0.1.0:**

- Built with team-solve from the contract above, against optimize-protocol 0.1.0: 206 own tests and the 152 conformance tests of 0.1.0. optimize-protocol 0.2.0 was published during the run. Its conformance suite (303 tests) failed one case: a weight of `10^30` that arrives as a cost. Fixed after the run: the dependency is now optimize-protocol 0.2.0, and 216 own tests and 303 of 303 conformance tests pass.
- Capabilities `(:linear :duals :certificate)`; `solution-exact-p` is false. Exports: `highs-backend` (`:tolerance`, default `1d-9`), `highs-backend-tolerance`, `highs-backend-statistics`, `simplest-rational`. Strengths, `:lex` and sessions work through the protocol's stages and re-solving sessions; the backend declares none of them.
- Three departures from the sealed contract are written into it above: the spanning row, the scaling of costs and rows, and the refused cost range.
- **No tolerance in the checker.** `check-certificate` in 0.1.0 and 0.2.0 is exact and takes no tolerance. The reconstruction makes it accept certificates where the answer has small denominators: all conformance problems, and integral problems of any size. On generated problems from about 20 x 20 the checker refuses the certificate (`:infeasible-point`, worst row missed by about 1e-7), although the objective agrees with the exact one to about 1e-10. Follow-up: [optimize-protocol#6](https://github.com/egao1980/optimize-protocol/issues/6).
- **Exact repair is not built.** optimize-backend-simplex exports no way to start from a basis and the protocol has no hint. Follow-up: [optimize-backend-simplex#4](https://github.com/egao1980/optimize-backend-simplex/issues/4).
- **No registry.** Loading the backend leaves `*optimize-backend*` alone; the caller names it. Follow-up: [optimize-protocol#7](https://github.com/egao1980/optimize-protocol/issues/7).
- Integer and quadratic problems on HiGHS are not in 0.1.0.

**Measured** by the demo [`harness/optimize/highs`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/optimize/highs) on the published packages (optimize-protocol 0.2.0, optimize-backend-simplex 0.1.1; SBCL 2.6.11, Windows x86-64), on the generated problems of the OP0 demo, variables x constraints, one run each:

| problem | exact simplex | HiGHS | HiGHS iterations | objective | exact checker on HiGHS's certificate |
|---|---|---|---|---|---|
| 5 x 5 | 0.0 ms | 0.2 ms | 1 | equal | accepts |
| 10 x 10 | 0.3 ms | 0.4 ms | 6 | equal | accepts |
| 20 x 20 | 12.5 ms | 0.8 ms | 14 | within 9.0e-11 | refuses |
| 30 x 40 | 142.9 ms | 6.1 ms | 27 | within 4.6e-11 | refuses |
| 40 x 60 | 1350.2 ms | 2.3 ms | 48 | within 3.4e-12 | refuses |
| 60 x 80 | 5833.2 ms | 5.6 ms | 58 | within 4.4e-11 | refuses |

Statuses agree on every row. The machine was running other work during the run, so the times are rough.

The 100 x 150 transportation problem (15000 variables, integral, optimum known by construction): HiGHS takes 0.42 s and 568 iterations, and the exact checker accepts its certificate in 0.20 s. The exact simplex on it, in a child Lisp with SBCL's default 1 GB heap, dies of heap exhaustion after about 6 s. With an 8 GB heap it finishes in 37.0 s and 22254 iterations, 88 times as long as HiGHS. Heap, not time, is the simplex's limit there ([optimize-backend-simplex#6](https://github.com/egao1980/optimize-backend-simplex/issues/6)). The exact simplex also solves integral transportation problems far beyond the "about a hundred rows" measured for generated problems: 600 variables in 0.06 s, 2400 in 1.2 s, 6000 in 7.5 s.

**Open questions answered.** Question 8: natives are built from source in CI for every platform. Question 9: exact repair is a later item.

**Open after OP5a:** [optimize-protocol#6](https://github.com/egao1980/optimize-protocol/issues/6) (a tolerance for `check-certificate` and the conformance suite), [optimize-protocol#7](https://github.com/egao1980/optimize-protocol/issues/7) (a backend registry), [optimize-backend-simplex#4](https://github.com/egao1980/optimize-backend-simplex/issues/4) (start from a basis), [cl-stack-highs#2](https://github.com/egao1980/cl-stack-highs/issues/2) (a real beyond double range escapes as `floating-point-overflow`; `load-lp` docs), [cl-stack-highs#3](https://github.com/egao1980/cl-stack-highs/issues/3) (float traps on other Lisps), [asdf-native#13](https://github.com/egao1980/asdf-native/issues/13), [cl-stack#1101](https://github.com/egao1980/cl-stack/issues/1101) (rove), [lisp-mcp#150](https://github.com/egao1980/lisp-mcp/issues/150).

### OP5b contract: cl-stack-osqp 1.0.0.0

This section is the contract for the binding half of slice OP5b ([cl-stack#1069](https://github.com/egao1980/cl-stack/issues/1069)): the repository [`egao1980/cl-stack-osqp`](https://github.com/egao1980/cl-stack-osqp), system and package `cl-stack-osqp`. Everything here is a locked decision. `optimize-backend-osqp` is another system and uses only what this section exports. The shape follows `cl-stack-highs`; where OSQP differs, this section says so.

**Pinned library.** OSQP release tag `v1.0.0` (Apache-2.0), built from source by `scripts/build-osqp.{sh,ps1}`. Two archives are fetched from the upstream repositories and checked against a pinned SHA-256 before they are unpacked: `osqp/osqp` `v1.0.0` (3265246 bytes, `dd6a1c2e7e921485697d5e7cdeeb043c712526c395b3700601f51d472a7d8e48`) and `osqp/qdldl` `v0.1.8` (21149 bytes, `ecf113fd6ad8714f16289eb4d5f4d8b27842b6775b978c39def5913f983f6daa`; Apache-2.0), the linear solver OSQP's own build would clone with git. CMake runs with FetchContent disconnected. Options, the same on every platform: Release, one shared library, the built-in algebra (QDLDL and AMD, BSD 3-clause, compiled in), `OSQP_USE_FLOAT=OFF` (doubles), `OSQP_USE_LONG=ON` (64-bit `OSQPInt`, upstream's default), printing and profiling on, `OSQP_ENABLE_INTERRUPT=OFF` (no Ctrl-C handler inside a Lisp image), `OSQP_CODEGEN=OFF`, no static library, demo or tests. The system version is the OSQP version plus a package revision, `1.0.0.0`. The binding is written from `include/public/osqp_api_{functions,types,constants}.h` at that tag.

**Platforms.** linux amd64 and arm64, darwin arm64 and amd64, windows amd64 (MSVC, static C runtime: `osqp.dll` imports only `KERNEL32.dll`).

**Finding the library.** An asdf-native component, `(:native-library "osqp" :env "CL_STACK_OSQP_NATIVE")`, loads it at ASDF load: from `$CL_STACK_OSQP_NATIVE`, then `native/` (the installed overlay), then `lib/<os>-<arch>/` (a checkout). It is not optional and has no fall-back to a system OSQP. Missing, `(asdf:load-system "cl-stack-osqp")` signals `asdf-native:native-library-not-found` (an `error`), whose report lists every path tried, the platform directory among them, and offers the restarts `use-value` (a pathname) and `continue`.

**What the library exports.** The shared library exports exactly the functions its header marks `OSQP_API`, twenty of them. The allocators the header also declares (`OSQPCscMatrix_new`, `OSQPSettings_new`, `OSQPCodegenDefines_new`, their `_free` functions, the other `OSQPCscMatrix_*` constructors, `osqp_get_solution`) carry no `OSQP_API` mark and are not among the exports of `osqp.dll` (checked on the Windows build; the header is the same everywhere), so the binding relies on none of them on any platform: it allocates the structures itself and fills them with `osqp_set_default_settings` and `OSQPCscMatrix_set_data`.

**Floating-point traps.** Every call the safe layer makes runs with traps masked, as in `cl-stack-highs` (on SBCL; [cl-stack-highs#3](https://github.com/egao1980/cl-stack-highs/issues/3) is the same gap here). Callers of the raw layer wrap their calls in `(without-float-traps …)`.

#### Raw layer

The exported C API one to one.

- **Names.** `osqp_foo_bar` is `osqp-foo-bar`; `OSQPCscMatrix_set_data` is `osqp-csc-matrix-set-data`; the enumerator or macro `OSQP_FOO_BAR` is the constant `+osqp-foo-bar+`.
- **Types.** `OSQPInt` is the foreign type `osqp-int` (64 bits, signed), `OSQPFloat` is `osqp-float` (`:double`). The structures are CFFI structures named `osqp-csc-matrix`, `osqp-settings`, `osqp-info`, `osqp-solution`, `osqp-solver` and `osqp-codegen-defines`, used as `(:struct cl-stack-osqp:osqp-info)`. Their slots are **keywords** named after the C fields: `:status-val`, `:eps-abs`, `:prim-inf-cert`; `(cffi:foreign-slot-value p '(:struct osqp-info) :iter)`. The `status` field of `osqp-info` is an array of 32 characters. The two enum-typed fields of `osqp-settings` (`:linsys-solver`, `:cg-precond`) are C `int`s. `(cffi:foreign-type-size '(:struct osqp-settings))` is 248, of `osqp-info` 168, of `osqp-csc-matrix` 64, of `osqp-solution` and `osqp-solver` 32.
- **Arguments** are those of the header, in its order. Solvers, structures, arrays and out-parameters are `:pointer`; `const char*` arguments are `:string`. The functions return what C returns: an `OSQPInt` error flag, or for `osqp-version` and `osqp-error-message` a Lisp string. `osqp-cold-start`, `osqp-get-dimensions`, `osqp-set-default-settings`, `osqp-set-default-codegen-defines` and `osqp-csc-matrix-set-data` return nothing.
- **Flags are returned, never signalled.**
- `(osqp-version)` is `"1.0.0"`. `(osqp-capabilities)` is 25: `+osqp-capability-direct-solver+`, `-update-matrices+` and `-derivatives+`.

Functions (20): `osqp-csc-matrix-set-data`, `osqp-capabilities`, `osqp-version`, `osqp-error-message`, `osqp-get-dimensions`, `osqp-setup`, `osqp-solve`, `osqp-cleanup`, `osqp-warm-start`, `osqp-cold-start`, `osqp-update-data-vec`, `osqp-update-data-mat`, `osqp-set-default-settings`, `osqp-update-settings`, `osqp-update-rho`, `osqp-adjoint-derivative-compute`, `osqp-adjoint-derivative-get-mat`, `osqp-adjoint-derivative-get-vec`, `osqp-set-default-codegen-defines`, `osqp-codegen` (exported by the library; with code generation off it answers `+osqp-func-not-implemented+`).

Constants, with the header's values: the capabilities `+osqp-capability-direct-solver+` 1, `-indirect-solver+` 2, `-codegen+` 4, `-update-matrices+` 8, `-derivatives+` 16; the statuses `+osqp-solved+` 1, `+osqp-solved-inaccurate+`, `+osqp-primal-infeasible+`, `+osqp-primal-infeasible-inaccurate+`, `+osqp-dual-infeasible+`, `+osqp-dual-infeasible-inaccurate+`, `+osqp-max-iter-reached+`, `+osqp-time-limit-reached+`, `+osqp-non-cvx+`, `+osqp-sigint+`, `+osqp-unsolved+` 11; the polish statuses `+osqp-polish-linsys-error+` -2, `+osqp-polish-failed+` -1, `+osqp-polish-not-performed+` 0, `+osqp-polish-success+` 1, `+osqp-polish-no-active-set-found+` 2; `+osqp-unknown-solver+` 0, `+osqp-direct-solver+` 1, `+osqp-indirect-solver+` 2; `+osqp-no-preconditioner+` 0, `+osqp-diagonal-preconditioner+` 1; the errors `+osqp-no-error+` 0, `+osqp-data-validation-error+` 1, `+osqp-settings-validation-error+`, `+osqp-linsys-solver-init-error+`, `+osqp-noncvx-error+`, `+osqp-mem-alloc-error+`, `+osqp-workspace-not-init-error+`, `+osqp-algebra-load-error+`, `+osqp-fopen-error+`, `+osqp-codegen-defines-error+`, `+osqp-data-not-initialized+`, `+osqp-func-not-implemented+` 11; `+osqp-adaptive-rho-update-disabled+` 0, `-iterations+` 1, `-time+` 2, `-kkt-error+` 3; and `+osqp-infty+`, `1d30`.

#### Safe layer

A handle that owns the solver, Lisp sequences in, fresh Lisp vectors out, conditions for failures. Reals of any kind are accepted and coerced; every double that comes back is a `double-float`, every vector of doubles a `(simple-array double-float (*))`. The problem is OSQP's: minimise `½ xᵀ P x + qᵀ x` subject to `l <= A x <= u`.

```lisp
;; the handle: OSQP has no empty solver, so making the handle is osqp_setup
(make-osqp &key q l u p-start p-index p-value a-start a-index a-value settings) → osqp   ; type OSQP
(close-osqp osqp) → T | NIL                 ; osqp_cleanup; NIL when already closed (harmless)
(osqp-open-p osqp) → T | NIL
(osqp-pointer osqp) → foreign pointer       ; the OSQPSolver*, for raw calls on a safe handle
(with-osqp (var &rest make-osqp-arguments) &body body)   ; a fresh handle, closed on any exit; the values of BODY
(call-with-osqp function &rest make-osqp-arguments)      ; what WITH-OSQP expands into
(without-float-traps &body body)            ; for raw calls; the values of BODY
(call-without-float-traps function)
(num-variables osqp) (num-constraints osqp) → integers
(infinity) → 1d30                           ; OSQP's infinity: a bound of this size or more is no bound
(version) → "1.0.0"
(capabilities) → (:direct-solver :update-matrices :derivatives)   ; in the order of the bits

;; settings: NAME is a keyword, the C field's name: :eps-abs :max-iter :polishing …
(default-settings) → plist                  ; every setting and OSQP's default, in the order of the C structure
(settings osqp) → plist                     ; as they stand in the solver
(setting osqp name) → value                 ; SETF-able
(update-settings osqp &rest plist) → osqp   ; several at once

;; solving and answers
(solve osqp) → status, polish status        ; keywords
(status osqp) → keyword                     ; :unsolved before the first solve
(solution osqp) → x, y                      ; primal values, one per variable; multipliers, one per row
(primal-infeasibility-certificate osqp) → vector | NIL, exists-p   ; one double per row
(dual-infeasibility-certificate osqp) → vector | NIL, exists-p     ; one double per variable
(info osqp) → plist      (info osqp key) → value
(iterations osqp) → integer                 ; (info osqp :iter)
(objective-value osqp) → double-float       ; (info osqp :obj-val)

;; warm starts and changes that keep the factorisation's pattern
(warm-start osqp &key x y) → osqp           ; either may be left out
(cold-start osqp) → osqp
(update-vectors osqp &key q l u) → osqp     ; any subset; l and u may be given together or alone
(update-matrices osqp &key p-value p-index a-value a-index) → osqp
(status-keyword code) (polish-status-keyword code) (error-keyword code) → keyword   ; for raw integers
```

- **`make-osqp`.** The number of variables `n` is the length of `q`, of rows `m` the length of `l`, which `u` must share. `P` is given by its **upper triangle** in compressed columns: `p-start` has one entry per column, or one more, the number of non-zeros; `p-index` row indices; `p-value` the values. All three NIL (the default) is `P = 0`, a linear problem. `A` likewise, by columns, `m` by `n`; all three NIL with `m = 0` is a problem with no rows. Sequences are lists or vectors. A bound of NIL is no bound on that side. Lengths that do not fit each other are an `osqp-argument-error` before the C API is reached. OSQP copies the data: the binding frees every buffer it allocated before `make-osqp` returns, on a failed setup too.
- **`settings`** in `make-osqp` is a plist over OSQP's defaults, with one difference: `:verbose` is NIL unless given, so OSQP prints nothing.
- **Setting names and values.** The keywords are the fields of `OSQPSettings`: `:device :linsys-solver :allocate-solution :verbose :profiler-level :warm-starting :scaling :polishing :rho :rho-is-vec :sigma :alpha :cg-max-iter :cg-tol-reduction :cg-tol-fraction :cg-precond :adaptive-rho :adaptive-rho-interval :adaptive-rho-fraction :adaptive-rho-tolerance :max-iter :eps-abs :eps-rel :eps-prim-inf :eps-dual-inf :scaled-termination :check-termination :check-dualgap :time-limit :delta :polish-refine-iter`. Booleans (`:allocate-solution :verbose :warm-starting :polishing :rho-is-vec :scaled-termination :check-dualgap`) take a generalized boolean and read as T or NIL. Floats (`:rho :sigma :alpha :cg-tol-fraction :adaptive-rho-fraction :adaptive-rho-tolerance :eps-abs :eps-rel :eps-prim-inf :eps-dual-inf :time-limit :delta`) take any real and read as doubles. `:linsys-solver` is `:direct` or `:indirect`; `:cg-precond` is `:none` or `:diagonal`; `:adaptive-rho` is `:disabled`, `:iterations`, `:time` or `:kkt-error`. The rest are integers. An unknown name is an `osqp-argument-error`; a value of the wrong Lisp type is a `type-error`; a value OSQP refuses (a negative tolerance) is an `osqp-error`, with the code `:settings-validation` from setup and from `osqp_update_settings` (a `:rho` refused on a handle comes from `osqp_update_rho`, whose flag is `:data-validation`). A keyword outside an enumeration, or an integer in its place, is a `type-error`. `:allocate-solution` cannot be given (the handle needs the solution): an `osqp-argument-error`.
- **Changing a setting** on a handle: `(setf (setting osqp name) value)` and `update-settings` go through `osqp_update_settings`, and `:rho` through `osqp_update_rho`. The settings OSQP reads only at setup (`:device :linsys-solver :allocate-solution :scaling :rho-is-vec :sigma :adaptive-rho :adaptive-rho-interval :adaptive-rho-fraction :adaptive-rho-tolerance`) are an `osqp-argument-error` there: OSQP itself would ignore them in silence. `setf` returns the value given. A change that signals leaves the settings as they were, all of them: `update-settings` is all or nothing, `:rho` included. The polish status is that of the last polish: OSQP does not reset it when a later solve runs without polishing.
- **Statuses are values**: `:solved :solved-inaccurate :primal-infeasible :primal-infeasible-inaccurate :dual-infeasible :dual-infeasible-inaccurate :max-iter-reached :time-limit-reached :non-convex :interrupted :unsolved` (codes 1 to 11). Polish statuses: `:linsys-error :failed :not-performed :success :no-active-set` (-2 to 2). `solve` returns both. Nothing is signalled for an infeasible problem or a limit.
- **`solution`** returns fresh vectors when the status is `:solved`, `:solved-inaccurate`, `:max-iter-reached` or `:time-limit-reached` (the last iterate). In any other status OSQP has no point to give and `solution` signals `osqp-error` (status NIL, operation `"solution"`).
- **Multipliers** are OSQP's: `P x + q + Aᵀ y = 0` at the optimum, `y_i <= 0` where the lower bound of row `i` is active, `y_i >= 0` where the upper one is, 0 where neither.
- **Certificates.** `primal-infeasibility-certificate` returns a vector only in the statuses `:primal-infeasible` and `:primal-infeasible-inaccurate`, `dual-infeasibility-certificate` only in `:dual-infeasible` and `:dual-infeasible-inaccurate`; otherwise both return `NIL, NIL`. (Outside those statuses OSQP fills the arrays with a marker, `OSQP_NAN`, which in 1.0.0 is the number 2143289344.0 and not a NaN; the safe layer never returns it.) The primal certificate `v` is OSQP's `δy`: `Aᵀ v = 0` and `Σ_{v_i>0} u_i v_i + Σ_{v_i<0} l_i v_i < 0`, to OSQP's `:eps-prim-inf`. The dual certificate `d` is OSQP's `δx`: `P d = 0`, `qᵀ d < 0`, and `(A d)_i` is 0 on a row with two finite bounds, `>= 0` where only the lower is finite and `<= 0` where only the upper is, to `:eps-dual-inf`.
- **`info`** is a plist, or one value by key: `:status` (the keyword), `:status-string` (OSQP's text, `"solved"`), `:status-polish` (the keyword), `:obj-val :dual-obj-val :prim-res :dual-res :duality-gap :iter :rho-updates :rho-estimate :setup-time :solve-time :update-time :polish-time :run-time :primdual-int :rel-kkt-error`. Integers for `:iter` and `:rho-updates`, doubles for the rest. An unknown key is an `osqp-argument-error`. These are what OSQP measured: `:prim-res` and `:dual-res` are the norms of its residuals, `:duality-gap` the primal less the dual objective.
- **`warm-start`** takes `x` of length `n` and `y` of length `m`; **`update-vectors`** new `q` (length `n`) and bounds (length `m`, NIL entries as in `make-osqp`); **`update-matrices`** new values for the stored non-zeros of `P` (its upper triangle) and `A`, in their stored order: the whole vector, or with `p-index` / `a-index` the positions to change. The sparsity pattern cannot change. A wrong length is an `osqp-argument-error`; what OSQP refuses (a lower bound above an upper one) is an `osqp-error`. After `update-vectors` or `update-matrices` OSQP resets the status to `:unsolved` (`:iter` and `:obj-val` keep their last values) and `solution` signals until the next `solve`; after `warm-start`, `cold-start` and a settings change the status stays. The next `solve` starts from the previous point when `:warm-starting` is on (the default). An index outside the stored non-zeros, and an index given without values, are an `osqp-argument-error` before the C API is reached. The flags of `osqp_update_data_mat` are its own, not error codes: a non-zero one is an `osqp-error` with that status and a NIL code.
- **A closed handle** never reaches the C API: every operation on it signals `osqp-closed-error`, except `close-osqp` and `osqp-open-p`.
- There is no finalizer: close what you make.

#### Conditions

| Condition | Is | Readers | When |
|---|---|---|---|
| `osqp-error` | `error` | `osqp-error-status` (the C error flag, an integer; NIL when the C API was not called), `osqp-error-code` (its keyword: `:data-validation :settings-validation :linsys-solver-init :non-convex :mem-alloc :workspace-not-init :algebra-load :fopen :codegen-defines :data-not-initialized :func-not-implemented`; NIL with a NIL status), `osqp-error-operation` (a string, the C function that failed, e.g. `"osqp_setup"`), `osqp-error-message` (OSQP's own text for the flag; NIL with a NIL status. It is the raw function of that name: one function, which takes a flag or an `osqp-error`); the report names the operation and the message | the C API answered a non-zero flag: data it refuses (`l > u`, a `P` that is not upper triangular), settings it refuses, a `P` that is not positive semidefinite (`:non-convex`, at setup); or no solution to give |
| `osqp-closed-error` | `osqp-error` | | an operation on a closed handle |
| `osqp-argument-error` | `osqp-error` | status NIL | sequences whose lengths do not fit, an unknown setting or info name, a setup-only setting changed on a handle; nothing was changed |

An argument of the wrong Lisp type, a non-handle where a handle is expected included, is a `type-error`, raised before the C API is reached. Statuses, polish results and missing certificates are values, not conditions. There are no restarts in this version: none of these failures has a recovery the binding could perform.

#### Not bound in 1.0.0.0

Nothing the shared library exports is left out of the raw layer. The safe layer does not cover the adjoint derivatives or code generation (off in this build); both are reachable through the raw layer on `(osqp-pointer o)`. The indirect (conjugate gradient) solver, MKL and CUDA algebras are not in this build.

#### Tests

`cl-stack-osqp/tests` (Rove): the stage-A smoke test; the version and capabilities; every constant and every raw function against the library; structure sizes and the defaults read back through the raw structures; a raw-layer solve; the handle and `with-osqp` on normal, thrown, returned and error exits, 300 handles in a row; settings: defaults, round trips per kind, unknown names, refused values, setup-only settings; small convex problems solved to hand-computed values, multipliers, objective and info, with and without polishing, a linear problem, a problem with no rows; an infeasible and an unbounded problem with their certificates checked by arithmetic; a non-convex `P`, bad data and bad lengths as conditions; the iteration limit; warm starts (fewer iterations from the solution than from cold); `update-vectors` and `update-matrices` against fresh handles on the changed problem; a closed handle; generated strictly convex problems of 200 variables and 300 rows with an optimum known by construction.

### OP5b contract: optimize-backend-osqp 0.1.0

This section is the contract for the backend half of slice OP5b ([cl-stack#1069](https://github.com/egao1980/cl-stack/issues/1069)): the repository [`egao1980/optimize-backend-osqp`](https://github.com/egao1980/optimize-backend-osqp), system and package `optimize-backend-osqp`, version 0.1.0. It is a backend of `optimize-protocol` for linear and convex quadratic problems, on the safe layer of `cl-stack-osqp` 1.0.0.0. Everything here is a locked decision.

**How an inexact answer is judged was decided by the owner (2026-12-24) and built in optimize-protocol 0.4.0** (the [acceptance contract](#acceptance-contract-optimize-protocol-040) above): the backend returns the doubles OSQP computed, as the rationals they are, states an accuracy, and the protocol's acceptance checker judges the answer for the caller's purpose. So this backend does **not** round to simple fractions (the route `optimize-backend-highs` 0.1.0 took through the exact suite), has no tolerance scheme of its own beyond the accuracy it states, and does not claim the exact conformance suite.

#### Surface

Depends on `optimize-protocol` 0.4.0 and `cl-stack-osqp` 1.0.0.0, and uses only what they export.

```lisp
(make-instance 'osqp-backend &key (accuracy 1d-6) settings) → backend
(osqp-backend-accuracy b) → the accuracy as given
(osqp-backend-settings b) → the settings plist as given
(osqp-backend-statistics b) → plist | NIL          ; of the last solve on B
(backend-capabilities b) → (:linear :quadratic :duals)
osqp-not-converged                                 ; an optimize-error; restarts CONTINUE and ACCEPT-ANSWER
(osqp-not-converged-status c) (osqp-not-converged-statistics c)
(accept-answer &optional condition)                ; invokes the restart, as cl:continue does
```

- **Capabilities.** `:linear` and `:quadratic`: convex quadratic objectives; a non-convex one is refused by the protocol before the backend runs. `:duals`: every `:optimal` answer of a problem without strengths and `:lex` has duals, as doubles. No `:exact`. No `:certificate`: the answers carry the data of a certificate (below), but in doubles, and the exact `check-certificate` is not expected to accept it; acceptance is the judgement for this backend. No `:integer`, no `:core` (the protocol's default core method), no `:nonconvex`.
- **Strengths, squared levels, `:lex` and sessions** are not declared. They work through the protocol's stages and its re-solving session, in doubles: each stage is held on the values the stage before returned, so the error of a stage is carried into the next (the hold rule for float backends is still [optimize-protocol#5](https://github.com/egao1980/optimize-protocol/issues/5)). The backend's own tests say how close such answers are to the exact QP backend's. Sessions on OSQP's warm starts and in-place updates (`:sessions`) are not in 0.1.0.
- **`accuracy`** is a positive real that, as a rational, is at most `1/1000` (so `1/1000` and `1d-4` are taken and the double `1d-3`, which lies just above, is not); anything else is a `type-error` from `make-instance`. It is the accuracy the backend aims for and, when OSQP delivers it, states (below).
- **`settings`** is a plist of `cl-stack-osqp` settings laid over the backend's own choices, for a caller who knows OSQP (`:max-iter`, `:rho`, `:time-limit` …). An unknown name is the binding's `osqp-argument-error`, when a solve first uses it.
- **Loading never changes `*optimize-backend*`.** The caller names the backend.
- **The native library** is the binding's business: missing, `(asdf:load-system "optimize-backend-osqp")` fails with `asdf-native:native-library-not-found`. The backend adds no fall-back.
- **OSQP handles** live only inside `backend-solve`: each is closed on every exit, a non-local exit from a handler included. The backend object holds its accuracy, its settings and the last statistics, nothing native. OSQP prints nothing unless `:verbose` is among the settings.
- `solution-exact-p` is false on every answer, `:budget` included.

#### From the problem to OSQP and back

OSQP minimises `½ xᵀ P x + qᵀ x` subject to `l <= A x <= u`. From `problem-rows` and `problem-objective-terms`:

- **Columns**: the variables in declaration order.
- **Rows**: the constraint rows that have terms, in order (`<=` is `(-inf, rhs]`, `>=` is `[rhs, +inf)`, `=` is `[rhs, rhs]`), then one row `l <= x <= u` per variable that has a bound. A problem may have no rows.
- **Objective**: `P` is the upper triangle of the Hessian (`H_xx = 2 q_xx`, `H_xy = q_xy` in the protocol's normal form), `q` the linear coefficients. `:maximize` is given to OSQP negated, and the multipliers are turned back. No objective: `P = 0`, `q = 0`. The constant is the protocol's (`make-solution` computes the objective from the values).
- **Numbers** go to OSQP as the nearest doubles. A bound of `10^30` or more is no bound to OSQP. OSQP's own scaling stays on.

Answered **without OSQP** (0 iterations, statistics status `:unsolved`), checked in this order, as `optimize-backend-highs` does:

1. A constraint row with no terms that is false: `:infeasible`, one multiplier (`1` on `<=`, `-1` on `>=`, on `=` the sign opposite to its right-hand side).
2. A variable with `lower > upper`: `:infeasible`, `((:lower x) . -1)` and `((:upper x) . 1)`.
3. No variables: `:optimal`, no values, no duals.

These three are exact arithmetic over the problem; they state accuracy as any answer of this backend does and are still not marked exact.

Back, per OSQP status:

- **`:solved`** is `:optimal`. Values: OSQP's `x`, each double as `(rational x)`. Duals: OSQP's multipliers `y` in the protocol's sense and sign (the rate of change of the optimal objective, in the problem's own sense, per unit of right-hand side: for a minimised objective the dual of a row is `-y`). The multiplier of a variable's bound row goes to `(:lower x)` when the lower bound is the active side by its sign and to `(:upper x)` otherwise. Exact zeros are dropped; nothing is rounded.
- **`:primal-infeasible`** is `:infeasible`. Multipliers: OSQP's certificate, divided by its largest absolute entry, as rationals: a positive entry belongs to the upper side of its row and a negative one to the lower side, which is the protocol's sign rule; entries of bound rows go to `(:upper x)` or `(:lower x)` by sign.
- **`:dual-infeasible`** says the objective has a direction of unbounded descent, not that the problem is feasible. The backend then solves the same rows with a zero objective: when that is `:solved` the answer is `:unbounded`, with that point as `:values` and OSQP's certificate (divided by its largest absolute entry) as `:ray`; when it is `:primal-infeasible` the answer is `:infeasible` with that run's certificate. The iterations of both runs count.
- **The `-inaccurate` statuses, `:max-iter-reached` and `:time-limit-reached`** (outside a budget, below) mean OSQP stopped before its tolerances were met. The backend signals `osqp-not-converged`, an `optimize-error` with the OSQP status and the statistics, inside two restarts: `continue` runs OSQP on from where it stopped, with the same limits again; `accept-answer` takes OSQP's verdict as it stands: the last iterate as `:optimal`, or the inaccurate certificate as `:infeasible` or as the ray of the `:unbounded` resolution, with the coarser accuracy the measurements give (below). Unhandled it is an error: the backend never returns an unconverged answer on its own.
- Any other outcome (`:non-convex`, a `cl-stack-osqp:osqp-error`) passes through as the binding's condition: not caught, not turned into a status.
- Every answer goes through `(make-solution problem status … :exact-p nil :accuracy a)`.

#### Accuracy

The stated accuracy is relative to `max(1, |number|)`, as the protocol defines it, and it is a statement about what OSQP measured, not a proof: OSQP is a first-order method and reports residuals, not a distance to the optimum.

- **The backend's own settings**, before the caller's `settings`: polishing on, and tolerances (`:eps-abs`, `:eps-rel`, `:eps-prim-inf`, `:eps-dual-inf`), an iteration limit and a termination check chosen from the backend's accuracy so that a `:solved` answer of a well-scaled problem is within the accuracy. Which values is the backend's choice; they are in its documentation.
- **`:optimal` from `:solved`**: the accuracy stated is the backend's accuracy when OSQP's measurements support it, and otherwise the larger number they support. The rule that decides, over `cl-stack-osqp`'s `info` (`:status-polish`, `:prim-res`, `:dual-res`, `:duality-gap`, `:rel-kkt-error`), is fixed in the tests: on every generated problem of the suite the error of each value, measured against the exact QP backend where the optimum is unique, and of the objective everywhere, is within the accuracy the answer states.
- **`accept-answer`**: the accuracy stated is the larger of the backend's accuracy and what the same measurements give for the unconverged point; it may be coarser than `1/1000`, which a caller's `(:accuracy-limit L)` then refuses.
- **`:infeasible` and `:unbounded`**: the accuracy stated is the infeasibility tolerance OSQP was given (`:eps-prim-inf`, `:eps-dual-inf`), the larger of the two for an `:unbounded` answer.
- **`:budget`**: the backend's accuracy.
- The statistics carry the measurements themselves, so a caller's criteria can use them as facts.

#### Budget

A step is one ADMM iteration, plus one closing step. A solve whose OSQP runs make N iterations in all takes **N + 1 steps**; an answer without OSQP takes 1. N depends on the problem, the accuracy and the settings, not on the budget: OSQP is deterministic, and after `store-value` the backend starts the solve again from the model with the larger allowance.

- The allowance A is the `budget` plus every number given to `store-value`. With no budget OSQP's own limit (`:max-iter`) is the only one, and reaching it is `osqp-not-converged`, not a budget.
- The solve answers when `A >= N + 1`. Otherwise the backend calls `(signal-budget-exceeded budget)`; `(store-value n)` adds n and the solve starts again; unhandled, the answer is a `:budget` solution. With `A = 0` OSQP is not run.

#### Statistics

`(osqp-backend-statistics b)` is NIL before the first solve on B, then a plist for the last one with at least: `:iterations` (all runs), `:runs`, `:status` and `:polish` (OSQP's keywords of the last run; `:unsolved` and `:not-performed` with 0 iterations when OSQP was not run), `:prim-res`, `:dual-res`, `:duality-gap`, `:rel-kkt-error` (doubles of the last run, NIL when OSQP was not run) and `:accuracy` (what the answer states). The same problem gives the same statistics on every solve, timings apart.

#### Conformance and tests

- `(run-conformance backend)` on `(make-instance 'osqp-backend)` runs the **accepted suite** of optimize-protocol 0.4.0, the default for a backend without `:exact`, and passes it unmodified: the status is the reference backend's on every problem, and every `:optimal` answer is accepted by the default criteria with an accuracy no coarser than `1/1000` and an objective interval that holds the reference optimum.
- The exact suite is not claimed and not run as a pass/fail test.
- `optimize-backend-osqp/tests` (Rove), beside the accepted suite: capabilities, accuracy and settings arguments, statistics, loading leaves `*optimize-backend*` alone, `:integer` and a non-convex objective refused by the protocol; fixed linear and quadratic problems with values, objective and duals (rows and bounds) within the stated accuracy of hand-computed answers; `judge` accepts them and refuses one against a stricter purpose; infeasible problems whose multipliers are a Farkas certificate within tolerance by arithmetic; unbounded problems with a feasible point and a ray; a problem that is both dual infeasible and infeasible; the three answers without OSQP; `osqp-not-converged` from a small iteration limit with both restarts; the budget law; generated convex problems against `optimize-backend-qp` (a test dependency) in status and within the stated accuracy in objective and, where the optimum is unique, values; least-squares layouts (N panels sharing a width with squared weak wishes, through the protocol's stages) against `optimize-backend-qp` at sizes the exact backend solves in under a second, within a tolerance the tests state, and beyond its reach with the required rows checked; a re-solving session on such a layout; linear problems against `optimize-backend-simplex` in status and objective.

**Measured while writing the tests** (2026-12-24; a throwaway prototype in a live image, never committed; SBCL 2.6.11, Windows x86-64, OSQP 1.0.0). The contract above stands; these are the facts the tests rest on.

- The tests are 621 cases; the accepted suite is 164. A prototype passes both with these settings from the accuracy `a`: polishing on, `:eps-abs` and `:eps-rel` `a/100`, `:eps-prim-inf` and `:eps-dual-inf` `a`, `:max-iter 100000`, `:check-termination 25`, `:adaptive-rho :kkt-error`; and this rule: a `:solved` answer states `a`, an accepted unconverged one the larger of `a` and 100 times the largest of `|prim-res|`, `|dual-res|` and `|duality-gap|`.
- **OSQP's default step-size adaptation (`:adaptive-rho :iterations`) does not converge on some small linear problems**: the generated 4 x 5 problem of seed 20 has a primal residual of 2.7 after 100000 iterations, and seed 51 of the accepted suite's own 3 x 4 family needs more than 20000. With `:kkt-error` every generated problem of the tests is solved within the limit.
- **Tolerances equal to the accuracy are not enough.** With `:eps-abs` and `:eps-rel` at `a` an answer OSQP could not polish was up to three times `a` from the exact objective. Polishing does not succeed on about one generated problem in eight (26 of 210: degenerate, without an objective, or without rows), so the rule cannot rest on the polish status. At `a/100` every `:solved` answer of the tests is within `a`, polished or not; a polished one is within `1e-14`.
- **A run stopped at its iteration limit can report `:solved-inaccurate`**, not only `:max-iter-reached`. Under a budget, any unconverged status with the allowance used up is the budget.
- **Signs, as measured**: the dual of a row is `-y` under `:minimize` and with no objective, `y` under `:maximize`; OSQP's primal certificate has the protocol's sign as it is; its dual certificate is a direction of improvement in the problem's own sense, for both senses.
- **An answer made by the protocol's stages states no accuracy** (`solution-accuracy` is NIL, whatever the backend stated for each stage), and each stage is held on the doubles of the one before, so a later stage can be infeasible by the error of an earlier one: on 2 of 60 generated problems with strengths (seeds 15 and 31 with the settings above; which seeds depends on the settings) OSQP then stops short of its tolerances (`osqp-not-converged`). So the tests state their own tolerances for staged answers (`1/100000` for layouts, `1/10000` for generated problems) and, for the generated ones, take the answer with `accept-answer`. Both are [optimize-protocol#5](https://github.com/egao1980/optimize-protocol/issues/5).
- **Layouts**: the exact QP backend takes 0.1 s at 60 panels, 1 s at 100 and 3.2 s at 130; the tests compare with it up to 60 and go to 600 against the optimum worked out without a solver. The prototype answers 1000 panels in 0.1 s, within `1e-10` of that optimum.
- **Not observable through the public interface, so not tested**: that every OSQP handle is closed on every exit, and that OSQP prints nothing.

#### Where 0.1.0 departs from the sketch and the OP5b row

| Sketch or slice table | 0.1.0 | Why, and the follow-up |
|---|---|---|
| "sessions through OSQP's updates" | sessions through the protocol's re-solving session; `:sessions` not declared | a native session must itself declare `:strengths` and `:lex`, and so needs the float hold rule of [optimize-protocol#5](https://github.com/egao1980/optimize-protocol/issues/5); `cl-stack-osqp` already has `warm-start`, `update-vectors` and `update-matrices` for it |
| OP2's note: "declare `:quadratic`, then `:sessions`, `:strengths` and `:lex` of its own" | `:quadratic` only | as above |
| `check-certificate` "within a tolerance the caller sets" | no tolerance anywhere; a stated accuracy and the 0.4.0 acceptance checker | the owner's decision of 2026-12-24 |
| "its KKT duals fit the certificate as it is" | duals and the certificate's data are returned in doubles; `:certificate` is not declared | the exact checker refuses doubles; duals have no facts in 0.4.0, so they are not judged either |
| exact repair | absent | as for HiGHS; an exact finish from OSQP's active set needs the exact linear algebra of [cl-stack#1127](https://github.com/egao1980/cl-stack/issues/1127) |
| "loading a native backend registers it" | loading does nothing to `*optimize-backend*` | [optimize-protocol#7](https://github.com/egao1980/optimize-protocol/issues/7) |

### OP5b as built (2026-12-25)

- **Published:** `cl-stack-osqp` 1.0.0.0 ([cl-stack-osqp#1](https://github.com/egao1980/cl-stack-osqp/pull/1); source package plus overlays for linux-amd64, linux-arm64, darwin-arm64, darwin-amd64 and windows-amd64, built by its publish workflow) and `optimize-backend-osqp` 0.1.0 ([optimize-backend-osqp#1](https://github.com/egao1980/optimize-backend-osqp/pull/1)), both on GHCR. Each was a team-solve run: contract and failing tests first, then the implementation.
- **The library:** OSQP 1.0.0 (Apache-2.0) with QDLDL 0.1.8 (Apache-2.0) and its bundled AMD (BSD-3-Clause), from the upstream release archives pinned by SHA-256 in the build scripts; 64-bit integers, doubles, the built-in linear algebra, no interrupt handler, no code generation. Details and hashes in the binding's NOTICE.
- **Tests** (SBCL 2.6.11, Windows x86-64, `cl-repo test` in a fresh process): binding 481; backend 621 of its own and the unmodified accepted conformance suite of optimize-protocol 0.4.0, 164 of 164. The exact suite is not claimed.
- **No CI test leg ran**: the test workflows were disabled by the owner. The Linux and macOS overlays were built by the publish workflow and never loaded or tested; CCL, ECL and ABCL were never run.
- **Design chosen (binding):** plain functions over one funnel and one settings table; the solver's own structures are the only truth (nothing cached in Lisp); `update-settings` is all-or-nothing through a snapshot. The binding allocates OSQP's structures itself, because the library exports only its 20 `OSQP_API` functions.
- **Design chosen (backend):** the HiGHS backend's pipeline (problem, model, one or two OSQP runs, answer) with each run read into plain data before its handle closes, and one small table from OSQP status to answer.
- **Settings from the accuracy `a`:** polishing on, `:eps-abs` and `:eps-rel` at `a/100`, `:eps-prim-inf` and `:eps-dual-inf` at `a`, `:max-iter 100000`, `:check-termination 25`, `:adaptive-rho :kkt-error`, `:polish-refine-iter 10`. OSQP's default adaptive-rho rule did not converge on some small generated linear problems.
- **Accuracy stated:** `max(a, 100 · max(eps-abs, eps-rel))` for a `:solved` answer, which is `a` under the backend's own settings; the larger of that and 100 times the largest of OSQP's residuals and gap for an answer taken with `accept-answer`. It is a measurement, not a proof.
- **Where the build departs from or adds to the contract:**
  - `continue` after an `-infeasible-inaccurate` status gives OSQP one more limit of iterations than the stretch before, not the same limit again: OSQP keeps no iterate in those statuses and starts from zero, so the same limit would never end.
  - An unexported `osqp-undecided` (an `optimize-error`) for an OSQP status that is no answer, an infinity or NaN among an answer's numbers, or a certificate of zeros. No test problem reached it.
  - "OSQP prints nothing unless `:verbose`" does not hold for OSQP's polishing notice and its `ERROR in …` lines, which go to the C standard output ([cl-stack-osqp#2](https://github.com/egao1980/cl-stack-osqp/issues/2)).
  - Staged answers (strengths, `:lex`) state no accuracy, because the protocol's staged solution drops it ([optimize-protocol#15](https://github.com/egao1980/optimize-protocol/issues/15)), and on a few generated problems a later stage does not converge on the doubles held from the stage before ([optimize-protocol#5](https://github.com/egao1980/optimize-protocol/issues/5)): the caller then chooses `accept-answer`.
- **Measured** (one run each, same machine): least-squares layout through the protocol's stages, exact QP backend against OSQP: 100 panels 741 ms and 1.9 ms, 200 panels 14.4 s and 4.5 ms, values equal to about `1e-11` relative; OSQP alone at 1000 panels 133 ms. Generated linear problem with 40 variables and 60 rows: simplex 1280 ms, HiGHS 3.3 ms, OSQP 70 ms (13625 iterations): for linear problems HiGHS is the native backend to use.
- **Demo:** `cl-stack-demos/harness/optimize/osqp`, run on the published versions: a small QP with statistics; `judge` accepting the answer, refusing it for a stricter purpose, and `accept` with `use-backend` onto the exact QP backend; the layout and linear timings; infeasible, unbounded and `osqp-not-converged` with both restarts.
- **Found, filed:** cl-stack-osqp#2 and optimize-protocol#15 above; the default criteria accept an unconverged answer whose stated accuracy is very coarse ([optimize-protocol#16](https://github.com/egao1980/optimize-protocol/issues/16)).
---

## Heuristic optimization

Decided (user, 2026-12-24): optimization based on heuristics is part of the design, here and in [constraint-logic](constraint-logic.md). What follows was this brief's proposal for how. The protocol part and the first backend are built ([OP8 as built](#as-built-op8-2026-12-25)); the notes in brackets say where they settled something differently.

Exact methods prove their answer and take only what they can prove: linear, convex quadratic, integer by search. Heuristics take the rest and give a good answer without proof:
- an objective that is a Lisp function, not a formula (a black box);
- non-linear and non-convex problems;
- combinatorial problems too large to search exactly;
- any problem with a deadline, where the best answer so far is wanted (an interactive layout, an agent's turn).

**In the protocol** (a minor, OP8). [The OP8 contract](#op8-contract-optimize-protocol-070-optimize-backend-local-search-010) settles this list for 0.7.0; where a bullet says more than the contract, the rest is a later minor, and the notes in brackets say which.
- **An honest status.** `:feasible` joins `:optimal`: a solution that satisfies the constraints and is the best found, not proven best. `(solution-proven-p s)`; `(solution-bound s)` is the best proven bound when a backend has one, and `(solution-gap s)` the distance to it. (The status, the bound and the gap entered with OP3, in 0.5.0: see [the OP3 contract](#op3-contract-optimize-protocol-050-optimize-backend-simplex-020). `solution-proven-p` came with 0.7.0, and `solution-with-bound`, which gives an unproven answer the caller's bound.)
- **Anytime.** Every heuristic backend keeps an incumbent. `:budget` or `:timeout` running out returns it as `:feasible`, not as a failure. `:on-improve` is called with each better incumbent. (0.7.0: the search is an object, a run, made by `make-run` and continued by `advance`, which also says why it stopped; `solve` with these keys is one advance. An observer stops a run through the restart `stop-run`, a test through `:until`.)
- **Reproducible.** `:seed` fixes every random choice; the same seed and budget give the same answer. Tests depend on it. (0.7.0: one generator in the protocol, SplitMix64, with its numbers pinned.)
- **Starts.** `:hint` takes a solution (from an earlier run, an exact backend's relaxation, the last frame's layout). (0.7.0: or values for some of the variables; it need not be feasible. A backend without `:anytime` accepts a hint and does not use it.)
- **More problems as data.** Behind capabilities, refused by backends that lack them: `:black-box` (an objective or constraint given as `(:function f variables)`), `:nonlinear` (non-linear expressions as forms), `:permutation` and `:subset` variable kinds for ordering and selection problems. (0.7.0: black-box objectives only. Black-box constraints, `:nonlinear`, `:permutation` and `:subset` are later minors.)
- **Moves.** A local-search backend needs neighbours of a solution. Defaults exist per variable kind (step a real, flip a Boolean, swap two positions); a problem may name its own moves through a generic function. (0.7.0: moves are data, `(:set …)`, `(:step …)`, `(:swap …)`; the sources `:flip`, `:step`, `:swap`, `:nudge`; an application's own source is a function or an object with a `propose-move` method, given to the run with `:moves`, not stored in the problem.)
- **Checked all the same.** A heuristic answer has no optimality certificate, but its feasibility is checked exactly by `check-certificate` against the problem. Infeasible answers are never returned as solutions; a run that found none says so and returns the least-violating point with its violations. (0.7.0: the protocol checks each incumbent before it becomes an answer, unless a float backend reports it as inexact; the answer then says so. A run that found none answers `:budget`, and `run-nearest` gives the point it got to and the ids of the rows that point breaks.)
- **Good enough.** (0.7.0) The acceptance criteria are the test that stops a run: `acceptance-test`, `advance-until-accepted`, and `*bounded-criteria*` for a purpose that needs a bound. The default criteria accept the first feasible answer. (0.7.1: a proven `:optimal` answer passes `*bounded-criteria*` without a bound.)

**Backends**, pure Lisp first:

| Backend | Methods | For |
|---------|---------|-----|
| `optimize-backend-local-search` | hill climbing with restarts, simulated annealing, late acceptance. **Built:** 0.1.0. Tabu search is not in it ([#1](https://github.com/egao1980/optimize-backend-local-search/issues/1)) | combinatorial and mixed problems, black boxes |
| `optimize-backend-evolutionary` | genetic algorithm, differential evolution; CMA-ES later. Not built: [cl-stack#1193](https://github.com/egao1980/cl-stack/issues/1193) | continuous black boxes, non-convex problems |
| `optimize-backend-direct` | Nelder–Mead and pattern search. Not built | small continuous problems with no derivatives |
| NLopt, Ipopt (native, OP5e and OP5f) | many derivative-free and gradient methods | the same classes at size |

**Heuristics inside the exact backends.** Branch and bound as built in OP3 (`optimize-backend-simplex` 0.2.0) searches depth first until it has a first incumbent and best bound first after that; it has no rounding and no diving heuristic. Those would be options of that backend, as the simplex pivoting rule is a heuristic choice that does not change the answer: options, not statuses. Since 0.7.0 a caller can pass the answer of a heuristic run to an exact backend as `:hint`, but the one-shot run of 0.7.0 does not use it; a backend that does is a later slice (portfolios).

**Portfolios.** `(solve p :backend (portfolio :first heuristic :then exact))` runs a heuristic for an incumbent and hands it to an exact backend as a hint and a cut-off; the answer is `:optimal` if the exact backend finishes within the budget and `:feasible` with a gap if not. A relaxation solved exactly gives the bound for a heuristic's gap. This is how the two families are meant to be used together. (Not built: [optimize-protocol#25](https://github.com/egao1980/optimize-protocol/issues/25), item 4. With 0.7.0 the caller does the second half by hand: solve the relaxation on an exact backend and give its objective to the run as `:bound`.)

---

## Short form: `with-solution` (0.9.0)

**Built (2026-12-26)**, [optimize-protocol#32](https://github.com/egao1980/optimize-protocol/issues/32).

```lisp
(with-solution (((x :lower 0) (y :lower 0) (z :lower 0)) total)
    (:constraints '((<= (+ (* 2 x) y) 8)
                    (<= (+ y z) 7))
     :objective '(:maximize (+ x (* 4 y) (* 3 z))))
  (list x y z total))   ; => (1/2 7 0 57/2)
```

- `(with-solution (variables [objective-value [solution]]) (&key constraints objective backend) body…)`. Names are bound as given; bounds and kinds are evaluated, and the keys are ordinary arguments of `make-problem` and `solve`, so there is no second grammar.
- A variable without `:lower` is free, as in `make-problem`.
- `:optimal` and `:feasible` answers are bound. Any other status signals `optimize-no-values` (`optimize-no-values-solution`), with the restart `use-value`: another problem. `solve` still returns statuses as values.
- The other keys (levels, violation, budget, seed and so on) stay with `make-problem` and `solve`.

<a id="solve-range"></a>
## How an answer moves: `solve-range` (0.13.0)

**Built (2026-12-27)**, [optimize-protocol#40](https://github.com/egao1980/optimize-protocol/issues/40). First backend: optimize-backend-cassowary 0.2.0. First user: ui-layout 0.4.0, where the right-hand side is the width of a window.

```lisp
(solve-range problem id &key backend budget)
;; => the solution of SOLVE, and NIL or
;;    (:low L :high H :slopes ((VARIABLE . SLOPE) ...))
```

- ID names a constraint. With T added to its right-hand side, L < T < H, the same backend gives each variable its value plus T times its slope. This also holds where several answers are optimal: it is the answer this backend would give, not only one that is as good.
- Both ends are excluded. NIL for an end means there is none.
- NIL for the range means "not known": the backend has no ranges, the answer is not `:optimal`, the problem was solved by stages, or the problem sits exactly where the way to the answer changes.
- An ID the problem does not have is an `optimize-syntax-error`.
- **Backends.** `backend-solve-range` has a default method that knows no range, so every backend works as before. One with its own method declares the capability `:ranges`; the conformance suite solves its problems again inside every range it gives. A subclass that changes `backend-solve` must change this method too.
- **On Cassowary.** Each row of the tableau carries how its constant moves with the right-hand side asked about, and every comparison of constants narrows the range in which the same pivots are made.

## A budget for the core of a session (0.14.0)

**Built (2027-01-01)**, [optimize-protocol#42](https://github.com/egao1980/optimize-protocol/issues/42). First user: the `optimize` experts of demiurge 0.21.0 (demiurge#96).

`session-infeasible-core` and `optimize-protocol/logic:explain-core` take `:budget`, with the meaning it has in `infeasible-core` since 0.8.0: it goes to each solve of the search, a row stays unless the rest was proven infeasible within it, and NIL also means "not proven infeasible". With integer variables a restriction without its bound rows may have no end of search, so a caller that solves a session under a budget gives the core one too.

## With the rest of the logic family

- **Rules with constraints inside** are their own protocol on top of this one and logic-protocol: [constraint-logic](constraint-logic.md) (decided 2026-12-24). It needs projection and entailment from here (OP7).

- **Datalog builds the problem** (`optimize-protocol/logic`, OP4). Rules derive `(variable …)`, `(constraint …)` and `(objective-term …)` facts from the application's facts: which panels are visible, which mode is on, which parts are composed. When facts change, the delta of derived constraints is applied to a session as add and remove. So "when the sidebar is hidden the editor takes its space" is a rule, not code that rebuilds a constraint list.
- **SAT chooses, this solves.** A problem with alternatives (the toolbar goes on one row if it fits, else two) is a choice over Booleans with a numeric problem inside. OP3's bridge covers the 0–1 case in both directions. The general combination is branch and bound (OP3), or SAT proposing a choice and a session checking it, with the infeasible core returned to SAT as a learned clause. The second is a later slice, built when a consumer needs it.
- **policy-protocol** is unchanged. A numeric answer may be a context fact for a policy, as a decision's probability is.

---

## Slices

| Slice | Delivers | Needs |
|-------|----------|-------|
| **OP0** | `optimize-protocol` 0.1.0: the problem model, `solve`, statuses, duals, `infeasible-core`, certificates and `check-certificate`, conditions, the reference backend in tests. `optimize-backend-simplex` 0.1.0: exact LP. Demo | — |
| **OP1** | protocol 0.2.0: strengths and levels, `:lex` objectives, sessions with `update` deltas and edit variables; strengths, `:lex` and sessions on every `:linear` backend through the protocol. `optimize-backend-cassowary` 0.1.0. Demo: a layout session with a scripted sequence of window sizes and a dragged divider | OP0 |
| **OP2** | protocol 0.3.0: quadratic objectives, `:violation :squared`. `optimize-backend-qp` 0.1.0 | OP0 |
| **Acceptance** | protocol 0.4.0 ([optimize-protocol#6](https://github.com/egao1980/optimize-protocol/issues/6)): the accuracy of a solution, `optimize-protocol/acceptance` (interval facts, criteria as Datalog rules and a Boolean goal, `judge`, `accept`), the accepted conformance suite for inexact backends. **Built (2026-12-24)** | OP2; logic-protocol |
| **OP3** | `:integer` and `:boolean` variables by branch and bound; `optimize-protocol/sat`. **Built (2026-12-25):** protocol 0.5.0 (the kinds, the status `:feasible`, `solution-bound` and `solution-gap`, the `(:feasible …)` certificate and `:not-integral`, stages and sessions with integer variables, acceptance facts for integrality, bound and gaps, staged accuracy and coarseness relative to an estimate, the bridge both ways) and `optimize-backend-simplex` 0.2.0 (branch and bound over exact relaxations, node and time limits). Demo sections 16 to 21. Not in it: MIP on HiGHS ([optimize-backend-highs#4](https://github.com/egao1980/optimize-backend-highs/issues/4)), integer variables with quadratic objectives | OP0; sat-protocol |
| **OP4** | `logic-protocol/optimize`: problems from facts, deltas into sessions, `explain` through a core. **Built (2026-12-25):** `logic-protocol` 0.9.0; demo `harness/optimize/facts`. Not in it: the objective as facts ([cl-stack#1131](https://github.com/egao1980/cl-stack/issues/1131)), bounds as facts, names of other than two constants | OP1; logic-protocol |
| **OP5a** | `cl-stack-highs` (binding, native overlays) and `optimize-backend-highs`: linear problems first, then integer and quadratic as OP3 and OP2 add them to the protocol; exact repair. **Built (2026-12-24):** `cl-stack-highs` 1.16.1.0 and `optimize-backend-highs` 0.1.0, linear problems, demo `harness/optimize/highs`. Not in it: integer and quadratic problems, exact repair | OP0 |
| **OP5b** | `cl-stack-osqp` and `optimize-backend-osqp`; sessions through OSQP's updates | OP2; OP1 for sessions |
| **OP5c–OP5f** | Clarabel (`:conic`), SCIP, Ipopt and NLopt (`:nonlinear`), each with its binding | the protocol minor that adds the capability; a consumer |
| **OP7** | protocol minor: `project` (eliminate variables), `entails-p`, `implied-bounds`, on the simplex backend. What [constraint-logic](constraint-logic.md) needs. **Built (2026-12-25):** protocol 0.6.0 (the three operations for every `:linear` `:exact` backend through default methods, evidence and `check-entailment`, the canonical form of a projection, `problem-region`, the capabilities `:bounds` and `:project`) and `optimize-backend-simplex` 0.3.0 (own bounds and entailment). Demo sections 22 to 27 and facts section 9. Not in it: an accepted variant for inexact backends, integer-exact answers, strict inequalities, a session form | OP0 |
| **OP8** | protocol minor for [heuristic optimization](#heuristic-optimization): the `:feasible` status, bound and gap, anytime runs, `:seed`, `:on-improve`, black-box objectives, moves. `optimize-backend-local-search` 0.1.0. Then `optimize-backend-evolutionary`, `optimize-backend-direct`, portfolios, non-linear forms. Already there since OP3 (0.5.0): `:feasible`, `solution-bound`, `solution-gap`, the `(:feasible …)` certificate and the `(:answered)` rule for `:feasible`; OP8 adds the rest. **Contract ([OP8](#op8-contract-optimize-protocol-070-optimize-backend-local-search-010)):** protocol 0.7.0: runs as objects on every backend (`make-run`, `advance`, reasons, `:until`, `stop-run`, `:timeout`), `solve` as one advance, `solution-proven-p`, black-box objectives with one evaluator, the seeded generator, moves and their sources, `:hint` and `:bound`, `*bounded-criteria*` and `advance-until-accepted`, the heuristic conformance suite. **Built (2026-12-25):** protocol 0.7.0 (the contract's list, and `optimize-refuted-bound` for a bound that an exact incumbent disproves), protocol 0.7.1 (a proven answer passes `*bounded-criteria*`; `solution-with-bound` refuses a refuted bound) and `optimize-backend-local-search` 0.1.0 (hill climbing with restarts, simulated annealing, late acceptance, in exact rationals). Demo `harness/optimize/heuristic`. Not in it: black-box constraints, `:nonlinear`, `:permutation` and `:subset`, portfolios ([optimize-protocol#25](https://github.com/egao1980/optimize-protocol/issues/25)); tabu search ([optimize-backend-local-search#1](https://github.com/egao1980/optimize-backend-local-search/issues/1)); the evolutionary backend ([cl-stack#1193](https://github.com/egao1980/cl-stack/issues/1193)) and the direct one | OP0; OP3 for combinatorial variable kinds |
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

`cl-stack-demos/harness/optimize/`: OP0 a small planning problem with its certificate and an infeasible variant with its core; OP1 a layout session: window sizes in sequence and a dragged divider, each update printing the delta, an impossible width with its core, and measured times. OP8 has its own project, [`harness/optimize/heuristic`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/optimize/heuristic): a black-box objective, a run watched, stopped by criteria and resumed, seeds, an answer judged against an exact bound, the three strategies.

---

## Non-goals

- An exact non-linear or non-convex solver of our own, automatic differentiation. Heuristic backends (OP8) and the native ones (OP5e, OP5f) take such problems without proof.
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
