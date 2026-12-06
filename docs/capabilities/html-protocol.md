# html-protocol (P1)

**Current (2026-12-06):** `html-protocol` **0.1.2**, `html-backend-plump` **0.1.2**.  
**Status:** **shipped** — [`egao1980/html-protocol`](https://github.com/egao1980/html-protocol) OCI **0.1.1** (`stack-html`) + `html-backend-plump` **0.1.1** (plump **2.0.0**).

Lenient HTML parse / serialize / tree query. **Not** XML Infoset — that is [`xml-protocol`](xml-protocol.md).

**CSS/JS stay opaque text.** `<style>` / `<script>` / `style=` / `href` / `src` are not interpreted. No cascade, no VM.

```lisp
(asdf:load-system "html-backend-plump")
(let* ((doc (stack-html:parse "<div class='x'><p>hi</p></div>"))
       (p (first (stack-html:select doc "div.x p"))))
  (stack-html:element-text p))
```

`select` subset: `tag`, `#id`, `.class`, descendant, `>`.
