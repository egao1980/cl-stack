# Logic, SAT and policy: logic-protocol, sat-protocol, policy-protocol (Track L)

**Status:** **published**: `logic-protocol` **0.8.1** + `logic-backend-datalog` **0.8.1** (stratified aggregates; 0.8.0: `copy-program`, fast small models from one rule set), `policy-protocol` **0.9.0** (0.8.0: `policy-relations`; 0.9.0: a threshold on a value that is not a number forbids), `sat-protocol` **0.6.1** (DRAT proof logging, certificates, a Quint model of sessions) + `sat-backend-dpll` **0.2.0** (DRAT proofs) + `sat-backend-cdcl` **0.5.0** (DRAT proofs, a Quint model of the search). ASP and Prolog backends are not started. Track **L**, slices L0–L6.

Logic 0.8.1 uses `atomic-protocol` 0.2.0 for the read and write barriers
that publish both sorted delta lists to concurrent readers. Stratification
uses each component's member list as its identity, avoiding a repeated
list traversal and numeric identity comparisons.

| System | Repo | Role | Slice |
|--------|------|------|-------|
| `logic-protocol` (nick `stack-logic`) | new `egao1980/logic-protocol` | Facts, relations, rules, queries; assert / retract; incremental `update` returning the delta of derived facts; proofs and traces; conditions + restarts. No backend inside | **L0** → 0.1.0 |
| `logic-backend-datalog` | new `egao1980/logic-backend-datalog` | Default backend: pure Lisp, semi-naive incremental evaluation, stratified negation, optional time-step rules (Dedalus-style) | **L0** → 0.1.0 |
| `policy-protocol` (nick `stack-policy`) | new `egao1980/policy-protocol` | permit / forbid / ask, layers, obligations, `evaluate-policy` + trace, `defpolicy`, settings JSON/TOML loading; analysis GFs (bodies land in L2) | **L1** → 0.1.0, **L2** → 0.2.0 |
| `sat-protocol` (nick `stack-sat`) | new `egao1980/sat-protocol` | Propositional formulas and CNF, `solve`, `solve-all`, `minimize`, unsat cores. No backend inside | **L2** → 0.1.0 |
| `sat-backend-dpll` | new `egao1980/sat-backend-dpll` | cl-repository's solver algorithm (naive backtracking, constant folding) ported, plus unit propagation. cl-repository itself is not changed (deferred) | **L2** → 0.1.0 |
| `logic-protocol/sat` | in `egao1980/logic-protocol` (separate system) | **The bridge**: grounds a finite Datalog program into clauses; reachability, conflict and widening queries | **L2** |
| `canvas-protocol` minor | [`egao1980/canvas-protocol`](https://github.com/egao1980/canvas-protocol) | Rule-driven forms: fact deltas → htmx out-of-band swaps | **L3** |
| migrations | ai-agent-protocol, cl-stack-code, agent-tools, compute-protocol, lisp-mcp, cl-stack-pathlib, others | Every rule or logic computation in the stack moves onto these protocols ([L4 migrations](#l4--migrations-expected-not-optional)); Quint export + MBT replay for plan mode | **L4a–L4f** |
| `logic-protocol/choices` | in `egao1980/logic-protocol` (separate system) | One layer of choice rules and integrity constraints over a program's model, solved on sat-protocol ([below](#choices-and-constraints-logic-protocol-0110)) | built, `logic-protocol` 0.11.0 |
| `logic-backend-asp` | new `egao1980/logic-backend-asp` | Answer-set programming: ground, then search on sat-protocol (choice rules, integrity constraints, optimisation) | **L5** (scheduled, after L2) |
| `logic-backend-prolog` | new `egao1980/logic-backend-prolog` + a cl-stack-systems import | Full Prolog through an existing CL Prolog, imported unmodified | **L6** (when a consumer needs it) |
| `sat-protocol` 0.2 / 0.3 | [`egao1980/sat-protocol`](https://github.com/egao1980/sat-protocol) | 0.2: cardinality and pseudo-Boolean constraints, `minimize` strategies, budgets, hints, lexicographic objectives, final-conflict cores. 0.3: incremental `sat-session` ([L2b](#l2b--sat-protocol-02-optimisation-cardinality-cores-sessions-cdcl)) | **L2b-1**, **L2b-2** |
| `sat-backend-cdcl` | new `egao1980/sat-backend-cdcl` | Conflict-driven clause learning (MiniSat-style): watched literals, 1UIP learning, final-conflict cores, incremental sessions ([cl-stack#370](https://github.com/egao1980/cl-stack/issues/370)) | **L2b-3** |
| `optimize-protocol` and backends | new repos, see [optimize.md](optimize.md) | Linear and quadratic programming: real, integer and Boolean variables, constraints with strengths, cores, certificates, sessions. Bridges: `optimize-protocol/sat` (built, OP3), `optimize-protocol/logic` (OP4) | **OP0–OP6**. OP0 published 2026-12-24: `optimize-protocol` 0.1.0, `optimize-backend-simplex` 0.1.0. OP3 published 2026-12-25: `optimize-protocol` 0.5.0 (with `optimize-protocol/sat`), `optimize-backend-simplex` 0.2.0 |
| `constraint-logic-protocol` and backend | new repos, see [constraint-logic.md](constraint-logic.md) | Constraint Datalog: rules with linear constraints in their bodies, constrained facts, answers as constraint sets. An extension on top of logic-protocol and optimize-protocol; plain Datalog is unchanged | **CL0–CL4** (brief draft, 2026-12-24) |

**`decision-protocol` stays separate.** It makes probabilistic LLM decisions, not rule decisions. A policy may take its answer as one context fact (`(decision :looks-destructive 0.9)`), never the other way round.

---

## Why

Rule logic lives in at least five places today, each with its own semantics, conflict rule and data format:

| Where | What it decides | Its semantics |
|-------|-----------------|---------------|
| [ai-agent-protocol](https://github.com/egao1980/ai-agent-protocol) `src/permissions.lisp` | Whether a tool call is `:allow`, `:ask` or `:deny` | `permission-rule` = action glob + resource glob + effect (+ `feedback`). Per resource the **last matching rule wins** (`permission-rules-effect`); across resources a deny wins, then an ask. A policy layer (`*permission-policy*`, `permission-policy-effect`: NIL, a rule list or a function) **only tightens**. Saved "always" rules go through `permission-rule-store` (`save-permission-rule` / `list-permission-rules`). No match → the tool's own default |
| [agent-tools](https://github.com/egao1980/agent-tools) `src/shell-scan.lisp` | Which resources a shell command touches | `shell-command-resources`: a conservative scanner (POSIX / cmd / opaque); anything not modelled appends `"*"`. Feeds `tool-permission-resources` |
| [compute-protocol](https://github.com/egao1980/compute-protocol) `confinement-decide` | Whether a confined process may `:read` / `:write` a path or `:connect` | The reference model and test oracle for the confinement backends ([confinement.md](confinement.md)) |
| [cl-stack-code](https://github.com/egao1980/cl-stack-code) `src/permissions.lisp`, `src/settings.lisp` | Settings layering and permission modes | `settings-permission-rules` concatenates mode base rules, then every allow, ask and deny, so that "last match wins" yields deny > ask > allow. Plan mode is a separate deny-list policy (`settings-permission-policy`). R4d-4b adds sandbox states on top. **R4d-4b's ideator found a bug here:** switching permission mode rebuilt plan mode's bash allow rules after a sandbox refusal. Hand-rebuilt rule lists break easily |
| [cl-repository](https://github.com/egao1980/cl-repository) `src/client/source-policy.lisp` | Where a system may come from (OCI registry, Quicklisp, nowhere) | `*source-policy*` (system → `:oci` / `:ql` / `:any` / `:deny`) plus ordered `*source-rules*` (`(:deny NAME [:from R])`, `(:allow NAME :from R)` as a whitelist), `*default-source*` |

Each has its own glob matcher, its own conflict rule ("last match", "rank", "whitelist") and no way to answer "can this rule ever fire?", "do these two rules conflict?" or "does the project layer loosen the user layer?". The rules are data with a fixed meaning, so they belong in one logic with one evaluator, explanations and static analysis.

Separately, cl-repository embeds a SAT solver (`src/client/solver.lisp`: formulas as structs, naive backtracking with constant folding and a latest-version-first variable order). It is useful beyond package resolution and should be a stack library.

---

## Layering

**SAT and logic are independent. Only the bridge depends on both.**

```
                 policy-protocol ──────────────┐ (analysis, L2)
                      │                        ▼
 canvas forms ──► logic-protocol ◄── logic-protocol/sat ──► sat-protocol ◄┄┄ cl-repository (resolver, deferred)
   (L3)            ▲     ▲     ▲                              ▲      ▲
                   │     │     └ logic-backend-asp ───────────┘      │
                   │     └ logic-backend-prolog (import)             sat-backend-dpll, sat-backend-cdcl
                   └ logic-backend-datalog (default)
```

- `sat-protocol` knows nothing about rules. `logic-protocol` knows nothing about SAT.
- `logic-backend-asp` is the only backend that needs a SAT solver. It depends on sat-protocol, not on a SAT backend.
- `policy-protocol` depends on `logic-protocol` (evaluation). Its analysis functions load `logic-protocol/sat` lazily: a policy evaluated at run time never loads a SAT solver.

---

## Prior art

| Prior art | Take | Leave |
|-----------|------|-------|
| **Datalog** (Soufflé; Datomic / Datascript queries) | Horn rules over relations, stratified negation, semi-naive evaluation, queries as patterns with logic variables; Datascript's "facts in, query out" use in an application | Soufflé's compilation to C++; Datomic's time model (we use Dedalus time steps) |
| **Dedalus** (Alvaro et al.) | Time as a rule argument: `next` rules derive state at t+1 from t, deductive rules within t | Asynchronous (`async`) rules and distribution |
| **Cedar** (AWS) | permit / forbid, **forbid overrides permit**, default deny, policies as analysable data, SMT-verified analysis (subsumption, equivalence, conflicts). This is the closest to policy-protocol | Its own language and parser, entity type schemas in 0.1.0, SMT (we stay propositional over a finite grounding) |
| **OPA / Rego** | Policy as code over a JSON context, decision + explanation trace | Full Datalog-with-functions generality: it makes analysis hard |
| **Casbin** | The PERM model (Policy, Effect, Request, Matchers): the effect combiner is a parameter | Its string matcher DSL |
| **XACML** | Combining algorithms (deny-overrides, permit-overrides, first-applicable) as an explicit layer property; obligations attached to decisions | XML, the PDP/PEP/PIP vocabulary |
| **Zanzibar / SpiceDB** | Nothing yet: relationship-based access is **out of scope**. Relation tuples are facts, so it fits later | Tuple stores, zookies, consistency tokens |
| **clingo / ASP** | Choice rules, integrity constraints, `#minimize`, ground-then-solve, stable-model semantics | gringo's full input language (aggregates beyond count / sum, external atoms) |
| **PAIP Prolog**, **Screamer** | Candidates to import for `logic-backend-prolog` (L6) and for nondeterministic search | Writing our own WAM |
| **MiniSat / CDCL** | Two-watched-literal propagation, clause learning, assumptions-based unsat cores (for `sat-backend-cdcl`) | Preprocessing and inprocessing in the first version |
| cl-repository `solver.lisp` | Formula structs, simplifying constructors, the latest-version-first order (as a variable order / phase hook) | Re-substitution of the whole formula per branch (replaced by CNF + unit propagation) |

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Shape** | Usual cl-stack shape: protocol repos with no backend inside, backend repos, `*logic-backend*` / `*sat-backend*` specials plus a `:backend` argument | One model, several engines |
| **Independence** | sat-protocol and logic-protocol do not depend on each other; the bridge `logic-protocol/sat` depends on both; logic-backend-asp depends on sat-protocol | Package resolution needs no rules; evaluating a policy needs no solver |
| **Dependencies** | sat-protocol, sat-backend-dpll, logic-protocol, logic-backend-datalog: **no dependencies** (pure Lisp). policy-protocol: logic-protocol + serdes for settings data (`json-protocol`, `toml-protocol`) in a separate `policy-protocol/settings` system | Small, loadable anywhere, including a package manager's bootstrap if cl-repository migrates later |
| **Terms** | Atoms are lists `(relation arg…)`; constants are strings, rationals (since 0.6.0; floats read exactly), keywords and symbols; logic variables are symbols starting with `?`. No function symbols in the Datalog backend | Plain data compared with `EQUAL`; no function symbols keeps evaluation finite |
| **Rules** | `(rule HEAD :- BODY…)`; body literals are atoms, `(not ATOM)`, built-ins (`(= ?x ?y)`, `(< …)`, `(glob PATTERN ?s)`, `(prefix …)`) and, since 0.7.0, stratified aggregates (`(aggregate :min ?t ?d (free ?d) (> ?d ?h))`, also `:max`, `:sum`, `:count`). **Range restriction** is checked when a rule is added (`logic-unsafe-rule`) | Safe rules give finite answers |
| **Negation** | Stratified. A cycle through `not` signals **`logic-unstratifiable`** with restarts **`drop-rule`** (add the program without the offending rule) and **`use-backend`** (retry on a backend that accepts it, e.g. ASP) | Unstratified negation needs stable models, which is ASP's job |
| **Incremental update** | `update` takes asserted and retracted base facts and returns a **delta** (`added`, `removed` derived facts). Semi-naive for additions, delete-and-rederive (DRed) for retractions | Canvas forms and long-lived policies re-evaluate on every input; the delta is what to re-render |
| **Budget** | Every query and update runs under a budget (derivation steps, wall time). Exceeding it signals **`logic-budget-exceeded`** with **`continue`** (raise the budget once) and **`use-value`** (return the partial result) | Total by default; agents write rules too |
| **Proofs** | `explain` returns a proof tree (rule + the facts it used, down to base facts) for a derived fact, and a "why not" trace (the first failing body literal per candidate rule) for a fact that does not hold | Self-explaining decisions and form fields |
| **Time-step rules** | Optional, Dedalus-style: `(rule (next (state ?s2)) :- (state ?s1) (event ?e) (step ?s1 ?e ?s2))`. `tick` moves facts derived by `next` into time t+1; base facts persist only through explicit persistence rules. A time-step program exports to Quint / TLA+ through spec-dsl (state = the relations at t, actions = events) | Wizards and plan / sandbox state machines are the same program the model checker sees |
| **Analysable subset** | Stratified Datalog, no function symbols, built-ins limited to `=`, `/=`, comparison on finite constants, `glob`, `prefix`, plus stratified aggregates (0.7.0; the bridge does not ground them yet). policy-protocol only produces this subset | The bridge can ground it over a finite domain |
| **Bridge grounding** | Domain = the constants in the program and context, plus **one witness string per glob pattern and per non-empty pairwise pattern intersection**, plus one fresh constant ("anything else"). Ground atom = variable, rule = clause; derived atoms get Clark completion (their value is fixed by their rules) | Glob languages over `*` and `?` are regular; one witness per intersection cell is enough to decide overlap and subsumption. The fresh constant covers "no rule mentions it" |
| **Bridge queries** | `can-hold-p` (is a goal ever true under any context), `conflicting` (contexts where a permit and a forbid both apply), `widens-p` (does program B allow a request A denies), each with a **witness** (the context and request that show it) | Answers with a counterexample are actionable |
| **SAT model** | Formula constructors with constant folding (as cl-repository's) + `to-cnf` (Tseitin). `solve` → a model (alist) or NIL; `solve-all` → a lazy sequence of models, optionally projected on given variables; `minimize` → an optimal model for a linear objective over literals (iterated solving with a tightened bound); `unsat-core` → a subset of assumptions / named clauses | What cl-repository and ASP need |
| **SAT heuristics hook** | `solve :order` (variable order function) and `:phase` (preferred polarity) | Keeps cl-repository's latest-version-first preference without a special solver |
| **SAT backends** | `sat-backend-dpll` first: cl-repository's search over CNF with **unit propagation** and pure-literal elimination. `sat-backend-cdcl` in [L2b-3](#l2b--sat-protocol-02-optimisation-cardinality-cores-sessions-cdcl), behind the same GFs | Correct and small first; CDCL when a measured consumer needs it. That consumer now exists (cl-stack#370) |
| **cl-repository** | **Deferred** (2026-11-22): cl-repository is left alone for now, both `solver.lisp` and `source-policy.lisp`. sat-protocol keeps the `:order` / `:phase` decision-order hook so the migration stays possible later (then: egao1980 fork only, never CommonLispNext) | Not on the critical path; the hook keeps the door open |
| **Migrations are expected** | Every other rule or logic computation in the stack moves onto logic-protocol / policy-protocol / sat-protocol once they exist (L4a–L4f). Acceptance per migration: **behaviour unchanged**, shown by the repo's existing tests passing **untouched**, plus **one new explanation / proof test** that shows the gain | One logic, one explanation format, analysis everywhere; no new hand-written rule tables |
| **Prolog** | `logic-backend-prolog` wraps an **existing** CL Prolog imported **unmodified** through cl-stack-systems. Candidates evaluated in L6: PAIP Prolog, Allegro Prolog, Screamer. Criteria: portable (SBCL, CCL, ECL), licence, runs unmodified, cut and assert. **No own WAM** | We don't reinvent the wheel |
| **ASP** | `logic-backend-asp`: ground (reusing the Datalog backend for the definite part), Clark completion, lazy loop formulas for non-tight programs (ASSAT-style), search on sat-protocol. Choice rules `{…}` with bounds, integrity constraints `(:- …)`, `#minimize` / `#maximize` via `minimize`, `count` and `sum` aggregates | clingo's surface on our own solver protocol |
| **policy-protocol** | A thin DSL that compiles to the analysable subset. Effects `:permit` / `:ask` / `:forbid`. A request is facts (`action`, `resource`, context such as `(sandbox :confined)`, `(setting :sandbox.failIfUnavailable)`) | One evaluator, analysis for free |
| **Policy combining** | Within a layer: **`:forbid-overrides`** (default; forbid > ask > permit, Cedar / XACML deny-overrides) or **`:last-match`** (last matching rule decides, then forbid > ask > permit across resources, exactly `permission-rules-effect`). Across layers: **inner layers only tighten** (the result is the strictest of the layers' effects), whatever the inner layer says | `:last-match` exists so L1 reproduces ai-agent-protocol's semantics as golden tests; new policies use the default |
| **No decision** | No rule applies → `:no-decision` (the caller applies its default, as ai-agent-protocol uses the tool's own default). A policy can state its own default with `(default :forbid)` | Same contract as today |
| **Obligations** | A decision carries obligations: `(permit :action "bash" :when … :obligation (:run :confined))`. The caller must honour each one or treat the decision as forbid; unknown obligations → forbid | XACML: "permit, provided"; fail closed |
| **Feedback** | `ask` and `forbid` carry `:feedback` text (what the model sees, as `permission-rule-feedback`) | Matches the existing denial feedback |
| **Data loading** | The same model loads from settings JSON / TOML as data (`load-policy`), read with **`*read-eval*` NIL** and no `intern` into user packages (relation and setting names stay strings or keywords) | Settings files are untrusted input |
| **Errors** | Roots `logic-error`, `sat-error`, `policy-error`; all CLHS 9 conditions with restarts (above). `policy-syntax-error` carries the offending form and offers `skip-rule` and `use-value` | No error dialect ([conditions.md](conditions.md)) |

---

## Surface sketches

Names are locked; argument details are settled in each slice's contract.

### logic-protocol (L0)

```lisp
*logic-backend*  logic-backend  (make-program &key backend) → program
(add-rule program rule) (add-rules program rules)            ; logic-unsafe-rule, logic-unstratifiable
(assert-fact program atom) (retract-fact program atom)
(update program &key assert retract) → delta                 ; delta-added delta-removed
(query program pattern &key limit budget) → list of bindings  ; pattern = atom or (and …)
(holds-p program atom) → generalized boolean
(explain program atom) → proof | why-not
(tick program) → delta                                       ; time-step programs
(program-facts program &key relation) (program-rules program)
;; conditions: logic-error logic-unsafe-rule logic-unstratifiable logic-budget-exceeded logic-no-backend
;; restarts: drop-rule use-backend continue use-value
```

### sat-protocol (L2)

```lisp
*sat-backend*  sat-backend
(sat-var name) (sat-not f) (sat-and &rest fs) (sat-or &rest fs) (sat-implies p q) (sat-iff p q)
(to-cnf formula) → cnf
(solve formula &key assumptions order phase budget backend) → model | NIL
(solve-all formula &key project limit) → lazy sequence of models
(minimize formula objective &key backend) → model, cost        ; objective = ((weight . literal) …)
(unsat-core formula &key assumptions) → list of named clauses / assumptions
;; conditions: sat-error sat-budget-exceeded sat-no-backend
```

0.2 adds cardinality constraints, `minimize` strategies, budgets and lexicographic objectives: see the [L2b protocol surface](#protocol-surface-sat-protocol-020-l2b-1).

### policy-protocol (L1 / L2)

```lisp
(defpolicy plan-mode (:combining :forbid-overrides)
  (permit :action "bash" :when (sandbox :confined)
          :obligation (:run :confined))
  (ask    :action "bash" :when (not (sandbox :confined))
          :feedback "The sandbox is unavailable; this command runs unconfined.")
  (forbid :action "bash"
          :when (and (setting :sandbox.failIfUnavailable) (not (sandbox :confined)))
          :feedback "Sandbox required (sandbox.failIfUnavailable) and unavailable."))

(make-layered-policy &rest layers)          ; outer first; inner layers only tighten
(evaluate-policy policy request) → decision ; decision-effect decision-obligations
                                            ; decision-feedback decision-trace
(policy-explain decision) → text
(load-policy source &key format)            ; :json | :toml | :sexp (sexp-protocol safe-read-sexp since 0.6.0)
;; analysis (L2, via logic-protocol/sat)
(policy-conflicts policy) → list of (permit-rule forbid-rule witness)
(policy-unreachable-rules policy) → rules
(policy-subsumes-p a b) → boolean, witness  ; every request B permits, A permits
(policy-equivalent-p a b) → boolean, witness
```

---

## UI rules (canvases)

A canvas form ([canvas.md](canvas.md), H4h) is **facts plus rules in the session image**:

```lisp
(rule (enabled :submit) :- (valid :email) (checked :terms))
(rule (visible :company) :- (value :account-type "business"))
(rule (valid :email) :- (value :email ?v) (glob "*@*.*" ?v))
```

- An `hx-post` from a field asserts its input fact (`(value :email "…")`) through `update`.
- The returned **delta** names the derived facts that changed. The handler re-renders only the fragments that depend on them and returns them as htmx out-of-band swaps (`hx-swap-oob`). The request path is an ordinary [rpc-backend-htmx](canvas.md) handler (H4h-1b).
- The result is server-driven reactive forms with no JS framework. Fields explain themselves (`explain` → "Submit is disabled because terms are not checked"). The bridge gives static checks: a field that can never be visible, a submit that can never be enabled.
- Wizards are **time-step rules**: the step is state, `next` rules move it, and the same program exports to Quint.

---

## Policy correctness (in L4)

Plan-mode and sandbox invariants are checked with a model checker. An example: **"bash never runs unconfined in plan mode without an approval"**. The check has three steps:

1. Export the policy together with the plan / sandbox state machine (a time-step program) to Quint through spec-dsl / spec-backend-quint.
2. Model-check the invariant.
3. Replay the generated ITF traces against cl-stack-code with spec-protocol's MBT driver (skills **spec-dsl**, **quint-modeling**, **spec-mbt-conformance**).

In addition, the bridge's `widens-p` checks that a project or local settings layer never loosens the user layer.

---

## The split (each its own team-solve run)

| Slice | Repo · version | Delivers | Depends on |
|-------|----------------|----------|------------|
| **L0** | logic-protocol **0.1.0**, logic-backend-datalog **0.1.0** | Terms, rules, safety and stratification checks, semi-naive + DRed incremental `update`, queries, proofs / why-not, budgets, time-step rules + `tick` | R4d-4b done (ordering only) |
| **L1** | policy-protocol **0.1.0** | `defpolicy`, effects, layers, combining (`:forbid-overrides`, `:last-match`), obligations, feedback, `evaluate-policy`, `policy-explain`, `load-policy` (JSON / TOML / sexp) | L0 published |
| **L2** | sat-protocol **0.1.0**, sat-backend-dpll **0.1.0**, `logic-protocol/sat`, policy-protocol **0.2.0** | Formulas, Tseitin CNF, DPLL with unit propagation, `solve-all`, `minimize`, unsat cores; bridge grounding and queries; `policy-conflicts`, `policy-unreachable-rules`, `policy-subsumes-p`, `policy-equivalent-p` | L1 published |
| **L2b-1 – L2b-3** | sat-protocol **0.2.0** / **0.3.0**, sat-backend-cdcl **0.1.0** | Cardinality / PB constraints, `minimize` strategies, budgets, hints, `:lex`, final-conflict cores; incremental sessions; CDCL ([L2b](#l2b--sat-protocol-02-optimisation-cardinality-cores-sessions-cdcl)) | L2 published |
| **L3** | canvas-protocol minor | Rule-driven forms: field facts, delta → fragments, `hx-swap-oob` responses, `explain` tooltips, bridge checks on a form | L0, H4h-0, H4h-1b |
| **L4a–L4f** | one minor per migrated repo | The migration list [below](#l4--migrations-expected-not-optional), one sub-slice each | L1 (policy) or L2 (analysis); L4d's backend selection by ASP after L5 |
| **L5** (scheduled) | logic-backend-asp **0.1.0** | Grounding, completion + loop formulas, choice rules, integrity constraints, `count` / `sum`, `#minimize` / `#maximize`; first consumer: choosing a compute backend that satisfies a requirement set | L2 |
| **L6** | logic-backend-prolog **0.1.0** + cl-stack-systems import | Evaluation of PAIP Prolog / Allegro Prolog / Screamer, one imported unmodified, wrapped as a logic backend | a consumer that needs full Prolog |

Order:

- **L0 after R4d-4b**.
- L1 → L2.
- **L5 scheduled right after L2**.
- L2b-1 after L2, then L2b-2, with L2b-3 in parallel with L2b-2.
- L3 after L0 and H4h-1b.
- L4a → L4b first (after L2), the other L4 rows after them.
- L6 on demand.

### L4 — migrations (expected, not optional)

Checked against each repo's `origin/main` on 2026-11-22. Acceptance for every row: the repo's existing tests pass **untouched**, plus one new explanation / proof test.

| Sub-slice | Repo · file | What it decides today | Target | New explanation test |
|-----------|-------------|-----------------------|--------|----------------------|
| **L4a** | ai-agent-protocol `src/permissions.lisp` | `permission-rules-effect` (last match per resource, deny > ask across resources), `permission-policy-effect` (a policy only tightens), `%resources-effect` / `%denied-resources`, saved "always" rules in `permission-rule-store` | policy-protocol (`:last-match` layer per rule list, policy as an outer layer); the store saves policy rules | `policy-explain` names the deciding rule and resource for a denied call |
| **L4b** | cl-stack-code `src/permissions.lisp`, `src/settings.lisp` | `settings-permission-rules` (mode base rules + allow / ask / deny ordered so deny wins), `%mode-base-rules`, `settings-permission-policy` (plan-mode deny list), `%merge-rules` layering of user / project / local settings, `hidden-tool-names`; plus R4d-4b's plan-mode sandbox states | One conditional layered policy: modes and sandbox states are context facts (`(mode :plan)`, `(sandbox :confined)`), settings files are layers. Removes R4d-4b's hand-rebuilt permission lists. Quint export + MBT replay of the plan-mode invariants ([Policy correctness](#policy-correctness-in-l4)) | Switching mode after a sandbox refusal keeps plan mode's bash rules, and the trace says why; `widens-p` on a project layer |
| **L4c** | agent-tools `src/shell-scan.lisp`, `src/shell-tools.lisp`, `src/file-tools.lisp` | `shell-command-resources` (which programs write which operands: `+writes-every-operand+`, `+writes-last-operand+`, `+find-actions+`, `+indirect-programs+`, the starred cmd programs); confined vs unconfined tool selection (`shell-tools-confinement`, `make-shell-tools :confinement`); the path jail (`resolve-tool-path :allow-root`) | The lexer stays Lisp; the program tables become facts (`(writes-operand "cp" :last)`) and rules deriving resources; tool selection and the jail become policy rules | A resource list with a proof of which table entry produced each resource |
| **L4d** | compute-protocol `src/confinement.lisp` | `confinement-decide` (the `:read` / `:write` / `:connect` reference model); `confinement-requirements` + `check-confinement` (requirements ⊆ `confinement-features`, else `confinement-unsupported` with the missing list) | `confinement-decide` → policy-protocol; feature checks → logic-protocol rules; choosing a backend that satisfies requirements → logic-backend-asp once L5 lands | `explain` for a denied `:write`; an unsat core naming the missing features |
| **L4e** | lisp-mcp `src/scan-forms.lisp`, `src/agent/source.lisp` | The form scanner's classification (`lisp:defines`, `lisp:mutates`, `lisp:read-eval`, I/O, pure) feeding permission resources (`%code-resources`, `%resources`); observe mode (`observe-safe-resources-p`, `%observe-gate`, `observe-mode-refused`) | Scanner output as facts; observe mode and the permission mapping as a policy over them | An observe-mode refusal explained down to the scanned form |
| **L4f** | cl-stack-pathlib `src/ignore.lisp` | gitignore-style matcher: rules in precedence order, last match wins, `!` negation, directory-only rules, a forced `.git` rule | logic-protocol rules (`:last-match` semantics, negation as re-include) behind the same `ignore-matcher` API; the hot path may stay compiled if the rule form measures slower | "Why is this path ignored?" names the rule and file |
| **L4f** | mcp-backend-streamable-http `src/backend.lisp` | Origin check: a missing Origin is accepted, a present one must match the allowlist or Host | policy-protocol (a small permit / forbid policy over request facts) | A refused Origin explained |
| **L4f** | cl-stack-oauth2 `src/oidc.lisp` | `%alg-allowed-p`: ID-token `alg` against an allowlist | policy-protocol (same policy shape as the Origin check) | A refused `alg` explained |
| deferred | cl-repository `src/client/source-policy.lisp`, `src/client/solver.lisp` | Source policy (`*source-policy*`, ordered `*source-rules*`, `*default-source*`) and package resolution | policy-protocol and sat-protocol, **later** | — |

The grep (hand-written rule tables, precedence / layering, allow / deny logic) also hit mcp-protocol `src/features.lisp`, schema-protocol `src/defschema.lisp`, sql-migrate `src/target.lisp` and diff-backend-lisp-source `src/align.lisp`. Those are CLOS precedence lists and algorithm priorities, not rule logic, and stay as they are.

### Tests per slice (Rove)

**L0: logic-protocol + logic-backend-datalog**
- `term-test`: variables, constants, `EQUAL` comparison; atoms with keywords, strings, integers.
- `safety-test`: an unsafe head variable or a negated-only variable → `logic-unsafe-rule`.
- `stratify-test`: a negative cycle → `logic-unstratifiable`; `drop-rule` adds the rest; `use-backend` retries.
- `eval-test`: transitive closure, same-generation, stratified negation; results equal a naive fixpoint on random graphs (`deftest-parametrize`).
- `incremental-test`: random assert / retract sequences; `update`'s delta equals the difference of two full recomputations (semi-naive and DRed agree with naive).
- `explain-test`: proof trees bottom out in base facts; why-not names the failing literal.
- `budget-test`: a large closure under a small budget → `logic-budget-exceeded`; `continue` finishes; `use-value` returns a partial answer.
- `time-step-test`: a three-state wizard; `tick` sequences; persistence only through explicit rules.
- `backend-test`: no backend → `logic-no-backend` with `use-backend`.

**L1: policy-protocol**
- `golden-permissions-test`: every case in ai-agent-protocol's permission tests, re-expressed as `:last-match` policies, gives the same effect and deciding rule (including "undecided resource + allow → no decision").
- `combining-test`: forbid overrides permit and ask; first / last match; inner layer cannot loosen (permit inside, forbid outside → forbid; forbid inside, permit outside → forbid).
- `glob-test`: `*` matches any run including `/`, `?` one character, whole-value match (the ai-agent-protocol glob contract).
- `obligation-test`: obligations returned; an unknown obligation → forbid.
- `plan-mode-test`: the `plan-mode` example over every combination of `(sandbox :confined)` and `(setting :sandbox.failIfUnavailable)`.
- `load-test`: the same policy from sexp, JSON and TOML evaluates identically; `#.` in a sexp source is refused; settings names are not interned.
- `explain-test`: `policy-explain` names the deciding rule and its condition.

**L2: sat-protocol, sat-backend-dpll, bridge, policy analysis**
- `formula-test`: constant folding; Tseitin CNF is equisatisfiable (random formulas against truth tables).
- `solve-test`: random 3-SAT near the threshold against brute force; `solve-all` enumerates exactly the models (projected); `:order` / `:phase` respected.
- `minimize-test`: small weighted problems against brute force.
- `core-test`: unsat cores are unsatisfiable and drawn from the given assumptions.
- `order-hook-test`: a latest-version-first `:order` / `:phase` (the cl-repository heuristic) selects the highest versions on package-style fixtures.
- `bridge-test`: grounding of small programs against the Datalog backend's answers on every context; witness generation for glob intersections.
- `analysis-test`: seeded conflicts, unreachable rules, subsumption and equivalence pairs, each with the expected witness; `widens-p` catches a project layer that permits what the user layer forbids.

**L3: canvas forms**
- A sign-up form: asserting `(checked :terms)` returns exactly the submit button fragment with `hx-swap-oob`; unchanged fields are not re-rendered.
- `explain` text for a disabled field; a field that can never be visible is reported by the bridge check.
- A three-step wizard driven by time-step rules; frozen output has no `hx-*` attributes.

**L4a–L4f: migrations**
- Each migrated repo's existing tests pass **untouched**; plus the explanation test in its row of the table above.
- L4b: plan / sandbox settings matrix; the Quint plan-mode invariant holds in `quint run` / `quint verify`; ITF traces replay against cl-stack-code with no divergence.
- L4d: the confinement suite gives the same results with the policy-based `confinement-decide` as the oracle.

**L5: logic-backend-asp**
- Graph colouring, n-queens, a small scheduling problem: stable models equal brute-force stable models on small instances.
- Non-tight programs (positive loops) need loop formulas; tests with and without them.
- `#minimize` returns an optimal model; integrity constraints prune.
- Compute-backend choice: requirements (OS, network, confinement level) → the chosen backend, with an unsat core naming the conflicting requirements when none fits.

**L6: logic-backend-prolog**
- The evaluation report (portability, licence, cut, assert) committed in the repo.
- Classic Prolog programs (append, naive reverse, zebra) through the logic-protocol query surface; the Datalog backend's L0 suite on the subset both support.

---

## L2b — sat-protocol 0.2: optimisation, cardinality, cores, sessions, CDCL

**Status:** **L2b-1 contracted** 2026-11-23 ([sat-protocol#3](https://github.com/egao1980/sat-protocol/pull/3), draft until the team-solve run lands it); L2b-2 and L2b-3 planned. Asks: [sat-protocol#2](https://github.com/egao1980/sat-protocol/issues/2). CDCL: [cl-stack#370](https://github.com/egao1980/cl-stack/issues/370).

### Why

The "CDCL when a measured consumer needs it" condition (locked decision **SAT backends**) is now met. A consumer solves **weighted sequence-labelling / chain-structured selection problems**:

- a one-hot choice at each position;
- hard no-goods and soft costs between adjacent positions;
- several objective levels.

At full size these are about 6k variables, 40–60k mostly binary clauses and 3–6k soft literals, solved in windows of about 500 soft literals. The target is the optimum, or within a few percent of it, in ≤ 5 s per window.

The measurements in cl-stack#370 are on sat-protocol 0.1 with sat-backend-dpll 0.1. There, `solve` is instant, but `minimize` cannot prove the optimum past about 40 soft literals. 0.1's `minimize` is a linear descent with a BDD bound that re-solves from scratch every round, on chronological DPLL. It takes no budget, phase or order, and one-hot domains have to be written as clauses by hand.

L2b closes this in three slices: the protocol (L2b-1), incremental sessions (L2b-2) and a CDCL backend (L2b-3).

### Locked decisions (L2b)

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Constraints in the formula model** | One new operator **`:at-most`**: Σ wᵢ·[Lᵢ] ≤ K over literal operands. Readers: `formula-bound`, `formula-weights`, `formula-encoding`. The constructors fold by exact rules (constants, K < 0, trivially true, K = 0, "not all"). `to-cnf` applies the node's encoding, and reifies nested nodes in both polarities. Sexp forms: `(:at-most K S…)` and `(:pb-at-most K (W S)…)` | Encodings need auxiliaries, and auxiliaries cannot be named inside a formula. One weighted operator covers both cardinality and PB. `to-cnf` already owns encoding |
| **CNF level** | `cnf-add-at-most-one` / `-exactly-one` / `-at-most-k` / `-at-least-k` / `-pb-at-most` over integer literals. `to-cnf` of a top-level node adds exactly what `cnf-add-pb-at-most` adds | For callers that build CNF directly at scale, and for backends' own encodings |
| **Encodings** | `:pairwise` (minimal covers; no auxiliaries), `:sequential` (Sinz; weighted: sequential weight counter), `:totalizer` (capped at K+1; weighted: GTE), `:bdd` (0.8.0: a reduced diagram, lightest operand first, [sat-protocol#26](https://github.com/egao1980/sat-protocol/issues/26)). Every encoding accepts weights, and all but `:pairwise` use at most n·(K+1) auxiliaries. `:auto` picks pairwise for at-most-one with n ≤ 6, sequential for larger n, totalizer for K ≥ 2 and BDD for weighted constraints | Standard, propagation-friendly encodings; the defaults follow arity |
| **`minimize` result** | `(values model cost optimal-p)`. UNSAT stays exactly `(values nil nil)`. A 0.1 call returns its 0.1 result plus `t` | Backward compatible (every 0.1 test passes unchanged) |
| **Budget** | `:budget` counts decisions over **all** of the call's backend calls, the same unit as `solve`'s `:budget`. `:timeout` counts seconds of real time. The meter uses a new **`store-value`** restart of `signal-budget-exceeded` (counting before each decision), so backends need no change | Decisions are deterministic, which the tests need; seconds are what callers need |
| **Budget exhaustion** | With an incumbent, return it with `optimal-p` NIL and no signal. With no model yet, signal `sat-budget-exceeded`, whose new `timeout` slot says which limit ran out; `continue` doubles that limit and resumes, `use-value` returns. No backend call starts once the budget is spent. The backend's own budget signals never reach the caller | An anytime result is the contract. Only "no answer at all" is exceptional (CLHS 9) |
| **Strategies** | `:linear-bdd` (default; the 0.1 search), `:linear-totalizer`, `:stratified`, `:core-guided`. All are default methods of `backend-minimize` built on `backend-solve` / `backend-final-conflict`, so every backend gets them; a backend may specialise | One API, swappable search |
| **First call and hint** | The first call is `backend-solve` on the CNF as given, under the assumptions plus the `:hint` literals; its model is the first incumbent. An inconsistent hint is ignored. The incumbent only improves. `:order` and `:phase` reach every backend call | A warm start with a guarantee. With a complete hint and `:budget 0`, the hint itself comes back |
| **Lexicographic objectives** | `(:lex o1 o2 …)`. Each level is proven in turn, then hardened as a constraint. The budget is shared across levels, and the cost is a list | No big-M weights |
| **Final-conflict cores** | New GF `backend-final-conflict`: solve under assumptions; on UNSAT, return a sublist of the assumptions that is not necessarily minimal; on SAT, return the model as well. The default returns all assumptions (one call). `unsat-core :minimal nil` uses it, and `:core-guided` relies on it. The deletion-based `backend-unsat-core` stays the minimal one | CDCL gives the final conflict for free. 0.1's deletion costs one solve per assumption |
| **Sessions (L2b-2)** | A session object: clauses and constraints added over time; solve, minimize and final-conflict under per-call assumptions. The default method re-solves from scratch, so every backend has sessions; a backend specialises for real incrementality | API first, speed per backend |
| **CDCL (L2b-3)** | `sat-backend-cdcl`, MiniSat-style: two watched literals, 1UIP learning with clause minimisation, VSIDS, phase saving, restarts, learnt-clause reduction, assumption-based final conflict, and an incremental session. No preprocessing in 0.1.0 | The measured bottleneck is proving optimality (cl-stack#370) |
| **Test oracle** | `sat-protocol/tests` runs on `reference-backend` with the new `:propagate t` (unit propagation). The naive search is kept, and is still what `recording-backend` uses | The naive search is exponential on the optimisation tests; every 0.1 test passes on both |
| **Dependencies** | None, as for L2. The CDCL backend depends on sat-protocol only | Loadable anywhere |

### Protocol surface (sat-protocol 0.2.0, L2b-1)

```lisp
;; constraints: formula level (an :at-most node) and CNF level (clauses over integer literals)
(sat-at-most-one literals &key encoding)      (sat-exactly-one literals &key encoding)
(sat-at-most-k literals k &key encoding)      (sat-at-least-k literals k &key encoding)
(sat-pb-at-most terms k &key encoding)        ; terms = ((weight . literal) …)
;; encoding: :auto (default) :pairwise :sequential :totalizer :bdd
(formula-bound f) (formula-weights f) (formula-encoding f)
(cnf-add-at-most-one cnf ints &key encoding)  (cnf-add-exactly-one cnf ints &key encoding)
(cnf-add-at-most-k cnf ints k &key encoding)  (cnf-add-at-least-k cnf ints k &key encoding)
(cnf-add-pb-at-most cnf terms k &key encoding)
;; optimisation
(minimize formula objective &key assumptions backend (strategy :linear-bdd)
                                 budget timeout order phase hint)   → model, cost, optimal-p
;; objective: ((w . literal) …) → integer cost | (:lex o1 o2 …) → list of costs
;; strategy:  :linear-bdd :linear-totalizer :stratified :core-guided
(backend-minimize backend cnf objective &key assumptions strategy budget timeout order phase hint)
(backend-final-conflict backend cnf assumptions &key budget order phase)
    ; → core, t  |  nil, nil, literals
(unsat-core formula &key assumptions named backend (minimal t))
;; conditions: sat-budget-exceeded gains a TIMEOUT slot (sat-budget-exceeded-timeout);
;; signal-budget-exceeded gains a STORE-VALUE restart (set the call's budget)
```

### Slices

| Slice | Repo · version | Delivers | Depends on |
|-------|----------------|----------|------------|
| **L2b-1** | sat-protocol **0.2.0** | Cardinality / PB constraints and encodings, `minimize` strategies, budgets, hints, `:lex`, `backend-final-conflict` | L2 published |
| **L2b-2** | sat-protocol **0.3.0** | `sat-session`: incremental add / solve / minimize under assumptions, with a from-scratch default method | L2b-1 |
| **L2b-3** | new `egao1980/sat-backend-cdcl` **0.1.0** | CDCL backend with final-conflict cores and incremental sessions | L2b-1 for `solve` / cores; L2b-2 for sessions. Can start in parallel with L2b-2 |

#### L2b-1 — sat-protocol 0.2.0 (contracted)

**Given:**
- package exports;
- the `:at-most` node (slots, readers, `%make-at-most`);
- the GF lambda lists (`backend-minimize` with the 0.2 keys, `backend-final-conflict`);
- the `sat-budget-exceeded` `timeout` slot and report;
- the `store-value` restart of `signal-budget-exceeded`;
- the 0.1 search as `%linear-bdd`, so every 0.1 call keeps working;
- `unsat-core :minimal` dispatch;
- the rules in the headers of `src/cardinality.lisp`, `src/minimize.lisp`, `src/protocol.lisp`, `src/cnf.lisp` and `src/formula.lisp`;
- the conformance oracles in `tests/conformance/optimum.lisp`: brute-force optima, lexicographic comparison, the weighted chain family and its dynamic-programming (Viterbi) oracle;
- `reference-backend :propagate`.

**Stubbed** (`%l2b1-pending`):
- the five constructors and the five `cnf-add-*`;
- `:at-most` in `formula-eval`, `formula-assign`, `formula->sexp` and `sexp->formula`;
- the `to-cnf` hooks `%encode-at-most` and `%pg-at-most`;
- the 0.2 path of `minimize`, and `%minimize` (strategies, meter, hint, `:lex`);
- the default method of `backend-final-conflict`.

**Fixtures:** none on disk. The instances are seeded (the suite's 31-bit LCG): random 3-SAT with random weighted objectives, random formulas, and random weighted chains. A chain has 2–5 positions with 2–4 labels each, 25 % no-goods, soft costs 1–3, and one or two levels. The instances are sized so that DPLL proves each optimum in milliseconds.

**Tests:** 166 new Rove tests (counting parametrized rows) in 7 files, plus the 151 tests of 0.1, which are unchanged.

| File | Covers |
|------|--------|
| `tests/cardinality-test` (68) | Folding: 24 exact cases. `:auto` choice. Readers. Argument errors: `type-error`, and `sat-invalid-formula` with `use-value`. `formula-eval` against counting. Sexp round trip and malformed forms. `formula-assign` (encoding kept). Every encoding against brute-force enumeration: cardinality (n ≤ 5, every k), PB (random weights), nested in both polarities. Pairwise uses no auxiliary and exactly C(n, k+1) clauses; the others at most n·(k+1) auxiliaries. `to-cnf` = `cnf-add-pb-at-most`. CNF-level adders against brute force over existing clauses, their folding and their errors. Guarded constraints in `unsat-core :named` |
| `tests/minimize-protocol-test` (13) | What `backend-minimize` receives (index-level objective, `:lex`, hint, order and phase hooks, budget, timeout). Every `backend-solve` and `backend-final-conflict` call gets order and phase. The first call assumes the hint. Metered calls get an integer budget. Backend signals stay hidden. `:core-guided` calls `backend-final-conflict`. The CNF is left alone. `sat-no-backend` on the 0.2 path. The default final conflict is all assumptions. `store-value` stepping is signalled before every decision. The `timeout` slot. 0.1 calls |
| `conformance/strategy-test` (14) | Each strategy against brute force: random weighted CNFs (some UNSAT) and random formulas with Tseitin auxiliaries. Small cases: UNSAT is exactly two values; empty objective; assumptions; weight 0 and repeated or complementary entries; strata. The default equals `:linear-bdd`. A bad strategy is a `type-error` |
| `conformance/lex-test` (9) | Level order. Not a weighted sum. One level; empty and shared levels. UNSAT. A fresh cost list. Random instances against a brute-force lexicographic optimum. Bad lex objectives |
| `conformance/minimize-budget-test` (38) | `:budget 0` and `:timeout 0` with a complete non-optimal hint return the hint with `optimal-p` NIL; a cost-0 hint is optimal. With no model: `sat-budget-exceeded` (which slot ran out), `use-value`, `continue`. UNSAT within budget. A large budget is the same as none. An anytime sweep over budgets 0–24 (some budget returns an unproven incumbent; `optimal-p` only at the optimum). The budget is shared by `:lex` levels. Partial and inconsistent hints. Order and phase with each strategy. Argument errors. Hint forms |
| `conformance/chain-test` (19) | The DP oracle against enumeration (60 chains). Chains are clause-shaped. 14 chains per strategy against the DP optimum, with a valid labelling of that cost. Infeasible chains. One-hot through `sat-exactly-one` with each encoding. `:lex` chains against a lexicographic DP |
| `conformance/final-conflict-test` (5) | Random instances: the core is an ordered sublist of the assumptions and UNSAT with the CNF; on SAT the model is returned. The CNF is untouched. Budget. `unsat-core :minimal nil`: assumptions, named formulas, satisfiable input. `:minimal t` is the 0.1 result |

**On the stubs** (measured locally with `cl-repo test --system sat-protocol`, SBCL 2.4.11):
- The suite loads with no compile warnings.
- All 151 tests of 0.1 pass (1041 assertions).
- Of the 166 new tests, 154 fail on `%l2b1-pending` errors or downstream of one.
- The other 12 new tests pass, as expected: compatibility checks, the oracle self-checks, the given restart and condition slot, and the `:strategy :linear-bdd` rows, which run the 0.1 search.

The same suite was also loaded from the contract branch into a run of sat-backend-dpll's tests, in both configurations. Every 0.1 conformance and DPLL test passes, and so do the `:linear-bdd` rows, which checks the oracles against a real backend.

No implementation of the new parts was run, so the solver may find test bugs. Those go through a contract-fix commit.

#### L2b-2 — sat-protocol 0.3.0: `sat-session` (planned)

An incremental session over one backend. Names and argument details are settled in the contract.

- `(make-sat-session &key backend formula)`. `session-add` takes a formula or constraint; `session-add-clause` takes integer literals.
- `(session-solve session &key assumptions order phase budget)`, `(session-minimize session objective &key strategy budget timeout hint …)` and `(session-final-conflict session assumptions)`. Assumptions hold for one call only.
- `session-cnf` returns a copy.
- Backend GFs: `backend-make-session` and `backend-session-solve` (names settled in the contract). The default method keeps the clause store and re-solves from scratch, so every backend has sessions.
- Strategies on a session reuse their encodings between calls. A totalizer's outputs are tightened by unit clauses instead of being rebuilt.

**Given:** the session class and GFs, conditions (adding to a closed session), default methods' contract. **Stubbed:** the default methods, the session front ends, and the strategies' session path. **Fixtures:** seeded add / solve sequences.

**Tests:**
- Random interleavings of adding and solving give the same status and models as a fresh `solve` on the accumulated clauses.
- Assumptions do not persist between calls.
- `session-minimize` equals `minimize` on the same CNF.
- Budgets are per call.
- A conformance file every backend runs, including a recording backend that shows the default method re-solves.

#### L2b-3 — sat-backend-cdcl 0.1.0 (planned, cl-stack#370)

A new repo, `egao1980/sat-backend-cdcl`, created the day the slice starts. It is pure Lisp and depends on sat-protocol only.

**The backend:**
- two watched literals;
- 1UIP conflict analysis with recursive clause minimisation;
- VSIDS with phase saving;
- Luby restarts, then LBD-based (glucose-style);
- learnt-clause database reduction by LBD;
- assumptions as the first decision levels, with **`backend-final-conflict` specialised** to the final conflict;
- `:order` / `:phase` honoured (an order hook replaces VSIDS);
- `:budget` counting decisions through `signal-budget-exceeded`;
- the L2b-2 session GFs specialised for incremental solving: learnt clauses and activity survive between calls.

No preprocessing or inprocessing in 0.1.0.

**Given:** the class, its slots (heuristic parameters, statistics), the method signatures, and the search loop specified in the header (as sat-backend-dpll's). **Stubbed:** the search, the analysis, the restart and reduction policies, the final conflict, the session methods. **Fixtures:** SATLIB-style uf/uuf DIMACS files (20–75 variables) and the weighted chain family at consumer scale (a generator and recorded seeds).

**Tests:**
- The sat-protocol conformance suite (0.1, L2b-1, and L2b-2 once it lands).
- Status against sat-backend-dpll on random 3-SAT at the threshold (50–100 variables) and on the fixtures.
- Final-conflict cores are ordered sublists and UNSAT (checked with DPLL).
- Learnt clauses are implied by the input (checked with DPLL on small instances).
- Statistics.
- A `cl-stack-demos` benchmark on chains of about 500 soft literals, with timings committed, against the ≤ 5 s target.

## check-model (logic-protocol 0.5.0)

An independent checker in `logic-protocol/conformance` ([logic-protocol#13](https://github.com/egao1980/logic-protocol/issues/13), epic [#615](https://github.com/egao1980/cl-stack/issues/615), layer A). It shares no code with any backend. It reads the program through the front functions and evaluates bodies and built-ins with a naive nested loop.

```lisp
(check-model program &key model base rules proofs why-not) → T   ; or model-check-failure
(check-proof proof &key model base rules)  (check-why-not why-not &key model rules)
(check-delta delta before after)  (check-tick before-model after-base rules)
(check-weak program rules instances &key groundings model)
(checked program form) → delta              ; a write, then delta + check-model (+ check-tick)
```

- It checks that the model is closed and supported, stratum by stratum (order from `stratify`), so the model is the perfect model.
- Every `explain` proof is checked: rule instance, premises in the model, negations false, built-ins true, finite, no fact below itself. Why-not reasons are checked on a sample of absent facts.
- Every conformance test that builds a program ends with `check-model`. Incremental, delta and time-step writes go through `checked`. Planted errors (extra fact, missing fact, cyclic proof) are refused.
- Planned for later ([logic-protocol#16](https://github.com/egao1980/logic-protocol/issues/16)): the ASP stable-model check and the `logic-protocol/sat` grounding check.

## Real numbers (logic-protocol 0.6.0, policy-protocol 0.5.0)

Probability thresholds and other non-integer cut-offs ([logic-protocol#18](https://github.com/egao1980/logic-protocol/issues/18)).

- **Constants:** rationals are constants: integers and ratios (`9/10`). `<`, `<=`, `>`, `>=` compare any two rationals; `=` / `/=` stay `EQUAL`, which is numeric equality on rationals.
- **Floats are read exactly:** every front function (facts, rules, patterns, `:assume`, `explain`) reads a float as `(rational x)`, through the exported `exact-form`. That is the value CL itself uses when it compares a float with a rational (CLHS 12.1.4.1). So `0.5d0` and `1/2` are one constant, and a comparison gives the answer the float comparison gives, also at the edges (`0.9d0` is a little above `9/10`). Answers hold the rational; `(float r 1d0)` gives back the same double.
- **Refused:** NaN and infinities (`logic-syntax-error` with a reason). A float is never a constant on its own.
- **Order:** rationals by value < strings < symbols.
- **Datalog** (0.6.0) compares rationals. There is no ASP or Prolog backend yet; they share the protocol's terms when they land.
- **policy-protocol 0.5.0:** in `(OP (REL ARG...) N)` both N and the context value may be any finite real, from the DSL, JSON or TOML. Explanations print a ratio a double holds exactly as that double (`0.9`). `policy-to-json` refuses a ratio no double holds (`1/3`), so a round trip never moves a threshold.
- **A value that is not a number (policy-protocol 0.9.0, [#30](https://github.com/egao1980/policy-protocol/issues/30)):** a threshold that meets a present fact whose value is not a number (`(amount "5")`) makes its layer decide `:forbid`, whatever the kind of the rule, with the rule's id and feedback that names the fact and not its value. Until 0.8.1 the rule was skipped, so a `forbid` over a limit did nothing. A fact that is absent is an ordinary non-match. The code `policy-to-lisp` writes does the same.
- **First user:** capability-protocol 0.4.0's `decision-interceptor` (blackboard-protocol#18): deny / ask / allow p-cuts are a policy; `decision-evidence` explains the decision.

```lisp
(make-policy :rules '((forbid :id "deny" :when (>= (risk tool) 0.9d0))
                      (ask :id "ask" :when (>= (risk tool) 1/3))
                      (permit :id "allow")))
(evaluate-policy p (make-policy-request :action "x" :context '((risk tool 0.95d0))))  ; forbid
```

## Aggregates (logic-protocol 0.7.0, logic-backend-datalog 0.7.0)

"The first free day after D" without counters or day chains ([logic-protocol#7](https://github.com/egao1980/logic-protocol/issues/7), for the holiday-calendar migration, cl-stack-calendars#150).

```lisp
(rule (substitute ?h ?t) :- (arrive ?h)
      (aggregate :min ?t ?d (free ?d) (> ?d ?h)))
```

- **Forms:** `(aggregate :min|:max|:sum RESULT TERM LIT…)`, `(aggregate :count RESULT LIT…)`. `aggregate` is a reserved name.
- **Group by:** the aggregate's variables shared with the rest of the rule; they must be bound outside. The others are local and are left out of proof bindings and query answers.
- **Empty groups:** `:min` / `:max` derive nothing; `:count` / `:sum` give 0, so `(aggregate :count 0 …)` reads "there is none".
- **Stratification:** relations read inside an aggregate are in a lower stratum. Aggregating through recursion signals `logic-aggregate-cycle` (a `logic-unstratifiable`, same restarts) with the cycle.
- **Proofs:** one `aggregate-step` per aggregate (value, count, up to 8 witnesses). A first-free-day step is one node: proof height 9 against 805 for the old queue walk.
- **Feature:** `:aggregates`. Datalog 0.7.0 has it; a year of calendar rules (427 days, competing holidays over a year end) builds in about 2 ms. ASP and Prolog backends get it when they land.
- **No successor built-in:** with `:min` and `:max`, first-in-first-out substitutes are three rules (logic-protocol README).

## One rule set, many fact sets (logic-protocol 0.8.0, logic-backend-datalog 0.8.0)

For callers that build many small models from one rule set, such as a holiday calendar's year models ([logic-backend-datalog#20](https://github.com/egao1980/logic-backend-datalog/issues/20), [logic-protocol#21](https://github.com/egao1980/logic-protocol/issues/21), cl-stack-calendars#150).

```lisp
(defvar *rules-only* (make-program :rules rules))          ; parse, check, compile once
(query *rules-only* '(day-status ?d ?n) :assume year-facts) ; one read, nothing kept
(copy-program *rules-only* :facts year-facts)              ; a full program per fact set
```

- **`copy-program`** (new): a program with another's backend, rules, base facts and model, then `:facts` asserted. Writes to either stay there. Copying is a read, so many threads may copy one program. Backends implement `backend-copy-state`; the default rebuilds through the backend GFs.
- **Deltas** from `update`, `add-rules` and `tick` are sorted on first read; most callers never read them.
- **Datalog fresh load:** an update that only asserts, into a model that is small next to it (rules-only, empty, a copy or an `:assume` overlay of one), rebuilds the reached relations from scratch with no incremental bookkeeping. Same model and delta. Positions are indexed on first lookup.
- **Cost:** a calendar year model (43 rules with negation and aggregates, 1162 facts) takes 0.47 ms by `:assume`, 0.49 ms by `copy-program`, 0.77 ms by `make-program` (was 2.0 / — / 3.4 ms on 0.7.0; SBCL arm64).

## Choices and constraints (logic-protocol 0.11.0)

**Built (2027-01-01)**, [logic-protocol#42](https://github.com/egao1980/logic-protocol/issues/42). First user: the `constraints` experts and checkers of demiurge 0.21.0 (demiurge#96).

The program says what holds, a choice what may be picked, a constraint what may not hold together. The system `logic-protocol/choices` (nick `stack-logic-choices`) finds a pick, or the rules and facts that leave none. It depends on `logic-protocol` and `sat-protocol` and loads no backend of either; `logic-protocol` itself still needs no solver.

```lisp
(defvar *rules*
  (list (parse-rule '(rule (choice 1 1 (each (:at ?t ?s) (:slot ?s))) :- (:task ?t)) :name "one-slot")
        (parse-rule '(rule :- (:before ?a ?b) (:at ?a ?s) (:at ?b ?r) (>= ?s ?r)) :name "in-order")))

(solve-choices program *rules* &key fixed backend budget logic-budget) ; => a CHOICE-ANSWER
(check-choices program *rules*)                                        ; the checks alone
```

- **`(each ATOM LIT…)`** is new in the grammar of a choice: the atom for every binding of its own variables under which the literals hold, clingo's `atom : lit, …`. `rule-choice-elements` reads the elements; their conditions count for safety and stratification.
- **The answer:** `answer-status` is `:solution`, `:none` or `:budget`. `answer-facts` are the chosen facts, sorted; `answer-support` names the choice and the facts that allow one. `answer-core` has the `ground-instance`s that cannot hold together (`instance-rule`, `instance-body`, `instance-atoms`), none of them superfluous when no budget was given.
- **`:fixed`** checks a given pick with the same rules: of those relations exactly the given atoms are true. `answer-unsupported` lists atoms that no choice allows.
- **The subset:** one layer of choices on a definite program, so the answers are those of ASP. No rule of the program derives a chosen relation, a choice reads none, and a constraint reads nothing the program derives from one: `logic-choice-error`. Weak constraints are not taken.
- **`logic-backend-asp` (L5)** is still to come: recursion through choices, aggregates over them and `#minimize`. Rules written for this system stay valid there, and it can take over the grounding.
- **Deterministic** on a deterministic SAT backend: the facts are sorted and every call starts anew.
- **Tests:** 23, among them 60 random colourings of small graphs against brute force.

## Policies as plain Lisp (policy-protocol 0.7.0)

For callers that cannot load the logic stack at run time: a policy is written once with `defpolicy`, compiled to one plain `defun`, and the printed form is committed ([policy-protocol#22](https://github.com/egao1980/policy-protocol/issues/22); first user cl-stack-ssl#81, macOS trust settings). Measured for cl-stack-ssl: the logic stack adds 11 systems and +109–132 ms load on SBCL, +164 ms on CCL, +2.6 s on ABCL; one decision takes 0.35 ms (SBCL) to 7.9 ms (ABCL) by `evaluate-policy`.

```lisp
(policy-to-lisp policy :function-name 'my-pkg::trust-decision)
;; → (defun my-pkg::trust-decision (context) ...)
(my-pkg::trust-decision '((user deny) (anchor)))   ; → :forbid, "user-deny"
```

Locked decisions:

- **`policy-to-lisp policy &key function-name`** → one form `(defun FUNCTION-NAME (CONTEXT) ...)`. POLICY: a policy or a layered policy. FUNCTION-NAME: a non-NIL symbol with a home package other than `keyword` and `common-lisp`, else `type-error`.
- **The function** takes a request context (ground facts, as `evaluate-policy`'s `:context`) and returns two values: the effect (`:permit` `:ask` `:forbid` `:no-decision`) and the deciding rule's id (the `policy-rule-id` of `decision-rule`, a named default included), or NIL. For every valid context it equals `evaluate-policy` on that context with any action and resources: names compare case-insensitively, numbers exactly (a float as `rational`), thresholds, `not` / `and` / `or`, both combining modes, plain and named defaults, layers that only tighten.
- **Plain Lisp:** the form holds only conses, symbols, strings, characters and rationals; every symbol is in `common-lisp`, a keyword, or interned in FUNCTION-NAME's home package (locals and helpers go there). It prints with `with-standard-io-syntax` (`*package*` that package) and reads back `equal`, and it loads and runs with no policy-protocol, logic-protocol or backend. `policy-to-lisp` itself needs no logic backend.
- **Deterministic:** policies with `equal` `policy-form` and the same FUNCTION-NAME give `equal` forms, so a caller commits the printed form and a test regenerates and compares.
- **Subset:** rules with action `"*"`, resource `"*"` and no obligations; defaults for every action. Anything else (an action glob, a resource pattern, an obligation, an action-scoped default) signals **`policy-compile-unsupported`**, a `policy-error`: `policy-error-policy` the policy or layer, `policy-error-form` the rule's `policy-rule-form` (or the default), `policy-error-reason` a sentence. No restarts: a partial function would decide differently.
- **Explanations** stay on the policy side: the caller keeps the `defpolicy` (a test or build system loads it) for `policy-explain`; the generated function returns the rule id.

Tests: `tests/to-lisp-test.lisp` (oracle `evaluate-policy` over every subset of a small fact universe per policy, literal rows, form shape, print / read, determinism, no backend, refusals).

0.7.1 ([policy-protocol#24](https://github.com/egao1980/policy-protocol/issues/24)): every string in the form is a `(simple-array character (*))`, so a form printed on SBCL has no `#A` base-strings and reads on CCL and ABCL.

## Relations a policy reads (policy-protocol 0.8.0)

A caller that keeps a decision asks again only when a fact it depends on changes ([policy-protocol#21](https://github.com/egao1980/policy-protocol/issues/21); first user command-protocol's `command-dependencies`, ui.md decision 23). It needs the context relations a policy's rule conditions read, without its own copy of the condition grammar.

```lisp
(policy-relations 'limits)              ; → ("in-progress" "mode" "risk")
(policy-rule-relations rule)            ; → ("mode" "risk")
```

Locked decisions:

- **`policy-relations policy`** → the relation names the conditions of POLICY's rules read. POLICY: a policy, a layered policy (every layer) or a `defpolicy` name, as `policy-to-lisp` takes. An undefined name or any other object signals `policy-error`.
- **`policy-rule-relations rule`** → the same for one `policy-rule`; a named or action-scoped default reads nothing (NIL). Not a `policy-rule`: `type-error`.
- **Names:** each relation is its NAME (model.lisp: `(string-downcase (string x))`), so `(Mode x)`, `("MODE" y)` and `(:mode z)` all read `"mode"`. Only the relation, never its arguments. A threshold `(>= (in-progress client) 3)` reads its atom's relation, `"in-progress"`; `(< a b)` with plain arguments is an atom and reads `"<"`. Relations under `not`, `and`, `or` count.
- **Shape:** a fresh list of strings, each once, sorted by `string<`; NIL when no rule has a condition. Action globs, resource patterns, obligations and feedback do not matter. The same policy from DSL, sexp text or JSON gives the same list.
- No logic backend needed.
- The code `policy-to-lisp` writes reads only these relations. Since 0.8.0 it also checks its context as `evaluate-policy` does (policy-protocol#26): a fact like `(:mode nil)` signals an `error` (a `simple-error`; the form does not load policy-protocol).

Tests: `tests/relations-test.lisp`; `tests/to-lisp-test.lisp` for the generated code.

## DRed model (logic-backend-datalog 0.4.3)

A Quint model of the incremental maintenance, replayed against the backend ([logic-backend-datalog#10](https://github.com/egao1980/logic-backend-datalog/issues/10), epic [#615](https://github.com/egao1980/cl-stack/issues/615), layer B). The model is a `defspec` in `tests/spec/dred.lisp` (system `logic-backend-datalog/spec`), emitted to `tests/spec/Dred.qnt`.

- One program over 3 constants: closure with a cycle and a chord, mutual recursion, a fact with two derivations, negation over lower strata, two rule groups for `add-rules`, `:next` rules.
- The actions are `update`, `add-rules` and `tick`. Each one is over-delete, re-derive, insert, stratum by stratum.
- The invariants: the model is the least model from scratch and closed, the delta is the net change, every fact has a derivation, and a fact that keeps a second derivation survives.
- TLC covers every reachable state locally (36,124). The test-op replays 12 frozen `--mbt` traces (240 steps) under `:reference` and `:auto`, and needs a trace of a broken model (no re-derive) to diverge.

## Proofs (sat-protocol 0.4.0, 0.5.0)

UNSAT answers come with a DRAT proof ([sat-protocol#11](https://github.com/egao1980/sat-protocol/issues/11), epic [#615](https://github.com/egao1980/cl-stack/issues/615), layer A). The checker lives in `sat-protocol/conformance`, written apart from every backend.

```lisp
(backend-features backend) → (:proof)          ; the backend logs DRAT lines
(solve f :proof sink)  (minimize f obj :proof sink)  (unsat-core f … :proof sink)
(make-sat-session :proof sink)                  ; every search of the session
(make-proof-collector) (proof-records c)        ; one record per search
(proof-record-cnf r) (proof-record-assumptions r) (proof-record-lines r) (proof-record-status r)
(write-drat r stream) (read-drat text) (proof-record-problem r)   ; DIMACS / DRAT for drat-trim
(check-unsat-proof cnf proof &key assumptions) → T | (values nil line reason)
(check-model cnf literals &key assumptions)  (check-proof-record r)
```

- A record is one search: the CNF the backend saw (after `to-cnf`, cardinality encodings, `minimize` bounds), its assumptions, its lines, its answer.
- Backends read `*proof-sink*` once per search and `proof-add` / `proof-delete` lemmas. Under assumptions the proof ends with the clause of negated assumptions.
- Stateful sessions give cumulative records (every input and line so far), so kept learnt clauses must be RUP.
- `check-unsat-proof` does forward RUP, and RAT on the first literal. The conformance proof checks skip on a backend without `:proof`. A backend without it signals `sat-proof-unsupported` (`continue`: no proof).
- sat-backend-dpll **0.2.0** logs ([sat-backend-dpll#2](https://github.com/egao1980/sat-backend-dpll/issues/2)): one RUP clause per refuted branch (the negated path of assumptions and decision values), one RAT clause per pure literal, deletes a refuted subtree's clauses, ends with the negated assumptions. Every conformance proof check runs on it. Without a sink the search costs the same (PHP(10,9): 646 ms vs 603 ms on 0.1.0); a collector about 2.7x.
- sat-backend-cdcl **0.3.0** logs ([sat-backend-cdcl#5](https://github.com/egao1980/sat-backend-cdcl/issues/5)): each learnt clause after minimisation, each clause a reduction deletes, the empty clause or the negated final-conflict clause. Stateful sessions check too. A sink changes no answer or statistic; without one the gate instances run as fast as on 0.2.0 (within noise). drat-trim verifies its proofs.

### Certificates (sat-protocol 0.5.0)

Optima and cores come with proofs too ([sat-protocol#12](https://github.com/egao1980/sat-protocol/issues/12)). This needs a backend with `:proof`.

```lisp
(minimize f obj :certificate t) → model cost optimal-p certificate   ; any strategy, plain or :lex
(unsat-core f … :certificate t) → core t certificate
(certify-optimum backend cnf objective literals &key assumptions encoding)   ; index level
(certify-core backend cnf inputs core)
(check-optimum-certificate c)  (check-core-certificate c &key inputs)       ; sat-protocol/conformance
```

- Optimum: the model, its cost per level, and per level of positive cost a proof that "earlier levels at their optimum, this level <= cost - 1" is UNSAT. The checker recomputes the costs and builds the bounds itself.
- Core: a proof that the CNF under the core alone is UNSAT. Every core member must be an input.
- Trusted: the cardinality encodings (exhaustive small-scope test in sat-protocol) and the formula-to-CNF mapping.
- The conformance minimize, lex, strategy, core and final-conflict tests check certificates on every logging backend.

### A budget for cores (sat-protocol 0.9.0)

`(unsat-core formula … :budget n)`, [sat-protocol#30](https://github.com/egao1980/sat-protocol/issues/30): each search of the core gets `n` decisions, as `infeasible-core` has it in [optimize](optimize.md). A formula not proven unsatisfiable within `n` signals `sat-budget-exceeded`, as `solve` does. After that an element stays unless the rest was proven unsatisfiable within `n`, so the core is unsatisfiable and may be larger than a minimal one. The search of a `:certificate` is not bounded. Backends need no change: the budget goes through `backend-final-conflict`.

### Quint models (sat-protocol 0.6.0, sat-backend-cdcl 0.4.0)

Layer B of [#615](https://github.com/egao1980/cl-stack/issues/615): each model is one `defspec` (spec-protocol), emitted to Quint, checked by TLC on a small bound, and replayed against the code.

- Sessions ([sat-protocol#13](https://github.com/egao1980/sat-protocol/issues/13)): `sat-protocol/spec`. Clause levels with push / pop, assumptions, answers, models, cores, all brute force over 3 variables. 12 frozen `quint run --mbt` traces in `sat-protocol/conformance`; `session-driver` replays them on `*sat-backend*`, so every backend's test-op runs them (CDCL native sessions, DPLL through the default path). Push / pop map to selector variables; models and cores are checked by evaluation.
- CDCL search ([sat-backend-cdcl#6](https://github.com/egao1980/sat-backend-cdcl/issues/6)): `sat-backend-cdcl/spec`. Decide, propagate, conflict, 1UIP analysis, learn, backjump, restart, forget. `cdcl-backend :trace-hook` reports the solver's events; the tests replay traced runs on the model step by step and check the watch lists at each decision. Six frozen runs re-run on the solver with forced `:order` / `:phase`.

```lisp
(sat-protocol/conformance:replay-session-traces :backend b)       ; => 12, or a spec-conformance-divergence
(make-instance 'cdcl-backend :trace-hook (lambda (event &rest args) …))
```

---

## Non-goals

- Our own WAM or Prolog compiler, SMT, or first-order theorem proving.
- Relationship-based access control (Zanzibar / SpiceDB) in 0.1.0. Relation tuples are facts, so a later backend or index can add it.
- Probabilistic decisions. Those are decision-protocol's. A policy may consume one as a fact.
- Replacing confinement. `confinement-decide` stays compute-protocol's oracle. A policy decides *whether* to run confined, and the backend enforces it.

## Checklist

- [ ] **L0** logic-protocol + logic-backend-datalog 0.1.0 (after R4d-4b)
- [ ] **L1** policy-protocol 0.1.0 (golden ai-agent-protocol semantics)
- [ ] **L2** sat-protocol + sat-backend-dpll 0.1.0, bridge, policy analysis (cl-repository deferred)
- [ ] **L2b-1** sat-protocol 0.2.0 (contracted: [sat-protocol#3](https://github.com/egao1980/sat-protocol/pull/3)) · **L2b-2** sat-protocol 0.3.0 sessions · **L2b-3** sat-backend-cdcl 0.1.0
- [ ] **L3** canvas forms on fact deltas
- [x] **L4a** ai-agent-protocol (0.28.0)
- [ ] **L4b** cl-stack-code (+ Quint / MBT) · **L4c** agent-tools · **L4d** compute-protocol · **L4e** lisp-mcp · **L4f** cl-stack-pathlib, mcp-backend-streamable-http, cl-stack-oauth2
- [ ] **L5** logic-backend-asp 0.1.0 (scheduled after L2)
- [ ] **L6** logic-backend-prolog (import, on demand)
