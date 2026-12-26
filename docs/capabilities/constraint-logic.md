# constraint-logic: rules with linear constraints (Track L, CL0–CL3)

**Decided (user, 2026-12-24):** linear constraints inside rule bodies (constraint Datalog) are added "as an extension protocol that builds on top of logic and optimization".
**Builds on:** [logic-protocol](logic.md) (terms, rules, facts, `update`, `explain`) · [optimize-protocol](optimize.md) (linear expressions, constraints, exact solving, cores, certificates)
**Status:** **CL0 is built and published:** `constraint-logic-protocol` 0.1.1 and `constraint-logic-backend-datalog` 0.1.0, see [As built](#as-built). **CL1 is built and published:** `constraint-logic-protocol` 0.2.0 and `constraint-logic-backend-datalog` 0.2.0, see the [CL1 contract](#cl1-contract-constraint-logic-protocol-020-constraint-logic-backend-datalog-020) and [As built (CL1)](#as-built-cl1). **CL3 is built and published:** `constraint-logic-protocol` 0.3.0 and `constraint-logic-backend-datalog` 0.3.0, see the [CL3 contract](#cl3-contract-constraint-logic-protocol-030-constraint-logic-backend-datalog-030) and [As built (CL3)](#as-built-cl3). **CL2 is built and published**, after CL3: `constraint-logic-protocol` 0.4.0 and `constraint-logic-backend-datalog` 0.4.0, see the [CL2 contract](#cl2-contract-constraint-logic-protocol-040-constraint-logic-backend-datalog-040) and [As built (CL2)](#as-built-cl2). CL4 is not built. Everything below the decision line is this brief's proposal, and the readings in the CL0 contract are the lane's, for review. Built with **team-solve**, in its own repositories.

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
| `constraint-logic-protocol` (nick `stack-clp`) | [`egao1980/constraint-logic-protocol`](https://github.com/egao1980/constraint-logic-protocol) | Rules with `:where` constraint literals; constrained facts (a fact pattern plus a constraint set); queries whose answers are constraint sets; `explain`; conditions. The constraint-store generic functions. No backend inside | **CL0** |
| `constraint-logic-backend-datalog` | [`egao1980/constraint-logic-backend-datalog`](https://github.com/egao1980/constraint-logic-backend-datalog) | Bottom-up evaluation over constrained facts, on logic-protocol's terms and stratification and on an optimize-protocol backend for the constraint store | **CL0** |
| optimize-protocol minor | [`egao1980/optimize-protocol`](https://github.com/egao1980/optimize-protocol) | What the store needs and OP0 lacks: `project` (eliminate variables), `entails-p`, `implied-bounds` | **OP7** in [optimize.md](optimize.md) |
| incremental evaluation | the protocol and backend | `update` with deltas of constrained facts | **CL1** |
| optimisation in queries | the protocol and backend | `(:minimize e)` / `(:maximize e)` over an answer's constraint set; strengths | **CL2** |
| integer and Boolean variables | the protocol and backend | `(:integer x)` and `(:boolean x)` as constraints; store questions over the integer points through optimize-protocol's integer support, 0-1 questions on the SAT bridge when the store is given it | **CL3** |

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

Plain Datalog always terminates. With linear constraints and recursion that is no longer true in general: a recursive rule can derive ever tighter or ever wider constraint sets. **Checked against sources (2026-12-25, lane `clp-cl0-5e8c`); what was confirmed and what was not is in [Termination: what the sources say](#termination-what-the-sources-say).**

So the protocol states what it guarantees:
- **Subsumption.** A new constrained fact that one existing fact already covers is dropped. This makes many recursive programs terminate, not all.
- **Non-recursive use of constraints always terminates.** A program in which no constraint variable flows through a recursive cycle is checked statically and needs no budget.
- **Otherwise a budget.** Evaluation of a recursive constrained component runs under a step budget; running out signals `constraint-logic-budget-exceeded` and returns what was derived, marked incomplete. No silent approximation.
- **And a size limit** (as built, 0.1.1). The step budget bounds the number of facts, not the size of their numbers. A derived fact whose numbers pass `*constraint-logic-size-limit*` stops the evaluation the same way, with the reason `:size`. See [Changes after the seal](#changes-after-the-seal).

### Termination: what the sources say

Read in full text by the lane: Jaffar and Maher, "Constraint Logic Programming: A Survey", J. Logic Programming 1994, section 7 (JM94); Toman, "Memoing Evaluation for Constraint Extensions of Datalog", Constraints 2(3/4), 1997 (T97); Arias and Carro, "A Theoretical Study of (Full) Tabled Constraint Logic Programming", arXiv 2009.14430 (AC20); Li and Mitchell, "Datalog with Constraints: A Foundation for Trust Management Languages", PADL 2003 (LM03); Kaminski, Kostylev, Cuenca Grau, Motik and Horrocks, "The Complexity and Expressive Power of Limit Datalog", J. ACM (K22). Not read (no accessible text): Kanellakis, Kuper and Revesz, "Constraint Query Languages" (the origin of the field), Revesz's papers and book, Srivastava 1993, Maher 1993. Claims that rest on those are marked.

| Statement | Support |
|---|---|
| Bottom-up evaluation with linear arithmetic constraints and recursion need not terminate, also on a finite set of facts | **Confirmed.** JM94 section 7, Example 7.1, on linear real arithmetic. LM03 section 2: eliminating quantifiers does not make the fixpoint terminate. T97 names linear arithmetic as a class that is not constraint-compact. The original wording of Kanellakis, Kuper and Revesz was not read |
| Whether a program terminates cannot be decided in general | **Confirmed for the integers only.** K22: fact entailment is undecidable for positive Datalog over the integers with addition (citing Dantsin, Eiter, Gottlob and Voronkov 2001). LM03 says linear integer constraints express any computable function. **Not confirmed for the rationals**, which is this protocol's domain in CL0: no source read states it. So this brief does not claim undecidability for CL0; it claims only that a terminating check must be a sufficient one |
| Classes that always terminate | **Confirmed:** T97 Theorem 12, for every *constraint-compact* class (every set of constraints over finitely many variables has a finite subset such that each constraint entails one of its members): equality over the constants of the program (plain Datalog), dense order constraints, integer gap-order constraints. AC20 Theorem 3: over a class that is not compact, a query terminates exactly when the constraints it generates are |
| Subsumption by one fact against subsumption by the union of the others | **Confirmed.** JM94 defines subsumption against the set and says that every finitary program then terminates on finite input, and that deciding it is at least NP-hard without independence of negated constraints, which linear inequalities lack. LM03 and T97 test against a single fact. In Example 7.1 the single-fact test runs for ever where the set test stops at once (the lane's working of the example). Srivastava's co-NP-completeness result was seen in an abstract only |
| Widening, to force termination by over-approximation | **Reference confirmed** (Cousot and Halbwachs, POPL 1978, linear relations among program variables); for CL4, not read in full |
| Negation of constrained facts | T97 section 6.2: negation often gives Turing completeness and needs a class closed under complement that stays compact. Nothing read states the complement as a disjunction of constraint sets; that sentence above is elementary and stays as this brief's own |

**What CL0 does with it.** The static check is a sufficient condition that needs no literature: when no relation of a recursive component has an *open* position (one that can hold a constraint variable or a number computed by a constraint), the facts of that component are built from the constants of the program alone, which is the first compact class above, and every other relation is evaluated once over finitely many facts. Dense order constraints through recursion also terminate by T97; recognising that class statically (every constraint that reaches the component must be an order constraint) is left as a later refinement. Everything else runs under the budget, with single-fact subsumption, and the brief says plainly that a program whose new facts are covered only by a union of old ones runs to the budget.

## Heuristics

Decided (user, 2026-12-24): heuristic optimization is part of this design too. This brief's proposal for where it enters, each with an honest mark on the answer:

- **Optimisation in queries (CL2).** `(:minimize e)` over an answer may run on a heuristic backend of optimize-protocol (a non-linear or black-box objective, or a deadline). The answer then says `:feasible`, not `:optimal`, with the gap when a bound is known. What it stands on is built ([OP8](optimize.md#as-built-op8-2026-12-25): `optimize-protocol` 0.7.1, `optimize-backend-local-search` 0.1.0): a query is a run with a seed and a budget or a timeout, its "good enough" is acceptance criteria, which are rules and facts, and `implied-bounds` on an exact backend gives the `:bound` of a linear objective. A run that finds nothing answers `:budget`, which does not mean that the store is empty. The store's own questions (`store-entails-p`, `store-project`, `fact-bounds`) stay exact: a heuristic backend is refused them by name.
- **Widening, to finish what would not terminate.** For a recursive constrained stratum, in place of stopping at the budget: after a set number of rounds a growing family of constraint sets is replaced by one that covers them all (a bounding box, or the convex hull). Evaluation then terminates. The result is an over-approximation and is marked `:approximate`: everything that holds is in it, some things in it may not hold. Opt-in per program, never silent.
- **Search order.** Which rule and which join come first, which constrained facts to try to subsume first: heuristics that change the time, never the answer. Tunable, with deterministic defaults.
- **Samples.** `fact-sample` returns one solution; a preference (nearest to a given point, most central) is an objective, exact or heuristic.
- **Soft rules (later, if a consumer needs them).** Rules with weights whose total violation is minimised: this is where a heuristic search over which rules to give up belongs. Not in CL0–CL3.

## With the rest

- **OP4 stays.** `optimize-protocol/logic` (rules derive a problem's constraints as facts; the solution may come back as facts between strata) is the simple bridge and covers layout as planned. This protocol is for reasoning *about* ranges: which compositions can fit at all, for which window sizes a layout is feasible, what a part's interface must guarantee.
- **ui-protocol.** Candidate uses, none committed: the composition check ("do these parts' required constraints fit together for every window width in the view class?") as a query; breakpoints derived instead of declared ("the widths at which the sidebar no longer fits").
- **policy-protocol.** Numeric conditions in policies today compare known values. With this, "may spend up to the remaining budget" can be analysed for ranges of values, which [agent-policy](agent-policy.md) lists as needing more than the finite domain.
- **SAT.** Boolean structure over constraint atoms beyond what rules give is SMT and stays out; CL3 covers integer and Boolean variables through optimize-protocol.

## CL0 contract: constraint-logic-protocol 0.1.1, constraint-logic-backend-datalog 0.1.0

Queue item [cl-stack#1192](https://github.com/egao1980/cl-stack/issues/1192). Where this section differs from the sketch above, this section decides for 0.1.0. The tests in `constraint-logic-protocol/tests` and `constraint-logic-protocol/conformance` are the specification where this text is silent.

This text was sealed before the build, for 0.1.0 of both systems. Later decisions changed it in places. Each such sentence is corrected where it stands, marked with the version, and listed under [Changes after the seal](#changes-after-the-seal). The current protocol is 0.1.1. What was published and measured is under [As built](#as-built).

**What the owner said** (2026-12-24): asked "can constraints be datalog?", then "3. yes add as an extension protocol that builds on top of logic and optimization"; "use full power of Lisp, datalog, sat etc"; "steer towards recomposable dynamic applications and AI agent interaction"; "we can include optimization based on heuristics too into the design of both protocol"; "On inexact optimization - have logical checker for "good enough"".

**The reading this contract builds on** (the lane's, for the owner's review; only the sentences above are the owner's):

- **Exact.** The store is an exact optimize-protocol backend. There is no tolerance anywhere in this slice.
- **Everything is data.** Rules, constrained facts, proofs, reasons and cores are lists and readers an agent can produce and read; nothing is answered by a printed text alone.
- **The protocol owns what every backend must agree on:** the reading of rules, the canonical form of a constrained fact, when one fact covers another, the static analysis, the store. A backend owns the evaluation.
- **Seams, not features,** for CL1 to CL4: named below under "For the next slices".

### Systems

- `constraint-logic-protocol` 0.1.1, after 0.1.0 (package `constraint-logic-protocol`, nickname `stack-clp`; `src/`). Depends on `logic-protocol` (0.9.0 or later) and `optimize-protocol` (0.6.0 or later) and uses only what they export. No backend of either family is loaded by it. The package uses neither protocol's package: `make-program`, `query`, `explain`, `project` and others exist there too.
- `constraint-logic-protocol/conformance` (package of that name; `tests/conformance/`): `(run-conformance backend) → boolean`, the suite every backend runs on itself. It depends on `logic-backend-datalog` and `optimize-backend-simplex`, which are its oracles.
- `constraint-logic-protocol/tests` (`tests/`): the protocol's own tests, on a stand-in backend where one is needed. Depends on `optimize-backend-simplex`.
- `constraint-logic-backend-datalog` 0.1.0 (its own repository; package of that name). Depends on `constraint-logic-protocol` (0.1.1 or later), `logic-protocol`, `optimize-protocol` and `optimize-backend-simplex`. Loading it sets `*constraint-logic-backend*` to a `datalog-backend` when it is NIL, so `(asdf:load-system "constraint-logic-backend-datalog")` is enough to run a program.

### Terms and rules

Terms are logic-protocol's: an atom is `(relation arg…)`, a constant is a string, a rational (a float is read exactly), a keyword or a symbol, a variable is a symbol that starts with `?`.

```
rule        ::= (rule HEAD :- literal…)
literal     ::= atom | (not atom) | builtin | (:where constraint…)
builtin     ::= (= a b) | (/= a b) | (< a b) | (<= a b) | (> a b) | (>= a b)
constraint  ::= (<= e e) | (>= e e) | (= e e)
e           ::= a linear expression of optimize-protocol over the rule's variables and numbers
```

- A body may have several `(:where …)` literals, anywhere; their constraints are conjoined, in order. `(parse-rule form) → rule`; `rule-form` (as given), `rule-head`, `rule-body` (the literals without the `:where` ones, in order; since 0.1.1 normalised, see the next item), `rule-constraints` (the constraints of all `:where` literals, in order), `rule-variables` (first occurrence over the form).
- **Names** (0.1.1). `not` and the six built-in operators are read by the name of the symbol, in any package, as logic-protocol reads them: `(:not atom)` is a negation and `(:<= a b)` the comparison. In `rule-body` a negation is `(cl:not atom)` and a built-in has its `cl` operator. `(negated-literal-p literal)` says whether a body literal is a negation.
- **`:where` is the name of the constraint literal only** (0.1.0 fix pass): a relation cannot be named `:where`, and `:where` literals with no `:-` before them, as in `(rule H (:where …))`, are `:malformed`.
- **A constraint variable** is a variable that stands for a number that need not be known. A variable of a rule that occurs in no positive body atom but in a constraint is one. A variable bound by a body atom is the constant the fact has there, or the fact's own constraint variable.
- **Safe rules.** Every variable of the head must occur in a positive body atom or in a constraint; every variable of a negated atom or of a built-in must occur in a positive body atom. Otherwise `constraint-logic-syntax-error` with the reason `:unsafe`.
- **Built-ins** are tests on constants, with logic-protocol's meaning: `=` holds for a constant and itself, `/=` for every other pair; `<`, `<=`, `>`, `>=` hold between two rationals by value and between two strings by `string<` and its kin (case-sensitive); no other pair is ordered. (Corrected in 0.1.1: the sealed text said the four comparisons "hold only between two rationals", which is not logic-protocol's meaning.) Numeric relations between constraint variables are written in `:where`.
- **A constraint over something that is not a number** (a variable bound to a symbol or a string) does not hold: the rule derives nothing for that binding. It is not an error.
- **Refused**, as `constraint-logic-unsupported` with a feature: a strict inequality or `/=` inside `:where` (`:strict-inequality`: the store has none, see OP7); `glob` and `prefix` (`:string-builtins`: logic-protocol exports no evaluator for them); aggregates (`:aggregates`); a rule that logic-protocol reads as anything but a normal rule, such as `next`, weak and choice rules (`:rule-kind`); a negated atom or a built-in with a variable that can be a constraint variable (`:constraint-negation`, `:constraint-builtin`; decided by the open positions below).
- **Refused** as `constraint-logic-syntax-error`: a form that is not a rule or a literal (`:malformed`; the ordinary part is read by `logic-protocol:parse-rule`, and what it refuses is refused here with the same form); a constraint that is not linear, as `optimize-protocol:linear-form` refuses it (`:non-linear`); a number that is not finite is `:non-linear` too (0.1.0 fix pass).
- **The form a condition carries:** for `:malformed` the form that was given (a malformed `:where` argument of `query` or of a write is itself that form, not the pattern or the atom: 0.1.0 fix pass); for `:unsafe` and `:rule-kind` the rule form; for `:non-linear` and `:strict-inequality` the constraint; for `:string-builtins`, `:aggregates`, `:constraint-negation` and `:constraint-builtin` the literal.
- Stratification is `logic-protocol:stratify` on the rules without their `:where` literals; its `logic-unstratifiable` passes through.

### Constrained facts

```lisp
(make-constrained-fact pattern constraints) → constrained-fact     ; no check, no store: for backends and tests
(constrained-fact-pattern f) (constrained-fact-constraints f)
(constrained-fact-variables f)            ; first occurrence in the pattern
(constrained-fact-ground-p f)
(constrained-fact= a b)                   ; equal up to the names of the variables
(constrained-fact< a b)                   ; a total order that does not depend on the names

(canonical-fact pattern constraints &key store budget) → constrained-fact, :fact
                                                       → NIL, :infeasible | :budget
(fact-covers-p general specific &key store budget) → boolean, decided-p
(fact-bounds f expression &key store budget) → lower, upper, status     ; status :bounds | :budget | :infeasible
(fact-sample f &key store budget) → ground atom, :sample | NIL, :budget | NIL, :infeasible
(fact-size f) → integer                   ; 0.1.1: the largest integer-length of a numerator or denominator in f
```

- A constrained fact is a pattern (an atom whose arguments are constants and variables) and a list of constraints over the pattern's variables. It stands for every ground atom obtained by giving the variables numbers that satisfy the constraints. A ground fact has no variables and no constraints. Facts are immutable data.
- **The canonical form** is what `canonical-fact` returns, and what every fact of a model, every base fact and every answer is in. `constraints` may mention variables that are not in the pattern: they are eliminated (`project`). Then:
  1. A variable that can take one value only is replaced by that number in the pattern.
  2. Two variables of the pattern that are always equal are one variable, the one that occurs first.
  3. The other variables keep the names they were given.
  4. The constraints are written from the projection of optimize-protocol onto the remaining variables in first-occurrence order: per variable in that order `(>= v L)` when it has a lower bound, then `(<= v U)` when it has an upper bound; then the constraints of the projected problem as `optimize-protocol:problem-constraints` gives them. So two canonical facts with the same pattern have `equal` constraints exactly when they stand for the same ground atoms.
  5. Constraints that cannot hold: NIL and `:infeasible`. A non-number where a number is needed (a constraint variable given as a symbol) is `:infeasible` too.
- **Covering** (subsumption, by one fact). `general` covers `specific` when the pattern of `specific` is an instance of the pattern of `general` (its variables replaced by variables or numbers of `specific`) and the constraints of `specific` entail those of `general` after that replacement. Both are canonical, and for canonical facts this is exactly "every ground atom of `specific` is one of `general`".
- `fact-bounds`: the least and greatest value of a linear expression over the fact's variables; NIL for a side that is not bounded. `fact-sample`: one ground atom of the fact; which one is not specified in 0.1.0.
- **Checked input** (0.1.0 fix pass). `canonical-fact`, `fact-bounds` and `fact-sample` check the constraints they are given as those of a rule, and `fact-bounds` its expression, so they signal this protocol's conditions and not optimize-protocol's. Only `make-constrained-fact` checks nothing. A fact that cannot hold has no sample (NIL, `:infeasible`) and no bounds (NIL, NIL, `:infeasible`). A fact with variables and no constraint is sampled with 0 for every variable, and no store is asked.
- `fact-size` (0.1.1): 0 for a fact with no number; coefficients count. It is what `*constraint-logic-size-limit*` limits.
- `constrained-fact<` orders by the patterns with the variables renamed by first occurrence (`logic-protocol:fact<`), then by the renamed constraint lists as forms: a rational before a symbol before a list, rationals by value, symbols by name, lists element by element with a proper prefix first.

### The store

```lisp
store                                       ; protocol class
linear-store                                ; the store of 0.1.0: real variables, on an optimize-protocol backend
(make-store &key backend budget) → linear-store   ; backend NIL: optimize-protocol:*optimize-backend* when asked
(store-backend s) (store-budget s)
*constraint-store*   (default-store)        ; NIL until bound; (default-store) is it, or a fresh (make-store)
*store-budget*                              ; the budget of a store made without one; 1000 (0.1.0 fix pass)

(store-satisfiable-p store constraints &key budget) → satisfiable-p, decided-p
(store-entails-p store constraints constraint &key budget) → entailed-p, evidence, decided-p
(store-project store constraints variables &key budget) → constraints, :projected | :infeasible | :budget
(store-subsumes-p store general specific &key budget) → subsumes-p, decided-p
(store-bounds store constraints expression &key budget) → lower, upper, :bounds | :infeasible | :budget
(store-sample store constraints &key budget) → ((variable . value) …), :sample | :infeasible | :budget
(store-core store constraints &key budget) → indexes, infeasible-p
```

- These are generic functions, and so are `store-backend` and `store-budget` (a store may wrap another); `linear-store` has methods in the protocol, each a call or two of optimize-protocol (`solve`, `entails-p`, `project`, `implied-bounds`, `infeasible-core`) on a problem whose variables are the variables of `constraints` in first-occurrence order and whose constraints are `constraints` as given, so an id in evidence or in a core is the 0-based position of a constraint in the list. Variables that only the other argument mentions (the constraint asked about, the expression, `variables`) are declared too: they are free.
- `store-project` returns the canonical constraint list of item 4 above over `variables` (which must occur in that order of declaration: the caller's order is the order of the result). It rewrites no pattern: a fixed variable has two equal bounds and an equality stays a constraint. Constraints that cannot hold project to `((<= 0 -1))` with `:infeasible`; under `:budget` the list is NIL. `store-subsumes-p`: every point of `specific` satisfies every constraint of `general`. `store-core`: the positions of an irreducible subset that cannot hold, in order, and T; or NIL, NIL.
- **Budget.** `budget` (default: the store's) is handed to each optimize-protocol operation as its `:budget`. optimize-protocol's `optimize-budget-exceeded` passes through with its `store-value`; when the operation answers `:budget` the store function answers undecided (`decided-p` NIL, or the status `:budget`). The store never guesses. `store-core` takes `budget` for the stores to come: `optimize-protocol:infeasible-core` of 0.6.0 has no `:budget`, so `linear-store` does not hand it on.
- optimize-protocol's conditions pass through: `optimize-no-backend` and `optimize-unsupported` (a backend that is not `:exact`) with `use-backend`.
- **A program with no constraint and ground base facts asks the store nothing**, so it runs with no optimize backend loaded.

### Open positions and the termination check

```lisp
(open-positions rules facts) → ((relation index…) …)     ; relations by logic-protocol:term<, indexes ascending
(check-termination rules &key facts) → :static | :budget, relations
```

`rules` are rule forms or rules, `facts` fact forms or constrained facts. Argument position `i` (0-based) of a relation is **open** when it can hold a constraint variable or a number computed by a constraint. The open positions are the least set such that:

- a position at which a base fact has a variable is open;
- the position of a head argument that is a variable is open, unless that variable occurs in a positive body atom of the rule at a position that is not open.

A variable of a rule **can be a constraint variable** when it occurs in no positive body atom at a position that is not open.

`check-termination` is `:static` when no relation in a recursive component (a strongly connected component of the relation graph of the rules that has an edge inside it) has an open position: evaluation then terminates whatever the facts' values, and runs without a step budget. Otherwise `:budget`, and the second value lists the relations of the recursive components that have an open position (every relation of such a component, also one with no open position of its own), by `term<`: the **budgeted relations**.

### Programs

```lisp
*constraint-logic-backend*   (default-backend)
*constraint-logic-budget*                   ; the step budget of a write given none; a finite integer
*constraint-logic-size-limit*               ; 0.1.1: the size limit of an evaluation, 1024 bits; NIL for none
(make-program &key rules facts backend store budget (termination :budget)) → program
(program-rules p) (program-base-facts p) (program-backend p) (program-store p)
(program-facts p &key relation) → constrained facts, sorted by constrained-fact<
(program-complete-p p) (program-steps p)
(program-termination p) → :static | :budget, relations
(assert-fact p fact &key where budget) → program
(retract-fact p fact &key where budget) → program
(query p pattern &key where) → constrained facts, complete-p
(holds-p p ground-atom) → boolean, decided-p
(explain p fact) → proof | why-not | NIL, decided-p
(why-not p ground-atom) → why-not | NIL, decided-p
```

- **`decided-p`** (0.1.0 fix pass; the sealed text gave these three one value). It is NIL when a question the store left open could change the answer: the `:store` condition was signalled first and nobody gave a new budget. The first value is NIL then. Since 0.1.1 it is NIL also when the backend could not decide the why-not.

- **Facts.** In `:facts` an element is an atom (ground, or with variables: then every number is allowed there), `(:constrained ATOM constraint…)`, or a constrained fact. `assert-fact` takes an atom and `:where` a list of constraints. The constraints of a fact are checked as those of a rule. A base fact is kept in canonical form; one that cannot hold is a `constraint-logic-syntax-error` with the reason `:infeasible-fact`. One the store cannot decide within its budget goes through the `:store` signal first; not handled, the write signals the error `constraint-logic-undecided` and the program is as it was (0.1.0 fix pass). Asserting a fact that is already a base fact (`constrained-fact=`; twice in `:facts` too) and retracting one that is not change nothing.
- **Writes evaluate.** `make-program`, `assert-fact` and `retract-fact` check the whole program, then evaluate it from nothing through the backend (incremental evaluation is CL1). A write that signals an error leaves the program as it was.
- **The model** is the set of constrained facts the rules derive from the base facts, stratum by stratum. One step of a rule: choose a fact for every positive body atom so that the patterns agree; the negated atoms, which are ground by then, must not hold; the built-ins must be true; conjoin the constraints of the chosen facts and of the rule; the head with those constraints, made canonical, is derived unless they cannot hold. A derived fact that a fact of the model covers is dropped; the facts of the model it covers are removed. At the end no fact of the model covers another. The variables of a derived fact are named as the head of its rule names them.
- **Budget.** `budget` is NIL (then `*constraint-logic-budget*`) or a non-negative integer; it is the budget of that write only. A **step** is one derived fact of a budgeted relation that is kept. Before the step that would pass the budget the backend signals `constraint-logic-budget-exceeded` with the reason `:steps` and the budget of the write; `(store-value n)` allows `n` more steps (the budget a later signal of the same write reports is not specified). Not handled, evaluation stops: the strata above are not evaluated, the program has what was derived, every fact of which holds, and `program-complete-p` is NIL. A program whose termination is `:static` never signals for steps. When the store cannot decide a question within its budget the reason is `:store`, the condition's budget is the store's, `(store-value n)` asks that question again with the budget `n`, and not handled the evaluation stops likewise. Since 0.1.1 there is a third reason, `:size`: before a backend keeps a derived fact whose `fact-size` is larger than `*constraint-logic-size-limit*`, it signals with that reason and the limit in force; `(store-value n)` makes `n` bits the limit for the rest of that evaluation, and not handled the evaluation stops likewise. The limit applies to derived facts only, not to base facts, queries or answers.
- **`:termination :static`** asks for a program that needs no budget: when `check-termination` says `:budget`, `make-program` (and a later write) signals the error `constraint-logic-unbounded-recursion` with the budgeted relations; its restart `continue` goes on under the budget.
- **`query`.** `pattern` is one atom; `:where` constraints over its variables, both checked as a rule's. An answer is, for a fact of the model whose pattern agrees with `pattern`, the canonical fact of `pattern` under that agreement with the fact's and the `:where` constraints; answers that cannot hold are left out, an answer another covers is left out, and the rest is sorted. The variables of an answer are those of `pattern`. A variable of a fact stands for numbers only, so an agreement never gives it a symbol or a string through a variable of the pattern: `(s ?x ?x)` has no answer for `(s ?x foo)` (0.1.0 fix pass; the code before it answered `(s foo foo)`). The second value is `program-complete-p`, and NIL too when a store question stayed undecided (signalled with the reason `:store` first; the answer in question is left out).
- **`holds-p`** takes a ground atom (else `constraint-logic-syntax-error`, `:not-ground`): true when a fact of the model covers it. On an incomplete program it answers from what was derived. Its second value is `decided-p`, above.
- `backend` is `:backend`, else `*constraint-logic-backend*`, else `constraint-logic-no-backend` with the restart `use-backend`. `store` is `:store`, else `(default-store)`.

### Proofs and reasons

```lisp
(proof-fact p)         ; the constrained fact derived
(proof-rule p)         ; the rule, NIL for a base fact
(proof-premises p)     ; proofs, one per positive body atom, in body order
(proof-bindings p)     ; ((variable . constant) …) the rule's variables bound to constants, in rule-variables order
(proof-constraints p)  ; the constraints this step added: the rule's, with the bound variables replaced by their
                       ; constants; for a base fact, its own constraints
(proof-negated p)      ; the ground atoms that had to be absent
(proof-builtins p)     ; the ground built-ins that were true
(proof-base-facts p) (proof-rules p)      ; summaries, as in logic-protocol: the base facts at the leaves, each
                                          ; once (constrained-fact=), sorted; the distinct rules (eq), root first
(make-proof &key fact rule premises bindings constraints negated builtins)

(why-not-fact w) (why-not-reasons w)       ; one reason per rule whose head agrees with the fact, in rule order
(reason-rule r) (reason-kind r) (reason-literal r) (reason-index r) (reason-core r)
(make-why-not &key fact reasons) (make-reason &key rule kind literal index core)
```

- `(explain p fact)`: `fact` is a ground atom or a constrained fact. When a fact of the model covers it, the proof of the first such fact in model order. Otherwise, for a ground atom, the why-not; for a constrained fact, NIL. A premise is a fact that was in the model when the step was made; it, or a fact that covers it, is in the model.
- `(why-not p atom)` is NIL when the atom holds. Otherwise one reason per rule whose head agrees with the atom, the head's variables bound by it. The body's literals other than `:where` are tried in order over the model. Made exact in 0.1.1: the order is that of `rule-body`, with the head's variables bound; a negation or built-in whose variables are not yet bound is tried at the first later place where they are, and is reported with its own index; "furthest" is measured in `rule-body` positions.
  - `:no-match`, `:negation`, `:builtin`: no choice of facts gets past the literal `reason-literal` at `reason-index` (its 0-based position in `rule-body`), and that is the furthest any choice gets;
  - `:constraints`: some choice satisfies every literal and the constraints cannot hold for any. `reason-core` is the irreducible core of the first such choice: a list of `(constraint . origin)`, the constraint with every variable that the atom or the chosen facts bind to a constant replaced by it, `origin` either `(:rule i)`, the i-th of `rule-constraints`, or `(:premise j fact)`, a constraint of the fact chosen for the literal at index `j`, written over the rule's variables. The constraints of a core cannot hold together and can with any one left out; their order is not specified.
  - `:incomplete` (0.1.1): the program is not complete, and the rule would derive the atom from what was derived.
  - `reason-literal` is the literal as the rule has it; it and `reason-index` are NIL for `:constraints`, `reason-core` is NIL for the other kinds.
- The second value of `explain` and `why-not` is `decided-p` (see Programs). NIL, NIL means not decided: the store left open whether the atom holds, or (0.1.1) the backend could not decide the why-not.
- Reasons come from rules only: an atom that does not hold and that no rule's head agrees with (a relation of base facts only, or an unknown one) has a why-not with no reasons.

### Conditions

| Condition | Is | Readers | Restart |
|---|---|---|---|
| `constraint-logic-error` | `error` | | |
| `constraint-logic-syntax-error` | `constraint-logic-error` | `constraint-logic-syntax-error-form`, `constraint-logic-syntax-error-reason` (a keyword: `:malformed`, `:non-linear`, `:unsafe`, `:not-ground`, `:infeasible-fact`) | |
| `constraint-logic-unsupported` | `constraint-logic-error` | `constraint-logic-unsupported-feature`, `constraint-logic-unsupported-form` | |
| `constraint-logic-unbounded-recursion` | `constraint-logic-error` | `constraint-logic-unbounded-recursion-relations` | `continue` |
| `constraint-logic-no-backend` | `constraint-logic-error` | | `use-backend` |
| `constraint-logic-undecided` (0.1.0 fix pass) | `constraint-logic-error` | `constraint-logic-undecided-form`, `constraint-logic-undecided-budget` | |
| `constraint-logic-budget-exceeded` | `condition` | `constraint-logic-budget-exceeded-reason` (`:steps`, `:store`; 0.1.1: `:size`), `constraint-logic-budget-exceeded-budget` | `store-value` |

`constraint-logic-undecided` is signalled when a question that must be decided stays open: the store could not say within its budget whether a base fact of a write can hold, and the `:store` signal before it was not handled. Its form is the fact form as given, its budget the store's.

`(use-backend backend &optional condition)` invokes the restart, as `cl:use-value` does. Conditions of logic-protocol (`logic-unstratifiable`) and optimize-protocol (`optimize-no-backend`, `optimize-unsupported`, `optimize-budget-exceeded`) pass through as they are.

### The backend side

```lisp
constraint-logic-backend                                    ; protocol class
(backend-capabilities backend) → list of keywords
(backend-evaluate backend rules base-facts store &key budget budgeted) → model, complete-p, steps
(backend-facts backend model &key relation) → constrained facts, sorted
(backend-explain backend model fact) → proof                ; fact is a fact of the model
(backend-why-not backend model rules atom store) → why-not, decided-p     ; 0.1.1: NIL, NIL means not decided
(signal-budget-exceeded reason budget) → further allowance | NIL
(call-deciding store question) → answer, T | NIL, NIL       ; 0.1.1
(rule-logic-rule rule) → what logic-protocol:stratify takes ; 0.1.1
```

`rules` are checked rules, `base-facts` canonical facts, `budgeted` the budgeted relations. The protocol does the reading, the checks, the canonical base facts, `query`, `holds-p`, which fact `explain` is about, and keeps the model the backend returned. `signal-budget-exceeded` signals the condition inside `store-value` and returns the allowance given, or NIL when nobody handled it. `call-deciding` (0.1.1) is how a backend, and the protocol itself, asks a store question under the `:store` condition: `question` is a function of a budget (NIL: the store's own) that returns an answer and whether it was decided; while it is not, the condition is signalled with the store's budget and an allowance `n` asks the same question again with `n`; not handled, the values are NIL and NIL. A `backend-why-not` method that returns the why-not alone has decided.

`constraint-logic-backend-datalog` 0.1.0: `datalog-backend`; capabilities `(:negation :builtins :explain)`; bottom-up evaluation stratum by stratum, firing a rule only for choices that use a fact new in the last round (semi-naive); `(datalog-backend-statistics b)` → `(:rounds n :derived n :kept n :subsumed n)` of its last evaluation: `:derived` the heads derived (one for each choice of facts whose constraints can hold), `:kept` those that entered the model, `:subsumed` the facts removed from the model because a later one covers them. It passes the conformance suite. The facts a new fact covers are found before it is kept, so a stopped evaluation leaves no covered fact: no fact of a stopped program covers another.

### Conformance

On the backend under test: a program with no `:where` has the facts logic-backend-datalog has (fixed programs with recursion, negation and built-ins, and generated ones); a constrained program over small integer ranges has exactly the ground instances its grounded plain-Datalog version derives (`holds-p` on every point of the grid); samples hold and points just outside the bounds do not; no fact of a model covers another, and recursive programs that subsumption ends do end; a counting program stops at its budget with exactly that many facts, incomplete, goes on with `store-value`, and a `:static` program is never stopped; Example 7.1 of Jaffar and Maher runs to the budget; proofs: every premise is covered by the model, the constraints of a proof and of its premises give the fact; cores are irreducible; the store is not asked by a ground program without constraints; the store budget; conditions and restarts.

### For the next slices

In the owner's order. Each item says the seam the contract left, then what the slice gets from CL0 as built.

- **CL1** ([cl-stack#1197](https://github.com/egao1980/cl-stack/issues/1197), incremental): writes go through `backend-evaluate` with the whole program; CL1 adds a backend function for a change and the delta of constrained facts. `assert-fact` and `retract-fact` return the program so that `update` can return the delta. As built: writes evaluate from nothing and are atomic today; the model holds nothing of the store or of the run; a proof names the premises its fact depends on; the statistics are per evaluation.
- **CL3** ([cl-stack#1195](https://github.com/egao1980/cl-stack/issues/1195), integer and Boolean variables): every number question goes through the store's generic functions, and a fact carries no kinds. A store class with kinds answers them through optimize-protocol's integer support; OP7's three operations answer about the relaxation, so "satisfiable" and "covers" need care there (a relaxation that has a point may have no integer point; an entailment that is true stays true). As built: the seam is the generic functions `store-satisfiable-p`, `store-entails-p`, `store-project`, `store-subsumes-p`, `store-bounds`, `store-sample` and `store-core` on a store class; an undecided answer is already part of their signatures (`decided-p`, or the status `:budget`; `store-core` alone has none), and `call-deciding` turns it into the budget condition; `fact-size` and the size limit bound the numbers. The [termination table](#termination-what-the-sources-say) applies in full there: over the integers with addition, fact entailment is undecidable (Kaminski et al.).
- **CL2** ([cl-stack#1210](https://github.com/egao1980/cl-stack/issues/1210), optimisation in queries): `query` has `:where` only; `fact-sample` returns any solution. Both are where `(:minimize e)` and a preference enter, through `store` functions that take an objective. As built: `fact-bounds` and `fact-sample` are the two questions an objective generalises; the constraints of a fact are, as they stand, the constraints of an optimize-protocol problem over its variables; `call-deciding` is the way to ask under the store budget. The logical checker for "good enough" stays out of CL0, because CL0's store is exact.
- **CL4** (widening): the budget's `store-value` is the only way on in 0.1.0; widening is another restart at the same place, and `program-complete-p` gains a third answer.

### Readings of the lane, for the owner's review

None of these is the owner's sentence; each is a decision this contract locks and the tests pin.

1. The name `constraint-logic-protocol` with the nickname `stack-clp` (open question 1).
2. Negation of ground atoms only (open question 2); a negated atom over a constrained relation is allowed when its own variables are bound to constants.
3. The protocol owns the canonical form, covering and the store; a backend owns evaluation only.
4. Answers and model facts keep the names of the variables (of the query, of the rule's head, of the asserted fact); equality of facts is up to names.
5. A variable fixed by its constraints becomes a number in the pattern, so `:where` computes: `(= ?y (+ ?x 1))` with `?x` known derives a ground fact.
6. Built-ins are tests on constants; `glob`, `prefix` and aggregates are refused in 0.1.0; strict inequalities are refused.
7. A constraint over a non-number does not hold, without an error.
8. Open positions, and the static check as defined; negation and built-ins on a variable that can be a constraint variable are refused statically, whatever the values.
9. The budget counts kept facts of budgeted relations; a `:static` program has no step budget; `:termination :static` refuses with `continue`.
10. Subsumption is by one fact, in both directions (a new fact removes the facts it covers).
11. Writes evaluate from nothing and are atomic for errors; an exceeded budget leaves a usable, incomplete program.
12. The shapes of proofs, reasons and cores; a core has bound variables replaced by constants.
13. The store's functions return "undecided" instead of signalling; evaluation turns it into the budget condition.
14. The datalog backend depends on the simplex backend, so loading it is enough.

Decisions of the backend that the contract did not pin, as they stand after the backend's fix pass. The backend's independent review judged each; its judgement is in brackets.

15. A later `:steps` signal of one write reports the allowance reached so far: 3, 5, 7, 9 for a budget of 3 and `(store-value 2)` each time. [Fine: the contract leaves it open.]
16. A why-not that needs a store answer the store leaves open, with the signal not handled, is not decided: `backend-why-not` returns NIL, NIL. This replaced the first build's choice (the fact in question counts as not covering). [That choice was a guess, which the contract forbids; it needed the second value, added in 0.1.1.]
17. A why-not on a program that is not complete, for a rule that would derive the atom from what was derived, has the kind `:incomplete`. This replaced the first build's choice (`:constraints` with a NIL core). [That choice was not acceptable as a `:constraints` reason: in the review's example the atom follows in one step from a fact of the model.]
18. A why-not whose atom puts a non-number where a constraint needs a number, as in `(fits nav left wide)`: the kind `:constraints`, with the first such constraint as a core of one; the store is not asked. [Fine: consistent with reading 7.]
19. The equality that a fact with a repeated variable adds, as `(d ?x ?x)` chosen for `(d ?a ?b)`, has the origin `(:premise j fact)`: `((= ?b ?a) :premise j fact)`. [Fine; the contract's wording of `:premise`, "a constraint of the fact", should name it.]
20. Base facts that cover each other: a covered one is dropped and not counted; one that a later base fact covers counts in `:subsumed`. `program-base-facts` still lists both. [Fine.]
21. `backend-explain` of a fact that is no fact of the model is NIL. [Fine.]
22. The statistics are those of the last evaluation begun, also when it stopped or was left by an error: a fresh record is put on the backend when an evaluation starts. [Not judged.]
23. In evaluation a negated atom or a built-in is tested right after the positive atom that binds the last of its variables. A why-not does not use that order: see `why-not` in Proofs and reasons. [The first build used it in why-not too, which the review found against the contract.]

### Changes after the seal

Every change here is a decision of the lane, not of the owner. Each is corrected in the text above where it stands.

**Before 0.1.0: the protocol's fix pass**, after the protocol's independent review.

- `holds-p`, `explain` and `why-not` return a second value, `decided-p`. Why: with a store question left open and no handler, the three answered "does not hold" with no mark, against "the store never guesses".
- New condition `constraint-logic-undecided` (readers `constraint-logic-undecided-form`, `constraint-logic-undecided-budget`), signalled when a question that must be decided stays open and the `:store` signal is not handled, as when a base fact is made canonical. Why: the first build signalled the bare root error, with no reader and no text.
- `:where` is a reserved relation name. Why: a generated rule with a head of the relation `:where` was accepted.
- A number that is not finite is `:non-linear`. Why: it was taken as a non-number, so the rule parsed and never fired.
- A malformed `:where` argument is carried as the form of the `:malformed` condition. Why: the condition carried the pattern or the atom, which was well formed.
- `canonical-fact`, `fact-bounds` and `fact-sample` check their input. Why: unchecked input leaked `optimize-syntax-error`, and a dotted list a raw `type-error`.
- `fact-sample` of a fact that cannot hold gives NIL and `:infeasible`. Why: the sealed signature listed `:sample` and `:budget` only.
- `fact-sample` of a fact with no constraint gives zeros without asking a store. Why: it signalled `optimize-no-backend` where every other function on such a fact asks nothing.
- `*store-budget*` is 1000. Why: under the first default the budget never stopped a dense projection (see Known limits).
- `(rule H (:where …))` without `:-` is `:malformed`. Why: it was accepted, because the `:where` literals were removed before logic-protocol read the form.
- A variable of a query pattern never takes a non-number where a constraint needs a number. Why: a wrong answer, defect D1 of that review: with the fact `(s ?x ?x)`, `(query p '(s ?x foo))` answered `(s foo foo)`.
- Exported functions have docstrings. Why: 35 had none.

**0.1.1**, after the backend's independent review.

- `not` and the six built-in operators are read by symbol name in any package, as logic-protocol does. `rule-body` is normalised to `(cl:not atom)` and the `cl` operators; `rule-form` stays as given. Why: a wrong answer: `(:not (b ?x))` was read as a positive atom of a relation `:not`, so the rule derived nothing and its checks were skipped.
- The built-ins have logic-protocol's meaning, which the sealed text had wrong ("hold only between two rationals"): `=` holds for a constant and itself, `/=` for every other pair; `<`, `<=`, `>`, `>=` hold between two rationals by value and between two strings by `string<` and its kin (case-sensitive); no other pair is ordered. Why: the conformance clause "a program with no `:where` has the facts logic-backend-datalog has" failed for programs that compare strings.
- New exports: `rule-logic-rule`, `negated-literal-p`, `call-deciding`, `*constraint-logic-size-limit*` (1024 bits, NIL for none), `fact-size`. Why: the backend re-read each rule to stratify it and held private copies of the other two; the last two are the size limit.
- New reason `:size` of `constraint-logic-budget-exceeded`. Why: the step budget bounds the number of kept facts, not the size of numbers. A program whose coefficients square at each step did not return: at budget 19 it took 0.14 s and had coefficients of 524289 bits; at budget 24 it did not return and could not be interrupted. The limit applies to derived facts only.
- `backend-why-not` returns a second value; NIL, NIL means not decided. Why: the backend function had no way to say "undecided", so the backend guessed.
- New reason kind `:incomplete`. Why: on a stopped program a `:constraints` reason was reported although another choice derives the atom.
- `why-not` tries a rule's literals in `rule-body` order with the head's variables bound; a negation or built-in whose variables are not yet bound is tried at the first later place where they are and reported with its own index; "furthest" is measured in `rule-body` positions. Why: the backend used the order of evaluation, and reported a later literal where an earlier one already failed.
- The facts a new fact covers are found before it is kept, so a stopped evaluation leaves no covered fact. Why: a `:store` stop between keeping a fact and removing what it covers left a covered fact in the model.

### As built

**Published.** `constraint-logic-protocol` 0.1.0, then 0.1.1. `constraint-logic-backend-datalog` 0.1.0, which requires the protocol 0.1.1.

**Tests.** The protocol's own: 287. The conformance suite: 122 cases. The backend's own: 19. All run locally with `cl-repo.cmd test`, on SBCL 2.6.11, Windows x86-64 only. The protocol's lock resolved `logic-protocol` 0.9.0 and `optimize-protocol` 0.6.0. The backend's lock resolved `optimize-protocol` 0.7.0, `optimize-backend-simplex` 0.3.0 and `logic-backend-datalog` 0.8.1.

**No CI leg ran.** The test workflows are switched off by the owner. So no run exists on Linux, on macOS or on another implementation.

**Demo.** `cl-stack-demos/harness/constraint-logic/`.

**What the reviews checked that held.** The backend's independent review ran generated programs, single runs, against the first build (protocol 0.1.0). Its five defects are the 0.1.1 changes above. What held:

- Plain Datalog: 4087 programs equal to logic-backend-datalog. The only 5 differences were string comparisons, corrected in 0.1.1.
- A naive evaluator: 3971 complete constrained programs equal as sets, 1302 of them recursive under the budget. In every model no fact covers another.
- Grounding: 500 non-recursive programs, 72000 points, `holds-p` against the ground instances.
- Step budgets: 484 terminating budgeted programs at every budget from 0 to the full count; 128 `:static` programs never signalled.
- Store budgets 0 to 6 on 245 programs: answered signals give the model of an unlimited run; unanswered ones leave facts that hold.
- Proofs replayed for every fact of 1337 programs, complete and stopped.
- why-not: 589 programs, 17505 atoms, 11411 reasons; 2731 cores, each infeasible together and feasible with any one left out. Kinds and indexes were equal to a walk in the backend's own order, which 0.1.1 changed.
- Statistics: 571 programs without subsumption, `:derived` equal to the number of choices whose constraints hold.
- The protocol's independent review: `canonical-fact` on 23000 generated sets, `fact-covers-p` on 7424 pairs against an exact oracle, the store on 400 sets under budgets 0 to 6, the termination check on 3000 rule sets: no failure apart from its defects, which the fix pass before 0.1.0 covers.

**Performance.** Measured by the backend's independent review on the first build: single runs, shared machine.

| Program | Size | Seconds | Store calls |
|---|---|---|---|
| ground chain, transitive closure | 100 / 200 edges | 0.05 / 0.29 | 0 |
| transitive closure over interval edges | 8 / 16 / 32 edges (44 / 152 / 560 facts) | 0.02 / 0.22 / 3.0 | 1620 / 20808 / 296208 |
| panels, 4 slots, 2 windows | 8 / 16 / 24 panels | 0.04 / 0.10 / 0.15 | 1833 / 5898 / 9898 |
| counting to k (no fact covers another) | 400 | 0.006 | 801 |
| widening to k (each fact covers the last) | 400 | 0.018 | 1201 |

What grows badly: the store calls of the interval closure, about 14 times per doubling, and the time of the ground chain, about n^2.5. The causes are the first three limits below.

**Known limits.**

- Covering asks every open fact of the relation, both ways: the store calls are about twice the square of a relation's open facts. (egao1980/constraint-logic-backend-datalog#2)
- A join scans the whole log of a relation, unless the atom is ground. (egao1980/constraint-logic-backend-datalog#2)
- Dead entries stay in the logs and are skipped one by one. (egao1980/constraint-logic-backend-datalog#2)
- `(store-value 0)` on a `:steps` signal signals again at once; a handler that always answers 0 never returns. (egao1980/constraint-logic-protocol#3)
- Dense projection in optimize-protocol is not bounded by the store budget: n=8 took 2.3 s, n=10 over 300 s. Measured before the default became 1000; a budget of 200 stopped n=8, a budget of 2000 did not. (egao1980/optimize-protocol#24)
- `optimize-protocol:infeasible-core` takes no budget, so `store-core` hands none on. (egao1980/optimize-protocol#24)
- A why-not on a stopped program says `:incomplete` only for an atom one step from what was derived; further away it gives the reasons of a complete program, so a caller reads `program-complete-p` beside it. Found by the demo. (egao1980/constraint-logic-protocol#3)
- `proof-bindings` through a repeated variable of a premise is not pinned (question Q4 of the backend's independent review). (egao1980/constraint-logic-protocol#3)
- The backend keeps a private `match-head` and a private evaluator of the built-ins, because no export covers them (logic-protocol exports no evaluator of its built-ins). (egao1980/constraint-logic-protocol#3, egao1980/logic-protocol#38)

## CL1 contract: constraint-logic-protocol 0.2.0, constraint-logic-backend-datalog 0.2.0

Queue item [cl-stack#1197](https://github.com/egao1980/cl-stack/issues/1197). **Built and published**, see [As built (CL1)](#as-built-cl1). The text was sealed before the build; three of its sentences were found too wide by the independent review and are corrected where they stand, each marked. This section adds to the CL0 contract and changes none of its sentences. The tests in `tests/update.lisp` and `tests/conformance/update.lisp` of the protocol and in `tests/update.lisp` of the backend are the specification where this text is silent.

**What the owner said** (2026-12-24): "use full power of Lisp, datalog, sat etc"; "steer towards recomposable dynamic applications and AI agent interaction"; on the extension: "add as an extension protocol that builds on top of logic and optimization"; "we can include optimization based on heuristics too into the design of both protocol". The order of the slices is the owner's: CL0, CL1, then "CL3 first" ([cl-stack#1195](https://github.com/egao1980/cl-stack/issues/1195)), then CL2 ([cl-stack#1210](https://github.com/egao1980/cl-stack/issues/1210)).

On 2026-12-25 the owner approved the five changes to sealed CL0 expectations that this slice needs: "Approve all five". They are listed under [Decided by the owner](#open-with-the-owner-cl1).

Everything else in this section is the lane's reading, for the owner's review. Nothing waits for the owner: see [Open with the owner](#open-with-the-owner-cl1).

### What CL1 adds

One write that removes and adds base facts, evaluated once, and the delta of the model it caused. A backend that lists `:incremental` is given the change and the model before it instead of the whole program.

`constraint-logic-protocol` 0.2.0, new exports:

```
(update program &key assert retract budget) → delta, complete-p
(program-delta program) → delta                  ; of the last write that returned
(make-delta &key added removed) → delta          ; sorted copies of the two lists
(delta-added delta) (delta-removed delta) → constrained facts, sorted
(delta-empty-p delta) → boolean
(apply-delta facts delta) → constrained facts, sorted
(constrained-fact-form fact) → a form :facts takes
(delta-form delta) → (:added (form…) :removed (form…))
(backend-update backend model rules base-facts store
                &key asserted retracted budget budgeted) → model, complete-p, steps, delta | NIL
```

and the capability `:incremental`.

- `update` removes the base facts `retract`, then adds the base facts `assert`, and evaluates once. Each is a list of fact forms as `:facts` of `make-program` takes them. A fact in both lists is a base fact afterwards. Its values are the delta and `program-complete-p`.
- The checks of `assert-fact` apply to every element, with the element as the form of the condition; a fact to retract that cannot hold is no error, as in `retract-fact`. A list that is no proper list is `:malformed` with the list as the form. When several elements are wrong, which one is reported is not pinned. Nothing is evaluated and nothing changes when a check refuses.
- The new base facts are the old ones without those retracted, then those asserted that were not there, in their order. Equality is `constrained-fact=`. (Corrected after the build: a fact in both lists is not removed. It keeps its place among the base facts, and a write whose only elements are such facts changes no base fact.)
- A write that changes no base fact evaluates nothing: steps and completeness stay, and `program-delta` is an empty delta.
- `assert-fact` and `retract-fact` are such writes of one fact. They keep their values and the forms of their conditions from 0.1.1, and leave their delta in `program-delta`.
- `program-delta` after `make-program` has the whole model as added.
- `apply-delta` removes the removed facts, adds the added ones that are not there, and sorts: `(apply-delta before delta)` is the model after.
- `constrained-fact-form` and `delta-form` are plain lists; a fact form read back through `:facts` or `update` is the same fact.

### Readings of the lane (CL1)

None of these is the owner's sentence.

1. **One write.** `update` is one evaluation and one delta, whatever the number of facts. It is atomic as writes are in CL0: an error, a refused check, a signal left unanswered by a non-local exit, each leaves the program as it was, its delta included.
2. **The delta is the difference of the two models, always.** `delta-removed` are the facts of the model before that are not in the model after, `delta-added` the reverse, compared with `constrained-fact=`, both sorted. This holds for a program that is not complete and for a write that stopped at its budget. A fact that widens is one removed and one added. Base facts are facts of the model and appear in the delta.
3. **The result is the model from nothing.** After a complete write the program has the facts, the answers of `query` and `holds-p`, and the reasons of `why-not` that `make-program` gives on the same rules and base facts. This is well defined because the complete model does not depend on the order of evaluation: it is the set of maximal facts, under covering, of everything derivable, and negation reads only relations of lower strata, which are complete. So "incremental" has one right answer, and the conformance suite compares every write with a program made from nothing.
4. **The budget of a write bounds that write's work.** `:budget` and the default are for this write. A backend that evaluates the change is charged for the facts this write keeps, and `program-steps` is then the steps of this write; a backend that evaluates from nothing is charged as in CL0. Both are right, so one program can be complete on one backend and stopped on another under the same budget. A program that is not complete is evaluated from nothing on its next write that changes a base fact, as in CL0. (Corrected after the build: the sealed text said "its next write". A write that changes no base fact evaluates nothing, on a stopped program too, so a larger `:budget` alone does not continue it. Whether it should is with the owner: [constraint-logic-protocol#5](https://github.com/egao1980/constraint-logic-protocol/issues/5).)
5. **Whole-program checks stay in the protocol, on every write.** Reading, the canonical form, stratification, the static termination check and `:termination :static` run on the new program before any backend function is called.
6. **The backend side.** The protocol calls `backend-update` when the backend lists `:incremental` and the program is complete, and `backend-evaluate` otherwise. `model` is the model before; `base-facts` are all base facts after the write; `asserted` and `retracted` are the base facts actually added and removed; `budgeted` are the budgeted relations of the new program. The backend must not change the model it was given: the program keeps it when the write does not return, and it stays a valid ground for another write. The fourth value is the delta, or NIL, and then the protocol takes the difference of the two models. Proofs follow the write: after it, every proof replays and every leaf is a base fact of the program, so a fact that lost one derivation and kept another has a proof that does not rest on a retracted fact.
7. **Data for agents.** A delta is two sorted lists of facts and has a plain form that reads back. CL1 does not put the store on an optimize-protocol session: the store's questions stay stateless, and the slice needs no session.
8. **Heuristics change the time, never the answer.** The protocol leaves a backend free to evaluate a write from the change or from nothing; the model, the delta and the proofs are the same either way. constraint-logic-backend-datalog 0.2.0 has no such choice on a complete program: there every write, a retraction included, is evaluated from the change, and its statistics say so (item 12).

### constraint-logic-backend-datalog 0.2.0

9. Capabilities `(:negation :builtins :explain :incremental)`.
10. Assertions are evaluated semi-naive from the model before: a rule fires only for choices that use a new fact. A retraction removes what rested on the retracted facts and derives again what has another derivation, including the facts a removed fact had covered. Strata above a changed relation that negate it are evaluated again as far as the change reaches.
11. Statistics. `datalog-backend-statistics` keeps its four keys and counts the work of the last evaluation, so after an incremental update the counts are of that update. A second reader, `(datalog-backend-update-statistics b)` → `(:mode m :retracted n)`: `:mode` is `:incremental` or `:from-nothing`; `:retracted` is the number of facts of the model before that an incremental update removed, 0 from nothing.
12. Cost laws, in the backend's `tests/update.lisp`. The numbers from nothing were counted on 0.1.0, which evaluates every write from nothing. Every sealed number was reached by a throwaway incremental evaluator in the lane's image (semi-naive assertions, retraction through the proofs with goal-directed re-derivation, negation strata, its own step charging); its counts are in the third column where the bound is wider than what it measured.

    | Write | From nothing (0.1.0) | Sealed for 0.2.0 |
    |---|---|---|
    | chain of 12 edges, one more edge at the end | 91 derived | `:incremental`, 13 derived, 13 kept, store not asked |
    | then one more | 105 derived | 14 derived, 14 kept |
    | chain of 12 edges, two facts no rule reads | 78 derived | `:incremental`, 0 derived, 0 kept, store not asked |
    | panels, one more slot | 39 derived, 56 store calls | `:incremental`, 2 kept, at most 23 derived, at most 44 store calls (measured: 23 derived, 34 store calls) |
    | a wide interval over two base facts and what they derived | | `:incremental`, `:retracted` 4, 1 kept |
    | counting to 5 took 5 steps; counting to 2 beside it, budget 3 | stops at 3 of 7 | complete, 2 steps, no signal |
    | chain of 12 and a component of 2 edges, one of the 2 retracted | 79 derived | `:incremental`, `:retracted` 3, 0 kept, at most 6 derived, store not asked (measured: 0 derived) |
    | chain of 12 edges, the edge in the middle retracted | 36 derived | `:incremental`, `:retracted` 43, 0 kept, fewer than 36 derived (measured: 0) |
    | a diamond of four edges, one edge retracted | 5 derived | `:incremental`, `:retracted` 2, at most 1 kept, at most 2 derived (measured: 1 and 1) |
    | chain of 3 edges, the last retracted (CL0 case `statistics-are-of-the-last-evaluation`) | 3 derived, 3 kept | 0 kept, fewer than 3 derived (measured: 0 derived, `:retracted` 4) |
    | a write on a program that is not complete | | `:from-nothing` |

    Why `:derived` of a retraction is a bound and not a number: `:kept` and `:retracted` are what the write did to the model, and they are pinned. `:derived` counts the choices a backend looked at to find other derivations, and how it looks is the solver's (item 10). So the tests bound `:derived` on their own programs: fewer heads than an evaluation from nothing of the program each leaves, and no more than one look at each removed fact under each rule where the test says so; the measured 0 is one way to meet it. (Corrected after the build: the sealed text gave this as a law of every retraction. It is not one: when what is left had been covered by the retracted fact, all of it is derived again. The review found `:derived` equal to or above that of an evaluation from nothing in 90 of 669 generated retractions, by at most 2.)

13. [constraint-logic-backend-datalog#2](https://github.com/egao1980/constraint-logic-backend-datalog/issues/2). CL1 takes the pre-filter of covering and seals one bound: the transitive closure over 32 edges between intervals asks the store at most 20000 times. Measured in this lane on 0.1.0: 1620 / 20808 / 296208 store calls at 8 / 16 / 32 edges, as the issue says. With a throwaway pre-filter (a fact cannot cover another when a constant differs or a bound of a position lies outside): 304 / 2208 / 16960 / 133248 at 8 / 16 / 32 / 64 edges, about 7.7 times per doubling, 0.58 s at 32 edges against 5.2 s; the 19 own cases and the conformance suite pass with it. What is left is one question for each pair of a path and an edge, which is the join. The index on joins and the compaction of dead entries are the solver's to do or to leave; either is taken only with a measurement before and after on the issue's program, and neither has a sealed bound.
14. Follow-ups of [constraint-logic-protocol#3](https://github.com/egao1980/constraint-logic-protocol/issues/3): CL1 takes none. Each would change an expectation the CL0 tests seal or add an export CL1 does not need. [logic-protocol#38](https://github.com/egao1980/logic-protocol/issues/38) is not needed either: the backend keeps its private evaluator of the built-ins.

### Conformance (CL1)

`tests/conformance/update.lisp`, 249 cases beside the 122 of CL0. After every write the program is compared with one made from nothing on the same rules and base facts: base facts, model, completeness, order, no fact covers another, the delta law, `program-delta`, every proof, `holds-p` on points in and just outside every fact, `why-not`, `query` of every relation.

- Fixed cases, 29: an update and its delta; a retracted fact that covered others brings them back; a derived fact that was covered comes back when the fact above it loses its ground; a fact with another derivation stays and its proof rests on no retracted fact; a fact that widens; an empty delta; a write below a negation; retract and assert again; one update is one write; a ground program never asks the store; a write stopped at its step budget; `store-value` continues a write; what a write is charged; store budgets 0, 1, 2, 3 and 5 answered; a store question left open; a write left at a step signal and at a store signal; the model before a write stays as it was.
- The state before a write, 7 of the fixed cases, one for each kind of write (an assertion, a retraction, a batch, a write stopped at its budget, a write below a negation, a retraction that brings covered facts back, a fact that widens). On a backend that lists `:incremental` the old program is evaluated, what its model answers is written down (facts, the proof of each, each relation, the why-not of points in and beside every fact), the write is handed to `backend-update` (run to its end, and left at the first, second, third, fifth and ninth budget signal), and the model before must answer the same and serve the same write again. Through the protocol, a write left at a signal leaves a program whose state, facts, proofs, `holds-p`, why-nots and queries are as before.
- Generated, 220 sequences of 6 writes each: plain programs 40, the panels 30, intervals 40, reaching under a deadline 20, paths over interval links 20, a relation that widens 30, writes below negation 40. Before every write of a sequence the same check of the model before is made at the backend, every second one left at a budget signal, and every third write is first tried on a copy of the program and left at a signal.
- Measured in the lane's image: an update that writes into the tables of the model it was given, during the write or after it, fails 231 or 232 of the 249 cases, 10 or more of the fixed ones.

No case, fixed or generated, compares strings with `<`, `<=`, `>` or `>=`.

### For the next slices (CL1)

- **CL3** (integer and Boolean variables): the delta law and the oracle do not depend on the store, so the conformance cases for updates run unchanged on a store with kinds. "The result is the model from nothing" needs covering to be decided the same way in both evaluations; where a store with kinds leaves a covering question open, the write stops as an evaluation does.
- **CL2** (optimisation in queries): a delta carries facts, not optima. An objective over an answer is asked again after a write; `delta-added` and `delta-removed` say whether the relation it reads changed.

### Open with the owner (CL1)

Nothing is open. Whether strings are ordered by the built-ins was pending when the CL1 tests were written, so no sealed CL1 case compares strings. The owner confirmed CL0's corrected sentence on 2026-12-25 ("Confirm it", [cl-stack#1192](https://github.com/egao1980/cl-stack/issues/1192)): `<`, `<=`, `>`, `>=` have logic-protocol's meaning and order two strings as well as two rationals. Cases with string comparisons under updates are added in the review and fix pass of this slice.

Decided by the owner on 2026-12-25 ("Approve all five"): five sealed CL0 expectations change, each in a test-only commit of its own.

1. Backend, `datalog-backend-capabilities`: the list is `(:negation :builtins :explain :incremental)`.
2. Backend, `statistics-are-of-the-last-evaluation`: after the retraction on the chain of three edges the counts are of the write's own work, `:kept` 0 and fewer than 3 derived, where an evaluation from nothing counted 3 and 3. With this the retraction law of item 12 is strict: a retraction on a complete program is `:incremental`.
3. Backend, the second reader `datalog-backend-update-statistics` of item 11. `statistics-are-a-plist-of-counts` keeps its four keys and was not edited.
4. Protocol, `the-systems-are-0-1-1` is now `the-systems-are-0-2-0` and expects "0.2.0" of the three systems.
5. Backend, `the-backend-needs-the-protocol-0-1-1` is now `the-backend-needs-the-protocol-0-2-0` and expects the dependency `(:version "constraint-logic-protocol" "0.2.0")`.

### As built (CL1)

**Published.** `constraint-logic-protocol` 0.2.0 and `constraint-logic-backend-datalog` 0.2.0, which requires the protocol 0.2.0. Built with team-solve, the protocol first, then the backend on the published protocol.

**Tests.** The protocol's own: 352 (287 before). The conformance suite: 371 cases (122 before). The backend's own: 90 (19 before; 12 of the contract, 59 of the review and fix pass). All pass in a fresh process with `cl-repo.cmd test`, on SBCL 2.6.11, Windows x86-64 only.

**No CI leg ran.** The test workflows are switched off by the owner. So no run exists on Linux, on macOS or on another implementation.

**How the backend evaluates a write.** On a new model; the model given is only read. Each stratum starts with the live facts of the old model whose whole proof still stands. Then come the asserted base facts, the base facts that return, the rules fired with the head bound for what a lost fact had covered, the rules that negate a changed relation, and semi-naive rounds. `backend-update` returns no delta; the protocol takes the difference of the two models.

**Measured** (store calls, and seconds as the least of three on a shared machine):

| Program | 0.1.0 | 0.2.0 |
|---|---|---|
| Transitive closure over intervals, 8 / 16 / 32 edges, from nothing | 1620 / 20808 / 296208 calls; 0.028 / 0.227 / 2.744 s | 44 / 152 / 560 calls; 0.005 / 0.022 / 0.16 s |
| Ground chain, 100 / 200 edges, from nothing (the store is not asked) | 0.061 / 0.326 s | 0.07 to 0.11 / 0.32 to 0.50 s over runs: not faster |
| Chain of 200, one more edge at the end | 0.32 s (every write from nothing) | 0.066 s |
| Chain of 200, the last edge retracted | 0.31 s | 0.050 s |
| Panels, 12 by 12, one more slot (the demo) | 235 derived, 298 calls | 17 derived, 23 calls |
| The same slot retracted | 218 derived, 275 calls | 0 derived, 18 retracted, 0 calls |

The sealed bound of [constraint-logic-backend-datalog#2](https://github.com/egao1980/constraint-logic-backend-datalog/issues/2) (at most 20000 store calls at 32 edges) is met with 560: the pre-filter of covering, a bounds check before the store in joins, and an index on the bound positions of a join. Compaction of dead entries was not done.

**What the reviews found.** Each repository had the team-solve review, and the backend an independent review after it: about 19,000 generated writes, each compared with a program made from nothing, with string comparisons and three to five strata of negation. On complete programs it found no wrong model, delta, proof or answer. The two filters could not be broken (143,307 choices of premises checked against `canonical-fact`). What it found, and what was done:

- A stopped update kept a fact one of whose premises was no longer covered (52 of 2163 stopped writes). Fixed before the publish; 0 of 8239 after.
- A stopped update could leave a base fact out of the model. Fixed: every base fact is in the model or covered by a fact of it, except one left open against another base fact when nobody answers the `:store` signal.
- A why-not after earlier writes could name another core than the program made from nothing (about 250 of 44,000). Fixed: a why-not reads the model in model order.
- The report of a refused circular form did not end (protocol). Fixed.
- The three contract sentences corrected above.

**Known limits.**

- Cost of a write: retracting the middle edge of a ground chain is no faster than an evaluation from nothing, a complete write may derive again a fact whose premise had been covered by a lost fact (and is charged a step for it), and every write costs time in the size of the model, about a tenth of a full evaluation on the chain of 200. [constraint-logic-backend-datalog#3](https://github.com/egao1980/constraint-logic-backend-datalog/issues/3).
- A stopped program is not continued by a write that changes no base fact; the protocol reads the facts of the model before every write and trusts a backend's delta. [constraint-logic-protocol#5](https://github.com/egao1980/constraint-logic-protocol/issues/5).
- An evaluation from nothing that stops at an open `:store` question while it loads base facts leaves out the base facts after that one; a stopped update does not. Noted on constraint-logic-backend-datalog#3.
- Statistics are one record per backend object, and programs made without `:backend` share the default backend.
- Since 0.2.0 the report of a condition prints `#1=` labels for a rule with shared structure, as a compiled literal rule has. [constraint-logic-protocol#6](https://github.com/egao1980/constraint-logic-protocol/issues/6).
- For CL3: the covering pre-filter reads written bounds and is sound because a single-variable row of a canonical fact is reached by a point of the fact. That holds for the rational store and not for integer variables. Noted on [cl-stack#1195](https://github.com/egao1980/cl-stack/issues/1195).

**Demo.** `cl-stack-demos/harness/constraint-logic/`, sections 9 to 14, captured from a fresh process on the published versions.

## CL3 contract: constraint-logic-protocol 0.3.0, constraint-logic-backend-datalog 0.3.0

**Built and published** ([cl-stack#1195](https://github.com/egao1980/cl-stack/issues/1195)), see [As built (CL3)](#as-built-cl3). The text was sealed on 2026-12-25, before the build; the sentences the reviews found too wide are corrected where they stand, each marked. The CL0 and CL1 contracts stay in force. Where this section is silent, the sealed tests decide: `tests/kinds.lisp`, `tests/kinds-store.lisp` and `tests/conformance/kinds.lisp` of the protocol.

**What the owner said.** On the extension (2026-12-24): "3. yes add as an extension protocol that builds on top of logic and optimization" and "we can include optimization based on heuristics too into the design of both protocol". On a search stopped early: "On inexact optimization - have logical checker for "good enough"", "That could be simple interval of values as facts etc", "Acceptance criteria". On a proven solution: "Leave proven alone". On the four comparisons ordering two strings as well: "Confirm it". The owner also said that sealed tests stay as they are. (Corrected: this paragraph first gave the replacement of the version pin `the-systems-are-0-2-0` as approved by the owner. The approval came from the session coordinator, for pure version pins only, each in a test-only commit of its own.)

Everything else in this section is the lane's reading, for the owner's review. Three of the lane's first decisions did not survive the prototype and were decided again by the lane before the seal; they are listed under [Open with the owner](#open-with-the-owner-cl3) so that the review sees them.

### What CL3 adds

A variable of a rule or a fact may be declared an integer or a Boolean. The declaration is a constraint. Facts, answers, proofs, reasons and deltas carry it as they carry the other constraints, and every store question is answered over the integer points.

`constraint-logic-protocol` 0.3.0, new surface:

```
(:integer x)  (:boolean x)                       ; in any constraint list; x a variable or a constant
(make-store &key backend budget zero-one-backend) → linear-store
(store-zero-one-backend store) → an optimize-protocol backend | NIL
(store-optimize store constraints sense expression &key budget) → optimize-protocol solution
(fact-optimum fact sense expression &key store budget) → optimize-protocol solution
                                                 ; over the variables x, y for ?x, ?y (item 31)
```

and the feature `:integer-elimination` of `constraint-logic-unsupported`. `sense` is `:minimize` or `:maximize`; anything else is a `type-error`. No export of 0.2.0 changes its lambda list or its values.

### Kinds are constraints (D1, D2)

1. A kind declaration is written wherever constraints are written: `:where` of a rule, of a fact form, of `query`, of `assert-fact` and `update`, the constraints of `canonical-fact` and of every store function. `(:boolean x)` means `(:integer x) (>= x 0) (<= x 1)` and nothing else. A variable with no declaration is real, as in CL0.
2. A fact with integer variables stands for the ground atoms obtained by giving every variable a number that satisfies the constraints, integer variables taking integers. Real and integer variables may be together in one fact.
3. The argument is exactly one variable or constant. Anything else (a compound, no argument, two arguments, a dotted form) is `:malformed`, with the form CL0 carries for a malformed constraint there: the rule for `parse-rule`, the constraint list elsewhere. A number that is not a finite real is `:non-linear` with the declaration as the form, as in a comparison.
4. Over a constant, a declaration holds exactly when the constant is an integer (0 or 1 for a Boolean). Floats are read exactly: `2.0` is an integer. Over another number or over what is no number (a symbol, a string) it does not hold, and nothing is signalled. A declaration over a constant is decided on reading and asks no store.
5. A declaration makes its variable safe as a constraint does. `rule-constraints` and `rule-form` keep declarations as written, `:boolean` included.
6. The open positions and the static termination check do not read kinds. Counting up over the integers needs a budget as counting over the reals does.

### The canonical form (D3)

7. A fact with no integer variable, after declarations over constants are decided, takes exactly the CL0 path and asks the store exactly what 0.2.0 asks.
8. **Which variables are integers.** Those declared, and those an equality makes integers: in an equality that, scaled to coprime integer coefficients, has an integer right-hand side and exactly one variable that is not an integer variable, with coefficient 1 or -1, that variable is an integer variable too; repeated until nothing changes. So `y = x + 1` with `x` an integer makes `y` one, and `2y = 2x + 1` does not. (Added to the lane's first decision, which named the unit rule alone: see [Open with the owner](#open-with-the-owner-cl3), item 1.)
9. **Variables that are not in the pattern are eliminated exactly, or the fact is refused.** Real variables first, by projection of the rows that mention them. Then each integer variable, the first in first-occurrence order that passes one of these: it has one value by its own rows and is substituted; an equality over integer variables only, with an integer right-hand side after scaling and coefficient 1 or -1 on it, defines it, and it is substituted; the **unit rule**: every row that mentions it mentions integer variables only and, scaled to coprime integer coefficients with the right-hand side rounded to the integer the row then means, has coefficient 1 or -1 on it, and it is projected. When none passes: `constraint-logic-unsupported` with the feature `:integer-elimination` and the constraints as given as the form. No approximation and no enumeration in this slice. Why: the projection of the integer points of a set is not the set of integer points of its projection (`x = 2y`: `x` is even), and the store has no congruences. `store-project` has the same law and the same refusal.
10. **Emptiness is decided over the integer points**, before anything is eliminated. A set that has points and no integer point is `:infeasible`: such a fact is never derived, never a base fact (`:infeasible-fact`), never an answer.
11. **The two bounds of an integer variable of the pattern are the least and the greatest value it takes**, found by exact search over the constraints as given, and they are always written, also when other rows imply them. A real variable of a fact with integer variables gets the bounds it takes over the integer points, written as CL0 writes bounds. A variable with one value becomes that number in the pattern. An integer and a real variable that are always equal are one integer variable.
12. **Written form:** `(:integer v)` for each integer variable of the pattern, in first-occurrence order, never `:boolean` (a Boolean is written as an integer with the bounds 0 and 1); then, for each variable in that order, its lower and its upper bound; then the rows of several variables, as CL0 writes them, over the relaxation.
13. **Not unique.** The form is deterministic, and the canonical form of a canonical fact is itself. But two forms may stand for the same ground atoms: the rows of several variables are the relaxation's, not those of the integer hull (`2x + 2y <= 5` and `x + y <= 2` over non-negative integers). CL0's sentence "equal constraints exactly when the same ground atoms" holds in one direction only for facts with integer variables. `constrained-fact=` is what it was. Such two facts cover each other when their patterns match. (Corrected after the build: the sealed text said that they always do, and that the canonical form of a canonical fact is itself without a condition. Two variables that are equal at every integer point, but not in the relaxation, stay two: `|2x - 2y| <= 1` over the integers is `x = y`, and `(p ?x ?y)` with those rows and `(p ?x ?x)` stand for the same atoms, but the second does not cover the first. And the canonical form of a canonical fact is itself when its searches end: with an integer variable that has no bound, a search over the written rows may stay undecided where the one over the rows first given was decided.)
14. **Cost:** at most one search for emptiness and two for each variable of the pattern, 1 + 2k integer searches for k variables, each under the budget of the call; a variable that is eliminated costs no search; a set with no integer point costs one.
15. **Under a budget:** a search that ends without a proof leaves the fact undecided, status `:budget`. A point from a stopped search shows the fact is not empty; a bound it did not prove is not written.

### The store (D4)

16. `(make-store)` answers kinds, and its value is a `linear-store`: the class serves kinds itself. The position of a constraint in the list stays its id; a declaration has a position and is never a member of a core.
17. **Exact or undecided, never a guess**, over the integer points:
    - `store-satisfiable-p`: a point found decides yes, also from a stopped search; a proof decides no; a search stopped with neither is undecided.
    - `store-entails-p`: the relaxation is asked first, and when it entails the answer is true with its evidence and no search. Otherwise one search for the largest violation (for an `=`, which can be violated on two sides, up to two): a point that violates decides no, also from a stopped search, with the evidence `(:not-entailed :values point)`, a point of the constraints with integer variables integral; a proven bound that shows no violation decides yes, with no evidence; otherwise undecided.
    - `store-subsumes-p`: D5 below.
    - `store-bounds`: bounds over the integer points; `:bounds` only when both sides are proven, NIL on a side with no bound; `:infeasible`; otherwise `:budget`.
    - `store-sample`: an integer point, also from a stopped search.
    - `store-core`: rows that cannot hold together over the integer points, by `optimize-protocol:infeasible-core` with its `:budget`, the store's budget, handed to each of its searches. It returns under any finite budget. A row is left out only when the rest is proven empty within the budget, so a core may keep a row that a search without a budget would drop; when every search ends, the core is irreducible. When the constraints cannot be proven empty within the budget the values are NIL, NIL (budget 0: always). (Corrected after the build: this is for constraints in which a variable has a kind. With no kind the budget is not handed on, as in 0.2.0, by item 7; the sealed CL1 cases that answer `:store` signals at small store budgets rest on it.) It is asked of the exact backend, with the kinds the caller declared and no others: a variable that only an equality makes an integer is real once a core leaves the equality out. So with integer variables that have no bound a core can be undecided although `store-satisfiable-p` proves the constraints empty. The protocol has no loop of its own over `store-satisfiable-p` for this: `infeasible-core :budget` is optimize-protocol's, and the protocol requires the optimize-protocol release that has it (0.8.0).
    - `store-project`: item 9; the declarations of the variables kept come first.
18. **Undecided goes where it went in CL0 and CL1:** the status `:budget` or `decided-p` NIL from the store, the `:store` signal in evaluation and in writes, `store-value n` asks again with the budget `n`; unhandled, an evaluation stops and a write of a base fact signals `constraint-logic-undecided`. The budget is handed to each optimize-protocol operation as it is.
19. **Integer variables with no bound.** Every store question returns under a finite store budget, decided or undecided. With an integer variable that the constraints do not bound, a search may not end on its own (`2x - 2y = 1`); the budget stops it and the answer is undecided.

### Covering (D5)

20. `general` covers `specific` when the pattern of `specific` is an instance of the pattern of `general`, every declaration of `general` falls on an integer (0 or 1 for a Boolean) or on an integer variable of `specific` (declared, or made one by an equality), and every point of `specific` satisfies the constraints of `general`. A true answer means every ground atom of `specific` is one of `general`.
21. **Not complete in two cases** (corrected after the build: the sealed text named the first one only). Two variables of `specific` that are equal at every integer point but not in the relaxation are not accepted for one variable of `general` (item 13). And a real variable of `specific` that takes only integers for another reason (`2 <= x <= 2`) is not accepted for an integer variable of `general`. So a model may keep a fact whose atoms another fact has. "No fact of a model covers another" is about `fact-covers-p`, as before.
22. A kind that `specific` does not have is seen without a question to a backend. Otherwise covering asks the store once.
23. `holds-p` of a ground atom: the number at an integer variable's place must be an integer.

### Answers, proofs, reasons, deltas (D6)

24. Answers of `query` are canonical facts with their kinds; a declaration in `:where` of a query narrows the answer. `holds-p`, `explain`, `program-delta`, `apply-delta`, `delta-form` and `constrained-fact-form` keep their laws; a fact form with kinds reads back to the same fact when its searches end (item 13).
25. Every proof replays on a program with kinds: `proof-constraints` include the declarations the step added.
26. `why-not`, kind `:constraints`: the core cannot hold over the integer points and can with any one row left out. After its rows come the declarations of the variables that occur in them, each with its origin as a row has one: `((:integer ?t) :rule 0)`, `((:integer ?a) :premise 1 fact)`. A core over the relaxation alone would be wrong: the rows may hold together there.

### Booleans and the zero-one backend (D7)

27. The protocol never loads `optimize-protocol/sat`. A store may be given a second optimize-protocol backend, `(make-store :zero-one-backend b)`, in practice `(make-instance 'optimize-protocol/sat:sat-bridge-backend)`. A store that wraps another answers `store-zero-one-backend` with the other's.
28. **The rule.** An integer search goes to the zero-one backend exactly when the store has one and the question is 0-1: every variable of it is an integer variable that `:boolean` or its own single-variable rows keep within 0 and 1. A bound that only follows from rows of several variables does not count. Every other search, everything asked of the relaxation, every question with no kind and every core go to the store's exact backend. The zero-one backend is asked nothing else.
29. **The answer does not depend on which is used:** satisfiability, entailment, bounds, cores, the canonical form, models, deltas and proofs are the same with and without a zero-one backend. The point `fact-sample` picks, the unit of the budget and the time may differ.

### A search stopped early (D8)

30. Inside the store a stopped search is a witness or nothing (item 17). There is no tolerance anywhere.
31. `store-optimize` and `fact-optimum` give the caller the answer of the search itself: the solution object the optimize-protocol backend returned, untouched. `:optimal` is proven. `:feasible` has `solution-bound` and `solution-gap` when the search was stopped with a point. Then `:infeasible`, `:unbounded`, `:budget`. "Leave proven alone": nothing is rounded, and a `:feasible` solution is never made `:optimal`. A declaration over a constant that does not hold gives `:infeasible`. Without kinds it is the linear program. **The variables of the problem solved are not logic variables:** for each variable `?name` of the constraints and the expression, in the order of first occurrence, the problem's variable is the symbol `name`, the name without the question mark, interned in the variable's package. So `solution-value` and `solution-values` are asked and answered with `x` for `?x`. Why: acceptance reads a solution into logic-protocol facts, and its contract says that a name logic-protocol reads as a logic variable cannot be a constant.
32. `fact-optimum` checks the fact and the expression as `fact-bounds` does (a variable that is not the fact's is `:non-linear`). `fact-bounds` stays exact.
33. Whether a `:feasible` answer is good enough is the caller's, by `optimize-protocol/acceptance:judge` and its own criteria. The protocol does not depend on the acceptance system; its tests do. Sealed: a search stopped at a gap of 1 is accepted by the default criteria, by `*bounded-criteria*`, and by the purposes `(:at-most :gap 0 2)` and `(:at-most :gap 0 1)`; it is refused by `(:at-most :gap 0 1/2)` and by criteria whose goal is `(:status :optimal)`; a proven optimum is accepted by all of these. A stopped search with no bound is an answer and is not accepted by `*bounded-criteria*`. A point the backend gave that is none of the problem's is refused by the criteria, not by the store.
34. CL3 adds no objective to `query`.

### constraint-logic-backend-datalog 0.3.0

As far as can be said before the protocol is built. The conformance additions were run on the backend's 0.2.0 sources with a throwaway prototype of this protocol: of the 62 new cases, 60 pass unchanged and 2 fail.

35. **Why-not** (item 26): 0.2.0 lists the rows of a core and not the declarations. The two cases `why-not-lists-the-kinds-of-a-core-after-its-rows` and `why-not-lists-the-kind-a-premise-declares` are the backend's work.
36. **The pre-filter of covering and the bounds check in joins stay on.** They read written bounds, and item 11 makes a written bound of a fact with integer variables a value the fact takes. Sealed: 12 integer slots joined with themselves ask the store at most 320 times (measured 252 on the prototype). (Found after the build: that join has two different variables tied by an equality, so the bounds check in joins has nothing to cut in it and the case does not show whether the check works. The backend's `tests/review-cl3.lisp` has cases that do.)
37. **Zero-one.** A program whose every question is over Booleans sends every integer search to the zero-one backend and none to the exact one; a question that is not 0-1 goes to the exact one.
38. **Both stores, one model.** Fixed and generated programs give the same facts on a store with and without a zero-one backend.
39. A rule whose head leaves out an integer variable that cannot be eliminated exactly stops the evaluation with `:integer-elimination`. (Added after the build: whether an evaluation meets such a fact can depend on the order of the rules and of the writes, because a wider fact that can be eliminated may cover it first. So a write can succeed where an evaluation from nothing refuses. When both answer, the models are the same.)
40. The backend's sealed case `the-backend-needs-the-protocol-0-2-0` is a version pin of the same kind as the protocol's and is replaced in the same way. The backend's test system gets `optimize-protocol/sat` and its two SAT systems through the conformance system.

### Conformance (CL3)

`tests/conformance/kinds.lisp`, 62 cases beside the 371. The oracle is brute force and shares nothing with the store: constraints with kinds are evaluated on points of a half-integer grid, and each program has a grounded plain-Datalog twin whose facts say what holds.

- Fixed: integer slots of windows and their join, on both stores; a set with points and no integer point; a kind on a constant; an integer with no upper bound; real and integer variables together (a count of pieces and a real weight), on both stores; a schedule with integer start slots and a Boolean choice of machine, on both stores; the refusal; the two why-not cases; covering; the two cost cases; routing.
- Generated: 12 programs against the oracle, 8 programs compared between the two stores.
- Writes: the CL1 oracle (every write compared with a program made from nothing) on integer points of intervals, 16 generated sequences on programs with kinds and 8 on the schedule.

The whole suite, 433 cases, takes about 15 s on backend 0.2.0 with the prototype, on the lane's machine; the protocol's own 420 cases about 1 s.

### Where we follow or differ (D10)

No source was opened in this lane. Each paragraph is from what the author knows of the systems and their manuals, and none claims a reading.

- **CLP(FD) and CLP(Z)** (SWI-Prolog, SICStus): propagation and labeling. An answer may carry residual constraints and is not decided until its variables are labeled. Here every store question is decided or said to be undecided, and variables are eliminated, not labeled.
- **MiniZinc, Gecode:** a model is solved for one assignment, the best one when there is an objective. There are no rules and no projection. Choosing a solver for a model is what the zero-one backend is here, with the law that the answer is the same.
- **ECLiPSe `ic`:** integer and real intervals are propagated together, and the propagation is incomplete by design. Here a written bound is a value the fact takes.
- **Constraint databases** (Kanellakis, Kuper, Revesz): evaluation in closed form needs quantifier elimination in the constraint class. Linear constraints over the integers are not closed under projection without congruences (Presburger), hence item 9 and its refusal. Revesz's integer gap-order programs terminate; the static check does not recognise the class, as it does not recognise dense order in CL0.

### For the next slice (CL2)

- `(:minimize e)` in a query is `fact-optimum` over an answer. The seam is the solution object: status, bound and gap are what acceptance criteria read.
- An objective over a fact that needed `:integer-elimination` cannot be asked, because the fact is not made. Enumeration or congruences are a follow-up, not CL2's.
- Acceptance reads the solution as it is (item 31): an objective in a query hands the caller a solution that `judge` takes.

### Open with the owner (CL3)

No sealed CL0 or CL1 expectation changes beyond the two version pins, which the session coordinator approved (not the owner): `the-systems-are-0-2-0` in the protocol's `tests/review2.lisp` is now `the-systems-are-0-3-0`, and `the-backend-needs-the-protocol-0-2-0` in the backend's `tests/review.lisp` is now `the-backend-needs-the-protocol-0-3-0`, each in a test-only commit of its own.

Three of the lane's first decisions were changed by the lane when the prototype showed they could not hold as written. None was the owner's sentence. They are listed for the review:

1. **Integers by equality, and elimination by a defining equality** (items 8 and 9). The first decision named the unit rule alone. The sealed CL0 conformance helper that replays a proof step ties a premise's variables to the rule's by equalities such as `?a = ?premise-1`, with the rule's variable undeclared; under the unit rule alone such a step is refused, and CL0's law that every proof replays could not hold on a program with kinds. Both additions are exact.
2. **`store-core` under a budget** (item 17). The first decision asked for cores through optimize-protocol's `infeasible-core`, which in 0.7.1 takes no budget; on an integer problem its searches may then not end (five rows over two integer variables exhaust the heap). That is a gap of optimize-protocol and is closed there: `infeasible-core` gets `:budget`, handed to each solve, and drops a row only when the rest is proven infeasible within it. `store-core` is that function with the store's budget, and the protocol requires the release that has it (0.8.0).
3. **Acceptance reads the solution** (items 31 and 33). `judge` refuses a solution whose variables are logic variables, as its contract says. So `store-optimize` and `fact-optimum` solve over the names without the question mark, and the sealed cases judge their answers.

### As built (CL3)

**Published.** `constraint-logic-protocol` 0.3.0 (requires `optimize-protocol` 0.8.0) and `constraint-logic-backend-datalog` 0.3.0 (requires the protocol 0.3.0). Built with team-solve, the protocol first, then the backend on the published protocol.

**Tests.** The protocol's own: 432 (352 before). The conformance suite: 433 (371 before; the 249 update cases are unchanged). The backend's own: 130 (90 before). All pass in a fresh process with `cl-repo.cmd test`, on SBCL 2.6.11, Windows x86-64, with optimize-protocol 0.8.0. The demo ran on 0.9.0.

**No CI leg ran.** The test workflows are switched off by the owner.

**Three readings of the lane that a user notices**, for the owner's review:

1. **The unit rule and its refusal (item 9).** A rule may leave out an integer variable only when that is exact. `?t = 30 * ?s` with `?s` left out is refused with `:integer-elimination`, because "a multiple of 30" cannot be written in the store. The way out is to keep the variable in the head.
2. **Canonical forms are not unique for facts with integer variables (item 13).** Two facts with the same atoms may be written differently, so `constrained-fact=` can say no where the atoms are the same.
3. **Covering is incomplete in two cases (item 21):** a real variable that takes only integers, and two variables equal at every integer point but not in the relaxation. A model may then keep a fact whose atoms another fact has. No atom is wrong or missing.

**What the reviews found.** Each repository had an independent review on generated input, against an oracle that shares no code with the store.

- Protocol: 12,000 constraint systems through every store function, 11,000 through the canonical form, 12,472 covering answers, budgets 0 to 50, 3000 systems without kinds compared with 0.2.0 call by call. One wrong answer: a core could leave out the equality that makes a variable an integer. Fixed before the publish.
- Backend: about 25,000 programs with 98,000 writes on the exact store and on the SAT bridge, 37,000 why-nots. No wrong model, delta, proof or reason came from a kind. The bounds check in joins had been lost while this slice was built, with right answers and too many store calls. Fixed before the publish.
- Older than this slice: a built-in or a ground negation written before the atom that fixes its number lost facts, in 0.2.0 too. Fixed in 0.3.0 ([constraint-logic-backend-datalog#5](https://github.com/egao1980/constraint-logic-backend-datalog/issues/5)).
- Two defects in the why-not of 0.2.0 that kinds bring out: a kind that failed on a constant gave an empty core, and a core the store left undecided was reported as `:incomplete`. Fixed.

**Measured** (seconds, least of three on a shared machine; from nothing / one write):

| Program | Store calls | Integer searches | Exact store | SAT bridge |
|---|---|---|---|---|
| Schedule, 8 jobs | 74 / 11 | 56 / 8 | 0.0019 / 0.0004 | 0.0020 / 0.0005 |
| Schedule, 16 jobs | 152 / 7 | 120 / 6 | 0.0045 / 0.0005 | 0.0049 / 0.0005 |
| Schedule, 32 jobs | 307 / 7 | 242 / 6 | 0.0091 / 0.0008 | 0.0098 / 0.0009 |
| Booleans only, 32 | 463 / 15 | 461 / 15 | 0.0180 / 0.0021 | 0.0272 / 0.0024 |

These were taken before the bounds check of joins was repaired; the store calls of the first three can only be fewer now. The SAT bridge was not faster on any of them. A canonical fact with 8 integer variables takes 17 searches and 1.7 ms; with 8 Booleans 1.6 ms on the exact store and 14.7 ms on the bridge. A join of 48 by 48 intervals asks the store 144 times, of integer ones 576 times. The closure of the CL1 table is unchanged: 44 / 152 / 560 store calls.

**Known limits.**

- With integer variables that have no bound, a question can stay undecided at every budget: a core of a set proven empty, and the reading back of a canonical fact (1 of 1202 generated facts; none of 6243 with bounded integer variables). The search is branch and bound's: [optimize-backend-simplex#12](https://github.com/egao1980/optimize-backend-simplex/issues/12). A handler that answers `store-value` for ever on such a question does not end.
- The order of rules and writes can decide whether `:integer-elimination` refuses (item 39).
- `store-optimize` and `fact-optimum` cannot be asked over a variable named `?nil`, `??x` or an uninterned one.
- A fact form that is circular through a car exhausts the stack: [logic-protocol#39](https://github.com/egao1980/logic-protocol/issues/39).

**Demo.** `cl-stack-demos/harness/constraint-logic/`, sections 15 to 20, captured from a fresh process on the published versions: whole slots and a choice of machine, the SAT bridge, a write, a why-not that needs the kind, an optimum proven and one stopped early and judged by acceptance criteria, the refusal.

## CL2 contract: constraint-logic-protocol 0.4.0, constraint-logic-backend-datalog 0.4.0

Queue item [cl-stack#1210](https://github.com/egao1980/cl-stack/issues/1210). **Built and published**, see [As built (CL2)](#as-built-cl2). The CL0, CL1 and CL3 contracts stay in force. Where this section is silent, the sealed tests decide: `tests/optima.lisp` and `tests/conformance/optima.lisp` of the protocol.

**What the owner said.** On heuristics and early stops: "we can include optimization based on heuristics too into the design of both protocol"; "On inexact optimization - have logical checker for "good enough""; "Acceptance criteria"; "Usually numerical optimization engines optimise for a specific set of values to be maximum or minimum, they can give suboptimal solution but that solution can be still acceptable for original purpose of optimization"; "Criteria for coarseness should be relative to expected estimate"; "Leave proven alone". The order of the slices is the owner's too. Everything else in this section is the lane's reading, for the owner's review; the ones a user notices are under [Open with the owner](#open-with-the-owner-cl2).

### Two questions

1. An objective can be asked of a query in two ways, and they are different questions.
   - **Of each answer:** "for every panel and slot, how wide can the panel be?" One optimum per answer. `query-optima`.
   - **Of the whole relation:** "which panel in which slot is widest, and how wide?" One optimum over all ground atoms the query answers. `query-best`.
2. `constraint-logic-protocol` 0.4.0, new surface:

   ```
   (query-optima program pattern objective &key where soft levels budget) → optima, complete-p
   (query-best   program pattern objective &key where soft levels budget) → best-answer

   objective ::= (:minimize e) | (:maximize e) | NIL            ; NIL only with :soft
   soft      ::= ((:constraint id relation :strength strength)…) ; optimize-protocol's form
   strength  ::= level | (level weight)                          ; not :required: that is :where's
   levels    ::= NIL | (level…)                                  ; strongest first; NIL: (:strong :medium :weak)

   optimum                       (optimum-answer o)   → constrained fact, the answer
                                 (optimum-solution o) → optimize-protocol solution, as the backend gave it
                                 (optimum-atom o)     → ground atom, the answer at the solution's point | NIL
                                 (optimum-form o)     → plist
   best-answer                   (best-answer-solution b)   → optimize-protocol solution, for the whole relation
                                 (best-answer-optima b)     → the optima that attain it, in query order
                                 (best-answer-undecided b)  → the optima that might beat or equal it, in query order
                                 (best-answer-complete-p b) → boolean
                                 (best-answer-form b)       → plist

   (fact-optimum fact sense expression &key store budget soft levels)      ; two new keys
   (store-solve store constraints objective &key soft levels budget) → solution   ; generic function
   ```

   and two features of `constraint-logic-unsupported`: `:strengths` and `:variable-name`. No export of 0.3.0 changes its values; `query` has no objective and is what it was.

### The question

3. `pattern` and `:where` are those of `query`. The variables of `e` and of the soft relations are variables of `pattern`; any other is `:non-linear`, as in `fact-optimum`, with the expression or the relation as the form.
4. `:where` decides which atoms answer; `:soft` only ranks them. A soft constraint never removes an answer.
5. **What is refused.** An objective that is none of the three forms (`:lex` included), and NIL without a soft constraint: `:malformed`, with the objective as the form. In `:soft`: a list that is no proper list, `:malformed` with the list; an element that has not the form above, whose id is not a symbol other than NIL or is a logic variable, whose id occurs twice, whose strength is `:required` or a level that is not among the levels, or whose weight is not a finite positive real: `:malformed` with the element. A kind declaration is no relation. A strict relation is `constraint-logic-unsupported`, `:strict-inequality`, one that is not linear `:non-linear`, each with the relation. A malformed `:levels` is `:malformed` with the levels. Everything is checked before any answer is computed, also when there is none.
6. The ids are symbols because the solution's rows have the position of a constraint as their id, and because an id is what `solution-violations` and acceptance facts name.
7. **A variable that cannot be named in a problem.** The variables of a solution are named without the question mark (CL3, item 31). A variable of `pattern` with no such name, or one acceptance cannot read (`?nil`, `??x`, an uninterned one, and the second of two that get one name, as `a::?list` and `b::?list`, both `cl:list`), is refused by both functions with the feature `:variable-name` and the variable as the form, before any answer is computed. (`fact-optimum` is as CL3 left it.)
8. **Only numbers are optimised.** An answer that has a symbol or a string where the objective or a soft relation has a variable is left out, by both functions, as an answer is whose `:where` meets a non-number.

### Each answer: `query-optima`

9. The value is a list with one optimum for each answer of `(query program pattern :where where)`, less those of item 8, in the order of `query`; the second value is `query`'s, `complete-p`.
10. `optimum-answer` is the answer. `optimum-solution` is what optimize-protocol answered for the objective over the constraints of the answer, untouched: `:optimal`, `:feasible` with `solution-bound` and `solution-gap` when it has them, `:unbounded`, `:budget`. A variable of the pattern that has one value in the answer is that number in the problem; of two that are equal in the answer the first stands for both. So a solution may have fewer variables than the pattern.
11. `optimum-atom` is the pattern of the answer at the point of the solution; a variable the problem does not mention, which is free, is 0, as in `fact-sample`. NIL when the solution has no values. `holds-p` is true of it.
12. **A ground answer asks no backend.** Its solution is `:optimal`, with the objective and the violations at the only point there is. So a program that uses no constraint can be asked for optima with no optimize backend loaded.
13. **Budget.** `:budget`, or the store's, is the budget of each search; a question with strengths is several, one for each stage. A search that ends early is an answer with a status, not an undecided question: there is no `:store` signal for it. optimize-protocol's `optimize-budget-exceeded` with `store-value` is signalled as by any solve. The questions `query` itself asks signal as in `query`.

### The whole relation: `query-best`

14. **Definition.** The question is the optimum over the union of the ground atoms of all answers (item 8 applied): lexicographically the totals of the levels, strongest first, then the objective in its sense. `best-answer-solution` is a solution of that question and its status says what is proven of the *relation*, not of one answer:
    - `:optimal`: no atom of the relation is better. Proven.
    - `:feasible`: the best atom known; something better is not excluded. `solution-bound` is a proven bound over the relation when there is one.
    - `:unbounded`: proven.
    - `:infeasible`: the relation has no atom that answers, those left out by item 8 not counted. Only when that is certain: the program is complete and no answer was left undecided.
    - `:budget`: no point is known, and `:infeasible` is not certain. Answers whose searches stopped with nothing are among the undecided.
15. **What counts as proven.** An answer whose optimum is not proven, or an answer that may be missing (`complete-p` NIL), can hold something better, unless its bound excludes it: an unproven answer with a bound cannot be better than its bound, and nothing is better than an unbounded objective with every level at 0, or than every level at 0 when there is no objective. So the best is `:optimal` when one answer is proven and the bounds of the unproven others are no better than it; and it is only `:feasible` when the program stopped at its budget, although every answer that was derived is proven. An answer is *proven* when its solution is `:optimal`, or `:feasible` with a point as good as its bound (a gap of 0; every level at 0 when there is no objective). A solution that is not exact (`solution-exact-p`) proves nothing here, and its bound is not read.
16. **The bound.** With one objective, no soft constraint and `complete-p` true: the best of the values of the proven answers and the bounds of the others, when each of the others has one. Otherwise NIL. optimize-protocol has no bound for a problem with soft rows, so an unproven best with strengths has none.
17. **The solution object.** When the status is `:optimal` or `:unbounded` and the first *proven* one of `best-answer-optima` (item 15: an inexact solution proves nothing) has a solution with that status, it is that solution (`eq`). Otherwise it is made for the problem of the answer it comes from, with the status and the bound of the relation: a proven optimum of *one* answer is not handed out as one of the relation. With no answer to take a problem from, the problem has the objective and the soft constraints over the variables they mention and, for `:infeasible`, the row `(<= 0 -1)` that `store-project` writes for what cannot hold. There is always a solution, so `judge` can always be asked.
18. **Ties.** `best-answer-optima` has every optimum whose point is as good as the best known, not one of them; the list is empty for `:infeasible` and `:budget`. For `:unbounded` it has the unbounded ones. Two answers may have ground atoms in common, so the same atom may be there twice.
19. **Undecided.** `best-answer-undecided` has every optimum that is not proven and may hold an atom better than *or as good as* the best. So `:optimal` with undecided optima means: the value is proven, the list of ties may lack one. A `:feasible` optimum can be in both lists. An answer that `query` could not decide, or a fact that was not derived, is in no list: `best-answer-complete-p` is NIL then, the second value of `query`.
20. **Unbounded, with strengths.** An answer whose objective has no bound is the best only if no other answer has lower totals: a level comes before the objective in the relation as in one problem. The totals of such an answer are found by asking it once more, with the soft constraints and no objective. When its being unbounded does not make it the proven best, the solution of the relation is `:feasible` at the point of that second question, a variable it does not mention being 0.

### Strengths

21. A strength belongs to the question, not to the program. A rule or a fact has no soft constraints: a derived fact would then hold "preferably", covering, negation and deltas would need a meaning for that, and the brief leaves soft rules to a later slice.
22. The meaning is optimize-protocol's: the total of a level is the sum of weight times violation, totals are minimised strongest level first, then the objective. No amount of a weaker level outweighs a stronger one, in one answer and across the answers of a relation.
23. `solution-violations` of a solution has the ids and the amounts of the soft constraints that do not hold at its point. An `:unbounded` solution has no point and so names none, also when some cannot hold; the same question with the objective NIL has them.
24. `store-solve` is the one question behind both functions: the solution of `objective` (NIL for none) and `soft` over `constraints`, with the variables named as `store-optimize` names them. On a store of another class it is `store-optimize` when there is an objective and no soft constraint, and otherwise signals `constraint-logic-unsupported` with the feature `:strengths` and the soft constraints as the form. This is the one refusal that is not made before the answers are computed (item 5): it comes when the first answer that is not ground is asked. `linear-store` asks `store-optimize` in the same case.
25. **A question with a soft constraint goes to the store's exact backend**, also when it is 0-1 and the store has a zero-one backend: the stages of optimize-protocol add real error variables, which are not 0-1. The answers do not depend on the zero-one backend, as in CL3.

### Good enough

26. Neither function has a tolerance or criteria of its own. A caller judges `optimum-solution` or `best-answer-solution` with `optimize-protocol/acceptance:judge` and its own criteria: `(:at-most :gap 0 2)`, the goal `(:status :optimal)`, a limit on a soft row by its id. For the relation the gap is the relation's (item 16). The protocol does not depend on the acceptance system.

### Answers as data

27. `optimum-form` is `(:answer FORM :atom ATOM :status S :value V :bound B :gap G :violations ((id . amount)…))`, `FORM` as `constrained-fact-form` gives it, the others NIL when there is none. `best-answer-form` is `(:status S :value V :bound B :gap G :complete-p C :optima (…) :undecided (…))` with the forms of the optima. Both print and read back.
28. **An optimum is of the program as it was.** A delta carries facts and no optima, and a write changes neither an optimum nor a best answer that was handed out. Ask again after a write; `delta-added` and `delta-removed` say whether the relation changed.

### constraint-logic-backend-datalog 0.4.0

29. The two questions are the protocol's, over the model a backend keeps; a backend has nothing to add. 0.4.0 requires the protocol 0.4.0 and passes its conformance suite, whose oracle for the new cases is brute force over a grid of points.

### optimize-protocol

30. The floor stays 0.8.0. 0.9.0 adds one macro, `with-solution`, which signals for a status without values where this protocol hands statuses on; nothing here uses it. The suites run on 0.9.0, which the resolver picks.

### Seam for CL4

31. Every optimisation of a query goes through `store-solve` and comes back as an optimize-protocol solution, and `query-best` reads only status, exactness, values and bound. A heuristic backend answers `:feasible` or `:budget`; item 15 then gives `:feasible` for the relation with no change here.

### As built (CL2)

**Published.** `constraint-logic-protocol` 0.4.0 (requires `optimize-protocol` 0.8.0) and `constraint-logic-backend-datalog` 0.4.0 (requires the protocol 0.4.0). The protocol was built with team-solve; the backend needed the new floor only.

**Tests.** The protocol's own: 539 (432 before). The conformance suite: 505 (433 before). The backend's own: 130. All pass in a fresh process with `cl-repo.cmd test`, on SBCL 2.6.11, Windows x86-64, with optimize-protocol 0.9.0. **No CI test leg ran:** the workflows are switched off by the owner.

**What the review found.** An independent review asked about 133,000 generated questions against an exact oracle of its own (vertices of the arrangement of the rows, integers enumerated): 38,000 as they are, 48,000 with searches stopped or made inexact at random, 24,000 on programs stopped at a step budget, 23,000 under small search and store budgets, 900 over Booleans with and without the SAT bridge. No wrong value, status, bound, tie or undecided list. Two limits of that check: a question with strengths and an unbounded answer was checked under interference for soundness only, and 159 interfered questions ended in an error of which four were looked at (three were optimize-protocol's own error for a stage that contradicts an inexact earlier one, one the oracle's). Fixed before the publish: a weight and a pattern that are circular lists did not return (the pattern in `query` and `holds-p` of 0.3.0 too); now `:malformed`. The contract was made precise in items 7, 13, 14, 17, 23 and 24.

**Measured** (backend solves / seconds, least of three on a shared machine):

| Answers | `query` | `query-optima` | `query-best` | `query-best`, one soft constraint |
|---|---|---|---|---|
| 100 ground | 0 / 0.0012 | 0 / 0.0019 | 0 / 0.0017 | 0 / 0.0021 |
| 1000 ground | 0 / 0.179 | 0 / 0.180 | 0 / 0.171 | 0 / 0.178 |
| 10 constrained | 60 / 0.0005 | 70 / 0.0006 | 70 / 0.0006 | 90 / 0.0009 |
| 100 constrained | 600 / 0.011 | 700 / 0.011 | 700 / 0.010 | 900 / 0.013 |
| 300 constrained | 1800 / 0.056 | 2100 / 0.063 | 2100 / 0.065 | 2700 / 0.074 |

One solve for each constrained answer, three with one soft constraint, none for a ground one. The quadratic part is `query`'s own.

**Known limits.**

- An unproven unbounded answer with strengths gives `:feasible` at a point of the second question (item 20). Another answer with the same totals may have a point with a better known objective; the unbounded one is still at least as good.
- The violations of an `:unbounded` solution are not in it (item 23).
- `query-best` asks every answer. It does not use the best known so far to skip or cut a search.
- A form circular through a car, or nested 100,000 deep, exhausts the stack: [logic-protocol#39](https://github.com/egao1980/logic-protocol/issues/39).

**Demo.** `cl-stack-demos/harness/constraint-logic/`, sections 21 to 24, captured from a fresh process on the published versions: both questions, ties, a write, strengths by level, a relation proven and one stopped early and judged, a stopped program, no optimum, refusals.

### For the next slice (CL4)

- **A heuristic backend** plugs in below `store-solve`: a store of another class with a method on it, or an optimize-protocol backend in a `linear-store`. `query-best` reads status, exactness, values and bound of what comes back and needs no change for `:feasible` and `:budget`.
- **It must not say `:infeasible`** when it found nothing. An answer of `query` is never empty, so `query-best` does not believe it and lists the answer as undecided, but `optimum-solution` hands it to the caller as it came.
- **Do not assume** that an objective is there (NIL with soft constraints), that a solution has every variable of the pattern (item 10), that a bound comes with strengths, or that `store-optimize` is called when there are soft constraints.
- **Which backend a question goes to is not a choice of the question yet.** The store has an exact and a zero-one backend; a question with strengths always goes to the exact one (item 25). A heuristic backend needs a place in that rule, or a key of the question: the owner's to settle.
- **Widening** makes facts that may hold too much. An optimum over an `:approximate` fact is then a bound and not an attained value: `:optimal` must not be said of it, `optimum-atom` may not hold, and `query-best` needs a third state beside `complete-p`, which today means only that something may be missing.
### Open with the owner (CL2)

Readings a user notices. None is the owner's sentence.

1. Two functions rather than a key of `query`, and their names.
2. Strengths in the question only (item 21).
3. An answer with a non-number under the objective is left out in silence (item 8).
4. A stopped program never has an `:optimal` best (item 15), although every answer it has may be proven.

No sealed expectation changes beyond the two version pins, which the session coordinator approved (not the owner): `the-systems-are-0-3-0` is now `the-systems-are-0-4-0`, and the backend's `the-backend-needs-the-protocol-0-3-0` is now `the-backend-needs-the-protocol-0-4-0`.

## Slices

| Slice | Delivers | Needs |
|-------|----------|-------|
| **OP7** | optimize-protocol minor: `project`, `entails-p`, `implied-bounds`; on the simplex backend. **Built (2026-12-25):** `optimize-protocol` 0.6.0 and `optimize-backend-simplex` 0.3.0. For CL0: `store-entails-p` is `entails-p` (its evidence names the row ids, for `explain`); `store-project` is `project`, whose result is canonical, so two answers are the same exactly when their `problem-form`s are `equal` (subsumption of one by another is `entails-p` per row); `fact-bounds` is `implied-bounds`; give projections a `:budget`. With integer variables all three answer about the relaxation (CL3). See [optimize.md](optimize.md#op7-contract-optimize-protocol-060-optimize-backend-simplex-030) | OP0 |
| **CL0** | **Shipped:** `constraint-logic-protocol` 0.1.1 (after 0.1.0) and `constraint-logic-backend-datalog` 0.1.0: `:where`, constrained facts, `query`, `holds-p`, bounds and samples, `explain`, `why-not`, subsumption, the static termination check, the step budget and the size limit. Demo. See [As built](#as-built) | OP7; logic-protocol |
| **CL1** | **Shipped:** `constraint-logic-protocol` 0.2.0 and `constraint-logic-backend-datalog` 0.2.0: `update` as one write, deltas as data (`program-delta`, `apply-delta`, `delta-form`), `backend-update` and the capability `:incremental`, the backend evaluating every write on a complete program from the change, the covering pre-filter and the join index. Demo. No optimize session. See [As built (CL1)](#as-built-cl1) | CL0 |
| **CL2** | **Shipped:** `constraint-logic-protocol` 0.4.0 and `constraint-logic-backend-datalog` 0.4.0: `query-optima` (the optimum of each answer), `query-best` (the optimum of the relation, with what is proven of it, ties and undecided answers), soft constraints by strength in both and in `fact-optimum`, `store-solve`. Demo. See [As built (CL2)](#as-built-cl2) | CL0; OP1 |
| **CL3** | **Shipped:** `constraint-logic-protocol` 0.3.0 and `constraint-logic-backend-datalog` 0.3.0: integer and Boolean variables as constraints, store questions over the integer points, the zero-one backend, `fact-optimum`. Demo. See [As built (CL3)](#as-built-cl3). OP3 is built (2026-12-25: `optimize-protocol` 0.5.0, `optimize-backend-simplex` 0.2.0): `:integer` and `:boolean` variables by branch and bound on the simplex backend, 0-1 problems on the bridge `optimize-protocol/sat`, the status `:feasible` with a bound for a search stopped early; cores of integer problems are irreducible through the default method, at one search per dropped row. See [optimize.md](optimize.md#as-built-op3-2026-12-25). For a store too large to search exactly, a point may come from a heuristic run (OP8, built): `:feasible` or `:budget`, never "no solution" | CL0; OP3 (built) |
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

1. **The name:** `constraint-logic-protocol`, or `clp-protocol`? **As built:** `constraint-logic-protocol`, nickname `stack-clp`. The lane's reading 1; both systems are published under it.
2. **Negation of constrained facts:** needed, or is ground-only enough for the uses in sight? **As built:** CL0 has negation of ground atoms only (reading 2) and refuses the rest. Whether more is needed stays open.
3. **The first real consumer:** the composition check in ui-protocol, or policy analysis?
4. **Order:** before or after OP1 and the layout slice? **As built:** CL0 needed OP7 only and was built on it. The order of CL1 and CL2, which need OP1, against the layout slice stays open.
