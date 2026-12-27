# Canvas (H4h) — live HTML views from a session image

**Repos:** new [`egao1980/canvas-protocol`](https://github.com/egao1980/canvas-protocol) (nicknames `stack-canvas`, `canvas`), new [`egao1980/canvas-backend-svg`](https://github.com/egao1980/canvas-backend-svg) and new [`egao1980/rpc-backend-htmx`](https://github.com/egao1980/rpc-backend-htmx). Later: the [`egao1980/engels`](https://github.com/egao1980/engels) theme (H4h-0b). The server is in [`egao1980/cl-stack-code`](https://github.com/egao1980/cl-stack-code) (H4h-2, with H8d-1).
**Builds on:** [html-protocol](html-protocol.md) 0.1.0 (trees, serialize, escaping), [sse-protocol](sse.md) 0.1.1 (event blocks), [encoding-protocol](encoding-protocol.md) 0.2.0 (UTF-8), [rpc-protocol](rpc.md) 0.2.0 (modes, codec; H4h-1b), [http-server-protocol](http-server.md) 0.1.0 (Clack apps; H4h-1b) and [crypto-protocol](crypto.md) (tests only: asset checksums).
**Plan:** the harness plan (not public), row H4h. The web view is H8d-1 ([cl-stack-code.md § H8d](cl-stack-code.md#h8d--locked), "Web page").
**Status:** published. [`egao1980/canvas-protocol`](https://github.com/egao1980/canvas-protocol) is at OCI **0.9.0** (0.4.0 exports the component readers and `validate-component`; 0.9.0 adds [the wider vocabulary](#canvas-protocol-090--the-wider-vocabulary-slice-un-cl-stack1130)). Slice decisions are below.

An agent, or a user at the REPL, wants to *show* something richer than text: a sortable table of test results, a form that edits image state, a chart of benchmark timings. The view should also stay **live**: the page is the image's state, re-rendered on each request.

A canvas is a **plain CL function** in the session image. It takes keyword arguments (the request parameters, as strings) and returns an html-protocol tree. Interactivity comes from **htmx** attributes that point at other canvas functions. Live updates come over **SSE** through the htmx SSE extension. `freeze` turns a canvas call into one self-contained static `.html`.

---

## Prior art (intersection, not a clone)

| Source | Took | Left |
|--------|------|------|
| **Claude artifacts** / **ChatGPT canvas** | A rendered view next to the conversation. A **freeze to a file** you can share. Strict sandboxing of what the page may load | The page is client-side JS the model writes (React / HTML blobs) with no link back to live state, and every view is a new document. Here the image renders and the page stays thin |
| **Jupyter** (rich display, ipywidgets) | Objects render themselves (`_repr_html_` ≈ our `render` GF). A live kernel behind the view. Export to static HTML | A websocket comm protocol and a JS widget runtime per widget type. Notebook files as the unit |
| **marimo** | Reactive cells. The app *is* code. `marimo export html` freezes. UI elements post values back as plain values | The dataflow graph. State here is ordinary image state, and a canvas is just a function |
| **Observable** (Plot, Framework) | Chart model = marks + scales + axes, with sensible defaults (nice ticks, colour-blind palette). Static build output | The client-side reactive runtime and JS-authored charts |
| **CLOG** (Lisp GUI over websockets) | The Lisp image owns the UI. Plain Lisp functions build it | A persistent websocket and a JS bridge that evaluates commands in the browser (needs `unsafe-eval`, breaks a strict CSP). Per-connection object trees |
| **htmx** (docs, `htmx.config`, SSE extension, [CSP notes](https://htmx.org/docs/#security)) | Hypermedia: the server returns HTML fragments. `hx-get/post/target/swap/trigger`. `HX-*` request and response headers. The `htmx-config` meta (`allowEval:false`, `selfRequestsOnly`, `includeIndicatorStyles:false`, `historyCacheSize:0`) | `hx-on:*`, trigger filters `[…]`, `js:` vals and `hx-vars` (all need eval). CDN loading. htmx 4 (released 2026-08, still the npm `next` tag; attribute inheritance and SSE changed) |

---

## Decisions (locked, all slices)

| Decision | Choice |
|----------|--------|
| **A canvas is a function** | `(defun people (&key sort page) …)` in any package → anything `render` accepts. There is no canvas object, no registry and no `defcanvas`. State is image state. The URL names the function (`<package>::<name>`). Which functions may be called is the server's allowlist (the H4h-1b handler table, the H4h-2 policy), never "every fbound symbol" |
| **Trees are html-protocol** | The output is html-protocol nodes. Serialization and escaping are html-protocol's. Components render *into* those nodes and accept raw nodes as children. Raw nodes pass through `render` unchanged |
| **`render` GF** | `(render object)` → a node, a list of nodes, or NIL. Methods: `html-node` (itself), string / number (escaped text), list (flattened), `component`, `canvas-coercion-error` (an inline error fragment), `chart` (through `*chart-backend*`). Users add methods for their own classes (Jupyter `_repr_html_`) |
| **Classless semantic HTML** | Components emit plain semantic elements, so a classless stylesheet (engels, H4h-0b) styles them unchanged: `table/caption/thead/tbody/th scope=col`, `form/label/input/select/textarea/fieldset/legend/button`, `figure/figcaption`, `nav`, `section`, `article/header/footer`, `details/summary`, `dl/dt/dd`, `pre/code`, `small role=alert`. **No `class` attributes are emitted.** Where semantics cannot say it, `aria-*` comes first (`aria-sort`, `aria-selected`, `aria-invalid`, `aria-describedby`, `aria-live`, `role=tablist/tab/tabpanel`). After that comes this closed `data-*` vocabulary: `data-layout` (`stack` `row` `grid`), `data-gap` (`none` `s` `l`; `m` is the default and omitted), `data-columns` (1–6), `data-align` (`start` `center` `end`), `data-badge` (`neutral` `info` `ok` `warn` `error`), `data-language` (code blocks), `data-chart` (chart figures), `data-canvas-frozen` (frozen `<body>`). Adding to it is a minor version |
| **CSP-ready output** | H8d-1 serves with `script-src 'self'` (no `unsafe-inline`, no `unsafe-eval`). Generated HTML never contains inline `<script>` content, `on*` attributes, `hx-on*`, `javascript:` URLs, trigger filters (`[`), `js:` / `hx-vars`, or `style` attributes. `el` refuses `script` / `iframe` / `object` / `embed` tags and `on*` / `hx-on*` attributes (`canvas-csp-error`). `csp-violations` scans any tree. `page` refuses a violating tree (restart `strip-violations`). htmx itself loads from `'self'` with eval off, via the `htmx-config` meta |
| **Attributes** | Plists: `(:hx-get "/…" :hx-target "#t")`. Values: a string as is, an integer in decimal, T → `""` (a boolean attribute), NIL → omitted. Output order is the order given. Components put `id` first, then their own attributes, then the caller's `:attrs`. The output is deterministic: no generated ids, no hash-table order, no timestamps |
| **URLs: a resolver GF** | `(resolve-canvas-url resolver symbol params)` and `(resolve-asset-url resolver name)` on `*canvas-resolver*`. Params arrive normalized: an alist of lowercase name → string, with NIL values dropped, in the given order (later duplicates override earlier ones in place). `canvas-link` (symbol + params) is the unit components carry, and `canvas-url` / `link-url` resolve it. canvas-protocol ships `path-resolver` (`<prefix><PACKAGE>::<NAME>?k=v`, RFC 3986 percent-encoding, the H8d-1 shape with `prefix` = `/canvas/<session>/`) and `freeze-resolver` (always NIL). rpc-backend-htmx supplies the server's resolver (H4h-1b), and tests use a fake. No resolver → `canvas-no-resolver`. A NIL URL makes every hx helper return NIL, so the element renders inert |
| **htmx helpers** | `hx-get` / `hx-post` return attribute plists in a fixed key order (`hx-get|post target swap trigger select include vals push-url confirm indicator`). Swap styles are keywords validated against htmx's set (`:inner-html` → `innerHTML` …), optionally followed by modifiers in a string. `:vals` is a flat plist, normalized to an alist of strings and encoded with json-protocol (`stack-json:encode`, default backend json-backend-jzon). There is no private JSON encoder, and the same goes for the `HX-Trigger` object form and the `htmx-config` meta. Byte determinism comes from json-protocol itself: alist key order and compact output ([json-protocol#23](https://github.com/egao1980/json-protocol/issues/23)). The attribute value is HTML-escaped by html-protocol |
| **Response headers are data** | `(htmx-response-headers &key trigger trigger-after-settle trigger-after-swap redirect refresh location push-url replace-url retarget reswap reselect)` → an alist of `("HX-…" . value)` sorted by header name. `:trigger` takes an event name, a list of names (`"a, b"`), or a plist (a JSON object of string details, via json-protocol). CR/LF in any value → `canvas-error`. The codec (H4h-1b) turns this into real headers. canvas-protocol never touches a server |
| **SSE** | `sse-connect` (link → `(:hx-ext "sse" :sse-connect url)`), `sse-swap`, `sse-close`, the `live-region` component, and `fragment-event` (event name + tree → `stack-sse:sse-event` whose data is the serialized fragment). Event names are `[A-Za-z0-9_.:-]+`, so newline injection into the event stream is refused |
| **Forms** | Values arrive as strings. `(coerce-param value type &key field default required min max choices)` handles `:string :integer :float :boolean :date :choice`. It never uses the Lisp reader. A failure signals `canvas-coercion-error` (field, value, expected, detail) with the restarts `use-value` and `use-default`. `coerce-form` coerces a param plist against specs, records each error and takes `use-default`, → `(values coerced-plist errors)`. An error renders as `<small id="<field>-error" role="alert">`, and the input gets `aria-invalid` + `aria-describedby` |
| **Tables** | Columns have a header, an accessor (function or plist key), `:name` (the sort param value), `:sortable`, `:format` and `:align`. The sort param is `"name"` / `"-name"`. The page param is 1-based. Both are strings from the request, and invalid values are ignored (never an error). `sort-rows` (stable, fresh copy, lists and vectors), `page-rows` → `(values rows page page-count)`, `parse-sort`, `value<` (NIL first, numbers, then strings, else printed). A table with a `:link` re-renders itself: the header buttons and the pager `hx-get` the same canvas with `sort`/`page`, target the table's `id`, `outerHTML` |
| **Page** | `page` wraps a body in a full document: charset, viewport, the `htmx-config` meta, title, the stylesheet `<link>`, and `<script src>` for htmx and the SSE extension, all from `resolve-asset-url`. Whether a request gets a fragment or a page is the server's call (H4h-1b: `HX-Request` present → fragment) |
| **Vendored htmx** | **htmx 2.0.11** (npm `latest`, 2026-09-22) and **htmx-ext-sse 2.2.4** (2025-10-18), both **0BSD**. The minified builds are stored under `assets/` with their licences, the npm tarball `sha512` integrity and each file's SHA-256 (`assets/SHA256SUMS`). They are served only as bytes by `asset-bytes` (+ `asset-content-type`, `asset-sha256`, `asset-info`, `asset-license`). No CDN, ever. Upgrades are a deliberate minor bump with new sums |
| **Stylesheet** | The asset `canvas.css` (a stable name), produced by `(theme-stylesheet *canvas-theme*)`. The default theme is `:placeholder`: a minimal classless sheet (light/dark via `prefers-color-scheme`, readable tables, the `data-*` vocabulary). H4h-0b adds the engels theme as another `theme-stylesheet` method and makes it the default, with **no API change**. No `url(` / `@import` (freeze must stay offline) |
| **`freeze`** | `(freeze fn &key args title)` calls the canvas under `freeze-resolver` and returns one HTML document string. **htmx is dropped, not disabled:** a frozen file has no server, so links could only fail. The file needs no JS and so no CSP exceptions. Freeze inlines the theme stylesheet in `<style>`. It strips every `hx-*` / `data-hx-*` / `sse-*` attribute, `<script>`, `<link>`, `<iframe>` / `<object>` / `<embed>`, the caller's own `<style>`, `on*` / `style` attributes, and every `src` / `href` / `action` / `formaction` / `srcset` / `poster` / `xlink:href` value that is not `#…` or `data:`. It marks `<body data-canvas-frozen>`. Charts stay inline SVG. The same function + args + state → byte-identical output |
| **Charts** | A backend-neutral model: `chart` (kind `:line :bar :scatter :histogram`, series, x/y `axis`, title, description, legend, width/height, histogram `bins`), `series` (name, points, colour, tooltip labels), `axis` (label, scale `:linear :log :time`, min/max, ticks, format). `make-chart` validates (`invalid-chart` field + reason). `(render-chart backend chart &key)` is a GF on a **chart backend**. A NIL backend → `chart-backend-missing` (restarts `use-value`, and in `render` also `use-placeholder`). `*chart-palette*` = Okabe–Ito (colour-blind safe), shared by backends. Later backends (vega-lite, …) just add methods |
| **Pure Lisp** | No CFFI and no JS build. SBCL, CCL and ECL via the canned CI, on three OSes |
| **Package** | canvas-protocol never depends on rpc-backend-htmx or any server. rpc-backend-htmx depends on canvas-protocol only in its `rpc-backend-htmx/canvas` system (the resolver) |

---

## API sketch (canvas-protocol 0.1.0)

```lisp
;; trees
(render object) → node | list | nil              (to-html object) → string (documents with doctype)
(el tag attrs &rest children)                     ; (el :p nil "hi") ; tag keyword/string
component component-id component-attrs
;; layout
(stack children &key gap direction id attrs)      (grid children &key columns gap id attrs)
(card children &key title footer id attrs)        (details summary children &key open id attrs)
(fieldset children &key legend id attrs)          (tabs tabs &key id active link content attrs)
(code-block text &key language id attrs)          (kv-list pairs &key id attrs)
(badge text &key status id attrs)                 (live-region link event &key id content swap attrs)
;; tables
(column header accessor &key name sortable format align)
(table rows columns &key id link sort page page-size caption empty attrs)
(sort-rows rows columns sort) (page-rows rows page page-size) → (values rows page count)
(parse-sort sort columns) → (values column descending-p)   (value< a b)
;; forms
(form children &key link id target swap attrs)
(text-input name &key label value placeholder required error id attrs)   ; also number-input
;   0.17.0: text-input also takes :secret and :autocomplete, a password field
(date-input …) (checkbox name &key label checked value error) (select-input name options &key …)
(textarea name &key label value rows error) (submit-button label &key name value)
(coerce-param value type &key field default required min max choices)
(coerce-form params specs) → (values plist errors)   (find-field-error errors field)
(error-fragment condition)
;; htmx + urls
*canvas-resolver* canvas-resolver (resolve-canvas-url r symbol params) (resolve-asset-url r name)
path-resolver (make-path-resolver &key prefix asset-prefix)  freeze-resolver (make-freeze-resolver)
(canvas-link fn &rest params) canvas-link-function canvas-link-params
(canvas-url fn &rest params) (link-url link &rest params)
(hx-get link &key target swap trigger select include vals push-url confirm indicator)  ; hx-post
(hx-swap-value :outer-html) → "outerHTML"
(htmx-response-headers &key …) → (("HX-Retarget" . "#e") …)
;; sse
(sse-connect link) (sse-swap event &key swap target) (sse-close event)
(fragment-event event tree &key id) → stack-sse:sse-event
;; page, csp, freeze
(page body &key title lang stylesheet htmx keys scripts csp) → html-document   +htmx-config+
(csp-violations tree &key policy) → list of (:kind k :element name :attribute a)
(neutralize tree) (freeze fn &key args title) → string
;; assets
+htmx-version+ +htmx-sse-version+ (asset-names) (asset-bytes name) (asset-content-type name)
(asset-sha256 name) (asset-info name) (asset-license name)
*canvas-theme* (theme-stylesheet theme) → octets   (canvas-stylesheet) → string
;; charts
(make-chart kind &key series x-axis y-axis title description legend width height bins)
(make-series name points &key color labels) (make-axis &key label scale min max ticks format)
(validate-chart c) chart-backend *chart-backend* (render-chart backend chart &key) (chart-node c &key backend)
*chart-palette* +chart-kinds+ +axis-scales+
;; conditions
canvas-error canvas-no-resolver canvas-csp-error canvas-coercion-error canvas-asset-not-found
invalid-chart chart-backend-missing     ; restarts use-default strip-violations use-placeholder
```

---

## The split (each its own team-solve run)

| Run | Repo · version | Delivers | Needs |
|-----|----------------|----------|-------|
| **H4h-0** | canvas-protocol **0.1.0** | components, htmx helpers, resolver GFs + path/freeze resolvers, response headers, SSE helpers, forms + coercion, tables, page, CSP scan, freeze, vendored assets, placeholder theme, chart model + `render-chart` GF | — |
| **H4h-0b** | lass import in cl-stack-systems; **new** css-protocol + css-backend-lass; engels minor | LASS imported (third party, unmodified); `css-protocol` (stylesheet values, units, colour functions) with `css-backend-lass` absorbing classie's unit arithmetic, colour functions and `:include`; engels (a LASS port of the Marx classless framework, built with classie) modernised with `.asd` `:cl-repo` metadata and canned CI; canvas-protocol minor: an `:engels` `theme-stylesheet` method, made the default | H4h-0 published |
| **H4h-1** | **new** canvas-backend-svg **0.1.0** | pure-Lisp SVG `render-chart` for all four kinds | H4h-0 published |
| **H4h-1b** | **new** rpc-backend-htmx **0.1.0** | htmx as an rpc-protocol transport + codec, Clack server, test client; `rpc-backend-htmx/canvas` resolver | rpc-protocol 0.2.0 (core); H4h-0 published (only the `/canvas` system) |
| **H4h-2** | cl-stack-code minor (with H8d-1) | the session's canvas server: rpc-backend-htmx mounted on the H8d-1 web server, handlers forwarding to the session image through repl-protocol, `canvas_open` / `canvas_freeze` / `canvas_snapshot` / `canvas_list` tools, CSP header, per-run token | H4h-0, H4h-1b, H8d-1 |

H4h-0b, H4h-1 and H4h-1b are independent of each other.

---

## H4h-0 — canvas-protocol 0.1.0 (contract)

The branch is `agent/h4h0-contract-9e4a`, with [draft PR #1](https://github.com/egao1980/canvas-protocol/pull/1). The stubs call `%h4h0-pending` (an `error`, deliberately not a `canvas-error`). The per-function rules are in the header comment of each `src/*.lisp`. **Given:** package, conditions, classes + readers + constructors (type checks only), GFs, constants, the asset files, `SHA256SUMS`, the placeholder `canvas.css`. **Stubbed:** every behaviour above.

Tests (`canvas-protocol/tests`, Rove; crypto-backend-ironclad only for checksums):

| File | Covers |
|------|--------|
| `render-test` | `el` (attribute order, T/NIL/integer values, bad tag/attribute names, refused tags and `on*`), `render` on nodes/strings/numbers/lists/NIL, `to-html` of fragments and documents, **hostile text and attributes escaped** (top-level text too) |
| `layout-test` | exact HTML of stack / row / grid / card / details / fieldset / tabs (with and without a link, active tab, missing id) / code-block / kv-list / badge / live-region; invalid options → `canvas-error`; `:id` / `:attrs` placement |
| `table-test` | plain table, caption, `data-align`, format, empty state, sorted + paged golden (header buttons, `aria-sort`, pager bounds), link params kept, invalid sort/page ignored; `sort-rows` (asc, desc, stable, unknown, vector, no mutation), `page-rows` (clamp, count, strings, vectors), `parse-sort`, `value<` |
| `form-test` | exact HTML of each input, select options, checkbox, textarea escaping, submit, form posting to a canvas (with/without id), error rendering; `coerce-param` per type (good values, bad values, required, min/max, choices, the reader never runs), restarts `use-value` / `use-default`, the report text, `coerce-form` collects errors in spec order, `find-field-error` |
| `htmx-test` | `canvas-link` validation, param normalization, `canvas-url` through the fake resolver, `canvas-no-resolver`, `path-resolver` URLs + percent-encoding + asset URLs, `freeze-resolver`, `hx-get`/`hx-post` plists, swap values + modifiers, refused triggers, `:vals` JSON escaping, NIL link → NIL, `htmx-response-headers` (order, trigger forms, CR/LF refused) |
| `sse-test` | `sse-connect` / `sse-swap` / `sse-close` plists, event-name validation, `fragment-event` and its encoded block |
| `page-test` | full-document golden (htmx-config meta, stylesheet link, both scripts), `:htmx nil`, `:stylesheet :inline`, page refuses a violating tree and `strip-violations` removes it |
| `csp-test` | `csp-violations` kinds on raw trees; **a gallery of every component through `page` has no violation and no `<script>` without `src`, no `on*`, no `style=`** |
| `freeze-test` | golden frozen document, determinism, self-contained (no `http:`/`https:`/`//` URL, no `<script>`, no `hx-`/`sse-` attribute) on the gallery, raw hostile nodes neutralised, `neutralize` keeps `#` and `data:` URLs, unknown function → `canvas-error` |
| `assets-test` | names, content types, versions, bytes length + leading bytes, recorded SHA-256 = computed SHA-256 for every asset, the pinned literal sums for htmx and the extension, licences are 0BSD, unknown asset → `canvas-asset-not-found`, the theme GF, stylesheet has light + dark and no `url(` / `@import` |
| `chart-test` | valid charts of each kind, each `invalid-chart` field, defaults, palette, `render-chart` on NIL → `chart-backend-missing`, `use-value` with a test backend, `render` of a chart → `use-placeholder` figure |

105 tests (render 8, layout 11, table 15, form 19, htmx 15, sse 3, page 5, csp 5, freeze 9, assets 8, chart 7). Locally (macOS, SBCL 2.4.11, stubs), 2 pass on given code (constants) and 103 fail. Every failure is on `%h4h0-pending` or on validation not yet written. The system loads with no warnings of its own (only ironclad's `BLOCK-LENGTH` redefinition and ASDF's recursive-operate notice). The implementation must not leak these html-protocol 0.1.0 quirks: [html-protocol#3](https://github.com/egao1980/html-protocol/issues/3) (document-level text unescaped, attributes printed in reverse order).

### canvas-protocol 0.7.0 — style-src (canvas-protocol#8)

- `csp-violations` reports a `<style>` element (any namespace, empty too) as `:inline-style-element`. `style-src 'self'` blocks it, so engine SVG whose drawing needs its `<style>` (Verovio) is caught before the browser drops the rules. `page` refuses it; `strip-violations` removes it.
- `(csp-violations tree :policy header)` and `(page body :csp header)` take the server's CSP header text and decide `<style>` and `style=` as CSP Level 3 does: `style-src-elem` / `style-src-attr` → `style-src` → `default-src`; `'nonce-…'` (elements only); `sha256/384/512` hashes, base64 or base64url, padding optional; hashes on attributes only with `'unsafe-hashes'`; `'unsafe-inline'` ignored next to a nonce or hash; comma-separated policies all enforced. Default `+canvas-csp+` (`script-src 'self'; style-src 'self'`).
- The decision is the policy-protocol policy `*csp-inline-policy*` (`*style-src-policy*` before 0.15.0). Script kinds follow `script-src` since 0.15.0.
- Reference: headless Chrome's `securitypolicyviolation` events on 31 frozen cases (`tests/fixtures/csp-style`, generator included): 31 of 31 agree.

### canvas-protocol 0.8.0 — `el` and `<style>` (canvas-protocol#30, #31)

- `(el :style nil css)` signals `canvas-csp-error` (`:inline-style-element`) at construction, as `style=` does. No restart, same as the other `el` refusals.
- `*canvas-csp*`: the server's CSP header text (NIL = `+canvas-csp+`). `el`, component `:attrs`, `csp-violations` (default `:policy`) and `page` (default `:csp`) decide both style kinds by it, through `*csp-inline-policy*`. Bind it to build a nonced or hashed `<style>`: `(let ((*canvas-csp* "style-src 'self' 'nonce-n1'")) (el :style '(:nonce "n1") css))`. Script kinds stay fixed.
- `(with-app-assets () body)` runs BODY with an empty app asset table; `(app-asset-names)` lists registered app assets in order.

### canvas-protocol 0.9.0 — the wider vocabulary (slice UN, cl-stack#1130)

**Contract (2026-12-24; written before the code; built and published as 0.9.0, [canvas-protocol#37](https://github.com/egao1980/canvas-protocol/pull/37), merged 2026-12-24; see "As built" at the end of this section).** The canvas half of ui.md's [UN contract](ui.md#un-contract): the components of O1 to O3 and the field states of O7, as canvas components first. Issues: canvas-protocol#16 (a field error with an application message), #19 (radio group) and #21 (`cell-text`) are closed; #36 is closed by the predicate `key-chord-p` and the documented spelling, `key-chord` itself unchanged. Everything is an addition: the HTML of every 0.8.1 call is byte for byte what it was, and no exported name changes meaning. The rules of [Decisions](#decisions-locked-all-slices) hold: classless semantic HTML, no `class` and no `style`, `id` first, then the component's attributes, then `:attrs`; validation in the constructor (`canvas-error`).

The closed `data-*` vocabulary gains `data-scroll` (`vertical` `horizontal` `both`), `data-split` (`horizontal` `vertical`), `data-pane`, `data-position` (1 to 99) and `data-icon` (an asset name). The placeholder stylesheet styles them; `canvas.css` and its sum change.

**Leaves.**

| Constructor | HTML | Checks |
|-------------|------|--------|
| `(heading text &key (level 2) id attrs)` | `<hN [id]>text</hN>` | LEVEL an integer 1 to 6 |
| `(separator &key (orientation :horizontal) id attrs)` | `<hr [id] [aria-orientation="vertical"]>` | `:horizontal` or `:vertical` |
| `(progress &key value (max 1) label id attrs)` | `<progress [id] [value="V"] [max="M"] [aria-label="L"]></progress>` | VALUE NIL (indeterminate: no `value`) or a real in 0..MAX; MAX a positive real, printed unless it is 1 (`=`, so 1.0 too); numbers as `number-input` prints them |
| `(image source &key alt width height id attrs)` | `<img [id] [src="URL"] alt="ALT" [width] [height]>` | SOURCE an asset name (any non-empty string, through `resolve-asset-url`) or a `canvas-link` (`link-url`); a NIL URL leaves `src` out. ALT is required: a string, `""` for decoration. WIDTH, HEIGHT positive integers |
| `(icon name &key label id attrs)` | `<img [id] data-icon="NAME" [src="URL"] alt="LABEL">`, and with no LABEL `alt="" aria-hidden="true"` | NAME satisfies `asset-name-p` |
| `(link label target &key id attrs)` | `<a [id] [href="URL"]>label</a>` | TARGET a `canvas-link`, or a string that starts with `http://`, `https://`, `mailto:`, `/` or `#`; anything else (`javascript:` too) is a `canvas-error`. A link that resolves to NIL leaves `href` out |
| `(item-list items &key ordered id attrs)` | `<ul [id]><li>item</li>…</ul>`, `<ol>` when ORDERED | ITEMS a list; each item is anything `render` accepts and gets its own `<li>` |

**Containers.**

| Constructor | HTML | Checks |
|-------------|------|--------|
| `(toolbar children &key label (orientation :horizontal) id attrs)` | `<div [id] role="toolbar" [aria-label="L"] [aria-orientation="vertical"]>children</div>` | orientation as `separator` |
| `(status-bar children &key id attrs)` | `<footer [id] role="status">children</footer>` | — |
| `(scroll children &key (direction :vertical) label id attrs)` | `<div [id] data-scroll="vertical" tabindex="0" [role="region" aria-label="L"]>children</div>` | DIRECTION `:vertical`, `:horizontal` or `:both` |
| `(split children &key (direction :horizontal) position id attrs)` | `<div [id] data-split="horizontal" [data-position="P"]><div data-pane="">child</div>…</div>` | CHILDREN a list of at least two; each element is one pane. POSITION NIL or an integer 1 to 99: the first pane's share in percent. A page without a script shows the panes at the stylesheet's sizes; a view that can resize (a ui backend) applies and changes the position |

All four are `container-component`s (`component-children`).

**Inputs** (`input-component`s; wrapped in `<label>` as the others, attribute order `type name value <kind> required <read-only> aria-invalid aria-describedby`).

| Constructor | HTML |
|-------------|------|
| `(slider name &key label value min max step required read-only description error id attrs)` | `<input type="range" name [value] [min] [max] [step] …>`; MIN not above MAX, STEP positive, else `canvas-error` |
| `(switch name &key label checked (value "on") read-only description error id attrs)` | `<label><input type="checkbox" role="switch" name value [checked=""]>L</label>` (input first, as `checkbox`) |
| `(radio-group name options &key legend value required read-only description error id attrs)` | `<fieldset [id]>[<legend>LEGEND</legend>]<label><input type="radio" name="N" value="V" [checked=""] [required=""] …>LABEL</label>…</fieldset>`; OPTIONS as `select-input`'s, a label may be anything `render` accepts; VALUE (a string) checks its option; an error's fragment follows the options (canvas-protocol#19) |
| `(listbox name options &key label value multiple (size 5) required read-only description error id attrs)` | `<select name="N" size="S" [multiple=""] …><option value="v" [selected=""]>label</option>…</select>`; VALUE a string (with MULTIPLE too: one selected), or with MULTIPLE a list of strings (a list without MULTIPLE is a `canvas-error`); SIZE a positive integer |
| `(combobox name options &key label value placeholder required read-only description error id attrs)` | `<input type="text" name="N" list="N-options" [value] [placeholder] …><datalist id="N-options"><option value="v">label</option>…</datalist>`: the browser's own filter is the search |

`switch` is not a `checkbox` subclass, and `listbox` is not a `select-input` subclass: a method on the older class never sees the new one. Readers: `input-options` serves all three option holders; new ones are `input-size`, `input-read-only-p`, `input-description`, `radio-group-legend`.

**Tree.** `(tree items &key label multiple id attrs)` → `<ul [id] role="tree" [aria-label="L"] [aria-multiselectable="true"]>items</ul>`; every item is a `tree-item`, else `canvas-error`. `(tree-item label &key children open selected id attrs)`: a leaf is `<li [id] role="treeitem" [aria-selected="true"]>label</li>`; with CHILDREN (tree-items) it is `<li [id] role="treeitem" aria-expanded="true|false" [aria-selected="true"]><details [open=""]><summary>label</summary><ul role="group">children</ul></details></li>`. No script is needed to open and close. Readers `tree-label`, `tree-multiple-p`, `tree-item-label`, `tree-item-open-p`, `tree-item-selected-p`; both are `container-component`s.

**Field states (O7)** on every `input-component`, old and new:

- `:read-only`: `readonly=""` on `text-input`, `number-input`, `date-input`, `textarea` and `combobox`; `aria-readonly="true"` on the others (HTML has no read-only checkbox, select, range or radio). `file-input` takes none.
- `:description` (a string): `<small id="<name>-description">text</small>` after the control, before an error fragment, and `aria-describedby="<name>-description"`; with an error `aria-describedby="<name>-description <name>-error"`.
- `(field-error field message &key value)` → a `canvas-coercion-error` that is not signalled: `expected` is `:application`, `detail` and `coercion-error-text` are MESSAGE (canvas-protocol#16). Every `:error` takes it; `error-fragment`, `find-field-error` and `render` work on it unchanged.
- `checkbox … :checked :mixed`: `aria-checked="mixed"` and no `checked` attribute. Any other true value is checked, as before.

**Smaller items.**

- canvas-protocol#36: `key-chord` keeps every 0.8.1 answer and refusal. The keys `+` and space are spelled `"Plus"` and `"Space"` in a chord (`"Ctrl+Plus"`), as 0.8.1 has it; the literal characters (`"+"`, `"Ctrl++"`, `" "`, `"Ctrl+ "`) and a key above ASCII (`"é"`) are not chords, and the sealed 0.8.1 test `key-chord-refusals` says so. `(key-chord-p string)` → the canonical chord, or NIL where `key-chord` would signal (a non-string too); it never signals. That is the issue's second alternative: a documented statement and a predicate. Accepting the literal characters and keys above ASCII changes what that test expects and is left to the owner (answered 2026-12-25: a key above ASCII is a chord since [0.10.0](#canvas-protocol-0100--unicode-chords-canvas-protocol42); the literal `+` and space stay refused). `(parse-sort-string sort)` → `(values name descending-p)` for `"name"` and `"-name"`, NIL for NIL, `""`, `"-"` and a non-string; `parse-sort` keeps its two arguments and its answers.
- canvas-protocol#21: `(cell-text row column)` → the text `table` shows in that cell when the cell is text (the accessor's value through the column's format): a string. ui-protocol drops its copy of the rule.
- `csp-violations` is empty for a gallery of every new component, and `freeze` leaves no URL in it (an `image` and an `icon` lose their `src`).

Not in canvas: `popover`, `:tooltip`, `:context-menu`, `:busy`, drag and drop, the selection model and the view-owned props. They need a running view and are ui-protocol's ([UN contract](ui.md#un-contract)). The ui `listbox`, `tree` and `combobox` are windowed collections with rows, not these classes: the canvas ones hold every option, which is right for a page.

Tests: `vocabulary-test` (exact HTML and checks of the leaves and containers), `field-state-test` (the inputs, O7, `field-error`, the mixed checkbox), `tree-component-test`, `un-issues-test` (#36, #21), and `un-gallery-test` (every new component through `csp-violations`, `page` and `freeze`). The tests pin the readings the text leaves open (attribute order of `switch` and `combobox`, the description as the label's last child before the error, `aria-readonly` on each radio). Consumers checked before the publish: the test suites of ui-protocol 0.6.0, ui-backend-webview, ui-backend-iup and ui-backend-tui on 0.9.0.

**As built (0.9.0).** 559 tests, locally on SBCL 2.6.11 on Windows. All 245 exported names of 0.8.1 remain, with the same lambda lists but for the added `:read-only` and `:description` keywords; 53 names are new. 62 calls of the 0.8.1 API give the same strings on 0.9.0, except the stylesheet `freeze` inlines. ui-protocol 0.8.0 is built on it; its suite and the published ui backends pass on it ([UN as built](ui.md#un-as-built-080)). What the code does where the contract was silent:

- The `link` target rule is an internal policy-protocol policy (one permit per prefix, default forbid), like `accept-policy` and `*csp-inline-policy*`. The match is case-sensitive: `HTTP://a` is refused. It adds no dependency: canvas-protocol has depended on policy-protocol, logic-protocol and logic-backend-datalog since 0.5.0.
- `field-error` checks FIELD with the input-name rule: it becomes the id `<field>-error`.
- `cell-text`: a real from a column's `:format` prints as `table` prints it, NIL is `""`, anything else (a node, a list, a keyword) is a `canvas-error`.
- A `slider`, `radio-group` or `combobox` VALUE is not checked, as in `number-input`: a rejected request string renders again. `:label` of `progress`, `icon`, `toolbar`, `scroll` and `tree` is NIL or a string.
- `canvas.css` also leaves radios out of the full-width input rule, mutes descriptions and lays out toolbar and tree. `data-position` only marks the divider: the sheet keeps the panes equal.

Open for the owner (the contract's wording allows them, no test pins them):

- `(link "x" "//host/x")` and `(link "x" "/\\host")` pass the `/` rule and render that `href`: both leave the site in a browser.
- `(text-input "n" :description "")` renders an empty `<small id="n-description"></small>` and `aria-describedby`.
- `(radio-group "r" '())` renders an empty `<fieldset>`, as `select-input` takes an empty option list.
- `validate-component` refuses an `image` with no alt and a `link` with no target, so ui-protocol builds those two nodes without canvas's other checks. Proposed by the ui half: make the two checks a lint, or export the remaining per-component checks.
- Answered 2026-12-25: `key-chord` takes a key above ASCII (0.10.0, below); the literal `+` and space stay refused.

### canvas-protocol 0.10.0 — Unicode chords (canvas-protocol#42)

**Decided by the owner (2026-12-25):** "allow unicode chords". One character above ASCII may be the key of a chord: `"Ctrl+é"`, `"Ctrl+ж"`, `"£"`. The literal `+` and space stay refused and are spelled `Plus` and `Space`. The survey behind it: [key-chords.md](../research/key-chords.md), R2.

**Contract** (the lane's reading of that decision; published as 0.10.0, [canvas-protocol#50](https://github.com/egao1980/canvas-protocol/pull/50)):

- **One character** is, after NFC, one base character with any combining marks, which is what a `KeyboardEvent.key` string can hold. The base is a letter, number, punctuation mark or symbol. Refused: controls, format characters, private use, surrogates, unassigned code points, every kind of space (`data-canvas-keys` is split at white space), a mark alone, two base characters.
- **Canonical form:** NFC, in JavaScript's `toLowerCase` (the full mapping of the root locale), NFC again. `"ctrl+É"` and `"Ctrl+e"` with a combining acute are both `"Ctrl+é"`; KELVIN SIGN is `"k"`. No compatibility folding: a full-width `＋` is its own key.
- **Shift** goes with a character whose lower and upper case differ, as with a–z. Any other key refuses it (`"Shift+中"`, `"Shift+£"`), because the browser reports the shifted character itself.
- **`key-chord-p`** answers the canonical chord, NIL for the refusals, and never signals.
- **Attributes:** `data-canvas-keys` and the request parameter `key` carry the character itself. `aria-keyshortcuts` takes the same key with `Ctrl` written `Control`; canvas-protocol does not write it (ui-backend-webview#11).
- **A layout may not have the key.** The chord names the logical key, so `"Ctrl+é"` cannot be pressed on a US layout. Offer such a chord beside another way to the command; a chord by position is canvas-protocol#45.
- **Both ends agree:** `key-chord` and `canvas-keys.js` fold in the same steps. For every code point they gave the same chord in Node 20, except 160 inputs with characters newer than its Unicode 15.1.
- **Cost:** a new dependency, `cl-stack-unicode`, which loads the ICU natives where the platform has them. A chord in ASCII never calls it. No chord that was valid changes.

### canvas-protocol 0.11.0 — the default theme as data (canvas-protocol#49)

**Moved 2026-12-27:** since canvas-protocol 0.22.0 this is [theme-protocol](theme.md); the symbols are the same and are exported here too. `theme-token-stylesheet`, `theme-token-css` and `canvas.css` stay in canvas-protocol. The text below holds as it is.

**Why.** The look of 0.9.1 existed only as CSS text. A backend that draws its own widgets ([ui.md, the look](ui.md#the-look-and-the-cores-home-2026-12-25)) must follow it without copying numbers by hand. From 0.11.0 the theme is an exported object; the token rules of `assets/canvas.css` are generated from it, and tests hold the rest of the sheet to it.

**Not changed:** the HTML of every component, the 24 token names of 0.9.1 and their values, the selectors and the computed value of every declaration, `*canvas-theme*` (still `:placeholder`), `chart-css` and the chart palettes (`--chart-N` are not theme tokens). **No look change**: see "How the look is held".

Every choice below is the lane's reading of the issue unless it says "issue". The sealed tests are `tests/theme-data-test.lisp` with the fixtures in `tests/fixtures/theme/`.

**Values.** A token has a kind, and the kind fixes the Lisp shape of its value and its CSS text:

| Kind | Lisp value | CSS text |
|------|-----------|----------|
| `:color` | a `theme-color`: `(make-theme-color red green blue &optional (alpha 1))`, channels integers 0–255, alpha a real 0–1; readers `theme-color-red` `-green` `-blue` `-alpha`; `(theme-color-hex c)` → `"#rrggbb"`, lower case, without the alpha; `(parse-theme-color "#rrggbb" &optional (alpha 1))` (any case; anything else is a `canvas-theme-error`) | `#rrggbb` when alpha is 1, else `rgba(r, g, b, a)` |
| `:length` | a real, CSS pixels | `8px`; zero is `0` |
| `:number` | a real (line height, opacity, brightness) | the decimal |
| `:weight` | an integer 1–1000 | `600` |
| `:duration` | a real, seconds | `0.12s` |
| `:em` | a real, in em (letter spacing) | `-0.01em` |
| `:insets` | a list of four reals: top, right, bottom, left, CSS pixels | the shortest CSS shorthand: `4px`, `3px 12px`, `12px 14px 14px`, `1px 2px 3px 4px` |
| `:font-family` | a non-empty list of family names (strings) | joined with `, `; a name that is not a plain identifier (below) is put in double quotes, its special characters escaped |
| `:shadow` | a non-empty list of `theme-shadow` layers: `(make-theme-shadow x y blur color)`, readers `theme-shadow-x` `-y` `-blur` `-color` | layers joined with `, `, each `x y blur colour` |

Numbers are exact: the default theme holds rationals (`9/20`, `3/2`), and a rational prints as its exact decimal (`0.45`). A float is first made a rational (`rationalize`); a number whose decimal does not end within 20 places is rounded to 6 (`1/3` → `0.333333`). No `format ~F`: the text is the same on every Lisp. A value of the wrong type is a `type-error` from the constructor (`make-theme-color`, `make-theme-shadow`, `make-theme-token`); so is an infinity, a NaN and a magnitude above 1e12. A font family is left unquoted only when it is a CSS identifier that starts with a letter, or with one hyphen and a letter (`-apple-system`); `3d` and `--x` are quoted. The constructors copy list values and the readers return fresh lists: nothing a caller holds can change a theme (`theme-style-program` alone returns the live program; copy it before adding rules).

**Tokens.** `(make-theme-token name kind light &optional (dark light))` → a `theme-token`; NAME is a keyword of letters, digits and hyphens that starts with a letter (`:accent-soft`; anything else, such as `:|a b|` or `:|bg|`, is a `type-error`, so two tokens cannot share one custom property). Readers `theme-token-name`, `theme-token-kind`, `theme-token-light`, `theme-token-dark`; `(theme-token-css-name token)` → `"--accent-soft"` (`--` and the name in lower case). Two schemes, `:light` and `:dark`; a token with one value has it in both.

**Theme.** `(make-theme &key (name :custom) tokens (states '(:normal)) masks styles)` → a `theme` (immutable). Readers `theme-name`, `theme-tokens` (in order), `theme-states`, `theme-masks`, `theme-styles`, `theme-components` (the components of the facts, in first-appearance order). `(find-theme-token theme name)` → the token or NIL. `(theme-value theme name &key (scheme :light))` → the Lisp value; `(theme-css-value theme name &key scheme)` → its CSS text. An unknown name signals `canvas-unknown-token` (a `canvas-theme-error`, which is a `canvas-error`; reader `canvas-unknown-token-name`) with the restart `use-value`, whose value is returned. `make-theme` signals `canvas-theme-error` for two tokens of one name, a first state that is not `:normal`, a mask or fact that names a state the theme lacks, and a fact that names a token it lacks.

`*default-theme*` is the theme of `assets/canvas.css`, named `:default`. Binding it changes no page: bind `*canvas-theme*`.

**The token set** (54; exact values in `tests/fixtures/theme/tokens.sexp`). The 24 of 0.9.1 first, in the stylesheet's order and with its values. Then what was a literal inside a rule (issue, point 3; the names are the lane's):

| Tokens | Value | Used by (every site below reads the token through `var()`) |
|--------|-------|------|
| `--text` `--text-s` `--text-xs` | 13px, 12px, 11px | body font size; the size of `input, select, textarea, button` and of a checkbox label · `small`, code, card footer, figcaption, label, legend, status · caption, table header, badge |
| `--leading` | 1.5 | body and `textarea` line height |
| `--h1` `--h2` `--h3` `--h4` | 17, 15, 13, 12px | headings |
| `--weight` `--weight-medium` `--weight-bold` | 400, 500, 600 | every `font-weight` of the sheet |
| `--tracking` `--tracking-header` `--tracking-caption` | −0.01em, 0.04em, 0.06em | headings · `thead th` · `caption` |
| `--pad-button` `--pad-field` `--pad-cell` `--pad-card` | `3px 12px`, `3px 9px`, `6px 12px`, `12px 14px 14px` | `button` · the field rule · `th, td` · `article` |
| `--radius-xs` `--radius-l` | 4px, 12px | `code, kbd`, tree item · dialog |
| `--focus-width` `--focus-offset` `--focus-ring` | 2px, 1px, 3px | both `outline: … solid var(--accent)` rules · `:focus-visible` offset · the field's focus `box-shadow` |
| `--disabled-opacity` | 0.45 | the disabled rule |
| `--primary-hover` | 1.08 | `brightness()` of the hovered submit button (not in the issue's list; a drawn primary button needs it) |
| `--transition` | 0.12s | the four transition times |
| `--check` `--badge` | 15px, 18px | checkbox and radio width and height · badge `min-height` |
| `--gap-s` `--gap-l` | 6px, 24px | `data-gap="s"`, `data-gap="l"` (`--gap` is the middle one) |

Literals that stay (not in the issue; follow-up): the 1.3 and 1.55 line heights, the tab's 30px, the 6px progress bar, the 8px sort arrow, the badge's 9px radius, the 2px focus offset of a header button, the 0.8 placeholder opacity, the paddings of `pre`, `fieldset`, `details`, pane, menu and dialog.

**The stylesheet.** `(theme-token-stylesheet &optional (theme *default-theme*))` → a css-protocol stylesheet built with `make-css-theme` on `:root`: every token's light value in order, and under `@media (prefers-color-scheme: dark)` the tokens whose dark CSS text differs. `(theme-token-css &optional theme)` → the same as text, each rule minified on its own line, ending in a newline (as `chart-css`). A theme with no differing dark value gives one rule (css-protocol then writes no `color-scheme`). `assets/canvas.css` is: the header comment, exactly `(theme-token-css)`, the hand-written rules from `*, *::before, *::after` on, the chart comment, `(chart-css)`. No hand-written `:root` block is left. `SHA256SUMS` follows.

**How the look is held** (issue: "not asked for: any change to the look").

1. `tests/fixtures/theme/canvas-0.10.0.css` is the sheet of 0.10.0, frozen. A test replaces, in the hand-written rules of the new sheet, each `var(--token)` of the 30 new tokens by the token's CSS text and requires the result to equal the rules of 0.10.0 character for character. So every declaration has the value it had; only its spelling changed.
2. The 24 old tokens keep their CSS text (pinned in `tokens.sexp`), so the generated `:root` rules declare what the hand-written blocks declared, plus the new names.
3. Outside the tests, before the release: the gallery page rendered in a browser with the 0.10.0 sheet and with the new one, light and dark, and `getComputedStyle` of every element compared property by property.

**States as data** (issue, point 4).

- `theme-states`: the state names, weakest first. Default: `:normal :read-only :hover :pressed :selected :focused :invalid :disabled`. `:normal` is first and always active.
- `theme-masks`: pairs `(masker masked)`: while MASKER is active, MASKED says nothing. Default: `:disabled` masks `:hover`, `:pressed`, `:focused`.
- `theme-styles`: facts `(component variant state property token)`, all keywords; VARIANT `:base` is the component itself. Default: 89 facts (`tests/fixtures/theme/styles.sexp`) for `:button` (variant `:primary`), `:field`, `:checkbox`, `:table-header`, `:table-cell`, `:table-row`, `:tab`, `:tree-item`, `:card`, `:badge` (variants `:info` `:ok` `:warn` `:error`), `:dialog`, `:toolbar-button`, `:link`. Properties: `:background :border :text :radius :height :padding :font-size :weight :tracking :outline :outline-width :outline-offset :ring :ring-width :opacity :brightness :accent :size :shadow :shade`. A property a component has no fact for is not drawn (a toolbar button has no background until hovered).
- **Checked against the sheet, not generated** (the issue allows either): `tests/fixtures/theme/selectors.sexp` names, for each component, variant and state, the rules of `canvas.css` that state it; a test requires each fact to appear there as a declaration whose value contains `var(--token)`. Four facts (a status badge's border, `currentColor` in the sheet) are listed as not in the sheet. Generating the rules would have changed their text and broken check 1.

**Which token applies** is decided by rules in logic-protocol (Datalog), not by code:

- `(component-style theme component &key states (variant :base))` → a plist of property and token name for the facts that win, properties in the order of the theme's facts for that component. STATES is the list of active states, in any order. An unknown component gives NIL, an unknown variant the base's style; a state the theme lacks is a `canvas-theme-error`.
- The rules: a state is *live* when active and not masked. A fact is a *candidate* when its component is the one asked for, its state is live, and its variant is `:base` or the one asked for. For each property the candidate of the asked variant wins over a base one, whatever their states (a pressed primary button stays accent); among those, the one whose state is latest in `theme-states`.
- `(theme-style-program theme)` → the logic-protocol program, built once per theme. Base relations: `(:style component variant state property token)`, `(:state-rank state n)` (n from 0), `(:masks masker masked)`, `(:active :normal)`. Derived: `(:live state)`, `(:applies component property token)`. `(theme-style-assumptions theme component &key states variant)` → the facts to pass as `:assume`: `((:component component variant) (:active state) …)`. A caller queries, explains (`logic-protocol:explain` → a proof of why a token applies) and adds rules of its own on a copy.
- Where the model and the sheet differ, the model is what a drawn widget follows: in a page a disabled field still darkens its border under the pointer and a disabled submit button loses its accent under it (filed as a defect of the sheet; not changed here, because that would change the look).

**A consumer's theme.** `(derive-theme base &key (name :custom) tokens styles)` → a new theme: a token of an existing name replaces it in place (the kind may not change: `canvas-theme-error`), a new name is added at the end; a fact with the component, variant, state and property of an existing fact replaces it, another is added at the end; states and masks are the base's; a name or a fact given twice in one call is a `canvas-theme-error`. `theme-stylesheet` has a method on `theme`: the octets of `canvas.css` with the token rules replaced by `(theme-token-css theme)`. So `(let ((*canvas-theme* (derive-theme *default-theme* :tokens …))) …)` serves and freezes a page in that theme, and `(theme-stylesheet *default-theme*)` is the committed file. `asset-sha256` and `asset-info` of `canvas.css` describe the sheet that is served under the bound theme, so a server's ETag changes with it. A theme made with `make-theme` alone must carry every token the sheet reads.

**Serialised form.** `(theme-document theme)` → a tree for json-protocol (alists and vectors, member order fixed); `(theme-json theme)` → its compact JSON text; `(parse-theme-json source)` → a theme (source as `json-protocol:decode` takes it). The text is stable: `tests/fixtures/theme/default-theme.json` is `(theme-json *default-theme*)`, and parsing then writing gives the same text.

```json
{"format":"canvas-theme","version":1,"name":"default",
 "tokens":[{"name":"bg","kind":"color","light":{"hex":"#ffffff","alpha":1},"dark":{"hex":"#111114","alpha":1}}, …],
 "states":["normal","read-only", …],
 "masks":[["disabled","hover"], …],
 "styles":[["button","base","normal","background","raised"], …]}
```

Names are the keywords in lower case. Values by kind: a colour `{"hex","alpha"}`; a length, number, weight, duration and em a number; insets an array of four numbers; a font an array of strings; a shadow an array of `{"x","y","blur","color"}`. `parse-theme-json` signals `canvas-theme-error` for a document that is not an object of format `canvas-theme`, a version other than 1, a missing member, an unknown kind, a value of the wrong shape, and a name that is not lower-case letters, digits and hyphens or is longer than 64 characters (checked before the name is interned); malformed JSON is json-protocol's condition. A number travels as a JSON number: every decimal a double holds (all of the default theme's) is read back exact, and writing, reading and writing again gives the same text; digits beyond a double's precision are lost. **The format commits no other end**: ui-wire and the Flutter shell do not read it in this release, and `version` is there so that it can change.

**Not in 0.11.0** (filed): style facts for menu, fieldset, details, code, separator, split, toolbar, status and key-value list, the remaining literals and the shapes the browser draws (checkbox, radio, range, progress) ([canvas-protocol#52](https://github.com/egao1980/canvas-protocol/issues/52)); the two disabled-and-hover cases where the sheet differs from the model ([canvas-protocol#53](https://github.com/egao1980/canvas-protocol/issues/53)); typed CSS values in css-protocol ([css-protocol#9](https://github.com/egao1980/css-protocol/issues/9)); exact decimals in JSON ([json-protocol#112](https://github.com/egao1980/json-protocol/issues/112)); review leftovers ([canvas-protocol#54](https://github.com/egao1980/canvas-protocol/issues/54)); what the ends that are not a browser still need ([cl-stack#1234](https://github.com/egao1980/cl-stack/issues/1234)).

**As built (0.11.0, published 2026-12-25).** 664 tests (607 before). The look: the test replaces each new `var()` by its token's text and gets the 0.10.0 rules character for character; a browser comparison of every computed property of 162 elements (the gallery plus one of each styled element), the 0.10.0 sheet against the new one, light and dark, found no difference in 311,040 values per scheme. The published suites of ui-protocol 0.9.1, ui-backend-webview 0.1.0, ui-backend-tui 0.1.0 and ui-backend-iup 0.1.2 pass against it. An independent review after the sealed tests passed led to the refusals and the immutability stated above (tests in `tests/theme-review-test.lisp`). SBCL on Windows only; no CI leg ran. Demo: [canvas, section 9](https://github.com/egao1980/cl-stack-demos/tree/main/harness/canvas).

### canvas-protocol 0.12.0 — draw lists (canvas-protocol#40)

**Why.** A backend that draws its own widgets, charts and diagrams ([ui.md, UI2](ui.md)) needs one description of a picture that every renderer reads the same way, a way to measure text without naming a text engine, and a way to say that a renderer draws it right. 0.12.0 adds the three. The owner's direction for the design: "use full power of Lisp, datalog, sat etc", and "steer towards recomposable dynamic applications and AI agent interaction". So a picture is plain data a program or an agent can build, print, compare and send; and whether a renderer is right is decided by stated rules over simple facts. On inexact comparison the owner asked that acceptance be decided by a stated logical "good enough" rule over simple facts (intervals), not by an ad-hoc number: that is the judge below.

**Not changed:** everything 0.11.0 exports, the HTML of every component, the chart model. The release adds exports and files `src/draw-*.lisp` to the one system and package `canvas-protocol` (nickname `canvas`) (*lane*). It adds one dependency, `datetime-protocol` (a cl-stack core protocol; the time ticks need it) (*lane*), and no third-party one.

Every choice below is the lane's reading of the issue (*lane*) unless it says "issue". The sealed tests are `tests/draw-*-test.lisp` with the reference rasteriser `tests/draw-oracle.lisp`. Where this text and a sealed test differ, the test is the contract.

**Numbers.** Coordinates and sizes are reals in one unit, the logical pixel; x grows to the right and y down. The constructors keep a number as given (`1/2` stays `1/2`): they do not round and do not make floats. A size (width, height, radius, stroke width, blur) is not negative. Angles are degrees; 0 points along +x and a positive angle turns towards +y, clockwise on screen.

**Colours and paints.** Everything is a list that starts with a keyword and is compared with `equal`.

| Export | Result |
|--------|--------|
| `(make-draw-color red green blue &optional (alpha 1))` | `(:rgba r g b a)`: sRGB channels, integers 0–255; alpha a real 0–1, not premultiplied |
| `(ensure-draw-color designator)` | the colour of a draw colour or a `theme-color` |
| `(make-linear-gradient x0 y0 x1 y1 stops)` | `(:linear-gradient x0 y0 x1 y1 ((offset colour) …))` |
| `(make-radial-gradient cx cy radius stops)` | `(:radial-gradient cx cy radius ((offset colour) …))` |
| `(make-fill-paint source &key (blur 0))` | `(:fill SOURCE :blur 0)`; SOURCE a colour or a gradient |
| `(make-stroke-paint source &key (width 1) (cap :butt) (join :miter) (miter-limit 4) dashes (dash-offset 0) (blur 0))` | `(:stroke SOURCE :width 1 :cap :butt :join :miter :miter-limit 4 :dashes nil :dash-offset 0 :blur 0)`, keys always in this order |
| `(ensure-paint designator)` | a paint as is; a colour or a gradient becomes a fill |

A gradient has at least two stops, offsets 0–1 that never decrease. Before the first stop and after the last the gradient has that stop's colour. Gradient points are in the coordinates of the operation that uses the paint. Caps: `:butt :round :square`. Joins: `:miter :round :bevel`; a miter longer than `miter-limit` times half the width is a bevel. `dashes` is NIL or an even number of positive reals (on, off, …). `blur` is the standard deviation of a Gaussian, 0 for none. Colours are mixed on the encoded sRGB values, as CSS and SVG do (*lane*): black at one half over white is 127.5 a channel, not 188.

**Text style.** `(make-text-style &key (families '("sans-serif")) (size 13) (weight 400) (slant :normal) (color black) decoration (align :start) (direction :ltr) max-lines ellipsis locale line-height)` → a property list with exactly these twelve keys in this order. `families`: a string or a list of strings, stored as a list. `weight`: an integer 1–1000. `slant`: `:normal :italic` (`:oblique` is refused: the sealed tests fix it). `decoration`: NIL, a keyword or a list of `:underline :overline :line-through`, stored in that order without repeats. `align`: `:start :center :end :left :right :justify` (the fixed measurer lays `:justify` out as `:start`). `direction`: `:ltr :rtl`. `max-lines`: NIL or a positive integer. `ellipsis`: NIL or a string. `locale`: NIL or a string. `line-height`: NIL or a positive real, a multiple of the size that replaces the measurer's own. `(validate-text-style style)` → STYLE, or `invalid-draw-list`. A changed copy needs no extra function: `(apply #'make-text-style :size 20 style)`.

**Path segments.** `(path-move x y)` → `(:move x y)`; `(path-line x y)`; `(path-quad cx cy x y)`; `(path-cubic c1x c1y c2x c2y x y)`; `(path-arc x y width height start sweep)` → `(:arc …)`: the part of the oval inscribed in the box from angle START through SWEEP degrees, joined to the current point by a line; `(path-close)` → `(:close)`. A path is a list of segments and starts with a move.

**Operations.** One constructor an operation; each answers a fresh list.

| Constructor | Operation |
|-------------|-----------|
| `(draw-rect x y width height paint)` | `(:rect x y w h PAINT)` |
| `(draw-rounded-rect x y width height radii paint)` | `(:rounded-rect x y w h (tl tr br bl) PAINT)`; RADII one real or four, clockwise from the top left |
| `(draw-oval x y width height paint)` | `(:oval x y w h PAINT)`, the oval inscribed in the box |
| `(draw-line x0 y0 x1 y1 paint)` | `(:line x0 y0 x1 y1 STROKE)`; a colour is a stroke of width 1; a fill is refused |
| `(draw-path segments paint &key (fill-rule :nonzero))` | `(:path SEGMENTS RULE PAINT)`; rule `:nonzero` or `:evenodd`; a fill closes every open part |
| `(draw-text string x y style &key width)` | `(:text string x y STYLE width)`; (x, y) is the top left of the layout box; WIDTH the wrap width or NIL |
| `(draw-image source x y width height &key source-rect)` | `(:image SOURCE x y w h SOURCE-RECT)`; SOURCE is the renderer's own object, compared with `equal` like the rest; SOURCE-RECT `(x y w h)` in the source's pixels or NIL for all of it |
| `(draw-shadow shape color &key (blur 0) (dx 0) (dy 0))` | `(:shadow SHAPE COLOR blur dx dy)`; SHAPE a rect, rounded-rect, oval or path operation, stored without its paint: the shape filled with COLOR, blurred, moved by (dx, dy) |
| `(draw-save)` `(draw-restore)` | `(:save)` `(:restore)`: the transform and the clip |
| `(draw-translate dx dy)` `(draw-scale sx &optional (sy sx))` `(draw-rotate degrees)` | `(:translate dx dy)` `(:scale sx sy)` `(:rotate degrees)` |
| `(draw-transform a b c d e f)` | `(:transform a b c d e f)`: x' = a·x + c·y + e, y' = b·x + d·y + f |
| `(draw-clip-rect x y width height)` `(draw-clip-rounded-rect x y width height radii)` `(draw-clip-path segments &key (fill-rule :nonzero))` | `(:clip-rect …)` `(:clip-rounded-rect …)` `(:clip-path SEGMENTS RULE)`: the clip becomes its intersection with the shape, taken in the coordinates of that moment |
| `(draw-layer opacity)` | `(:layer opacity)`: what follows, up to the matching `(:restore)`, is drawn as one picture and then put down at OPACITY. It also saves the transform and the clip. |

A transform operation applies to what follows it and is applied first to a point: after `(draw-translate 16 16) (draw-scale 2)` the point (1, 1) is drawn at (18, 18). Later operations paint over earlier ones.

**Draw lists.** A draw list is a list of operations. `(make-draw-list &rest items)` takes operations and lists of them, nested to any depth, drops NIL, and answers one validated flat list, fresh: it shares only image sources with its arguments. `(validate-draw-list draw-list)` → the list, or `invalid-draw-list`. A list is valid when every operation is `equal` to what its constructor builds from the same parts (so the canonical form is the only form), and saves, layers and restores balance: a restore with nothing open is refused at its index, an open save or layer at the index of the last one opened. `invalid-draw-list` is a `canvas-error` with readers `invalid-draw-list-index` (the position in the list; NIL from a constructor and for something that is not a list), `invalid-draw-list-operation` (the offending value) and `invalid-draw-list-reason` (a string). Every constructor signals it for a bad argument, an unknown key and an odd key list included; a circular or dotted list is refused, not followed.

Three functions read one operation:

- `(draw-operation-bounds operation &key (measurer (make-fixed-measurer)))` → `(x y w h)` in the operation's own coordinates, or NIL for a state operation. Geometry only: no stroke width and no blur. A path's box holds its points, control points and the whole oval of an arc. A text's box is the measurer's layout at its point, exactly as wide as the wrap width when it has one, also when a line sticks out of it. A shadow's box is the shape's, moved by its offset.
- `(draw-operation-placeholder operation &key measurer)` → a draw list that stands for it: the outline of its bounds, stroked 1 wide in the operation's first colour (an image: grey `(:rgba 128 128 128 1)`). A layer's placeholder is `((:save))`, so that its restore still matches; other state operations have none (NIL).
- `(draw-operation-features operation)` → the kind followed by those of `:linear-gradient :radial-gradient :dashes :blur` it uses: `(:rect :linear-gradient)`.

**Text measurement.** A measurer answers what text will occupy; the core lays out widgets with it and never draws to find out.

- Class `text-measurer`. `(measurer-capabilities measurer)` → a list of `:cluster-boxes` (`text-index-box`), `:hit-testing` (`text-index-at`), `:word-ranges` (`text-word-range`), `:bidi` (right-to-left runs); the default is NIL. `(measurer-supports-p measurer capability)`.
- `(layout-text measurer string style width)` → a `text-layout`. WIDTH is the wrap width, a positive real, or NIL for no wrapping. The protocol checks the arguments before any method runs: a STRING that is not a string or a bad WIDTH is a `type-error`; a bad STYLE is `invalid-draw-list`.
- Class `text-layout` with initargs `:measurer :string :style :wrap-width` and readers `text-layout-measurer`, `text-layout-string`, `text-layout-style`, `text-layout-wrap-width`.
- `(text-layout-width layout)`, `(text-layout-height layout)`, `(text-layout-baseline layout)` (of the first line, from the top), `(text-layout-lines layout)` → one property list a line, `(:start :end :x :y :width :height :baseline)`; START and END are string indices, each line starts where the one before ended, the first at 0 and the last ends at the length, unless `:max-lines` left lines out.
- `(text-index-box layout index)` → `(values (x y w h) direction)`: the box of the cluster that holds INDEX and `:ltr` or `:rtl`. INDEX runs from 0 to the length; the length answers the caret box at the end (width 0). Anything else is an error.
- `(text-index-at layout x y)` → `(values index second-half-p)`: the first index of the cluster at the point, and whether the point is in its far half (a caret goes after it).
- `(text-word-range layout index)` → `(values start end)` with start ≤ index < end; at the length both are the length.
- The default methods of the last three signal `text-measurement-unsupported` (a `canvas-error`; readers `text-measurement-unsupported-capability`, `text-measurement-unsupported-measurer`).
- `(release-text-layout layout)` frees what a native layout holds; the default does nothing and answers NIL. `(with-text-layout (var measurer string style &optional width) &body body)` lays out, runs BODY and releases, also on a non-local exit.

**Indices are Lisp string indices.** Every index above counts characters of the Lisp string, never UTF-16 code units. A measurer that sits on a UTF-16 engine converts with `(string-index-utf-16-offset string index)` and `(utf-16-offset-string-index string offset)`: a character above U+FFFF is two units; an offset between the two units of a pair answers that character's index; an index or offset out of range is a `type-error`. encoding-protocol 0.21.0 has no such conversion, so the two functions live here until it does (*lane*).

**The fixed measurer.** `(make-fixed-measurer &key (advance 1/2) (line-height 3/2) (ascent 1))` → a `fixed-measurer` (readers `fixed-measurer-advance`, `-line-height`, `-ascent`); the three are exact rationals, multiples of the font size (a float is a `type-error`). It needs no font, answers exact rationals when the size, the wrap width and the style's `:line-height` are rational, and is the same on every machine: tests and headless layout use it. It declares `(:cluster-boxes :hit-testing :word-ranges)`. Its rules:

1. The unit is the grapheme cluster, from the stack's Unicode library (`cl-stack-unicode`), never a private table. Every cluster is ADVANCE × size wide, whatever it is: a letter, a CJK character, a family emoji, a flag.
2. A cluster that holds a Newline ends its line and has no width. A text that ends with one, and the empty string, have an empty last line.
3. A word is a run of clusters that are neither a space (U+0020) nor a line end. With a wrap width, a line holds max(1, floor(width / advance width)) clusters. A word that does not fit on a line that already has one moves to the next line. A word longer than a line is cut between clusters. Spaces at the end of a line stay on it, are never moved down and add no width. Spaces at the start of the text are a line of their own when the first word does not fit after them: the word moves down and the first line is blank.
4. A line's width runs to its last word cluster. The layout's width is the widest line's; its height is the number of lines times the line height (the style's `:line-height`, else LINE-HEIGHT, times size); a line's baseline is ASCENT × size below its top.
5. `:align` `:center`, `:end` and `:right` move a line inside the wrap width, or inside the widest line when there is none. `:max-lines` cuts the lines after that many.
6. `:direction :rtl` signals `text-measurement-unsupported` with `:bidi`. Families, weight, slant, decoration, ellipsis and locale change nothing.

Worked example: `"hello big world"` at size 10 and width 40 (advance 5, 8 clusters a line) is three lines with `(start end width)` `(0 6 25) (6 10 15) (10 15 25)`, y 0, 15, 30, baselines 10, 25, 40; width 25, height 45; index 6 has the box `(0 15 5 15)`; the point (12, 20) is index 8; the word at 7 is 6–9.

**Rendering.** A renderer draws a draw list onto a target of its own kind.

- Class `draw-renderer`. `(render-draw-list renderer draw-list target &key &allow-other-keys)` is the one drawing entry. `(renderer-measurer renderer)` → the measurer whose layouts match what the renderer draws. `(renderer-unsupported-features renderer)` → a list of entries, each a feature (an operation kind or a paint feature, on every kind) or a list `(feature kind …)`, that feature on those kinds only; the default is NIL, and any other entry is a `canvas-error`, `:save` and `:restore` included since 0.13.0: a list without them no longer balances.
- `(render-unsupported renderer operation index &key feature)` is the one place that refuses an operation: every backend calls it and none writes its own restarts. It signals `unsupported-draw-operation` (a `canvas-error`; readers `unsupported-draw-operation-operation`, `-index`, `-renderer`, `-feature`; FEATURE defaults to the operation's kind) with two restarts and answers the draw list to draw instead: `skip-operation` → nothing (a layer: `((:save))`); `use-placeholder` → `draw-operation-placeholder` measured with the renderer's measurer; for `:clip-path` and `:clip-rounded-rect` the `:clip-rect` of their bounds; nothing when the renderer cannot draw what would stand in or (0.13.0) when its measurer cannot lay the text out. A clip that becomes nothing no longer cuts what follows it: the condition is always signalled first, and a handler for which that is not acceptable declines. The first restart is named `skip-operation`, not `skip` (*lane*): Rove exports `skip`, and a test package uses both.
- `(resolve-draw-list renderer draw-list)` validates the list and answers it with every operation that has one of the renderer's unsupported features replaced through `render-unsupported`. The kind of a shadow's shape counts as a feature of the shadow here, although `draw-operation-features` does not list it. A backend may call it first and then draw only what it knows.
- The recording renderer draws nothing and remembers: `(make-recording-renderer &key (measurer (make-fixed-measurer)) unsupported)` → a `recording-renderer` (UNSUPPORTED has the shape above; what it records and answers are copies); `render-draw-list` on it resolves the list, records and answers what it would have drawn; `(recording-renderer-calls r)` → `((target draw-list) …)` as given, oldest first; `(recording-renderer-operations r)` → one flat list of what was drawn; `(reset-recording-renderer r)` → R, empty. An invalid list signals and is not recorded.

**Conformance of a renderer: data and a judge.** No test framework is involved, so a backend runs it from its own tests, a demo or a REPL, on any target that can give pixels back.

- `(draw-conformance-cases &key (measurer (make-fixed-measurer)) (image #'identity))` → a list of cases, each `(:name keyword :width w :height h :draw-list … :probes …)`. There are 41 (the names are in `tests/draw-conformance-test.lisp`): shapes, strokes (caps, joins, dashes), paths (both fill rules, every segment kind), every transform and their order, save and restore, every clip and their intersection, a layer, alpha, gradients (two and three stops, the ends, radial), shadow, blur, text, images. Every case first fills its picture with opaque white, so every pixel is opaque. MEASURER is the renderer's: the two text cases put their probes where it says the text is, and since 0.13.0 a probe of a part of a glyph names it in `:about` (see *Text must be glyphs* below). IMAGE turns the description of a source image, `(:width 4 :height 4 :pixels ((r g b a) …))` with rows from the top, into the renderer's own source.
- `(run-draw-conformance render &key measurer image cases)` calls `(funcall render draw-list width height)` once a case; RENDER answers a function of a pixel's x and y that returns its red, green, blue and alpha as integers 0–255, row 0 the top. The result is the list of failures, each `(:case name :probe probe :refusals (…))`; NIL means the renderer conforms.
- A probe states what is measured and which rule judges it. No solid or mixed probe lies within 2 pixels of an edge, so antialiasing never decides (the reference picture is uniform that far around each).

The judge has five rules. Each turns a probe and the pixels into measured values and, for each value, an allowed interval with its reason:

| Rule | Probe | Allowed |
|------|-------|---------|
| `:solid` | `(:rule :solid :at (x y) :color (r g b))` | each channel within 1 of the colour (`:rounding`: an 8-bit value converted twice may be off by one) |
| `:mix` | `(:rule :mix :at (x y) :from (r g b) :to (r g b) :amount a)` | each channel from floor(e) − 1 to ceiling(e) + 1, e = from + a·(to − from) exactly (`:rounding`) |
| `:between` | `(:rule :between :at (x y) :from (r g b) :to (r g b))` | each channel from the smaller − 1 to the larger + 1 (`:between-stops`): a gradient may interpolate as it likes, but not leave its stops |
| `:ordered` | `(:rule :ordered :points ((x y) …) :channel :red :direction :increasing)` | each point not more than 1 back from the one before (`:not-before-previous`), and the last differs from the first by 3 or more (`:changes-more-than-rounding`) |
| `:ink` | `(:rule :ink :rect (x y w h) :background (r g b) :expect :some)` | the number of pixels in the rectangle that differ from the background by more than 1 in a channel: 1 or more for `:some`, 0 for `:none` (`:ink`). Text is judged this way: glyph shapes differ between engines, where well-known letters have ink and where they have none does not. |

Solid, mixed and between probes also require alpha 254–255 (`:opaque`). An answer whose first four values are not all integers 0–255 is refused with `:four-bytes`: the facts are `(:value id sample :bytes n)` and `(:allowed id sample :bytes 4 4 :four-bytes)` for the first such pixel. A malformed probe is a `canvas-error`.

The rules are a logic program, not code: `(draw-probe-facts probe pixels &key (id 0))` → facts `(:probe id)`, `(:value id sample channel value)`, `(:allowed id sample channel low high why)`; `(draw-judge-program)` → a `logic-protocol` program (built once, Datalog backend) that derives `(:refused probe sample channel value low high why)` when a value lies outside an interval, `(:failed probe)`, and `(:accepted probe)` for a probe with no refusal. `(judge-draw-probe probe pixels)` → `(values accepted-p refusals)`, each refusal `(:sample s :channel c :value v :low l :high h :why w)`. Because a verdict is a derivation, `logic-protocol:explain` answers why a probe was refused, and a later rule (a wider interval for a named backend, say) is one more rule and not a changed number.

The tests prove the judge without a GPU: the reference rasteriser passes every case, also one unit off in every channel; twenty-four deliberately wrong ones (ignores clips, swaps red and blue, flips the rows, ignores the transform, opacity on each operation of a layer and not on the whole, no dashes, wrong caps and joins, …) each fail the cases named for them.

**Text must be glyphs (0.13.0, [canvas-protocol#55](https://github.com/egao1980/canvas-protocol/issues/55)).** Up to 0.12.0 the text cases asked only for some ink in the measured box, so a box, an outline or a bar passed. Now `:text` draws "Hg" at size 16 and `.` `'` `L` `O O` at size 32, `:text-wrap` "hello hello" on two lines, and `:ink` probes ask where these letters have ink and where they have none. Heights are font sizes above the baseline, widths parts of the measured width:

| Text | Must have ink | Must be empty | What it catches |
|------|---------------|---------------|-----------------|
| `.` | below 1/5 | above 3/10 | a box, a frame, a hatch; with `'`, any picture that is the same for both |
| `'` | above 2/5 | below 3/10 | the same |
| `L` | left half above 2/5, right half below 1/5 | right of 7/10 above 3/10 | a box or frame around the glyph's ink, mirrored glyphs |
| `O` (twice) | left 2/5 at 1/4–9/20, right 1/5 at 2/5–3/5 | the middle fifth at 3/10–2/5 | one shape for every letter (it has ink where `L` has none), filled counters |
| `O O` | the second `O` where it was measured | the space, 1/20 of the size clear of each `O` | glyphs closer or wider than measured, a mark for a space |
| `hello`, each line | "hell" above 3/5, "o" below 1/2 | "o" above 13/20, from 1/10 of its width | patterns and the wrong glyph on a wrapped line |

As before, every line of "Hg" and "hello hello" has ink, and none lies farther than half the font size outside the bounds. Empty zones are cut to whole pixels and inked ones grown, so antialiasing and hinting do not decide; an inked and an empty zone never share an edge, or a rule one pixel high on it would satisfy both. The zones are a table in `src/draw-cases.lisp`; the judge and its five rules are unchanged. The pictures grow when a measurer's text needs more room. Checked with real text: canvas-backend-impeller 0.1.0 passes, and so do 28 of 30 other fonts, weights and slants through it (not Impact, whose `O` has a 2-pixel slit, nor bold italic Times); the cases ask for upright regular text. A renderer that knows the shapes of these letters and draws no others still passes. As built: 1072 tests (1016 before), SBCL on Windows only, no CI leg ran.

**Conformance of a measurer.** `(measurer-conformance-samples)` → an alist of nine fixed strings: `:latin`, `:cyrillic`, `:cjk`, `:arabic`, `:emoji-family` (a ZWJ family between two letters), `:emoji-flag`, `:emoji-skin-tone`, `:astral` (a character above U+FFFF), `:multiline`. `(run-measurer-conformance measurer &key (style (make-text-style)) samples)` → failures `(:sample name :property keyword :detail string)`, NIL when the measurer conforms. It checks only what the measurer declares:

| Property | Statement | Needs |
|----------|-----------|-------|
| `:positive-size` | a non-empty text has a positive width and height | — |
| `:lines-partition` | unwrapped, at half and at a quarter of the unwrapped width, but never narrower than the widest grapheme cluster measured alone, the lines cover the string in order without gap or overlap; what a measurer does with less room than one cluster is not specified | — |
| `:narrower-not-fewer` | a narrower width never gives fewer lines | — |
| `:boxes-inside` | the box of every index that is not white space lies inside the layout | `:cluster-boxes` |
| `:cluster-atomic` | every index inside one emoji cluster answers one box, and its neighbours another | `:cluster-boxes` |
| `:lisp-indices` | around an astral character the indices are string indices: boxes advance index by index, the length answers a box, the length + 1 is an error | `:cluster-boxes` |
| `:hit-round-trip` | the centre of an index's box hits an index with the same box | `:hit-testing` |
| `:word-range` | the word of every index contains it and lies in the string | `:word-ranges` |
| `:direction` | index 0 of the Arabic sample is `:rtl`, of the others `:ltr` | `:bidi` for Arabic |

The fixed measurer passes; the tests hold a measurer with each defect (UTF-16 offsets, boxes outside, split clusters, lines with gaps, fewer lines when narrower) to the property that catches it.

**Charts as draw lists.** `(chart-draw-list chart &key (measurer (make-fixed-measurer)) (theme *default-theme*) (scheme :light))` → the draw list of a chart of the existing model, for `:line`, `:bar`, `:scatter` and `:histogram` charts and the series marks `:line :scatter :step :area`. `(chart-draw-parts chart &key measurer theme scheme)` → the same picture in parts: `(:size (w h) :plot (x y w h) :title ops :x-axis ops :y-axis ops :series (ops …) :legend ops :x-ticks … :y-ticks …)`, one draw list a series, ticks as `(value label position)`. The draw list is the title, the x axis, the y axis, each series in order and the legend. A renderer that wants hit testing or animation of a series uses the parts.

- Domains, ticks, bands, bins and marks follow the rules canvas-backend-svg 0.2.0 documents, with one difference: **nothing is rounded**. Every coordinate is a rational (on a log axis the double is converted with `rational`), so two series or two renderers agree exactly.
- Layout: left margin 56 (72 with a y label), right 16, bottom 40 (56 with an x label); top 16, 40 with a legend, lower by 8 plus the title's measured height when there is a title. The plot is at least 1 by 1.
- Title: centred on the width, 8 below the top; the theme's `:font`, `:text`, `:weight-bold`, `:fg`. Tick labels: `:font`, `:text-s`, `:muted`. Axis labels and legend names: `:text-s`, `:fg`. Axis lines and tick marks: stroke 1 in `:line`.
- X axis: the line along the bottom of the plot; a tick: a mark 6 long below it and its label centred under it, 8 below the axis; the axis label centred under the plot, its bottom 4 above the chart's. Y axis: the line at the left; a tick: a mark 6 long to the left and its label ending 9 left of the axis, centred on the tick; the label turned a quarter (`save`, `translate 16 middle`, `rotate -90`, text centred on the origin, `restore`).
- Marks: a line is one stroked path, width 2, round caps and joins, then, with markers, an oval of radius 3 a point; one point has no line and always its marker. A step holds each value until the next x. An area is first a closed path down to the base in the series colour at alpha 1/4, then its line. Scatter: an oval of radius 4 a point. Bars and bins: rects from the base.
- Legend (the model's rule: `T`, or `:auto` with more than one series): from the plot's left edge, per series a 10 by 10 swatch in its colour centred on the name's line, the name 4 right of it, the next entry 16 after the name; the row starts 6 below the top (below the title).
- Series colours: `*chart-palette*` in series order, round again after eight; in the dark scheme the palette's black is `#E6EDF3`. A series' own colour must be `#rrggbb`; anything else (a CSS colour name) is `invalid-chart` with field `:series`: a draw colour is numbers (*lane*).
- `nice-ticks`, `log-ticks`, `time-ticks`, `format-number`, `format-tick`, `format-log-tick`, `format-time-tick` and `format-time` **move here from canvas-backend-svg**, with the same names, lambda lists and answers; its tick and scale tests are ported (`tests/draw-ticks-test.lisp`, `tests/draw-scale-test.lisp`). canvas-backend-svg re-exports them in its next release (filed there).

The chart tests are structural: the list is valid and `equal` on every call, what is drawn where and in which colour, every mark inside the plot, bar heights in the exact ratio of their values, tick labels equal to `format-tick` of `nice-ticks`. There is no golden picture.

**Needs from the stack.** The fixed measurer's clusters need `unicode-protocol` break positions that are string indices. `unicode-protocol` 0.2.1 answers UTF-16 offsets and stops at the string's length, so the text after an astral character is lost (`"a😀bc"` gives `(0 1) (1 3) (3 4)`). That is fixed in unicode-backend-icu 0.2.1 (unicode-protocol 0.2.2), and cl-stack-unicode 0.1.1 carries the floors; canvas-protocol requires cl-stack-unicode 0.1.1 and does not carry a conversion around it.

**Not in 0.12.0:** animation; hit testing of shapes; a retained scene graph; re-expressing canvas-backend-svg through draw lists; any pixel renderer (the Impeller one is the next slice); ellipsis and decoration geometry in the fixed measurer; bidirectional text in it.

**As built (0.12.0, published 2026-12-25).** 1016 tests (664 before): 268 sealed for the draw lists and 84 after an independent review (`tests/draw-review-test.lisp`), which led to the per-kind unsupported entries, the wrap floor of the measurer conformance, the `:four-bytes` refusal, the copies and the refusals stated above. Floors: cl-stack-unicode 0.1.1 (break positions as string indices), logic-protocol 0.9.0 and logic-backend-datalog 0.8.1 (what the judge was tested on), datetime-protocol 0.1.3. The text cases passed a renderer that draws a box for text until 0.13.0 ([#55](https://github.com/egao1980/canvas-protocol/issues/55)). Open: a renderer cannot declare a refusal of its own ([#57](https://github.com/egao1980/canvas-protocol/issues/57)); canvas-backend-svg still defines the eight tick and format functions ([canvas-backend-svg#8](https://github.com/egao1980/canvas-backend-svg/issues/8)). SBCL on Windows only; no CI leg ran. First renderer: canvas-backend-impeller 0.1.0 ([ui.md, UI2](ui.md)); demo: [ui-impeller-canvas](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-impeller-canvas).

### canvas-protocol 0.14.0: style facts for the remaining components

Published 2026-12-26 ([PR 60](https://github.com/egao1980/canvas-protocol/pull/60), [#52](https://github.com/egao1980/canvas-protocol/issues/52)). The default theme has style facts for 49 components: 324 facts and 104 tokens (13, 89 and 54 before). The old ones are unchanged and first, and `canvas.css` keeps the rules of 0.10.0. 1073 tests. First user: ui-backend-impeller ([ui.md, UI3](ui.md#ui3-as-built-ui-backend-impeller-010)); what it still misses is [#73](https://github.com/egao1980/canvas-protocol/issues/73).

### canvas-protocol 0.15.0 — chords, script-src, engels, clean-up

Published 2026-12-26 ([PR 64](https://github.com/egao1980/canvas-protocol/pull/64)). 1104 tests on SBCL 2.6.11.

- **Chords.** `Mod` is Meta on Apple platforms and Ctrl elsewhere; it stays in the chord and `resolve-key-chord chord :apple|:other` settles it. `key-sequence` is a separate type, chords with single spaces between. `key-event-chord` writes a chord from an event. `vectors/key-chords.json` holds the event and match vectors for every view end; the page script runs them too.
- **CSP.** Inline scripts, event attributes and `javascript:` URLs follow `script-src` as styles follow `style-src`, 36 cases checked in Chrome. The policy is `*csp-inline-policy*`. `el` still refuses to build a script.
- **Theme.** The system `canvas-protocol/engels` has the `:engels` theme. The default stays the theme of canvas-protocol: it is what drawn backends read (H4h-0b said otherwise).
- **HTML.** `safe-html` reads through `stack-html:parse`; html-backend-plump is needed when the text has a tag.
- **Refusals.** `skip-operation` and `use-placeholder` are functions. A renderer names a feature it cannot draw with `renderer-operation-unsupported-feature`.
- **Smaller.** `sse-swap` takes a list; `coerce-param` choices are `:choice :choices`, with `:test`; `component-missing-options`.

### canvas-protocol 0.16.0 — chart kinds and grids (canvas-protocol#22)

Published 2026-12-26 with canvas-backend-svg 0.3.0. 1128 and 49 tests on SBCL 2.6.11. Demo: [cl-stack-demos `harness/canvas`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/canvas), section 10.

- `:stacked-bar`: points as for `:bar`, negative values below 0, a linear y axis.
- `:box`: points `("name" . samples)`. Quartiles as NumPy's default, whiskers to 1.5 times the box, outliers as dots.
- `:heatmap`: one series, points `(("x" . "y") . value)`; `:color-axis` is the scale of `*chart-sequential-palette*` (viridis).
- `make-chart-grid charts :columns :title :share-x :share-y`: a shared axis has one domain, set as `:min` and `:max` of each chart, so every backend draws the same. `render` gives a figure, `chart-grid-draw-list` one draw list.
- For a backend: `chart-categories`, `chart-stacks`, `box-summary`, `chart-color-scale`.
- json-protocol's built-in backend is used; json-backend-jzon is no longer a dependency.
- canvas-backend-svg takes its tick and label functions from canvas-protocol and exports them again.
- Open: PNG and PDF files ([canvas-protocol#66](https://github.com/egao1980/canvas-protocol/issues/66)).

### canvas-backend-svg 0.4.0 — long category names (canvas-backend-svg#2)

Published 2026-12-27. When a category is wider than its band, the x labels are tilted by 45 degrees and the plot gives them room; what still does not fit is cut, with the whole name as a tooltip. Charts whose labels fit are unchanged. Text still shrinks when a page scales a wide chart into a narrow column: `:width` is the answer today ([canvas-protocol#74](https://github.com/egao1980/canvas-protocol/issues/74)).

### canvas-backend-svg 0.5.0 — a chart as one SVG file (canvas-backend-svg#6)

`(chart-document chart &key id (theme *default-theme*) (scheme :both))` → the text of an SVG document that needs no page, to be written as UTF-8. It is the picture of `render-chart`, not a second drawing, with what a page would add: the namespace, a size, the surface (`:bg`), the text colour (`:fg`), the font, the series colours, and the title drawn above the chart (the file is higher by 8 + 24 pixels a line).

- `:scheme` `:light` or `:dark`: attributes only. `:both`: the same as `:light` plus one `<style>` with a `prefers-color-scheme: dark` rule, whose selectors start with the chart's id. A series' own colour is kept in both.
- No script, link or outside reference. xml-protocol writes it; a character that XML cannot hold becomes U+FFFD. The same arguments give the same text. `render-chart` is unchanged.
- Demo: [cl-stack-demos `harness/canvas/svg`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/canvas/svg).

### canvas-protocol 0.17.0 — the password field (canvas-protocol#71)

Published 2026-12-26. Demo: [cl-stack-demos `harness/canvas`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/canvas), section 12.

- `(text-input name … :secret t)`: `<input type="password" name [placeholder] autocomplete="current-password" …>`. No output has the value: page, fragment, SSE event, frozen page, or the form drawn again after an error. The constructor does not keep it, so `input-value` is NIL.
- `:autocomplete` is `:current-password` (the default), `:new-password` or `:one-time-code`; only with `:secret`. Readers `input-secret-p`, `input-autocomplete`.
- `(textarea … :secret t)` is a `canvas-error` that names `text-input`: HTML has no password form of a textarea.
- `:type` in `:attrs` is a `canvas-error` on every control that writes its own type (the inputs and `submit-button`). It was written twice, and a browser keeps the first. So are `:value` and `:autocomplete` in the `:attrs` of a secret field. The report never shows the value.
- The other attributes a component writes itself are still written twice when `:attrs` repeats them.

### canvas-protocol 0.18.0 — what floats, selects, opens and drags (canvas-protocol#77)

- `canvas.css` has rules for `popover`, `role="listbox"` and `option`, a tree row (`data-row`, `data-marker`), the active row (`data-active`), check marks of menu items, the menu of a menu bar, the `role="separator"` of a `data-split`, `aria-disabled`, `aria-busy` and the place of a drop (`data-drop`). They came from the sheet of ui-backend-webview 0.6.0. No new token.
- `data-switch` on a `role="switch"` input draws it as a switch. Without it the input looks as before.
- **`hidden` hides.** Until now the `display` of a stack, `section`, `form`, `article`, `fieldset`, button or text field won over it.
- **Verification.** The old and the new sheet in headless Chrome, light and dark: the gallery, a page of the other components, the pages of `harness/canvas` and markup by hand have the same computed styles on every element. The sealed look test has one more entry, approved by the owner on 2026-12-27.

### canvas-protocol 0.19.0, canvas-backend-svg 0.6.0 — horizontal bars (canvas-protocol#80, canvas-backend-svg#13)

Published 2026-12-27. 1164 and 66 tests on SBCL 2.6.11. Three arguments of `make-chart`; without them every chart whose labels fit is as before.

- `:orientation :horizontal` for `:bar` and `:stacked-bar`, else `invalid-chart :orientation`. The y axis has the categories, the first at the top; the x axis has the values with its scale, bounds, ticks and format, and starts at 0 as standing bars do. Series of a category lie below each other. Without `:height` the chart is as high as its rows need: 26 a category, 18 more for each further series of `:bar`.
- Names at the left take up to two fifths of the width; a longer one ends in `…`. In SVG the whole name is its tooltip, in a draw list it is in the `:y-ticks` of `chart-draw-parts`.
- `:value-labels t` for the two kinds of bars: the value at the end of each bar, the total of each side of 0 for a stack, in the format of the value axis. The value axis leaves room for them. All are left out where they would lie on each other.
- `:value-lines t` for every kind but `:heatmap`: a line through the plot at each tick of the value axis, behind the marks.
- `make-chart-grid :share-x t` gives horizontal bars one value scale; `:share-y` is refused, their y axis is categorical.
- For a backend: `chart-orientation`, `chart-value-labels`, `chart-value-lines`, `chart-value-axis`, `chart-bar-labels` → `(index category value text)`; `chart-categories` has the names of horizontal bars as its second value.
- **A backend that cannot says so.** `chart-backend-capabilities` is `()` unless a backend has a method; `render-chart` refuses a chart that needs `:horizontal-bars`, `:value-labels` or `:value-lines` from a backend that does not name it: `invalid-chart`, "the chart backend X does not draw horizontal bars". `chart-node` has the restart `use-value` for another backend. What draws a `chart-draw-list` (canvas-backend-impeller) needs no change, and a frozen page has what the SVG backend draws. The terminal has no charts at all.
- **No tick label is cut at the edge** (SVG and draw lists): an x label that would be is moved inwards, wide values at the ticks of the y axis push the plot to the right, half of the width at most. A chart whose labels fit has the same bytes as before.
- Demo: [cl-stack-demos `harness/canvas/svg`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/canvas/svg).

### canvas-protocol 0.20.0 — the key functions in a page (canvas-protocol#82)

`canvas-keys.js` puts its two pure functions on the frozen object `canvasKeys`, for a page with a script of its own that handles keys. Neither listens nor sends an event.

- `canvasKeys.chord(event)` is the chord of a DOM `KeyboardEvent`, or `null`: `key-event-chord` in a page. It does not look at `isComposing` or `defaultPrevented`; the caller does.
- `canvasKeys.resolve("Mod+s")` is `resolve-key-chord` for the platform the page runs on.
- Both agree with `vectors/key-chords.json` on five platforms. Nothing else in the file changed.

### canvas-protocol 0.21.0, canvas-backend-svg 0.7.0 — a draw list in a page (canvas-protocol#85, canvas-backend-svg#16)

Published 2026-12-27. 1214 and 94 tests on SBCL 2.6.11, and the draw conformance cases as pixels in a headless browser. First user: [ui-backend-webview 0.10.0](ui.md#drawings-in-a-page).

- **canvas-protocol** has the place for a backend, as it has for charts: `*drawing-backend*`, `drawing-backend`, the generic function `render-drawing`, and `(drawing-node draw-list &key backend width height id image-href)` → a node. Without a backend: `drawing-backend-missing`.
- **`(draw-list-bounds draw-list)`** is the rectangle a list draws in, with transforms, clips, layers and the width of strokes.
- **canvas-backend-svg** registers `svg-drawing-backend` when it is loaded and writes inline SVG: no script, no style, no address of its own. Its ids differ between the drawings of a page.
- **A unit is a CSS pixel.** There is no `viewBox`: in less room a drawing is cut. Without `:width` it takes the width there is.
- **Images** need `:image-href`, a function from a source to an address: a path on the same server, or raster data in base64. Without it, and for right-to-left text, `unsupported-draw-operation`.
- **Text** is broken into lines by the fixed measurer and drawn in the browser's font, so its width can differ from other renderers.
- 2000 operations: 75 ms, 184 KB.

## H4h-0b — theme (locked; contract when the run starts)

| Decision | Choice |
|----------|--------|
| **LASS** | Imported into cl-stack-systems unmodified (third party). No fork |
| **css-protocol** | A new `egao1980/css-protocol`: stylesheet values (rules, declarations, media queries), units with arithmetic, colour values and functions (mix, lighten/darken, contrast), `:include` of rule sets, serialize. `css-backend-lass` compiles LASS forms to it. classie's helpers move here, and classie becomes a thin consumer or is retired |
| **engels** | `egao1980/engels` gets `.asd` `:cl-repo` metadata and the canned CI, builds its CSS through css-protocol, and ships the sheet as bytes |
| **canvas-protocol minor** | A `theme-stylesheet` `(eql :engels)` method (depends on engels), and `*canvas-theme*` defaults to `:engels` (as built in 0.15.0: the method is in the system `canvas-protocol/engels` and the default is not changed). The asset name `canvas.css` and the function API are unchanged. The placeholder theme stays for zero-dependency use |

## H4h-1 — canvas-backend-svg 0.1.0 (locked; contract when the run starts)

| Decision | Choice |
|----------|--------|
| **Output** | `render-chart` → an html-protocol `<figure data-chart="<kind>">` holding an inline `<svg role="img" aria-labelledby>` with `<title>` + `<desc>`, and a `<figcaption>` when titled. `viewBox`, integer-rounded coordinates (fixed decimals), stable element and attribute order: **byte-deterministic** |
| **Scales** | linear, log (base 10; decade ticks), time (universal-time; ticks on calendar units). Nice-number ticks (1-2-5 × 10ⁿ, Heckbert). Axis min/max are honoured, and auto-padded otherwise |
| **Marks** | line (polyline per series), scatter (circles), bar (grouped, categorical x), histogram (`bins` equal-width; counts) |
| **Text** | Axis labels, tick labels via `axis-format`, and a legend when there is more than one series (or `:legend t`). All text is escaped through html-protocol. Tooltips are a `<title>` on each mark (series labels or `x, y`) |
| **Colour** | `*chart-palette*` in order. A series `color` overrides it. Axes and text are in `currentColor`, so light/dark themes work without JS |
| **No JS** | No scripts, no event attributes, no `style` attributes (presentation attributes only). It passes `csp-violations` |
| **Tests** | golden SVG per kind, tick tables (`nice-ticks`), log/time ticks, escaping of hostile titles/labels, determinism, `role`/`title`/`desc` present, CSP scan clean, freeze keeps the SVG |

## H4h-1b — rpc-backend-htmx 0.1.0 (locked; contract when the run starts)

htmx **is** RPC: a canvas function is a method, and an htmx request is a call. So it is an rpc-protocol transport + codec. The same handler table is reachable over JSON-RPC (`rpc-protocol-json`) for tests, ACP clients and agents that check fragments without a browser. `rpc-backend-http` cannot be reused: it is JSON-RPC over POST only (`rpc-backend-http/src/backend.lisp:129`).

| Decision | Choice |
|----------|--------|
| **Modes** | `hx-get` / `hx-post` → `:call-response`. `hx-swap="none"` + `HX-Trigger` events → `:notify`. The htmx SSE extension → `:call-stream`, one HTML fragment per event, named by its SSE event name |
| **Codec** | `htmx-codec` (an `rpc-codec` subclass). The method comes from the path (`…/<package>::<name>`, percent-decoded). The params come from the query string or the urlencoded / multipart form, as a keyword → string plist. Names are never interned (revised by [rpc-backend-htmx#2](https://github.com/egao1980/rpc-backend-htmx/issues/2), 0.3.0; interning let any client grow the KEYWORD package without bound). A name maps with `find-symbol` in KEYWORD, and must be a key of the handler's key set, which is its lambda list's `&key` names, or `:params` declared in the handler table (`&allow-other-keys`, or `:params t`, takes any key that maps; a name that maps to no keyword is dropped for it). Any other name is a 400. A canvas with no parameters takes none. At most `max-params` fields per request (default 1000; 413). Request metadata: `HX-Request`, `HX-Target`, `HX-Trigger`, `HX-Trigger-Name`, `HX-Current-URL`, `HX-Boosted`. The result is an html-protocol tree (anything `render` accepts once canvas is loaded), serialized with escaping, `text/html; charset=utf-8`. Response metadata (the canvas `htmx-response-headers` alist) → `HX-Trigger`, `HX-Retarget`, `HX-Reswap`, `HX-Redirect` … headers |
| **Errors** | A condition maps to a status code (`rpc-method-not-found` 404, `rpc-invalid-params` / `canvas-coercion-error` 422, others 500) plus `HX-Retarget` / `HX-Reswap` pointing at an error fragment (default target `#canvas-error`, `innerHTML`). The fragment is escaped text of the report, with no backtrace |
| **Server** | A Clack app via `backend-rpc-serve` / `backend-rpc-serve-stream` on http-server-protocol. The handler table (method name → function) **is the allowlist**, and anything else is a 404. GET for `:call-response` reads, POST for forms. No CORS. `HX-Request` absent on GET → the fragment wrapped in canvas `page` (with `rpc-backend-htmx/canvas`) |
| **SSE** | `text/event-stream` through sse-protocol, in the shape the htmx SSE extension expects (`event: <name>` + `data:` lines of the fragment). Keepalives come from sse-protocol. Close on stream end |
| **Resolver** | `rpc-backend-htmx/canvas` (a separate system, so the core does not wait for canvas-protocol): `htmx-resolver` implementing `resolve-canvas-url` (method → URL under the server's mount prefix) and `resolve-asset-url` (the server's asset route serving `asset-bytes`) |
| **Client (tests)** | `htmx-client` calls a method the way a browser would (GET/POST, `HX-*` request headers, form encoding) and returns the status, the headers and the parsed fragment. It reads an SSE stream as `(event . fragment)` pairs |
| **Tests** | codec round trips (path → method, query / urlencoded / multipart → params, headers → metadata), each mode end to end through the Clack app with the test client, allowlist 404, error mapping (status + retarget + escaped fragment), response headers from data, SSE framing as htmx expects, page vs fragment by `HX-Request`, the same handlers over JSON-RPC give the same fragments, the canvas resolver round trip (URL it builds → codec → same method + params) |

### rpc-backend-htmx 0.5.0 — visitor sessions and request context (S1, implemented)

This is slice S1 of [session.md](session.md#s1-rpc-backend-htmx-050-rpc-backend-htmx19-15), and the decisions are locked there. The contract is [rpc-backend-htmx#22](https://github.com/egao1980/rpc-backend-htmx/pull/22) (draft). For this brief:

| Decision | Choice |
|----------|--------|
| **Sessions** | `:sessions` on `make-htmx-transport`, `make-canvas-htmx-transport` and `htmx-app` is NIL, T or a session-protocol `session-manager`. NIL is the default on both transports, so 0.4.0's responses are unchanged byte for byte. The layer is S0b's `session-handler` on middleware-protocol. Canvases read the visitor's session with `htmx-session` / `htmx-session-value` like any handler |
| **Gate and CSP** | The rules are unchanged and the order is fixed: CSP outermost, then the token gate, then sessions. The gate runs first: an unauthenticated request never begins a session or has its body read. The CSP header is on every response (the gate's 303 and 403, the cross-origin 403, streams, assets) and stays the last header, after a session's Set-Cookie. The gate's cookie (`canvas-token`, SameSite=Strict, the run's secret) and the session cookie (`sid`, SameSite=Lax, the visitor's id) coexist. One name for both is an error at `htmx-app`. The gate and the CSP stay closures until rpc-backend-htmx#20 |
| **Assets** | The asset route gets no session: no store read, no Set-Cookie |
| **CSRF** | With sessions on (every app since 0.9.0, below), an unsafe request from another origin is a 403 (`htmx-cross-origin`), checked with Sec-Fetch-Site and then Origin against Host (Go's `CrossOriginProtection`). htmx requests are same-origin (`selfRequestsOnly`), so canvases are unaffected |
| **Request context** | `htmx-message-client-address` (`:trusted-proxies`, the right-most untrusted `X-Forwarded-For` hop) and `:last-event-id` in the metadata for a reconnecting `:call-stream` |

### rpc-backend-htmx 0.8.0: per-app context (implemented)

[rpc-backend-htmx#35](https://github.com/egao1980/rpc-backend-htmx/issues/35). Handler entries are global symbols, and a `:call-stream` writer runs after the app returned, so a binding around the app cannot carry per-app state.

| Decision | Choice |
|----------|--------|
| **Option** | `:context` on `htmx-app` and on `jsonrpc-handler`: any object, default NIL, never checked or copied (the same `eq` object on every request) |
| **Reader** | `(htmx-context)`, or `htmx-message-context` of `*htmx-request*`. NIL outside a request or when the app has none |
| **Scope** | The context belongs to the app, not the transport or the table: two apps over one transport and one table each see their own. It travels on the message, so every mode reads it: `:call-response`, `:notify`, a plain GET, function handlers, the `:call-stream` writer and JSON-RPC. Behind the token gate and sessions too |
| **Demo** | [`harness/htmx-context`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/htmx-context) |

### rpc-backend-htmx 0.9.0: the cross-origin check in every app (implemented)

[rpc-backend-htmx#42](https://github.com/egao1980/rpc-backend-htmx/issues/42). Until 0.8.0 the check ran only with sessions on. The default app ran a handler for a form posted by any web page. Behind the token gate, a page on another port of the same host or on a sibling subdomain could post with the gate's cookie: `SameSite=Strict` stops other sites, and those are the same site.

| Decision | Choice |
|----------|--------|
| **Default** | On in every app. The order is CSP, token gate, cross-origin check, sessions, handler |
| **Option** | `:trusted-origins` on both transports and `htmx-app`: NIL (default), a list of origins (`"https://app.example"`), or `t` for no check |
| **Not checked** | A GET that is a navigation (a link, `window.open`). A handler that changes something declares `:methods (:post)`. Other GETs are checked since 0.11.0, below. A request with neither `Sec-Fetch-Site` nor `Origin` (not a browser) passes |
| **Page state** | None. A POST to the handler of a disabled or hidden button runs it; the handler checks for itself. Options: [canvas-protocol#69](https://github.com/egao1980/canvas-protocol/issues/69) |
| **Demo** | [`harness/htmx-context`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/htmx-context), sections 6 and 7 |

### rpc-backend-htmx 0.10.0: a rebound name (implemented)

[rpc-backend-htmx#45](https://github.com/egao1980/rpc-backend-htmx/issues/45). A page whose name resolves to 127.0.0.1 ran every handler of an app without a token, GET and POST. Now a loopback peer must ask for `localhost`, `127.0.0.1` or `[::1]`, else 403 (`htmx-host-not-allowed`). `:allowed-hosts` on both transports and `htmx-app` lists other names; `:any` turns it off. Behind a proxy on the same machine that passes the public Host, list that name. The rules are [middleware-cross-origin](middleware.md)'s.

### rpc-backend-htmx 0.11.0: GET from another page (implemented)

[rpc-backend-htmx#43](https://github.com/egao1980/rpc-backend-htmx/issues/43). `<img src="http://127.0.0.1:8080/rpc/delete?id=1">` on any page ran a handler that answers GET.

- **`:notify` entries take POST only** by default (`:methods (:post)`): they have no answer to show, so they exist for their effect. An `hx-get` to one needs `:methods (:get)`, or better `hx-post`. Other modes keep GET and POST.
- **A cross-origin GET that is not a navigation is a 403** (`htmx-cross-origin`): `<img>`, `fetch`, a stream or a WebSocket from another origin or port. Links and `window.open` work.
- **Assets stay public:** `htmx-public-paths` (a generic function on the transport, default `()`) lists the paths other sites may load; the canvas transport adds its asset prefix.

## H4h-2 — harness server (later, cl-stack-code with H8d-1)

What the harness server does:

- **Routing.** `/canvas/<session>/<package>::<name>` via an rpc-backend-htmx server mounted on the H8d-1 web server.
- **Handlers** forward to the session image over repl-protocol. The function must be in the session's canvas allowlist.
- **Per-run token.** The one-time URL carries a single-use bootstrap token. It is exchanged once (then 403) for a separate session secret from the CSPRNG (secrets-protocol, ≥ 128 bits) in an HttpOnly, SameSite=Strict, Path=/ cookie, never Secure on a plain-http loopback bind, and a 303 to the URL without the token. URLs leak (history, Referer, logs), so the cookie never holds the URL's value (rpc-backend-htmx 0.3.0 `:token`, #4).
- Origin check, loopback bind.
- **Headers.** `Content-Security-Policy: default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self' data:; connect-src 'self'; frame-ancestors 'none'`.
- **Tools.** `canvas_open` (URL for a function + args), `canvas_freeze` (write the frozen file), `canvas_snapshot` (the fragment as text for the model), `canvas_list` (the allowlisted canvases).
- The same handlers over JSON-RPC for ACP clients.

---

## Not in H4h

- A JS widget runtime, client-side state, websockets (CLOG's route), a notebook format.
- `hx-on`, trigger filters, `js:` values and inline scripts, ever (CSP).
- Server-side `HX-Request` handling in canvas-protocol (it is the codec's).
- Image/file uploads in forms (multipart parsing is H4h-1b; an upload component is later).
- Vega-lite and other chart backends (the GF is open).
- htmx 4 (re-evaluate when it is npm `latest`; the SSE extension semantics change).
