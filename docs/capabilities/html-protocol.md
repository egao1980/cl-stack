# html-protocol (P1)

**Current (2026-12-08):** `html-protocol` **0.1.3**, `html-backend-plump` **0.1.3**.  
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

`serialize` escapes text and attributes by construction. Comment data is written so it cannot end the comment early (0.1.3): a space between adjacent dashes, before a leading `>` / `->`, after a trailing `-`. `element-text` returns text in document order (0.1.3). The plump backend drops empty text nodes, so `<script src="x.js"></script>` has no children (0.1.3).
