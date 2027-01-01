# canvas-backend-html: canvas-protocol draw lists on a browser canvas

**Repo:** [`egao1980/canvas-backend-html`](https://github.com/egao1980/canvas-backend-html), OCI **0.2.0**, package `canvas-backend-html`. Issue: [cl-stack#1513](https://github.com/egao1980/cl-stack/issues/1513).
**Depends on:** [`canvas-protocol`](canvas.md) 0.22.0 and [`js-bridge-protocol`](js-bridge.md) 0.2.0, and nothing else. An application in a web worker gets the bridge from the facade [`cl-stack-web-worker`](web-worker.md); the facade does not name this backend, because that would put canvas-protocol into every worker application.
**Demo:** [cl-stack-demos `harness/web-worker-canvas`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/web-worker-canvas), with a video. Unless a table says otherwise, the numbers below are from its run with 0.1.0: headless Edge 159 on Windows x64, Miser `123eb7f` in WebAssembly, a line chart of 112 draw operations on 640 × 360 units.

A Lisp image in a web worker builds a draw list (a chart, a drawing, later a whole drawn UI) and this backend draws it on an HTML canvas. It is a `canvas:draw-renderer` and a `canvas:text-measurer`, and a JavaScript file.

```lisp
(let ((renderer (canvas-backend-html:make-html-renderer)))
  (canvas:render-draw-list
   renderer
   (canvas:chart-draw-list chart :measurer (canvas:renderer-measurer renderer))
   "main" :scale 2))            ; the canvas's name on the JavaScript side, pixels a unit
```

The API is in the repository's README. This page records the decisions and what they were measured against.

## The slices of #1513

| Slice | State |
|---|---|
| 1. canvas-protocol loads and runs on Miser in the worker | Done; the fixed measurer too, from unicode-backend-cl-unicode 0.8.0 |
| 2. This backend, with a chart demo | Done: 0.1.0 |
| 3. `ui-backend-rendered` on it, with input from the page | Designed [below](#input-for-the-drawn-ui-slice-3-designed-not-built), not built: [cl-stack#1514](https://github.com/egao1980/cl-stack/issues/1514) |

## Decisions

### Drawing happens in the worker, one call a picture

The page transfers its canvas to the worker (`transferControlToOffscreen`), and `js/html-canvas.js` in the worker draws on the `OffscreenCanvas`. Lisp sends a whole resolved draw list as **one** call of `canvas.draw`.

| Measured | |
|---|---|
| One call of JavaScript from Lisp that does nothing (`canvas.info`), mean of 2000 | 0.20 ms |
| JavaScript drawing the chart's batch, mean of 200 | 0.14 ms |
| The same picture drawn in the worker, total a picture, median of 30 | 70.3 ms, of which Lisp 70 ms |
| The same batch posted to the page and drawn there | 77.4 ms, of which Lisp 77 ms |
| Pixels that differ between the two by more than 2 in a channel | 0 of 230 400 |

- A call a draw operation would cost 112 × 0.20 ms = 22 ms a picture before anything is drawn. One call a picture costs 0.20 ms. So the batch.
- Where the batch is drawn makes no measurable difference: the canvas costs 0.14 ms, Lisp costs the rest. The worker is chosen because the picture then needs no second hop, the page stays free while Lisp works, and the pixels can be read back in the same place (the conformance tests do).
- A page that wants to draw itself can: `htmlCanvas.attachRemote` in the worker hands each batch to a function, and `htmlCanvas.run(context, ops, scale)` in the page draws it. The test page does this to compare.

**The frame time is Lisp's.** For this chart on Miser: building the draw list 31 ms, resolving and encoding it 17 ms, the call with its JSON 8 ms. A requestAnimationFrame loop reaches 13.1 frames a second. Faster frames are a matter of the VM and of what is redrawn, not of the canvas.

### A batch has integers only

Every number in a batch is an integer in 1/1024ths of a unit; JavaScript divides. Measured on Miser (unstripped world, Node.js), `json-protocol:encode` of the chart's batch, 793 numbers of which 408 were double floats:

| | a call |
|---|---|
| with the floats | 229 ms |
| with integers only | 16 ms |

The float path of the JSON encoder costs 0.5 ms a float on Miser where `princ` costs 0.018 ms ([json-protocol#120](https://github.com/egao1980/json-protocol/issues/120)). In the browser the change took the picture from 136 ms to 70.3 ms. Integers are also what any VM prints fast, and 1/1024 is finer than a canvas can show: at three pixels a unit it is 1/341 of a pixel.

The batch stays JSON. With json-protocol 0.22.1, encoding it takes 5 of the 34 ms of a picture (headless Chrome 160, Apple silicon), so bytes could save a seventh at most.

### Pixels are octets

`canvas-pixels` and `make-html-image` carry their pixels as octet vectors beside the JSON since 0.2.0; the Lisp signatures are those of 0.1.0. Measured on Miser `b6f2b6a` in headless Chrome 160 on Apple silicon, medians of 9, json-protocol 0.22.1 in every column:

| | 0.1.0, JSON numbers | 0.2.0 | 0.2.0, worker without `jsBridge.attach` (base64) |
|---|---|---|---|
| Read-back of 640 × 360 pixels | 2336 ms | 1.3 ms | 678 ms |
| Image of 256 × 256 pixels | 672 ms | 19 ms | 253 ms |
| The 41 conformance cases | 3.3 s | 0.5 s | |

Of the 19 ms of the image, 18 are Lisp packing one list a pixel ([canvas-backend-html#3](https://github.com/egao1980/canvas-backend-html/issues/3)).

### Text: the browser measures, Lisp lays out

Text is laid out in Lisp, so that a layout (a chart's labels, a text field's caret) is the same data on every backend, and it is drawn by the browser. They agree because every width Lisp uses comes from the browser that draws.

- **One call, cached.** `canvas.measure` takes a list of `{font, text}` and answers, for each, the font's ascent and descent (`fontBoundingBoxAscent/Descent`), where the grapheme clusters end, and the width of the text up to each of them (`measureText` of each prefix). Kerning and ligatures are therefore in the numbers. `render-draw-list` measures all texts of a picture first, one call a font; the first picture of the chart makes 12 measure calls, the later ones none. The cache is keyed by font and text and bounded (4096 runs).
- **Clusters come from the browser** (`Intl.Segmenter`, [across browsers since April 2024](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Intl/Segmenter)). Two reasons: the browser that shapes the text is the authority on its clusters, and Miser's only Unicode backend had no boundaries when this was built (it has them from 0.8.0, [unicode-backend-cl-unicode#49](https://github.com/egao1980/unicode-backend-cl-unicode/issues/49)); the first reason stands. The backend does not depend on `cl-stack-unicode`.
- **Line breaking** follows the rules of canvas-protocol's fixed measurer (break at spaces; inside a word only when the word alone is too wide), and `run-measurer-conformance` passes on SBCL. With the fixed measurer's widths the two measurers agree on all 390 layouts of the test (13 texts × 6 widths × 5 option sets).
- **Line height** is CSS's: a line is `size × line-height` high with the font's box in the middle; without one it is ascent plus descent.
- **Right to left** is refused: the measurer signals `text-measurement-unsupported` with `:bidi`, the renderer `unsupported-draw-operation`.

| Measured in Edge | |
|---|---|
| Width Lisp laid out against `measureText` in the page, 45 texts in 5 fonts (Latin, Polish, Cyrillic, Japanese, emoji sequences) | equal in every bit |
| Wrapped paragraph, 68 lines in 15 layouts: each line against `measureText` of that line | equal |
| Ink of 30 drawn texts read back as pixels, at 1 and at 2 pixels a unit, against the browser's bounding box at the device size | within 2 pixels on every edge (the box is rounded outwards, the edge is antialiased) |

**Device pixel ratio.** The canvas has `width × ratio` pixels and Lisp draws with `:scale ratio`; a layout stays in units. That is sound only if a text drawn under a scale is as wide as measured at the unit size. Measured in Edge for 12 combinations (serif, sans-serif, monospace; 16 px at 2, 13 px at 1.5, 11 px at 3): `width × scale` equals the width measured at the device size to 0.001 pixel, and the ink ends on the same pixel. The system font of macOS is the exception: its spacing depends on the size, so `system-ui` at 12.5 px drawn at 2 is wider than at 25 px. The drawn text still has the width Lisp laid out, because the canvas scales the text it measured. So one measurement serves every ratio, and a change of ratio redraws without measuring again. The page learns of a change from `matchMedia('(resolution: …dppx)')` and tells the worker.

**Fonts** are named by family; generic families go unquoted. A font file becomes a family with `load-font` (callback in a later message): it uses `FontFace` and the worker's own font set. Both exist in workers: MDN marks [`FontFace`](https://developer.mozilla.org/en-US/docs/Web/API/FontFace) as available in web workers, and [`WorkerGlobalScope.fonts`](https://developer.mozilla.org/en-US/docs/Web/API/WorkerGlobalScope/fonts) is Baseline since September 2022. A worker does not see fonts the page loaded with `@font-face`: a font the canvas needs is loaded in the worker. After a load the application clears the measurer's cache and draws again; until then the browser measures and draws with its fallback, consistently.

### Redraw policy

- **Draw on a message.** Miser runs to completion: a message from the page (a size, data, input) is handled and the picture is drawn before the next one is read. The demo's page sends one request at a time and folds what changed meanwhile into the next.
- **Animation asks the browser for each frame.** `request-frame` is `requestAnimationFrame` in the worker: [`DedicatedWorkerGlobalScope.requestAnimationFrame`](https://developer.mozilla.org/en-US/docs/Web/API/DedicatedWorkerGlobalScope/requestAnimationFrame) is Baseline since March 2023 and needs the worker to belong to a window. The callback arrives as a later message, so Lisp never blocks, and `cancel-js-call` withdraws it. One pending frame at most is the coalescing rule for a UI: many invalidations, one draw.
- **Timers** (a caret, a delayed tooltip) are the worker event backend's (`timer.set` of the facade), not frames.
- The headless test reaches 13.1 frames a second on the chart; each frame is announced to the page (`page.post`), which is how the page counts them.

## What does not port

| | On Miser in a web worker |
|---|---|
| canvas-protocol's HTML side (`freeze`, components, `to-html`) | works |
| Draw lists, charts (`chart-draw-list`), bounds, the recording renderer, the conformance judge (Datalog) | work, with the renderer's measurer or the default fixed one (the latter from unicode-backend-cl-unicode 0.8.0) |
| `run-measurer-conformance` | works from unicode-backend-cl-unicode 0.8.0: the fixed measurer passes, in the whole world and in one stripped to level 3 |
| All 41 cases of `run-draw-conformance` | pass as pixels in Edge, judged by Lisp in the worker |
| Text from right to left | `unsupported-draw-operation`; restart `skip-operation` draws the rest |
| An image that is not an `html-image` | `unsupported-draw-operation`; `use-placeholder` draws its box |
| A canvas or image name JavaScript does not know, a malformed batch | `js-bridge-protocol:js-call-error` (`CanvasMissing`, `ImageMissing`, `BadBatch`) |
| Images from a URL ([#4](https://github.com/egao1980/canvas-backend-html/issues/4)), bidi ([#5](https://github.com/egao1980/canvas-backend-html/issues/5)), text along a path | not there |

One browser quirk is handled in the JavaScript: scaling a part of an image straight from the image lets Chromium blend in the pixels next to the part (5 in 255 in the conformance case), so a part is copied out first.

## Input for the drawn UI (slice 3: designed, not built)

`ui-backend-rendered` draws a `ui-protocol` program itself and asks a host for the rest. In a browser the host is split: Lisp in the worker, the DOM in the page. Every row below is a message of the page to the worker or a note of the worker to the page.

| `ui-backend-rendered` | In the browser |
|---|---|
| `host-capabilities` | `:redraw :cursor :clipboard :input-method :appearance` |
| renderer, `host-measurer` | this backend |
| `host-scale-factor` | `devicePixelRatio`, sent with every resize and on change |
| `host-appearance` | `prefers-color-scheme` |
| `host-request-redraw` | one pending `request-frame`; the frame draws `rendered-draw-list` clipped to `rendered-damage`, without clearing |
| `rendered-next-timer` | the worker's timer |
| `host-set-cursor` | `canvas.style.cursor` |
| pointer | `pointerdown/move/up/cancel` with pointer capture, positions in CSS pixels of the canvas; moves coalesced to one a frame |
| wheel | `wheel` in pixels whatever the `deltaMode`; the listener is not passive, so the page does not scroll under the UI |
| keyboard | `keydown/keyup` as canvas-protocol chords. Chords the browser keeps (new tab, close) never arrive |
| text and IME: `host-set-text-input`, `host-place-input-method`, `host-cancel-composition` | a hidden `<textarea>` over the caret. It has the focus while a text field has it (this also opens an on-screen keyboard), `input` and the composition events become text and composition events, and it is moved with the caret so the IME window is where the text is |
| focus | focus and blur of the canvas and of the window |
| `host-clipboard-text` | writing: the page keeps the text for its `copy` and `cut` events. Reading on demand cannot be done from the worker: a `paste` on the hidden field delivers the text as input, and the reader answers the last text copied or pasted here |
| resize | a `ResizeObserver` with `device-pixel-content-box` |

**No browser equivalent, so refused:** a tray (`:tray`, `host-trays-changed`), several native windows (`:windows`, `host-activate-window`) and native menus. They are absent from the capabilities, and the operations signal the backend's unsupported condition instead of doing nothing. Menus and dialogs are drawn in the one canvas.

To check first: `ui-backend-rendered` depends on `bordeaux-threads` and `cl-stack-unicode`; Miser has no threads and no boundaries yet.

## Accessibility

A canvas is one element to assistive technology. This backend offers what a picture can have: the page gives the canvas `role="img"` and a label (the demo does). A drawn user interface would have no roles, no focus order and no text. That gap is filed with a proposal, a hidden DOM tree made from the same `ui-protocol` model through `ui-wire` and kept over the drawn boxes: [cl-stack#1515](https://github.com/egao1980/cl-stack/issues/1515). It is not built. Until it is, a UI in a browser that must be accessible uses `ui-wire`'s DOM view, and the canvas is for charts and drawings.

## Size and start

| The demo's site, brotli | |
|---|---|
| The world (`app.mir`): the facade, canvas-protocol with charts and the Datalog judge, this backend, the application | 1.12 MB |
| The VM (`miser-worker.wasm`, `.js`) | 0.12 MB |
| `html-canvas.js` | 3.7 kB |
| All files of a first visit | 1.26 MB |
| First picture after the page started, median of 7 first visits | 307 ms, of which the world boots in 34 ms and Lisp draws for 193.9 ms |

Stripping copes: the whole world is 37.8 MB, the stripped one 6.4 MB, and the same tests pass on both under Node.js. For comparison the world of [`web-worker-storage`](web-worker-storage.md)'s demo, with no canvas-protocol, is 1.0 MB, and that of the PWA demo with `ui-protocol` and `ui-wire` 1.8 MB. What `ui-backend-rendered` adds is measured in slice 3; a stripped world only keeps what the application reaches, so loading it without using it would measure nothing.

## Tests

| Level | What it shows | Count |
|---|---|---|
| SBCL 2.6.11, loopback bridge | golden batches of every operation, the measurer's conformance and its agreement with the fixed measurer, calls, failures, restarts | 28 tests |
| Node.js on the real worker VM, stripped and whole world | the worlds load; canvas-protocol runs on Miser; Lisp's batches cross the real bridge and are read by the real `html-canvas.js`. Node.js has no canvas: a context that records its calls stands in, so this level shows no pixel and no font | 11 checks on each world |
| Headless Edge or Chrome, new profile, 127.0.0.1 | the 41 conformance cases as pixels with the judge's tolerances; text widths and ink; the worker's and the page's picture; an image and a read-back pixel by pixel; frames; refusals; the page as a person uses it (resize, pixel ratio 2, dark scheme, animation) | 27 checks |
