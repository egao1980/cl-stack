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
