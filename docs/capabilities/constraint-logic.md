# constraint-logic: rules with linear constraints (Track L, CL0–CL3)

**Decided (user, 2026-12-24):** linear constraints inside rule bodies (constraint Datalog) are added "as an extension protocol that builds on top of logic and optimization".
**Builds on:** [logic-protocol](logic.md) (terms, rules, facts, `update`, `explain`) · [optimize-protocol](optimize.md) (linear expressions, constraints, exact solving, cores, certificates)
**Status:** brief **draft**, for review. Nothing is built. Everything below the decision line is this brief's proposal. Built with **team-solve**, in its own repositories.

Datalog derives facts about known values. optimize-protocol finds values for unknown numbers. Neither can state a relation that holds for a *range* of numbers and reason with it. This protocol can:

```lisp
;; a panel fits a slot for every width between its minimum and the slot's width
(rule (fits ?panel ?slot ?w) :-
      (min-width ?panel ?lo) (slot-width ?slot ?hi)
      (:where (<= ?lo ?w) (<= ?w ?hi)))

;; two panels fit side by side in a window: there are widths that add up
(rule (side-by-side ?a ?b ?window) :-
      (fits ?a ?s1 ?wa) (fits ?b ?s2 ?wb) (window-width ?window ?total)
      (:where (<= (+ ?wa ?wb 8) ?total)))
```

`?w` is never bound to one number. The derived fact `(fits nav left ?w)` carries the constraint `200 <= ?w <= 320` with it.

| System | Repo | Role | Slice |
|--------|------|------|-------|
| `constraint-logic-protocol` (nick `stack-clp`) | new `egao1980/constraint-logic-protocol` | Rules with `:where` constraint literals; constrained facts (a fact pattern plus a constraint set); queries whose answers are constraint sets; `explain`; conditions. The constraint-store generic functions. No backend inside | **CL0** |
| `constraint-logic-backend-datalog` | new `egao1980/constraint-logic-backend-datalog` | Bottom-up evaluation over constrained facts, on logic-protocol's terms and stratification and on an optimize-protocol backend for the constraint store | **CL0** |
| optimize-protocol minor | [`egao1980/optimize-protocol`](https://github.com/egao1980/optimize-protocol) | What the store needs and OP0 lacks: `project` (eliminate variables), `entails-p`, `implied-bounds` | **OP7** in [optimize.md](optimize.md) |
| incremental evaluation | the backend | `update` with deltas of constrained facts | **CL1** |
| optimisation in queries | the protocol and backend | `(:minimize e)` / `(:maximize e)` over an answer's constraint set; strengths | **CL2** |
| integer and Boolean variables | the backend | Through optimize-protocol's integer support and the SAT bridge | **CL3** |

It is a separate protocol, not a logic-protocol minor: plain Datalog keeps its guarantee that every program terminates, and a program that uses no `:where` literal never loads a solver.

---

## What it is

- **Constraint literals.** `(:where c…)` in a rule body, each `c` a linear constraint in optimize-protocol's form (`<=`, `>=`, `=` over linear expressions) whose variables are the rule's logic variables. Numeric variables may stay unbound.
- **Constrained facts.** A derived fact is a pattern with variables and a constraint set over them: `(fits nav left ?w)` where `200 <= ?w`, `?w <= 320`. A ground fact is the special case with no variables. This is the "generalised tuple" of constraint databases.
- **Evaluation of a rule.** Join the body's facts as Datalog does, conjoin their constraint sets and the rule's own, and ask the store whether the result is satisfiable. If not, nothing is derived. If so, project the constraints onto the head's variables and derive the head with them.
- **Answers.** A query returns constrained facts. `(query '(fits nav left ?w))` answers "for `?w` from 200 to 320". A ground query asks for entailment: `(holds-p '(fits nav left 250))`.
- **Negation and aggregates** stay stratified, as in logic-protocol. Negating a constrained fact gives a disjunction of constraint sets; CL0 supports negation only of ground facts and reports the rest as unsupported.

## Surface sketch

```lisp
(make-program &key rules facts)                      ; rules may hold (:where …)
(assert-fact program fact &key where)                ; a constrained fact
(retract-fact program fact &key where)
(query program pattern &key where) → list of constrained-fact
(holds-p program ground-fact) → boolean
(constrained-fact-pattern f) (constrained-fact-constraints f)   ; data
(fact-bounds f variable) → lower, upper              ; nil for unbounded
(fact-sample f) → a ground instance                  ; one solution, as a witness
(explain program fact) → proof                       ; rules, facts and the constraints each step added
(why-not program fact) → the rule bodies tried and, where constraints failed, the infeasible core
(update program) → delta of constrained facts        ; CL1

;; the constraint store, implemented on an optimize-protocol backend
(store-satisfiable-p store constraints) (store-entails-p store constraints constraint)
(store-project store constraints variables) → constraints
(store-subsumes-p store general specific)

;; conditions
constraint-logic-error, constraint-logic-syntax-error (a non-linear term),
constraint-logic-unsupported (negation of a non-ground fact in CL0),
constraint-logic-budget-exceeded (restart STORE-VALUE; the answer so far is returned)
```

## What it needs from optimize-protocol (OP7)

- **Satisfiability** is `solve` with no objective: there since OP0.
- **Projection:** eliminate variables from a constraint set (Fourier–Motzkin elimination, with redundant rows removed by the solver). New.
- **Entailment:** does a set imply a constraint? One `solve` that maximises the constraint's violation. New as a function; no new algorithm.
- **Implied bounds** of a variable: two solves. New as a function.
- **Exact numbers.** Projection and subsumption compare coefficients exactly, so the store uses an exact backend. This is why the rational simplex is the default there.
- **Cores.** `why-not` returns the infeasible core of the failed conjunction; the ids are the rule and fact each constraint came from.

## Termination

Plain Datalog always terminates. With linear constraints and recursion that is no longer true in general: a recursive rule can derive ever tighter or ever wider constraint sets. **(unverified: stated from the constraint-database literature as I recall it, to be checked against sources before CL0's contract.)**

So the protocol states what it guarantees:
- **Subsumption.** A new constrained fact that an existing one already covers is dropped. This makes many recursive programs terminate.
- **Non-recursive use of constraints always terminates.** A program whose `:where` variables do not flow through a recursive cycle is checked statically and needs no budget.
- **Otherwise a budget.** Evaluation of a recursive constrained stratum runs under a step budget; running out signals `constraint-logic-budget-exceeded` and returns what was derived, marked incomplete. No silent approximation.

## Heuristics

Decided (user, 2026-12-24): heuristic optimization is part of this design too. This brief's proposal for where it enters, each with an honest mark on the answer:

- **Optimisation in queries (CL2).** `(:minimize e)` over an answer may run on a heuristic backend of optimize-protocol (a non-linear or black-box objective, or a deadline). The answer then says `:feasible`, not `:optimal`, with the gap when a bound is known. What it stands on is built ([OP8](optimize.md#as-built-op8-2026-12-25): `optimize-protocol` 0.7.1, `optimize-backend-local-search` 0.1.0): a query is a run with a seed and a budget or a timeout, its "good enough" is acceptance criteria, which are rules and facts, and `implied-bounds` on an exact backend gives the `:bound` of a linear objective. A run that finds nothing answers `:budget`, which does not mean that the store is empty. The store's own questions (`store-entails-p`, `store-project`, `fact-bounds`) stay exact: a heuristic backend is refused them by name.
- **Widening, to finish what would not terminate.** For a recursive constrained stratum, in place of stopping at the budget: after a set number of rounds a growing family of constraint sets is replaced by one that covers them all (a bounding box, or the convex hull). Evaluation then terminates. The result is an over-approximation and is marked `:approximate`: everything that holds is in it, some things in it may not hold. Opt-in per program, never silent.
- **Search order.** Which rule and which join come first, which constrained facts to try to subsume first: heuristics that change the time, never the answer. Tunable, with deterministic defaults.
- **Samples.** `fact-sample` returns one solution; a preference (nearest to a given point, most central) is an objective, exact or heuristic.
- **Soft rules (later, if a consumer needs them).** Rules with weights whose total violation is minimised: this is where a heuristic search over which rules to give up belongs. Not in CL0–CL3.

## With the rest

- **OP4 stays.** `logic-protocol/optimize` (rules derive a problem's constraints as facts; the solution may come back as facts between strata) is the simple bridge and covers layout as planned. This protocol is for reasoning *about* ranges: which compositions can fit at all, for which window sizes a layout is feasible, what a part's interface must guarantee.
- **ui-protocol.** Candidate uses, none committed: the composition check ("do these parts' required constraints fit together for every window width in the view class?") as a query; breakpoints derived instead of declared ("the widths at which the sidebar no longer fits").
- **policy-protocol.** Numeric conditions in policies today compare known values. With this, "may spend up to the remaining budget" can be analysed for ranges of values, which [agent-policy](agent-policy.md) lists as needing more than the finite domain.
- **SAT.** Boolean structure over constraint atoms beyond what rules give is SMT and stays out; CL3 covers integer and Boolean variables through optimize-protocol.

## Slices

| Slice | Delivers | Needs |
|-------|----------|-------|
| **OP7** | optimize-protocol minor: `project`, `entails-p`, `implied-bounds`; on the simplex backend. **Built (2026-12-25):** `optimize-protocol` 0.6.0 and `optimize-backend-simplex` 0.3.0. For CL0: `store-entails-p` is `entails-p` (its evidence names the row ids, for `explain`); `store-project` is `project`, whose result is canonical, so two answers are the same exactly when their `problem-form`s are `equal` (subsumption of one by another is `entails-p` per row); `fact-bounds` is `implied-bounds`; give projections a `:budget`. With integer variables all three answer about the relaxation (CL3). See [optimize.md](optimize.md#op7-contract-optimize-protocol-060-optimize-backend-simplex-030) | OP0 |
| **CL0** | `constraint-logic-protocol` 0.1.0 and `constraint-logic-backend-datalog` 0.1.0: `:where`, constrained facts, `query`, `holds-p`, bounds and samples, `explain`, `why-not`, subsumption, the static termination check, the budget. Demo | OP7; logic-protocol |
| **CL1** | incremental `update` with deltas | CL0; optimize sessions (OP1) |
| **CL2** | optimisation in queries, strengths | CL0; OP1 |
| **CL3** | integer and Boolean variables. OP3 is built (2026-12-25: `optimize-protocol` 0.5.0, `optimize-backend-simplex` 0.2.0): `:integer` and `:boolean` variables by branch and bound on the simplex backend, 0-1 problems on the bridge `optimize-protocol/sat`, the status `:feasible` with a bound for a search stopped early; cores of integer problems are irreducible through the default method, at one search per dropped row. See [optimize.md](optimize.md#as-built-op3-2026-12-25). For a store too large to search exactly, a point may come from a heuristic run (OP8, built): `:feasible` or `:budget`, never "no solution" | CL0; OP3 (built) |
| **CL4** | widening with the `:approximate` mark; heuristic backends in optimisation queries | CL2; OP8 (built) |

### Tests (Rove)

- **Agreement with Datalog.** A program with no `:where` gives the facts logic-backend-datalog gives.
- **Agreement with grounding.** On small integer ranges, a constrained program's answers contain exactly the ground instances a grounded plain-Datalog version derives.
- **Samples and bounds.** Every `fact-sample` satisfies `holds-p`; values just outside `fact-bounds` do not.
- **Subsumption.** A covered fact is not derived twice; the recursive examples that should terminate do.
- **Budget.** A program built not to terminate stops with the condition and a partial answer marked incomplete.
- **`why-not`.** The core's constraints are infeasible together and feasible with any one removed.

### Demo

`cl-stack-demos/harness/constraint-logic/`: panels and slots; for which window widths a three-panel layout is feasible, with the explanation of the width at which it stops being so.

## Non-goals

- Non-linear constraints, constraints over strings or sets.
- A general CLP system (Prolog-style search with backtracking). That would sit with `logic-backend-prolog`.
- SMT.
- Replacing OP4's bridge.

## Open questions

1. **The name:** `constraint-logic-protocol`, or `clp-protocol`?
2. **Negation of constrained facts:** needed, or is ground-only enough for the uses in sight?
3. **The first real consumer:** the composition check in ui-protocol, or policy analysis?
4. **Order:** before or after OP1 and the layout slice?
