# Agent policy: decision points as middleware, agent-written policies as checked Datalog

**Status:** **draft**. The design was decided on 2026-12-03. Nothing is built.

**Repos:**

- [`ai-agent-protocol`](https://github.com/egao1980/ai-agent-protocol): requests, defaults, `policy-middleware`, the spend cap.
- [`middleware-protocol`](https://github.com/egao1980/middleware-protocol): `handle` and mixins.
- [`logic-protocol`](https://github.com/egao1980/logic-protocol) and [`logic-backend-datalog`](https://github.com/egao1980/logic-backend-datalog): policy evaluation.
- [`sat-protocol`](https://github.com/egao1980/sat-protocol) and the planned `logic-protocol/sat` bridge: the check before load.
- [`llm-protocol`](https://github.com/egao1980/llm-protocol): prices and budgets.

**Builds on:** [ai-agent.md](ai-agent.md), [middleware.md](middleware.md), [logic.md](logic.md), [conversation.md](conversation.md) and [confinement.md](confinement.md). The restricted-IR / validator / profile pattern comes from [template.md](template.md).

**Consumers:** cl-stack-code and demiurge spaces ([demiurge#27](https://github.com/egao1980/demiurge/issues/27)).

**Responds to:** Ron Yifeng Wang and Aditya Akella, "Agent Harnesses Need Their eBPF", UT Austin InfraAI, 2026-12-01, <https://ut-infraai.github.io/2026/12/01/agent-harnesses-need-their-ebpf/>.

An agent run makes many small decisions: when to compact and what to keep, how to treat a large tool output, whether to stop, how much effort to spend, whether a call fits the budget. Today ai-agent-protocol makes them with fixed knobs. This brief turns each point in a run into a request that the agent handles with middleware-protocol's `handle`. Two mechanisms share the work. Concerns that wrap a step (spend cap, telemetry, timing, sessions, permission plumbing) are CLOS mixins. Decisions are conditions: the default method signals a decision condition inside a `restart-case`, and whoever handles it in the dynamic context chooses through the `use-decision` restart. That restart checks the operator's rules before it accepts anything. **The restart site is the mechanism; handlers are policies.** Agents write policies as Datalog data, which a trusted handler evaluates. A policy loads only after a check shows that no state in its declared domain breaks an operator rule.

```text
 agent loop ── (handle agent request) ──►  spend-cap mixin       (:around: reserve → call-next-method → settle)
                                           telemetry mixins      (:before / :after, observe)
                                           policy-middleware     (:around: binds the Datalog handler)
                                           default method        (signals a decision condition)
                                                │  restart-case: use-decision (checks operator rules) · use-default
                                                ▼
                        handlers in the dynamic context, innermost first:
                        Datalog policy · demiurge space · approval UI · REPL · tests · none → default

 agent-written policy (Datalog sexps) ──► check against operator violation rules ──► load or counterexample
```

---

## Problem

The decisions an agent run makes are spread over special-purpose settings in ai-agent-protocol 0.19.0:

| Decision | Today |
|----------|-------|
| Compact the history | settings extra `:compaction` (a conversation memory) and `:compact-at`, else the model's context window less `max-tokens` (default reserve 4096). Once more on `llm-context-overflow`. `compact-turns` keeps a summary and a verbatim tail; there is no per-turn choice. Event `:compacted` |
| Retry a failed generate | `:retry-policy` (default `*retry-policy*`), by `llm-retry-class` (`:rate-limit`, `:overloaded`, `:transient`). Event `:retry` |
| Stop at the step limit | `agent-settings-max-steps` (default 20), `agent-max-steps` signalled with `continue` / `abort`, then one wrap-up generate with tools off (`:max-steps-wrap-up`, `:max-steps-prompt`). Event `:wrap-up` |
| Continue a cut-off answer | `:max-continuations`, `:length-retry-max-tokens`. Events `:continuation`, `:truncated` |
| Run a tool | `{action, resource, effect}` permission rules, last match wins, deny on any resource wins; `:permission-policy` only tightens; `:ask` pauses for approval. Event `:permission` |
| Spend | Nothing in the loop. llm-protocol/router has a `budget-policy` that counts usage after each call and refuses once a scope is over its `llm-budget` |

Each knob is a number or a function chosen in advance. None of them can look at the run's state ("this tool keeps failing", "we are at 80% of the budget", "this turn holds the error the user asked about") and none can be changed by the agent itself, which often knows best what it still needs.

The paper shows that letting the agent write these decisions pays off. Its harness, ext, keeps the mechanisms (token counting, context rendering, cost reservation) and lets agent-written policies attach at about fifteen typed hooks: compaction (per turn: keep, mask or drop), tool outputs, the stop check, review, effort and revision. Policies are written in a loop-free subset of Python. They read a read-only view of the state and return typed decisions. Before a policy loads, Z3 checks it against eleven default rules plus the operator's rules (about 24 ms per load). A failed check returns a counterexample to the authoring model, which repairs the policy. A policy that fails at run time falls back to the default behaviour. A spending cap reserves the worst-case cost before each call and reconciles with the billed cost after it. They report higher success at similar cost, the cap held in every capped run, and zero rule violations in more than 550 runs.

The stack already has the pieces for the same split: middleware-protocol for the hooks, logic-protocol for a language that always terminates and explains itself, sat-protocol for the check. This brief puts them together.

---

## Decisions

| # | Decision |
|---|----------|
| **D1** | **Every point is a request.** Each point in a run is a request object handled by the agent: `(handle agent request)`. Request classes are listed in the [table below](#requests-hooks). The agent's class is a middleware-protocol handler. |
| **D2** | **Wrapping is CLOS method combination.** Concerns that wrap a step are mixins with methods on `handle`: the spend cap (`:around`: reserve, `call-next-method`, settle in `unwind-protect`), telemetry and timing (`:before` / `:after`), sessions, permission plumbing (the approval pause, the always-allow store). Order is the class precedence list: the leftmost mixin is outermost. |
| **D3** | **Decisions are conditions and restarts.** The default `handle` method of a decision request signals a decision condition (`compaction-point`, `effort-point`, `stop-point`, ...) that carries the read-only state view, inside a `restart-case` with `use-decision` (a value) and `use-default`. Choosers are handlers in the dynamic context: the Datalog policy handler, a demiurge space, a REPL session, tests, a human approval UI. An unhandled decision that reaches a UI or the debugger shows up as a restart menu, which is what `:ask` means. No handler: the default decision. |
| **D4** | **Operator rules live in the restart.** `use-decision` checks the operator's `violation` rules before it accepts a value. A violating value is refused: the restart signals `decision-refused` (with the counterexample and proof), then falls back to the default. Every chooser must go through this restart, so handler order (innermost first, the first restart invoked wins) can never bypass the operator rules. The restart site is the mechanism; handlers are policies. |
| **D5** | **Mixins and restart sites are trusted code.** They are full Lisp, so only the harness, the operator and installed skills (loaded as ASDF systems) add them. Agents never do. |
| **D6** | **Agent-written policies are Datalog data.** A policy is a plain sexp: a name, a version, the hooks it serves, its domain and its rules. It holds no Lisp. It is read with `*read-eval*` NIL and no interning, as `load-policy` reads settings. Policies are versioned and diffable, and they live in the conversation store or in a demiurge space. |
| **D7** | **One trusted handler evaluates them.** `policy-middleware` is a mixin whose `:around` method binds a handler for decision conditions around `call-next-method`. The handler turns the condition's state view into facts (`tokens-used`, `step-kind`, `tool-failed`, `cost-so-far`, ...), asserts them into a logic-protocol program that holds the loaded policies, queries the decision predicate (`compact(Turn, keep|mask|drop)`, `effort(high)`) and invokes `use-decision`. Datalog always terminates and every decision has a proof trace, so "why was turn 12 dropped" has an answer. |
| **D8** | **Missing or failed means default.** No decision, two conflicting decisions, a logic error or a budget overrun: the handler declines (returns without invoking a restart), so an outer handler may still choose, and with none the default applies. |
| **D9** | **Check before load.** A policy loads only if no state in its declared finite domain derives a violation. The check grounds the program and asks sat-protocol for a state that does. If one exists, the author gets it back as a counterexample: a set of facts and the proof of the violation. The run-time check in `use-decision` (D4) stays as a second line for anything the domain did not cover and for choosers that were never checked (a person, a REPL). |
| **D10** | **First step changes nothing.** ai-agent-protocol moves today's knobs onto `handle` requests, with today's behaviour as the default decisions and methods. Every existing test passes untouched. ai-agent-protocol becomes a middleware-protocol consumer. |
| **D11** | **Spend cap is a mixin.** Before each model call it reserves the worst-case cost; after the call it settles against billed usage; a call that would go over the cap is refused with a condition that has restarts. |
| **D12** | **Policies and caps live at the agent level.** Policy middleware, decision points, the spend cap and its reservations belong to ai-agent-protocol. llm-protocol stays low level by design: it reports usage and prices and keeps its existing per-scope `budget-policy`, but has no reservations, policies or decision hooks. (User decision, 2026-12-03.) |
| **D13** | **Permissions are one instance of this mechanism.** Deciding whether a tool call runs is the `permission-point` decision on `tool-call-request`, like any other decision. Today's `{action, resource, effect}` rules become the default policy (Datalog through policy-protocol, which is also L4a's migration). `:ask` is an unhandled or `(ask)` decision that reaches the approval UI as a restart menu. `:permission-policy`'s rule that agent policies only tighten becomes a default operator `violation` rule (a policy may not permit what the operator's layer asks about or forbids), checked like every other rule before load and at `use-decision`. There is no separate permission engine. (User decision, 2026-12-03.) |
| **D14** | **Guardrails are instances too.** Input checks (a user or peer message before it enters history: prompt injection, PII, off-topic), output checks (a model response before it is accepted or shown: schema, PII, policy, leaked secrets), tool-argument checks and tool-output checks are decision points like the rest. Detectors are trusted mechanisms: mixins or handlers that run a classifier, a regex set, an LLM judge or a schema check and publish what they found as facts (`(flag pii email)`, `(injection-score 7)`, `(schema-valid)`). The decision about what to do with those facts (accept, redact, retry with feedback, ask, refuse) is a policy, written and checked like any other, with operator rules such as "secrets never leave in output". Detectors that cost model calls are wrapped by the spend cap like any other call. (User decision, 2026-12-03.) |

### Why two mechanisms

- **Conditions cannot wrap.** A handler runs while the condition is signalled and then either transfers control or returns. It cannot run code after the step has finished, so it cannot settle a reservation, time a call or commit a session. `:around` with `call-next-method` and `unwind-protect` can.
- **CLOS alone does not fit decisions.** Method combination ties composition to classes: who decides is fixed when the agent's class is built. Code outside the agent (the space the run belongs to, a REPL session, a test, a person at a UI) cannot take part. Handlers are bound by the caller, so the dynamic context decides who chooses, and the same run can be steered by a policy in one place and a person in another.
- **The restart keeps it safe.** Handlers are open to anyone in the dynamic context, so the operator rules cannot be one handler among many. They sit inside `use-decision`, the only way to make a choice.

Why Datalog for agent-written policies? The template brief settled the pattern of a restricted IR checked by a validator against a trust profile, compiled by trusted code. Here the IR is Datalog. It has no loops, no function symbols and no side effects, so evaluation is finite. Range restriction and stratification are checked when a rule is added (`logic-unsafe-rule`, `logic-unstratifiable`). Every query runs under a budget. The same rules ground into propositional clauses for the check. A loop-free Python subset gives the same safety but needs its own parser, interpreter and SMT encoding. Datalog reuses Track L as it stands.

---

## Requests (hooks)

Every request inherits `agent-request`, a subclass of middleware-protocol's `request`, so it carries the property bag. Slots common to all: the run, the step, and a read-only state view. Every request goes through `handle`, so wrapping mixins (telemetry, timing) see all of them. The **Kind** column says what else happens. *Wrapped*: the request is a step that mixins wrap; its default method does the work. *Decision*: the default method signals the named decision condition inside `restart-case` (`use-decision`, `use-default`). Some requests are both. The state facts are what the Datalog handler asserts; the decision predicates are what it queries. "Default" is today's ai-agent-protocol behaviour.

| Request class | Kind | When | State facts (examples) | Decision predicates | Default (today) |
|---------------|------|------|------------------------|---------------------|-----------------|
| `step-request` | Decision: `step-point` | Start of each step, before the step limit check | `(step ?n)`, `(max-steps ?m)`, `(tool-failures ?k)`, `(cost-so-far ?c)`, `(spend-room ?r)` | `(continue)`, `(wrap-up)`, `(finish ?reason)` | Count steps; at `max-steps` signal `agent-max-steps` (`continue` / `abort`), then one wrap-up generate with tools off, finish `:max-steps` |
| `compaction-request` | Decision: `compaction-point` | Before a generate, and once on `llm-context-overflow` | `(tokens-used ?t)`, `(context-window ?w)`, `(reason :threshold\|:overflow\|:manual)`, per turn: `(turn ?id)`, `(turn-kind ?id :user\|:assistant\|:tool-result)`, `(turn-age ?id ?a)`, `(turn-tokens ?id ?k)`, `(turn-failed ?id)`, `(turn-pinned ?id)` | `(compact ?id :keep\|:mask\|:drop)`, `(summarize)` | Compact with the `:compaction` memory when the anchored token count exceeds `:compact-at` (or window less `max-tokens`); `compact-turns` keeps a summary plus a verbatim tail and never splits a tool call from its result |
| `llm-call-request` | Wrapped (spend cap, timing, telemetry) | Each generate | `(model ?m)`, `(max-tokens ?k)`, `(estimated-input ?t)`, `(spend-room ?r)`, `(attempt ?n)` | none; the spend cap refuses through its own condition | Generate with the run's settings; no cap |
| `retry-request` | Decision: `retry-point` | A generate failed | `(failure-class :rate-limit\|:overloaded\|:transient\|:context-overflow)`, `(attempt ?n)`, `(status ?s)`, `(retry-after ?s)` | `(retry-after-seconds ?d)`, `(give-up)` | `retry-delay` of `:retry-policy`; context overflow compacts once |
| `effort-request` | Decision: `effort-point` | Before a generate | `(step ?n)`, `(last-tool-failed)`, `(spend-room ?r)`, `(step-kind ?k)` | `(effort :low\|:medium\|:high)` | The run's settings as given (llm-settings has no effort slot today; adding one is part of P0) |
| `tool-call-request` | Wrapped (approval pause, always-allow store, confinement) and Decision: `permission-point` | A tool call is proposed | `(action ?name)`, `(resource ?r)`, `(mode ?m)`, `(sandbox ?s)` | `(permit)`, `(ask)`, `(forbid)` with feedback | Permission rules and `:permission-policy` as today; L4a moves them onto policy-protocol |
| `input-request` | Decision: `input-point` | A user or peer message, before it enters history | Detector facts: `(flag ?kind ?what)`, `(injection-score ?n)`, `(source ?who)` | `(input :accept\|:redact\|:ask\|:refuse)` | Message goes into history as given |
| `output-request` | Decision: `output-point` | A model response, before it is accepted (final answer or tool call arguments) | Detector facts: `(flag ?kind ?what)`, `(schema-valid)`, `(attempt ?n)` | `(output :accept\|:redact\|:retry ?feedback\|:ask\|:refuse)` | Response accepted as given (output-type parsing errors retry as today) |
| `tool-output-request` | Decision: `tool-output-point` | A tool result, before it enters history | `(tool ?name)`, `(output-tokens ?k)`, `(output-error)`, `(spend-room ?r)` | `(output :keep\|:truncate\|:summarize)`, `(output-limit ?k)` | The tool's result goes into history as the tool returned it |
| `stop-request` | Decision: `stop-point` | The model answered with no tool calls | `(finish-reason ?r)`, `(continuations ?n)`, `(open-todos ?n)`, `(tests-failing)` | `(stop)`, `(nudge ?prompt-id)` | Finish `:stop`; `:length` continues up to `:max-continuations` |
| `review-request` (later) | Decision: `review-point` | Before finishing a run that changed files | `(files-changed ?n)`, `(spend-room ?r)` | `(review :none\|:self\|:subagent)` | No review |

Notes:

- **`compaction-point` is per turn.** The handler asserts one group of facts per turn and reads one `compact` decision per turn. Turns with no decision are kept. The trusted mechanism still renders the result: masking replaces a turn's content with a stub that names it, dropping removes it, and a tool call and its result are always kept or dropped together.
- **Policies decide; mechanisms act.** A policy never counts tokens, renders turns or computes prices. The state view hands it the numbers as facts.
- **Numbers are bucketed.** The Datalog backend compares integers (`<`, `<=`, `>`, `>=`) but has no arithmetic. The state view computes derived values (`spend-room` = cap less spent less reserved) and states large ones in coarse units (thousands of tokens, cents), which also keeps the check's domain small.
- **`nudge` and prompt text.** A policy can only pick a prompt by id from the operator's list of prompts. It never writes text into the conversation.
- **Events stay.** The existing `on-event` kinds (`:compacted`, `:retry`, `:wrap-up`, `:permission`, ...) are emitted by the default methods and by mixins as today. A decision taken through `use-decision` adds the chooser (policy name and version, `:user`, `:space`, ...) and, for a policy, the proof to the event payload.

---

## Policy format

A policy is one sexp. Rules use logic-protocol's surface: `(rule HEAD :- BODY...)`, variables start with `?`, constants are keywords, strings and integers.

```lisp
(:policy "keep-what-failed"
 :version 2
 :hooks (:compaction)
 :domain ((turn-kind :user :assistant :tool-result)
          (turn-age (0 64))            ; integer range, in steps
          (turn-tokens (0 32))         ; integer range, in thousands of tokens
          (turns 2))                   ; symbolic turns checked together
 :rules
 ((rule (compact ?t :drop) :- (turn-kind ?t :tool-result) (turn-age ?t ?a) (> ?a 8)
                              (not (turn-failed ?t)))
  (rule (compact ?t :mask) :- (turn-kind ?t :tool-result) (turn-age ?t ?a) (> ?a 3)
                              (<= ?a 8) (turn-tokens ?t ?k) (> ?k 2))
  (rule (compact ?t :keep) :- (turn-failed ?t))))
```

Operator rules have the same shape. They derive `violation` and are never seen as decisions:

```lisp
(:operator-rules "harness-defaults"
 :rules
 ((rule (violation :failed-step-dropped ?t) :- (compact ?t :drop) (turn-failed ?t))
  (rule (violation :pinned-turn-touched ?t) :- (compact ?t ?a) (/= ?a :keep) (turn-pinned ?t))
  (rule (violation :two-decisions ?t)     :- (compact ?t ?a) (compact ?t ?b) (/= ?a ?b))
  (rule (violation :user-turn-dropped ?t) :- (compact ?t :drop) (turn-kind ?t :user))))
```

Version 1 of the policy had no `(not (turn-failed ?t))` in its first rule. The check finds a state that breaks the first operator rule and returns it to the author:

```lisp
(:counterexample
 :policy ("keep-what-failed" 1)
 :violation (violation :failed-step-dropped t1)
 :state ((turn-kind t1 :tool-result) (turn-age t1 9) (turn-tokens t1 0) (turn-failed t1))
 :proof ((violation :failed-step-dropped t1)
         :rule "failed-step-dropped"
         :from ((compact t1 :drop)
                :rule 1 :from ((turn-kind t1 :tool-result) (turn-age t1 9) (> 9 8)))
               (turn-failed t1))))
```

The author model reads it, adds the guard, and submits version 2. Version 1 also derives both `:drop` and `:keep` for that turn (the third rule), so the `:two-decisions` rule would have caught it as well. The check reports the first violation it finds and can be asked for all of them.

The format follows the template brief's pattern. The policy is a restricted IR. A validator checks it against a profile before anything else: only known relations for the declared hooks, only the decision predicates those hooks read, no `violation` heads, no reserved names, rules safe and stratified. Then the check below. Then the policy is compiled into the program that `policy-middleware` holds.

---

## Example: permission modes

Permission modes such as plan, accept-edits and auto are policies over a mode fact. They are not separate code paths.

- **The mode is a fact.** `tool-call-request` publishes `(mode ?m)`. Switching modes changes the fact; every later decision sees it. No handler is rebound mid-run.
- **Auto mode is a handler that may decline.** It runs a trusted judge or detector on the proposed call, publishes what it found as facts, and its policy answers `(permit)` only for calls it is confident about. For the rest it declines, and the `permission-point` condition goes on outward to the next handler, usually the approval UI. That is ordinary CLHS handler order.
- **The operator still bounds it.** Whatever auto mode chooses goes through `use-decision`, which checks the operator's `violation` rules (D13). Auto mode cannot permit what the operator's layer asks about or forbids.

```lisp
;; trusted harness code: install auto mode for this run
(handler-bind ((permission-point #'auto-approver))   ; declines when unsure
  (run-agent agent prompt))

;; agent-level policy (Datalog, checked before load)
(<- (decision permit) (mode auto) (judge-risk low) (not (touches-secrets)))
(<- (decision permit) (mode accept-edits) (action edit) (inside-project))
;; plan mode: no rule permits writes, so writes fall through to the default (ask)

;; operator rule: never permit what the operator layer forbids
(<- (violation forbidden-permitted) (decision permit) (operator-effect forbid))
```

## Verification

**The question.** Given the operator rules O, a candidate policy P and the domain D the hooks declare: is there a set of base facts S over D such that O ∪ P ∪ S derives some `violation`? If none, P loads. If one exists, S and the proof go back to the author.

**The domain.** Each hook declares its state relations, the constants each argument takes, and integer ranges. A policy may narrow them, never widen them. Integers are expanded into their range, so comparisons fold to true or false when grounded. Per-turn hooks check a small fixed number of symbolic turns (the `turns` entry): enough for rules that join two turns, small enough to ground quickly. Rules that join more turns than declared are refused by the validator.

**How.** The `logic-protocol/sat` bridge grounds O ∪ P over D: every state atom becomes a free variable, every derived atom gets Clark completion (true exactly when one of its rule bodies holds), and `(or violation...)` becomes the goal. sat-protocol's `solve` returns a model or NIL. A model is read back as the state facts that are true. The Datalog backend then derives the violation from those facts and `explain` gives the proof, so the counterexample the author sees is checked by the same evaluator that runs at run time. Stratified negation grounds soundly because the program is stratified and has no recursion through negation. Recursive positive rules need loop formulas. Policies are expected to be non-recursive, so the validator can refuse recursion in P at first.

**What exists today, and what must be added.**

| Piece | State |
|-------|-------|
| `logic-protocol` 0.2.0, `logic-backend-datalog` 0.2.0 | Built. Rules, range restriction and stratification checks, semi-naive and incremental `update`, `query` with `:assume`, `explain` with proofs and why-not, budgets with `continue` / `use-value`, `weak-instances` grounding of weak rules against a model |
| `sat-protocol` 0.3.0, `sat-backend-dpll` 0.1.0, `sat-backend-cdcl` 0.2.0 | Built. Formulas, Tseitin `to-cnf`, `solve`, `solve-all`, `minimize`, unsat cores, cardinality constraints, budgets, incremental sessions |
| `policy-protocol` 0.1.0 | Built for evaluation. The analysis functions (`policy-conflicts`, `policy-subsumes-p`, ...) exist only as stubs that signal `policy-analysis-unavailable` with `use-value` |
| `logic-protocol/sat` (the bridge) | **Not built.** Planned in L2 ([logic.md](logic.md)): grounding a finite program into clauses, Clark completion, `can-hold-p` with a witness. Must be written |
| Additions this brief needs from the bridge | Free base relations over a declared domain (the L2 plan grounds over the constants of a program and context plus glob witnesses); integer ranges as domains; mapping a model back to facts; "find any `violation`" as one call |

**Until the bridge exists.** For very small domains the check can enumerate states with the Datalog backend alone (`query` with `:assume` per state). This is too slow for real domains, but it is the oracle the bridge must agree with, and it lets P1 ship with checked policies on toy domains.

**Later.** Unbounded arithmetic (sums of costs, token arithmetic) needs SMT. The finite domain covers the cases in this brief. An SMT backend behind the same check is a later option.

**At run time.** A loaded policy can still fail: a budget overrun in a query, a fact outside the declared domain (the state view clamps numbers into range and reports it), two decisions where the check missed a case because the domain was too small. In each case the handler declines (D8), so the default decision applies unless an outer handler chooses, and the loop emits a `:policy-fallback` event, so an author can see and fix it.

---

## Spending

The spend cap is a mixin on `llm-call-request` in ai-agent-protocol (D12). Its `:around` method:

1. **Reserve.** Worst case = estimated input tokens × the highest input price that applies, plus `max-tokens` × the output price. Prices come from `llm-model-info` (`input-price`, `output-price`, per million tokens). The input estimate is the anchored token count the compaction check already uses.
2. **Refuse** when spent + reserved + this reservation is over the cap: signal `agent-spend-cap-exceeded` (a subclass of llm-protocol's `llm-budget-exceeded`, so the used and max cost slots are filled).
3. **Call** `call-next-method`.
4. **Settle** in an `unwind-protect`: replace the reservation by the cost of the billed usage (`llm-response-usage`, cache-aware). On an error with no usage, release the reservation, unless the provider reports usage on the error.

Reservations are kept per run and per scope under a lock, since background subagents call models in parallel. The state view publishes `spend-room` to every request, so a policy can lower effort or truncate tool output as the budget runs down (the paper does the same with `spend_room` on its tool-output hook).

What exists, at the lower level: llm-protocol/router's `budget-policy` and `llm-budget` (`max-tokens`, `max-cost`) count usage after each call and refuse once a scope is over. `llm-budget-exceeded` carries the scope and the used and max values. What is missing: the reservation before the call, the settlement after it, and restarts.

---

## Conditions and restarts

All CLHS 9 conditions ([conditions.md](conditions.md)). Two families: decision conditions, which ask for a choice, and error conditions, which report a failure.

**Decision conditions.** `decision-point` (a `condition`, not an error; signalled with `signal`) with subclasses `step-point`, `compaction-point`, `retry-point`, `effort-point`, `permission-point`, `input-point`, `output-point`, `tool-output-point`, `stop-point`, `review-point`. Slots: the request, the read-only state view, the default decision. The restart site is the default `handle` method of the request:

```lisp
(defmethod handle ((agent ai-agent) (request compaction-request))
  (let ((decision
          (restart-case (progn (signal 'compaction-point :request request
                                                         :state (request-state request))
                               (default-decision agent request))
            (use-decision (value &optional chooser)
              :report "Use this decision."
              (accept-decision agent request value chooser)) ; checks operator rules
            (use-default ()
              :report "Use the default decision."
              (default-decision agent request)))))
    (apply-decision agent request decision)))                ; the trusted mechanism acts
```

`accept-decision` runs the operator's `violation` rules on the state facts plus the decision. A violation signals `decision-refused` and returns the default decision. A handler that wants a choice invokes `use-decision`. One that has none returns (declines), and outer handlers get their turn. With no handler, `signal` returns and the default applies. A UI or REPL that wants to ask a person binds a handler that shows the restarts as a menu. That is how `:ask` works.

| Condition | Signalled by | Restarts |
|-----------|--------------|----------|
| `decision-point` and subclasses | Default `handle` method of a decision request | `use-decision` (value, chooser), `use-default` |
| `decision-refused` (warning) | `use-decision`: the value derives a `violation`; carries the violation, the state and the proof | none; the default decision is used. A chooser that is a person sees why |
| `policy-evaluation-failed` (warning) | The Datalog handler: a logic error or budget overrun (the logic condition is the cause), no decision, or two decisions | `retry` with a larger budget, `unload-policy`; then the handler declines |
| `policy-rejected` | The check before load found a violation; carries the counterexample | `skip-policy` (keep the old version), `use-value` (load anyway, operator only) |
| `policy-invalid` | The validator refused the IR (unknown relation, `violation` head, unsafe rule, recursion) | `skip-policy` |
| `agent-spend-cap-exceeded` | The spend cap mixin, before the call | `lower-max-tokens` (retry with `max-tokens` cut to fit), `raise-cap` (a new cap, operator only), `finish-run` (finish with reason `:budget`) |

When nothing handles them, the warnings leave the default in place and the run goes on, `policy-rejected` keeps the previous version, and `agent-spend-cap-exceeded` finishes the run with `:budget`.

---

## Relation to the image-first harness

The harness direction (H4e–H4g in HARNESS-PLAN) lets agents grow tools in a live image. The paper names that as the risky path: an agent that can change the harness's own code can change its rules. This brief keeps the two apart. Agents grow *policies*, which are data, checked before they load and evaluated by trusted code. Tools an agent writes still go through the permission path and confinement ([confinement.md](confinement.md)) like any other tool. Code that changes the harness itself stays trusted and reviewed.

## Relation to demiurge spaces

A demiurge space ([demiurge#27](https://github.com/egao1980/demiurge/issues/27)) is a natural home for policies:

- **Per-space rules.** Each space carries its operator rules and its accepted policies. They stack as a `layered-policy`: harness defaults outermost, then the space's operator rules, then accepted agent policies. Inner layers only tighten. The restart site checks the combined operator rules, so a space can add rules and never remove the harness's.
- **A space is a chooser.** A run inside a space has the space's handlers in its dynamic context: its accepted policies first, then its members (a person asked through the space's UI). A run moved to another space picks up that space's choosers with no change to the agent.
- **History.** The blackboard keeps every proposed policy with its outcome: accepted versions, rejected ones with their counterexamples. Agents in the space learn from rejected attempts, and a reviewer can replay why a version was refused.
- **Sharing.** A policy that works in one space can be proposed to another. It is checked again against that space's rules.
- **New hooks are a review flow.** An agent that needs a decision point with no request class proposes one (class, state facts, decision predicates, default). A person or a trusted expert reviews it, since adding a hook means adding trusted code.

---

## Milestones

| Slice | Repo · version | Delivers | Acceptance |
|-------|----------------|----------|------------|
| **P0** | ai-agent-protocol minor, depends on middleware-protocol | `agent-request`, the request classes and the decision conditions with their restart sites (`use-decision` checks operator rules from the start, with an empty rule set by default); the loop calls `(handle agent request)` at each point; default decisions and methods carry today's behaviour; the existing settings extras become initargs of default mixins (kept as settings for compatibility); an effort slot in llm-settings | Every existing test passes untouched. New tests: a handler chooses through `use-decision`; a refused decision falls back; an outer handler chooses when an inner one declines; an `:around` mixin wraps each wrapped request; `:before` / `:after` observe |
| **P1** | ai-agent-protocol minor (`ai-agent-protocol/policy`) | `policy-middleware` (the Datalog handler); the policy format, validator and profile; state views per request; fallback with restarts; proofs in event payloads; storage in the conversation store | Toy policies decide compaction per turn and effort; a missing or conflicting decision falls back; "why was turn N dropped" returns a proof |
| **P2** | logic-protocol (`logic-protocol/sat`), policy-protocol 0.2.0, ai-agent-protocol minor | The bridge with the additions above; the check before load; counterexamples to the author; the enumeration oracle | The bridge agrees with enumeration on random small programs and domains; the "failed steps are never dropped" example is rejected with the counterexample above and its fix accepted |
| **P3** | ai-agent-protocol minor | Spend cap mixin: reserve, refuse, settle, `spend-room` | Over many mock runs with random usage the billed total never passes the cap; parallel subagents share one cap |
| **P4** | demiurge | Spaces carry operator rules and accepted policies as layers; the blackboard keeps proposals, outcomes and counterexamples; the hook proposal review flow | A space rejects a policy another space accepts, and the counterexample is on the board |

The order is P0, then P1, then P2. P3 needs only P0. P4 comes after P2 and the demiurge architecture review.

---

## Open questions

1. **The default rules.** The paper ships eleven. Which ones does the harness ship as `violation` rules, and which belong to cl-stack-code or to a space?
2. **Domain size.** How many symbolic turns, and how coarse the buckets, before grounding gets slow? P2 should measure, with a budget on the check.
3. **Who may author.** Only the running agent, or also subagents and other experts in a space? Does a policy written by one agent apply to its subagents?
4. **Scope and lifetime.** Per run, per session, per project, per space? How a policy is retired, and whether a stale one is checked again when operator rules change (it should be).
5. **Mask rendering.** What a masked turn looks like to the model, and whether a policy may ask to unmask later.
6. **Review and revision hooks.** The paper has both. Do they fit as requests here, or as separate subagent runs started by a `stop-request` decision?
