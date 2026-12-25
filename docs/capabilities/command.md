# command-protocol (K0–K4) — declared commands

**Issues:** [cl-stack#1095](https://github.com/egao1980/cl-stack/issues/1095) (K0, the first part of ui.md's slice UC) · [cl-stack#1027](https://github.com/egao1980/cl-stack/issues/1027) (this brief against ui.md)
**Research:** [flutter.md](../research/flutter.md) (F6, F7, F14: scope, standard commands, typed calls both ways) · [clim.md](../research/clim.md) (M1, M2, M6, M8: CLIM's `define-command`, command tables, translators, input context)
**Research (open-source libraries):** [ui-oss-libraries.md](../research/ui-oss-libraries.md) (O19–O22: key-binding resolution, slots, an argument picker, Embark's lessons for presentations)
**Decided (user, 2026-12-24):** O19–O22 are accepted with the rest of that note (ui.md decision 24). See [Accepted from the open-source library check](#accepted-from-the-open-source-library-check).
**Decided (user, 2026-12-12):** declared commands, in a first-party `command-protocol`; argument types are schema-protocol; the UI is async and distributed from the start. See [ui.md](ui.md), decisions 16–18.
**Builds on:** [schema](schema.md) (argument types, validation, coercion) · [logic](logic.md) (`policy-protocol`: permit / ask / forbid) · sexp-protocol (the safe reader behind the text form) · [i18n](i18n.md) (labels, later)
**Consumers:** [ui](ui.md) · [tui](tui.md) · [agent-tools](agent-tools.md) and [mcp](mcp.md) · [cli](cli.md) · [cl-stack-code](cl-stack-code.md) slash commands
**Status:** K0 is published: [`egao1980/command-protocol`](https://github.com/egao1980/command-protocol) **0.1.0**, built with team-solve (232 sealed Rove tests). Demo: cl-stack-demos [`harness/command`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/command). The section [K0 contract (0.1.0)](#k0-contract-010) is what the sealed tests check. The choices the contract made where this brief and ui.md disagreed or were open are in [K0 contract decisions](#k0-contract-decisions): they are the contract lane's reading, **for the owner's review**. Everything outside those two sections is still a draft.

A command is an operation the program offers, declared once: a name, typed arguments, documentation, a group, a rule for when it is available. An **invocation** is plain data naming a command and some or all of its arguments. Everything else is derived: a menu item, a palette entry, a shortcut, an agent tool with a JSON schema, a CLI subcommand, a slash command, a form for the arguments that are missing.

Today the stack declares the same operation up to four times: a cli-protocol command, an agent tool with a hand-written schema, a slash command, a UI handler. They drift.

```text
        (define-command rename-item …)          one declaration
                     │
   command-protocol: registry, groups, validation, availability, pending arguments, text form
                     │ invocation = data
   ┌──────────┬──────┴─────┬─────────────┬──────────────┐
ui-protocol  tui-protocol  agent tool /  cli-protocol   cl-stack-code
menu, button, key bindings MCP tool      subcommand     slash command
palette                    (JSON schema) (argv)
```

---

## Purpose

- One declaration per operation, shared by pointer, keyboard, command line and agent.
- Invocations are data: they diff, log, replay, cross a wire, and can sit half-filled.
- Availability is one rule per command, through policy-protocol. No `cond` chains per widget or per tool.
- No loop, no window, no terminal. command-protocol is pure functions over declarations and invocations; consumers own execution and transport.
- Declarations are data too: a program, a plug-in or an agent can add, replace and remove commands and groups at run time (`ensure-command`, `remove-command`), and consumers follow the registry generation.

## Non-goals

- A parser for `argv` (cli-protocol does that) or a line editor.
- A type system. Types are schema-protocol types.
- Blocking argument reads, nested command loops, closures as testers (what CLIM does and we do not take).
- Undo and redo machinery. Invocations as data make it possible later; nothing here commits to it. A later `standard` group may name `undo` and `redo` (names for consumers to map onto, no functions): naming them is not implementing them. Requirements recorded for that later work ([ui-concurrent-modification.md](../research/ui-concurrent-modification.md), ui.md decision 25): undo only the caller's own changes when several people and agents share a model, and undoing several steps then redoing them all leaves the model as it was.
- Presentations (objects on screen that can fill arguments). Still open in ui.md (question 8); K4 is reserved for it.

---

## K0 contract (0.1.0)

Package `command-protocol`, nickname `stack-command`. Depends on schema-protocol, policy-protocol and sexp-protocol. Pure and headless.

### Declaration

```lisp
(define-command rename-item
    ((item integer :description "The item to rename")
     (name string :min-length 1 :description "The new name"))
  (:documentation "Rename an item")
  (:groups edit)
  (:effect :write)
  (:shortcut "F2")
  (:enabled-when (policy can-edit))     ; a policy-protocol policy, looked up when asked
  (:function rename-item!))             ; optional

(ensure-command 'rename-item :arguments '((item integer) (name string :min-length 1))
                             :groups '(edit) :enabled-when '(policy can-edit))
```

- `(define-command name (argument*) &body options)` evaluates to the `command` object. It expands to `ensure-command`, the functional form, whose keywords are `:arguments :documentation :label :external-name :groups :effect :shortcut :enabled-when :returns :function :offline`.
- **Arguments** are in a lambda-list position, in order. Each is `(name type &rest slot-options)` in schema-protocol's `defschema` slot syntax (`:default`, `:optional`, `:description`, `:min-length`, `:minimum` and the rest), or a bare `name` for type `t`. Together they are one schema-protocol schema: `(command-arguments-schema command)` names it, so anything schema-protocol can do with a schema (validate, coerce, emit JSON Schema) works on a command's arguments.
- **Argument names** are compared by symbol name. In an invocation they are keywords. Any name is allowed, also one that names a `common-lisp` function (`count`, `type`, `position`): declaring a command defines no function or accessor in the caller's package.
- **Options:** `(:documentation string)`, `(:label string)`, `(:name string)` (the external name), `(:groups group…)`, `(:effect :read | :write | :destructive)` (default `:write`), `(:shortcut string)`, `(:enabled-when (policy policy-name))`, `(:returns type)`, `(:function designator)`, `(:offline :queue | :drop | :block)`.
- **Defaults:** the external name is the symbol's name in lower case (`"rename-item"`). The label is that name with hyphens as spaces and the first letter in upper case (`"Rename item"`). `:offline` is `:block` for a `:destructive` command and `:queue` otherwise.
- **Readers:** `command-name` `command-external-name` `command-arguments` `command-arguments-schema` `command-documentation` `command-label` `command-groups` `command-effect` `command-shortcut` `command-enabled-when` `command-returns` `command-function` `command-offline`. An argument is a `command-argument`: `argument-name` (the keyword), `argument-schema` (the type and slot options as declared, a list), `argument-documentation` (its `:description`), `argument-default`, `argument-optional-p` (true with `:optional t` or a `:default`).
- **Registry:** one per image, keyed by the command's symbol, like classes. `(find-command designator &key (errorp t))` takes the symbol, an external-name string or a command. `(all-commands)` is in declaration order. `(remove-command name)`.
- **Redefinition** replaces the declaration in place (same position in `all-commands`). `(registry-generation)` is an integer that grows on every `ensure-command`, `remove-command`, `ensure-command-group` and `remove-command-group`.
- **Refused declarations** signal `invalid-command-declaration` when the declaration is evaluated and leave the registry as it was: a duplicate argument name, an unknown option, an effect or offline value outside its set, an `:enabled-when` that is not `(policy name)`, two commands with one external name.

### Groups

```lisp
(define-command-group edit (clipboard) (:label "Edit") (:order 20) (:documentation "Editing"))
(ensure-command-group 'edit :includes '(clipboard) :label "Edit" :order 20)
```

- One shape: `(define-command-group name (included-group*) &body options)`, options `(:label string)` `(:order real)` `(:documentation string)`. The default label follows the command rule; the default order is 0.
- A command says which groups it is in (`:groups`); a group does not list commands. A command may name a group that is defined later or never.
- `(group-commands group-or-name)`: the group's own commands in declaration order, then those of the groups it includes, by `:order` and then definition order, depth first, each command once.
- `(find-command-group name &key (errorp t))` (`unknown-command-group`), `(all-command-groups)`, `(remove-command-group name)`. Readers: `group-name` `group-label` `group-order` `group-includes` `group-documentation`.
- A definition whose includes lead back to itself signals `command-group-cycle` and leaves the registry as it was. An included group that is not defined is skipped by `group-commands`.

### Invocation

- An invocation is the list `(name . plist)`: `(rename-item :item 42 :name "Draft")` is complete, `(rename-item :item 42)` is pending. It carries nothing else: no id, no metadata.
- `(make-invocation name &rest plist)` builds one (the command must exist); `(invocation-name i)`, `(invocation-command i)` (the object), `(invocation-arguments i)` (the plist).
- `(validate-invocation i &key coerce)` → the normalized invocation: the command's symbol, then the supplied arguments in declaration order, each value as schema-protocol returns it. Defaults are not added and missing arguments are not an error. `:coerce t` is schema-protocol's coercion (`"42"` → 42).
  - An unknown command signals `unknown-command`; a key that is no argument signals `unknown-argument`; a value that does not fit signals `invalid-argument`, once per offending argument, in declaration order.
- `(missing-arguments i)` → the argument objects not yet supplied, in declaration order, without optional ones. `(next-argument i)` → the first of them or NIL. `(complete-p i)`.
- `(supply-argument i name value &key coerce)` → a new invocation with that argument set (validated; the input is not changed). NAME is a keyword or a symbol.
- `(fits-argument-p command name value &key coerce)` → true when VALUE passes that argument's schema. The hook for pickers and, later, presentations.

A pending invocation is a value. A consumer keeps it wherever it keeps state (for ui-protocol: in the model, ui.md's rule 6), shows `next-argument`, and any view or agent supplies the next value.

### Availability

```lisp
(make-command-context &key facts groups)                    ; or any object with the two methods
(context-facts context) (context-groups context)            ; generic; NIL context: no facts, every group
(command-availability invocation-or-name context)           ; → (values effect reason decision)
(explain-availability invocation-or-name context &optional stream)
(available-commands context &key groups effect)             ; → commands
(command-dependencies command)                              ; → relation names
```

- The effect is `:permit`, `:ask` or `:forbid`. The rule is the policy the command names in `:enabled-when`, evaluated through `policy-protocol:evaluate-policy`. The policy is looked up by name at each call, so redefining it takes effect at once.
- **The request** the policy sees: the action is the command's external name (so one policy can serve many commands and tell them apart with `:action "delete-*"`); the resources are left at policy-protocol's default; the context is `(context-facts context)` plus `(effect "write")` (the effect class in lower case), one `(group "edit")` per group of the command, and one `(argument "item" 42)` per supplied argument whose value is a string or a real (a keyword counts as its lower-case name).
- **No decision** (no `:enabled-when`, or no rule of the policy decides): `:ask` for a `:destructive` command, `:permit` otherwise.
- **Reason and explanation.** The second value is the deciding rule's feedback string (NIL when it has none; a fixed string for the destructive default). The third is the policy-protocol `decision` (NIL when no policy was asked). `explain-availability` returns, and writes to STREAM when given, the text `policy-protocol:policy-explain` gives for that decision: why a command is greyed out is the policy's own proof, not a hand-written message.
- `(available-commands context &key groups effect)`: the commands of the groups in force (`:groups`, else `context-groups`, else every command), in `group-commands` order group by group, each once, without those whose availability is `:forbid`. `:effect` keeps one effect class.
- `(command-dependencies command)`: the names (lower-case strings, sorted, each once) of the relations the command's policy reads in its rule conditions. A consumer keeps each availability answer and asks again only when a fact of one of those relations changes (ui.md decision 23).

### Running

```lisp
(run-command invocation context &key coerce) → the function's values
```

1. `validate-invocation`.
2. `missing-arguments` non-empty → `command-incomplete`.
3. `command-availability`: `:forbid` → `command-unavailable`; `:ask` → `command-needs-approval`.
4. No `:function` → `command-not-runnable` (the consumer was expected to handle the invocation itself).
5. Call the function with the context, then the arguments as keywords, defaults included: `(funcall f context :item 42 :name "Draft")`.

Nothing here is asynchronous or threaded. A consumer that must not block (ui-protocol) runs it as a task, or does not call `run-command` at all and routes the invocation as a message.

### Text form

```lisp
(parse-invocation "rename-item 42 \"Draft\"")        → (rename-item :item 42 :name "Draft")
(parse-invocation "rename-item :name \"Draft\"")     → (rename-item :name "Draft")      ; pending
(unparse-invocation '(rename-item :name "Draft" :item 42)) → "rename-item :item 42 :name \"Draft\""
```

- The text form is the invocation printed as Lisp data without the outer parentheses: the external name, then the arguments. It is for logs, replay, a palette's input line and agents. It is **not** a shell syntax: `--name Draft`, quoting dialects and `argv` stay with cli-protocol and its adapter (K2).
- **Parse.** Tokens are read with sexp-protocol's `safe-read-sexp`: nothing is interned or evaluated. The first token names the command by external name, case ignored. Then come positional values, taken in declaration order, and after the first keyword only `:name value` pairs. The whole line may sit in one pair of parentheses. A bare word is its lower-case name as a string (`fast`), a keyword value likewise (`:fast`); strings, numbers, `t` and `nil` are themselves. The result goes through `validate-invocation` with coercion, so a pending line parses to a pending invocation.
  - Text that cannot be read (unbalanced, refused reader syntax, empty), more positional values than arguments, or a keyword with no value signals `invocation-parse-error`. An unknown command, an unknown argument and a value that does not fit signal the conditions of `validate-invocation`.
- **Unparse.** The external name, then every supplied argument as `:name value` in declaration order: strings in double quotes with `\` escapes, numbers as `prin1` prints them, keywords in lower case with their colon (`:exact`, so `:nil` and `nil` stay apart), `t` and `nil` as such. A value with no text form (a list, a vector, an object) signals `unprintable-argument`.
- `(parse-invocation (unparse-invocation i))` is `equal` to `(validate-invocation i)` for every invocation whose values have a text form, pending ones included.

### Conditions and restarts

| Condition | Readers | Restarts |
|-----------|---------|----------|
| `command-error` (`error`) | — | — |
| `invalid-command-declaration` | `command-error-name`, `command-error-reason` | — |
| `unknown-command` | `command-error-name` | `use-value` (another name or command) |
| `unknown-command-group` | `command-error-name` | — |
| `command-group-cycle` | `command-error-name` | — |
| `unknown-argument` | `command-error-command`, `command-error-name` | `skip-argument` (go on without that key) |
| `invalid-argument` | `command-error-command`, `command-error-argument`, `command-error-value`, `command-error-cause` (the schema-protocol issue) | `use-value` (another value, checked again), `drop-argument` (leave it pending) |
| `command-incomplete` | `command-error-invocation`, `command-error-missing` | `supply-arguments` (a plist; then the run goes on) |
| `command-unavailable` | `command-error-invocation`, `command-error-reason`, `command-error-decision` | — |
| `command-needs-approval` | `command-error-invocation`, `command-error-reason`, `command-error-decision` | `approve` (run it), `deny` (signal `command-unavailable`) |
| `command-not-runnable` | `command-error-command` | `use-value` (a function to call) |
| `invocation-parse-error` | `command-error-text`, `command-error-reason` | — |
| `unprintable-argument` | `command-error-command`, `command-error-argument`, `command-error-value` | `use-value` (the text to print for it) |

All are `command-error`s. `skip-argument`, `drop-argument`, `supply-arguments`, `approve` and `deny` are exported symbols of `command-protocol`. Conditions of policy-protocol (a policy that does not exist, a budget) pass through unchanged.

### Sealed tests

| Suite | Checks |
|-------|--------|
| `declare-test` | `define-command` and `ensure-command` register; readers and defaults; external names; arguments named like `common-lisp` functions; redefinition in place; the generation; `remove-command`; refused declarations leave the registry alone |
| `group-test` | includes, order, a command in several groups, groups defined after their commands, cycles refused |
| `invocation-test` | validation and coercion; unknown command and argument; `missing-arguments` order; `supply-argument` purity; `complete-p`; `next-argument`; `fits-argument-p`; each restart |
| `availability-test` | no rule → permit, destructive → ask; permit, ask and forbid with reasons; the facts a policy sees; the explanation text; `available-commands` order and filtering; `command-dependencies` |
| `run-test` | the five steps in order; each condition and each restart; defaults reach the function |
| `text-test` | parse (positional, named, mixed, parenthesised, pending), unparse, the round trip over the fixture set, each error |

Fixtures: one small command set (an item list with rename, delete, move, search) in `tests/`.

### Not in 0.1.0

Each of these stays as proposed below and goes to a later slice:

- The data form (`invocation->data`), with K1, where the tool adapter needs it. An invocation is already a plain list.
- Validating a result against `:returns`. 0.1.0 stores the type (`command-returns`). schema-protocol 0.6.0 has `validate-value` for it (schema-protocol#31; command-protocol 0.1.1 checks arguments with it); the result check is command-protocol#4.
- Scope and overrides, the `standard` group, key-binding resolution (O19), slots (O20), the picker (O21): their own slice after K0 (open question 8).
- A shared fixture system for consumers' tests: when the first consumer needs it.
- i18n keys for labels and documentation: strings only in 0.1.0.

---

## K0 contract decisions

The lane's reading (2026-12-24), for the owner's review. Each row settles a point of [cl-stack#1027](https://github.com/egao1980/cl-stack/issues/1027) or an open question below.

| # | Point | Decision | Why |
|---|-------|----------|-----|
| 1 | **`define-command` syntax.** ui.md had a lambda list `(item name)` and an `:arguments` option; this brief had only `:arguments` | The lambda-list position holds the full argument declarations, in schema-protocol slot syntax. There is no `:arguments` option in the macro (`ensure-command` takes `:arguments`) | ui.md named each argument twice. One list, in order, reads like `defun` and CLIM's `define-command`, and order matters for the positional text form. Slot syntax means the arguments *are* a schema, with no second vocabulary for constraints |
| 2 | **`:group` or `:groups`** | `(:groups edit view)` | A command can be in several groups; one spelling |
| 3 | **`(:enabled-when (policy can-edit))` or `(:when can-edit)`** | `(:enabled-when (policy name))` | "Enabled when" says what the rule is for. The tagged form leaves room for a logic-protocol rule (`(rule …)`) later without a new option. 0.1.0 takes `policy` only |
| 4 | **Message shape:** positional `(name arg…)` (ui.md) or a plist (this brief) | The invocation is `(name . plist)`. It is a ui-protocol message as it stands: a list headed by a name. The positional order survives in the text form | A plist says which arguments are missing with no marker value, so the pending state is the same kind of value as the complete one |
| 5 | **Text form:** in 0.1.0 (ui.md, the UC row) or the cli adapter's job (this brief) | In 0.1.0: `parse-invocation` and `unparse-invocation`, as Lisp data read by sexp-protocol's safe reader | Logs, replay and agents need one text form from the start. The objection here was a second shell syntax next to cli-protocol's dialects: this is not a shell syntax, and no private tokenizer is written |
| 6 | **Slices:** UC and K0 both deliver command-protocol 0.1.0, with different needs | K0 is the first part of UC and needs schema-protocol and policy-protocol only: command-protocol does not depend on ui-protocol. The second part of UC (`:command` on nodes, the palette, agent-tree actions) is the ui half of K3 and needs K0 and U0 | The protocol has no window in it; the ui work is a consumer |
| 7 | **`define-command-group` had three shapes** | `(define-command-group name (included-group*) &body options)` | The include list sits where `defclass` has superclasses; label and order are options |
| 8 | **Invocation `:id` in "metadata"** of a bare list | An invocation has no id. Delivering at most once is the carrier's job: ui-protocol's event ids (slice UD), MCP's request ids | A bare list has no place for metadata, and an id inside the arguments would break `equal` on invocations |
| 9 | **`:offline`, `:name`, `:label` had no reader** | `command-offline`, `command-external-name`, `command-label`. Scope and overrides are not in 0.1.0 | The readers are trivial; scope needs the composition rules of ui.md decision 22 |
| 10 | **`undo` / `redo` as standard commands against the undo non-goal** | No `standard` group in 0.1.0. When it comes it only names them | See Non-goals |
| 11 | **Open question 4:** does `:destructive` imply ask? | Yes, as the default when no policy rule decides. A policy that permits a destructive command explicitly wins | The brief already assumed it in three places. A default that asks is the safe one for agents; a rule can lift it |
| 12 | **Open question 1:** plist or positional | Plist (row 4) | |
| 13 | **Open question 2:** where the function lives | Optional `:function` in the declaration; `run-command` calls it. A consumer may ignore it and route the invocation as a message | CLI and tool consumers need something to call; Elm-shaped consumers do not |
| 14 | **Open question 7:** registry scope | One registry per image, keyed by symbol | Packages already keep two programs' names apart; classes, generic functions and `defpolicy` work the same way |
| 15 | **The facts a policy sees** (`(command …)`, `(effect …)`, `(argument …)` against policy-protocol's action / resource / context) | The command is the request's **action** (its external name). `effect`, `group` and `argument` are context facts next to the consumer's own. Resources are not used | policy-protocol matches actions by glob, so `:action "delete-*"` works with no extra fact |
| 16 | **Open question 8:** O19 and O20 in K0? | No: a slice of their own after K0 | They need scope, which needs composition |

Departures from the earlier text of this brief: `:enabled-when` for `:when`; `command-enabled-when` for `command-policy`; arguments in the lambda-list position with `:description` (the schema slot option) for the per-argument `(:documentation …)`; `argument-schema` returns the declared type and options; `run-command` returns the function's values and does not check `:returns`; the data form, the `standard` group, scope and the shared fixture system are not in 0.1.0; `next-argument`, `explain-availability`, `ensure-command`, `remove-command`, `command-arguments-schema` and the group functions are additions.

Found by the run and filed: the relations a policy reads have no export, so `command-dependencies` walks the rule conditions ([policy-protocol#21](https://github.com/egao1980/policy-protocol/issues/21)); a value cannot be validated against a bare type ([schema-protocol#31](https://github.com/egao1980/schema-protocol/issues/31)); `defschema` always defines accessors and schemas cannot be removed, so the argument schemas are made through the exported metaclass ([schema-protocol#32](https://github.com/egao1980/schema-protocol/issues/32)); review follow-ups, other Lisps included ([command-protocol#2](https://github.com/egao1980/command-protocol/issues/2)). The second part of UC is [ui-protocol#15](https://github.com/egao1980/ui-protocol/issues/15). One wording changed after the seal, to what the tests accept and the implementation does: `unparse-invocation` writes a keyword value with its colon.

Not settled here, still open on #1027: the points that are inside ui.md and not about commands (who evaluates enabled / visible / required, the effect names in the agent-access sections).

---

## Proposed decisions (later slices, for review)

Rows the K0 contract took are in the two sections above. These remain proposals.

| Topic | Proposal | Why |
|-------|----------|-----|
| **Result** | `:returns` is validated after the call | Agent tools and MCP need a result shape; UI consumers ignore it |
| **Scope** | An invocation is resolved against a scope: where in a composed UI or model it was made (for a UI, the focused key path). `context-groups` and the availability rule see the scope, so "copy" or "delete" means what the focused part says. A part that fronts another (overlay, facade, aggregate) may override a command of the part under it and still call the original | Flutter's intent lookup from the focused context and `Action.overridable`; ui.md decision 22 (composition) and 23 (F6) |
| **Standard commands** | One built-in group, `standard`: activate, dismiss, copy, cut, paste, select-all, undo, redo, next-focus, previous-focus, scroll. Declared here with no functions; consumers and backends map native editing, platform menus and assistive actions onto them | ui.md decision 23 (F7). Without it every program names "copy" itself and nothing lines up |
| **Declarations both ways** | The same declaration form describes a service a view offers to the program (clipboard, notification, file dialog) | ui.md view services (F14) |
| **Data form** | `(invocation->data invocation)` and back: a plain tree (strings, numbers, lists, alists) through the argument schemas. JSON, MessagePack and the rest come from the serdes stack | One wire form for tools, MCP, logs and replay |
| **Labels and help** | `:label` and `:documentation` may be i18n keys | i18n-protocol already resolves keys |
| **Shortcuts** | `:shortcut` is the command's default binding. Which binding wins is resolved here (O19, below); delivering key events stays with ui-protocol and tui-protocol | One resolution rule for composed UIs |

## Accepted from the open-source library check

User, 2026-12-24 (ui.md decision 24). Sources and reasoning are in [ui-oss-libraries.md](../research/ui-oss-libraries.md). The details are proposals until their slice's contract is written; they are not in K0 (decision 16 above).

- **O19. Key-binding resolution.** A shortcut is not only a hint.
  - A binding is data: a chord or chord sequence, a command, optional arguments, a context rule. A declaration's `:shortcut` is the command's default binding.
  - The context is the scope. A binding in a deeper scope wins; among equals, the later definition wins.
  - A user layer comes last. It can rebind and unbind.
  - A chord prefix that is also a complete binding waits a short time; consumers show the pending prefix.
  - Context rules are logic-protocol rules over scope facts. command-protocol resolves; ui-protocol and tui-protocol deliver key events and show the result.
- **O20. Slots.** A slot is a named place that another system can contribute to. A contribution is data: a command (for a menu, toolbar or status slot) or a UI part (for a view slot), with an order and an availability rule. command-protocol owns the registry of slots and command contributions; the `slot` node is ui-protocol's.
- **O21. An argument picker.** `missing-arguments` already says what is missing. A consumer fills a missing argument with a picker when its schema is a choice from a source (possibly asynchronous), and with a form otherwise. The picker has single or multiple choice, a step counter and a back step; the steps are the pending invocation.
- **O22. Requirements for presentations (K4).** From Embark and Raycast: a default command per argument type; running a command on a selected set; cycling between candidate targets when several types fit; exporting a candidate set to a view; confirmation for `:destructive` commands; a primary and a secondary command per item.

---

## Consumers (later slices, each in the consumer's repo or an adapter system)

| Consumer | Derives | Notes |
|----------|---------|-------|
| **ui-protocol** | `(menu-item :command 'rename-item)`, `(button :command …)`: label, shortcut, enabled from availability; a command palette; a `form-dialog` for `missing-arguments`; command actions in the agent tree | The second part of slice UC in ui.md. The invocation is the message |
| **tui-protocol** | key bindings and a palette from groups | Same declarations |
| **Agent tools, MCP** | a tool per available command: external name, documentation, input JSON Schema (schema-protocol-json on `command-arguments-schema`), result schema; `:destructive` maps to the tool's approval rules | Replaces hand-written tool schemas where a command exists |
| **cli-protocol** | a subcommand per command: options from arguments, kinds from schemas, help from documentation | The shell text form lives here |
| **cl-stack-code** | slash commands from a group | Migration, behaviour unchanged |

What the ui-protocol half needs from 0.1.0, all of it exported: `find-command`, `command-label`, `command-shortcut`, `command-documentation` and `command-offline` for a node that names a command; `command-availability`, `explain-availability` and `command-dependencies` for the enabled state, its tooltip and its revalidation; `available-commands` and `parse-invocation` for the palette; `missing-arguments`, `next-argument`, `supply-argument`, `fits-argument-p` and `command-arguments-schema` for the missing-argument form and for pending input kept in the model; `registry-generation` for the `redefined` subscription; `context-facts` and `context-groups` methods on its run or model.

---

## Staged roadmap

| Slice | Delivers | Repos | Needs |
|-------|----------|-------|-------|
| **K0** | command-protocol 0.1.0: the [K0 contract](#k0-contract-010). This is the first part of ui.md's slice UC | new `egao1980/command-protocol` | schema-protocol, policy-protocol, sexp-protocol |
| **K0.x** | scope and overrides, the `standard` group, key-binding resolution (O19), slots (O20), `:returns` validation | `egao1980/command-protocol` | K0; a value-level validation export in schema-protocol |
| **K1** | agent tool and MCP adapter: commands → tool definitions and calls → invocations; the data form | adapter system; `egao1980/lisp-mcp` where it applies | K0; schema-protocol-json |
| **K2** | cli adapter: commands → cli-protocol subcommands | adapter system | K0; cli-protocol |
| **K3** | ui-protocol and tui-protocol integration (`:command` slots, palette, missing-argument forms). Its ui half is the second part of slice UC | `egao1980/ui-protocol`, `egao1980/tui-protocol` | K0; U0; ui.md slice UF for the forms |
| **K4** | conversions between argument types and the presentation hook | open | the `presentation` decision in ui.md |

Demo (with K0, extended per slice): `cl-stack-demos/harness/command/`: the fixture command set declared once, enabled and disabled by rule with the explanation, a command line parsed and unparsed, the pending-argument flow, a failure path with its restart. Later slices add the headless UI run, the agent tool call and the shell command line.

---

## Open questions

1. ~~Plist or positional arguments~~: plist (decision 4).
2. ~~Where the function lives~~: optional `:function` (decision 13).
3. **Effect classes:** are `:read`, `:write`, `:destructive` enough, or should the effect be free-form facts for the policy?
4. ~~Approval~~: `:destructive` asks by default; a policy rule can permit (decision 11).
5. **Existing declarations:** migrate cl-stack-code's slash commands and the agent tool schemas onto commands (behaviour unchanged), or only new code?
6. **Async results:** should `run-command` have a sibling that returns a promise (event-protocol), or is that always the consumer's job?
7. ~~Scope of a registry~~: one per image (decision 14).
8. ~~O19 and O20 in K0~~: their own slice (decision 16).
9. **A logic-protocol rule in `:enabled-when`** (`(rule …)` next to `(policy …)`): wanted, and with which explanation form?
