# command-protocol (K0–K4) — declared commands

**Research:** [flutter.md](../research/flutter.md) (F6, F7, F14: scope, standard commands, typed calls both ways) · [clim.md](../research/clim.md) (M1, M2, M6, M8: CLIM's `define-command`, command tables, translators, input context)
**Research (open-source libraries):** [ui-oss-libraries.md](../research/ui-oss-libraries.md) (O19–O22: key-binding resolution, slots, an argument picker, Embark's lessons for presentations)
**Decided (user, 2026-12-24):** O19–O22 are accepted with the rest of that note (ui.md decision 24). See [Accepted from the open-source library check](#accepted-from-the-open-source-library-check).
**Decided (user, 2026-12-12):** declared commands, in a first-party `command-protocol`; argument types are schema-protocol; the UI is async and distributed from the start. See [ui.md](ui.md), decisions 16–18.
**Builds on:** [schema](schema.md) (argument and result types, validation, coercion) · [logic](logic.md) (`policy-protocol`: permit / ask / forbid) · [i18n](i18n.md) (labels)
**Consumers:** [ui](ui.md) · [tui](tui.md) · [agent-tools](agent-tools.md) and [mcp](mcp.md) · [cli](cli.md) · [cl-stack-code](cl-stack-code.md) slash commands
**Status:** brief **draft**, for review. Nothing is locked or sealed. No repo yet: it is created the day the K0 contract is written, and K0 is built with **team-solve**.

A command is an operation the program offers, declared once: a name, typed arguments, documentation, a group, a rule for when it is available. An **invocation** is plain data naming a command and some or all of its arguments. Everything else is derived: a menu item, a palette entry, a shortcut, an agent tool with a JSON schema, a CLI subcommand, a slash command, a form for the arguments that are missing.

Today the stack declares the same operation up to four times: a cli-protocol command, an agent tool with a hand-written schema, a slash command, a UI handler. They drift.

```text
        (define-command rename-item …)          one declaration
                     │
   command-protocol: registry, groups, validation, availability, pending arguments, data forms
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

## Non-goals

- A parser for `argv` (cli-protocol does that) or a line editor.
- A type system. Types are schema-protocol schemas.
- Blocking argument reads, nested command loops, closures as testers (what CLIM does and we do not take).
- Undo and redo. Invocations as data make it possible later; nothing here commits to it. Requirements recorded for that later work ([ui-concurrent-modification.md](../research/ui-concurrent-modification.md), ui.md decision 25): undo only the caller's own changes when several people and agents share a model, and undoing several steps then redoing them all leaves the model as it was.
- Presentations (objects on screen that can fill arguments). Still open in ui.md (question 8); K4 is reserved for it.

---

## Proposed decisions (for review)

| Topic | Proposal | Why |
|-------|----------|-----|
| **Invocation shape** | A list: the command name, then a plist of arguments: `(rename-item :item 42 :name "Draft")`. A missing key is an argument not yet supplied | It is already a ui-protocol message. A plist says which arguments are missing without a marker value (CLIM uses positions and an "unsupplied" marker) |
| **Names** | Symbols. The external name (for tools, CLI, logs) is derived: lower case, package dropped, overridable with `:name` | Lisp identity inside, a stable string outside |
| **Arguments** | Each has a name, a schema-protocol schema, a documentation string, optionally a default and `:optional` | Validation, coercion and JSON Schema come from schema-protocol and its backends |
| **Result** | Optional `:returns` schema | Agent tools and MCP need a result shape; UI consumers ignore it |
| **Effect class** | `:effect` is one of `:read`, `:write`, `:destructive` (default `:write`) | The one fact every consumer needs for safe defaults: agents ask before `:destructive`, UIs confirm |
| **Availability** | `(command-availability invocation context)` → `:permit`, `:ask` or `:forbid`, plus a reason. It evaluates the command's `:when` rule through policy-protocol with the context's facts | The same three effects policy-protocol already has. `:forbid` greys a menu item and hides an agent tool; `:ask` means confirm first |
| **Context** | An object the consumer supplies. Two generic functions: `context-facts` (facts for the policy) and `context-groups` (the groups in force) | command-protocol never looks at a model, a window or a session itself |
| **Function is optional** | A declaration may name a function (`:function`). `run-command` validates, checks availability and calls it. A UI program can leave it out and handle the invocation in `ui-update` | Elm-shaped consumers treat an invocation as a message; CLI and tool consumers need something to call |
| **Groups** | `define-command-group name (&rest included-groups)`. A command belongs to one or more groups. Groups carry a label and an order for menus | CLIM's command tables, as data. A program, a window, a view class or an agent profile includes groups |
| **Pending invocations** | Pure functions: `missing-arguments`, `supply-argument`, `complete-p`, `fits-argument-p`. A half-filled invocation is a value the consumer keeps | Async and distributed: the pending state survives the view that started it, and any view or agent can supply the next argument |
| **Invocation id and offline rule** | An invocation may carry an id (`:id` in its metadata, not among the arguments) so a consumer can deliver it at most once after a retry. A declaration may say what to do when its consumer is offline: `:offline` is `:queue`, `:drop` or `:block` (default `:queue`; `:block` for `:destructive`) | ui.md decision 21: views queue input while disconnected and resend on reconnect |
| **Scope** | An invocation is resolved against a scope: where in a composed UI or model it was made (for a UI, the focused key path). `context-groups` and the availability rule see the scope, so "copy" or "delete" means what the focused part says. A part that fronts another (overlay, facade, aggregate) may override a command of the part under it and still call the original | Flutter's intent lookup from the focused context and `Action.overridable`; ui.md decision 22 (composition) and 23 (F6) |
| **Standard commands** | One built-in group, `standard`: activate, dismiss, copy, cut, paste, select-all, undo, redo, next-focus, previous-focus, scroll. Declared here with no functions; consumers and backends map native editing, platform menus and assistive actions onto them | ui.md decision 23 (F7). Without it every program names "copy" itself and nothing lines up |
| **Declarations both ways** | The same declaration form describes a service a view offers to the program (clipboard, notification, file dialog) | ui.md view services (F14) |
| **Data form** | `(invocation->data invocation)` and back: a plain tree (strings, numbers, lists, alists) through the argument schemas. JSON, MessagePack and the rest come from the serdes stack | One wire form for tools, MCP, logs and replay |
| **Text form** | Not in K0. A one-line text form (`rename-item --name Draft`) is the cli adapter's job | cli-protocol owns dialects (POSIX, PowerShell, CMD); no second syntax here |
| **Labels and help** | `:label` and `:documentation` are strings or i18n keys. The default label comes from the name | i18n-protocol already resolves keys |
| **Shortcuts** | `:shortcut` is a chord name string: the command's default binding. Which binding wins is resolved here (O19, below); delivering key events stays with ui-protocol and tui-protocol | One resolution rule for composed UIs |
| **Redefinition** | Re-evaluating `define-command` replaces the declaration in place and bumps a registry generation number | Live images: consumers re-derive menus and tool lists when the generation changes (ui-protocol's `redefined` subscription) |

## Accepted from the open-source library check

User, 2026-12-24 (ui.md decision 24). Sources and reasoning are in [ui-oss-libraries.md](../research/ui-oss-libraries.md). The details are proposals until the slice's contract is written; which slice carries them is open question 8.

- **O19. Key-binding resolution.** This replaces the "Shortcuts" row above: a shortcut is no longer only a hint.
  - A binding is data: a chord or chord sequence, a command, optional arguments, a context rule. A declaration's `:shortcut` is the command's default binding.
  - The context is the scope. A binding in a deeper scope wins; among equals, the later definition wins.
  - A user layer comes last. It can rebind and unbind.
  - A chord prefix that is also a complete binding waits a short time; consumers show the pending prefix.
  - Context rules are logic-protocol rules over scope facts. command-protocol resolves; ui-protocol and tui-protocol deliver key events and show the result.
- **O20. Slots.** A slot is a named place that another system can contribute to. A contribution is data: a command (for a menu, toolbar or status slot) or a UI part (for a view slot), with an order and an availability rule. command-protocol owns the registry of slots and command contributions; the `slot` node is ui-protocol's.
- **O21. An argument picker.** `missing-arguments` already says what is missing. A consumer fills a missing argument with a picker when its schema is a choice from a source (possibly asynchronous), and with a form otherwise. The picker has single or multiple choice, a step counter and a back step; the steps are the pending invocation.
- **O22. Requirements for presentations (K4).** From Embark and Raycast: a default command per argument type; running a command on a selected set; cycling between candidate targets when several types fit; exporting a candidate set to a view; confirmation for `:destructive` commands; a primary and a secondary command per item.

---

## The model

### Declaration

```lisp
(define-command rename-item
  (:arguments
   (item (:schema item-ref) (:documentation "The item to rename"))
   (name (:schema (string :min-length 1)) (:documentation "The new name")))
  (:documentation "Rename an item")
  (:groups edit)
  (:effect :write)
  (:shortcut "F2")
  (:when can-edit)                      ; a policy-protocol policy name
  (:returns item)
  (:function rename-item!))             ; optional
```

`define-command` makes a `command` object and registers it. Readers: `command-name`, `command-external-name`, `command-arguments`, `command-documentation`, `command-label`, `command-groups`, `command-effect`, `command-shortcut`, `command-policy`, `command-returns`, `command-function`. An argument is a `command-argument` with `argument-name`, `argument-schema`, `argument-documentation`, `argument-default`, `argument-optional-p`.

### Invocation

- `(rename-item :item 42 :name "Draft")` is complete. `(rename-item :item 42)` is pending.
- `(validate-invocation invocation)` checks the command exists, every key is an argument, and each supplied value fits its schema (coerced where the schema allows). It returns the normalized invocation or signals.
- `(missing-arguments invocation)` → argument objects, in declaration order, without optional ones.
- `(supply-argument invocation name value)` → a new invocation. `(complete-p invocation)`.
- `(fits-argument-p command name value)` → boolean, by schema validation. This is the hook a later presentation layer uses to decide what on screen can fill an argument.

### Availability

```lisp
(command-availability invocation-or-name context) → (values effect reason)
(available-commands context &key groups effect) → commands   ; permit and ask, in group and menu order
```

- The policy sees the context's facts plus `(command NAME)`, `(effect E)` and one `(argument NAME VALUE)` per supplied argument.
- A command with no `:when` is `:permit`.
- **Revalidation is spreadsheet-style** (ui.md decision 23). `(command-dependencies command)` returns the facts a command's rule reads, taken from the rule itself. A consumer keeps each answer and asks again only when one of those facts changes (a fact-change event), then reuses the answer for every place the command shows.

### Running

```lisp
(run-command invocation context) → result
```

1. `validate-invocation`.
2. `missing-arguments` non-empty → `command-incomplete`.
3. `command-availability`: `:forbid` → `command-unavailable`; `:ask` → `command-needs-approval`.
4. Call the command's function with the context and the arguments as keywords. No function → `command-not-runnable` (the consumer was expected to handle the invocation itself).
5. Validate the result against `:returns` when present.

Nothing here is asynchronous or threaded. A consumer that must not block (ui-protocol) runs it as a task, or does not call `run-command` at all and routes the invocation as a message.

### Groups

```lisp
(define-command-group edit (:label "Edit") (:includes clipboard) (:order 20))
(group-commands group) (group-includes group) (find-command-group name)
```

A group lists its own commands and those of the groups it includes, in a stable order (group order, then declaration order). Menus, palettes and tool lists are built from `available-commands`.

---

## Conditions and restarts

| Condition | Slots | Restarts |
|-----------|-------|----------|
| `command-error` | message | — |
| `unknown-command` (`command-error`) | name | `use-value` (another name) |
| `unknown-argument` (`command-error`) | command, name | `skip-argument` |
| `invalid-argument` (`command-error`) | command, argument, value, cause (the schema condition) | `use-value`, `drop-argument` (leave it pending) |
| `command-incomplete` (`command-error`) | invocation, missing | `supply-arguments` (a plist) |
| `command-unavailable` (`command-error`) | invocation, reason | — |
| `command-needs-approval` | invocation, reason | `approve`, `deny` |
| `command-not-runnable` (`command-error`) | command | `use-value` (a function) |
| `invalid-result` (`command-error`) | command, value, cause | `use-value`, `continue` |

Wrapped schema and policy conditions sit in `cause`.

---

## Consumers (later slices, each in the consumer's repo or an adapter system)

| Consumer | Derives | Notes |
|----------|---------|-------|
| **ui-protocol** | `(menu-item :command 'rename-item)`, `(button :command …)`: label, shortcut, enabled from availability; a command palette; a `form-dialog` for `missing-arguments`; command actions in the agent tree | Slice UC in ui.md. The invocation is the message |
| **tui-protocol** | key bindings and a palette from groups | Same declarations |
| **Agent tools, MCP** | a tool per available command: external name, documentation, input JSON Schema (schema-protocol-json), result schema; `:destructive` maps to the tool's approval rules | Replaces hand-written tool schemas where a command exists |
| **cli-protocol** | a subcommand per command: options from arguments, kinds from schemas, help from documentation | The text form lives here |
| **cl-stack-code** | slash commands from a group | Migration, behaviour unchanged |

---

## Testing

All of K0 is pure and headless: Rove on Linux, macOS and Windows.

### Proposed sealed contract (K0)

| Suite | Checks |
|-------|--------|
| `declare-test` | `define-command` registers; readers; external names; redefinition replaces in place and bumps the generation; bad declarations refused (duplicate argument, unknown option, non-schema type) |
| `invocation-test` | validation and coercion per schema; unknown command and argument; `missing-arguments` order; `supply-argument` purity; `complete-p`; `fits-argument-p` |
| `availability-test` | no rule → permit; permit, ask and forbid with reasons; the facts a policy sees; `available-commands` order and filtering by group and effect |
| `run-test` | the five steps in order; each condition and each restart; result validation |
| `group-test` | inclusion, order, cycles refused, a command in several groups |
| `data-test` | `invocation->data` and back for every argument kind in the fixture set; pending invocations round-trip |

Fixtures: one small command set (an item list with rename, delete, move, search) reused by every consumer's tests and by the demo.

---

## API sketch (K0)

```lisp
;; declarations
(define-command name &body options)  (find-command name &key errorp)  (all-commands)
(command-name c) (command-external-name c) (command-arguments c) (command-documentation c)
(command-label c) (command-groups c) (command-effect c) (command-shortcut c)
(command-policy c) (command-returns c) (command-function c)
(argument-name a) (argument-schema a) (argument-documentation a) (argument-default a) (argument-optional-p a)
(registry-generation)
;; groups
(define-command-group name &body options) (find-command-group name) (group-commands g) (group-includes g)
;; invocations
(make-invocation name &rest plist) (invocation-command i) (invocation-arguments i)
(validate-invocation i) (missing-arguments i) (supply-argument i name value) (complete-p i)
(fits-argument-p command name value)
(invocation->data i) (data->invocation data)
;; availability and running
(context-facts context) (context-groups context)
(command-availability invocation-or-name context) (available-commands context &key groups effect)
(command-dependencies command)            ; the facts its rule reads
(run-command invocation context)
;; conditions: the table above
```

---

## Staged roadmap

| Slice | Delivers | Repos | Needs |
|-------|----------|-------|-------|
| **K0** | command-protocol 0.1.0: everything above, the sealed tests, the fixture command set | new `egao1980/command-protocol` | schema-protocol, policy-protocol |
| **K1** | agent tool and MCP adapter: commands → tool definitions and calls → invocations | adapter system; `egao1980/lisp-mcp` where it applies | K0; schema-protocol-json |
| **K2** | cli adapter: commands → cli-protocol subcommands | adapter system | K0; cli-protocol |
| **K3** | ui-protocol and tui-protocol integration (`:command` slots, palette, missing-argument forms) | `egao1980/ui-protocol`, `egao1980/tui-protocol` | K0; ui.md slices UC, UF |
| **K4** | conversions between argument types and the presentation hook | open | the `presentation` decision in ui.md |

Demo (with K0, extended per slice): the fixture command set driven three ways with one declaration: a headless UI run, an agent tool call, a command line. `cl-stack-demos/harness/command/`.

---

## Open questions

1. **Plist or positional arguments** in an invocation? The brief proposes a plist.
2. **Where the function lives.** Optional `:function` in the declaration (proposed), or never in the declaration, with every consumer dispatching by a generic function on the command name?
3. **Effect classes:** are `:read`, `:write`, `:destructive` enough, or should the effect be free-form facts for the policy?
4. **Approval:** is `:ask` from the policy the only source of "confirm first", or does `:destructive` imply it by default?
5. **Existing declarations:** migrate cl-stack-code's slash commands and the agent tool schemas onto commands (behaviour unchanged), or only new code?
6. **Async results:** should `run-command` have a sibling that returns a promise (event-protocol), or is that always the consumer's job?
7. **Scope of a registry:** one global registry per image (proposed, like classes), or registries as objects so two programs in one image can use the same name differently?
8. **O19 and O20** (key-binding resolution, slots): in the first contract (K0), or a slice of their own after it?
