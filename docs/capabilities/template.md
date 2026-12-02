# template-protocol: templates compiled to Lisp, rendered by output backends

**Status:** **draft brief**. Nothing built. Items marked **Proposed — needs decision** wait for the user.
**Repos (planned):** `egao1980/template-protocol` (package `template-protocol`, nickname `stack-template`) · backends `egao1980/template-backend-<name>`: wave 1 `jinja`, `html`, `mustache`; then `canvas` and others (§ Backends).
**Builds on:** [html-protocol](html-protocol.md) · [json-protocol](json-protocol.md) · [canvas-protocol](canvas.md) · policy-protocol ([logic.md](logic.md)) · [conditions.md](conditions.md).
**Consumers:** [llm](llm.md) (`llm-backend-llama-cpp`, GGUF chat templates, [llama-cpp#16](https://github.com/egao1980/llama-cpp/issues/16)) · rpc-backend-htmx / [http-server](http-server.md) · [mcp](mcp.md) prompts · apps.
**Gap page:** python-to-cl `jinja2.org`: cl-stack has no template engine. Djula, TEN, cl-mustache and Clip exist; none is in cl-repo.

Every template, whatever its syntax, compiles to Common Lisp. A **syntax front end** parses template text into a small sexp **IR**. The **compiler** turns the IR into a Lisp function. What that function produces is decided by the **output backend**: the set of emit operations the compiled code calls. One backend writes text, another builds html-protocol nodes, another writes octets, another calls functions that build canvas components, sexp data or Lisp forms. Parsing and output are two independent **roles**: any syntax works with any output backend. A backend system (`template-backend-<name>`) provides a parser, an output backend, or both.

```text
 syntax front ends            core                         output backends (emit operations)
 Jinja ────┐                                           ┌─ text     string / character stream
 Mustache ─┤                                           ├─ html     html-protocol nodes, or escaped markup
 Django ───┼─► IR (sexp) ─► check (trust profile) ─► compile ─┼─ binary   octet stream (formats, frames)
 Lisp sexp ┘                                           └─ calls    backend functions: canvas, ui, data, forms
```

---

## Scope

- The IR, its checker, compiler and runtime; the output-backend protocol; the front-end protocol; loaders, cache, sandbox limits, conditions and restarts.
- A Lisp-native syntax (the IR written from Lisp, quasiquote-like).
- Jinja exact enough to render Hugging Face / GGUF chat templates byte for byte.
- HTML that escapes by structure: text values become html-protocol text nodes, and html-protocol escapes them on output.

## Non-goals

- Running Python, JS or Ruby template engines, at render time or test time.
- Interpreting CSS or JS inside templates (opaque text, as in html-protocol).
- i18n tags in wave 1 (later, on i18n-protocol). Async rendering.

---

## Roles and registration

The protocol defines two roles and one registry for each. A backend implements one role or both.

| Role | Contract | Registered with | Looked up by |
|------|----------|-----------------|--------------|
| **Parser** (syntax front end) | `(parse-template syntax source &key name)` → IR, with source positions | `(register-syntax :jinja 'jinja-syntax &key extensions)` at load time | `:syntax` keyword, or a file extension map (`.j2` `.jinja` → `:jinja`, `.mustache` → `:mustache`) |
| **Output** (emitter) | An `output-backend` subclass with methods on the emit GFs below | `(register-output :html 'html-output)` at load time | `:output` keyword or an instance |

Loading a backend system registers what it provides, as with other cl-stack protocols. Asking for a syntax or output nobody registered signals `template-backend-missing` with restart `use-value`.

## The output-backend protocol (the center)

**Proposed — needs decision:** an output backend is a CLOS class with one emit GF per IR output operation. The compiler resolves the backend at compile time and asks it for the code of each operation, so generated code calls concrete functions directly. Runtime GF dispatch is the fallback when the backend is only known at render time.

```lisp
(defclass output-backend () ())   ; subclasses: text-output html-output binary-output call-output …

;; render-time operations: what compiled code calls
(emit-text     backend sink string)           ; literal template text
(emit-value    backend sink value)            ; {{ x }}: escaping or conversion is the backend's
(emit-safe     backend sink value)            ; trusted markup / pre-built value
(open-element  backend sink tag attributes)   ; structural ops; text backends print tags
(close-element backend sink tag)
(emit-octets   backend sink octets)           ; binary backends; others signal
(emit-call     backend sink name arguments)   ; (:emit name …) ops for call backends
(begin-output  backend sink) (end-output backend sink) → result

;; compile-time hook: return a form, so the generated code needs no dispatch
(compile-emit backend op sink-form &rest argument-forms) → form
;; default method: `(,op-function ',backend ,sink-form ,@argument-forms)`
```

| Backend | Sink | `emit-value` does | Result |
|---------|------|-------------------|--------|
| `text-output` (`:context :text`) | character stream | `princ`-like, Jinja rules for Python-style values | string or nothing (stream) |
| `text-output` (`:context :html` / `:xml`) | character stream | escapes with html-protocol's escape functions; safe values pass | string |
| `html-output` | node builder | adds an `html-text` node (escaped later by html-protocol) | html-protocol nodes |
| `binary-output` | octet stream | encodes through a declared encoding (UTF-8 text, or typed ops `u8` `u32be` `varint` …) | octets |
| `call-output` | caller object | calls backend functions per op | whatever they build |

`call-output` is the open end. Its subclasses supply functions for `open-element`, `emit-value` and `emit-call`. Planned ones:

| Call backend | Builds | Home |
|--------------|--------|------|
| `canvas-output` | canvas-protocol components and html nodes, obeying canvas's CSP refusals | `template-backend-canvas` |
| `data-output` | JSON-shaped data (hash tables, vectors) | core |
| `forms-output` | Lisp forms, for code generation and macros that use templates | core |
| `ui-output` | ui-protocol nodes | `template-backend-ui`, if needed |

A text-syntax template (Jinja) has no element ops. Given to `html-output` or `canvas-output`, its text output is parsed with html-protocol at the end. **Proposed — needs decision:** that, or refuse the pairing and require structural templates there.

### One template, two backends

```lisp
(deftemplate people-list (people)
  (:element :ul ()
    (:for (p people)
      (:element :li ((:data-id (:get p "id")))
        (:out (:get p "name"))))))

(render-template 'people-list (list people) :output (make-text-output :context :html))
;; => "<ul><li data-id=\"1\">Ada &amp; Bob</li></ul>"

(render-template 'people-list (list people) :output (make-html-output))
;; => #<HTML-ELEMENT ul>   ; the text "Ada & Bob" sits unescaped in an html-text node
```

What the compiler builds for the `text-output` (`:context :html`) case, after `compile-emit` inlining:

```lisp
(lambda (sink people)
  (write-string "<ul>" sink)
  (template-iterate people
    (lambda (p loop)
      (write-string "<li data-id=\"" sink)
      (html-protocol:escape-attribute (template-get p "id") sink)
      (write-string "\">" sink)
      (html-protocol:escape-text (template-string (template-get p "name")) sink)
      (write-string "</li>" sink)))
  (write-string "</ul>" sink))
```

For `html-output` the same IR compiles to `make-html-element` / `make-html-text` calls. The IR, the checker and the template are the same; only the emit code differs.

---

## The IR

**Proposed — needs decision:** the IR shape. Plain lists with keyword heads, compared with `EQUAL`. Template text is strings. Names from templates stay strings and are never interned.

| Kind | Forms |
|------|-------|
| Template | `(:template (&key params syntax source) . body)` |
| Output | `(:text "literal")` · `(:out expr)` · `(:safe expr)` · `(:element tag attrs . body)` · `(:emit name . args)` (call backends) · `(:octets expr)` (binary) |
| Control | `(:if test then &optional else)` · `(:for (target iter &key filter recursive) body &optional else)` · `(:break)` `(:continue)` · `(:set target expr)` · `(:with bindings . body)` |
| Reuse | `(:macro name params . body)` · `(:call name args)` · `(:block name . body)` · `(:extends expr)` · `(:include expr &key ignore-missing)` |
| Expressions | literals · `(:var "n")` · `(:get obj key)` · `(:slice obj start end step)` · `(:op op a b)` · `(:not x)` `(:and …)` `(:or …)` · `(:cond test a b)` · `(:filter "name" x . args)` · `(:test "name" x . args)` · `(:method obj "name" . args)` · `(:global "name" . args)` · `(:list …)` `(:dict …)` · `(:namespace …)` |
| Escape hatch | `(:lisp form)`: any Lisp. Trusted profile only |

Front ends resolve whitespace control (`-%}`, `trim_blocks`, `lstrip_blocks`) at parse time, so the IR has final text only. Nodes may carry `(:at line column)` for errors. In Lisp syntax (`deftemplate`), a bare symbol is a Lisp variable and a bare string is text; the macro expands to the same IR.

### Chat template example

```jinja
{%- for m in messages -%}
<|im_start|>{{ m.role }}
{{ m.content | trim }}<|im_end|>
{% endfor -%}
{%- if add_generation_prompt %}<|im_start|>assistant
{% endif -%}
```

The Jinja front end produces:

```lisp
(:template (:syntax :jinja)
  (:for ((:var "m") (:var "messages"))
    (:text "<|im_start|>") (:out (:get (:var "m") "role")) (:text #.(string #\Newline))
    (:out (:filter "trim" (:get (:var "m") "content")))
    (:text #.(format nil "<|im_end|>~%")))
  (:if (:var "add_generation_prompt")
    ((:text #.(format nil "<|im_start|>assistant~%")))))
```

It renders with `text-output` (`:context :text`) under the `:untrusted` profile.

---

## Compiler and safety

The compiler walks the checked IR, builds one `lambda` form and calls `compile` on it. `(template-code template)` returns that form for reading and tests. Compiled templates are cached.

**Trust profiles** say which ops, filters, tests, methods and globals a template may use, and its limits. `:untrusted` (chat templates from model files, user templates): the fixed IR ops plus registry entries marked `:safe`; no `(:lisp …)`, no `(:emit …)` names the backend has not declared safe, no host function calls. `:trusted` (templates shipped in a system, `deftemplate`): everything.

How the compiler enforces it:

1. Front ends only build IR. They never call `read`, never intern symbols, never touch `*read-eval*`.
2. The checker accepts only known ops that the profile allows. Anything else signals `template-forbidden-error` at compile time, with the source position.
3. Generated code has a fixed shape. Template values enter it only as quoted strings and numbers. Names resolve through registries at compile time, so template text never becomes a function name or a form.
4. Attribute and method access go through `template-get` / `template-method`. Under `:untrusted` they see data objects only (hash tables, sequences, strings, numbers, safe values, and classes that opt in). No `slot-value` on arbitrary objects, no `funcall` of a found function.
5. Limits are counters in the generated code: loop iterations, recursion depth, include depth, output size. Crossing one signals `template-limit-exceeded`.

**Proposed — needs decision:** profiles as policy-protocol policies (the workspace rule sends allow/deny decisions to the logic family). The compiler asks the policy once per op, filter and method at compile time, so rendering costs nothing extra.

**Proposed — needs decision:** compile or interpret. `compile` costs milliseconds on SBCL; on ECL it runs a C compiler, too slow per template. Plan: compile on SBCL and CCL; ship an IR interpreter with the same runtime and limits for ECL and one-shot renders (`*template-compile-mode*`: `:compile`, `:interpret`, `:auto`). The interpreter calls the emit GFs at run time. Both modes must give identical output on every suite.

---

## API sketch

```lisp
;; environment and loaders
(make-template-environment &key loader syntax profile output undefined
                                filters tests globals cache limits)
(make-string-loader alist) (make-directory-loader paths)        ; no ".." escape
(make-system-loader system subdir) (make-image-loader)

;; roles
(register-syntax keyword parser &key extensions)   (find-syntax keyword)
(register-output keyword class)                    (find-output keyword-or-instance)
(parse-template syntax source &key name) → IR      ; parser role: one method per syntax

;; compile and render
(compile-template source &key env syntax output name) → template   ; text or IR
(get-template env name) → template
(render-template template context &key output stream block env) → result
(render-string syntax source context &key output env) → string
(template-ir template) (template-code template)
(deftemplate name lambda-list . body)                                ; Lisp syntax, trusted

;; registries shared by all front ends
(define-template-filter name lambda-list &key safe . body)
(define-template-test …) (define-template-method type name …) (define-template-global …)

;; values
(template-get object key) (template-truthy x) (template-iterate x fn) (template-string x)
(safe-string string)
```

`compile-template` with `:output` compiles for that backend class. Without it, the template compiles with runtime dispatch and accepts any backend at render time.

**Context data model.** **Proposed — needs decision:** json-protocol's model is canonical. Hash tables (string keys; keyword keys match by downcased name) are mappings. Vectors and lists are sequences. `:null`, `nil`, `t` are null, false and true. Plists and alists are mappings only when wrapped (`(template-dict plist)`), because Jinja's `is mapping`, `.items()` and `tojson` must know. CLOS objects take part through `template-get` methods. Chat-template callers already hold messages and tools in this shape, and `tojson` goes straight to json-protocol.

**Safe strings.** **Proposed — needs decision:** a `safe-html` type in html-protocol, with exported `escape-text` / `escape-attribute`, shared by html-protocol, canvas-protocol and templates so trusted markup is never escaped twice. Today html-protocol keeps escaping internal and has no raw node, so this is an html-protocol minor.

**Undefined.** Environment policy `:lenient` (Jinja default), `:chainable` or `:strict`. Strict mode signals `template-undefined-error` with restarts `use-value` and `continue`. Chat templates run lenient, as Hugging Face does.

**Includes and inheritance** are IR ops, so every syntax that has them shares one implementation. Names go through the loader; an `:untrusted` template can only reach what the loader offers. **Cache** key: loader, name, syntax, profile, output backend class, source hash; directory loaders check write dates.

## Conditions and restarts

| Condition | When | Restarts |
|-----------|------|----------|
| `template-error` | Base: name, line, column | |
| `template-syntax-error` | Front end cannot parse | |
| `template-forbidden-error` | Profile refuses an op, filter, method (compile time) | `use-value` (replacement IR) |
| `template-unsupported-output` | Backend has no method for an op (`emit-octets` on text) | `use-value` |
| `template-undefined-error` | Strict mode, missing name | `use-value`, `continue` |
| `template-render-error` | Runtime type error, bad filter argument, `raise_exception(msg)` | `use-value`, `continue` |
| `template-limit-exceeded` | Loop, recursion, include, output limit | `continue` (raise the limit once) |
| `template-not-found` | Loader has no such name | `use-value` (source) |

---

## Backends

Each backend is its own `egao1980/template-backend-<name>` repo, as the workspace rules require. The table shows which roles each provides.

| Backend | Parser | Output | Plan | Notes |
|---------|:------:|:------:|------|-------|
| template-protocol (core) | Lisp sexp (`deftemplate`), `${…}` interpolation | `text-output` (`:text`), `data-output`, `forms-output` | **Wave 1** | No third-party deps |
| **`template-backend-jinja`** | Jinja | none | **Wave 1** | Jinja 3.1 statements, filters, tests; `:hf-chat` preset; depends on json-protocol for `tojson` |
| **`template-backend-html`** | none | `html-output` (nodes), `text-output` `:html` / `:xml` contexts (escaped markup) | **Wave 1** | Depends on html-protocol; owns `safe-html` use |
| **`template-backend-mustache`** | Mustache | none (uses core `text-output`; HTML escaping from `template-backend-html`) | **Wave 1** | Small; official spec suite (MIT) |
| `template-backend-canvas` | none | `canvas-output` | T4 | Depends on canvas-protocol; `template-component`. **Proposed — needs decision:** own repo, or a system inside canvas-protocol |
| `template-backend-binary` | none | `binary-output` (typed octet ops) | T6 | On binary-protocol |
| `template-backend-handlebars` | Handlebars | Handlebars helpers as call ops | Later | Reuses the Mustache tokenizer |
| `template-backend-django` | Django | none | Later | **Proposed — needs decision:** this own parser (leaning this way: one sandbox, all outputs) or import Djula (MIT, active) through cl-stack-systems as a separate engine outside the IR |
| `template-backend-liquid` | Liquid | none | On demand | Good for user templates; golden-liquid suite |
| `template-backend-ui` | none | `ui-output` | If needed | ui-protocol nodes |
| TEN, cl-mustache | not used | | | TEN's Lisp expressions cannot be sandboxed and `deftemplate` covers its use; cl-mustache (MIT/Expat, last push 2024-09) is larger than a Mustache parser to the IR |

**Proposed — needs decision:** where `html-output` lives. In its own backend (above) the core stays free of html-protocol, so chat-template users load only core + Jinja. The other option puts it in the core, which then depends on html-protocol (small, no deps).

---

## Jinja for chat templates

`llm-backend-llama-cpp` reads the template with llama-cpp's `model-chat-template`. Hugging Face transformers runs chat templates in `ImmutableSandboxedEnvironment(trim_blocks=True, lstrip_blocks=True)` with the `loopcontrols` extension, globals `raise_exception` and `strftime_now`, and its own `tojson` (`ensure_ascii=False`, keys unsorted). The `:hf-chat` preset copies this. Context: `messages`, `tools`, `add_generation_prompt`, `bos_token`, `eos_token`, plus model extras (`enable_thinking`, `reasoning_effort`, …). `strftime_now` reads a clock tests can fix.

**Survey (2026-12-02):** 24 templates from 23 instruct models, parsed with Jinja's own parser: Qwen3-8B, Qwen2.5-7B, Qwen2.5-Coder-7B, QwQ-32B, Llama-3.3-70B and Gemma-3-4B (unsloth mirrors; originals are gated), Mistral-7B-v0.3, Mistral-Nemo, Mistral-Small-3.1, Phi-3.5-mini, Phi-4, Phi-4-mini, DeepSeek-R1-Distill-Qwen-7B, DeepSeek-V3, SmolLM2-1.7B, SmolLM3-3B, Granite-3.3-8B, gpt-oss-20b, OLMo-2-7B, Hermes-3-Llama-3.1-8B (default and `tool_use`), GLM-4.5-Air, Kimi-K2, Falcon3-7B.

| Feature | Templates (of 24) |
|---------|-------------------|
| `for`, `if`, `x['k']`, comparisons | 24 |
| `+` / `==` / `!=` / `in` | 23 / 22 / 14 / 10 |
| `and` / `not` / `or`; `x.k` | 21 / 19 / 13; 21 |
| `{% set %}`; whitespace control | 18; 18 |
| `\|tojson` (`indent=2`/`4`, `ensure_ascii=False`, `separators=`) | 14 |
| `is defined` / `string` / `none` / `iterable` / `mapping` / `false` / `undefined` | 14 / 10 / 9 / 5 / 3 / 1 / 1 |
| `loop.last` / `first` / `index0` / `index` / `length` / `previtem` / `nextitem` | 12 / 10 / 6 / 2 / 1 / 1 / 1 |
| Slicing (incl. `[::-1]`) | 10 |
| `namespace()` with `ns.x = …` | 9 |
| `raise_exception()`; `strftime_now()` | 6; 4 |
| `a if b else c`; unary minus; `%` | 6; 7; 4 |
| `\|length` / `string` / `trim` / `join` / `list` / `items` / `selectattr` / `reject` / `int` / `safe` | 7 / 5 / 4 / 3 / 3 / 2 / 2 / 1 / 1 / 1 |
| `{% macro %}` (recursive in gpt-oss) | 5 |
| `.split` / `.lstrip` / `.rstrip` / `.strip` / `.endswith` / `.startswith` / `.replace`; `.items` / `.get` | 4 / 4 / 3 / 2 / 2 / 1 / 1; 4 / 1 |
| `for … if …`; list/dict literals; `~` | 2; 2; 2 |
| `{% generation %}` (transformers-only tag) | 1 |

Not seen: `extends`, `include`, `block`, `break` / `continue`, `call` and `filter` blocks. The front end has them anyway for web use. T2 adds other `str` methods (`upper`, `lower`, `title`, `format`, `join`, `find`) and `{% generation %}` as a plain scope.

Exact output needs Python's value rules: `True`/`False`/`None`, float `repr`, negative-step slices, `in` on strings, `json.dumps` spacing and key order. They live in the Jinja runtime functions, so a mistake shows in the conformance diff. References for edge cases: llama.cpp's in-tree C++ Jinja engine (`common/jinja`, MIT) and google/minja (MIT, archived 2025-09) with its chat-template tests. Neither is a dependency.

---

## Integration

| Consumer | Hook |
|----------|------|
| html-protocol | `safe-html` + exported escape functions; `html-output` builds its nodes |
| canvas-protocol | `canvas-output` call backend; `template-component` (a canvas component whose `render` runs a template through `canvas-output`); a `canvas:render` method on rendered templates; `(:emit :component …)` puts a canvas component inside a template |
| rpc-backend-htmx / http-server-protocol | `template-protocol/http` system: `(render-response template context &key status headers)`; handlers may return a template result; htmx partials by rendering one block (`:block "rows"`) |
| ui-protocol | Through canvas components, or a later `ui-output` |
| llm-backend-llama-cpp | `:chat-template :gguf` → `model-chat-template` → Jinja `:hf-chat`, `:untrusted`, `text-output` → prompt. Cached per model. A template that fails to parse falls back to `:auto` with a warning. Needs no libllamastack ABI change, so it covers the rendering half of llama-cpp#16 |
| mcp-protocol | Prompts as templates: `get-prompt` arguments are the context, `data-output` builds the messages |
| Code generation | `forms-output`: macros render templates into forms at macroexpansion time |

---

## Conformance and tests

Rove via `cl-repo test`. Expected outputs are frozen files with the script and tool versions that made them. No Python, Node or Ruby at test time.

| Suite | Source | License | For |
|-------|--------|---------|-----|
| Mustache spec (`specs/*.json`, incl. `~lambdas`, `~inheritance`, `~dynamic-names`) | [mustache/spec](https://github.com/mustache/spec) | MIT | mustache |
| Jinja corpus | Own cases per filter, test, statement; expected output made once with Jinja 3.1 (`uv run --with jinja2`) | own MIT (Jinja is BSD-3-Clause, used as a tool) | jinja |
| HF chat-template corpus | The surveyed templates rendered by `transformers.apply_chat_template` over fixed conversations (system, multi-turn, tools, tool calls, thinking, generation prompt on/off) | Per model repo; mostly Apache-2.0 / MIT; Llama and Gemma have their own terms | jinja |
| golden-liquid | [jg-rp/golden-liquid](https://github.com/jg-rp/golden-liquid) | MIT | liquid |
| handlebars.js `spec/` | [handlebars-lang/handlebars.js](https://github.com/handlebars-lang/handlebars.js) | MIT | handlebars |
| Output-backend matrix | Own: each suite case through `text-output` and the interpreter; structural cases through `html-output` and `data-output`, compared after serialization | own | protocol |
| Sandbox suite | Own: `__class__` probes, huge loops, deep recursion, giant output, `(:lisp …)` under `:untrusted` | own | protocol |

**Proposed — needs decision:** Llama and Gemma templates: freeze them in the corpus, or keep only open-license templates frozen and test the rest opt-in from the local Hugging Face cache.

---

## Milestones

| Slice | Content | Done when |
|-------|---------|-----------|
| **T0** | template-protocol: roles and registries, IR, checker, profiles, compiler with `compile-emit`, interpreter, `text-output`, Lisp syntax, loaders, cache, conditions; sealed Rove contract | Contract and sandbox suite green |
| **T0b** | `template-backend-html`: `html-output`, `:html` / `:xml` text contexts; `safe-html` in html-protocol | Two-backend example green |
| **T1** | template-backend-jinja core: parser with positions, statements, filters, tests, inheritance, macros | Jinja corpus exact |
| **T2** | `:hf-chat` preset: Python value rules, `tojson`, string methods, `namespace`, `strftime_now` | HF corpus exact, both modes |
| **T2b** | llm-backend-llama-cpp `:chat-template :gguf` | Live cl-stack-demos run against a GGUF |
| **T3** | template-backend-mustache | mustache/spec green, optional modules too |
| **T4** | `template-backend-canvas` (`canvas-output`, `template-component`); core `data-output`, `forms-output` | One canvas demo, contract tests |
| **T5** | `template-protocol/http`, htmx block partials, MCP prompts | One htmx demo |
| **T6** | `template-backend-binary`; interpolation parser in core | Contract tests |
| **T7** | On demand: Django, Handlebars, Liquid backends | Their suites |

Each slice runs through team-solve with its Rove contract as the spec.

---

## Open questions

1. IR shape; parser and output as two roles, a backend providing either or both.
2. Output backend as emit GFs with a compile-time `compile-emit` hook. Is the op set (`emit-text`, `emit-value`, `emit-safe`, `open-element`, `close-element`, `emit-octets`, `emit-call`) right?
3. Text-syntax templates into structural backends: parse output, or refuse?
4. Trust profiles in policy-protocol?
5. Compile on SBCL/CCL, interpret on ECL?
6. json-protocol's data model as canonical, plists and alists only when wrapped?
7. `safe-html` in html-protocol?
8. Djula: own Django parser later, or an imported engine?
10. `html-output` in its own backend or in the core? `canvas-output` in its own backend or in canvas-protocol?
9. Restrictive-license chat templates: frozen or opt-in?
