# CLOG read-through: ideas for `ui-protocol`

**Target:** the draft brief [ui.md](../capabilities/ui.md) (cl-stack#524) and slices U1 (webview) and UA (agent access).
**Question (user):** "continue work on UI protocol ideas - explore CLOG".
**Date:** 2026-12-12
**Method:** read the source of [rabbibotton/clog](https://github.com/rabbibotton/clog) at `86d0f19` (2026-10-30, BSD-3): `source/` (20.9k lines), `static-files/js/boot.js`, `clogframe/`, `tools/` (CLOG Builder), `CONCEPT.md`, `NATIVE.md`. Nothing was run. Follows [native-ui.md](native-ui.md), which gave CLOG one table row.

Proposals below are numbered **C1–C16**. None is in the brief yet.

---

## 1. What CLOG is, in the code

### Transport

- `boot.js` is 120 lines: open a websocket to `/clog`, `eval` every message.
- Server to client: JavaScript text. Every property set, DOM insert and event binding is a generated script.
- Client to server, three message forms:
  - `0`: ping, every 10 s;
  - `E:<html-id>:<event> <data>`: an event;
  - `<query-id>:<answer>`: the reply to a query.
- **Query:** `(width obj)` and every other property read sends a script, then blocks the calling thread on a semaphore (3 s timeout, a default answer on timeout).
- **Batching:** `with-connection-cache` collects scripts and sends them as one `(function(){…})()`. A query flushes the cache first.
- **Events:** `set-event` binds a jQuery handler whose body is `ws.send('E:…' + payload)`. The payload is a fixed string per event kind (mouse: `x:y:screenX:…`), parsed on the server by `parse-mouse-event` and friends. Options: `one-time`, `cancel-event` (`return false`), `pre-eval`, `post-eval`.
- **Threads:** one new thread per event, one per connection. `with-sync-event` is an optional per-connection lock. Handlers may block.
- **Reconnect:** the client retries every 500 ms with `?r=<connection-id>`. The server keeps the connection's data for `*reconnect-delay*` (7 s) after a close. Scripts sent while the socket is down are dropped (`execute` does nothing when the connection is gone).
- **Lost page:** `clog['html_on_close']` is HTML the client shows when the socket closes for good.
- **Garbage:** Lisp objects live in a per-connection hash table. An optional "browser GC" on each ping reports DOM nodes that are no longer connected.
- **Credential:** the connection id (128 random bits). A reconnect with a known id takes the session over. I found no origin check; not verified by running it.

### Object model

- Retained and imperative. A `clog-obj` is a connection id plus an HTML id. `create-div`, `create-button`, … build the DOM one call at a time. `(setf (text obj) …)` runs a script.
- `source/` is mostly one-to-one wrappers over DOM, canvas 2D, WebGL and multimedia APIs.
- **Hybrid creation:** `create-child` sends a whole HTML fragment; `attach-as-child` then wraps an element that already exists by id. `CONCEPT.md` says building element by element is "clearly slower" than a bulk write.

### Higher layers

- **clog-presentations** is two-way binding, not McCLIM presentations: `link-slot-and-form-element` defines a `(setf accessor) :after` method specialised with `eql` on one object, plus an `on-change` handler. One element per object.
- **clog-data:** `data-load-plist` / `data-write-plist` move a plist in and out of a panel's slots by name (form ↔ database row).
- **clog-gui:** a window manager inside one page: windows, menu bar, modal windows, toasts, veto events (`set-on-window-can-close`, `-can-move`, `-can-size`), keep-on-top, pin, maximise. Dialogs: `alert-dialog`, `input-dialog`, `confirm-dialog`, `prompt-dialog`, `form-dialog` (a field list in, an alist out), `server-file-dialog` (browses the **image's** file system).
- **Live-image helpers in clog-gui:**
  - `with-clog-debugger`: binds `*debugger-hook*` to a dialog listing `(compute-restarts)`, then `invoke-restart-interactively`;
  - `dialog-in-stream` / `dialog-out-stream`: Gray streams bound to `*query-io*`. Output accumulates as the prompt; a read opens an input dialog;
  - `clog-probe`: shows the value of a place in a dialog, lets the user type a new one, optional timeout or auto-refresh;
  - `clog-break`: "continue this thread?" dialog.
- **CLOG Builder (`tools/`):** a `.clog` panel file is HTML with `data-clog-*` attributes and Lisp source in `data-on-*` attributes. It generates a `defclass` with one slot per named child and a `create-…` function. `*supported-controls*` is a list of records per control (create function, properties with getters and setters, events) that drives the palette and the property sheet. Tool panels: threads, system browser, ASDF browser, REPL, object scope, probe panel, `add-inspector`.
- **CLOGFrame:** 20 lines of C++ on `webview.h`: `argv` gives title, port, width, height; `navigate("http://127.0.0.1:<port>")`; one bound function, `clogframe_quit`.
- **Plugins** (clog-ace, clog-terminal, clog-plotly): a static path (`add-plugin-path`) plus wrappers around a JavaScript library.

---

## 2. Where ui-protocol already differs, and should stay different

| CLOG | ui-protocol | Keep ours because |
|------|-------------|-------------------|
| Server sends JavaScript; client `eval`s | Ops as data over rpc-backend-htmx; strict CSP | `eval` needs `unsafe-eval`. Confirmed in `boot.js`; the earlier "avoid" stands |
| Property reads are blocking round trips | The mirror holds values; events carry payloads | No hidden latency, no 3 s timeouts, headless tests need no client |
| Retained objects, imperative calls | `ui-view` returns a tree; the reconciler emits five ops | One code path for webview, IUP and headless; op logs are testable |
| One thread per event, optional lock | One queue on the UI thread; `task` for slow work | No races in the model |
| Objects tracked per connection, GC by polling the DOM | Handles owned by the mirror; `destroy` is explicit | Nothing to leak |
| Connection id is the only gate | Token gate plus policy-protocol | Tauri-style capability rules |
| Closures as handlers | Handlers are data | Agent access, `equal` diffing |

---

## 3. Ideas worth taking

### Transport and webview backend (U1)

- **C1. Reconnect is a full resync.** CLOG drops what was sent while the socket was down, so a reconnected page can be stale. In U1 every commit carries a sequence number. An SSE reconnect whose `Last-Event-ID` is not the latest gets the whole tree again (one render of the mirror). The brief says nothing about reconnects today.
- **C2. "Image gone" page.** CLOG's `html_on_close`. A tool window outlives image restarts: when the SSE stream ends, the page shows "image disconnected", keeps the last view greyed out, retries, and resyncs (C1) when the image is back. In `:helper` mode the helper window stays open across an image restart if the port and token can be reused; otherwise it closes.
- **C3. Bulk first paint and bulk subtrees.** CLOG's own advice: bulk HTML, then attach. In U1 the first commit is one canvas-rendered document. A new subtree (reconciler rule 2) goes out as one HTML fragment, one swap. The webview backend folds the `create` / `insert` ops of a subtree; it does not send them one by one.
- **C4. One frame per commit.** CLOG's `with-connection-cache`. All swaps of one reconcile travel as one SSE event, so the page never shows half a commit.
- **C5. Fixed event payloads, small static script.** CLOG's per-event payload strings are the right idea done with `eval`. U1 ships one static script (CSP `script-src 'self'`) with a fixed table: event kind → fields sent. No per-node generated code.
- **C6. Helper executable.** CLOGFrame shows how little it takes. Changes for ours:
  - the token does not go in `argv` (visible in `ps`): pass it on stdin or in the environment;
  - no bound quit function (`webview_bind` is ruled out): the helper exits when its stdin closes or the window closes;
  - open: one helper per window, or one helper that opens several windows on request (see §4).

### Protocol

- **C7. `query` command.** Some facts exist only in the client: measured size of a node, scroll position, text selection. CLOG reads them with blocking queries. Ours: `(query key-path what handler)`, where WHAT is from a fixed list (`:bounds`, `:scroll`, `:selection`). The answer arrives as a message. Headless answers from the mirror or a script. This also serves open question 15 (bounds for vision models).
- **C8. Raw pointer and key events on `drawing-view` only.** CLOG gives every element mouse, pointer, touch, wheel and keyboard events and sends each `mousemove` unthrottled. ui-protocol keeps widgets semantic. `drawing-view` (U4) gets `:on-pointer` and `:on-key` with a declared rate limit (`:pointer-rate 60`), coalesced in the client.
- **C9. `toast` / `notify`.** CLOG's `alert-toast`. The brief has `alert` but nothing that goes away by itself. A `(notify text &key kind seconds)` command: an in-window toast on webview, a native notification where the backend has one.
- **C10. More `window` slots.** From clog-gui: `:state` (`:normal` `:maximized` `:minimized` `:fullscreen`, echo-suppressed like input values), `:always-on-top`, optional `:x` / `:y`. Inspector and probe windows want always-on-top.
- **C11. File chooser on the image's side.** A native file dialog returns paths on the machine that shows the window. In `:browser` mode, or with a remote image, those paths mean nothing to the image. CLOG's `server-file-dialog` browses the image's file system. Ours: `file-chooser` takes `:where :image | :display`; `:image` is drawn from canvas components over pathlib-protocol. `:browser` mode supports only `:image` plus upload.

### Forms and binding

- **C12. Field binding without boilerplate.** CLOG's "presentations" are two-way slot binding. The Elm-shaped equivalent: a helper `(field model 'name)` that returns `:value (name model) :on-change '(:set name)`, and a mixin whose `ui-update` handles `(:set slot value)`. Coercion and validation go through schema-protocol (CLOG's `transform-to-lisp`). Home: `ui-protocol/forms`, after U1.
- **C13. `form-dialog` from a schema.** CLOG builds a dialog from a field list and returns an alist. Ours: a schema-protocol schema in, a `dialog` subtree out, the validated value as a message.

### Live-image tooling (the "tooling first" goal)

- **C14. Restart chooser and `*query-io*` in a window.** The best idea in CLOG for us.
  - A condition in `ui-update`, `ui-view` or a `task` shows a window: the report, the restarts as buttons (`retry-message`, `skip-message`, …).
  - Interactive restarts read through a Gray stream that asks in a dialog.
  - A blocking call for worker threads, `(ui-ask run alert-spec)`, waits for the answer through the queue.
  - The same data shows in the agent tree (UA), so an agent can pick a restart.
  - Where: `ui-protocol/debugger`. It builds on the existing restarts table and adds no new conditions.
- **C15. Tool windows as gallery programs.** CLOG Builder's panels are the list to start from: threads, inspector (object scope), probe (watch a place, refresh on `every`), system browser, restarts (C14). Each is a `ui-protocol/gallery` program, so every backend probe runs real tools. A probe that takes typed input and evaluates it goes through policy-protocol.
- **C16. Node-class registry as data.** Builder's `*supported-controls*` records drive its palette and property sheet. For us the same record per node class (props with types, handlers with payload shape, capabilities needed) is read from the classes once and serves: the agent tree's "what can I do here" (UA), the a11y lint, generated docs, and a later builder if there ever is one. `(ui-node-info class)` returns it as a schema-protocol value.

---

## 4. New open questions for the brief

16. **Several windows in `:browser` and `:helper` modes.** CLOG answers with a window manager inside one page. Options for ui-protocol: one tab or helper window per `window` root; `dialog` as an HTML `<dialog>`; `menu-bar` drawn in the page; `tray` reported as unsupported.
17. **Several viewers of one run.** CLOG gives each browser tab its own session and state. ui-protocol has one mirror per run, so a second tab on the same URL could show the same live view (ops broadcast to all, full resync on join, C1). That fits agent access (an agent is one more viewer) and the collaborative-spaces idea. Or the second client is refused. Which?
18. **Third-party JavaScript widgets** (code editor, terminal, plots): CLOG wraps them as plugins. A `web-component` node (custom element from an allowlisted static path, props as attributes, events as `CustomEvent` with JSON detail) stays inside the strict CSP. It is webview-only, so `backend-capabilities` must report it. In or out?
19. **Live re-render.** After `ui-view` is redefined in the REPL the window changes only on the next message. A `(ui-refresh &key run)` that re-runs the view would close the loop. CLOG Builder re-renders a panel on save.

---

## 5. Not taking

- The eval bridge, blocking property reads, one thread per event.
- The in-page window manager as the main model: native windows come first; see question 16 for `:browser` mode.
- `.clog` files with Lisp source in HTML attributes. Views are Lisp functions; a visual builder is not planned.
- `clog-data`'s SQL string builders and `clog-auth` / `clog-web`: outside ui-protocol (dbi and web stack have their own protocols).
- CLOG as a dependency or a backend. It pulls clack, hunchentoot, websocket-driver, cl-dbi and sqlite, and its bridge fails the CSP rule.
