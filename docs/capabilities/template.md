# template-protocol: templates as a structural IR, compiled to Lisp, written through emitters

**Current (2026-12-12):** `template-protocol` **0.10.0**, `template-backend-jinja` **0.9.0**, `template-backend-mustache` **0.2.0**, `template-backend-html` **0.4.0**.  
**Status:** **T0, IR 0.2, T1, T2 and T3 done.** template-protocol 0.2.3 and template-backend-jinja 0.1.0 are on GHCR. Jinja 3.1 syntax works, and HF chat templates render byte for byte as transformers renders them. Mustache (T3, 0.1.0) passes mustache/spec v1.4.3 with the optional modules. T2 (template-backend-html 0.1.0): markup and html-protocol nodes emitters and the `:jinja-html` mode; the example below renders through text, markup and nodes emitters. Open questions are listed at the end.
**Repos:** `egao1980/template-protocol` (nickname `stack-template`) · `egao1980/template-backend-jinja` · `egao1980/template-backend-mustache` · `egao1980/template-backend-html` · planned: `egao1980/template-backend-<name>` (§ Backends).
**Builds on:** [html-protocol](html-protocol.md) · [json-protocol](json-protocol.md) · [canvas-protocol](canvas.md) · policy-protocol ([logic.md](logic.md)).
**Consumers:** [llm](llm.md) (`llm-backend-llama-cpp`, GGUF chat templates, [llama-cpp#16](https://github.com/egao1980/llama-cpp/issues/16)) · rpc-backend-htmx / [http-server](http-server.md) · [mcp](mcp.md) prompts · apps.
**Gap page:** python-to-cl `jinja2.org`.

Every template, whatever its syntax, becomes one small sexp **IR**. A **front end** (parser) turns template text into IR. A **validator** checks the IR against a trust profile. One **code generator** turns the IR into a Lisp lambda that calls an **emitter**. The emitter decides what comes out: a string, escaped HTML markup, octets, html-protocol nodes, canvas components, sexp data or Lisp forms.

```text
 front ends                        core                                  emitters
 Jinja (text) ─────┐                                                ┌─ text      character stream
 Jinja (HTML-aware)┤                                                ├─ markup    escaped HTML / XML stream
 Mustache ─────────┼─► IR ─► validate (profile) ─► generate-code ─►─┼─ binary    octet stream
 Lisp sexp ────────┘                         compile or interpret   ├─ nodes     html-protocol nodes
                                                                    └─ builders  canvas, sexp data, Lisp forms
```

---

## Scope

- IR, validator, code generator, interpreter, runtime; emitter and front-end protocols; loaders, cache, sandbox limits, conditions.
- A Lisp-native syntax and `deftemplate`.
- Jinja exact enough to render Hugging Face / GGUF chat templates byte for byte.
- HTML escaping by position (text, attribute, raw).

## Non-goals

- Running Python, JS or Ruby engines at render or test time.
- Looking inside CSS or JS in templates. Async rendering. An i18n IR node: Jinja's i18n lowers to registered globals ("i18n for Jinja" below); a front end that needs more files a template-protocol issue.

---

## The IR

Plain lists with keyword heads, compared with `EQUAL`. Names from templates stay strings and are never interned. Nodes may carry `(:at line column)`. Front ends resolve whitespace control while parsing, so the IR holds final text.

A template is `(:template (&key params extends macros syntax source) . body)`. `extends` is a string or (0.5.0) an expression; see Imports and macro values.

### Content ops

| Op | Meaning |
|----|---------|
| `(:text "literal")` | Literal text. |
| `(:value expr [:as :text \| :attr \| :raw])` | Write the value. `:as` is the position: `:text` (default), `:attr`, or `:raw` (unescaped; trusted or `safe-html` values only). Text emitters ignore it. |
| `(:element tag (attrs…) . body)` | An element. `tag` is a keyword or string; `attrs` is a list of `:attr` ops. |
| `(:attr name value-or-expr)` | One attribute: a string, an expression, or a list of `:text` / `:value` parts. Inside `:if` at the start of a body it adds an attribute conditionally. |

### Control ops

| Op | Meaning |
|----|---------|
| `(:if test then &optional else)` | `then` and `else` are lists of ops. `elif` chains nest in `else`. |
| `(:for (targets iter &key filter recursive) body &key else)` | Loop; `targets` is a name or a list to unpack. Binds `loop` (`index`, `first`, `last`, `length`, `previtem`, `depth`, …). `:else` runs when nothing was iterated. `(:break)` / `(:continue)` allowed inside. With `:recursive t`, `(:recurse iter)` in the body runs the loop one level deeper (Jinja `loop(children)`). |
| `(:let ((name expr) …) . body)` | Bind names for `body` (its own scope frame). Front ends lower `{% with %}` to `:let`. |
| `(:set name expr)` | 0.2.0. Assign in the innermost scope frame (see Scopes). Jinja `{% set x = E %}`; block set is `(:set name (:capture …))`, with a filter `(:set name (:filter "f" (:capture …)))`. |
| `(:set-attr target "attr" expr)` | 0.2.0. Assign an attribute of a namespace (`template-namespace`, a mutable mapping). Any other target signals `template-render-error`. Jinja `{% set ns.a = E %}`. |
| `(:call name (args…) &key caller caller-params)` | Call a macro from the `:macros` header, or (0.5.0) a macro value: `name` is then an expression form (`forms.input(…)`). `:caller` is the body of a `{% call %}` block; `:caller-params` (0.2.0) its parameters, `{% call(x) m() %}`. |
| `(:block name . body)` | Overridable block. A template with `:extends` replaces its parent's blocks by name; `(:call-super)` renders the parent's version. |
| `(:raise expr)` | Signal `template-render-error` with the message (Jinja `raise_exception`). |
| `(:include name &key ignore-missing blocks)` | 0.3.0. Render another template from the environment's loader; `name` is an expression (dynamic partials). It sees the variables visible here. `:blocks ((name . ops) …)` override its blocks; the caller's overrides win over its callee's. `(:block …)`, `(:call-super)` and `:extends` use the same layers. |
| `(:indent prefix . body)` | 0.3.0. Write `prefix` at the start of every output line of `body` (Mustache standalone indentation; newlines inside values get none). |
| `(:render-source source &key syntax)` | 0.3.0. Compile `source` at render time (cached) and render it here, seeing the current variables (Mustache lambdas). |

### Expressions

Expressions are their own small sexp language, separate from ops.

| Form | Meaning |
|------|---------|
| strings, numbers, `:true` `:false` `:none` | Literals |
| `(:var "n")` | Name lookup: scope frames innermost first, then the context. Globals are reached through `(:global …)` |
| `(:get obj key)` · `(:slice obj start end step)` | `x.k` and `x['k']`; Python slices, negative steps included |
| `(:op op a b)` · `(:neg x)` | `+ - * / // % ** ~ == != < <= > >= in` (`not in` as `(:not (:op in …))`) |
| `(:not x)` `(:and …)` `(:or …)` · `(:cond test a b)` | Logic, short-circuit; `a if test else b` |
| `(:filter "name" x . args)` · `(:test "name" x . args)` | Filter and test application through the registries |
| `(:method obj "name" . args)` | A method on a whitelist (`str.strip`, `dict.items`, …) |
| `(:global "name" . args)` | A registered global (`namespace`, `range`, `strftime_now`, …) |
| `(:list …)` · `(:dict (k v) …)` | Literals |
| `(:capture . body)` | 0.2.0. Render `body` (a scope) into the emitter's capture emitter and return the result: a string for text emitters, a safe value for escaping ones |
| `(:call-expr name (args…) &key caller caller-params)` | 0.2.0. A macro's output as a value, evaluated where it stands, so `and` / `or` / `if-else` short-circuit it. Jinja `m(args)` and `caller(args)` in expressions |
| `(:recurse iter)` | 0.2.0. Inside a `:recursive` loop: the loop's output one level deeper |
| `(:var "n" :default expr)` | 0.4.0. `n`'s value when bound (frames or render data, `:null` included), else `expr`'s. No undefined handling for `n` in any `:undefined` mode, so `:strict` does not signal; `expr` is evaluated only then. Front ends' hidden variables (Mustache's context stack) |
| `(:data)` | 0.3.0. The render data itself; it may be any value (a string, a number) |
| `(:lisp form)` | Any Lisp form. `deftemplate` only; the validator refuses it in every other profile. It sees template variables only through `(template-variable "x")`, in both compile modes |

Keyword arguments to filters, methods and globals are `(:kw "name" expr)` in the argument list. The global `namespace` (marked safe) makes a namespace from mapping arguments; front ends pass `namespace(a=1)` as `(:global "namespace" (:dict ("a" 1)))`.

#### Arbitrary keyword arguments (0.10.0)

By default a `(:kw "name" expr)` reaches the entry as the existing keyword symbol `(find-symbol (string-upcase name) :keyword)`, never interned: a name with no such keyword is a `template-render-error`, and case is lost. Python's `**kwargs` (newstyle `gettext('%(user)s', user=u)`, `dict(**kw)`) needs any name (template-protocol#41).

**Entry option `:rest-keywords`**, on `register-template-filter` / `-test` / `-global` / `-method`, the `define-template-*` macros (options evaluated, like `:safe`) and environment entry lists (`(NAME FN :safe t :rest-keywords t)`):

| Value | Calling convention |
|-------|--------------------|
| `nil` (default) | unchanged |
| `t` | every `(:kw …)` pair goes into one fresh `EQUAL` hash table, key the name string as written (case kept), value the evaluated expression; passed as keyword argument `:rest-keywords TABLE` after the positional arguments, always (an empty table when there are no pairs) |
| a list of strings | a pair whose name is in the list (`string=`) is passed as a keyword, as by default; the others go into the table, as with `t` |

- A name given twice: the later value. Order of evaluation unchanged (source order).
- Anything else as the option (`5`, a list of keywords): `type-error` at registration; nothing is registered.
- `find-template-filter` / `-test` / `-global` / `-method` return the option as a third value: `(values function safe-p rest-keywords)`.
- Both compile modes, every path to an entry (`:filter`, `:test`, `:method`, `:global`, a global reached by `:call-name`). The validator and profiles do not change.
- `namespace` keeps refusing keyword arguments; front ends still pass it a mapping.

```lisp
(define-template-global ("gettext" :safe t :rest-keywords t) (s &key rest-keywords)
  (py-format (translate s) rest-keywords))
;; (:global "gettext" "Hi %(User)s" (:kw "User" (:var "u")))  →  (fn "Hi %(User)s" :rest-keywords {"User" → u})
```

### Scopes (0.2.0)

Scopes are a chain of frames. The template body, each `:for` iteration (and its `:else`), a macro body, a caller body, a `:capture` body, a `:let` body and a `:block` body open a frame. `:if` branches and `:element` bodies do not.

- `(:set name expr)` writes the innermost frame. Lookup runs from the inner frames out, then the render data.
- A loop iteration starts from the bindings at the loop's start, so a `set` inside a loop neither leaks nor carries over to the next iteration. A `set` inside an `:if` belongs to the frame around it and outlives the `:if`. Both are Jinja's rules.
- A macro closes over the template's top-level frame (values at call time), never the caller's locals. A caller body sees its call site.
- Namespaces are heap values: `(:set-attr …)` is visible wherever the namespace is reachable.
- **Compile mode resolves names statically.** Every name the template binds becomes a Lisp lexical variable: a `let` per frame, `setq` for `:set`, and a loop body starts with `(let ((x x)) …)` for each name it sets. Only names the template never binds fall back to a render-data lookup. Interpret mode runs the same rules on a real frame chain, and both modes agree on the scoping table.

---

## Imports and macro values (0.5.0)

Jinja `import`, `from … import`, `with context`, macros passed around as values, and `{% extends expr %}` (template-protocol#20). Normative for 0.5.0; tests: `tests/import-test.lisp`.

**New expression forms**

| Form | Meaning |
|------|---------|
| `(:import name &key with-context)` | A **module**: the template `name` from the render's loader, its body run once. `name` is evaluated as `:include`'s (a string, or a sequence: the first the loader has). Compiled in the render's environment and validated with its profile, so an `:untrusted` template reaches only what the loader offers. Value: a `template-module`. |
| `(:macro "name")` | The macro `name` of this template's `:macros` header as a value (a `template-macro`). It closes over the template's top-level frame, as `(:call "name" …)` does. Unknown name: `template-render-error` when evaluated. |

**Callee expressions.** In `(:call name (args…) &key caller caller-params)` and `(:call-expr …)`, `name` is a string (a macro of this template, or `"caller"`, unchanged) or an expression form (a list) evaluated at render time. Its value must be a `template-macro`; the call then works as a static one: positional and `(:kw …)` arguments, defaults, `:caller` / `:caller-params`, output to the active emitter (`:call`) or captured (`:call-expr`), `:recursion` counted. Any other value, an undefined one included: `template-render-error` (`continue`: nothing / undefined). `:call-expr` evaluates its callee only when the form is evaluated, so `:and` / `:or` / `:cond` short-circuit it.

**Modules.**
- The imported body renders into a capture emitter of the active emitter. Nothing reaches the importer's output. The module's `template-string` is that captured output (Jinja `{{ forms }}`).
- `template-get` on a module gives its exports: every macro of its `:macros` header (as `template-macro` values) and every name `:set` in its body's top-level frame (values at the end of the body). Names starting with `_` are private and not exported. A missing name reads as for any mapping (undefined).
- A module's macros close over the module's top-level frame. Errors inside them name the imported template.
- **Without context** (default): the body and macros see no render data and none of the importer's variables. **`:with-context t`**: they see the variables visible at the `:import` (values then), then the render data, as an `:include` does.
- `:include-depth` counts nested imports. Not found: `template-not-found` (`use-value`: a source; `continue`: the value is undefined).

**`:extends` expression.** The header's `:extends` is a string or an expression form, evaluated at render time against the render data (top-level `:set` names are not visible to it). A sequence: the first name the loader has (Jinja `select_template`). The template renders as `(:include EXTENDS :blocks …)` as before, so a missing parent is `template-not-found`.

**Data model.** `template-macro` (reader `template-macro-name`) and `template-module` are exported classes. Both are truthy. Macro values and modules are heap values: `:set`, macro arguments and loop variables carry them.

**Validation.** `(:import …)` needs one name expression and takes only `:with-context` (`t` or `nil`). `(:macro …)` takes one string. A callee is a string or an expression form; numbers and keywords there are `template-syntax-error`. `:extends` is a string or an expression form. The profile is asked kind `"op"` with `"import"` and `"macro"`; the callee and `:extends` expressions are checked like any expression. The built-in profiles permit both. `template-text-only-p` counts imports and callee calls as text.

**Lowering (Jinja front end).**

| Jinja | IR |
|-------|----|
| `{% import 'forms.html' as forms %}` | `(:set "forms" (:import "forms.html"))` |
| `… with context` | `(:import "forms.html" :with-context t)` |
| `{% from 'forms.html' import input as i, textarea %}` | `(:set " m1" (:import "forms.html"))` `(:set "i" (:get (:var " m1") "input"))` `(:set "textarea" (:get (:var " m1") "textarea"))` |
| `{{ forms.input('user') }}` | `(:value (:call-expr (:get (:var "forms") "input") ("user")))` |
| `{% call forms.dialog('t') %}…{% endcall %}` | `(:call (:get (:var "forms") "dialog") ("t") :caller (…))` |
| `{{ i('x') }}` (a name bound to a macro value) | `(:value (:call-expr (:var "i") ("x")))` |
| `{% set m = local_macro %}` | `(:set "m" (:macro "local_macro"))` |
| `{% extends layout %}` · `{% extends ['a', 'b'] %}` | header `:extends (:var "layout")` · `:extends (:list "a" "b")` |

**Locked decisions.** Only `template-macro` values are callable from templates: no Lisp functions from the render data. `with context` follows `:include`'s scope rule. (0.6.0 adds a module cache for imports without context; see below.)

---

## Blocks, includes and modules for Jinja (0.6.0)

Options a front end selects; the defaults keep 0.5.0's behaviour (template-protocol#21–#24, #26–#28). Normative for 0.6.0: the "0.6.0 ADDITIONS" section of `src/ir.lisp`; tests `tests/block-scope-test.lisp` (Jinja 3.1 reference outputs) and `tests/module-test.lisp`.

| IR | Meaning | Jinja |
|----|---------|-------|
| `(:include NAME … :inherit-blocks nil)` | The included render starts with no override layers (only its own `:blocks`). Default `t`: the active layers pass through (Mustache partials). | `include`: an included template's blocks are its own |
| `(:include NAME … :with-context nil)` | No variables, no render data, no override layers; globals only. Takes no `:blocks`. | `include … without context` |
| `(:let (("m" (:macro "m"))) (:include …))` | No new IR: how a front end passes the includer's macros. | `include` with context sees top-level macros |
| `(:block NAME :scoped nil . BODY)` | BODY sees the template's top level (values when the block renders) and the data, not loop targets, `:let`s, inner `set`s or macro parameters. Overrides render with that same view. A loop and recursion boundary. Default `:scoped t`. | `{% block %}` (unscoped) · `{% block scoped %}` |
| `(:block-ref NAME)` | Block NAME's active definition: override layers, then the own body of the root of the extends chain. Sees the top level. No definition: `template-render-error` (`continue`: nothing). | `self.NAME()` |
| `(:call-super)` with no next definition | `template-render-error` (`continue`: nothing). 0.5.0 rendered nothing. 0.7.0: `template-undefined-error` (below). | `super()`: no parent block |

**Limits.** An `:untrusted` environment whose limits do not name `:include-depth` gets 64. 0.12.0: `:total-value-size` bounds the sum of a render's values: every `check-template-limit :value-size` count (the core's and a front end's) adds to it; `:untrusted` default 64M (`*untrusted-template-limits*`). A limit lifted with `continue` inside a module or an include without context stays lifted for the whole render.

**Modules.** `(:value module)` writes the module's capture result, so an escaping emitter does not escape it twice. In a caching environment (`:cache t`, the default) a module imported without context is cached by (template, capture emitter class); the template comes from the compile cache (loader, name, syntax, profile, emitter class, source), so a new source is a new module. Its body runs once per environment; its macros count against the limits of the render that calls them. With context, or `:cache nil`: a new module per import. `template-module-name` is exported.

**Callees.** An undefined callee (a missing name or export) signals `template-undefined-error` naming it, in every undefined mode; any other non-macro is `template-render-error` with the message `Not a macro: …`.

| Jinja | IR |
|-------|----|
| `{% block b %}` · `{% block b scoped %}` | `(:block "b" :scoped nil …)` · `(:block "b" …)` |
| `{{ self.b() }}` | `(:block-ref "b")` |
| `{% include 'i' %}` | `(:let (("m" (:macro "m")) …) (:include "i" :inherit-blocks nil))` for the template's macros `m` … |
| `{% include 'i' without context %}` | `(:include "i" :with-context nil)` |

## Name lookup for Jinja (0.7.0)

Options a front end selects; defaults keep 0.6.0's behaviour except `super()` without a parent (template-protocol#30–#32). Normative: the "0.7.0 ADDITIONS" section of `src/ir.lisp`; tests `tests/name-lookup-test.lisp` (Jinja 3.1.6 reference outputs).

| IR | Meaning | Jinja |
|----|---------|-------|
| `(:include NAME … :hide ("loop"))` · `(:import NAME :with-context t :hide (…))` | The included template (module) does not see these names in the frames at the op; it reads them from the render data, so an unbound one is undefined (`template-undefined-error` under `:strict`). Only with context. | `include` / `import … with context` never pass the `loop` of an enclosing `for` |
| `(:call-name NAME (ARG…))` | NAME bound as a variable (frames, then data): called as a `:call-expr` callee (a `template-macro`: its captured output). Unbound: the global NAME. Neither: `template-undefined-error` naming NAME, every undefined mode. The validator checks NAME as a global only when one is registered, so `:untrusted` accepts an unknown name. | `m()`: context first, then globals |
| `(:call-super)` with no next definition | `template-undefined-error`: variable = the block name, message `there is no parent block called 'b'.` (`use-value` writes a value, `continue` nothing). `template-undefined-error` gains a `message` slot. | `super()`: UndefinedError, root and child templates |
| `… :hide (…) :hide-scope :inner` (0.8.0) | Only bindings inside the template's top-level frame are hidden: the lookup goes on at the top-level frame (its `set`s, then the view it was given), then the data. Default `:all` (above). Only with `:hide`. | a top-level `{% set loop %}` still reaches an include inside a `for` |
| `… :hide (…) :hide-scope :loop` (0.9.0) | Only the bindings a `:for` makes (its targets and `loop`) are hidden: the lookup passes over them to a `:let`, `:set` or macro parameter around the loop, then the view the template was given, then the data. Both modes. | `{% with loop = 'W' %}{% for %}{% import … with context %}` sees `W` |

0.8.0 closes the old gap (a top-level `loop` set) with `:hide-scope :inner` (template-protocol#35). 0.9.0 adds `:hide-scope :loop` (template-protocol#39): a `with` or macro parameter named `loop` around the `for` reaches includes and imports too. template-backend-jinja 0.8.1 emits `:hide ("loop") :hide-scope :loop`.

| Jinja | IR |
|-------|----|
| `{% for x in xs %}{% include 'i' %}{% endfor %}` | `(:for … ((:include "i" :inherit-blocks nil :hide ("loop"))))` |
| `{{ m() }}` with `m` not a local or macro of the template | `(:call-name "m" ())` in place of `(:global "m")` |
| `super()` in a template without `extends` | `(:call-super)` (no front-end workaround needed) |

template-backend-jinja 0.6.0 uses these lowerings (template-backend-jinja#17). Names it knows as globals (`range`, `dict`, `namespace`, `tuple`, `raise_exception`, `strftime_now`, `lipsum`, `cycler`, `joiner`) stay `(:global …)`; a call block on an unknown name is `(:call (:var "m") …)`. `:hide ("loop")` applies inside a `for` with no macro or block between (inside a `scoped` block Jinja does pass the loop). An include with context binds only the macros no visible local shadows (a loop target, a parameter, a `set` / `import` / `from` target after the macro), so the local wins as in Jinja. Jinja 3.1.6 corpus: no gaps.

### Text positions (template-backend-jinja 0.7.0)

Jinja merges adjacent literal text (around comments, raw blocks, whitespace control) into one `(:text S (:at …))`. `parse-template` on a Jinja syntax returns a second value, the text map; `(text-segments map op)` gives `((OFFSET LINE COLUMN) …)`, one entry per merged source run (template-backend-jinja#19). The IR is unchanged. Front ends that read the text (`:jinja-html`) use it for positions past a merge point.

### i18n for Jinja (template-backend-jinja 0.8.0)

`jinja2.ext.i18n` with newstyle gettext, on i18n-protocol 0.2.0 catalogs (template-backend-jinja#21). Normative: this section and the repo's `tests/i18n-test.lisp` with `tests/corpus/i18n/cases.sexp` (Jinja 3.1.6, `tools/gen_corpus.py i18n`).

**Opt-in.** `(make-jinja-environment :i18n t [:catalog C])`; 0.9.0: `:catalog C` alone turns it on too, `:catalog` with `:i18n nil` signals an error (template-backend-jinja#26). Off by default; `make-hf-chat-environment` never has it. `jinja-syntax` gets slot `i18n` (`:i18n`, reader `jinja-syntax-i18n`, default NIL): with it off `{% trans %}` is an unknown tag. An `:i18n t` environment's default syntax is a `jinja-syntax` with `:i18n t`; a `:syntax` given is kept. The registered `:jinja` and `:hf-chat` stay as they are.

**Tags.** `{% trans [CONTEXT-STRING] [trimmed|notrimmed] [name[=expr], …] %}…[{% pluralize [name] %}…]{% endtrans %}`, as Jinja: only `{{ name }}` in the body; `%` in body text doubles to `%%` in the msgid; the first variable (or the one `pluralize` names) is the count; a call as count is evaluated once; `trimmed` collapses whitespace. Syntax errors on Jinja's line (control structures, nesting, unclosed, `pluralize` without variables or with an unknown name, a variable twice).

**Globals** (registered in the environment when `:i18n t`): `_` and `gettext(s, **vars)`, `ngettext(s, p, n, **vars)` (`num` defaults to n), `pgettext(c, s, **vars)` (`context` defaults to c), `npgettext(c, s, p, n, **vars)`. Newstyle: the translation is always `%`-formatted with the variables (`%(name)s`, `%(num)d`, `%%`). A trans tag lowers to a call of these globals, as Jinja's newstyle does (`Output(Call(gettext…))`): no IR node. 0.9.0 (template-backend-jinja#26): calls and trans tags lower to `(:call-name NAME (ARGS … (:kw "var" E) …))` and the globals are registered with template-protocol 0.10.0 `:rest-keywords t` (the 0.8.0 leading `(:dict …)` is gone), so a template variable named `_`, `gettext`, … (render data, `set`, `import`, an includer's variables) is what the call calls, as in Jinja; a value that is not a macro is a `template-render-error` (Python's TypeError).

**Catalog.** The environment's `:catalog` (an i18n-protocol `message-catalog`), else `i18n-protocol:*message-catalog*` at render time, so one compiled template renders in several locales (`with-catalog`). Lookup: `catalog-message catalog msgid :context c :count n`. A missing entry renders the msgid (plural: singular when n = 1, else plural), as gettext. No catalog at all: `i18n-catalog-error`, which reaches the caller as `template-render-error` (`template-error-cause` the i18n error) with the render's USE-VALUE / CONTINUE.

**Escaping.** As newstyle gettext under autoescape (`Markup(rv) % variables`): the result is built in a capture emitter of the environment's emitter (`emitter-capture-emitter`): translation text through `emit-text`, each formatted variable through `emit-value … :text`; the value is `emitter-capture-result`. The text emitter gives a plain string; an escaping emitter escapes the variables and keeps the translation as written, and its safe value is not escaped again. Under `:jinja-html` (template-backend-html 0.4.0, #11): `make-jinja-html-environment :i18n t` / `:catalog C` uses a `jinja-html-syntax` with `:i18n t`; `{{ _(…) }}` and `{% trans %}` give `safe-html` through the `:html-markup` capture, so text output matches Jinja 3.1.6 with autoescape (76 of 76 renders, `tests/fixtures/jinja-i18n.sexp`). 0.5.0 (#13): variables are escaped by markupsafe rules (quotes too) and the result is html-protocol `safe-markup`, written as is in an attribute value as Jinja does; a text-only variable gives text-only `safe-html` instead; a raw `"` in the translation is written as `&quot;` in an attribute (0.7.2, #17) (§ Safe values by context (0.5.0)).

## Operand type errors (0.9.0)

`+ - * / // % **` and unary `-` on values of the wrong type (no `template-add` method either, for `+`) signal `template-render-error` worded as Jinja's, by type name, never a printed object: `unsupported operand type(s) for +: 'str' and 'int'`, `bad operand type for unary -: 'str'`. Its cause is a `type-error`. Type names: `int`, `float`, `str`, `bool`, `NoneType`, `list`, `dict`, `Undefined`, else the class name in lower case (template-protocol#40).

## Backend hooks (0.8.0)

Generic functions a backend specialises for its own values and emitters; the default methods keep 0.7.0's output (template-protocol#36, #37). Normative: the "0.8.0 ADDITIONS" section of `src/ir.lisp`; tests `tests/hooks-test.lisp`.

| GF | Called for | Default |
|----|-----------|---------|
| `(template-add syntax a b)` | `(:op "+" a b)`, both modes | numbers add, strings / sequences concatenate (`:value-size`), else `template-render-error` |
| `(template-concat syntax a b)` | `(:op "~" a b)`, both modes | `template-string` of both, joined (`:value-size`) |
| `(emitter-attribute-value emitter tag name parts)` | every `(:attr NAME VALUE)` whose VALUE is not a literal string | the string 0.7.0 put in the `begin-element` alist |

`parts` keeps literal text apart from values and values unconverted: `(:text . "lit")` and `(:value . object)` for an attribute made of parts, `((:expr . object))` for one expression. The return value goes in the alist. `line-prefix-emitter` (`:indent`) forwards it.

```lisp
(defmethod tp:template-add (syntax (a html:safe-html) b) (html-concat a b))   ; Markup + str, any syntax
(defmethod tp:emitter-attribute-value ((e markup-emitter) tag name parts)
  (if (url-attribute-kind name) (check-parts …) (call-next-method)))   ; URL check for any front end
```

## Operators dispatch on the syntax (0.13.0)

Every operator generic takes SYNTAX first: the syntax object of the template being rendered (`current-template-syntax`; a macro keeps its defining template's; NIL outside a render; `evaluate-expression :syntax`). Both modes pass the same object (template-protocol#50). Normative: the "operators dispatch on the syntax" section of `src/expression.lisp`; tests `tests/operator-syntax-test.lisp`.

| Operator | GF |
|----------|----|
| `+` `-` `*` `/` `//` `%` `**` | `template-add` `template-subtract` `template-multiply` `template-divide` `template-floor-divide` `template-modulo` `template-power` |
| `~`, unary `-` | `template-concat`, `template-negate` |
| `==` `!=`, `<` `<=` `>` `>=`, `in` | `template-equal`, `template-compare`, `template-contains-p` (not called for two reals) |

- A front end owns its value rules on plain data (T, NIL, numbers, strings, vectors, hash tables) with methods on its syntax class; other syntaxes keep the defaults (the 0.12.0 rules). Jinja (template-backend-jinja 0.12.0): bools as ints, `str % x` for any x.
- A backend value type leaves SYNTAX unspecialised: `(defmethod tp:template-add (syntax (a my-value) b) …)`.
- A filter or global that applies an operator passes `(tp:current-template-syntax)`.

```lisp
(defmethod tp:template-add ((s jinja-syntax) a b)       ; True + 1 = 2, in Jinja only
  (if (bool-next-to-number-p a b) (tp:template-add s (int a) (int b)) (call-next-method)))
```

## Front ends decide structure

- **Plain text front ends** (Jinja for chat templates, Mustache) emit only `:text`, `:value` and control ops. They know nothing about HTML.
- **The Lisp-native syntax** emits `:element` directly.
- **The HTML-aware Jinja mode** (`:jinja-html`) tokenizes literal text as HTML while it parses Jinja, as Vue, Svelte and Go's `html/template` do. Tags become `:element`, attributes become `:attr`, and each `{{ … }}` gets its position (`:text` or `:attr`) from where it stands. One rule: an element opened inside a control block must close inside the same block. Otherwise the parser signals `template-syntax-error` at compile time, naming the line of the open tag.

## template-backend-html (T2)

`egao1980/template-backend-html` (package `template-backend-html`, nickname `stack-template-html`): the markup and nodes emitters and the `:jinja-html` front end. Depends on html-protocol 0.2.0 (`escape-text`, `escape-attribute`, `safe-html`), template-protocol 0.5.0 and template-backend-jinja 0.4.0. Normative for 0.1.0; tests: the repo's `tests/`. 0.2.0: html-protocol 0.3.0 (`safe-url`), template-protocol 0.7.0, template-backend-jinja 0.5.0, policy-protocol 0.5.0 + logic-backend-datalog 0.8.0 (URL policy). 0.5.0: html-protocol 0.6.0 (safe values by context, § Safe values by context (0.5.0)).

**Registered at load.** Syntax `:jinja-html` (`jinja-html-syntax`, a `jinja-syntax` subclass with Jinja's defaults; file extensions `html`, `htm`). Emitters `:html-markup` (`markup-emitter`), `:xml-markup` (`xml-markup-emitter`, a `markup-emitter` subclass) and `:html-nodes` (`html-node-emitter`, a `builder-emitter`). `(make-jinja-html-environment &rest args)` is `make-jinja-environment` (untrusted, `:shallow` undefined, Jinja's limits) with syntax `:jinja-html`, emitter `:html-markup` and the HTML filters below.

### Markup emitters

- Made with `:stream`: write there, `emitter-result` is `nil`. Without: write to an own string and return it.
- `begin-element`: `<tag name="value" …>`. Tag and attribute names go through html-protocol's `canonical-element-name` / `canonical-attribute-name` (HTML lowercase, SVG camelCase kept); attribute values in order, always double-quoted (`checked=""` for an empty value): 0.5.0, a value safe for `:attribute` (`html:safe-in-context-p`) as is, any other value's string through `escape-attribute`.
- `end-element`: `</tag>`; nothing for a void element (html-protocol's `void-element-p`).
- `emit-text` (literal template text): written as is. Template text is markup source.
- `emit-value` by position (0.5.0: decided by `html:safe-in-context-p` only): `:text` and `:raw` → a value safe for `:text` as is, anything else through `escape-text` (`:raw` fails closed); `:attr` → a value safe for `:attribute` as is, anything else through `escape-attribute`. A safe value's string is `html:safe-value-string`. Values are stringified as the text emitter does (`template-write-string`: the template's syntax decides).
- Text-only IR (plain Jinja, Mustache) is accepted: Jinja with autoescaping.
- Captures: the capture emitter is a fresh emitter of the same class; `emitter-capture-result` is `(safe-html string)`, so `{% set %}` blocks and macro values are not escaped twice. It is text-only (0.5.0): escaped in an attribute value.
- The text emitter's inline code must not leak in: escaping holds in `:compile` and `:interpret` modes.
- `xml-markup-emitter`: names as given (a keyword downcased), no void-element table, an element with no content written `<tag …/>`.
- Safe values in attributes (0.5.0): written as is when safe for `:attribute`; a text-only `safe-html` (and any value not safe there) is stringified (`template-string` on `safe-html`: its string) and escaped. Dynamic attributes: § Safe values by context (0.5.0).

### Nodes emitter

- `emitter-result`: an `html-document` whose children are the top-level nodes.
- Elements: `make-html-element` with the attribute alist (canonical names, values as computed). 0.5.0: a value safe for `:attribute` stays a safe value (html-protocol 0.6.0 `serialize` writes it as is); any other value becomes its string.
- `emit-text`: an `html-text` node when the text has none of `&` `<` `>`; otherwise a `safe-html` node (verbatim), so literal markup such as `&amp;` or `<!-- … -->` serializes once (`>` too: the serializer escapes it in text, the markup emitter writes literal text as is).
- `emit-value` (0.5.0, by `html:safe-in-context-p`): a value safe for `:text` at `:text` or `:raw`, or safe for `:attribute` at `:attr`, becomes a verbatim child (the value itself when it is a `safe-html`, else a `safe-html` of its `safe-value-string`); any other value an `html-text` node of its string (html-protocol escapes it on output).
- Text-only IR: `template-unsupported-emitter` (`builder-emitter`).
- Captures go to a `markup-emitter`; the value is `safe-html`.
- `(serialize document)` equals the markup emitter's output for the same IR and data.

### `:jinja-html` lowering

The source is parsed by the Jinja parser (`jinja-syntax`), then every op list (body, macro bodies, `:if` branches, `:for` body and `:else`, `:let`, `:block`, caller bodies, `:capture`) is rebuilt by reading its `:text` ops as HTML:

| Source | IR |
|--------|----|
| `<tag a="v" b='w' c=x d>` … `</tag>` | `(:element "tag" ((:attr "a" "v") (:attr "b" "w") (:attr "c" "x") (:attr "d" "")) …)`; names lowercased except SVG camelCase (html-protocol's canonical names); end tags match case-insensitively |
| `a="x{{ E }}y"` (quoted values only) | `(:attr "a" ((:text "x") (:value E' :as :attr) (:text "y")))` |
| `{{ E }}` in content | `(:value E' :as :text)`: Jinja's `(:value (:filter "string" E'))` unwrapped; value strings follow Python's `str()` (the syntax's `template-value-string`), so `safe-html` values reach the emitter |
| `<input{% if c %} checked{% else %} a="b"{% endif %}>` | `(:element "input" ((:if C ((:attr "checked" "")) ((:attr "a" "b")))))`: an `if` between attributes holding only whole attributes |
| `<br>` `<img …/>` | void elements take no end tag |
| `<path d="M0"/>` | `/>` closes any element at once (SVG) |
| `<!DOCTYPE …>`, `<!-- … -->`, `<![CDATA[…]]>`, a `<` not followed by a letter, `/` or `!` | literal `:text` |
| `<script>`, `<style>` | content up to the end tag is one `:text` |
| `{% macro %}`, `{{ m() }}` | macro bodies lowered the same way; `(:call …)` unchanged |

- Literal text stays as written (`&amp;` included). Literal attribute text has its character references decoded (`&amp; &lt; &gt; &quot; &apos; &nbsp;`, `&#N;`, `&#xH;`) because the emitter escapes attribute values again; any other named reference there is a syntax error.
- No empty `:text`. Every `:element` carries `(:at line column)` of its `<`.
- Header `:syntax :jinja-html`. The IR passes the `:untrusted` profile.

**Syntax errors** (`template-syntax-error` at parse, so at compile time, with name, line, column):
- An element opened inside a control block (or macro, call or set body) that does not close inside it, or an end tag that closes an element opened outside it: the error names the open tag (`<p>`) and carries the line and column of its `<`.
- An end tag that does not match the innermost open element (names the open one and its line); an element still open at the end (same); an end tag with nothing open; an end tag of a void element.
- `{{ }}` inside a tag but outside a quoted attribute value, or in an unquoted value; a block tag inside an attribute value; a block tag other than `if` / `elif` / `else` between attributes, or an `if` there holding anything but whole attributes.
- `{{ }}` or a block tag inside `<script>`, `<style>` or a comment (no JS or CSS escaping; put data in a `data-` attribute).
- An unterminated tag or attribute value.

**Open question 3, decided (2026-12-12).** `:jinja-html` accepts void elements without an end tag and `/>` on any element. It does **not** infer optional end tags: `<li>a<li>b</ul>` is a syntax error. Inference across control blocks would make the block rule ambiguous, and explicit closing keeps the IR the same for every emitter.

### HTML filters (`make-jinja-html-environment`)

| Filter | Result |
|--------|--------|
| `safe` | `safe-html` of the value's string (text-only); a `safe-html` value unchanged |
| `escape`, `e` | 0.5.0: `html:escape-markup` (markupsafe's escape: `&#34;` / `&#39;` too; `safe-markup`, safe in text and attributes) of the value's string; a value safe for `:text` unchanged (a text-only value stays text-only) |
| `tojson` | Jinja's (HTML-safe JSON) as `safe-html` (text-only: its output has raw `"`) |
| `safe_url` (0.2.0) | html-protocol `safe-url` of the value's string: a URL trusted as is |

All marked safe for `:untrusted`. Other filters are Jinja's; 0.3.0: `string` keeps `safe-html` (Jinja's `soft_str` keeps `Markup`).

`+` and `~` with `safe-html` (0.3.0) follow Jinja's `Markup`: `template-add` / `template-concat` methods (§ Backend hooks), so any front end gets them. With `safe-html` on either side the other side is escaped and the result is `safe-html` (0.5.0: `html:markup-concat`, contexts intersect, § Safe values by context (0.5.0)); `+` takes a string or `safe-html` on the other side (`safe-html + 1` is a `template-render-error`, as in Jinja). Checked against Jinja 3.1.6 with autoescape (92 of 92 renders). The 0.2.0 `html_concat` lowering is gone; the filter stays for IR that names it.

Positions (0.3.0): text Jinja merges across a comment, a raw block or whitespace control takes its line and column from template-backend-jinja's `text-segments`, so errors and `:element` positions after the merge point are right.

### URL attributes (0.2.0)

As Go html/template: a URL attribute value whose scheme a value part can decide is checked. 0.3.0: the markup and nodes emitters do it in `emitter-attribute-value` (§ Backend hooks), for every front end (`:jinja-html`, Lisp syntax, hand-written IR such as `(:attr "href" (:var "u"))`); they call the rendering environment's `html_url` filter, `(:filter "html_url" (:list PART...) KINDS ATTRIBUTE ELEMENT)` (KINDS: `l` literal / `d` value per part), so `:url-policy` applies. The lowering no longer writes the filter (a value is checked once). The filter joins the parts and checks each URL as a browser reads it (character references decoded, leading/trailing C0 and spaces stripped, tab/LF/CR removed, `ALPHA *(ALPHA/DIGIT/+/-/.) ":"`, any case).

- URL attributes: `action archive background cite classid codebase data formaction href icon longdesc manifest ping poster profile src srcset imagesrcset usemap`, after dropping `data-` and a namespace prefix (`xlink:href`), `xmlns:*`, and any name containing `src` / `uri` / `url`. `srcset` / `imagesrcset`: each candidate's URL; `ping` / `archive`: each space-separated URL.
- Not checked: the template's literal URLs, and values after literal text that settles the scheme (a colon, or a character no scheme has: `/u/{{ id }}`, `#{{ a }}`).
- Allowed: no scheme (relative), or a scheme the URL policy permits. Refused: `+unsafe-url+` (`"#unsafe-url"`).
- Policy (policy-protocol): request action `"url"`, resource the scheme (lower case), context `(attribute NAME)` `(element NAME)`; only `:permit` allows. `(make-url-policy :schemes '("http" "https" "mailto"))` is the default `*url-policy*` (read at render time); `(make-jinja-html-environment :url-policy P)` registers the environment's own `html_url`.
- Trusted: an html-protocol `safe-url` value (0.3.0) in every value part. `safe-html` is not trusted (captures and macro output are `safe-html`).
- A refusal signals `unsafe-url` (a `condition`, not an error; readers `unsafe-url-url` / `-scheme` / `-attribute` / `-element` / `-decision`) with `use-value`. `url-decision` gives `(values allowed-p scheme decision)`; `check-url`, `check-url-attribute`, `url-scheme`, `url-attribute-kind`, `url-filter` for other front ends.
- 0.2.0 checked `:jinja-html` only (the lowering wrote `html_url`); 0.3.0 checks in the emitters (template-backend-html#9).

### Attributes (0.2.0)

- Duplicate attribute names: the first wins in the markup and nodes emitters (HTML parsers keep the first); names compared after canonicalisation (XML: as given).
- `{{ m() }}` inside a quoted value: `(:value (:call-expr "m" ARGS) :as :attr)`, the macro's output escaped once as attribute text.

### Safe values by context (0.5.0)

template-backend-html#13, on html-protocol 0.6.0 (`html-protocol.md` § Safe values by context (0.6.0): `safe-in-context-p`, `safe-markup`, `safe-attribute`, `safe-value-string`, `escape-markup`, `markup-concat`). A safe value is written as is only at a position it is safe for; producers that escape quotes tag their result as safe in attributes too, so `title="{{ x|e }}"` and `title="{{ _('…', n=x) }}"` match Jinja 3.1.6. Normative tests: `tests/context-test.lisp`, the Jinja 3.1.6 attribute corpus `tests/fixtures/jinja-attr.sexp` (generator `gen-jinja-attr.py`: 37 rows, 10 of them intended divergences that carry our output, the reason and Jinja's output), and the changed rows of `i18n-test.lisp` and `url-test.lisp`.

**Emitters** (markup, XML markup, nodes). Position → context: `:text` and `:raw` → `:text`; `:attr` and every value part of an attribute → `:attribute`.

| Where | Safe for the context (`html:safe-in-context-p`) | Otherwise |
|-------|-----------------------------------------------|-----------|
| `(:value V)` at `:text` / `:raw` | `(safe-value-string V)` as is | its string through `escape-text` |
| `(:value V :as :attr)` | as is | its string through `escape-attribute` |
| `(:attr NAME EXPR)` | as is | its string (`template-string`) through `escape-attribute` |
| `(:attr NAME (PART…))` | see below | |

A safe value's string is always `html:safe-value-string`, never its printed form. The decision is the GF's answer only: no class tests (a `safe-markup` subclass whose method says `nil` for `:text` is escaped in text).

**Dynamic attributes** (`emitter-attribute-value` PARTS). Literal `(:text . S)` parts are escaped (`escape-attribute`, as before); a value part safe for `:attribute` is written as is; any other value part's string is escaped. The markup emitters write the result; the nodes emitter puts a value in the alist that html-protocol 0.6.0 `serialize`s to the same markup (e.g. an `html:safe-attribute` of the joined, escaped parts when some part is attribute-safe; the plain string as before when none is). The URL attribute check (§ URL attributes) runs first and is unchanged: only `safe-url` skips it; a `safe-markup` or `safe-attribute` value is checked like any other (`javascript:` → `#unsafe-url`).

**Producers.**

| Producer | Result | In an attribute |
|----------|--------|-----------------|
| `escape`, `e` | `html:escape-markup`: `safe-markup` (Jinja-exact, `&#34;` `&#39;`, also in text output); a value safe for `:text` unchanged | as is (a text-only input stays text-only) |
| `+`, `~` with a safe value (`template-add` / `template-concat`) | `html:markup-concat`: a string side (or a value's string) escaped by markupsafe rules; contexts intersect (`safe-markup` with `safe-markup` or strings → `safe-markup`; any text-only part → text-only `safe-html`) | as is only when `safe-markup` |
| `_`, `gettext`, `ngettext`, `pgettext`, `npgettext`, `{% trans %}` under `:jinja-html` | variables escaped by markupsafe rules (as Jinja), translation text as written; `safe-markup` | as is |
| … when the translation text has a raw `"` (0.7.2, #17) | a `safe-html` (written as is in text) | as is, each `"` as `&quot;`: the variables are not escaped twice |
| … when a variable is text-only (a hand-built `safe-html`, the `safe` filter's output, a capture) | text-only `safe-html` (written as is in text) | escaped |
| `safe`, `tojson`, captures (`{% set %}` blocks, macro output, call results), a hand-built `html:safe-html` from data | text-only `safe-html` | escaped |

**Extension.** A user subclass of `html:safe-html` (or `safe-attribute`) with a method `(html:safe-in-context-p v (eql :attribute))` → true is written as is in attribute values by both emitters; a method narrowing a context makes the emitters escape there.

**Locked decisions.**

1. Both emitters (markup and nodes, HTML and XML) decide only through `html:safe-in-context-p`: a value at `:text` / `:raw` is written as is when safe for `:text`; a value at `:attr` (and value parts of a dynamic attribute) when safe for `:attribute`; otherwise escaped as before from its string (`safe-value-string` for safe values). No class tests for the as-is decision.
2. Dynamic attributes: literal text parts escaped, attribute-safe value parts as is, other value parts escaped; the nodes emitter's attribute value serializes (html-protocol 0.6.0) to the markup emitter's output. The URL check runs first, unchanged: only `safe-url` skips it.
3. `escape` / `e` return `html:escape-markup` (Jinja-exact, so text output changes to `&#34;` / `&#39;` too). The i18n globals and `{% trans %}` escape variables by markupsafe rules and give `safe-markup`, except with a text-only variable: text-only `safe-html`, a documented fail-safe divergence. A raw `"` in the translation is written as `&quot;` in an attribute (0.7.2, #17), where Jinja breaks the attribute. `+` / `~` with safe values use `html:markup-concat`.
4. Text-only (escaped in attributes; documented, fail-safe divergence from Jinja): `|safe`, `|tojson`, captures (`{% set %}` blocks, macro output, call results), any hand-built `html:safe-html`. Plain strings in attributes keep html-protocol's `escape-attribute` (`&quot;`; decodes to the same value as markupsafe's `&#34;`).
5. A user `safe-html` subclass with a `safe-in-context-p` method for `:attribute` is written as is in an attribute by both emitters.
6. Depends on html-protocol 0.6.0; template-backend-html 0.5.0 (minor). No new template-protocol hook: the emitters' existing methods (`emit-value`, `begin-element`, `emitter-attribute-value`, `emitter-capture-emitter` / `-result`) and the environment's globals suffice.

## Roles and registration

The protocol has two roles. A `template-backend-<name>` system may provide a parser, an emitter, or both. Loading the system registers what it provides.

| Role | Contract | Registered with | Looked up by |
|------|----------|-----------------|--------------|
| **Parser** | `(parse-template syntax source &key name)` → IR with positions | `(register-syntax :jinja 'jinja-syntax &key extensions)` | `:syntax` keyword or file extension |
| **Emitter** | An `emitter` subclass with methods on the four emit GFs | `(register-emitter :html-nodes 'html-node-emitter)` | `:emitter` keyword or an instance |

---

## The emitter protocol

Emitters receive events, like SAX:

```lisp
(defclass emitter () ())

(begin-element emitter tag attrs)        ; attrs: alist of (name . string), values already computed
(end-element   emitter tag)
(emit-text     emitter string)           ; literal template text
(emit-value    emitter value position)   ; position: :text, :attr or :raw
(emitter-result emitter)                 ; what render-template returns
```

**Stream emitters** write as events arrive. The **text** emitter treats every position the same. The **markup** emitter escapes by position: `:text` through html-protocol's `escape-text`, `:attr` through `escape-attribute`, `:raw` only for values safe in text; a value is written as is only where `html:safe-in-context-p` says it is safe (template-backend-html 0.5.0). It never builds markup by joining strings. The **binary** emitter writes octets through a declared encoding.

**Value strings** (0.4.0). The output of `(:value …)` goes through the generic `(template-value-string syntax value)`, called with the rendering template's syntax object (its header `:syntax` through `find-syntax`; `nil` for IR without one). The default method is `template-string`. A front end specialises it on its syntax class, e.g. `(defmethod template-value-string ((s mustache-syntax) (v (eql t))) "true")`. Included templates and `:render-source` use their own syntax; block overrides the syntax of the template that wrote them. The text emitter writes through it (`template-write-string`); emitters that stringify values themselves call `template-write-string` or `template-value-string`.

**Builder emitters** keep a stack of open elements and build objects: html-protocol nodes, canvas components, sexp data or Lisp forms.

Builders need element events. Text-only IR given to a builder is refused before compiling with `template-unsupported-emitter`, whose message points at the HTML-aware mode (`:jinja-html`).

---

## One code generator, two entry points

`(generate-code ir emitter-class)` returns a form `(lambda (ctx emitter) …)`. When the emitter class is known at compile time, the generator asks it for the code of each event, so emit calls become direct calls or inline code. When it is not known, the generated code calls the GFs and works with any emitter.

**(a) `deftemplate`.** Trusted Lisp-syntax templates. The macro builds and validates the IR and expands into the generated lambda at compile time, so it runs as fast as spinneret or cl-who.

```lisp
(deftemplate people-list (:emitter :html-markup)
  (:element :ul ()
    (:for ("p" (:var "people"))
      ((:element :li ((:attr :data-id (:get (:var "p") "id")))
         (:value (:get (:var "p") "name")))))))
```

**(b) Run time.** Parser → IR → validator → `(compile nil (generate-code ir emitter-class))`, cached.

### Example: one template, two emitters

```jinja
<ul>{% for x in xs %}<li>{{x}}</li>{% endfor %}</ul>
```

Plain Jinja gives text-only IR:

```lisp
((:text "<ul>")
 (:for ("x" (:var "xs"))
   ((:text "<li>") (:value (:var "x")) (:text "</li>")))
 (:text "</ul>"))
```

Generated for the text emitter:

```lisp
(lambda (ctx emitter)
  (let ((out (text-emitter-stream emitter)))
    (write-string "<ul>" out)
    (template-iterate (template-lookup ctx "xs")
      (lambda (x loop)
        (declare (ignore loop))
        (write-string "<li>" out)
        (template-write-string x out)          ; no escaping: plain text
        (write-string "</li>" out)))
    (write-string "</ul>" out)))
```

The HTML-aware mode (`:jinja-html`) parses the same source into structural IR:

```lisp
((:element "ul" ()
   (:for ("x" (:var "xs"))
     ((:element "li" () (:value (:var "x") :as :text))))))
```

Generated for the html-node emitter:

```lisp
(lambda (ctx emitter)
  (html-node-begin emitter :ul '())
  (template-iterate (template-lookup ctx "xs")
    (lambda (x loop)
      (declare (ignore loop))
      (html-node-begin emitter :li '())
      (html-node-text emitter (template-string x))   ; a text node; html-protocol escapes it on output
      (html-node-end emitter :li)))
  (html-node-end emitter :ul))
```

The markup emitter takes the same structural IR and writes `x` through `html-protocol:escape-text`.

### Why an IR, when macros alone could do `deftemplate`

- **Run-time templates.** GGUF chat templates, files and user-edited templates arrive while the program runs.
- **Checking untrusted templates before compiling.** Closed op set, whitelists, limits.
- **One template, several emitters.** The same IR goes to markup, nodes or canvas.
- **Analysis.** Variables used, strings to translate, blocks to render as htmx partials.
- **Data.** IR can be cached, stored and shipped.
- **ECL.** There the IR is interpreted, because `compile` runs a C compiler.

---

## Safety

**Trust profiles are policy-protocol policies.** The validator asks the policy once per op, filter, test, method and global at compile time, so rendering costs nothing extra. `:untrusted` (model files, user templates) allows the IR ops and registry entries marked `:safe`. `:trusted` (`deftemplate`, templates shipped in a system) allows everything, `(:lisp …)` included.

1. Front ends only build IR. They never call `read` or intern symbols.
2. The validator accepts only known ops the profile allows. Anything else signals `template-forbidden-error` with the source position.
3. Template values enter generated code only as quoted strings and numbers. Names resolve through registries at compile time, so template text never becomes a function name or a form.
4. Attribute and method access go through `template-get` / `template-method`. Under `:untrusted` they see data objects only (hash tables, sequences, strings, numbers, safe values, classes that opt in).
5. Limits are counters in the generated code: loop iterations, recursion, include depth, output size. Crossing one signals `template-limit-exceeded`.

**Compile or interpret.** SBCL and CCL compile. ECL interprets the IR with the same runtime functions and limits. `*template-compile-mode*`: `:compile`, `:interpret`, `:auto` (default). Both modes must give the same output on every suite.

---

## API sketch

```lisp
;; environment and loaders
(make-template-environment &key loader syntax profile emitter undefined
                                filters tests methods globals cache limits)
(make-string-loader alist) (make-directory-loader paths) (make-system-loader system dir)

;; roles
(register-syntax keyword parser &key extensions)   (find-syntax keyword)
(register-emitter keyword class)                   (find-emitter keyword-or-instance)
(parse-template syntax source &key name) → IR

;; IR and code
(validate-template ir &key profile) → ir           ; signals template-forbidden-error
(generate-code ir emitter-class) → (lambda (ctx emitter) …)
(template-variables ir) (template-blocks ir) (template-strings ir)   ; analysis

;; compile and render
(compile-template source &key env syntax emitter name) → template   ; text or IR
(render-template template context &key emitter stream block env) → result
(render-string syntax source context &key emitter env) → string
(deftemplate name (&key emitter params) . body)

;; registries shared by all front ends
(define-template-filter name lambda-list &key safe . body)
(define-template-test …) (define-template-method type name …) (define-template-global …)
```

**Context data model.** json-protocol's model is canonical. Hash tables are mappings (keyword keys match by downcased name; 0.12.0: `template-items` yields them as that name, so a loop sees strings). Vectors and lists are sequences. `:null`, `nil`, `t` are null, false and true. Plists and alists count as mappings only when wrapped (`(template-dict plist)`), because `is mapping` and `tojson` must know. CLOS objects take part through methods on the data-model generic functions (0.2.3): `template-get` (access), `template-string` (output), `template-items` (what a loop walks), `template-length`, `template-truthy-p`, `template-contains-p` (`in`), `template-equal` (`==`) and `template-compare` (ordering). The default methods give the rules above; a backend value such as a Jinja tuple acts as a sequence or mapping by defining them for its class.

**Safe values.** `safe-html` and exported `escape-text` / `escape-attribute` live in html-protocol 0.2.0, shared with canvas-protocol.

**Undefined.** `:lenient` (renders empty; access into it stays undefined), `:shallow` (0.2.0, Jinja's default `Undefined`: renders empty, but `missing.attr` signals `template-undefined-error`; used for chat templates), `:chainable` or `:strict` (signals `template-undefined-error`).

**Includes and inheritance** go through the loader, so an `:untrusted` template reaches only what the loader offers. **Cache** key: loader, name, syntax, profile, emitter class, source hash.

## Conditions and restarts

| Condition | When | Restarts |
|-----------|------|----------|
| `template-error` | Base: name, line, column | |
| `template-syntax-error` | Front end cannot parse; unbalanced element in `:jinja-html` | |
| `template-forbidden-error` | Profile refuses an op, filter, method or global | `use-value` (replacement IR) |
| `template-unsupported-emitter` | Text-only IR to a builder emitter; an emitter lacks an event | `use-value` (another emitter) |
| `template-backend-missing` | No parser or emitter registered under that name | `use-value` |
| `template-undefined-error` | Strict mode, missing name; strict or shallow mode, access into an undefined value | `use-value`, `continue` |
| `template-render-error` | Run-time type error, bad filter argument, `:raise` | `use-value`, `continue` |
| `template-limit-exceeded` | Loop, recursion, include or output limit | `continue` (raise the limit once) |
| `template-not-found` | Loader has no such name | `use-value` (source) |

---

## Backends

Each backend is its own repo and may provide a parser, an emitter, or both.

| Backend | Parser | Emitter | Milestone | Notes |
|---------|:------:|:-------:|-----------|-------|
| template-protocol (core) | Lisp sexp (`deftemplate`) | text; later sexp data, Lisp forms | T0 | No third-party deps |
| `template-backend-jinja` | Jinja (plain text) | none | T1 | Jinja 3.1 statements, filters, tests; `:hf-chat` preset; json-protocol for `tojson` |
| `template-backend-html` | `:jinja-html` (HTML-aware Jinja) | markup (HTML/XML), html-protocol nodes | T2 (done, 0.3.0) | Depends on html-protocol 0.2.0 and template-backend-jinja |
| `template-backend-mustache` | Mustache | none | T3 (done, 0.1.0) | mustache/spec v1.4.3 incl. optional modules; lambdas = Lisp functions in the data; partials via the environment loader. Text emitter from core; markup emitter from the html backend |
| `template-backend-canvas` | none | canvas components | T4 | Depends on canvas-protocol; `template-component`; obeys canvas's CSP refusals |
| `template-backend-handlebars` | Handlebars | none | Later | Reuses the Mustache tokenizer; helpers as registered filters |
| `template-backend-liquid` | Liquid | none | Later | For user-edited templates |
| `template-backend-django` | Django | none | Later | Our own parser to the IR. Djula is not imported |
| `template-backend-binary` | none | typed octet stream | On demand | On binary-protocol |

Not used: TEN (cannot be sandboxed; `deftemplate` covers it) and cl-mustache.

---

## Jinja for chat templates

Hugging Face transformers runs chat templates in `ImmutableSandboxedEnvironment(trim_blocks=True, lstrip_blocks=True)` with `loopcontrols`, globals `raise_exception` and `strftime_now`, and its own `tojson` (`ensure_ascii=False`, keys unsorted). The `:hf-chat` preset copies this. Context: `messages`, `tools`, `add_generation_prompt`, `bos_token`, `eos_token`, plus model extras (`enable_thinking`, …). Tests fix the clock behind `strftime_now`.

**Survey (2026-12-02):** 24 templates from 23 instruct models (Qwen, Llama, Gemma, Mistral, Phi, DeepSeek, SmolLM, Granite, gpt-oss, OLMo, Hermes, GLM, Kimi, Falcon). All use `for`, `if`, subscripts and comparisons. Most use `set`, whitespace control, `tojson`, `is defined`, `loop.first` / `last`. About a third use slicing, `namespace()` and macros. A few use `raise_exception`, `strftime_now`, string methods and transformers' `{% generation %}` tag (a plain scope). None uses inheritance, includes or loop controls.

**Inheritance and include (template-backend-jinja 0.3.0).** `{% extends "p" %}` lowers to the child's top-level `set`s and then `(:include "p" :blocks …)`, so text before the tag and child sets behave as in Jinja. `block` → `:block`, `super()` → `(:call-super)`, `include` → `:include` (`:ignore-missing`, a list = first found). Computed `extends` and `import` came with template-protocol 0.5.0 (#20). template-backend-jinja 0.5.0 uses the 0.6.0 lowerings of "Blocks, includes and modules for Jinja" (#21–#24): `:scoped nil` blocks, `self.b()` → `(:block-ref "b")`, `:inherit-blocks nil`, `:with-context nil`, includer macros through `:let`. Since 0.6.0 (template-protocol 0.7.0) `super()` is always `(:call-super)` and the core signals the missing parent; unknown calls are `(:call-name …)`, so an included template reaches the includer's macros; see "Name lookup for Jinja (0.7.0)".

Exact output needs Python's value rules: `True`/`False`/`None`, float `repr`, negative-step slices, `json.dumps` spacing and key order. They live in the Jinja runtime functions. Edge-case references (not dependencies): llama.cpp's `common/jinja` and google/minja, both MIT.

---

## Integration

| Consumer | Hook |
|----------|------|
| canvas-protocol | Canvas emitter; `template-component` (a canvas component whose `render` runs a template) |
| rpc-backend-htmx / http-server | `(render-response template context &key status headers)`; htmx partials render one block |
| llm-backend-llama-cpp | `:chat-template :gguf` → `model-chat-template` → Jinja `:hf-chat`, `:untrusted`, text emitter. Cached per model; a parse failure falls back to `:auto` with a warning |
| mcp-protocol | Prompts as templates; the sexp data emitter builds the messages |

---

## Conformance and tests

Rove via `cl-repo test`. Expected outputs are frozen files, noting the tool versions that made them.

| Suite | Source | License | For |
|-------|--------|---------|-----|
| Mustache spec, optional modules included | [mustache/spec](https://github.com/mustache/spec) | MIT | mustache |
| Jinja corpus | Own cases per filter, test, statement; expected output made once with Jinja 3.1 (`uv run --with jinja2`) | own (Jinja is BSD-3-Clause, used as a tool) | jinja |
| HF chat-template corpus | Surveyed templates rendered by `transformers.apply_chat_template` over fixed conversations (system, multi-turn, tools, thinking, generation prompt) | permissive ones only | jinja |
| Gated chat templates | Llama, Gemma: fetched during the test run, compared to frozen output, skipped when unavailable, never committed | per model | jinja |
| Emitter matrix | Every case compiled and interpreted; structural cases through markup, nodes and sexp data emitters | own | protocol |
| Sandbox suite | `__class__` probes, huge loops, deep recursion, giant output, `(:lisp …)` under `:untrusted`, unbalanced `:jinja-html` | own | protocol |

---

## Milestones

| Slice | Content | Done when |
|-------|---------|-----------|
| **T0** (done, 0.1.0) | `template-protocol` repo: IR spec and validator; emitter GFs and the text emitter; Lisp front end and `deftemplate`; code generator and interpreter; conditions; `:untrusted` sandbox profile | Rove contract and sandbox suite green |
| **IR 0.2** (done, 0.2.0) | template-protocol 0.2.0: scoped `:set` with lexical frames, namespaces and `:set-attr`, `:capture`, `:call-expr`, caller parameters, recursive loops, `:shallow` undefined, `template-variable` for `(:lisp …)` (decided 2026-12-03, before T1 lands) | Sealed contract egao1980/template-protocol#4 green |
| **T1** (done, 0.1.0) | `template-backend-jinja`: parser with positions, chat-template subset first, `:hf-chat` preset with Python value rules and `tojson`; then the rest of Jinja | HF chat-template corpus exact, compiled and interpreted; then the Jinja corpus |
| **T2** (done, 0.1.0) | `template-backend-html`: markup and nodes emitters, `:jinja-html` mode; `safe-html` and escape functions in html-protocol | Example above green through all three emitters |
| **T3** (done, 0.1.0) | `template-backend-mustache` | mustache/spec green, optional modules too (v1.4.3, compiled and interpreted, trusted and untrusted) |
| **T4** | `template-backend-canvas`; rpc-backend-htmx / http-server integration; llm-backend-llama-cpp `:chat-template :gguf` | One canvas demo, one htmx demo, a live cl-stack-demos run against a GGUF |
| Later | Handlebars, Liquid, Django backends; sexp data and Lisp forms emitters; binary | Their suites |

Each slice runs through team-solve with its Rove contract as the spec.

---

## Open questions

1. ~~How `ns.x = …` (Jinja `namespace`) lowers.~~ Settled 2026-12-03: `(:set-attr target "attr" expr)` on a first-class namespace value (IR 0.2.0).
2. How much of Python's string-method surface goes into the `:untrusted` method whitelist beyond what the survey shows.
3. ~~Whether `:jinja-html` should accept void elements and optional end tags.~~ Settled 2026-12-12: void elements and `/>` yes, optional end tags no (see template-backend-html (T2)).
4. Default limit values for the `:untrusted` profile (iterations, recursion, output size).
