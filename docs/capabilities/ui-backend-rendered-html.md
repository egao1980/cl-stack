# ui-backend-rendered-html: the drawn UI in a browser

**Repo:** [`egao1980/ui-backend-rendered-html`](https://github.com/egao1980/ui-backend-rendered-html), package `ui-backend-rendered-html`. Issues: [cl-stack#1514](https://github.com/egao1980/cl-stack/issues/1514) (the host), [cl-stack#1515](https://github.com/egao1980/cl-stack/issues/1515) (accessibility).
**State:** the host is built, 0.1.0, as the [Contract](#contract) says; see [As built](#as-built-010). [Accessibility](#accessibility-design-not-built) is designed and not built: a drawn UI in a browser is not accessible yet.

A Lisp image in a web worker runs a `ui-protocol` program, draws its widgets itself ([`ui-backend-rendered`](ui.md#ui3-contract-the-core-ui-backend-rendered)) and puts the picture on a canvas of the page ([`canvas-backend-html`](canvas-backend-html.md)). This system is the host between the two: Lisp in the worker, a JavaScript file with a half for the worker and a half for the page.

An application names it. The facade [`cl-stack-web-worker`](web-worker.md) does not: it would put the drawn UI into every worker application.

## Measured before the design

Miser `ef29d48` in WebAssembly under Node.js, one thread, strip level 3, Apple silicon. A canvas that draws nothing stands in, so the times are Lisp's.

| Program of the gallery | Draw operations | Picture | Input and step | Whole accessibility tree |
|---|---|---|---|---|
| `:counter` | 10 | 3 ms | 1 to 11 ms | 4 nodes, 1 ms |
| `:form` | 23 to 33 | 5 to 7 ms | 1 to 27 ms | 14 nodes, 4 ms |
| `:browser` | 37 to 40 | 9 ms | | 21 nodes, 6 ms |
| `:vocabulary` | 66 to 72 | 17 ms | 3 to 10 ms | 33 nodes, 10 ms |

- `ui-backend-rendered` needs no thread (0.1.3 depends on no thread library). It steps when it is called.
- One thing waits: `ui:ui-run-wait`. It uses a condition variable of bordeaux-threads, which stops the whole image on a VM without threads ([ui-protocol#140](https://github.com/egao1980/ui-protocol/issues/140)). This host does not call it with a time to wait.

## Contract

### The pieces

| Piece | What it is |
|---|---|
| `html-backend` | A `rendered-backend` with its own `backend-wait`, `backend-run-loop` and `backend-wake` |
| `html-host` | Its `rendered-host`: what the core asks of the page |
| The display | What the page said of itself: size, pixels, ratio, appearance, platform, and the events not taken yet |
| `js/rendered-ui.js` | One file for both sides: `renderedUi.attach` in the page, the JavaScript function `ui.note` in the worker |

### Exports

| Name | |
|---|---|
| `html-backend`, `html-host` | classes |
| `(make-html-backend &key (canvas "main") bridge renderer scheme theme images rules (clock :real) frame-hook)` | A backend for the canvas that JavaScript knows as CANVAS. RENDERER: by default a new `html-renderer` on BRIDGE, whose measurer is the host's. SCHEME NIL follows the page. FRAME-HOOK is called on the UI thread with the number of each frame drawn |
| `(html-backend-canvas backend)` `(html-backend-renderer backend)` `(html-backend-run backend)` | The name; the renderer; the run or NIL |
| `(start-html-ui program &rest options &key backend &allow-other-keys)` | Run PROGRAM with `ui:run-ui` in a thread of concurrency-protocol. OPTIONS are `run-ui`'s; without `:backend` a new one on `"main"`. Values: the backend, the thread |
| `(html-frame-statistics backend)` | A fresh plist: `:frames` drawn, `:requested` frames asked for, `:turns` of the loop |
| `(html-events object &key (platform :other))` | The core's events for one event of the page, a fresh list; `()` for one that says nothing to the core. Pure, without a run |
| `(html-chord key modifiers &key alt-graph platform)` | The chord for a key of a `KeyboardEvent`, or NIL. Pure |
| `html-ui-error` | Root of the conditions here |
| `malformed-page-event`, `malformed-page-event-type` | A message of the page that is none. Its report has the event's type and never its text |
| `page-not-open`, `page-not-open-canvas` | An event for a canvas no page has opened |
| `html-host-unsupported`, `html-host-unsupported-operation` | What a browser cannot do. Restart `continue`: go on without |

### The thread and the loop

- The run has one thread, made by `start-html-ui`. On a VM without threads it is a fiber: where it waits, JavaScript has control.
- The page's operations `ui.open` and `ui.input` put down what came, wake the thread and return. They wait for nothing, so no later operation is held up.
- `backend-start` waits for the page's `ui.open`. So it does not matter which comes first, and the first picture has the right size.
- One wait: `backend-wait` waits on a semaphore, no longer than `rendered-next-timer` and the SECONDS it was given. What ends the wait: an event, `backend-wake` (any thread: `ui-send`, `ui-call`, a finished task), a frame of the browser. At most one permit is outstanding.
- One turn: take every event of the page, each through `html-events` and `rendered-input`; fire the timers that are due; `ui-run-step`; tell the page what is new; draw if a frame is granted, or ask for one. Before drawing, the events that came meanwhile are given to the core (the core's rule for questions).
- `backend-wait` is true when anything was taken. `backend-run-loop` repeats the turn while the run is live.
- A run that ends, and one that fails, tells the page once: the note `ended` is `{"error": null}` or `{"error": "the class of the condition"}` and no more. The condition is `join-thread`'s.
- `make-ui-run` with an `html-backend` and a loop of the caller's own works too: every function here belongs to the thread that started the run.

### Frames

- **One pending `request-frame` at most**, asked for when `rendered-damage` is not empty. Its callback runs on the host's stack: it notes the grant and wakes the thread. The thread draws.
- **The whole window is drawn.** Damage decides whether, not where. The issue asked for a clip to the damage with `:clear nil`. Measured, JavaScript draws a batch of 112 operations in 0.05 ms and Lisp needs 0.2 ms an operation to resolve and encode it, so a clip saves nothing. What could save time is not encoding what did not change, and that belongs to `ui-backend-rendered` and `canvas-backend-html`.
- The canvas gets its size in pixels in the same turn as the picture, just before it, so a resize shows no empty canvas.
- A hidden tab gets no animation frames. The run goes on, and one frame shows what was missed.

### Host operations

| `ui-backend-rendered` | In the browser |
|---|---|
| `host-capabilities` | `:redraw :cursor :clipboard :input-method :appearance`. Not `:windows`, not `:tray` |
| `host-measurer` | the renderer's |
| `host-scale-factor`, `host-appearance`, `host-platform` | as the page said in `ui.open` and since |
| `host-request-redraw` | nothing by itself: the loop reads `rendered-damage` |
| `host-set-cursor` | the note `cursor`: `default` `pointer` `text` `ew-resize` `ns-resize` |
| `host-set-text-input` | the note `input`: `{"type": "text", "multiline": false}`, or null |
| `host-place-input-method` | the note `caret`: `[x, y, width, height]` in 1/64 of a unit |
| `host-cancel-composition` | the note `cancel`: the number of the composition that is over. Its later events are dropped |
| `(setf host-clipboard-text)` | the note `clipboard`; the page writes it with `navigator.clipboard` |
| `host-clipboard-text` | the text last copied or pasted **here**. A worker cannot ask the system |
| `host-accessibility-changed` | nothing yet, see [Accessibility](#accessibility-design-not-built) |
| `host-activate-window`, `host-trays-changed` | `html-host-unsupported`. The core does not call them without the capability |

### Messages

Everything is JSON with integers. **Lengths are in 1/64 of a CSS pixel**, which is a browser's own layout unit, so nothing is rounded. A unit of the core is a CSS pixel. The ratio is in 1/1024.

**`ui.open`**: `{"canvas", "width", "height", "pixelWidth", "pixelHeight", "ratio", "appearance", "platform", "focused"}`. Appearance is `light` or `dark`, platform `apple` or `other`. A second `ui.open` for the same canvas is a page that came back: it counts as a resize, a scale, an appearance and a focus, and the page is told everything again.

**`ui.input`**: `{"canvas", "events": [...]}`, oldest first. Nothing is done unless all events of the message are well formed: a missing key that is not optional, a number that is no integer, a word not listed here, a negative size and a ratio below 1 are `malformed-page-event`. `mods` (none), `clicks` (1), `repeat` and `altGraph` (false), `start` and `length` (null) are optional. Without a run a message changes what is known of the page (size, ratio, appearance) and the rest is forgotten; `ui.input` before `ui.open` is `page-not-open`.

| `type` | Keys | The core's event |
|---|---|---|
| `down` `up` | `x y button clicks mods` | `:pointer-down` `:pointer-up`. Buttons 0, 1, 2 are `:left` `:middle` `:right`, others say nothing. Clicks are held to 1 to 3 |
| `move` | `x y mods` | `:pointer-move` |
| `leave` | | `:pointer-leave` |
| `wheel` | `x y dx dy mods` | `:wheel` |
| `key` | `key mods repeat altGraph` | `:key` with the chord, or nothing |
| `text` | `text` | `:text`; nothing when empty |
| `composition` | `id text start length` | `:composition`. `start` and `length` count characters, not UTF-16 units, and may be null |
| `commit` | `id text` | `:composition` with an empty text, then `:text` unless it is empty |
| `paste` | `text` | the chord of Paste on this platform; the loop first makes the text the clipboard's |
| `focus` | `focused` | `:window-focus`. Like the size and the appearance it is remembered for a run that starts later |
| `resize` | `width height pixelWidth pixelHeight ratio` | `:resize`, `:scale`; nothing when the width or the height is 0, a page that is not shown. The loop drops a `:scale` that is the one in use |
| `appearance` | `appearance` | `:appearance`; the loop drops it when the backend was given a scheme |

`mods` is a list of `control` `shift` `alt` `meta`.

**`ui.note`**, a JavaScript function of the worker: `{"canvas", ...}` with the members that are new since the last one, at most one call a turn: `cursor` `input` `caret` `cancel` `clipboard` `edges` `frame` `ended`. `edges` is `[first, last]`: whether the focus is on the first, on the last node that Tab reaches. `frame` is the number of the frame just drawn. `clipboard`, `cancel`, `frame` and `ended` are news each time; the others only when they differ from what the page was told last.

**Chords** follow the rules of the [window host](ui.md#events-1): a letter in lower case, Shift stays on letters, Space and named keys and is used up on any other character, `+` is `Plus`, AltGr gives no chord. New here: on a Mac, Option with a character gives no chord, because the browser reports the character it makes. `Dead`, `Process`, `Unidentified` and a modifier alone give none.

### The page

`js/rendered-ui.js` defines `renderedUi` in a page, in a worker and for `require` (`module.exports`). It uses no other file and reaches the DOM through `stage.ownerDocument` and its `defaultView` only.

| | |
|---|---|
| `renderedUi.attach({ stage, canvas, name, call, ... })` | In the page. `stage` is an element that holds the canvas and can have the focus (`tabindex="0"`), `name` the canvas's name in Lisp, `call(operation, arguments)` a promise. It sends `ui.open` at once. Returns `{ note(note), detach() }` |
| its options | `browserKey(event)`: true for a key that stays the browser's. `onFrame(number)`, `onEnded(error)`, `onError(error)` for a call that failed (by default `console.error`); the next message goes on |
| `renderedUi.install(bridge, post)` | In the worker. Registers `ui.note` with `bridge.register` (the `jsBridge`); each note goes to `post(note)`, which brings it to the page's `note` |

- **The stage has the listeners**, for keys, focus, text and the pointer, and the focus is somewhere inside it. What has it may change: the stage itself, the text field, later a node of the accessibility tree. `focus` is sent when the focus enters or leaves the stage, never when it moves inside.
- **One message under way.** What happens meanwhile is queued; moves of the pointer are merged into the last, wheel amounts are added, sizes replace each other. So the queue grows with keys only. Moves and wheels wait for the browser's next frame, everything else goes at once and takes them along, in order.
- **The text field** is a transparent `<textarea>`, or an `<input type="password">` for a secret, over the caret. It has the focus while the core wants text. Characters come from `beforeinput`, which is prevented: the field stays empty and keeps nothing. During a composition the browser owns it; each composition has a number of its own, and the field is empty again after it. When Lisp cancels one, the field starts afresh. A note moves the focus only when it is inside the stage already. Focus given to the stage while there is a field goes on to the field.
- **Keys** go to Lisp and are prevented, except: a character that the text field will deliver (AltGr's too), what belongs to an input method, paste while there is a field, and the browser's own (`F5`, `F11`, `F12`, with the command key `R` `L` `T` `N` `W` `+` `-` and the digits). The command key is Meta on an Apple platform and Control elsewhere. Deleting or a line break that comes as `beforeinput` without a key is sent as `Backspace`, `Delete` or `Enter`. `browserKey(event)` replaces that list.
- **Tab is no trap.** It moves the core's focus, and at the edge told by `edges` it is the browser's and leaves the stage.
- **Copying** writes with `navigator.clipboard.writeText`. It needs HTTPS or localhost and a recent press of a key or button.
- **Pointer capture** from `down` to `up`. `pointercancel` is an `up` outside of the window and a `leave`, so nothing is clicked. A finger works as a mouse with one button, and leaves when it is lifted.
- **Clicks** are counted here: presses of the same button within half a second and 5 pixels. `detail` is no help, pointer events have none.
- **Wheel** in lines or pages becomes pixels. With Control it is the browser's zoom.
- After `ended` and after `detach()` nothing is sent; `detach()` takes away the field, the listeners and the observers.
- `contextmenu` is prevented: the program has its own.

### Locked decisions

1. The page decides nothing about the program: which keys are its own is a fixed list, all else is the core's.
2. No text of a person in a condition, a log line or a note, except the clipboard's.
3. Conditions are signalled before anything is changed: a malformed event in a message drops the message, and the page hears it as a failed call.
4. No JavaScript function is called for each event, and at most one note a turn.
5. Nothing here makes a thread but `start-html-ui`, and nothing waits but `backend-start` and `backend-wait`.

### Limits

- **iOS** opens its keyboard only for a focus given inside the event of the person. Lisp answers later, so the keyboard may stay closed.
- **Android** keyboards send no event for Backspace in an empty field. The field will mirror the text with the accessibility tree, which ends this.
- A finger does not scroll by dragging.
- No window title, no drops of files, no capture for agents.
- Right-to-left text is refused by `canvas-backend-html`.

## As built (0.1.0)

Demo: [`harness/web-worker-drawn-ui`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/web-worker-drawn-ui), the gallery of `ui-protocol` in headless Chrome, with a video.

Headless Chrome 160 on macOS, Apple silicon, Miser `ef29d48`:

| | |
|---|---|
| First frame after the page started, median of 7 first visits, `vocabulary` | 566 ms (the world boots in 19 ms) |
| From the input to the frame, median of 30: `counter` (Enter) | 47.7 ms, at worst 58.4 |
| …`form` (a character) | 39.4 ms, at worst 40.8 |
| …`vocabulary` (Tab) | 34.2 ms, at worst 55.4 |
| 300 moves of the pointer in 30 bursts | 10 messages to Lisp |
| Download of a first visit, brotli | 2.06 MB in 15 files; the world is 1.91 MB, the host's JavaScript 4.8 kB |
| WebAssembly memory | 48.6 MiB |

- **Found in the browser, not by the sealed tests:**
  - Where threads are fibers, `ui-stop` from any thread ends the run at once in that thread and wakes nobody ([ui-protocol#140](https://github.com/egao1980/ui-protocol/issues/140)). The host wakes its loop in `backend-quit`.
  - A page that calls `stage.focus()` while a field is open took the focus from the field, and typed text was lost. It goes on to the field now.
- `ui-stop` on a run that waits for its page takes effect when the page opens.
- `ended` says `serious-condition` when the run was aborted and the host did not see why: `run-ui` called directly with a program whose `ui-init` fails.
- A run that loses its canvas to another one sends no `ended`. To change the program, end the run, wait for `ended`, attach again.
- A program's `:task` commands do not work in a web worker until ui-protocol#140: they start a thread of bordeaux-threads.
- A program that schedules something for right now, again and again, keeps the thread in one turn.
- Not tried: Firefox, Safari, phones, a real input method of the system, and a pixel ratio that changes while the page is open in a real browser.

## Accessibility (design, not built)

For [cl-stack#1515](https://github.com/egao1980/cl-stack/issues/1515). A canvas is one opaque element to a screen reader. The answer is a second, unseen tree of real elements over the canvas.

```text
stage            listeners, holds the focus
├─ canvas        the picture, aria-hidden
└─ tree          real elements, transparent, each over its drawn box
   ├─ button, checkbox, heading, ...
   └─ the text field   the same element that takes typing and the input method
```

### Decisions

**1. The tree comes from `rendered-accessibility-tree`, not from `ui-wire`.** The issue proposed `ui-wire`. The core's tree has what the unseen tree needs and `ui-wire` lacks:

| | The core's tree | A view through `ui-wire` |
|---|---|---|
| The place of each node | yes, and of each character in a field | no; its own layout |
| The focus, the open menu, the scrolled rows | the ones drawn | a view has its own state |
| Rows of a list, tabs, a divider, an alert's buttons | nodes of their own | the page's elements make them |
| What a client may do | `rendered-accessibility-act`, with the rules a person's hand has | events of a second view |
| What a secret tells | decided and tested | decided for a remote view |
| Small changes | `rendered-accessibility-update` with a token | patches |

With `ui-wire` the picture and the tree would be two views of one program, and every difference between them (focus, selection, an open list) would have to be argued away.

**2. Cost: the tree is on, and made after the first frame.** Measured on the VM for 20 inputs each in four programs: an update takes 0 to 8 ms, mostly 1 or less, and is empty for more than half of the inputs. A whole tree of 33 nodes takes 10 ms and 4 kB, less than its picture (17 ms). A page cannot find out whether a screen reader runs, and a button "turn on accessibility" is a barrier to those who need it. So it is not asked for. An option `:accessibility nil` of `make-html-backend` will be for an application that has its own.

- The core calls `host-accessibility-changed` once; the loop then asks for the update **after** the frame is drawn, at most once a frame. A busy picture is never held up by the tree.
- While something animates, updates come at most every 100 ms.

**3. The focus is the browser's, and there is one.** The element of the node in `:focus` has the DOM focus (not `aria-activedescendant` on the stage: a screen reader's own cursor, a magnifier and a switch device follow the real focus). Inside a list, a tree, a table or a tab list the core's `:active-descendant` becomes `aria-activedescendant` of the focused element.

- Lisp moves the focus: the page calls `focus()` on the element and marks the move as its own, so no request goes back.
- A screen reader moves it: `focusin` on an element that is not the marked one sends `:focus` for that node. The core's answer, `:done` or `:refused`, is what stands; a refusal puts the DOM focus back.
- Keys need nothing new: the stage has the listeners.

**4. The text field of the host is the field of the tree.** One element, moved into the place of the focused text node, with its name, description and state. So there are never two fields for a screen reader to choose from.

- **Lisp owns the text and the selection.** The field gets the text of the node's runs and the selection, written only when they differ from what it has. What a person types still goes as `beforeinput` and is prevented.
- A selection the browser makes (a screen reader, a phone's handles) arrives as `selectionchange`; when it differs from the one written last it becomes `:set-text-selection`.
- During a composition nothing is written into the field.
- `:character-lengths` are UTF-8 octets and DOM offsets are UTF-16 units. The page converts, run by run.
- A secret field is an `<input type="password">` that stays empty, as the core tells nothing of it. Its `input` of a whole value (a password manager) is `:set-value`.

**5. The pointer goes through the tree, a click of a screen reader does not.** The tree has `pointer-events: none`. A finger on a touch screen and a mouse reach the canvas at the same place. The `click()` a desktop screen reader makes on an element is no pointer event; it becomes `:click` for the node. So nothing is clicked twice.

**6. Places.** An element is at its node's bounds divided by the ratio, `position: absolute`, in the stage and not in its parent: the core's bounds are in the window. A child may lie outside of its parent, and `aria-owns` is not needed because the nesting stays. Elements are transparent and not `display: none` or off the screen: those would be skipped, or would put a magnifier and the frame of a screen reader in the wrong place.

**7. What speaks by itself.** A node with `:live` gets `aria-live`. The element exists before its text changes, so a status that appears is inserted empty and filled in the next task. An alert is `role="alertdialog"`. There is no second channel for toasts: a program says `:a11y (:live :polite)`.

**8. Roles are a table.** AccessKit's role to an element and an ARIA role, in JavaScript, tested against `(rendered-accessibility-words)` so that a new role cannot be forgotten. Real elements where they bring behaviour (`button`, `a`, `h1` to `h6`, `input`), ARIA elsewhere. `:level` and positions count from 0 in the core and from 1 in ARIA.

**9. When the unseen tree should be the page.** If a page does not need the drawn look, `ui-wire`'s DOM view alone is the better answer: real elements, the browser's text, selection, find and translation. The drawn UI is for a program that must look the same on the desktop and in the browser, and for what is mostly drawing. Nobody should draw a form on a canvas only to rebuild it underneath.

### What stays worse than a DOM page

- Find in page finds the text of the tree and can only scroll to it, it marks nothing.
- The browser's translation and reader mode do not change the picture.
- Forced colours (Windows high contrast) need a theme of the program: [`theme-protocol`](theme.md) has to answer, not the tree.
- Text spacing and font size of the reader change nothing but the zoom.
- Rows out of view are not in the tree, one more at each edge excepted.

### What the host leaves room for

The stage with the listeners, `focus` only at its edge, the field as an element that can be moved, `beforeinput` in place of reading the field's value, and two names nothing else may use: the note `tree` and the operation `ui.access`.

### The steps to build it

1. Lisp: the note `tree` with a whole tree or an update, the operation `ui.access` with a request, the pacing of decision 2. Tests on the loopback bridge.
2. JavaScript: the tree as elements, patched by id, with the table of roles; places; the focus both ways.
3. The text field as a node: text, selection, secrets. It also ends the Android limit.
4. Proof: the accessibility tree that Chrome computes (`Accessibility.getFullAXTree`) against the core's for every program of the gallery, and a person with VoiceOver and NVDA.
