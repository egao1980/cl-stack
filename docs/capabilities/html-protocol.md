# html-protocol (P1)

**Current (2026-12-06):** `html-protocol` **0.1.2**, `html-backend-plump` **0.1.2**.  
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
