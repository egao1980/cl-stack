# markdown-protocol: a CommonMark 0.31.2 + GFM parser and writer with a plain-list AST

**Status:** **shipped**. [`egao1980/markdown-protocol`](https://github.com/egao1980/markdown-protocol) OCI **0.6.0** (package `markdown-protocol`, nickname `stack-markdown`). It depends on `unicode-protocol` and `cl-stack-unicode` only.

The parser was written for [tui-markdown](tui-markdown.md) (H1c). It moved to its own repo so that a document-extraction protocol does not depend on a terminal-rendering library ([doc-extract-protocol#1](https://github.com/egao1980/doc-extract-protocol/issues/1)). Since 0.3.0 it parses full CommonMark 0.31.2 with GFM extensions and writes Markdown back; 0.4.0 adds opt-in code block metadata and source style, 0.5.0 linear parsing on hostile input and a nesting cap.

| Consumer | Use |
|----------|-----|
| [`tui-markdown`](https://github.com/egao1980/tui-markdown) | Renders the AST as lines of styled runs and streams it (`markdown-stream`). Re-exports `parse-markdown` |
| [`doc-extract-protocol`](https://github.com/egao1980/doc-extract-protocol) | `parse-markup` maps the AST onto the extracted-document model, with inline spans as `annotation-span`s |
| [`html-markdown`](https://github.com/egao1980/html-markdown) | Renders the AST as html-protocol nodes · [brief](html-markdown.md) |
| [`org-markup`](https://github.com/egao1980/org-markup) | Produces the same AST from Org-mode text · [brief](org-markup.md) |

---

## Surface

```lisp
(parse-markdown string &key html titles extensions code-metadata max-nesting) → blocks
(parse-markdown-document string &key html titles extensions code-metadata max-nesting)
  → (values blocks open-fence)                       ; open-fence: (char . length) | NIL
(write-markdown blocks &optional stream &key preserve-code-style)
  → string when STREAM is NIL, else BLOCKS           ; BLOCKS: same options as the parser
```

| Option | Default | Effect |
|--------|---------|--------|
| `:html` | `nil` | `t`: raw HTML becomes `(:html-block string)` / `(:html string)`; `nil`: HTML is not recognised and stays text (markdown-it's `html: false`) |
| `:titles` | `nil` | `t`: `(:link url inlines title)` / `(:image url alt title)` when a title is given; `nil`: titles are dropped |
| `:extensions` | `(:table :strikethrough)` | any of `+gfm-extensions+` = `(:table :strikethrough :autolink :task-list :footnote)`; `()` = plain CommonMark |
| `:code-metadata` | `nil` | `t`: a fenced code block keeps `:style :fenced :info string` and an indented one `:style :indented`; the default returns the 0.2.0 three-element node (0.4.0) |
| `:max-nesting` | `*markdown-max-nesting*` = 100 | deepest block containers, and deepest emphasis / links inside one block; deeper ones stay source text (0.5.0) |

`parse-markdown-document` also returns the open fence `(char . length)` of a top-level fenced code block left unclosed to the end, for streaming readers. `write-markdown` writes Markdown that parses back to BLOCKS with the same options: it uses the recorded code block style, unless `:preserve-code-style nil` emits fences for all code blocks while keeping their info strings.

The defaults keep the node shapes of 0.2.0, so existing consumers need no change; new node kinds appear only when asked for. A non-string signals `type-error`. Any string parses, in time linear in its length, into an AST no deeper than the nesting cap, so a recursive walk over it is safe (0.5.0). Link labels hold at most 999 characters and destinations at most 32 nested parentheses, as in cmark.

## AST

Blocks: `(:paragraph inlines)`, `(:heading level inlines)`, `(:thematic-break)`, `(:code-block language lines &rest metadata)` (language: first info word or NIL), `(:html-block string)` (`:html t`), `(:block-quote blocks)`, `(:bullet-list tight items)` (items: list of block lists), `(:ordered-list start delimiter tight items)` (delimiter `#\.` or `#\)`), `(:table alignments header rows)` (alignments `:left :right :center NIL`; a cell is a list of inlines), `(:footnotes ((label n blocks) …))` (`:footnote`, last block).

Inlines: strings, `(:emph inlines)`, `(:strong inlines)`, `(:strike inlines)`, `(:code string)`, `(:link url inlines [title])`, `(:image url alt-inlines [title])`, `(:html string)` (`:html t`), `(:soft-break)`, `(:hard-break)`, `(:checkbox checked)` (`:task-list`, first inline of a task item), `(:footnote-ref label n)` (`:footnote`; n = 1-based order of first reference).

Adjacent strings are merged and empty strings are dropped. Entities are decoded; URLs are kept as written (escapes and entities resolved, not percent-encoded).

## Conformance

| Corpus | Result |
|--------|--------|
| [CommonMark 0.31.2 spec.json](https://spec.commonmark.org/0.31.2/spec.json) | 652 / 652 |
| [cmark-gfm 0.29.0.gfm.13](https://github.com/github/cmark-gfm/blob/0.29.0.gfm.13/test/spec.txt) extension examples (tables, strikethrough, autolinks, task lists) | 23 / 23 |
| markdown-it-py 4.3.0 + mdit-py-plugins 0.7.0 on GFM extras | 34 / 38; the 4 differences follow GFM (listed in `tests/spec-test.lisp`) |
| Writer round trip `parse ∘ write ∘ parse = parse` over all three | 100% |

The corpora live in `tests/corpus/`, with their generators in `scripts/`. The tests render the AST to the reference HTML shape and compare strings.

---

## Locked decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Home** | Its own first-party repo; no dependency except Unicode data (0.6.0) | Both a renderer (`tui-markdown`) and a document model (`doc-extract-protocol`) read markdown. Neither should pull in the other's stack |
| **AST** | Plain lists compared with `EQUAL`, as above. Adjacent strings merged, empty strings dropped. Defaults keep the 0.2.0 shapes; `:html`, `:titles`, `:extensions`, `:code-metadata` add nodes or slots only on opt-in | Easy to test exactly and to serialize. Consumers walk lists, with nothing to subclass |
| **Grammar** | Full CommonMark 0.31.2 (652/652) plus GFM extensions: `:table` and `:strikethrough` on by default; `:autolink`, `:task-list` and `:footnote` opt-in via `:extensions` / `+gfm-extensions+` (cmark-gfm 23/23). Entities decoded; link labels ≤ 999 characters, destinations ≤ 32 nested parentheses | CommonMark conformance without changing existing consumers; GFM nodes only on opt-in |
| **Streaming hook** | `parse-markdown-document` also returns the open fence `(char . length)` of a top-level fenced code block left unclosed. With setext headings, lazy continuation lines and reference definitions a later line can change the last open block, and a late reference definition can turn earlier `[text]` into a link | A streaming renderer hides a partial closing fence and commits only completed blocks. This needs the parser's state, not a second parse |
| **Writer** | `write-markdown blocks &optional stream &key preserve-code-style` returns Markdown that parses back to the same AST with the same options. Recorded code block style is used unless `:preserve-code-style nil` (fences for all, info strings kept) | AST → Markdown round trips over all corpora |
| **Errors** | A non-string signals `type-error`. Any string parses, linearly, capped at `*markdown-max-nesting*` (100) so a recursive walk over it is safe; deeper blocks and inlines stay source text | Markdown from models is often malformed; hostile input cannot exhaust stack or time. Nothing in parsing can be recovered from |
| **No source positions** | The AST carries none | Not needed by current consumers. Add them in a new function if a consumer needs them, so the AST stays `EQUAL`-comparable |

---

## Non-goals

- Rendering. That is `tui-markdown` for terminals, `html-markdown` for HTML and `doc-extract-protocol`'s `dump-markup` for documents.
- Source positions in the AST.
- Markdown dialects or extensions beyond CommonMark and the GFM set above.

## Checklist

- [x] `markdown-protocol` 0.1.0 with the parser and its tests from tui-markdown 0.1.0
- [x] `tui-markdown` depends on it and re-exports `parse-markdown`
- [x] `doc-extract-protocol` `parse-markup` uses it and keeps inline spans
- [x] 0.2.0: images, `(:image url alt-inlines)` (an image deactivates no brackets, as in CommonMark); tui-markdown 0.2.1 and doc-extract-protocol 0.3.1 read the node
- [x] 0.3.0: full CommonMark 0.31.2 (652/652) and GFM extensions (cmark-gfm 23/23); options `:html`, `:titles`, `:extensions`; new nodes only opt-in; `write-markdown` ([markdown-protocol#3](https://github.com/egao1980/markdown-protocol/pull/3))
- [x] 0.4.0: opt-in code block metadata and source style (`:code-metadata t`, `write-markdown :preserve-code-style`) ([markdown-protocol#5](https://github.com/egao1980/markdown-protocol/pull/5))
- [x] 0.5.0: linear parse on hostile input, nesting cap `:max-nesting` / `*markdown-max-nesting*` (100), writer round trips ([markdown-protocol#9](https://github.com/egao1980/markdown-protocol/pull/9))
- [x] 0.6.0: case folding of link labels and punctuation around emphasis through `unicode-protocol`, on every Lisp; only ASCII digits are digits ([markdown-protocol#12](https://github.com/egao1980/markdown-protocol/issues/12))
