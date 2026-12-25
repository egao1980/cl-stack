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

Plain Datalog always terminates. With linear constraints and recursion that is no longer true in general: a recursive rule can derive ever tighter or ever wider constraint sets. **Checked against sources (2026-12-25, lane `clp-cl0-5e8c`); what was confirmed and what was not is in [Termination: what the sources say](#termination-what-the-sources-say).**

So the protocol states what it guarantees:
- **Subsumption.** A new constrained fact that one existing fact already covers is dropped. This makes many recursive programs terminate, not all.
- **Non-recursive use of constraints always terminates.** A program in which no constraint variable flows through a recursive cycle is checked statically and needs no budget.
- **Otherwise a budget.** Evaluation of a recursive constrained component runs under a step budget; running out signals `constraint-logic-budget-exceeded` and returns what was derived, marked incomplete. No silent approximation.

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

- **Optimisation in queries (CL2).** `(:minimize e)` over an answer may run on a heuristic backend of optimize-protocol (a non-linear or black-box objective, or a deadline). The answer then says `:feasible`, not `:optimal`, with the gap when a bound is known.
- **Widening, to finish what would not terminate.** For a recursive constrained stratum, in place of stopping at the budget: after a set number of rounds a growing family of constraint sets is replaced by one that covers them all (a bounding box, or the convex hull). Evaluation then terminates. The result is an over-approximation and is marked `:approximate`: everything that holds is in it, some things in it may not hold. Opt-in per program, never silent.
- **Search order.** Which rule and which join come first, which constrained facts to try to subsume first: heuristics that change the time, never the answer. Tunable, with deterministic defaults.
- **Samples.** `fact-sample` returns one solution; a preference (nearest to a given point, most central) is an objective, exact or heuristic.
- **Soft rules (later, if a consumer needs them).** Rules with weights whose total violation is minimised: this is where a heuristic search over which rules to give up belongs. Not in CL0–CL3.

## With the rest

- **OP4 stays.** `logic-protocol/optimize` (rules derive a problem's constraints as facts; the solution may come back as facts between strata) is the simple bridge and covers layout as planned. This protocol is for reasoning *about* ranges: which compositions can fit at all, for which window sizes a layout is feasible, what a part's interface must guarantee.
- **ui-protocol.** Candidate uses, none committed: the composition check ("do these parts' required constraints fit together for every window width in the view class?") as a query; breakpoints derived instead of declared ("the widths at which the sidebar no longer fits").
- **policy-protocol.** Numeric conditions in policies today compare known values. With this, "may spend up to the remaining budget" can be analysed for ranges of values, which [agent-policy](agent-policy.md) lists as needing more than the finite domain.
- **SAT.** Boolean structure over constraint atoms beyond what rules give is SMT and stays out; CL3 covers integer and Boolean variables through optimize-protocol.

## CL0 contract: constraint-logic-protocol 0.1.0, constraint-logic-backend-datalog 0.1.0

Queue item [cl-stack#1192](https://github.com/egao1980/cl-stack/issues/1192). Where this section differs from the sketch above, this section decides for 0.1.0. The tests in `constraint-logic-protocol/tests` and `constraint-logic-protocol/conformance` are the specification where this text is silent.

**What the owner said** (2026-12-24): asked "can constraints be datalog?", then "3. yes add as an extension protocol that builds on top of logic and optimization"; "use full power of Lisp, datalog, sat etc"; "steer towards recomposable dynamic applications and AI agent interaction"; "we can include optimization based on heuristics too into the design of both protocol"; "On inexact optimization - have logical checker for "good enough"".

**The reading this contract builds on** (the lane's, for the owner's review; only the sentences above are the owner's):

- **Exact.** The store is an exact optimize-protocol backend. There is no tolerance anywhere in this slice.
- **Everything is data.** Rules, constrained facts, proofs, reasons and cores are lists and readers an agent can produce and read; nothing is answered by a printed text alone.
- **The protocol owns what every backend must agree on:** the reading of rules, the canonical form of a constrained fact, when one fact covers another, the static analysis, the store. A backend owns the evaluation.
- **Seams, not features,** for CL1 to CL4: named below under "For the next slices".

### Systems

- `constraint-logic-protocol` 0.1.0 (package `constraint-logic-protocol`, nickname `stack-clp`; `src/`). Depends on `logic-protocol` (0.9.0 or later) and `optimize-protocol` (0.6.0 or later) and uses only what they export. No backend of either family is loaded by it. The package uses neither protocol's package: `make-program`, `query`, `explain`, `project` and others exist there too.
- `constraint-logic-protocol/conformance` (package of that name; `tests/conformance/`): `(run-conformance backend) → boolean`, the suite every backend runs on itself. It depends on `logic-backend-datalog` and `optimize-backend-simplex`, which are its oracles.
- `constraint-logic-protocol/tests` (`tests/`): the protocol's own tests, on a stand-in backend where one is needed. Depends on `optimize-backend-simplex`.
- `constraint-logic-backend-datalog` 0.1.0 (its own repository; package of that name). Depends on `constraint-logic-protocol`, `logic-protocol`, `optimize-protocol` and `optimize-backend-simplex`. Loading it sets `*constraint-logic-backend*` to a `datalog-backend` when it is NIL, so `(asdf:load-system "constraint-logic-backend-datalog")` is enough to run a program.

### Terms and rules

Terms are logic-protocol's: an atom is `(relation arg…)`, a constant is a string, a rational (a float is read exactly), a keyword or a symbol, a variable is a symbol that starts with `?`.

```
rule        ::= (rule HEAD :- literal…)
literal     ::= atom | (not atom) | builtin | (:where constraint…)
builtin     ::= (= a b) | (/= a b) | (< a b) | (<= a b) | (> a b) | (>= a b)
constraint  ::= (<= e e) | (>= e e) | (= e e)
e           ::= a linear expression of optimize-protocol over the rule's variables and numbers
```

- A body may have several `(:where …)` literals, anywhere; their constraints are conjoined, in order. `(parse-rule form) → rule`; `rule-form`, `rule-head`, `rule-body` (the literals without the `:where` ones, in order), `rule-constraints` (the constraints of all `:where` literals, in order), `rule-variables` (first occurrence over the form).
- **A constraint variable** is a variable that stands for a number that need not be known. A variable of a rule that occurs in no positive body atom but in a constraint is one. A variable bound by a body atom is the constant the fact has there, or the fact's own constraint variable.
- **Safe rules.** Every variable of the head must occur in a positive body atom or in a constraint; every variable of a negated atom or of a built-in must occur in a positive body atom. Otherwise `constraint-logic-syntax-error` with the reason `:unsafe`.
- **Built-ins** are tests on constants, with logic-protocol's meaning: `=` and `/=` are `equal`; the four comparisons hold only between two rationals. Numeric relations between constraint variables are written in `:where`.
- **A constraint over something that is not a number** (a variable bound to a symbol or a string) does not hold: the rule derives nothing for that binding. It is not an error.
- **Refused**, as `constraint-logic-unsupported` with a feature: a strict inequality or `/=` inside `:where` (`:strict-inequality`: the store has none, see OP7); `glob` and `prefix` (`:string-builtins`: logic-protocol exports no evaluator for them); aggregates (`:aggregates`); a rule that logic-protocol reads as anything but a normal rule, such as `next`, weak and choice rules (`:rule-kind`); a negated atom or a built-in with a variable that can be a constraint variable (`:constraint-negation`, `:constraint-builtin`; decided by the open positions below).
- **Refused** as `constraint-logic-syntax-error`: a form that is not a rule or a literal (`:malformed`; the ordinary part is read by `logic-protocol:parse-rule`, and what it refuses is refused here with the same form); a constraint that is not linear, as `optimize-protocol:linear-form` refuses it (`:non-linear`).
- **The form a condition carries:** for `:malformed` the form that was given; for `:unsafe` and `:rule-kind` the rule form; for `:non-linear` and `:strict-inequality` the constraint; for `:string-builtins`, `:aggregates`, `:constraint-negation` and `:constraint-builtin` the literal.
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
(fact-bounds f expression &key store budget) → lower, upper, status     ; status :bounds | :budget
(fact-sample f &key store budget) → ground atom, :sample | NIL, :budget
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
- `constrained-fact<` orders by the patterns with the variables renamed by first occurrence (`logic-protocol:fact<`), then by the renamed constraint lists as forms: a rational before a symbol before a list, rationals by value, symbols by name, lists element by element with a proper prefix first.

### The store

```lisp
store                                       ; protocol class
linear-store                                ; the store of 0.1.0: real variables, on an optimize-protocol backend
(make-store &key backend budget) → linear-store   ; backend NIL: optimize-protocol:*optimize-backend* when asked
(store-backend s) (store-budget s)
*constraint-store*   (default-store)        ; NIL until bound; (default-store) is it, or a fresh (make-store)
*store-budget*                              ; the budget of a store made without one; a finite integer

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
(make-program &key rules facts backend store budget (termination :budget)) → program
(program-rules p) (program-base-facts p) (program-backend p) (program-store p)
(program-facts p &key relation) → constrained facts, sorted by constrained-fact<
(program-complete-p p) (program-steps p)
(program-termination p) → :static | :budget, relations
(assert-fact p fact &key where budget) → program
(retract-fact p fact &key where budget) → program
(query p pattern &key where) → constrained facts, complete-p
(holds-p p ground-atom) → boolean
(explain p fact) → proof | why-not
(why-not p ground-atom) → why-not | NIL
```

- **Facts.** In `:facts` an element is an atom (ground, or with variables: then every number is allowed there), `(:constrained ATOM constraint…)`, or a constrained fact. `assert-fact` takes an atom and `:where` a list of constraints. The constraints of a fact are checked as those of a rule. A base fact is kept in canonical form; one that cannot hold is a `constraint-logic-syntax-error` with the reason `:infeasible-fact`. Asserting a fact that is already a base fact (`constrained-fact=`; twice in `:facts` too) and retracting one that is not change nothing.
- **Writes evaluate.** `make-program`, `assert-fact` and `retract-fact` check the whole program, then evaluate it from nothing through the backend (incremental evaluation is CL1). A write that signals an error leaves the program as it was.
- **The model** is the set of constrained facts the rules derive from the base facts, stratum by stratum. One step of a rule: choose a fact for every positive body atom so that the patterns agree; the negated atoms, which are ground by then, must not hold; the built-ins must be true; conjoin the constraints of the chosen facts and of the rule; the head with those constraints, made canonical, is derived unless they cannot hold. A derived fact that a fact of the model covers is dropped; the facts of the model it covers are removed. At the end no fact of the model covers another. The variables of a derived fact are named as the head of its rule names them.
- **Budget.** `budget` is NIL (then `*constraint-logic-budget*`) or a non-negative integer; it is the budget of that write only. A **step** is one derived fact of a budgeted relation that is kept. Before the step that would pass the budget the backend signals `constraint-logic-budget-exceeded` with the reason `:steps` and the budget of the write; `(store-value n)` allows `n` more steps (the budget a later signal of the same write reports is not specified). Not handled, evaluation stops: the strata above are not evaluated, the program has what was derived, every fact of which holds, and `program-complete-p` is NIL. A program whose termination is `:static` never signals for steps. When the store cannot decide a question within its budget the reason is `:store`, the condition's budget is the store's, `(store-value n)` asks that question again with the budget `n`, and not handled the evaluation stops likewise.
- **`:termination :static`** asks for a program that needs no budget: when `check-termination` says `:budget`, `make-program` (and a later write) signals the error `constraint-logic-unbounded-recursion` with the budgeted relations; its restart `continue` goes on under the budget.
- **`query`.** `pattern` is one atom; `:where` constraints over its variables, both checked as a rule's. An answer is, for a fact of the model whose pattern agrees with `pattern`, the canonical fact of `pattern` under that agreement with the fact's and the `:where` constraints; answers that cannot hold are left out, an answer another covers is left out, and the rest is sorted. The variables of an answer are those of `pattern`. The second value is `program-complete-p`, and NIL too when a store question stayed undecided (signalled with the reason `:store` first; the answer in question is left out).
- **`holds-p`** takes a ground atom (else `constraint-logic-syntax-error`, `:not-ground`): true when a fact of the model covers it. On an incomplete program it answers from what was derived.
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
- `(why-not p atom)` is NIL when the atom holds. Otherwise one reason per rule whose head agrees with the atom, the head's variables bound by it. The body's literals other than `:where` are tried in order over the model:
  - `:no-match`, `:negation`, `:builtin`: no choice of facts gets past the literal `reason-literal` at `reason-index` (its 0-based position in `rule-body`), and that is the furthest any choice gets;
  - `:constraints`: some choice satisfies every literal and the constraints cannot hold for any. `reason-core` is the irreducible core of the first such choice: a list of `(constraint . origin)`, the constraint with every variable that the atom or the chosen facts bind to a constant replaced by it, `origin` either `(:rule i)`, the i-th of `rule-constraints`, or `(:premise j fact)`, a constraint of the fact chosen for the literal at index `j`, written over the rule's variables. The constraints of a core cannot hold together and can with any one left out; their order is not specified.
  - `reason-literal` is the literal as the rule has it; it and `reason-index` are NIL for `:constraints`, `reason-core` is NIL for the other kinds.
- Reasons come from rules only: an atom that does not hold and that no rule's head agrees with (a relation of base facts only, or an unknown one) has a why-not with no reasons.

### Conditions

| Condition | Is | Readers | Restart |
|---|---|---|---|
| `constraint-logic-error` | `error` | | |
| `constraint-logic-syntax-error` | `constraint-logic-error` | `constraint-logic-syntax-error-form`, `constraint-logic-syntax-error-reason` (a keyword: `:malformed`, `:non-linear`, `:unsafe`, `:not-ground`, `:infeasible-fact`) | |
| `constraint-logic-unsupported` | `constraint-logic-error` | `constraint-logic-unsupported-feature`, `constraint-logic-unsupported-form` | |
| `constraint-logic-unbounded-recursion` | `constraint-logic-error` | `constraint-logic-unbounded-recursion-relations` | `continue` |
| `constraint-logic-no-backend` | `constraint-logic-error` | | `use-backend` |
| `constraint-logic-budget-exceeded` | `condition` | `constraint-logic-budget-exceeded-reason` (`:steps`, `:store`), `constraint-logic-budget-exceeded-budget` | `store-value` |

`(use-backend backend &optional condition)` invokes the restart, as `cl:use-value` does. Conditions of logic-protocol (`logic-unstratifiable`) and optimize-protocol (`optimize-no-backend`, `optimize-unsupported`, `optimize-budget-exceeded`) pass through as they are.

### The backend side

```lisp
constraint-logic-backend                                    ; protocol class
(backend-capabilities backend) → list of keywords
(backend-evaluate backend rules base-facts store &key budget budgeted) → model, complete-p, steps
(backend-facts backend model &key relation) → constrained facts, sorted
(backend-explain backend model fact) → proof                ; fact is a fact of the model
(backend-why-not backend model rules atom store) → why-not
(signal-budget-exceeded reason budget) → further allowance | NIL
```

`rules` are checked rules, `base-facts` canonical facts, `budgeted` the budgeted relations. The protocol does the reading, the checks, the canonical base facts, `query`, `holds-p`, which fact `explain` is about, and keeps the model the backend returned. `signal-budget-exceeded` signals the condition inside `store-value` and returns the allowance given, or NIL when nobody handled it.

`constraint-logic-backend-datalog` 0.1.0: `datalog-backend`; capabilities `(:negation :builtins :explain)`; bottom-up evaluation stratum by stratum, firing a rule only for choices that use a fact new in the last round (semi-naive); `(datalog-backend-statistics b)` → `(:rounds n :derived n :kept n :subsumed n)` of its last evaluation: `:derived` the heads derived (one for each choice of facts whose constraints can hold), `:kept` those that entered the model, `:subsumed` the facts removed from the model because a later one covers them. It passes the conformance suite.

### Conformance

On the backend under test: a program with no `:where` has the facts logic-backend-datalog has (fixed programs with recursion, negation and built-ins, and generated ones); a constrained program over small integer ranges has exactly the ground instances its grounded plain-Datalog version derives (`holds-p` on every point of the grid); samples hold and points just outside the bounds do not; no fact of a model covers another, and recursive programs that subsumption ends do end; a counting program stops at its budget with exactly that many facts, incomplete, goes on with `store-value`, and a `:static` program is never stopped; Example 7.1 of Jaffar and Maher runs to the budget; proofs: every premise is covered by the model, the constraints of a proof and of its premises give the fact; cores are irreducible; the store is not asked by a ground program without constraints; the store budget; conditions and restarts.

### For the next slices

- **CL1** (incremental): writes go through `backend-evaluate` with the whole program; CL1 adds a backend function for a change and the delta of constrained facts. `assert-fact` and `retract-fact` return the program so that `update` can return the delta.
- **CL2** (optimisation in queries): `query` has `:where` only; `fact-sample` returns any solution. Both are where `(:minimize e)` and a preference enter, through `store` functions that take an objective.
- **CL3** (integer and Boolean variables): every number question goes through the store's generic functions, and a fact carries no kinds. A store class with kinds answers them through optimize-protocol's integer support; OP7's three operations answer about the relaxation, so "satisfiable" and "covers" need care there (a relaxation that has a point may have no integer point; an entailment that is true stays true).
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

## Slices

| Slice | Delivers | Needs |
|-------|----------|-------|
| **OP7** | optimize-protocol minor: `project`, `entails-p`, `implied-bounds`; on the simplex backend. **Built (2026-12-25):** `optimize-protocol` 0.6.0 and `optimize-backend-simplex` 0.3.0. For CL0: `store-entails-p` is `entails-p` (its evidence names the row ids, for `explain`); `store-project` is `project`, whose result is canonical, so two answers are the same exactly when their `problem-form`s are `equal` (subsumption of one by another is `entails-p` per row); `fact-bounds` is `implied-bounds`; give projections a `:budget`. With integer variables all three answer about the relaxation (CL3). See [optimize.md](optimize.md#op7-contract-optimize-protocol-060-optimize-backend-simplex-030) | OP0 |
| **CL0** | `constraint-logic-protocol` 0.1.0 and `constraint-logic-backend-datalog` 0.1.0: `:where`, constrained facts, `query`, `holds-p`, bounds and samples, `explain`, `why-not`, subsumption, the static termination check, the budget. Demo | OP7; logic-protocol |
| **CL1** | incremental `update` with deltas | CL0; optimize sessions (OP1) |
| **CL2** | optimisation in queries, strengths | CL0; OP1 |
| **CL3** | integer and Boolean variables. OP3 is built (2026-12-25: `optimize-protocol` 0.5.0, `optimize-backend-simplex` 0.2.0): `:integer` and `:boolean` variables by branch and bound on the simplex backend, 0-1 problems on the bridge `optimize-protocol/sat`, the status `:feasible` with a bound for a search stopped early; cores of integer problems are irreducible through the default method, at one search per dropped row. See [optimize.md](optimize.md#as-built-op3-2026-12-25) | CL0; OP3 (built) |
| **CL4** | widening with the `:approximate` mark; heuristic backends in optimisation queries | CL2; OP8 |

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
