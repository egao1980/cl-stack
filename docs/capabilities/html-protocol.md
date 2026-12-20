# html-protocol (P1)

**Current (2026-12-12):** `html-protocol` **0.4.0**, `html-backend-plump` **0.1.3**.  
**Status:** shipped. [`egao1980/html-protocol`](https://github.com/egao1980/html-protocol) is on OCI at **0.1.1** (`stack-html`), with `html-backend-plump` **0.1.1** (plump **2.0.0**).

This protocol parses lenient HTML, serializes it and queries the tree. It does not cover the XML Infoset. That is the job of [`xml-protocol`](xml-protocol.md).

**CSS and JS stay opaque text.** `<style>`, `<script>`, `style=`, `href` and `src` are not interpreted. There is no cascade and no VM.

```lisp
(asdf:load-system "html-backend-plump")
(let* ((doc (stack-html:parse "<div class='x'><p>hi</p></div>"))
       (p (first (stack-html:select doc "div.x p"))))
  (stack-html:element-text p))
```

`select` supports a subset of selectors: `tag`, `#id`, `.class`, descendant and `>`.

`serialize` escapes text and attributes by construction. Comment data is written so it cannot end the comment early (0.1.3): a space between adjacent dashes, before a leading `>` / `->`, after a trailing `-`. `element-text` returns text in document order (0.1.3). The plump backend drops empty text nodes, so `<script src="x.js"></script>` has no children (0.1.3).

**Escaping and safe markup (0.2.0).** `(escape-text s [stream])` escapes `&` `<` `>`; `(escape-attribute s [stream])` escapes `&` `"` `<` (the serializer's rules). With a stream they write there and return `nil`. `(safe-html string)` marks trusted markup: a `safe-html` value is an `html-node`, so it can be an element's child, and `serialize` writes it verbatim; `element-text` skips it. `safe-html-p`, `safe-html-string`. Used by template-backend-html's emitters ([template](template.md)) and meant for canvas-protocol.

**Trusted URLs (0.3.0).** `(safe-url string)` marks a URL as trusted: template-backend-html's URL attribute check (0.2.0) passes it unchanged (still escaped as attribute text). A plain value, not an `html-node`. `safe-url-p`, `safe-url-string`.

**Character references (0.4.0).** `(decode-character-references s &key attribute start end)` decodes by the WHATWG tokenizer rules: the full named table (legacy names without `;` included), decimal and hex, C1 controls remapped. `:attribute t` keeps a legacy name before `=` or an alphanumeric as written. Parse errors are signalled as `html-parse-issue` (a condition, not an error; `html-parse-issue-code` is the spec code as a keyword), so a caller can turn them into its own errors. `(character-reference-at s i)` reads one reference: `(values decoded next)` or `nil`. `(named-character-reference "amp;")` looks up the table. Tested on every `entities.json` entry and the html5lib tokenizer character-reference cases (4626 of 4626). template-backend-html 0.2.1 decodes literal attribute text and URL schemes through it. Since 0.5.0 these functions and `escape-text` / `escape-attribute` are thin wrappers over [encoding-protocol](encoding-protocol.md)'s `:html` family (0.10.0), which holds the table and the corpora; `html-parse-issue` is encoding-protocol's symbol, re-exported.

## Safe values by context (0.6.0)

A safe value says which positions it is safe in. A writer (`serialize`, template-backend-html's emitters) writes a safe value as is only where it is safe; anywhere else it escapes the value's string as it escapes a plain string. Fixes template-backend-html#13: Jinja 3.1.6 writes escaped `Markup` into an attribute value as is, while hand-built markup must stay text-only. Prior art: Go html/template typed strings (`HTML`, `HTMLAttr`, `URL`, `JS`, `CSS`). Normative tests: `tests/context-test.lisp`. Backwards compatible: additions only.

**Contexts** are keywords. The set is open; html-protocol names three:

| Context | Position |
|---------|----------|
| `:text` | element content (text children, not `<script>` / `<style>` raw text) |
| `:attribute` | a double-quoted attribute value |
| `:url` | a URL attribute value: the writer's scheme check may pass it (template-backend-html). Being safe for `:url` alone does not make it safe for `:attribute`: it is still escaped as attribute text |

**The generic function.** `(safe-in-context-p value context)` → generalized boolean: true when VALUE may be written as is at a CONTEXT position. The only extension point. The default method (any value, any context) returns `nil`: plain strings, numbers and every value not declared safe are escaped. Built-in answers (any other context: `nil`):

| Value | `:text` | `:attribute` | `:url` |
|-------|:-------:|:------------:|:------:|
| string, any other object | – | – | – |
| `safe-html` (hand-built markup) | t | – | – |
| `safe-markup` (escaped text, quotes included) | t | t | – |
| `safe-attribute` | – | t | – |
| `safe-url` | – | – | t |

**Classes.** Each holds one string (initarg `:string`), so a subclass is made with `(make-instance 'my-class :string s)`.

- `safe-html` (0.2.0, unchanged): text-only markup, an `html-node`. `safe-html`, `safe-html-p`, `safe-html-string`.
- `safe-markup` (new): a **subclass of `safe-html`**, so `safe-html-p` is true and every text path (children, emitters' `:text` / `:raw`) treats it as `safe-html`. Safe in text and in a double-quoted attribute value. `(safe-markup string)`: a string → a new value holding the string as is (the caller vouches for it, as with `safe-html`); a `safe-markup` value → returned as is (EQ); anything else (a text-only `safe-html`, `safe-url`, `safe-attribute`, a number) → `type-error`. A text-only value is never upgraded. `safe-markup-p`. Its string: `safe-html-string`.
- `safe-attribute` (new): safe in a double-quoted attribute value only. A plain value, not an `html-node` (it never sits in a tree). `(safe-attribute string)`: a string → new value; a `safe-attribute` → as is (EQ); anything else → `type-error`. `safe-attribute-p`, `safe-attribute-string`.
- `safe-url` (0.3.0, unchanged): safe for `:url` only. `safe-url`, `safe-url-p`, `safe-url-string`.

`(safe-value-string value)`: the string of a `safe-html` (subclasses included), `safe-attribute` or `safe-url` value; anything else (a plain string included) → `type-error`. Writers read every safe value through it.

**Escape.** `(escape-markup value)` is markupsafe's `escape`:

- a string → `(safe-markup (encoding-protocol:encode-html string :quotes t))`: `&` `<` `>` `"` `'` as `&amp;` `&lt;` `&gt;` `&#34;` `&#39;`, every other character unchanged. Safe for `:text` and `:attribute`. No private escaper: encoding-protocol 0.11.0 does the work.
- a value for which `(safe-in-context-p value :text)` is true → returned as is (EQ). A `safe-markup` stays `safe-markup`; a text-only `safe-html` stays text-only (markupsafe's `escape(Markup)` returns the markup unchanged).
- anything else (a number, `nil`, `safe-url`, `safe-attribute`) → `type-error`. Stringifying is the caller's job (template-backend-html's `template-string`).

**Joining.** `(markup-concat &rest parts)` joins parts for `Markup + str`, `str + Markup`, `~` and `Markup.join`, keeping the contexts all parts share. Each part is a string, written through `escape-markup`, or a value safe in `:text` or `:attribute` (by the GF), written as `safe-value-string`. The result is tagged with the intersection over `:text` and `:attribute`, each part answering through `safe-in-context-p` (a string counts as safe in both):

| Every part safe in | Result |
|--------------------|--------|
| `:text` and `:attribute` (no parts: this row, `""`) | `safe-markup` |
| `:text` only (some part is text-only) | `safe-html` (exactly that class, not `safe-markup`) |
| `:attribute` only | `safe-attribute` |
| neither (e.g. a text-only `safe-html` with a `safe-attribute`) | `html-encode-error` |

A part that is neither a string nor safe in `:text` or `:attribute` (a number, `nil`, `safe-url`) → `type-error`. Other contexts (`:url`, user contexts) are not carried into the result.

**Serialize.** An element attribute value may be a safe value. When `(safe-in-context-p value :attribute)` is true, `serialize` writes `(safe-value-string value)` as is between the quotes. A `safe-html`, `safe-attribute` or `safe-url` value that is not safe there has its string escaped with `escape-attribute` (never its printed representation). Plain strings and other values: as before. Element children are unchanged: any `safe-html` child (so a `safe-markup` child too) is written verbatim. 0.6.0 consults the GF for attribute values only.

**Extension.** A subclass of `safe-html`, `safe-attribute` or `safe-url` plus a method on `safe-in-context-p` changes what `serialize` (and the template emitters, which ask the same GF) do, and what `markup-concat` returns. A method may add a context (`(eql :css)`) or narrow one (return `nil` for `:attribute` on a `safe-markup` subclass).

```lisp
(stack-html:escape-markup "<a href=\"x\">")          ; safe-markup "&lt;a href=&#34;x&#34;&gt;"
(stack-html:safe-in-context-p (stack-html:safe-html "<b>x</b>") :attribute)  ; NIL
(stack-html:markup-concat (stack-html:safe-markup "<b>") "\"&")             ; safe-markup "<b>&#34;&amp;"

(defclass trusted-title (stack-html:safe-html) ())
(defmethod stack-html:safe-in-context-p ((v trusted-title) (c (eql :attribute))) t)
;; serialize now writes a trusted-title attribute value as is
```

**Locked decisions.**

1. Existing API stays: `safe-html` is safe for `:text` only and is escaped (its string) in an attribute value; `safe-url` is safe for `:url` only and is escaped as attribute text; their constructors, predicates and readers keep their 0.2.0 / 0.3.0 behaviour; `serialize` writes a `safe-html` child verbatim. Additions only.
2. `safe-markup` is a subclass of `safe-html`; `safe-attribute` is not an `html-node`.
3. `escape-markup` matches markupsafe 3.0.4 `escape` byte for byte and delegates to `(encoding-protocol:encode-html s :quotes t)` (depends on encoding-protocol 0.11.0). A safe-in-text value comes back EQ; a text-only value is never upgraded to `safe-markup`.
4. `markup-concat` tags its result with the intersection over `:text` and `:attribute`, read through the GF.
5. `safe-in-context-p` is the one extension point; its default is `nil`. Writers decide whether to write a value as is by it, never by class tests (the classes only say how to read the string).
6. Version 0.6.0 (minor).
