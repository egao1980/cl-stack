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
- The decision is the policy-protocol policy `*style-src-policy*`. Script kinds do not read the policy.
- Reference: headless Chrome's `securitypolicyviolation` events on 31 frozen cases (`tests/fixtures/csp-style`, generator included): 31 of 31 agree.

### canvas-protocol 0.8.0 — `el` and `<style>` (canvas-protocol#30, #31)

- `(el :style nil css)` signals `canvas-csp-error` (`:inline-style-element`) at construction, as `style=` does. No restart, same as the other `el` refusals.
- `*canvas-csp*`: the server's CSP header text (NIL = `+canvas-csp+`). `el`, component `:attrs`, `csp-violations` (default `:policy`) and `page` (default `:csp`) decide both style kinds by it, through `*style-src-policy*`. Bind it to build a nonced or hashed `<style>`: `(let ((*canvas-csp* "style-src 'self' 'nonce-n1'")) (el :style '(:nonce "n1") css))`. Script kinds stay fixed.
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

- The `link` target rule is an internal policy-protocol policy (one permit per prefix, default forbid), like `accept-policy` and `*style-src-policy*`. The match is case-sensitive: `HTTP://a` is refused. It adds no dependency: canvas-protocol has depended on policy-protocol, logic-protocol and logic-backend-datalog since 0.5.0.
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

## H4h-0b — theme (locked; contract when the run starts)

| Decision | Choice |
|----------|--------|
| **LASS** | Imported into cl-stack-systems unmodified (third party). No fork |
| **css-protocol** | A new `egao1980/css-protocol`: stylesheet values (rules, declarations, media queries), units with arithmetic, colour values and functions (mix, lighten/darken, contrast), `:include` of rule sets, serialize. `css-backend-lass` compiles LASS forms to it. classie's helpers move here, and classie becomes a thin consumer or is retired |
| **engels** | `egao1980/engels` gets `.asd` `:cl-repo` metadata and the canned CI, builds its CSS through css-protocol, and ships the sheet as bytes |
| **canvas-protocol minor** | A `theme-stylesheet` `(eql :engels)` method (depends on engels), and `*canvas-theme*` defaults to `:engels`. The asset name `canvas.css` and the function API are unchanged. The placeholder theme stays for zero-dependency use |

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
| **CSRF** | With sessions on, an unsafe request from another origin is a 403 (`htmx-cross-origin`), checked with Sec-Fetch-Site and then Origin against Host (Go's `CrossOriginProtection`). htmx requests are same-origin (`selfRequestsOnly`), so canvases are unaffected |
| **Request context** | `htmx-message-client-address` (`:trusted-proxies`, the right-most untrusted `X-Forwarded-For` hop) and `:last-event-id` in the metadata for a reconnecting `:call-stream` |

### rpc-backend-htmx 0.8.0: per-app context (implemented)

[rpc-backend-htmx#35](https://github.com/egao1980/rpc-backend-htmx/issues/35). Handler entries are global symbols, and a `:call-stream` writer runs after the app returned, so a binding around the app cannot carry per-app state.

| Decision | Choice |
|----------|--------|
| **Option** | `:context` on `htmx-app` and on `jsonrpc-handler`: any object, default NIL, never checked or copied (the same `eq` object on every request) |
| **Reader** | `(htmx-context)`, or `htmx-message-context` of `*htmx-request*`. NIL outside a request or when the app has none |
| **Scope** | The context belongs to the app, not the transport or the table: two apps over one transport and one table each see their own. It travels on the message, so every mode reads it: `:call-response`, `:notify`, a plain GET, function handlers, the `:call-stream` writer and JSON-RPC. Behind the token gate and sessions too |
| **Demo** | [`harness/htmx-context`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/htmx-context) |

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
