# ui-protocol (U0–U5) — native cross-platform desktop UI

**Issues:** [ui-protocol#11](https://github.com/egao1980/ui-protocol/issues/11) (agent access, slice UA) · [cl-stack#1096](https://github.com/egao1980/cl-stack/issues/1096) (async, distributed and offline rules, slice UD) · [cl-stack#1118](https://github.com/egao1980/cl-stack/issues/1118) (windowed collections, choose, restoration, re-parenting, slice UL) · [cl-stack#1130](https://github.com/egao1980/cl-stack/issues/1130) (the wider vocabulary and node state, slice UN)
**Research:** [native-ui.md](../research/native-ui.md): survey, five spikes, the user's decisions in [§9](../research/native-ui.md#9-decisions-2026-11-28)
**Research (CLOG):** [clog.md](../research/clog.md): source read-through, proposals C1–C16; the user's picks are in [Decisions (user, 2026-12-12)](#decisions-user-2026-12-12)
**Research (CLIM, McCLIM):** [clim.md](../research/clim.md): architecture, applicability, proposals M1–M14; the user's picks are decisions 16–20
**Research (Flutter, Flet, A2UI):** [flutter.md](../research/flutter.md): design lessons, proposals F1–F16; all accepted (decision 23)
**Research (open-source libraries):** [ui-oss-libraries.md](../research/ui-oss-libraries.md): what live frameworks, native toolkits, component and accessibility libraries, app shells and agent UI protocols offer that this brief lacks; proposals O1–O27; all accepted (decision 24)
**Research (concurrent modification):** [ui-concurrent-modification.md](../research/ui-concurrent-modification.md): sync engines, presence, locks, conflicts, suggestions; proposals X1–X14; all accepted (decision 25), built as decision 26 directs
**Builds on:** [canvas](canvas.md) (canvas-protocol 0.3.0 component classes) · [tui](tui.md) (the init / update / view shape) · [event-protocol](event-protocol.md) 0.2.2 (`submit`, `wake-call`, `sleep*`) · [http-server](http-server.md) and rpc-backend-htmx (U1 only)
**Status:** brief **draft** (2026-11-28), for review. Nothing here is locked or sealed. U0 is published (0.2.2). Slice **UA** (agent access) is published as **0.3.0**: its sections below are the sealed contract, with the choices it made listed in [UA contract decisions](#ua-contract-decisions) for review. Demo: cl-stack-demos [`harness/ui-agent`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-agent). Slice **UD** (async, distributed and offline rules in the run engine) is published as **0.4.0**: [UD contract](#ud-contract) is the sealed contract, with its choices in [UD contract decisions](#ud-contract-decisions) for review. Demo: cl-stack-demos [`harness/ui-offline`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-offline). Slice **UL** (windowed collections, `choose`, restoration records and the hand-off, re-parenting by run key, a linear reconciler) is published as **0.6.0**: [UL contract](#ul-contract) is the contract, with its choices in [UL contract decisions](#ul-contract-decisions) for review. Demo: cl-stack-demos [`harness/ui-collections`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-collections). Slice **UN** (the wider vocabulary and node state) is published as **0.8.0**, on canvas-protocol **0.9.0**: [UN contract](#un-contract) is the contract, with its choices in [UN contract decisions](#un-contract-decisions) for review and what the code does in [UN as built](#un-as-built-080). Slice **UT** (`ui-protocol/debugger` and the gallery tool windows) is published as **0.9.0**, the current version: [UT contract](#ut-contract) is the contract, with its choices in [UT contract decisions](#ut-contract-decisions) for review and what the code does in [UT as built](#ut-as-built-090). Demo: cl-stack-demos [`harness/ui-debugger`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-debugger). Slice **U1** is published as **ui-backend-webview 0.1.0** on **cl-stack-webview 0.12.0.1** ([binding brief](cl-stack-webview.md)), complete on Windows (WebView2): [U1 contract](#u1-contract-ui-backend-webview-010) is the sealed contract, with its choices in [U1 contract decisions](#u1-contract-decisions) for review. Demo: cl-stack-demos [`harness/ui-webview`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-webview). Slice **UW** (the wire, version 1.0, with its conformance suite) is published as **ui-wire 0.1.0**, in its own repository [`egao1980/ui-wire`](https://github.com/egao1980/ui-wire): [UW contract](#uw-contract) is the contract, with its choices in [UW contract decisions](#uw-contract-decisions) for review and what the release added in [UW as built](#uw-as-built-ui-wire-010). Demo: cl-stack-demos [`harness/ui-wire`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-wire).

A CLOS protocol for desktop windows driven from a Lisp image. A program is a model with `ui-update` and `ui-view`, the Elm shape tui-protocol already uses. `ui-view` returns a declarative tree of canvas-protocol components plus window-level nodes. A reconciler in the protocol diffs successive trees into five operations (create, set, insert, remove, destroy). Backends implement only those operations and report native events, which the protocol turns into messages.

```text
app: (defmethod ui-update …) (defmethod ui-view …) (defmethod ui-subscriptions …)
                         │ tree of nodes (values)
ui-protocol (stack-ui): program GFs, commands, subscriptions, node classes,
                        reconciler (tree diff → ops), run loop, ui-call, conditions
                         │ ops ↓   events ↑
   ┌─────────────────────┼──────────────────────┬───────────────────────┐
ui-protocol/headless   ui-backend-webview      ui-backend-iup          later: ui-backend-rfw,
(U0: records ops,      (U1: canvas HTML in     (U2: native widgets     canvas-backend-impeller
 Rove on 3 OSes)        a system webview)       through IUP 4)          drawing views (U4)
```

---

## Purpose

- **Tooling first.** Tool windows for a live image: inspectors, dashboards, agent views, test result browsers. They must open from the REPL or from an agent and keep the image's REPL and agents working.
- **Apps second, same protocol.** The same program runs as a shippable desktop app with native widgets (U2) and a bundle (U3). Nothing in the program changes between backends.
- **One vocabulary with canvas.** A canvas page and a ui window use the same component classes, so a view written for one is close to free on the other.
- **Open to agents.** An agent reads the tree of a running window and drives it by key path, on any backend, under a policy. See [Agent access](#agent-access).
- **Testable without a display.** The whole protocol, including event handling and the reconciler, is tested by recording operations on a headless backend on Linux, macOS and Windows.

## Non-goals

- **No `web-component` node.** Third-party JavaScript widgets (code editor, terminal, plots) are wrapped as canvas-protocol components and served through the HTTP stack (user, 2026-12-12). A backend that cannot show one reports it through `ui-unsupported-node`.
- A widget toolkit drawn by us. Self-drawn widgets need layout, focus, text editing, IME and AccessKit: about a year of work for a non-native look ([§7](../research/native-ui.md#7-googles-low-level-stack-a-gpu-canvas-backend)). U4 adds GPU **drawing surfaces**, not widgets. **Reversed by the owner on 2026-12-25 for one backend**: [Self-drawn backend on Impeller](#self-drawn-backend-on-impeller-ui).
- A CAPI-compatible facade (`define-interface`). Not now; revisit after U2 (decision 7).
- A binding as the product. `cl-stack-iup` and `cl-stack-webview` exist to serve backends. Apps do not call them.
- A layout engine of our own inside ui-protocol. Layout is the canvas containers (`stack`, `grid`) and whatever the backend's native layout does with them. Since decision 27, layout constraints are data on a container, solved by [optimize-protocol](optimize.md): [Layout constraints](#layout-constraints).
- Mobile. rfw (U5) is an experiment, and the spike happens separately.
- Evaluating rules. `enabled` / `visible` / `required` are booleans on nodes. Programs compute them with the logic family (see [Rules](#rules-and-enabling-logic)).
- Delivery inside ui-protocol. It is `cl-repo bundle` (U3), shared by every app.

---

## Decisions (user, 2026-11-28)

From [native-ui.md §9](../research/native-ui.md#9-decisions-2026-11-28):

| # | Decision |
|---|----------|
| 1 | Both goals, tooling first: live-image tool windows first, shippable apps later, on the same protocol |
| 2 | U1 is `ui-backend-webview` (webview/webview showing canvas-protocol HTML and htmx). U2 is `ui-backend-iup` (a generated IUP 4 binding, native widgets) |
| 3 | Reuse canvas-protocol's component classes, plus window-level nodes and message slots |
| 4 | zlib is allowed (SDL3 for the U4 Impeller canvas). [LICENSE-POLICY](../LICENSE-POLICY.md) already lists it |
| 5 | An rfw spike happens separately; U5 waits for its result |
| 6 | Delivery comes later, as a `cl-repo bundle` command |
| 7 | No CAPI facade for now |

## Decisions (user, 2026-12-12)

From the [CLOG read-through](../research/clog.md). C-numbers are that note's proposals.

| # | Decision | Where in this brief |
|---|----------|---------------------|
| 8 | **Several views of one run.** The aim is a multi-view, multi-device interface for the same app, or for an app recombined from parts | [Several views](#several-views) |
| 9 | Restart chooser and `*query-io*` in a window (C14); tool windows as gallery programs (C15) | [Live-image tooling](#live-image-tooling) |
| 10 | `query` command (C7), raw pointer and key events on `drawing-view` only (C8), `notify` (C9), more `window` slots (C10) | [Commands](#commands), [New nodes](#new-nodes) |
| 11 | Field binding (C12) and form dialogs from a schema (C13) | [Forms](#forms) |
| 12 | Webview backend: bulk first paint and bulk subtrees (C3), one frame per commit (C4), fixed event payloads from one static script (C5), helper executable rules (C6) | [Webview backend rules](#webview-backend-rules-u1) |
| 13 | Third-party JavaScript widgets (code editor, terminal, plots) are wrapped as canvas-protocol components served through the HTTP stack. ui-protocol gets no `web-component` node | [Non-goals](#non-goals) |
| 14 | A redefinition is a message. No separate `ui-refresh` call | [Subscriptions](#subscriptions) |
| 15 | **File chooser: the UI part is in ui-protocol, file discovery is not.** The node shows and picks; what exists to pick comes from a path source outside the protocol. Likewise, how window roots map to surfaces is below the protocol | [File discovery](#file-discovery), [Several views](#several-views) |
| 16 | **Async and distributed from the start.** Every interaction is non-blocking, views attach and detach, and a disconnect is a normal event. This is a rule for the whole protocol, not a later slice | [Async and distributed](#async-and-distributed) |
| 17 | **Declared commands** (M1, M2): a declaration per message (name, typed arguments, documentation, group); enabling is one rule per command | [Declared commands](#declared-commands) |
| 18 | **Argument types are schema-protocol.** No CLIM-style presentation-type system | [Declared commands](#declared-commands) |
| 19 | **View classes are logical.** One UI can have several view classes on the same backend and the same device. A view class is not derived from the device or the backend | [Several views](#several-views) |
| 20 | Memoized subtrees (`cached`, M9): when a measured need appears. The `presentation` node (M3): to be looked into, not decided | open question 8 |
| 21 | **Offline capable.** A view keeps working when its link drops, and there is a robust way to wait for the reconnect and to handle drops. Defaults: queue value changes, drop pointer noise, block destructive commands. Away is for ever. No local-first apps: a local app is one whose link is unlikely to drop | [Offline and reconnect](#offline-and-reconnect) |
| 22 | **Models can be facaded, overlaid, proxied and aggregated, and so can UIs.** Recombined apps, local workers and distribution are composition, of models, of UIs, or of both | [Composed models](#composed-models-and-uis) |
| 23 | **The Flutter read-through's proposals F1–F16 are accepted.** For F12, which alternative a view shows is decided by **logic-protocol matching**, not by fixed width classes. Rules are revalidated spreadsheet-style: a fact-change (dirty) event revalidates only the rules that depend on that fact | [From the Flutter read-through](#from-the-flutter-read-through) |

## Decisions (user, 2026-12-24)

| # | Decision | Where in this brief |
|---|----------|---------------------|
| 24 | **The open-source library check's proposals O1–O27 are accepted**, all of them: the wider node vocabulary, node states, the event and latency rules, recovery, the command and key-binding items (in [command.md](command.md)), the agent-access vocabulary and lints, the secrets path, MCP Apps in both directions, and the platform items | [From the open-source library check](#from-the-open-source-library-check) |
| 25 | **The concurrent-modification proposals X1–X14 are accepted**, all of them: stale rules and event results, conflicts kept in the overlay, presence, attribution, follow mode, claims, the `:suggest` access level, checkpoints, expiring approvals, a checked model of the protocol | [Concurrent modification](#concurrent-modification) |
| 26 | **Direction: use the full power of Lisp, Datalog and SAT; steer towards recomposable dynamic applications and AI agent interaction; take into account that the stack has a WASM toolchain.** Mechanisms are built from the logic family and from Lisp, not copied from JavaScript libraries; each is defined per part so it survives recombination, also at run time; agents are participants from the start. **WebAssembly is used only when needed**, for example when the UI is in a browser (user, same day) | [How it is built](#how-it-is-built), [Recomposition](#recomposition), [Agents as participants](#agents-as-participants), [View-side logic in WebAssembly](#view-side-logic-in-webassembly) |
| 27 | **Layout constraints are solved by an optimization protocol.** The stack gains linear and quadratic programming as a protocol with backends, beside SAT and logic, "to implement layout constraints and other similar problem solving" | [optimize.md](optimize.md), [Layout constraints](#layout-constraints) |

## Proposed decisions (this brief, for review)

These go beyond the user's decisions. Each one is open until the brief is approved.

| Topic | Proposal | Why |
|-------|----------|-----|
| **Message slots** | ui-protocol defines a subclass per canvas component (`stack-ui:text-input` is a `canvas:text-input` and a `ui-node`) with `key`, handler, `enabled`, `visible` and `a11y` slots. Plain canvas instances are also accepted as nodes (key from `component-id`, no handlers) | Literal "message slots" on the same classes; canvas `render` methods apply unchanged, which is what U1 needs; canvas-protocol gets no UI concepts |
| **canvas-protocol 0.4.0** | An **export-only** minor before U0: the slot readers (`card-title`, `input-name`, `stack-direction`, …) and `validate-component` | ui-protocol must read props and validate subclasses without `::`. No behaviour change in canvas |
| **Handlers are data** | A handler is a symbol or a list of readable data (symbols, numbers, strings, characters, lists). An event with a payload delivers `(append (ensure-list handler) payload)`; one without delivers the handler as it is. Functions are refused (`ui-tree-error`) | Trees compare with `equal`, so op logs are deterministic; trees can cross a process boundary (U1 helper mode, U5 rfw) |
| **Window events are window slots** | `:on-close`, `:on-resize`, `:on-focus`, `:on-drop` on `window`. Subscriptions cover what no node owns: timers, appearance and scale changes, app activation, global shortcuts | One way to say each thing; window handlers are diffed like every other handler |
| **Clipboard is commands** | `(clipboard-write text)` and `(clipboard-read handler)` commands, not a node | It has no on-screen presence, and a write is one-shot: a node would re-write on each render or need edge detection |
| **Two leaves canvas lacks** | `button` (label, `:on-click`) and `text` (a string; bare strings in children become `text` nodes) | canvas has only `submit-button`, tied to forms. Upstreaming `button` into canvas is open question 7 |
| **Controlled inputs, echo suppressed** | Input `:value` is set from the model. When a change event reports value V for a node, the reconciler records V, so re-rendering with V emits no `set` | Typing, the caret and IME composition survive the round trip through the model |
| **Reconciler is a pure function** | `(reconcile mirror tree) → (values ops mirror)` with no backend; `run-ui` calls it on the UI thread | Golden op lists are the sealed tests; parity between backends is a comparison of op logs |
| **Headless backend in the protocol repo** | `ui-protocol/headless` (package `stack-ui-headless`), not its own repo; plus `ui-protocol/gallery`, the programs every backend probe runs | One repo, one test-op, one team-solve run for U0; the gallery is Toga's testbed idea |
| **Webview transport** | rpc-backend-htmx on loopback (token gate, strict CSP, SSE) carries events and out-of-band swaps. No `webview_bind`, no `webview_eval` | Own stack first; the page is an ordinary canvas page, so headless Chrome (browser-protocol) can test it |
| **Webview modes** | `:in-process` (the webview owns the initial thread), `:helper` (a small native process opens the window on the loopback URL; the default for live images) and `:browser` (the system browser) | Tooling first: the helper keeps the image's threads untouched ([§3.1](../research/native-ui.md#31-threading-macos-main-thread-vs-event-protocol), "out-of-process option") |
| **Main thread** | Import `trivial-main-thread` (zlib, now on Codeberg) into cl-stack-systems for SBCL, CCL and ECL, rather than writing our own | Third-party code that covers the need goes in as an import, not a private reimplementation |
| **Float traps** | One macro, `with-toolkit-float-traps`, over the imported `float-features` | Every backend needs it ([§3.2](../research/native-ui.md#32-sbcl-specific-ffi-findings-spikes)); one definition |
| **Accessibility lint** | `a11y-violations` scans a tree the way canvas's `csp-violations` does: an interactive node with no accessible name is a violation | Engine and native a11y depend on names the program gives; a lint is checkable in Rove, a screen reader is not |
| **Agent access in the protocol** | `ui-tree`, `ui-find`, `ui-act`, `ui-wait-for`, `ui-watch` and `ui-runs` in ui-protocol, built on the mirror; access through policy-protocol; MCP tools in lisp-mcp ([Agent access](#agent-access)) | The mirror, key paths and data handlers already give a backend-independent tree; one implementation serves every backend, and no agent needs screen coordinates |
| **Native package names** | `cl-stack-webview`, `cl-stack-iup`, `cl-stack-sdl3`, `cl-stack-impeller` | Same pattern as `cl-stack-zstd`, `cl-stack-icu`, `cl-stack-duckdb`: native overlays plus a thin CFFI layer |

---

## The model

### Program

| Generic function | Returns | Default |
|------------------|---------|---------|
| `(ui-init program)` | `(values model command)` | `(values nil nil)` |
| `(ui-update program model message)` | `(values model command)` | `(values model nil)` |
| `(ui-view program model)` | a `window`, a `tray`, or a list of them (the roots) | none: required |
| `(ui-subscriptions program model)` | a list of subscriptions | `nil` |

`ui-view` and `ui-subscriptions` are pure: they return values and change nothing. They run after every batch of messages, not after each message.

### Messages

- A message is any Lisp object. Programs usually use keywords and lists (`:save`, `(:set-name "Bob")`), or their own structs.
- Messages come from handlers (events on nodes), command results, subscriptions and `ui-send`, which is thread-safe.
- The protocol defines no message classes. tui-protocol's `key-message` and the rest have no counterpart: a native widget reports what happened to it, not raw keys.

### Commands

| Command | Shape | Effect |
|---------|-------|--------|
| `:quit` | `:quit` | Close every window and return the model from `run-ui` |
| `(tick seconds &key (message :tick))` | `(:tick seconds :message m)` | After SECONDS, deliver M with the run's clock time appended |
| `(batch &rest commands)` | `(:batch …)` | Run each command; NILs dropped |
| `(task function &key message error-message)` | `(:task f …)` | Run F off the UI thread (event-protocol `submit` when a loop is bound, else a fresh thread). A non-NIL result is sent as a message, or appended to MESSAGE. A condition is sent appended to ERROR-MESSAGE, or re-signalled on the UI thread if there is none |
| `(effect function)` | `(:effect f)` | Run F on the UI thread after the current reconcile, with the backend bound. A non-NIL result is sent as a message. This is the "ui-call" command: an escape hatch for imperative native calls |
| `(focus key-path)` | `(:focus path)` | Give keyboard focus to the node at KEY-PATH |
| `(clipboard-write text)` | `(:clipboard-write text)` | Put TEXT on the clipboard |
| `(clipboard-read handler)` | `(:clipboard-read h)` | Deliver the clipboard text (or NIL) appended to H |
| `(query key-path what handler)` | `(:query path what h)` | Ask the view for a fact only it knows. WHAT is one of `:bounds` (x y width height, logical pixels), `:scroll` (x y), `:selection` (start end, or selected keys). The answer is delivered appended to H; NIL when the node is gone. With several views, the view that caused the current message answers, or the first attached one |
| `(notify text &key kind seconds)` | `(:notify text …)` | A message that goes away by itself (default 5 s). An in-window toast on the webview; a native notification where the backend has one. KIND as for `alert` |

`query` never blocks: there is no synchronous read of view state (CLOG's blocking property reads are what this replaces). The headless backend answers from values set with `ui-set-fact`.

The first four have the same list shapes as tui-protocol's commands, so a later shared `program-protocol` can take them over unchanged.

### Subscriptions

A subscription is a value. After each batch the run diffs the new list against the old one by `equal`: it starts the new ones and stops those that are gone.

| Subscription | Delivers |
|--------------|----------|
| `(every seconds message)` | MESSAGE with the clock time appended, every SECONDS |
| `(app-event kind message)` | KIND is one of `:appearance` (light or dark, appended), `:scale` (display scale), `:activate`, `:deactivate`, `:reopen` (macOS dock click), `:open-files` (pathnames) |
| `(shortcut chord message)` | MESSAGE when CHORD is pressed in any window of the app. Chords use canvas-protocol's `key-chord` names |
| `(redefined message)` | MESSAGE with the list of redefined names appended, when tooling reports a redefinition that touches the program (`ui-notify-redefined names`, called by lisp-mcp's `repl-compile` and editor hooks). Any delivered message causes a new `ui-view`, so the window updates without a `ui-refresh` call. A program that does not subscribe still re-renders: the run then delivers nothing to `ui-update` and only re-runs the view |

| `(view-event message)` | MESSAGE with the kind (`:attach`, `:away`, `:back`, `:detach`), the view id and the view class appended, when a view's link changes (0.4.0, [UD contract](#ud-contract)) |

Timers go through `backend-schedule`, so the headless backend runs them on a virtual clock (`ui-advance`).

### Relation to tui-protocol

| | tui-protocol | ui-protocol |
|---|---|---|
| Program | `tui-init`, `tui-update` | `ui-init`, `ui-update`: the same signatures |
| View | `tui-view` draws on a fresh cell canvas | `ui-view` returns a node tree |
| Diff | canvas against canvas → VT bytes | tree against tree → five ops |
| Messages | structs for keys, mouse, paste, resize | program data from handlers; no input structs |
| Commands | `:quit`, `tick`, `batch`, `task` | the same shapes, plus `effect`, `focus`, the clipboard |
| Subscriptions | none (the loop polls input) | `ui-subscriptions` |
| Sending | `tui-send`, `*tui*` | `ui-send`, `*ui*` |
| Threads | one loop thread; tasks on new threads | the UI thread; tasks through event-protocol |

ui-protocol does **not** depend on tui-protocol. It copies the shape. The research recommends extracting a shared `program-protocol` only when a second consumer exists ([§4.1](../research/native-ui.md#41-layers)). ui-protocol is that consumer, so the extraction can follow U0 (open question 5).

---

## The tree

### Nodes and keys

- A node is a `ui-node` (any class below) or a plain canvas `component`. A string in a children list is a `text` node.
- **Key.** `:key` if given, else `component-id`, else the class name and the position among siblings. Keys are compared with `equal` and must be unique among siblings: a duplicate signals `ui-duplicate-key`, with the restart `use-positions` (positional keys for that list).
- **Key path.** The keys from a root to a node, such as `("main" "form" "name")`. Tests, `focus` and `ui-fire` address nodes by key path, never by handle.
- **Props.** `(node-props node)` returns an alist in a fixed order per class. It holds every value slot, handlers and `a11y` included; children are not props. Props compare with `equal`.
- **Label-like slots are strings.** In a ui tree, card titles and footers, details summaries, fieldset legends and input labels must be strings or NIL. The constructors check this (`ui-tree-error`), because a native label holds text, not a tree.
- **Common slots.** Every `ui-node` has `key`, `enabled` (default T), `visible` (default T) and `a11y`.

### Canvas components

The ui subclass takes the canvas constructor's arguments, minus the htmx ones (`:link`, `:target`, `:swap`), plus `:key`, the handlers below, `:enabled`, `:visible` and `:a11y`.

| canvas class | ui handlers (payload) | webview (U1) | IUP (U2) |
|--------------|-----------------------|--------------|----------|
| `stack` (direction, gap) | — | canvas HTML | `IupVbox` / `IupHbox` (`GAP`) |
| `grid` (columns) | — | canvas HTML | `IupGridBox` (`NUMDIV`) |
| `card` (title, footer) | — | canvas HTML | `IupFrame` (`TITLE`) |
| `details` (summary, open) | `:on-toggle` (open-p) | `<details>` | `IupExpander` |
| `fieldset` (legend) | — | canvas HTML | `IupFrame` |
| `tabs` (tabs, active) | `:on-select` (tab key) | canvas HTML; tab buttons post events | `IupTabs`; the active pane is the only child |
| `code-block` (text, language) | — | `<pre><code>` | `IupText` (multiline, read-only, monospace) |
| `kv-list` (pairs) | — | `<dl>` | two-column `IupGridBox` of labels |
| `badge` (text, status) | — | canvas HTML | `IupLabel` with a status colour |
| `table` (rows, columns, sort, page, page-size, caption) | `:on-sort` (sort string, `"name"` / `"-name"`), `:on-page` (page), `:on-activate` (row index) | canvas HTML | `IupMatrixEx` or `IupList` (U2 decides) |
| `form` (children) | `:on-submit` (field plist, keyword → string, ready for `coerce-form`) | `<form>` posting the fields | container; submit collects child values |
| `text-input`, `textarea` | `:on-change` (string), `:on-submit` (string; Enter in `text-input`) | `<input>` / `<textarea>` | `IupText` (`MULTILINE` for textarea) |
| `number-input` | `:on-change` (string, as typed) | `<input type=number>` | `IupText` (`SPIN`) |
| `date-input` | `:on-change` (ISO date string) | `<input type=date>` | `IupDatePick` |
| `checkbox` | `:on-change` (boolean) | `<input type=checkbox>` | `IupToggle` |
| `select-input` (options) | `:on-change` (value string) | `<select>` | `IupList` (`DROPDOWN`) |
| `submit-button` | `:on-click` | `<button>` | `IupButton` |
| `chart` | — | `*chart-backend*` (canvas-backend-svg) | `ui-unsupported-node` until U4 (`use-placeholder` shows title and description) |

Not in the ui vocabulary:
- `live-region`: the model already drives updates. Use `:a11y '(:live :polite)` on any node.
- `file-input`: use the `file-chooser` node. A webview upload gives no path, so the two payloads would differ.
- Raw html-protocol nodes (`el`): only where `backend-capabilities` lists `:raw-html` (the webview). Elsewhere they signal `ui-unsupported-node`.

### New nodes

| Node | Slots | Handlers (payload) | Notes |
|------|-------|--------------------|-------|
| `button` | label | `:on-click` | Not tied to a form |
| `text` | string | — | Bare strings in children |
| `window` | title, width, height, min-width, min-height, resizable, state (`:normal` `:maximized` `:minimized` `:fullscreen`; echo-suppressed like input values), always-on-top, x, y (optional; NIL lets the platform place it); children | `:on-close` (none), `:on-resize` (width height), `:on-state` (state), `:on-focus` (focused-p), `:on-drop` (pathnames), `:on-drop-text` (text, 0.23.0) | A root. With no `:on-close`, closing the last window runs `:quit`. Sizes are logical pixels |
| `menu-bar` | menus | — | A child of `window`. On macOS the key window's bar is the app menu |
| `menu` | label, items | — | Items are `menu-item`, `menu-separator` or nested `menu` |
| `menu-item` | label, shortcut (a key chord), checked | `:on-click` | Shortcuts are shown and bound by the backend |
| `menu-separator` | — | — | |
| `dialog` | title, modal (default T); children | `:on-close` | A child of `window`. Shown while it is in the tree; the program removes it. Never a nested modal loop |
| `alert` | text, title, kind (`:info` `:warning` `:error` `:question`), buttons: an alist of label → handler | `:on-close` | Native message box where the backend has one |
| `file-chooser` | source (a path source, see [File discovery](#file-discovery); default: the display's local file system), mode (`:open` `:save` `:directory`), title, filters (an alist of name → patterns), multiple, initial directory | `:on-choose` (list of pathnames), `:on-cancel` | Shown while in the tree, like `dialog` |
| `tray` | icon (an asset name), tooltip, menu | `:on-click` | A root, beside windows. `:tray` in `backend-capabilities` |
| `drawing-view` | draw-list, draw-version, width, height, pointer-rate (moves a second, default 60); [rules](#drawings-0220) | `:on-pointer` (kind x y buttons modifiers), `:on-key` (kind chord): the only node with raw input. Moves are coalesced in the view to the declared rate | A GPU drawing surface; one a11y node (label and description) |

`presentation` (McCLIM's idea, [§4.3](../research/native-ui.md#43-what-to-do-with-the-other-candidates)) is not in U0. A design for it is sketched in [clim.md, M3](../research/clim.md#presentations-answers-open-question-8); it is still to be looked into (open question 8).

### Accessibility fields

`:a11y` is a plist: `:label`, `:description`, `:live` (`:polite` / `:assertive`), `:hidden`, and since slice UA `:secret` and `:merge` (see [Agent access](#agent-access)). Roles come from the class, not from the program.

- `a11y-violations tree` returns a list of `(:kind k :key-path p)`. Kinds: `:unnamed` (an interactive node with no label and no `:a11y :label`), `:unnamed-image` (a chart or drawing view with no title or description).
- Since 0.6.0 `a11y-violations` walks every alternative of a `choose`, each under the choose's key, and reports the violations of any alternative (slice UL; `choose` is in the [UL contract](#ul-contract)).
- On the webview the fields become `aria-*` attributes on canvas's semantic HTML. On IUP each native control supplies its role, and the label goes wherever the driver exposes one. That mapping is unverified ([§3.3](../research/native-ui.md#33-accessibility)).

### Rules and enabling logic

Per the workspace rule, enabled, visible and required states, mode-dependent menus and selection constraints are computed with `policy-protocol` or `logic-protocol` in the program. They are not `cond` chains in `ui-view`. ui-protocol only takes the booleans. A helper system, `ui-protocol/policy`, can follow U1 if programs repeat the same glue.

---

## The reconciler

`(reconcile mirror tree) → (values ops mirror)`. MIRROR is the previous result (NIL at first), and TREE is the new view. It runs only on the UI thread, inside `run-ui`. Tests call it directly.

**Ops** (an op log is a list of these):

| Op | Meaning |
|----|---------|
| `(:create handle class props)` | Make a native object for a node. HANDLE is a positive integer that is never reused within a run |
| `(:set handle prop value)` | One prop changed |
| `(:insert parent handle index)` | Attach HANDLE as child INDEX of PARENT. Roots go under handle 0, the app |
| `(:remove parent handle)` | Detach |
| `(:destroy handle)` | Free HANDLE and its whole subtree |

**Rules:**
1. Children are matched by key. Same key and same class: diff the props (one `set` per changed prop, in prop order), then diff the children. Same key and a different class: replace (remove, destroy, create).
2. A new subtree is built bottom-up: create the node, create and insert its children, then insert it into the live tree. A backend therefore sees a complete subtree when it is attached (IUP maps it once).
3. A removed subtree gets one `remove` and one `destroy`, for its root only. The backend frees the children (`IupDestroy` does), and the reconciler forgets their handles.
4. A move among siblings is `remove` then `insert`. The nodes are never re-created, so their native state (scroll position, selection, focus) is kept.
5. Ops come in tree order (depth-first, children in order). The same mirror and tree always give the same ops.
6. **Echo suppression.** When an event reports a value for a handle (a change of text, a toggle, a selection), the mirror records it. A tree that then carries the same value emits no `set`.
7. A view equal to the previous one gives an empty op list.

Since 0.6.0 a node keyed with a run key moves to another parent and keeps its handle, and one commit is linear in the siblings of each parent it diffs. The rules and the op order are in the [UL contract](#ul-contract).

**Events.** A backend calls `(ui-dispatch run handle event &rest payload)` on the UI thread. The run looks up the handler in the mirror and queues the message. An event for a handle that no longer exists, or for a node whose handler is NIL, is dropped. A disabled node's events are dropped too.

---

## Backend protocol

```lisp
(defclass ui-backend () ())
(defvar *ui-backend* nil)

;; lifecycle and threads
(defgeneric backend-start (backend run))            ; open the toolkit
(defgeneric backend-run-loop (backend run))         ; block in the toolkit loop until backend-quit
(defgeneric backend-quit (backend))                 ; any thread
(defgeneric backend-stop (backend))                 ; idempotent; always called by run-ui
(defgeneric backend-call (backend thunk))           ; thread-safe; THUNK runs on the UI thread
(defgeneric backend-ui-thread-p (backend))
(defgeneric backend-requires-main-thread-p (backend))   ; T for in-process macOS toolkits

;; the five ops (NODE is the tree's node; the op log records class and props only)
(defgeneric backend-create (backend handle node props))
(defgeneric backend-set (backend handle prop value node))
(defgeneric backend-insert (backend parent handle index))
(defgeneric backend-remove (backend parent handle))
(defgeneric backend-destroy (backend handle))
(defgeneric backend-commit (backend))               ; end of one reconcile: flush, refresh, swap

;; what the backend can do
(defgeneric backend-supports-p (backend class))     ; default: NIL
(defgeneric backend-capabilities (backend))         ; plist: :raw-html :tray :multiple-windows :native-alert …

;; services
(defgeneric backend-schedule (backend seconds thunk))   ; → token; default via event-protocol sleep*
(defgeneric backend-cancel-scheduled (backend token))
(defgeneric backend-subscribe (backend subscription))   ; app-event and shortcut only
(defgeneric backend-unsubscribe (backend subscription))
(defgeneric backend-clipboard-read (backend))
(defgeneric backend-clipboard-write (backend text))
(defgeneric backend-focus (backend handle))
(defgeneric backend-perform (backend handle action payload))   ; agent action; default: ui-dispatch (slice UA)
(defgeneric backend-wait (backend run seconds))     ; let time pass for ui-wait-for; default: ui-run-wait (slice UA)
(defgeneric backend-capture (backend handle))       ; → image; only with the :capture capability (slice UA)
(defgeneric backend-view-link (backend run view link))   ; a view's link changed; default: nothing (slice UD)
(defgeneric backend-view-restoration (backend run view record))   ; a view's restoration record to apply; default: nothing (slice UL)

;; engine hooks (0.2.0)
(defgeneric backend-clock (backend))                ; seconds a :tick / every message carries; default: real time
(defgeneric backend-wake (backend run))             ; any thread, after every enqueue; default: nothing
```

Rules for backends:
- Every op GF and service GF is called on the UI thread. The protocol checks this in `run-ui` (`ui-wrong-thread`).
- A backend calls `ui-dispatch` only on the UI thread, and never from inside an op.
- Reconcile is never re-entered. A backend that needs a nested modal loop (IUP's `IupFileDlg` runs only under `IupPopup`) runs it from `backend-call` after `backend-commit`. The run queues messages until that call returns.
- A backend may coarsen ops (the webview swaps the smallest enclosing subtree), but it must end each commit in the state the op log describes.
- `:quit`, `ui-stop` and `abort-run` all call `backend-quit`, so a toolkit loop exits on every way a run can end.

### Run engine (backend-facing, ui-protocol 0.2.0)

The protocol owns the run: the queue, update and view, the reconciler, the ops, commands and subscriptions. A backend drives the run through these exported functions and nothing internal. `ui-protocol/headless` uses only these. Rules are in `src/engine.lisp`.

| Function | Thread | Does |
|----------|--------|------|
| `(make-ui-run program backend)` → run | any | a run in state `:new` whose UI thread is the caller (`run-ui` makes its own) |
| `(ui-run-start run)` → run | UI | `backend-start`, `ui-init` and its command, the first mount |
| `(ui-run-step run &optional operation)` → count | UI | one batch: queued calls and messages, then one view, reconcile and commit |
| `(ui-run-wait run &optional timeout)` → boolean | UI | blocks until something is queued or the run ended; NIL after `timeout` |
| `(ui-run-enqueue-call run thunk)` | any | queue `thunk` for the next batch (a `backend-call` with no toolkit hop) |
| `(ui-run-live-p run)`, `(ui-run-state run)`, `(ui-run-ui-thread run)` | any | `:new`, `:running`, `:done` or `:aborted`; the UI thread |
| `(check-ui-thread run operation)` | any | `ui-wrong-thread` off the UI thread |
| `(ui-handle-key run handle)` → key | UI | the effective key mounted at `handle`; the inverse step of `ui-handle` |
| `(ui-run-commit run)` → integer | any | the current commit's number (0.4.0, [UD contract](#ud-contract)) |
| `(ui-resync run commit)` → kind, ops, commit | UI | the ops since `commit`, or the whole tree (0.4.0) |
| `(ui-attach-view run &key id class)`, `(ui-view-away run view)`, `(ui-view-back run view)`, `(ui-detach-view run view)`, `(ui-view-link run view)`, `(ui-views run)` | UI | a backend that serves views tells the run who is attached and how each link is (0.4.0) |
| `(ui-deliver run view events)` → results | UI | a view's events, with ids and base commits; a result for each (0.4.0) |
| `(ui-offline-rule run class key-path event)` → rule | any | `:queue`, `:drop` or `:block`, for a view to apply while away (0.4.0) |

The two loop shapes:
- **A Lisp-thread loop** (headless, webview `:helper` and `:browser`): `(loop while (ui-run-live-p run) do (ui-run-step run) (ui-run-wait run))`.
- **A toolkit loop** (webview `:in-process`, IUP): `backend-run-loop` blocks in the toolkit. `backend-wake` schedules `ui-run-step` onto the UI thread (`webview_dispatch`, `IupPostMessage`), so `ui-send` from any thread reaches it.

---

## Conditions and restarts

| Condition | Slots | Restarts |
|-----------|-------|----------|
| `ui-error` | message | — |
| `ui-tree-error` (`ui-error`) | node, reason (slice UL adds `:run-key` `:row-key` `:total` `:offset` `:indices` `:window` `:alternative` `:when` `:choose`) | — (signalled at construction; `:row-key` and `:choose` at reconcile) |
| `ui-duplicate-key` (`ui-tree-error`) | parent key path, key, reason (`:duplicate-key`; slice UL: `:duplicate-run-key`) | `use-positions`; for `:duplicate-run-key`, `use-plain-keys` |
| `ui-unsupported-node` (`ui-error`) | backend, node | `use-placeholder` (a `text` with the class name and the a11y label), `skip-node` |
| `ui-update-error` (`ui-error`) | program, message, cause | `retry-message` (after redefining a method), `skip-message` (keep the model) |
| `ui-view-error` (`ui-error`) | program, model, cause | `retry-view`, `use-previous-view` |
| `ui-backend-error` (`ui-error`) | backend, operation, cause | `continue` (skip that op), `abort-run` |
| `ui-wrong-thread` (`ui-error`) | operation, thread, expected | — |
| `ui-not-main-thread` (`ui-wrong-thread`) | — | `run-on-main-thread` (hand the run to trivial-main-thread when thread 0 is serving) |
| `ui-no-backend` (`ui-error`) | — | `use-value` |
| `ui-not-actionable` (`ui-error`, slice UA) | run, key path, action, reason (`:missing` `:hidden` `:disabled` `:no-handler` `:denied` `:unsupported`; slice UL: `:outside-window`, with the reader `ui-error-collection`), payload, decision | `skip-action`, `use-value` |
| `ui-action-needs-approval` (a `condition`, not an error; slice UA) | run, key path, action, payload, decision | `approve`, `deny` |
| `ui-wait-timeout` (`ui-error`, slice UA) | spec, seconds | — |
| `ui-unknown-view` (`ui-error`, slice UD) | run, view | — (a view's events never signal: they get a result) |

- `retry-message` and `retry-view` are what make the protocol fit a live image: fix the method in the REPL, pick the restart, and the window carries on.
- `run-ui` always calls `backend-stop` in its `unwind-protect`.
- `ui-call :wait t` re-signals the function's condition in the calling thread.

---

## Threading and the loop

**The UI thread.** `run-ui` runs init, update, view, reconcile and every backend op on one thread: the UI thread. Backends call it what their toolkit needs.

| Backend / mode | UI thread |
|----------------|-----------|
| headless | the caller's thread; `ui-step` drives it synchronously |
| webview `:in-process`, IUP | macOS: the initial thread, always (AppKit aborts otherwise: spike 5.3). Windows and Linux: the thread that calls `run-ui`, fixed for the run |
| webview `:helper`, `:browser` | a Lisp thread the run owns; no constraint on thread 0 |

**Off-thread work.** `(ui-call function &key run wait)` is safe from any thread. It runs FUNCTION on the UI thread through `backend-call`, which is `webview_dispatch`, `IupPostMessage` or a queue on the headless backend. It is the UI-thread analogue of event-protocol's `wake-call` ([§3.1](../research/native-ui.md#31-threading-macos-main-thread-vs-event-protocol)). `ui-send` is `ui-call` around the queue.

**event-protocol.** The event loop keeps its own thread, as now. `task` uses `submit` on `*event-backend*` / `*event-loop*` when they are bound. The callback hops back to the UI thread with `ui-call`, never with `wake-call`. Without a bound loop, tasks run on fresh threads, as in tui-protocol. ui-protocol depends on event-protocol, not on a backend.

**macOS and the live image.** With an in-process toolkit, thread 0 belongs to the UI. Swank, Slynk, agents and the event loop must run elsewhere. The image's launcher hands thread 0 to `trivial-main-thread`'s task loop. `run-ui` called from a REPL thread then signals `ui-not-main-thread`, and its `run-on-main-thread` restart (or `:on-main-thread t`) submits the run there. Launchers that need this mode are follow-ups (open question 6). The webview `:helper` mode avoids the issue for tooling.

**Float traps.** Backends wrap `backend-run-loop`, every toolkit callback and every op in `with-toolkit-float-traps` (`:invalid :divide-by-zero :overflow :inexact` masked, via `float-features`). WebKit raised `FLOATING-POINT-INVALID-OPERATION` on the first window in spike 5.1.

**No C varargs.** On Apple arm64, variadic arguments go on the stack, so a fixed-prototype FFI call passes garbage ([§3.2](../research/native-ui.md#32-sbcl-specific-ffi-findings-spikes)). Native bindings bind no variadic function: the generator skips them and binds the array forms (`IupVboxv`, `IupHboxv`, `IupGridBoxv`). printf-style setters (`IupSetfAttribute`) are left out. A binding test checks that no variadic prototype was bound.

---

## Accessibility, IME and high-DPI

| | Accessibility | IME | High-DPI |
|---|---|---|---|
| headless | a11y fields recorded as props; `a11y-violations` | n/a | n/a |
| webview (U1) | from the engine, fed by canvas's semantic HTML plus `aria-*` from `:a11y` | from the engine | from the engine (`devicePixelRatio` 2 on Retina, spike 5.1) |
| IUP (U2) | from native controls; **unverified**: IUP's Cocoa button is a custom `IupCocoaFlatButton` (spike 5.4). Manual check required before U2 is sealed | from native controls | logical sizes in the tree; the backend reads `SCREENDPI` (144 in spike 5.4) |
| drawing view (U4) | one node with label and description; AccessKit later | none: a drawing view takes no text input | the backend applies the display scale (Impeller draws in physical pixels, spike 5.6) |

Everywhere: sizes in the tree are logical pixels, and a scale change is an `app-event :scale`. Text is UTF-8 through every FFI layer. Translation stays in i18n-protocol and l10n-protocol.

---

## Agent access

An agent can read the tree of a running program and drive it: list the windows, find a control, click, type, choose, then see what changed. This is part of ui-protocol, so it works the same on every backend.

The pieces already exist. The mirror holds the mounted tree. Key paths are stable addresses. Handlers and props are readable data. Events enter through `ui-dispatch`. The headless backend's `ui-snapshot` and `ui-fire` use exactly these for tests. Agent access moves them into the core and adds roles, names and access rules.

```text
agent (MCP client, cl-stack-code, a REPL)
        │ ui-runs · ui-tree · ui-find · ui-act · ui-wait-for · ui-watch
ui-protocol: mirror → agent tree (role, name, state, actions)      policy-protocol: read / act / ask / deny
        │ ui-act → backend-perform → ui-dispatch → message → update → view → commit
any backend (headless, webview, IUP)
```

### The agent tree

**Contract (slice UA, ui-protocol 0.3.0, 2026-12-24).** This section and the three after it are the sealed UA contract. What the contract decided beyond the draft is listed in [UA contract decisions](#ua-contract-decisions).

`(ui-tree &key run root depth)` returns the mounted tree as plain data: a list of root nodes, or the node at ROOT. It is safe from any thread (it hops through `ui-call`). RUN is a run or its name; the default is `*ui*`, else the only live run.

```lisp
(:role :window :name "Inspector" :class stack-ui:window :path ("main") :actions (:close)
 :children ((:role :textbox :name "Name" :class stack-ui:text-input :path ("main" "form" "name")
             :value "Ada" :actions (:change :focus))
            (:role :button :name "Save" :class stack-ui:button :path ("main" "form" "save")
             :enabled nil :actions ())))
```

- **Keys, in this order:** `:role`, `:name` (when there is one), `:class`, `:path`, the state, `:actions` (always), `:children` (when there are any; `:child-count N` when DEPTH cut them off).
- **Role** comes from the class (`node-role`), with ARIA names: `:window`, `:dialog` (dialog, file-chooser), `:alert`, `:button` (button, submit-button, tray), `:menubar`, `:menu`, `:menuitem`, `:separator`, `:textbox` (text-input, textarea, date-input), `:spinbutton`, `:checkbox`, `:combobox`, `:tablist`, `:table`, `:form`, `:list` (kv-list), `:status` (badge), `:code`, `:text`, `:image` (chart, drawing-view), `:group` (the layout containers and everything else).
- **Name** is the accessible name (`node-name`): `:a11y :label`, else the label, title, summary, legend, caption, tooltip or text of the class. A tree that passes `a11y-violations` has a name on every control an agent can use.
- **State** is the mirror's current props, echoed values included, with defaults left out: `:value`, `:checked`, `:open`, `:active`, `:options` (select options, tab list, alert button labels), `:text`, `:pairs`, the table's `:columns` `:rows` `:sort` `:page` `:page-count`, the file chooser's `:mode` and `:multiple`, `:required`, `:error`, `:enabled nil`, `:visible nil`. Focus is view-local and not in the mirror, so there is no `:focused` yet.
- **Actions** (`node-actions`) lists what the node takes right now, in a fixed order: `:click :change :toggle :select :sort :page :activate :submit :choose :cancel :dismiss :close :focus`. An event with a NIL handler is absent. A disabled or invisible node has none, and neither has a node under a disabled or invisible ancestor.
- **Layout containers** with no name and no handler stay in the tree (paths must match), marked `:role :group`.
- **Secrets (ui-protocol 0.13.1, [#71](https://github.com/egao1980/ui-protocol/issues/71)).** `:a11y (:secret t)` on a node of any class covers the node and everything below it. The rule is in one place, `src/secrets.lisp`: what a secret node may tell anyone but the program and a display. It lists what is told; every other prop is hidden, so a new class or a class of another system cannot leak a text by being forgotten.

  | Read of a secret node | Answer |
  |-----------------------|--------|
  | `:name` | its own `:a11y :label`, the program's public words; else `:redacted` (`<redacted>` in `ui-tree-text`). The caption of a field that is marked itself stays its name |
  | `:value`, `:text`, `:options`, `:rows`, `:columns`, `:pairs`, `:error`, descriptions, tooltips, chart data, link targets, image sources, menu entries, props the rule does not know | `:redacted`, one mark for all of it: no length and no number of rows |
  | role, class, path, `:actions`, `:enabled`, `:visible`, `:busy`, `:checked`, `:open`, `:level`, `:selection-mode` and the like, each only with a value of its type | told, so an agent finds the node by its path and can use it |
  | the merged name of a parent | leaves the secret out |
  | `ui-find`, `ui-wait-for` | a search for the hidden text finds nothing, as any wrong guess |
  | payloads in results, `ui-act-log`, log lines, conditions and explanations; facts | `:redacted` |

  - When a node becomes secret, by its mark or by moving below one, the run forgets what it kept from before: the act log, explanations, facts of the node, and the commits kept for a returning view. A tree an agent has read and a log line already written stay as they are.
  - The program still gets the value in its messages, and with `(ui-restoration run view :secrets t)` for what a view owns. `ui-error-cause`, `ui-error-model` and `ui-error-node` are the program's own objects, unfiltered, for code in the image: a tool that serves agents prints the condition, whose text is safe, and never those.
  - A picture (`ui-capture`) is the display's. What a backend masks in it is in the table "Secrets on screen".
- **Secrets and views (ui-protocol 0.12.0, [#65](https://github.com/egao1980/ui-protocol/issues/65)).** A password goes from the view it is typed in to the program and never to a view, that one included. The run cannot tell a remote view from a local one, so the rule holds for every attached view; only the backend's own display is exempt, which draws the mask itself.

  | Where | What a secret node must not tell a view (list below) |
  |-------|------------------------------------------------------|
  | `:create` ops (first tree, `:tree` frames, resync) | NIL |
  | `:set` ops (frames, resync, reported values owed to other views) | left out; a `:set` to NIL or `""`, which clears the field, is sent |
  | `ui-restoration` of a view, what a view is handed when it attaches or returns, `ui-hand-off` to a view | left out. Only `:focus`, `:open` and `:expanded` stay (0.16.0, [#81](https://github.com/egao1980/ui-protocol/issues/81)); a caret, a selection or a scroll offset tells how much was typed |
  | results and refusals (`:current`), logs, trees | `:redacted` (0.10.2) |
  | the backend's own display: its ops, `ui-resync` without `:view`, the record of `:display` | the value |

  - A view that returns, and a new one, shows an empty field. The program keeps its value: an empty field is not an event. What the view says it saw (`:saw`) is not compared for these props; the commit it knew still is.
  - What the user typed stays in the view's own field until the program clears it. A program that changes the value to another one tells no view.
  - A node whose `:secret` mark is removed is an ordinary one. The commit that removes the mark, from the node or from a container above it, sends the views its value (since 0.16.2, [#78](https://github.com/egao1980/ui-protocol/issues/78); before, only the next change of it was sent). A program that wants the value kept from views clears it before it removes the mark. What a view owns stays the view's.
  - A record given to `:restoration` for a node that is not mounted cannot be recognised as a secret until it is.
  - Since ui-protocol 0.14.0 ([#77](https://github.com/egao1980/ui-protocol/issues/77)) and ui-wire 0.6.0 the rule covers every text, and every node below a secret container:
    - a field marked itself sends no value and no choice (`:checked`, `:selected`, `:active`); its caption, options, placeholder, description and error are sent, so a person can fill it in;
    - a field below a secret container sends no caption either; any other secret node sends no text at all;
    - a node that becomes secret, by its mark or by moving below one, is cleared in the views that had its text. When the mark goes, they are told it again;
    - agents are not told `:checked` of a secret node (0.13 told it).
- **The buttons of a secret alert (ui-protocol 0.15.0, [#80](https://github.com/egao1980/ui-protocol/issues/80)).** Agents, and attached views, are told the button labels of an `alert` that is marked itself (`:own`), so an agent knows what it can answer. **A label of such an alert is public:** a program must not put the secret in it. Nothing looks for the title or the message inside a label.
  - Labels are in `:options` of the tree, in `:buttons` of `ui-node-props` and `ui-told-prop`, and in the payload of `:dismiss` (result, act log, log line). The title, the message and what a button sends stay hidden: `:buttons` is `(("Retry" . t) ("Cancel"))`.
  - An alert that is secret because of a node above it (`:inside`) tells no label. The owner decided that labels are shown; this limit is the coordinator's reading of the decision, not the owner's words.
  - Labels follow the mark. When the alert moves below a secret container, what the run kept of them is cleared, as for other text.
  - Other classes with choices do not change: the options of a secret `select-input` or `radio-group` stay hidden from agents.
- **Secrets and backends (ui-protocol 0.14.0).** A backend asks the run and does not read the mark itself:
  - `(ui-node-secrecy run handle)` → `:own` (marked itself), `:inside` (a node above it is marked), or NIL. On the UI thread, also inside an op. A new `:a11y` on a container and an insert can change the answer for every node below.
  - `(ui-told-prop run handle prop value)` → the value as an agent is told it, or `:redacted`: for a capture an agent can read.
- **Secrets on screen.** Each backend hides the text of a secret node from who looks at the screen, too:

  | Backend | One-line fields | `textarea`, `select-input`, `date-input` | Every other text | A picture for agents (`ui-capture`) |
  |---------|-----------------|------------------------------------------|------------------|--------------------------------------|
  | `ui-backend-tui` 0.2.0 | one mark per character | the same | marks; a checkbox is `[•]` | 8 marks for any text, one entry for any number of rows, pairs, tabs or buttons |
  | `ui-backend-webview` 0.2.0 | `type="password"`, no `value` in the page | textarea: marks by the static script's style; date: a password field; select: no option marked as chosen | `********`; a checkbox drawn again is unchecked | refused with reason `:secret` while a secret node is mounted: it is a picture of the whole window |
  | `ui-backend-iup` 0.2.0 | the platform's password control (`PASSWORD=YES`) | refused with `iup-unmaskable-secret`, the cause of a `ui-backend-error`: IUP cannot hide them. One on screen that becomes secret is taken away | `********`; a checkbox still shows on or off, IUP has no mark for it | none |
  | `ui-flutter` 0.6.0 | an obscured field | textarea: one mark a character, not copied; date: an obscured field; select: the run sends no choice | none is sent to a remote view | none |

  All of them cover nodes below a secret container, also one that moves there later. `ui-flutter` is a remote view: it relies on the mark ui-protocol 0.14.0 puts on every such node.
- **Hidden and merged.** `:a11y (:hidden t)` hides a node and its subtree from screen readers and from agents alike. `:a11y (:merge t)` makes a subtree one node (F9): a leaf whose name, when it has none, is its descendants' names.
- `(ui-tree-text tree)` prints the outline form models read best, one node per line: role, name, path, `= value`, flags (`checked`, `open`, `required`, `invalid`, `disabled`, `hidden`, `N children not shown`):

```text
window "Inspector" [main]
  textbox "Name" [main form name] = "Ada"
  button "Save" [main form save] (disabled)
```

`(ui-find &key run role name class within)` returns the matching key paths in tree order. NAME is a string (exact) or a `(:contains "…")` form (case-insensitive). CLASS matches subclasses, so a canvas class name finds the ui node too.

### Acting

`(ui-act key-path action &key value run)` does what a user would do to that control, lets the run handle it, and returns what the commit touched. Every action takes at most one value.

| Action | Value | On |
|--------|-------|----|
| `:click` | — | button, submit-button, menu-item, tray |
| `:change` | value | text inputs, select, checkbox and the other inputs, not `:read-only` ones (0.17.1, rule 6) |
| `:toggle` | open-p | details |
| `:select` | tab key | tabs |
| `:sort`, `:page`, `:activate` | sort string, page, row index | table |
| `:submit` | — (fields are read from the mirror) | form, text-input, textarea |
| `:focus` | — | any focusable node (`backend-focus`; no message) |
| `:close` | — | window, dialog, alert |
| `:choose` / `:cancel` | pathnames / — | file-chooser |
| `:select-text` | `(ANCHOR CARET)` | text-input, textarea (0.17.0, [the caret](#the-caret-of-a-text-field)) |
| `:insert-text` | string | text-input, textarea a person can edit (0.17.0) |
| `:dismiss` | button label | alert |

Rules:
1. It goes through `(backend-perform backend handle action payload)`, on the UI thread with `*ui*` bound. The default method calls `ui-dispatch` (which records the echo value), so the message, update and view run exactly as for a native event. A backend specializes it where native state must follow, then calls the next method: the headless backend updates its native tree, IUP closes the open file dialog on `:choose`, the webview sets the DOM value before it posts.
2. A node that is missing, hidden, disabled or without that handler signals `ui-not-actionable` (key path, action, reason; checked in that order, ancestors included). Restarts: `skip-action`, `use-value` (another key path).
3. It returns `(:ops n :changed (key-path …) :closed (key-path …))`: what the commit touched. `:changed` is the minimal set of subtree roots that got a `set` or were inserted; `:closed` the roots of removed subtrees. The agent re-reads only those subtrees.
4. Native modals (alert, file-chooser) are nodes, so an agent answers them by key path. No screen coordinates, no OS automation.
5. Agent actions run in the same queue as user events. Order is arrival order. On the UI thread `ui-act` runs the batch itself; from another thread it waits for the run's loop to commit it.
6. **A read-only field.** The program changes it whenever it likes, and the change reaches every view. User input does not change it (the owner, 2026-12-27, [#92](https://github.com/egao1980/ui-protocol/issues/92)).
   - An agent (0.17.1, [#91](https://github.com/egao1980/ui-protocol/issues/91)): no `:change`, `:insert-text` or, on a combobox, `:search`. `ui-act` refuses them with `:no-handler`, whether the node has a handler or the view owns the value, also when the field became read-only after the agent's read or while a person was asked to approve. `:focus`, `:select-text`, `:submit`, `:range` and `:drop` stay, as they report no value.
   - A view, and the backend's own display (0.18.0): `:change` and `:search` are refused with `:read-only` when the event was made at or after the commit that set the mark. `ui-explain` gives the text and `:current`, the value the view puts back (`:redacted` for a secret). An event made before that commit is kept: the person could not know.
   - A display that is behind the run binds `*ui-display-commit*`, the commit it showed, around `ui-dispatch`.
   - The rule is data: `(:read-only H)` is a standing fact, `(:edits ID)` is assumed for an event that reports a value, rank 45 in `(ui-event-rules)`.
   - Native controls: a text is read-only and still takes the focus. A control with no such state (a checkbox, a select, a date picker of IUP) puts back what a person changed and sends no event.

`(ui-wait-for spec &key run (timeout 10))` blocks until `ui-find` with SPEC (a plist of its criteria) matches, and returns the paths; when the timeout passes first it signals `ui-wait-timeout`. On the UI thread it drives the run and lets time pass through `(backend-wait backend run seconds)`; on the headless backend that moves the virtual clock, so due timers fire. From another thread the timeout is real time.

`(ui-watch function &key run)` → token. FUNCTION gets the same plist `ui-act` returns after each commit that has ops, off the UI thread, in commit order. `(ui-unwatch token)` stops it. A watch whose function signals an error is logged and removed. An MCP server turns this into resource-updated notifications. Nothing is computed for a run nobody watches (F10).

`(ui-runs)` lists live runs: `(:name "inspector-1" :title "Inspector" :backend stack-ui-headless:headless-backend :state :running :access :act)`. `run-ui`, `make-ui-run` and `make-headless-ui` take `:name`; the default is the program's class name in lower case plus the smallest free counter. `(find-ui-run name)` finds one.

### The caret of a text field

ui-protocol 0.17.0 ([#83](https://github.com/egao1980/ui-protocol/issues/83)). An agent reads where the caret of a text field is and what is selected, sets both, and writes at the caret. On which backends: those whose `backend-capabilities` say `:text-selection`; the headless one, when a test asks for it, `ui-backend-tui` since 0.6.0 ([how](#text-chords-the-end-of-the-loop-and-constraints-in-a-terminal)), and `ui-backend-iup` since 0.5.0 ([how](#carets-constraints-and-the-wider-vocabulary-in-iup)).

```lisp
(ui-tree :run run :root '("main" "note"))
;; (:role :textbox :name "Note" :class stack-ui:text-input :path ("main" "note") :value "Meet at the harbour"
;;  :caret 11 :selection (8 11) :actions (:change :focus :select-text :insert-text))
(ui-act '("main" "note") :insert-text :value "our" :run run)       ; "Meet at our harbour", the caret at 11
(ui-act '("main" "note") :select-text :value '(0 0) :run run)      ; the caret before the text
```

- **State.** `:caret N` after the value, and `:selection (ANCHOR CARET)` when something is selected; `(caret 3)` or `(selection 8-11)` in `ui-tree-text`; also in `ui-node-state` of `:display`. They are the caret of the backend's own display. Where it is in an attached view the run is not told, and it says nothing. An index is never guessed: while the display shows another text than the `:value` an agent is told, there is no `:caret`.
- **Indices** are Lisp characters of `:value`: a character outside the BMP is one, a user's character made of several is several. A backend whose toolkit counts UTF-16 units or bytes converts. A caret that cannot stand at an index goes to the nearest place where it can.
- **A caret makes no commit.** `ui-watch` and `ui-changes-since` do not report it; an agent reads again.
- **`:select-text`** sends no event. An index past the end is refused with the reason `:outside-text`, not moved. A read-only field takes it, as a person can select there to copy.
- **`:insert-text`** goes in place of the selection, or at the caret, of the text the field shows *at that moment*, as a paste: one step of the field's undo, one `:change` with the whole text, the caret behind it. A letter the person typed after the agent's read stays. (`:change` made of the text that was read would lose it.) It needs what a person needs to type: a `:change` handler or a value the view owns, and no `:read-only`.
- **Access.** `:select-text` asks the policy for `"select-text"`. `:insert-text` asks for `"change"`, so a rule written for changes holds for an insert too.
- **With `:commit` or `:saw`** both are judged as a `:change` is. A selection for a text that has changed is `ui-stale-change`.
- **A secret field** has no `:caret`, no `:selection` and no `:select-text`: a place, or its refusal, would tell how much was typed. **An insert is allowed.** An agent could set the whole value before, so it gets no new power, and it learns nothing: the result, the act log, the log and conditions say `:redacted`, and the result is the same whether something was replaced or not.
- **Which classes:** `text-input` and `textarea`. `number-input`, `date-input` and `combobox` are left out: their text on the display is not their `:value`.

A backend implements `(backend-text-selection backend handle)` → `(values text anchor caret)` or NIL, says `:text-selection t`, and does both actions in `backend-perform`; the default method signals a `ui-error` for them. Headless: `(make-instance 'headless-backend :capabilities '(:text-selection t))`, and `(ui-fire run path :select-text 8 11)`, `(ui-fire run path :insert-text "x")` are the person.
### Access rules

Who may read and act is a policy, written with `policy-protocol` (the workspace rule for allow / deny / ask). Every check is one `evaluate-policy` call.

- `run-ui … :agent-access` is `:none`, `:read` or `:act`, or a policy object for finer rules (per role, per key path, per action). The three levels are policies too: `(agent-access-policy level)`.
- **Default: `:read`.** Acting is opt-in per run. Tool windows opened by an agent get `:act`.
- The request: the action is `"read"` (`ui-tree`, `ui-find`, `ui-wait-for`, `ui-watch`, `ui-capture`) or the action's name (`"click"`, `"change"`, …); the resource is the key path as a string (`"main/form/save"`, from `ui-path-string`); the context has `(run "name")` and `(role :button)`.
- `:forbid`, and no decision at all, refuse: `ui-not-actionable` with reason `:denied`, carrying the decision (`policy-explain` says why).
- A policy can answer `:ask` for an action. `ui-act` then signals `ui-action-needs-approval` (a non-error condition) with the restarts `approve` and `deny`. The harness or MCP server shows the question to the person. With no handler the action is refused: nobody was there to say yes.
- Every agent action is logged through log-protocol with the run, key path, action, payload and caller (`*ui-agent*`, a string the harness binds; default `"agent"`); a refusal is logged as a warning. Payloads of secret nodes are logged as `(:redacted)`.
- `*ui-event-origin*` is `:user`, or `:agent` while `ui-update` handles the message an agent action queued (then `*ui-agent*` is that caller), for programs that want to treat the two differently (an audit line, a confirm step before a destructive action).

### UA contract decisions

Decided by the UA contract where the draft left it open; for the owner's review.

| # | Decision | Instead of / why |
|---|----------|------------------|
| 1 | `(ui-act key-path action &key value run)` | The sketch's `&rest payload &key run` cannot be written unambiguously; every action takes at most one value |
| 2 | Table actions are `:sort`, `:page`, `:activate`; `:select` is for tabs only | The draft's `:select` on lists and tables waits for the one selection model (O8, slice UN) |
| 3 | `:focus` is the keyboard-focus command (`backend-focus`), offered on focusable controls. A window's `:on-focus`, `:on-resize` and `:on-drop` are platform reports, not agent actions | Two different things shared the name |
| 4 | Roles are ARIA names: `:tablist` (not `:tab`), `:spinbutton`, `:menubar`, `:menu`, `:separator`, `:table`, `:form`, `:list`, `:status`, `:code` added | F8; O23 extends the set in UA.x |
| 5 | Secrets are marked `:a11y (:secret t)` (any node, and what is below it, since 0.13) | There is no password input class, and a new prop would change the sealed U0 prop order; O7 / O26 may replace it |
| 6 | `:a11y :hidden` removes the whole subtree from the agent tree (as `aria-hidden` does); `:visible nil` nodes stay, with no actions | `a11y-violations` still only skips the node itself |
| 7 | Disabled and invisible are inherited from ancestors for actions and for `ui-act` | A user cannot click a button in a hidden panel either. Modality (a modal dialog blocking the window behind it) is **not** enforced yet |
| 8 | State keys are an explicit list per class, data included (table rows, kv pairs, options, code text) | "Defaults left out" needs a list; an agent must be able to read the data it acts on |
| 9 | `:actions` is always present; `:child-count` marks a depth cut | A reader can tell "no actions" from "not shown" |
| 10 | Read access is checked once per call, on the requested root. A policy cannot hide part of a tree from a reader who may read its root | Per-node read filtering belongs with facades (decision 22) |
| 11 | No decision from a policy is a refusal | Read-only unless opted in |
| 12 | `ui-action-needs-approval` is a non-error condition (`signal`); unhandled means refused | The `mcp-input-required` pattern; no debugger for a question nobody is there to answer |
| 13 | The caller is `*ui-agent*`, a string | The principal model (kind, person or agent) is slice UR |
| 14 | `ui-watch` passes the whole commit plist (`:ops :changed :closed`) | One shape for `ui-act` and `ui-watch`; closed paths matter to a watcher |
| 15 | `ui-wait-for` on the UI thread drives the run; `backend-wait` is the hook that lets time pass | The headless UI thread is the caller's thread, and its clock is virtual |
| 16 | `ui-capture` without the `:capture` capability signals `ui-not-actionable` with reason `:unsupported` | No new condition class |
| 17 | Run names: class name in lower case plus the smallest free counter; a duplicate name is a `ui-error` with `use-value` | "Plus a counter" was unspecified |
| 18 | `ui-tree` returns no commit number yet; a second value is reserved for it. *(0.4.0: it is the commit number, [UD contract decisions](#ud-contract-decisions) 14)* | Commits are numbered in UD / UR |
| 19 | The gallery exports `gallery-agent-script`: each program's script as `ui-act` steps | Open question 14: backend probes drive the gallery through `ui-act` |
| 20 | No geometry in the agent tree | Open question 15: bounds are view facts (`query`, later view services), not mirror state |

### Screenshots

Optional, and never needed to act. `(ui-capture key-path &key run)` → what `backend-capture` returns (an image-protocol image), where `backend-capabilities` has `:capture`; elsewhere `ui-not-actionable` with reason `:unsupported`. It needs read access. Headless has none. The webview captures through its engine. IUP reads the native drawable. Use it for visual checks and for vision models.

### Where the tools live

ui-protocol exports functions only. It gets no MCP dependency.

- **lisp-mcp** (the `lisp-image` server): tools `ui-list`, `ui-tree`, `ui-find`, `ui-act`, `ui-wait`, `ui-capture`, and a subscribable resource `lisp-ui://{run}/tree` (not `ui://`, which MCP Apps uses). They call the functions above in the connected image. Results are presentations, so a node from `ui-tree` can be passed back as the target of `ui-act`. **Shipped in lisp-mcp 0.25.0** ([lisp-mcp#148](https://github.com/egao1980/lisp-mcp/issues/148), group `ui`; demo [`harness/ui-mcp`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-mcp)):
  - The tools are listed once a connected Lisp image has ui-protocol 0.3.0 or later; `ui-capture` only while a live run's backend has `:capture`. lisp-mcp does not depend on ui-protocol: it sends forms that use its exports.
  - A key path is a JSON array of strings and integers (`["main","items",2,"remove"]`). `ui-find` and `ui-wait` print paths in that form, and `ui-act` takes it. `run` may be left out while one run is live.
  - `ui-not-actionable` is a tool error with the action, path, run and reason word (`missing`, `hidden`, `disabled`, `no-handler`, `denied`, `unsupported`); `denied` adds `policy-explain`'s text. The server never invokes `use-value` or `skip-action`.
  - `ui-action-needs-approval`: the server invokes `deny`, then asks the person through an MCP input request (`elicitation/create`, id `approve`). On `accept` it calls again with `approve`; anything else is a tool error and nothing is done. A session that cannot be asked (protocol 2025-11-25, [mcp-protocol#39](https://github.com/egao1980/mcp-protocol/issues/39)) gets a "needs approval" tool error. There is no argument that approves.
  - `*ui-agent*` is the MCP client's name from `initialize` (`lisp-mcp` when there is none), so the run's policy and log see who acted.
  - A run whose UI thread has ended is a tool error at once ([ui-protocol#17](https://github.com/egao1980/ui-protocol/issues/17)): a headless run made in one REPL evaluation needs a thread that keeps stepping it.
  - `ui-capture` returns the printed form of the capture for now; image content is [lisp-mcp#151](https://github.com/egao1980/lisp-mcp/issues/151).
- **cl-stack-code**: the same set as agent tools, for agents that live in the image.
- **Shipped apps** with no REPL: a small MCP server system on mcp-protocol that an app loads on purpose (open question 13).
- **browser-protocol** still works on a webview window (CDP against the page). It is one backend's view. `ui-tree` is the one that holds for all of them.

### Tests (slice UA, headless)

| Suite | Checks |
|-------|--------|
| `agent-tree-test` | roles, names and actions for every gallery node; state follows echoes; redaction; `:a11y :hidden`; `ui-tree-text` goldens; `ui-find` |
| `agent-act-test` | each action in the table gives the same messages and ops as the matching `ui-fire`; `ui-not-actionable` for missing, disabled, hidden and handler-less nodes; the returned `:changed` paths; alert and file-chooser answered by key path |
| `agent-policy-test` | `:none` / `:read` / `:act`; a policy with `:ask`, `approve` and `deny`; the log line; `*ui-event-origin*` |
| `agent-watch-test` | `ui-watch` after each commit; `ui-wait-for` on the virtual clock; `ui-wait-timeout`; `ui-runs`; `ui-capture` |

`ui-snapshot` and `ui-fire` stay in `ui-protocol/headless` as test helpers. `ui-fire` remains the raw form (no policy, no actionability check) for tests of the protocol itself.

---

## Async and distributed

Decision 16. The protocol assumes from the start that the program, its views and the people or agents using them may be in different processes and on different machines, and that any link can drop.

1. **Nothing blocks on a view.** No call waits for a person, a device or the network inside the run loop. Whatever needs an answer (`query`, an alert, a picked argument) is a message that arrives later, or never.
2. **Every request can go unanswered.** A view may leave before it answers. Requests carry the view id; when that view is given up on (after its away period, see [Offline and reconnect](#offline-and-reconnect)) the run delivers a cancel form of the message (`(… :cancelled :detached)`), so the model never waits for ever. *(UD contract: the requests of 0.4.0 are `alert` and `file-chooser` nodes, pending on every view; they are cancelled when the last view is given up on.)*
3. **Attach, detach and resync are ordinary events.** Commits are numbered; a view that falls behind gets the ops it missed while the run keeps them, else the whole tree. A subscription `(view-event message)` delivers attach, away, back and detach with the view id and class.
4. **A run outlives its views.** Zero views is a valid state. Whether closing the last window quits is the program's choice (`:on-close`), not a rule of the run.
5. **Events can be late or duplicated.** Each event of a view has an id and names the commit it was made against. An event for a node that no longer exists is refused (`:gone`); one made against an old commit is delivered only if its node and handler are unchanged, else refused (`:stale`). An id seen before is not applied again. Every event gets a result ([UD contract](#ud-contract)).
6. **Pending input is model state.** "This command still wants an argument of type T" lives in the run and shows in every view; it survives the view that started it. This is CLIM's input context without the nested loop (M8).
7. **Blocking helpers are edge conveniences.** `ui-ask` and the `*query-io*` stream block the *calling worker thread* only, with a timeout, and return a cancel value on detach.

The headless backend tests all of this without a network: views attach, detach, answer late and answer twice under script. Rules 2, 3 and 5 are in ui-protocol 0.4.0 ([UD contract](#ud-contract)); rules 6 and 7 wait for `query`, command-protocol and `ui-ask`.

## Offline and reconnect

Decision 21. A dropped link is expected, on both sides, and neither side loses work because of it. The offline defaults and "away is for ever" are confirmed (user, 2026-12-12); the rest is a proposal for review. It states guarantees; timings, backoff and transport details are the backend's. The run engine's part is fixed by the [UD contract](#ud-contract) below (0.4.0): link states, the outbox contract, resync, the away timeout and the headless script. What a real view does while away (keeping its tree, its outbox across a reload, showing the state) is the view's, and comes with UW.

**Link states.** A view's link is `:connected`, `:away` (dropped, expected back) or `:detached` (given up on, or closed on purpose). Both ends know the state:
- the run: `(view-event message)` delivers `:attach`, `:away`, `:back` and `:detach` with the view id and class;
- the view: it shows the state itself (a banner, a greyed tree), with no help from the run, because the run cannot reach it.

**While a view is away:**
1. **It keeps its last tree** and stays usable. Nothing is blanked.
2. **Input goes to an outbox.** Each event gets an id and the commit it was made against, and waits in order. The outbox survives a reload of the view where the platform allows (a page reload, a helper restart).
3. **Local state stays local.** Typed text, scroll, focus and selection never needed the run; they keep working.
4. **Each handler says what offline means for it**, through its command's or node's offline rule: `:queue` (send on reconnect; the default for value changes), `:drop` (meaningless later: pointer moves, hover), `:block` (greyed while away; the default for commands whose effect is `:destructive`). The view applies the rule itself.
5. **The run keeps the view's place.** Pending requests to it are not cancelled yet. **Away is for ever**: a view stays away until it comes back or is closed on purpose. A program may set `:away-timeout` on the run to give up earlier; nothing does so by default.

**On reconnect:**
1. The view says which commit it has. The run sends the ops since then if it still has them, else the whole tree. Either way the view ends on the current commit.
2. The view sends its outbox in order. Ids make delivery **at most once**: a retried send is not applied twice.
3. Each queued event is checked against the current tree (rule 5 of [Async and distributed](#async-and-distributed)): node and handler unchanged → delivered; otherwise it is reported back to the view as not applied, and the view shows that. Nothing is dropped silently.
4. Requests the run made while the view was away (`query`, alerts) are sent again.

**When the run is gone** (the image stopped or restarted):
- The view goes `:away` and keeps trying. A run that comes back under the same name accepts the view again: full tree, then the outbox, with rule 3 deciding what still applies.
- State lives in the model, so a program that wants to survive restarts saves its model; the protocol does not.

**There are no local-first apps.** A program on the same machine as its view is the same protocol with a link that is unlikely to drop. There is no separate local mode, no model on the view, and no model replication in ui-protocol.

**Client-side logic is a local worker.** Logic that must run next to a widget (instant validation, a computed preview, anything that should not wait for a far-away program) is allowed. Conceptually it is not code inside the view: it is a worker on the view's side with its own UI connection, that is, a small program with a model, `ui-update` and `ui-view`, whose link to the view happens to be local. The view stays thin. Its model is usually an overlay or a proxy of the main one ([Composed models](#composed-models-and-uis)). The same local model is what holds a UI's state while the link is away: the outbox, the restoration record and local rule revalidation are its state, seen from the model side, and need no machinery of their own.

**Tests.** The headless backend scripts it: drop a view, fire events into its outbox, change the tree meanwhile, bring it back, and check the ops sent, the events applied, the events refused and that none is applied twice.

### UD contract

**Contract (slice UD, ui-protocol 0.4.0, 2026-12-24).** This subsection and the two after it are the UD contract: the run engine's side of [Async and distributed](#async-and-distributed) and of this section. What the contract decided beyond the draft is in [UD contract decisions](#ud-contract-decisions).

UD keeps one mirror and one op stream per run. It adds what the run must know about its views: who is attached, the state of each link, which commit a view has, and what became of every event a view sent. Everything is an addition to 0.3.0. A run nobody attaches a view to behaves as in 0.3.0, and a backend that knows nothing of views needs no change.

**Commits.**

| Function | Thread | Does |
|----------|--------|------|
| `(ui-run-commit run)` → integer | any | the number of the run's current commit: 0 before the first mount, 1 for the first mount, one more for each later reconcile that has ops. A batch without ops is not a commit. The number is already the new one when `backend-commit` is called |
| `(ui-resync run commit)` → `(values kind ops current)` | UI | what a view that has COMMIT needs to reach the current commit. `:ops` and the ops of every commit after COMMIT, in order (none when COMMIT is current), while the run keeps those commits. Else `:tree` and the whole tree: the ops of a first mount of the current tree (creates and inserts, in the reconciler's order), with the run's handles and the current props, echoed values included. COMMIT NIL, or a number this run never reached, gets the tree |
| `(ui-tree …)` → `(values tree commit)` | any | the second value UA reserved: the commit the tree shows |
| `(ui-act …)` → `(values plist commit)` | any | the plist is 0.3.0's; the second value is the run's commit after the action |
| `(ui-watch function &key run commit)` | any | COMMIT true: each plist ends with `:commit N`. Without it the plist is 0.3.0's |

`run-ui`, `make-ui-run` and `make-headless-ui` take `:commit-history N` (a non-negative integer, default 32; else `type-error`): how many commits' ops the run keeps. 0 keeps none.

**Views.** A view is `(id class link)` in the run. The id is an integer, a string or a symbol; the class is the view class of decision 19 (default `:full`); the link is `:connected` or `:away`. A view the run gave up on is forgotten: its link reads `:detached`, as does the link of an id the run never had. The backend's own display (the headless native tree, an IUP window) is not a view in this sense.

| Function (UI thread) | Does |
|----------|------|
| `(ui-attach-view run &key id class)` → id | a new `:connected` view. The default id is the smallest positive integer this run has not used as a view id; an id is never used again. An id the run has and has not given up on: the same view comes back (as `ui-view-back`), with the class it had |
| `(ui-view-away run view)` → `:away`, or NIL | the link dropped. NIL when it was away already |
| `(ui-view-back run view)` → `:connected`, or NIL | the link is back. NIL when it was connected |
| `(ui-detach-view run view)` → `:detached` | the view is given up on: closed on purpose, or timed out |
| `(ui-view-link run view)` → `:connected`, `:away` or `:detached` | never signals |
| `(ui-views run)` → a list of `(:id … :class … :link …)` | the views not given up on, in attach order |

- Away, back and detach on a view the run does not have signal `ui-unknown-view`.
- After each transition the run calls `(backend-view-link backend run view link)` on the UI thread, with the new link (`:connected` for attach and back). The default method does nothing. A backend hears of a timeout this way.
- The subscription `(view-event message)` → `(:view-event message)` delivers `(append (ensure-list message) (list kind view class))` for each transition from then on, as an ordinary message. KIND is `:attach`, `:away`, `:back` or `:detach`. A transition that changes nothing is silent.
- `*ui-event-view*` is the id of the view whose event `ui-update` is handling, and NIL for every other message (a backend's own event, `ui-send`, timers, link reports, cancel forms). `*ui-event-origin*` keeps its 0.3.0 values.

**Events of a view.** `(ui-deliver run view events)` → one result per event, in order. UI thread.

```lisp
(:id 7 :commit 3 :handle 12 :event :change :payload ("Ada"))   ; an event: id, the commit it was made against, node, name, payload
(:id 7 :status :applied)                                       ; a result
(:id 7 :status :refused :reason :stale)
```

1. Ids are the view's own. `:commit` NIL or absent means the current commit; `:payload` absent means none.
2. **At most once.** The run remembers the result of each `(view, id)` until it gives the view up. An id it has seen gets that result again and is not applied again, in a later send or in the same one.
3. **Applied** means the event went through `ui-dispatch`: the echo is recorded and the message queued, exactly as for a native event. Nothing runs until the next batch.
4. **Refused** carries a reason. The default rules give `:gone` (the handle is not mounted), `:stale`, `:disabled` (the node, or one above it, is disabled now), `:hidden` (the same for `:visible nil`; since 0.10.1) and `:no-handler` (it has no handler for the event now), in that order of precedence. Up to 0.10.0 only the node's own `:enabled` counted, and the handler of a hidden node ran ([ui-protocol#61](https://github.com/egao1980/ui-protocol/issues/61)). `ui-dispatch` drops the same events.
5. **`:stale`** is rule 5 of [Async and distributed](#async-and-distributed). An event made against an older commit is applied only while its node is still mounted under the same handle and no commit since set the prop that holds that event's handler. A change of the node's other props does not count. An event older than the commits the run keeps is `:stale`, since the run cannot tell; so is one that names a commit the run has not reached.
6. A view the run does not have gets `(:id … :status :refused :reason :detached)` for every event: a result, not a condition. An `:away` view that sends is back first (`:back` is reported before its events' messages).
7. `ui-dispatch` is unchanged: a backend's own event that cannot be delivered is still dropped with NIL.

**The event rules are data.** What is refused, and why, is a logic-protocol rule set evaluated per event. `(ui-event-rules)` returns the default rules (a fresh list of `(rule HEAD :- BODY…)` forms); a run takes `:event-rules` (default: those), and `(ui-run-event-rules run)` reads them. Relation names are keywords, so no symbol needs exporting.

| Fact the run gives | Meaning |
|------|---------|
| `(:event ID VIEW HANDLE NAME COMMIT)` | the event being judged |
| `(:commit N)` | the run's current commit |
| `(:kept N)` | events made against commit N or later can still be compared (the run keeps every commit after N) |
| `(:mounted HANDLE)`, `(:enabled HANDLE)` | the node is mounted; it is enabled now |
| `(:handler HANDLE NAME)` | the node has a handler for that event now |
| `(:handler-set HANDLE NAME N)` | kept commit N set the prop that holds that handler |

The rules derive `(:refused ID RANK REASON)`. No such fact: the event is applied. Else the reason with the lowest rank is the result's. The default ranks are 10 `:gone`, 20 `:stale`, 30 `:disabled`, 35 `:hidden` (since 0.10.1), 40 `:no-handler`. A program adds its own rules and reasons this way, and UR adds `:if-unchanged` here.

**Offline rules.** What a view does with an event while its link is away: `:queue`, `:drop` or `:block`.

- A run takes `:offline-rules`, a list of `(rule &key event class key-path)`: RULE applies to events named EVENT on nodes of CLASS (subclasses match, as for `ui-find`) at KEY-PATH; a criterion left out matches all. Anything but the three rules is a `type-error`. `(ui-run-offline-rules run)` reads them.
- `(ui-offline-rule run class key-path event)` → the rule, from any thread. Of the declarations that match, the strictest wins: `:block`, then `:drop`, then `:queue`. With none, the default: `:drop` for `:resize` and `:focus` (and for `:pointer` and `:key`), `:queue` for everything else.
- It takes a class and a key path, not a handle, so a view can ask about a node of its own last tree. The view applies the rule; the run does not check it.

**Giving a view up.**

- `:away-timeout SECONDS` on the run (a positive real; default NIL: away is for ever; `(ui-run-away-timeout run)`). A view that stays `:away` for SECONDS on the backend's clock (`backend-schedule`) is detached as `ui-detach-view` does. Each away starts the period again.
- A detach reports `:detach`. When it leaves the run with no view (none `:connected`, none `:away`), each pending request then gets the cancel form of its message, in tree order: `(append (ensure-list handler) '(:cancelled :detached))`.
- The pending requests of UD are the nodes that ask a view a question: a mounted `alert` with `:on-close` (its handler) and a mounted `file-chooser` with `:on-cancel`. They are pending on every view not given up on, so a second view, or an away one, keeps them waiting. A request still mounted is cancelled again the next time the last view goes.
- A run that never had a view cancels nothing.

**The headless script** (`ui-protocol/headless`). A `headless-view` is a scripted view of a headless run: it keeps its own tree from the frames it is sent, an outbox, and the results it got. It uses only what ui-protocol exports. All of it runs on the UI thread and the virtual clock.

| Function | Does |
|----------|------|
| `(make-headless-view run &key id class)` → view | attaches (`ui-attach-view`) and takes the whole tree as its first frame |
| `headless-view-id`, `-class`, `-link`, `-commit` | the id, the class, the link as the view knows it (`:detached` after a timeout too), the commit it has |
| `(headless-view-snapshot view)` | the view's own tree, in `ui-snapshot`'s shape |
| `(headless-view-frames view &key clear)` | the frames received, `(kind ops commit)` each: `:tree` on attach; while connected one `:ops` frame per commit of the run; one frame on each return, also when it has no ops. An away view is sent nothing |
| `(headless-view-fire view key-path event &rest payload)` | an event on a node of the view's own tree (no such node, or a closed view: `ui-error`). Its tree takes the reported value, as `ui-fire`'s native state does. Connected: delivered at once with the next id and the view's commit; returns the run's result. Away: the offline rule decides. `:queue` puts it in the outbox and returns `(:id N :status :queued)`; `:drop` returns `(:status :dropped)`; `:block` returns `(:status :blocked)`; the last two take no id. It never runs the batch |
| `(headless-view-outbox view)` | the queued events, in order |
| `(headless-view-drop view)` | the link drops (`ui-view-away`) |
| `(headless-view-return view)` → results | the link is back: the view says which commit it has and takes the frame (`ui-resync`), then sends its outbox in order and empties it. A view the run gave up on meanwhile stays `:detached`, and its outbox comes back refused |
| `(headless-view-resend view id)` → result | sends the event with that id again, as it was sent |
| `(headless-view-results view &key clear)` | the results of the events sent, in order, once each |
| `(headless-view-close view)` | closed on purpose (`ui-detach-view`) |

`make-headless-ui` takes `:commit-history`, `:away-timeout`, `:offline-rules` and `:event-rules` as `make-ui-run` does. `ui-advance` moves the clock past an away timeout.

**Conditions.** `ui-unknown-view` (a `ui-error`; readers `ui-error-run`, `ui-error-view`) for away, back and detach on a view the run does not have. Inside the run a refusal is data: an event result, never a condition.

**Where the rules live.** ui-protocol depends on logic-protocol and on logic-backend-datalog, and evaluates on `logic-protocol:*logic-backend*`. The event rules above are the exposed rule set. Which offline rule applies, whether a returning view gets ops or the tree, and which requests a detach cancels are rules of the same family inside ui-protocol; none is a hand-written decision chain.

**Also in 0.4.0** ([ui-protocol#14](https://github.com/egao1980/ui-protocol/issues/14)): `ui-wait-for` on the UI thread handles everything that is due at the deadline, and checks again, before it signals `ui-wait-timeout`. An off-thread `ui-wait-for` no longer makes the run build a commit report nobody reads.

### UD contract decisions

Decided by the UD contract where the draft left it open; for the owner's review.

| # | Decision | Instead of / why |
|---|----------|------------------|
| 1 | A view in UD is bookkeeping (`id class link`), not a mirror. The backend's own display is not a view; a run with no view is the 0.3.0 run | UV adds a mirror per view class on top of the same list. Nothing changes for a backend written for 0.3.0 |
| 2 | View ids are integers, strings or symbols; the default is the smallest unused positive integer; never reused in a run. Attaching a live id is `back` | A reloaded view keeps its id. Ids go into Datalog facts, so they are constants |
| 3 | Transitions that change nothing return NIL and report nothing. Away, back and detach on an unknown view signal `ui-unknown-view`; `ui-view-link` and `ui-deliver` answer `:detached` as data | Late and duplicate link notices are normal; a view's events must always get a result |
| 4 | Every view function is a UI-thread operation (`ui-wrong-thread` elsewhere), as `ui-dispatch` is. `ui-run-commit` and `ui-offline-rule` are for any thread | A backend hops through `backend-call`; a headless run has no loop to hop to |
| 5 | A view's event names its node by **handle** | Handles are never reused in a run, so "the node is gone" is exact. A key path would match a different node mounted later under the same keys |
| 6 | An event and its result are plists; the statuses are `:applied` and `:refused`; the reasons `:gone`, `:stale`, `:disabled`, `:no-handler`, `:detached`. `:denied` and `:invalid` (X3) come with UV and UR | "Dropped" (rule 5 of the draft, reconciler events) becomes a result for a view's events. `ui-dispatch` itself still drops, so 0.3.0 backends see no change |
| 7 | "Node and handler unchanged" means: the same handle is mounted, and no commit since set the prop holding that event's handler. A change of the node's other props (a label, a value) does not refuse | Comparing the value the sender saw is the stale rule `:if-unchanged` (X2), slice UR |
| 8 | An event older than the kept commits is `:stale`; so is one from a commit the run has not reached | The run cannot prove the handler unchanged. With the default of 32 commits this is rare |
| 9 | At most once: the result of each `(view, id)` is kept until the view is given up on; a retry gets the first result | A cap needs acknowledgements, which are the wire's (UW) |
| 10 | An `:away` view that sends is back | A transport reconnects by sending; refusing would record a refusal the retry then gets again |
| 11 | Commits are numbered from 1; only a reconcile with ops is a commit | A view cannot be behind on a commit that changed nothing |
| 12 | The whole tree is sent as the ops of a first mount, with the run's handles and current props | One applier in every view; handles stay valid across a resync, so queued events still name their nodes |
| 13 | `:commit-history` defaults to 32 commits | Bounded memory; a view away for longer gets the tree |
| 14 | `ui-tree` returns the commit as its second value (UA decision 18). The one UA assertion that said "one value" now says two | The only edit to a sealed UA test; a second value does not break a caller that uses the first |
| 15 | `ui-act` returns the commit as a second value, and `ui-watch` adds `:commit` only on `:commit t`. The plists keep their 0.3.0 keys | The sealed UA tests, and so published callers, compare these plists with `equal`; a new key would break them |
| 16 | `*ui-event-view*` is a new variable | The draft put the view id in `*ui-event-origin*`, whose values `:user` and `:agent` are published |
| 17 | `view-event` appends kind, view id, class; a link report and a cancel form are the run's messages (`*ui-event-view*` NIL) | Fixed order for pattern matching in `ui-update` |
| 18 | Offline rules are declared on the run, by event, class and key path, with the strictest match winning | A slot on nodes would change the sealed U0 prop order. A rule per command comes with command-protocol (UC) |
| 19 | Defaults: `:drop` for `:resize`, `:focus`, `:pointer`, `:key`; `:queue` for the rest; nothing is `:block` by default | "Block destructive commands" needs effect classes, which are command-protocol's. A program declares `:block` until then |
| 20 | `ui-offline-rule` takes a class and a key path | An away view asks about nodes of its own tree, which the run may have removed |
| 21 | The pending requests are `alert` with `:on-close` and `file-chooser` with `:on-cancel`, pending on every view not given up on; cancelled when a detach leaves no view | They are the only things in 0.3.0 that wait for a view. `dialog` is content, not a question. `clipboard-read` is answered at once by the backend. `query` (U0.x) and view services (UW) are per view and join by the same rule |
| 22 | `:detach` is reported first, then the cancel forms in tree order; a request still mounted is cancelled again each time the last view goes | A fixed order; the model may keep the alert for the next view |
| 23 | `:away-timeout` runs on the backend's clock through `backend-schedule`; each away starts it again | Testable on the virtual clock; no real time in the run |
| 24 | One new backend GF, `backend-view-link`, with a default method | A backend must hear of a detach the run decided |
| 25 | The event rules are public data: `ui-event-rules`, `:event-rules`, keyword relations, `(:refused ID RANK REASON)` with the lowest rank winning | Precedence is data, not code; UR and programs extend the set without a protocol change |
| 26 | ui-protocol depends on logic-protocol 0.8.1 and logic-backend-datalog 0.8.1 and evaluates on `*logic-backend*` | logic-protocol has no backend inside, and the Datalog backend is pure Lisp with no dependency but the protocol, so a run works with nothing else loaded. Precedents: lisp-mcp depends on logic-protocol; ai-agent-protocol's `.asd` depends on logic-backend-datalog |
| 27 | **Deferred, with where they go.** O11 (ops wait behind unacknowledged input) and O12 (rate rules per handler) are applied by the view: slice UW, which gets event ids and results from UD. O17 (input replayed into a new run) needs the run id in the attach message: UW. O18 (hibernate and resume) is a pair of program GFs and a stored model: slice U0.x | None changes what the run engine does with a view's events; UD would only grow |
| 28 | A run's quit is not specified as a commit for views | Left to UV, which decides what a view is told when its run ends |

What the next slices get from UD, and what they add:
- **UV** ([cl-stack#1102](https://github.com/egao1980/cl-stack/issues/1102)): the view list and classes. It adds one mirror per view class, `ui-view` with the class, echo suppression per view (in UD a value a view reported is echoed for the whole run, so another display gets no `set` for it), attach to a subtree, access per view.
- **UR** ([cl-stack#1103](https://github.com/egao1980/cl-stack/issues/1103)): commit numbers, events with their base commit, results, the event rules as a logic program. It adds the fact base, `:if-unchanged` and `:rebase`, `explain` on a refusal, attribution, `ui-changes-since`, `ui-stale-change`.
- **UW** ([cl-stack#1104](https://github.com/egao1980/cl-stack/issues/1104)): the event and result plists, the frame `(kind ops commit)`, link states, `ui-resync`. It adds the serialized form, acknowledgements (the cap on remembered results), O11, O12, O15, O17, view services.
- **UM** ([cl-stack#1105](https://github.com/egao1980/cl-stack/issues/1105)): the transitions, the at-most-once rule and the stale rule as stated here are what the `defspec` models; the headless view is the replay driver. See [UM contract](#um-contract).

### Tests (slice UD, headless)

| Suite | Checks |
|-------|--------|
| `view-link-test` | a run without views; ids, classes and `ui-views`; the transitions and `ui-unknown-view`; `view-event`; `backend-view-link`, also on a backend with no method; the UI-thread check |
| `outbox-test` | `ui-deliver`: applied like a native event, `*ui-event-view*`, each refusal reason, at most once, away and detached senders; an old event against the changed tree; the event rules as data; offline rule defaults and declarations; the headless view's outbox, its results and resends |
| `resync-test` | commit numbers; the second value of `ui-tree` and `ui-act`; `ui-watch :commit`; `ui-resync` with ops and with the whole tree; a headless view following commits and resyncing on return |
| `away-cancel-test` | away for ever by default; `:away-timeout` on the virtual clock; back in time; the cancel forms when the last view goes; none while a view is left; the outbox of a view given up on |
| `wait-deadline-test` | ui-protocol#14: two timers due at the deadline of `ui-wait-for` |

### UM contract

**Contract (slice UM, ui-spec 0.1.0, 2026-12-24).** X14: a checked model of the [UD contract](#ud-contract) above. One `defspec`, `ui-run-model`, is a CLOS protocol and a Quint module (`UiRun`, instance `UiRunTest`). Quint checks its invariants; traces of the model are frozen and replayed against a headless ui-protocol run and its scripted views. The model is of the contract, not of the code: where ui-protocol leaves the contract, the replay diverges and the divergence is filed on ui-protocol. What the contract decided is in [UM contract decisions](#um-contract-decisions).

**Where it lives.** [egao1980/ui-spec](https://github.com/egao1980/ui-spec), on the pattern of http2-spec: system `ui-spec` (the model; depends on spec-protocol only), `ui-spec/headless` (the driver; depends on ui-protocol and `ui-protocol/headless`), `ui-spec/tests`. It uses only what ui-protocol, spec-protocol and spec-backend-quint export.

**What is modelled.** The tree is one node with one handler, and at most one request. Constants of the instance: `views` (the ids 1 and 2), `max-commit` 4, `max-events` 2 per view, `history` 1 (the run's `:commit-history`).

| Part of UD | In the model |
|-----------|--------------|
| Commits | `commit` (1 after the first mount). The program commits in four ways: `commit-plain` (another prop), `commit-handler` (sets the prop that holds the handler), `commit-remount` (the node again, under a new handle), `commit-ask` (mounts the request). An applied event is no commit (D11) |
| Views and links | `link` per id: `:connected`, `:away`, `:detached` (also for an id never attached). `attach-view`, `drop-view`, `return-view`, `close-view`; `used` and `given-up` are the ids ever attached and given up |
| Frames | `view-commit` per view. A connected view takes each commit. `last-frame` is what an attach (`:tree-frame`) or a return answered: `:ops-frame` while the run keeps every commit after the view's (`view-commit >= commit - history`), else `:tree-frame` |
| A view's events | `fire-event`: the next id, made against the view's commit. Connected: delivered at once. Away: queued in `outbox` (offline rule `:queue`). `made-at` keeps the commit of each event |
| Results | `last-results`: what the last action was answered, in order (`:queued`, `:applied`, `:refused-gone`, `:refused-stale`, `:refused-detached`). `results` is the first result the view got per id, `remembered` what the run remembers, `applied` the ids that went through dispatch, in order |
| The default event rules | `judge`: made before the last remount → `:gone`; else made before the last change of the handler, or older than the kept commits (`made < commit - history`) → `:stale`; else applied. `:disabled` and `:no-handler` are not modelled |
| At most once | `deliver-one`: an id the run remembers gets that result again and is not applied again. `resend-event` sends an event again, as it was sent |
| An away view that sends is back (D10) | `resend-event` from `:away`: `:connected`, with the commit it had. Such a view is in `lagging` until the next commit, which brings it up to date |
| Giving up | `close-view`, and `expire-away`: the clock passes the away timeout, so every view that is away is given up (time moves only there). When no view is left and the request is pending: its cancel form, and the program takes the request down (`cancels`, one commit) |
| A given-up id | `reattach-view`: the contract (D2: never used again), nothing changes. `reattach-fresh`: not the contract, ui-protocol 0.4.0 as built ([ui-protocol#18](https://github.com/egao1980/ui-protocol/issues/18), 1): a new view with nothing remembered |

**Invariants** (`ui-spec:*invariants*`).

| Invariant | Says | From |
|-----------|------|------|
| `at-most-once` | no event id goes through dispatch twice, whatever the order of drops, returns and resends | UD events 2, D9 |
| `every-event-has-one-result` | an event is in the outbox or has a result, never both and never neither | Offline and reconnect, 3 |
| `results-agree` | a result the run remembers is the result the view got | D9 |
| `returned-view-is-current` | a connected view is on the run's commit, unless a send brought it back and no commit followed | Offline and reconnect, 1; D10 |
| `detached-is-final` | a view never moves out of `:detached` | UD views, D2 |
| `no-apply-after-detach` | no event of a given-up view goes through dispatch | UD events 6 |
| `no-request-outlives-views` | a request that a view was asked is not pending once no view is left | D21, D22 |

**Steps and scenarios.** `ui-spec:*steps*`: the default `step` (every action of the contract but `reattach-view`), `reattachStep` (with it) and `asBuiltStep` (with `reattach-fresh`). The invariants hold on the first two. On `asBuiltStep`, `detached-is-final`, `at-most-once` and `no-apply-after-detach` fail: that is the deliberately broken variant, and its counterexamples are fixtures. `ui-spec:*scenarios*` names Quint expressions whose violation is a trace that reaches a case worth replaying: `:stale`, `:gone`, `:tree-frame`, `:cancel`, `:lagging`, `:detached-refusal`, `:queued-applied`. Nine `run`s state the UD examples as Quint tests.

**The driver** (`ui-spec/headless`, package `ui-spec.headless`).

| Name | Does |
|------|------|
| `headless-driver` | a `spec-protocol.mbt:mbt-driver` |
| `(make-headless-driver &key commit-history away-timeout)` → driver | `commit-history` defaults to the instance's `history`; `away-timeout` to a positive number of seconds of the virtual clock |
| `(driver-run driver)` | the headless run of the current replay, or NIL |
| `(driver-view driver id)` | the scripted view (`stack-ui-headless:headless-view`) first attached under ID, or NIL |
| `(driver-stop driver)` → NIL | stops the run and forgets it; does nothing without one |

- `mbt-init` stops the run of an earlier replay and starts a headless run of the driver's own program: one node with a handler, mounted under a container, and an alert with `:on-close` while the request is pending. The program logs the view and the payload of each message of the handler, counts cancel forms, and takes the alert down on one.
- `mbt-apply` maps an action to the script, then runs the batch (`ui-step`): `attachView` `make-headless-view :id v`; `dropView`, `returnView`, `closeView` `headless-view-drop`, `-return`, `-close`; `fireEvent` `headless-view-fire` with the event's id as payload; `resendEvent` `headless-view-resend`; `expireAway` `ui-advance` by the away timeout; the four commits a message to the program. `reattachView` and `reattachFresh` attach the id again with `make-headless-view`; a `ui-error` there is the refusal. The first scripted view of an id stays the one `driver-view` returns and the one that fires and resends.
- `mbt-observe` returns `commit`, `pending`, `cancels`, `link` (from `ui-view-link`), `viewCommit`, `outbox`, `results` (from the scripted views), `applied` (from the program's log, so not from the results), `lastResults` and `lastFrame`. `remountAt`, `handlerAt`, `madeAt`, `remembered`, `nextId` and the ghost variables (`used`, `givenUp`, `reattached`, `lagging`, `awaited`, `late`) are the model's own.
- After each action the driver also compares, for every scripted view that is on the run's commit, `headless-view-snapshot` with `ui-snapshot`. A difference is a `spec-conformance-divergence` on the variable `tree` (restart `continue`).
- An action the trace names and the driver does not know is a `spec-error`.

**Tests** (`ui-spec/tests`; frozen traces and the golden file need neither Node nor Java).

| Suite | Checks |
|-------|--------|
| `model-test` | the UD examples on the CLOS projection; the guards; the invariants on the as-built variant; the frozen traces on the CLOS driver; each scenario fixture reaches what it names |
| `quint-test` | the golden `tests/fixtures/ui-run.qnt`; with quint: typecheck, the nine runs, simulation with all invariants on `step` and `reattachStep`, a violation of each as-built invariant on `asBuiltStep`, each scenario reached; with a JDK: a bounded check with Apalache |
| `headless-test` | the driver's API and what it observes; the `link-step` and `scenario` fixtures conform; `:commit-history 0` is detected; a given-up id attached again: either the `link-reattach` traces conform and the `asbuilt` ones diverge at `reattachFresh` (the contract), or the `link-reattach` traces diverge at `reattachView` on `link` and the `asbuilt` ones conform (0.4.0), and nothing else; with quint: fresh simulations conform |

Fixtures (`tests/fixtures`, written by `freeze-fixtures`, never by hand): `link-step-0..5`, `link-reattach-0..2`, `scenario-<name>-0`, `asbuilt-<invariant>-0`.

### UM contract decisions

| # | Decision | Instead of / why |
|---|----------|------------------|
| 1 | The model lives in its own repository, `egao1980/ui-spec` | The issue put the traces in ui-protocol's tests. A model inside ui-protocol is written by whoever writes the code, and its traces could only pin the version being built. Outside, it replays against published versions and uses the public interface only. Precedent: http2-spec |
| 2 | The tree is one node, one handler and one request | The link, outbox and resync rules do not depend on the shape of the tree. `:disabled`, `:no-handler`, the offline rules `:drop` and `:block`, view classes, the `view-event` messages and the event rules as data stay with ui-protocol's own suites |
| 3 | Results are in the state (`last-results`, `last-frame`) and every action is atomic | The replay compares state after each action; an answer that is not state would not be compared |
| 4 | Dynamic maps are total over small domains (`:no-result`, commit 0) | spec-protocol's `put` is Quint's `set`, which needs the key; total maps also keep the state finite for TLC |
| 5 | Time is one action, `expire-away` | The away timeout is the only timed rule of UD. With time moving only there, every away view has been away for the whole period |
| 6 | `reattach-view` changes nothing; the contract does not say how the refusal is reported | D2 says the id is never used again; ui-protocol#18 leaves "signal or refuse" open. The driver takes a `ui-error` as the refusal |
| 7 | The deliberately broken variant is ui-protocol 0.4.0 as built (`reattach-fresh`), kept as an action and a step of the same module | One module, so the variant cannot drift from the contract; its counterexamples show what the weakness of ui-protocol#18 costs: an event applied twice, and applied after the detach |
| 8 | `returned-view-is-current` excepts a view that a send brought back (D10) until the next commit | D10 makes the view `:connected` without a frame. Stated as built; whether such a view should get a frame at once is filed on ui-protocol |
| 9 | Which of the two outcomes for a given-up id holds is not fixed by the tests | The suite must stay green when ui-protocol starts to refuse the id. It accepts exactly the two outcomes and requires that one holds |
| 10 | The scripted view is the driver's hands; `link` and `applied` are read from the run and the program's log | The observation must not come through the path under test: the results are what the view was told, the log is what the program saw |
| 11 | Quint and the model checkers run on a developer's machine; CI replays frozen traces | CI has no Node and no Java |

### UM: what was checked

ui-spec 0.1.0 against ui-protocol 0.4.0, 2026-12-24, Windows, SBCL 2.6.11, quint 0.32.0, instance `UiRunTest` (two views, four commits, two events per view, history 1).

| Check | Result |
|-------|--------|
| TLC (through quint), `step`, all seven invariants | no violation; the whole state graph: 10,533,210 distinct states, depth 24 |
| TLC, `reattachStep`, all seven invariants | no violation; the whole state graph: 10,540,858 distinct states, depth 24 |
| TLC, `asBuiltStep`, `atMostOnce` | violated at depth 8 |
| Apalache 0.56.1, `step` and `reattachStep`, all seven invariants | no violation to 6 steps (started by hand: quint cannot start Apalache on Windows, and the Rove test skips there, [spec-backend-quint#8](https://github.com/egao1980/spec-backend-quint/issues/8)) |
| quint simulation, `asBuiltStep` | violates `at-most-once`, `no-apply-after-detach` and `detached-is-final` |
| Replay on ui-protocol 0.4.0: 13 frozen contract traces, 10 fresh ones per test run | conform, with the tree of each view equal to the run's |
| Replay: the three `link-reattach` traces | diverge at `reattachView` on `link`: 0.4.0 attaches a given-up id again ([ui-protocol#25](https://github.com/egao1980/ui-protocol/issues/25), item 1 of ui-protocol#18) |
| Replay: the three `asbuilt` traces | conform: 0.4.0 applies an event twice, and after the detach, once a given-up id is attached again |

That is the only divergence found. One question on the contract was filed: a view brought back by a send (D10) is connected but behind until the next commit ([ui-protocol#26](https://github.com/egao1980/ui-protocol/issues/26)). Demo: cl-stack-demos [`harness/ui-model`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-model).

### UM: views and the wire (ui-spec 0.2.0)

ui-spec 0.2.0 (2026-12-27) adds two models beside `ui-run-model`, which is unchanged, traces and golden file included.

- **`ui-spec.views:ui-views-model`** ([ui-spec#2](https://github.com/egao1980/ui-spec/issues/2)): the [UV contract](#uv-contract). Three views on one run, one of them a reader; a mirror per class, a frame per view per commit, the echo audience, subtree views, the end frame, `:denied`. Eight invariants.
- **`ui-spec.wire-model:ui-wire-model`** ([ui-spec#3](https://github.com/egao1980/ui-spec/issues/3)): the messages of the [UW contract](#uw-contract) in flight between a run and one view: acks and the watermark, `from` and `seen`, a gap and its `resync`, a broken channel, the run id and a new run, a secret field. Seven invariants. Left out: access, refusals, `bye`, the end, restoration, facts, credentials, and a value a view reports (O11).
- **The driver is generic in how a view is driven**: `driver-attach`, `driver-drop`, `driver-return`, `driver-close`, `driver-fire`, `driver-resend`, `driver-settle` and five readers, generic functions on `headless-driver`. `ui-spec/wire` has `make-wire-driver` (the traces of `ui-run-model` with a channel in the middle) and `make-message-driver` (`ui-wire-model`, message by message, on a channel that can hold back and lose).

Each invariant is shown to be able to fail: `*faults*` names a rule to break and the invariant that catches it (eight per model), and the trace of each broken model diverges on the real code.

| Check (Windows, SBCL 2.6.11, quint 0.35.1) | Result |
|-------|--------|
| Simulation, `UiViewsTest` (three views, six commits), all invariants, 20,000 runs of 20 steps | no violation found |
| Simulation, `UiWireTest` (one view, three events, six commits, two runs), all invariants, 10,000 runs of 30 steps | no violation found |
| Apalache 0.62.4, `UiRunTest`, all invariants | no violation to 3 steps |
| Apalache 0.62.4, `UiViewsTest`, all invariants | no violation to 2 steps (18 minutes) |
| Replay on ui-protocol 0.24.0: 460 fresh traces of `ui-views-model` | conform |
| Replay on ui-wire 0.9.0: 1,000 fresh traces of `ui-wire-model` as built | conform |
| The suite on ui-protocol 0.25.0 and ui-wire 0.10.0 | 47 tests pass, none skipped |
| Replay on ui-wire 0.9.0: traces of the contract where a view lost its first frame | diverge ([ui-wire#29](https://github.com/egao1980/ui-wire/issues/29)) |

A simulation proves nothing about the runs it did not take; a bounded check proves nothing past its steps. No check of `UiWireTest` was exhaustive.

The one divergence: a returning view that says no commit and acknowledged none gets ops from the last frame the run sent, not the tree. It asks `resync` and is right one round trip later.

### UR contract

**Contract (slice UR, ui-protocol 0.5.0, 2026-12-24).** This subsection and the two after it are the UR contract: the first part of [Concurrent modification](#concurrent-modification) (X1, X2, X3, X8 and the agent's versioned read), built on the [UD contract](#ud-contract). What it decided beyond the draft is in [UR contract decisions](#ur-contract-decisions); what it leaves for later is listed there too.

Everything is an addition to 0.4.0. A view that sends 0.4.0 events, an agent that calls `ui-act` without the new keys, and a run made without the new options behave as in 0.4.0, with one exception: an outbox sent by the headless view is now marked as queued, so its value changes fall under `:if-unchanged`.

**The fact base.** UD built the facts of the mounted tree again for every commit a view sent an event against. UR keeps them: one logic-protocol program per run, made with the run, holding the run's event rules and the facts below, and brought up to date from each commit's ops (`update`, incremental). Judging an event is one read with the event's facts assumed. Measured on SBCL 2.6.11 (Windows, one commit and one event per round): UD's rebuild costs 0.20 ms on a tree of 20 nodes, 1.15 ms on 200 and 4.97 ms on 1000; the standing base costs 0.04 ms at 20, 200, 1000 and 5000 nodes.

| Function (UI thread) | Does |
|----------|------|
| `(ui-facts run &optional relation)` | the facts the run gives, or those of RELATION (a keyword): a fresh list in logic-protocol's order |
| `(ui-query run pattern &key assume)` | logic-protocol's answers (`query`) for PATTERN on the base and the run's event rules, with the facts ASSUME added for this read |

The standing facts, beside UD's `(:commit N)`, `(:kept N)`, `(:mounted H)`, `(:enabled H)`, `(:handler H NAME)` and `(:handler-set H NAME N)`, which keep their meaning:

| Fact | Meaning |
|------|---------|
| `(:changed H PROP N AUTHOR)` | the **last change** of PROP of the mounted node H: in commit N, by the principal named AUTHOR. A `:set` op of commit N gives one fact per principal of that commit. A value a view or an agent reported (an echo, which makes no commit) gives one for its sender, numbered as the commit being made: the current commit plus one. A later change replaces the facts of the earlier one; a first mount and a `:create` give none; they go when the node is removed |
| `(:principal NAME KIND)` | a principal the run has seen: KIND is `:person`, `:agent` or `:program` |

The facts of one event, assumed while it is judged:

| Fact | Meaning |
|------|---------|
| `(:event ID VIEW H NAME C)` | UD's. VIEW is `:agent` for a `ui-act` |
| `(:author ID NAME)` | the principal that sent it |
| `(:queued ID)` | the event waited in an outbox (the event's `:queued`) |
| `(:target ID PROP)` | the prop whose value the event reports: the one its echo records. Events that report none (a click) have no target |
| `(:saw ID)`, `(:saw-differs ID)` | the sender said which value it saw (the event's `:saw`); it is not `equal` to the current value of the target prop |
| `(:stale-declared ID RULE)` | a `:stale-rules` declaration of the run matches the event |
| `(:forced ID RULE)` | the caller asked for this stale rule (the `rebase` restart) |
| `(:rejected ID REASON)` | the update, tried on the event's message, refused it |

**Principals.** A principal is `(KIND NAME)`: `:person` or `:agent` and a string. The name alone identifies it in facts.

- `(ui-attach-view run &key id class principal)`: PRINCIPAL is a string (a person), a list `(kind name)` with kind `:person` or `:agent`, or absent: `(:person "view-ID")` with the id as `~A` prints it. Anything else is a `type-error`. `(ui-view-principal run view)` → the principal, or NIL for a view the run does not have. `ui-views` keeps its 0.4.0 plists. `make-headless-view` takes `:principal` too.
- An agent acting through `ui-act` is `(:agent *ui-agent*)`. The backend's own display is `(:person "user")`. The run's own messages (`ui-send`, timers, command results, link reports, cancel forms) are `(:program "program")`.
- `*ui-event-principal*` is the principal whose message `ui-update` is handling, and NIL outside `ui-update`.
- **Attribution (X8).** A commit belongs to the principals of the messages its batch handled, each once, in the order of their first message. The reconciler runs once per batch, so the ops of a commit cannot be told apart by message: each op is attributed to all of them. The first mount is the program's.
- A view's event that is delivered while an agent's action is being performed is the view's: origin `:user`, the view's principal (ui-protocol#18, 2).

**The stale rule of an event (X2)** is `:last-wins`, `:if-unchanged` or `:rebase`.

- A run takes `:stale-rules`, a list of `(rule &key event class key-path)`, matched as `:offline-rules` are; anything but the three rules, or an entry that is not a list, is a `type-error`. `(ui-run-stale-rules run)` reads them (default NIL). Of the declarations that match an event the strictest wins: `:if-unchanged`, then `:rebase`, then `:last-wins`.
- With none: `:if-unchanged` for an event that says `:queued t` and for an agent's event; `:last-wins` for the rest (a connected view).
- An event may carry two new keys: `:queued t` (it waited in an outbox) and `:saw VALUE` (the value of the target prop as the sender saw it).
- **`:last-wins`** adds no refusal: arrival order decides (X1).
- **`:if-unchanged`** refuses, with reason `:stale` at rank 25, an event that has a target prop when the value was changed by someone else since:
  - the event has `:saw`: when `(:saw-differs ID)`. Nothing else is looked at;
  - else: when `(:changed H PROP N AUTHOR)` has N greater than the event's commit and AUTHOR is not the event's author.
  A sender's own changes never make its events stale. An event with no target prop is never refused by this rule.
- **`:rebase`** asks the program. The event's message is tried: `ui-update` is called with the model the message will meet (the run's model with the messages already queued applied, in order, by `ui-update`), `*ui-speculating*` is true during these calls, and whatever they return (models and commands) is dropped. If the update returns, the event is applied as usual and runs for real in the batch. If it calls `(ui-refuse &optional (reason :invalid))`, the event is refused with that reason, at rank 50, and nothing is queued. An event is tried only when no other rule refuses it.
- `(ui-refuse &optional (reason :invalid))` in an update that runs for real (a native event, a `:last-wins` event) drops that message and leaves the model as it was; the run goes on. Outside `ui-update` it signals a `ui-error`.
- The rules are part of `(ui-event-rules)`, which now returns UD's six and UR's. They derive `(:stale-rule ID RULE)` and refuse through `(not (:excused ID))`: a program adds rules that conclude `(:excused ID)` to let an event through (`(rule (:excused ?e) :- (:author ?e "Ed"))`), or `(:refused ID RANK REASON)` as in UD. A run made with `:event-rules` that lack UR's rules has no stale rule: UD's behaviour.
- The default ranks are now 10 `:gone`, 20 `:stale` (the handler was set, or the commit is outside what the run can compare), 25 `:stale` (the value), 30 `:disabled`, 40 `:no-handler`, 50 the update's reason.

**Explaining a result (X3).** `(ui-explain run view id)` → `(values explanation proof)`, UI thread. The explanation is made when the event is judged and kept with its result, until the view is given up on.

```lisp
(:id 7 :status :refused :reason :stale
 :text "stale: \"Bo\" changed :value of main/name since commit 1, which the event was made against"
 :because ((:author 7 "Ada") (:changed 4 :value 2 "Bo") (:event 7 1 4 :change 1) …)
 :current "Bo")
(:id 7 :status :applied :text "applied")
```

- The first six elements are the result as `ui-deliver` returned it. `:because` is the facts the refusal rests on: the base facts of logic-protocol's proof of `(:refused ID RANK REASON)` for the winning rank (`proof-base-facts`). `:current` is the current value of the target prop when the event was judged (`:redacted` for a secret), and is absent for an event with no target prop. The second value is the proof itself, NIL for an applied event.
- NIL for an id the view did not send and for a view the run does not have.
- `:text` comes from the generic function `(ui-refusal-text reason because run)`, which a program extends for the reasons of its own rules. The default method gives the reason's name in lower case, a colon, a space, and the facts. The texts of the default reasons, with key paths as `ui-path-string` prints them:

| Refusal | Text |
|---------|------|
| `:gone` | `gone: node 999 is not mounted` |
| `:stale`, the handler | `stale: the :click handler of main/save was set in commit 2; the event was made against commit 1` |
| `:stale`, older than the kept commits | `stale: the event was made against commit 1; the run keeps commits after 2` |
| `:stale`, a commit not reached | `stale: the event names commit 9; the run is at commit 1` |
| `:stale`, the value, by commit | `stale: "Bo" changed :value of main/name since commit 1, which the event was made against` |
| `:stale`, the value, by `:saw` | `stale: :value of main/name is no longer the value the sender saw` |
| `:disabled` | `disabled: main/save is disabled` |
| `:no-handler` | `no-handler: main/save has no :click handler` |
| the update's reason | `invalid: the update refused the message` (the reason's name first) |

No text contains a value.

**What changed since.** `(ui-changes-since commit &key run)` → `(values changes current complete-p)`, from any thread (it hops as `ui-tree` does, takes the same run designators and needs read access).

```lisp
(:commit 3 :change :echo :path ("main" "take") :prop :value :by ((:person "Ada")) :views (1))
(:commit 3 :change :set  :path ("main" "stock") :prop :string :by ((:person "Ada")) :views (1))
(:commit 4 :change :removed :path ("main" "save") :by ((:program "program")) :views nil)
```

- CHANGES is what the kept commits after COMMIT did, in commit order: `:set` (one entry per `:set` op, with `:prop`), `:created` and `:removed` (one entry per subtree root; a removed node keeps the key path it had), and `:echo` (a reported value, with `:prop`; under the number of the commit being made, so it shows before that commit exists; of several reports of one prop under one number, the last). Within one number the echoes come first, then the ops in their order. `:by` is the principals and `:views` the view ids of that commit's batch (of the sender, for an echo). Moves are not reported.
- CURRENT is the run's commit. COMPLETE-P is true when the run still keeps every commit after COMMIT (as for `ui-resync`); else CHANGES is NIL and the caller reads the tree again.

**An agent's versioned read.** `(ui-act key-path action &key value run commit saw)`.

- With neither COMMIT nor SAW it acts as in 0.4.0.
- COMMIT is the commit the agent's read showed (the second value of `ui-tree`); SAW the value it read. With either, the action is judged by the run's event rules before it is performed, as the event its action dispatches, with author `*ui-agent*`, after `ui-act`'s own checks (missing, hidden, disabled, handler, access).
- Refused with `:stale`: `ui-stale-change`, a `ui-not-actionable` with reason `:stale`. Readers: `ui-stale-change-text` (the explanation's text), `ui-stale-change-current` (the value now, as in `:current`), `ui-stale-change-commit` (the commit the action named, or NIL), and those of `ui-not-actionable`. Refused with another reason: `ui-not-actionable` with that reason.
- Restarts of `ui-stale-change`, beside `ui-act`'s `skip-action` and `use-value`:
  - `use-current`: do nothing; `ui-act` returns `(:ops 0 :changed nil :closed nil)` and the run's commit;
  - `rebase`: judge again with the stale rule `:rebase`. The update accepts: the action is performed. It refuses: `ui-not-actionable` with the update's reason;
  - `force`: perform it as `:last-wins`, if the run's access policy permits the action `"force"` on that key path (the `:act` level does); else `ui-not-actionable` with reason `:denied`.
- An agent's reported value is a change by `*ui-agent*`, with or without the new keys.

**The headless view.** `headless-view-return` sends the outbox with `:queued t` on each event. The outbox as `headless-view-outbox` shows it, and an event fired while connected, are as in 0.4.0. The headless view sends no `:saw`.

**ui-protocol#18** (the UD review follow-ups), settled here:

1. `ui-attach-view` with an explicit id the run gave up on signals `ui-unknown-view` with the restart `use-value` (another id). An id is never used again in a run, default or explicit.
2. A view's event delivered inside an agent's action is the view's (above).
3. With `:commit-history 0` a connected headless view gets a `:tree` frame for every commit: documented in the README and the header of `headless/headless.lisp`, not changed.
4. A run needs a logic backend with `:stratified-negation` and `:aggregates`. `make-ui-run` checks `logic-protocol:*logic-backend*` and signals a `ui-error` that names the missing feature.
5. A send from an `:away` view brings it back, an empty one too (as built in 0.4.0).

**Conditions.** `ui-stale-change` (above). Inside the run a refusal stays data.

### UR contract decisions

Decided by the UR contract where the draft left it open; for the owner's review.

| # | Decision | Instead of / why |
|---|----------|------------------|
| 1 | The fact base is one standing program per run, updated from each commit's ops; UD's per-commit copy goes. The entry point for judging stays one function | Risk 7, measured: flat 0.04 ms against 0.2 to 5 ms and growing with the tree. Writes happen on the UI thread at a commit, so `ui-facts` and `ui-query` are UI-thread functions |
| 2 | `(:changed H PROP N AUTHOR)` is the last change only | "Which commit last set which prop, and by whom" is what a stale rule asks. A history as facts would make a sender stale against a value it has itself replaced since |
| 3 | A reported value (an echo) is a change, numbered as the commit being made | In UD an echo makes no commit and no op. Without this, two views typing into one field never conflict. The number errs towards refusing: an event made against the current commit is stale against another's echo of that commit |
| 4 | `:saw` decides alone when it is given | A commit number cannot say whether a sender saw an echo. The value can. An agent that read the echoed value at the same commit passes `:saw`; a real view (UW) sends it always |
| 5 | The author of a change is a principal's name; a sender's own changes never make it stale | Two devices of one person share a principal, so the brief's example ("not stale if the same person changed it from another device") is the default once principals are named |
| 6 | Default principals: `(:person "view-ID")`, `(:agent *ui-agent*)`, `(:person "user")` for the backend's own display, `(:program "program")` | Unnamed views must not count as one person. UA decision 13 stands: `*ui-agent*` is a string; UR adds the kind |
| 7 | Attribution is per commit: every op of a commit carries all the principals of its batch | One reconcile per batch. Reconciling after each message would change commit numbers and frames |
| 8 | Stale rules are declared on the run, as offline rules are, with the strictest match winning | The same reasons as UD decision 18. A rule per command comes with command-protocol |
| 9 | The defaults key on `:queued`, which the sender states, and on the principal's kind | The run cannot tell a queued event from one that raced; X2's defaults name exactly these two cases |
| 10 | `:rebase` tries every event it governs, stale or not, against the model the message will meet (queued messages folded in) | Results stay exact: an event reported as applied is not refused later by its own update. The cost is one more `ui-update` per such event |
| 11 | The update refuses with `(ui-refuse reason)`; in a real batch that drops the message | X3's `:invalid`. A returned "unchanged" model cannot be told from an accepted no-op |
| 12 | The explanation is fetched with `ui-explain`; the result plists of `ui-deliver` keep their 0.4.0 keys | Sealed UD tests and published callers compare them with `equal` |
| 13 | The text is a generic function over the proof's base facts, not a proof printer; no why-not trace yet | The base facts are the stable part of a proof. "What would have made it apply" needs a positive `applied` relation: UR.2 |
| 14 | Value staleness is rank 25, reason `:stale`; the update's refusal rank 50 | One reason for X3; the rank tells the handler rule from the value rule in the proof |
| 15 | `ui-act` is judged by the event rules only when it names `:commit` or `:saw` | 0.4.0 callers see no change. There is no per-agent "last read" yet, so no default base. UP makes the judgement unconditional when claims arrive |
| 16 | `ui-changes-since` reads the kept commits and their attribution; it is not a query over history facts | Follows from decision 2 |
| 17 | The restarts are `use-current`, `rebase`, `force`. `force` asks the access policy for the action `"force"` | "Where policy permits" |
| 18 | ui-protocol#18: a given-up id signals `ui-unknown-view`; the backend's features are checked when the run is made | At most once would break for a view that came back under its old id with an empty result table |
| 19 | **Deferred to UR.2.** Atomic groups (X3), `merge-values` and the `merge` restart (diff-protocol), the `:conflict` node state (X4; the loser stays in the view's own tree already), the `suggest` restart (UG), a why-not trace, an agent's last read as the default base, moves in `ui-changes-since`, `:saw` from the headless view | Each stands on what is here; none changes it. Filed as [ui-protocol#28](https://github.com/egao1980/ui-protocol/issues/28) |
| 20 | A view brought back by a send is connected and stays on its own commit until it resyncs ([ui-protocol#26](https://github.com/egao1980/ui-protocol/issues/26)): the lag is the contract | The run keeps no commit per view and sends no frames (UD decision 1); a view asks with `ui-resync`, after `ui-view-back` as after a send. An event is judged against the commit it names, which is right for a view that is behind; `ui-explain` and `:saw` say why. A transport that reconnects by sending resyncs first, as `headless-view-return` does |
| 21 | **As built (0.5.0), open for review** ([ui-protocol#31](https://github.com/egao1980/ui-protocol/issues/31)). An error other than `ui-refuse` inside a `:rebase` trial is not a refusal: the event is applied and the real batch meets the error with `retry-message` / `skip-message`. A message dropped by `ui-refuse` in a real batch still counts its sender among the batch's principals | The contract did not settle them; neither has a sealed test |

What the next slices get from UR:
- **UV**: principals per view, attribution per commit. With one mirror per view class an echo becomes an op for the other views, and decision 3's number becomes a real commit.
- **UW**: the event keys `:queued` and `:saw`; `ui-explain`'s plist as the body of a refusal frame; `ui-changes-since` for a change resource. A real view sends `:saw` with every value change.
- **UP**: claims and presence are more facts in the same base and more rules that conclude `:refused` or `:excused`; `ui-query` is how overlays read them.
- **UG**: the `suggest` restart and the `:suggest` policy answer; speculation (`*ui-speculating*`, the model a message will meet) is what previews use.
- **UO**: facts per part: the relations here take handles, which are per run; namespacing by part is UO's.
- **UM**: the stale rules, the echo numbering and the at-most-once rule with explanations are what the model checks next.

### Tests (slice UR, headless)

| Suite | Checks |
|-------|--------|
| `fact-base-test` | the base follows commits, removals and remounts; the last change and its authors; `ui-query`; the UI-thread check; principals of views, agents, the display and the program; `*ui-event-principal*`; `ui-changes-since`; ui-protocol#18 items 1, 4 and 5 |
| `stale-rule-test` | the defaults for connected and queued events; a program's change; `:saw`; declared rules and their strictness; `:excused`; `:rebase`, `ui-refuse` and `*ui-speculating*`; `ui-explain` and the texts; the headless view's outbox |
| `agent-base-test` | `ui-act` with `:commit` and `:saw`; `ui-stale-change`, its readers and restarts; `force` and the policy; 0.4.0 behaviour without a base |

### UL contract

**Contract (slice UL, ui-protocol 0.6.0, 2026-12-24).** This subsection and the two after it are the UL contract: re-parenting by run key (F1), a reconciler that is linear in the siblings ([ui-protocol#29](https://github.com/egao1980/ui-protocol/issues/29)), restoration records and the hand-off (F5), the windowed `collection` (F11), `choose` with facts about views (F12), and [ui-protocol#32](https://github.com/egao1980/ui-protocol/issues/32). It is built on the [UD contract](#ud-contract) and the [UR contract](#ur-contract). What it decided beyond the design is in [UL contract decisions](#ul-contract-decisions), with what waits for UV.

Everything is an addition to 0.5.0. A tree that uses no run key, no `collection` and no `choose`, and a run made without the new options, give the ops, the plists and the facts of 0.5.0, with two exceptions, both from ui-protocol#32: what `ui-act` writes to the log, and one text of `ui-unknown-view`. The run now also keeps the facts `(:view VIEW CLASS)` and `(:link VIEW LINK)` for its UD views.

**Run keys (F1).** A node keyed with a run key keeps its handle when the next tree holds it under another parent.

| Function | Does |
|----------|------|
| `(run-key name)` | the key form `(:run-key NAME)`, given as any node's `:key`. NAME is a logic-protocol constant (a string, a number, a symbol; not a list), compared with `equal`; anything else is a `ui-tree-error` with reason `:run-key` |
| `(run-key-p key)`, `(run-key-name key)` | is KEY such a form; its name, or NIL |
| `(ui-run-key-path name &key run)` | the key path of the mounted node with that run key, or NIL. Any thread, read access, as `ui-tree` |

- The effective key is the whole form, so it cannot collide with a plain sibling key. `ui-path-string` and `ui-tree-text` print the element as `@name`: `w/right/@editor`, `w/@7` (a string as it is, anything else as `prin1` prints it). Path strings are for reading; they are not parsed back.
- A node whose key is a run key is unique in a tree. No constructor, slot or prop changes.
- **Reconcile.** An old node is a *mover* when the new tree holds its run key on a node of the same class. The rules of [The reconciler](#the-reconciler) stand, and a run-keyed node that stays under its parent is an ordinary kept child (a move among siblings gives the 0.5.0 ops). Added:
  1. DIFF-CHILDREN, the removals (old order). An old child that is not kept and is a mover: `(:remove parent h)`, no `:destroy`; nothing if it was taken out already. An old child that is not kept and is no mover: first every mover below it is taken out, in old tree order, without looking below a mover: `(:remove its-parent h)` each; then `(:remove parent h)`, `(:destroy h)` as before.
  2. DIFF-CHILDREN and BUILD, a new child that is not a kept child and whose run key names a mover: `(:remove old-parent h)` unless it was taken out already, `(:insert parent h i)`, then DIFF-NODE of the mover against the new node (its `:set`s, its children). No `:create`.
  3. A mover is taken out once, where the reconciler first meets it: among its old parent's removals, or right before its `:insert` when the new parent comes first.
  4. The same run key on a node of another class: the old node is removed and destroyed, the new one built (rule 1 of the reconciler).

```lisp
;; window 1, left 2, editor 3 (run key), right 4
old: (window (stack editor :key "left") (stack :key "right"))
new: (window (stack :key "left") (stack (text "x" :key "x") editor :key "right"))
ops: (:remove 2 3) (:create 5 text …) (:insert 4 5 0) (:insert 4 3 1)

new: (window (stack editor :key "right"))            ; "left" is gone
ops: (:remove 2 3) (:remove 1 2) (:destroy 2) (:insert 4 3 0)

new: (window (stack) (stack) (card editor :key "card"))
ops: (:remove 2 3) (:create 5 card …) (:insert 5 3 0) (:insert 1 5 2)
```

- Two nodes of one tree with one run key under different parents: `ui-duplicate-key` with reason `:duplicate-run-key`, the key path of the second one's parent and the key form, and the restart `use-plain-keys`: run keys are plain keys for this reconcile (nothing moves between parents). Two siblings with one run key are the 0.5.0 condition (reason `:duplicate-key`, restart `use-positions`).
- What a move keeps: the handle; a value the mirror holds (no `:set` when the tree gives the echoed value); the node's facts (`:mounted`, `:enabled`, `:handler`, `:changed`: a move changes no fact); an event a view made against the handle before the move (`ui-deliver` applies it); its restoration entries (below).
- Standing fact `(:run-key H NAME)` for each mounted node with a run key.
- **Agent.** The agent node of such a node carries `:run-key NAME` right after `:path`. A commit report (`ui-act`, a watch) lists the new path under `:changed` and the old path under `:closed`, in op order among the `:destroy`s. `ui-changes-since` gains `(:commit N :change :moved :path NEW :from OLD :by … :views …)`, at the place of the `:insert` op. A move among siblings stays unreported.
- `reconcile` stays a pure function of mirror and tree.

**The reconciler is linear (ui-protocol#29).** One commit costs time linear in the number of siblings of each parent it diffs: the keyed lookup is by table, the check for duplicate keys too, and a kept child is found in its old place without walking the list. The op lists do not change by one op: the sealed golden lists stand, and `ui-duplicate-key` still names the first key, in sibling order, that another sibling has. Measured on SBCL 2.6.11 (Windows), a window of N keyed `text-input`s, N = 200 against 1600:

| | 0.5.0 | linear |
|---|-------|--------|
| a whole headless commit, one prop changes | 30 to 31 times | 7.8 to 8.5 times |
| `reconcile` alone, one prop changes | 50 to 58 times | 7.9 to 8.3 times |
| `reconcile` alone, eight siblings out at the front, eight in at the end | 40 to 51 times | 7.9 to 8.1 times |

The test pins the ratio under 16, not a time.

**Restoration (F5).** What a view holds apart from the model (a scroll offset, a caret, an open panel) is a *restoration record*: an alist `(key-path . state)`, STATE a non-empty plist with keyword keys and values of readable data (the handler data rule). It holds identifiers and positions, never content:

```lisp
((("main" "list") :scroll-index 4711 :selected ("row-17"))
 (("main" "name") :caret 3))
```

The run keeps one record per view and never interprets it. A record is not in the mirror, the ops, the fact base or a commit; a report causes no message, no `ui-view` call and no commit. A view designator here is a UD view id, or `:display` for the backend's own display.

| Function (UI thread) | Does |
|----------|------|
| `(ui-report-restoration run view entries &key replace)` | put ENTRIES into VIEW's record → the record. An entry replaces the entry of its key path, whole, in its place; a new key path goes at the end; an entry with no state removes its key path. `:replace t`: ENTRIES are the record. A malformed entry (not a pair, no key path, a state that is no plist of keyword keys, data that is not readable) is a `type-error` and changes nothing. VIEW is `:display` or a view the run has, else `ui-unknown-view` |
| `(ui-restoration run view &key secrets)` | (`:secrets`, 0.12.0: a view's record leaves out the values of secret nodes unless it is true) the record: a fresh alist in the order the key paths were first reported; NIL when there is none, also for a view the run never saw. It answers for a view the run gave up on: the record outlives the view |
| `(ui-forget-restoration run view)` | drop the record → true when there was one |
| `(ui-hand-off run from to)` | TO's record becomes FROM's entries laid over TO's own: FROM wins per key path, in its place; FROM's other entries follow, in FROM's order → TO's record. FROM has no record: NIL, and nothing happens. TO is `:display` or a view the run has, else `ui-unknown-view`; FROM is any view designator, given up or not |

- **What a hand-off promises**: TO's record is the merge, FROM keeps its record, the backend is told (below). Nothing else: the run does not move focus, does not detach FROM, and does not promise that TO can apply an entry.
- Command `(hand-off from to)` → `(:hand-off FROM TO)`: `ui-hand-off` when the command runs.
- `(backend-view-restoration backend run view record)`: a new backend generic function, UI thread, default method nothing; a backend written for 0.5.0 needs no change. The run calls it with a fresh copy of VIEW's record, and only when that record is not empty:
  - after a view attaches (`ui-attach-view`): a new id that has a record (from `:restoration`), after its `backend-view-link`; a live id that attaches again (a reload);
  - after a view comes back (`:away` to `:connected`), after its `backend-view-link`;
  - after a hand-off, for TO;
  - for `:display`, once, after the first mount.
- `make-ui-run`, `run-ui` and `make-headless-ui` take `:restoration`, an alist `(view . record)`: the records a program saved from an earlier run (window state between launches is `(ui-restoration run :display)`). Checked as a report is (`type-error`).
- A re-parented node takes its entries with it: in every record, an entry at or under the old key path of a moved node gets the new path. Entries of nodes that are removed stay (a resync is not a reset, F4).
- `ui-views` keeps its 0.4.0 plists.
- **Headless view.** `(headless-view-note view key-path state)` reports one entry for the view; `(headless-view-restoration view)` is the record the run last handed to the view's id; `make-headless-view … :id` of a live id is the reload.

**Collections (F11).** `collection` is a node for a window on a list: a subclass of ui `stack` (so a canvas `stack`), role `:list`. The mirror, the ops, a view's tree and the fact base hold the window, not the list.

`(collection rows &key total offset indices on-range gap direction id attrs key enabled visible a11y)`

- ROWS are the rows the program materialised: ordinary nodes. Row i has the index `offset + i` (`:offset` defaults to 0), or `(nth i indices)` when `:indices` is given in place of `:offset`: strictly increasing integers, one per row. That is how a row outside the window stays alive: the program keeps it among the rows with its own index. No marker.
- `:total` is the number of items, or NIL while it is not known (lazy children).
- Props, in order: `:gap` (`:m`), `:direction` (`:vertical`), `:total`, `:offset` (0; NIL with `:indices`), `:indices`, `:on-range`, then the common tail. Readers `collection-total`, `collection-offset`, `collection-indices`.
- Checks at construction, `ui-tree-error` with these reasons: `:total` (not a non-negative integer or NIL), `:offset` (not a non-negative integer), `:indices` (given with `:offset`; not strictly increasing non-negative integers; not as many as rows), `:window` (an index at or beyond a known total), `:handler` (`:on-range` is not handler data).
- **Row keys are item identities.** A row has an explicit key (`:key`, or the component id). A row without one is a `ui-tree-error` with reason `:row-key` and the row as its node, at reconcile, where keys are computed. Keyed rows survive re-windowing through the ordinary keyed diff: a row that stays keeps its handle, its echo and its native state.

```lisp
;; collection 2, rows 0..4 are handles 3..7; the window moves by two
ops: (:set 2 :offset 2)
     (:remove 2 3) (:destroy 3) (:remove 2 4) (:destroy 4)
     (:create 8 button …) (:insert 2 8 3) (:create 9 button …) (:insert 2 9 4)
```

- **Range requests are messages.** `:on-range` is a handler; the event `:range` has the payload `offset count`: the view asks for those rows. `(ui-dispatch run handle :range offset count)` sends the handler with the two appended (`(:range 40 20)`, `(:scrolled "items" 40 20)`); headless `(ui-fire run path :range offset count)`. The program decides what to materialise and may not answer. A `:range` event reports no value: no echo, no target prop, so no stale rule refuses it. Its offline default is `:drop`. `:on-range` is a handler prop like the others (`(:handler H :range)`, `(:handler-set H :range N)`).
- **The address of a row.** The key path through the row's key is the stable address: the same before, while and after the row is materialised. A handle exists only while a row is mounted and is never used again (UD decision 5): an event a view made against a row that left the window is refused `:gone`, also when the row is back under a new handle.
- Standing facts: `(:total H N)` for a collection with a known total; `(:row COLLECTION-H ROW-H INDEX)` for each materialised row. One fact per row of the window.
- **Agent.**
  - `ui-tree`: a collection's state is `:total N` (when known), then `:offset N` or `:indices (…)`. Each row carries `:index N` after `:path` (after `:run-key` when it has one). Nothing is materialised to answer; `ui-find` finds materialised nodes only.
  - `ui-tree-text`: a collection's line gets a rows note after its key path, a row `#INDEX`:

    ```
    list "Items" [w items] rows 40-44 of 100
      button "Item 40" [w items item-40] #40
    ```

    The note is `rows A-B` (ASCII hyphen), runs separated by `, ` for indices (`rows 3, 40-41 of 100`), ` of TOTAL` when the total is known, `no rows` for an empty window. Cut by `:depth`, the offset form counts the children not shown.
  - `(ui-row collection-path index &key run)` → `(values key-path total)`: the key path of the row at INDEX, or NIL when it is not materialised; the total (NIL when not known). Any thread, read access. A path that names no mounted collection is a `ui-error`.
  - The action `:range`, for a collection with `:on-range`: `(ui-act path :range :value (offset count))`. VALUE is a list of two non-negative integers, else a `type-error`. In the fixed action order it comes after `:activate`.
  - `ui-act` and a rooted `ui-tree` on a path that is not mounted, when the deepest mounted node on it is a collection that does not hold all its items (the total is not known, or is not the number of its rows): `ui-not-actionable` with the new reason `:outside-window`, not `:missing`. `(ui-error-collection condition)` is that collection's key path (NIL for every other reason): the agent asks it for a range, then acts. Restarts as before. Like `:missing`, it is not logged.
- Resync and the outbox need nothing new: a window shift is a commit of ordinary ops, a headless view follows it, and a view that was away resyncs to the window as it is.
- **Backends.** A published backend renders a collection as the stack it is and keeps working (`ui-backend-webview` 0.1.0 answers T to `backend-supports-p` for every class). A backend that knows collections places rows by index, shows placeholders for the rest, and reports `:range`.
- **Gallery.** `ui-protocol/gallery` gets `:catalog`: a list of 5000 items, a window of 20, `:on-range`, with its script, checks and agent script (`(:act ("main" "items") :range (40 20))`). `(gallery-names)` keeps the seven names of 0.5.0; `(gallery-names :all t)` adds `:catalog`.
- **Scale.** Measured on SBCL 2.6.11 (Windows), headless, one commit, text rows:

| Tree | Reconciler | one row's prop changes | the window moves by one row |
|------|------------|------------------------|-----------------------------|
| `stack` of all 1000 rows | 0.5.0 | 25 ms | 25 ms |
| `stack` of all 10000 rows | 0.5.0 | 2300 ms | 2300 ms |
| `stack` of all 1000 rows | linear | 1.3 ms | 1.3 ms |
| `stack` of all 10000 rows | linear | 14 ms | 16 ms |
| a window of 20 as a plain `stack` | 0.5.0 | 0.06 to 0.08 ms | 0.08 to 0.11 ms |
| `collection`, 20 of 1000 | linear | 0.06 ms | 0.09 ms |
| `collection`, 20 of 10000 | linear | 0.06 ms | 0.09 ms |

  For a stack that holds every row no child enters or leaves when the view scrolls: the second column is then a commit that changes the props of two rows. The linear reconciler makes the full stack 20 to 160 times cheaper; the window makes the cost independent of the list.

  The table above was measured on the contract's prototype; the figures below are 0.6.0 as built (the published code; SBCL 2.6.11, Windows, headless, keyed text rows, best of rounds):

| Tree | first mount | one row's prop changes |
|------|-------------|------------------------|
| `stack` of all 1000 rows | 5.7 ms | 0.84 ms |
| `stack` of all 10000 rows | 49 ms | 6.9 ms |
| `collection`, 20 of 1000 | 0.66 ms | 0.05 ms |
| `collection`, 20 of 10000 | 0.54 ms | 0.04 ms |

  A one-row scroll of the collection takes 0.07 ms.

**Choose (F12).** `choose` holds alternatives; the run mounts the one its rules choose.

| Function | Does |
|----------|------|
| `(choose alternatives &key key)` | a place in a child list that one of ALTERNATIVES fills. Readers: `choose-alternatives` |
| `(alternative node &key when name)` | NODE (a node, or NIL: show nothing) to mount when WHEN holds. No `:when`: always eligible. NAME is a constant; the default is the alternative's index in its choose (from 0). Readers: `alternative-node`, `alternative-when`, `alternative-name` |

- `:when` is a logic-protocol body: one literal, or a list of literals (atoms, `(not atom)`, built-ins; no aggregates) over the run's facts and the relations its rules derive. A symbol named `?VIEW`, in any package, stands for the view the choice is made for.
- Checks at construction, `ui-tree-error`: reason `:alternative` (an element of a choose that is no alternative; an alternative whose node is a `choose`; two alternatives of one name; a name that is no constant); reason `:when` (not such a body; a variable that only a negation or a built-in binds).
- **The run resolves a choose where the reconciler computes keys.** The chosen node takes the choose's place under the choose's key: its `:key`, or `(choose POSITION)` (the symbol `ui-protocol:choose`) at its position. The chosen node's own key is not used. No eligible alternative: no node. The placement rules apply to the chosen node. So the mirror, the ops, the agent tree and every backend see only the chosen node, and there is no `choose` class in an op. Two alternatives of one class are diffed in place when the choice changes; of two classes, the node is replaced, and a run-keyed node both hold moves and keeps its handle.
- `reconcile` called on a tree with a `choose` signals `ui-tree-error` with reason `:choose`: a choice needs a run's facts.

Facts:

| Fact | Meaning |
|------|---------|
| `(:view-fact VIEW NAME VALUE)` | a fact a view reported about itself (its width, its input kind). One value per view and name |
| `(:fact NAME VALUE)` | a fact of the program's. One value per name |
| `(:view VIEW CLASS)`, `(:link VIEW LINK)` | the run's UD views: kept from the attach, the link at each transition, both gone when the view is given up (with its `:view-fact`s) |
| `(:alternative C I)`, `(:eligible C I)` | assumed while a choose is decided: its alternatives; those whose `:when` holds. C is the choose's key path as `ui-path-string` prints it, I the alternative's index |
| `(:chosen C I)` | what the choose rules derive |

| Function | Does |
|----------|------|
| `(ui-set-view-fact run view name value)` | UI thread. Set the fact → VALUE; NIL retracts it. NAME and VALUE are logic-protocol constants (`type-error`); VIEW is `:display` or a view the run has (`ui-unknown-view`). The same value again does nothing |
| `(ui-view-facts run &optional view)` | UI thread. The `:view-fact` facts, or VIEW's |
| `(set-fact name value)` | a command, `(:fact NAME VALUE)`: the program sets its fact (NIL retracts) |
| `(view-fact name message)` | a subscription, `(:view-fact NAME MESSAGE)`: MESSAGE with the view and the value appended, as the run's own message, each time a view's fact NAME changes (NIL for a retraction) |
| `(ui-run-view-rules run)`, `(ui-choose-rules)`, `(ui-run-choose-rules run)` | the run's view rules; the default choose rules (a fresh list); the run's |
| `(ui-choices &key run)` | one plist per choose of the current tree, in tree order. Any thread, read access |

- **Rules are data on the run.** `make-ui-run`, `run-ui` and `make-headless-ui` take `:view-rules` (default none) and `:choose-rules` (default `(ui-choose-rules)`): logic-protocol rule forms, added to the run's program beside the event rules. So an alternative names a derived relation, and the same rules serve event rules and `ui-query`. Width classes are not built in; a program writes them:

```lisp
:view-rules '((rule (:wide ?v) :- (:view-fact ?v :width ?w) (>= ?w 600)))
(choose (list (alternative wide-layout :when '(:wide ?view) :name :wide)
              (alternative narrow-layout :name :narrow))
        :key "layout")
```

- **Which eligible alternative wins is a rule too.** The default choose rules: the lowest eligible index.

```lisp
(rule (:outranked ?c ?i) :- (:eligible ?c ?i) (:eligible ?c ?j) (< ?j ?i))
(rule (:chosen ?c ?i) :- (:eligible ?c ?i) (not (:outranked ?c ?i)))
```

  A run's own choose rules derive `(:chosen C I)` from `(:alternative C I)`, `(:eligible C I)` and any fact of the base. Of several answers the lowest index is mounted; none: no node.
- **0.6.0 decides once per run, for the view `:display`.** A run has one mirror (UD decision 1), so every view shows the same alternative. `?view` is `:display`; a rule may still read any view's facts. The facts and `ui-choices` carry the view from the start, so the per-view choice (UV) changes no shape.
- **Revalidation.** A change of a fact is not a message: no `ui-update` and no `ui-view`; the run keeps the tree of the last view. After a change outside a batch (`ui-set-view-fact`, a view's attach or link transition) the run decides again the chooses whose `:depends` covers the changed fact. When a choice differs from the mounted one it reconciles the kept tree again and makes a commit: numbered, sent to views, reported by `ui-changes-since`, and attributed to the principal of the view that reported the fact (`(:person "user")` for `:display`). A fact no choose reads, and a fact that leaves every choice as it was, cause no commit. A `set-fact` command is part of its update's batch: the batch's commit decides with the fact, and is the batch's.
- `ui-choices`:

```lisp
(:path ("w" "layout") :view :display :chosen :wide
 :alternatives (:wide :editing :narrow)
 :depends ((:fact :mode) (:view-fact :width))
 :because ((:view-fact :display :width 800)))
```

  `:chosen` is the alternative's name, or NIL. `:depends` is read from the rules, not from a run of them: the base relations the choose rules and the `:when` bodies reach through the run's rules, sorted by `sort-facts`. `(:view-fact NAME)` and `(:fact NAME)` name one fact; `(RELATION)` covers the relation (also `(:view-fact)` and `(:fact)` when a rule has a variable for the name). `:because` is the base facts of logic-protocol's proof of `(:chosen C I)` (`proof-base-facts`), without the run's own `:alternative` facts; NIL when nothing is chosen or the choice rests on no fact.

**The agent log, and two texts (ui-protocol#32).**

1. `ui-act` writes one record per call that passed its own checks (missing, hidden, disabled, handler, outside the window: those write none, as in 0.4.0), by what became of the action. `"ui-act"` at info when it was performed. `"ui-act refused"` at warn, with the same fields and `:reason`, when the access policy or the event rules refused it: `:denied`; `:stale` when `ui-stale-change` was not answered, or was answered with `use-current`; the reason the action ended with after `rebase` (`:invalid`) or `force` (`:denied`). 0.5.0 wrote `"ui-act"` before the event rules judged.
2. The text of `ui-unknown-view` for an id the run gave up on: `ui-protocol: the run "shelf" gave up the view "tab-7": a view id is not used again in a run`. An id the run never saw keeps `… has no view "tab-9"`.
3. `(:handler H :close)` for the only window root, written without `:on-close`, is the contract: closing that window quits the run, so the run handles the event, and the agent tree gives the window `:actions (:close)`. With two windows neither has the fact; the one that is left gets it.

**Conditions.** `ui-tree-error` reasons `:run-key`, `:row-key`, `:total`, `:offset`, `:indices`, `:window`, `:alternative`, `:when`, `:choose`; `ui-duplicate-key` reason `:duplicate-run-key` with the restart `use-plain-keys`; `ui-not-actionable` reason `:outside-window` with the reader `ui-error-collection`. Inside the run a refusal stays data.

### UL contract decisions

Decided by the UL contract where the design left it open, or against it where the source showed a better fit; for the owner's review.

| # | Decision | Instead of / why |
|---|----------|------------------|
| 1 | A run key's name is a logic-protocol constant: a string, a number, a symbol | "Readable data compared with `equal`". The name is an argument of the fact `(:run-key H NAME)`, and logic-protocol has no list constants |
| 2 | `ui-path-string` prints a run key as `@name` | The whole form in a path reads badly, and `@` cannot start a positional key's text. Path strings were never injective (`"7"` and `7`) |
| 3 | Run keys are collected before the diff; two siblings with one run key stay the 0.5.0 `ui-duplicate-key` | One condition per mistake: the sibling check is the older one and its restart (`use-positions`) still applies |
| 4 | A run-keyed node that stays under its parent is a kept child; only a change of parent is a move, and only that is reported (`:moved`, `:closed`) | The op lists of 0.5.0 trees with such keys under one parent do not change, and UR decided that sibling moves are not reported |
| 5 | The linear reconciler normalises the new tree first (keys, checks, filter, in the 0.5.0 order), then diffs with tables | The conditions and restarts fire in the same order, which the sealed tests see |
| 6 | A restoration state is a plist, replaced whole per key path; an entry with no state removes | A view reports what it holds for a node; merging keys would keep what the view dropped |
| 7 | `backend-view-restoration` is called only with a record that is not empty | A backend for 0.5.0 never sees a call it does not expect; "nothing to restore" needs no message |
| 8 | `:display` is not reserved: a UD view attached under the id `:display` is the same designator | Reserving it would refuse an id 0.5.0 accepts |
| 9 | The reason `:window` for an index at or beyond the total; the row key check is at reconcile | One reason per check, as the tree checks have; a row's effective key exists only where keys are computed |
| 10 | The agent text uses an ASCII hyphen: `rows 40-59 of 5000` | The design's example has an en dash; tool output and tests stay ASCII |
| 11 | `ui-row` signals `ui-error` for a path that is no mounted collection | NIL already means "a row that is not materialised" |
| 12 | `ui-act :range` takes the two numbers as `:value (offset count)` and passes them as the event's payload | `ui-act` has one `:value`; the event keeps the payload a view sends |
| 13 | `(gallery-names)` keeps the seven names; `(gallery-names :all t)` adds `:catalog` | The sealed `gallery-names-listed` pins the list, and the published `ui-backend-webview` 0.1.0 probes iterate it: a new name would fail a published backend |
| 14 | A choose's chosen node is mounted under the choose's key; alternatives of one class are diffed in place | "Takes the choose's place under the choose's key". The key and class rule of the reconciler decides between a diff and a replace, as everywhere |
| 15 | `?VIEW` is matched by name, in any package, and bound by substitution | Rules are data written in the program's package; logic-protocol variables are symbols |
| 16 | `reconcile` on a tree with a `choose` is a `ui-tree-error` | The first alternative without `:when` would mount something a run might never show |
| 17 | Choose rules are added to the run's base and see every fact; the choose's identity in them is its path string | A program's priorities read facts (a view's class, a mode). A path string is a constant; a key path is a list |
| 18 | Chooses are decided when the tree is reconciled; the base keeps no fact about a choice; `ui-choices` is the read | A choice is a function of the facts. A stored `(:chosen …)` would have to be kept in step with them |
| 19 | `:depends` names base relations, with the fact's name for `:view-fact` and `:fact` | Revalidation by name: a change of `:height` does not ask a choose that reads `:width` |
| 20 | A `set-fact` from an update belongs to its batch; a view's fact outside a batch makes its own commit | One commit per batch (UR decision 7). The design's "attributed to the program" holds when the batch is the program's |
| 21 | A view that is given up loses its `:view-fact`s; the commit a link transition causes is the view's principal's | A width of a view that is gone is no fact |
| 22 | A `view-fact` subscription delivers `(message… VIEW VALUE)` | As `view-event` appends what happened. The program that wants the fact in its model subscribes; one that only chooses does not |
| 23 | NIL is no fact value: it retracts | logic-protocol has no NIL constant |
| 24 | ui-protocol#32: one log record per call, by the final outcome; `use-current` logs a refusal with `:reason :stale` | Nothing was done. A record written before the judgement cannot be right for an action that is judged |
| 25 | ui-protocol#32: `(:handler H :close)` for the only window root is the contract | UA gives that window `:actions (:close)` and `ui-dispatch` quits there; the fact says who handles the event |
| 26 | **Deferred.** A static check of the alternatives through the Datalog-to-SAT bridge ("this alternative can never be shown", "these two overlap"): [ui-protocol#36](https://github.com/egao1980/ui-protocol/issues/36); a node that moves into its own descendant; a restoration record per principal | None changes what is here |

**Which parts wait for UV** (and UW):
- the per-view choice of `choose`: two views of one run showing different alternatives needs a mirror per view class. Until then `?view` is `:display`;
- a window per view: each view its own range of one collection, and range requests answered per view. In 0.6.0 a collection has one window and a `:range` from any view asks the program to move it;
- an echo per view for rows;
- **UW**: a restoration record over the wire (a frame for `backend-view-restoration`, a report in the outbox), and fact reports as outbox events, coalesced (the last width wins).

Filed as [cl-stack#1132](https://github.com/egao1980/cl-stack/issues/1132).

What the next slices get from UL:
- **UV**: the view argument is already in `(:view-fact VIEW …)`, `?view`, `ui-choices` and the restoration designators. A mirror per view class makes a move, a window and a choice per view without a change of shape.
- **UN**: `listbox`, `tree` (a collection per parent; lazy children are an unknown total) and `combobox` options are built on `collection` and its data protocol: total, indices, `:on-range`, row keys, `ui-row`, `:outside-window`. UN adds the one selection model on top.
- **UW**: the `:range` event with its `:drop` default; restoration records as plain data; `ui-set-view-fact` as what a width report calls.
- **UY**: a `constrained` container can name run-keyed nodes across parents; `choose` is the breakpoint mechanism its layouts switch by.
- **Backends**: one that wants real virtual scrolling implements the `collection` class and reports `:range`; one that does nothing keeps working and shows the materialised rows as a stack. `backend-view-restoration` is where a native backend restores scroll and caret.
- **UM**: the op order of a move, "a mover is taken out once", and "a fact change commits only when a choice changed" are what the model checks next.

**Open after the review.**
- [ui-protocol#35](https://github.com/egao1980/ui-protocol/issues/35): a reorder of many kept siblings is still quadratic in the headless backend; the act log when the perform step signals; contract lines no test covers.
- [logic-protocol#33](https://github.com/egao1980/logic-protocol/issues/33): a proof for a conjunctive goal; exported rule dependencies.

### Tests (slice UL, headless)

| Suite | Checks |
|-------|--------|
| `run-key-test` | the key form and its text; golden ops of a move to a later, an earlier, a new and out of a removed parent; another class; duplicates and `use-plain-keys`; in a run: the handle, the facts, a queued event, `ui-run-key-path`, the agent tree, `:closed` and `:moved` |
| `reconcile-scale-test` | the ratio between 200 and 1600 siblings for a commit, a `reconcile` and a window shift; the ops and the duplicate key of long sibling lists (these two hold on 0.5.0) |
| `restoration-test` | reports, order, removal, `:replace`, the checks; no message and no commit; records that outlive a view; the hand-off and its command; `:restoration`; what the backend is handed, and when; entries of a moved node |
| `collection-test` | props and checks; row keys; golden ops of a window shift; `:range`; the facts; `:gone` for a row that left; a headless view and a resync; the agent tree and its text; `ui-row`; the `:range` action; `:outside-window`; the `:catalog` gallery program |
| `choose-test` | the forms and their checks; the first eligible alternative; a view fact that changes the choice, and facts that do not; `set-fact`; a run key across alternatives; `:gone`; a headless view; no eligible alternative; tree order; `:depends`; view rules and choose rules; facts of UD views; the subscription |
| `act-log-test` | ui-protocol#32: one record per `ui-act` for an unanswered `ui-stale-change`, `use-current`, `rebase` refused and accepted, `force` denied and permitted, a performed action; the text of `ui-unknown-view`; `(:handler H :close)` |
| `ul-review-test` | added after the review: the headless first mount and a following view are linear in the siblings; child order after inserts and removes; a restoration entry of a mover inside a mover; revalidation decides only the chooses that read the fact; the a11y lint walks every alternative |

### UN contract

**Contract (slice UN, 2026-12-24; written before the code, sealed when the solve starts; built and published as 0.8.0 on 2026-12-25, see [As built](#un-as-built-080)).** This subsection and the two after it are the UN contract ([cl-stack#1130](https://github.com/egao1980/cl-stack/issues/1130)): the wider vocabulary and node state, O1 to O10 and O16 of [From the open-source library check](#from-the-open-source-library-check). It has two halves: **canvas-protocol 0.9.0** (the components as canvas components: [canvas.md](canvas.md#canvas-protocol-090--the-wider-vocabulary-slice-un-cl-stack1130)) and **ui-protocol 0.8.0** (this text), which lands on 0.7.0 (UV). It is built on the [UL contract](#ul-contract) (`collection`, `ui-row`, `:range`, `:outside-window`, run keys, restoration records), the [UR contract](#ur-contract) (the fact base, stale rules) and the [UA](#agent-access) sections. What it decided is in [UN contract decisions](#un-contract-decisions), with what it assumes of UV and what the backends and UY get.

Everything is an addition. A tree that uses none of the new classes and none of the new arguments gives the props, the ops, the plists and the facts of 0.7.0.

**The extension tail.** A prop added by UN to a class that exists in 0.6.0, and every prop UN adds to all nodes, is an *extension prop*: it is in `node-props` only when it is not its default, after the common tail (`:enabled :visible :a11y`), in the fixed order of the table below. The reconciler reads an absent prop as its default: a prop that appears is a `:set` with its value, one that goes is a `:set` with the default. So the prop lists of 0.6.0 trees, and the sealed golden ops, do not change. Props of the new classes that are part of the class from the start are ordinary props in a fixed order.

| Extension prop | On | Default | Meaning |
|----------------|----|---------|---------|
| `:read-only` | inputs | NIL | O7: shown, focusable, not editable by a person; the program updates it (rule 6) |
| `:description` | inputs | NIL | O7: a string of help text |
| `:dismiss` | `dialog`, `popover` | `:request`, `:any` | O5, below |
| `:kind` | `menu-item` | `:normal` | O4: `:check` or `:radio` |
| `:selection-mode`, `:selected` | `table` | `:none`, NIL | O8, below |
| `:initial-…` | the node of the reported prop | none | O10, below |
| `:tooltip` | every node | NIL | O4: a string. It is also the last fallback of `node-name` |
| `:context-menu` | every node | NIL | O4: the key of a `menu` that is a child of the node's window |
| `:busy` | every node | NIL | O9: the node waits for the program. How it looks is the view's |
| `:drag` | every node | NIL | O16: the payload the node offers (handler data, not NIL) |
| `:on-drop` | every node but `window` | NIL | O16: a handler. `window` keeps its 0.1.0 `:on-drop` (pathnames from the platform) |

Checks, `ui-tree-error` with these reasons: `:tooltip` (not a string), `:context-menu` (not a key), `:drag` and `:handler` (not handler data), `:dismiss`, `:kind`, `:selection-mode`, `:selected` (not a list), `:initial` (below).

**New nodes (O1, O2).** Each is the ui subclass of the canvas 0.9.0 class of its name: the canvas constructor's arguments, without the htmx ones, plus the handlers below and the common tail.

| Node | Props, in order | Handler (payload) | Role | Agent state | Actions |
|------|-----------------|-------------------|------|-------------|---------|
| `heading` | text, level | — | `:heading` | `:level` | — |
| `separator` | orientation | — | `:separator` | — | — |
| `progress` | value, max, label | — | `:progressbar` | `:value` (absent: indeterminate), `:max` | — |
| `image` | source, alt, width, height | — | `:image` | — (the name is the alt text) | — |
| `icon` | name, label | — | `:image` | — | — |
| `link` | label, href | `:on-click` | `:link` | `:href` | `:click` |
| `item-list` | ordered; children | — | `:list` | — | — |
| `toolbar` | label, orientation; children | — | `:toolbar` | — | — |
| `status-bar` | children | — | `:status` | — | — |
| `scroll` | direction, label; children | — | `:group` | — | — |
| `split` | direction, position; children | `:on-change` (position) | `:group` | `:position` | `:change` |
| `slider` | the input props, min, max, step | `:on-change` (a number) | `:slider` | `:value :min :max :step` | `:change` |
| `switch` | the input props, checked | `:on-change` (boolean) | `:switch` | `:checked` | `:change` |
| `radio-group` | name, options, legend, value, required, error | `:on-change` (value string) | `:radiogroup` | `:value :options` | `:change` |

- `(link label &key href on-click …)`: HREF is a string the view opens (the canvas rules for a target string), or NIL. With `:on-click` the message is sent as well. `image` takes an asset name or a URL string, never a `canvas-link`.
- An `icon` with no label is hidden from agents and screen readers, as `:a11y (:hidden t)` is; `a11y-violations` reports an `image` with no alt and no `:a11y :label` as `:unnamed-image`.
- A `split`'s position is an integer 1 to 99, the first pane's share. `scroll` has no prop for its offset: that is view state (below).
- `checkbox` takes `:checked :mixed` (O7); its `:change` payload stays a boolean. Agent state `:checked :mixed`; the text flag is `mixed`.
- Every input takes `:error` as a string too (O7's message without a coercion). **A node is invalid when it has an error**; there is no separate `:invalid` prop. Agent state `:error` (the text), `:read-only t`, `:description`; flags `invalid` (as before), `read-only`.

**Anchored (O4, O5).**

- `(popover children &key anchor (dismiss :any) on-close key …)`: a `ui-container`, not modal, shown while it is in the tree. ANCHOR is the key of a sibling, or NIL: its parent. Placement is the backend's; an anchor that names no sibling falls back to the parent and is no error. Role `:dialog`; state `:anchor`, and `:modal` is absent.
- `:dismiss`: `:none` (no gesture of the user closes it; the action `:close` is not offered), `:request` (Escape and a close control send `:on-close`), `:any` (a click outside too). The program removes the node, as for `dialog` in 0.1.0: every dismissal is a request. Focus trapping and focus return are the backend's.
- `:context-menu KEY`: the view shows the `menu` child of the node's window whose key is KEY, at the node. One menu serves many nodes. `menu` takes `:on-open` (payload: the key path of the node it was opened on), so the program knows the target before an item is clicked. No such menu: nothing is shown; `a11y-violations` reports kind `:context-menu`. A menu that is a direct child of a `window` is out of flow, as `menu-bar` is.
- `menu-item … :kind :radio` (or `:check`): radio items between two separators are one group; `:checked` marks the chosen one. Role `:menuitemradio`, `:menuitemcheckbox`; an item of kind `:normal` keeps `:menuitem`, checked or not.

**Collections with rows (O3).** `listbox`, `tree`, `tree-item` and `combobox` are subclasses of ui `collection`: their rows, `:total`, `:offset`, `:indices`, `:on-range`, the row-key rule, the facts `(:total H N)` and `(:row C R I)`, `ui-row`, the `:range` action and `:outside-window` are UL's, unchanged. They are not subclasses of the canvas classes of the same names, which hold every option.

| Constructor | Does |
|-------------|------|
| `(option label &key description key enabled visible a11y)` | a row of a `listbox` or a `combobox`: a leaf. Role `:option` |
| `(listbox rows &key label total offset indices on-range selection-mode selected initial-selected on-select on-activate …)` | rows are `option`s (else `ui-tree-error`, reason `:row`). `:on-activate` delivers the row's key. Role `:listbox`. Default mode `:single` |
| `(tree items &key label total offset indices on-range selection-mode selected initial-selected on-select on-activate …)` | the roots: `tree-item`s. `:on-activate` delivers the item's key path from the tree. Role `:tree`. Default mode `:single` |
| `(tree-item label children &key total offset indices on-range expanded initial-expanded on-toggle key …)` | a collection of its child items. `:total` defaults to the number of children given, so an item with none is a leaf; `:total nil` says the number is not known: lazy children. `:on-toggle` (expanded-p). Role `:treeitem`; state `:expanded` (only when it can have children), `:level` (from 1, computed) |
| `(combobox name rows &key label value initial-value text placeholder free total offset indices on-range on-change on-search required read-only description error …)` | a text field with a list of `option` rows. VALUE is the key of the chosen option, or with `:free` any string. `:on-change` (the option's key, or the text), `:on-search` (the text typed: the program filters and re-windows; its offline default is `:drop`). Role `:combobox`; state `:value :text` |

- The program decides what is mounted: an item that is not expanded may still have rows. A view hides them. A view that expands a lazy item sends `:toggle t`, then `:range 0 N` when the item has `:on-range` and no rows.
- Props of `listbox` and `tree`: collection's, then `:label :selection-mode :selected :on-select :on-activate`, then the tail. Of `tree-item`: `:label`, collection's, `:expanded :on-toggle`. Of `combobox`: the input props, collection's, `:text :free :on-search`.
- Agent text: collection's row notes hold. A selected row has the flag `selected`, an item `expanded` or `collapsed`.

**The selection model (O8).** One model for `listbox`, `tree` and `table`; `tabs` is its `:single` case in the spelling it has had since 0.1.0 (`:active`, `:on-select` with the tab's key) and does not change.

- `:selection-mode` is `:none`, `:single` or `:multiple`. `:selected` is a list of *selection keys*, a reported prop (echo-suppressed): for a `listbox` the rows' keys; for a `tree` the items' key paths from the tree (lists); for a `table` row indices, as `:on-activate` has. A selection names identities, not mounted rows: a key need not be materialised.
- `:on-select` delivers the whole new list, as one argument: `(:picked ("b" "d"))`. The order is the view's (the order of selecting). `:on-activate` stays apart. Focus is not selection.
- Standing facts: `(:selection-mode H MODE)` for each mounted node that has the model. Assumed while a `:select` event is judged: `(:selects ID N)` (how many keys) and `(:selects-key ID KEY)` for each key that is a logic-protocol constant.
- **Which selection is accepted is a rule set**: `(ui-selection-rules)`, a fresh list, part of what `(ui-event-rules)` returns:

```lisp
(rule (:refused ?e 45 :selection) :- (:event ?e ?v ?h :select ?c) (:selection-mode ?h :none))
(rule (:refused ?e 45 :selection) :- (:event ?e ?v ?h :select ?c) (:selection-mode ?h :single)
                                     (:selects ?e ?n) (> ?n 1))
```

  A program adds its own (`(rule (:refused ?e 45 :selection) :- (:selects-key ?e "locked"))`). They judge every way a selection arrives: a view's event is refused with reason `:selection`; `ui-act … :select` signals `ui-not-actionable` with reason `:selection` (with or without `:commit`); a backend's own `ui-dispatch` is dropped, as its other undeliverable events are. `tabs` has no such fact, so its `:select` is untouched.
- Agent: `(ui-act path :select :value (key …))` on a node with the model; state `:selection-mode` and `:selected`; a materialised row that is selected carries `:selected t`.

**Node state (O7, O9, O10).** A value on a node is one of three things.

1. **The model's** (a controlled prop): the tree gives it, an event reports a change, the echo keeps typing alive. UN's reported props: `:value` (slider, radio-group, combobox), `:checked` (switch), `:position` (split), `:selected`, `:expanded`, and 0.6.0's. They are target props, so UR's stale rules apply to them as to any value: `:if-unchanged` refuses a selection made against a list someone else changed.
2. **The view's, started by the program** (O10, a *view-owned* prop). For each reported prop P of a class the constructor takes `:initial-P` (`:initial-value`, `:initial-checked`, `:initial-open`, `:initial-active`, `:initial-position`, `:initial-selected`, `:initial-expanded`). Given, P is view-owned on that node: the tree carries only the extension prop `:initial-P`, and P keeps its default in the props. Giving both P and `:initial-P` is a `ui-tree-error` with reason `:initial`.
   - A view shows the initial value when it first shows the node and owns the value from then on. A later `:set` of `:initial-P` changes nothing a view already shows.
   - The value lives in the view's **restoration record** (UL), under the node's key path, with the prop as the key: `(("w" "side") :open t)`. The run writes that key itself, keeping the entry's other keys, when the display's event (`ui-dispatch`, `ui-act`) or a view's event (`ui-deliver`) reports P; a view may also report it (`ui-report-restoration`).
   - An event on a view-owned prop records no echo and has no target prop: no stale rule refuses it by value. With a handler the message is delivered as usual; without one nothing is sent (O10), and the state still changes.
   - `(ui-node-state key-path &key run (view :display))` → a plist of the node's view-owned props with VIEW's values (the record's, else the initial). Any thread, read access; NIL for a node with none; `ui-not-actionable` reasons as a rooted `ui-tree`.
   - `(node-owned-props node)` → the view-owned props of a node, in prop order. Standing fact `(:owned H PROP)`.
   - Agent: the state key shows the display's value, and the node carries `:owned (PROP …)` after its state; text flag `view-owned`. The action of a view-owned prop is offered without a handler: `ui-act` then goes through `backend-perform` (the native state follows), writes the display's record and returns `(:ops 0 :changed nil :closed nil)`.
3. **The view's alone**: a scroll offset, a caret, a focus, a column width. Never a prop; only in restoration records, as in UL. Names in use: `:scroll` (x y), `:scroll-index`, `:caret`, and the props of 2.

Status (O7, O9) is the model's, as plain props: `:required`, `:read-only`, `:error`, `:description`, `:busy`. A program computes them with the logic family. Standing fact `(:busy H)`. Agent state `:busy t`; flag `busy`. A busy node keeps its actions: whether to refuse them is a rule a program writes (`(rule (:refused ?e 30 :busy) :- (:event ?e ?v ?h ?n ?c) (:busy ?h))`). UR.2's `:conflict` is not here.

**Across a re-parent and a restoration.** A node moved by run key keeps its handle, so its facts (`:owned`, `:busy`, `:selection-mode`) and its native state stay; UL moves its record entries to the new path, so `ui-node-state` answers under the new path with the same values. A view that attaches with a record (a reload, `:restoration` between launches, `ui-hand-off`) is handed it by `backend-view-restoration` and shows the record's value where it has one, the initial elsewhere. A node that is removed and built again under the same path gets the record's value again: a record outlives nodes (UL, F4).

**Drag and drop (O16).** A node with `:drag PAYLOAD` can be dragged; a node with `:on-drop` takes drops. The event `:drop` has the payload `payload position key`: POSITION is `:before`, `:after` or `:on`; KEY is the key of the drop node's child the position refers to, NIL for a drop on the node itself. `(ui-dispatch run handle :drop payload position key)`; a view's event may carry `:source HANDLE`, and a backend names its own in `*ui-drop-source*` ([0.23.0](#drops-the-source-and-a-dropped-text-0230)).

- Standing fact `(:drag H)`. Assumed for a drop whose source is known: `(:drop ID SOURCE-H POSITION)`. The default rule refuses a drop of a node on itself with reason `:drop`, rank 45; a program adds its own (what may be dropped where).
- Agent: the action `:drop`, `(ui-act target :drop :value (source-path position &optional key))`. The run reads the payload from the source's `:drag`. A source that is not mounted or has no `:drag`: `ui-not-actionable` with reason `:not-draggable`.
- Its offline default is `:queue`. The keyboard path is declared commands (UC).

**Pickers (O6)** are no nodes: time, date range, colour, rating, tags and one-time codes are chosen from an argument's schema by `ui-protocol/forms` (UF), which is not built yet. UN adds nothing for them.

**Agent access, in one place.**

- Roles added: `:heading :separator :progressbar :link :toolbar :slider :switch :radiogroup :listbox :option :tree :treeitem :menuitemradio :menuitemcheckbox`. `:list` also for `item-list`, `:status` for `status-bar`, `:image` for `image` and `icon`, `:dialog` for `popover`, `:combobox` for `combobox`.
- The fixed action order: `:click :change :toggle :select :sort :page :activate :range :search :drop :menu :submit :choose :cancel :dismiss :close :focus`. `:search` (a string) on a `combobox` with `:on-search`; `:menu` on a node whose `:context-menu` names a mounted menu: it sends the menu's `:on-open` with the node's path when there is one, and returns; the agent then clicks the menu's items by key path.
- `ui-find` needs nothing new: it finds by role, name and class among mounted nodes. For a row that is not mounted an agent asks `ui-row`, gets `:outside-window`, and sends `:range`, as in UL; a selection does not need the row.
- Refusal reasons added to `ui-not-actionable`: `:selection`, `:not-draggable`. Event refusal reasons added: `:selection`, `:drop`.
- `ui-tree-text` flags added: `mixed`, `read-only`, `busy`, `selected`, `expanded`, `collapsed`, `view-owned`.

**The headless backend** supports every new class (`backend-supports-p`). Its native tree holds what a view holds: `ui-fire` and `backend-perform` set the native value of the reported prop (`:value`, `:checked`, `:position`, `:selected`, `:expanded`, a combobox's `:text` for `:search`), also for a view-owned prop, and `ui-snapshot` shows it. A headless view does the same in its own tree and reports view-owned values into its own record. Nothing is drawn, so `:tooltip`, `:busy`, anchors and dismissal are props it records and no more.

**Gallery.** `ui-protocol/gallery` gets `:vocabulary` (the leaves, the containers, a popover, a context menu, the field states) and `:selection` (a listbox, a lazy tree and a combobox on one model, with a drag from the list to the tree), each with its script, checks and agent script. `(gallery-names)` keeps its seven names and `(gallery-names :all t)` its eight (the sealed UL test `gallery-catalog` pins that list exactly). The two programs are reached by name; listing them is left to the owner.

**Conditions.** `ui-tree-error` reasons `:tooltip :context-menu :drag :dismiss :kind :selection-mode :selected :initial :row`; `ui-not-actionable` reasons `:selection` and `:not-draggable`. Inside the run a refusal stays data.

### UN contract decisions

Decided by the UN contract where the proposals left it open, or against them where the source showed a better fit; for the owner's review.

| # | Decision | Instead of / why |
|---|----------|------------------|
| 1 | Extension props are in `node-props` only when they are not the default, after the common tail | "Added to the common slots" would change the prop list of every node, and so every sealed golden op since U0 (UA decision 5 met the same wall) |
| 2 | The canvas `list` is `item-list` | `list` is `cl:list`; canvas-protocol uses CL |
| 3 | ui `listbox`, `tree` and `combobox` are subclasses of `collection`, not of the canvas classes of their names | O3 asks for windowed collections; UL's data protocol, `ui-row` and `:outside-window` then hold unchanged. The canvas classes hold every option, which a page needs. "Canvas components first" holds for the fourteen others |
| 4 | A `tree` is a collection of `tree-item`s, each a collection of its children; a `tree-item`'s `:total` defaults to the children given | "A collection per parent; lazy children are an unknown total" (UL). The default makes `(tree-item "a.txt" nil)` a leaf and keeps NIL for "not known" |
| 5 | Selection keys: row keys in a listbox, key paths from the tree in a tree, row indices in a table | "A list of keys". Sibling keys are not unique across a tree; a table's rows have no keys, and `:on-activate` already names a row by index |
| 6 | `tabs` keeps `:active` and its `:on-select` payload | Sealed since U0; it is the `:single` case of the model in an older spelling |
| 7 | The accepted selections are rules in `(ui-event-rules)`, judged for views, agents and the display alike, at rank 45 | Rules as data (decision 26). After `:no-handler` (40): a structural reason is the better answer when both hold |
| 8 | `:on-select` delivers the list as one argument | A payload spread over arguments cannot say "none selected" apart from "no payload" |
| 9 | There is no `:invalid` prop: a node with an error is invalid; `:error` takes a string | One source of truth; O7's "`:invalid` with an `:error` string" is then one argument. UA's `invalid` flag already meant "has an error" |
| 10 | A view-owned prop is declared by `:initial-P`; its value is a key of the node's entry in the view's restoration record, written by the run when an event reports it | O10 puts it "in its restoration record"; UL built the record, the hand-off and the re-pathing. No second store |
| 11 | The run keeps an entry's other keys when it writes one | UL replaces an entry whole per report (UL decision 6). The run's write is a read and a report of the merged entry, so UL's rule stands for views |
| 12 | An event on a view-owned prop has no target prop and no echo | The view is the source of truth; there is no model value to be stale against |
| 13 | The action of a view-owned prop is offered to agents without a handler | A person can open a view-owned panel that has no handler; an agent must be able to as well. UA's "an event with a NIL handler is absent" stays for controlled props |
| 14 | `:context-menu` is the key of a `menu` child of the window, with `:on-open` on the menu | A menu as a prop value would not be mounted, so its items would have no handlers; one menu for many rows is what lists need. A menu-item's `:on-click` keeps its sealed empty payload |
| 15 | `:dismiss` chooses the gestures; every dismissal is still `:on-close`, and the program removes the node | "Shown while in the tree" (U0). A view that closed a node on its own would disagree with the mirror |
| 16 | `popover`'s anchor is a sibling's key or the parent | Data, checkable where keys are computed, and it moves with its parent |
| 17 | `:on-drop` on `window` stays the platform's file drop | Published; an in-app drop lands on a node inside the window |
| 18 | `:busy` refuses nothing by default | O9: "it is waiting for the program. How it looks is the view's". The refusal is one rule for a program that wants it |
| 19 | Pickers (O6) are UF's; UN adds no node and no prop for them | `ui-protocol/forms` is not built |
| 20 | The new gallery programs are reached by name and listed by neither `(gallery-names)` nor `(gallery-names :all t)` | UL decision 13: published backend probes iterate `(gallery-names)`; the sealed UL test `gallery-catalog` pins `(gallery-names :all t)` to eight names, and what a sealed test expects is the owner's to change |
| 21 | **Deferred.** O23's full state vocabulary (position in set, set size, current) and AccessKit's actions (UA.x); a selection per view and an expansion per view inside one mirror (with UL.2, [cl-stack#1132](https://github.com/egao1980/cl-stack/issues/1132)); a typeahead rule for listbox and tree (view-side, UW's rate rules); drag between runs and from outside the app (O15, UW); a static check of selection rules through the Datalog-to-SAT bridge | None changes what is here |

**What UN assumes of UV (0.7.0), and does not.**

- One handle sequence per run and facts for every mirror (UV): UN's facts (`:selection-mode`, `:owned`, `:busy`, `:drag`) are given for the nodes of every mirror, as `(:mounted H)` is.
- The agent functions stay on the run's mirror (UV decision 28): so do `ui-node-state`'s default view and every `ui-act` of UN.
- Restoration records stay per view id with full key paths (UV): a view-owned value of a class mirror's node is in that view's record like any other.
- A reported value goes through UV's audience rules: `:selected`, `:expanded`, `:position` and `:checked` are reported props like `:value`, so `:per-view` echo owes them to the other views with no rule of UN's. A view-owned value is owed to nobody.
- UV's refusal ranks (10 `:gone`, 15 `:denied`) come before UN's 45; `:view-access` judges a `:select` and a `:drop` as it does a `:change`.
- UN adds no key to `ui-attach-view` and no option to the run, and takes none of UV's names. It does not use transports, subtree views, the `:end` frame or `ui-request-view`.
- UN's tests are written against 0.6.0 and moved onto 0.7.0 when it is published; a test that has to change for a seam of UV is changed in its own commit and disclosed.

**What the backends get** (each filed on its repository). No published backend breaks: canvas-protocol 0.9.0 and ui-protocol 0.8.0 are additions, and an extension prop reaches a backend only from a program that uses it.

- **ui-backend-webview** ([#7](https://github.com/egao1980/ui-backend-webview/issues/7), built in 0.6.0: all of it, with keys as in the ARIA patterns) answers true for every class, so the fourteen canvas-first nodes show as canvas HTML at once. To add: their events in the page script (`range`, the switch, radios, the split divider, links), the extension props (`title`, `aria-busy`, `aria-readonly`, the description), `popover` and the context menu, HTML drag and drop, the collection-based nodes as real lists (until then they are the stacks they inherit from), and view-owned values through `backend-view-restoration`.
- **ui-backend-iup** answers false for an unknown class, so each new node is `ui-unsupported-node` with `use-placeholder` until mapped. Natural mappings: `slider` `IupVal`, `progress` `IupProgressBar`, `switch` `IupToggle`, `radio-group` `IupRadio`, `link` `IupLink`, `image` and `icon` a `label` with `IMAGE`, `separator` a separator label, `scroll` `IupScrollBox`, `split` `IupSplit`, `listbox` `IupList`, `tree` `IupTree`, `combobox` `IupList` with `EDITBOX`, `:tooltip` `TIP`. It may keep `popover` unsupported. Built in 0.7.0, `popover` too: [Carets, constraints and the wider vocabulary in IUP](#carets-constraints-and-the-wider-vocabulary-in-iup).
- **ui-backend-tui**: text forms for all but `image` and `icon`, which it may declare unsupported (the placeholder shows the alt text); a `split` is two cell ranges; drag and drop cannot be delivered by a terminal and stays an agent action. Built in 0.5.0, `image` and `icon` too: [The wider vocabulary in a terminal](#the-wider-vocabulary-in-a-terminal).
- Any backend: an unknown extension prop in `backend-set` is ignored, not an error. Support for the anchored and dragging props is stated in `backend-capabilities`: `:tooltip`, `:context-menu`, `:popover`, `:drag-and-drop`.

**What UY (layout constraints, [cl-stack#1134](https://github.com/egao1980/cl-stack/issues/1134)) may assume.**

- The extension tail: `constrained`'s props and any per-child layout prop are added the same way, without touching a sealed prop list.
- `scroll` and `split` exist. A `split`'s `:position` is one number, controlled or view-owned: a constraint may name it, and a drag of the divider is a `:change` (or a record write) that a solver session takes as a suggested value.
- Content sizes are view facts (`ui-set-view-fact`, UL); `ui-node-state` and the restoration record are where solved or dragged sizes a view keeps are read.
- `toolbar`, `status-bar`, `heading` and `separator` are ordinary children with natural sizes; nothing in UN lays anything out.

### Tests (slice UN, headless)

| Suite | Checks |
|-------|--------|
| `vocabulary-test` | each new class: the constructor and its checks, props in order, role, name, state, actions, `ui-fire` and the message; `checkbox :mixed`; `:error` as a string, `:read-only`, `:description`; a 0.6.0 tree's props and ops unchanged |
| `extension-prop-test` | the tail: absent at the default, the order, `:set` when a prop appears and when it goes; `:tooltip`, `:busy` and its fact, the checks |
| `anchored-test` | `popover` and its anchor; `:dismiss` on dialog and popover and the `:close` action; `:context-menu`, `:on-open`, the `:menu` action, the lint; radio and check menu items |
| `selection-test` | the model on listbox, tree and table; the facts; the default rules for views, agents and the display; a program's rule; echo; a key that is not materialised; `tabs` untouched; `:if-unchanged` on a selection |
| `tree-node-test` | `tree` and `tree-item` as collections: leaf, branch, lazy; golden ops of an expansion; `:toggle` then `:range`; `:level`; `ui-row` and `:outside-window` through an item; the agent text |
| `combobox-test` | the props; `:change` with an option's key and with free text; `:search` and re-windowing; the offline default |
| `node-state-test` | `:initial-P` and the `:initial` check; no echo and no target; the record written by the display, an agent and a view; `ui-node-state`; `(:owned H P)`; a re-parent by run key; a reload, `:restoration` and a hand-off; a node removed and built again; the agent tree and the action without a handler |
| `drag-drop-test` | `:drag`, `:on-drop`, the event's payload; the `:drop` action; `:not-draggable`; the default rule and a program's rule; the offline default |
| `un-gallery-test` | `:vocabulary` and `:selection`: their scripts, checks and agent scripts; `gallery-names` |

### UN as built (0.8.0)

Published as `ui-protocol` 0.8.0 on 2026-12-25 ([ui-protocol#42](https://github.com/egao1980/ui-protocol/pull/42)) over `canvas-protocol` 0.9.0 ([canvas-protocol#37](https://github.com/egao1980/canvas-protocol/pull/37), [canvas.md](canvas.md#canvas-protocol-090--the-wider-vocabulary-slice-un-cl-stack1130)); 534 tests (441 before). No UN contract test and no sealed test changed between the contract and the release. Shipped: the twenty node constructors, the extension tail, the selection model and `ui-selection-rules`, view-owned props with `ui-node-state` and `node-owned-props`, drag and drop, the agent roles, state, actions and flags, the lints, the headless support and the two gallery programs. The eight programs of `(gallery-names :all t)` give the same ops, agent tree, tree text, facts and snapshot on 0.8.0 as on 0.7.0, byte for byte. Where the code differs from the contract, adds to it, or the contract was silent:

- **One export beyond the contract.** `(ui-reported-props class)` → a fresh list of rows `(event prop initial-key)` for a class name, most specific first. The headless backend and a headless view keep class names and props, not nodes, and must know which prop an event reports and which `:initial-P` starts it; without the export they would copy the protocol's table or read an internal. 318 exports became 342: the contract's 23 and this one; none is gone.
- **Gallery.** `:vocabulary` and `:selection` are reached by name (`(gallery-program :vocabulary)`) and are in neither `(gallery-names)` nor `(gallery-names :all t)`: the sealed UL test `gallery-catalog` pins the eight names. A backend probe that should run them names them.
- **A table that uses nothing of the selection model states no `(:selection-mode …)` fact**, so a 0.7.0 table keeps its facts. The fact is stated for a node whose props have the `:selection-mode` cell: always for a `listbox` and a `tree`, for a `table` only with a mode other than `:none`. The contract's "for each mounted node that has the model" does not hold for a table at the default mode.
- **`ui-node-state` with no record entry** answers the `:initial-P` the tree gives now. A later `:set` of `:initial-P` therefore shows there until the view reports a value; after that the record wins. The headless native value keeps the first initial until an event.
- **Tree selections.** A tree's selection keys are key paths (lists), which are not logic-protocol constants: a `:select` on a tree is assumed `(:selects ID N)` only, no `(:selects-key …)`. A program cannot write a `(:selects-key …)` rule on a tree key.
- **Headless.** A `table`'s `:selected` (an extension prop) has no native cell until the program sets it: the backend keeps 0.7.0's rule that a native value exists where the entry has the prop. `ui-snapshot` shows no selection for a table that gives no `:selected`, against the letter of "The headless backend" above. Since 0.16.1 ([#58](https://github.com/egao1980/ui-protocol/issues/58)) the headless tree takes a table's selection all the same, and starts with `:initial-selected`.
- **Which `:select` and `:drop` the rules judge outside a view's event.** Without `:commit`, an agent's `:select` on a node with the selection model (its reported prop is `:selected`) and an agent's `:drop` are still judged by the event rules, as `:last-wins`: the call names no read, so no stale rule refuses it, and `:selection`, `:drop` or a program's own rule still does. The display's own `:select` and `:drop` are judged on those nodes too. `tabs` and a window's file drop are as in 0.7.0: not judged for the display, and for an agent only with `:commit`. An agent's `:menu` is performed with and without `:commit`.
- **Per-view echo** of the new reported props follows UV's audience rules (opt-in), like `:value`. Nothing of UN's was built for it. A view-owned value is owed to nobody.
- **`image` with no alt and `link` with no href** are built without canvas's checks: canvas-protocol 0.9.0's `validate-component` refuses both, and it is the one check canvas exports. A bad `:width`, `:height`, `:id` or `:attrs` goes unrefused on such a node. `a11y-violations` reports the image (`:unnamed-image`). A string `:error` is handed to canvas as a `field-error`; `node-props` gives the text back.
- **Readings the tests pin** where the contract left one open:
  - Tail order: `:read-only :description`; `:dismiss`; `:kind`; `:selection-mode :selected :on-select` (table); `:on-open` (menu); `:initial-P`; then `:tooltip :context-menu :busy :drag :on-drop`. A table's `:on-select` and a menu's `:on-open` are extension props, which the contract's table leaves out. `:initial-P` given as NIL is view-owned too.
  - A prop that goes is a `:set` with its default (NIL, `:request` on a dialog, `:normal`, `:none`); several come in tail order after the node's ordinary `:set`s.
  - Prop orders: `slider` name label value min max step required error on-change; `switch` as `checkbox`; `radio-group` name options legend value required error on-change; `link` label href on-click; `split` direction position on-change; `popover` anchor on-close; `option` label description; `combobox` name label value placeholder required error on-change, collection's, text free on-search.
  - Checks: children of a `tree` or `tree-item` that are not tree-items, and rows of a `combobox` that are not options, are reason `:row`. Canvas's own checks (heading level, split panes and position, link target, slider range) are a `canvas:canvas-error` or a `ui-tree-error`.
  - Agent state: a switch that is off has no `:checked` key; a tree-item has `:expanded` unless its `:total` is 0; `:owned` comes after the state keys and before `:actions`. A leaf tree-item has no rows note; `mixed` replaces `checked` in the text.
  - Events: a menu's event is `:open` with the key path as its payload; `:drop`'s message is the handler with `payload position key` appended; `:activate` carries the item's key path on a tree, the row's key on a listbox.
  - `:menu` is offered when `:context-menu` names a mounted `menu` child of the node's window, with or without `:on-open`. A window with `:on-drop` gets no agent `:drop` action. `:close` is not offered at `:dismiss :none`, and `ui-act` then signals `:no-handler`.
  - `ui-act` refusals `:selection`, `:drop` and `:not-draggable` come after the call's own checks (`:missing`, `:hidden`, `:disabled`, `:no-handler`). A drop target with no `:on-drop` is `:no-handler`. A view's `:drop` with no `:source` assumes no `(:drop …)` fact, so the default rule does not refuse it; since 0.23.0 a program with rules of its own about drops [refuses it](#drops-the-source-and-a-dropped-text-0230).
  - Offline defaults: `:search` is `:drop`; `:drop` and a combobox's `:change` are `:queue`.
  - Not pinned: `:focus` on the new controls, the order of the new state keys and flags among themselves, whether the headless snapshot shows a record's value handed at the mount.
- **Cost** (one machine, SBCL 2.6.11, Windows; median of 7). `node-props` and reconcile cost what they did: on 3002 nodes of 0.7.0 classes `node-props` 106 → 114 ms per 200 passes and an equal-tree reconcile 283 → 296 ms per 100, the same bytes. The constructors of 0.7.0 nodes are slower than in 0.7.0. The review, against the published 0.7.0: building that tree 153 → 203 ms per 50 and 1791173 → 2638499 bytes each; `button` 2.3 → 5.9 ms per 20000 calls and 93 → 159 bytes a call; `text-input` 45.9 → 104.4 ms and 1325 → 2060 bytes. After the repair (another image and other keys, so a rough ratio only): the build 174.2 ms and 2301410 bytes, `text-input` 65.2 ms and 1836 bytes, `button` 3.5 ms and 159 bytes: about 14% longer than 0.7.0 to build, and about a third more consed.
- **Verification.** The 534 tests ran locally on SBCL 2.6.11 on Windows. No CI test leg ran; no other Lisp and no other platform ran the suite. The published `ui-backend-webview` 0.1.0, `ui-backend-iup` 0.1.0, `ui-backend-tui` 0.1.0 and `ui-spec` 0.1.0 pass unchanged on 0.8.0 (ui-spec's quint and JDK tests were skipped on that machine).

Open for the owner:

- **The gallery listing.** Unseal the `gallery-catalog` line and list the two programs under `:all`, or keep them reached by name.
- **A table at `:selection-mode :none`** accepts a `:select` when `:on-select` is given without a mode: the default rules have no fact to refuse on. A refusal needs the fact for such a table (for one that gives `:selected` or `:on-select`, a 0.7.0 table gives neither).
- **`key-chord`** above ASCII: answered 2026-12-25, a chord since canvas-protocol 0.10.0 ([canvas.md](canvas.md#canvas-protocol-0100--unicode-chords-canvas-protocol42)); the literal `+` and space stay refused.
- **`(link "x" "//host/x")`** passes the `/` rule and leaves the site (canvas-protocol).
- **Constructor cost.** What is left is the seven slots UN adds to `ui-node` (the five mirrored extension slots, `initial`, `ext`) and one call per constructor. Removing the mirrored slots, which the `ext` alist already holds, would close most of it.

### Row keys, dead threads and backends in trouble (0.20.0, 0.21.0)

Demo: [`harness/ui-row-keys`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-row-keys).

**Row keys** (0.21.0, [#101](https://github.com/egao1980/ui-protocol/issues/101)). `(table rows columns :row-key f)`: the key of a row is `(funcall f row)`, readable data, unique in the table (`equal`).

| Who | Names a row by |
| --- | --- |
| the program: `:selected`, `:on-select`, `:on-activate` | its key |
| an agent: `ui-tree`, `ui-node-props`, `ui-act` (`:value`, `:saw`) | its key |
| an event rule: `(:selects-key ID KEY)` | its key |
| a backend, a view, the wire: `:rows`, `:selected`, the events | its index, as before |

- The extension prop `:row-keys` has the keys of the `:rows` shown, in their order. It is there only with `:row-key`, so a backend that does not know it keeps working. One that keeps an accessible node per record uses it.
- An index in an event means the row it was in the commit the event was made against (`*ui-display-commit*`, a view event's `:commit`). When that record is gone the display's event is dropped and a view's is refused, `:stale`. Keys of older commits are kept as long as commits are, 32 at least.
- A selected key with no row is left out of `:selected`: no other row takes its place.
- Refused at construction, `ui-tree-error` with `:row-key`: a missing key, one that is no data, two rows with one key, `:initial-selected` together with `:row-key`. The error names the rows by index, never the key.
- An agent's key with no row: `ui-not-actionable`, `:missing-row`.
- A secret table tells its keys to no agent and no view. Neither can name a row of it, and the answer to a right guess is the answer to a wrong one.
- Known: a view's `:select` against an older commit is still refused as `:stale` when a sort moved the selected rows in between, because the value of `:selected`, in indices, changed.

**A run whose UI thread has ended** (0.21.0, [#17](https://github.com/egao1980/ui-protocol/issues/17)). It happens to every headless run made in one evaluation of a REPL that uses a new worker for each.

- `ui-call`, `ui-act` and the reads signal `ui-dead-thread` (a `ui-error`; `ui-error-run`, `-operation`, `-thread`). A caller already waiting when the thread dies hears it within about 1/4 s.
- The restart `adopt-run`, or `(ui-adopt-run run)`, makes the calling thread the UI thread. It is offered only when `(backend-adoptable-p backend)` is true: NIL by default, since a toolkit stays with its thread; T for the headless backend.
- `ui-runs` and `ui-run-state` say `:thread-ended`. `ui-stop` ends the run on the calling thread: `:done` where it can be adopted, else `:aborted` without a call of the backend.
- `(stack-ui-headless:start-headless-ui program …)` gives a headless run a thread and a real clock of its own.

**For backends** (0.20.0).

- `(ui-node-name run handle &key mark)` is the name an agent is told, joined for `:a11y (:merge t)` ([#100](https://github.com/egao1980/ui-protocol/issues/100)).
- `(ui-backend-warn run operation &key cause message)`, from any thread: a backend that lost something and goes on. The program gets a `ui-backend-warning` on the UI thread in the next batch. The report names the type of the cause only ([#103](https://github.com/egao1980/ui-protocol/issues/103)).
- `table` refuses a `:sort` that is neither a string nor NIL ([#102](https://github.com/egao1980/ui-protocol/issues/102)).

### Drawings (0.22.0)

`drawing-view` shows a canvas-protocol draw list ([#106](https://github.com/egao1980/ui-protocol/issues/106)). ui-backend-impeller is to be the first backend that draws it; its lane has the demo.

```lisp
(ui:drawing-view :key "plan" :draw-list (list (canvas:draw-rect 0 0 40 30 '(:rgba 200 80 40 1)))
                 :width 400 :height 300 :a11y '(:label "Floor plan")
                 :on-pointer :pointer    ; sends (:pointer :down 5 11 :left (:shift))
                 :on-key :key)           ; sends (:key :press "Ctrl+K")
```

| Argument | Is | Default |
| --- | --- | --- |
| `:draw-list` | a draw list, in units from the node's upper left corner, clipped to its rectangle | `()` |
| `:draw-version` | any value, compared with `equal`. The same as before: the list is taken as unchanged and is not compared. No prop | NIL: compare |
| `:width` | a real not below 0 | NIL: the width there is |
| `:height` | a real not below 0 | NIL: down to the lower end of the drawing |
| `:pointer-rate` | a positive real, moves a second at most | 60 |

- **Ops.** The props are in the extension tail, each only when it is not at its default. An equal list sends no op.
- **A bad list** is found by the backend in the op: `ui-backend-error`, cause `canvas:invalid-draw-list`. Bad other arguments are a `ui-tree-error` with `:width`, `:height`, `:pointer-rate` or `:handler`.
- **`:on-pointer`**: KIND X Y BUTTON MODIFIERS, KIND one of `:down :up :move :leave`. X and Y are units from the corner, also outside the node while a press holds the pointer. BUTTON is `:left`, `:middle`, `:right` or NIL; MODIFIERS a list of `:control :shift :alt :meta`. The backend or view holds moves to the rate, the newest wins, and a press, a release or a leave never overtakes a move that is owed. The run passes on every event it gets.
- **`:on-key`**: KIND CHORD, KIND `:press` or `:repeat`. With this handler the node takes the focus. Tab, Shift+Tab, F6 and Shift+F6 stay the backend's.
- **Agents and assistive clients** get one node, role `:image`, with the `:a11y` label. `ui-tree` never has the list; `ui-node-props` has it. The only action is `:focus`, with `:on-key`. Without a name the lint says `:unnamed-image`.
- **Secrets.** Of a secret drawing, agents and attached views get neither the list nor a size, also one the program wrote. Its events are in the act log and in conditions without their places and keys. The error of a bad list gives the index of the operation and not its content.
- **Over a wire** the list is data. An image in it is named by a string or a keyword; another object is a `wire-encode-error`.
### Drops: the source, and a dropped text (0.23.0)

Demo: section 7 of [`harness/ui-vocabulary`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-vocabulary).

**The source of the display's own drop** ([#108](https://github.com/egao1980/ui-protocol/issues/108)). Rules about `(:drop ID SOURCE POSITION)` judged a view's drop and an agent's, and not the person's own.

```lisp
(let ((ui:*ui-drop-source* source-handle))     ; or :outside
  (ui:ui-dispatch run target :drop payload position key))
```

| The source | The program has a rule about `(:drop …)` | It has none |
| --- | --- | --- |
| named: a mounted node whose `:drag` is the payload, or `:outside` | the rule and the default rule judge the drop | the default rule judges it: no node on itself |
| no node: none has the handle, it is gone since, or the view was not sent it ([#110](https://github.com/egao1980/ui-protocol/issues/110)) | refused before a rule sees the event: `:gone` for a view, NIL for the display, `:not-draggable` for an agent | the same |
| not known: not named, or it drags something else; or a position that is no constant | refused, `:drop-source`, rank 46 | taken, as before; a backend that names none keeps its own check for a node on itself |

- The same holds for a view's event with and without `:source`. An agent's drop always has its source.
- A refused drop of the display is dropped: `ui-dispatch` returns NIL.
- Files dropped on a `window` have no source and are not judged.
- The run finds out once, when it is made, whether a rule is about drops: any rule but the default one whose head or body has a `(:drop _ _ _)`.

**A text dropped on a window** ([#107](https://github.com/egao1980/ui-protocol/issues/107)). `(window … :on-drop-text :text-dropped)` sends `(:text-dropped TEXT)`; the backend calls `(ui-dispatch run window :drop-text text)`. `:on-drop` stays the one for files.

- On an editable field the backend types the text there. Anywhere else in the window it dispatches the event. Without the handler nothing happens.
- The text comes from another program and is untrusted. The run passes it as it is, control characters included, to `ui-update` only: in a condition or a log the message is `(:text-dropped :redacted)`. An agent has no action for it.
- At most `+ui-dropped-text-limit+`, 1,000,000 characters. More is refused whole and never cut: the program gets a `ui-backend-warning`, a view the refusal `:drop-text`. A backend stops reading one character over the limit and dispatches what it has.
- Offline default: `:drop`.
## Composed models and UIs

Decision 22 (user, 2026-12-12): **models can be facaded, overlaid, proxied and aggregated, and so can UIs.** Recombining apps, local workers and distribution are all the same move: one thing stands in front of others. What follows is a proposal for review. Models first.

| Form | The model is | Use |
|------|--------------|-----|
| **Facade** | a narrower or reshaped face of another model | a phone view class that exposes three fields of a large app; an agent profile |
| **Overlay** | local changes laid over another model, pending until accepted | a local worker's instant validation; edits made while the link is away (the outbox, seen from the model side) |
| **Proxy** | a stand-in for a model that lives in another run or image | a window on this machine for a program on that one |
| **Aggregate** | several models side by side under one | a dashboard recombined from parts of several apps |

What the protocol has to say, and no more:
- **A model is still any Lisp object.** ui-protocol defines no model base class. Composition is a property of the program's model, not of the tree.
- **Messages route through the composition.** A facade or aggregate forwards a message to the model that owns the part it concerns; a proxy forwards it over its link; an overlay may apply it locally first and forward it too. Routing is the composed model's `ui-update`.
- **Changes come back as messages.** A model that fronts another learns of the other's changes as ordinary messages (a subscription on the underlying model), so the run re-renders by the normal path.
- **Links follow the offline rules.** A proxy's link has the same states as a view's link (`:connected`, `:away`, `:detached`), queues while away and resyncs on return. An overlay holds what was done meanwhile.
- **Access** is checked where the model lives: the owner applies its policy to what arrives through a proxy or facade.

**The same goes for UIs** (user, 2026-12-12). A UI, meaning a run's tree as some view class shows it, composes in the same four forms:

| Form | The UI is | Use |
|------|-----------|-----|
| **Facade** | a narrower or reshaped face of another UI | a compact view class of a full window; a read-only face for an observer |
| **Overlay** | nodes laid over another UI without changing it | the "away" banner; an agent's highlight of what it is about to act on; annotations in a shared session |
| **Proxy** | a stand-in for a UI that is rendered by another run or image | a panel of that program shown inside this window; its events go back to the owner |
| **Aggregate** | several UIs placed side by side in one | a dashboard assembled from panels of several apps, without touching their models |

- Model composition and UI composition are independent choices. Sharing data calls for the first; reusing a finished panel as it is calls for the second.
- A composed UI is still one tree to its views: keys are namespaced by the part they come from, and an event is routed to the run that owns the node.
- A proxied or aggregated part has a link, with the same states and offline rules as any other. While its owner is away the part shows its last tree, marked away.
- An overlay never writes into the UI under it; removing the overlay leaves that UI as it was.
- Access is checked by the owner of each part.

Where the four forms are implemented (helpers in ui-protocol, or a small model-composition protocol of its own, shared with tui-protocol and the blackboard and session work) is open question 16.

## Several views

Decision 8: one run can be shown in several views at once, on several devices, and an interface can be recombined from parts of apps. CLOG gives each browser tab its own session and state; ui-protocol keeps **one model and one mirror per run** and lets many views attach to it. What follows is a proposal for review.

- **View.** An attached client of a run: a native window set, a webview, a browser tab on another device, an agent (slice UA). Each has a view id. `*ui-event-origin*` (slice UA) carries it for every event.
- **View class** (decision 19). A logical name for a way of showing the UI: `:full`, `:compact`, `:monitor`, `:text`, or whatever the program defines. A view states its class when it attaches. Two views of different classes can sit on the same backend and the same device (a full window and a compact always-on-top monitor of the same run). Nothing derives the class from the device or the backend; a device may suggest a default.
  - `ui-view` gets the view class and may return a different tree per class. The run keeps one mirror per view class in use, and views of the same class share it.
  - A `present` method, if `presentation` is taken, dispatches on the view class too.
- **Join.** A view that attaches gets the whole current tree in one frame, then ops. Every commit has a sequence number. A view that reconnects with an old number gets the whole tree again (C1). Nothing is replayed op by op.
- **Shared and local state.** The model and the tree are shared. Focus, scroll position, text selection, caret, window size and position are local to a view and are never in the mirror. `query` asks one view.
- **Echo suppression** is per view: the view that reported a value gets no `set` for it, the others do.
- **What a view shows.** By default all `window` roots. A view can attach to a subset: one window, or one subtree by key path (a phone showing one panel of a desktop app).
- **Recombined apps** are built by composing models, UIs or both: see [Composed models](#composed-models-and-uis).
- **Access.** Attaching, and each event, goes through the same policy-protocol rules as agent access: a view may be read-only.
- **Surfaces are the backend's business.** The protocol defines roots (`window`, `tray`) and views. How a backend or mode maps them to what the platform has (OS windows, helper windows, browser tabs, a switcher inside one page) is below the protocol (user, 2026-12-12). A backend states what it cannot show through `backend-capabilities` and `ui-unsupported-node`.
- **Backends.** The webview backend serves many views from one run by construction (each is an SSE stream). A native backend is one view. Mixing them (an IUP window plus a browser tab on the same run) needs a run with several backends attached: `backend-apply` is called once per view.

Slice **UV**, after U1. U0's mirror and op log do not change; the run engine gains a list of views. The bullets above are the proposal; what ui-protocol 0.7.0 does is the contract below.

### UV contract

**Contract (slice UV, ui-protocol 0.7.0, 2026-12-24; written before the code; built and published as 0.7.0 on 2026-12-24, see [As built](#uv-as-built-070)).** This subsection and the two after it are the UV contract ([cl-stack#1102](https://github.com/egao1980/cl-stack/issues/1102)): a mirror per view class in use, a frame for every view at every commit, subtree views, reported values per view, the end of a run as a last frame, a transport's seam with one in-process transport, the view a request goes to (open question 17), and access per view. It is built on the [UD contract](#ud-contract) and the [UR contract](#ur-contract), and lands on top of 0.6.0 (UL). What it decided is in [UV contract decisions](#uv-contract-decisions), with what it needs from UL and what it leaves to the backends and to UW.

Everything is an addition. A program with no view class of its own, views attached without the new keys and a run made without the new options behave as in 0.6.0, with three exceptions: a run that ends gives its views up (their links read `:detached`, and an event sent after the end is refused `:detached`, not `:gone`); `ui-resync` on a run that has ended answers `:end`; and a request is cancelled when a detach leaves no view *that shows it* (the same thing while every view shows the whole tree).

**Mirrors and view classes** (decision 19).

| Name | Does |
|------|------|
| `(ui-view-classes program)` | generic function → the view classes (symbols) the program has a tree of its own for. Default: none |
| `(ui-view-as program model class)` | generic function → the roots for CLASS, as `ui-view` returns them. The default method is `(ui-view program model)`, whatever the class. A program specializes on the class: `(defmethod ui-view-as ((p app) model (class (eql :compact))) …)` |
| `:view-class` on `make-ui-run`, `run-ui`, `make-headless-ui` | the class of the run itself (a symbol, else `type-error`; default `:full`): what the backend's own display, the agent functions and a view of any class the program does not list are shown. `(ui-run-view-class run)` |
| `(ui-run-mirrors run)` | UI thread. The classes that have a mirror now: the run's class first, then the others in the order their mirrors were made |

- The run renders its own mirror with `(ui-view-as program model (ui-run-view-class run))`.
- A view whose class is in `(ui-view-classes program)`, asked when the view attaches, and is not the run's class, is shown **the mirror of its class**. The run makes that mirror when the first such view attaches (one `ui-view-as`, reconciled from nothing) and drops it when the last view of the class is given up. Neither is a commit. Views of one class share its mirror: the same tree under the same handles.
- A view of any other class is shown the run's mirror: the class is a label, as in UD.
- **Handles are one sequence per run.** No two nodes of a run share a handle, whatever their mirrors. `ui-handle-key` answers for a handle of any mirror; `ui-handle`, `ui-tree`, `ui-find`, `ui-act`, `ui-watch`, `ui-changes-since`, the commit reports and every backend op are about the run's own mirror.
- **One commit number per run.** After a batch the run calls `ui-view-as` once per mirror, the run's first. The batch is a commit when any mirror has ops (or a reported value is owed to someone, below); `ui-run-commit` counts those. The unsupported-node filter of the backend applies to the run's mirror only.
- **The fact base holds every mirror.** `(:mounted H)`, `(:enabled H)`, `(:handler H NAME)`, `(:handler-set H NAME N)` and `(:changed H PROP N AUTHOR)` are given for the nodes of every mirror, and a node of a mirror other than the run's has `(:mirror H CLASS)` too. They go when the node or its mirror goes.
- An event of a view names a handle of the view's own tree. A node that is mounted but not in the sender's tree (another mirror, outside its subtree) is refused `:gone`: the run assumes `(:outside ID)` for such an event, and the default event rules have `(rule (:refused ?e 10 :gone) :- (:outside ?e))`. Its text: `gone: node 12 is not in the tree of view 3`.

**Frames.** A frame is `(kind ops commit)`, as in UD. What a view is owed is one function:

`(ui-resync run commit &key view)` → `(values kind ops current)`, UI thread.

- Without VIEW it is 0.5.0's: the run's own mirror, whole.
- With VIEW (an id the run has, else `ui-unknown-view`): the ops of the view's mirror, inside its root (below), without the values the view itself reported. `:ops` while the run keeps every commit after COMMIT, else `:tree`: the mount ops of what the view shows.
- **Every connected view is owed one frame per commit of the run**: `(:ops OPS N)`, with no op when the commit changed nothing the view shows. So a view's commit number never falls behind the run's while it is connected, and its events are not refused as older than the kept commits. No commit, no frame.
- A run that has ended answers `(values :end nil N)`, with or without a view.

**Subtree views.** `(ui-attach-view run &key id class principal root transport)`.

- ROOT is a key path in the view's mirror (a proper, non-empty list; else `type-error`), or NIL: every root. `(ui-view-root run view)` → the key path, or NIL (also for a view the run does not have). `ui-views` keeps its 0.4.0 plists.
- The view is shown the node mounted at ROOT as its one root: under the run's handles, inserted under handle 0 at index 0. Ops for nodes outside the subtree are not its ops. No node at ROOT: an empty tree and no error; the view stays and waits. A node mounted there later comes as its creates and the insert; one removed as `(:remove 0 H)`, `(:destroy H)`.
- A window is a subtree whose root has one key.
- **Requests.** UD cancels a pending request when a detach leaves the run with no view. UV: when it leaves no view that shows the request's node. A request still mounted is cancelled again the next time that happens.
- A live id that attaches again is back, with the class, principal, root and transport it had.

**Reported values (echo suppression).** A value a view, the display or an agent reports for a node is recorded in the node's mirror, as before. Who else is owed it is decided by the run's **audience rules**: a logic-protocol rule set, data like the event rules.

| Name | Does |
|------|------|
| `(ui-audience-rules &key (echo :run))` | a fresh list of the default rules. ECHO `:run`: nobody is owed a reported value (0.5.0). ECHO `:per-view`: the same rules and one more, last: `(rule (:echo-to ?v) :- (:echo ?s ?h ?p) (:shows ?v) (/= ?v ?s))`. Anything else is a `type-error` |
| `:audience-rules` on `make-ui-run`, `run-ui`, `make-headless-ui` | the run's rules (default `(ui-audience-rules)`); `(ui-run-audience-rules run)`. They are added to the run's program, so they see every fact of the base |

Assumed while one reported value is judged: `(:echo SOURCE H PROP)`, SOURCE the reporting view's id, or `:display` for a native event and for an agent's action; and `(:shows V)` for each view not given up on (connected or away) whose tree holds the node, and for `:display` when the run's mirror holds it. The rules derive `(:echo-to V)`.

- Each audience is owed the op `(:set H PROP VALUE)` **in the commit being made**. A batch with such an op is a commit also when no mirror has ops: the number UR gave the reported value ([UR contract decisions](#ur-contract-decisions) 3) is then that commit's.
- The op is in the frames of its audience only, in a resync too (the run keeps the ops with their audience). The reporter gets a frame with no op for it. `:display` in the audience: `backend-set` is called, before the reconcile's ops, and a `ui-resync` without a view has the op.
- Several reports of one node and prop in one batch: one op, the last value, owed to the audience of the last report. So an earlier reporter is owed the later value.
- A tree that then carries another value gives the usual `:set` to everyone (rule 6 of the reconciler).
- Another mirror learns a value through the model: its own tree changes, and its reconcile gives the op.
- A program writes its own rules: `(rule (:echo-to ?v) :- (:echo ?s ?h ?p) (:shows ?v) (/= ?v ?s) (not (:view ?v :monitor)))`, with UL's fact `(:view VIEW CLASS)`.

**The end of a run** (UD decision 28). When a run ends by `:quit`, by `ui-stop` or by closing its only window:

1. every connected view is owed one last frame, `(:end OPS N)`: the removes and destroys of the roots the view shows, and the run's last commit. The quit has no number of its own;
2. then every view is given up, the away ones too: links read `:detached`, `backend-view-link` and `transport-link` hear `:detached`, `ui-views` is empty. No `:detach` message and no cancel form follows: nothing handles a message after the quit;
3. from then on `ui-resync` answers `:end`, and `ui-deliver` answers `:refused` with `:detached`.

A run that is aborted (`abort-run`) gives its views up the same way, without the `:end` frame.

**Transports.** A view attached with `:transport` is *pushed* its frames. Who calls what:

```lisp
(defclass ui-transport () ())
(defgeneric transport-frame (transport run view kind ops commit))   ; required
(defgeneric transport-link (transport run view link))               ; default method: nothing
```

- The run calls both on the UI thread, never inside an op. A method must not block: it hands the frame to its own thread or queue.
- `transport-link` after each transition of the view, right after `backend-view-link`: `:connected` (attach, back), `:away`, `:detached` (closed, timed out, the run ended).
- `transport-frame`:
  - at the attach, after the link: `:tree`;
  - after each commit, after `backend-commit`, for each connected view that has a transport, in attach order: `:ops`;
  - each time the view goes from `:away` to `:connected`, after the link: what `(ui-resync run commit :view view)` answers. `(ui-view-back run view &key commit)` takes the commit the view says it has; without it, and for a view that a send brought back, the run counts from the last frame it handed to the transport;
  - at the end of the run: `:end`.
- An away view is pushed nothing. A view without a transport is pushed nothing and asks with `ui-resync`, as in 0.5.0.
- **The other way** a transport uses what exists, from its own threads: `(ui-call (lambda () (ui-deliver run view events)) :run run :wait t)` returns the results; `ui-run-enqueue-call` when it does not wait; `ui-view-away`, `ui-view-back` and `ui-detach-view` the same way. So `ui-deliver` and `ui-resync` are only ever called on the UI thread, by the run or through its queue.
- An error in a transport method is signalled as `ui-transport-error` (a `ui-error`; readers `ui-error-run`, `ui-error-transport`, `ui-error-view`, `ui-error-operation` (`transport-frame` or `transport-link`), `ui-error-cause`) with the restarts `continue` (skip that call) and `detach-view` (give the view up). The commit stands either way.
- `(ui-view-transport run view)` → the transport, or NIL. `:transport` is a `ui-transport` or NIL, else `type-error`.
- **The in-process transport**, in ui-protocol itself: `(make-local-transport)` → a `local-transport`, a thread-safe queue of what the run pushed. `(local-transport-take transport &key (timeout 0))`, from any thread → the oldest item, or NIL after TIMEOUT seconds of real time: `(:link VIEW LINK)` or `(:frame VIEW KIND OPS COMMIT)`. It is how a view on another thread of the image (a local worker, an agent, a test) follows a run.
- **The offline rules of a view's tree, as data.** `(ui-view-offline-rules run view)`, UI thread → `((HANDLE EVENT RULE) …)`: for each node the view shows, in tree order, each handler prop that is set, in prop order, with what `ui-offline-rule` answers. Integers and keywords only, so a view that is not Lisp can be handed the table. Unknown view: `ui-unknown-view`.

**Which view is asked** (open question 17). `(ui-request-view run key-path &key view (cause *ui-event-view*))`, UI thread → a view id, `:display`, or NIL. It is what `query` (U0.x) and view services (UW) call to address a request about a node.

- A view shows the node when its own tree has a node at KEY-PATH (a path from the window root, also for a subtree view) and its link is `:connected`; `:display` when the run's mirror has it.
- VIEW given: that view, or `:display`, when it shows the node; else NIL. A named view is never replaced by another.
- Else the `:ask` rules of the audience rules decide. Assumed: `(:shows V)` for each one that shows the node, `(:causing CAUSE)`. The default rules:

```lisp
(rule (:ask 20 ?v) :- (:causing ?v) (:shows ?v))
(rule (:ask 40 ?v) :- (:shows ?v))
```

  The lowest rank is asked; within a rank the display first, then the views in attach order. No answer: NIL, and the request is answered with NIL at once. A program adds its own: `(rule (:ask 5 ?v) :- (:shows ?v) (:view ?v :phone))`.

**Access per view.** `:view-access` on `make-ui-run`, `run-ui`, `make-headless-ui`: `:none`, `:read`, `:act` or a policy-protocol policy, through `agent-access-policy`; anything else is a `type-error`. Default `:act`: a view may do everything, as in 0.5.0. `(ui-run-view-access run)`.

- **Attaching** is the action `"read"`; the resource is the root as `ui-path-string` prints it, none without a root; the context has `(run NAME)`, `(view-class CLASS)`, `(principal NAME)` and `(kind KIND)`. Anything but a permit: `ui-view-denied` (a `ui-error`; readers `ui-error-run`, `ui-error-view` (the id asked for, or NIL), `ui-error-decision`), with the restart `use-value` (another root, asked again). Nothing is attached.
- **Each event** of a view is the action of its name (`"click"`, `"change"`) on its node's path string, with `(role ROLE)` added to the context. Anything but a permit (an `:ask` too: nobody is there to ask) refuses the event: the run assumes `(:denied ID)`, and the default event rules have `(rule (:refused ?e 15 :denied) :- (:denied ?e))`. The text starts with `denied:` and names the action and the path. The policy is asked only about a node the view shows, so `:gone` comes first.
- The display's own events and agents are not views: `:agent-access` is unchanged.

**The headless view.** `make-headless-view` takes `:root` (`headless-view-root`). A headless view asks for its own frames (`ui-resync … :view`), so it follows its class's mirror and its subtree, takes the `:end` frame, and its link reads `:detached` after the end. `headless-view-fire` takes a key path of the view's own tree: for a subtree view, from its root's key.

**Conditions.** `ui-view-denied` and `ui-transport-error` (above). Inside the run a refusal stays data.

### UV contract decisions

Decided by the UV contract where the proposal left it open; for the owner's review.

| # | Decision | Instead of / why |
|---|----------|------------------|
| 1 | `ui-view` keeps its two arguments; the class is the third argument of a new generic function, `ui-view-as`, whose default method calls `ui-view` | "`ui-view` gets the view class" would break every program. Dispatch on the class is a method specializer |
| 2 | A class has a mirror only when the program lists it (`ui-view-classes`) | A sealed UD test attaches a `:compact` view to a program that knows no classes and expects the run's own ops and handles. Listing is data a tool can read |
| 3 | The run has a class of its own (`:view-class`, default `:full`); the display, the agent functions and unlisted classes show its mirror | A terminal backend's display is `:text`; nothing derives the class from the backend (decision 19), so the program or the caller says it |
| 4 | Handles are one sequence per run | An event names a handle, and the fact base's relations take handles: one space makes both exact across mirrors |
| 5 | One commit number per run, not per mirror | Events, stale rules, attribution and `ui-changes-since` all name commits. The issue asked "numbers per mirror": a view would then need a number per mirror it could ever join |
| 6 | Every connected view is owed a frame per commit, also with no op | UD decision 11 ("a view cannot be behind on a commit that changed nothing") no longer holds once another mirror can commit. Without the empty frame a quiet view's events would become `:stale` (older than the kept commits) |
| 7 | `ui-resync` takes `:view`; no second function | One entry point for what a view is owed; without the key it is 0.5.0's |
| 8 | A subtree view gets a projection of its mirror's ops, under the run's handles; an absent root is an empty tree | No second mirror, so queued events keep naming their nodes. A panel that is not shown yet is normal |
| 9 | An event for a node outside the sender's tree is `:gone`, by a rule on `(:outside ID)` | From the view's side the node does not exist. The rule is data like the others |
| 10 | A request is cancelled when no view that shows it is left | UD's rule made the model wait for ever on a view that cannot see the question |
| 11 | **Per-view echo is opt-in**: the default audience rules owe a reported value to nobody; `(ui-audience-rules :echo :per-view)` owes it to every other audience | The proposal ("the others do") as the default changes what three sealed UR tests expect (`connected-view-is-last-wins`, `headless-outbox-is-if-unchanged`, and the commit numbers of every test where a second view sees a first view's typing). That is the owner's call: see the question below the table |
| 12 | A reported value that is owed is an op of the commit being made, and makes the batch a commit | UR decision 3 numbered it that way already. One ordered stream per view: the wire needs no second kind of frame |
| 13 | The display is an audience and a source (`:display`, UL's designator) | UD's gap: a value a view typed never reached another display |
| 14 | One op per node and prop per batch: the last report | Two views typing in one batch must both end on the mirror's value |
| 15 | Who is owed what is a rule set of its own (`:audience-rules`), beside the event rules and UL's `:view-rules` and `:choose-rules` | Rules, not code (decision 26). `:view-rules` is UL's name for a program's rules about view facts |
| 16 | The end of a run is a frame of kind `:end` with the ops that empty the view's tree; it has no commit number; then every view is given up | A view must tell "the run is over" from "no window for now" (zero roots is a valid state). A sealed UD header says the quit is no commit |
| 17 | No `:detach` message and no cancel form at the end | No update runs after the quit |
| 18 | A transport is an object per view (`:transport`), with two generic functions the run calls; inbound it uses `ui-call` | The run pushes, so no backend has to hook `backend-commit` and ask per view. A backend that serves views itself inherits `ui-transport`. Nothing new is needed inbound: `ui-call :wait t` already returns values to another thread |
| 19 | A returning transport view names its commit (`ui-view-back :commit`); else the run counts from the last frame it handed over | A frame can be lost in flight, and only the view knows. UR decision 20's lag stays for views without a transport |
| 20 | A transport's error is a condition with `continue` and `detach-view`; the commit stands | One broken view must not stop the run or the other views |
| 21 | The in-process transport is a queue with a blocking take, in ui-protocol itself | The smallest real transport: another thread follows a run through the public seam. It is what local workers (decision 21) and tests use |
| 22 | The offline rules go out as a resolved table per view, `(handle event rule)` | A view that is not Lisp cannot match Lisp classes. The serialized form is UW's |
| 23 | Open question 17: a program may name the view; else the view that caused the message when it shows the node; else the display; else the first attached. As `:ask` rules with ranks | Both readings of the question, in one order a program can change by rule |
| 24 | UV builds the selection (`ui-request-view`), not `query` | `query` is slice U0.x and its transport is a view service (UW); neither exists in 0.6.0 |
| 25 | Access per view is `:view-access`, through `agent-access-policy`'s levels; attaching is `"read"`; the default is `:act` | One vocabulary with agent access. 0.5.0 views may do everything, and a default of `:read` would refuse them |
| 26 | A denied event is a result with reason `:denied` at rank 15; `:ask` is a refusal | X3's `:denied`. Approval requests for views are X13 (slice UG) |
| 27 | Read access is checked at the attach, on the root. No per-node filtering of frames | UA decision 10: hiding part of a tree is a facade (decision 22) |
| 28 | The agent functions stay on the run's mirror | An agent that wants another class attaches as a view, as [Agents as participants](#agents-as-participants) says |
| 29 | **Deferred.** A choice of `choose` and a window of a `collection` per view (UL's "waits for UV": they need per-view state inside a mirror, which a mirror per class does not give); value conflicts across mirrors (the `:changed` facts are per handle: slice UO); `ui-changes-since` and `ui-tree` for another mirror; a transport with no view hears nothing of the end (it asks `ui-run-live-p`); `query` | Each stands on what is here |

**The default of decision 11: decided.** The owner decided on 2026-12-24 that per-view echo stays opt-in (recorded on [ui-protocol#37](https://github.com/egao1980/ui-protocol/issues/37)). Making it the default would change three sealed UR expectations (a commit where there was none, so `(:changed … 2 "Bo")` becomes 3, and a returning view's own queued value is overwritten by the frame it gets first, which wants UR.2's `:conflict` state). The default can be looked at again after UR.2 ([ui-protocol#28](https://github.com/egao1980/ui-protocol/issues/28)); flipping it is then one line and that test change.

**What UV needs from UL (0.6.0), and does not assume.**

- UV uses UL's facts `(:view VIEW CLASS)` and `(:link VIEW LINK)` in rules, and its designator `:display`. Two contract tests name `(:view ?v CLASS)`.
- UV does not assume the shape of the reconciler or of the mirror. It needs three things of them, all internal: reconcile a mirror other than the run's with handles from the run's one sequence; the mount ops of a subtree; the handles of a subtree. Run keys: a node that moves into or out of a view's subtree is, for that view, a mount or a removal.
- UV adds keys to `ui-attach-view` (`:root`, `:transport`) and to `ui-view-back` (`:commit`), and options to the run (`:view-class`, `:audience-rules`, `:view-access`). It takes none of UL's names: `:view-rules`, `:choose-rules`, `:restoration`.
- Commits: UL adds commits made outside a batch (a view fact that changes a choice). UV's rule is stated on commits, not on batches: every connected view is owed a frame for each. In 0.7.0 a `choose` is still decided once per run, for `:display`, in every mirror.
- Restoration records are per view id and stay so; a subtree view's record uses full key paths.
- Checked against 0.6.0 as built (2026-12-24): the facts, the designator and the signatures above are as the draft said; no UV test changed at the rebase.
- **[cl-stack#1132](https://github.com/egao1980/cl-stack/issues/1132) (UL.2) after UV.** 0.7.0 takes one of its parts: the echo per view for rows, since a row is a node of its mirror and the audience rules apply to it as to any node (no test of its own for rows). The others stay on #1132: a choice per view (with a mirror per class it becomes a choice per mirror: `?view` bound to the class's views, not built), a window per view with range requests answered per view, keep-alive per view, and the wire parts for UW.

What the next slices and the backends get from UV:

- **UW** ([cl-stack#1104](https://github.com/egao1980/cl-stack/issues/1104)): the frame kinds `:tree`, `:ops` (also empty) and `:end`; the attach keys (class, root, principal, last commit); `transport-frame` and `transport-link` as the two calls a wire carries; the offline table; `:denied` as a result; `ui-request-view` for view services. It adds the serialized form and acknowledgements.
- **ui-backend-webview**: each page is a view: attach it (`ui-attach-view … :transport`), with the backend as the transport; SSE frames come from `transport-frame`, per class and per subtree; `Last-Event-ID` is `ui-view-back :commit`; the event POST becomes `ui-deliver` with the page's commit; a closed stream is `ui-view-away`. `webview-backend-views` becomes `ui-views`.
- **ui-backend-tui**: a second terminal on one run is a view of class `:text` with a transport; the first stays the display. `:view-class :text` lets a program give terminals their own tree.
- **ui-backend-iup**: one display; a second window set on another machine is a view over UW, not this backend's.
- **UP**: presence and claims are per view; the audience rules are where "who sees whose presence" goes.
- **UM** ([ui-spec](https://github.com/egao1980/ui-spec)): the model gains a mirror per class with its own ops, a frame per commit per connected view (also empty), the `:end` frame with every link `:detached` after it, the echo op with its audience (and the commit it makes), a subtree view's projection, and `:denied`. New invariants: a connected view is on the run's commit after every commit; no view is sent an op for a value it reported; after the end no link is other than `:detached`.

### Tests (slice UV, headless)

| Suite | Checks |
|-------|--------|
| `view-class-test` | `ui-view-classes`, `ui-view-as` and their defaults; `:view-class`; a listed and an unlisted class; one handle sequence; views of a class sharing its mirror, and the mirror going with the last; one commit number, a frame per view per commit; `ui-resync :view`; events and facts of a class's nodes |
| `subtree-view-test` | `:root` and `ui-view-root`; the root as the view's one root; ops inside and outside; a root that comes and goes; resync with ops and with the subtree; events outside the subtree; the request rule |
| `echo-test` | the audience rules as data; the 0.5.0 default; `:per-view`: the other view, the reporter, the display, the commit; the display as a source; the last report of a batch; a resync; a program's rule |
| `quit-frame-test` | the `:end` frame for a whole view, a subtree view and a class view; an away view; links and `ui-views` after the end; `ui-resync` and `ui-deliver` after it; `ui-stop`; no message after the quit |
| `transport-test` | what a transport is pushed and when: attach, commits, away, back with and without a commit, detach, a timeout, the end; a subtree and a class view; `ui-transport-error` and its restarts; the local transport, also from another thread; `ui-view-offline-rules` |
| `view-access-test` | the default; `:none` and `ui-view-denied`; a read-only view; a policy by root, view class and principal; `use-value` |
| `request-view-test` | the default order, a cause, a named view, an away view, the display; a program's rule |
| `uv-review-test` | added by the review, after the seal: a child that stays in a subtree view when its parent leaves it, in a frame and in a resync; a kept node that moves into a node arriving in the same commit; random moves of nested run-keyed nodes across three subtree views |

### UV as built (0.7.0)

Published as `ui-protocol` 0.7.0 on 2026-12-24 ([ui-protocol#38](https://github.com/egao1980/ui-protocol/pull/38)); 441 tests. Demo: [`harness/ui-views`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-views) in cl-stack-demos. No UV contract test changed between the contract and the release. What the code does where the contract was silent:

- **The op order of a subtree view's frame.** When a node leaves the view's subtree in a commit and some of its descendants stay (run keys), the view is sent the removes of those descendants first and the `(:destroy H)` of the node that left after the frame's last op, in remove order. A node the view already has is never created again, also when it moves into a node that arrives in the same commit. A model of the frames (UM) and the wire (UW) follow this order.
- **A resync from before the attach** answers `:tree`, also for a view of the run's whole mirror where `:ops` would be exact. `:tree` is always right.
- **The log.** The run's commit log keeps its 0.5.0 shape; the ops of the other mirrors, the projections of subtree views (one per distinct class and root in use, not per view) and the echo ops with their audience are kept beside it, for the same `:commit-history`.
- **Rules.** The audience rules, the `:ask` selection (lowest rank, the display first, then attach order), `(:outside ID)` and `(:denied ID)` are logic-protocol rules queried on the run's fact base; access is one policy-protocol evaluation shared with agent access. A run made with its own `:event-rules` that leave out the two new default rules refuses neither `:outside` nor `:denied`: build on `(ui-event-rules)`.
- **Restoration records** of a view of another mirror follow that mirror's movers; a subtree view's record keeps full key paths.
- **Cost** (headless, SBCL 2.6.11, a two-node window): a batch with no view 44.5 µs, with three views 64.8 µs. Not compared with 0.6.0 by measurement.
- **Not run:** the published `ui-backend-webview`, `ui-backend-tui`, `ui-backend-iup` and `ui-spec` were not run on 0.7.0; only SBCL on Windows ran the suite; no CI test leg ran.

### UW contract

**Contract (slice UW, ui-wire 0.1.0, wire version 1.0, 2026-12-25; written before the code).** This subsection and the two after it are the UW contract ([cl-stack#1104](https://github.com/egao1980/cl-stack/issues/1104)): the wire between a run and a view that is not Lisp or not in the same image, as a written, versioned specification with a conformance suite that any implementation of either end runs. It is a layer of its own, in its own repository [`egao1980/ui-wire`](https://github.com/egao1980/ui-wire) (open question 20), built on what ui-protocol 0.7.0 exports: the [UD contract](#ud-contract) (event ids, results, links), the [UR contract](#ur-contract) (`:queued`, `ui-explain`), the [UL contract](#ul-contract) (restoration records, view facts) and the [UV contract](#uv-contract) (transports, frames, the offline table, access per view). What it decided is in [UW contract decisions](#uw-contract-decisions), with what it leaves for a later minor and what the other repositories must add.

The specification has two forms that say the same thing: this section, and the data files of the conformance suite (`tests/conformance/` in ui-wire). Where an implementation in another language needs a ruling, the data files rule.

**Systems** (one `.asd`, version 0.1.0).

| System | Package | Holds | Depends on |
|--------|---------|-------|------------|
| `ui-wire` | `ui-wire` (nickname `stack-ui-wire`) | values and messages, the version rule, the admission rules, channels, the run end, the view end, conditions | ui-protocol 0.7.0, json-protocol 0.17.0, logic-protocol and logic-backend-datalog 0.8.1, bordeaux-threads |
| `ui-wire/conformance` | `ui-wire.conformance` | the conformance program, the script runner for both ends, the harness protocol, the data files as static files | `ui-wire`, `ui-protocol/headless`, json-protocol |
| `ui-wire/tests` | `ui-wire/tests` | the Rove tests | both, `ui-protocol/gallery`, Rove 0.15.1, rove-fixtures 0.1.2 |

Text goes through `json-protocol:encode` and `json-protocol:decode` only, on whatever JSON backend the image has (the built-in one when none is loaded). `ui-wire/conformance` uses only what `ui-wire` exports.

**The channel.** A channel carries whole messages, each one JSON document as a string, in order, with no duplication while it is open. The wire needs nothing else of it.

| Name | Does |
|------|------|
| `wire-channel` | the class a channel inherits from |
| `(channel-send channel text)` | generic function, any thread. A closed channel signals `wire-channel-closed` |
| `(channel-receive channel &key timeout)` | generic function → the next text; NIL when nothing came within TIMEOUT seconds (default 0); `:eof` when the channel is closed and drained |
| `(channel-close channel)` | generic function, idempotent. The peer still reads what was sent, then `:eof` |
| `(channel-open-p channel)` | generic function |
| `(make-memory-channel-pair)` | → two ends as two values, thread-safe, in one image |
| `(make-stream-channel input output)` | one JSON document per line (JSON Lines) over character streams. End of file on INPUT is `:eof` |

A socket, a WebSocket, an SSE stream with POST: each is a `wire-channel` subclass in the system that owns that transport.

**Wire values.** A message is a JSON object. A field whose position fixes its type is plain JSON: message types, op kinds, prop names, event names, statuses, reasons, link states, offline rules, view classes and restoration state names are the **wire name** of a keyword, as a string; handles, commits and event ids are numbers. Every other datum (prop values, payloads, handlers, keys and key paths, restoration and fact values, fact names, view ids) is a **wire value**:

| Lisp | JSON |
|------|------|
| string | string |
| integer with magnitude below 2^53 | number |
| other integer | `{"$int":"<decimal>"}` |
| float | number, in the shortest decimal that reads back (`0.1`, `1.0e10`); decodes as a double-float. NaN and infinity have no wire form |
| ratio | `{"$ratio":[numerator, denominator]}`, each an integer wire value |
| `T` | `true` |
| `NIL` (false, the empty list) | `null`; `false` also decodes to NIL |
| keyword | `{"$kw":"<name>"}` |
| other symbol | `{"$sym":"<package>:<name>"}`; uninterned: `{"$sym":"#:<name>"}` (decodes to a fresh uninterned symbol) |
| character | `{"$char":"<the character>"}` |
| proper list, not empty | array of wire values |
| dotted pair or improper list | `{"$cons":[car, cdr]}` |
| vector that is not a string | `{"$vec":[…]}` |
| anything else (a function, a hash table, an instance) | no wire form: `wire-encode-error`, reason `:no-wire-form`, restart `use-value` (another datum is encoded in its place) |

- **Names.** The wire name of a symbol, keyword or package is its name in lower case when the name has no lower-case character and does not start with `|`; else `|` followed by the exact name (`:value` is `"value"`, `:|Foo|` is `"|Foo"`). Decoding reverses it. `(wire-name keyword)` → the string; `(wire-keyword string)` → the keyword.
- **Decoding symbols.** A keyword is interned. Any other symbol must exist already, in a package that exists: a peer cannot make symbols or packages. One that does not exist is a `wire-decode-error`, reason `:unknown-symbol`, `wire-error-source` the `"package:name"` string, restart `use-value`.
- A JSON object that is none of the tagged forms, where a wire value is expected, is a `wire-decode-error`, reason `:malformed`.
- `(wire-value datum)` → a json-protocol tree; `(wire-datum tree)` → the datum. `(equal (wire-datum (wire-value x)) x)` holds for readable data built from the rows above (floats by `=`, an uninterned symbol by name).

**Ops** are arrays, one to one with the ops of ui-protocol and in the order the run made them:

```json
["create", 5, "ui-protocol:text", ["string", "0", "enabled", true, "visible", true, "a11y", null]]
["set", 4, "string", "1"]
["insert", 1, 5, 0]
["remove", 1, 5]
["destroy", 5]
```

The class of a `create` is the wire name of the class symbol with its package. Its props are a flat array of name and wire value, in the op's order. `(wire-op op)` → the tree; `(wire-op-datum tree)` → the op. Every op of every gallery program round-trips. A prop value with no wire form is the program's error: `wire-encode-error` from the code that committed, with `use-value`.

**Messages (wire version 1.0).** In Lisp a message is a plist `(:type TYPE key value …)` with keyword keys. `(encode-message plist)` → the text, with `type` first, then the required keys, then the optional keys, each group in the order of the tables below. `(decode-message text)` → the plist in that order whatever the text's order. `(wire-message-types)` → the table as data, `((TYPE :direction :to-run | :to-view | :both :required (keys) :optional (keys)) …)`, in the order of `protocol.json`. `(wire-reserved-types)` → `(:call :reply :cancel :module :bulk)`.

- An optional key is written only when it is there and not NIL. Three optional keys mean something by being there and are written also when null or empty: `rules` of a frame, `saw` of an event, `current` of a result.
- On decode an optional key that is null reads as absent, except those three; `queued` reads as absent when false. A key the type does not have is dropped.
- A text that is no JSON object, has no `type`, lacks a required key of its type, or has a value that does not decode is a `wire-decode-error` with reason `:malformed` (the source is the text). The closed sets are checked: a frame's `kind`, a link's `link`. Reasons and statuses are open sets: a name the receiver does not know decodes to its keyword.
- A type this version does not have (a reserved one too) decodes to `(:type "name")`, the type as a string and no other key. The caller answers it as the admission rules say.
- `encode-message` of a plist with no type or a type that is none of the table is a `wire-encode-error`. Keys that are not of the type are not written.

*View to run.*

| Type | Keys | Meaning |
|------|------|---------|
| `hello` | `versions` (the majors the view speaks); optional `view` (wire value: the id it wants or had), `class` (name), `root` (key path), `principal` (`[kind, name]` or a name string), `commit` (the commit the view has), `run` (the run id it last saw), `token` (string), `capabilities` (an object; an open set: `services`, `module`, `catalog`) | the first message on every channel |
| `events` | `events`: array of `{"id", "commit", "handle", "event", "payload", "queued", "saw"}`; `id`, `handle` and `event` are required, `payload` is an array of wire values | `ui-deliver`. Ids are positive integers that grow per view in the order of first sending; a retry keeps its id |
| `ack` | optional `commit`, `results` | the view has applied every frame up to `commit` and holds the result of every event with id up to `results` |
| `resync` | optional `commit` | the view asks for the frame from that commit; without it, for the tree |
| `facts` | `facts`: array of `[name, value]`, wire values; a null value retracts | `ui-set-view-fact` for each, in order |
| `bye` | | closed on purpose: `ui-detach-view` |

*Run to view.*

| Type | Keys | Meaning |
|------|------|---------|
| `welcome` | `version` (`[major, minor]`), `run` (the run id, a string), `view` (the id), `class`, `commit` (the run's commit); optional `root` | the answer to an accepted `hello` |
| `refused` | `reason`; optional `versions` (the majors the run speaks), `text` | the answer to a refused `hello`, or to anything sent before one. The run end closes the channel after it. Reasons in 1.0: `version`, `denied`, `token`, `ended`, `malformed`, `not-attached` |
| `frame` | `kind` (`tree`, `ops`, `end`), `commit`, `ops`, `seen`; optional `from`, `keys`, `rules` | one frame of UV. `from`: the commit the ops start after, absent for `tree`. `seen`: the highest event id of this view that the run had judged when it handed the frame over, 0 for none. `keys`: `[[handle, key], …]`, one pair for each `create` of the frame, in order. `rules`: the offline table (below), in every `tree` frame and in an `ops` frame when the table differs from the last one this view was sent |
| `results` | `results`: array of `{"id", "status", "reason", "text", "current"}`; `id` and `status` are required | one per event of an `events` message, in order. `text` and `current` are `ui-explain`'s for a refused event |
| `link` | `link` (`detached`); optional `reason` (`closed`, `ended`) | the run gave the view up. The run end closes the channel after it |

*Both ways.*

| Type | Keys | Meaning |
|------|------|---------|
| `restoration` | `entries`: array of `[key-path, [name, value, …]]`; optional `replace` | view to run: `ui-report-restoration`. Run to view: the record the run holds for the view id. In Lisp an entry is `(key-path . plist)`, the shape of `ui-restoration` |
| `ping`, `pong` | optional `n` | liveness. A `pong` echoes the `n` of its `ping` |
| `error` | `reason` (`unknown-message`, `malformed`); optional `of` (the type named), `text` | a notice. The connection goes on |

Example, the first frame of the conformance program (props shortened):

```json
{"type":"frame","kind":"tree","commit":1,
 "ops":[["create",1,"ui-protocol:window",["title","Conformance", …]],
        ["create",2,"ui-protocol:text-input",["name","name", …,"on-change",[{"$kw":"name"}], …]],
        ["insert",1,2,0], …, ["insert",0,1,0]],
 "seen":0,
 "keys":[[1,"w"],[2,"name"],[3,"save"],[4,"count"],[5,"ask"]],
 "rules":[{"handle":2,"event":"change","offline":"queue"},
          {"handle":3,"event":"click","offline":"block"},
          {"handle":5,"event":"click","offline":"queue"}]}
```

**The rules table** of a frame is `(ui-view-offline-rules run view)` as an array of objects `{"handle", "event", "offline"}`, in the table's order. It is the offline rule table for a view that cannot run Datalog. A later minor adds keys to the objects; a 1.0 view ignores them.

**Version rule.** A version is `major.minor`; this is 1.0. `(wire-versions)` → `((1 0))`.

- `hello` lists the majors the view speaks. The run picks the highest it speaks too and answers `welcome` with its own `[major, minor]`. With none in common it answers `refused`, reason `version`, with `versions`.
- Within a major a later minor only adds: optional keys, message types, reasons. A receiver ignores a key it does not know and answers a type it does not know with `error unknown-message` (`of` the type) and goes on. A change that a 1.0 end could not ignore is a new major.
- `make-wire-endpoint` and `make-wire-view` take `:versions` (majors, default `(1)`).

**Admission: which message, when.** What an end does with an inbound message depends on its state and the message's type. That table is a logic-protocol rule set, data as ui-protocol's event rules are, evaluated on `logic-protocol:*logic-backend*`. `(wire-admission-rules)` → a fresh list of `(logic-protocol:rule HEAD :- BODY …)` forms; `make-wire-endpoint` and `make-wire-view` take `:admission-rules`.

- Facts per message: `(:end :run | :view)`, `(:state STATE)`, `(:message TYPE)` for a type of the table, `(:known TYPE)` for each type that travels towards this end, `(:malformed)` when the text did not decode. A type the table lacks gives no `:message` fact.
- The rules derive `(:verdict RANK ACTION REASON)`; the lowest rank wins. Actions: `:handle`; `:notice` (send `error` with REASON, go on); `:refuse` (send `refused` with REASON and close); `:drop`. The reason of `:handle` and `:drop` is `:none`. The default rules use ranks 10 to 50; a program's rule with a lower rank overrides them.
- States. Run end: `:handshake` (before an accepted hello), `:attached`, `:closed`. View end: `:connecting` (hello sent), `:connected`, `:away`, `:detached`.
- `(wire-admission-table &optional rules)` → the resolved table, `((END STATE WHAT ACTION REASON) …)`: for each end, each of its states in the order above, each type in the order of the message table and then `:unknown` and `:malformed`; REASON is NIL for `:none`. 119 rows. It is the `admission` member of `protocol.json`.

| End, state | Message | Verdict |
|------------|---------|---------|
| run, `:handshake` | `hello` | handle |
| run, `:handshake` | malformed | refuse `malformed` |
| run, `:handshake` | anything else, known or not | refuse `not-attached` |
| run, `:attached` | a type that travels to the run, but `hello` | handle |
| run, `:attached` | `hello` (a second one on a channel) | notice `malformed` |
| run, `:attached` | a type that travels to the view only, or unknown | notice `unknown-message` |
| run, `:attached` | malformed | notice `malformed` |
| view, `:connecting` | `welcome`, `refused` | handle |
| view, `:connecting` | anything else | drop |
| view, `:connected` | a type that travels to the view, but `welcome` and `refused` | handle |
| view, `:connected` | `welcome`, `refused` | notice `malformed` |
| view, `:connected` | a type that travels to the run only, or unknown | notice `unknown-message` |
| view, `:connected` | malformed | notice `malformed` |
| run `:closed`; view `:away`, `:detached` | anything | drop |

A peer's bad message is never a condition on the UI thread. It is answered as data.

**The run end.**

| Name | Does |
|------|------|
| `(make-wire-endpoint run &key run-id authenticate versions admission-rules)` | → a `wire-endpoint` for RUN |
| `(wire-endpoint-run endpoint)`, `(wire-endpoint-run-id endpoint)` | the run; the run id, a string. The default differs between runs, also of one name. It is no secret |
| `(wire-accept endpoint channel)` | any thread → a `wire-connection` in state `:handshake` |
| `(wire-pump connection)` | UI thread → the number of messages handled: writes what is queued, handles every message now readable, writes again |
| `(wire-serve connection)` | → the connection. Starts a reader thread that hands each message to the run with `ui-run-enqueue-call`; frames the connection owes are written when they are made. For a run with a loop |
| `(wire-connection-state connection)` | `:handshake`, `:attached` or `:closed` |
| `(wire-connection-view connection)` | the view id, or NIL before the attach |
| `(wire-connection-capabilities connection)` | the hello's `capabilities` as a plist with keyword keys in name order, values wire values |
| `(wire-endpoint-connections endpoint)` | the connections not closed |
| `(wire-view-acked endpoint view)` | → the commit and the result id the view acknowledged last, as two values: NIL and 0 before any ack, NIL and NIL for a view the endpoint did not attach. Neither goes back |
| `wire-transport` | the `ui-transport` subclass. One per view id, kept across channels |

- **Attach.** An accepted `hello` goes through these steps in order.
  1. `authenticate`, a function of the hello plist, returns a principal `(kind name)`, a name string (the person of that name), `T` (accepted with no principal: the view gets the run's default, and the hello's own claim is not taken) or NIL: `refused token`. What the function returns wins over the hello's `principal`. Without the function the hello's `principal` is taken as it is, and the run's default when it has none. The token travels in `hello` only: never in a URL, a log, a `text` or a condition's report. An endpoint that faces a network must be given `authenticate`; without it every claim is trusted, which is right for a channel in one process or on loopback.
  2. The run has ended: `refused ended`.
  3. `view` names a view this endpoint attached, the run has not given it up, and `run` is absent or is this endpoint's run id: a **return**. It is allowed only when the principal equals `(ui-view-principal run id)`, else `refused denied`. A view id of the run that this endpoint did not attach (a headless view, a backend's page) is `refused denied`. The old channel of the view, if any, is closed with no message; a view that was still connected is away first (`ui-view-away`), so a second channel takes a view over. Then `(ui-view-back run id :commit N)` with the hello's commit, or without it the commit the view acknowledged last. The view keeps its class, root and transport; the hello's are ignored.
  4. Else a **new view**: `ui-attach-view` with the hello's `view`, `class`, `root`, the principal and a new `wire-transport`. A hello whose `run` is another run's id is always a new view, with an id of the run's choosing when the run has the one it names. `ui-view-denied` is `refused denied`; an id the run gave up is `refused denied` with a text that says the id is not used again.
  5. `welcome` is written before the frame that the attach or the return pushes. After that frame comes `restoration`, when the run holds a record for the id that is not empty. What the view noted while it was away reaches the run after that.
- **Frames.** `transport-frame` never blocks: the frame is encoded and queued, and written in order. `from` is the commit of the last frame handed to this view. An `:end` frame is `frame end`, then `link detached` with reason `ended`, then the channel is closed.
- **Link.** `transport-link :detached` (the program closed the view, the away timeout passed): `link detached` with reason `closed`, then the channel is closed. `:away` and `:connected` send nothing. A channel that reads `:eof` without a `bye`: `ui-view-away`. `bye`: `ui-detach-view`, and no `link` message follows it.
- **Events.** `events` → `ui-deliver` with the keys each event has, then `results`, with `ui-explain`'s `:text` and `:current` on each refusal. The `results` message is written before any frame made after the delivery: a view has the result of event N no later than the first frame whose `seen` is N or more.
- **Acks, the cap on remembered results** (UD decision 9). `ack results N`: the endpoint keeps N per view as a watermark. An event with an id at or below it is not delivered again; its answer is `{"id": …, "status": "refused", "reason": "acked"}`. At most once holds without the run remembering. `ack commit N` is kept for a return without a commit.
- **Resync.** `resync` → the frame that `(ui-resync run commit :view view)` answers, with `from` the commit asked when its kind is `ops`.
- **Restoration and facts.** `restoration` → `ui-report-restoration`; `facts` → `ui-set-view-fact` for each pair. An entry the run rejects is answered `error malformed`, and the run goes on.
- **Access.** The run's `:view-access` decides, as for any view: a read-only view's events are refused `denied`; `:none` is `refused denied` at the attach.
- **Errors.** Nothing a peer sends signals out of `wire-pump`. A `channel-send` that fails closes the connection and leaves the view away.
- A connection still in `:handshake` when the run ends is refused `ended` at its next pump.

**The view end.** `wire-view` is the reference view: what a view in another language implements, written once in Lisp. It uses the wire only, with no call into the run, and is the peer of the run end's tests.

| Name | Does |
|------|------|
| `(make-wire-view &key id class root principal token versions capabilities reports admission-rules)` | → a `wire-view`, link `:away`. CLASS defaults to `:full`. REPORTS: an alist of event and the prop it reports, as `((:change . :value))`; default none |
| `(wire-view-connect view channel)` | sends `hello`, with the view's id, commit and run id when it has them; link `:connecting` |
| `(wire-view-pump view)` | → the number of messages handled: everything now readable. A pump that applied a frame or took a result ends with one `ack` |
| `(wire-view-id view)`, `(wire-view-link view)`, `(wire-view-commit view)`, `(wire-view-run-id view)`, `(wire-view-version view)` | the id, the link, the commit, the run id and the version `(major minor)` of the last `welcome`; NIL before one |
| `(wire-view-tree view)` | the view's own tree, in the shape of `stack-ui-headless:ui-snapshot`: `((class key props children) …)` |
| `(wire-view-frames view &key clear)` | the frames applied, `(kind ops commit)` each, the ops as Lisp ops |
| `(wire-view-rules view)` | the offline table, `((handle event rule) …)` |
| `(wire-view-fire view key-path event &rest payload)` | the user acts on a node → a plist (rule 3) |
| `(wire-view-outbox view)`, `(wire-view-results view &key clear)`, `(wire-view-resend view id)` | the events that wait for the link; the results taken, as plists; an event sent again under its id |
| `(wire-view-note view key-path state)`, `(wire-view-restoration view)` | notes restoration state for a node (a plist; sent as `restoration`); the record the run sent last |
| `(wire-view-set-fact view name value)` | sent as `facts` |
| `(wire-view-close view)` | `bye`; link `:detached` |
| `(wire-view-refusal view)` | the last `refused` message as a plist, or NIL |

The rules a view follows. Each is a line of the specification, with a test or a script.

1. **Frames.** A `tree` frame replaces the tree. An `ops` frame is applied when its `from` is the view's commit. One whose `commit` is at or below the view's is dropped. Any other is dropped and the view sends `resync` with its commit, once until a frame applies. After a frame the view's commit is the frame's. `end`: applied; link `:detached`.
2. **No echo.** Applying an op never makes an event.
3. **Fire.** Connected: the next id, the view's commit, sent at once → `(:id N :status :sent)`. When REPORTS names a prop for the event, the view's tree takes the first payload value for it. Away: the offline table decides for (handle, event): `queue` → the outbox, `(:id N :status :queued)`; `drop` → `(:status :dropped)`; `block` → `(:status :blocked)`; no row: queue. A connected view that finds its channel closed when it fires is away first. No node at the key path: `wire-error`, reason `:missing`. A detached view: `wire-error`, reason `:detached`.
4. **Ops wait behind unacknowledged input** (O11). While an event that reported a prop of a node has no result, a value for that prop from a frame whose `seen` is below the event's id (a `set`, or the `create` of a tree frame) is recorded and not shown: `wire-view-tree` keeps the view's own value. A result `applied` drops what was recorded. A refusal shows it. A frame whose `seen` is at or above the id applies as usual.
5. **Link.** `:eof` on the channel, or a send that fails: link `:away`; the tree stays. `wire-view-connect` with a new channel says `hello` with `view`, `commit` and `run`.
6. **On return**, after `welcome` and its frame: `facts` (the last value per name) and `restoration` (the last state per key path) noted while away; then one `events` message with the events that were sent and have no result, under their ids, followed by the outbox in order with `queued` true.
7. **A new run** (O17). A `welcome` with a run id other than the one the view had: handles and commits of the old run mean nothing. The view takes the tree. Each event without a result gets the local result `(:id N :status :refused :reason :gone)`. Each outbox event is addressed again by the key path its node had in the old tree: a node of the same class at that key path in the new tree gets the event under its new handle, with no commit; else the event gets the local result `:gone`. Nothing is dropped without a result.
8. **Refusal.** `refused` signals `wire-refused` from `wire-view-pump`, with the restarts `continue` (the view stays `:detached`; `wire-view-refusal` has the message) and `use-value` (a new list of majors: the view says `hello` again at once when the channel is open).
9. **Acks.** One `ack` after the messages a view handled together, when a frame was applied or a result taken. `commit` is the view's commit; `results` is the highest id N such that the view holds a result for every id up to N, 0 for none. Both keys are always written.
10. **`link detached`** is final: link `:detached`. A view never sends `saw` in 1.0.

**Conditions.**

| Condition | Readers | Restarts |
|-----------|---------|----------|
| `wire-error` (an `error`) | `wire-error-reason`, `wire-error-text` | |
| `wire-encode-error` | `wire-error-datum` | `use-value` |
| `wire-decode-error` | `wire-error-source` | `use-value` for an unknown symbol |
| `wire-channel-closed` | `wire-error-channel` | |
| `wire-refused` (the view end) | `wire-error-versions` | `continue`, `use-value` |

Inside the run end a refusal is data.

**The conformance program** (`conformance-program`, in `ui-wire/conformance`). A run end in another language implements the same program to run the run scripts.

- Model: a name (a string, empty at first), a count (0), whether it is asking, whether the save handler is swapped.
- View: a `window` keyed `"w"`, title `"Conformance"`, with these children in order: a `text-input` keyed `"name"` (name `"name"`, the value the model's name, `:on-change (:name)`); a `button` keyed `"save"` (label `"Save"`, `:on-click :save`, or `:save-again` when swapped; enabled when the name is not empty); a `text` keyed `"count"` showing the count in decimal; a `button` keyed `"ask"` (label `"Ask"`, `:on-click :ask`); and, while asking, an `alert` keyed `"alert"` (text `"Sure?"`, `:on-close (:answered)`). Handles: window 1, name 2, save 3, count 4, ask 5, alert 6.
- Messages: `(:name S)` and `(:rename S)` set the name; `:save`, `:save-again` and `(:bump)` add 1 to the count; `(:swap)` swaps the save handler; `:ask` starts asking; `(:answered …)` stops it; `:quit` ends the run.
- Offline rules: `:block` for `:click` on `("w" "save")`.
- `(make-conformance-run &rest options &key run-id authenticate versions admission-rules &allow-other-keys)` → a headless run of the program and its endpoint, as two values. The other keys are `make-headless-ui`'s.

**The conformance suite.** Data files under `tests/conformance/`, JSON with LF line ends, static files of `ui-wire/conformance`.

- `protocol.json`: `wire`, `version`, `messages` (the message table), `reserved`, `reasons`, `admission` (the resolved table). A test holds it equal to what the functions return.
- `run/*.json`: 25 scripts for an implementation of the run end; the suite plays the view. `view/*.json`: 15 scripts for an implementation of the view end; the suite plays the run.

A script is `{"name", "end": "run" | "view", "about", "setup", "steps"}`. `setup` (optional) says how the end is made: for a run `view-access`, `token` (the run accepts only a hello with this token), `away-timeout`, `commit-history`; for a view `id`, `class`, `principal`, `token`, `versions`, `reports` (`[[event, prop], …]`). A step is one of:

| Step | Means |
|------|-------|
| `{"send": MESSAGE}` | the suite sends the message to the end under test. A JSON string is sent as it is |
| `{"expect": PATTERN}` | the next message from the end under test matches |
| `{"expect-none": true}` | nothing is waiting |
| `{"expect-closed": true}` | the end under test closed the channel |
| `{"do": OP, …}` | the harness does something outside the wire. Run: `message` (`message`, a wire value for the program), `advance` (`seconds`), `quit`. View: `fire` (`path`, `event`, `payload`), `resend` (`id`), `note` (`path`, `data`), `fact` (`name`, `value`), `close`. Both: `break` (the channel drops), `connect` (a new channel) |
| `{"state": {…}}` | the harness reports its state and the keys named match: `link`, `commit`, `run`, `view`, `outbox` (ids), `results`, `rules`, `values` (`[key-path, prop, value]` each), `missing` (key paths with no node) |

In a pattern `{"$any": true}` matches anything; `{"$bind": "x"}` matches and remembers; `{"$ref": "x"}` is the remembered value, also in `send`; `null` also matches a key that is not there; an array matches in full; keys the pattern leaves out are not compared.

| Name | Does |
|------|------|
| `(conformance-scripts &key end)` | → the pathnames of the scripts, of one end (`:run`, `:view`) or of both |
| `(run-conformance-script script &key harness)` | plays one script (a pathname, or a decoded script) → a report. Without HARNESS the reference end of this image is under test. The runner stops at the first step that fails |
| `(conformance-report-passed-p report)`, `(conformance-report-failures report)`, `(conformance-report-script report)` | whether it passed; the failures, `(:step N :expected … :got …)` each, steps counted from 0; the script's name |
| `(conformance-connect harness)` | generic function → the suite's end of a new channel to the end under test |
| `(conformance-break harness)` | generic function: the channel drops |
| `(conformance-do harness op step)` | generic function: a `do` step; OP is its name, a string, STEP the decoded step |
| `(conformance-state harness)` | generic function → the state, as a JSON object |
| `(conformance-settle harness)` | generic function: the end under test handles what it has been sent |
| `(conformance-close harness)` | generic function, called when the script is over. The default does nothing; the reference run harness stops its run |

The scripts. Run end: `attach-tree`, `events-results`, `at-most-once`, `ack-watermark`, `ops-frames`, `empty-frame`, `resync`, `break-return`, `queued-stale`, `end-frame`, `version-refused`, `not-attached`, `unknown-message`, `malformed`, `second-hello`, `denied`, `denied-attach`, `token`, `restoration`, `facts`, `bye`, `away-timeout`, `other-run`, `return-principal`, `take-over`. View end: `hello`, `tree-then-ops`, `gap-resync`, `fire-ack`, `away-outbox`, `return-replay`, `new-run`, `held-set`, `no-echo`, `end`, `refused-version`, `unknown-message`, `connecting-drop`, `link-detached`, `reports`.

**The differential test.** A wire view over a memory channel and a headless view of the same class on the same run: after every step of a session (events from each, program messages, a drop and a return of both) their trees are equal, and the same event gets the same result. The headless view is the reference.

**Relation to ui-spec.** ui-spec 0.1.0's own suite was run on ui-protocol 0.7.0 with spec-protocol 0.2.1 (2026-12-25): 29 tests passed, every frozen trace conforms, and the fresh-simulation test was skipped because quint was not installed. No `spec-test` is part of this contract all the same. ui-spec exports its driver (`make-headless-driver`, `driver-run`, `driver-view`, `driver-stop`) and no way to replay the traces through another kind of view: the step mapping, the desk program and the attach are internal and call the headless view. A wire driver would be a private copy of them. The differential test carries the weight until ui-spec has that seam.

### UW contract decisions

| # | Decision | Instead of / why |
|---|----------|------------------|
| 1 | The wire is a layer of its own, in its own repository `egao1980/ui-wire`, on ui-protocol's exported names only (open question 20) | A part of ui-protocol. The run engine does not need JSON, channels or a second implementation of a view; a backend and a view in another language need exactly these. The public interface was enough for all of 1.0 but what is listed under "must add" |
| 2 | JSON, through json-protocol only, on any backend | A private encoder, or a pin on jzon. ui-wire depends on json-protocol and not on a backend system: the built-in backend writes the same text, and a program that loads jzon gets jzon |
| 3 | One value table, with tagged objects (`$kw`, `$sym`, `$int`, `$ratio`, `$char`, `$cons`, `$vec`) | Printed Lisp in strings. A view in another language reads values without a Lisp reader; a string stays a string |
| 4 | Fixed positions are plain names; everything else is a wire value | Tagging every keyword. `"kind":"tree"` is what a non-Lisp view expects; a handler or a payload keeps its exact Lisp value |
| 5 | A peer cannot make symbols or packages; keywords are interned | Interning what arrives. A symbol table that grows with input is a leak and a way into the image |
| 6 | Ops are arrays, one to one with ui-protocol's, props as a flat array | Objects per op. The order of props is kept and the frame is short |
| 7 | Node keys travel in the frame's `keys`, a pair per `create` | Keys inside the `create` op, as the draft's example had. ui-protocol's `create` has no key; keeping the ops one to one keeps `wire-op` a mapping, and a view needs the keys for O17 and for restoration |
| 8 | The message set of 1.0: fifteen types; `call`, `reply`, `cancel`, `module`, `bulk` reserved | Fewer with flags. Each type has one meaning and one direction, but `restoration`, `ping`, `pong`, `error` |
| 9 | A message is written with `type`, the required keys, then the optional keys, in the table's order | The order of the plist. The conformance scripts compare decoded messages, and the Rove tests compare exact text: one order makes both possible |
| 10 | `restoration` is one type both ways, with `entries` | Two shapes (`entries` up, `record` down). One encoder, one table row |
| 11 | An optional key is absent, not null; `rules`, `saw` and `current` are the exceptions | Null and absent as two meanings everywhere. An empty offline table, a value seen as NIL and a current value of NIL are real values |
| 12 | An unknown type decodes to `(:type "name")`; reasons and statuses are open sets; a frame's kind and a link's state are closed | An error for an unknown type. A later minor's message must reach the admission rules, which answer it; and a name from a peer is not interned as a type |
| 13 | Version: majors in `hello`, the highest in common, minors only add | A single number compared for equality. A 1.0 view keeps working on a 1.3 run |
| 14 | Admission is logic-protocol rules, data, with a resolved table of 119 rows in `protocol.json` | A `cond` over states and types (rule **rules-and-logic**). A program can change a verdict with a rule; a view in another language reads the table |
| 15 | The channel is a seam of four generic functions; a memory pair and JSON Lines over streams are built in | A socket in ui-wire. Each transport's system owns its channel class; the wire is the same over all of them |
| 16 | One `wire-transport` per view id, kept across channels | One per connection. `ui-view-back` keeps the view's transport, so a returning view is the same view to the run |
| 17 | A frame carries `from` and `seen` | The commit alone. `from` lets a view see a gap without counting; `seen` is what O11 needs |
| 18 | Acks are a watermark at the endpoint: an id at or below it is answered `acked` and not delivered | Forgetting the results inside the run, which ui-protocol does not export. The watermark is exact and needs nothing of the run; the run's memory still grows until it can forget |
| 19 | A return is for a view this endpoint attached, with the same principal, on the same run | Any id the run has. A page must not take over a headless view or another person's view; a hello that names another run's id is a new view (O17) |
| 20 | `authenticate` takes the hello and returns a principal, a name, `T` or NIL; the token is in `hello` only ([ui-backend-webview#1](https://github.com/egao1980/ui-backend-webview/issues/1)) | A token in the URL. A URL is logged and shared. Without `authenticate` the claim is trusted: stated, and right only off the network |
| 21 | The offline rules are objects `{"handle", "event", "offline"}` | Triples. A later minor adds the target prop and a rate rule as keys |
| 22 | Of [cl-stack#1132](https://github.com/egao1980/cl-stack/issues/1132) the wire takes restoration both ways and fact reports | The hand-off push. A record given to a view by a hand-off reaches the backend only (`backend-view-restoration`), not a transport: the view gets it at its next return |
| 23 | On a return the run sends the record it held when the view came back; what the view noted while away arrives after | Merging first. The run's record is what the hand-off left; the view's own notes are newer and it has them |
| 24 | O11 is in: a value is held behind an event without a result, dropped when the event is applied, shown when it is refused | The draft's rule (shown when a frame with `seen` at or above the id arrives). After `applied` the view's value is the run's; showing the held one would put back an older value |
| 25 | A view names the prop an event reports with `:reports` | Reading it from the offline table, which does not have it. A 1.0 view therefore never sends `saw` and does not coalesce queued value changes |
| 26 | O17 is in: the run id in `welcome` and `hello`; a new run re-addresses the outbox by key path and class | Dropping the outbox. Every event gets a result, some of them local (`gone`) |
| 27 | A gap is answered with one `resync`; a frame at or below the view's commit is dropped | A resync per frame. Frames already on the way would each start another |
| 28 | `link detached` has the reasons `ended` and `closed`; no `link` after a `bye` | A `timeout` reason. `transport-link` does not say why a view was given up |
| 29 | A refusal is a condition at the view end (`wire-refused`, with `continue` and `use-value`) and data at the run end | A condition on the UI thread for a peer's message |
| 30 | `wire-serve` hands messages to the run with `ui-run-enqueue-call` from one reader thread | A lock around the run. The run's own thread rule stays the only one |
| 31 | The conformance suite is JSON scripts with a small step language, a harness protocol of six generic functions, and one specified program | Tests in Lisp only. The issue asks for a suite any implementation runs; the Lisp ends pass the same files |
| 32 | No trace replay from ui-spec in this slice | A private copy of ui-spec's driver (see Relation to ui-spec) |
| 33 | **Deferred, with the reason.** O12 (rate rules), `saw` and coalescing of queued changes: the offline table lacks the target prop and the rate rule. View services (F14), O15 and `query`: ui-protocol has no call that waits for a view's answer. The module (UE) and the bulk channel: no need stated. The hand-off push: decision 22. Each has a reserved type or an optional key ready | None changes a 1.0 message |

What ui-protocol, the backends and ui-spec must add (issues to file; none is worked around in ui-wire):

- **ui-protocol:** the prop an event reports and a rate rule per handler, in `ui-view-offline-rules` or beside it (for `saw`, coalescing, O12; it replaces `:reports`); a way to forget the remembered results of a view's events up to an id (the cap of UD decision 9); a transport call when a hand-off gives a view a restoration record; a hook for the end of a run that does not need a view ([ui-protocol#37](https://github.com/egao1980/ui-protocol/issues/37)); view services and `query` (F14).
- **ui-backend-webview** ([#4](https://github.com/egao1980/ui-backend-webview/issues/4)): its page protocol as a `wire-channel` (SSE out, POST in) that speaks these messages, and the page as a view that passes `view/*.json`.
- **ui-spec** ([#2](https://github.com/egao1980/ui-spec/issues/2)): the wire in the model (acks and the watermark, `from` and `seen`, the run id); and a replay driver that is generic in how a view is attached and driven, so the frozen traces run over the wire.
- **The owners of transports** (ws-protocol, http): a `wire-channel` subclass each.

### Tests (slice UW)

113 tests in one package, `ui-wire/tests`. They use exported names only.

| Suite | Checks |
|-------|--------|
| `value-test` | each row of the value table both ways; names; floats; uninterned symbols; the round trip; what has no wire form and `use-value`; objects that are no tagged form; symbols and packages that do not exist; each op as its array; ops that are none; the ops of every gallery program |
| `message-test` | each message type as its exact text and back; the table as data; key order; unknown keys; null and absent; capabilities; an unknown type; what is no message; open reasons; encode errors |
| `admission-test` | the rules as data; the resolved table against the table above; rows by hand; a program's rule; an endpoint and a view that follow rules they were given |
| `channel-test` | a memory pair: order, both ways, close and `:eof`, a closed send, the timeout, two threads; a stream channel as JSON Lines |
| `endpoint-test` | the run id; attach, with id, class and root; `welcome` before the tree; `keys` and `rules`; `from` and `seen`; results with explanations; at most once; the watermark; resync; away on `:eof`; return with and without a commit; a return's class and root; the principal check; a view the wire did not attach; take-over; `authenticate` and the token; `:view-access`; versions; restoration and facts; `bye`; a view the program closes; the end, also for a pending handshake; nothing signals from the pump; a failed send; a prop with no wire form; `wire-serve` from a thread |
| `view-test` | each rule of the view end against a scripted peer: hello, welcome and tree, frames that fit and do not, no echo, fire, `:reports`, results and acks, resend, O11, away and the offline table, a closed channel, the return, a new run, `end`, `link detached`, refusal and its restarts, admission, notes and facts, close, no `saw` |
| `session-test` | a wire view against an endpoint: attach and follow; the offline story of the UD brief end to end; a queued event made stale by someone else; at most once across a broken link; a view that outlives its run; the end; a refused view; the differential test |
| `conformance-test` | the script files and their shape; every run script and every view script against the reference ends; the report; no run left behind; a harness that never answers and a wrong expectation, each named by its step; patterns; `protocol.json` against the functions; the conformance program; the options of the conformance run |
| `condition-test` | the types, the readers, the report; what the wire signals with which reason and restart; a refusal at the run end is a message |

### UW as built (ui-wire 0.1.0)

Published as `ui-wire` 0.1.0 on 2026-12-25 ([ui-wire#1](https://github.com/egao1980/ui-wire/pull/1)); 130 tests. Demo: [`harness/ui-wire`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-wire) in cl-stack-demos. No contract test changed between the contract and the release. A review after the run's verify added `tests/review-test.lisp` (17 tests, each written before its fix); what it added to the contract:

- **The display is no peer's view.** A `hello` whose `view` is `:display` is `refused denied` before any call into the run: under that id a peer was handed, and could replace, the display's restoration record ([ui-protocol#39](https://github.com/egao1980/ui-protocol/issues/39)).
- **Bounds.** `make-wire-endpoint` and `make-wire-view` take `:max-message-size` (characters of one message; default 1048576; NIL: none; anything else, 0 included, a `type-error`). A longer inbound message is malformed and is not decoded: refused in the handshake, an `error malformed` notice when attached. `make-stream-channel` takes `:max-line-length` (the same default): a longer line is given up at its first character too many and reads as a malformed message. A `$int` of more than 4300 characters (`json-protocol:*json-max-number-length*`) is a `wire-decode-error`. Encoding has no such bound.
- **A value with no wire form while a peer's message is handled** (the frame of an attach, a return or a resync; `current` in a result) does not signal out of `wire-pump`: the value travels as `null`, and `current` is left out. The program still gets its `ui-transport-error` where it commits.
- **`wire-serve`** decides by `ui-run-live-p`: a served channel that drops leaves the view away on a live run, and a served handshake is refused `ended` when its run has ended. Serving a connection twice starts one reader.
- **The endpoint forgets a view that is given up** (`bye`, closed by the program, the end, a timeout): `wire-view-acked` then answers `(values nil nil)`.
- **The script runner** reports an error of a harness method, a step it cannot play and a closed channel (`:got :closed`; silence stays `:got nil`) as the failure of that step, never as a condition. The `state` step's members are `link`, `commit`, `outbox` and `tree`; the README of ui-wire gives their shapes and how an end in another language plays the steps.
- **The team-solve run:** contract first (113 failing tests and the data files, sealed), plan, two proposals, solve, review, verify (exit 0). The repair step was not run: the status before it was 0, and its prompt then changes nothing; the review's findings went to the fix pass above.
- **The model-based replay** of ui-spec's traces over the wire is not in 0.1.0: ui-spec's driver was not generic in how a view is driven ([ui-spec#3](https://github.com/egao1980/ui-spec/issues/3); done in [ui-spec 0.2.0](#um-views-and-the-wire-ui-spec-020)). ui-spec 0.1.0's own suite passes on ui-protocol 0.7.0 (29 tests). The differential test (a wire view and a headless view on one run) is the check.
- **Filed:** [ui-protocol#39](https://github.com/egao1980/ui-protocol/issues/39) (the id `:display`), [ui-protocol#40](https://github.com/egao1980/ui-protocol/issues/40) (what the wire needs: forgetting results, the reported prop and a rate rule per handler, a transport call for a restoration record, an end hook, view services), [ui-protocol#41](https://github.com/egao1980/ui-protocol/issues/41) (the transport seam: a lost restart, attach after the end, undocumented values and order), [ui-backend-webview#6](https://github.com/egao1980/ui-backend-webview/issues/6) (the page protocol as a `wire-channel`), [ui-spec#3](https://github.com/egao1980/ui-spec/issues/3), [ui-wire#2](https://github.com/egao1980/ui-wire/issues/2) (the `use-value` hello against an endpoint that closes after `refused`, texts, backpressure, the attach decision as rules, channels on real streams).
- **Not run:** the suite on ui-protocol 0.8.0 (the demo ran on it); Linux and macOS; any Lisp but SBCL 2.6.11; no CI test leg. Quint was not installed, so no model check ran.

<a id="uf-contract-the-flutter-view-end"></a>

### UFL contract (the Flutter view end)

**Contract (slice UFL, 2026-12-25; the Dart side is built against a stand-in, the Lisp side is not).** This subsection and the two after it are the UFL contract ([cl-stack#1200](https://github.com/egao1980/cl-stack/issues/1200)): a Flutter (Dart) application that connects to a ui-protocol run over [ui-wire](#uw-contract) and shows the streamed tree with Flutter's own widgets. It is the first view end that is not Lisp. It is built on wire 1.0 (ui-wire 0.1.0), and maps the vocabulary of ui-protocol 0.9.0 over canvas-protocol 0.9.0 and of ui-layout 0.1.0. What it decided is in [UFL contract decisions](#UFL-contract-decisions). The owner's words it answers: "shall we add more backends - like the one behind Flutter?", then "Let's do both - widget streaming (A) and Impeller": this is A. Earlier words that still hold: "use full power of Lisp, datalog, sat etc"; "steer towards recomposable dynamic applications and AI agent interaction"; "use webassembly when needed only", "for example when UI is in browser".

The label: this slice is **UFL** (the lane's pick). It was first written UF, as the issue names it, but the roadmap's UF is `ui-protocol/forms`. The names `ui-flutter`, `ui_wire` and `ui_flutter` are the owner's ("yes").

This is not U5 (`ui-backend-rfw`). rfw replaces whole widget libraries and has no text field, no transport and no reconnect ([flutter.md](../research/flutter.md#2-how-others-ship-a-tree-to-a-thin-flutter-client)); UFL is the "one more implementer of the wire contract" that note's section 5 describes. It is not a `ui-backend` either: the run's display is whatever backend the program runs on (the headless one for a run that only has remote views), and the Flutter application is a view of that run.

**Where the code lives.** A new repository, `egao1980/ui-flutter`, with one version for everything in it (0.1.0 at the first release).

| Part | Language | Holds | Depends on |
|------|----------|-------|------------|
| `packages/ui_wire` | Dart, no Flutter | wire values and messages, the version rule, the admission table read from `protocol.json`, channels (memory pair, JSON Lines over streams, WebSocket), the view end (`WireView`), the conformance player and its harness | the Dart SDK only. The core uses no `dart:io`, so it runs in a browser; the WebSocket transport is picked by a conditional import (`dart:io`, or the browser's `WebSocket` through `dart:js_interop`). `test`, `lints` and `stream_channel` for development |
| `packages/ui_flutter` | Dart, Flutter | the node store, the catalog (class → widget builder), the `UiView` widget, events, view facts, restoration, the widget harness | `ui_wire`, the Flutter SDK (`material`); `flutter_test` for development |
| `app/` | Dart, Flutter | the shell: a connect screen and one `UiView`; the Windows, macOS and Linux desktops and the web, then Android | `ui_flutter` |
| `ui-flutter` (ASDF, at the root) | Lisp | `launch-shell` (starts the built shell on a listener's URL), the generator of the golden sessions and of `catalog.json`'s check, the Lisp harness that puts the Dart end under ui-wire's player | ui-wire 0.1.0 with `ui-wire/ws` ([ui-wire#3](https://github.com/egao1980/ui-wire/issues/3)), ui-protocol 0.9.0, `ui-protocol/gallery`, `ui-protocol/headless`, json-protocol, process-protocol, pathlib-protocol |
| `ui-flutter/tests` | Lisp | the Rove tests of [Tests (slice UFL)](#tests-slice-UFL) | the above, ui-layout 0.1.0, Rove, rove-fixtures |

- **No runtime dependency from pub.dev** in `ui_wire` and `ui_flutter` at 0.1.0. A node that needs a plugin (a native file dialog, opening a URL) is degraded until that plugin is decided on (decision 16).
- **Tested** with `dart test` (`ui_wire`), `flutter test` (`ui_flutter`; widget tests run on the host with no device and no display) and the ASDF test-op (`ui-flutter/tests`, with `cl-repo test`). The test-op is the one verdict: one of its tests runs the two Dart suites through process-protocol and holds their exit status, and fails when the toolchain is missing.
- **Versioned** by the `.asd` and the two `pubspec.yaml` files, which a test holds equal.
- **Published** means three things: the Lisp system `ui-flutter` on `ghcr.io/egao1980/cl-systems`, as every first-party system; a git tag `vX.Y.Z` on the repository, which is how a Dart project depends on the packages (a `git:` dependency with `ref` and `path`); and a GitHub Release on that tag with the built shell (a Windows zip; an Android APK from slice UFL5). Nothing goes to pub.dev for now (the owner: "not for pub.dev for now"). The web shell is a second file of the Release: the `build/web` directory, zipped.

**Toolchain** (surveyed, then installed on the owner's word, 2026-12-25). Flutter stable 3.50.4 with Dart 3.14.4 is unpacked at `D:\flutter`, with `PUB_CACHE` at `D:\pub-cache`; the archive's SHA-256 was held against the one in Flutter's releases file. `flutter doctor -v` passes for Windows desktop (Build Tools 2026, Windows SDK 10.0.26100.0) and for Chrome. A new project built for Windows, and for the web as JavaScript and with `--wasm`. The Android toolchain is not installed. The rows below are the survey as it was written.

| Target | Needs | On the Windows workstation |
|--------|-------|----------------------------|
| every target | the Flutter SDK, which brings Dart; Git for Windows | Git is there. The SDK is `flutter_windows_3.50.4-stable.zip`, 1 874 685 287 bytes, from `storage.googleapis.com/flutter_infra_release/releases/stable/windows/`. `C:` has 11 GB free and `D:` 259 GB: the SDK and `PUB_CACHE` go on `D:` |
| Windows desktop | Visual Studio 2019 or later, the IDE with "Desktop development with C++" or Build Tools with the C++ build tools workload, with the components "MSVC x64/x86 build tools" and "C++ CMake tools for Windows" (read from `flutter_tools`' `visual_studio.dart`) | Build Tools 2019, 2022 and 2026 are installed with the `VCTools` workload. Whether "C++ CMake tools for Windows" is among their components is not confirmed until `flutter doctor -v` runs |
| macOS desktop | a full Xcode; the Command Line Tools alone do not build it | built and run in CI, see [The desktop shells on macOS and Linux](#the-desktop-shells-on-macos-and-linux-ui-flutter-050) |
| Linux desktop | `clang cmake ninja-build pkg-config libgtk-3-dev` (Debian's names) | built and run in CI, the same section |
| Android | Android Studio (the docs' route), SDK Platform API 36, Build-Tools, Command-line Tools, Platform-Tools, Emulator, CMake, NDK; the SDK licences accepted; an emulator image with hardware acceleration, or a device with USB debugging | none of it is installed. JDK 17 is. Sizes and whether the command-line tools alone suffice were not confirmed |
| iOS | a Mac with Xcode, CocoaPods for plugins, an Apple ID for a device | not possible on this machine |
| web | nothing more than the SDK and a browser | a target (the owner). Chrome and Edge are installed. See "The web shell" below |

**The channel.** WebSocket, RFC 6455 over HTTP/1.1: one wire message per text frame.

- **Lisp side:** `ui-wire/ws`, a `wire-channel` over a ws-protocol connection and a listener that accepts connections for an endpoint ([ui-wire#3](https://github.com/egao1980/ui-wire/issues/3)). The server is the stack's own (`ws-protocol` 0.4.0 and later, `ws-backend-websocket-driver`); nothing third-party is added.
- **Dart side:** `connectWebSocket(uri)` behind `ui_wire`'s `WireChannel` interface (`send`, `receive`, `close`, `isOpen`, `isEof`, `onActivity`): `dart:io`'s `WebSocket` on the VM and the desktop, the browser's `WebSocket` on the web, chosen at compile time. It offers the subprotocol `ui-wire.1` (the lane's name; [ui-wire#3](https://github.com/egao1980/ui-wire/issues/3) settles it).
- The token travels in `hello` only, as UW decision 20 says: never in the URL, the command line or a log. `launch-shell` hands it to the desktop shell on standard input. A browser has no standard input: there the user enters it on the connect screen (see "The web shell"). A listener on a host that is not loopback needs `:authenticate` and should be `wss`, through cl-stack-ssl.
- Liveness is WebSocket ping and pong. The wire's `ping` is answered and never sent.
- `make-stream-channel`'s JSON Lines is the second channel of `ui_wire`: it carries the conformance run between the Lisp player and the Dart process, with no network.

**The web shell** (the owner: "focus on desktop / web shells first"; every choice below is the lane's reading until the owner has seen it).

- **Built** with `flutter build web --release` from the same `app/`. The application's code is compiled to JavaScript. This is the reading of "use webassembly when needed only": Flutter on the web has no renderer without WebAssembly (CanvasKit is a `.wasm` file in both build modes), so the renderer is the needed part. The application as WebAssembly (`--wasm`, the skwasm renderer) is not built until a measurement or the number rule below asks for it. Both modes built on this machine, and `ui_wire`'s tests pass in Chrome in both.
- **Self-contained.** By default a Flutter web build loads CanvasKit from Google's CDN and a text font from Google Fonts at run time. The shell is built with `--no-web-resources-cdn` and carries its font as an asset, so a page served on a loopback or an offline network asks no other host. Whether those two are all it takes on 3.50 is checked in slice UFL3.
- **Served** by the Lisp side from the same listener that accepts the WebSocket: the files of `build/web` under `/`, the wire under `/ws`. One origin, so there is no cross-origin rule to configure and the page derives the wire URL from its own. `serve-shell` in `ui-flutter` does it on what `ui-wire/ws`'s listener offers ([ui-wire#3](https://github.com/egao1980/ui-wire/issues/3)). A page served over `https` can only open `wss`.
- **The token.** Never in the URL, as on every target; that includes the fragment, which stays in the browser's history. A loopback listener without `:authenticate` needs none: that is the case `launch-shell :target :web` opens the default browser on. For a listener with `:authenticate` the user types or pastes the token on the connect screen. It is kept in memory and not written to the browser's storage.
- **Numbers.** In the JavaScript build Dart has one number type: `2.0` read from the wire is the integer 2, and a double with no fraction is written `2`. Widgets take `num`, and a run must take an integer where an event reports a real (a slider). Stated on [ui-wire#4](https://github.com/egao1980/ui-wire/issues/4). In the WebAssembly build numbers are exact.
- **View facts:** `platform` is `:web`. Whether the view's identity and outbox are stored in the browser is not decided.
- **Tested** on this machine with `dart test -p chrome` and `dart test -p chrome -c dart2wasm` (`ui_wire`) and the built page opened in a browser. `flutter test --platform chrome` does not work here: every suite stalls while loading ("Iframe JS Execution Stalled", then a three-minute timeout), so the widget tests run on the host only. An automated run of the built page is driven from Lisp through the stack's CDP support (the owner), in the Lisp-side tests.

**Tokens (a proposal by the lane, not built; the owner: "think of preshared token etc").** One model: a token is a credential the run issued, with a name, a principal, an expiry and a revoked flag; the run keeps its hash, never the token.

| Way to get one | What happens | Protects against | Does not |
|----------------|--------------|------------------|----------|
| **Preshared** | issued ahead of time (a function of ui-wire prints it once) and configured in the shell: the desktop shell reads it from standard input or from a file in the user's profile that only the user can read; a web page cannot keep a secret across visits, so it holds it in memory, or in the origin's session storage when the user asks; a phone keeps it in the platform's key store (later) | another machine or user attaching; a lost device after revocation | a process of the same user reading the file; a listener off loopback without `wss` |
| **Pairing code** | the run shows a short code, good once and for about two minutes, with tries counted; the shell sends it in `hello`; the run answers `welcome` with a new credential for that view, which the shell then holds as a preshared one | a long secret being typed, copied or left in a history; a code seen later is dead | someone who uses the code first: the real shell is then refused, which the user sees |
| **Typed** | the token is typed on the connect screen and kept in memory. Built | as preshared | the same |

The rule that a token is never in a URL stands. A pairing code is not a token: it may travel in the fragment of the URL `launch-shell :target :web` opens, which lets a listener with `:authenticate` open a browser shell with nothing typed.

What the run end needs: the attach decision as policy-protocol rules over facts (credential known, not expired, not revoked, principal allowed for the view class and root, loopback or `wss`), in the place of the hand-written chain ([ui-wire#2](https://github.com/egao1980/ui-wire/issues/2)); a credential store with issue, list and revoke; hashes through the stack's crypto and a constant-time comparison; `hello` with an optional `pairing`, `welcome` with an optional `credential` and `expires`, the refusal reasons `expired` and `revoked`: optional keys, so wire 1.1. **Recommended:** the pairing code on top of the one credential model, typed entry kept as the fallback.

**The view end in Dart** follows "The view end" of the UW contract rule by rule (frames, no echo, fire, ops behind unacknowledged input, link, the return, a new run, refusal, acks, `link detached`), and takes its admission verdicts from `protocol.json`'s table. `WireView` has the reference view's surface under Dart names: `connect(channel)`, `pump()`, `fire(keyPath, event, payload)`, `resend(id)`, `note(keyPath, state)`, `setFact(name, value)`, `close()`, and the getters `link`, `commit`, `runId`, `viewId`, `tree`, `rules`, `outbox`, `results`, `restoration`, `refusal`. A refusal is a result the caller reads, with `retry(versions)` in the place of `use-value`.

Wire values in Dart: a string, an `int` (a `BigInt` for `$int`), a `double`, `true`, `null`, a `List`, and one small class each for `$kw`, `$sym`, `$ratio`, `$char`, `$cons` and `$vec`. The view writes `null` for false. A view fact's value is never a double (a fact takes no float): sizes are integers or `$ratio`.

**From ops to widgets, without rebuilding the tree.** `ui_flutter` keeps a *node store*: handle → node, a node being its class, its key, its props and the handles of its children, with a listener list.

- A frame's ops are applied to the store in order, then every node an op touched notifies once: one Flutter frame per wire frame. A `set` rebuilds the one widget of that node. An `insert` or a `remove` rebuilds the parent's child list, whose children carry `ValueKey(handle)`, so Flutter keeps the element and the state of every child that stays.
- A node whose key in the frame's `keys` is a run key (`[{"$kw":"run-key"}, name]`) gets a `GlobalObjectKey`: a `remove` under one parent and an `insert` under another moves its element with its state (F1). Other nodes do not pay for a global key.
- A `tree` frame of the same run reuses the nodes whose handle and class it creates again, so a resync is not a reset (F4). After a new run (rule 7) nothing is reused; what the view noted by key path is applied again.
- Applying an op calls no handler: a controller is set under a guard, so no event is made (rule 2).

**The catalog and the degrade rule.** The catalog is a table from the class's wire name to a builder, and it is data too: `catalog.json` lists, per class, the widget, the props it reads, the events it fires and its role. A program adds or replaces an entry (`UiCatalog.register`). The view sends the names as `capabilities.catalog` in `hello`.

1. A class in the catalog: its builder.
2. A class that is not, with children: a vertical stack of its children. So an unaware end shows a stack for `constrained`, as the roadmap asks, with no entry for it.
3. A class that is not, without children: a placeholder with the first string among its props `label`, `text`, `string`, `title`, `alt`, else the a11y label, else nothing in a release build and the class name in a debug build.
4. A prop the builder does not know is ignored. An event the node has no handler for is never fired. Nothing a run sends makes the view throw.
5. The ancestry of an unknown class (a subclass of `button` should be a button) needs the wire: [ui-wire#4](https://github.com/egao1980/ui-wire/issues/4).

**The mapping.** Class names are `ui-protocol:NAME` on the wire. Every node also reads the common tail and the extension props (second table). Prop names are this brief's; `catalog.json` is held against recorded frames (see the tests), which is what pins the lists. The slice says when a class leaves rule 2 or 3.

| Class | Flutter widget | Props read | Events fired (payload) | Slice |
|-------|----------------|-----------|------------------------|-------|
| `window` | the view's surface: a `Scaffold` whose title is the window's; a second root is a page of the view's own window switcher | title; the size and state props are ignored on a surface the program cannot size | `close` (the view's close control or back at the root), `resize` (width height, when the surface's size settles), `focus` (the application gains or loses focus) | UFL2 |
| `stack` | `Column` or `Row` with spacing | direction, gap | | UFL2 |
| `grid` | rows of equal cells | columns | | UFL2 |
| `card` | `Card` with a title line and a footer | title, footer | | UFL2 |
| `details` | `ExpansionTile` | summary, open | `toggle` (open-p) | UFL2 |
| `fieldset` | a bordered group with its legend | legend | | UFL2 |
| `tabs` | `TabBar` over the active pane | tabs, active | `select` (the tab's key) | UFL2 |
| `code-block` | selectable monospace text, scrolling sideways | text, language | | UFL2 |
| `kv-list` | a two-column `Table` | pairs | | UFL2 |
| `badge` | a small tinted label | text, status | | UFL2 |
| `table` | `DataTable` with a sort arrow and a pager | rows, columns, sort, page, page-size, caption; selection-mode, selected | `sort` (`"name"` or `"-name"`), `page`, `activate` (row index), `select` (the list of indices) | UFL2; selection UFL4 |
| `form` | a group; submitting collects the fields below it by name | | `submit` (the field plist) | UFL2 |
| `text-input`, `textarea` | `TextField` (multi-line for `textarea`) | name, label, value, placeholder, required, error | `change` (string), `submit` (string; Enter in `text-input`) | UFL2 |
| `number-input` | `TextField` with the number keyboard | as `text-input` | `change` (the string as typed) | UFL2 |
| `date-input` | a field that opens the date picker | as `text-input` | `change` (ISO date string) | UFL2 |
| `checkbox` | `Checkbox`, tristate for `:mixed` | checked, label | `change` (boolean) | UFL2 |
| `select-input` | `DropdownMenu` | options, value | `change` (value string) | UFL2 |
| `submit-button`, `button` | `FilledButton`, `ElevatedButton` | label | `click` | UFL2 |
| `text` | `Text` | string | | UFL2 |
| `menu-bar`, `menu`, `menu-item`, `menu-separator` | `MenuBar` with `SubmenuButton` and `MenuItemButton` on a wide surface, one menu button on a narrow one; a context menu is a `MenuAnchor` | label, items, shortcut, checked, kind | `click`; `open` (the key path the menu was opened on) | UFL2; context menus UFL4 |
| `dialog` | a modal barrier and a `Dialog` in the window's overlay, shown while the node is there | title, modal, dismiss | `close` (Escape, back, the close control; a tap outside at `:any`). The view never closes it itself | UFL2 |
| `alert` | `AlertDialog` in the same overlay, a button per pair | text, title, kind, buttons | the button's handler; `close` | UFL2 |
| `collection` | `ListView.builder` over `total`, a placeholder for a row outside the window | total, offset, indices, gap, direction | `range` (offset count) as the list scrolls | UFL2 |
| `chart`, `drawing-view` | a placeholder with the title and the description | title, description | | later (U4 and the Impeller lane) |
| `file-chooser` | a panel that says the view cannot choose files of the run's machine, with a cancel button | title | `cancel` | later (a path source, [ui-protocol#12](https://github.com/egao1980/ui-protocol/issues/12)) |
| `tray` | nothing | | | not mapped |
| `heading` | `Text` in the headline style of its level, a header to assistive technology | text, level | | UFL4 |
| `separator` | `Divider`, `VerticalDivider` | orientation | | UFL4 |
| `progress` | `LinearProgressIndicator`, indeterminate with no value | value, max, label | | UFL4 |
| `image` | `Image.network` for a URL; the alt text for an asset name ([ui-wire#4](https://github.com/egao1980/ui-wire/issues/4)) | source, alt, width, height | | UFL4 |
| `icon` | `Icon` from a table of names; the label for a name it lacks | name, label | | UFL4 |
| `link` | underlined text that can be tapped; the href shows as a tooltip and is not opened (decision 16) | label, href | `click` | UFL4 |
| `item-list` | a column with bullets or numbers | ordered | | UFL4 |
| `toolbar`, `status-bar` | a row in a bar | label, orientation | | UFL4 |
| `scroll` | `SingleChildScrollView` with its controller | direction, label | | UFL4 |
| `split` | two panes and a divider that drags | direction, position | `change` (position, 1 to 99) | UFL4 |
| `slider` | `Slider` | value, min, max, step | `change` (a number) | UFL4 |
| `switch` | `Switch` | checked | `change` (boolean) | UFL4 |
| `radio-group` | a column of radio tiles | options, value, legend | `change` (value string) | UFL4 |
| `popover` | an `OverlayPortal` that follows its anchor | anchor, dismiss | `close` | UFL4 |
| `option` | `ListTile` | label, description | | UFL4 |
| `listbox` | `ListView.builder` with selection | collection's; label, selection-mode, selected | `select` (the list of keys), `activate` (the row's key), `range` | UFL4 |
| `tree`, `tree-item` | one `ListView.builder` over the flattened items, indented by level, with an expander | collection's; label, expanded, selection-mode, selected | `toggle` (expanded-p), then `range` for a lazy item; `select` (key paths), `activate` (key path) | UFL4 |
| `combobox` | a text field with a list of options below it | the input props, collection's; text, free | `change` (the option's key, or the text), `search` (the text typed) | UFL4 |
| `ui-layout:constrained` | a stack (rule 2) until rectangles reach the view ([ui-layout#4](https://github.com/egao1980/ui-layout/issues/4)); then `CustomMultiChildLayout` set from the solved rectangles | constraints (not read by a view that does not solve) | | later |

`choose` is never on the wire: the run mounts the chosen node.

| Prop, on every node unless said | Flutter |
|------|---------|
| `enabled` | a disabled control (no callbacks); a container passes it down |
| `visible` | not built when false |
| `a11y` | `Semantics`: `:label` its label, `:description` its hint, `:live` a live region, `:hidden` `ExcludeSemantics`, `:merge` `MergeSemantics`, `:secret` an obscured field, marks in a `textarea` (0.6.0) |
| `read-only`, `description`, `error`, `required` (inputs) | `readOnly`, the helper text, the error text, a mark on the label |
| `tooltip` | `Tooltip` |
| `context-menu` | a secondary click or a long press shows that menu at the node and fires the menu's `open` |
| `busy` | a progress ring over the node; nothing is refused by the view |
| `drag`, `on-drop` | `Draggable` (a long press on touch) and `DragTarget`; `drop` (payload position key). The source's handle cannot travel in 1.0 ([ui-wire#4](https://github.com/egao1980/ui-wire/issues/4)) |
| `initial-P` (view-owned props) | the widget starts at the value and owns it; each change is noted in the restoration record under the node's key path with the prop as the key, and the event is fired when the node has the handler |

**Text input and IME.** A text field's controller belongs to the node's widget state.

- The user's change fires `change` with the whole text, and the wire view takes it as the node's value (the catalog names `value` as the prop `change` reports, in the place of `:reports`).
- A `set` of the value from a frame is held while an event of this node has no result (rule 4, in `ui_wire`), and in the widget also while the field is composing (`TextEditingValue.composing` is valid): it is applied when the composition ends. A value equal to the field's text is not written, so the caret stays.
- A value that is written keeps the selection, clamped to the new length. The caret is noted as `caret` in the restoration record when the field loses focus.
- Wire 1.0 has no rate rule (UW decision 33): each change is one event.

**Focus.** Each control that takes input has a `FocusNode`; the order is Flutter's reading order over the tree as it is shown. The key path of the focused node is noted as `focus` on the window's entry of the restoration record, and applied on a return and after a new tree. The program cannot move a view's focus in wire 1.0: the `focus` command reaches the display's backend only ([ui-protocol#49](https://github.com/egao1980/ui-protocol/issues/49)).

**Accessibility.** Flutter's own widgets give their roles, states and actions to the platform (UI Automation on Windows, TalkBack, VoiceOver); the catalog adds what the class knows and the widget does not: a heading's level, a group's label, a progress value, the row index and the total of a collection. `catalog.json` names the role per class, and a Lisp test holds it equal to ui-protocol's role for a node of that class. Widget tests read the semantics tree (`ensureSemantics`, `matchesSemantics`) and run Flutter's guideline checks (labelled tap targets, target size, text contrast) on every golden session. A screen reader was not run against anything: that check is manual, as open question 1 of this brief already says for the other backends.

**Events, results and the link.**

- A gesture becomes `WireView.fire` with the node's key path. The status decides what the widget shows: `sent` and `queued` nothing more, `blocked` and `dropped` a short notice.
- A refused event with a `text` shows that text at the node; with `current` the widget takes that value. A local `gone` shows the notice that the action was lost.
- While the link is `away` the view keeps its tree, shows a banner, and disables each control whose rule in the offline table is `block`. `detached` after `end` or `link detached` replaces the tree by a closed page.
- A refused `hello` shows the reason and, for `version`, the versions the run speaks.

**View facts.** Reported at the attach and when they change, as keywords with constants for values: `width` and `height` (logical pixels of the surface, integers), `theme` (`:light`, `:dark`), `pointer` (`:fine`, `:coarse`), `keyboard` (true when there is a hardware keyboard), `platform` (`:windows`, `:android`, …), `text-scale` (a ratio). Sizes are sent when a resize settles. Content sizes for `constrained` (`layout:PATH:WHAT`) are not reported until [ui-layout#4](https://github.com/egao1980/ui-layout/issues/4) says who reads them.

**Restoration.** The view notes, per key path: `scroll` (x y) of a `scroll`, `scroll-index` of a collection, `caret`, `focus`, and each view-owned prop. A note is sent as `restoration` when the gesture ends (a scroll that stops), not per pixel. The record the run sends is applied to the nodes that are there and kept for those that come later.

**The offline outbox** is `ui_wire`'s, as the wire's rules 3, 6 and 7 say: events queue in order while the link is away, a return replays them, a new run addresses them again by key path. From slice UFL5 the view's identity (view id, run id, commit), its outbox, its noted facts and its record are also written to the application's own storage when they change, so a phone that kills the application returns as the same view. The tree is not stored: the return brings it.

**Windows and overlays.** One Flutter view shows one `window` root at a time. The others are listed in a switcher the view owns. `dialog`, `alert`, `popover` and menus are entries in that window's overlay, mounted and removed by ops, never by a route the view pops on its own. Several native windows on the desktop wait for Flutter's windowing API to reach the stable channel; its state in 3.50 was not confirmed.

**Recomposition and agents.** `UiView` is a widget: an application places several, each on its own connection, each with a `root` key path (a subtree view of UV) and its own catalog. A Flutter application is then composed of parts of one run or of several runs, and a part can be replaced while it runs. An agent needs nothing in Flutter: it reads and acts on the run (`ui-tree`, `ui-act`), and the Flutter view shows the commits like any other.

**Replaying the conformance scripts.** `tests/conformance/` of ui-wire is copied into `packages/ui_wire/test/conformance/` at the pinned ui-wire version, with a manifest of SHA-256 sums that a Lisp test holds against the files of the installed ui-wire.

- **The Dart player** (`ui_wire`, `dart test`) does what ui-wire's README section "Running the scripts against an end in another language" says, patterns included, over a memory channel in one isolate. Settling is draining the event queue. It plays the 15 `view/*.json` scripts and reports the first failing step by its index.
- **The harness** is an interface with two implementations. `WireViewHarness` calls `WireView` for each `do` (`fire`, `resend`, `note`, `fact`, `close`, `break`, `connect`) and answers `state` from its getters. `WidgetHarness` (`ui_flutter`, `flutter test`) pumps a `UiView` and performs a `fire` as the gesture the catalog names for that class and event (a tap, entered text, a drag); its `state` is the same wire view's, plus the check that each visible node has a widget.
- **The Lisp player against the Dart end.** `ui-flutter`'s harness class implements the six generic functions of `ui-wire.conformance` for a Dart process (`dart run ui_wire:conformance_harness`). Standard input and output carry one JSON document per line: `{"wire": TEXT}` for a wire message, `{"ctl": …}` for what is outside the wire (make with a setup, connect, break, a `do` step, settle and its answer, state and its answer, close). `run-conformance-script … :harness` then plays the same 15 files from the Lisp side.

**Golden sessions.** The 15 scripts use four classes. The generator in `ui-flutter` runs a gallery program with its script on a headless run with a wire view and writes the session in the same step language: `send` for each frame and result, `do fire` for each gesture, `expect` for the `events` message, `state` for the values. Sessions: the programs of `(gallery-names :all t)`, `:vocabulary`, `:selection`, the two of `(gallery-names :tools t)`, and ui-layout's `:workbench` and `:dialog`. Both Dart harnesses play them. The generator belongs in ui-wire ([ui-wire#4](https://github.com/egao1980/ui-wire/issues/4)).

**What a Lisp-side test checks without Flutter.**

1. The copied conformance files are the pinned ui-wire's.
2. The golden sessions in the repository are what the generator writes now.
3. `catalog.json` covers the vocabulary: every class and every prop in the golden sessions is read by an entry or is listed there as degraded with its rule; every event an entry fires is one a recorded node has a handler prop for; every role equals ui-protocol's.
4. The versions in the `.asd` and the two `pubspec.yaml` files agree.
5. A Lisp `wire-view` over `ui-wire/ws` on a real loopback socket passes the session and differential tests of ui-wire: the channel the shell will use, with a Lisp peer standing in for it.
6. With the toolchain there: the Lisp player against the Dart harness, and the two Dart suites' exit status.

**Slices** (phase 2; team-solve, contract tests sealed first). Each ends with its tests green and its part of the demo.

| Slice | Delivers | Acceptance | Needs |
|-------|----------|------------|-------|
| **UFL0** | the repository; `ui-wire/ws`; the `ui-flutter` Lisp system with the generator, the golden sessions and an empty catalog check | checks 1, 2, 4 and 5 above | [ui-wire#3](https://github.com/egao1980/ui-wire/issues/3). No Flutter |
| **UFL1** | `ui_wire` in Dart: values, messages, channels, `WireView`, the player, the harness process | value vectors from Lisp, N of N agree; the message table and the 119 admission rows of `protocol.json`; 15 of 15 view scripts with the Dart player and 15 of 15 with the Lisp player; the golden sessions with `WireViewHarness` | the Flutter SDK (for Dart) |
| **UFL2** | `ui_flutter` for the classes marked UFL2, the look and text input first (the owner's order); the shell on Windows desktop; `launch-shell` | the golden sessions of the seven `(gallery-names)` programs, `:catalog` and the two tool windows with `WidgetHarness`; check 3 for those classes; semantics and guideline checks; the IME and held-value tests; the conformance program shown in the shell from a live run | UFL1; the Windows desktop toolchain |
| **UFL3** | the web shell: the build, `serve-shell`, the token on the connect screen, the self-contained page | the UFL2 sessions with `flutter test --platform chrome`; the built page names no other host (read from the build's files); a live run shown in Chrome and in Edge | UFL2; the listener of `ui-wire/ws` serving files |
| **UFL4** | the classes marked UFL4, the extension props, view-owned props, restoration notes | `:vocabulary` and `:selection` with `WidgetHarness`; check 3 for every class; a restoration round trip (note, drop, return, the record applied) | UFL2 |
| **UFL5** | Android: the build, the connect screen, the stored outbox, `wss` and the token | the shell built for Android and driven on an emulator by an integration test against a live run; a kill and a restart return as the same view with the outbox replayed | UFL4; the Android toolchain; cl-stack-ssl |
| later | `constrained` by rectangles; view services (`focus`, clipboard, a file dialog, opening a link); the drag source; native windows; iOS on a Mac | | [ui-layout#4](https://github.com/egao1980/ui-layout/issues/4), [ui-protocol#49](https://github.com/egao1980/ui-protocol/issues/49), [ui-wire#4](https://github.com/egao1980/ui-wire/issues/4) |

**Built so far, Lisp side** (2026-12-25): the channel. ui-wire 0.2.0 has `ui-wire/ws` ([ui-wire#9](https://github.com/egao1980/ui-wire/pull/9); its contract is the section below), on ws-protocol 0.9.0 and ws-backend-websocket-driver 0.12.0, which gained the server's choice of a subprotocol for it. Check 5 of the list above is ui-wire's own `ws-session-test`. A gallery program run in Lisp behind a `wire-listener` was shown in the built Windows shell (`ui_flutter_shell.exe --url=ws://127.0.0.1:7000/ws --connect`): Counter and Form drew, and the shell attached again by itself when the run was replaced. The demo `harness/ui-flutter` ([cl-stack-demos#485](https://github.com/egao1980/cl-stack-demos/pull/485)) has that as `serve-gallery`. Not built: the `ui-flutter` Lisp system (generator, golden sessions, catalog check, the Lisp player against the Dart harness, `launch-shell`), `serve-shell` and the web shell from a Lisp listener (they wait on static files, [middleware-protocol#6](https://github.com/egao1980/middleware-protocol/issues/6)), the CDP-driven page run.

**Built so far, Dart side** (2026-12-25, ui-flutter [#2](https://github.com/egao1980/ui-flutter/pull/2), [#3](https://github.com/egao1980/ui-flutter/pull/3), [#4](https://github.com/egao1980/ui-flutter/pull/4)): `packages/ui_flutter` has `catalog.json` for the 28 classes of the 0.7.0 vocabulary plus `link` and `file-chooser`, the store with a listener per node, a widget per node rebuilt only when its node changed, the degrade rule, view facts, the IME hold; 43 widget tests pass on the host. `app/` builds for Windows and the web; the built page and the built Windows executable each connected to a Dart stand-in on the loopback, showed a tree and sent events. **Provisional:** the catalog and the vocabulary tests are written from this brief and from the trees of ui-wire's suite, not recorded from a Lisp run; they do not show that the mapping conforms. Not exercised: a real run, `WidgetHarness` (the player is synchronous, gestures are not), `flutter test` in a browser, the two plugins against a real dialog or browser.

**Built first** (2026-12-25, [ui-flutter#1](https://github.com/egao1980/ui-flutter/pull/1)): the Dart half of UFL1. `packages/ui_wire` has the values, the message table, the view's 68 admission rows generated from `protocol.json`, the memory and WebSocket channels, `WireView`, the player and `WireViewHarness`. `dart test` passes 52 tests on the VM and 48 in Chrome, as JavaScript and as WebAssembly; the 15 view scripts pass on each. Not built: the JSON Lines channel, the harness process, the value vectors from Lisp, the Lisp player against the Dart end, the golden sessions. What the scripts made the Dart end carry that the contract did not name: a set of known packages (a `create` of a class in an unknown package is `malformed`, as `unknown-message.json` holds), stated on [ui-wire#4](https://github.com/egao1980/ui-wire/issues/4).

**Demo** (cl-stack-demos `harness/ui-flutter`, from UFL2): a gallery program run in Lisp and shown in the Flutter shell on the Windows desktop; an event and its result; a refused event with its text; the link dropped and the outbox replayed on the return, with the condition and restart of the Lisp side for a listener that cannot bind. The captured output is the Lisp side's transcript and the wire messages; a screenshot is added by hand.

### UFL contract decisions

*Owner* rows are the owner's words. *Lane* rows are the lane's reading where the owner did not speak; each is open until the owner has seen it.

| # | Decision | Whose | Instead of / why |
|---|----------|-------|------------------|
| 1 | A Flutter application is a view end over ui-wire that shows the tree with Flutter's own widgets | owner | "widget streaming (A)". Not rfw blobs (U5), not an A2UI bridge (UX), not a self-drawn backend (the Impeller lane) |
| 2 | Its own repository, `egao1980/ui-flutter`, holding two Dart packages, the shell and one Lisp system | lane | A directory of ui-wire. Dart code with its own toolchain and release artefacts does not belong in a Lisp system's repository; the workspace rule asks for a repository per first-party part |
| 3 | Published is the Lisp system on GHCR, a git tag for the Dart packages and a GitHub Release with the shell; not pub.dev for now | owner for pub.dev ("not for pub.dev for now"), lane for the rest | GHCR cl-systems holds Lisp systems. A pub.dev package is permanent and needs an account: the owner's call |
| 4 | `ui_wire` has no Flutter in it, depends on the Dart SDK only, and keeps `dart:io` out of its core | lane; the web target makes the last part necessary | One package. The wire end is then tested with `dart test`, reused by a command-line tool or a server, and has no third-party code to audit |
| 5 | The channel is a WebSocket. At the Lisp side it is the stack's own WebSocket support (ws-protocol and its stack backend over the stack's HTTP and event backends), through its public API; what that lacks is fixed in its owner first. At the Dart side `dart:io` or the browser's, by a conditional import | owner for the Lisp side ("make sure to use our cl-stack websocket support"), lane for the Dart side | A raw socket with JSON Lines (no framing a proxy or a phone network passes, no TLS story), or SSE with POST (ui-backend-webview's, two connections). Own stack first: the stack has the server |
| 6 | The Lisp channel is `ui-wire/ws`, a secondary system of ui-wire | lane | UW decision 15 says the transport's system owns the channel; ws-protocol depending on ui-wire is the wrong way round, and a repository for one class is too much |
| 7 | The web is a target, next to the Windows desktop. The application is built as JavaScript; only Flutter's renderer is WebAssembly | owner for the target ("focus on desktop / web shells first"), lane for the build mode | The lane first read "use webassembly when needed only" as no web target; the owner overruled that. `--wasm` for the application's code stays off until something needs it |
| 7a | The web shell is served by the Lisp listener on the wire's own origin, asks no other host, and takes a token on its connect screen only | lane | A separate static server (two origins), the CDN defaults (no offline use), a token in the URL or its fragment (UW decision 20) |
| 8 | Widgets are rebuilt per node from a store keyed by handle; a global key only for run-keyed nodes | lane | Rebuilding the widget tree from the root per frame (simple, loses nothing with keys, but costs the whole tree per `set`), or a global key on every node |
| 9 | An unknown class with children is a stack, an unknown leaf a placeholder; nothing throws | owner for `constrained`, lane for the rule | "an unaware end shows a stack for `constrained`". One rule serves every class to come |
| 10 | The mapping is data (`catalog.json`), held against recorded sessions from Lisp | lane | A table in Dart code only. Rules and tables as data (decision 26); the Lisp side can then test a Dart end it cannot run |
| 11 | The conformance scripts are replayed twice: by a player in Dart, and by ui-wire's player through a harness process | lane | One of them. The Dart player needs no Lisp and runs with every `dart test`; the Lisp player proves the two implementations of the step language agree |
| 12 | One `window` root per Flutter view; its size and state props are ignored where the program cannot size the surface; `resize` reports the surface | lane | Refusing a program with two windows. Stated on ui-protocol as a question ([ui-protocol#49](https://github.com/egao1980/ui-protocol/issues/49)) |
| 13 | A held value also waits for the end of an IME composition | lane | Writing into a composing field, which loses the composition |
| 14 | Layout constraints are solved in Lisp and the view is sent rectangles; until that exists `constrained` is a stack | owner, lane's reading | "use full power of Lisp, datalog, sat etc". A Cassowary in Dart would be a second solver that must agree with the first |
| 15 | The view's identity and outbox are stored on the device from UFL5 | lane | A phone ends applications at will; "offline capable" (decision 21) that loses the outbox with the process is not |
| 16 | Two plugins from pub.dev, pinned: `url_launcher` 6.3.3 opens a link, `file_selector` 1.1.0 answers a `file-chooser`; nothing else from pub.dev at run time. A link opens `http`, `https` and `mailto` only; a browser view shows a `file-chooser` with cancel only, since a page never learns a path | owner for the plugins ("use link and file plugins"), lane for the scheme list and the browser form. Was: no plugin, both degraded | `file_selector` and `url_launcher` (both flutter.dev). Each is native code per platform; they come with view services |
| 17 | Material widgets, with the platform's light or dark theme | lane | Cupertino on iOS, or a design of our own. How it looks is the view's; a program can replace catalog entries |
| 18 | Windows desktop and the web first, Android after those, iOS when a Mac builds it | owner ("focus on desktop / web shells first"; Android "not now") | The issue: "mobile targets as far as this machine allows" |

Open for the owner:

1. **Material.** Flutter 3.50 marks `package:flutter/material.dart` deprecated in favour of the pub.dev package `material_ui` (its own project template depends on it). `ui_flutter` uses the copy still in the SDK and silences the notice. Moving needs `material_ui` approved.
2. **`ui-wire/ws`** inside ui-wire (decision 6), or its own repository. Not answered: inside ui-wire stands.
3. **The stored outbox** (decision 15): on by default, or only when the shell is asked; and whether a browser stores it at all.
4. **The web shell** (decisions 7 and 7a): JavaScript for the application's code; served by the Lisp listener; the token typed on the connect screen, or a one-time pairing code so that nobody types a token.
5. **Fallback fonts on the web.** With Roboto bundled and `--no-web-resources-cdn` the built page asked only its own origin, until a glyph outside Roboto was shown (Japanese text): then Flutter fetched a font from `fonts.gstatic.com`. A page that must ask no other host for every script needs those fonts bundled (large files, a download) or the fallback switched off.
6. **Tokens**: the proposal under "The web shell" below.

Standing until the owner answers (interim rules, 2026-12-25): the SDK's Material stays with the notice silenced and `material_ui` is not added (question 1); Latin stays bundled, no font is downloaded, and the request to `fonts.gstatic.com` for other scripts is a stated limit (question 5); pairing codes and a credential store are not built, the typed token and `--token-stdin` stand (questions 4 and 6); three stray packages in the pub cache stay unused and out of every pubspec and lock file. Also with the owner: whether `channel-send` may block the run ([ui-wire#7](https://github.com/egao1980/ui-wire/issues/7)), and the limit that a listener mounted in a server bound off loopback cannot see that bind.

Answered by the owner on 2026-12-25: the names ("yes"); pub.dev ("not for pub.dev for now"); the targets ("focus on desktop / web shells first"); Android (not now); the Lisp channel ("make sure to use our cl-stack websocket support"); plugins ("use link and file plugins"); an automated run of the built page ("we have CDP browser control protocol": the stack's own CDP support drives the installed browser, no chromedriver; Lisp-side test work); the browser token ("think of preshared token etc": the proposal below, typed entry meanwhile).

What the others must add (filed; none is worked around):

- **ui-wire:** [#3](https://github.com/egao1980/ui-wire/issues/3), the WebSocket channel and listener. [#4](https://github.com/egao1980/ui-wire/issues/4): class ancestry in a frame, `source` on an event, how an asset name reaches a view, value vectors and gallery sessions as suite data, which of `null` and `false` an end writes. Built in ui-wire 0.8.0 and 0.9.0 ([wire 1.2](#ui-wire-070-to-090-the-view-end-pairs-the-suite-as-data-wire-12)).
- **ui-protocol:** [#49](https://github.com/egao1980/ui-protocol/issues/49): the vocabulary as data, commands that address a view (`focus` first), rectangles per view, a `window` on a device with one surface. [#40](https://github.com/egao1980/ui-protocol/issues/40) already has the reported prop and the rate rule per handler (the catalog stands in for `:reports` until then) and view services.
- **ui-layout:** [#4](https://github.com/egao1980/ui-layout/issues/4), a session per view and rectangles that reach it.

Not confirmed by the survey: the unpacked size of the SDK and of an Android toolchain; whether the Android command-line tools suffice without Android Studio, and which JDK Flutter 3.50's Android build wants; whether `ws-backend-websocket-driver`'s HTTP/1.1 server runs on Windows under SBCL; the state of Flutter's desktop windowing API on the stable channel; whether Android lets a `ws://` connection of `dart:io` through to a host on the local network; exact prop lists and payload shapes of `alert` buttons and `form` submit (the golden sessions pin them); anything about performance; whether `--no-web-resources-cdn` and a bundled font leave a web build with no request to another host; whether ws-protocol's server can serve static files beside the upgrade; `flutter test --platform chrome` on this machine. Settled since the survey: `flutter doctor -v` finds nothing missing for Windows desktop, so the CMake question is closed. Prior art was taken from [flutter.md](../research/flutter.md) (Flet, A2UI, rfw) and looked at again: rfw is 2.0.0 and unchanged in what it lacks; Flutter's `genui` package is marked discontinued in favour of `a2ui_flutter`. Taken from them: ids on nodes and patches not screens (already the wire), a catalog from a type name to a widget builder that an application extends (Flet, A2UI), and the warning of Flet's undocumented wire.

### Tests (slice UFL)

Named now, written and sealed when phase 2 starts.

| Suite | Where | Checks |
|-------|-------|--------|
| `fixture-test` | Rove | checks 1, 2 and 4 of "What a Lisp-side test checks" |
| `catalog-test` | Rove | check 3, per class |
| `channel-test`, `session-test` | Rove | check 5 |
| `harness-test` | Rove | the 15 view scripts through `run-conformance-script` with the Dart harness; a harness process that dies is the failure of that step |
| `dart-suite-test` | Rove | `dart test` and `flutter test` exit 0 |
| `value_test`, `message_test`, `admission_test` | `dart test` | the value vectors both ways; each message type; the table of `protocol.json` |
| `view_test`, `conformance_test`, `golden_test` | `dart test` | each rule of the view end; the 15 scripts; the golden sessions with `WireViewHarness` |
| `store_test`, `catalog_test`, `golden_widget_test` | `flutter test` | ops to the store and which widgets rebuild (a `set` rebuilds one); the degrade rule; the golden sessions with `WidgetHarness` |
| `input_test`, `semantics_test`, `link_test` | `flutter test` | no echo, a held value, a composing field, the caret; roles, labels and the guideline checks; away, blocked controls, a refusal's text, `gone`, the end |

### UFL Lisp side contract (`ui-flutter` 0.1.0)

The Lisp system of [egao1980/ui-flutter](https://github.com/egao1980/ui-flutter): what a Lisp test checks of the Dart side, the golden sessions, the Lisp player against the Dart view end, and the launch of the desktop shell. Checked 2026-12-25 on Windows 11 with SBCL 2.6.11 against ui-wire 0.2.0, ui-protocol 0.9.2, process-protocol 0.17.0 and Flutter 3.50.4; the Dart harness itself is specified here and not yet run.

**Systems.** `ui-flutter` 0.1.0, package `ui-flutter`, nickname `stack-ui-flutter`, sources in `src/`. It depends on ui-wire 0.2.0 with `ui-wire/conformance`, ui-protocol 0.9.2 with `ui-protocol/headless` and `ui-protocol/gallery`, canvas-protocol 0.11.0 (the form rule below names its classes), json-protocol, process-protocol 0.17.0 with process-backend-uiop 0.8.0, bordeaux-threads. Tests: `ui-flutter/tests` (adds yaml-protocol, crypto-protocol, Rove, rove-fixtures), run by the test-op of `ui-flutter`. Every version in the repository is one: `ui-flutter.asd` and the `pubspec.yaml` of `packages/ui_wire`, `packages/ui_flutter` and `app`.

**API**

| Name | Contract |
|------|----------|
| `*flutter-root*` | NIL or the directory of a Flutter SDK. Initial value: the environment's `FLUTTER_ROOT` |
| `(find-dart)`, `(find-flutter)` | The pathname of the program (`bin/dart`, `.bat` or `.exe` on Windows) under `*flutter-root*`, else on `PATH`, else NIL |
| `(golden-session-names)` | A fresh list: `:counter :form :todo :browser :windows :clock :unlabelled :catalog :vocabulary :selection` |
| `(record-golden-session name)` | The session of the gallery program NAME as a JSON tree: objects are alists in the order of the file, arrays vectors. Recorded anew at each call; the same tree each time. Another name signals `golden-session-unknown` |
| `(golden-session-text session)` | The text of the file of SESSION ("The file" below) |
| `(golden-sessions-directory)` | `packages/ui_wire/test/golden/` of the system |
| `(golden-session-pathname name &optional directory)` | `NAME.json` (lower case) in DIRECTORY, default the directory above |
| `(write-golden-sessions &key directory names)` | Records each of NAMES (default all) and writes its file (UTF-8, LF on every system), making DIRECTORY when needed. Returns the pathnames in the order of NAMES |
| `+harness-protocol+` | `1`: the number the harness says in `ready` |
| `(start-harness-process &key dart command directory (timeout 60))` | Starts the Dart harness and returns a `harness-process` once it said `ready`. DART defaults to `(find-dart)`; one that is NIL or no file signals `dart-not-found`. COMMAND, a list of a program and its arguments, replaces the whole command (a test's stand-in). No `ready` within TIMEOUT seconds: `harness-timeout`; the process ends first: `harness-process-died`; another protocol number: `harness-refused`. Left by a non-local exit, it stops the process. Without DIRECTORY it runs `DART bin/conformance_harness.dart` in `(harness-directory)`; with one, a package of the caller's, `DART run ui_wire:conformance_harness` there (0.8.0) |
| `(harness-directory)` | The copy of the harness's program in the user's cache directory, whole when this returns (0.8.0, see [below](#the-harness-runs-from-a-copy-and-a-dial-has-a-limit-ui-flutter-080)) |
| `(stop-harness-process process &key (timeout 10))` | Closes the process's input and waits; kills it and its children after TIMEOUT seconds. Idempotent. Returns the exit code |
| `(with-harness-process (var &rest options) &body)` | Start, BODY, stop; the values of BODY |
| `harness-process-command`, `harness-process-alive-p`, `harness-process-exit-code`, `harness-process-stderr` | The command as a list; a boolean; the exit code, NIL while it runs; what the process wrote on standard error so far, a string |
| `(make-dart-harness process &key setup (timeout 10))` | A `dart-harness` on PROCESS for one script: sends `make` with SETUP, a script's `setup` (NIL: `{}`). TIMEOUT is how long each request waits for its answer. One process serves any number of harnesses, one after the other |
| `dart-harness`, `(dart-harness-process harness)` | The class with methods on the six generic functions of `ui-wire.conformance`; its process |
| `conformance-connect` | `connect`; returns a `wire-channel` on which the view's `hello` already waits |
| `conformance-break` | Closes the current channel from the suite's side (`break`): it reads `:eof` and is not open |
| `conformance-do`, `conformance-state`, `conformance-settle` | `do` with the step; `state`, returning the answer's `state` object; `settle`. When `settle` returns, every message the view owed is on the channel |
| `conformance-close` | `close`: the harness's view is released, the process runs on. On a process that is gone: nothing, no error |
| the channel | The UW channel rules: `channel-send` writes a `wire` line, on a closed channel it signals `wire-channel-closed`; `channel-receive` gives a text, NIL after `:timeout` seconds without one (at once without `:timeout`), `:eof` once closed and read empty; `channel-close` is `break`; `channel-open-p` is false after either side closed |
| `*shell-executable*`, `(find-shell)` | NIL or the shell to start (a pathname, a string, or a list of a program and leading arguments). `find-shell`: the variable, else the built Windows shell under the system (`app/build/windows/x64/runner/Release/ui_flutter_shell.exe`) when it is there, else NIL |
| `(launch-shell url &key (executable (find-shell)) principal token (target :desktop))` | Starts the shell as `PROGRAM… --url=URL --connect [--principal=NAME] [--token-stdin]`, in this order, and returns a `shell`. TOKEN is written as one line to the shell's standard input, which is then closed (closed at once without a token); `--token-stdin` is given exactly when there is a token. The shell's output is discarded. Checks, in order: TARGET (`shell-target-not-built`), URL (`shell-url-error`), the program (`shell-not-found`) |
| `shell-url`, `shell-command`, `shell-principal`, `shell-process` | The URL; the command as started, a list of strings; the principal; the process-protocol handle. No reader, slot, printed form or report holds the token |
| `shell-alive-p`, `shell-exit-code` | A boolean; the exit code, NIL while it runs |
| `(shell-wait shell &key timeout)` | Waits for the shell to end; its exit code, or NIL after TIMEOUT seconds (it runs on) |
| `(stop-shell shell &key (timeout 5))` | Kills the shell and its children and waits; idempotent; the exit code |

**Conditions.** All under `ui-flutter-error`, an `error`.

| Condition | Readers | When | Restarts |
|-----------|---------|------|----------|
| `tool-not-found` | `tool-not-found-name`: what was looked for (the path given, else `"dart"` or `"ui_flutter_shell"`) | parent of the next two | |
| `dart-not-found` | | `start-harness-process` has no dart | `use-value`: the path of a dart |
| `shell-not-found` | | the program of `launch-shell` is NIL or no file | `use-value`: another executable |
| `golden-session-unknown` | `golden-session-unknown-name` | a name that is no session | `use-value`: another name |
| `harness-copy-error` | `harness-copy-error-directory`, `harness-copy-error-cause` | the copy of the harness could not be made (0.8.0) | none |
| `harness-error` | `harness-error-process` | parent of the next four | |
| `harness-process-died` | `harness-error-exit-code`, `harness-error-stderr` (also in the report) | the process ended while an answer or `ready` was awaited | none |
| `harness-malformed-line` | `harness-error-line` | after `ready`, a line of standard output that is none of the protocol. Signalled in the thread that awaits an answer | `continue`: drop the line, wait on |
| `harness-timeout` | `harness-error-seconds` | no answer, or no `ready`, in time | `continue`: wait as long again |
| `harness-refused` | `harness-error-text` | an answer with `"ok": false`; a `ready` with another protocol number | none |
| `shell-url-error` | `shell-url-error-url` | URL is no string, does not begin with `ws://` or `wss://`, or contains `?`, `#` or `@` (where a credential would ride) | `use-value`: another URL |
| `shell-target-not-built` | `shell-target-not-built-target` | TARGET is not `:desktop` | none |

**The line protocol** of `dart run ui_wire:conformance_harness` (`packages/ui_wire/bin/conformance_harness.dart`). Standard input and output, UTF-8, one JSON object per line, LF; each object has exactly one of `wire` and `ctl`. Protocol number 1.

| Line | Direction | Meaning |
|------|-----------|---------|
| `{"ctl":{"event":"ready","protocol":1}}` | Dart | The first protocol line. Lines of standard output before it are not protocol (a tool's own notes) and are ignored |
| `{"ctl":{"id":N,"op":"make","setup":{…}}}` | Lisp | A new view from a script's setup (`viewFromSetup`, with `reported`); the view before it is dropped |
| `{"ctl":{"id":N,"op":"connect"}}` | Lisp | A new channel, the view connects to it. The answer carries `"channel":K`, K counting from 1 in the process, and is written after the view's `hello` on K |
| `{"ctl":{"id":N,"op":"break","channel":K}}` | Lisp | The suite's end of K is closed: the view reads the end |
| `{"ctl":{"id":N,"op":"do","step":{…}}}` | Lisp | The `do` step of a script (`fire`, `disconnect`, `connect`, …), as `ConformanceHarness.perform` |
| `{"ctl":{"id":N,"op":"settle"}}` | Lisp | Let the view finish. The answer is written after every `wire` and `closed` line the view owed |
| `{"ctl":{"id":N,"op":"state"}}` | Lisp | The answer carries `"state":{…}`, the state object of the suite |
| `{"ctl":{"id":N,"op":"close"}}` | Lisp | The view is released |
| `{"ctl":{"id":N,"ok":true,…}}` | Dart | The answer to request N. One per request, in the order of the requests |
| `{"ctl":{"id":N,"ok":false,"error":TEXT}}` | Dart | Request N failed (an unknown op, an unknown step, no view); the process serves on |
| `{"wire":TEXT,"channel":K}` | both | One wire message on channel K, TEXT as it is (it need not be JSON) |
| `{"ctl":{"event":"closed","channel":K}}` | Dart | The view closed its end of K |
| `{"ctl":{"event":"error","error":TEXT}}` | Dart | A line of input of no known shape: written, then exit code 2 |

Request ids count from 1 and go up by one in a process. The end of input ends the process with code 0. Standard error is for a person; the Lisp side keeps it for `harness-process-stderr` and never parses it.

**The golden sessions.** Ten: the eight of `(gallery-names :all t)` in ui-protocol 0.9.2, `:vocabulary`, `:selection`. A session is a script of ui-wire's conformance suite for a view end (`name`, `end` `"view"`, `about`, `setup`, `steps`), so one player plays it: `run-conformance-script` in Lisp, `playScript` in Dart.

*How a session is recorded.* A headless run of the program with audience rules `(ui-audience-rules :echo :per-view)`, behind `(make-wire-endpoint run :run-id "golden")`; a ui-wire view with no `reports` connects over a memory pair, the generator in the middle. It moves one message at a time: a message of the run is a `send` step, then the view takes it; each message the view writes is an `expect` step (the decoded message as the pattern), then the run takes it; the run turns (`wire-pump`, `ui-step`, `wire-pump`) until nothing moves. The first step is `{"expect":{"type":"hello","versions":[1]}}`. A second, headless view of the run (the observer) is attached after the first settle: it is the truth of what a view that shows what it reports ends with. Then the gallery script, step by step, each followed by a settle:

- `(:fire PATH EVENT . PAYLOAD)` with a PATH: a step `{"do":"fire","path":…,"event":…,"payload":[…]}` (wire values; no `payload` member when empty) and the same fire on the view. `:submit` with no payload carries what a backend would collect, read from the observer's tree: on a `canvas-protocol:form`, one field plist, for each descendant in tree order that is a `canvas-protocol:input-component` the keyword of its upcased `name` and its `value` or `""`, a `canvas-protocol:checkbox` only when `checked`; on a `text-input` or `textarea`, its `value` or `""`.
- `(:fire NIL …)`, an application event, and `(:advance SECONDS)` happen on the run. They are no step; the frames they cause are.

Two `state` steps end the session: `{"state":{"commit":N,"link":"connected","missing":[…],"outbox":[],"values":[…]}}` with the gallery's `:prop` checks as `values` and its `:absent` checks as `missing`, in their order; and `{"state":{"tree":[…]}}`, the observer's tree. `setup` is `{"reported":[[CLASS,EVENT,PROP],…]}`: for each class the session creates and each row of `(ui-reported-props class)` whose handler prop `on-EVENT` a created node of the class has; sorted by class, then event. A view end that takes `reported` reports PROP on EVENT for nodes of CLASS; `WireView` has `reportedProp` for it.

*The file.* `{`, then `  "name": …,`, `  "end": …,`, `  "about": …,`, `  "setup": …,`, `  "steps": [`, one step per line indented four spaces with a comma after all but the last, `  ]`, `}`, each line ended by LF. Every value is compact JSON with the members of each object in code point order (json-protocol's encoding of a decoded text). `about` is a fixed sentence without versions; nothing of the moment (a time, a random id, a path) is in a file.

**The catalog** (`packages/ui_flutter/lib/catalog.json`), as far as the Lisp side reads it: `common` (props every widget reads); `classes`, wire class name to `{"widget", "props", "ignored"?, "events": {EVENT: {"gesture", "reports"?}}, "role"}`; `degraded`, wire class name to `"stack"`, `"placeholder"` or `"nothing"`. No `provisional` member. Rules, against the committed golden sessions:

1. every class a session creates is in `classes` or in `degraded`, not both;
2. every prop a `create` or `set` gives a mapped class is in `common`, its `props` or its `ignored`, or is `on-EVENT` of one of its `events`;
3. a degraded class is `"stack"` only if a recorded node of it has children, and `"placeholder"` only if none has;
4. every event of an entry has a handler: a recorded node of the class has `on-EVENT`, or, for a class no session creates, the ui-protocol class takes `:on-EVENT`;
5. `reports` of an event is the prop `ui-reported-props` names for it, and absent when it names none; a session's `reported` rows say the same;
6. `role` is `(wire-name (node-role (make-instance CLASS)))`.

**Locked decisions**

1. **Golden sessions are conformance scripts.** One format and one player per language; a golden session fails with a step number like any script. They live in `packages/ui_wire/test/golden/`: the pure Dart package reads them without Flutter, `ui_flutter` reads `../ui_wire/test/golden/`.
2. **Recorded with `:echo :per-view`.** With the default echo rule a value one view reports is never sent to another, so no observer could see it and the gallery's checks would fail on a recorded view (found: `:form`, `:browser`, `:vocabulary`, `:selection`). The messages of the recorded view differ from a default run only by empty `ops` frames and their acks.
3. **The observer supplies the last tree and the submit payload.** ui-wire's Lisp view reports per event, not per class, so it cannot be the truth; a headless view can. The form rule is spelled here because ui-protocol exports none.
4. **`reported` is a new setup member**, per class, beside ui-wire's `reports` (per event). ui-wire's Lisp view ignores it, so the Lisp reference end plays a golden session without its state steps (and with them where nothing is reported); the Dart end plays all of it.
5. **A line protocol on standard input and output, not a socket.** No port, no handshake, the process dies with its pipes. Wire texts travel as JSON strings, so a text that is no JSON travels too. Answers in request order and `settle` answered last make one reader thread enough.
6. **One process, many harnesses.** `dart run` takes seconds; the 15 scripts and the 10 sessions share one process (`make` per script).
7. **The token is a line on standard input.** A command line is visible to every process of the user and lands in logs; a URL lands in more. The handle keeps the command and the URL because neither holds it.
8. **`launch-shell` checks before it starts.** A URL with a query, a fragment or user info is refused: that is where a credential would be put by mistake, and the shell refuses a query itself.
9. **Toolchain tests skip, visibly, without `dart`.** The Lisp parts are checked on any machine; a skip prints its reason. A verdict on the Dart side needs `FLUTTER_ROOT` (or `PATH`) and `PUB_CACHE` set.
10. **Processes through process-protocol with `:process-group t`**, so a stop reaches `dart.bat`'s children.

**Not built.** `serve-shell`, `:target :web` and static files (waiting on [middleware-protocol#6](https://github.com/egao1980/middleware-protocol/issues/6)); Android; tokens other than a typed one; a `WidgetHarness` that synthesises gestures (the widget test fires through the wire view).

**Changes to the UFL contract.** (a) The golden sessions are the ten above: `:debugger` and `:restarts` run a target on a thread of its own and are not a function of their script; ui-layout 0.1.0 exports no gallery programs, so `:workbench` and `:dialog` wait for one and ui-layout is no test dependency. (b) The test-op skips the toolchain tests without the toolchain where the UFL contract says it fails. (c) There is no `pathlib-protocol` system; none is needed. (d) Floors are ui-wire 0.2.0 and ui-protocol 0.9.2. (e) Check 5 (`channel-test`, `session-test`) is `ui-wire/ws`'s own suite and is not repeated here. (f) The version check holds three pubspecs. (g) Check 2 is in `golden-test`, and `launch-test` is new. (h) `golden_widget_test` plays through the wire view of a pumped `UiView`, not through a `WidgetHarness`.

**Tests** (`ui-flutter/tests`, 70)

| Suite | Tests | Checks |
|-------|-------|--------|
| `fixture-test` | 5 | the manifest names `protocol.json` and the 15 view scripts; the copy, the manifest and the loaded ui-wire's files have one SHA-256 each (carriage returns left out); one version |
| `golden-test` | 20 | names and paths; the shape and the text of a session; the same text twice; the run id; committed files are the generator's text and the directory holds nothing else; gestures, payloads, the submit rule; `reported`; the last states against the gallery's checks; each session through ui-wire's player |
| `catalog-test` | 9 | the six rules above, per class |
| `harness-test` | 20 | against a stand-in process: start, stop, noise before `ready`, no `ready`, another protocol, the six generic functions and the channel rules, no answer, a death in a step (also as the failure of that step under the player), a malformed line, a refusal. With `dart`: the 15 view scripts through one process, a tampered script fails at its step, the ten sessions with their states |
| `launch-test` | 10 | against a stand-in shell that records its arguments and its input: the token is on standard input and in no argument; no token, no line; the handle; exit code, wait, stop; `shell-not-found`, `shell-url-error`, `shell-target-not-built` and their restarts |
| `dart-suite-test` | 6 | the Dart files of this contract exist; in `packages/ui_wire`: `dart pub get --offline`, `dart format` changes nothing, `dart analyze --fatal-infos`, `dart test`, and `golden_test.dart` runs a test named `golden NAME` per session; in `packages/ui_flutter`: the same with `flutter`, and `golden_widget_test.dart` |

**As built after the independent review** (2026-12-25; where this differs from the tables above, this stands).

- **Line protocol.** `close` and a `make` that replaces a view end that view's channels: the Dart end writes what the view still owed, one `closed` line per channel, then the answer; none after `break`. On the Lisp side such a channel reads `:eof`, is not open, and a second close or break is quiet. Lines before `ready` are ignored but must be UTF-8. A last line without a line end is no line. Bytes that are not UTF-8 end the feed: the pending request signals `harness-malformed-line`, later ones `harness-process-died`; stopping returns in bounded time.
- **More conditions:** `harness-request-unwritable` (a request that cannot be encoded; nothing is written), `harness-not-stopped` (a process tree that survives the kill; `continue`), `shell-token-timeout` (a shell that does not read its token; the shell is killed). Readers `harness-error-cause`, `harness-error-seconds`, `shell-not-found-cause`, `shell-token-timeout-seconds`.
- **`launch-shell`.** `:token` is a string or a function of no arguments called once, just before the write to the child's standard input; a string token shows in a backtrace of the caller's frame, a function keeps it out. A token with a line end is refused before the start. `:token-timeout` (10 s). The URL needs a host and no control character. A file that is no program is `shell-not-found`.
- **Form rule** (exported as `form-fields` until ui-protocol exports its own, [ui-protocol#53](https://github.com/egao1980/ui-protocol/issues/53)): keyword names; `""` for an empty field; a `checkbox` or a `switch` only when on, with its `value`; a named `submit-button` is no field. `combobox` is open: the generator leaves it out, Dart's `formFields` collects it, no session covers it.
- **Catalog.** A handler prop is never in `ignored`. A recorded handler nothing fires is listed in the top-level `unsupported`, by class, with its reason (three today: `on-drop` on `window` and `tree-item`, `on-click` on `tray`).
- **Dependencies:** also encoding-protocol 0.21.0. **Tests:** 87 Rove tests; `ui_wire` 77, `ui_flutter` 111, `app` 8.
- **Proved in the real shell:** Flutter's `integration_test` on the Windows build against live Lisp runs ([ui-flutter#5](https://github.com/egao1980/ui-flutter/pull/5)): taps and text in Counter and Form and the texts the run sends back. It found the shell's form payload wrong (string names; the run answered `applied` and saw nothing), fixed there. The demo has a video of it ([cl-stack-demos#494](https://github.com/egao1980/cl-stack-demos/pull/494)).
- **Next (the owner: "pairing"):** the credential model and the one-time pairing code, as wire 1.1 in ui-wire with the attach decision as policy rules ([ui-wire#2](https://github.com/egao1980/ui-wire/issues/2)); its own contract. Not started.

### UFL web shell contract (`serve-shell`, `ui-flutter` 0.2.0)

Slice UFL3, Lisp side: the built web shell and the wire of one endpoint on one origin and one port, the default browser opened on it, and the built page driven from Lisp over CDP. Checked 2026-12-25 on Windows 11 with SBCL 2.6.11, ui-wire 0.2.0, middleware-static 0.1.0, middleware-headers 0.2.0, browser-protocol 0.4.4, Flutter 3.50.4, Chrome and Edge, with a prototype that is not in the repository. Every decision below is the lane's reading; the owner's words are the ones the UFL contract quotes ("focus on desktop / web shells first", "we have CDP browser control protocol", "think of preshared token etc").

**Systems.** `ui-flutter` 0.2.0 adds `ui-wire/ws`, middleware-static 0.1.0, middleware-headers 0.2.0, middleware-protocol 0.4.0 and middleware-backend-clack 0.2.0. `ui-flutter/tests` adds `browser-protocol/launch` (browser-protocol 0.4.4) and io-socket 0.13.0. The three `pubspec.yaml` files go to 0.2.0 with the `.asd`. No file is read, no HTTP is spoken and no CDP message is built by code of `ui-flutter`: files are middleware-static's, the listener is `ui-wire/ws`'s, the browser is browser-protocol's.

**API**

| Name | Contract |
|------|----------|
| `*web-build*` | NIL, or the directory of a web build of the shell (a pathname or a string). Initially NIL |
| `(find-web-build)` | `*web-build*` as a directory pathname when it is not NIL (not checked), else `app/build/web/` of the system when it holds `index.html`, else NIL |
| `(web-build-problems directory)` | What keeps the build in DIRECTORY from being self-contained, a list of strings, NIL for none: each of `flutter_bootstrap.js`, `main.dart.js`, `canvaskit/canvaskit.wasm` that is no file there, in this order, then `"useLocalCanvasKit"` when `flutter_bootstrap.js` is there and does not contain `"useLocalCanvasKit":true` |
| `(serve-shell endpoint &key build host port hosts origins on-accept backend)` | Serves BUILD (default `(find-web-build)`) under `/` and the wire of ENDPOINT under `/ws`, on one port, and returns a started `served-shell`. The other keys are `make-wire-listener`'s and are passed as given (HOST `"127.0.0.1"`, PORT 0); `:path` and `:app` are not taken. Checks, in order: the build is a directory with `index.html` (`web-build-not-found`); it is self-contained (`web-build-not-self-contained`); then the listener's own (`wire-listener-open`, the option types), then the bind (`http-server-bind-error`). When a check or the bind does not pass, nothing is left listening |
| `served-shell` | The class of what `serve-shell` returns |
| `served-shell-listener`, `served-shell-build` | The `wire-listener`; the directory served, a pathname |
| `served-shell-url`, `served-shell-wire-url` | `http://HOST:PORT/`, the page; `ws://HOST:PORT/ws`, which is `wire-listener-url`. The same host and port |
| `(served-shell-running-p served)` | True while it listens |
| `(stop-served-shell served)` | Stops the listener (each attached view is away). Idempotent. Returns SERVED |
| `(with-served-shell (var endpoint &rest keys) &body)` | Serve, BODY, stop, also when BODY is left; the values of BODY |
| `(shell-cache-control name)` | The `Cache-Control` value of the file NAME of a build (root-relative, `/` separators): `"max-age=86400"` for `favicon.png` and names under `icons/`, `"no-cache"` for every other |
| `*shell-content-security-policy*` | The value of the `Content-Security-Policy` header, a string, read when `serve-shell` is called. Initial value below |
| `(launch-shell url … :target :web)` | Opens the page URL in the user's browser through process-protocol's `open-url` and returns T (0.7.0, [ui-flutter#22](https://github.com/egao1980/ui-flutter/issues/22), decided by the owner 2026-12-27). Checks, in order: TARGET (`:desktop`, `:web`, else `shell-target-not-built`); `:token`, `:principal`, `:executable`, not NIL (`shell-option-error`; a token function is not called); URL (`shell-url-error`: a string that begins with `http://` or `https://`, has a host, and no `?`, `#`, `@` or control character). Then `open-url`: the URL is the only added argument of `process-protocol:*url-opener*` or the system's program; one that is not there or fails is `url-opener-error`, restart `use-value`. `:desktop` is as before |

**What it answers** (`serve-shell` on loopback, read from middleware-static's rules and probed through the listener on a real socket)

| Request | Answer |
|---------|--------|
| `/ws` (also spelled `/%77s`: the listener compares the decoded path) | the listener's: the upgrade, 426 for a plain GET, 403 by the origin and host rules, 400, 503. None of the headers below |
| GET or HEAD `/` | 200, `index.html` |
| GET or HEAD of a file of the build, any depth; a query is ignored | 200 with the file's octets (HEAD: none), `Content-Type` from mime-protocol (`text/html; charset=utf-8`, `text/javascript; charset=utf-8`, `application/wasm`, `application/json; charset=utf-8`, `image/png`), `Content-Length`, `ETag`, `Last-Modified`, `Accept-Ranges: bytes`. A file over 64 KiB is streamed |
| the same with `If-None-Match` naming the file's tag | 304, no body, with `ETag`, `Last-Modified`, `Cache-Control` |
| a directory other than the root, with or without `/` (`/canvaskit`, `/assets/`) | 404: no build directory has an index file, and nothing is listed |
| a path with `.` or `..` as a segment, raw or encoded (`/../x`, `/%2e%2e/x`, `/.%2e/x`, `/canvaskit/../index.html`), with an encoded or raw separator (`/..%2fx`, `/..%5cx`, `/..\x`), an empty segment (`//x`), a doubly encoded dot (`/%252e%252e/x`: the name `%2e%2e`, which is no file) | 404, no octet of any file, no `ETag`, no `Location` |
| a name that begins with a dot (`/.hidden`, `/%2ehidden`, Flutter's `.last_build_id`) | 404 |
| a name the file system folds or opens as another (`/INDEX.HTML`, `/index.html.`, `/index.html%20`, `/index.html::$DATA`, `/C:/…`), a file with a slash after it, a NUL or control character, a bad escape | 404 |
| an absolute-form target (`http://evil.example/index.html`) | 404 |
| a file that is not there, `/ws/`, `/ws/x` | 404 |
| another method (POST, PUT, DELETE) on any path but `/ws` | 405 with `Allow: GET, HEAD`, nothing of a file |

A refused path and a missing file get the same answer. The static app is the listener's inner app and has no app behind it, so there is nobody a refused request's raw path is handed to. `static-request-refused` is signalled (not an error) inside the server's thread and is handled by nobody.

**Headers and caching**

| Header | On | Value | Why |
|--------|----|-------|-----|
| `Content-Security-Policy` | every answer of the files side (200, 304, 404, 405) | `*shell-content-security-policy*` | see the directives |
| `X-Content-Type-Options` | the same | `nosniff` | a file is what its type says; middleware-static sets it on files, middleware-headers on the rest |
| `Referrer-Policy` | the same | `no-referrer` | a `link` node opens another site: the address of the run's page is not sent along |
| `Cache-Control` | 200, 304 | `(shell-cache-control name)` | no name of a Flutter build carries a hash of its content. `index.html`, `flutter_bootstrap.js`, `flutter_service_worker.js`, `version.json`, `main.dart.js`, `flutter.js`, `manifest.json`, `canvaskit/*` (it changes with the SDK under the same name, and must match `main.dart.js`), `assets/*` (the icon font is tree-shaken per build) are `no-cache`: kept, and asked for again each time, answered 304. Icons and the favicon do not matter to the program: a day |
| `ETag` | 200, 304 | weak, `W/"<mtime>-<size>"` (middleware-static's `:etag :stat`) | the default hashes the file for each answer; `main.dart.js` is 2.9 MB and `canvaskit.wasm` 7.3 MB, and every load revalidates them |

The policy, one line: `default-src 'self'; script-src 'self' 'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; connect-src 'self'; object-src 'none'; base-uri 'self'; form-action 'none'; frame-ancestors 'none'`

| Directive | Reason | Checked |
|-----------|--------|---------|
| `default-src 'self'` | fonts, the manifest, a worker: the origin only | the page ran |
| `script-src 'self' 'wasm-unsafe-eval'` | the loader, `main.dart.js` and `canvaskit.js` are files of the origin; CanvasKit is WebAssembly, which Chrome compiles only with this keyword. No inline script, no `eval` | without the keyword the page never attached |
| `style-src 'self' 'unsafe-inline'` | Flutter's engine writes style elements and attributes | without it the page attached and logged two violations |
| `img-src 'self' data: blob:` | an image decoded from bytes is shown from a `blob:` or `data:` URL where the browser has no `ImageDecoder` | not exercised: Counter and Form show no image |
| `connect-src 'self'` | `fetch` of the assets and the WebSocket. For a connection `'self'` includes `ws:` (and `wss:` under `https:`) of the same host and port | the WebSocket opened in Chrome and in Edge. Not checked in Firefox or Safari |
| `object-src 'none'`, `base-uri 'self'`, `form-action 'none'`, `frame-ancestors 'none'` | no plugin, no base moved elsewhere, no HTML form, no other page frames a run's view | the page ran |

**Conditions.** Under `ui-flutter-error`.

| Condition | Readers | When | Restarts |
|-----------|---------|------|----------|
| `web-build-error` | `web-build-error-directory` | parent of the next two | |
| `web-build-not-found` | | BUILD is NIL (none given, none found), no directory, or holds no `index.html`. The reader gives what was given | `use-value`: another directory, checked again |
| `web-build-not-self-contained` | `web-build-not-self-contained-problems` | `(web-build-problems build)` is not NIL: a build that would ask a CDN, or half a build | `continue`: serve it anyway |
| `shell-option-error` | `shell-option-error-option` (`:token`, `:principal`), `shell-option-error-target` | `launch-shell :target :web` with a token or a principal. The report does not show the value | `continue`: open the page without it |
| `wire-listener-open`, `http-server-bind-error`, the listener's `type-error`s | theirs | pass through `serve-shell` unchanged | theirs |

**How the page finds the wire.** Already in the shell and unchanged: on the web `launchConfig` is `LaunchConfig(url: wireUrlOf(Uri.base), connect: true)`, `wireUrlOf` gives `/ws` of the page's origin (`wss` for `https`), and `shell_test.dart` holds it ("a page finds the wire on its own origin"). So a served page says hello with nothing typed. A run with `:authenticate` refuses that hello; the connect screen then shows "Refused: token…" with the address filled in, and the token typed there travels in the next hello. No Dart change in this slice.

**The page run** (`page-test`). For each of Chrome and Edge that browser-protocol's candidate paths find, headless, with a profile of its own: a gallery program on a headless run stepped by the test's thread, `serve-shell` on port 0, `navigate` to `served-shell-url`.

- *Attached* is read from the run: `ui-views` has a view and a `wire-endpoint-connections` entry is `:attached`.
- *Requests* are CDP's `Network.requestWillBeSent` and `Network.webSocketCreated`; *errors* are `Runtime.consoleAPICalled` of type `error` or `assert`, `Log.entryAdded` of level `error` (a refused request and a policy violation arrive there) and `Runtime.exceptionThrown`.
- *What the page shows* is read from Flutter's semantics tree, which the engine builds in the DOM once its placeholder is clicked: `document.querySelector('flt-semantics-placeholder').click()`. Text is `flt-semantics-host`'s `textContent`; a control is the node under `[role=button]`, `[role=checkbox]` or `input` whose text or `aria-label` is the label.
- *A click* is a real mouse event: `Input.dispatchMouseEvent` (moved, pressed, released) at the centre of that node's rectangle. *Typing* is a click on the field, a wait until it has the focus, then `Input.insertText`.
- Counter and Form hold Latin text only. A text in another script makes Flutter ask `fonts.gstatic.com` (the stated limit); the no-other-host assertion is about these pages.

**Locked decisions** (the lane's reading, each one)

1. **One listener, the static app as its `:app`.** `(make-wire-listener endpoint :app APP …)`, APP being `(static-files-app build :cache-control #'shell-cache-control :etag :stat)` inside a middleware-headers handler for the three headers. One origin, so the page derives the wire and no cross-origin rule exists.
2. **`/ws` is fixed.** The built page looks for `/ws`; `serve-shell` takes no `:path`. Another path is `make-wire-listener` with one's own app.
3. **The build is checked before it is served, cheaply.** `index.html` or it is no build; the three files and `"useLocalCanvasKit":true`, which `--no-web-resources-cdn` writes into `flutter_bootstrap.js`, or it would ask a CDN. The loader's code names `https://www.gstatic.com/flutter-canvaskit` in every build and `main.dart.js` names `fonts.gstatic.com`, so "no other host in the files" cannot be the check; the page run's request log is the proof.
4. **Not self-contained is an error with `continue`.** A page that works at the desk and fails offline is the failure this slice exists to prevent; a default build can still be served on purpose.
5. **Nearly everything is `no-cache`** with a weak tag. Correct beats fast where names carry no hash: a stale `canvaskit.wasm` beside a new `main.dart.js` breaks the page. Revalidation costs a stat.
6. **The policy is data in a variable**, set before `serve-shell` by whoever serves another shell; the header is not composed per request, so it names no host and relies on `'self'` covering the WebSocket.
7. **No `Host` check on the files.** The listener applies its host rule to the wire only. The files of the shell are public and the same for everybody; a page that rebinds a name to the loopback reads them and still cannot dial the wire. Stated on ui-wire as a question (the listener could apply the rule to its app).
8. **W5 is inherited.** A name off loopback in front of an endpoint without `:authenticate` is `wire-listener-open` from `make-wire-listener`; `serve-shell` adds no rule and handles none.
9. **`launch-shell :target :web` opens a page URL and carries nothing.** No token and no principal: either would ride in the URL. It is the case the UFL contract names: a loopback run without `:authenticate`. For a run that authenticates the page opens on its connect screen. The browser is the user's: it is not stopped with the handle.
10. **The opener is process-protocol's.** `open-url` starts the system's program for URLs with the URL as one argument and no shell in between. Up to 0.6.0 ui-flutter had its own (`*url-opener*`, `find-url-opener`), and `launch-shell :target :web` returned a `shell` around the opener's process.
11. **The click is a mouse event, the reading is the semantics tree.** The page is one canvas, so the DOM has no button until semantics are on; with them on, the node gives the rectangle and the text, and the event goes the way a user's does.
12. **Tests that need a build or a browser skip, visibly.** The file rules are tested on any machine against a small build the test writes; the built shell and the page run need `flutter build web --release --no-web-resources-cdn` and Chrome or Edge.

**Not in this slice.** Pairing codes and the credential store (next); `wss` in the listener's own server (W6); Android; offline caching by the service worker (Flutter's is deprecated and is only registered where one already is); fonts for other scripts; `flutter test --platform chrome` (stalls on this machine, as the UFL contract says).

**Changes to the UFL contract.** (a) UFL3's "the built page names no other host (read from the build's files)" is decisions 3 and the request log of the page run. (b) The `:app` is the static app inside a headers handler, not the bare one. (c) `launch-shell :target :web` takes the page's `http` URL, not the wire's. (d) The font "carried as an asset" is held by the test of the built shell (`FontManifest.json` names Roboto, the font file is served), not by `web-build-problems`.

**Tests** (`ui-flutter/tests`, 112: the 87 of 0.1.0 with two changed, and 25 new)

| Suite | Tests | Checks |
|-------|-------|--------|
| `serve-test` | 14 | a small build written by the test, real loopback sockets, raw request lines. One port for the page and the wire, the URLs, a Lisp view dialled to the wire URL attaches; each file with its octets and type; the cache rule per name; weak tags and 304; the policy's directives; the three headers on 200, 304, 404 and 405, and the variable read at the call; 34 refused paths answer 404 with no octet of a file beside or hidden in the build; HEAD and other methods; `find-web-build`; `web-build-not-found` and `use-value`; `web-build-problems`, `web-build-not-self-contained` and `continue`; stop, twice, and `with-served-shell`; the listener's options and W5 pass through; the built shell served whole, where it is there |
| `page-test` | 7 | per installed browser: the page attaches by itself; every request is of its origin and the renderer came from the listener; no console error, no exception; clicks on `+` and `-` change the run's model and the page shows it, a screenshot is written; Form: a name typed, a checkbox, Save, the run's model and the page's status; a run with `:authenticate`: refused, the token typed on the connect screen, attached, the token in no URL and no storage; the browser has ended and the port is closed afterwards |
| `launch-test` | 23 | `:target :web`: the URL is the only added argument and nothing is written; `shell-option-error` and `continue`; a refused URL reaches no opener; a missing opener is `url-opener-error` and `use-value` takes another (0.7.0: these replace seven tests of ui-flutter's own opener). `shell-target-not-built` is now asked of `:android`, in `targets-that-are-not-built` and in `a-failure-does-not-show-the-token` |

**Shown by the prototype** (2026-12-25, not in the repository). In Chrome and Edge alike: Counter attached with no input; 13 requests and the WebSocket, all of `127.0.0.1:PORT`; one console line (`debug`, the loader's); a click on `+` at (44, 116) made the run's model 1 and the page showed "Count: 1". In Chrome: Form took "Ada", the checkbox and Save, the run's model held `(:name "Ada" … :news "on")` and the page showed "Saved Ada, , on, red"; a run with `:authenticate` showed "Refused: token. token: not accepted", took the typed token and attached as `(:person "Ada")`, with the address unchanged and storage empty. Not shown: `launch-shell :target :web` with the real opener (it would open the owner's browser), Firefox and Safari, a build served off loopback, the policy with an image node.

**As built** (`ui-flutter` 0.2.0, published 2026-12-25; 125 tests after an independent review and a test-first fix pass). Where the code is stricter than the lines above, the code holds:

- **URL rule of `launch-shell`, both targets.** The host is an ASCII name or an address in brackets; after it only RFC 3986 characters without `&` and `'`, and `%` only before two hex digits. A blank, a quote, a backslash, non-ASCII or a blank host is `shell-url-error`: nothing a command line has to quote reaches the opener.
- **The opener** is process-protocol's `*url-opener*` (0.7.0): a program, a list with its arguments, or a function of the URL.
- **`web-build-problems`** asks for `flutter_bootstrap.js`, `main.dart.js`, `flutter.js` and the four `canvaskit/` files (plain and `chromium/`, `.js` and `.wasm`), then `"useLocalCanvasKit":true` outside comments, then reports a set `canvasKitBaseUrl` and each `http(s)` URL of another host in the build configuration.
- **A wildcard bind** (`0.0.0.0`, `::`): `served-shell-url` and `served-shell-wire-url` name `127.0.0.1` or `[::1]`; list that name in `:hosts`.
- **An error of the files app** answers 500, a fixed text, `no-store`, with the three headers (middleware-protocol's `error-handler` inside the headers handler). An error after the head of a streamed file is sent cannot be answered.
- **Limits.** The real opener of the system is run by no test. A request the policy blocks is never sent and CDP reports none, so the request log cannot show it; the console log does. `:etag :stat` has the file system's time resolution. A taken port is not refused on Windows (http-server-protocol#105). Firefox and Safari are unchecked.

### ui-wire pairing and credentials contract (`ui-wire` 0.3.0, wire 1.1)

**Contract (2026-12-25, written before the code).** Issue: [ui-wire#2](https://github.com/egao1980/ui-wire/issues/2) item 7 (the attach decision as rules) and the owner's decision of 2026-12-25 on credentials and pairing. Scope: the **run end**, in `ui-wire` (Lisp). The Dart end (`ui_wire`, the shells) follows in a slice of its own and implements the wire text fixed here. Lines marked *(lane's reading)* are the contract author's choices where the owner's words left room; [Owner questions](#owner-questions-pairing) collects the ones with security weight. What exists stays: `:authenticate` callers and ends of wire 1.0 are served as in 0.2.0.

**What the owner decided (binding).** One credential model: the run issues a token with a name, a principal, an expiry and a revoked flag and keeps only its hash. Preshared tokens are issued ahead (desktop: stdin or a user-only file; web page: in memory). A one-time pairing code on top: short, single use, about two minutes, tries counted, sent in `hello`, answered by `welcome` with a fresh credential. A code, never a token, may travel in a URL fragment. Typed entry stays as the fallback. The attach decision is policy-protocol rules. Hashes, comparison and randomness come from the stack. Refusal reasons `expired` and `revoked`. Wire 1.1, with 1.0 ends still served.

**Built on the stack (checked 2026-12-25, SBCL 2.6.11, Windows 11; exported names only).**

| Need | Call | Note |
|------|------|------|
| Random octets | `(secrets-protocol:random-bytes n)`, secrets-protocol 0.4.0 | The operating system's source. Signals `secrets-error` when the system cannot give the octets; never a weaker source, never fewer octets. Called with no `:backend`, so `secrets-protocol:*secrets-backend*` in force at the call decides |
| Digest | `(crypto-protocol:digest octets)`, crypto-protocol 0.11.0 | SHA-256, 32 octets; through `crypto-protocol:*crypto-backend*`, built in when there is none |
| Comparison | `(secrets-protocol:constant-time-equal a b)` | Octet vectors only: the two digests |
| Text of octets | `(encoding-protocol:encode-base16 octets :case :lower)`, `(encoding-protocol:encode-utf-8 string)` | |
| Rules | `policy-protocol` 0.8.1: `parse-policy`, `evaluate-policy`, `make-layered-policy`, `policy-to-lisp` | As `ui-wire/ws` uses it for origins |

No private generator, hash, comparison or rule table. Nothing was missing for this slice; what was noticed is under "Not in this slice, and what to file".

**Threat model.** The run end is a listener that a view dials. Who can be at the other end, and what stops each:

| Peer | Can | Stopped by |
|------|-----|-----------|
| A page of another origin in the user's browser | dial a loopback listener | the origin and host rules of `ui-wire/ws`; and it has no token and no code |
| Another local user or process | dial loopback; read a process's command line, its environment, a world-readable file | a token is never an argument, never in a URL, never in a file others can read (stdin, a user-only file, memory); the store holds hashes; a code dies in two minutes and after five wrong tries |
| A peer on the LAN (a listener bound off loopback) | dial; read and replay what crosses a cleartext channel | `wire-listener-open` unless the endpoint authenticates, and `wire-listener-cleartext` when it has a store and the listener no TLS (0.4.0); a token is 256 random bits; `wss` is the mounting server's (W6). **The wire has no channel binding: who reads a hello has its token.** Off loopback without TLS a token is as good as public |
| Someone who sees the screen, the URL bar, the history or a screenshot | read a code, or a pairing URL | a code is single use, lives two minutes and is of no use after the pairing; a token is never shown after issue and never in a URL: `pairing-url` refuses anything that is no code |
| Someone who gets the store's memory or a saved copy of it | read every stored value | of a token only the SHA-256 digest is there: 256 random bits cannot be searched, and a digest is not accepted as a token (the run hashes what a hello presents). The digest of a **live code** is there too, and is worth the code for its two minutes: 40 bits can be searched, and a salt would not change that. It is dropped with the code |
| A replayed `hello` | present a recorded code or token again | a code is spent by the hello that said it; a recorded token is the token: see the LAN row; revoke it |
| A guesser | try codes or tokens | five tries per code against 2^40 codes; every failure is answered alike; a token needs 2^256 tries, each answered alike whatever its mismatch |
| A peer that floods wrong codes | kill the live code (five tries) | nothing: a denial, not an entry. The person issues a new code |

**Systems.** `ui-wire` 0.3.0 (and `ui-wire/ws` 0.3.0, unchanged in behaviour) gains the dependencies policy-protocol 0.8.1, secrets-protocol 0.4.0, crypto-protocol 0.11.0 and encoding-protocol 0.22.2: stack protocols, no third-party system. New names are exported from `ui-wire`.

**The store.**

| Name | Contract |
|------|----------|
| `credential-store` | The class. One store holds the credentials and the pairing code of whatever endpoints are given it. Any thread may call its functions |
| `(make-credential-store &key clock random)` | → a store with nothing in it. CLOCK: a function of no arguments → the time in whole seconds, an integer; default `get-universal-time`. Every time the store tells or compares comes from it, so a test moves time without sleeping. RANDOM: a function of N → N octets as a `(vector (unsigned-byte 8))`; **for tests**; without it the store calls `secrets-protocol:random-bytes` each time it needs octets. An argument that is no function: `type-error` |
| `(issue-credential store name &key principal life)` | → the **token** and the `credential`, two values. NAME: a string, what the person calls the device. PRINCIPAL: `(kind name)`, a name string (the person of that name) or NIL (the run's default principal). LIFE: seconds, a positive integer, default 2592000 (thirty days) *(lane's reading)*; NIL: no expiry, only when the issuer says so. A NAME or LIFE of another kind: `type-error`. This is the one moment the token exists outside the hello that presents it: the store does not keep it |
| `(list-credentials store)` | → a fresh list of the `credential` objects, in the order of issue; revoked and expired ones stay on it |
| `(revoke-credential store credential-or-id)` | → the credential, now revoked. Again: the same answer, nothing signalled. An id the store lacks, or a credential of another store: `wire-credential-error`, reason `:unknown`, restart `continue` (nothing is revoked, NIL) |
| `credential` | The record of one credential. Readers: `credential-id` (a positive integer, 1 for the first; no secret), `credential-name`, `credential-principal` (`(kind name)` or NIL), `credential-issued` and `credential-expires` (times of the store's clock; `expires` NIL for none), `credential-revoked-p` |
| `(credential-state credential)` | `:revoked`, `:expired` (the clock is at or past `expires`) or `:live`; revoked wins. A credential once seen expired stays so, whatever the clock says later *(the owner's, Q4)*. `list-credentials` looks at each and so reads the clock |
| `(issue-pairing-code store name &key principal life)` | → the **code** as it is shown, `XXXX-XXXX`, and the time it dies, two values. NAME, PRINCIPAL and LIFE are those of the credential a pairing with this code makes: the issuer's, not the view's. A new code takes the place of the one before: a store has at most one live code *(lane's reading)* |
| `(pairing-code-live-p store)` | True while a code is live: issued, not used, not taken back, younger than 120 seconds, fewer than five failed tries. A code once seen dead stays dead when the clock goes back |
| `(revoke-pairing-code store)` | Takes the live code back → T, or NIL when none was live. For a pairing dialog that is closed |
| `(pairing-url base code)` | → `BASE#pairing=XXXX-XXXX`: the URL a person opens or scans. See "The URL rule" |

- **A token** is 32 octets of the random source, written as 64 characters of lower-case hex: one call for 32 octets per credential. 256 bits; no salt and no slow hash are needed for a secret of that size.
- **What the store keeps** of a credential: the record above and the SHA-256 digest of the token's UTF-8 octets (`crypto-protocol:digest`). Of a code: the digest of its eight characters, when it dies, the tries, and what the issuer said. Never a token, never a code: no slot, no closure, no saved form holds one. `print-object` of a store and of a credential (unreadable, `#<CREDENTIAL 1 "laptop" live>` style: id, name, state) shows no secret; `describe` shows none either.
- **Looking a token up**: the digest of what was presented is compared with the digest of **every** credential by `secrets-protocol:constant-time-equal`, with no early exit and no table keyed by the digest. A code likewise.
- **A code** is eight characters of Crockford's base 32, `0123456789ABCDEFGHJKMNPQRSTVWXYZ` (no I, L, O, U), shown as two groups of four: one call for 8 octets, each character the low five bits of an octet, so every code is equally likely. 40 bits.
- **Entry.** What a person types is taken leniently, at the run end, so every view end may send the text as typed: case is ignored, spaces and hyphens are dropped, `O` reads as `0`, `I` and `L` as `1`. After that it is a code when it is eight characters of the alphabet.
- **Entropy against tries.** A code lives 120 seconds and dies at the fifth failed try. One code at a time, so a guesser has at most five tries against 2^40 values: a chance of about 4.5 in 10^12 per code issued. Six characters would give 4.7 in 10^9; eight was taken *(lane's reading)*.
- **Tries.** Every hello of a 1.1 end with a `pairing` that is not the live code is a try against the live code: a wrong code, a text that is no code, a code of before. At five the code is dead, as if used; the right code is then refused too. With no live code there is nothing to count. A new code starts at nought.
- **A random source that gives something else than N octets** (fewer, NIL, a list): `wire-credential-error`, reason `:random`; nothing is issued. A `secrets-error` of the stack's source passes through as it is.

**Wire 1.1.** Two optional keys in `hello`, two in `welcome`, three reasons. No new message type; the admission table is the one of 1.0.

| Message | New key | Type | Meaning |
|---------|---------|------|---------|
| `hello` | `minor` | integer, 0 or more | the highest minor of major 1 the view speaks. Absent: 0 |
| `hello` | `pairing` | string | a pairing code, as typed or as read from the URL fragment |
| `welcome` | `credential` | string | the token of the credential this pairing made. Only in the welcome that answers an accepted `pairing`; told once |
| `welcome` | `expires` | integer | the whole seconds that credential lives, counted from this welcome. Absent: it does not expire. Only beside `credential` |

They are written after the keys of 1.0, in this order (`minor`, `pairing`; `credential`, `expires`). A value of another kind makes the message malformed, as for any key; null is an absent key, as for any optional key. Example lines, exactly as written:

```json
{"type":"hello","versions":[1],"minor":1,"pairing":"K7QX-2M9D"}
{"type":"welcome","version":[1,1],"run":"run-1","view":1,"class":"full","commit":1,"credential":"9f2c…(64 hex)","expires":2592000}
{"type":"hello","versions":[1],"view":1,"run":"run-1","token":"9f2c…(64 hex)","minor":1}
{"type":"welcome","version":[1,1],"run":"run-1","view":1,"class":"full","commit":4}
{"type":"refused","reason":"pairing","text":"pairing: the code is not accepted"}
{"type":"refused","reason":"expired","text":"expired: the credential has expired"}
{"type":"refused","reason":"revoked","text":"revoked: the credential is revoked"}
{"type":"refused","reason":"token","text":"token: not accepted"}
{"type":"link","link":"detached","reason":"revoked"}
{"type":"link","link":"detached","reason":"expired"}
```

- **Versions.** `(wire-versions)` → `((1 1))`. `versions` in `hello` still lists majors. The run answers `welcome` with `[major, the lower of the hello's minor and its own]`: `[1,0]` to a hello with no `minor` (every 1.0 end), `[1,1]` to `minor` 1 or more *(lane's reading: 1.0 said the run answers its own minor; a run that answered `[1,1]` to everyone would change the text 1.0 ends are sent, and 8 tests and 3 run scripts of 0.2.0 that pin it)*.
- **A 1.0 end never sees 1.1.** A channel whose hello said no `minor` (or 0) gets no key and no reason of 1.1: its `pairing`, if it sent one, is not looked at (no try, the code is not spent); an expired or revoked token is refused with `token`; a session that ends with its credential is told `link detached` with `closed`. Its welcome is the text of 0.2.0 to the character.
- **A 1.1 end facing a 1.0 run** (for the Dart slice): the run drops `minor` and `pairing` as keys it does not know and answers `welcome` with `[1,0]` and no `credential`, or `refused token`. Either way no pairing happened and the code was not spent; the view says so and falls back to a typed token.
- **Refusals.** `expired` and `revoked` are told only to the peer that presented that very token: they tell a holder why to pair again, and tell a guesser nothing. Every way a code can fail (wrong, no code, used, too old, taken back, tried too often, none live) is answered with the one line above, reason `pairing`: a refusal that told a dead code from a wrong one would confirm a guess of an old code and tell a guesser when the tries are spent. A wrong token is refused alike whatever it shares with a real one. No refusal text repeats what the peer sent.
- `protocol.json`: `version` `[1,1]`, the new keys in `messages`, and a member `minors` that says which keys and reasons each minor added (`{"1": {"keys": {"hello": ["minor","pairing"], "welcome": ["credential","expires"]}, "reasons": {"refused": ["pairing","expired","revoked"], "link": ["expired","revoked"]}}}`). `reasons` stays the list of 1.0.

**The run end.**

| Name | Contract |
|------|----------|
| `(make-wire-endpoint run &key … credentials attach-rules)` | CREDENTIALS: a `credential-store`, or NIL. ATTACH-RULES: a policy-protocol policy of the program's, or NIL; see "The attach decision". Anything else: `type-error`. The other keys are as they were |
| `(wire-endpoint-credentials endpoint)` | The store, or NIL |
| `(wire-endpoint-authenticated-p endpoint)` | True when the endpoint was made with `:authenticate` **or** `:credentials`: either way no hello's own claim is taken (so `wire-listener-open` of `ui-wire/ws` is satisfied by a store; without TLS off loopback a store has a signal of its own, `wire-listener-cleartext`) |
| `(wire-connection-credential connection)` | The `credential` the connection attached with, or NIL (no store, a hello accepted by `:authenticate`, before the attach) |
| `(wire-attach-policy)` | The built-in attach rules, a `policy-protocol:policy` |

**How a hello is judged** (the credential fact of the rules below), when there is a version in common; with none, nothing is judged, no function is called and no code is tried.

1. The endpoint has a store, the hello is of a 1.1 end and has `pairing`: the code decides alone; a `token` beside it is not looked at. Accepted: the code is spent, and the view's principal is the one the issuer gave the code. Else `bad-code`, and a try is counted.
2. The endpoint has a store and the hello has a `token` the store knows: `accepted` with the credential's principal when it is live, else `expired` or `revoked`. `:authenticate` is **not** asked: a function cannot rescue a dead credential.
3. The endpoint has `:authenticate`: the function decides, as in 0.2.0 (a principal, a name, T, or NIL: `refused`). It sees the hello as decoded. So tokens a program checks itself keep working beside a store.
4. The endpoint has a store only: `refused`. An endpoint with a store never takes a hello's own `principal`.
5. Neither: `open`; the hello's own claim is taken, as in 0.2.0.

**A pairing.** A code that is accepted is spent by that hello whatever comes after. When the hello is then welcomed, the endpoint issues a credential with the code's name, principal and life and writes its token and `expires` in that welcome; `wire-connection-credential` is that credential. When the hello is refused after all (the run has ended, the id is `:display`, the run denies the view), no credential stays in the store and the code stays spent: the credential stays only when a welcome told its token. When the random source fails at a pairing the hello is refused with `denied`, nothing is attached and the code stays spent *(lane's reading)*. A pairing hello that names a view which a credential attached is refused with `denied` and spends its code: a view end that pairs again leaves `view` out. The paired credential is not renewable: when it expires the person pairs again *(lane's reading)*.

**A session lives as long as its credential** *(lane's reading)*. A connection that attached with a credential is judged again whenever it is pumped, whenever a message of its peer is to be handled and whenever a frame is to be handed to its view. When the credential is revoked or expired by then: the message is not handled and the frame is not written; the view is told `link detached` with reason `revoked` or `expired` (a 1.0 end: `closed`), the channel is closed, and the run gives the view up (`ui-detach-view`), no later than its next step. Sessions of other credentials go on. *(As built, lane's reading:)* a connection served by `wire-serve` also looks at its own session four times a second, so a silent peer is disconnected too. And each pump, message, hello or ended frame of **any** connection of the endpoint gives up every view of that endpoint whose credential is dead, also one that is away; each end is told its own reason. The idle look of a served connection is for its own session only, so an away view with a dead credential can stay on the run's list until something else happens at the endpoint; nobody can return to it. A frame handed over before the revocation is still sent (Q1).

**The attach decision** (ui-wire#2 item 7). The hand-written chain of 0.2.0 is replaced by one policy-protocol policy, `(wire-attach-policy)`, evaluated on the request action `"attach"` with these context facts:

| Fact | Values |
|------|--------|
| `(:version V)` | `:common`, `:none` |
| `(:minor N)` | 0, 1: the minor of this channel |
| `(:credential C)` | `:open`, `:accepted`, `:refused`, `:expired`, `:revoked`, `:bad-code` (above); absent with no common version |
| `(:run R)` | `:live`, `:ended` |
| `(:view W)` | `:display` (the hello's `view` is `:display`); `:own` (it names a view this endpoint attached with the credential this hello presents, or with none, and `run` is absent or this run's id); `:anothers` (such a view that another credential attached, *the owner's, Q2*); `:foreign` (a view of the run this endpoint did not attach, same condition on `run`); `:new` (anything else) |
| `(:principal P)` | `:same`, `:other`: for an `:own` view, whether the hello's principal is the view's |

The rules, in their order. The policy combines `:forbid-overrides`; among forbids the first that holds decides, so the order is the precedence:

| # | Id | Effect | When | Feedback (the refusal's text) |
|---|----|--------|------|-------------------------------|
| 1 | `version` | forbid | `(:version :none)` | no version in common |
| 2 | `pairing` | forbid | `(:credential :bad-code)` | the code is not accepted |
| 3 | `expired` | forbid | `(:credential :expired)` and `(:minor 1)` | the credential has expired |
| 4 | `revoked` | forbid | `(:credential :revoked)` and `(:minor 1)` | the credential is revoked |
| 5 | `token` | forbid | `(:credential :refused)`, `:expired` or `:revoked` | not accepted |
| 6 | `ended` | forbid | `(:run :ended)` | the run has ended |
| 7 | `display` | forbid | `(:view :display)` | the view is not one of this wire |
| 8 | `foreign-view` | forbid | `(:view :foreign)` or `(:view :anothers)` | the view is not one of this wire |
| 9 | `other-principal` | forbid | `(:view :own)` and `(:principal :other)` | the view belongs to another principal |
| 10 | `return` | permit | `(:view :own)` and `(:principal :same)` | |
| 11 | `new-view` | permit | `(:view :new)` | |
| | `denied` | forbid (the default) | no rule permits | the run does not admit this view |

- **Carrying a decision out.** Forbid: `refused`, and the channel is closed. The reason is the rule's id when that is a refusal reason of the wire (`version`, `pairing`, `expired`, `revoked`, `token`, `ended`, `denied`, `malformed`, `not-attached`), else `denied`; on a channel of minor 0 `pairing`, `expired` and `revoked` are told as `token`, a program's rule of that id included; the text is `reason: feedback` (the `version` refusal keeps its text of 0.2.0, "this run speaks …", and its `versions`). Permit `return`: the view is brought back as in 0.2.0; one that a credential attached, for that credential only. Permit `new-view`: `ui-attach-view` as in 0.2.0. What the run itself then refuses (`ui-view-denied`, an id it gave up, a hello that asks for a view that cannot be) is the run's answer and stays as it was.
- **The outcomes of 0.2.0 stand**, case by case: version, then the token, then the end of the run, then `:display`, then a return (for the view's principal only, and at an endpoint with a store for the credential that attached the view), a view the wire did not attach, a new view. A test table walks them at an endpoint with a store and at one with a function.
- **`:attach-rules`** *(lane's reading; as `:admission-rules` lets a program change admission)*: a policy of the program's, laid on the built-in one with `policy-protocol:make-layered-policy` as an inner layer. An inner layer only tightens: its forbid refuses (with `denied` and its feedback, or with its id when that is a reason of the wire, `token` in the place of a reason of 1.1 on a channel of minor 0); its permit opens nothing the built-in rules forbid. It reads the same facts.
- The rules stay in the subset `policy-protocol:policy-to-lisp` compiles (no resource, no obligation), so an endpoint may run generated code; the rules are the source of truth and a test holds the generated function equal to `evaluate-policy` on the table.

**The URL rule.** `(pairing-url base code)` is the only function of ui-wire that writes a secret into a URL, and the secret is a code: `BASE#pairing=XXXX-XXXX`, the code in its shown form whatever way it was typed, after any query and never in it (a fragment is not sent to a server and not in a referrer). BASE is a web address: `http` or `https`, a host, no user or password, no `#`, no space, backslash or control character, which a browser drops or rewrites (else `wire-credential-error`, reason `:url`; a BASE that is no string: `type-error`). A query in BASE is taken as it is: put no secret there. A CODE that is not eight characters of the alphabet after the entry rule, which every token is, signals `wire-credential-error`, reason `:not-a-code`, restart `use-value` (a code in its place). Nothing in the API takes a token for a URL, a header or a command line. For the Dart slice: the page reads `pairing` from the fragment, removes the fragment from the address at once (`history.replaceState`), and sends the code in `hello`.

**Conditions and restarts.**

| Condition | Reason | Signalled by | Restarts |
|-----------|--------|--------------|----------|
| `wire-credential-error` (a `wire-error`) | `:unknown` | `revoke-credential` | `continue` |
| | `:not-a-code` | `pairing-url` | `use-value` |
| | `:url` | `pairing-url` | |
| | `:random` | `issue-credential`, `issue-pairing-code` | |
| `type-error` | | an argument of the wrong kind (`check-type`: `store-value`) | `store-value` |
| `secrets-protocol:secrets-error` | | the stack's random source failed; passes through | |

No report repeats what the function was handed: not a token, not a code, not a part of one. Nothing a peer sends signals out of `wire-pump`: a bad code, a dead token and a malformed `minor` are answered as data.

**What is logged or printed.** ui-wire writes no log line and prints nothing for any of this. A token leaves `issue-credential` as its first value and a paired token leaves in one `welcome`; a code leaves `issue-pairing-code` as its first value. Where the program shows or writes them is the program's act: a token to a child's stdin, a user-only file or a page's memory, never an argument, a URL or a log; a code to the screen.

**Limits.**

- The wire has no channel binding and no proof of possession: a token is a bearer secret, as safe as the channel (loopback, or TLS by the mounting server).
- The store lives in memory, as long as its Lisp object: credentials do not outlive the image.
- Failed token tries are not counted or slowed: 256 bits need no limit.
- A peer that can dial can spend the five tries of a live code: pairing can be denied, not broken.
- The constant-time comparison and the absence of the token from memory cannot be shown through the public interface; the tests check what can be (see Tests).

**Not in this slice, and what to file.**

- The view end: `wire-view` pairs since 0.7.0, with `view/` scripts for it ([below](#ui-wire-070-to-090-the-view-end-pairs-the-suite-as-data-wire-12)). The Dart `ui_wire` and the shells are the next slice. `run/` scripts for 1.1 need a `credentials` member in the harness's `setup`: not built.
- Saving a store, renewing a credential, an audit of refused hellos, limits on the rate of hellos.
- **secrets-protocol:** `constant-time-equal` given strings signals a bare `type-error` from `replace` rather than a checked argument (the docstring says octet vectors). Not needed here; worth a `check-type`.
- **cl-stack#1194** (a seeded or secure random API): the secure one exists (`secrets-protocol:random-bytes`), and a test seam exists (a `secrets-backend` subclass with `backend-random-bytes`, bound in `*secrets-backend*`). A seeded generator was not needed.

<a id="owner-questions-pairing"></a>

**Owner questions.** Each has the stricter choice as the default the contract and the tests use.

| # | Question | Default taken |
|---|----------|---------------|
| P1 | The default life of a credential | 30 days; none only by an explicit `:life nil` |
| P2 | May a credential be issued with no expiry at all | Yes, only when the issuer says `:life nil` |
| P3 | Is a paired credential renewable (a fresh token before it expires) | No: pair again |
| P4 | Code length, life and tries | 8 characters (40 bits), 120 seconds, 5 tries; no option changes them |
| P5 | Several live codes at once | No: one per store, a new one replaces the old |
| P6 | Does revoking or expiry end a session that is attached, or only refuse the next hello | It ends the session |
| P7 | Do refusals tell a wrong code from an expired or used one | No: one answer |
| P8 | May a store be saved and loaded (hashes only) so a paired device outlives a restart | Not built |
| P9 | A token in browser storage, a token in a URL, a longer code life | Not offered; each needs the owner |
| P10 | The `minor` key of `hello` against a run that answers `[1,1]` to every end | `minor`: a 1.0 end is sent the text of 0.2.0 |
| P11 | `expires` as seconds from the welcome, against a time of day | Seconds from the welcome: no clock of the view is trusted |

**Whose decision, as built** (`ui-wire` 0.3.0, 2026-12-25; Q3 in 0.4.0). The owner's: the list "What the owner decided" at the top of this section, and the answers to these four questions of the independent review (2026-12-26). Everything else is the lane's.

| # | Question | The owner's answer |
|---|----------|----------|
| Q1 | Must a revocation reach frames that already wait, and sessions nobody pumps, at once | No: frames that already wait are not dropped, since a served session ends within a quarter of a second. A session ends at the next pump, message or frame; a frame handed over before that is still sent |
| Q2 | Is a view bound to its principal, or to the credential that attached it | To the credential, as built. A view that `:authenticate` admitted has no credential and returns for its principal; so give codes and credentials a principal where both are used |
| Q3 | Should an endpoint with a store and a cleartext listener off loopback signal, as one with no authentication does | Yes: `start-wire-listener` signals `wire-listener-cleartext`, restart `continue` (`ui-wire` 0.4.0, [ui-wire#16](https://github.com/egao1980/ui-wire/issues/16); see "In clear" in the `ui-wire/ws` contract) |
| Q4 | Is expiry final when the clock goes back | Yes, as built |

**Tests** (`ui-wire/tests`, Rove; 50 sealed tests in three files, 180 with those of 0.2.0; 32 more after the reviews, 212 as published; exported names only; no sleeping but for a served connection's reader thread).

| Suite | Checks |
|-------|--------|
| `credential-test` (16) | issue, list, revoke and their values; lives and the clock; revoke by id, again, of another store, `continue`; no token and no code in what a store or a credential prints or `describe`s, nor from any reader; the default source is `secrets-protocol:random-bytes` under the backend in force (a noting `secrets-backend`), 32 octets a token and 8 a code; a given source is the only one asked; a source that gives too little; the digest goes through `crypto-protocol` (a noting `crypto-backend`) over the token's UTF-8 octets; the code's shape, alphabet (every character, no other), life; 200 codes differ; a code taken back; `pairing-url` (fragment only, after a query, the shown form, a URL with a fragment); a token or anything that is no code signals, the report repeats nothing, `use-value` |
| `pairing-test` (29) | the texts of the 1.1 keys both ways and what is malformed; a token of the store attaches with the credential's principal; no principal is the run's default; an endpoint without a store; a wrong token refused alike at any mismatch position, shorter, longer, in upper case; expired and revoked, to a 1.1 end and to a 1.0 end; the last second of a life; revoking ends sessions (pumped and served, at a message and at a frame), expiry too, others go on; a code accepted once, the welcome's credential and `expires`, the credential then attaching alone, the code again; the issuer's life; typed forms of a code; every way a code fails answered with one message; the code's 120th second; four tries and five, a text that is no code as a try, a new code at nought; one code at a time; a code spent by a hello that is then refused (three ways) with no credential left; a 1.0 hello cannot pair and costs no try; a code beside a token; the welcome of 0.2.0 to the character; the minor answered; the exact texts of the welcome and of each refusal; `:authenticate` beside a store, not asked for a store's token, a code or a dead credential; arguments that are no store and no policy; nothing signals from the pump |
| `pairing-review-test` (32) | what two independent reviews found: no reason of 1.1 to an end of 1.0 through a program's rule; a silent served session and an away view end with their credential; a return is for the credential that attached the view; dead is final when the clock goes back; no credential without a welcome that told it; what base `pairing-url` takes; no message is handled once its session is over, at whatever reading of the clock the credential dies |
| `attach-policy-test` (5) | the rules as data through policy-protocol's readers (ids in order, effects, feedback, the default, the relations read); a table of 27 fact sets and what is decided; the same table through the function `policy-to-lisp` writes; the outcomes of 0.2.0 at an endpoint with a store and at one with a function; a program's rules tighten and never open |

Two expectations of 0.2.0's tests change with the wire's version, and nothing else of them: `the-message-table-is-data` (the four new keys, `(wire-versions)` → `((1 1))`) and the data file `protocol.json`.

**Proved before sealing** (2026-12-25, a throwaway prototype loaded into one image, never in `src/`): with it all 180 tests of `ui-wire/tests` and all 122 of `ui-wire/ws/tests` pass; without it the 50 new tests and the 2 changed ones fail. Twenty wrong prototypes were each caught by at least one test (a reusable code, code and token expiry ignored, the revoked flag ignored, tries not counted, the token kept, a token accepted for a URL, 1.1 members to a 1.0 end, a refusal that tells an old code from a wrong one, a private random source, a digest outside crypto-protocol, the program's rules ignored, sessions not ended, a credential left behind, a function rescuing a dead credential, a report or a refusal that repeats a secret). Not detectable through the public interface, and so not tested: that the comparison is `constant-time-equal` and has no early exit, and a token kept where neither a slot nor a printed form shows it.

### ui-wire 0.7.0 to 0.9.0: the view end pairs, the suite as data, wire 1.2

As built, 2026-12-27 ([ui-wire#14](https://github.com/egao1980/ui-wire/issues/14), [ui-wire#4](https://github.com/egao1980/ui-wire/issues/4)). The details are in the [README](https://github.com/egao1980/ui-wire#readme).

**0.7.0, the view end of 1.1.** `(make-wire-view :pairing code)` says the code in its first hello, with no `token`, `view`, `run` or `commit`, and on one channel only. The credential of the welcome that answers it is the view's token from then on; one nobody asked for is ignored. `:minor 1` with a `:token` is told `expired` and `revoked`: `wire-refused` at a hello, `wire-view-detach-reason` in a session. Without either the view is an end of 1.0, as before. Ten scripts of `view/` have a `minor` in their `setup`.

**0.8.0, the suite as data.** `values.json` has the value table as vectors, and `gallery/*.json` ten sessions of ui-protocol's gallery, written by the system `ui-wire/sessions`. The README says what an end that is not Lisp does about packages, unknown classes, `null` and `false`, and numbers.

**0.9.0, wire 1.2.** The owner approved the version and its change of the sealed message table on 2026-12-27. Three optional keys, no new message type, the admission table as it was:

| Key | Of | Says |
|-----|----|------|
| `classes` | `frame` | `[[class, [ancestor, …]], …]` for each class the frame creates that is not in `capabilities.catalog` of the hello: the ui node classes above it, nearest first, without `ui-node`. Nothing to a view that says no catalog |
| `assets` | `welcome` | `[[name, url], …]`, what the program declared with `:assets` of `make-wire-endpoint`. A URL is http or https with a host, and no user, query, fragment or step up its path; another signals `wire-asset-error`, which does not repeat it |
| `source` | an event | the handle of the node a drop drags. One the view was not sent is refused `gone`, and the event does not reach the run |

- An end of 1.0 or 1.1 gets and sends the texts of 0.8.0, compared with a recording of it, pairing included.
- No message asks for an asset: a name that is not in the table has no URL. The whole table goes to every attached view of 1.2, so only what each may load belongs there.
- A drop with a source is judged by the rule "not on itself" and by the program's own on `(:drop ID SOURCE POSITION)`. One without is applied unjudged, as before.
- On a channel of 1.2 the attach rules read both `(:minor 1)` and `(:minor 2)`, so a rule on `(:minor 1)` keeps its meaning.
- Scripts: six for each end, in `tests/conformance/1.2/`, `(conformance-scripts :minor 2)`.
- Tests: 261 in `ui-wire/tests`, 145 in `ui-wire/ws/tests`.

**0.10.0, limits and closing** (2026-12-27; [#7](https://github.com/egao1980/ui-wire/issues/7), [#8](https://github.com/egao1980/ui-wire/issues/8), [#10](https://github.com/egao1980/ui-wire/issues/10), [#11](https://github.com/egao1980/ui-wire/issues/11)). The texts on the wire are those of 0.9.0.

- `(wire-connection-close connection)` closes a connection of the run end from any thread; its view is away and may return. `channel-close` of a memory channel wakes every thread that waits in `channel-receive`.
- `wire-serve` puts at most 64 messages or 1048576 characters of a connection into the run's queue, and reads no more until the run has caught up.
- `:reports` of `make-wire-view` also takes rows `(class event prop)`, and `t` for ui-protocol's own table (`ui-reported-props`). The recorded gallery sessions play against the Lisp view with it.
- `ui-wire/ws`: see [Limits](#ui-wirews-limits-0100).
- Tests: 276 in `ui-wire/tests`, 175 in `ui-wire/ws/tests`.

Not built: scripts of 1.1 for a **run** end (the `setup` needs a `credentials` member); assets declared after the endpoint is made; `data:` URLs.

### UFL pairing contract (the view end pairs, `ui-flutter` 0.3.0)

**Contract (2026-12-25, written before the code; corrected to what was built after an independent review).** The Dart half of the section above: `ui_wire` speaks wire 1.1, and the shell takes a pairing code. Every line is the lane's reading, except where it repeats what the owner decided there. No new Dart package: `flutter_web_plugins`, which the shell names now, is part of the Flutter SDK.

**`ui_wire`.** `wireVersion` is `[1, 1]`, and the message table has the four keys of 1.1.

| `WireView` | Contract |
|------------|----------|
| `hello` | Always says `minor` 1. A run of 1.0 drops the key |
| `WireView(pairing: CODE)` | The code, sent as it was typed. A hello that says it has no `token`, `view`, `run` or `commit`: a view that pairs is a new view, and the code decides alone. Said on one channel only: a view that is connected again after the link broke does not repeat it, since it may be spent. `retry` after a `version` refusal does repeat it, since the run judged nothing; `retry` before any answer does nothing |
| `askedToPair` | True when the last hello said a code |
| `paired` | True when `token` is a credential that a pairing gave |
| `token` | The token of the next hello: the one given at the start, then the `credential` of the welcome that answered the code. A `credential` in any other welcome is ignored |
| `credentialLife` | The `expires` of that welcome, in seconds; null when it said none |
| `detachReason` | The reason of the `link detached` that ended the last session, or null |
| what it keeps | The code until it is answered, the token while the view lives. Neither is in `state()`, in an error's text or on standard output |

**Words** (`ui_flutter`: `closedWords(view)` gives a title and a text; `UiView`'s closed page and the shell's connect screen both show them).

| The run said | Title | Text |
|--------------|-------|------|
| refused `pairing` | Not paired | The pairing code is not accepted. It may be mistyped, used or too old: ask for a new one. |
| refused `token` to a hello with a code | Not paired | This run takes no pairing codes. Type a token instead. |
| refused `token` to a device that paired (a run that was started again has an empty store) | Not paired | The run does not know this device (any more). Pair again with a new code. |
| refused `expired`, or `link detached` with it | Credential expired | This device has to pair again, with a new code. |
| refused `revoked`, or `link detached` with it | Credential revoked | The run no longer accepts this device. To come back, pair again with a new code. |
| any other refusal | Refused: REASON | the run's text, and the versions it speaks |
| the end, or another `link detached` | Closed | The run closed this view. |

**The shell.**

- The connect screen has a field for a pairing code beside the token's. Given both, the code is used. The field says what becomes of the credential: *kept in memory until you disconnect, not stored*.
- **Storage: none.** The credential is in the memory of the process or the page. A shell that is closed pairs again. The platform's own store (Credential Manager, Keychain, Keystore) needs a plugin, which needs the owner; browser storage is not used (P9).
- When the link drops, the shell returns as the same view with the credential the welcome gave it.
- The link breaks after the code was said and before an answer: the shell does not try again; it says that the code may be spent. No run answers at all: the code was not said and stays in the field.
- Welcomed with no credential although a code was said (a run that authenticates nobody, or one of 1.0): the shell shows the view and says that the run gave no credential.
- **The page's fragment.** `#pairing=CODE` is taken before the first widget is built, and removed from the address with `history.replaceState`; the rest of the address stays. **The code then waits in its field for Connect** *(the owner's, 2026-12-26; `ui-flutter` 0.4.0)*: the connect screen shows it with the page's own address, says that a link brought it, and nothing is sent, neither a dial nor a hello, before the person presses Connect (or Enter in a field). Anybody can write a link: one could spend a try of the live code, or attach the person to a view that acts for another principal. A reload does not bring the code back; the page is then one without a link and connects by itself. When such an address is opened in a page that is already there (`hashchange`) the same holds, also when it comes between the page's start and its first frame: a connection the page begins by itself never says a code. A connected shell does not take it. A fragment that speaks of a pairing and holds no code (`#pairing=HELLO`, `#/pairing=X`, a bad escape) is removed too: the page waits, with an empty field, and says so in words; the text is not shown. What has the form of a code is what the run's entry rule accepts. What a connection says that ended after a link came is marked "Before this link". Flutter's own URL strategy is switched off (`setUrlStrategy(null)`): with it the fragment would be taken for a route, and a route that does not exist is printed with its name.
- A command line takes no code, and its `--url` neither query nor fragment; the desktop shell takes the code on the connect screen.

**Limits.** The browser's own history may keep the address as it was opened: the code in it is spent. Until the program runs (about a second), the address bar shows the code. Whoever holds the device's memory has the token. A link still brings a code of its writer's choosing: a person who presses Connect on a link they did not ask for spends a try, or attaches to a view that acts for the writer's principal. The screen says so.

**Tests.** `dart test`: the keys both ways; the hello of a pairing; the credential kept, used for the return, ignored unasked; the code not repeated; no secret in `state()`. `flutter test`: each row of the words; the shell's typed code, its return, each refusal, a break before the answer, no credential, a code from the page, which waits for Connect, and one that comes later (before the first frame, idle, dialling, away, connected), a link with no code, two presses of Connect, a channel that is closed at once. Rove `page-test`, in the built page over a real listener with a credential store: a link sends nothing by itself (no dial, no view, the code still live), a reload does not bring it back, what is no code is said in words; after Connect a code in the fragment attaches the page and is gone from the address, the storage, the requests and the console; a revoked credential ends the view with its words; a typed code pairs again.

### The desktop shells on macOS and Linux (`ui-flutter` 0.5.0)

Issue: [ui-flutter#16](https://github.com/egao1980/ui-flutter/issues/16). `app/macos` and `app/linux` are the template of Flutter 3.50.4, with no new package. The macOS application is sandboxed; its entitlements add dialling out and the files the person picks. `(built-shell-pathname)` names the place of this machine's build (`flutter build windows`, `macos` or `linux`), NIL on a platform without one, and `find-shell` and so `launch-shell` start it.

| Platform | State | Where |
|---|---|---|
| Windows x86-64 | built and run, live tests | a Windows 11 workstation, by hand |
| macOS arm64 | built and run, live tests | GitHub's hosted `macos-latest`, `desktop.yml` |
| Linux x86-64 | built and run, live tests | GitHub's hosted `ubuntu-latest` in the stack's CI container, `desktop.yml`: Xvfb, no window manager, software GL |
| Intel Macs, Linux arm64, Wayland, a Linux desktop session | not run | |
| signing, notarisation, store packages, installers | not done | |

- **`desktop.yml`** is started by hand and by nothing else. It checks the size and the SHA-256 of the Flutter archive before it unpacks it, builds the shell, and runs the whole Rove suite with `UI_FLUTTER_LIVE=1`. It uses hosted machines only: the live tests open the shell's window, the build needs a full Xcode, and a sandboxed application leaves a container in the home directory. None of that belongs on a personal Mac.
- **The live tests** (`tests/live-test.lisp`) run the shell against runs in the same Lisp, on 127.0.0.1: `launch-shell` starts the built shell with a token on its standard input, its view attaches, `stop-shell` ends it; clicks, a form, a typed pairing code, and the code of a link that dials only after Connect; a shell that returns by itself when another run takes the port. Where they were asked for, a missing toolchain or a shell that is not built fails. [Run 51885483761](https://github.com/egao1980/ui-flutter/actions/runs/51885483761) (2026-12-26): 133 tests passed on macOS 26.7.3 and in the Linux container; the tests of the web page were skipped there, for want of a web build. Films of both: cl-stack-demos `harness/ui-flutter`.

### The harness runs from a copy, and a dial has a limit (`ui-flutter` 0.8.0)

Issues: [ui-flutter#8](https://github.com/egao1980/ui-flutter/issues/8), [ui-flutter#10](https://github.com/egao1980/ui-flutter/issues/10).

**The copy.** Files of the installed system are only read. `(harness-directory)` is `ui-flutter/VERSION-DIGEST/` in `uiop:xdg-cache-home`: `XDG_CACHE_HOME`, else `~/.cache/`, on Windows `cache\` of the local application data. It holds `bin/`, `lib/` and a `package_config.json` of its own. `ui_wire` needs no other package to run, so pub resolves and fetches nothing, and dart writes nothing. DIGEST is of the contents: an edited checkout has another copy. Whoever starts a harness first writes every file that is missing or different, each under a name of its own that is then renamed, so nobody starts from half a copy and several may start at once. It cannot be written: `harness-copy-error`.

**The shell that is not there.** The published package holds no built shell. `find-shell` looks at `*shell-executable*` and at `(built-shell-pathname)`, nowhere else, and `shell-not-found` names that place.

**The dial.** `connectWebSocket(uri, {protocols, timeout})` of `ui_wire` gives a server `handshakeTimeout`, 10 seconds, from the dial to its answer. Past it the connection is let go, the error is a `TimeoutException`, and an answer that comes later opens nothing. The shell takes it as any dial that failed: a return follows on the schedule, to the same address and as the same view; a first dial goes back to the connect screen, with a pairing code still in its field, since nothing was said. A redirect of the handshake is an error (dart:io followed it before; a browser never does): the hello may hold a credential, and goes to the address that was dialled or nowhere.

Not covered: a server that opens the WebSocket and never answers the hello.

### Wire 1.2 in the Dart end (`ui-flutter` 0.9.0)

Issue: [ui-flutter#28](https://github.com/egao1980/ui-flutter/issues/28). It speaks wire 1.2 with a run that does, and 1.0 or 1.1 as before with an older one; only its hello has two keys more, `minor` 2 and `capabilities.catalog`, which such a run ignores.

- **Classes.** A class the catalog does not have is shown as the nearest of the ancestors the run tells, and by the degrade rule without one. In ui-protocol 0.23.0 `make-instance` of such a class loses `:on-drop`, `:drag` and the other extension props ([ui-protocol#113](https://github.com/egao1980/ui-protocol/issues/113)); `(change-class (ui:stack children :on-drop …) 'tile)` keeps them.
- **Pictures.** `image` and `icon` load what the welcome declares under their name, and nothing else; an `image` whose source is a URL is not loaded. The URL is asked as it is given, `http` or `https`, with no cookie, token or referrer. No redirect is followed, not even on the same host. 8 MiB and 20 seconds are the limits. What fails, or is no picture, is a box with the `:alt` or the `:label`.
- **In the page** the browser asks, so its policy must allow it: `(serve-shell endpoint … :asset-origins '("https://assets.example"))` puts the origins into `connect-src`, and the server of the pictures must allow the page's origin (`Access-Control-Allow-Origin`). What is no origin is `asset-origin-error`, restart `continue` leaves it out. The endpoint has no reader of its assets, so they are named twice ([ui-wire#26](https://github.com/egao1980/ui-wire/issues/26)).
- **Drag and drop.** Every node but the window takes `:drag` and `:on-drop`. A mouse or a pen drags at once, a finger after a long press. The first and the last quarter of a child are `:before` and `:after` it. The event's `source` is the node dragged, and only a drag that began in the same view is taken. There is no way to drag with the keyboard, and files from the desktop are not taken.
- **Idle views keep their connection.** It needs ws-backend-websocket-driver 0.13.0: 0.11.0 to 0.12.0 ended a WebSocket that said nothing for 20 seconds, and the shell dialled again. The server now pings, which the browser and Dart answer by themselves.
- **The suite is ui-wire's.** `packages/ui_wire/test/conformance/` holds ui-wire 0.9.0's protocol, value vectors, view scripts and gallery sessions, with their sums. The golden session functions of ui-flutter (`record-golden-session` and the rest) are gone: `ui-wire/sessions` has them as `record-gallery-session` and so on. What the sections above say of golden sessions is what 0.8.0 had.

Demo with a film: cl-stack-demos `harness/ui-flutter`, section 12.

### `ui-wire/ws` contract (the wire over a WebSocket)

Issue: [ui-wire#3](https://github.com/egao1980/ui-wire/issues/3). ui-wire **0.2.0**. Part of slice UFL0. It is the channel the Flutter shells use, and any other view outside the image.

**Built on the stack, checked 2026-12-25 on Windows 11 with SBCL 2.6.11:**

- The listener is `http-server-protocol` 0.9.0 with `http-server-backend-hunchentoot` (`serve`, port 0 gives a free port, `server-port` reports it). Its app is a Clack app; the wire path answers with `ws:upgrade` of ws-protocol **0.9.0** and `ws-backend-websocket-driver/server` **0.12.0**.
- Two gaps were found and fixed in their owners first: a server could not select a subprotocol, so a browser that offered one could not connect ([ws-protocol#35](https://github.com/egao1980/ws-protocol/issues/35)); the HTTP/1.1 server's systems were not dependencies of the backend ([ws-backend-websocket-driver#45](https://github.com/egao1980/ws-backend-websocket-driver/issues/45)).
- One gap is open: the stack serves no static files ([middleware-protocol#6](https://github.com/egao1980/middleware-protocol/issues/6)). The listener therefore takes a Clack app for every request that is not the wire (`:app`); `serve-shell` of the web shell passes the static-files app there when that issue has shipped. Nothing in `ui-wire/ws` reads a file.

**System and package.** `ui-wire/ws`, a secondary system of ui-wire (UFL decision 6); package `ui-wire.ws`, nickname `stack-ui-wire-ws`. It depends on `ui-wire`, ws-protocol 0.9.0, `ws-backend-websocket-driver/server` 0.12.0, http-server-protocol 0.9.0, `http-server-backend-hunchentoot`, policy-protocol, bordeaux-threads. Tests: `ui-wire/ws/tests`, run by the test-op of `ui-wire/ws`. `ui-wire` itself gains one export, `wire-endpoint-authenticated-p`.

**The subprotocol.** `+wire-subprotocol+` is `"ui-wire.1"`: the wire's major version. `wire-dial` offers it, the listener selects it. A client that offers none is accepted (a tool, a test): the version is settled by `hello` in any case.

**API**

| Name | Contract |
|------|----------|
| `ws-channel` | A `wire-channel` over one ws-protocol connection, either end. The channel rules of UW hold as for a memory pair: whole messages in order; `channel-send` on a closed channel signals `wire-channel-closed`; `channel-receive` gives a string, NIL after `:timeout` seconds without one, `:eof` once the channel is closed and what arrived before is read; `channel-close` is idempotent and closes the WebSocket; `channel-open-p` is false after either end closed. Any thread |
| `(make-ws-channel connection)` | The channel of CONNECTION, a ws-protocol connection whose `:message`, `:close` and `:error` handlers the channel sets. Call it before the connection can deliver a message: in `:on-connect` on a server |
| `(ws-channel-connection channel)` | The ws-protocol connection |
| `(wire-dial url &key backend headers verify ca-path)` | A `ws-channel` to the listener at URL (`ws://` or `wss://`), offering `+wire-subprotocol+`. A failure to connect, or an answer that does not select the subprotocol, signals `wire-dial-error` |
| `wire-dial-error` | A `wire-error`: `wire-error-reason` is `:unreachable`, `wire-dial-error-url` the URL, `wire-dial-error-cause` the ws-protocol condition |
| `(make-wire-listener endpoint &key host port path origins app on-accept backend)` | A stopped listener for ENDPOINT. HOST `"127.0.0.1"`, PORT 0 (a free one), PATH `"/ws"`. Signals `wire-listener-open` when HOST is not loopback and ENDPOINT has no `:authenticate` |
| `(start-wire-listener listener)` | Binds and listens; returns LISTENER. Started twice: no second server. Signals `wire-listener-cleartext` first (0.4.0), see "In clear" |
| `(stop-wire-listener listener)` | Stops accepting and closes the channels it accepted, so each view reads `:eof` and is away. Idempotent |
| `(with-wire-listener (var endpoint &rest keys) &body)` | Make, start, BODY, stop |
| `wire-listener-port`, `wire-listener-url`, `wire-listener-running-p`, `wire-listener-endpoint`, `wire-listener-on-accept` | The bound port (the real one after a start with port 0); `ws://HOST:PORT/PATH`; a boolean; the endpoint; the function below |
| `(wire-listener-app listener)` | The listener as a Clack app, to mount in a server of one's own. The listener's own server runs exactly this |
| `wire-listener-open` | An `error` (a `wire-error`, reason `:open`): a listener anyone on the network can reach, in front of an endpoint that takes each hello's own claim. Restart `continue` makes the listener anyway |
| `wire-listener-cleartext` | An `error` (a `wire-error`, reason `:cleartext`, 0.4.0): a listener known off loopback, without TLS, in front of an endpoint with a credential store. Reader `wire-listener-cleartext-hosts`. Restart `continue` listens anyway |
| `(wire:wire-endpoint-authenticated-p endpoint)` | True when ENDPOINT was made with `:authenticate`. New in ui-wire 0.2.0 |

**What the app answers**

| Request | Answer |
|---------|--------|
| the wire path, a WebSocket upgrade, origin allowed | the upgrade, selecting `ui-wire.1` when offered; `(wire-accept endpoint channel)` and ON-ACCEPT of the new `wire-connection` run before the handshake answer is written. ON-ACCEPT defaults to `wire:wire-serve` (a run with a loop); a test or a hand-stepped run passes a function that keeps the connection and pumps it |
| the wire path, a WebSocket upgrade, origin refused | 403, no upgrade, nothing reaches the endpoint |
| the wire path, a `Host` that names none of HOSTS | 403, before anything else and whatever the origin (as built after review) |
| the wire path, an upgrade that offers only other subprotocols | 400 |
| the wire path, ON-ACCEPT signals | that channel is closed, the HTTP server answers 500, the listener serves on |
| the wire path, the listener is stopped (a mounted app) | 503 |
| the wire path, not an upgrade | 426 with `Upgrade: websocket` |
| any other path | what APP answers; without APP, 404 |

**Origins.** A browser sends `Origin` with every WebSocket handshake and applies no same-origin rule to it, so any page the user has open can dial a listener on loopback. The listener decides, by a policy (policy-protocol), in this order:

1. no `Origin` header: allow (not a browser);
2. `Origin` equal to the request's own origin, `http://` or `https://` plus its `Host` header, and that `Host` names one of HOSTS: allow (the page this listener served). Without the host condition a page that rebinds its DNS name to 127.0.0.1 would pass (ui-wire#6);
3. `Origin` in ORIGINS, a list of origin strings, or ORIGINS is `:any`: allow;
4. otherwise: deny.

**Hosts (added after the independent review).** `make-wire-listener` takes `:hosts`, the names the listener is known by (no port, no brackets, case ignored), or `:any`; reader `wire-listener-hosts`. Default: the loopback names when HOST is loopback, else HOST itself; a wildcard bind knows no name until `:hosts` is given, and a given list is the whole list. A listed origin or `:any` origins do not excuse a foreign `Host`. `wire-listener-open` (reader `wire-listener-open-hosts`) is decided at make time from HOST and HOSTS. `:origins`, `:path` and `:hosts` are checked at make time (a `type-error` with `store-value`). A failed bind is http-server-protocol's `http-server-bind-error` and leaves the listener stopped and startable. `stop-wire-listener` closes every channel even when one close fails and forgets the server only once it stopped. Known limit: a default loopback listener mounted with `wire-listener-app` in a server bound off loopback cannot see that bind; give it `:hosts` and an endpoint that authenticates. An app beside a loopback listener checks `Host` itself.

**In clear** *(the owner's, Q3, 2026-12-26; `ui-wire` 0.4.0)*. The listener's own server has no TLS (W6), and a pairing tells the token to whoever reads the network. So `start-wire-listener` signals `wire-listener-cleartext` when the endpoint has a credential store and HOST, or one of HOSTS, is not loopback, before anything is bound and at each opening. As built (the lane's):

- Loopback is `localhost`, `::1` and a dotted address in `127.0.0.0/8`, by spelling; no name is ever looked up. A wildcard bind (`0.0.0.0`, `::`), `:hosts :any`, any other name and another spelling of a loopback address (`127.1`) are off loopback: the mistake is a question too many, never one too few.
- A public name in HOSTS counts on a loopback bind as well: that is a listener behind a proxy. When the proxy ends TLS, `continue` is the right answer, and what the restart is for.
- It is signalled at the start, not when the listener is made: `wire-listener-app` mounted in a TLS server of one's own opens nothing in clear and is not asked about. A mount in a server without TLS is not seen.
- An endpoint with only `:authenticate` signals nothing, as before: its tokens are the caller's, and the listener does not know what they are. The same cleartext warning applies to them.
- It is its own type beside `wire-listener-open`, so a handler that waves one through does not wave the other. `serve-shell` handles neither.

A message that is not text (a binary frame) is not a wire message: the channel closes the connection (status 1003) and reads `:eof`.

#### `ui-wire/ws` limits (0.10.0)

What one peer may hold on to. Each limit is an option with a default, NIL is none, and a client that says hello when it connects and reads what it is sent notices none of them.

| Option of `make-wire-listener` | Default | Beyond it |
|---|---|---|
| `:hello-timeout` | 10 s | a socket that has said nothing is closed with 1008 |
| `:max-handshakes` | 32 | with so many sockets open that have said nothing, the next is answered 503; `:app` is served on |
| `:max-inbox-size` | 1048576 characters | the reader waits, and so, through the socket, does the peer |
| `:max-outbox-size` | 8388608 characters | the view does not read: its channel is closed, and it is away |

- `make-ws-channel` and `wire-dial` take the last two. A message counts its characters and 64 more, and is taken whole while the queue is below the limit.
- The endpoint's `:max-message-size` (`wire-endpoint-max-message-size`) reaches the backend a listener makes for itself, as four octets a character: a longer message ends with 1009 before it is whole. A backend given by the caller keeps its own limit.
- `channel-send` puts the text into the outbox, and a thread of the channel writes it: a peer that stops reading holds up neither the run nor another view. A close lets what was sent go out, for one second at most.
- `(resume-wire-listener listener)` takes views again after a stop without binding, for a listener that is mounted; `(wire-listener-accepting-p listener)`. `wire-listener-url` of a wildcard bind names the loopback address.
- `wire-dial-error-status` and `wire-dial-error-answer`: the HTTP status and text of a refusal, the text as one line of 200 characters at most without control characters. Both are in the report. NIL when the server gave none.
- A view end has to answer Pings, as every WebSocket library does by itself: a listener on `ws-backend-websocket-driver` 0.13.0 or later gives up a peer that says nothing for two times its `:ping-interval` (30 s).

**Locked decisions**

| # | Decision | Why |
|---|----------|-----|
| W1 | The server is http-server-protocol's, the upgrade `ws:upgrade`; no `ws:make-server` | One listener for the wire and for the page (`:app`), and the stack's own HTTP server rather than a second one |
| W2 | The subprotocol is `ui-wire.1`; offering none is accepted, offering only others is refused | A browser needs an answer to what it offered; a tool needs no ceremony |
| W3 | The token stays in `hello` (UW decision 20). The listener reads no header, cookie or query for it | One place for it on every transport |
| W4 | Origin check as above, on by default | Cross-site WebSocket hijacking of a loopback listener is the default failure of such servers |
| W5 | A listener bound to or known by a host off loopback, in front of an endpoint without `:authenticate` is an error with `continue` | UW says the hello's claim is "never on a network"; the listener is where a network starts |
| W6 | `wss` is the mounting server's: `wire-listener-app` under a TLS server. The listener's own server is cleartext | cl-stack-ssl on the server side is not checked on Windows yet; no half-tested TLS |
| W7 | No reconnect in `wire-dial`. A `wire-view` is connected again by its owner, as over any channel | UW: the view keeps its state, the channel is replaceable |

**Tests** (`ui-wire/ws/tests`, Rove, real loopback sockets)

| Suite | Checks |
|-------|--------|
| `ws-channel-test` | the channel rules over a socket, both ends: order both ways, text outside ASCII, close then `:eof` after what was sent, send on a closed channel, the receive timeout, a binary message, the subprotocol on both ends; `wire-dial` to nothing and to a server that selects no subprotocol |
| `ws-listener-test` | port 0 and the URL; start twice, stop twice; the answers of the app (403, 426, 404, APP); the four origin rules; `wire-listener-open` and its restart; `wire-endpoint-authenticated-p`; stop makes the view away |
| `ws-cleartext-test` | what is loopback, host by host; the signal and its restart, on a stand-in server that binds nothing; `:authenticate` alone; a mounted app; a start that waits for a stop |
| `ws-review-test` | what the independent review asked to pin: the hosts and the `Host` rule, stop and start on failure paths, argument validation, the 400, 500 and 503 answers, origin edge cases |
| `ws-session-test` | check 5 of "What a Lisp-side test checks": a `wire-view` over `wire-dial` against a headless run behind a listener attaches and follows, the offline story with a real broken socket, at most once across it, a refused view, the end, and the differential test against a headless view |

## Webview backend rules (U1)

From the CLOG read-through (decision 12):

1. **Bulk first paint.** The first commit is one canvas-rendered document. It is not sent as ops.
2. **Bulk subtrees.** The backend folds the `create` and `insert` ops of a new subtree (reconciler rule 2) into one HTML fragment and one swap.
3. **One frame per commit.** All swaps of one reconcile go out as one SSE event with the commit's sequence number. A view never shows half a commit.
4. **Fixed event payloads.** One static script (CSP `script-src 'self'`) holds a table from event kind to the fields sent. There is no generated script per node and no `eval`.
5. **Helper executable.** It gets title, size and the loopback URL. The token comes on stdin or in the environment, never in `argv`. It binds no functions into the page. It exits when its stdin closes or its last window closes.

## U1 contract (ui-backend-webview 0.1.0)

The contract of slice U1: `egao1980/ui-backend-webview`, the first backend of ui-protocol (0.3.0) that shows something. The Rove tests in that repository's `tests/` are the specification; this section says what they mean. What the contract chose where this brief was open is in [U1 contract decisions](#u1-contract-decisions).

### Systems

| System | Depends on | Holds |
|--------|------------|-------|
| `ui-backend-webview` | ui-protocol 0.3.0, canvas-protocol 0.8.1, html-protocol 0.7.1, rpc-backend-htmx 0.7.1 (+ `/canvas`), sse-protocol 0.2.0, http-server-protocol 0.9.0 with http-server-backend-hunchentoot, secrets-protocol 0.4.0 with crypto-backend-ironclad, json-protocol 0.22.0, process-protocol 0.14.0 with process-backend-uiop, bordeaux-threads | the backend class, every backend generic function, the loopback server, the static script, the `:browser` mode. No native library |
| `ui-backend-webview/window` | the core, [cl-stack-webview](cl-stack-webview.md) 0.12.0.1, image-protocol 0.4.0 with image-backend-lisp 0.1.0, cl-stack-pathlib | the `:helper` and `:in-process` modes and `backend-capture`. Loading it is what makes the two modes available |
| `ui-backend-webview/tests` | the core (not `/window`), ui-protocol/headless and /gallery, the stack HTTP client (http-protocol, http-backend-async, event-backend-libuv), sse-protocol, html-protocol with html-backend-plump, browser-protocol/launch, Rove 0.15.1, rove-fixtures 0.1.2 | the sealed tests; `cl-repo test --system ui-backend-webview` |

### API

Package `ui-backend-webview`, nickname `stack-ui-webview`.

| Symbol | Thread | Contract |
|--------|--------|----------|
| `webview-backend` | | the class, a `stack-ui:ui-backend` |
| `(make-webview-backend &key (mode :helper) (port 0) (open t) debug runtime-directory)` | any | a backend for one run. MODE is `:browser`, `:helper` or `:in-process`; another value is a `type-error`, as is a PORT outside 0–65535. The address is always `127.0.0.1`. OPEN: `t` shows the run (the system browser in `:browser`; the window modes always open their window), `nil` opens nothing, a function is called once with the open URL in place of the system browser. DEBUG turns on the engine's developer tools in the window modes. RUNTIME-DIRECTORY is passed to the binding (a fixed WebView2 runtime) |
| `(webview-backend-mode backend)` | any | the mode; after a `use-browser` or `use-value` restart, the mode the run got |
| `(webview-backend-port backend)` | any | the bound port while the run is started, else NIL |
| `(webview-backend-url backend)` | any | `http://127.0.0.1:<port>/ui/` while started, else NIL |
| `(webview-open-url backend)` | any | the document URL plus the one-time token. A secret: it is not logged and not put in `argv` |
| `(webview-backend-commit backend)` | any | the number of the last commit; 0 before the first paint |
| `(webview-backend-views backend)` | any | how many commit streams are open (pages showing the run) |
| `(webview-modes)` | any | the modes this image can show: `(:browser)`, plus `:helper` and `:in-process` once `ui-backend-webview/window` is loaded |
| `(webview-event-payloads)` | any | the payload table as a fresh list of `(kind field…)` strings; the static script holds the same table |
| `(webview-inject run key-path event &rest payload)` → T | any | reports a platform event the page cannot report (a drop) or that a test wants to fake: hops to the UI thread and calls `ui-dispatch`. KEY-PATH NIL is the application (`:appearance`, `:scale`, `:shortcut`). A key path with no mounted node signals `ui-not-actionable` with reason `:missing`, in the caller |
| `webview-error`, `webview-mode-unavailable`, `webview-error-mode`, `webview-error-reason`, `webview-error-cause`, restart `use-browser` | | see Conditions |

```lisp
(asdf:load-system "ui-backend-webview/window")
(stack-ui:run-ui (make-instance 'counter)
                 :backend (stack-ui-webview:make-webview-backend :mode :helper)
                 :agent-access :act)
```

### Modes

| Mode | Loop | Shown in | `:capture` |
|------|------|----------|------------|
| `:browser` | Lisp-thread loop (`ui-run-step`, `backend-wait`) | the system browser, opened on the open URL through process-protocol | no |
| `:helper` (default) | Lisp-thread loop | cl-stack-webview's helper executable in its own process: title and size from the first window node, the URL in `argv`, the token on stdin; the backend closes its stdin at `backend-stop` | yes: `capture <file>` on the helper's stdin |
| `:in-process` | the webview's loop (`webview-run`) on the thread that called `run-ui`; `backend-wake` and `backend-call` are `webview-dispatch`; `backend-requires-main-thread-p` is true on macOS | a webview window in the image | yes: `webview-capture` |

The server lives from `backend-start` to `backend-stop` (idempotent). `run-ui` calls both; the owner of a hand-driven run (`make-ui-run`) calls `backend-stop` itself. In every mode all input reaches the run through `ui-dispatch` on the UI thread, queued from the server's threads with `ui-run-enqueue-call`.

### Conditions and restarts

| Condition | Readers | Signalled by | Restarts |
|-----------|---------|--------------|----------|
| `webview-error` (a `stack-ui:ui-error`) | | base class | |
| `webview-mode-unavailable` | `webview-error-mode`, `webview-error-reason` (`:not-loaded`: the window system is not loaded; `:library-missing`; `:runtime-missing`: the platform's web engine, WebView2 on Windows; `:helper-failed`), `webview-error-cause` (the binding's condition, or NIL) | `backend-start`, before the server starts and before any window opens | `use-browser` (the run goes on in `:browser`), `use-value` mode (asks again when that mode is unavailable too) |

Unhandled, the condition leaves `run-ui` with no server and no window left behind. A missing runtime is found before a window opens: the helper's exit status 3 and the binding's `webview-runtime-missing` both become reason `:runtime-missing`. Other failures keep ui-protocol's conditions: `ui-not-actionable` (`:unsupported` from `ui-capture` in `:browser`), `ui-backend-error` with `continue` around ops.

### The server

rpc-backend-htmx's canvas transport on `127.0.0.1`, port 0 unless one is given, with its token gate (a policy-protocol policy) and its default CSP. Checked by `transport-*` tests:

- **Gate.** Nothing is served without the cookie: document, script, event route and stream answer 403. The open URL answers 303 once, sets the cookie and redirects to the document URL; a second use is 403. The token is not in the document. A reload, and a second page, use the cookie.
- **CSP.** `default-src 'self'; script-src 'self'; …; frame-ancestors 'none'`, no `unsafe-inline`, no `unsafe-eval`. The document has no inline script, no `style` attribute and no event-handler attribute (`canvas:csp-violations` is empty for every gallery program).
- **Scripts.** Three same-origin files: htmx, its SSE extension, and `ui-webview.js`, the one static script, served by the canvas asset route. It holds the payload table on one line, `const UI_EVENT_PAYLOADS = {…};` (JSON), equal to `(webview-event-payloads)`. It contains no `eval(`, no `new Function` and no `innerHTML`: htmx does the swaps.

### The document

`GET <webview-backend-url>` is one canvas page: the first commit, never ops (rule 1).

| Element | Contract |
|---------|----------|
| `#ui-0` | the application. `data-ui-commit` is the commit the document shows (the script keeps it current as frames arrive); `data-ui-event` is the path of the event route |
| an element with `sse-connect` | the commit stream's path, carrying `commit=<n>`; htmx's SSE extension connects it; no swap of its own |
| `#ui-<handle>` | one per mounted node, hidden nodes included. `data-ui-role` is the agent tree's role in lower case. `data-ui-events` lists the event kinds the node reports now: one per handler it has, none while it is disabled. Controls are canvas's semantic HTML (`<button>`, `<label><input>`, `<select>`, `<form>`, `<details>`, `<table>`) |

Accessibility: `:a11y :label` → `aria-label`, `:description` → `aria-description`, `:live` → `aria-live`, each on the node's control (its `input`, `select` or `textarea` when it has one, else its element); `:hidden` → `aria-hidden="true"` (the node stays in the page); `:merge` → the merged name of the agent tree as `aria-label`, and `aria-hidden="true"` on each child; `:secret` → `type="password"`. Every named node of the agent tree carries its name as that `aria-label` or in its text. A `drawing-view` is an empty `role="img"` placeholder until U4.

### Frames

One SSE event per commit (rule 3), on every open stream:

| Field | Value |
|-------|-------|
| event | `commit` |
| id | the commit number: consecutive, the document being 1 |
| data | one element per top-most changed node, in tree order, each `id="ui-<handle>"` with `hx-swap-oob="outerHTML"` and its whole subtree. No element in a frame is inside another swap |

- A new subtree comes as one swap of the node it was inserted into (rule 2); a removal is one swap of the node it was removed from.
- A commit that changes nothing in the page has no number and no frame.
- **Reconnect.** A stream opened with a `Last-Event-ID` (or, without one, a `commit` parameter) that is not the current commit gets one full frame first: the single element `#ui-0`. An up-to-date stream gets nothing. No frame history is kept.
- `backend-focus` is an event `focus` whose data is the element id; it is not a commit. The script focuses the node's control.
- Applying the frames one by one gives the document a reload would give (the tests compare the two after every step).

### Events

The script posts to the event route, urlencoded, with the header `HX-Request: true`: `handle`, `event`, `commit` (the page's commit) and exactly the fields of the kind:

| Kind | Fields | `ui-dispatch` gets |
|------|--------|--------------------|
| `click`, `cancel`, `close` | | `:click`, `:cancel`, `:close` |
| `change` | `value` | `:change` with the string; a checkbox: `true` / `false` → T / NIL |
| `submit` | `value` | an input: the string. A form: `value` is a JSON object of field name and value (an unchecked checkbox is left out), dispatched as the plist of the form's own fields in tree order |
| `toggle`, `focus` | `value` (`true` / `false`) | `:toggle` / `:focus` with T / NIL |
| `select`, `button` | `index` | the tab's key / the button's label at that position of the node's `:tabs` / `:buttons` |
| `sort` | `value` | `:sort` with the string |
| `page` | `value` | `:page` with the integer |
| `activate` | `index` | `:activate` with the integer row key |
| `choose` | `value` (a JSON array of strings) | `:choose` with the list |
| `pick` (0.6.0) | `value` (a JSON array of row handles, of indices in a table), `mode` (`one`, `toggle` or `extend`) | `:select` with the keys the backend computes from the node's selection; an option of a combobox: `:change` with its key |
| `search` (0.6.0) | `value` | a combobox's `:search` with the string |
| `range` (0.6.0) | `start`, `count` (at most 1000) | `:range` with two integers |
| `open` (0.6.0) | `value` (the handle of the node with `:context-menu`) | the menu's `:open` with that node's key path |
| `drop` (0.6.0) | `value` (the handle of the node dragged), `position` (`on`, `before`, `after`), `child` (a handle, or 0) | `:drop` with the source's `:drag`, the position and the child's key |
| `resize` | `width`, `height` | `:resize` with two integers; the script reports it for nodes that list it |
| `app-appearance`, `app-scale`, `shortcut` | `value` | handle 0: `:appearance` (`:dark` / `:light`), `:scale` (a number), `:shortcut` (`Ctrl+s`) |

- The answer is 204. A request the script never sends is a 400: an unknown kind, a missing or extra field, a handle or commit that is not a number, a node kind on handle 0 or an application kind on a node. A `GET` is a 405.
- An event for a handle that is not mounted, or of a kind its node does not list now, is dropped: 204, no message, no commit.
- **Echo.** A user's change is not swapped back into the control the user is in; the backend keeps the value for later renders of an enclosing swap. `backend-perform` (an agent's `:change`, `:toggle`, `:select`) puts the value into the page first, as a commit of its own, then calls the next method.
- **Secrets.** A secret's value goes from the page to the program and never back: it is in no document, no frame and no log, also when an agent set it.
- **What a page names is checked** (0.6.0): the rows of a `pick`, the node of an `open` and both nodes of a `drop` must be mounted, enabled and where the event says; a read-only node takes no `pick`; the selection mode decides how many rows. Anything else is dropped as above. A `pick` that the event rules refuse is taken back in the page.
- **`:drop` of files** has no page form (a page gets no file paths): `webview-inject`. A drop of a node on a node has one since 0.6.0. Since 0.7.0 the program's rules about `(:drop ID SOURCE POSITION)` judge it, with the dragged node as the source; a source that is gone, or that no page was sent, is refused.

### Backend generic functions

| GF | Contract |
|----|----------|
| `backend-supports-p` | true for every class the gallery uses; tray, alert, file chooser, dialog and menus are rendered in the page |
| `backend-capabilities` | `:raw-html t`; `:capture t` in the window modes only |
| `backend-schedule`, `backend-cancel-scheduled` | the backend's own real-time timers: no event-protocol loop has to be bound |
| `backend-wait` | lets real time pass and fires due timers, so `ui-wait-for` on the UI thread of a hand-driven run sees a timer's commit |
| `backend-wake`, `backend-call` | queued work runs at once from any thread (20 `ui-call :wait t` in under 2 s) |
| `backend-perform` | see Echo |
| `backend-capture` | window modes: a PNG of the whole window (whatever the handle) decoded into an image-protocol image |

### Tests

| File | Checks |
|------|--------|
| `transport.lisp` | arguments and readers before start; loopback address and bound port; token gate; CSP header and CSP-clean documents; the payload table and the static script; the event route's 400 / 405 / dropped cases; stop; an `:open` function |
| `document.lisp` | bulk first paint for every gallery program; one element per node; roles and names; `data-ui-events`; every `:a11y` field; the unlabelled gallery; secrets |
| `frames.lisp` | one frame per commit with consecutive numbers; a subtree in one swap; a keyed list; reconnect with a full frame; two pages and `webview-backend-views` |
| `gallery.lisp` | every gallery script played through HTTP as a page would (39 steps), compared with the headless tree and with a reload after each step; a form's JSON submit |
| `agent.lisp` | every `gallery-agent-script` against headless, refused steps skipped with `skip-action` (39 steps, 1 refused); `backend-perform`; focus; `backend-wait`; any-thread calls; `webview-inject`; no capture in `:browser` |
| `conditions.lisp` | the condition classes (given); `webview-mode-unavailable` unhandled, with `use-browser`, with `use-value` |
| `browser.lisp` | opt-in, `UI_BACKEND_WEBVIEW_BROWSER_TESTS`: the page in headless Chrome or Edge through browser-protocol. The only suite that runs htmx and the static script: a click, typing without a swap, an agent's change and focus, a form submit, a shortcut, timer frames, every gallery program, no CSP violation |
| `window.lisp` | opt-in, `CL_STACK_WEBVIEW_WINDOW_TESTS`: `:helper` and `:in-process` (not on macOS) windows driven by the agent script, `ui-capture`, the missing-runtime path on Windows. Every window is closed by the run fixture, also on failure |

The default suites use a page-like client written on the stack's HTTP client and HTML parser: it passes the gate, keeps the cookie, reads the stream, applies each frame's swaps to its copy of the document and posts what the script posts. They need no browser and no native library.

## U1 contract decisions

Decided by the U1 contract where the brief left it open, and where it departs from the brief; for the owner's review.

| # | Decision | Instead of / why |
|---|----------|------------------|
| 1 | Two systems: the core with no native library, `ui-backend-webview/window` for the two window modes; the test system depends on the core only | The HTTP part must load where no web engine is installed; cl-stack-webview signals at load when its library is missing |
| 2 | The `/window` defsystem is added by the implementation once cl-stack-webview 0.12.0.1 is published, not by the contract commit | `cl-repo sync` resolves every system of the `.asd`; an unpublished dependency fails the whole sync (checked) |
| 3 | The default tests use a page-like client; headless Chrome or Edge is an opt-in suite | The brief's probe list said browser-protocol against headless Chrome. The verdict must run on machines with no browser; the opt-in suite is still the only check of htmx and the script |
| 4 | The address is always `127.0.0.1`; there is no `:host` | Rule: loopback only |
| 5 | `:open` is `t`, `nil` or a function of the open URL | Tests and demos need to take the URL without a browser opening |
| 6 | The token is good once; the cookie carries a reload and a second page. Since ui-backend-webview 0.3.0, with `:open t` it is also good for 120 seconds only, and a second use without the cookie ends the session, because the process list shows the URL | rpc-backend-htmx's gate as it is |
| 7 | The server binds with `serve :port 0` and reads `server-port`; no free-port probe | Needs the http-server-backend-hunchentoot fix (its `server-port` stays 0 today); a probe is a race and a workaround |
| 8 | One element per node, `id="ui-<handle>"`; handle 0 (`#ui-0`) is the application | Frames, events and agents address a node the same way |
| 9 | A frame swaps each top-most changed node whole; insert and remove swap the parent; no `delete` swaps and no nested swaps | Rule 2's "one fragment and one swap"; one code path (render a subtree) for first paint, frames and reconnect |
| 10 | Commits are numbered by the backend from 1 (the document); a commit with no page change has no number | ui-protocol does not number commits yet (UA decision 18) |
| 11 | Reconnect is one full frame; no history | Replay belongs to UD (offline and outbox) |
| 12 | The event POST carries `commit`; U1 checks that it is a number and does not act on it | UD and UW need it on the wire from the start |
| 13 | An event for an unmounted handle or an unlisted kind is dropped with a 204 | A stale page is not an error and must not stop the run |
| 14 | `select` and `button` carry a position, `submit` of a form and `choose` carry JSON | Tab keys and labels are Lisp values; a form's submit is one event with all its fields |
| 15 | `:drop` of files is injection only (a node dropped on a node is a page event since 0.6.0) | A page gets no file paths; real drops arrive with the window modes' native side later |
| 16 | A user's change is not swapped back; an agent's change is a commit of its own | A swap would replace the input being typed into; ui-protocol's echo emits no op, so `backend-perform` must show the value |
| 17 | A secret is never sent to the page, also when an agent set it | O26 may add a masked echo later |
| 18 | `:hidden` nodes stay in the page with `aria-hidden`; `:merge` hides the children from assistive technology only | UA decision 6 is about the agent tree; a sighted user still sees the node |
| 19 | `drawing-view` mounts as an empty `role="img"` placeholder | Drawing is U4; the unlabelled gallery must run |
| 20 | Tray, alert, file chooser, dialog and menus are rendered in the page; no `:tray`, `:native-alert` or `:multiple-windows` capability | Native ones need the binding to grow; several windows are UV |
| 21 | The backend has its own real-time timers | The default `backend-schedule` needs an event-protocol loop bound, which a plain `run-ui` does not have |
| 22 | `backend-wait` is tested on a hand-driven run | `ui-wait-for` refuses to wait inside the run's own batch, so under `run-ui` nothing on the UI thread can call it |
| 23 | `webview-inject` is the injection entry; a missing key path is `ui-not-actionable` `:missing` in the caller | The gallery agent scripts fake resize, focus, drop and application events with `:fire` steps |
| 24 | `webview-backend-views` | A test has no other way to know that a window loaded the page; UV builds on it |
| 25 | `webview-mode-unavailable` is signalled before the server starts; `use-value` asks again | Nothing to clean up when it is not handled |
| 26 | `:browser` advertises no `:capture`; the window modes capture the whole window whatever the handle | There is no engine to ask in a foreign browser; per-node capture needs geometry (UA decision 20) |
| 27 | `backend-focus` is an SSE event `focus` with the element id | Focus is not page state and must not be a swap |
| 28 | The `:in-process` window test is skipped on macOS | It needs the initial thread, which the test runner does not give (the binding's follow-up) |

## IUP binding and backend rules (U2)

**Status (2026-12-24):** published as `cl-stack-iup` 4.0.0.2 and `ui-backend-iup` 0.1.0. The backend's 54 tests pass on Windows (Win32), Linux (GTK 3, under Xvfb) and macOS (Cocoa); the gallery probes agree with headless for 7 of 7 programs. The two subsections are the sealed contracts; their decision tables are for review. Demo: cl-stack-demos [`harness/ui-iup`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-iup). The natives are built from the pinned source (gen2brain/iup-go `iup/v0.40.0`) with three patches in `cl-stack-iup/patches/`: `0001-gtk-set-log-writer-once` (the GTK driver set GLib's log writer on every `IupOpen`, and GLib aborts the second time), `0002-cocoa-table-autosize-ticket` (a table's queued auto-size block wrote through a destroyed table: a memory fault, after which the main dispatch queue and so `IupPostMessage` went silent) and `0003-cocoa-setfocus-keeps-hidden-window-hidden` (`IupSetFocus` showed a dialog that was mapped and never shown; 4.0.0.1 was the release without the Cocoa patches). On GTK the tray has no `MENU` (IUP's XEmbed tray): the backend keeps the menu and pops it up on button 3. Open: the manual accessibility check (open question 1) is not done; follow-ups in [ui-backend-iup#1](https://github.com/egao1980/ui-backend-iup/issues/1).

### cl-stack-iup contract

`egao1980/cl-stack-iup` 4.0.0.5 (IUP version + package revision, as `cl-stack-zstd`): IUP 4 natives built from source, and a CFFI binding generated from the IUP headers. It serves `ui-backend-iup`. It does not depend on ui-protocol.

**Source and licence.** IUP is MIT (`iup/external/COPYRIGHT`: "Copyright (C) 1994-2025 Tecgraf/PUC-Rio. Copyright (C) 2022-2026 gen2brain."). The C sources are `iup/external/` of [gen2brain/iup-go](https://github.com/gen2brain/iup-go) at tag `iup/v0.40.0`, commit `a03fb31e19da965695760da8c3fdab20c9bab319` (`VERSION` 4.0.0). The build scripts fetch that commit with git and build it with CMake. The prebuilt binaries in `iup/libs/` are never fetched, used or run.

**What is built.** The core `iup` library only (`IUP_BUILD_CTRL`, `GL`, `WEB`, `PLOT`, `MEDIA` off), shared, Release. It holds every control of the [canvas table](#canvas-components); `table` maps to `IupList` or the core `IupTable`, so `IupMatrixEx` and the CD library are not needed.

| Overlay (`lib/<pair>/`, installed as `native/`) | Driver (`IUP_BACKEND`) | File | Needs on the machine |
|---|---|---|---|
| `windows-amd64` | `win32` | `iup.dll` (static CRT: system DLLs only) | nothing |
| `darwin-arm64` | `cocoa` | `libiup.4.dylib` | system frameworks |
| `linux-amd64`, `linux-arm64` | `gtk3` | `libiup.so.4` | GTK 3 (`libgtk-3-0`), a display |

**Loading.** `(asdf:load-system "cl-stack-iup")` finds and loads the library, by absolute path, through an asdf-native `(:native-library "iup" …)` component (versions `("4")`, env `CL_STACK_IUP_NATIVE`), from which the publish builds the overlays. Order: `$CL_STACK_IUP_NATIVE`, `native/`, `lib/<pair>/`. Never `PATH`, `LD_LIBRARY_PATH` or the system library. A missing library ends the load with `iup-library-not-found` (below). After the load it checks `IupVersion` against the header's `IUP_VERSION`. Consumers call no `load-*` or `ensure-*`.

**Two packages.**

- `cl-stack-iup.ffi` is generated and never edited by hand. One function per fixed-arity `IUP_API` prototype of `iup.h` (225 of 247), one constant per integer macro and anonymous enum member (`+iup-close+`, `+iupaf-readonly+`), `(iup-bindings)` → an alist of C name → symbol in header order, and `(iup-header-version)` → `"4.0.0"`. Since 4.0.0.4 also `iupdraw.h` (65 functions) and the key codes of `iupkey.h`: `K_a` is `+k-a+` and `K_A` is `+k-upper-a+`, `K_cR` is `+k-ctrl-r+` and `K_CR` is `+k-cr+`. The rule is in the README.
- `cl-stack-iup` is written by hand:

| Name | Does |
|------|------|
| `(iup-platform)` → string | the overlay pair of this image, such as `"windows-amd64"` |
| `(iup-library-path)` → pathname or NIL | the library file that was loaded |
| `(load-iup-library &key directory)` → pathname | loads the library and returns its path. With no `directory` it searches the three places above; with one, only there. The ASDF load runs the same search |
| `(check-iup-version &optional expected)` → string | the library's `IupVersion` when it equals `expected` (default: the header's) |
| `(open-iup)` → boolean | `IupOpen`, then `UTF8MODE` and `UTF8MODE_FILE` = `YES`. T when it opened IUP, NIL when IUP was open |
| `(close-iup)` → boolean | `IupClose`. T when it closed IUP, NIL when IUP was not open |
| `(call-with-iup-float-traps thunk)`, `(with-iup-float-traps &body)` | run with `:invalid :divide-by-zero :overflow :inexact` masked (float-features) |
| `(call-with-handle-array handles function)`, `(with-handle-array (var handles) &body)` | a NULL-terminated `Ihandle*` array for the array constructors, freed on exit |
| `(iup-attribute-pointer handle name)` → pointer | `IupGetAttribute` for attributes that hold a pointer (`WID`), not a string |

**Generated names and types.**

- Name: `-` goes before an upper-case letter that follows a lower-case letter or a digit, and before the last letter of an upper-case run that a lower-case letter follows; then the name is folded to one case. `IupSetStrAttribute` → `iup-set-str-attribute`, `IupSetRGBId2` → `iup-set-rgb-id2`, `IupConvertXYToPos` → `iup-convert-xy-to-pos`, `IupVboxv` → `iup-vboxv`. `IUP_CLOSE` → `+iup-close+`.
- Types: `const char*` parameter → `:string` (NULL is `(cffi:null-pointer)`; CFFI 0.24.1 refuses NIL there); `char*` result → `:string` (NULL is NIL; IUP owns the memory); every other pointer, `Icallback` and `Iparamcb` → `:pointer`; `int`, `float`, `double`, `unsigned char`, `void` as themselves.
- Stored pointers. IUP keeps the `value` pointer of `IupSetAttribute`, `IupSetAttributeId`, `IupSetAttributeId2` and `IupSetGlobal`, and `str` of `IupSetLanguageString`: these are `:pointer`. Strings go through the copying `IupSetStrAttribute` family.
- A callback is a `cffi:defcallback` passed to `iup-set-callback`. The binding keeps no registry: dispatch by handle is the backend's.

**The generator.** System `cl-stack-iup/generator`, package `cl-stack-iup.generator`; `cl-stack-iup` does not load it.

- Input: `vendor/iup/include/iup.h`, the pinned header, committed unmodified with `COPYRIGHT` and `ORIGIN`. Output: `src/bindings.lisp`, committed.
- `(generate-bindings &key stream include-directory)` writes the file's text. `(write-bindings-file)` replaces `src/bindings.lisp`. `(bindings-file)` and `(include-directory)` name the two paths.
- A prototype with `...` is skipped, by that rule and not by a list: 22 in `iup.h`, the printf-style setters (`IupSetStrf`, `IupSetfAttribute`) among them. Their array forms are fixed-arity and bound (`IupVboxv`, `IupHboxv`, `IupGridBoxv`, `IupCreatev`, `IupGetParamv`).
- Each binding names its C function as a string literal. No file under `src/` names a variadic one.
- Re-run after a pin change: replace the vendored headers, call `(write-bindings-file)`, commit both. A test fails when the committed file is not the generator's output.

**Conditions.** CLHS 9; `iup-error` is the root.

| Condition | Slots (readers `<condition>-<slot>`) | Restarts |
|-----------|--------------------------------------|----------|
| `iup-error` (`error`) | — | — |
| `iup-library-not-found` (`iup-error`) | platform (`"linux-arm64"`), overlay (`"lib/linux-arm64/"`), tried (pathnames) | `use-value` (a library file to load), `retry` (search again), `continue` (go on without the library; returns NIL) |
| `iup-version-mismatch` (`iup-error`) | expected, actual | `continue` (use the loaded library; returns its version) |
| `iup-open-error` (`iup-error`) | — | — (`IupOpen` failed: no display) |

`iup-library-not-found` is signalled at ASDF load and by `load-iup-library`. Its report names the system, the platform and the overlay, and lists the files tried. `retry` is `cl-stack-iup:retry`.

**Threading.**

- IUP belongs to one thread: the one that calls `open-iup`. On macOS that is the initial thread. Every other call comes from it, callbacks run on it, and `close-iup` ends it. A later `open-iup` may pick another thread (checked on Win32).
- `iup-post-message` is the one call for other threads. `POSTMESSAGE_CB` then runs on the UI thread inside `iup-main-loop`; a callback that returns `+iup-close+` ends the loop. `backend-wake` and `backend-call` stand on this.
- The caller masks float traps: around `iup-main-loop`, each op and each callback body. `open-iup` and `close-iup` mask their own. Win32 ran unmasked in the contract's probe; WebKit did not in spike 5.1.
- Dialogs in tests are mapped (`iup-map`), never shown: native state reads back and no window takes the focus.

**Tests** (`cl-stack-iup/tests`, Rove): the library came from the overlay at ASDF load; version 4.0.0; the missing-library condition and its three restarts against an empty directory; no variadic prototype bound, checked against the header; every fixed prototype bound and resolving in the library; the committed bindings equal the generator's output; a mapped dialog with label, text and button read back through `iup-get-attribute`; a callback called with its handle; a wake from a second thread. GUI tests need a display: Linux CI runs them under Xvfb, and with no display they fail on `iup-open-error`. They are never skipped.

**Decisions this contract made where the brief left it open.**

| Topic | Decision |
|-------|----------|
| Libraries | core `iup` only; no `iupctrl`, so no CD; `table` uses `IupList` or `IupTable` |
| Drivers (open question 9) | Win32, Cocoa, GTK3 for 0.1; WinUI and GTK4 are later named overlays |
| Platforms | four overlays: `linux-amd64`, `linux-arm64`, `darwin-arm64`, `windows-amd64`. No `darwin-amd64` |
| Windows CRT | static (`CMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded`): the overlay needs no VC++ runtime |
| Linux GTK | not bundled: the system's GTK 3 is a documented requirement |
| Version | `4.0.0.3`: IUP version plus package revision (`.1` was the first release, `.2` adds the Cocoa patches, `.3` one for tabs that move) |
| Packages | generated `cl-stack-iup.ffi`, hand-written `cl-stack-iup`; no re-export |
| Generator input | `iup.h` only. `iupkey.h` (key codes), `iupdraw.h`, `iup_config.h`, `iupcbs.h` and string or character macros are not bound in 0.1 |
| Headers | vendored in the repo, so the generator runs with no network and no build |
| Missing library | an error (`iup-library-not-found`), not asdf-native's optional warning |
| Float traps | the binding has its own macro, since it cannot depend on ui-protocol; raw calls are not wrapped |
| Callbacks | plain `cffi:defcallback`; no registry in the binding |
| macOS main thread | not checked by the binding in 0.1: `ui-backend-iup` owns `backend-requires-main-thread-p` |
| No display | GUI tests fail; no skip switch |

### ui-backend-iup contract

`egao1980/ui-backend-iup` 0.1.0: a `ui-backend` for ui-protocol 0.3.0 that shows a program in native widgets through `cl-stack-iup` 4.0.0.2. Package `ui-backend-iup`. It depends on `ui-protocol`, `cl-stack-iup`, `cffi` and `bordeaux-threads` only. Decision 24 changes nothing here: the vocabulary is that of 0.3.0, and the slices that add nodes or props (UN and later) own their IUP mapping.

**API.**

| Name | Does |
|------|------|
| `iup-backend` | the backend class (a `ui-backend`), with the initargs `:show` and `:native-dialogs`. One started `iup-backend` per process, as IUP itself. Making one does not open IUP |
| `(make-iup-backend &key (show t) (native-dialogs show))` | `show`: T windows are shown; `:inactive` shown without activation (`SHOWNOACTIVATE`, `SHOWNOFOCUS`); NIL mapped (`IupMap`) and never shown. `native-dialogs`: true lets a mounted `file-chooser` open the OS dialog |
| `(iup-backend-show backend)`, `(iup-backend-native-dialogs-p backend)` | the two options |
| `(iup-native-handle run key-path &key (part :control))` → pointer or NIL | the `Ihandle*` of the node mounted at `key-path`. UI thread only (`ui-wrong-thread`, operation `iup-native-handle`). NIL: no node there, or the node has no such part |
| `(iup-control-class backend node)` → string or NIL | generic. The IUP class of `node`'s `:control` (the table below); NIL for a node the backend does not show. Specialise it on a subclass to map a class to another IUP class |
| `(iup-choose-files backend handle)` → list of strings | generic. Called for a mounted `file-chooser` when `native-dialogs` is true: `handle` is its `filedlg`. The default method runs `IupPopup` and returns the chosen paths, NIL when cancelled. A subclass may answer some other way |
| `iup-call-error` (`error`), reader `iup-call-error-function` | an IUP call failed; the reader gives the C name (`"IupCreate"`) |
| `iup-unmaskable-secret` (`error`), reader `iup-unmaskable-secret-class` | 0.1.3, below a secret container too since 0.2.0: a secret node of a class IUP can only show in clear; the reader gives the node class |

Parts of a node: `:outer` (the element that sits in the parent), `:control` (the element that carries its value, title and callbacks), `:container` (the element whose IUP children are the `:outer` elements of the node's in-flow children, in order) and `:label` (the caption of a labelled input; the text of an alert). Where the mapping names no other element, `:outer` is the control, and `:container` is the control for `stack`, `grid`, `form`, `menu-bar` and a tray's `menu`. A part a node does not have is NIL: `:container` of a leaf, `:label` of an unlabelled node. In-flow children are all children but `menu-bar`, `dialog`, `alert` and `file-chooser`, which become elements of their own; a tray's menu is its `MENU`, not a child.

**Mapping.** Complete for the 0.3.0 vocabulary. `backend-supports-p` is true for each class named here and for the `canvas-protocol` class of the same name, and false for everything else.

| Node | `:control` (IUP class) | Props → attributes |
|------|------------------------|--------------------|
| `window` | `dialog`; `:viewport` a `scrollbox` (0.4.0), `:container` a `vbox` in it | title → `TITLE`; width, height → `RASTERSIZE`; min-width, min-height → `MINSIZE`; resizable → `RESIZE` |
| `stack` | `vbox`, or `hbox` for `:horizontal` | gap → `GAP` |
| `grid` | `gridbox` | columns → `NUMDIV` |
| `card`, `fieldset` | `frame`; `:container` a `vbox` | title or legend → `TITLE`; a card's footer is a `label` after the container |
| `details` | `expander`; `:container` a `vbox` | summary → `TITLE`; open → `STATE` `OPEN` / `CLOSE` |
| `tabs` | `tabs` with one `vbox` pane per tab; `:container` is the active pane | tabs → `COUNT`, `TABTITLE<n>` (from 0); active → `VALUEPOS` |
| `form` | `vbox` | — |
| `text`, `badge` | `label` | string or text → `TITLE` |
| `code-block` | `text` (`MULTILINE`, `READONLY`) | text → `VALUE` |
| `kv-list` | `gridbox` (`NUMDIV` 2) of `label`s | pairs → the labels' `TITLE`, key then value |
| `table` | `table` | columns → `NUMCOL`, `TITLE<col>` (from 1); rows → `NUMLIN` and the cells (`IupGetAttributeId2` with name `""`, line and column from 1); sort → `SORTSIGN<col>` |
| `button`, `submit-button` | `button` | label → `TITLE` |
| `text-input` | `text` | value → `VALUE` (`""` for NIL); placeholder → `CUEBANNER` |
| `textarea` | `text` (`MULTILINE`) | value → `VALUE` |
| `number-input` | `text` | value → `VALUE` as `princ` prints it (`""` for NIL) |
| `date-input` | `datepick` | value `"2026-12-24"` → `VALUE` `2026/12/24` (Win32 reads `2027/1/2` back for January 2: no zero padding; `:change` sends the padded ISO date) |
| `checkbox` | `toggle` | label → `TITLE`; checked → `VALUE` `ON` / `OFF` |
| `select-input` | `list` (`DROPDOWN`) | options → `COUNT` and the items `1`…; value → `VALUE`, the item's number (`0`: none) |
| `menu-bar` | `menu`, the window's `MENU` | — |
| `menu` | under a bar or a menu: `submenu`, `:container` its `menu`. Under a `tray`: `menu`, the tray's `MENU` | label → the submenu's `TITLE` |
| `menu-item` | `menuitem` | label → `TITLE` (label, a tab, then the shortcut when there is one); checked → `VALUE` `ON` |
| `menu-separator` | `menuseparator` | — |
| `dialog` | `dialog` with `PARENTDIALOG` the window; `:container` a `vbox` | title → `TITLE` |
| `alert` | `dialog` with `PARENTDIALOG`; `:label` a `label`; `:container` an `hbox` with one `button` per button | title → `TITLE`; text → the label's `TITLE`; buttons → the buttons' `TITLE` |
| `file-chooser` | `filedlg` | mode → `DIALOGTYPE` `OPEN` / `SAVE` / `DIR`; title → `TITLE`; multiple → `MULTIPLEFILES`; directory → `DIRECTORY`; filters `(("Lisp" "*.lisp" "*.asd"))` → `EXTFILTER` `Lisp\|*.lisp;*.asd\|` |
| `tray` | `tray` | tooltip → `TIP` and `TITLE` (`TIP` cannot be read back: the tests read `TITLE`); icon → `IMAGE` when it names a loaded image |
| `chart`, `drawing-view`, raw HTML, any other class | none | `ui-unsupported-node` with `use-placeholder` and `skip-node` (the protocol's) |

- Every node: enabled → `ACTIVE` `YES` / `NO` on the control; visible NIL → `VISIBLE` `NO` and `FLOATING` `IGNORE`, so a hidden node takes no room.
- A labelled input (`label` prop) is a `vbox` (`:outer`) of a `label` (`:label`) and the control. With no label, `:outer` is the control.
- Sizes (0.4.0). A `textarea` shows its `rows` (`VISIBLELINES`, 3 when the program gives none). A `code-block` shows its lines up to 20 and scrolls inside itself from there; it is as wide as its container. Its font (0.4.1) is the first installed one of SF Mono, Menlo, Consolas and Liberation Mono, else IUP's `Monospace`, in the size of the other text.
- A window, a dialog or an alert opens and grows up to the work area of the monitor it is on (`iup-work-areas`). Its content sits in a `scrollbox`, and a control that gets the focus is scrolled into view. A size the program or the user chose stays.
- `&` in a title is written `&&`.
- A dialog, an alert and a tray follow `show`: with NIL they are mapped and the tray has `VISIBLE` `NO`.
- Not natively enforced in 0.1: `min`, `max`, `step` and `required` of inputs, `error` (no native slot), modality of `dialog` and `alert` (as [agent access](#agent-access-rules-ua) decision 7), table paging (the rows the node holds are the rows shown).

**Callbacks.** One `cffi:defcallback` per C signature, not per node. Each finds its node by the `Ihandle*` in the backend's handle table and calls `ui-dispatch`; an element the table does not hold is ignored. Each body runs with float traps masked.

| Element | Callback (signature) | Event |
|---------|----------------------|-------|
| `button`, `menuitem` | `ACTION` (`ih`) | `:click` |
| `button` of a `submit-button` | `ACTION` (`ih`) | `:click`, then `:submit` on the nearest `form` above it with the field plist read from the controls in tree order: name as an upper-case keyword → `VALUE` (`""` when empty), a list's option value, a date in ISO form, a checkbox's `value` prop and only when it is on. The plist equals the one `ui-act` `:submit` builds |
| `text` | `VALUECHANGED_CB` (`ih`) | `:change` with `VALUE` |
| `text`, not multiline | `K_ANY` (`ih`, `int`) with 13 | `:submit` with `VALUE` |
| `toggle` | `VALUECHANGED_CB` (`ih`) | `:change` with T or NIL |
| `list` | `VALUECHANGED_CB` (`ih`) | `:change` with the option's value |
| `datepick` | `VALUECHANGED_CB` (`ih`) | `:change` with the ISO date |
| `expander` | `ACTION` (`ih`) | `:toggle` with T or NIL, from `STATE` |
| `tabs` | `TABCHANGEPOS_CB` (`ih`, `int` new, `int` old) | `:select` with the tab's name |
| `table` | `SORT_CB` (`ih`, `int` col), `ENTERITEM_CB` (`ih`, `int` lin, `int` col) | `:sort` with the column's name, or `-name` when the table is sorted by it ascending; `:activate` with the index of the row on that line |
| window or dialog `dialog` | `CLOSE_CB` (`ih`) → `IUP_IGNORE` always | `:close`: the program closes it, or the run quits |
| window `dialog` | `RESIZE_CB` (`ih`, `int`, `int`), `FOCUS_CB` (`ih`, `int`), `DROPFILES_CB` (`ih`, `char*`, `int` num, `int` x, `int` y) | `:resize` w h, `:focus` T or NIL, `:drop` with the file names, strings in the order IUP gave them (one message, when `num` reaches 0) |
| alert `dialog` | `CLOSE_CB` (`ih`) → `IUP_IGNORE` | `:close` |
| alert `button` | `ACTION` (`ih`) | `:button` with the label |
| `tray` | `TRAYCLICK_CB` (`ih`, `int` but, `int` pressed, `int` dclick) | `:click` on a press of button 1 |
| the message element | `POSTMESSAGE_CB` (`ih`, `char*`, `int`, `double`, `void*`) | none: runs the queued calls and one `ui-run-step` |

The handle of an `Ihandle*` is not kept in an IUP attribute: the table is the only link, so a destroyed node's late callback finds nothing.

**Echo.** A set made by the backend (`backend-set`, `backend-perform`) never dispatches: the backend marks the element while it writes, and a callback on a marked element returns at once. A native edit dispatches once; the engine records the echo, so a view that takes the value causes no `backend-set`, and a view that keeps the old value causes one that puts the control back.

**Loop and threads.**

- `backend-start`: `open-iup` on the calling thread, which becomes the UI thread, and one hidden element with `POSTMESSAGE_CB`. An `iup-open-error` is signalled as it is.
- `backend-run-loop`: `iup-main-loop` under masked float traps. `backend-quit`: any thread; the loop returns after the callback that is running. `backend-stop`: destroys what is left and `close-iup`; a second call does nothing.
- `backend-wake` and `backend-call`: any thread, through `iup-post-message` to the message element. The posted message runs the queued calls, then `ui-run-step`. A message that arrives while an op or a commit is on the stack (`IupShow` pumps messages) is deferred and posted again when the outermost op returns; inside `backend-wait` it runs the queued calls and choosers and leaves the step to the driver.
- `backend-wait backend run seconds`: pumps IUP events (`iup-loop-step`) until something is queued for the run or the time passed. A driver with no main loop (the tests) steps a run with `ui-run-step` and `backend-wait`.
- `backend-schedule`: an IUP `timer`; no event-protocol loop is needed. `backend-clock`: real time.
- `backend-ui-thread-p`: true on the thread of `backend-start`. `backend-requires-main-thread-p`: true on macOS only.
- Runs may follow each other on different threads (0.4.2), each opening and closing IUP on its own. `LOCKLOOP` is `YES` while a run lives: the program ends its run, not IUP when the last window goes away, so a program may replace its only window. `backend-start` drops a quit that other code left behind (Windows). While another thread has IUP open, `backend-start` on Windows signals `iup-wrong-thread` (a `ui-error`, restart `cl-stack-iup:retry`) and starts nothing. `backend-adoptable-p` is false: IUP's windows go away with their thread.
- `backend-focus`: `IupSetFocus`. `backend-clipboard-read` / `-write`: the IUP `clipboard` element, `TEXT`.
- `backend-subscribe` and `backend-unsubscribe` accept every subscription and deliver nothing natively in 0.1: app events and `:shortcut` chords reach the program only through `ui-dispatch` on handle 0 (`iupkey.h` is not bound).
- `backend-capabilities` → `(:multiple-windows t :tray t :native-file-dialog <native-dialogs>)`. No `:native-alert`: an alert is an IUP dialog built from the node. No `:raw-html`. No `:capture`: `iup.h` has no call that returns a window's pixels, so `ui-capture` refuses with `:unsupported`.

**Dialogs without re-entry.** `dialog` and `alert` are non-modal IUP dialogs: no nested loop, and they close when the program takes the node out. A `file-chooser` creates and fills its `filedlg` at once. With `native-dialogs` true the backend then posts itself a message; from that message, outside every op and batch, it calls `iup-choose-files` once and dispatches `:choose` with the paths or `:cancel`. The run keeps queueing meanwhile, and a node that left while the dialog was open is destroyed after the call returns. With `native-dialogs` NIL nothing pops: the chooser waits for `ui-act` `:choose` or `:cancel`. On Win32 the OS file dialog cannot be closed from code, so an agent-driven run sets `native-dialogs` NIL.

**`backend-perform`.** Native state first, under the echo mark, then the next method (the protocol's dispatch).

| Action | Native state set first |
|--------|------------------------|
| `:change` | `text` `VALUE`; `toggle` `VALUE`; `list` `VALUE`; `datepick` `VALUE` |
| `:toggle` | `expander` `STATE` |
| `:select` | `tabs` `VALUEPOS` |
| `:focus` | `IupSetFocus` (the protocol's default, through `backend-focus`) |
| `:click`, `:submit`, `:sort`, `:page`, `:activate`, `:close`, `:dismiss`, `:choose`, `:cancel` | none |

**Conditions.** An error inside an op or a service is wrapped by the protocol in `ui-backend-error` (operation, cause) with `continue` and `abort-run`. The backend signals `iup-call-error` for an IUP call that failed (`IupCreate` returned NULL: cause of the `backend-create` error); after `continue` the node is not mounted and its `iup-native-handle` is NIL. The binding's `iup-library-not-found` passes through unwrapped when the system loads.

**Probes** (`ui-backend-iup/tests`). Every gallery program is mounted on IUP (`show` NIL) and on the headless backend, both with `chart` and `drawing-view` refused and `use-placeholder`. Both take `gallery-agent-script`: `:act` through `ui-act`, a window's `:fire` through the callback IUP holds for it (`iup-get-callback`), an app `:fire` through `ui-dispatch` on handle 0, `:advance` in real time on IUP. After each commit the native tree is read through `cl-stack-iup.ffi` and compared with the headless snapshot: the class of each control (`iup-get-class-name`), the attributes of the mapping table for the props the snapshot holds, `ACTIVE`, `FLOATING`, the number and order of in-flow children (`iup-get-child-count`, `iup-get-child`), and `ui-tree-text` of both runs. The test prints programs and steps as N of M. `VISIBLE` `YES` / `NO` is read in one test with `show` `:inactive`: a child of a hidden dialog reads `NO` on Win32 and GTK. Other tests: each callback of the table called through its pointer, echo, each `backend-perform` action against the headless messages, `ui-act` / `ui-tree` / `ui-send` / `ui-wait-for` from a second thread into a run blocked in `iup-main-loop`, the three ways out of the loop, alert and chooser by key path, placeholders, and a failed `IupCreate`. Every test stops its run and closes IUP, and has a watchdog. They need a display, as the binding's.

**Checked with a prototype (2026-12-24, Win32, SBCL 2.6.11, the binding's own `iup.dll`).** A throwaway backend written to this contract passes all 53 cases, twice in one process (more than a hundred `open-iup` / `close-iup` cycles), with the gallery probes at 7 of 7 programs and 46 of 46 commits, and the foreground window unchanged. Programmatic sets of `VALUE`, `STATE` and `VALUEPOS` fire no callback; a posted message is delivered inside `iup-loop-step` as well as inside `iup-main-loop`. The default `show` T path and the OS file dialog were not run.

**Open items.**

- Accessibility: the manual screen-reader check (VoiceOver, NVDA; research §3.3 and open question 6) is **not done**. `a11y` labels reach `TIP` only. Nothing here claims that IUP's controls expose roles and names.
- The OS file dialog is not exercised by a test: it needs a person.
- GTK3 and Cocoa behaviour is checked by CI only; the attribute readbacks above were written against Win32.
- Shortcuts are shown in menu items and not bound natively (`cl-stack-iup` has the key codes since 4.0.0.4).
- Pixel sizes are passed as they are: no HiDPI conversion in 0.1.

**Decisions this contract made where the brief left it open.**

| Topic | Decision |
|-------|----------|
| Windows in tests | `show` NIL: mapped, never shown; one test uses `:inactive` |
| Probe access | `iup-native-handle` by key path and part; the tests read IUP themselves through `cl-stack-iup.ffi` |
| Native events in tests | the registered callback is called through its pointer; no synthetic OS input |
| `table` | the core `IupTable`, not `IupList` (accepted by the coordinator; proved on Win32: `NUMCOL`, `NUMLIN`, `TITLE<col>` and the cells read back, `SORT_CB` and `ENTERITEM_CB` register) |
| `details` | `:container` is the `vbox` inside the `expander`: the expander's own first child is an internal box |
| `tray` tooltip | set as `TIP` and as `TITLE`; `TIP` is write-only in IUP |
| `alert` | an IUP dialog built from the node, not `IupMessageDlg`: no nested loop, same on three drivers |
| `file-chooser` | `filedlg` behind `iup-choose-files`; off by option; never modal to the reconciler |
| `number-input` | plain `text`: `SPIN` cannot show an empty value |
| Labelled input | `vbox` of `label` and control |
| Hidden node | `VISIBLE` `NO` and `FLOATING` `IGNORE` |
| Close | `CLOSE_CB` always returns `IUP_IGNORE`; the program or the run closes the window |
| Timers | IUP `timer`, not event-protocol |
| `:capture` | left out: IUP has no screenshot call |
| Shortcuts, app events | not delivered natively in 0.1 |
| One backend per process | `backend-start` while another `iup-backend` is started signals `ui-error` |
| Mapping extension | `iup-control-class` is generic; the other parts of a node are not public |

### Carets, constraints and the wider vocabulary in IUP

As built in `ui-backend-iup` 0.5.0 to 0.7.1. Everything here is a native IUP control; widgets drawn on a canvas are [ui-backend-iup#13](https://github.com/egao1980/ui-backend-iup/issues/13). The [README](https://github.com/egao1980/ui-backend-iup#mapping) has the whole table.

**Carets (0.5.0, [#18](https://github.com/egao1980/ui-backend-iup/issues/18)).** `:text-selection` for `text-input` and `textarea`, in Lisp characters on all three drivers. When the program changes the text the caret keeps its index. Which end of a selection the caret is at is known on Win32 for the focused field only, and never on Cocoa: there a selection counts as made forwards. One undo takes an agent's insert back in a `text-input` on Windows; the multiline control undoes less, and GTK 3 has no undo.

**Constraints (0.6.0, [#6](https://github.com/egao1980/ui-backend-iup/issues/6)).** Load `ui-backend-iup/layout`; `ui-backend-iup` itself does not depend on ui-layout. A `constrained` node is a `backgroundbox` with a `cbox` in it, its children at whole pixels. The run gets the container's size and the children's natural sizes as view facts, and a resize solves again (on macOS that fails with a memory fault: [ui-backend-iup#27](https://github.com/egao1980/ui-backend-iup/issues/27)). A layout that cannot hold keeps the last rectangles and logs its report once.

**The wider vocabulary (0.7.0, [#5](https://github.com/egao1980/ui-backend-iup/issues/5)).** What the contract left open:

| Question | Reading |
|----------|---------|
| Rows | an `option` or a `tree-item` is a line of its collection's control: `iup-native-handle` is NIL for it, and its focus goes to the collection |
| Rows that are not mounted | one line says how many more there are; choosing it sends `:range` with the next 20 and chooses nothing |
| A refused choice | goes back: `:selection-mode :none`, a disabled row, a rule of the program |
| `switch` | a checkbox on Windows, where IUP's switch always reads off ([cl-stack-iup#14](https://github.com/egao1980/cl-stack-iup/issues/14)) |
| `progress` of unknown length | `MARQUEE`; on Windows it moves only in a process with a manifest for the common controls 6 |
| `image`, `icon` | the IUP image of that name, else the `:alt` or the label as text |
| `link` | `http`, `https` and `mailto` open through the generic `iup-open-url`, then the event; any other address, and every link in a secret container, is only the event |
| `popover` | a dialog without a frame at its anchor, inside the work area; Escape closes it, and losing the focus too with `:dismiss :any` |
| Context menu | the right button, the menu key and Shift+F10, for the nearest node that names one, through the generic `iup-popup-menu`; IUP does not tell of the right button on a link, a slider, a split or the empty room of a box |
| Drops | between nodes of one program, with `*ui-drop-source*` bound; a node with no window of its own, such as a stack, takes none |
| `:busy` | the waiting cursor; it refuses nothing |
| `:error`, `:description` | a label under the field, its part `:note`; in a row, after the label |

Checked on Win32 and, on Linux x86-64, GTK 3. Cocoa was not run.

## File discovery

Decision 15. `file-chooser` stays a protocol node: showing a place, its entries, filters and the pick is UI. Finding files is not. ui-protocol never lists a directory itself.

- **Path source.** The node's `source` slot names where entries come from: a pathlib-protocol root (a local disk, a remote image's disk, any other pathlib backend). Listing, filtering by pattern and metadata are pathlib-protocol calls made by the run, off the UI thread.
- **Result.** `:on-choose` delivers pathlib paths from that source, so a path always says where it lives. This is what covers both local and distributed systems.
- **Native dialogs.** The platform's own file dialog does its own discovery, on the display's machine only. A backend uses it when the source is the display's local file system and it lists `:native-file-dialog` in `backend-capabilities`. For any other source the backend draws the chooser from the entries the run hands it.
- **Change from 0.1.0:** the node gains `source`; its payload becomes pathlib paths ([ui-protocol#12](https://github.com/egao1980/ui-protocol/issues/12)).

## Declared commands

Decisions 17 and 18, from CLIM's `define-command` and command tables. A message stays what it is, a list headed by a name. A command's message is an **invocation**, `(name . plist)`: `(rename-item :item 42 :name "Draft")`. A declaration says what the list means:

```lisp
(define-command rename-item
    ((item item-ref) (name string :min-length 1))   ; schema-protocol slot syntax, in order
  (:documentation "Rename an item")
  (:groups edit) (:shortcut "F2")
  (:enabled-when (policy can-edit)))        ; a policy-protocol policy over the model's facts
```

The syntax, the plist shape and the slice split were settled by the command-protocol 0.1.0 contract (2026-12-24, [cl-stack#1027](https://github.com/egao1980/cl-stack/issues/1027)): the decisions and their reasons are in [command.md, K0 contract decisions](command.md#k0-contract-decisions). They are that lane's reading, for the owner's review. In short: arguments sit in the lambda-list position as schema slots (this brief named them twice); `:groups`, not `:group`; the message is a plist after the name, so a pending invocation needs no marker for a missing argument; the text form is in 0.1.0, as Lisp data read by the safe reader, and shell syntax stays with cli-protocol.

One declaration feeds every place a command shows up:

| Consumer | Gets |
|----------|------|
| `menu-item`, `button`, shortcuts | label, chord and enabled state by naming the command: `(menu-item :command 'rename-item)` |
| Command palette | every enabled command with its documentation |
| Agent access (slice UA) | an action list with argument schemas, in place of per-node guesses |
| Text form | `parse-invocation` and `unparse-invocation` through the argument schemas (`rename-item 42 "Draft"` ↔ `(rename-item :item 42 :name "Draft")`): logs, replay, a palette's input line, agents |
| Missing arguments | a `form-dialog` built from the schemas of the arguments not yet supplied; or picking, rule 6 of [Async and distributed](#async-and-distributed) |

- **Types** are schema-protocol schemas. Subtype questions ("does this object fit that argument?") are schema validation, not a type lattice.
- **Enabling** is one answer per command (`command-availability`: permit, ask or forbid, with the policy's explanation), and every node that names the command follows it. It is asked again only when a fact the command's rule reads changes (`command-dependencies`; the fact-change rule of decision 23), not once per commit. No `cond` chains per widget.
- **Groups** replace CLIM's command tables: a named set, with inheritance, that a program, a window or a view class includes.
- **Not taken from CLIM:** blocking argument reads, closures as testers, nested command loops.

**Home: a first-party `command-protocol`**, with ui-protocol, tui-protocol and the MCP tools as consumers. Nothing in it is about windows, and the workspace's lisp-presentations skill already asks that pointer, keyboard and agent share one definition. It depends on schema-protocol and policy-protocol. New protocol, so it is built with team-solve; its repo is created the day its contract is written. (The user said yes to declared commands; the shared protocol is this brief's reading of that answer.)

## Forms

`ui-protocol/forms`, after U1 (decision 11). CLOG's two-way slot binding, in the Elm shape:

- `(field model slot &key schema)` returns the plist `:value (slot-value model slot) :on-change (:set slot)` for an input node.
- A mixin, `form-model`, whose `ui-update` handles `(:set slot value)`: coerce and validate through schema-protocol, set the slot, keep the error per slot for the view to show.
- `(form-dialog schema &key title value on-submit on-cancel)` returns a `dialog` subtree built from a schema-protocol schema. The validated value is delivered appended to ON-SUBMIT.
- Required, enabled and visible states still come from policy-protocol or logic-protocol ([Rules and enabling logic](#rules-and-enabling-logic)).

## Live-image tooling

Decision 9. This is the tooling-first goal made concrete. CLOG's `with-clog-debugger`, dialog streams, probe and Builder panels are the model.

**`ui-protocol/debugger`:**
- A condition in `ui-update`, `ui-view` or a `task` opens a restart window: the condition report, and one button per restart (`retry-message`, `skip-message`, `retry-view`, `use-previous-view`, and whatever else is active). It uses the restarts in the table above and adds no conditions.
- Interactive restarts read their arguments through a Gray stream bound to `*query-io*`: output collects as the prompt, a read opens an input dialog.
- `(ui-ask alert-spec &key run timeout)` is a blocking call for worker threads: it shows an `alert` through the queue and returns the chosen handler. It signals `ui-wrong-thread` on the UI thread.
- The restart window is an ordinary tree, so the agent tree (slice UA) shows the report and the restarts, and an agent can pick one under the access rules.
- It is opt-in: `(run-ui program :debugger t)`, or `with-ui-debugger`. Without it conditions reach the Lisp debugger as today.

**Tool windows** live in `ui-protocol/gallery`, so every backend probe runs real tools:

| Program | Shows |
|---------|-------|
| `threads` | Threads of the image, refreshed by `every` |
| `inspector` | An object's slots; follows references |
| `probe` | A place watched over time; a typed new value is evaluated only when policy-protocol allows it |
| `systems` | Loaded ASDF systems and their components |
| `restarts` | The restart window above, run standalone against a scripted condition |

Slice **UT** builds the part of this section that is about a running UI: the restart window and an inspector of a run. The bullets and the table above are the proposal; what is built is the contract below, and [UT contract decisions](#ut-contract-decisions) says what it took, changed and left.

### UT contract

**Contract (slice UT, 2026-12-24; written before the code, sealed when the solve starts; built and published as 0.9.0 on 2026-12-25, see [As built](#ut-as-built-090)).** This subsection and the two after it are the UT contract ([cl-stack#1141](https://github.com/egao1980/cl-stack/issues/1141)): `ui-protocol/debugger`, a debugger and inspector of a running UI written as ui-protocol programs, and the gallery tool windows. It lands as **ui-protocol 0.9.0**, on top of 0.8.0 (UN). It is built on the [Agent access](#agent-access) sections (the agent tree, the access policy, the act log), the [UD contract](#ud-contract) (views, links, event results), the [UR contract](#ur-contract) (the fact base, `ui-explain`, `ui-changes-since`, principals), the [UL contract](#ul-contract) (`collection`, `ui-choices`) and the [UV contract](#uv-contract) (mirrors, roots, transports, `:view-access`). The tests are written against 0.7.0 and use nothing of UN.

Everything is an addition. A run nobody inspects, made without the new options, behaves as in 0.8.0.

**Where it lives.** A new ASDF system `ui-protocol/debugger` in the ui-protocol repository: package `stack-ui-debugger`, nickname `ui-protocol/debugger`, directory `debugger/`. It depends on `ui-protocol` and on policy-protocol (and may name `bordeaux-threads`, which `ui-protocol` already depends on, for the wait of a stop), and uses only what they export: it is one more program of the protocol, as `ui-protocol/gallery` is. It names no backend. `ui-protocol` itself does not depend on it.

**How a tool attaches: a second run that reads the first.** An *inspection* is one observer of one run, the *target*. A tool window is an ordinary ui-protocol program whose model is a *snapshot* of the target: plain data, read through the target's public read functions. The tool window runs as its own run, on any backend, so it is listed by `ui-runs` and read and driven by `ui-tree`, `ui-find` and `ui-act` like every other run.

It is **not a view of the target** ([UV](#uv-contract)). A view changes the run it joins: it is in `ui-views` and in the facts `(:view V CLASS)` and `(:link V LINK)`, the program gets a `view-event` message, a `choose` may be decided again, and a pending request waits for it. An inspection adds none of these.

| Function | Does |
|----------|------|
| `(ui-inspect target &key agent on-stop (stops 16))` → inspection | Any thread. TARGET is a run or its name. **Attaching is one read**: the action `"read"` with no resource on the target's `:agent-access` policy, as `ui-tree` asks it, with `*ui-agent*` bound to AGENT (a string; default `*ui-agent*`). Anything but a permit: `ui-not-actionable` with the action `:read` and the reason `:denied`, and nothing is attached. STOPS: how many resolved stops the inspection keeps. ON-STOP: below |
| `(ui-inspection-run inspection)`, `(ui-inspection-live-p inspection)` | the target; true until the inspection is closed |
| `(ui-inspection-close inspection)` | Any thread. The inspection ends: a pending stop is declined, its debugger function declines from then on, its windows are told. A second call does nothing |
| `(ui-inspection-windows inspection)` | the live runs of this inspection's tool windows, in start order |
| `(ui-inspection-snapshot inspection &key (since 0))` → plist | Any thread: the snapshot, below |

**Inspecting does not change what it inspects.** An inspection, a snapshot and a tool window cause in the target: no message to its program, no `ui-update` and no `ui-view` call, no commit, no op, no frame to a view, no fact, no view, no watch. A snapshot is taken by a call on the target's UI thread (`ui-call`): on that thread it runs in place; from another thread it waits for the target's loop. The one way an inspection acts on its target is a restart a person or an agent chooses at a stop.

**The snapshot** is a plist of readable data, in this key order. Every value is what the named public function answers at one moment on the target's UI thread, so the parts agree with each other.

| Key | Value |
|-----|-------|
| `:run`, `:state`, `:commit` | `ui-run-name`, `ui-run-state`, `ui-run-commit` |
| `:since` | the argument |
| `:stopped` | the id of the pending stop, or NIL |
| `:tree` | the first value of `(ui-tree :run target)`: the agent tree, with its redaction |
| `:handles` | an alist `(key-path . handle)` for every node of `:tree`, in tree order (`ui-handle`) |
| `:facts` | `(ui-facts target)` |
| `:changes`, `:complete` | the first and third value of `(ui-changes-since since :run target)` |
| `:views` | for each plist of `(ui-views target)`, that plist and `:principal` (`ui-view-principal`), `:root` (`ui-view-root`), `:transport` (the class name of `ui-view-transport`'s answer, or NIL) |
| `:view-class`, `:mirrors`, `:view-facts` | `ui-run-view-class`, `ui-run-mirrors`, `(ui-view-facts target)` |
| `:choices` | `(ui-choices :run target)` |
| `:results` | an alist `(view-id . explanations)`: for each view, `ui-explain`'s first value for each id of `(ui-view-results target view)` (new, below), in order; views with none are left out |
| `:acts` | `(ui-act-log :run target)` (new, below) |
| `:stops` | `(ui-inspection-stops inspection)` |

- A target that has ended gives `:run`, `:state`, `:commit`, `:since` and `:stops` only.
- While the target is stopped (below) its UI thread waits inside the stop. The snapshot is then the one the stop took, with `:stopped` set, from any thread and without a call into the target.
- The snapshot holds no model and no raw props. The model is not part of agent access, and a raw prop may hold what the agent tree redacts (`:a11y (:secret t)`).

**Stops: the condition and restart surface.** A *stop* is a condition of the target's batch that the inspection holds while someone chooses a restart. The inspection adds no condition of the run and no restart: it offers what `compute-restarts` gives for the condition (`retry-message`, `skip-message`, `retry-view`, `use-previous-view`, `continue`, `abort-run`, `detach-view`, and whatever else is active), and it never handles the condition itself.

| Name | Does |
|------|------|
| `(with-ui-debugger (inspection) &body body)` | BODY with the inspection's handler around it. It is for a batch the caller drives on this thread: `ui-step`, `ui-run-step`, `run-ui` |
| `(ui-inspection-debugger inspection)` → function | a function of `(condition run)` for the run option `:debugger` and for `(setf ui-run-debugger)` (new, below): the same handler for a run whose loop the caller does not drive |
| `(ui-inspection-stops inspection)` | the stops, oldest first: the pending one and the last STOPS resolved ones |
| `(ui-inspection-pending inspection)` | the pending stop, or NIL |
| `(ui-choose-restart inspection stop index &key arguments agent)` → T | Any thread. Answer the stop with id STOP by the restart at INDEX of its `:restarts`, called with ARGUMENTS (a list). AGENT (a string): the choice is an agent's, and the target's access policy is asked first (below) |
| `(ui-decline-stop inspection stop)` → T | Any thread. Give the stop up: the condition goes on |

```lisp
(:id 1 :condition stack-ui:ui-update-error :commit 3
 :report "ui-protocol: UI-UPDATE of #<TODO {…}> on the message :BOOM failed: …"
 :restarts ((:index 0 :name stack-ui:retry-message :report "Call UI-UPDATE again with the same model and message.")
            (:index 1 :name stack-ui:skip-message :report "Keep the model and go on with the next message.")
            (:index 2 :name stack-ui:abort-run :report "End the run.") …)
 :outcome nil)
```

- A stop is a plist: `:id` (from 1, per inspection, never used again), `:condition` (the class name), `:commit` (the target's commit at the stop), `:report` (as `princ` prints the condition), `:restarts` (every restart of `(compute-restarts condition)`, in that order: `:index`, `:name` (a symbol, or NIL), `:report` (as `princ` prints the restart)) and `:outcome`: NIL while it is pending, `(:invoked NAME)`, or `:declined`.
- **Which conditions.** A `ui-error` that is signalled while `*ui*` is the target, on the target's UI thread: an error in `ui-update` (`ui-update-error`), in `ui-view` (`ui-view-error`), in a backend op, in a transport, in the reconciler. Every other condition, a condition of another run, and a condition after the inspection is closed pass untouched.
- **What the handler does**, on the target's UI thread, inside the signal:
  1. It makes the stop and takes the stop's snapshot.
  2. It tells the inspection's windows. A window whose UI thread is this thread (a headless tool window made on the same thread) is stepped, so it shows the stop before anyone is asked.
  3. It calls ON-STOP, when the inspection has one, with the inspection and the stop. ON-STOP is how a harness, a test or an agent with no window answers: it may call `ui-choose-restart` or `ui-decline-stop`, drive a window on this thread (`ui-act`, `ui-fire` and `ui-step`), or return.
  4. Not answered yet: it waits. A window on this thread is stepped while it has messages to handle. A window on another thread is waited for: until an answer, until the inspection is closed, or until no window is live.
  5. Answered by a restart: the outcome is `(:invoked NAME)`, the windows are told, and the restart is invoked with its arguments (`invoke-restart`), so the run goes on as that restart says. `ui-choose-restart` only records the answer: the restart is invoked here, by the handler, never from inside a window's batch.
  6. Declined, or nobody is there to answer (no answer from ON-STOP, no window on another thread, and no message left for a window on this one): the outcome is `:declined`, the windows are told, and the handler returns. **The condition is not swallowed**: it goes on to the handlers around the run and to the Lisp debugger, as without an inspection.
- One stop is pending at a time: the target's UI thread is inside it.
- The restarts are those that apply to the condition the run signalled. A restart that a program's own `(restart-case (error …) …)` ties to its inner condition does not apply to the `ui-update-error` around it (CLHS 9.1.4.2.4) and is not offered; one made around a call that signals is.
- `ui-choose-restart` and `ui-decline-stop` on a stop that is not pending (resolved, or an id the inspection never gave) signal `ui-stale-stop`. An INDEX the stop does not have is a `type-error`.
- **An agent's choice goes through the target's access policy.** With AGENT, `ui-choose-restart` asks the target's `:agent-access` policy for the action `"restart"` on the resource that is the restart's name in lower case (`"skip-message"`; `"nil"` for an unnamed restart), with the context `(run NAME)` and `(condition CLASS-NAME-IN-LOWER-CASE)`. Anything but a permit: `ui-not-actionable` with the action `:restart`, the reason `:denied`, no key path, and the decision; the stop stays pending. The `:read` level refuses it; `:act` permits it. Without AGENT nothing is asked: the caller is the person at the REPL or at the window.

**Conditions.** `ui-stale-stop` (a `ui-error`; readers `ui-error-run` (the target), `ui-stale-stop-id`, `ui-stale-stop-outcome`: the outcome of a resolved stop, NIL for an unknown id), with the restart `use-value` (another stop id, tried again).

**The tool window.** `(make-debugger inspection &key panels (rows 50) (follow 1) value-restarts)` → a program of class `debugger`: run it with `run-ui` or `make-headless-ui` on any backend. An inspection may have several. PANELS: the panel names to show, in order (default `(debugger-panels)`: `(:tree :facts :changes :views :choices :log :stops)`). Its tree, with the keys that are its addresses:

```text
window "Debugger: todo-1" [debugger]
  group [debugger bar]
    text "todo-1: running, commit 3" [debugger bar status]
    button "Refresh" [debugger bar refresh]
  group "Stopped: ui-update-error" [debugger stop]          ; only while a stop is pending
    text "ui-protocol: UI-UPDATE of … failed: …" [debugger stop report]
    group [debugger stop restarts]
      button "retry-message: Call UI-UPDATE again with the same model and message." [debugger stop restarts r0]
      button "skip-message: Keep the model and go on with the next message." [debugger stop restarts r1]
      …
    textbox "Value" [debugger stop value]
    button "Decline" [debugger stop decline]
    text "denied: …" [debugger stop error]                  ; only after a choice was refused
  tablist [debugger panels] = "tree"
    <the active panel, keyed by its name in lower case>
```

- **Status.** `NAME: STATE, commit N`, the state in lower case; `stopped` in place of the state while a stop is pending. `Refresh` is disabled once the target has ended.
- **Refresh** takes a new snapshot and never blocks the tool window's UI thread on the target: the snapshot is asked for with `ui-call` on the target and comes back as a message. With one UI thread for both runs (headless) it is there in the same batch. While the target is stopped, a refresh shows the stop's snapshot.
- **Follow.** FOLLOW is a number of seconds, or NIL. With a number the window subscribes to `(every FOLLOW …)` and refreshes when the target's commit, its state or its pending stop is not the snapshot's. A change that makes no commit (a reported value, a view fact) shows at the next refresh.
- **The stop card** has one button per restart, keyed `r` and the index, labelled with the restart's name in lower case, a colon and its report (the report alone for an unnamed restart). A click answers the stop with that restart: through `ui-choose-restart`, with `:agent *ui-agent*` when `*ui-event-origin*` is `:agent`. A restart whose name is in VALUE-RESTARTS (default `(use-value store-value)`) is called with one argument: the text of `Value`, read with `*read-eval*` off; with no text there, nothing is invoked and `error` says so. `Decline` declines. A refused choice (`:denied`, a stale stop) shows as the text `error`, the reason first; the card stays while the stop is pending and goes when it is resolved.
- **Panels** are the tabs: the tab keys are the panel names in lower case, the labels the names through `string-capitalize` (`Tree`, `Ut-Notes`); selecting a tab shows that panel. Only the active panel is mounted. A table's column headers are the names below, capitalised (`Commit`, `Change`).

| Panel | Shows | Addresses under `[debugger panels NAME]` |
|-------|-------|-------------------------------------------|
| `:tree` | the agent tree as rows, one per node in tree order, each labelled with its line of `ui-tree-text` without the indentation. A click selects the node: its key path, handle, role, name, class, state and actions, and the facts that name its handle | `rows`: a `collection` named `Nodes`, each row a button keyed by the node's **handle**; `node`: a `kv-list` of the selected node (pairs `path`, `handle`, `role`, `name`, `class`, `actions`, then its state keys in lower case); `node-facts`: a `code-block`, one fact per line |
| `:facts` | the fact base, all of it or one relation; a pattern typed into `Query` (read with `*read-eval*` off) shows its answers (`ui-query`) as instances of the pattern; an empty `Query` shows the base again. A click on a row says why it holds | `relation`: a `select-input` named `Relation` with the options `all` and the relation names in lower case, sorted; `query`: a `text-input` named `Query`; `rows`: a `collection` named `Facts`, each row a button keyed and labelled by the printed fact; `why`: a `code-block`: the base facts `ui-why` (new, below) gives, one per line; `a base fact` for a fact that is given |
| `:changes` | `ui-changes-since` from the commit in `Since`; `Mark` sets it to the snapshot's commit | `since`: a `number-input` named `Since`; `mark`: a button; `changes`: a `table` with the columns commit, change, path, prop, by, views; `incomplete`: a text, only when the run no longer keeps the commits asked for |
| `:views` | the views with their class, link, principal, root and transport; the run's class and mirrors; the results the run remembers for each view's events, with `ui-explain`'s text | `views`: a `table` (id, class, link, principal, root, transport); `run`: a `kv-list` (`view-class`, `mirrors`); `results`: a `table` (view, id, status, reason, text) |
| `:choices` | each `choose` of the target: its path, the chosen alternative, the alternatives, what the choice depends on and the facts it rests on | `choices`: a `table` (path, view, chosen, alternatives, depends, because) |
| `:log` | the act log: who did what to which node, and what became of it | `acts`: a `table` (commit, agent, action, path, payload, outcome, reason) |
| `:stops` | the stops of this inspection and their outcomes | `stops`: a `table` (id, condition, commit, outcome) |

- **Large trees and fact bases go through `collection`.** The rows of `:tree` and `:facts` are a window of at most ROWS rows on the whole list: `:total` is its length, `:offset` the window's start, `:on-range` moves the window (`(ui-act '("debugger" "panels" "tree" "rows") :range :value '(100 50))`). The tool window mounts ROWS rows, not one per node of the target. A row's key is the item's identity, so a row keeps its handle while the window moves and while the target changes around it.
- **Printing.** A fact, a key path that is not shown as a path string, and every other datum in a label or a cell is printed by `prin1` under `with-standard-io-syntax` with `*package*` the KEYWORD package, so a symbol that is not a keyword shows its package. A key path in a cell is `ui-path-string`'s text. A string that is a name or a text is shown as it is (a node's name, an agent, a view id, a report, an explanation's text), and NIL is an empty cell.
- **Identity** ([lisp-presentations](https://github.com/egao1980/lisp-workspace/blob/main/skills/lisp-presentations/SKILL.md)). A node row is keyed by its handle, which the run never uses again, not by its label or its path string (two nodes can print alike). A stop is addressed by its id and belongs to one stop of the run: after it is resolved its card is gone, `:stops` shows its outcome, and `ui-choose-restart` on it signals `ui-stale-stop` with that outcome, so a late click says why it does nothing.
- **Panels are parts.** `(debugger-panel name snapshot state)` is a generic function → the panel's nodes (a list), from the snapshot and the panel's own state (a plist: the selection, the window's offset, the filter). The window puts them under one `stack` keyed by the panel's name in lower case, so a node keyed `note` of the panel `:ut-notes` is at `[debugger panels ut-notes note]`. In the `:tree` panel "the facts that name its handle" are the facts with an argument `eql` to the handle. A program adds a panel with a method on `(eql NAME)` and names it in PANELS; `(debugger-panels)` lists the built-in names. A panel can be shown apart: a debugger made with one panel, or a [subtree view](#uv-contract) of the tool window's run rooted at the panel.
- The window passes `a11y-violations` with no violation.

**Opening one in a live image.** `(debug-ui target &key backend panels name (agent-access :act) on-stop)` → `(values inspection run)`. Any thread but the target's UI thread. It attaches (`ui-inspect`), sets the target's debugger to the inspection's (`(setf ui-run-debugger)`), and starts the tool window with `run-ui` on a new thread, on BACKEND (default `*ui-backend*`), named NAME (default: `debugger` and the smallest free counter, as every run), with AGENT-ACCESS `:act`: a tool window an agent opened is one it may drive. It returns once the window's run is live. Closing the window closes the inspection and takes the debugger off the target.

**What an agent gets beyond lisp-mcp's `ui-*` tools.**

- Nothing new is needed to read or drive a tool window: it is a run. `ui-list` shows it, `ui-tree` and `ui-find` read the target's tree, facts, changes, views and stops through it, and `ui-act` clicks a restart, under the tool window's own `:agent-access`. The restart itself is judged by the target's policy.
- An agent in the image also has the functions: `ui-inspection-snapshot` is one consistent read of everything at one commit, which six tool calls are not; `ui-why` answers "why does this fact hold" for any fact; `ui-inspection-pending`, `ui-choose-restart` and `ui-decline-stop` answer a stop without a window.
- An MCP tool that opens a headless tool window on a run is lisp-mcp's to add, after 0.9.0 is published.

**What ui-protocol adds (0.9.0)**, because the debugger needs them and they were not public. The debugger uses them through the exports, as any other program could.

| Name | Does |
|------|------|
| `:debugger` on `make-ui-run`, `run-ui`, `make-headless-ui`; `(ui-run-debugger run)`, `(setf (ui-run-debugger run) function)` | A function of `(condition run)`, or NIL (the default; anything else is a `type-error`). The run calls it for every `ui-error` signalled while it handles a start or a batch, on the UI thread, inside the signal, with the restarts live. It invokes a restart or returns; when it returns the condition goes on. The reader and the writer are for any thread; a new function holds from the next condition. This is the seam for a run whose loop the caller does not drive |
| `(ui-why run fact &key assume)` → `(values base-facts proof)` | UI thread. Why FACT (a ground atom) holds on the run's base and rules, with the facts ASSUME added: the base facts of logic-protocol's proof (`proof-base-facts`) and the proof. NIL and NIL when it does not hold. A fact that is given is its own base fact |
| `(ui-view-results run view)` → results | UI thread. The results the run remembers for VIEW's events (UD: at most once), in the order the events were first judged: the plists `ui-deliver` returned. Unknown view: `ui-unknown-view` |
| `(ui-act-log &key run)` → records; `:act-history` on the run (default 32; `(ui-run-act-history run)`) | Any thread, read access, run designators as `ui-tree`. The last records of the act log, oldest first: one per `ui-act` call that the log-protocol line of [UL](#ul-contract) covers, with the same fields as data: `(:agent "claude" :action :click :path ("main" "add") :payload nil :outcome :performed :commit 4)`, or `:outcome :refused :reason :denied`. A secret payload is `(:redacted)`. 0 keeps none |

**The gallery tool windows.** `ui-protocol/gallery` gets two tool programs, listed by `(gallery-names :tools t)` only: `(gallery-names)` and `(gallery-names :all t)` do not change. The gallery then depends on `ui-protocol/debugger` and on `ui-protocol/headless` (the targets have no display).

| Name | Is |
|------|----|
| `:debugger` | the tool window on a live run of the gallery's `:todo` |
| `:restarts` | the tool window with the panel `:stops` on a run whose update signals on the message `:boom`: the restart window against a scripted condition |

- `(gallery-program NAME)` makes the target (a run on its own thread, on a headless backend, with `:agent-access :act` and the inspection's debugger), the inspection and the program. `(gallery-tool-target program)` → the target run; the caller stops it when it is done.
- A tool's script has the steps of every script and three more: `(:target-send message)` (a message to the target, `ui-send`), `(:await key-path)` and `(:await-absent key-path)` (batches of the tool window, in real time and for at most ten seconds, until a node is mounted there, or none is). `gallery-agent-script` turns the `:fire` steps into `:act` steps as before and keeps the others.

### UT contract decisions

Decided by the UT contract where the issue and the proposal left it open, or against the proposal where the source showed a better fit; for the owner's review.

| # | Decision | Instead of / why |
|---|----------|------------------|
| 1 | `ui-protocol/debugger` is an ASDF system in the ui-protocol repository, package `stack-ui-debugger` | No reason for a repository of its own was found: it has no backend and no native code, it must move with the protocol's read functions, and the gallery in the same repository runs it. One repository, one test-op |
| 2 | A tool window is a second run that reads the target; it is not a view of the target | The issue asked "as a view, on UV". A view is in `ui-views` and the fact base, causes a `view-event` message, can change a `choose` and keeps requests pending: it changes what it inspects. A view also shows the target's tree, and a debugger shows facts about the run |
| 3 | Attaching is the action `"read"` on the target's `:agent-access`, asked once | One vocabulary with agent access (UA decision 10: read is checked on the root). `:view-access` is about views, and an inspection is none |
| 4 | The snapshot is plain data from public reads, taken in one call on the target's UI thread | Parts read in separate calls can disagree by a commit. Plain data makes the tool window's update a function of its messages, and gives an agent one consistent read |
| 5 | No model and no raw props in the snapshot | The agent tree is what the run shows to a reader, with secrets redacted; `ui-resync`'s mount ops would carry the raw values past the redaction. A model inspector is the `inspector` tool of the proposal, with its own access question |
| 6 | No watch: the window follows by a timer of its own that compares commit numbers | `ui-watch` makes the target compute commit reports (F10 says a run nobody watches computes none), and its calls arrive off the UI thread. A timer is exact on the headless clock |
| 7 | A stop is a `handler-bind` in the signal's dynamic context; the window offers `compute-restarts`, and the condition goes on when nobody chooses | CLHS 9: the tool is policy, not a handler of last resort. Nothing is caught, wrapped or signalled again |
| 8 | The handler waits on the target's UI thread; a tool window on the same thread is stepped from inside the stop | The restarts exist only inside the signal. A headless tool window shares the thread, so it cannot be waited for: it is driven. Checked on 0.7.0: a second run can be read and acted on from inside the handler |
| 9 | Nobody there to answer is a decline, at once | UA decision 12: no debugger and no hang for a question nobody can answer |
| 10 | `:debugger` on a run takes a function, not T; the debugger system sets no global when it loads | `(run-ui program :debugger t)` needs ui-protocol to know a default debugger, which it must not depend on. `debug-ui` is the one call for the common case |
| 11 | An agent's restart is the action `"restart"` on the target's policy; a person's is not asked | "An agent can pick one under the access rules". The window's own access decides who may click; the target's decides what an agent may do to it. `:read` (the default) refuses, so an agent that may only read cannot change a run through its debugger |
| 12 | Restarts are addressed by index; the value restarts are a list on the debugger (`use-value`, `store-value`) | Names repeat (`abort`) and may be NIL. Whether a restart takes arguments cannot be asked portably; the two CLHS names that take one value are the default |
| 13 | A node row is keyed by its handle, a fact row by its printed form | Handles are never used again in a run (UD decision 5); path strings are not injective (UL decision 2). A fact is its own identity |
| 14 | Rows of the tree and the facts are a `collection` window of ROWS rows | Open question 10. The tool window's cost is the window, not the target's size |
| 15 | Panels are methods of one generic function over the snapshot, named in a list | Recomposable (decision 26): a program adds its own panel, shows a subset, or shows one panel elsewhere, without a change of the debugger |
| 16 | "Why" is `ui-why`, for any fact, in ui-protocol | `ui-explain` covers event results and `ui-choices` covers a `choose`; audience and `:ask` rules, a program's own rules and view rules had no explanation. logic-protocol already gives the proof; only the run can reach its program |
| 17 | The act log is kept by the run (`ui-act-log`, `:act-history`) | The log-protocol line cannot be read back: a tool would have to replace the image's log backend to see it. The records are the same fields as data |
| 18 | Event results are listed by the run (`ui-view-results`) | The run remembers them (UD decision 9), but only the sender knew the ids, so `ui-explain` could not be asked about another view's events |
| 19 | The gallery tools are listed only by `(gallery-names :tools t)`, and their targets are live runs on their own threads | UL decision 13 and UN decision 20: published probes iterate the other two lists, and sealed tests pin them. A stop blocks its run's thread, so a script on one thread could not answer it |
| 20 | **Deferred**, each to a follow-up ([cl-stack#1149](https://github.com/egao1980/cl-stack/issues/1149)): `*query-io*` as a Gray stream in a window and `ui-ask` (the proposal's second and third bullet); conditions of a `task`; the image tools of the proposal's table (`threads`, `inspector`, `probe`, `systems`), which inspect the image and not a run; `ui-why-not`; a snapshot of another mirror than the run's (UV decision 29); saved queries and findings as rule sets; an MCP tool in lisp-mcp | None changes what is here. The stop card's `Value` field covers the restarts that take one value |

**What UT assumes of UN (0.8.0), and does not.** UT uses no class, prop or function of UN: the tool window is built from the 0.7.0 vocabulary (`window`, `stack`, `card`, `tabs`, `collection`, `button`, `text`, `table`, `kv-list`, `code-block`, `select-input`, `text-input`, `number-input`), so the published backends show it. It takes none of UN's names. The agent tree of a target that uses UN's nodes is shown as `ui-tree` gives it. The contract tests are written on 0.7.0 and moved onto 0.8.0 when it is published; a test that has to change for a seam of UN is changed in its own commit and disclosed.

### Tests (slice UT, headless)

| Suite | Checks |
|-------|--------|
| `inspection-test` | attaching and the denied attach; the snapshot's keys and that each part is what the public read answers; views, results, choices; an ended target; that inspecting changes nothing in the target (no message, no view call, no commit, no op, no frame, no fact); closing |
| `stop-test` | a stop for an error in `ui-update` and in `ui-view`: the plist, the restarts, the stop's snapshot; `retry-message`, `skip-message` and `use-previous-view` chosen through ON-STOP; a decline and no answer: the condition reaches the caller; a stale stop and `use-value`; an agent's choice under `:read` and `:act`; a closed inspection; a condition of another run |
| `debugger-window-test` | the window's tree and addresses; status, refresh and follow on the virtual clock; the panels and their tabs; node rows keyed by handle, selection, the node's facts; a large target through the collection window and `:range`; facts by relation, a query, why; changes since and mark; views and results; the log; no a11y violation; a program's own panel |
| `restart-window-test` | the stop card from inside a stop on one thread: the report, a button per restart, a click that invokes; `Value` for `use-value`; `Decline`; a denied agent click and the `error` text; the card goes and `:stops` shows the outcome; two stops that print alike; `debug-ui` with the target on its own thread |
| `debugger-seam-test` | what 0.9.0 adds to ui-protocol: `:debugger`, `ui-run-debugger` and its `setf`; `ui-why`; `ui-view-results`; `ui-act-log` and `:act-history` |
| `tool-gallery-test` | `(gallery-names :tools t)` and the two unchanged lists; `:debugger` and `:restarts`: their targets, scripts, agent scripts and checks |

The six suites (65 tests) and the skeleton (the package with its exports, the new exports of `ui-protocol` and of the gallery, the `ui-protocol/debugger` system) are on the branch `agent/ui-ut-3a6f` of ui-protocol, cut from 0.7.0. There the 441 tests of 0.7.0 pass and the 65 fail. Rebased onto 0.8.0 on 2026-12-25 with no test changed: 599 tests, the 534 of 0.8.0 pass and the 65 fail.

### UT as built (0.9.0)

Published as `ui-protocol` 0.9.0 on 2026-12-25 ([ui-protocol#44](https://github.com/egao1980/ui-protocol/pull/44)); the package provides `ui-protocol`, `ui-protocol/headless`, `ui-protocol/gallery` and `ui-protocol/debugger`. 651 tests (534 before): the 65 of this contract, 2 for [ui-protocol#39](https://github.com/egao1980/ui-protocol/issues/39), 50 from a review after the solve. No UT contract test changed between the seal and the release. Demo: cl-stack-demos [`harness/ui-debugger`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-debugger). Where the code differs from the contract, adds to it, or the contract was silent:

- **Exports beyond the contract.**
  - `(stack-ui:ui-check-access run action &key resource context)`: the question the run's `:agent-access` policy is asked, as a call. Attaching (`"read"`) and an agent's restart (`"restart"`) go through it; without it the debugger would have had to reach the run's policy, which is not exported.
  - `(stack-ui-debugger:debugger-inspection program)`: the inspection of a tool window's program. `gallery-tool-target` needs it.
  - `:depth` on `ui-tree-text`.
- **Dependencies.** `ui-protocol/debugger` lists `ui-protocol`, canvas-protocol 0.9.0 (the tables' `canvas:column`: ui-protocol exports no column constructor), `bordeaux-threads` and `trivial-garbage`; not policy-protocol, against the contract's text: it names none of its symbols, the policy is asked through `ui-check-access`. `ui-protocol/gallery` now depends on the headless backend and the debugger. Loading `ui-protocol` does not load the debugger.
- **[ui-protocol#39](https://github.com/egao1980/ui-protocol/issues/39), outside this contract.** `ui-attach-view` refuses the view id `:display` with a `type-error` (and `store-value`): a view attached under it read and replaced the display's restoration record.
- **Typed text.** The `Query` and `Value` fields are read with `*read-eval*` off, and more is refused than the contract says: `#n=` / `#n#`, `#.`, `#+` / `#-`, a vector with a given length, nesting deeper than 100, a text over 10000 characters, and any package prefix. The datum is read in a package made for the read and deleted after it, so typed text interns nothing in a package that existed, other than KEYWORD. Consequences: a fact that shows a package-qualified symbol cannot be typed back as a constant in `Query` (a variable in its place finds it); an unqualified symbol typed into `Value` reaches the restart with no home package.
- **`debug-ui` and a debugger function that was there.** The newest window is asked first. A condition it gives no restart for goes on to the function that was there before it (an older window's, or the program's own `:debugger`). A closing window drops out of the chain in any order; a function set since with `setf` is left alone. So a decline in one window asks the next. The contract had one window in mind and said nothing.
- **A run's debugger function** is called only for a condition signalled while `*ui*` is that run: not for a second run stepped inside its batch. A run without one pays a slot read per `ui-error`.
- **A stop that was answered and then left by a non-local exit before the restart ran** (an error in ON-STOP after the answer, or in a same-thread window stepped after it) is recorded `:declined`, not `(:invoked NAME)`.
- **`Decline` asks the target's policy, since 0.9.1** ([ui-protocol#50](https://github.com/egao1980/ui-protocol/pull/50); owner's decision, 2026-12-25: "make it ask"). In 0.9.0 and in the contract it asked nothing, so an agent that may only read could decline a stop. Now an agent's `Decline` asks what its restart asks, the action `"restart"`, on the resource `"decline"`: `:read` refuses it, `:act` permits it, and a policy that names the restarts an agent may use must name `"decline"` too. A refusal shows as `denied: …` on the card and the stop stays pending. `ui-decline-stop` takes `:agent`, as `ui-choose-restart` does; without it, and for a person at the window, nothing is asked.
- **Closing the tool window during a stop asks what `Decline` asks, since 0.9.2** ([ui-protocol#51](https://github.com/egao1980/ui-protocol/pull/51); owner's decision, 2026-12-25: "Judge the close too"). In 0.9.1 an agent with `:act` on the window could close it on a target it may only read, and the pending stop was declined. Now an agent's close while a stop is pending asks for `"restart"` on `"decline"`. Refused, the window, the inspection and the stop stay as they were and the card shows `denied: …`. As with a refused `Decline`, `ui-act` itself signals nothing. The agent is the caller of `ui-act` or the principal `(:agent NAME)` of a view of the window. The lane's readings: with no stop pending, or one that has its answer, a close asks nothing; a person's close asks nothing; the resource is `"decline"`, not a name of its own, because the close does to the stop what a decline does. Not judged: `ui-stop` on the window's run and `ui-inspection-close`, functions of the image that name no agent.
- **An agent's view answers a stop as the agent, since 0.9.3** ([ui-protocol#54](https://github.com/egao1980/ui-protocol/pull/54) for [ui-protocol#52](https://github.com/egao1980/ui-protocol/issues/52); owner's decision, 2026-12-25: "Fix it now"). Until 0.9.2 a click on `Decline` or a restart that came through `ui-deliver` from a view with the principal `(:agent NAME)` counted as a person's, and the target's policy was not asked. Now it is asked what the same click by `ui-act` asks, for that agent's name, and a refusal shows the same `denied: …`. This holds for a remote view too: its principal is the one ui-wire's endpoint gave it (`authenticate`, or without one the hello's own claim, which is trusted). The lane's readings: a view is an agent's exactly when the kind of its principal is `:agent` (decision 26: "an agent is a view whose principal is of kind agent"); a view attached with a name or with no principal is a person's. Not judged, by `ui-act` or by a view: `Refresh`, the tabs, the panels and the text of `Value`; they answer no stop and read with the inspection's own access.
- **The first answer to a stop stands.** A second one before the handler took the first signals `ui-stale-stop` with the outcome the stop will have. The contract was silent.
- **Access asked once.** A `"read"` that an `:ask` policy guards is asked at the attach; later reads of the inspection take the approval. `ui-act`s and stops never run in a trial update (`*ui-speculating*`).
- **`ui-inspection-windows`** answers the live windows in start order. The inspection holds the last stop's condition weakly, so it does not keep a failed model and message alive.
- **Threads.** A snapshot asked from another thread in the middle of a target's batch shows the previous commit; the follow timer catches up. While the target is stopped, a query or a why from a window on another thread is answered after the stop. `debug-ui` runs its window on a new thread; called on the target's own UI thread it signals a `ui-error`. With a backend that needs thread 0 the caller would get `ui-not-main-thread` (read from the code, not tried).
- **Gallery.** A gallery target whose stop nobody answers skips the message (`skip-message`), and lets the condition go on when there is no such restart: a probe never ends in the Lisp debugger.
- **The printing rule and the outline.** `ui-tree-text` prints none of the pairs of a `kv-list` and none of the rows of a `table`: an agent reads the selected node's details and the tables from `ui-tree`, not from the outline ([ui-protocol#46](https://github.com/egao1980/ui-protocol/issues/46)).
- **Cost** (one machine, SBCL 2.6.11, Windows). A snapshot: 2 ms for 302 nodes, 76 ms for 3002; `:handles` is quadratic in the widest child list, because `ui-handle` is the only public read. The `:debugger` seam added nothing measurable over 10000 batches.
- **Verification.** The 651 tests ran locally in a fresh process (`cl-repo test`) on SBCL 2.6.11 on Windows. No CI test leg ran (the test workflows are disabled); no other Lisp and no other platform ran the suite. The published `ui-wire` 0.1.0 (130 tests), `ui-spec` 0.1.0 (29), `ui-backend-tui` 0.1.0, `ui-backend-webview` 0.1.0 and `ui-backend-iup` 0.1.0 pass their own tests on the release's code. `quint verify` was not run for this slice. Not reached by the review: backends other than headless, two facts that print alike, the README example.

Open for the owner ([ui-protocol#45](https://github.com/egao1980/ui-protocol/issues/45)):

- **`ui-inspection-close` leaves a `debug-ui` window running**, still refreshing, with nothing in it that says the inspection is closed.
- **An error of a tool window stepped inside a stop** replaces the target's condition at the caller.
- **The snapshot's `:results`** grows with the life of a view: nothing trims the judged events.
- **A refused or unreadable `Query`** changes nothing in the window and shows no message; a refused restart's text does not name the restart.
- **The two extra exports** above, `ui-check-access` in particular: it answers a policy question to any caller in the image, which the policy's owner may want narrower.

---

## From the Flutter read-through

Decision 23. Each item is in [flutter.md](../research/flutter.md) with its source; here is what it changes in this brief. The details are proposals until the slices' contracts are written.

**Reconciler** (added to the rules in [The reconciler](#the-reconciler)):
- **F3.** Each child list is reconciled alone, in O(N): the common start and end are matched first, then the middle by key. Unkeyed children match by class and position.
- **F2.** A child that is the same object (`eq`) as in the previous tree is not walked.
- **F1.** A key marked unique in the run (`:run-key`) lets a node move to another parent: `remove`, then `insert` under the new parent, with no `destroy`. Its native state (scroll, focus, typed text) is kept. Without such a key a cross-parent move is still destroy and create. *(UL contract: built in 0.6.0 as the key form `(run-key name)`. Only a change of parent is a move; the mover keeps its handle, its echo, its facts and its restoration entries. A node that moves into its own descendant is deferred.)*

**View-local state:**
- **F4. A resync is not a reset.** A view keeps scroll, focus, selection, expansion and window geometry by key path and reapplies them after a full tree.
- **F5. Restoration record.** A small per-view record (key path → local state; identifiers, not content). The view reports it when it changes; the run stores it per view. A reloaded view gets it back, and the program may give it to another view: hand-off between devices. *(UL contract: built in 0.6.0: one record per view kept by the run (`ui-report-restoration`, `ui-restoration`), `ui-hand-off` and the `hand-off` command, `backend-view-restoration`, the run option `:restoration`. A record over the wire waits for UW; a record per principal is deferred.)*

**Agent tree and accessibility** (slice UA):
- **F8.** Role and action names follow existing vocabularies (ARIA roles; the standard actions are command-protocol's standard commands). No new names where one exists.
- **F9.** `:a11y :merge` makes a subtree one node for agents and assistive technology.
- **F10.** The agent tree is computed only while something reads or watches it.

**Windowed collections (F11; this answers open question 10):**
- A list or table declares its total count. The run sends a window of children; the view asks for ranges as it scrolls, by message, so a request can go unanswered.
- Items are keyed and survive re-windowing; an item can be marked keep-alive.
- The agent tree reports the total and each item's index without materializing the rest.
- While away, the view shows what it has and placeholders.
- *(UL contract: built in 0.6.0 as the `collection` node: `:total`, a window by `:offset` or `:indices`, the `:range` event and action, row keys as item identities, `ui-row`, and `:outside-window` for the agent. There is no keep-alive marker: the program keeps such a row among the rows with its own index. A collection has one window per run; a window per view and an echo per view for rows wait for UV: [cl-stack#1132](https://github.com/egao1980/cl-stack/issues/1132).)*

**Alternatives chosen by matching (F12):**
- A `choose` node holds alternatives, each with a rule. Which one a view shows is decided by **logic-protocol matching** over facts about that view: its size, its view class, the input kinds it has, the services it offers, its link state, and whatever facts the program adds.
- One tree serves views that differ; the choice is per view and is not in the shared mirror.
- Rules are data (the workspace rule on rules and logic), so they can be analysed, shown to agents and tested headless.
- Fixed width classes are not built in. A program that wants them writes them as rules.
- *(UL contract: built in 0.6.0: `choose` and `alternative`, view facts (`ui-set-view-fact`, `set-fact`, the `view-fact` subscription), view rules and choose rules as data on the run, `ui-choices`, and revalidation of only the chooses that read a changed fact. 0.6.0 decides once per run, for the view `:display`, so every view shows the same alternative; the choice per view waits for UV: [cl-stack#1132](https://github.com/egao1980/cl-stack/issues/1132). Fact reports as coalesced outbox events wait for UW.)*
- **Revalidation is spreadsheet-style** (user, 2026-12-12). Facts are cells. Each rule depends on the facts it reads; that set comes from the rule itself, since rules are data. A fact that changes raises a **fact-change (dirty) event**; only the rules that depend on it are revalidated; only a rule whose result changed causes ops, and only for the views it concerns.
  - Fact changes are ordinary events: a view reports its own (a resize, an input device appearing, a link state), the program raises its own from `ui-update`. They queue in the outbox while a view is away and coalesce to the last value per fact.
  - The same mechanism serves every rule in the protocol, not only `choose`: command availability, and enabled, visible and required states ([Rules and enabling logic](#rules-and-enabling-logic)). Nothing is re-evaluated "once per commit" across the board.
  - **While away, no special treatment** (user, 2026-12-12). The state a UI keeps while its link is down is held by a local, client-side service with its own model: the local worker of [Offline and reconnect](#offline-and-reconnect), whose model is an overlay or proxy of the main one ([Composed models and UIs](#composed-models-and-uis)). That model has the last known state, the rules and the local facts, and it is a program like any other: a fact change reaches it as an event, it revalidates the dependent rules and re-renders, when that needs no data it lacks. Anything that needs more waits for the link.
    - So the protocol adds nothing for this case: no rule evaluator inside views, no option for which alternatives to send, no separate away-display rules. The view stays thin; the local model does the work through the ordinary run, rules and ops.
    - What the local model holds, and how it reconciles with the main model on reconnect, is model composition (open question 16).

**Location per view (F13):** a serializable location that a view reports (back, deep link, URL bar) and the run can set. A view with its own navigation attaches to a facade of the model that holds its location ([Composed models and UIs](#composed-models-and-uis)).

**View services (F14):** one mechanism for everything the program asks of a view's device.
- A view lists its services when it attaches: bounds and scroll queries, clipboard, notification, native file dialog; later camera, share sheet and the like.
- The program calls a service by name with schema-typed arguments, addressed to a view or to "any view that offers it". The reply is a message; detach cancels it ([Async and distributed](#async-and-distributed), rule 2).
- `query`, `clipboard-read`, `clipboard-write` and `notify` in the [Commands](#commands) table become calls to standard services and keep their short forms. The native file dialog is the `:native-file-dialog` service ([File discovery](#file-discovery)).
- Service declarations are command-protocol declarations pointing the other way.

**Wire contract (F15):** a versioned, backend-neutral contract between a run and a view, so a web page, a native helper, a Flutter shell or an agent can each implement it.
- Attach: protocol version, view class, the node classes the view knows (its catalog), its services, its last commit.
- Then: numbered commits of ops; events with id, commit, node, name and payload; service calls and replies; link states; resync; a side channel for bulk data.
- A view that lacks a node class is handled by `ui-unsupported-node` on the run's side, per view.
- Whether the contract is part of ui-protocol or a layer of its own is open question 20.

**A2UI bridge (F16):**
- Out: a ui-protocol tree rendered as A2UI v1.0 messages, so A2UI renderers (Flutter, Lit, Angular, React, SwiftUI) can be views, within their catalog. The node-class registry exports as an A2UI custom catalog through schema-protocol-json.
- In: an A2UI surface from an agent is a UI part: a proxy in an aggregate.
- The direction to build first is open question 21.

**Outbox coalescing:** queued value changes collapse to the last value per node and property. Commands never collapse.

**Previews:** `(define-preview name view-form &key model view-class facts)` renders a view function with a sample model through the headless backend and the SVG export.

---

## From the open-source library check

Decision 24. Each item is in [ui-oss-libraries.md](../research/ui-oss-libraries.md) with the libraries that show it; here is what it changes in this brief. The details are proposals until the slices' contracts are written. Tables and API sketches above are not yet rewritten for these items: the slice that builds an item updates them.

**Vocabulary** (slice UN; added to [The tree](#the-tree); settled by the [UN contract](#un-contract), which O1 to O10 and O16 below are read through). New components are canvas-protocol components first, with ui subclasses as for the existing ones.
- **O1. Leaf nodes:** `slider`, `progress` (a value, or indeterminate), `switch`, `radio-group`, `image`, `icon` (an asset name), `link`, `heading` (with a level), `list` with items, `separator`, `toolbar`, `status-bar`.
- **O2. Containers:** `scroll` and `split` (resizable panes; the divider position is view-local state). No layout engine in ui-protocol; constraints go through optimize-protocol (decision 27).
- **O3. Collections:** `tree` (lazy children, a windowed collection per parent), `listbox`, and a searchable `combobox` whose options are a windowed collection.
- **O4. Anchored to a node:** `:tooltip` (a string) and `:context-menu` (a `menu`) as common slots; a `popover` node, non-modal, shown while in the tree; a radio kind of `menu-item`. Placement is the backend's.
- **O5. Dismissal:** `dialog` and `popover` take `:dismiss`: `:any`, `:request` or `:none`. Focus trapping and focus return are the backend's and are not props.
- **O6. Pickers come from the schema.** Time, date range, colour, rating, tags and one-time codes are chosen from an argument's schema-protocol schema; a backend without a native picker falls back to text with validation. No nodes for them.

**Node state** (slice UN; added to the common slots):
- **O7. Field states:** inputs take `:required`, `:read-only`, `:invalid` with an `:error` string, and `:description`. `checkbox` has a third, mixed value. `ui-protocol/forms` shows its per-slot errors through these.
- **O8. One selection model** for `table`, `tree`, `listbox` and `tabs`: `:selection-mode` (`:none`, `:single`, `:multiple`), `:selected` (a list of keys, echo-suppressed), `:on-select` with the new list; `:on-activate` stays separate. Focus is view-local and is not selection.
- **O9. `:busy`** on any node: it is waiting for the program. How it looks is the view's.
- **O10. View-owned props:** an initial-value form (`:initial-open`, `:initial-value`). The program sets it once; the view owns the state and keeps it in its restoration record; no event is sent unless a handler is given.

**Events and latency:**
- **O11. Ops wait behind unacknowledged input** (slice UW, on UD's event ids and results; added to [Async and distributed](#async-and-distributed)). While a view has events in flight for an input, the view is the source of truth for its value. Each commit names the view's event ids it has seen. A `set` on that prop is applied to the view's mirror at once and shown when the last in-flight event for the node is acknowledged. IME composition counts as in flight.
- **O12. Rate rules per handler** (slice UW): beside the offline rule a handler may declare `(:debounce seconds)`, `(:throttle seconds)` or `:on-blur`. The view applies it. `drawing-view`'s `pointer-rate` is one case.
- **O13. Task ids** (slice U0.x): `task` takes `:id`; a later task with the same id supersedes the earlier one, whose result is dropped; `(cancel-task id)` is a command. A cancellable progress display is a `progress` node and a button.
- **O14. Notifications with actions** (slice U0.x): `notify` takes action buttons (label and handler, as `alert`) and a key, so a later `notify` with the same key replaces it in place.
- **O15. File transfer from the view's device** (slice UW): a view service, `files`, exposes what the user picked or dropped as a pathlib source; reading it is a `task` over the bulk side channel. `:on-drop` is allowed on any node.
- **O16. Drag and drop inside the app** (slice UN): `:drag` on a node offers a payload (readable data); `:on-drop` delivers the payload with a position (`:before`, `:after` or `:on`, and the target key). The keyboard path is declared commands on the same items.

**Recovery** (O17: slice UW; O18: slice U0.x; added to [Offline and reconnect](#offline-and-reconnect)):
- **O17. Input is replayed into a new run.** A view that gets a full tree from a run with a new run id sends a change event for each input whose local value differs from the tree, before its outbox. A node opts out through its offline rule.
- **O18. Hibernate and resume.** A program may supply a pair of generic functions (model to serializable state, and back). A run with no view for a while may store the state and stop; it resumes on the next attach. This replaces "the protocol does not" in "When the run is gone" for programs that supply the pair; others are unchanged.

**Commands and keys** ([command.md](command.md); slice UC here):
- **O19. Key-binding resolution** is command-protocol's: bindings are data, resolved by scope, with a user layer.
- **O20. Slots.** A `slot` node is a named place in a tree. A contribution is data: a command for a menu or toolbar slot, a UI part for a view slot, each with an order and an availability rule.
- **O21. A picker for arguments.** A filterable list with asynchronous items, single or multiple choice, a step counter and a back step. The command palette is one instance; the missing-argument flow uses it when the argument's schema is a choice from a source, and a `form-dialog` otherwise.
- **O22.** Open question 8 (`presentation`) gets Embark's requirements: a default action per type, acting on a selected set, cycling between candidate targets, exporting a candidate set to a view, confirmation for destructive commands.

**Agent access** (slice UA.x; added to [Agent access](#agent-access)):
- **O23. Roles, states and actions are ARIA's and AccessKit's.** Roles for every node above (link, heading, list, option, radio, switch, slider, progressbar, tree, the grid family, toolbar, tooltip, status, log, separator, landmarks). States: expanded, selected, pressed, checked with mixed, invalid, required, read-only, busy, current, level, position in set and set size, value now, minimum, maximum and text. Actions: AccessKit's 22, with its custom action carrying a declared command.
- **O24. A tree-text matcher:** `(ui-tree-matches tree template)` with partial matching; `ui-find` matches names by exact string, substring or regular expression.
- **O25. Lints:** `a11y-violations` uses axe-core's rule ids as kind names, for the rules that need no rendering (naming and structure). The two existing kinds map to `label` / `button-name` and `image-alt`.
- **O26. Secrets path:** `ui-act … :change` on a secret field takes a reference that the image resolves, never a literal. A literal signals `ui-not-actionable` with reason `:denied`. The log line carries the reference only.
- **O27. MCP Apps** (slice UX, with the A2UI bridge). Out: a window served by the webview backend is offered as an MCP App, so it shows inline in a compliant chat client; lisp-mcp serves it. In: an MCP App from another server is a UI part (a proxy in an aggregate) where the view has a web engine. The tree resource is renamed `lisp-ui://{run}/tree`, since MCP Apps uses `ui://`.

**Platform:**

| Capability | Where it goes |
|------------|---------------|
| A second launch of a single-instance app, with its arguments; deep links | `app-event` kinds `:second-instance` and `:open-url`; registration is `cl-repo bundle` (U3) |
| Sleep, resume, lock; displays added, removed or rescaled | `app-event` kinds `:power` and `:displays` |
| Reduced motion, high contrast, text scale, screen reader running | facts about the view, for `choose` rules |
| Badge count, recent documents, dock or jump-list menu, printing, share sheet | view services |
| Autostart, auto-update | delivery (U3) |
| Window state between launches | the restoration record |

---

## Concurrent modification

Decision 25: X1–X14 of [ui-concurrent-modification.md](../research/ui-concurrent-modification.md) are accepted. Decision 26 says how they are to be built. The first subsection states what was accepted. The four after it are this brief's reading of decision 26; the user confirmed the reading (2026-12-24) and then narrowed the WebAssembly part: only when needed. Details are proposals until the slices' contracts are written.

One run owns one model, and every view and agent feeds one queue in arrival order. That order decides which change wins. It does not say whether the sender had seen the state it replaces. Most of what follows is about that.

### What was accepted

- **X1.** Changes are applied in arrival order. For one value the last writer wins unless a rule below says otherwise. Nothing is merged silently.
- **X2. A stale rule per handler**, beside the offline rule and the rate rule: `:last-wins`, or `:if-unchanged` (apply only if the value the event changes is the one the sender saw). `:if-unchanged` is the default for value changes that waited in an outbox, and for agents; `:last-wins` for a connected view.
- **X3. A result for every event:** applied, or refused with a reason (`:stale`, `:gone`, `:denied`, `:invalid`). Events sent as one group are refused together.
- **X4. Losers are kept.** A refused or overtaken value stays in the view's local model with its base, the local value and the current one. The node shows a `:conflict` state with the other value and who set it: keep mine, take theirs, or edit.
- **X5. Positions name keys, never indexes.** A move is one event with the new parent and the position.
- **X6. Presence** is opt-in view facts: who, the focused key path, the selection, whether editing. Ephemeral; not in the model or in commits.
- **X7. Showing presence is a UI overlay** (decision 22). The gallery has the standard ones.
- **X8. Attribution on commits:** each op says which view and principal caused it.
- **X9. Follow mode:** a view applies another's location and restoration record as they change, until its own user acts.
- **X10. Claims:** a view or agent claims a key path. A claim ends on release, detach or inactivity, and can be taken over, with notice to the displaced holder. What a claim means is a rule.
- **X11. A `:suggest` access level** between `:read` and `:act`: actions go to an overlay as pending changes with their author; others keep or reject each.
- **X12. Checkpoints:** the saved model at a commit; one is taken when an agent's turn starts, and a declared command restores it.
- **X13. Approval requests** carry an expiry and, beyond approve or deny, a schema for the answer.
- **X14. A checked model:** a `defspec` of run, views and outbox with invariants, replayed against the headless backend.

### How it is built

Decision 26, first part. Nothing here is a hand-written rule table or precedence code.

**The run's history is a fact base.** Commits, events with the commit they were made against, their origin (view, principal, person or agent), results, claims and presence are relations in a logic-protocol program. It is updated incrementally, and `update` returns the delta of derived facts, which is what to re-render (the spreadsheet-style revalidation of decision 23).

| Mechanism | As | What that gives |
|-----------|----|-----------------|
| Stale rules (X2) | Datalog rules over events and changes. `:last-wins` and `:if-unchanged` are two named rule sets; a program adds its own ("not stale if the same person changed it from another device") | One place for the rule; new rules without protocol changes |
| Event results (X3) | `explain` on the refusal | The reason is a proof, shown as text: "refused: Ada changed Name in commit 41". The why-not trace says what would have made it apply |
| Attribution (X8), "what changed since" | Queries over the same facts | The answer an agent needs after a refusal, and the "changed by" marker, with no extra bookkeeping |
| Claims (X10) | Claim facts; derived facts say who sees a part read-only or with a warning. Expiry is a time-step rule (logic-backend-datalog has them) | Lock, warn and ignore are three rule sets, not three mechanisms |
| Presence (X6, X7) | Facts; overlays query them | Only changed indicators re-render |
| Access (X11) | policy-protocol: permit, ask or forbid per principal, part, command and effect class; a permit may carry the obligation "as a suggestion" | `:suggest` is a policy answer, not a mode. Layers combine by `:forbid-overrides` |
| Take-over of a claim | A policy decision; `:ask` asks the holder | The same approval path as agent actions |
| Checks before use | The Datalog-to-SAT bridge on a rule set | "This part can never be edited by anyone", "this claim can never be released" are found statically |

**Selection is SAT.** Where the question is "which of these can stand together", sat-protocol answers it and names the reason when they cannot:
- **Keeping suggestions.** Pending changes from several people and agents, some conflicting, plus the model's invariants: the largest consistent set to keep, with preferences as soft constraints (a person's over an agent's, newer over older, by lexicographic objectives). The final-conflict core says which two cannot both be kept.
- **A returning outbox.** The largest set of queued events that can still be applied together, in place of first-refusal-stops-the-rest; the core names the blockers.
- **Recomposition.** Which contributions fit which slots (O20) and which key bindings clash (O19) when an application is assembled from parts: an assignment, or the core that names the two parts that clash.

**The rest is Lisp.**
- **`ui-update` is a pure function, so the run can speculate.** It applies events to the model value without committing, checks the rules, then commits or refuses. Uses:
  - a third stale rule, `:rebase`: the message is run again against the current model and applied if the update accepts it. Messages are intents with arguments ("rename item 42"), not values, so running one again is meaningful. Other systems replay client-side code for this (Replicache's mutators); here it is a function call in the run;
  - previewing a suggestion: reconciling the mirror against the view of the speculative model gives the ops the change would cause. Reviewers see its effect on the UI, not only a value;
  - atomic groups (X3): all events of a group are applied to a copy, and the copy is committed or dropped.
- **Merging is a generic function.** `(merge-values base mine theirs)` dispatches on the value's type, or on a strategy its schema names. Methods: strings through diff-protocol's `three-way-diff` (two people editing different parts of one text merge with no conflict); sets by union; counters by adding both deltas; property lists key by key; the default method reports a conflict. A stale event whose value merges cleanly is applied merged. This is what CRDT types give, without replication: one merge, in the run, where a method exists, and a conflict where none does.
- **Conditions and restarts at the edges.** The run loop never blocks (decision 16), so inside the run a conflict is data (X4). For a caller on a worker thread or an agent, `ui-act` signals `ui-stale-change` (a `ui-not-actionable`) with restarts `use-current`, `rebase`, `merge`, `suggest` (send it as a suggestion) and `force` (send as `:last-wins`, where policy permits). The restart window shows them to a person; the agent tree offers them as actions.
- **Checkpoints (X12)** are values. A model built from persistent data (FSet, which spec-protocol already uses) forks at no cost; any model can use O18's state functions.
- **Messages and rules are data:** recorded, replayed, shown to agents, checked by X14's model.

### Recomposition

Decision 26, second part. An application is assembled from parts, by composing models and UIs (decision 22), and may be reassembled while people and agents are using it. Each mechanism above therefore belongs to a part.

- **Facts are per part.** Key paths are namespaced by part; commit numbers are per run. An event against a composed UI carries a base commit for each part it read, and each owner judges staleness for its own part.
- **Rules layer as composition does.**
  - The owner of a part sets its stale rules, claims and access (the existing rule: access is checked by the owner).
  - An **aggregate** may add a layer over its parts that tightens them, never loosens.
  - A **facade** narrows what is visible: it may hide presence or claims of the part behind it.
  - An **overlay** is where pending work lives: suggestions (X11), conflict losers (X4) and a view's unsent changes are all overlays, with the same keep and reject.
  - A **proxy** forwards events with their bases and returns the owner's results.
- **Presence composes.** In an aggregate it is the union of the parts' presence, through whatever their facades show.
- **Changing the composition is a change.** Adding, removing or replacing a part is a commit with attribution, like any other. Claims on a removed part are released with notice. Pending suggestions and queued events against it are refused as `:gone`, and stay in their overlays. A part replaced by a compatible one (same keys and schemas) keeps them.
- **Composition is checked before it happens.** Slots, bindings and rule layers go through the SAT check above; an inconsistent composition is refused with the reason.
- **A composition can be proposed.** A recomposition is itself a suggestion: speculation previews it, and people keep or reject it.

### Agents as participants

Decision 26, third part. An agent is a view whose principal is of kind agent. Every rule can mention the kind; nothing else is special.

- **Read with a version.** `ui-tree` returns the commit it shows. `ui-act` takes the base commit (default: the agent's last read of that node), and so falls under the stale rules.
- **Results an agent can plan with.** Applied, or refused with the `explain` text and the current value. `(ui-changes-since commit)` answers "what changed since I looked" from the fact base, so an agent re-reads only that.
- **Intent first.** Before a task of several steps an agent claims the part with a stated purpose. People see "the agent is filling this form". Taking the claim over is how a person steers or stops it: the agent's next action is refused as displaced.
- **Suggest or act is decided by rules.** The proposed default rule set: an agent acts directly where no person is present in the part, and suggests where one is. Presence changes the answer while the agent works.
- **Several agents.** Their suggestions go through the same selection (SAT), and policy says whether one agent may keep another's.
- **Checkpoint per turn** (X12), with a restore command people and agents can run.
- **Agents assemble applications.** An agent proposes a composition from parts and slots; it is checked, previewed and kept or rejected like any suggestion.
- **MCP.** The lisp-mcp tools take the base commit and return results; `lisp-ui://{run}/changes` is the subscribable change resource.

### View-side logic in WebAssembly

Decision 26, fourth part. The stack has [wasm-protocol](wasm.md): WebAssembly written as Lisp forms and built with backquote, a validator, a writer of standard `.wasm` files that browsers load, and an interpreter in Lisp (`wasm-backend-lisp`) with fuel, a debugger and snapshots. The canvas-wasm demo already replaces a module in an open page from the REPL.

**WebAssembly is used only when needed** (user, 2026-12-24), "for example when UI is in browser". The default is none:
- A local worker is a Lisp program wherever Lisp can run next to the view: in the run's own process (native widgets, the headless backend), or in a Lisp process on the view's machine.
- A view whose link is fast needs no local logic at all: the run answers.
- WebAssembly comes in where neither holds. The standing case is a view in a browser, or in a system webview far from the run: no Lisp runs there, and a round trip per keystroke or per resize is too slow, or impossible while away.
- A slice adds a module only for a stated need of that kind. Nothing in the protocol requires an engine.

Decision 21 says logic next to a widget is a local worker: a small program with its own model. For a browser view, a WebAssembly module is the form that worker's program takes.

- **Rules can compile to it.** The rules a browser view must apply without a round trip are data in an analysable subset: `choose` alternatives (F12), enabled, visible and required states, command availability, rate rules (O12), offline rules, schema validation and input masks (O6, O7), outbox coalescing, the stale check against the last known state. A compiler from that rule data to WebAssembly forms gives the view its evaluator. The view stays thin: it runs a module it was handed.
- **The run stays the authority.** A module only anticipates. Every event is judged again by the run under the rules of this section. A view without a module behaves the same, with a round trip more.
- **The same module is tested headless.** The headless backend runs it on `wasm-backend-lisp`, deterministically and with fuel, so the offline and conflict scripts cover what a browser would do.
- **It is a sandbox, which recomposition needs.** A module with no imports can do nothing but compute. A part may bring its own view-side logic, and so may an agent, without being trusted with the page: what it can reach is exactly its imports, granted by policy.
- **It updates live.** A redefinition (the `redefined` message) recompiles the rules and replaces the module in attached views, as the demo does.
- **Where it runs.** In a browser or webview view, by the browser's engine. Never in a view that shares a process with the run. The wire contract's attach message says whether a view can run a module; the run sends one only to a view that can and that needs it.
- **Cost to check:** a strict content security policy needs `wasm-unsafe-eval` to compile a module; nothing else is loosened.

---

## Layout constraints

Decision 27. The solver is [optimize-protocol](optimize.md) (built: the protocol with its acceptance criteria, and the Cassowary, QP and OSQP backends). This section is **this brief's reading of how ui-protocol uses it, for review**; what slice UY builds of it is the [UY contract](#uy-contract) below, in a system of its own, `ui-layout`.

`stack` and `grid` stay, and cover most windows. Constraints are for what they cannot say: relations between nodes that are not siblings, priorities when space runs out, sizes that depend on content measured by the view.

- **A `constrained` container.** Its children are placed by constraints, not by order. Each child has four variables named by its key: `left`, `top`, `width`, `height`; the container has its own. Constraints are data on the container, in optimize-protocol's form:

```lisp
(constrained
  (list (tree … :key 'nav) (editor … :key 'main) (panel … :key 'side))
  :constraints '((= (left nav) 0)
                 (= (left main) (+ (right nav) 8))
                 (= (right side) (width :self))
                 (>= (width main) 400)
                 (:constraint equal-sides (= (width nav) (width side)) :strength :medium)
                 (:constraint nav-wide    (= (width nav) 240)          :strength :weak)))
```

- **Shorthands expand to constraints**: `right`, `bottom`, `center-x`, `center-y`, and helpers for the common cases (a row with gaps, equal widths, aligned edges, an aspect ratio). `stack` and `grid` themselves can be read as constraint sets, so the gallery can check one against the other.
- **Content sizes are view facts.** The view measures a node's natural, minimum and maximum size (text in its font, an image's size) and reports them, like the breakpoint and theme facts. They enter the problem as constraints with strengths: Auto Layout's content hugging and compression resistance.
- **Priorities are strengths.** Required constraints must hold. `:strong`, `:medium` and `:weak` give way in that order. This is where "if it does not fit, drop the equal widths first" is said.
- **An impossible layout is reported, not guessed.** The infeasible core names the constraints by node and attribute ("`main` at least 400, `nav` equal to 240, window 500 wide"). It goes to the gallery's lints, to the restart window in development, and to an agent as text. In a shipped app the last feasible layout stays and the failure is logged.
- **Rules produce constraints.** Which constraints apply depends on facts: the view class, a breakpoint, a mode, which parts are composed. With `optimize-protocol/logic` those are Datalog rules, and a changed fact adds and removes constraints in the solver's session. Responsive layout is then rules over view facts, not a second set of trees.
- **Recomposition.** A part brings its own constraints, over its own keys and the slot it fills. The composition check (SAT for slots and bindings) gains a feasibility check: do the parts' required constraints fit together at the view classes declared?
- **Agents.** An agent reads the constraints as data, proposes a change as a suggestion, and sees its preview by speculation. A layout an agent breaks is refused with the core.
- **Interaction.** Dragging a divider or resizing a window is one `suggest-value` and `update` on the session; the delta is the set of rectangles that moved.

**Who solves.** A constraint is meaning; where it is solved is the backend's business:
- A backend whose toolkit has a constraint layout hands the constraints to it.
- A backend with no layout of its own (the GPU drawing surface, the terminal, the headless backend) solves through optimize-protocol in the run or next to the view, and sets rectangles. The terminal backend already does this for the cells of a horizontal row ([U6 decision 6](#u6-contract-decisions)).
- The webview backend translates what CSS can say and solves the rest. Solving next to a browser view at resize speed is a case where a WebAssembly module may be needed; that is decided when measured.
- The headless backend always solves, so tests assert rectangles and cores on every platform.

### UY contract

**Contract (slice UY, 2026-12-25; written before the code, sealed when the solve started; built and published as ui-layout 0.1.0 the same day, see [As built](#uy-as-built-010)).** This subsection and the two after it are the UY contract ([cl-stack#1134](https://github.com/egao1980/cl-stack/issues/1134)): layout constraints as data, a `constrained` container, the problem handed to optimize-protocol, content sizes as view facts, the report of an impossible layout, sessions for resize and drag, the headless solve and two gallery programs. It is built on ui-protocol 0.8.0 ([UN](#un-contract): "What UY may assume") and optimize-protocol 0.4.0 ([optimize.md](optimize.md): the problem, strengths, cores, sessions, [acceptance](optimize.md)). What it decided is in [UY contract decisions](#uy-contract-decisions). The owner's words it answers: "we have sat / logic solver add linear / quadric programming / optimization to implement layout constraints and other similar problem solving (as protocol with backends)"; "use full power of Lisp, datalog, sat etc"; "steer towards recomposable dynamic applications and AI agent interaction".

Everything is in a new repository, `egao1980/ui-layout`, version 0.1.0. ui-protocol does not change. Only exported names of ui-protocol and optimize-protocol are used.

**Systems.**

| System | Package | Depends on | Holds |
|--------|---------|------------|-------|
| `ui-layout` | `ui-layout` (and `ui-layout/variables`, which only holds the variables' symbols) | ui-protocol 0.8.0, optimize-protocol 0.4.0, optimize-protocol/acceptance, optimize-backend-cassowary 0.1.0 | the grammar, the layout, the node, facts, solving, the report, sessions |
| `ui-layout/headless` | `ui-layout/headless` | ui-layout, ui-protocol/headless | the layouts of a headless run |
| `ui-layout/gallery` | `ui-layout/gallery` | ui-layout | two programs, their scripts and checks |
| `ui-layout/tests` | `ui-layout/tests` | the three above, optimize-backend-qp 0.1.0, optimize-backend-osqp 0.1.0, rove 0.15.1, rove-fixtures 0.1.2 | the Rove suites below |

The QP and OSQP backends are dependencies of the tests only: a backend is an argument, and a program that wants squared wishes loads the backend it names. No third-party dependency is added. Nothing optimize-protocol added after 0.4.0 is used.

**The grammar.** A layout's constraints are a list. Each is a *relation* or `(:constraint NAME RELATION [:strength S])`:

- A relation is optimize-protocol's: `(= A B)`, `(<= A B)`, `(>= A B)` over linear expressions (`+ - * /`, numbers). Numbers pass as written.
- Inside a relation, a list whose head is a symbol named `LEFT`, `TOP`, `WIDTH`, `HEIGHT`, `RIGHT`, `BOTTOM`, `CENTER-X` or `CENTER-Y` **in any package** is a *term* `(ATTRIBUTE SUBJECT)`. So constraints written in a program's package, read from a file or sent by an agent need no import. `ui-layout` exports the eight symbols.
- A subject is `:self` (the container) or a child's key. A key is a string, an integer, or a symbol that is not NIL and not `:self`. Its *text* is the string itself, the symbol's name, or the integer in decimal; `:self`'s text is `self`. Two subjects of one layout with the same text are refused.
- `left`, `top`, `width`, `height` are variables. The others are shorthands: `(right K)` is `(+ (left K) (width K))`, `(bottom K)` is `(+ (top K) (height K))`, `(center-x K)` is `(+ (left K) (/ (width K) 2))`, `(center-y K)` is `(+ (top K) (/ (height K) 2))`.
- NAME is a symbol that is not NIL and not a keyword, unique in the layout. A bare relation's id is its 0-based position in the list. `:strength` is optimize-protocol's: a level `:strong`, `:medium`, `:weak`, or `(LEVEL WEIGHT)`. No strength: required.

**Helpers** return lists of bare relations, as data, with `ui-layout`'s attribute symbols:

| Function | Result |
|----------|--------|
| `(row keys &key (gap 0) within)` | when WITHIN: `(= (left K1) (left WITHIN))`; for each neighbour pair `(= (left B) (+ (right A) GAP))`; when WITHIN: `(= (right Kn) (right WITHIN))`. No keys: NIL |
| `(column keys &key (gap 0) within)` | the same with `top` and `bottom` |
| `(align attribute keys)` | `(= (ATTRIBUTE Ki) (ATTRIBUTE K1))` for each key after the first. ATTRIBUTE is any of the eight, by name; else refused, `:attribute` |
| `(equal-widths keys)`, `(equal-heights keys)` | `(align 'width keys)`, `(align 'height keys)` |
| `(aspect key ratio)` | `((= (width KEY) (* RATIO (height KEY))))` |
| `(named prefix relations &key strength)` | each relation as `(:constraint PREFIX-i RELATION [:strength S])`, i from 0 in decimal, the name interned in PREFIX's package. PREFIX not a name: `:name`. An element that is already `(:constraint …)`: `:form` |

**The layout as data.** `(make-layout &key children constraints width height content violation)` → a `layout`. CHILDREN is the list of keys, in order. WIDTH and HEIGHT are the container's size: non-negative reals, read with `rational`. CONTENT is a list of `(KEY . plist)`, one entry per key, the plist over `:natural-width :min-width :max-width :natural-height :min-height :max-height` with non-negative reals. VIOLATION is optimize-protocol's `:violation` (NIL, `:absolute`, `:squared`, or `((LEVEL KIND) …)`). Readers: `layout-children`, `layout-constraints`, `layout-width`, `layout-height`, `layout-content`, `layout-violation`; constraints and content are returned as given. `(layout-with layout &key …the same keys)` → a new layout with the keys given replaced (a key given as NIL replaces), checked the same way; the layout given is not changed.

`make-layout` signals `layout-syntax-error` (slots `form`, the thing refused, and `reason`) with these reasons:

| Reason | When |
|--------|------|
| `:children` | not a list; a key that is not a key (`NIL`, `:self`, a list); a key twice; two keys with the same text |
| `:size` | a width or height that is missing, not a real, or negative |
| `:form` | constraints not a list; a constraint that is not a list; `(:constraint NAME)` with no relation; a relation that is not a list |
| `:name` | a name that is NIL, a keyword or not a symbol; a name twice |
| `:attribute` | a term that does not have exactly one argument |
| `:subject` | a term whose subject is not `:self` or a child (the `form` is the term) |
| `:content` | content not a list of `(KEY . plist)`; a key that is not a child or is there twice; an unknown kind; a value that is missing, not a real or negative |

What is left is optimize-protocol's to judge when the layout is made, and its `optimize-syntax-error` passes unchanged: a product of two terms, an unknown strength level, an unknown `:violation`, a symbol that is not a variable.

**The problem.** `(layout-variable attribute subject)` → the variable: a symbol named `TEXT.ATTRIBUTE` with the attribute in lower case (`nav.left`, `self.width`, `NAV.left` for the symbol `nav`), interned in `ui-layout/variables`. ATTRIBUTE is one of the four variables, by name (else `:attribute`); SUBJECT is a subject (else `:subject`). `(layout-content-id kind subject)` → the id of a content row, a symbol `TEXT.KIND` in the same package, KIND one of `:min-width :max-width :resist-width :hug-width :min-height :max-height :resist-height :hug-height` (else `:content`).

`(layout-problem layout)` → the plist `optimize-protocol:make-problem` takes, a pure function of the layout:

- `:variables`: for `:self`, then each child in order: `LEFT TOP (WIDTH :lower 0) (HEIGHT :lower 0)`.
- `:constraints`, in this order (*the problem's order*):
  1. `(:constraint :container-left (= self.left 0))`, `:container-top` likewise, `(:constraint :container-width (= self.width W))`, `(:constraint :container-height (= self.height H))`;
  2. the layout's constraints in order, each `(:constraint ID EXPANDED [:strength S])`, terms replaced by variables and shorthands by their expansion, nothing else rewritten;
  3. content rows, children in child order, per child in the order of the kinds above: `:min-…` is `(>= V N)` and `:max-…` is `(<= V N)`, both required; a natural size N is two rows, `resist` `(>= V N) :strength :strong` and `hug` `(<= V N) :strength :weak`.
- `:violation V`, only when the layout's is not NIL.

**The node.** `constrained` is a class and its constructor: `(constrained children &key constraints gap direction id attrs key enabled visible a11y tooltip context-menu busy drag on-drop)`. It is a subclass of ui-protocol's `stack` and takes the stack's arguments with the stack's checks, so a backend that does not know the class has a stack and the program still shows. `:constraints` is an ordinary prop, **first** in `node-props` and always present (NIL when there are none), before the stack's props and tails. `(constrained-constraints node)` reads it. Role `:group`, no actions: to an agent it is a group whose children have key paths. Every child has a key that is a subject key, and the keys make a layout's children (else `layout-syntax-error`, `:children`); the constraints are checked as `make-layout` checks them, at construction. The reconciler needs nothing new: equal constraints are no op, changed ones are one `(:set H :constraints NEW)`, constraints that go are `(:set H :constraints NIL)`.

`(node-layout node &key width height content violation)` → the layout of a `constrained` node (its children's keys, its constraints); another node is a `type-error`.

**Content sizes are view facts.** A view reports sizes with `ui-set-view-fact`; the names are strings, because a view fact's name is a constant. `(layout-fact-name key-path what)` → `"layout:PATH:WHAT"`, PATH as `ui-path-string` prints the key path, WHAT in lower case, one of `:width :height` (the container's size, on the container's path) and `:natural-width :natural-height :min-width :min-height :max-width :max-height` (on a child's path); another WHAT is refused, `:content`.

`(view-facts-layout constraints children key-path view-facts &key violation)` → a layout. VIEW-FACTS is a list of `(:view-fact VIEW NAME VALUE)` as `ui-view-facts` gives them for one view. Width and height are the container's two facts (one missing: `:size`). Content has an entry per child with at least one fact, children in child order, the kinds in the order `:natural-width :natural-height :min-width :min-height :max-width :max-height`. Other facts are not read.

**Solving.** `*layout-backend*` is an `optimize-backend-cassowary:cassowary-backend`: exact rationals, strengths, sessions. `(solve-layout layout &key (backend *layout-backend*) criteria)` → a `layout-result`:

1. the problem is made and solved on BACKEND with `optimize-protocol:solve`. A refusal of the backend (`optimize-unsupported`, with optimize-protocol's `use-backend` restart) passes unchanged: Cassowary refuses a squared level.
2. `:infeasible`: the report is made and `layout-infeasible` is signalled (below).
3. otherwise the solution is judged with `optimize-protocol/acceptance:accept` and CRITERIA, default `(layout-criteria layout)`. `optimize-not-accepted` and its restarts pass unchanged: `continue` takes the answer as it is, `use-value` another solution, `use-backend` solves again on another backend. The result holds what came out of that.

Readers: `layout-result-layout` (the layout that was solved), `layout-result-status` (the solution's), `layout-result-rectangles` → `((KEY LEFT TOP WIDTH HEIGHT) …)` in child order, relative to the container, the numbers read from the solution with `rational` (NIL when infeasible), `(layout-result-rectangle result key)` → `(LEFT TOP WIDTH HEIGHT)` or NIL, `layout-result-solution` (optimize-protocol's), `layout-result-judgement` (the acceptance judgement; NIL when infeasible), `layout-result-accepted-p`, `layout-result-report` (the report when infeasible, else NIL).

`(check-layout layout &key backend)` → NIL when the required constraints can hold, else the report. It signals nothing and judges nothing: the lint.

**Criteria: good enough for the purpose.** The owner: "On inexact optimization - have logical checker for "good enough""; "Usually numerical optimization engines optimise for a specific set of values to be maximum or minimum, they can give suboptimal solution but that solution can be still acceptable for original purpose of optimization"; "Criteria for coarseness should be relative to expected estimate". There is no numeric tolerance in ui-layout. `(layout-criteria layout &key (grid 1))` → `optimize-protocol/acceptance` criteria, as data: `*default-criteria*` extended with the one fact `(:accuracy-limit L)`, `L = GRID / (2 · max(1, width, height))`. The expected estimate of a layout is its container: an answer is too coarse when its stated relative accuracy, over the container's extent, could move an edge by half a grid step. GRID is a positive real (else `:size`). A program states another purpose by passing its own criteria (more facts and rules through `extend-criteria`). The judgement is part of the result, with optimize-protocol's facts and explanation.

`(pixel-rectangles rectangles &key (grid 1))` → the rectangles on the grid: each edge (left, top, left + width, top + height) is rounded to the nearest multiple of GRID with `cl:round`, and the width and height are the differences. Neighbours that touched still touch.

**The report.** A `layout-report` is why the required constraints cannot hold: an irreducible core from `optimize-protocol:infeasible-core`, put in the problem's order (container rows, constraints, content rows, then variable bounds in the order of the variables), so one layout gives one report whatever found the core.

- `(layout-report-layout report)`, `(layout-report-ids report)` → the ids: `:container-width`, a name, a position, a content id, or `(:lower VARIABLE)` for a bound, as optimize-protocol names it.
- `(layout-report-core report)` → one plist per id: `(:id ID :kind KIND :constraint FORM :mentions TERMS)`. KIND is `:container`, `:constraint`, `:content` or `:bound`. FORM is in the grammar, over subjects: the relation as written for a constraint; `(= (width :self) 500)` for a container row; `(>= (width K) N)` or `(<= …)` for a content row; `(>= (width K) 0)` for a bound. TERMS are the terms of FORM in order of first appearance, each once, shorthands as written, with `ui-layout`'s attribute symbol.
- `(layout-report-text report)` → the text for a person and an agent: the line `infeasible layout: N constraints cannot hold together` (`1 constraint`), then per entry two spaces, the id, `: `, the form. Symbols print in lower case without a package, keywords with their colon, strings in double quotes, lists in parentheses with single spaces. Lines are separated by a newline; no newline at the end.

```
infeasible layout: 4 constraints cannot hold together
  :container-width: (= (width :self) 500)
  main-min: (>= (width "main") 400)
  nav-fixed: (= (width "nav") 240)
  2: (<= (+ (width "nav") (width "main")) (width :self))
```

**Conditions and restarts.** `layout-error` (an `error`) is the parent. `layout-syntax-error` has `layout-syntax-error-form` and `layout-syntax-error-reason`. `layout-infeasible` has `layout-infeasible-report`, and its printed report is the report's text. Conditions of optimize-protocol pass unchanged.

`solve-layout` signals `layout-infeasible` with three restarts:

| Restart | Does |
|---------|------|
| `continue` | returns a result with status `:infeasible`, no rectangles, the report |
| `use-value` LAYOUT | solves that layout instead |
| `remove-constraints` NAMES | solves the layout without the constraints named: names, and positions for bare relations. A name the layout does not have is ignored. `(remove-constraints names &optional condition)` invokes it |

A layout that is still infeasible signals again. Nothing is guessed: no rectangle comes out of an infeasible layout.

**Sessions.** A session keeps a layout solved while it changes. `(make-layout-session layout &key (backend *layout-backend*))` → a `layout-session`; it does not solve. A backend that refuses the problem refuses here. Changes are cheap and do not solve; `update-layout` solves.

| Function | Does |
|----------|------|
| `(layout-session-layout s)` | the layout as it stands |
| `(layout-resize s width height)` → T | the container's size |
| `(layout-add-constraint s constraint)` → the name | adds `(:constraint NAME RELATION [:strength S])` after the others. A bare relation: `:form`. A name in use: `:name`. Checked like `make-layout` |
| `(layout-remove-constraint s name)` → T | removes by name. No such name, or a position: `:name` |
| `(layout-suggest s attribute subject value &optional (strength :strong))` → the value as a rational | a wish for a variable (`left top width height`; a shorthand: `:attribute`; an unknown subject: `:subject`), optimize-protocol's edit variable. A later wish for the same variable replaces the value |
| `(layout-end-suggestion s attribute subject)` → T, or NIL when there was none | ends the wish |
| `(layout-session-suggestions s)` | `((ATTRIBUTE SUBJECT VALUE STRENGTH) …)` in the order first suggested |
| `(layout-session-follow s layout)` → T | the session's layout becomes LAYOUT, by changes to the solver's session: constraints, content rows and variables that went are removed, new ones added. Wishes on a child that left are dropped, and so is its rectangle. A different `:violation`: refused, `:violation` |
| `(update-layout s)` → delta, status | solves. The delta is `((KEY OLD NEW) …)` in child order, only the rectangles that changed since the last feasible update; OLD is NIL for a child that had none |
| `(layout-session-status s)`, `(layout-session-rectangles s)`, `(layout-session-report s)` | the last status (NIL before the first update), the rectangles of the last feasible update, the report of the last update when it was infeasible |

A change that is refused leaves the session as it was. An update that cannot hold stores the report, sets the status `:infeasible`, **keeps the rectangles** of the last layout that worked and signals `layout-infeasible` with `continue` (returns NIL and `:infeasible`) and `remove-constraints` (removes them from the session's layout and updates again). Once the conflict is gone the session works again, and its delta is against the rectangles kept. A session on a backend without sessions of its own gives the same answers. A session's answers are not judged: sessions are for the exact default backend (decision 9).

**The headless solve.** `ui-layout/headless` makes rectangles and cores assertable in every test, on every platform. `(headless-layout run key-path &key (view :display) violation)` → the layout of the `constrained` node mounted at KEY-PATH in a headless run: its constraints prop, its children's keys, the sizes from the view's facts. No such node, or not a `constrained` one: `layout-syntax-error`, `:node`. `(headless-rectangles run &key (view :display) (backend *layout-backend*))` → `((KEY-PATH LEFT TOP WIDTH HEIGHT) …)` for the children of every `constrained` container of the run: containers in tree order, each one's children in child order, rectangles relative to their container. A `constrained` container that is a child of another takes its width and height from its solved rectangle, not from facts. `layout-infeasible` passes with `solve-layout`'s restarts; after `continue` that container contributes no rectangles.

**Gallery.** `ui-layout/gallery`: `(layout-gallery-names)` → `(:workbench :dialog)`; `(layout-gallery-program name)` → a program for `make-headless-ui`; `(layout-gallery-script name)` and `(layout-gallery-checks name)` → fresh lists. An unknown name is an error. A script step is `(:fire KEY-PATH EVENT . PAYLOAD)` or `(:view-fact NAME VALUE)` (the display reports a fact). A check is ui-protocol/gallery's `(:prop KEY-PATH PROP VALUE)`, `(:children KEY-PATH KEYS)`, `(:quit-p BOOLEAN)`, or `(:rectangles RECTANGLES)` (what `headless-rectangles` gives) or `(:infeasible KEY-PATH IDS)` (solving that container is refused with a report of those ids).

- **`:workbench`**: the example at the head of this section as a program. Window `"main"` > stack `"tools"` (slider `"nav-size"`, whose `:change` sets the wished width of the navigation, 240 at the start; button `"toggle-side"`, whose `:click` shows and hides the side panel) and constrained `"work"` with texts `"nav"`, `"editor"` and, while shown, `"side"`. Constraints: `(row keys :gap 8 :within :self)`, each child's `top` and `bottom` equal to the container's, `(>= (width "editor") 400)`, `equal-sides` `(= (width "nav") (width "side"))` at `:medium` while the side panel shows, `nav-wide` `(= (width "nav") WISH)` at `:weak`. Script: the facts width 1000 and height 600 of `("main" "work")`; fire `nav-size` `:change` 300; the fact width 700; fire `toggle-side` `:click`. Checks: the children of `("main" "work")` are `("nav" "editor")`; `nav-size`'s `:value` is 300; `(:rectangles ((("main" "work" "nav") 0 0 292 600) (("main" "work" "editor") 300 0 400 600)))`; `(:quit-p nil)`.
- **`:dialog`**: content sizes and an impossible layout. Window `"main"` > constrained `"form"` with text `"label"`, text input `"field"` (its `:change` sets the value), buttons `"ok"` and `"cancel"`. Constraints, in order: `(= (left "label") 12)`, `(= (top "label") 12)`, `(= (left "field") (+ (right "label") 8))`, `(= (right "field") (- (width :self) 12))`, `(= (center-y "field") (center-y "label"))`, `(= (right "ok") (- (width :self) 12))`, `(= (bottom "ok") (- (height :self) 12))`, `(= (right "cancel") (- (left "ok") 8))`, `(= (top "cancel") (top "ok"))`, and `same-buttons` `(= (width "cancel") (width "ok"))` at `:medium`. Script: the facts of `("main" "form")` width 320, height 160; label natural-width 40, min-width 40, natural-height 16; field min-width 120, natural-height 24; ok natural-width 60, natural-height 28; cancel natural-width 80, natural-height 28; fire `field` `:change` `"Ada"`; the fact width 180. Checks: `field`'s `:value` is `"Ada"`; `(:infeasible ("main" "form") (:container-width 0 2 3 label.min-width field.min-width))` (the two content ids); `(:quit-p nil)`. At 320 wide the rectangles are label `(12 12 40 16)`, field `(60 8 248 24)`, ok `(228 120 80 28)`, cancel `(140 120 80 28)`.

**What the backends get.** Stated, not built in UY. A backend that knows `constrained` reads the `:constraints` prop from the `:create` and `:set` ops it already receives, reports the container's size and its children's content sizes as the view facts above, keeps a `layout-session` per container (`layout-session-follow` after a commit or a fact, `update-layout`, then set the rectangles of the delta), and on `layout-infeasible` keeps the last rectangles and logs the report's text. A backend that does not know the class lays it out as the stack it is. A toolkit with a constraint layout of its own may translate the constraints instead; the report still comes from `check-layout`.

**The seam for rules (OP4).** `logic-protocol/optimize` (logic-protocol 0.9.0) was published while this contract was being written, and this slice does not use it. Its seam is here: constraints are data with names, a session adds and removes them by name, and a layout is followed by changes. Rules that derive "which constraints apply" from facts then drive `layout-add-constraint`, `layout-remove-constraint` and `layout-session-follow`; nothing in ui-layout has to change.

### UY contract decisions

Decided by the UY contract; for the owner's review. Rows marked *lane* are the lane's reading of the roadmap and this section, taken by the coordinator before the contract was written.

| # | Decision | Instead of / why |
|---|----------|------------------|
| 1 | *lane.* The home is a new system and repository, `ui-layout`, not a ui-protocol minor | ui-protocol stays free of a solver and of optimize-protocol; another lane holds ui-protocol; a program that uses no constraints loads nothing |
| 2 | *lane.* Constraints are data; the problem is a pure function of the layout, as data (`layout-problem`) | A program, a file, a rule and an agent write, read and diff the same lists; tests pin the problem as a golden plist |
| 3 | Attributes are recognised by name in any package | Importing eight symbols into every program, and into what an agent sends, to say `(left "nav")` |
| 4 | Variables and content ids are symbols `text.attribute` in a package of their own | optimize-protocol's ids and acceptance facts must be constants; a string key and a symbol key both get a readable name in cores and judgements |
| 5 | `constrained` is a subclass of `stack`, and `:constraints` is an ordinary prop, first and always present | A new class unknown to every backend would show nothing; an extension prop that is absent at its default cannot be declared from outside ui-protocol (below) |
| 6 | Children of a `constrained` container must be keyed | Constraints name children; a position is not a name that survives a change |
| 7 | *lane.* Content sizes are view facts under string names `layout:PATH:WHAT`, with strengths: minimum and maximum required, natural resisted at `:strong` and hugged at `:weak` | A view fact's name and value are constants, so the subject is in the name; Auto Layout's defaults, where a medium wish may stretch a node and may not squeeze it |
| 8 | *lane.* The default backend is Cassowary: exact, absolute violations; squared wishes name a QP backend | Exact rationals make golden rectangles and unique cores; least squares is asked for, with `:violation`, and the backend is an argument. Minimal dependencies: QP and OSQP are test dependencies |
| 9 | *lane.* An inexact answer is accepted by `optimize-protocol/acceptance` criteria exported as data (`layout-criteria`); the judgement is in the result. Sessions are not judged | No tolerance in ui-layout. The coarseness limit is relative to the container, the expected estimate. A session's edit rows have ids that are not constants, so its answers cannot be judged yet; sessions are for the exact backend |
| 10 | *lane.* An impossible layout is a condition with restarts and a report, and a session keeps the last rectangles that worked | "Reported, not guessed". `continue`, `use-value` and `remove-constraints` are what the development window, a lint and an agent each need |
| 11 | The report is in the problem's order, as data and as one text | A one-shot solve and a session find the same core in different orders; one text serves the log, the gallery's lint and an agent |
| 12 | The headless solve is a system of this repository over `ui-snapshot` and view facts; the headless backend is not changed | The same reason as 1. Rectangles and cores are asserted on every platform all the same |
| 13 | The gallery is this repository's, with two more kinds of step and check | ui-protocol/gallery's tables cannot be extended from outside |
| 14 | *lane.* The seam for rules is add and remove by name and `layout-session-follow` | OP4 is not used in this slice (it was published after the tests were written); what it will drive exists and is tested |
| 15 | Positions are the ids of bare relations; only named constraints are added to and removed from a session | optimize-protocol's rule for ids; a position does not survive an insertion |

**Deferred.** The feasibility check of a composition (SAT for slots, then the parts' required constraints at the declared view classes). Agent suggestions with a speculative preview. Rules that produce constraints (OP4). Constraints between nodes of different containers. Backends: handing the constraints to a toolkit's own constraint layout, the webview translation to CSS, a WebAssembly solver next to a browser view ("use webassembly when needed only", "for example when UI is in browser": when measured). `stack` and `grid` read as constraint sets. Judged sessions.

**ui-protocol would have to add**, for a later slice (nothing here is worked around, and no test depends on it): a public way for a class outside ui-protocol to declare an extension prop with a default; a public reader of a mounted node's props by key path on any run (the headless snapshot is the only one); an agent-state generic, so an agent's tree can carry "constrained, N constraints"; view facts with a subject, so sizes need no names built from paths.

### Tests (slice UY)

Headless and exact unless said; every expected rectangle is worked out by hand in the test's comments. Layouts in tests are fully determined (one optimum) and their cores are unique.

| Suite | Checks |
|-------|--------|
| `grammar-test` | each helper's expansion; variable and content-id names; the layout's readers, defaults and `layout-with`; the golden problem; each shorthand's expansion; content rows in order; every refusal reason; what optimize-protocol refuses |
| `node-test` | `constrained` is a stack; props in order; golden reconcile ops (create, no change, changed, gone); a headless run, the agent tree and text, one `:set` on a commit; the refusals; `node-layout` |
| `solve-test` | the default backend; strengths give way in order as the container narrows; a level beats every weaker one, weights inside a level; shorthands as geometry; the result's readers; an exact answer is judged and accepted; the backend as an argument and as the default; an empty layout; `pixel-rectangles` |
| `content-test` | natural, minimum and maximum widths against wishes of each strength; heights; a dialog placed by content sizes; a minimum that does not fit |
| `infeasible-test` | `check-layout`; the report as data and as text, for each kind of row; the condition and its restarts; `continue`, `use-value`, `remove-constraints` by name and by position; removing what does not help signals again |
| `session-test` | no solve before the first update; deltas of a resize and a drag; a wish's strength; add and remove by name; the refusals leave the session unchanged; an infeasible update keeps the rectangles and recovers; `remove-constraints` in a session; following a layout as children and content sizes come and go; a session on the QP backend |
| `squared-test` | QP, exact: squared wishes share the space evenly, by weight, and per level; Cassowary refuses a squared level and `use-backend` passes through; a squared session |
| `acceptance-test` | OSQP, in doubles: `layout-criteria` as data; an answer accepted for the pixel grid and equal to the exact one on it; an answer refused for a grid finer than its accuracy, with `continue`, `use-backend` and `use-value`; criteria of the caller's |
| `headless-test` | fact names; a layout from view facts; a run's layout and rectangles as facts and commits change; an infeasible run; a nested container; a session that follows a run |
| `gallery-test` | the names; both programs hold their checks after their scripts; scripts are data; the workbench's and the dialog's rectangles, the dialog's core and its text |
| `review-test` | added after the verdict by a second review: a refused wish leaves the session as it was (a first wish, and one of another strength); a session's rectangles, a wish's strength and a report's forms are not shared with the caller |

### UY as built (0.1.0)

Published as `ui-layout` 0.1.0 on 2026-12-25 ([ui-layout#1](https://github.com/egao1980/ui-layout/pull/1)), with the systems `ui-layout`, `ui-layout/headless` and `ui-layout/gallery`; 206 tests (201 of the contract, 5 added by the second review). Built as a team-solve run: the contract (this text, stubs and failing tests) was committed and sealed first; no contract test changed between the seal and the release. Demo: [`cl-stack-demos/harness/ui-layout`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-layout) (a layout as data and its problem, the exact solve with strengths giving way, content sizes, the report and each restart, a session, squared wishes on the exact QP backend and through OSQP with the acceptance verdict and the `use-backend` fallback, a headless run with the agent's tree).

- **Where the code lives.** Its own repository, not a ui-protocol minor as the issue asked: ui-protocol had another writer when the contract was written, and layout is a consumer of ui-protocol's and optimize-protocol's public interfaces. ui-protocol was not changed; what it would have to add is [ui-protocol#47](https://github.com/egao1980/ui-protocol/issues/47).
- **Design chosen.** One ordered list of rows per layout, as plain read-only data; the problem plist, the report and the session's diff are projections of it. A session keeps its own state (layout, wishes, last rectangles, status, report) and has one mutator that diffs two layouts' rows against optimize-protocol's session and undoes its changes on a non-local exit; resize, add, remove, follow and the session's `remove-constraints` all go through it. `constrained` is made with ui-protocol's `stack` constructor and `change-class`, with a `node-props` method that puts `:constraints` first. `solve-layout` binds no handler, so optimize-protocol's conditions and restarts pass unchanged.
- **OP4.** `logic-protocol/optimize` (logic-protocol 0.9.0) was published during the run and is not used. The seam (constraints by name, `layout-session-follow`) is built and tested; rules that produce constraints are [ui-layout#2](https://github.com/egao1980/ui-layout/issues/2).
- **Found by the reviews and fixed before the release** (each pinned in the tests or tried in an image): `:criteria nil` was passed on to `accept` instead of meaning the default; `layout-problem`, a session's rectangles and deltas, a wish's strength and a report's forms shared structure with the layout or the caller (one write to a report entry changed every layout made afterwards in the image); a wish whose value optimize-protocol refuses left an edit variable behind, so later wishes for that variable were refused; `remove-constraints` with a name instead of a list is now a `type-error` naming the argument.
- **Readings where the contract was silent** (the lane's):
  - `layout-syntax-error-form`: for `:violation` the new layout's violation, for `:node` the key path, for a name used twice the name, for a content entry the entry. A content plist that states one size twice is refused, `:content`.
  - `(remove-constraints names)` with no such restart active returns NIL, as `cl:use-value` does.
  - `update-layout` on a status that is neither feasible nor `:infeasible` returns NIL and the status and keeps the rectangles.
  - Headless: a container whose parent container was answered by `continue` contributes no rectangles, and neither do its child containers. A `constrained` container under a plain node under another `constrained` one reads its own size facts.
  - `layout-suggest` and `layout-end-suggestion` refuse a subject that is not in the session's layout (`:subject`), also after a follow dropped its wish.
  - An infinite or NaN float as a size is an arithmetic error from `rational`, not `:size`. A constraint name equal to a content row's id is optimize-protocol's "id used twice".
  - A layout with several irreducible cores gives the one its backend found; "one layout gives one report" holds for a unique core.
  - `layout-result-rectangles` answers the result's own list; a session's and a report's data are fresh.
- **Dependencies.** `ui-layout/headless` depends on `ui-protocol/headless` without a floor: the secondary systems of ui-protocol state no version ([ui-protocol#48](https://github.com/egao1980/ui-protocol/issues/48)). View facts take no float, so a view reports rational sizes.
- **Verification.** 206 tests with `cl-repo test` in a fresh process on SBCL 2.6.11, Windows x86-64, on the newest published dependencies (ui-protocol 0.9.0, optimize-protocol 0.6.0); the suite also passed in a fresh image on the floors (ui-protocol 0.8.0, optimize-protocol 0.4.0). OSQP's native library loaded. **No CI test leg ran** (the test workflows are disabled by the owner): Linux, macOS and other Lisps were never run. Not measured: solve times of layouts through ui-layout (optimize.md has the backends' own numbers).
- **The backends**: each has its issue for the `constrained` container ([ui-backend-webview#9](https://github.com/egao1980/ui-backend-webview/issues/9), [ui-backend-iup#6](https://github.com/egao1980/ui-backend-iup/issues/6), [ui-backend-tui#7](https://github.com/egao1980/ui-backend-tui/issues/7)); the terminal lays it out since `ui-backend-tui` 0.7.0 ([how](#text-chords-the-end-of-the-loop-and-constraints-in-a-terminal)) and IUP since `ui-backend-iup` 0.6.0 ([how](#carets-constraints-and-the-wider-vocabulary-in-iup)); a backend without it shows it as a stack. What was deferred is [ui-layout#3](https://github.com/egao1980/ui-layout/issues/3).

Open for the owner: the home (a repository of its own, or folded into ui-protocol now that it has no writer); the default strengths of content sizes (natural resisted at `:strong`, hugged at `:weak`); the purpose stated by `layout-criteria` (an accuracy limit of half a grid step over the container's extent).

### UY2 contract (ui-layout 0.2.0)

**Contract (slice UY2, 2026-12-25; written before the code).** What a backend with no layout of its own needs from ui-layout: [ui-layout#5](https://github.com/egao1980/ui-layout/issues/5), all six points. The first consumer is the native-free widget core of the [self-drawn backend](#self-drawn-backend-on-impeller-ui) (its decision 10). It has a node tree, a text measurer as a function and a theme's numbers, and needs every rectangle of a window, followed through changes. Everything here is an addition to the [UY contract](#uy-contract): its API, problems, reports and tests hold unchanged, except that three things it refused are now accepted (`:natural` as a size, a positional key, the preferred content sizes). The solver is still optimize-protocol's; ui-layout still knows no theme, renderer or toolkit; ui-protocol does not change.

| Point of the issue | Answer |
|---|---|
| 1. Containers as constraint sets | `stack-constraints`, `grid-constraints`, `split-constraints`, `frame-constraints`, `tabs-constraints`, `form-constraints` |
| 2. Children without keys | ui-protocol's effective key `(CLASS POSITION)` is a subject |
| 3. Height that depends on width | A box with `:measured`, and a tree that lays out widths first and heights after |
| 4. Unbounded in one direction | `:natural` as the width or height of a layout; `:scroll` on a box |
| 5. Nested containers, natural sizes upward | `layout-tree`: what a box reports |
| 6. Window coordinates | `layout-tree-rectangles`, on whole units |

**One layout.** `make-layout`, `layout-with`, `layout-resize` and `node-layout` take these in addition.

- *Natural size.* `:width` or `:height` may be `:natural`: the container is not bounded in that direction and is as small as its contents allow. The container's row is then `(:constraint :container-width (<= self.width 0) :strength (:weak 1/1000))` in place of the equality (likewise the height): a wish weaker than any a program writes without a weight, and never part of a core. The readers answer `:natural`. `layout-criteria` counts a `:natural` size as 0.
- `(layout-result-size result)` → `(WIDTH HEIGHT)` of the container as solved, rationals; NIL when infeasible. `(layout-session-size session)` → the same after the last feasible update; NIL before the first.
- *Preferred sizes.* Two more content sizes, `:preferred-width` and `:preferred-height`, for what may give way and may grow (a wrapping text, a scrolling pane, the child that fills). A preferred size N is two rows: `prefer` `(>= V N) :strength :medium` and `ease` `(<= V N) :strength (:weak 1/1000)`. Their ids are `(layout-content-id :prefer-width K)`, `:ease-width`, `:prefer-height`, `:ease-height`; in the problem they follow the `hug` row of their direction. So a preferred size gives way before a natural one, and takes what is left over before a natural one does. Natural and preferred in one direction for one key: refused, `:content`.
- *Positional keys.* `(SYMBOL INTEGER)`, SYMBOL neither NIL nor a keyword, INTEGER not negative, is a key and a subject: the effective key ui-protocol gives a child without one, such as `(stack-ui:text 0)`. Its text is `NAME#INTEGER` (`TEXT#0.left`). Any other list is refused as before.

**Containers as constraint sets.** Each function takes keys and numbers and returns a fresh list of constraints in the grammar, relative to `:self`, for `make-layout`, a box or a `constrained` node. Equal arguments give `equal` lists. Gaps and paddings are arguments, 0 when not given.

- PADDING is a non-negative real, `(VERTICAL HORIZONTAL)` or `(TOP RIGHT BOTTOM LEFT)`.
- NAME prefixes the names of the constraints that have a strength: `NAME-0`, `NAME-1`, … interned in NAME's package, as `named` does. The defaults are symbols of ui-layout, so two sets of one kind in one layout need two names.

| Function | Geometry |
|---|---|
| `(stack-constraints keys &key (direction :vertical) (gap 0) (padding 0) (align :stretch) fill name)` | Keys one after another, GAP between them, inside the padding. Across: `:stretch` (both edges), `:start`, `:center`, `:end`. What is left over stays at the end, unless FILL names the key that takes it; the last key then ends at the padding |
| `(grid-constraints keys &key (columns 1) (gap 0) (row-gap gap) (padding 0) name)` | Row by row in COLUMNS equal columns that share the width, however many keys there are. A row is as high as its highest cell, and its cells are stretched to it |
| `(split-constraints first second &key (direction :horizontal) (position 50) (divider 0) name)` | FIRST gets POSITION percent (0 to 100) of the size without the divider, SECOND the rest. Natural sizes do not move the divider; required minima do |
| `(frame-constraints body &key header footer (gap 0) (padding 0) name)` | A card's, a fieldset's, a dialog's inside: HEADER on top, FOOTER at the bottom, BODY fills the rest. Each is one key; HEADER and FOOTER may be NIL |
| `(tabs-constraints tabs pane &key (gap 0) (tab-gap 0) (padding 0) name)` | TABS (a list of keys) left to right with TAB-GAP, all as high as the highest; PANE (one key) GAP below, to the end. No tabs: the pane alone |
| `(form-constraints rows &key (column-gap 0) (row-gap 0) (padding 0) name)` | A row is `(LABEL FIELD)`, `(NIL FIELD)` (the field stays in the field column) or `(KEY)` (across both columns). The label column is as wide as its widest label and no wider; the fields share what is left; a row's cells are equally high |

No keys (no rows): NIL.

*When space runs out* the required rows hold (order, gaps, padding, minima). Of the sizes, preferred ones give way first, then natural ones; among equals the last key gives way first and a FILL key last. A key with neither a natural nor a preferred size has size 0 unless it fills. What must not be squeezed gets a minimum. The key that fills should have a preferred size, or none.

Refusals (`layout-syntax-error`): `:gap` (gap, row gap, tab gap, column gap, divider: not a non-negative real, so a token such as `:m` is refused, never guessed), `:padding`, `:direction`, `:align`, `:columns` (not a positive integer), `:position`, `:row`, `:name`, and `:subject` for a FILL that is not among the keys.

**Boxes.** A *box* is one node of a described tree: read-only data.

`(box key &key children constraints content measured flexible scroll)` → a box. Readers: `box-key box-children box-constraints box-content box-measured box-flexible box-scroll`.

- KEY is a subject key, or NIL. `(box-keys boxes)` → the keys the boxes have as siblings: their own, or `(ui-layout:box POSITION)` for one without. These are the keys the constraints use, and the root is named by the same rule.
- CHILDREN are boxes, CONSTRAINTS their layout, checked as `make-layout` checks them. `:self` is the box.
- CONTENT is a plist of content sizes (0.1.0's six and the two preferred ones). What is stated takes the place of what would be computed.
- MEASURED is a datum for the tree's measurer (a string, or a list of text and style: compared with `equal`). It is for a leaf: with children, constraints or scroll it is refused, `:measured`. NIL: nothing to measure.
- FLEXIBLE is NIL, `:width`, `:height` or `:both`: in that direction the box reports a preferred size, not a natural one. Give it to the box that fills.
- SCROLL is NIL, `:vertical`, `:horizontal` or `:both`: see "Scrolling" below.

Refusals: `:key`, `:children`, `:flexible`, `:scroll`, `:measured`, and `make-layout`'s for the rest.

**The tree.** `(make-layout-tree box &key (width :natural) (height :natural) measure (grid 1) (backend *layout-backend*))` → a `layout-tree`: BOX in a window of WIDTH by HEIGHT, each a non-negative real or `:natural` (a window that opens at its contents' size). It does not solve. A measured box and no MEASURE: `:measure`. A bad size or GRID: `:size`.

| Function | Does |
|---|---|
| `(update-layout-tree tree)` → delta, status | lays out. The delta is `((PATH OLD NEW) …)` in tree order, only the rectangles that changed since the last feasible update; OLD is NIL for a path that had none. A path that is gone is not in it |
| `(layout-tree-rectangles tree)` | `((PATH LEFT TOP WIDTH HEIGHT) …)` for every box, the root included, in tree order (a parent before its children, children in order), in **window coordinates**: the root is at 0, 0. NIL before the first feasible update |
| `(layout-tree-rectangle tree path)` | `(LEFT TOP WIDTH HEIGHT)`, or NIL |
| `(layout-tree-follow tree box)` → T | the tree lays out BOX from the next update on. It need not share anything with the old one: boxes are compared by what they say |
| `(layout-tree-resize tree width height)` → T | the window's size |
| `(layout-tree-scroll tree path x y)` → T, `(layout-tree-offset tree path)` → `(X Y)` or NIL | a scrolling box's offset |
| `(layout-tree-extent tree path)` | `(WIDTH HEIGHT)` of a scrolling box's content after the last feasible update, for a scroll bar; NIL for any other box |
| `(layout-tree-box tree)`, `(layout-tree-status tree)`, `(layout-tree-report tree)` | the box; the last status, NIL before the first update; the report and, as a second value, the path of its container, when the last update was infeasible |

A PATH is the list of keys from the root, so for boxes made with ui-protocol's effective keys it is the node's key path. A change that is refused changes nothing. Every list answered is the caller's own.

**What a box reports** to the container it is in, per direction. A stated size of the same kind replaces a computed one.

| Box | Size | Minimum |
|---|---|---|
| leaf with CONTENT | as stated; nothing stated is a natural size of 0 | as stated |
| leaf with MEASURED | width: what the measurer answers for no width, *preferred* (it can wrap). Height: natural, at the width it gets | as stated |
| container | the natural size its constraints give over what its children report; the height at the width it gets | the smallest size at which its **required** constraints and its children's minima hold; wishes have no part in it |
| any, in a FLEXIBLE direction | the same size, *preferred* | the same |
| scrolling, in its direction | its content's natural size, *preferred* | none |

The root's `:natural` size is its reported size, not below its minimum and not above its maximum.

**Height that depends on width.** MEASURE is a function `(DATUM WIDTH)` → width, height, called with a box's datum. WIDTH is NIL (no bound: one line) or a non-negative real. Both answers must be non-negative reals (else `:measure`); a condition it signals passes, and the tree stays as it was. A container is laid out in this order:

1. *Widths.* Its layout is solved with its width and `:natural` height, over the children's widths and those heights that are stated in CONTENT. That gives each child's width.
2. *Heights.* Each child reports its height at that width: a leaf by measuring, a container by these same steps.
3. *Places.* The layout is solved with all sizes, at the container's width and height.

So text is measured at the width step 1 gave it. Only constraints that tie a width to a height can move a width in step 3; the text is not measured again for it. The functions above have no such constraint.

*Example.* A character is 10 wide, a line 20 high. Window 120 by 300, a stack with padding 10 of a card (a stack with padding 5 around a text of 20 characters) and a button of 60 by 28. The text gets 120 − 20 − 10 = 90, nine characters a line, three lines: text `(15 15 90 60)`, card `(10 10 100 70)`, button top 80. At 240 wide the text is one line: `(15 15 210 20)`, card `(10 10 220 30)`, button top 40.

**Scrolling.** In a scrolling direction a box's content is laid out at its natural size there, not at the viewport's; the box's own rectangle is the viewport. In the other direction the content has the viewport's size. The box's constraints are over the content: `:self` is the extent. The offset is view state: `(0 0)` at first, kept while the box at that path scrolls, dropped with it. It is subtracted from the content's positions as given, never clamped (a view may overshoot). Rectangles are not clipped: a consumer intersects with the viewports above. Refusals: `:scroll` (no scrolling box at the path), `:offset` (not reals).

*Example.* A window of 100 by 100, a stack of a vertical scroll that fills (three rows of 120 by 50) and a status line of 20. The scroll is `(0 0 100 80)`, the rows are at 0, 50 and 100, each 100 wide, the extent is `(100 150)`, the status line `(0 80 100 20)`. Scrolled by 30, the rows are at −30, 20 and 70.

**Whole pixels.** With GRID (default 1, one unit) every number of every rectangle is a multiple of it. A device with a scale factor S takes `:grid (/ S)` and gets whole physical pixels: 2/3 at 150 percent. NIL: exact rationals. Three rules make it safe:

1. Layout is exact inside; only the answer is rounded. **Each edge is rounded in window coordinates**, half up: `(* G (floor (+ (/ EDGE G) 1/2)))`; a width is the difference of two rounded edges. Two edges at one place round to one place, also in different containers, so what touched still touches: no gap and no overlap.
2. Every size that is reported (stated, measured, a container's) is first rounded **up** to the grid, so a text of 40.3 gets 41.
3. Text is measured at its width rounded **down**. So a box that is laid out at its reported size is drawn at that size, and no text is drawn narrower than the width it was measured at.

`pixel-rectangles` is unchanged; it rounds half to even, by which a box 1 wide at 3/2 would be 0 wide. *Example.* Three equal columns in 100: edges at 0, 33 1/3, 66 2/3, 100, rectangles `(0 33)`, `(33 34)`, `(67 33)` as left and width, and a text in the first measured at 33.

**Changes.** What did not change is not done again:

- During one update no datum is measured twice at one width for a box, and a pair measured in the update before is not measured again.
- A container is solved again only when its constraints, its children's keys, what its children report or its size changed. An update with no change, an update after following an equal tree and an update after a scroll solve nothing and measure nothing.

How the solver is used for that (a session per container, answers kept by their inputs, one direction at a time) is the implementation's. A closed-form placement beside the solver is not: that would be a second solver.

**An impossible tree.** `layout-tree-infeasible` is a `layout-infeasible` with `layout-tree-infeasible-path`, the path of the container whose required constraints cannot hold; its report is that container's layout's. It prints as the line `container (…)` with the path, then the report's text:

```
container ("w" "card")
infeasible layout: 2 constraints cannot hold together
  big: (>= (width "a") 300)
  small: (<= (width "a") 200)
```

`update-layout-tree` signals it with the restarts of `update-layout`:

| Restart | Does |
|---|---|
| `continue` | returns NIL and `:infeasible` |
| `remove-constraints` NAMES | the tree goes on with a box in which that container is without the constraints named (names, or positions for bare relations), and the update runs again. The next `layout-tree-follow` replaces it |

Either way the tree **keeps all its last rectangles**, the status is `:infeasible` and the report is stored; once a layout holds again its delta is against the rectangles kept. Because minima go up, a window that is too narrow is reported at the root, as `:container-width` against the minima.

**Tests.** 146 cases in `tests/natural-test.lisp`, `containers-test.lisp`, `tree-test.lisp`, `nesting-test.lisp`, `scroll-test.lisp`, `tree-update-test.lisp`, helpers in `tree-support.lisp`; the 206 of 0.1.0 stay as they are. Constraint sets are judged by the rectangles they give, not by their lists. Proved before sealing in a live image: every case fails on the stubs, on a "not implemented" error or on 0.1.0's refusal; every case passes on a throwaway prototype; 24 deliberately wrong variants of it are each caught by a named case.

**Decisions of this contract.**

| # | Decision | Instead of / why |
|---|---|---|
| 1 | *lane.* A tree of boxes is ui-layout's own data; the consumer makes boxes from its nodes | Reading ui-protocol's nodes in ui-layout would need the theme's numbers there. A described tree and a mounted one are the same to it |
| 2 | *lane.* One small layout per container, natural sizes and minima going up, instead of one problem for the window | The solver's time grows faster than linearly with the size of a problem; a change stays in its container; a report names one container |
| 3 | *lane.* `:natural` is a weak wish for 0 at weight 1/1000 | The same solver finds the natural size; nothing else in the grammar changes |
| 4 | *lane.* The effective key of ui-protocol is a subject | Positions as subjects would clash with integer keys, and a box's path would not be the node's key path |
| 5 | *lane.* The measured thing is a datum in the box, the measurer a function of the tree | A closure in each box would make every new tree a changed one |
| 6 | *lane.* A third kind of size, preferred, between a minimum and a natural size | Without it a long text squeezes the button beside it, and a scroll the status line below it |
| 7 | *lane.* The last child gives way first | Violations are added up, so any split of the shortage costs the same: without a rule the answer would be the solver's accident |
| 8 | *lane.* A container reports its required minimum | A parent could otherwise give it a size in which it cannot be laid out, though the window has room |
| 9 | *lane.* The whole tree keeps its rectangles when one container cannot hold | 0.1.0's rule for a layout. Half a window of new rectangles over half of old ones does not tile |
| 10 | *lane.* The content of a scroll has exactly its natural size, also when the viewport is larger | The issue's words. A backend that wants a list row to span a wider viewport draws it so |
| 11 | *lane.* Rounding half up in window coordinates, sizes up, measuring widths down | Rounding in each container gives gaps between containers; half to even makes a size depend on the place |

**Deferred.** Clip rectangles in the answer. A `:justify` of a stack (a box that fills does it). Grid cells over several columns, columns of unequal width. Baseline alignment (a measurer answers no baseline). Constraints between nodes of different containers. Wishes (`layout-suggest`) on a tree: a divider is dragged through `split-constraints`' position. Rules that produce constraints ([ui-layout#2](https://github.com/egao1980/ui-layout/issues/2)).

**Measured on the prototype** (SBCL 2.6.11, Windows, one machine, one run; not a promise and not a test): a window of 73 boxes, 12 cards with a text each: first layout 199 ms, a changed text 21 ms, a changed width 62 ms, a changed height 5 ms, no change under 1 ms. One solve of a column of 30, 100 and 300 children: about 13 ms, 140 ms and 1.46 s. A container with hundreds of children is therefore a window on a list (`collection`), not a stack of all rows; making live resizing of a full window fast enough for each frame is open.

### UY2 as built (0.2.0, 0.2.1)

Published 2026-12-26 ([ui-layout#7](https://github.com/egao1980/ui-layout/pull/7)): `layout-tree` lays out nested containers from plain data, with no toolkit and no run: box trees, natural sizes, scroll containers, updates that keep their sessions, whole-pixel edges through `:grid`. 363 tests in a fresh process (206 before), SBCL on Windows; no CI leg ran. 0.2.1 depends on logic-backend-datalog itself.

- An independent review found that a size rounded up to the grid could make a container infeasible at 125 percent. Fixed, test first.
- Two limits stay, with their workarounds in the README: a form squeezes a measured label before its field, and a single tab strip gives way before its pane.
- **Cost.** In 0.2 a new width solved every row again, also rows that cannot change: 50 rows of three leaves took 131 ms. Changed in 0.4.0, see below.
- First consumer: `ui-backend-impeller/core`. Demo: [ui-impeller-widgets](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-impeller-widgets), the floor plan.

### ui-layout 0.3.0 and 0.4.0

**0.3.0** ([ui-layout#6](https://github.com/egao1980/ui-layout/issues/6)): the gallery programs `:workbench` and `:dialog` have the names of `ui-protocol/gallery`: `gallery-names`, `gallery-program`, `gallery-script`, `gallery-checks`, `gallery-agent-script`, in the package `ui-layout/gallery`. A host that plays ui-protocol's gallery plays these too, if it knows the step `(:view-fact NAME VALUE)`. The checks `:rectangles` and `:infeasible` speak about the solved layout; a host that does not see it leaves them out.

**0.4.0** ([ui-layout#10](https://github.com/egao1980/ui-layout/issues/10)): most new widths need no solve. A layout tree keeps, beside each answer, how it moves with the width and in which range that holds; the solver tells it ([`solve-range`](optimize.md#solve-range)). Inside the range the numbers are those a solve gives. A change of anything else (constraints, content sizes, height) is solved as before, and so is a width at the end of a range or past it. The API is the same. A backend without `:ranges` solves every width.

Medians in ms, before (every width solved, optimize-backend-cassowary 0.1.1) and after, in alternating passes (SBCL 2.6.11, Windows, a busy machine):

| | before | 0.4.0 |
|---|---|---|
| 50 rows of three leaves, first layout | 139 | 53 |
| another width | 129 | 0.49 |
| another height | 49 | 11.7 |

A text that gets another number of lines still changes content sizes, and that is solved. Demo: [`harness/ui-layout`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-layout), sections 8 and 9.

### Layout rules contract (ui-layout 0.5.0)

**Contract (2026-12-27; written before the code).** Rules that produce constraints: [ui-layout#2](https://github.com/egao1980/ui-layout/issues/2). Datalog rules over facts (a width class, the parts that are composed, a mode, a view fact) say which constraints apply. One layout then covers every width, and nothing holds a second tree. Everything is an addition to the [UY](#uy-contract) and [UY2](#uy2-contract-ui-layout-020) contracts: a layout without rules has the same API, problems, reports and cost. The owner's words it answers: "use full power of Lisp, datalog, sat etc"; "steer towards recomposable dynamic applications and AI agent interaction"; "use webassembly when needed only" (none here).

```lisp
(layout-rules
 :breakpoints '((:width (:medium 600) (:wide 1000)))
 :rules '((rule (:apply stacked) :- (not (:width :medium)) (not (:width :wide)))
          (rule (:apply two) :- (:width :medium))
          (rule (:apply three) :- (:width :wide) (:part "side"))
          (rule (:apply least ?p 200) :- (:width :wide) (:part ?p)))
 :constraints `((stacked ,@(column '("nav" "main" "side") :gap 8 :within :self))
                (two ,@(row '("nav" "main") :gap 8 :within :self) (= (width "nav") 200))
                (three ,@(row '("nav" "main" "side") :gap 8 :within :self))
                ((least ?part ?size) (>= (width ?part) ?size))))
```

#### Three ways compared

| Way | For | Against |
|---|---|---|
| **A. ui-layout asks the rules which constraints apply, and drives its own session and tree. Chosen** | The grammar, shorthands, strengths, reports and restarts stay. The session is changed by the rows that differ, as `layout-session-follow` does already. The tree's answers that move with the width (0.4.0) stay, because the constraints a rule set gives are ordinary constraints. No new system is loaded: logic-protocol and its Datalog backend are there for acceptance. A small rule set is evaluated in about 25 µs | The rules cannot reason about unknown sizes |
| B. The problem as facts, `optimize-protocol/logic` | An infeasible core explained down to facts; deltas into a session | A second vocabulary (`:row`, `:term` with coefficients) beside the grammar, or a translation of every helper into it. Its session would replace ui-layout's. A layout tree solves with `solve-range`, which a fact session does not ask, so a new width would be solved again |
| C. Constraints inside rules, constraint-logic-protocol | Reasons over ranges: "for which widths do these parts fit" | It derives constrained facts, it does not place anything: no strengths in rules (CL2, item 21), no solver session, no weak wishes. Two more systems. Of use later to *check* a rule set or to derive breakpoints, not to lay out |

#### The rules element

Rules are part of the grammar. An element `(:rules …)` may stand anywhere in a list of constraints: of `make-layout`, a `box`, a `constrained` node. So they reach a view in the `:constraints` prop that exists, `view-facts-layout` and the headless solve need no new argument, and a part brings its rules with its constraints. Several elements in one list are independent of each other.

`(layout-rules &key breakpoints facts rules constraints except)` → a fresh element, checked: `(:rules :breakpoints B :facts F :rules R :constraints C :except E)`, in this order, without the keys whose value is NIL. It is plain data; an element written by hand is the same thing and is checked where it is used. Nothing in it is read from text or evaluated.

- **BREAKPOINTS**: `((DIRECTION (CLASS START [MARGIN]) …) …)`, DIRECTION `:width` or `:height`, each once. CLASS is a keyword or a symbol that is no logic variable, once per direction; START is a non-negative real, ascending strictly; MARGIN a non-negative real, 1 when not given.
- **FACTS**: ground facts of the program that made the element, such as `(:mode :focus)`.
- **RULES**: logic-protocol rules as forms, `(rule HEAD :- LITERAL…)`. A head `(:apply SET ARGUMENT…)` makes the constraints of SET apply; SET is written out, arguments may be variables. Any other head is the element's own relation.
- **CONSTRAINTS**: sets, `(NAME CONSTRAINT…)` or `((NAME ?PARAMETER…) CONSTRAINT…)`. NAME is a name as `:constraint` takes them. A constraint is a relation or `(:constraint …)`. A parameter stands anywhere in a constraint for the constant the rule gave.
- **EXCEPT**: ids of constraints of the sets that never apply, whatever the rules say. An id the sets do not have is ignored.

**What the rules read.** The facts of the element, the layout's `:facts` (below), and three relations ui-layout states:

| Fact | Holds when |
|---|---|
| `(:width CLASS)`, `(:height CLASS)` | the size is in CLASS of the element's breakpoints. Below the first START: none |
| `(:part KEY)` | KEY is a child of the container. Children with a positional key, or a symbol that reads as a logic variable, have no such fact |

The size is the one of what is laid out: the container of a `layout` or a session, **the window of a layout tree**, for every box in it. Raw numbers are no facts: what depends on a number is a breakpoint.

`make-layout`, `layout-with`, `node-layout` and `view-facts-layout` take `:facts`, a list of ground facts; `layout-facts` reads them. `view-facts-layout` states, after those, each of the view's facts as `(:view-fact NAME VALUE)`, except those of ui-layout (names that start with `layout:`) and values that are no constant of logic-protocol (a float is read as its rational).

**Which constraints apply** is a function of the element, the facts, the children and the classes. They stand in the layout at the place of their element: sets in the order of the element, one set's applications in the order of their arguments (`fact<`), constraints as written. `(layout-ruled-constraints layout)` → those of all elements, `((:constraint ID RELATION [:strength S]) …)`, fresh. `layout-constraints` answers what was given, the elements included.

**Ids.** A named constraint in a set keeps its name. A bare one at position i has `SET-i`. In a set with parameters the texts of the arguments come after the first name: `least.nav.200-0`, or `N.nav.200` for one named N. The symbols are interned in the package of the set's or constraint's name; in `ui-layout/variables` when it has none or that is `COMMON-LISP`. So an id stays the same while other sets come and go. Two constraints of a layout with one id: refused, `:name`; for sets without parameters at once, whether they apply or not.

#### Refusals

`layout-syntax-error`, in `layout-rules` and wherever constraints are checked:

| Reason | When |
|---|---|
| `:rules` | the element is no plist of the five keys, a key is there twice, or a value is no list |
| `:breakpoints` | not of the form above |
| `:facts` | a fact that is no ground atom, or one of the relations `:width`, `:height`, `:part`, `:apply`. Also for `:facts` of a layout or a tree |
| `:rule` | a rule that is no list or that logic-protocol reads as another kind than a normal rule (`next`, choice, weak); a head of the relations `:width`, `:height`, `:part`, `:view-fact`; a rule that reads, plainly or under `not`, a class written out that the element does not have |
| `:set` | a set not of the form above, a set twice, a parameter that is no logic variable or is there twice, a logic variable in a constraint that is no parameter of its set; a head `:apply` whose set is a variable, is not there, or has another number of parameters |
| `:natural` | a size of `:natural` in a direction for which an element has breakpoints |
| the grammar's | in every set, also one that does not apply (`:form`, `:name`, `:attribute`). A subject that is no child is refused, `:subject`, only when its set applies |

Conditions of logic-protocol pass unchanged: `logic-syntax-error`, `logic-unsafe-rule`, `logic-unstratifiable`.

A box and a `constrained` node are checked when they are made. No size and no facts are known then, so nothing applies and the subjects of the sets are not checked.

#### Settled, not flickering

A layout must not jump back and forth. What can make it do so, and what stops it:

1. *A width on a breakpoint.* A class starts at START, inclusive. A layout made anew takes the last class with START ≤ size.
2. *A width that trembles around one, or that the layout itself changes a little (a scroll bar that comes and goes).* A class is **entered from below only at START + MARGIN** and left below START. In between, the class before stays. Only the entry waits, so the constraints of a class are never asked to hold below its START. "Before" is the layout that `layout-with` and `layout-resize` change, the session's layout in `layout-session-follow`, and the last feasible update of a tree; it counts for an element with equal breakpoints in that direction. With margins of 20: 1000 is `:wide`; then 985 `:medium`, 1000 `:medium`, 1019 `:medium`, 1020 `:wide`, 1000 `:wide`, 999 `:medium`.
3. *A rule whose result changes what it reads.* Not possible inside an element: ui-layout's relations are never a head (`:rule`), a relation that depends on its own negation is `logic-unstratifiable`, and a size that depends on the contents (`:natural`) has no class (`:natural`). A tree's rules read the window, not the box, whose size may depend on them.
4. *A program that states a fact it computed from the layout* closes a loop ui-layout does not see. It is the program's to break; the margin does it where the fact is a size.

#### Sessions and trees

- `make-layout-session` takes a layout with rules. `layout-resize` and `layout-session-follow` change the solver's session only by the rows that differ. Facts are changed by following `(layout-with (layout-session-layout s) :facts F)`. A change that is refused (a set that applies and names no child) leaves the session as it was.
- `make-layout-tree` takes `:facts`; `(layout-tree-facts tree)` reads them; `(layout-tree-assume tree facts)` → T, the tree's facts from the next update on. Each box's elements see them. `(layout-tree-layout tree path)` → the `layout` of the container at PATH as of the last feasible update, with its size, its contents and its classes; NIL when there is none.
- A tree refuses (`:natural`) in `make-layout-tree`, `layout-tree-follow` and `layout-tree-resize`; a refused change changes nothing.
- `layout-remove-constraint` of a constraint the rules gave is refused (`:name`): change a fact or the element. `remove-constraints`, the restart, takes such ids too and puts them into the `:except` of the element that has them. The rest of the element stays as it was.

**Cost.** Without rules: no logic program, the same solver calls. With rules, a new size in the same classes evaluates no rule in a session or a tree, and costs what it costs without rules: a tree still answers it without a solve where 0.4.0 does. In other classes, the rules of the elements with breakpoints are evaluated; a session gets the rows that differ, and a tree solves only the containers whose constraints changed.

#### Why

`(layout-why layout what)` → a fresh plist. WHAT is the id of a constraint, or `(:apply SET ARGUMENT…)`.

- `(:id WHAT :status :stated)`: written in the layout itself.
- `(:id WHAT :status :applies :set (SET ARGUMENT…) :rules (FORM…) :facts (FACT…) :absent (FACT…))`: the rules of the proof, the one of WHAT first; the facts it rests on, sorted; the facts whose absence it needed, sorted.
- `(:id WHAT :status :absent :set (SET ARGUMENT…) :reasons ((FORM LITERAL)…))`: it does not apply; for each rule of the set, the literal that does not hold, as logic-protocol's why-not gives it. An id is known here for a set without parameters.
- `(:id WHAT :status :excepted :set (SET ARGUMENT…))`: it is in `:except`.
- Anything else: `:name`.

`(layout-why-text layout what)` → the text, in a report's spelling, no newline at the end:

```
two-0 applies
  rule: (rule (:apply two) :- (:width :medium))
  fact: (:width :medium)
```

with `  absent: FACT` lines after the facts; `three-0 does not apply`, then for each reason `  rule: FORM` and `  fails at: LITERAL`; `ID is stated in the layout`; `ID is excepted`.

**An infeasible layout names the rules.** `layout-report-core` adds `:set :rules :facts :absent`, as above, to the entries of constraints that rules gave; other entries are as they were. `layout-report-text` has under such an entry the lines `rule:`, `fact:` and `absent:`, four spaces in:

```
infeasible layout: 2 constraints cannot hold together
  :container-width: (= (width :self) 700)
  big-0: (>= (width :self) 800)
    rule: (rule (:apply big) :- (:width :medium))
    fact: (:width :medium)
```

#### Agents

An agent reads the rules as data: they are in the `:constraints` of `ui-node-props`, under ui-protocol's read access and its rules for secret nodes.

`(agent-change-constraints key-path constraints &key run)` → T gives the program the CONSTRAINTS an agent wants for the `constrained` node at KEY-PATH, rules included. In this order:

1. the node's props are read as `ui-node-props` reads them, and its conditions pass. A node with no `:constraints`: `layout-syntax-error`, `:node`;
2. the constraints are checked, as a `constrained` node checks them, against the children in the agent's tree and the subjects the present constraints name;
3. `(layout-change-message program key-path constraints)`, a generic function a program specialises, answers the message for the program. It is called on the caller's thread and only makes data. The default method answers NIL: the program takes no such change, and it is refused, `:program`;
4. `ui-check-access` asks the run's `:agent-access` policy for `:constrain` on the node's path, with the context `(role :group)`. `:read` refuses it, `:act` permits it, a policy may ask a person. Its conditions pass;
5. the message is sent (`ui-send`). The program holds its constraints and decides what its next tree has.

#### Tests

`tests/rules-support.lisp`, `rules-test.lisp` (the element, refusals, facts, ids, order), `rules-settle-test.lisp`, `rules-session-test.lisp`, `rules-tree-test.lisp`, `rules-why-test.lisp`, `rules-agent-test.lisp`. The cases of 0.4.0 stay as they are.

#### Decisions

All are the lane's, for the owner's review.

| # | Decision | Instead of / why |
|---|---|---|
| 1 | Way A | above |
| 2 | Rules are an element of the constraints, not a second argument or prop | Every function, prop and backend that carries constraints carries them. ui-protocol has no way yet to declare an extension prop from outside ([ui-protocol#47](https://github.com/egao1980/ui-protocol/issues/47)) |
| 3 | Rules name sets; the sets are data beside them | A constraint inside a rule's head would need lists as terms, which logic-protocol does not have |
| 4 | Sizes are classes, not numbers | A number as a fact would evaluate the rules at every step of a resize |
| 5 | The rules of a tree read the window | A box's own size may depend on what the rules give. CSS allows container queries only where the contents cannot change the size |
| 6 | The margin is on the entry side only, 1 when not given | On the leaving side a class would have to hold below its START. 1 stops a tremble of rounding; a view with a scroll bar states more than the bar's width |
| 7 | `:except` for the restart | Taking a constraint out of its set would shift the ids of those after it |
| 8 | A change by an agent is a message the program opts in to | The program owns its model; the view is a function of it |

**Deferred.** Container queries (rules that read a box's own size). Checking a rule set for every class before it is used, and breakpoints derived from the constraints (constraint-logic-protocol). An agent's change previewed by speculation. A rule set for whole trees.

### Layout rules as built (0.5.0)

Built as the contract says, in `src/rules.lisp` (which constraints apply is decided in one function, whose answer layouts, sessions, trees, reports and `layout-why` read) and `src/agent.lisp`. logic-protocol 0.10.0 is a direct dependency now; the least ui-protocol is 0.10.0, for `ui-node-props`.

**Settled after the contract** (a review found the cases; `tests/rules-review-test.lisp`):

- A secret node, or one inside a secret node, is refused (`:node`) by `agent-change-constraints` whether it has constraints or not. The constraints of a secret node read as `:redacted`, but as NIL when it has none, so the first form told the two apart.
- A float in a fact is read as its rational, in `:facts` too. Facts are copied when they are given.
- An answer (`layout-why`, `layout-facts`, `layout-ruled-constraints`, a report's core) shares no string either.
- `layout-rules` refuses one id twice (`:name`) itself. The name of a constraint is written out; a parameter as a name is refused (`:name`). A parameter stands anywhere else.
- `layout-why` of `(:apply SET …)` gives the reasons of every element that has the set.
- An id that the package of its name refuses (SBCL's locked ones) is interned in `ui-layout/variables`.
- The layout `layout-tree-layout` answers has the classes of the window. A size given to `layout-with` or `layout-resize` is the layout's own from then on, and its classes follow it.

**To know:** ids count whether a set applies or not, and the container helpers name their constraints alike. Two sets made with `stack-constraints` need `:name` each.

**Cost** (three panels, SBCL 2.6.11, Windows, medians, one update with the solve where there is one):

| | 0.4.0 | 0.5.0 |
|---|---|---|
| New width, no rules: session / tree | 167 / 5.7 µs | 161 / 6.7 µs |
| New width in the same class, with rules: session / tree | | 178 / 8.3 µs, no rule evaluated, no solve in the tree |
| Two arrangements exchanged by hand: session / tree | 372 / 714 µs | 342 / 730 µs |
| The same by a rule, crossing a breakpoint: session / tree | | 303 / 472 µs |

## Terminal backend rules (U6)

`ui-backend-tui` ([cl-stack#1112](https://github.com/egao1980/cl-stack/issues/1112), repo `egao1980/ui-backend-tui`) is a `ui-backend` that draws the mounted tree in terminal cells. It uses tui-protocol's public interface only: the canvas, the messages, `run-tui`, the widgets of `tui-protocol/widgets`. It needs no native library, so its tests run on every OS with no console. [Relation to tui-protocol](#relation-to-tui-protocol) said a program is portable between the two "with a different view"; with this backend the ui view itself runs in a terminal.

### ui-backend-tui contract

The contract is this section and the Rove tests in the backend repo (`ui-backend-tui/tests`, seven files). Where this text and a test disagree on a string or a number, the test is right.

**Exported API** (package `ui-backend-tui`; every function that takes a run is UI-thread only and signals `ui-wrong-thread`, with its own name as the operation, anywhere else):

| Name | What |
|------|------|
| `ui-tui-backend`, `(make-ui-tui-backend &key terminal (cols 80) (rows 24) (mouse t) (alt-screen t) (clock :real) (rules (ui-tui-rules)))` | The backend. `terminal`: a `tui-protocol:tui-backend` for `backend-run-loop`, or NIL (then `tui-protocol:*tui-backend*`). `cols`, `rows`: the size until a canvas or a resize says otherwise; not positive integers → `type-error`. `clock`: `:real` or `:virtual`, else `type-error`. `rules`: compiled here, once |
| `ui-tui-backend-terminal`, `-cols`, `-rows`, `-rules`, `-clipboard` (setf-able) | Readers. `-rules` returns the very list given |
| `ui-tui-program`, `(make-ui-tui-program program &rest options &key backend &allow-other-keys)`, `ui-tui-program-run`, `ui-tui-program-backend` | A tui-protocol program that hosts one ui run. The other options go to `make-ui-run` (`:name`, `:agent-access`, …). The run is NIL until `tui-init` |
| `(ui-tui-input run message)` | A tui-protocol key, paste, mouse, focus or resize message as user input → the list of `(key-path event . payload)` the run took, in order (key path NIL: the app). It does not step the run |
| `(ui-tui-draw run canvas)` | Draw the screen on a tui canvas → the canvas. A canvas of another size relays out first, with no event |
| `(ui-tui-screen run)` | The screen as a list of strings, one per row, trailing blanks trimmed |
| `(ui-tui-rect run key-path)` | `(x y width height)` in cells from the top left of the screen, or NIL when the node has no place now. Not clipped: a node scrolled out of view has a rectangle outside the screen |
| `(ui-tui-snapshot run)` | The backend's own tree in the shape of the headless `ui-snapshot`: `(class key props children)`. The probes compare the two |
| `(ui-tui-focus run)`, `(ui-tui-focus-order run)`, `(ui-tui-surface run)`, `(ui-tui-window run)` | Key paths: the focused node, the nodes that take the focus now in Tab order, the surface on top, the window on screen |
| `(ui-tui-rules)` | A fresh list of the default rules, as logic-protocol rule forms |
| `(ui-tui-chord message)` | The chord of a key message as `canvas-protocol:key-chord` writes it (`"Ctrl+s"`, `"Shift+Tab"`, `"ArrowUp"`, `"F10"`), or NIL. Pure |
| `(ui-tui-row-problem width gap naturals minimums &key yields)` | The optimize-protocol problem of a horizontal row, as a plist for `make-problem`. `yields` (0.4.0): one boolean per child, true for a child that gives way before the others. Pure |
| `+cell-width+` 8, `+cell-height+` 16 | Logical pixels per cell, for `:resize` reports |

**The screen.** Row 0 is the title row: the window's title in bold, and `n/m` at the right when the run has several windows. A menu bar takes row 1. The last row is the status row; trays are drawn there as `[tooltip]`, right-aligned. The rows between are the content area: the window's children flow down it and it scrolls. One window is on screen at a time. A window's `:width` and `:height` are ignored: the terminal decides the size.

**Mapping.** Class names are those of ui-protocol; the same canvas-protocol classes (`canvas:form`, `canvas:table`, …) are drawn the same way.

| Node | In cells | Drawn with |
|------|----------|-----------|
| `window` | the title row and the content area | `draw-text`, a `sub-canvas` per child |
| `text` | wrapped to the width | `tw:wrap-runs` |
| `button`, `submit-button` | `[ label ]`, one row | `draw-text` |
| `checkbox` | `[x] label` or `[ ] label` | `draw-text` |
| `text-input`, `number-input`, `date-input` | `Label: value`, one row; the placeholder, faint, while empty | the `tw:text-input` widget for the value |
| `textarea` | the label row, then `:rows` rows of its text | `draw-text` |
| `select-input` | `Label: ‹ option label ›` | `draw-text` |
| `details` | `▸ summary` closed, `▾ summary` open with the children indented by two | `draw-text` |
| `card`, `fieldset` | a box with the title or legend in its top edge, the children inside | `draw-box` |
| `form` | its children, as a vertical stack | — |
| `stack` | vertical: children down; horizontal: one row shared by the row problem | optimize-protocol |
| `grid` | `:columns` equal columns, children row by row | — |
| `tabs` | a strip of ` Label ` cells (the active one inverse), then the active pane | `draw-text` |
| `table` | caption, header (`▲` / `▼` on the sorted column), rows, `Page p/n`; `:empty` text when there are no rows | `tw:make-table` with no box, `tw:table-lines` |
| `kv-list` | `key: value` rows | `draw-text` |
| `badge` | `(text)` | `draw-text` |
| `code-block` | its lines, unwrapped, clipped | `draw-text` |
| `menu-bar` | row 1: the menus' labels, two cells apart | `draw-text` |
| `menu` (open) | a box under its label, over the content; a tray's menu opens above the status row | `draw-box` |
| `menu-item`, `menu-separator` | `✓ ` or two spaces, the label, the shortcut at the right; a `─` line | `draw-text` |
| `dialog` | a titled box in the middle, `cols − 8` wide (at least 24), over the window | `draw-box`, `fill-rect` |
| `alert` | a titled box at least 30 wide: the wrapped text, a blank row, the buttons `[ Yes ]  [ No ]`; no buttons: `[ OK ]`; no title: the kind, capitalised | `draw-box` |
| `file-chooser` | a titled box `min(cols, 60)` wide with one row `Path: ` and the typed path; no title: the mode, capitalised | `draw-box`, `tw:text-input` |
| `tray` | `[tooltip]` on the status row | `draw-text` |

The focused node is drawn inverse, a disabled one faint (`terminal-protocol:make-style`). A node that is not `:visible`, or under a closed `details`, takes no cells.

**No terminal form.** `chart`, `drawing-view`, raw HTML and any class the backend does not know: `backend-supports-p` is false for them and true for every class in the table. ui-protocol then signals `ui-unsupported-node` with `use-placeholder` (a `text` with the class name, drawn as a text) and `skip-node`. Nothing is dropped without that condition. `:on-drop` cannot be delivered: a terminal has no drop.

**Layout in cells.** Sizes are integers. A vertical flow is sums: each child takes the width of its container and its own height; `:gap :l` leaves one blank row, the other gaps none. A horizontal `stack` shares one row: gap cells are 0 (`:none`), 1 (`:s`, `:m`), 2 (`:l`); a child's natural width is its text for the kinds that hug (button, checkbox, badge, the fields; a `text`, its longest line, since 0.4.0) and the row for the others; the widths are the solution of `ui-tui-row-problem` on optimize-protocol with the Cassowary backend, whatever default solver the image has (0.4.0), so texts and containers give way before the controls, and among each the later child first; when the problem is infeasible every child gets one cell. A `grid` column is `floor((width − gap × (k − 1)) / k)`. Resize: a resize message relays out and reports `:resize (cols × 8) (rows × 16)` on the window; the first size is not an event. Scrolling: PageDown and PageUp move by the content rows less one, the wheel by three, and a move of the focus brings the focused node into view by the smallest move (scrolling by PageDown, PageUp or the wheel leaves the focus where it is, also out of view).

**Keys and mouse → events: rules as data.** One logic-protocol rule set (`src/rules.lisp`, Datalog backend) decides which surface is on top, what an ancestor hides or disables, the focus order and what a message does. The backend gives facts (`(:node h kind)`, `(:child p h)`, `(:position h n)`, `(:enabled h)`, `(:visible h)`, `(:current h)`, `(:expanded h)`, `(:open h)`, `(:shortcut h chord)`, `(:subscribed chord)`, `(:focus h)`, and for the message `(:key chord)` with `(:plain 1)` for typing, `(:paste 1)` or `(:mouse button h)`), reads `(:top h)`, `(:focus-order n h)`, `(:hidden h)`, `(:off h)` and performs the `(:intent rank action h)` of the lowest rank. The default ranks: 20 a binding of the focused node's kind or a mouse press on a node, 25 a binding of the top surface's kind, 30 a menu item's shortcut, 40 a subscribed shortcut, 50 the global keys, 60 editing in a text field. A program replaces or extends the rules with `make-ui-tui-backend :rules (append (ui-tui-rules) '(…))`: bindings are facts (`(rule (:binding :button "F2" :click))`, with logic-protocol's `rule`), so a new key is one more fact, and a rule of a rank below 20 overrides a default.

| Action | What the backend does | Event |
|--------|-----------------------|-------|
| `:click` | (a menu item: the menu closes) | `:click`; a `submit-button` then submits its form |
| `:check` | flips the box | `:change bool` |
| `:toggle` | opens or closes the details | `:toggle bool` |
| `:edit` | the key or paste goes to the field's widget | `:change text` when the text changed; none on a file chooser |
| `:submit` | — | `:submit text` on the input; when the run does not take it, `:submit fields` on its form |
| `:newline` | a new line in the textarea | `:change text` |
| `:option-next`, `:option-previous` | the next or previous option, clamped | `:change option-key` |
| `:tab-next`, `:tab-previous` | — | `:select key`; nothing at the first or last tab |
| `:row-next`, `:row-previous`, `:column-next`, `:column-previous` | move the table's row and column cursor | none |
| `:activate` | — | `:activate index` of the row under the cursor |
| `:sort` | — | `:sort "name"`, or `"-name"` when it is sorted by that column ascending; only on a sortable column |
| `:page-next`, `:page-previous` | — | `:page n`, within the pages |
| `:button-next`, `:button-previous` | move the alert's button cursor | none |
| `:dismiss` | — | `:button label` of the button under the cursor; an alert with no buttons: `:close` |
| `:close`, `:cancel` | — | `:close` on the dialog or alert; `:cancel` on the chooser |
| `:choose` | — | `:choose (path)` when the path is not empty |
| `:open-menu`, `:close-menu`, `:menu-next`, `:menu-previous`, `:menu-bar`, `:tray` | open and close menus; `:tray` on a tray with no menu clicks it | none, or `:click` on the tray |
| `:focus`, `:focus-next`, `:focus-previous` | move the focus (wrapping) | none |
| `:point` | a press at a place inside the node: a tab's label selects it, a table row is activated (the header row is not a row), an alert's button dismisses with it; anywhere else in the node: nothing | `:select key`, `:activate index`, `:button label` |
| `:window-next`, `:window-previous` | show another window | `:focus nil` on the old one, `:focus t` on the new |
| `:close-window` | — | `:close` on the window (with no `:on-close` the run ends, as everywhere) |
| `:scroll-down`, `:scroll-up` | scroll the content | none |
| `:shortcut` | — | `(ui-dispatch run 0 :shortcut chord)` |

The default keys: Tab and Shift+Tab move the focus; Enter and Space press; the arrows work inside a select, tabs, a table, an alert and a menu; Escape closes the surface on top; F10 the menu bar, F9 the tray, F6 and Shift+F6 the next and previous window (a modal surface stops these four); Ctrl+c closes the window; PageDown and PageUp scroll, or page a focused table. Only presses and repeats count; a release does nothing. The mouse: presses only; the node is the deepest one of the top surface under the cell, so a press behind a modal surface does nothing. A terminal focus report is the window's `:focus`.

**Native state and echo.** As on every backend, the native state changes first and the event follows, so a node with no handler still changes on screen. A `set` of the value the widget already shows changes nothing (the cursor stays). An event the run refuses (no handler, disabled) is not in `ui-tui-input`'s result.

**Focus.** One node has the focus. It stays while it is in the focus order; when it leaves (a surface opened, the node went away) the first of the order takes it, and when the surface closes the node that had it before gets it back. An alert or a file chooser on top is the only entry of the order. `backend-focus` sets it.

**Surfaces in one terminal.** Ranks: the window 10, a dialog 20, a file chooser 30, an alert 40, an open menu 50; the highest is on top, the last in tree order among equals. A dialog, a chooser and an alert are modal: keys, shortcuts and presses stay inside. The file chooser is a path field, not a directory browser: Enter gives `:choose (list path)`, Escape `:cancel`, the text starts as `:directory`. An agent may still `:choose` several paths. Several windows: one on screen, F6 to switch; a window that is not on screen has no rectangles and is not in the focus order.

**Capabilities.** `(:multiple-windows t :tray t :capture :text)`; no `:native-alert`, `:native-file-dialog` or `:raw-html`.

**Agent access.** `ui-tree` is the protocol's and needs nothing here. `backend-perform` does what the user's key would do, on the native state, then dispatches; `:focus` moves the focus. `backend-capture` returns the rows of the node's rectangle that are on screen, as a list of strings with trailing blanks trimmed, and NIL when none is; a window captures the screen. The capability says `:text`; the brief's "image-protocol image" wording is [ui-protocol#33](https://github.com/egao1980/ui-protocol/issues/33).

| `ui-act` action | Native effect before the dispatch |
|-----------------|-----------------------------------|
| `:click` | an item of an open menu: the menu closes |
| `:change` | the field's text, the box or the option is set; the screen shows it |
| `:submit` | sends the native text |
| `:toggle`, `:select`, `:sort`, `:page`, `:activate` | none beyond the event |
| `:dismiss label`, `:close`, `:choose paths`, `:cancel` | none beyond the event |
| `:focus` | the focus moves; no event |

For each of these the report, the messages the program gets and the tree afterwards equal the headless backend's (`an-agent-action`, 16 rows).

**Clock, timers, clipboard.** `:real`: `backend-clock` is real seconds; `backend-schedule` timers fire through the loop (one tui `tick` armed at a time) or through `backend-wait`. `:virtual`: the clock starts at 0 and only `backend-wait` moves it, exactly as the headless backend: the next due timer runs with the clock at its due time, queued work returns at once, otherwise the time passes. On either clock one pass runs what was due when it began, each once: a timer that a thunk arms, also for now, waits for the next pass (0.4.0). So `ui-wait-for` on a virtual clock needs no real time. The clipboard is a string in the backend, one per backend; the system clipboard is not touched.

**Loop and threads.** Three ways to drive, all public API:
1. `run-ui … :backend (make-ui-tui-backend :terminal terminal)`: `backend-run-loop` runs `tui-protocol:run-tui` on the terminal with a host program, on the calling thread, which is the UI thread. The terminal is started once and stopped once on every way out: the program's `:quit`, `ui-stop` from any thread, Ctrl+c on a window with no `:on-close`, and the end of the input (a hang-up), which ends the run as `:quit` does. `run-ui` returns the model. No terminal at all → `ui-backend-error` (operation `backend-run-loop`).
2. `make-ui-tui-program` for a loop someone else runs (`run-tui`, `tui-backend-terminal:make-headless-tui`): `tui-init` starts the run on the loop's thread, `tui-update` feeds input and steps, `tui-view` draws, and the loop gets `:quit` when the run has ended.
3. No loop: `make-ui-run`, `ui-run-start`, then `ui-tui-input`, `ui-run-step`, `ui-tui-draw` or `ui-tui-screen` on the caller's thread. Tests and embedders use this.

`backend-wake` and `backend-call` reach the loop with `tui-send`; from another thread `ui-send`, `ui-act`, `ui-wait-for`, `ui-tree`, `ui-capture` and `ui-stop` work on a running loop.

**Views and offline (UD).** The terminal is the backend's own surface, not a view: the run has no view list entry for it, and 0.1.0 defines no `backend-view-link` method. A second terminal on the same run is a later slice (open items).

**Conditions.** No new condition class. `ui-unsupported-node` (`use-placeholder`, `skip-node`) for a node with no terminal form; `ui-wrong-thread`; `ui-not-actionable` from `ui-act` as everywhere; `ui-backend-error` for a terminal that is missing or fails; `type-error` for a bad argument. A rule logic-protocol rejects signals its `logic-syntax-error` from `make-ui-tui-backend`, with its `drop-rule` restart: the backend is made without that rule and works (tested).

**Dependencies.** Core: ui-protocol 0.4.0, canvas-protocol, tui-protocol 0.4.0 with `tui-protocol/widgets`, terminal-protocol (styles), logic-protocol with logic-backend-datalog, optimize-protocol with optimize-backend-cassowary, bordeaux-threads. Tests only: `ui-protocol/headless`, `ui-protocol/gallery`, tui-backend-terminal with terminal-backend-lisp (the in-memory terminal), Rove. Not a dependency: tui-backend-tty (CFFI). A program that wants a real terminal loads it and passes `(tui-backend-tty:make-tty-backend)` as `:terminal`.

**Probes and tests** (`ui-backend-tui/tests`; 75 `deftest` forms, 262 cases):

| File | Covers |
|------|--------|
| `rules-test` | the rules as data; surface, focus order and 26 judged messages straight on logic-protocol; `ui-tui-chord` (31 rows); a backend with other rules |
| `layout-test` | the form of each node (24 rows of exact strings); rectangles; the row problem (8 rows) and its solutions; grid; scrolling; resize; several windows; the terminal focus report |
| `input-test` | focus order; each key on the focused node (32 rows); payloads reaching the program; table pages; a node with no handler; paste; form submit; the mouse; echo; the snapshot; shortcuts and their subscriptions |
| `surface-test` | menus by keys and by mouse, the dialog, the alert, the chooser by key path, the tray, modality, the focus coming back; `backend-supports-p` (40 rows); placeholders with `use-placeholder` and `skip-node` |
| `agent-test` | capabilities; the agent tree equal to the headless one; each `ui-act` action against headless messages (16 rows); text capture; the virtual and the real clock, timers; the clipboard; argument errors; a rejected rule and `drop-rule`; `ui-wrong-thread` from each of the nine run functions |
| `loop-test` | a run hosted on the in-memory terminal: key, mouse press, typed text, paste, resize, real-time ticks, a second thread driving it, three ways out; `run-ui` on a scripted terminal: bytes as keys, four ways out, the terminal started and stopped once, the default terminal, no terminal. Every wait is bounded (20 s) |
| `probe-test` | every program of `ui-protocol/gallery` driven by `gallery-agent-script` on this backend and on the headless one: after the first batch and after each step the native tree, the commit number and the agent tree are equal; the gallery's own checks hold; the test prints `gallery probes: N of M programs, K of L commits equal the headless snapshot`. The same on a 20 × 6 screen |

`check-feature.sh` runs `cl-repo test --system ui-backend-tui` from the backend checkout.

**Checked with a prototype** (2026-12-24, SBCL 2.6.11 on Windows, tui-protocol 0.4.0, ui-protocol 0.5.0 from the local store; thrown away): a full implementation against the public interfaces passed all 262 cases (807 assertions, 3 s), among them the gallery (7 of 7 programs, 46 of 46 commits), the hosted loop on `make-headless-tui` with a second thread, and `run-ui` on a scripted terminal with every way out. Before implementation 233 of the 262 fail with "not implemented"; the 29 that pass check the given rule data and the two constants.

**Declared, not tested.** A real console: tui-backend-tty on Linux, macOS and the Windows console (`tty-available-p`, `tty-not-a-terminal` are that backend's). A dumb terminal (no cursor addressing) is not supported: `run-tui` needs one. Wide (CJK, emoji) cells in labels: no test covers a wide label. Colour themes: 0.1.0 uses bold, faint and inverse only.

**Open items.**
- A message sent from another thread is seen at the loop's next poll (up to about 50 ms): [tui-protocol#12](https://github.com/egao1980/tui-protocol/issues/12).
- `run-tui` does not tell a program that the input ended; the backend notices the hang-up itself: [tui-protocol#13](https://github.com/egao1980/tui-protocol/issues/13).
- The emulator terminal cannot be fed in a caller-driven loop, so the `run-ui` tests use their own scripted terminal and check events, not the screen: [tui-backend-terminal#2](https://github.com/egao1980/tui-backend-terminal/issues/2).
- The capture wording: [ui-protocol#33](https://github.com/egao1980/ui-protocol/issues/33), settled in ui-protocol 0.10.0: what a capture is follows the backend's `:capture` capability (`:image` or `:text`).
- Later: a directory browser in the file chooser; the terminal as a UD view (`backend-view-link`, a second terminal on one run); `chart` through a text chart; the `constrained` container of UY; the OSC 52 system clipboard.

None of these blocks 0.1.0.

**As built (2026-12-24).** `ui-backend-tui` **0.1.0** is published. Built by team-solve against this contract; the sealed tests were not changed. `cl-repo test` in a fresh image on Windows 11, SBCL 2.6.11: 262 of 262 cases pass (233 failed before), gallery probes 7 of 7 programs and 46 of 46 commits equal the headless snapshot, with ui-protocol 0.5.0, tui-protocol 0.4.0 and optimize-protocol 0.3.0 from the registry. Demo: cl-stack-demos [`harness/ui-tui`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-tui).

- **No CI test leg ran**: CI tests were disabled when it landed. Linux, macOS, CCL, ECL and ABCL were never run, and neither was any real console (a Linux or macOS terminal, Windows Terminal or conhost through tui-backend-tty): [ui-backend-tui#4](https://github.com/egao1980/ui-backend-tui/issues/4).
- Choices of the implementation no test covers: nested menus open beside their row; `Page p/n` shows only above one page; a field in a horizontal row asks for its text plus one cell; a mouse press also focuses a focusable target; a key with text but no chord name (non-ASCII) is judged as `(:key text)`, so it still reaches the focused field; a shortcut `canvas:key-chord` rejects is not bound.
- Found after the seal: a `text` in a horizontal row took the row, so a button after it got one cell ([ui-backend-tui#2](https://github.com/egao1980/ui-backend-tui/issues/2), fixed in 0.4.0); a timer that re-arms itself with 0 seconds on the real clock never let the loop go ([ui-backend-tui#3](https://github.com/egao1980/ui-backend-tui/issues/3), reproduced and fixed in 0.4.0); `key-chord` and `parse-sort` gaps ([canvas-protocol#36](https://github.com/egao1980/canvas-protocol/issues/36)).

### The wider vocabulary in a terminal

`ui-backend-tui` **0.5.0** ([ui-backend-tui#6](https://github.com/egao1980/ui-backend-tui/issues/6)) draws every node, prop and event of the [UN contract](#un-contract) and works it from the keyboard; 0.5.1 takes a key typed right after Tab ([#21](https://github.com/egao1980/ui-backend-tui/issues/21)). The table of forms and keys is in the [README](https://github.com/egao1980/ui-backend-tui#the-wider-vocabulary) of the repo. `backend-supports-p` is true for all twenty classes, `image` (`▢` and the alt text) and `icon` (its label) among them.

- **Capabilities:** `:tooltip`, `:context-menu` and `:popover` are `T`, `:drag-and-drop` is `NIL`: no key or mouse gesture drags a node. An agent's `:drop` works. A program offers people a menu or a button instead.
- **Rows.** The cursor of a listbox, a tree or a table is not the selection: arrows, Home and End move it, Space chooses, Enter activates. With `:multiple`, Shift+arrow extends and Ctrl+a takes every row that is loaded and enabled. ArrowRight and ArrowLeft open and close a branch. Moving past the edge of a windowed list sends `:range`, and the cursor goes to the new row when it is there. A selection that the event rules refuse is put back.
- **A table** with a `:selection-mode` has a column for `✓`, Space chooses and `s` sorts. With `:none` it keeps Space for the sort, as in 0.1.0.
- **Popovers and the list of a combobox** float over the flow, below their anchor or above it, and stay on the screen. The focus goes into a popover and may leave it. Escape closes the list first, then the popover, then the dialog.
- **Context menus** open with Shift+F10, F8 or the right button; `:open` has the key path of the node, for a row without a menu of its own that of its list. A press elsewhere closes the menu and does nothing else.
- **`:dismiss`:** a left press outside a popover or dialog with `:any` sends `:close` and then goes on; a press on the anchor is not outside. `:none` takes Escape away too.
- **The status row** shows the tooltip of the row or node with the focus, else the address of a focused link. The backend opens no address itself.
- **Notes:** `:error`, `:description` and `:busy` are lines below the node. Before 0.5.0 a field did not show the first two.
- **Room:** a `scroll` pane takes at most half the content rows and scrolls the focus into view; nothing scrolls sideways. The divider of a `split` moves by 5%.
- **Secrets:** below a secret node the value of a slider, a switch, a progress bar or a radio group, the chosen rows, their number and the address of a link are neither on the screen nor in a capture.
- **Rules:** new facts `:mode`, `:light`, `:firm` and `:anchor`, the table `:mode-binding` for keys that change with what a node does, the derived `:dismissed`, and one rule of rank 22 for Escape on a popover.

Verified on SBCL 2.6.11 on Windows, on ui-protocol 0.22.0: 329 tests, with `vocabulary` and `selection` among the gallery probes. No CI test leg, no other Lisp, no other OS and no real console ([ui-backend-tui#4](https://github.com/egao1980/ui-backend-tui/issues/4)).

### Text, chords, the end of the loop and constraints in a terminal

`ui-backend-tui` **0.6.0** ([#17](https://github.com/egao1980/ui-backend-tui/issues/17), [#9](https://github.com/egao1980/ui-backend-tui/issues/9), [#10](https://github.com/egao1980/ui-backend-tui/issues/10)) and **0.7.0** ([#7](https://github.com/egao1980/ui-backend-tui/issues/7)). Demo with two videos: [cl-stack-demos `harness/ui-tui/`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-tui).

- **Caret and selection.** The backend says `:text-selection`, and all of [the text rules](#the-caret-of-a-text-field) hold, for a person too: Shift with an arrow, Home or End selects, Ctrl+z undoes, Ctrl+y or Ctrl+Shift+z does it again. A program's own shortcut on these keys goes first. The caret stands between whole grapheme clusters. A `:value` the program sets leaves the caret at its index and ends the undo steps.
- **Chords** are canvas-protocol's (`key-chord-p`, `key-event-chord`; its `key-chords.json` is part of the tests): `Ctrl+é` and `Alt+ж` are shortcuts, `Mod` is Ctrl. Most terminals report Ctrl only with an ASCII letter.
- **The end of the loop.** A run hosted with `make-ui-tui-program` ends in `tui-end`, so also when the input is gone or an error went through the loop.
- **`constrained`** is in a system of its own, `ui-backend-tui/layout`; a program without constraints does not load `ui-layout`. Without that system it is a stack.
  - Constraints are in logical pixels, a cell is 8 by 16. Each *edge* goes to the nearest cell, a half up (`floor(e + 1/2)`), and a size is the difference of two edges. So neighbours that share an edge neither overlap nor leave a gap, and a child of whole cells keeps its size at any place. (`round` to even would not do the second.)
  - The sizes are view facts of `:display`, told when the screen is drawn. A program follows the width with the subscription `(view-fact (layout-fact-name '("main" "page") :width) '(:width))`.
  - The first container of a window fills it. Elsewhere, and where the window is too small, a container is as high as its contents. A child is cut at its rectangle, a `scroll` fills it. A field has a least width and no natural one, so typing moves nothing.
  - A secret text counts as 8 marks, on the person's screen too: neither a fact nor the place of a neighbour tells its length.
  - A layout that cannot hold keeps the last rectangles (a stack when there are none) and logs `layout-report-text` as a warning, once until a layout holds again.
  - A new width takes about 1 ms for `:workbench` and for `:dialog` (median, SBCL on Windows), most of it for measuring the contents; the solve in the session is about 0.2 ms.

Verified on SBCL 2.6.11 on Windows, on ui-protocol 0.23.0: 384 tests. Not run: CI, another Lisp or OS, a real console.

### U6 contract decisions

| # | Decision | Instead of / why |
|---|----------|------------------|
| 1 | The backend is built on tui-protocol's public interface (canvas, messages, `run-tui`, widgets) and has no native code | Not on terminal-protocol's cells directly and not on a tty binding: tui-protocol already owns input decoding, diffed frames and the loop, and its in-memory terminal makes every test portable |
| 2 | One window on screen at a time; F6 switches; dialogs, the chooser, alerts and menus are overlays in the same terminal, ranked 20, 30, 40, 50 over the window's 10 | Not tiled windows: a 80 × 24 screen has no room, and a rank per kind makes "what takes the keys" one rule |
| 3 | Every node class is in the mapping table or is declared unsupported; `chart`, `drawing-view` and raw HTML are unsupported | Not a silent drop and not a fake chart: `ui-unsupported-node` with its two restarts is the protocol's answer, and the program chooses |
| 4 | Fixed screen grammar: title row, optional menu row, scrolling content, status row | Not a layout the program composes: every program gets the same places for the title, the menus and the tray, and tests can name rows |
| 5 | Layout is in whole cells; a vertical flow is sums, with no solver | Nothing competes for height in a flow that scrolls, so there is nothing to solve |
| 6 | A horizontal row is solved with optimize-protocol on the Cassowary backend, and the problem is exported as data (`ui-tui-row-problem`) | Not hand-written "shrink the last child" code: [Layout constraints](#layout-constraints) says the terminal solves through optimize-protocol, strengths say who gives way, and UY can add the `constrained` container on the same road. Only rows are solved in 0.1.0 because only there do children compete |
| 7 | Keys and mouse become events through one logic-protocol rule set that is data; the backend takes `:rules` | Not a `case` on the key: the workspace rule (rules go through the logic family), and a program rebinds a key by adding a fact |
| 8 | The rules are compiled once, in `make-ui-tui-backend`; a rejected rule signals there, with logic-protocol's `drop-rule` | Not at the first key press, where the error would surface inside a commit as a `ui-backend-error` far from its cause |
| 9 | Intents have ranks; the lowest wins; defaults use 20 to 60 | Not rule order: ranks are data, and a program's rule below 20 overrides a default without editing it |
| 10 | A modal surface stops the menu bar, the tray, window switching, menu shortcuts and presses behind it; Ctrl+c still closes the window | A dialog that F10 can leave is not modal; the user must still be able to leave the program |
| 11 | The file chooser is a path field | Not a directory browser in 0.1.0: it needs pathlib listing, filters and scrolling of its own; the events are the same, so it can grow later without a contract change |
| 12 | An alert with no buttons shows `[ OK ]`, and Enter gives `:close` | An alert nobody can dismiss by key would trap the user |
| 13 | Native state changes before the event, and a node with no handler still changes | As the headless backend and every toolkit; the probes compare trees after every commit |
| 14 | `backend-capture` returns rows of text; the capability is `:capture :text` | Not pixels: no image-protocol and no font in a terminal backend, and an agent reads text better. The protocol's wording follows it since ui-protocol 0.10.0 (ui-protocol#33) |
| 15 | `:resize` reports cells × 8 × 16 logical pixels; a window's `:width` and `:height` are ignored | Programs written for pixel backends get numbers of the usual size; the terminal owns the real size |
| 16 | Two clocks: `:real` and `:virtual`; the virtual one behaves as the headless backend's | So `ui-wait-for` and timers are tested with no sleep, and the probes advance both backends alike |
| 17 | The clipboard is in memory, per backend | Not OSC 52: support varies by terminal and it cannot be read back in a test |
| 18 | Three ways to drive: `run-ui` on a terminal, a hosted tui program, no loop | `run-ui` is what programs call; hosting lets a tui application embed a ui program and gives the tests tui-protocol's own headless terminal; the loop-free driver makes 200 of the tests plain function calls |
| 19 | The end of the input ends the run as `:quit` does, and `run-ui` returns the model | Not an error: a closed terminal is the user leaving |
| 20 | The run-taking functions are UI-thread only and signal `ui-wrong-thread` | The same rule as every backend op; another thread uses `ui-call`, or the agent functions |
| 21 | No view link in 0.1.0: the terminal is the backend's own surface | Honest and small: UD's views are for remote surfaces; a second terminal on one run is its own slice |
| 22 | tui-backend-tty is not a dependency; the program passes the terminal | It needs CFFI and a console; the backend and its tests must load anywhere |
| 23 | No new condition class; one restart path is tested end to end (`drop-rule`), next to `use-placeholder` and `skip-node` | The protocol's conditions cover every failure here |
| 24 | The rule data (`src/rules.lisp`) is part of the contract and already implemented | The rules are the specification of keys and focus; the solver builds the facts and performs the intents |

---

## Self-drawn backend on Impeller (UI)

**Status (2026-12-25): survey and contract, written before any code ([cl-stack#1201](https://github.com/egao1980/cl-stack/issues/1201)). Nothing here is built, no repository exists yet and nothing was downloaded.** The owner, asked "shall we add more backends - like the one behind Flutter?", chose: "Let's do both - widget streaming (A) and Impeller". This section is Impeller: Lisp draws every node itself on a GPU 2D renderer, with no native widgets. It reverses the non-goal "a widget toolkit drawn by us" for this backend and takes over the natives of slice U4. Rows marked *owner* are the owner's words or earlier decisions of this brief; rows marked *lane* are this contract's readings, for review.

### Survey (2026-12-25)

Read from primary sources on the web; nothing was downloaded, built or run for it. The macOS spike of 2026-11 ([native-ui.md §5](../research/native-ui.md), spike 5.6) is the only thing ever run. "Not confirmed" means no primary source was found or the artifact was not opened.

**Impeller's standalone C interface** ([README](https://github.com/flutter/flutter/blob/master/engine/src/flutter/impeller/toolkit/interop/README.md), [`impeller.h`](https://github.com/flutter/flutter/blob/master/engine/src/flutter/impeller/toolkit/interop/impeller.h), [`BUILD.gn`](https://github.com/flutter/flutter/blob/master/engine/src/flutter/impeller/toolkit/interop/BUILD.gn)):

| Point | Finding |
|-------|---------|
| What it offers | One header, 20 opaque reference-counted handle types, structs passed by pointer. Contexts (OpenGL ES, Metal, Vulkan); surfaces (a wrapped GL framebuffer, a wrapped Metal drawable, a Vulkan swapchain Impeller makes from a `VkSurfaceKHR`); a display-list builder (save, layer, transform, clip by rectangle, oval, rounded rectangle and path; draw paint, line, dashed line, rectangle, oval, rounded rectangle, path, shadow, texture, paragraph, another display list); paths; paints with blend modes, stroke settings, gradients, colour, image and mask filters; textures from raw RGBA8888 pixels or a GL texture; fragment programs compiled by the bundled `impellerc`; typography contexts with system fonts and registered fonts; paragraph styles and a paragraph builder |
| Text | Paragraph layout is built in (Skia's paragraph module, HarfBuzz and ICU inside, ICU data bundled). A paragraph answers its sizes and baselines, line metrics, the word around an index, and a glyph cluster's box and direction from an index or from a point. Text goes in as UTF-8; **every index is a UTF-16 code unit**. Not in the header as read: rectangles for a range, inline placeholders, font metrics outside a paragraph, font features |
| What is absent | No CPU renderer and no Direct3D context. No offscreen target and no pixel readback of its own. No image decoding (raw pixels only, one pixel format). No windows, input, text editing, clipboard, cursors or accessibility |
| Threads | Objects are thread-safe reference-counted handles, with two exceptions the header states: an OpenGL ES context is created, used and collected on one thread; a typography context is not thread-safe. Display lists are immutable and may be built anywhere |
| Distribution | Prebuilt `impeller_sdk.zip` per engine commit, from Flutter's CI: `https://storage.googleapis.com/flutter_infra_release/flutter/<engine-sha>/<platform>/impeller_sdk.zip` for `windows-x64`, `windows-arm64`, `linux-x64`, `linux-arm64`, `darwin-arm64`, `darwin-x64` and Android. The engine commit of a stable release is in `bin/internal/engine.version` at its tag. Contents per `BUILD.gn` (the zip was not opened): the header, a C++ wrapper, three examples, the shared and the static library, `impellerc`. The build is CI's `host_debug`; the README says to strip before shipping. No list of SHA-256 sums is published: the bucket gives MD5 and CRC32C, and an in-toto provenance file sits beside each zip |
| Current pin candidate | Flutter 3.50.4 stable (2026-12-21), engine `9cd60c2018612c4602571f959abc20236181c996`. Zip sizes from the bucket's listing: windows-x64 108,142,797 bytes, linux-x64 23,035,443, linux-arm64 22,526,952, darwin-arm64 252,237,594, darwin-x64 254,424,557 |
| Source build | Target `//flutter/impeller/toolkit/interop:sdk` in the Flutter engine tree: depot_tools, a `gclient sync` of the engine, Visual Studio with the Windows SDK on Windows. Checkout size and build time: not confirmed (one third-party report: 1.5 hours for one Windows target in a VM) |
| Windows | OpenGL ES and Vulkan are compiled in by the build defaults (read from `args.gni`; that the prebuilt DLL has both is inferred). OpenGL ES: the library loads no GL itself; the embedder makes a context current and passes a function resolver. Windows has no system OpenGL ES, so the context comes from ANGLE (`libEGL.dll`, `libGLESv2.dll`, Direct3D 11 underneath) or from a driver's ES profile. Vulkan: Impeller creates the instance and device itself and takes a surface. No first-hand report of the standalone library on Windows was found |
| Licence | BSD 3-clause (the Flutter Authors). Linked in: Skia (BSD-3), HarfBuzz (MIT-style), ICU (Unicode licence), FreeType (FTL), by the build files; a ready notices file for the standalone SDK: not confirmed |
| Stability | None promised: the header says so, and a context is refused unless the caller's version constant equals the library's. Header and library must come from one zip. The header's version was 1.4.0 in the 2026-11 spike and on `master` today; in the 3.50.4 zip: not confirmed |
| Users outside Flutter | Bindings for Rust ([impellers](https://github.com/coderedart/impellers)), .NET ([NImpeller](https://github.com/AvaloniaUI/NImpeller), with an Avalonia backend), Go, Nim, and Common Lisp ([borodust/aw-impeller](https://github.com/borodust/aw-impeller), MIT, three commits, platforms not documented; a Linux example with SDL3 exists). Several build the library themselves, with patches for what upstream lacks (offscreen surfaces with readback among them) |

**What must come from elsewhere:**

| Need | Candidates | Finding |
|------|-----------|---------|
| Windows, input, IME, clipboard, cursors, HiDPI | **SDL 3.4.22** (zlib, 2026-12-01) | The only candidate with all of it behind a C interface: OpenGL ES, Vulkan and Metal windows; text input with composition events, the candidate window's place (`SDL_SetTextInputArea`) and an option to draw the composition itself; clipboard with MIME types; system and custom cursors; per-monitor scale; native handles (`HWND`, `NSWindow`, X11, Wayland) through window properties; windows and text input on the main thread. Official Windows binaries and source archives on its release page |
| | GLFW 3.5.1 (zlib) | Committed characters only: no composition, no candidate placement (its IME pull request is still open). Text-only clipboard. Impeller's own examples use it |
| | sokol_app, RGFW, winit | sokol_app makes its own Direct3D or GL 4 context on Windows; RGFW's IME and clipboard are not confirmed; winit is Rust with no C interface |
| OpenGL ES on Windows | ANGLE (BSD-3) | **The ANGLE project publishes no binaries.** Sources found: a source build (its own build, or the vcpkg port `angle`), or copies from another product's installation. The Flutter Windows engine links ANGLE statically, so its artifacts give no DLL; whether the Windows `impeller_sdk.zip` carries one: not confirmed (the build file lists none) |
| Accessibility | **AccessKit**, `accesskit-c` 0.24.0 (MIT or Apache-2.0, 2026-12-06) | A self-drawn window is one opaque rectangle to a screen reader until the program pushes a tree. AccessKit takes tree updates (roles, names, values, bounds, actions) and serves UI Automation on Windows (an adapter on the `HWND`), NSAccessibility on macOS and AT-SPI on Linux; action requests come back through a callback. One release zip for all platforms (71,763,891 bytes, SHA-256 `648da01c966ad94aef91d15b3af3ffb1f988c137368608b441e3ca4e949cc186`), or a Rust build. Single- and multi-line text inputs are supported; rich text is not. Breaking releases are frequent. Used by egui, Slint, Bevy, Freya and Xilem. The alternatives are a hand-written provider per platform |
| Text editing | none | No library edits text for a self-drawn toolkit. The backend owns the caret, selection, movement by cluster and word, the composition drawn inline, the clipboard and what a screen reader hears of it, on top of the paragraph's metrics |

**Skia and Vello on the same points**, so the choice is on record:

| | Impeller standalone | Skia | Vello |
|---|---|---|---|
| Official C interface | Yes, one header | No (removed in milestone 106). A fork's C shim exists for SkiaSharp | No (Rust; a third-party C ABI for .NET only) |
| Prebuilt binaries | Official, per engine commit | None from Google; third parties (SkiaSharp's NuGet natives, JetBrains skia-pack in C++) | None found |
| Windows graphics | OpenGL ES (needs ANGLE or a driver's ES profile), Vulkan | Direct3D, GL, Vulkan; a CPU rasteriser | wgpu (Direct3D 12, Vulkan); a CPU renderer (`vello_cpu`) |
| Without a GPU | No | Yes | Yes |
| Paragraph layout | Built in and in the C interface | In C++ only; not in the C shim | None (glyph runs; layout is another crate) |
| Licence | BSD-3 | BSD-3 | Apache-2.0 or MIT |
| Stability | None; exact version match | None; a milestone every four weeks | None; 0.x |

Reading (*lane*): Impeller is usable from C on Windows by its own documents, and nothing found says otherwise; it has not been run on Windows by us or, as far as found, by anyone who wrote it down. It is the only one of the three with an official C interface, official binaries and paragraph layout behind that interface. Its costs against Skia are no CPU renderer, no Direct3D and no readback of its own. The owner's choice stands; slice UI1 is where it is proved or refuted on this workstation.

### Decisions

| # | | Decision | Instead of / why |
|---|---|----------|------------------|
| 1 | *owner* | A self-drawn backend on Impeller is built, beside the Flutter view end ([cl-stack#1200](https://github.com/egao1980/cl-stack/issues/1200)) | "Let's do both - widget streaming (A) and Impeller". The research's estimate for a drawn toolkit, about a year for one developer, is not withdrawn: the slices below are cut so each one is useful alone |
| 2 | *owner* | The window layer is SDL3 | Decision 4 of this brief (zlib allowed, "SDL3 for the U4 Impeller canvas"). The survey agrees: GLFW has no composition events |
| 3 | *lane* | Five repositories. Natives: `cl-stack-impeller`, `cl-stack-sdl3`, `cl-stack-accesskit` (slice UI5), `cl-stack-angle` (only if decision 7 needs it). The drawing layer: `canvas-backend-impeller`. The backend: `ui-backend-impeller` | The names this brief already proposed (`cl-stack-sdl3`, `cl-stack-impeller`, `canvas-backend-impeller`) and the pattern of `cl-stack-iup` under `ui-backend-iup` and of `canvas-backend-svg`. One native library per repository, as `cl-stack-osqp` and `cl-stack-highs` |
| 4 | *lane* | Each native wrapper is a CFFI binding **generated from the vendored header**, generated output committed, with a hand-written package beside it, the library loaded at ASDF load from the overlay by absolute path, and a version check after the load | `cl-stack-iup`'s contract, which this repeats rule for rule. Not a third-party Lisp binding (aw-impeller, cl-sdl3): the stack's natives are its own, pinned and tested. A header that changes with every engine roll is regenerated, not edited |
| 5 | *lane* | **Impeller's library is taken prebuilt** from the pinned `impeller_sdk.zip`, checked against a SHA-256 recorded in the build script, stripped, and published as the overlay. The pin is a Flutter stable release's engine commit. Package version: the header's version plus a revision (`1.4.0.0`), the engine commit in `ORIGIN` | **A departure from `cl-stack-osqp` and `cl-stack-iup`, which build from source and take no prebuilt binary.** A source build is the Flutter engine: depot_tools, an engine checkout and hours per platform. The artifact is the project's own CI output with provenance beside it. Open for the owner (question 1) |
| 6 | *lane* | SDL3 is built from its source archive with CMake, static C runtime on Windows, as `cl-stack-iup` builds IUP. Version `3.4.22.0`. The binding covers the headers the backend uses (init, video, events, keyboard, mouse, clipboard, properties, timer, dialog, the GL, Vulkan and Metal entry points), not all of SDL | The precedent, and a small build. No variadic function is bound (`SDL_Log`, `SDL_SetError`): the generator skips them by rule |
| 7 | *lane* | **Graphics: OpenGL ES on Windows and Linux, Metal on macOS.** The backend draws into a framebuffer it owns and reads pixels back with `glReadPixels`, so capture and pixel tests exist on every platform. On Windows the ES context is asked of SDL, which tries the driver's ES profile and then ANGLE. Slice UI1 first tries, with no further download, the driver's ES profile and Vulkan on this workstation, and records what works | Vulkan needs no extra library but gives no readback: no `backend-capture`, no pixel test. ANGLE is what Flutter itself uses on Windows, and with Direct3D's software device it may give pixels on a machine with no GPU (not confirmed). If the driver's profile does not serve, ANGLE must be built from source in `cl-stack-angle`: open for the owner (question 2) |
| 8 | *lane* | **Drawing is data first.** The widgets produce a draw list, canvas-protocol's ([canvas-protocol#40](https://github.com/egao1980/canvas-protocol/issues/40)); `canvas-backend-impeller` turns a draw list into a display list and answers text measurement. The backend never calls Impeller for a widget | Golden draw lists are the tests, as golden op lists are the reconciler's. An agent and a debugger read what is on screen as data. A second renderer (SVG for a picture with no GPU, Skia or Vello if Impeller fails) replaces one system |
| 9 | *lane* | `ui-backend-impeller` is two systems: `ui-backend-impeller/core` with no native dependency (widgets, layout, input rules, focus, text editing, the accessibility tree as data), and `ui-backend-impeller` (the core with SDL3, Impeller and AccessKit: window, frames, events, capture) | The core's tests run on every platform with no display, GPU or native library, as `ui-backend-tui`'s do. **Answered by the owner (question 5): the core stays here for now and is later extracted to `ui-backend-rendered`**; the rules that make that a move are in [The look and the core's home](#the-look-and-the-cores-home-2026-12-25) |
| 10 | *lane* | **Geometry is ui-layout's.** Every rectangle comes from a layout solved through ui-layout: `constrained` as written, the other containers through constraint sets ui-layout provides ([ui-layout#5](https://github.com/egao1980/ui-layout/issues/5)). Content sizes come from text measurement and are reported as view facts. An impossible layout keeps the last rectangles and logs the report | "What the backends get" in the UY contract. No private layout code in the backend: the gaps are filed on ui-layout |
| 11 | *lane* | **Input, focus and surfaces are a logic-protocol rule set that is data**, in the shape of `ui-backend-tui`'s: facts for nodes, rectangles under the pointer, focus and the message; derived: the surface on top, the focus order, the intent of lowest rank. A program adds or replaces rules | The workspace rule (rules go through the logic family) and the owner's direction ("use full power of Lisp, datalog, sat etc"). A key binding is a fact; what is modal is one rule |
| 12 | *lane* | **The look is data**: a theme is a table of tokens (colours, radii, paddings, type sizes) the widgets read; the default theme is in the backend. Dark and light follow the system appearance | A self-drawn backend has no platform look to inherit. Whether a run may hand a view a token set is this brief's open question 22; until answered the theme is an argument of the backend. **Which look (question 4, answered): canvas-protocol's default theme of 0.9.1**, read as data from canvas-protocol, not kept in the backend ([The look and the core's home](#the-look-and-the-cores-home-2026-12-25)) |
| 13 | *lane* | One thread: the UI thread is SDL's thread and the thread of the GL context and of the typography context. On macOS it is the initial thread | Each of the three requires it ([Threading](#threading-and-the-main-thread-rule-ui)) |
| 14 | *lane* | Frames are drawn when something changed: at `backend-commit`, on a resize, an exposure, a hover or focus change, a timer of the backend (caret, spinner). No continuous render loop | A tool window that sits idle uses no GPU and no CPU |
| 15 | *lane* | Accessibility is AccessKit, fed from the protocol's own agent tree (`ui-tree`: role, name, state, actions) plus the backend's rectangles; an assistive action takes the path of the user's own input | The tree an agent reads and the tree a screen reader reads are one. The roles of slice UN are ARIA's and AccessKit's already (O23) |
| 16 | *lane* | Windows first, then macOS and Linux as their own slice. Other Lisps than SBCL are not a goal of the first releases | The owner's workstation; the macOS path is the one the spike ran; CI test legs are off |
| 17 | *lane* | U4 (`drawing-view`, charts on a GPU) is not built separately: it falls out of UI2 and UI3 | Same natives, same drawing layer; a `drawing-view` is a node whose draw list the program gives |

### Repositories and systems

| Repository | System (package) | Depends on | Holds |
|------------|------------------|------------|-------|
| `egao1980/cl-stack-impeller` | `cl-stack-impeller` (`cl-stack-impeller.ffi` generated; `cl-stack-impeller` by hand); `cl-stack-impeller/generator` | cffi, asdf-native, float-features | The library as overlays (`windows-amd64` first; `linux-amd64`, `linux-arm64`, `darwin-arm64`, `darwin-amd64` with UI6), found in `$CL_STACK_IMPELLER_NATIVE`, `native/`, `lib/<pair>/` and loaded at ASDF load; the version check (`ImpellerGetVersion` against the header's constant); float-trap macros; handle macros that release on exit; a helper of about ten OpenGL ES calls resolved through the context's resolver (framebuffer, texture, `glReadPixels`), for the owned framebuffer |
| `egao1980/cl-stack-sdl3` | `cl-stack-sdl3` (`.ffi` generated; hand-written beside it); `/generator` | the same | SDL3 as overlays for the same pairs; `open` and `close`; the main-thread check; events read into Lisp values |
| `egao1980/cl-stack-accesskit` (UI5) | `cl-stack-accesskit` | the same | accesskit-c as overlays; tree updates from Lisp data; the three adapters |
| `egao1980/cl-stack-angle` (only by question 2) | `cl-stack-angle` | asdf-native | `libEGL.dll` and `libGLESv2.dll` for `windows-amd64`, built from source, loaded before SDL asks for a context |
| `egao1980/canvas-backend-impeller` | `canvas-backend-impeller` | canvas-protocol (with the draw list), cl-stack-impeller, image-protocol | A draw list to a display list; text measurement on Impeller's paragraphs, with the conversion between Lisp string indices and UTF-16 code units; images as textures; charts drawn through the draw list. No window, no ui-protocol |
| `egao1980/ui-backend-impeller` | `ui-backend-impeller/core` | ui-protocol, canvas-protocol, ui-layout, logic-protocol with logic-backend-datalog, bordeaux-threads | The widgets (a node, its state and its rectangle to a draw list), the layouts, the rule set, focus, text editing, the accessibility tree as data, the backend's snapshot. Backend class `impeller-backend`, `make-impeller-backend`, as `iup-backend` |
| | `ui-backend-impeller` | the core, canvas-backend-impeller, cl-stack-sdl3, cl-stack-impeller, cl-stack-accesskit (from UI5) | The window, the loop, frames, native events to the rules, the clipboard, cursors, the IME, capture, the AccessKit adapter |

No third-party Lisp dependency is added beyond cffi, bordeaux-threads and float-features, which the stack's natives already use. Only exported names of every protocol are used; what is missing is filed on its owner (below).

### Threading and the main-thread rule (UI)

- **One UI thread.** `backend-start` opens SDL on the calling thread, which becomes the UI thread: SDL's windows and events, the GL context and Impeller's OpenGL ES context, the typography context and every paragraph live on it. On macOS it must be the initial thread: `backend-requires-main-thread-p` is true there and false on Windows and Linux, as for IUP; `ui-not-main-thread` and its `run-on-main-thread` restart are the protocol's.
- **The loop** is a toolkit loop: `backend-run-loop` waits in SDL's event wait. `backend-wake` and `backend-call` push an SDL user event from any thread (the one SDL call other threads make); its handler runs the queued calls and one `ui-run-step`.
- **No re-entry.** A native event is turned into `ui-dispatch` only between ops. A live resize on Windows runs inside the system's own modal loop: the backend redraws from an event watch there (a layout session update and a frame, no reconcile) and delivers `:resize` when the loop returns. The file dialog is SDL's asynchronous one: its answer arrives as an event, so there is no nested loop.
- **Display lists** may be built off the UI thread (they are immutable and thread-safe); the first releases build them on it.
- **Float traps** are masked around the loop, every callback and every op (`with-toolkit-float-traps`); the bindings have their own macro, as `cl-stack-iup`.
- **No C varargs** are bound, by the generator's rule and a test.
- **Order of shutdown.** Every Impeller object is released before the GL context and the window go; `backend-stop` does it in that order on every way out and is idempotent.
- **Tests** create windows hidden; one test per platform shows a window without activating it.

### What can be checked without a GPU

| Needs | What is checked |
|-------|-----------------|
| Nothing native (`ui-backend-impeller/core`, any OS, no display) | The mapping of every node class; rectangles from ui-layout with canvas-protocol's fixed measurer; the draw list of each widget in each state, golden; hit testing; the rule set, focus order and every key and pointer message to its event; echo; text editing as a script of keys to value, caret and selection; the accessibility tree as data; each `ui-act` action against the headless backend's messages; the gallery probes against the headless snapshot, N of M programs and K of L commits |
| The native libraries, no window and no GPU | The libraries load from the overlays at ASDF load; versions; the missing-library conditions and restarts; generated bindings equal the generator's output. **Paragraph layout and hit testing with real fonts**: a typography context takes no graphics context by its signature, so metrics should need no GPU (to be confirmed in UI1) |
| A GL context: a GPU, or software GL (Mesa's llvmpipe on Linux; ANGLE on Direct3D's software device on Windows, not confirmed) | Pixels: each draw operation read back, a widget's picture, `backend-capture` as an image-protocol image, the window smoke tests |
| A person | A real input method (Japanese, Chinese, Korean); NVDA and Narrator on Windows, VoiceOver on macOS, Orca on Linux; recorded in the backend's README |

CI test legs are disabled by the owner: until they return, every claim above is a local run on one machine and is reported so.

### Slices

Each slice is a queue item of its own with its contract tests written first (team-solve). UI1 is phase 2 of [cl-stack#1201](https://github.com/egao1980/cl-stack/issues/1201); the later ones were filed when UI1 had shown that Impeller draws on Windows (the items are listed under [UI1 as built](#ui1-as-built-cl-stack-sdl3-34220-cl-stack-impeller-1400)).

| Slice | Delivers | Acceptance (Rove; Windows x86-64, SBCL) |
|-------|----------|------------------------------------------|
| **UI1** | `cl-stack-impeller` 1.4.0.0 and `cl-stack-sdl3` 3.4.22.0 for `windows-amd64`: natives, generated bindings, loading, conditions. **A window with one drawn frame** | Both libraries load from their overlays at ASDF load and report their versions; the missing-library condition with `use-value`, `retry` and `continue` against an empty directory; no variadic prototype bound; the committed bindings equal the generator's output. A paragraph ("Impeller from SBCL — Привет, 日本語, مرحبا") is laid out with no window: positive sizes, one line at a wide width and more at a narrow one, a glyph box for an index and the index back from its centre. **The frame**: a hidden SDL window with an OpenGL ES context; an Impeller context; a display list (white fill, a red rectangle at known coordinates, the paragraph); drawn into an owned framebuffer and read back: the rectangle's centre is the red given, a corner is white, the paragraph's box holds pixels that are not white; then presented to the window once with no error. A wake from a second thread reaches the loop. Recorded in the README: which of the driver's ES profile, ANGLE and Vulkan worked on this machine, the library's size before and after stripping, the time to the first frame |
| **UI2** | The draw list in canvas-protocol ([canvas-protocol#40](https://github.com/egao1980/canvas-protocol/issues/40), its own run) and `canvas-backend-impeller` 0.1.0 | Each draw operation and paint read back as pixels at known points; clips and transforms; an image as a texture; text measurement answering the protocol with Lisp string indices for Latin, Cyrillic, CJK, Arabic and emoji clusters, with the UTF-16 conversion as its own table of cases; a chart of each kind drawn; a draw list the renderer cannot draw signals with its restarts. Demo |
| **UI3** (built, [as built](#ui3-as-built-ui-backend-impeller-010)) | `ui-backend-impeller` 0.1.0: the 0.9.0 vocabulary as drawn widgets, geometry from ui-layout ([ui-layout#5](https://github.com/egao1980/ui-layout/issues/5)), the rule set, focus, pointer and keys, menus, dialogs and alerts drawn in the window, scrolling, the theme, HiDPI, the clipboard, cursors, capture. Text fields show and select but edit only by whole-value `:change` until UI4 | In the core, with no native library: `backend-supports-p` is true for every class of the mapping table and false otherwise, and each unsupported class signals `ui-unsupported-node`; exact rectangles; golden draw lists per widget and state (normal, hover, pressed, focused, disabled, busy); every default key and pointer message; modality; each `ui-act` action; the gallery probes against headless for `(gallery-names :all t)`, `:vocabulary` and `:selection`, printed as N of M. With a window: each gallery program drawn and captured, the capture not blank and of the window's size in physical pixels; `ui-act`, `ui-tree` and `ui-send` from a second thread into a run blocked in the loop; the three ways out of the loop. Demo |
| **UI4** (built but for a person's check, [as built](#ui4-as-built-ui-backend-impeller-020)) | Text input: editing in `text-input`, `textarea`, `number-input`, `combobox` and the file chooser's path: caret, selection by keys and pointer, movement by cluster, word and line, the clipboard, undo, bidirectional text, the IME with the composition drawn inline and the candidate window placed at the caret | The editing model in the core as scripts (keys in; value, caret, selection and events out), with the fixed measurer and with real paragraphs; caret and selection rectangles for mixed-direction text; composition: SDL text-editing events injected into the loop give the composition state, a commit gives one `:change`, a cancel gives none, and the text-input area reported to SDL is the caret's rectangle; controlled inputs keep the caret across the model's echo. A person's check with a real input method, recorded |
| **UI5** (built, checked with Narrator, [as built](#ui5-as-built-cl-stack-accesskit-02400-ui-backend-impeller-030)) | Accessibility: `cl-stack-accesskit` 0.24.0.0 and the bridge | In the core: the accessibility tree of each gallery program as data, golden; every role of the protocol mapped to an AccessKit role, none left out; updates carry only what changed. On Windows: a UI Automation client in a second process reads the window's tree (names, roles, values, bounds), invokes a button and sets a field, and the program receives `:click` and `:change`; focus follows. A person's check with NVDA and Narrator, recorded. macOS and Linux adapters are declared and checked in UI6 |
| **UI6** | The gallery and conformance runs on Windows, then macOS (Metal, the initial thread) and Linux (EGL, X11 and Wayland): overlays for the other pairs, the probes on each, the `constrained` container, several windows, the tray, drag and drop, `drawing-view` | The UI3 to UI5 suites on each platform, each reported as run or not run; the gallery tool windows of slice UT shown on this backend; frame times for the 3002-node tree; the demos captured on the published versions |
| **UIR** | `ui-backend-rendered`: the native-free core moved out of `ui-backend-impeller` into its own repository, with the interface a host implements ([cl-stack#1214](https://github.com/egao1980/cl-stack/issues/1214)). After UI3; its place among UI4 to UI6 is the queue's | The core's suite passes there with no native library on the load path; no symbol of `cl-stack-impeller`, `cl-stack-sdl3` or cffi is reachable from its dependencies; `ui-backend-impeller`'s suite and captures are unchanged; a second host (an SVG renderer with the fixed measurer) draws one gallery program |

### What each slice needs from the protocols

| Owner | Need | Item |
|-------|------|------|
| canvas-protocol | The draw list as data, paints, text measurement as a protocol, a fixed measurer, a renderer generic (UI2, UI3) | [canvas-protocol#40](https://github.com/egao1980/canvas-protocol/issues/40), filed with this contract |
| ui-layout | The vocabulary's containers as constraint sets, children without keys, height that depends on width, scrolling content, nested containers, rectangles in window coordinates (UI3) | [ui-layout#5](https://github.com/egao1980/ui-layout/issues/5), filed with this contract |
| ui-protocol | A reader of a mounted node's props by key path on any run, and view facts with a subject, for content sizes (UI3); the agent state of a class outside the protocol (UI5) | [ui-protocol#47](https://github.com/egao1980/ui-protocol/issues/47): `ui-node-props` and node facts landed in 0.10.0; the agent state, extension props and the gallery's registration are open |
| ui-protocol | What `backend-capture` returns, by capability (UI3) | [ui-protocol#33](https://github.com/egao1980/ui-protocol/issues/33): landed in 0.10.0 |
| canvas-protocol | The default theme as exported data for both schemes, `canvas.css` generated from it, widget sizes and states as tokens (UI3) | [canvas-protocol#49](https://github.com/egao1980/canvas-protocol/issues/49): landed in canvas-protocol 0.11.0 ([canvas.md](canvas.md#canvas-protocol-0110--the-default-theme-as-data-canvas-protocol49)); the rest is [canvas-protocol#52](https://github.com/egao1980/canvas-protocol/issues/52) and [cl-stack#1234](https://github.com/egao1980/cl-stack/issues/1234) |
| cl-stack-iup | `iupdraw.h` bound (drawing, text size, read-back on an `IupCanvas`) and the key codes of `iupkey.h` (reuse in IUP). Done in 4.0.0.4 | [cl-stack-iup#7](https://github.com/egao1980/cl-stack-iup/issues/7) |
| ui-backend-iup | Nodes with no IUP control drawn on an `IupCanvas` from draw lists (reuse in IUP; after UI2 and UIR) | [ui-backend-iup#13](https://github.com/egao1980/ui-backend-iup/issues/13) |
| image-protocol | Decoded pixels as RGBA for textures, and an image from read-back pixels. Read from its interface when UI2 starts; nothing filed |  |

Not yet known, and filed when a slice meets it, never worked around: whether the protocol's reported props cover a text field's caret and selection for UI4 and UI5; whether an assistive action needs an origin of its own beside the display's and an agent's.

### What phase 2 (UI1) would download or build

Nothing below had been fetched when this was written. The owner has since approved the first two rows, and only those; what they held is in [UI1, the native part](#ui1-the-native-part-what-was-found-2026-12-25).

| Item | From | Size | Checksum | Licence |
|------|------|------|----------|---------|
| Impeller SDK, Windows x86-64, engine `9cd60c2018612c4602571f959abc20236181c996` (Flutter 3.50.4) | `https://storage.googleapis.com/flutter_infra_release/flutter/9cd60c2018612c4602571f959abc20236181c996/windows-x64/impeller_sdk.zip` | 108,142,797 bytes | No SHA-256 is published. The bucket's MD5 is `gfRJ14FWO0T9lvF0fQ3K+w==` (base64); the provenance file `impeller_sdk.zip.intoto.jsonl` beside it is read first and the SHA-256 it states is pinned in the build script | BSD-3, with Skia, HarfBuzz, ICU and FreeType inside; their notices are collected into the repository |
| SDL 3.4.22 source | The release `release-3.4.22` of `libsdl-org/SDL` on GitHub, the source archive | Not recorded in the survey; a few megabytes | GitHub's digest of the asset, pinned in the build script; the source archives also have signature files | zlib |
| Build tools | Looked for on the workstation, not run: CMake is on the path (Strawberry Perl's copy); the MSVC compiler is not on the path of a plain shell (it needs the Visual Studio developer environment; whether Build Tools are installed was not checked); no vcpkg. The machine has an NVIDIA GeForce RTX 3060, the Vulkan loader (`vulkan-1.dll`) and `d3dcompiler_47.dll`, which ANGLE needs | none unless Build Tools are missing: then that is filed, not worked around | | |
| Only by question 2: ANGLE source | `chromium.googlesource.com/angle/angle` at a pinned commit, or the vcpkg port | Not confirmed; a source build with its own toolchain download | A pinned commit | BSD-3 |

For UI5, later: `accesskit-c-0.24.0.zip` from the release of `AccessKit/accesskit-c` (71,763,891 bytes, SHA-256 above), or a Rust build of the same tag.

Not needed at any point: the Flutter SDK, Dart, depot_tools (unless question 1 or 2 is answered with a source build).

### Risks

1. **Unproved on Windows.** No first-hand report of the standalone library on Windows was found. UI1 is the smallest slice and answers it; if neither OpenGL ES nor Vulkan gives a frame here, the lane hands back with the evidence and the Skia row of the comparison.
2. **No stability promise.** Every re-pin regenerates the binding and may break `canvas-backend-impeller`. Decision 8 keeps the damage in one system.
3. **Debug-flavoured binaries.** The published SDK is CI's `host_debug` build. Whether it is fit to ship (size, speed) is measured in UI1; the fallback is the engine's source build.
4. **No readback in Impeller.** Capture stands on the owned framebuffer (decision 7). On Vulkan there is none.
5. **The size of a drawn toolkit.** Text editing, the IME and accessibility are each a project. The slices are ordered so that a tool window with buttons, lists, tables and trees works before any of the three is complete.
6. **AccessKit's releases break its interface** every few weeks: the binding is generated and pinned, as Impeller's.
7. **One machine.** With CI test legs off, Linux and macOS are not run at all until UI6.

### UI1, the native part: what was found (2026-12-25)

After the owner approved the two downloads ("Download both": the Impeller SDK for Windows and the SDL 3.4.22 source), and before any Lisp was written. This replaces the "not confirmed" rows of the survey for Windows; the text above is left as it was written.

- **Archives, checked before they were opened.** `impeller_sdk.zip` for `windows-x64` at engine `9cd60c2018612c4602571f959abc20236181c996`: 108,142,797 bytes, SHA-256 `2393bd4b2141c1cef7da06f763e6328645cbe0be03057dc9385fb4f38fa248df`, which is the subject digest of the provenance file beside it, and the bucket's MD5 agrees. `SDL3-3.4.22.tar.gz`: 15,668,511 bytes, SHA-256 `60311d7eb782ba4db8dcf29c01c25e04071973a464a31dd96016dcdbe3ec9427` (GitHub's digest of the asset).
- **The SDK zip** holds `impeller.dll` (6,887,424 bytes, SHA-256 `2efaac09fcbd346a2e930ca34ae0004ca3d36368aee8abd84e6d3bfb5577fc29`), its import library, a 407 MB static library, `impeller.h`, the C++ wrapper, `impellerc.exe`, three examples and a notice. The zip's size is the static library. The DLL imports `KERNEL32`, `USER32` and `SHLWAPI` only; its debug information is a separate file that is not in the zip, so there is nothing to strip. No OpenGL ES implementation is bundled.
- **The header** states version 1.4.0 and the library answers the same. 176 functions are exported. OpenGL ES and Vulkan are compiled in; Metal is not.
- **The licence notice** in the zip is a pointer: it names the Flutter engine's `sky_engine` LICENSE of that commit as the bundle's licence. That text, with the third-party notices, is not in the zip and must be in the repository before an overlay is published.
- **SDL3 builds from source** in about 30 seconds with CMake, Ninja and MSVC 19.52 (Visual Studio 2026 Build Tools), static C runtime: `SDL3.dll`, 3,012,096 bytes, system DLLs only.
- **Impeller draws on this workstation** (Windows 11, NVIDIA GeForce RTX 3060), shown by a C program against the two libraries ([`probe/probe.c`](https://github.com/egao1980/cl-stack-impeller/blob/main/probe/probe.c)):
  - a paragraph (Latin, Cyrillic, CJK, Arabic) is laid out with no window and no graphics context: one line at a wide width, four at 120;
  - SDL makes an OpenGL ES 3.0 context from **the driver's own ES profile** ("OpenGL ES 3.2 NVIDIA 610.88"), with no ANGLE; Impeller accepts it;
  - a display list (white, a rectangle, the paragraph) drawn into a framebuffer the program owns, with a depth and stencil attachment, reads back with `glReadPixels`: the rectangle's 10,000 pixels are `217 25 25` for the colour `0.85 0.1 0.1`, the rest white or text. The first row read is the bottom of the picture;
  - the same list draws to the window's framebuffer and swaps; a Vulkan context is created too.
- So decision 7 holds here without ANGLE, and question 2 stays open only for machines whose driver has no ES profile. Not tried: another GPU vendor, a machine with no GPU, a visible window, Linux, macOS.
- **Repositories** created the same day: [`egao1980/cl-stack-impeller`](https://github.com/egao1980/cl-stack-impeller) (the fetch script with its pins, the vendored header, the probe) and [`egao1980/cl-stack-sdl3`](https://github.com/egao1980/cl-stack-sdl3) (the build script, the 75 headers of the build, the licence texts). Each has an `.asd` that loads the native library and nothing else: no binding, no test, nothing published.

### UI1 as built (cl-stack-sdl3 3.4.22.0, cl-stack-impeller 1.4.0.0)

Both packages are published for `windows-amd64` only. Linux and macOS overlays are not built (UI6). Checked on one machine: Windows 11, SBCL, NVIDIA GeForce RTX 3060, the driver's own OpenGL ES profile. No CI test leg ran (test workflows are off); each verdict is a local `cl-repo.cmd test`.

- **`cl-stack-sdl3`**: `cl-stack-sdl3.ffi` is generated from 19 of SDL's headers by `cl-stack-sdl3/generator` (no compiler, no network): 281 functions, 851 constants, 46 structs and unions; variadic and `va_list` prototypes are skipped by rule, and a test proves the committed file equals the generator's output. Hand-written: `load-sdl3-library` and `check-sdl3-version`, `sdl3-library-not-found` with `use-value`, `retry` and `continue`, `sdl3-version-mismatch`, `sdl3-call-error`; `open-sdl3` / `close-sdl3`; `with-sdl3-float-traps`; `sdl3-main-thread-p`; `poll-event`, `wait-event` and `push-user-event`, with events as plists (`:quit`, `:user`, `:window`, keys, pointer, wheel, `:text-input`). 46 tests.
- **`cl-stack-impeller`**: `cl-stack-impeller.ffi` is generated from `impeller.h` the same way: 176 functions, 89 constants, 14 structs. Hand-written: loading and the version check (all 32 bits of the packed version), `impeller-library-not-found`, `impeller-version-mismatch`, `impeller-call-error`, `impeller-framebuffer-destroyed`; `with-impeller-handles` (a `let*` whose values are released in reverse order on any exit); `make-opengl-es-context` over a resolver function; `make-framebuffer`, `read-framebuffer` (an array `(height width 4)`, row 0 the top, RGBA; it sets and restores the pixel-pack state and reports a failed read), `bind-framebuffer`, `destroy-framebuffer`; `with-impeller-float-traps`. 45 tests.
- **The frame, from Lisp**: the acceptance row above holds as written. The rectangle's centre reads `217 25 25 255`, the corners white, 10,000 red pixels all inside the rectangle; the first frame is read back 85 ms after the test begins. Which graphics interface worked: the driver's ES profile ("OpenGL ES 3.2 NVIDIA 610.88"); ANGLE was not needed and not tried; a Vulkan context is created and released, nothing is drawn with it. The library is 6,887,424 bytes and has nothing to strip.
- **The licence texts travel with the DLLs**: each package's source paths hold `LICENSE`, `NOTICE` and `LICENSES/`.
- **Each run was team-solve**: contract and failing tests sealed first and checked against deliberately wrong prototypes, fresh step agents, verify, then an independent review and a test-first fix pass (SDL3: 3 defects; Impeller: 3 defects and 4 risks; each reproduced by a failing test before its fix).
- **Found on the way**:
  - `ImpellerGlyphInfoGetGraphemeClusterBounds` answers its rectangle with the x and y origins exchanged in 1.4.0. The tests assert what the library does; UI2's measurer corrects it. Not reported upstream: that is the owner's decision.
  - An Impeller context that outlives its OpenGL context kills the process some seconds later, with no condition ([cl-stack-impeller#2](https://github.com/egao1980/cl-stack-impeller/issues/2)). `with-impeller-handles` inside the GL context's extent avoids it.
  - Text input needs `SDL_StepUTF8`, which the fix pass calls outside the generated binding ([cl-stack-sdl3#2](https://github.com/egao1980/cl-stack-sdl3/issues/2)).
  - A package with one overlay could not publish: `download-artifact` unpacks a run's only artifact with no directory of its name ([cl-repository#587](https://github.com/egao1980/cl-repository/issues/587), fixed).
- **Demo**: [`harness/ui-impeller-frame`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-impeller-frame) on the published versions, with `demo-output.txt` and the read-back picture `frame.png` written through image-protocol.
- **The later slices are queue items**: UI2 [cl-stack#1237](https://github.com/egao1980/cl-stack/issues/1237), UI3 [cl-stack#1238](https://github.com/egao1980/cl-stack/issues/1238), UI4 [cl-stack#1239](https://github.com/egao1980/cl-stack/issues/1239), UI5 [cl-stack#1240](https://github.com/egao1980/cl-stack/issues/1240), UI6 [cl-stack#1241](https://github.com/egao1980/cl-stack/issues/1241), UIR [cl-stack#1214](https://github.com/egao1980/cl-stack/issues/1214).

### UI2 contract (canvas-backend-impeller 0.1.0)

Slice UI2 ([cl-stack#1237](https://github.com/egao1980/cl-stack/issues/1237)): canvas-protocol 0.12.0 draw lists drawn with Impeller, text measured on Impeller's paragraphs, images as textures. One system, `canvas-backend-impeller`, one package of the same name; repository [`egao1980/canvas-backend-impeller`](https://github.com/egao1980/canvas-backend-impeller). The sealed tests are the contract where this text and a test differ. Choices marked *lane* are this contract's and not the owner's; everything under "Measured" was read from one machine (Windows 11, SBCL 2.6.11, NVIDIA GeForce RTX 3060, the driver's OpenGL ES 3.2, cl-stack-impeller 1.4.0.0) and nowhere else.

What the owner's words ask of this slice. "Keep native free core in impeller for now but check if it can be reused in IUP - then extract it to ui-backend-rendered": so nothing here knows a node tree, a window or an event; the system takes a draw list and a place to draw, and its errors are canvas-protocol's, so that a core written against canvas-protocol alone can sit on it. "Impeller - there's a new look in canvas - check that or mimic zed": the look is data of canvas-protocol (the theme) and arrives here already resolved into paints and text styles; this system owns no colour and no metric. "steer towards recomposable dynamic applications and AI agent interaction": the unit is a plain list that can be built, compared and replaced at any moment, the unsupported set is data an agent can read before it draws, and every picture can be read back as pixels or as an image-protocol image. "use full power of Lisp, datalog, sat etc": acceptance of a pixel is decided by canvas-protocol's judge (a Datalog program), never by a tolerance written here. "when creating UI demos we need to record them", "as videos": `render-draw-list-image` is the frame source; the frames of a demo come from the renderer's own framebuffer, not from the screen.

**Dependencies.** `canvas-protocol` 0.12.0, `cl-stack-impeller` 1.4.0.0, `image-protocol` 0.4.0, `cffi`, `bordeaux-threads` (the last two are already in the closure). No window library: the caller makes an OpenGL ES context current and hands over a resolver, as `impeller:make-opengl-es-context` takes it. The tests add `cl-stack-sdl3` 3.4.22.0 for a hidden window.

#### Conditions

- `impeller-canvas-error` (a `canvas:canvas-error`): base of what this system signals itself; signalled as it is for a line of more than 100,000 dashes, before anything is drawn. A failed native call stays `impeller:impeller-call-error`; a draw list that is not valid stays `canvas:invalid-draw-list`; an operation that cannot be drawn is `canvas:unsupported-draw-operation`.
- `impeller-object-released`, reader `impeller-object-released-object`: a renderer, measurer, layout or texture was *used* after its release. *Lane, changed from the coordinator's decision 4:* releasing twice is not an error. Every release function answers true the first time and NIL afterwards, and `canvas:release-text-layout` on a released layout does nothing and answers NIL, as canvas-protocol's fixed measurer does; a core tested on the fixed measurer must not start failing on this one.
- `impeller-wrong-thread`, readers `impeller-wrong-thread-object`, `-owner`, `-thread`: an entry was called on another thread than the one that made the object. One restart, `continue`: make the call on this thread anyway (the caller vouches that the owner is not running). *Lane:* there is no dispatcher here; marshalling to the UI thread is UI3's.

#### The renderer

- `make-impeller-renderer context resolver &key (paragraph-cache-size 256)` → an `impeller-renderer`, a `canvas:draw-renderer`. CONTEXT is an Impeller context and stays the caller's. A NULL context is a `type-error` when it is first needed (an upload, a framebuffer), not here. RESOLVER maps a GL function name to its address. The calling thread owns the renderer. It makes its own measurer.
- `release-impeller-renderer renderer` → true, then NIL. Releases its textures, its cached paragraphs, its measurer with every layout still alive, and its framebuffer; not the context. It must run before the Impeller context is released ([cl-stack-impeller#2](https://github.com/egao1980/cl-stack-impeller/issues/2)).
- `with-impeller-renderer ((variable context resolver &rest options) &body body)`: make, run, release on every way out.
- `impeller-renderer-context renderer` → the context it was made with.
- `impeller-renderer-resources renderer` → a plist: `:framebuffers` (0 or 1 alive), `:framebuffers-made` (how many it ever made), `:textures` (textures alive that it owns, the per-rectangle ones below included), `:paragraphs` (paragraphs in its cache), `:layouts` (layouts alive of its measurer).
- `canvas:renderer-measurer` → the renderer's `impeller-measurer`, the same object on every call. What it measures is what `:text` draws: one paragraph code for both.
- `canvas:renderer-unsupported-features` → `((:dashes :rect :rounded-rect :oval :path))`: canvas-protocol's own form, the feature and the kinds it is unsupported on. `canvas:resolve-draw-list` takes this renderer as it is. Only features canvas-protocol names can be declared (any other entry is its `canvas-error`), so the image refusal below is not in the list (*lane*).
- `canvas:render-draw-list renderer draw-list target &key (scale 1) width height` → the draw list as it was drawn (after the restarts below). TARGET is one of:
  - a display-list builder (a foreign pointer from `ffi:impeller-display-list-builder-new`): the operations are appended between a save and a restore, with SCALE applied; nothing is flushed;
  - the name of a GL framebuffer (an integer; 0 is the window's) with `:width` and `:height`, its size in pixels (a `type-error` without them): the list is drawn and flushed. Impeller clears the framebuffer to transparent first; what was there is gone (measured). `:width` and `:height` must be its true size and the name must exist; neither is checked. It stays bound; `render-draw-list-pixels` and `-image` leave framebuffer 0 bound.
- `draw-list-display-list renderer draw-list &key (scale 1)` → an Impeller display list, immutable, the caller's to release (`ffi:impeller-display-list-release`) before the context.
- `render-draw-list-pixels renderer draw-list width height &key (scale 1)` → an array `(rows columns 4)` of `(unsigned-byte 8)`, rows = `(ceiling (* height scale))`, columns likewise, row 0 the top, red green blue alpha as the framebuffer holds them: **premultiplied**. Where nothing is drawn the pixel is `0 0 0 0`. The renderer keeps one framebuffer, uses it again while the size in pixels is the same and replaces it when the size changes.
- `render-draw-list-image renderer draw-list width height &key (scale 1)` → the same picture as an image-protocol `:rgba` image, **straight** alpha.

WIDTH, HEIGHT and every coordinate of a draw list are logical units; SCALE is pixels per unit (the display's factor), applied before the list's own transforms.

The draw list is validated and every refusal is signalled **before** anything reaches the target: a refusal nobody answers leaves a builder as it was and the framebuffer untouched. Every refusal goes through `canvas:render-unsupported` (restarts `canvas:skip-operation` and `canvas:use-placeholder`, condition `canvas:unsupported-draw-operation` with the renderer, the operation, an index and the feature); this system writes no restart of its own. There are two refusals:

- `:dashes`, declared: a dashed stroke on `:rect`, `:rounded-rect`, `:oval` or `:path`. Impeller's C interface has no path effect; it draws a dashed *line* only. A dashed `:line` is drawn, with any dash list and offset. These are what `canvas:resolve-draw-list` refuses for this renderer, in the order of the list, each with its index in the list given.
- `:image-source`, not declared: the source of an `:image` is neither an image-protocol image nor an `impeller-texture`. The renderer calls `canvas:render-unsupported` itself with `:feature :image-source` (the documented use of that function). *Lane:* its index is the operation's index in the list given when no operation before it was replaced; when one was, the index may be the one in the list given or the one in the list after `resolve-draw-list` (an implementation may resolve the dashes first and then look at the images, or do both in one pass). The order between a `:dashes` and an `:image-source` refusal of one list is not specified either. Both follow from the gap written down below; the tests pin only what both readings share.

Everything else of canvas-protocol 0.12.0 is drawn: all 41 conformance cases pass on the prototype, shadows and blurs included.

#### Drawn text

`:text` is drawn with the paragraph the measurer lays out for the same string, style and width, so glyphs are where the measurer's boxes are. Up to 0.12.0 canvas-protocol's two text conformance cases asked only where ink is and were passed by a renderer that draws a box in place of the glyphs ([canvas-protocol#55](https://github.com/egao1980/canvas-protocol/issues/55), fixed in 0.13.0), so the sealed tests of this system pin the ink itself, with canvas-protocol's `:ink` rule over boxes the measurer answers:

- **The ink rule** (*lane*; the only margin used): text drawn at a whole point at scale 1 puts its ink inside its layout's box, rounded outward to whole pixels and grown by one pixel (the antialiasing of an edge). It holds for glyphs without overhang: a `j` at the start of a line or an italic `f` puts ink a few pixels outside its box and the layout's (2 to 5 at size 20), so a text is not clipped to its own box without room.
- Every index of a string that is not white space has ink in the box of its cluster: canvas-protocol's nine measurer samples (Latin, Cyrillic, CJK, Arabic, a ZWJ family, a flag, a skin-tone emoji, an astral character, several lines), with string indices.
- Glyphs, not a filled box, a frame or a bar: an upright capital has ink in the middle third of its line between its own edges and none in the two rows under the top of the line; a space has none; `HHHH` and `LLLL` in a monospaced font have the same boxes and different pictures, an `L` with nothing in its right third above the foot and an `H` with a stem there.
- The ink has the style's colour: pixels of exactly that colour, none of another text's.

#### Images

- `image-texture renderer image` → the `impeller-texture` of an image-protocol image: uploaded once, the same object for the same (`eq`) image afterwards. An image in a draw list goes the same way. The image must not be changed afterwards. The renderer holds the image and its texture until the texture or the renderer is released.
- `adopt-texture renderer handle width height` → an `impeller-texture` around an Impeller texture the caller made (video frames, an atlas). The renderer takes over the caller's reference. WIDTH and HEIGHT are given because Impeller cannot be asked for them.
- `impeller-texture-width`, `impeller-texture-height` (also after release), `impeller-texture-handle` (signals after release).
- `release-impeller-texture texture` → true, then NIL. A released texture in a draw list signals `impeller-object-released`.
- Pixels of an image are straight alpha and are premultiplied on upload. Sampling is linear. With a source rectangle, colour from outside the rectangle does not come in: the texels the rectangle touches become a texture of their own; an image keeps the 32 used last, and all go with the image's texture (*lane*; Impeller has no strict source constraint). An adopted texture has no pixels to cut, so its source rectangle is sampled as Impeller samples it and its border takes up to half a texel from outside.

#### The measurer

- `make-impeller-measurer` → an `impeller-measurer` (a `canvas:text-measurer`) with a typography context of its own. It needs no window, no GL context and no renderer. The calling thread owns it.
- `release-impeller-measurer measurer` → true, then NIL; releases every layout still alive. `with-impeller-measurer ((variable) &body body)`.
- `impeller-measurer-layout-count measurer` → layouts alive.
- `canvas:measurer-capabilities` → `:cluster-boxes :hit-testing :word-ranges :bidi`: Impeller gives all four.
- `canvas:layout-text` → an `impeller-layout` (a `canvas:text-layout`) that owns a native paragraph until `canvas:release-text-layout`. All queries of canvas-protocol answer in **string indices**; Impeller's UTF-16 offsets never leave this system.
- `*generic-font-families*`: an alist, generic name → the families tried for it; no families means Impeller's default font. Initially `sans-serif`, `system-ui`, `ui-sans-serif` → the default; `serif`, `ui-serif` → Times New Roman, Georgia; `monospace`, `ui-monospace` → Consolas, Cascadia Mono, Courier New.

Rules of a layout (*lane* where canvas-protocol is silent):

- **Families.** The style's family list is walked from the front; the first family that is installed is used; a generic name stands for its entry of `*generic-font-families*`; nothing installed means the default font. Whether a family is installed is found by measuring (Impeller has no font query).
- **Weight** goes to the nearest hundred; **slant** `:italic` or `:normal`.
- **Lines** cover the string: the first starts at 0, each starts where the one before ended, the last ends at the length; a line's `:end` includes its line break. An empty string has one line, 0 to 0, with the font's line height and width 0.
- **Width** of a layout is its widest line. Unwrapped text that does not start at the left is aligned inside that width rounded up to a whole unit, and the rounded width is then the layout's width.
- **A box** takes its horizontal extent from the cluster and its vertical extent from the line, so every box lies inside its line. Every index of a cluster answers the cluster's box. The index equal to the length answers a zero-width box where the caret goes after the last character.
- **`text-index-at`** always answers: the point is clamped to the nearest line, then to its nearest cluster.
- **`text-word-range`** follows Impeller's word boundaries (UAX #29); a space is a word of its own.
- **`:ellipsis`** has an effect only with `:max-lines`.
- `:slant :oblique` is refused by canvas-protocol; `:align :justify` is laid out as `:start`.

The measurer does not call `unicode-protocol` at all: clusters and words come from Impeller.

#### Threading and lifetime

- GL and Impeller calls belong to one thread. Every entry that takes a renderer, a measurer, a layout or a texture checks the calling thread first and signals `impeller-wrong-thread` otherwise. The plain readers do not check.
- Every entry masks the float traps itself; callers need no `with-impeller-float-traps`.
- Order of release: layouts and textures (or just their owner), the renderer, display lists the caller holds, the Impeller context, then the GL context. A release in the wrong order is not detected here.
- A paragraph cache of at most `:paragraph-cache-size` entries (0: none) serves `:text` operations; `:paragraphs` never exceeds it.

#### Measured

- **Fonts.** `ImpellerParagraphStyleSetFontFamily` takes one name. A comma list is not parsed, CSS generic names are not resolved, an unknown family falls back to the default (Segoe UI metrics) with no report. Weight is one of nine. Hence the walk above.
- **Glyph bounds.** `ImpellerGlyphInfoGetGraphemeClusterBounds` exchanges x and y (as UI1 found); the box's vertical origin is 0.28 above the line and its height 21.28 on a line of 21. Corrected here; nothing was reported upstream.
- **Empty text.** A paragraph of the empty string has no line, height 21 at size 16, and its longest line reads -3.4e38.
- **Wrapping narrower than a cluster.** Given less width than one cluster, the paragraph breaks *inside* the cluster (the family emoji into three lines, a flag into its two regional indicators), and half the width can give more lines than a quarter. canvas-protocol 0.12.0 as published does not specify that case and its measurer conformance never wraps narrower than the widest cluster; **the Impeller measurer passes `run-measurer-conformance` with no failure** (the prototype: NIL, on the measurer alone and on a renderer's), and the contract seals exactly that. The tests also seal, at widths that hold the widest cluster, that a cluster is not split and a narrower width gives no fewer lines.
- **Bidi and clusters.** Arabic answers `:rtl` with x falling; a ZWJ family, a flag and a skin-tone emoji are one cluster each; CJK is one word a character.
- **Pixels.** A wrapped framebuffer is cleared by Impeller on every draw. Read-back is premultiplied: red at alpha 1/5 reads `51 0 0 51`. Straight texels must be premultiplied before upload: `0 128 0` at alpha 51 over white reads `204 230 204`.
- **Edges.** An axis-aligned rectangle is not antialiased on this surface: a pixel is drawn when its centre is inside (a rectangle from 4.5 fills column 4; from 4.25 to 10.25 fills row 4 and not row 10). Slanted and curved edges of rectangles, rounded rectangles, ovals, paths and lines are not antialiased either (a black triangle on white at 64 by 64 has two red values, 0 and 255). Glyphs are antialiased in grey, with no colour fringe.
- **Texture contents** are copied at creation: the buffer can be freed as soon as `ImpellerTextureCreateWithContentsNew` returns (observed, not documented).
- **GL objects.** Deleted textures leave the context at the next draw, not at release. The glyph atlas adds textures as new glyphs appear.
- **Time.** 300 frames of 400 by 300 with a rectangle and a changing text, drawn and read back: 0.73 s. 2,000 layouts of a short label: 0.09 s.

#### What UI3 gets

A renderer for a draw list at a scale factor into the window's framebuffer (`render-draw-list` with name 0), a display list to keep between frames, the measurer for layout before drawing, textures for images, pixels and images for tests and for the recorded demos, a resource count to assert on, and conditions that are canvas-protocol's. What it does not get: a frame loop, damage tracking, a dispatcher, or antialiased edges of any shape (lay out on whole pixels).

#### Gaps found in other libraries (not worked around here)

- canvas-protocol ([#57](https://github.com/egao1980/canvas-protocol/issues/57)): a renderer cannot declare a refusal of its own. `renderer-unsupported-features` takes only the feature names canvas-protocol knows (`(canvas:make-recording-renderer :unsupported '(:image-source))` is a `canvas-error`, and so is `resolve-draw-list` on a renderer that answers such a list), and `resolve-draw-list` has no place for a renderer's own test of one operation. So "this image source is not mine" is a second pass outside `resolve-draw-list`, and the index of such a refusal cannot be the given list's once an earlier operation was replaced, short of doing again here what `resolve-draw-list` does. What would close it: a generic the resolver asks for each operation (renderer, operation → a feature or NIL), or leave for a renderer to name features of its own.
- canvas-protocol: dash geometry (the on pieces of a dashed line from the dash list and the offset) is every renderer's and has no export; this system computes it for `:line`.
- canvas-protocol 0.12.0: the two text conformance cases were passed by a renderer that draws a box where the text is ([canvas-protocol#55](https://github.com/egao1980/canvas-protocol/issues/55)); since 0.13.0 they want glyphs. On this prototype, before that, a renderer that draws nothing for text fails them; a filled box, a frame and a bar pass.
- cl-stack-impeller / Impeller: no font query, one family name, no texture size, no path effect, no strict source rectangle; glyph bounds with x and y exchanged and `save-layer` with NULL bounds a memory fault ([cl-stack-impeller#5](https://github.com/egao1980/cl-stack-impeller/issues/5)).
- cl-stack-impeller / Impeller / the driver: after a layer Impeller cannot fold away, releasing the Impeller context leaves its offscreen framebuffer alive and destroying the GL context then kills the process, unless five plain frames were drawn in between ([cl-stack-impeller#4](https://github.com/egao1980/cl-stack-impeller/issues/4)). Fixed in cl-stack-impeller 1.4.0.1: `with-opengl-es-context` deletes the framebuffers left over, and `delete-leftover-framebuffers` does it for a host with a context of its own. ui-backend-impeller calls it at every stop.
- Impeller: cluster boxes one space off on a mixed-direction wrapped line that ends in a space ([cl-stack-impeller#6](https://github.com/egao1980/cl-stack-impeller/issues/6)); passed on as given.
- image-protocol 0.4.0: `convert-image` answers wrong data for a depth-16 image ([image-protocol#17](https://github.com/egao1980/image-protocol/issues/17)); this system takes depth 8 only.

Fixed in the published canvas-protocol 0.12.0 and no longer gaps: an unsupported feature on some kinds only; the measurer conformance wrapping narrower than a cluster.

#### The sealed tests

81 cases in seven files, `tests/measurer-test.lisp` (26), `renderer-test.lisp` (20), `conformance-test.lisp` (3), `unsupported-test.lisp` (7), `image-test.lisp` (7), `text-test.lisp` (17, nine of them one case a script) and `chart-test.lisp` (1), with the helpers `tests/support.lisp` and `tests/support-more.lisp`. Rules they follow (*lane*):

- **One thread, one session a case.** GL, SDL and Impeller calls belong to one thread, and a live image evaluates on a different worker thread each time. So every case that draws opens its whole session inside one call, on the thread that runs it: `with-renderer` (`tests/support.lisp`) opens SDL, a hidden window with an OpenGL ES 3.0 context, an Impeller context and a renderer, runs the body, and takes them down in the order renderer, Impeller context, GL context, window, SDL ([cl-stack-impeller#2](https://github.com/egao1980/cl-stack-impeller/issues/2)). There is no session that outlives a case and no thread of the suite's own. The measurer cases open nothing.
- **Rows.** The first row `glReadPixels` gives is the bottom of the picture; every array and image this system answers has row 0 at the top. A case with a picture that is not symmetric pins it for the pixels and for the image.
- **Pixels are judged** by exact equality where Impeller is exact (axis-aligned fills on whole pixels, texels at their own size), and otherwise by canvas-protocol's judge alone (`judge-draw-probe`, `run-draw-conformance`). No test holds a tolerance for a pixel. Lengths of a layout are compared within a hundredth of a unit (single floats from Impeller).
- **Fonts** are what Windows 11 ships, and a case states a rule, not a number of one font: the default font is proportional (`iiii` narrower than `WWWW`); `monospace` resolves to a family in which they are equally wide; Consolas is installed and is not the default; a family that does not exist is passed over; a wrap width is made from a measured word (`hello` and two units), not written down. Named in tests: Consolas, Times New Roman, and whatever the system gives for Cyrillic, CJK, Arabic and emoji.
- **Resources are asserted two ways**: by `impeller-renderer-resources` and `impeller-measurer-layout-count`, and by asking the GL context which framebuffer and texture names are alive.
- **Proved before sealing**, in one live image: with the stubs all 81 cases fail, each on the stub's "not implemented" error; on a throwaway prototype (never committed) all 81 pass, twice in a row; and twenty-four deliberately wrong variants of the prototype each fail the cases named for them (rows not flipped, an image handed out premultiplied, straight texels uploaded, UTF-16 offsets as indices, scale ignored, clips ignored, text as nothing, a box, boxes a cluster, a frame, a bar, a source rectangle ignored or bleeding, layouts, textures and framebuffers leaked, a cache without bound or without hits, the thread check missing, dashes skipped silently or drawn solid, exchanged glyph bounds, transforms in the wrong order, colours premultiplied twice).

Measured on one machine and sealed all the same, so another GPU or driver may differ: rectangle edges on whole pixels are exact (no antialiasing); a texel drawn at its own size is its pixel exactly; `51 0 0 51` for red at a fifth; glyph stems at size 64 hold pixels of exactly the text colour; the same text drawn twice gives the same pixels.

### UI2 as built (canvas-backend-impeller 0.1.0, canvas-protocol 0.12.0)

Published 2026-12-25: `canvas-protocol` 0.12.0 (draw lists, text measurement, renderer and measurer conformance: [canvas.md](canvas.md)), `canvas-backend-impeller` 0.1.0, `cl-stack-unicode` 0.1.1 (floors on the fixed break positions). Windows 11 x86-64, SBCL 2.6.11, one GPU (NVIDIA, the driver's OpenGL ES); no CI leg ran, nothing is claimed for Linux or macOS.

- **Tests.** canvas-backend-impeller: 116 cases in a fresh process (81 sealed, 12 of the solver's, 7 and 16 from two reviews). canvas-protocol's draw conformance (41 cases) and measurer conformance pass through the backend with no failure. canvas-protocol: 1016 cases (664 in 0.11.0).
- **Built as** one prepare step (canvas-protocol's `resolve-draw-list`, then the image-source pass; nothing touches a target before both are through), one emitter that compiles a draw list into an Impeller display list of its own, and targets that only receive it; one paragraph maker for measuring and drawing; one mixin for owner thread and lifetime.
- **One sealed input was corrected after sealing** (*lane*, for the owner to confirm): the case `line-height-of-the-style` gave `:line-height 40` at size 16, a length, where canvas-protocol 0.12.0 defines a multiple of the size; it now gives `5/2`. Its expectations did not change.
- **Reviews.** The first found a text draw after the measurer's release corrupting the foreign heap, several wrong-thread signals a release, a dashed line of no length, and a family walk that stopped at an empty generic. The independent one found a hit test far outside answering the wrong cluster, aligned unwrapped text outside its layout, an ellipsis without a line limit collapsing the lines, NULL handles and foreign kinds reaching Impeller, cut-out textures without bound, and a dash count without bound. All fixed test first.
- **Speed** (800 by 600, 501 operations, 50 of them texts): draw 4.4 ms, draw and read back pixels 10.6 ms, as an image 20 ms; 21,000 to 58,000 layouts of a label a second.
- **For UI3** ([cl-stack#1238](https://github.com/egao1980/cl-stack/issues/1238)): no shape edge is antialiased on this surface (lay out on whole pixels; text is antialiased); a window that closes within five frames of a translucent group died with the process (cl-stack-impeller#4, fixed in 1.4.0.1); an image keeps at most 32 cut-outs, so an atlas with more sprites a frame uploads again each frame; the straight-alpha image costs as much as the draw, so record from `render-draw-list-pixels` when speed matters; a renderer's own refusals come after the declared ones (canvas-protocol#57).
- **Demo:** [ui-impeller-canvas](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-impeller-canvas), with a 32 s video of eight scenes drawn through the backend.

### UI3 contract, the core (`ui-backend-rendered`)

**Contract (slice UI3, run A, 2026-12-26; written before the code, sealed when the solve starts; [cl-stack#1238](https://github.com/egao1980/cl-stack/issues/1238)).** The native-free half of the self-drawn backend: a ui run becomes one canvas draw list, and pointer and key events become the program's events. No window, no GPU, no thread of its own. Run B ("UI3 contract, the window") puts it into an SDL3 window drawn by canvas-backend-impeller. The two are released together as `ui-backend-impeller` 0.1.0.

The owner's words that bind the slice: "Impeller - there's a new look in canvas - check that or mimic zed"; "Keep native free core in impeller for now but check if it can be reused in IUP - then extract it to ui-backend-rendered"; "use full power of Lisp, datalog, sat etc"; "steer towards recomposable dynamic applications and AI agent interaction"; "look and text input first"; "when creating UI demos we need to record them", "as videos". Everything else here is *lane*. It fills [Self-drawn backend on Impeller (UI)](#self-drawn-backend-on-impeller-ui) and rules 1 to 7 of "The look and the core's home" below.

| | |
|---|---|
| Repository | `egao1980/ui-backend-impeller` |
| System, package | `ui-backend-impeller/core`, `ui-backend-rendered`; tests `ui-backend-impeller/core/tests` |
| Needs | ui-protocol 0.10.0, canvas-protocol 0.14.0, ui-layout 0.2.0, logic-protocol 0.9.0, logic-backend-datalog 0.8.1, bordeaux-threads 0.9.4 |
| Never below it | cl-stack-impeller, cl-stack-sdl3, canvas-backend-impeller, an IUP system. cffi is reachable already through canvas-protocol (mime-protocol, secrets-protocol); the core adds no second way to it |
| Specification as code | `src/core/rules.lisp` (the rule set) and `src/core/vocabulary.lisp` (node part to theme component). Written for real; everything else in `src/core/` is a stub |

Nicknames used below: `ui` ui-protocol, `canvas` canvas-protocol, `layout` ui-layout.

#### API

54 exports. Every function that takes a run belongs to the UI thread: elsewhere it signals `ui:ui-wrong-thread` with the function's name as the operation.

| Name | Does |
|------|------|
| `rendered-backend` | class, a `ui:ui-backend`. The native backend is a subclass |
| `(make-rendered-backend &key host measurer theme scheme scale width height rules clock images)` | HOST: a `rendered-host`, default a plain one. MEASURER: default `canvas:make-fixed-measurer`. THEME, SCHEME (`:light` `:dark`), SCALE: default what the host says. WIDTH, HEIGHT: the window in units; NIL takes the shown window's `:width` and `:height`, else its content's natural size. RULES: default `(rendered-rules)`. CLOCK: `:real` (default) or `:virtual`. IMAGES: a function from an asset name to a source `canvas:draw-image` takes, or NIL. A wrong value is a `type-error`; a bad rule is logic-protocol's error with its restart `drop-rule` |
| `rendered-backend-host` `-measurer` `-theme` `-scheme` `-scale` `-width` `-height` `-rules` | readers |
| `(rendered-input run event)` | takes one event, answers the list of events the run took, `(KEY-PATH EVENT . PAYLOAD)` each |
| `(rendered-explain run event)` | what EVENT would do and why; does nothing. A plist: `:intent (RANK ACTION KEY-PATH)` or NIL, `:proof` (logic-protocol's proof), and with no intent `:blocked`, rows `(:off PROOF)` `(:hidden PROOF)` `(:modal PROOF)` that apply to the target. The app is key path NIL |
| `(rendered-draw-list run &optional window)` | the picture of the window (default: the one shown), a valid draw list in units, back to front. The host gives it to `canvas:render-draw-list` |
| `(rendered-damage run)` | the rectangles changed since the last call, and forgets them. May be too large, never too small |
| `(rendered-counts run)` | a plist of counters that only grow: `:pictures` (node pictures built), `:layouts` (layouts solved), `:programs` (rule programs run) |
| `(rendered-rectangle run key-path &optional (part :self) index)` | `(X Y WIDTH HEIGHT)` in the window, scrolling applied, not clipped; NIL when it is not shown |
| `(rendered-node-at run x y)` | the key path of the deepest node there, or NIL |
| `(rendered-window run)` `(rendered-surface run)` | key path of the window shown; of the surface on top |
| `(rendered-focus run)` `(rendered-focus-order run)` `(rendered-hover run)` | key path, list of key paths, key path |
| `(rendered-cursor run)` | `:default` `:pointer` `:text` `:resize-horizontal` `:resize-vertical` |
| `(rendered-text-selection run key-path)` | `(ANCHOR . CARET)`, string indices |
| `(rendered-scroll run key-path)` | `(X Y)`, the offset of a viewport |
| `(rendered-layout-report run)` | NIL, or what ui-layout reported about a layout with no solution |
| `(rendered-snapshot run)` | the native tree in the shape of the headless `ui-snapshot` |
| `draw-context` `(make-draw-context &key theme scheme measurer scale images)` `draw-context-…` | what a widget is drawn with; the defaults as above |
| `(draw-widget kind props states rectangle context)` | generic on KIND: one widget to a draw list. No run, no tree, no window |
| `(widget-size kind props states context &optional width)` | generic: natural width and height, two values; WIDTH is the room a text may wrap in |
| `(widget-parts kind props states rectangle context)` | generic: rows `(PART INDEX RECTANGLE)`. Hit testing uses it |
| `(widget-theme kind props states &optional (part :self))` | component, variant (`:base` for none), theme states: three values. PART is a name or `(NAME INDEX)` |
| `(widget-kind class)` | the keyword of a node class name (`:button`), also for the canvas class of the same name; NIL for anything else |
| `(rendered-widgets)` | the table `(KIND SUPPORT (PART COMPONENT [VARIANT])…)`; SUPPORT is `:drawn` `:partial` `:refused` |
| `(rendered-rules)` | a fresh list of the default rules |

PROPS is a plist as `ui:ui-node-props` gives it. Children that are rows are given as data: `:options ((KEY . LABEL) …)` to `listbox` and `combobox`, `:items ((LABEL LEVEL EXPANDED) …)` to `tree`. Conditions: `type-error` for a malformed argument, and those of ui-protocol, canvas-protocol and logic-protocol. No new class.

**The host.** `rendered-host` is a class with a default for everything, so a host states only what it has.

| Generic function | Default |
|------------------|---------|
| `(host-capabilities host)` | NIL. A list of `:redraw :cursor :clipboard :input-method :appearance` |
| `(host-request-redraw host x y width height)` | nothing |
| `(host-set-cursor host shape)` | nothing. Called when the shape changes, not on every move |
| `(host-clipboard-text host)`, `(setf …)` | a string kept in the host; NIL at first |
| `(host-scale-factor host)` | 1 |
| `(host-appearance host)` | `:light` |
| `(host-theme host)` | `canvas:*default-theme*` |
| `(host-place-input-method host x y width height)` | nothing. The caret's rectangle, when it moves |

`recording-host`, `(make-recording-host &key scale appearance theme)`, `(recording-host-calls host)`, `(reset-recording-host host)`: a host with every ability that records `(:redraw X Y W H)`, `(:cursor SHAPE)`, `(:clipboard TEXT)`, `(:input-method X Y W H)`, oldest first. It is for tests and for an IUP host.

#### Input

An event is a list. Coordinates are units of the window. A malformed one is a `type-error`.

| Event | Keys |
|-------|------|
| `:pointer-down` `:pointer-up` | `:x :y :button` (`:left` `:middle` `:right`) `:modifiers` `:clicks` (1, 2, 3) |
| `:pointer-move` | `:x :y :modifiers` |
| `:pointer-leave` | |
| `:wheel` | `:x :y :dx :dy`, in units; a positive `:dy` shows what is further down |
| `:key` | `:chord` (a `canvas:key-chord-p` string) `:action` (`:press`, the default, or `:repeat`) |
| `:text` | `:text`; accepted, no effect before UI4 |
| `:composition` | `:text :start :length`; kept, no effect before UI4 |
| `:window-focus` | `:focused` |
| `:resize` | `:width :height`, greater than 0. The window's `:resize`, unless the size is the same |
| `:scale` | `:scale`, greater than 0 |
| `:appearance` | `:appearance`; the host's theme is read again. The view fact `:scheme` changes |
| `:close` | the window's `:close` |

**Gestures.** The rules judge gestures, not raw events. A left `:pointer-down` is `:press`; with `:clicks` 2 also `:double`, with 3 `:triple`; a right one is `:context`. A `:pointer-up` on the part that was pressed is `:click`. After a double or triple press the release is no click. A move is `:move`, or `:drag` once the pointer has left the pressed node of a drag source; the release is then `:drop`. `rendered-explain` judges `:pointer-down` as the press and `:pointer-up` as the click.

A move that stays in the same part of the same node, with no drag, does not run the rule program.

#### Rules

`src/core/rules.lisp` is the text; this is how to read it. The facts are listed at its head: the tree, what is enabled, visible, open, focused, scrollable, captured, and the one event being judged. The answer is `(:intent RANK ACTION HANDLE)`; **the lowest rank is performed**, nothing else. Extend it through `:rules`: `(append (rendered-rules) '((logic:rule (:intent 12 :click ?h) :- (:key "F2") (:focus ?h) (:node ?h :button))))`.

| Rank | What |
|------|------|
| 10 | Escape lets go of a drag |
| 14 | along a menu bar while one of its menus is open |
| 15 | a press outside an open menu, option list or `:dismiss :any` surface closes it, and does nothing else |
| 19 | the open option list of the focused node |
| 20 | keys of the focused node; gestures on a part |
| 22 | a context menu (right button, Shift+F10) |
| 25, 26 | keys of the surface on top; Escape closes the front dialog or popover unless `:dismiss :none` |
| 30 | the shortcut of a menu item, its menu closed or not; not under a modal surface, not while typing |
| 40 | a chord the program subscribed to |
| 45, 46 | scrolling: the focused node's viewport, else the surface's |
| 50 | Tab, Shift+Tab; F6, Shift+F6, F10 unless a surface is modal |
| 60 | `:edit`: a key a text field would take. It has no effect before UI4 |

**Surfaces**, by rank: the window 10, a modal dialog 20, a file chooser 30, an alert 40, an open menu 50. The one on top takes the keys and traps the focus. A popover and a dialog with `:modal nil` float: drawn over the window, not surfaces. An absent `:dismiss` counts as its default (`dialog` `:request`, `popover` `:any`).

**What an action sends.** ROW is the row cursor of a list, OPTION the highlighted option.

| Action | Event and payload |
|--------|-------------------|
| `:click` | `:click`; on a submit button the form's `:submit`, as below; a menu item closes its menu |
| `:check` | `:change` the opposite; from `:mixed`, T |
| `:toggle`, `:toggle-row`, `:expand`, `:collapse` | `:toggle` T or NIL of the details or tree item. ArrowRight on an open item goes to its first child, ArrowLeft on a closed one to its parent |
| `:option-next` `-previous`, `:choose-option` | `:change` the value; an option's key for a combobox. No wrap; at the end nothing. While a list is open the arrows only move OPTION |
| `:step-up` `-down`, `:value-first` `-last` | `:change`: a slider a number, a number field a string, a date field `YYYY-MM-DD` one day on, a split its position by one percent. Held to `:min` and `:max`; no change, no event |
| `:grab` | holds the pointer: a slider sends `:change` for each new step (a press on the track jumps there first), a split for each new percent, a scroll thumb scrolls |
| `:select-tab`, `:tab-next` … | `:select` the tab's key. No wrap |
| `:row-…`, `:column-…` | move ROW, or the column cursor of a table; no event |
| `:select`, `:extend-…`, `:select-all` | `:select` the whole new list. `:single`: the row. `:multiple`: a plain click selects one, Space or Ctrl+click toggles one, Shift extends. A table with mode `:none` sends nothing |
| `:activate` | `:activate` the row's index (table), key (listbox) or key path from the tree |
| `:sort` | `:sort` the column's name, `-NAME` when it is sorted that way already; only sortable columns |
| `:page-next` `-previous` | `:page` the number, inside the page count |
| `:submit` | the field's `:submit` value if it has a handler, else its form's `:submit` with the values: `(:name "Ada" :news "on")`, as ui-protocol's other backends |
| `:dismiss`, `:button-next` … | `:button LABEL` of an alert; with no buttons one `OK`, which sends `:close` |
| `:choose`, `:cancel` | `:choose (PATH)` unless the path is empty; `:cancel` |
| `:close` | `:close`. The program removes the node |
| `:open-menu`, `:menu-bar`, `:context-menu` | opens it; its first enabled item gets the focus. `:open` with the node's key path from a context menu only |
| `:drag`, `:drop` | `:drop PAYLOAD POSITION KEY` on the drop target, as the UN contract has it |
| `:caret`, `:select-word`, `:select-line`, `:caret-…`, `:extend-…`, `:select-text` | move the caret or the selection; no event. The caret goes to the nearest gap between characters |
| `:copy` | the selected text to the clipboard; never of a secret field |
| `:scroll-…`, `:page-track` | the offset. A line is one text line (20), a page the viewport less a line |

The core changes its own native state first and sends the event then, as ui-protocol asks. A value the program holds comes back with the next commit when the program does not follow.

#### Drawing

1. **Only the theme.** Colours, sizes, weights and radii come from `canvas:component-style` and `canvas:theme-value`; its answers are kept per theme. `src/core/` holds no colour and no number but 0, 1, 2, 4, halves, quarters, 100 and 255. `rules.lisp`, `vocabulary.lisp` and `values.lisp` (dates and typed numbers) are exempt and name nothing of canvas-protocol.
2. **The grid.** A metric is rounded to 1/scale, half up, and is at least one step when it is not 0. Natural sizes are rounded up to it. Font sizes and radii are not rounded. All numbers are rationals.
3. **Order of one part.** Soft ring (the frame grown by `:ring-width`, radius grown as much), shadows (the last of the token first, blur halved), background, border, content, focus outline. A part's outline comes right after that part.
4. **Frames.** `draw-rounded-rect`, or `draw-rect` for radius 0. A radius is held to half the shorter side. A border is a stroke of `:line-width` inside the rectangle: inset by half its width, radius less by half. An outline of width W and offset O is a stroke on the rectangle grown by O + W/2, radius grown as much.
5. **Text** has the line height of the component's `:leading`, else the token `:leading`, and stands in the middle of its room, rounded half up. A text wider than its room is clipped to it (`save`, `clip-rect`, `restore`). A `text` node and an alert's message wrap instead.
6. **States.** `:hover` `:pressed` `:focused` are T for the whole node or `(PART INDEX)`. `:selected` `:invalid` `:read-only` and a disabled ancestor (`:disabled`) follow from props and tree. `:opacity` puts the widget into one layer; `:busy` does the same with the disabled opacity, once when both hold. `:brightness` multiplies the three colour channels, half up, at most 255.
7. **Focus** shows only when it came by a key or an agent; in a text field always. The caret is `:line-width` wide and `:fg`; the selection is behind the text.
8. **Check mark:** the path (1/4, 1/2) (1/2, 3/4) (3/4, 1/4) of the box, round caps and joins. A mixed box is a bar in the middle. Radio: a dot of `:check-dot`.
9. **Memory.** A node's picture is kept for the same props, states, rectangle, theme, scheme and scale. A commit that changes one label builds one picture.

Other states a caller may give: `:caret N`, `:selection (START . END)`, `:scroll (X Y)`, `:open`, `:option N`, `:label-width N` (the label stands beside, in a form), `:toolbar`, `:primary`.

#### The widgets

Metrics are token names; the numbers in brackets are the default theme's. L is the width of the label. "Field" means: label line (`:text-s`, 18), `:gap-xs`, control, and with `:error` or `:description` `:gap-xs` and a hint line (18). Its width is the larger of the label and 4 × `:control` (112).

| Kind | Component, variant | Parts and picture | Natural size |
|------|--------------------|-------------------|--------------|
| `window` | `page` | background; `:track` `:scroll-thumb` | its props, else its content |
| `text` | `text` | wrapped lines | the text (line 20) |
| `heading` | `heading` `:h1`–`:h4` | one text | the text (23, 20, 17, 16) |
| `button` | `button`; `toolbar-button` in a toolbar | frame, label in the middle | L + padding + 2 lines × `:control` (28) |
| `submit-button` | `button` `:primary` | as a button | as a button |
| `link` | `link` | text with the component's decoration | the text |
| `checkbox`, `switch` | `checkbox`; `label` `:check` | `:box` (15), `:label` after `:gap-m` | 15 + 8 + L × 20 |
| `radio-group` | `fieldset`, `legend`, `radio` | frame; `:legend` as the first line inside; `:option` N with its `:box`, `:gap-card` apart | frame, padding and the widest option |
| `slider` | `slider` | field with `:control`: track `:height` (6), filled to the thumb's middle; `:thumb` (14) | field, control 14 high |
| `progress` | `progress` | field with `:control`: track, filled part. No value: a third of the track, at its start | field, control 6 high |
| `text-input` | `field` | field; `:text` inside the padding. Placeholder when empty | field, control 28 |
| `textarea` | `field` `:multi-line` | as above, wrapped lines, scroll bar | control `:rows` × 20 + padding + 2 (74 for 3) |
| `number-input`, `date-input` | `field`; arrows `field` `:select` | field; `:up` and `:down` halve the last `:arrow-room` (28) | field |
| `select-input`, `combobox` | `field` `:select`; list `menu`, `menu-item` | field, `:arrow`; open: `:list` under the control, as wide, with `:option` N | field |
| `listbox` | `table`, `table-row` | frame, `:row` N (24), scroll bar | widest row; all rows + 2 |
| `tree` | `tree-item` | `:row` N (24), `:indent` a level, `:toggle` triangle (`:arrow`); no frame | as a listbox, no frame |
| `table` | `table`, `table-header`, `table-row`, `table-cell`, `table-caption`, `pager` | `:caption`, frame, `:header` N (30, sort arrow), `:row` N (33) with `:cell`s, `:pager` with `:previous` and `:next` | columns at their widest cell |
| `kv-list` | `pair-key`, `text` | two columns, `:gap-pair` apart, rows `:gap-xs` apart | the widest of each |
| `code-block` | `code` `:block` | frame, lines (19) in `:font-mono`, scroll bar | the lines + padding + 2 |
| `badge` | `badge` + status | pill with its text | L + 14 × `:badge` (18) |
| `separator` | `separator`; `:menu` in a menu | a line between two margins | 0 × 25; 9 in a menu |
| `card` | `card`, `heading` `:h3`, `card-footer` | frame, `:title`, `:gap-card`, content, `:footer` | content and frame |
| `fieldset` | `fieldset`, `legend` | frame, `:legend` as the first line inside, content | content and frame |
| `details` | `details`, `summary` | frame, `:summary` with a triangle; open: the content | closed 38 high |
| `tabs` | `tab-strip`, `tab`, `tab-panel` | `:tab` N (30) `:gap-tab` apart, a line; a bar of `:tab-line` under the active one; `:pane` | strip 31, 12, the pane |
| `split` | `split`, `pane`, `divider` | frame over the edges, `:first`, `:divider` (3), `:second` | the panes |
| `scroll` | `label` | `:label`, content, scroll bar | its content |
| `toolbar`, `status-bar`, `item-list` | `toolbar`, `status`, `text` | a row; a row; `:marker` in a column of `:indent` | the children |
| `stack`, `grid`, `form`, `collection` | none | nothing | the children |
| `image` | none; `:line` for the box | the picture IMAGES gives, else the alt text in a framed box | its props, else the alt text |
| `icon` | `icon` | the picture IMAGES gives, 5/4 of the text size; else its label, else its name, as text | the text |
| `chart` | canvas-protocol's | `canvas:chart-draw-list` at the rectangle's size, moved to its place | its props |
| `menu-bar`, `menu` | `menu-bar`, `menu`, `menu-item` | a line below, titles; open: `:list` under the title | 33 high; items, `:pad-menu`, 2 lines |
| `menu-item` | `menu-item`, `text` `:muted` | mark when `:checked`, label, `:shortcut` at the right end | L + padding, + `:gap-l` + shortcut × 28 |
| `popover` | `menu` | frame, shadow, content | its content |
| `dialog` | `dialog`, `heading` `:h2` | shade over the window, frame, shadow, `:title`, content | below |
| `alert` | `alert` + kind | as a dialog: `:title` (none: the kind), `:gap-m`, wrapped `:message` with `:message-gap` below, `:gap-m`, `:button` N at the right end, the first one primary | (127 × 124) for "Delete", "Sure?", Yes, No |
| `file-chooser` | `dialog`, `field`, `button` | `:title` (none: the mode), `:control` with the path (at first `:directory`), `:cancel`, `:choose` | as a dialog |
| tooltip of any node | `menu`, `hint` | after half a second of rest, by the backend's clock; gone at a press, a key or when the pointer leaves the node | its text |

**Keys and pointer** of a kind are the rows of `+bindings+` and `+pointer-bindings+`; the action table above says what each does.

**Drawn, partial, refused.** Partial: `text-input` `textarea` `number-input` `date-input` `combobox` `file-chooser` (no typing before UI4), `image` and `icon` (only what IMAGES gives), `chart` (a picture, no pointer). Refused: `drawing-view`, `tray`, and raw HTML: `ui:backend-supports-p` is NIL and `ui:ui-unsupported-node` is signalled with ui-protocol's restarts; the placeholder is a text with the class's name. ui-protocol 0.10.0 has no class `constrained`, so there is nothing to refuse.

#### Geometry

One `layout:layout-tree` a window, updated in place, with `:grid (/ scale)`. Metrics reach it already rounded.

- The window: the menu bar on top, then the content in `:pad-page` (20), children `:gap` (12) apart. A button, submit button, checkbox, switch, badge, link, icon and image keep their natural width at the start of a column; everything else takes the full width.
- **What fills the window:** the first direct `scroll` or `split` child, or an only child that scrolls by itself. Any other scroller is at most half the viewport high.
- A `stack` has its prop's gap: `:none` 0, `:s` 6, `:m` 12, `:l` 24. In a row, children have their natural width and stand at the bottom; a `text` stands in the middle.
- A `form`: labels in a column as wide as the widest, at most half the row; `:gap-pair` (16); the controls. Rows `:gap` apart. A node's rectangle is its whole row. A checkbox stands in the control column.
- Rows of a `table`, `listbox`, `tree` and lines of a `code-block` are no layout boxes: equal heights, places by arithmetic, only what shows is drawn. Table columns get their widest cell plus an equal share of the rest, edges on the grid; with too little room they shrink in proportion.
- A popover, menu, option list and tooltip stand under their anchor at its left edge (a popover `:gap-xs` below), above it when there is no room, and inside the window. A dialog, alert and chooser are in the middle: the larger of their natural width and half the window's, at most the window less twice `:pad-page`.
- **No solution:** the last rectangles stay, `rendered-layout-report` says why. Nothing is signalled.

**Scrolling.** The window's content, `scroll`, `table`, `listbox`, `tree`, `code-block`, `textarea` and `dialog`, when they do not fit. The bar is inside the right edge, as wide as `:bar` (6); thumb height viewport² / content, at least `:thumb`; the track in `:hover`, the thumb in `:line-strong`, radius `:radius-full`. A press on the track moves a page. The focus is brought into view by the smallest move. The offset is a restoration entry `(KEY-PATH :scroll (X Y))`, reported with `ui:ui-report-restoration` and set by `ui:backend-view-restoration`.

**Facts for `choose`.** View facts of `:display`: `:width` `:height` (integers), `:scheme`, `:scale`. Node facts `:width` and `:height` (integers, rounded down) only for the parent of a `choose` that `ui:ui-choices` says depends on one. Both are queued through `ui:ui-call`, never set inside a commit.

#### Focus, agents, time

- Tab order is tree order over the kinds in `+focus-kinds+`, a resizable split, and an alert or chooser itself. The first one has the focus at the start. A surface that closes gives the focus back; when that node is gone, the first one gets it.
- One window shows at a time. F6 goes to the next and wraps; capability `:multiple-windows t`. Absent: `:capture` (run B), `:tray`, `:native-alert`, `:native-file-dialog`, `:raw-html`.
- `ui-tree`, `ui-act`, `ui-find` and `ui-wait-for` work unchanged. `backend-perform` changes the native state and dispatches, as input does; report, messages and tree equal the headless backend's.
- A field with `:a11y (:secret t)` draws one bullet (U+2022) a character. Its text is in no draw list and is not copied.
- `:virtual` starts at 0 and moves only in `backend-wait`; `:real` is seconds. The tooltip's delay is a timer of `backend-schedule`.

#### Gaps found in other libraries

| Where | What is missing | What the core does |
|-------|-----------------|--------------------|
| canvas-protocol, theme | facts for a scroll bar, popover, tooltip, the caret, a listbox row, busy, a menu's shortcut text, the check mark's shape, up and down arrows, a dialog's close control | takes the facts named above; draws no close control |
| canvas-protocol, theme | tokens for widths the stylesheet writes out: dialog 26rem, menu, field | natural widths, half the window |
| canvas-protocol, text styles | letter spacing: `:tracking` and `:tracking-header` cannot be drawn; no upper case for table headers | leaves both out |
| canvas-protocol | it reaches cffi: canvas-protocol, mime-protocol, secrets-protocol, cffi | nothing; "no cffi below the core" cannot hold |
| canvas-protocol | `(canvas:key-chord-p "ContextMenu")` is NIL: no name for that key | Shift+F10 |

#### Tests

Nine files in `tests/core/`, every sealed name exported from its owner.

| File | Holds |
|------|-------|
| `closure-test` | what is below the core; no number or colour in `src/core/` |
| `rules-test` | the rule set on facts alone |
| `theme-test` | the table covers every class; node to component; every value in the pictures of nine gallery programs, light and dark, is a token's; a derived theme changes picture and layout |
| `draw-test` | exact draw lists of ten leaves in every state, light and dark; natural sizes; parts; the structure of the rest |
| `layout-test` | exact rectangles at scales 1, 5/4, 3/2 and 2; scrolling; no solution; what is drawn again; node facts |
| `input-test`, `surface-test` | keys, pointer, text selection; menus, dialogs, popovers, windows, refused nodes |
| `agent-test` | sixteen actions against headless; secrets; reasons; clocks; the host; threads |
| `probe-test` | ten gallery programs against headless in a window of 800 × 600 and one of 120 × 60, printed as "N of M programs, K of L commits" |

490 cases: rules 79, closure 5, theme 58, draw 155, layout 29, input 53, surface 62, agent 47, probe 2. On the stubs 405 fail, each with "not implemented". 85 pass, because they hold for what is written for real: the 79 of the rules, the 5 of the closure and the sources, and the one that compares the table with the theme. The seal covers all of `tests/`, `task.md` and this whole file, so run B needs a seal of its own.

**How the numbers were proven** (throwaway code in a live image, not kept). The rule cases ran on the real logic-protocol. The leaves' draw lists were compared with an independent drawing through the real `component-style`: 84 of 89 equal; the other five need `:brightness` and `:read-only`, which that drawing did not have, and were checked against the theme's facts by hand. All of them pass `canvas:validate-draw-list`. The rectangles come from the real ui-layout, except the width of a dialog, the frame of an open menu and the parts of tables, lists and alerts, which are sums of token values printed from the theme. The programs of the tests and the payloads they expect ran on the headless backend. The full golden file for every widget is written by a script from the finished core and frozen after a review of the picture.

#### Decisions (UI3, the core)

| # | Decided | Why |
|---|---------|-----|
| 1 | The core never holds a renderer | The host has the target; the core has the picture |
| 2 | `draw-widget` takes a keyword, not a class | An IUP host has no node; one table serves both |
| 3 | `widget-parts` is exported and is what hit testing uses | What is drawn and what is hit cannot differ |
| 4 | The rules judge gestures and parts | One rule table for every widget; the raw events stay in one function |
| 5 | A press outside a menu or popover does nothing else | A click that closes and also acts surprises |
| 6 | A legend is the first line inside its frame, not in the border | A border with a hole needs a shape the stylesheet gives to the browser |
| 7 | Popovers and non-modal dialogs are not surfaces | The window below them stays usable |
| 8 | A node fact only where a `choose` asks | A fact a commit, for every node, would run the choose rules for nothing |
| 9 | Table columns are computed directly | One row problem has a closed form; a solver a table is slower and no better |
| 10 | Numbers are rationals to the draw list | Exact goldens at 5/4 and 3/2 |
| 11 | Tooltip after half a second | No token for it, and a half is a number the source may hold |
| 12 | A dialog is half the window wide at least | No token for the stylesheet's 26rem |
| 13 | `rendered-counts` counts layouts and rule programs too | "Does not run the program" can only be tested by counting |

#### Amendments made after the seal (UI3, the core; 2026-12-26)

All *lane*, after the review of the finished core. Where they differ from the text above, they hold. Their tests are in `tests/core/review-test.lisp`.

| # | Amended | Now |
|---|---------|-----|
| 1 | Open lists and menus | At most as high as the room in the window, on the side with more room. The wheel scrolls them, keys keep the cursor in view, the scroll bar is the usual one. States `:list` (its rectangle) and `:scroll` say so to `draw-widget` |
| 2 | A table's selection | Kept by the core when the program gives no `:selected`; `:initial-selected` is honoured. The headless tree does the same since ui-protocol 0.16.1 ([ui-protocol#58](https://github.com/egao1980/ui-protocol/issues/58)) |
| 3 | Read-only | Fact `(:read-only H)`, answer `(:refused ACTION H)`. Refused: `:check` `:option-next` `:option-previous` `:open-list` `:choose-option` `:step-up` `:step-down` `:value-first` `:value-last` `:grab` `:edit`. An open list closes when its field becomes read-only or disabled |
| 4 | Disabled or missing rows | Facts `(:cursor-off H)` and, of the event, `(:pointed-off H)`; answer `(:row-off H)`. Refused: `:select` `:activate` `:choose-option` `:toggle-row` `:expand`. The cursor may stand there; Ctrl+A and Shift leave the row out. It is dimmed with `:disabled-opacity`. `draw-widget` takes their indices as the prop `:off-rows` |
| 5 | `rendered-explain` | `:blocked` also has `:read-only` and `:row-off` |
| 6 | A secret select | Its open list shows the options and marks none; none is highlighted until a key moves. Closed it shows bullets |
| 7 | A surface that opens or closes | Ends a press, a grab and a drag that it covers, and hides or cancels the tooltip |
| 8 | Tabs wider than their room | Scroll: fact `(:wide-strip H)`, action `:scroll-strip` (rank 44, the wheel over a tab), state `:strip`. The active tab comes into view when it or the room changes. With no `:active` the first tab is shown as the active one |
| 9 | `rendered-layout-report` | Also `(:no-width (KEY-PATH…))`: shown nodes of width 0 in a layout that has a solution |
| 10 | Rules | An action word there is none for is a `type-error` when the backend is made |
| 11 | `:range` | Sent when a row in view is not mounted, its collection has `:on-range`, and the rows in view stayed the same for 1/8 second. Payload: the rows in view with one page before and one after, held to 0 and the total. Not sent again until the rows, `:offset`, `:indices` or `:total` change, or others come into view. A lazy item with no rows sends `:toggle t` and at once `:range 0 N`, N two pages, at most its `:total`. A missing row is "…" in the hint style; its part is `:row INDEX`. `draw-widget` takes `:total` `:offset` `:indices` for `listbox`, `tree` and `combobox` |
| 12 | Exports | `rendered-next-timer`, `rendered-visible-rectangle` (it takes a key path), `host-measurer` |
| 13 | Events | `:resize` has `:live`: lay out and draw, report nothing. The next plain `:resize` is always reported. New: `(:theme :theme THEME)`; after it the host's theme is not asked for |
| 14 | `ui:backend-start` | Asks the host again for the measurer, theme, scheme and scale the maker was not given |
| 15 | Bounds | Column widths come from at most 400 rows, spread evenly over the table; a wider cell between them is cut. Measures are kept for the 100 to 200 values used last |
| 16 | Agent access | The core reads which chooses want a node's size with `ui:ui-run-choices` (ui-protocol 0.11.0, [#68](https://github.com/egao1980/ui-protocol/issues/68)), not `ui:ui-choices`, which is an agent's read and refused a run with `:agent-access :none` |
| 17 | `Mod` in a chord (canvas-protocol 0.15.0) | `(host-platform host)`, `:other` by default or `:apple`, says which key it is. A menu item's shortcut and a subscribed one answer to that key, and the menu shows it in place of `Mod`. A key event carries the real modifier. The core's own bindings (Ctrl+A, Ctrl+C) stay Ctrl; Command for them comes with macOS (UI6) |
| 18 | Needs | ui-protocol 0.11.0, canvas-protocol 0.17.0, ui-layout 0.2.1, logic-protocol 0.10.0 |
| 19 | Content larger than its room | A `scroll` of `:horizontal` cuts what is higher than its room; a row whose gaps alone do not fit reaches beyond its room and is cut. Neither is a layout with no solution |
| 20 | Split | `:change` is 1 to 99. `:initial-position` alone makes it resizable, with no `:on-change` |
| 21 | Context menu | Stays at its node while a menu inside it opens and closes; closes when that node is unmounted |
| 22 | Held controls | A press, a grab or a drag ends when its node is disabled, hidden, out of reach or, for a value, read-only: answer `(:let-go H)`, asked at each settle |
| 23 | Escape | Also cancels a `:drag`: fact `(:captured H :drag)`, H the widget when a row is dragged |
| 24 | Row cursor | It and the start of a selection stay with the row's key; when the row is gone, the nearest number |
| 25 | Lazy tree item | With `:on-range`, no rows mounted and a `:total` other than 0 it opens without `:on-toggle`; then only `:range` is sent |
| 26 | Hidden rows | A mounted row that is not visible is not missing: it takes no room, and the numbers of `:range` still count it |
| 27 | Popover | At most as high as the window's room; it scrolls |
| 28 | Rows and the props of every node | An `option` or `tree-item` uses its own `:context-menu` `:tooltip` `:drag` `:on-drop` before its widget's; a disabled one leaves them to the widget. `:open` has the path of the node whose menu it is: the row's for the row's own. Shift+F10 means the row of the cursor. A drop on a row with `:on-drop` is `:on` NIL. Facts of the event `(:row H R)` `(:row-has R WHAT)`; ranks 19 and 21. Rows are still no nodes of the rules |
| 29 | `:range` of a disabled list | Not asked for; asked for once the list is enabled |
| 30 | Presses round an open menu | On the title of the open menu of a bar: closes it (rank 14). A right one outside: closes it and does nothing else (rank 15) |
| 31 | Alert | Its focus is held to the buttons it has |
| 32 | Focus that shows | A focused listbox, tree or table has the button's outline round its box, a split round its bar; the row or table header the cursor is on has one inside it and no background of its own. As for buttons, only when the focus came by a key or an agent. An outline that a clip would cut stands inside the edge |
| 33 | Slider | Focused it keeps the faint ring of the sealed draw list. *Open, for the owner:* it is hard to see |
| 34 | A secret text | A node with `:a11y (:secret t)` that only shows a text draws 8 bullets, whatever the length: `text` `heading` `link` `badge` `code-block`, the text of an `alert`, the values of a `kv-list`, the cells of a `table`, `option`, `tree-item`, the caption of a `progress` (which is drawn as one with no value), the text of an `icon` or `image`, a tooltip. Names and titles stay ([ui-backend-impeller#1](https://github.com/egao1980/ui-backend-impeller/issues/1)) |
| 35 | A secret in a capture | `(rendered-draw-list run &optional window capture)`: with CAPTURE true a secret field has 8 bullets, also when it is empty, and no caret, selection, scroll, hover or highlighted option. On screen it keeps one bullet a character. Asking changes nothing |
| 36 | Secrets not masked | Where a secret `slider`, `checkbox`, `switch` or `radio-group` stands; `chart`; the picture of an `image` or `icon`; labels, hints and errors; the options in a secret select's open list |
| 37 | A secret `file-chooser` | `:choose` sends the real path |

### UI3 contract, the window (`ui-backend-impeller`)

**Contract (slice UI3, run B, 2026-12-26; written before the code, sealed when the solve starts; [cl-stack#1238](https://github.com/egao1980/cl-stack/issues/1238)).** The native half of the self-drawn backend: one SDL3 window, OpenGL ES 3.0 and Impeller around the core of run A. It opens the window, waits for events, gives them to the core, draws the core's picture and reads it back. It has no look, no layout and no input rule of its own. Choices marked with a number in the decisions table are *lane*.

| | |
|---|---|
| Repository | `egao1980/ui-backend-impeller` |
| System, package | `ui-backend-impeller` (`src/window/`); tests `ui-backend-impeller/tests` (`tests/window/`) |
| Needs | the core; canvas-backend-impeller 0.1.1, cl-stack-impeller 1.4.0.1, cl-stack-sdl3 (the release with the names under "What cl-stack-sdl3 must have"), image-protocol 0.4.0, bordeaux-threads 0.9.4 |
| Unchanged | `ui-backend-impeller/core` loads and is tested with no native library |
| Built and run on | Windows 11 x86-64, SBCL. macOS and Linux: not run |

Nicknames: `ui` ui-protocol, `core` ui-backend-rendered, `canvas` canvas-protocol, `sdl3` cl-stack-sdl3.

#### API

8 exports.

| Name | Does |
|------|------|
| `impeller-backend` | class, a `core:rendered-backend`. Every function of the core works on its run |
| `(make-impeller-backend &key (visible t) width height theme (scheme :system) images rules frame-hook)` | Opens nothing. VISIBLE: a boolean; NIL keeps the window hidden for good, and everything else works as with a shown one, frames too. WIDTH, HEIGHT, THEME, IMAGES, RULES: as the core's. SCHEME: `:system`, `:light`, `:dark`. FRAME-HOOK: a function of the run, or NIL. A wrong value is a `type-error`. There is no `:clock` (always real), `:measurer`, `:scale` or `:host`: they are the window's |
| `(impeller-backend-visible-p backend)` | the VISIBLE it was made with |
| `impeller-host` | class, a `core:rendered-host`; `core:rendered-backend-host` answers one. Its capabilities are `:redraw :cursor :clipboard :appearance` |
| `(impeller-event event &key (scale 1) (density 1))` | an event plist of cl-stack-sdl3 as one of the core's events, or NIL. Pure: no window, no call into SDL |
| `(impeller-window backend)` | the `SDL_Window` pointer, or NIL when none is open. For tests and for UI5 |
| `(impeller-backend-resources backend)` | a fresh plist of how many native things are alive: `:windows` `:gl-contexts` `:contexts` (Impeller's) `:renderers` `:measurers` `:cursors`. All 0 before the start and after the stop |
| `(impeller-frame-statistics backend)` | a fresh plist: `:frames` drawn, `:wakes` (how often the wait ended with an event), and `:update` `:draw` `:swap`, each `(LAST WORST)` in milliseconds. Any thread. It survives the stop |

`ui:backend-capabilities` are the core's and `:capture :image`. `ui:tray` stays refused. `ui:backend-requires-main-thread-p` is true on macOS only. `ui:backend-ui-thread-p` is true on the run's UI thread and nowhere else.

#### A session

1. **Start.** `ui:backend-start` opens SDL, a hidden window with an OpenGL ES 3.0 context (stencil 8, two buffers, vertical sync on), the Impeller context, renderer and measurer. Then the core gets the window's scale, the measurer and, with `:system`, the system's scheme. All of it on the UI thread: the thread of `run-ui`.
2. **Show.** The window gets its title, limits and size from the first commit. Only then is it shown, when VISIBLE is true.
3. **Stop.** In this order: event watch, renderer, measurer, Impeller context, framebuffers left over (`delete-leftover-framebuffers`, with the GL context current), GL context, cursors, window, SDL. Another order can end the process after a translucent layer (cl-stack-impeller#4). `ui:backend-stop` answers NIL and can be called at any time: before a start, after a failed one, twice, while the run is live.
4. **Again.** A stopped backend can be started again, in the same process, and has the WIDTH and HEIGHT it was made with.

**Ways out:** the program's `:quit`; `ui-stop` from any thread; closing the window when the window node has no `:on-close`. After each, `run-ui` answers the model, the resources are all 0 and SDL is closed. `SDL_EVENT_QUIT` is ignored: SDL sends it after the last close request, which the program may refuse.

#### The loop

One turn: wait; take every queued SDL event, each through `impeller-event` and `core:rendered-input`; fire the timers that are due; one `ui:ui-run-step`; the window's props; at most one frame. `ui:backend-wait` is such a turn: SECONDS bounds the wait, the answer is true when anything was taken. `ui:backend-run-loop` repeats it with no bound while the run is live.

- **The wait** is SDL's, until the next timer or without end. It is skipped when the run has something queued or a frame is owed. Nothing is polled: an idle window has no wakes.
- **Wakes.** `ui:backend-wake` and `ui:backend-call` push one SDL user event. While one is under way no second one is pushed; the mark is cleared when it is taken, before the step. From the UI thread nothing is pushed. SDL does not join user events by itself.
- **Threads.** Every call into SDL, GL, Impeller and the measurer is on the UI thread; `SDL_PushEvent` is the one exception. `ui-send`, `ui-act`, `ui-tree`, `ui-capture` and `ui-stop` work from any other thread while the loop is blocked.
- **Float traps** are masked around the loop, the callbacks and the ops, and are the caller's own again after each.

#### Frames

A frame is owed when `core:rendered-damage` is not empty, and after the window was exposed, shown, restored, sized or got another scale. The whole window is drawn each time, since Impeller clears the framebuffer: damage decides whether, not where. The viewport is the window's size in pixels. A burst of messages and events is one frame. While the window is minimised no frame is drawn; what was missed comes in one frame.

FRAME-HOOK is called on the UI thread after each frame. It may call `ui-capture`, and this is how a demo's video is recorded.

**Live resize.** Windows runs a loop of its own while a person drags the edge, inside SDL's wait. SDL calls its event watches there. The watch lays out and draws in the new size, with no commit and no message. When the loop goes on, the window's `:resize` is sent once, with the last size. The watch does nothing while an op of the backend is running, or on another thread. An error in it does not cross C: it is kept and signalled in the next turn, as a frame's.

#### Events

SCALE is the pixels a unit (`core:rendered-backend-scale`), DENSITY the pixels one SDL coordinate has (`SDL_GetWindowPixelDensity`; 1 on Windows). A place is `coordinate × density / scale`, a rational. SDL's display scale is rounded to 1/96.

| SDL (`:type`, `:event`) | The core's event |
|---|---|
| `:key-down` | `:key` with the chord below; `:action :repeat` for `:repeat` |
| `:key-up` | NIL |
| `:text-input` | `:text`; NIL when empty |
| `:mouse-motion` | `:pointer-move` |
| `:mouse-button-down`, `-up` | `:pointer-down`, `:pointer-up`; buttons 1, 2, 3 are `:left` `:middle` `:right`, others NIL; `:clicks` held to 1 to 3 |
| `:mouse-wheel` | `:wheel` at `:mouse-x` `:mouse-y`. A notch is three text lines, 60 units: `:dy` is −60 × `:y`, `:dx` 60 × `:x`. `:direction` changes nothing: the amounts are what the person's setting made of them. NIL when both are 0 |
| `:window` `:mouse-leave` | `:pointer-leave` |
| `:window` `:focus-gained`, `:focus-lost` | `:window-focus` |
| `:window` `:close-requested` | `:close` |
| `:window` `:pixel-size-changed` | `:resize`, pixels / SCALE; DENSITY has no part. NIL for no size |
| `:window` `:display-scale-changed` | `:scale` with SCALE. The event carries no scale, so the caller passes the window's new one |
| `:system-theme-changed` | `:appearance`; NIL for an unknown theme. With SCHEME `:light` or `:dark` the backend leaves the event out |
| `:window` `:resized`, `:exposed`, `:shown`, `:minimized`, `:restored`; `:quit`, `:user`, anything else | NIL. The loop itself looks at some of them |

Modifiers of the pointer events: `:control` `:shift` `:alt` `:meta`. An event that is no list, or a SCALE or DENSITY not greater than 0, is a `type-error`.

**Chords.**

- The key is what the keyboard layout calls it, a letter in lower case: `Ctrl+Shift+z`, `Ctrl+ж`.
- Shift stays on letters, Space and named keys. On any other character it is used up: the chord is the character the layout gives (`:character`), so Shift with 1 is `!`. canvas-protocol has no `Shift+1`.
- `+` is `Plus`. The Windows and Command key is `Meta`. Caps Lock and Num Lock are no modifiers.
- Keypad: with Num Lock digits and the point, without it Home, the arrows and so on; 5 is then nothing. Its Enter is `Enter`.
- AltGr (SDL's MODE bit) gives no chord. The character still comes as text.
- No chord: a modifier alone, F13 and up, the menu key and others canvas-protocol has no name for.

#### Window, clipboard, cursors

- **Size.** The core's window in units, times the scale, rounded up to a pixel. When the program changes `:width` or `:height` the window follows, and nothing is reported back.
- **Props:** `:title`, `:width`, `:height`, `:min-width`, `:min-height`, `:resizable`. They follow the commits. They are those of the window node shown; F6 changes the title too. ui-protocol 0.10.0 has no others (decision 7).
- **Clipboard:** text through SDL. No text is NIL, and so is the empty string.
- **Cursors:** SDL's system cursors `DEFAULT`, `POINTER`, `TEXT`, `EW_RESIZE`, `NS_RESIZE` for the core's five shapes. Each is made at its first use and freed at the stop.
- **Text input** is on from the start, so that committed text reaches the core. The place of an input method's window comes with UI4.
- **Files dropped** from the desktop do nothing yet: the core has no event for them.

#### Capture

`ui-capture` answers an `image:image`, rgba, 8 bits, first row at the top. It is rendered from the current draw list with `render-draw-list-image`, not read from the screen: a hidden or minimised window has one too.

- A window's key path gives the whole window, of its size in pixels.
- Another node gives the part of that picture that its rectangle covers, in whole pixels: left and top rounded down, right and bottom up. What is scrolled out or cut off by a container is not in it.
- A node of which nothing shows: `ui:ui-not-actionable`, reason `:hidden`. A key path of nothing, NIL too: `:missing`, from ui-protocol itself.
- A secret field shows bullets, as the core draws it.

#### Conditions

| What | Signalled |
|------|-----------|
| SDL, the window, the GL context or Impeller does not open | `ui:ui-backend-error`, operation `ui:backend-start`, cause the library's own error. What was open is closed before it is signalled |
| A frame cannot be drawn, or FRAME-HOOK fails | `ui:ui-backend-error`, operation `:frame`, cause the error. Restarts: `continue` leaves the frame out; `ui:abort-run` ends the run. It is signalled inside `ui-run-step` (queue the frame with `ui:ui-run-enqueue-call`), so ui-protocol's own `abort-run` is there. The same picture is not tried again; the next change is drawn. A frame that fails is not counted |
| Nobody handles it | it leaves `run-ui`, and everything is closed on the way |
| The GL context is lost | the swap fails, so a frame's error. Nothing is made again; the program can start a new run. Not tested: nothing here can cause it |

No new class.

#### What cl-stack-sdl3 must have

The section is written as if these exist. They are built there first.

| Name | Meaning |
|------|---------|
| `(add-event-watch function)`, `(remove-event-watch token)` | FUNCTION gets each event as its plist when SDL queues it, on the thread that queues it, with the traps masked. Answers a token. A second remove does nothing; `close-sdl3` removes what is left. An error in FUNCTION does not cross C |
| event plists | `:mod` on `:mouse-motion`, `:mouse-button-down`, `-up` and `:mouse-wheel` (`SDL_GetModState`). `:character` on key events: the layout's character with the modifiers held, or NIL. `(:type :system-theme-changed :theme :light)`, `:dark` or NIL |
| `(system-theme)` | `:light`, `:dark` or NIL |
| `(window-display-scale window)`, `(window-pixel-density window)` | rationals, to 1/96; `sdl3-call-error` when SDL says 0 |
| `(window-size-in-pixels window)` | width and height, two values |
| `(clipboard-text)`, `(setf clipboard-text)` | a string or NIL; frees SDL's copy |
| `(check-sdl3-call value function)` | VALUE; `sdl3-call-error` with `SDL_GetError` when it is NIL or a null pointer |

Everything else is in `cl-stack-sdl3.ffi`, which is public. The tests use only names that cl-stack-sdl3 3.4.22.0 has.

#### What the core must have

| Change | Why |
|--------|-----|
| the seconds until the next timer, or NIL | the loop has to know how long to wait; the timers are the core's own |
| at `backend-start`, what the maker did not give is asked of the host again: scale, scheme, theme, and a measurer (a new `host-measurer`, default NIL: the fixed one) | they exist only once the window is open |
| `(:resize … :live t)`: layout and picture, no event and no facts; the next plain `:resize` sends the event even when the size is the same | live resize |
| the part of a node that shows, clipped by its containers, from a handle | `backend-capture` gets a handle; `rendered-rectangle` is not clipped |
| `backend-ui-thread-p` is NIL on the UI thread itself: it compares a thread of bordeaux-threads 2 with one of version 1 | a defect; `ui:check-ui-thread` is not affected |
| later: an event for dropped files | `:on-drop` from the desktop |

#### Measured

On one machine: Windows 11, SBCL 2.6.11, a display at scale 2. Throwaway code in a live image, not kept.

- A 320 × 200 window is 320 × 200 pixels: SDL's coordinates are pixels on Windows, the density is 1, the display scale 2.
- `SDL_SetWindowSize` calls the event watch before it returns. So a test runs the real watch path. **The drag of a real edge was not made**: the modal loop is SDL's documented behaviour, not observed here.
- `:display-scale-changed` carries no scale. Mouse events carry no modifiers. A restored window takes the focus from the person, so no test restores a shown one. With the hint `SDL_WINDOW_ACTIVATE_WHEN_SHOWN` 0 the window in front stays in front.
- `SDL_VIDEO_DRIVER` `no-such-driver` makes the opening of SDL fail, `dummy` that of an OpenGL window.
- A prototype over the core, with the core's missing parts reached by force, passed every case but the child process, which cannot see a prototype. The child's sessions ran in the image instead, five times over, with a translucent layer each. The child's harness was run up to the first call of a stub.

#### Tests

Seven files in `tests/window/`, 162 cases. Each opens and closes a whole session on one thread, with hidden windows, but one case. No case measures time.

| File | Cases | Holds |
|------|-------|-------|
| `event-test` | 101 | `impeller-event` as tables: keys, pointer, window, scales 1, 5/4, 3/2 and 2; the core takes every answer. No window |
| `window-test` | 20 | options, props, sizes, a resize through the watch, SDL's queue, closing, cursors, clipboard, appearance. The clipboard's text is put back; when it holds something else the case is skipped |
| `frame-test` | 6 | when a frame is drawn, a burst, exposure, minimised, statistics, the hook |
| `capture-test` | 16 | ten gallery programs with their scripts, light and dark: right size, not blank, different; a part of a window; glyphs through canvas-protocol's judge; secrets |
| `loop-test` | 10 | `run-ui` on one thread, the case on another: messages, actions, tree, capture; the ways out; an idle second; 1000 messages to a busy thread; timers; one window that is shown |
| `failure-test` | 6 | no display, no OpenGL, a bad frame, a bad hook, nobody handles it, float traps |
| `teardown-test` | 3 | stop twice, start twice, a child process that closes right after a translucent layer |

On the stubs 161 fail with "not implemented". One passes: it guards that the gallery's list is complete. The gallery's own checks are not repeated here: those of `:windows` need the refused tray.

#### Decisions (UI3, the window)

| # | Decided | Why |
|---|---------|-----|
| 1 | `impeller-event` takes scale and density and is exported | The whole translation is tested with no window |
| 2 | Shift is used up on characters that are no letters | canvas-protocol has no chord `Shift+1`; `!` is what a program writes |
| 3 | A notch is 60 units, a flipped wheel is not turned back | Windows' own three lines; the direction is the person's setting |
| 4 | `:resize` comes from the pixel size, not from `:resized` | One source, right for every density |
| 5 | A hidden window draws frames | Tests and recordings run without a visible window |
| 6 | `backend-wait` is one whole turn | A run driven by hand and `run-ui` take the same path |
| 7 | No window state, always-on-top or position | `ui:window` of 0.10.0 has no such props; they are an issue for ui-protocol first |
| 8 | A node that does not show is `:hidden`, not an empty image | The protocol names no answer for no picture; an agent can read a reason |
| 9 | The frame's error has the operation `:frame` | No op of the protocol draws |
| 10 | The resources and the window pointer can be read | "Nothing is alive" is tested by counting, and against SDL itself |
| 11 | A lost context is not made again | It cannot be caused here, so a recovery could not be tested |
| 12 | The run's width and height are given back at the stop | A second start is as the first |

#### Amendments made after the seal (UI3, the window; 2026-12-26)

All *lane*, after the solve and its review. Where they differ from the text above, they hold. Tests: `tests/window/session-test.lisp`.

| # | Amended | Now |
|---|---------|-----|
| 1 | `ui:backend-wait` | True also when a message was taken by the frame's own step. A `ui:backend-call` taken there does not count |
| 2 | Screen saver | SDL blocks it while video is on; the start lifts the block. A driver without that call does not fail the start |
| 3 | One backend | At most one open backend in a process at a time: SDL is one for the process, and the stop of the backend that opened it closes it for both |
| 4 | Size below the minimum | A `:width` or `:height` below its `:min-` prop is held to it, and the program gets one `:resize` with the true size |
| 5 | Order in one turn | A change of scale first, then the last size, then the other events. The wake mark is cleared after the queue was emptied |
| 6 | Program and person | A new `:width` or `:height` of the program wins over the person's and the maker's on that axis, until the stop |
| 7 | Frames | A size the last frame was already drawn in owes no new one. `:update` counts from the end of the wait to the finished draw list |
| 8 | Start and stop | A refused vertical sync does not fail a start. A start of an open backend is a `ui:ui-backend-error` and leaves its window alone. A stop asked for inside the live resize is carried out by the next turn. A capture with no window open is `:hidden` |
| 9 | SDL errors in the wait or the props | Leave `run-ui` as cl-stack-sdl3's own `sdl3-call-error` |
| 10 | The clipboard's test | Puts back every format on Windows; is skipped when one cannot be copied |
| 11 | Secrets in `ui-capture` | It uses the core's capture picture (the core's amendment 35), so it tells neither the length of a secret nor whether there is one |

### UI3 as built (`ui-backend-impeller` 0.1.0)

Published 2026-12-26 ([PR 2](https://github.com/egao1980/ui-backend-impeller/pull/2)). Two team-solve runs, one release: the core, then the window. Floors: ui-protocol 0.11.0, canvas-protocol 0.17.0, ui-layout 0.2.1, logic-protocol 0.10.0, canvas-backend-impeller 0.1.1, cl-stack-impeller 1.4.0.1, cl-stack-sdl3 3.4.22.1. Tested with ui-protocol 0.12.0.

| | |
|---|---|
| Tests | core 626, window 179, all pass in fresh processes; SBCL 2.6.11, Windows 11 x86-64. After the release 308 golden draw lists were added (core 934; [PR 3](https://github.com/egao1980/ui-backend-impeller/pull/3)). The repository has no test workflow; macOS and Linux were not run |
| Drawn | every class of the vocabulary but the ones below. The gallery probes: 10 of 10 programs, every commit equal to headless; two checks of `:windows` are exempt, they need the tray |
| In part | text fields and the file chooser show, select and copy, but nothing can be typed (UI4); `image` and `icon` show what the resolver gives; `chart` is a picture |
| Refused | `drawing-view`, `tray` (until UI6, [cl-stack#1241](https://github.com/egao1980/cl-stack/issues/1241)), raw HTML |
| Demo | [ui-impeller-widgets](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-impeller-widgets): 182 checks, and a video of 39 seconds made from read-back frames |

**What the reviews found.** Three independent reviews and one of the secrets, each repaired test first. The core: a table that did not show a click, long lists that left the window, a layout blanked by high content in a horizontal scroll, a split that sent 0 and 100, a menu that kept the focus after it was gone, a slider that went on moving when disabled, rows whose menus and drops had no effect. The window: a start that failed on a driver with no screen saver call, focus that could not be seen on lists, trees, tables and splits. Before the release: the text of a secret badge, alert or code block was drawn in clear.

**Changed after the seal.** `an-open-list`: two widgets had one key; the session coordinator approved the change, no expected value moved. The tray exemption: the owner, 2026-12-26 ("Yes, until UI6"). The helper of the clipboard's test: the session coordinator. `tests/window/session-test.lisp` is new, with the owner's yes.

**Times** (one machine, a hidden window of 1600 x 1200 pixels, ms, median and worst):

| | Update | Draw | Swap |
|---|---|---|---|
| `:vocabulary`, the pointer moves | 1.1, 5.8 | 1.6, 3.2 | 1.8, 8.3 |
| the same, live resize | 21, 162 | 3.6, 8.6 | 0.1, 0.6 |
| a table of 10,000 rows, the wheel | 3.0, 14 | 1.6, 4.9 | 2.6, 8.4 |
| that table, another label changes | 78, 93 ([#5](https://github.com/egao1980/ui-backend-impeller/issues/5)) | 1.5, 2.9 | 0.1, 0.2 |

The first frame comes about 0.5 s after a cold start and 0.17 s after a warm one. An idle window: no wake and no frame in ten seconds. 50 openings and closings leave nothing native alive.

**Known.** One process handle for each start of SDL's video subsystem ([cl-stack-sdl3#5](https://github.com/egao1980/cl-stack-sdl3/issues/5)). A focused slider has only a faint halo, which a sealed list fixes (the owner's to decide). Drawing details: [#4](https://github.com/egao1980/ui-backend-impeller/issues/4). A view chosen by a node's size and mounted later starts in the wrong branch ([ui-protocol#73](https://github.com/egao1980/ui-protocol/issues/73)). Theme facts that are missing: [canvas-protocol#73](https://github.com/egao1980/canvas-protocol/issues/73).

**Not seen by anyone:** the drag of a real window edge, a real change of display or scale, a lost GL context.

#### What UI4 gets ([cl-stack#1239](https://github.com/egao1980/cl-stack/issues/1239))

- Committed text comes as `(:text :text STRING)`: SDL's text input is on from the start. The core takes `(:composition :text :start :length)` and keeps the last one; nothing reads it yet.
- The caret and the selection of every text field: by keys, by pointer, by word and by line, with the measurer's gaps between clusters, and Ctrl+C. Rules decide which key does what (`rendered-rules`), so editing keys are more rules and actions.
- The clipboard through the host, `host-platform` for the command key, `rendered-visible-rectangle` for the part of a field that shows.
- Secrets: one bullet a character on screen, eight in a capture. An edit must keep both, and must send the real text, not the marks.

It must not assume:

- that a key that writes a character comes alone: it comes as a `:key` and as a `:text`. AltGr gives only the text;
- that a chord carries `Shift` with a character that is no letter: it is used up;
- that `:change` is echoed at once: a controlled field keeps its caret across the model's answer;
- that Command works on macOS: `Mod` in a program's chords is resolved, the core's own Ctrl+A and Ctrl+C are not (UI6).

It lacks, and has to add:

- an exported place of the caret (only the field's rectangle is public), for `SDL_SetTextInputArea`;
- SDL's text-editing events: in cl-stack-sdl3 they are in the generated bindings, not among the event plists, so `impeller-event` cannot make a `:composition` yet;
- a way for the core to tell its host that a text field got or lost the focus, so that the input method is on only there;
- cut, paste, undo, and any change of a value by typing.

### UI4 contract (text input)

For [cl-stack#1239](https://github.com/egao1980/cl-stack/issues/1239), 2026-12-26. It covers both systems: the core `ui-backend-impeller/core` (package `ui-backend-rendered`) and the window `ui-backend-impeller`. The core is solved first, then the window. Everything here is *lane* unless it quotes the owner. The owner's words that bind it: "look and text input first"; "use full power of Lisp, datalog, sat etc"; "steer towards recomposable dynamic applications and AI agent interaction"; "allow unicode chords". The UI3 contracts hold where this one says nothing.

New dependency of the core: `cl-stack-unicode` 0.1.1 (package `unicode-protocol`; it is in the closure already, through canvas-protocol). Floors: ui-protocol 0.12.0 (0.16.0 now, see [Changed after the seal](#changed-after-the-seal-ui4)), canvas-protocol 0.17.0; in the window cl-stack-sdl3 3.4.22.2.

#### API

New exports of `ui-backend-rendered`. The readers want the UI thread, as the others do, and answer NIL for a path that is no text field.

| Name | Answer |
|------|--------|
| `(rendered-caret-rectangle run key-path)` | `(x y width height)` in the window, in units, scrolling applied; also inside a composition. NIL when the field has not the focus or the caret is scrolled away |
| `(rendered-selection-rectangles run key-path)` | a list of such rectangles, top to bottom and left to right, cut to the room of the text: one for each line, more where directions mix. NIL for no selection, without the focus, and while composing |
| `(rendered-composition run)` | NIL, or `(:key-path P :text T :start S :length L)`. For a secret field `:text` is `:redacted` and `:start` and `:length` are NIL |
| `(rendered-undo-counts run key-path)` | `(UNDO . REDO)`, counts only; also without the focus |
| `(host-set-text-input host type &key multiline)` | the host is to take text: TYPE is `:text`, `:number`, `:password`, or NIL for none |
| `(host-cancel-composition host)` | the core ended the composition by itself: the input method forgets it |

The defaults of the two host functions do nothing, so an IUP host needs no method. The recording host records `(:text-input TYPE MULTILINE)`, MULTILINE being T or NIL, and `(:cancel-composition)`. `rendered-text-selection`, `rendered-scroll` and `host-place-input-method` keep their meaning.

The editing model (a text, a selection and an edit in; a text, a selection and an undo record out) is one or two files of the core that know no node, no run and no drawing. It is not exported.

#### Events

| Event | What it does now |
|-------|------------------|
| `:text` | enters its text into the focused field that takes text, in place of the selection |
| `:composition` | `:start` and `:length` may be NIL now, which is the same as absent: the caret at the end, no clause. A negative number stays a `type-error` |
| `:key` | never enters a character by itself. It edits, moves, or is the program's, as the rules say |
| `:window-focus` | text input stops without the focus and comes back with it. The core takes the window as focused until it is told otherwise |

**A character is entered once.** It arrives as a `:key` and as a `:text`, and only the `:text` enters it. A `:text` is dropped when the event just before it was a `:key` that performed an intent other than `:edit` and `:input-method`, and whose chord writes that same character (case ignored; `Space` and `Plus` by name). So the space that pressed a button, whose dialog put the focus into a field, is not typed there. AltGr and input methods give only the `:text`.

**What is entered.** One filter for typed, pasted and committed text: CR LF and CR become a line break; in a field of one line each run of line breaks becomes one space; the other control characters but Tab are left out. If nothing is left, nothing happens. If the value does not change, there is no event.

**What the program hears**, one event for each edit, with the whole new value:

| Class | Event |
|-------|-------|
| `text-input`, `textarea` | `:change` |
| `number-input` | `:change` with the string as typed, also when it is no number. ArrowUp and ArrowDown step from it |
| `combobox` | `:search`; with `:free` also `:change`, after it. With neither handler, none. The typed text shows, the empty one too, until an option is chosen or the program sets another `:text` or `:value` |
| `file-chooser` | none: the path is the core's own until `:choose` |
| `date-input` | not in this slice. It shows, selects, copies and steps; it takes no text, no cut, paste or undo, and asks the host for none |

ui-protocol has no maximum length, so there is none here. `text-input`, `textarea`, `number-input`, `combobox` and `file-chooser` are no longer `:partial`; `date-input` stays so.

#### Rules

`+text-bindings+` and `+edit-bindings+` in `rules.lisp` are written for real, as part of this contract, and are in `rendered-rules`. A key that writes or deletes stays the intent `(:intent 60 :edit H)`. Which edit it is, is a second answer: `(:edit-what WHAT H)`, derived from the facts `(:edit-binding KIND CHORD WHAT)`. WHAT is one of `:delete-back :delete-forward :delete-word-back :delete-word-forward :line-break`. Another word in a program's `:edit-binding` is a `type-error` when the backend is made, as an unknown intent is.

| Keys | Where | Intent |
|------|-------|--------|
| Ctrl+ArrowLeft, Ctrl+ArrowRight; with Shift | all fields | `:word-left :word-right`; `:extend-word-left :extend-word-right` |
| Ctrl+Home, Ctrl+End; with Shift | all | `:text-first :text-last`; `:extend-text-first :extend-text-last` |
| Shift+ArrowUp, Shift+ArrowDown | `textarea` | `:extend-up :extend-down` |
| PageUp, PageDown; with Shift | `textarea` | `:caret-page-up :caret-page-down`; `:extend-page-up :extend-page-down` |
| Ctrl+Insert | all | `:copy` |
| Ctrl+X, Shift+Delete | all but `date-input` | `:cut` |
| Ctrl+V, Shift+Insert | all but `date-input` | `:paste` |
| Ctrl+Z; Ctrl+Y, Ctrl+Shift+Z | all but `date-input` | `:undo`; `:redo` |
| Backspace, Shift+Backspace; Delete | all but `date-input` | `:edit`, `:delete-back`; `:delete-forward` |
| Ctrl+Backspace; Ctrl+Delete | all but `date-input` | `:edit`, `:delete-word-back`; `:delete-word-forward` |
| Enter, Shift+Enter | `textarea` | `:edit`, `:line-break` |

- **The field comes first.** While a field that takes text has the focus, these chords are the field's, even when there is nothing to undo or paste; a menu item's shortcut or a subscribed chord of the program on the same keys gets nothing. Other chords go on to the program.
- **Read-only:** cut, paste, undo, redo and `:edit` are refused; `rendered-explain` names `:read-only`. Moving, selecting and copying work.
- **Composing:** `(:composing H)` is a fact while H composes, and `(:intent 5 :input-method H)` follows for every key. It does nothing and beats everything, Escape and Tab too: the key is the input method's.
- **Unicode chords.** A program binds any chord canvas-protocol takes, `Ctrl+ж` or `Ctrl+語`, to one of these actions with a rule or an `:edit-binding` in `:rules`.
- **A Cyrillic keyboard needs nothing.** SDL's default for `SDL_HINT_KEYCODE_OPTIONS` is `french_numbers,latin_letters`: on a layout without Latin letters a key event names the key of a US keyboard, so Ctrl with the key of `с` is `Ctrl+c`. For the same reason `Ctrl+ж` does not come from SDL as it is set here; it reaches the core from another host, or with that hint changed. *Read in SDL's source, not tried on such a layout.*

#### The caret and moving

A caret is an index and the cluster it leans on. At a change of direction one index has two places, and the leaning says which. Typing and End lean on the cluster before; Home, and a field that never had the caret, on the one after; a press on the cluster it hit.

| | |
|---|---|
| Segments | `unicode-protocol:map-breaks`, `:grapheme` and `:word`. No other table, and `word-around` goes |
| ArrowLeft, ArrowRight | cross the next cluster *on screen*: to its end when it goes the way of the arrow, else to its start, leaning on it. In one line, n presses to the right are undone by n to the left |
| At the edge of a line | on to the next or the line before, as the paragraph's direction says. At a soft wrap End stands before the space it wraps at, and one step from there is the start of the next line. In a word cut in two, End and the next line's start are one index and two places |
| With a selection | an arrow goes to its edge on screen; over several lines to its start or end, by the paragraph's direction |
| By word | logical, in the paragraph's direction. A word is a segment that is not white space, so a punctuation mark is one. Forward to the start of the next, back to the start of this or the one before. A line break is white space |
| Home, End | the line on screen |
| Up, Down, pages | keep the x they started from, until another key. A page is the lines that show less one, at least one. On the first and last line, Up and Down stay |
| Pointer | a press places; with Shift it extends; a drag selects, and scrolls when it leaves the field; a double press takes a word and a drag from it whole words; a triple press a line, or all of a field of one line. A segment of spaces is a word for this |

**Direction.** A paragraph goes the way of its first strong character (`bidi-class` `:L`, `:R` or `:AL`), and from left to right when it has none. Only fields: labels and texts stay as they are. A line from right to left ends at the right end of the room less the caret's width, so that the caret at its beginning shows. A measurer without `:bidi` is all left to right and is never asked for `:rtl`. A picture without a character from right to left is the one of UI3, to the last number. Each `:text` of a field is drawn where its caret places are, with its direction in the style. **A limit:** a wrapped line is laid out by itself, so numbers beside right-to-left words may stand in another order there than the whole paragraph would give them. Picture, caret and hits agree with each other all the same. A paragraph from right to left wraps at the width less the caret's, and white space that hangs over the end of a line never takes the caret out of the room.

**In view.** After an edit or a move the caret is in view, by the smallest scroll: sideways in one line, down in an area. A line never scrolls further than its text and the caret need. The wheel may take the caret out of view, and it stays there until the next edit or move. The caret does not blink.

**Deleting.** Backspace takes the selection, else the cluster before the caret; of a cluster with combining marks only the last mark. A cluster with a pictograph or U+FE0F goes whole. Delete takes the selection, else the whole cluster after. Both are logical in every direction. The word keys delete to where the word keys move.

#### Undo and the program's answer

- A record is a text with its selection. Undo and redo put both back and give one `:change`.
- One record: a typed word with the white space behind it; a run of the same deletion; a paste; a cut; a commit of an input method; a value the program or an agent sets by itself.
- A move of the caret, the loss of the focus and an undo end a run. A new edit after an undo drops the redos.
- **The answer belongs to the edit.** What the program sets after a `:change` and before the next input is part of that edit's record; when it puts the old text back, the record goes. An answer to an undo makes none.
- At most 100 records and 1,000,000 characters taken out and put in. The oldest go first; the newest always stays.
- **The caret after a set.** The same text changes nothing. Else, by the common beginning and end of the old and the new: a caret in the common beginning stays; one in the common end keeps its distance from the end; between them it keeps its index when the texts are as long as each other, else it goes to the end of what changed. Then to the end of the cluster it falls into. The other end of a selection goes the same way.
- Several `:text` events before one commit lose nothing.

#### Composition

- Its text is drawn at the caret in place of the selection, with a line of the theme's border width in the text's colour along the bottom of the text line. The clause, when `:length` is above 0, has a line twice as thick. The caret is at `:start`. Both numbers are characters and are held to the text.
- The value, the selection, the undo records and the program know nothing of it. `:text ""` ends it and the field is as before.
- A `:text` during it or after it enters its text: one `:change`, one record of its own. SDL sends an empty composition and then the text for a commit, and only the empty one, perhaps twice, when it is given up.
- **The core ends it** on a press anywhere, a change of focus, and the window's loss of focus: the host is told first, then the text is entered as it stands, as a commit.
- It is **dropped**, the host told and no event sent, when the field goes away or becomes disabled or read-only.
- A value set meanwhile changes the text under it; the composition stays at the caret.
- With no field that takes text it is ignored.

#### The host

| Call | When |
|------|------|
| `host-set-text-input` | when type or multiline changes, never twice the same. `:password` for a secret field of any class, `:number` for `number-input`, else `:text`; multiline for `textarea`. NIL without a field that takes text, or without the window's focus |
| `host-place-input-method` | when the caret's rectangle changes, also while composing, and again when the scale changes: the units are the same then, the pixels not |
| `host-cancel-composition` | once for each composition the core ends |

**The restoration record.** When a field loses the focus its entry under `:display` is `:caret N`, `:selection (ANCHOR CARET)` when there is one, and `:scroll (X Y)` when it is scrolled, all in one entry, since ui-protocol replaces an entry whole. `:caret` is ui-flutter's word. `backend-view-restoration` sets them, held to the text. Nothing for a secret field.

#### Secrets

- One mark a character on screen, eight in a capture, whatever is typed, selected or composed: the capture stays equal. A composition shows as marks.
- In a secret field a character is a cluster of its own, the whole text is one word, and it goes from left to right, so that no movement tells what it is.
- It keeps no undo records. A field that becomes secret forgets those it had.
- Pasting into it works. Nothing copies or cuts out of it, with any of the keys.
- Its text and its composition are in none of: a capture, `ui-tree`, facts and proofs, the layout report, the host's calls, a condition made here, `print-object` of anything exported, the restoration record, `rendered-composition`, the clipboard. A typed `:key` is named in the explanation of that key and nowhere else.
- `rendered-snapshot` has the props and so the value, as the headless backend's; no more than that.

#### Work for each key

A key does not lay out or segment a whole `textarea`: the paragraph it changes and the lines that show. In an area of 2,000 lines of 30 characters, five shown, one edit, move, composition or undo lays out and segments fewer than 3,000 of the 60,000 characters. Finding the first key's lines may take all of it once. UI3 lays the whole text out for each new value (`text-lines` in the arrangement of a `textarea`); this has to go by paragraph.

#### The window

| | |
|---|---|
| Hint | `SDL_IME_IMPLEMENTED_UI` is `composition` before SDL's text input first starts. SDL sends the composition and draws none; the list of candidates stays the system's |
| Text input | off when the session opens. `host-set-text-input` starts it with `sdl3:start-text-input window :type … :multiline …` or stops it. It is stopped before the window is destroyed, on every way out |
| `host-cancel-composition` | `sdl3:clear-composition` |
| The area | `sdl3:set-text-input-area` with the caret's rectangle times scale over density: x and y rounded down, width and height up and at least 1, cursor 0 |
| `impeller-event` | `:text-editing` gives `(:composition :text T :start S :length L)` with the same three values, NIL where SDL does not know; `:text-editing-candidates` gives NIL |

The hint is set with SDL's ordinary priority, so that a person's environment variable wins.

#### Conditions

No new class. A malformed event is a `type-error`, as in UI3, and has no text of a field in it. An unknown edit in a rule is a `type-error` at once. An SDL call that fails goes the way of the other host calls.

#### What other libraries lack

| Where | What | Here |
|-------|------|------|
| ui-protocol | a node's state has no caret and no selection, and no action sets them. An agent needs to read both, to set them, and to insert at the caret; `:change` sets the whole value | read with the core's readers; nothing for an agent |
| ui-protocol | `ui-report-restoration` replaces an entry whole, so a caret and a scroll reported apart lose each other | one entry with all of it |
| canvas-backend-impeller | known, [cl-stack-impeller#6](https://github.com/egao1980/cl-stack-impeller/issues/6): the boxes of a wrapped mixed line that ends in a space are one space off | no case on it |

#### Tests

New files, sealed with the old ones; one name is added in a file of UI3, with the owner's approval (below).

| File | Cases | What |
|------|------:|------|
| `tests/core/text-support`, `text-measurer` | | a field written as `o^ne\|`, scripts of steps; a measurer of both directions, 10 units a cluster |
| `text-edit-test` | 77 | typing in each class, deleting, clusters, the clipboard, what is left out, a character once, read-only |
| `text-undo-test` | 48 | records, bounds, the program's answers, an agent |
| `text-move-test` | 75 | keys, words, wrapped lines, pages, the pointer, places, scrolling |
| `text-bidi-test` | 40 | the double itself; arrows, words, selections, hits, editing and drawing in both directions |
| `text-composition-test` | 34 | showing, committing, giving up, ending, dropping |
| `text-secret-test` | 21 | every place a secret could be read |
| `text-host-test` | 42 | the host's calls, chords and rules, menus, the restoration record, the work of a key by counting |
| `tests/window/text-support`, `text-paragraph-test` | 7 | the rules of moving, selecting and hitting on real paragraphs in eleven scripts and mixtures, without a window |
| `text-input-test` | 19 | on and off, the area read back from SDL at three scales, compositions through SDL's queue, a waiting loop, the end |

On the stubs, in fresh processes: core 1271 cases, 991 pass. 280 fail: 279 of the 337 new ones, and one of UI3 (below). Window 205 cases, 182 pass, 23 of the 26 new ones fail. Each new failure is "not implemented" or a stated expectation; two are the event table of UI3, which takes no NIL yet. The new cases that pass say what UI3 does already, what must not happen, or what the measurer double is.

**A sealed case of UI3 in the way.** `cffi-comes-with-canvas-protocol-only` in `tests/core/closure-test.lisp` lists the allowed direct dependencies and did not have `cl-stack-unicode`. The owner approved adding that one name on 2026-12-26; it is a commit of its own, and the core names the library in its `.asd`.

**How the numbers were proven.** Every expected value was written by hand from the geometry of UI3: text from 30 (an area's lines from 27 down), a character 13/2 wide, places rounded half up, lines 20 high; in both directions from the order on screen written beside the case. Then a throwaway prototype in a live image, not kept, ran them: 327 of the 337 core cases and 25 of the 26 window cases pass with it, the window's on real fonts and real SDL. The cases that differed at first were decided by hand, not copied: one expectation was wrong (a number at the start of a paragraph from right to left begins at its own left), the other differences were the prototype's. It did not do these eleven: the underline (core and window), the drawing in both directions, the two numbers of a secret composition, a field that becomes secret, the unknown edit, and five of the eight counting cases. Their places follow from the caret places that did pass. For the five, all but about 200 of the 60,000 characters counted for a typed letter came from UI3's layout of the whole area.

**A person's check** with a real input method is the owner's, and the row stays open until then. On the demo, with a Japanese or Chinese input method:

1. The composition shows in the field at the caret, underlined, the clause thicker, and nowhere else.
2. The list of candidates opens at the caret, also after scrolling, after moving the window, and on a second display with another scale.
3. Enter or Space commits once; the event log shows one `:change`.
4. Escape gives it up; nothing is sent.
5. A click elsewhere, Tab after the commit, and another window in front leave no text twice and none lost.
6. In the password field no composition opens, or it shows only marks.
7. Backspace, the arrows and Enter during a composition act in the input method, not in the field.
8. Dead keys and AltGr on a European layout, and Ctrl+C, X, V and Z on a Cyrillic one.
9. The emoji panel (Windows and the full stop) enters one emoji, and Backspace takes it whole.

#### Decisions (UI4)

| # | Decided | Why |
|---|---------|-----|
| 1 | One contract for both systems, the core solved first | The window adds five calls and one event |
| 2 | Deleting stays the intent `:edit`; which one is a second answer | A sealed case of UI3 wants `(60 :edit 8)`, and a program can add a chord as one fact |
| 3 | Only `:text` enters; a used key's character is dropped | A key alone does not say what it writes; a character typed twice, or into a dialog just opened, is the known fault |
| 4 | Arrows go by the screen, words and deletions by the text | An arrow points; a word and a deletion have an order. A caret by index alone sticks at a change of direction |
| 5 | The caret leans on a cluster | One index has two places there |
| 6 | Backspace takes one mark, and an emoji whole | As the platforms do |
| 7 | The direction of a paragraph is that of its first strong character | As `dir="auto"` in HTML |
| 8 | A line from right to left leaves the caret's width free at the right | Else its caret stands outside the room |
| 9 | The program's answer belongs to the edit it answers | *Changed from the coordinator's rule that any set is a record.* A program that writes capitals would add a record for each letter, and undo would never get behind it |
| 10 | Texts as long as each other keep the caret's index | *Added.* Capitals in the middle would else throw the caret to the end of the change |
| 11 | `:grapheme`, not `:character` | *Corrected.* That is the name unicode-protocol 0.2.2 has |
| 12 | A secret composition tells no `:start` and no `:length` | *Tightened.* They are a length |
| 13 | A secret field has one word, one character a step, one direction | Else moving in it tells what it holds |
| 14 | The core ends a composition by entering it | What a person sees stays; a press elsewhere must not lose text |
| 15 | All keys are the input method's while it composes | Some input methods let a key through as well |
| 16 | NIL in a `:composition` is allowed | SDL does not always know the places |
| 17 | The place of the input method is told again after a change of scale | *Added.* The units stay and the pixels do not |
| 18 | `:rtl` is asked only of a measurer that has `:bidi` | The fixed measurer refuses it |
| 19 | Bounds of 100 records and a million characters | One paste of a large file must not stay a hundred times |
| 20 | Work is tested by counting | A time differs between machines |
| 21 | No blinking caret | An idle window draws nothing |

Not in this slice: typing a date, spelling, completion, a caret for agents, drag and drop of text, Command keys on macOS (UI6).

#### Changed after the seal (UI4)

Found while solving and in two reviews; all *lane* but the first two. Where a line differs from the contract above, this one holds.

| What | Now |
|------|-----|
| Dependency | `cl-stack-unicode` in the sealed list of `cffi-comes-with-canvas-protocol-only`: the owner, 2026-12-26 ("Yes, add it") |
| A secret alert | tells its button labels, on screen and in a capture; title and message stay hidden, and below a secret container nothing is told: the owner, 2026-12-26 ("Show the labels"; [ui-backend-impeller#8](https://github.com/egao1980/ui-backend-impeller/issues/8)) |
| Floor | ui-protocol 0.16.0, for what a secret node tells |
| Secret | also a field below a secret container. A change of the mark, either way, forgets everything the field kept: undo records, composition, a typed text or path, the noted caret; the caret goes to the start, since its place tells a length |
| Arrow at the end of a wrapped mixed line | enters the next row at its edge on screen, on the side the paragraph begins. It was the logical start, which left places no arrow reached |
| Arrows between paragraphs of opposite direction | Right is backwards in a paragraph from right to left, so Right held down goes to and fro at such a border; Left goes on |
| A chosen option | is one undo record with the option's key: undo brings the typed text back and tells it as typed text is told, redo sends the key. Without `:free` the program's value stays the chosen one after an undo, as when a person types over a choice |
| A combobox without `:text` | shows what is typed until an option is chosen or the program sets another `:text` or `:value`, also when nobody hears `:search` |
| File chooser | after `:choose` the typed path stays until the program sets another `:directory` |
| A lone surrogate | is no character: typed, pasted and composed text loses it; in a value of the program it shows as U+FFFD |
| A line break set in a field of one line | shows as a space |
| A `number-input` at its bound | sends nothing for an arrow that changes nothing |
| A composition | given up ends no typing run; a window that closes enters it first, then sends `:on-close` |
| A refused event | its `type-error` holds a symbol, a number or a class name, never text |
| A host call that fails | is not taken as done: it is made again |

### UI4 as built (`ui-backend-impeller` 0.2.0)

Published 2026-12-26 ([PR 9](https://github.com/egao1980/ui-backend-impeller/pull/9)), with `cl-stack-sdl3` 3.4.22.2 ([PR 6](https://github.com/egao1980/cl-stack-sdl3/pull/6)). Floors: ui-protocol 0.16.0, canvas-protocol 0.17.0, cl-stack-unicode 0.1.1, ui-layout 0.2.1, cl-stack-sdl3 3.4.22.2. **The row stays open for one point:** a person's check with a real input method ([cl-stack#1239](https://github.com/egao1980/cl-stack/issues/1239)).

| | |
|---|---|
| Tests | core 1452, window 210, all pass in fresh processes; SBCL 2.6.11, Windows 11 x86-64. The repository has no test workflow; macOS and Linux were not run |
| Typing | `text-input`, `textarea`, `number-input`, `combobox`, the file chooser's path. `date-input` takes no typed text |
| Input method | the composition in the field, underlined, its clause thicker; the system's list at the caret. Seen only with events made by tests |
| Demo | [ui-impeller-text](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-impeller-text): transcript, video, and the program for the person's check |

**Where things are** in `src/core/`: `editing` (a text, a selection and an edit) and `history` (undo as differences) know no node, no run and no drawing; `places` has paragraphs, lines, carets, hits and selections; `writer` is the one place that writes a field's text; `composition` the input method's. In `src/window/` it is three methods of the host, one event and the hint.

**What two independent reviews found**, all repaired test first: the text composed in a secret field came out when its mark was removed, and so did a typed path; undo could bring a secret back; a small field beside a large area made each key lay the large one out again; a lone surrogate stopped the input; arrows passed over places in wrapped mixed lines; an undone and redone choice sent the label for the key; a failed call to SDL counted as done. The demo found that a combobox without `:text` lost what was typed.

**Times** from a letter to the new draw list, ms, median and 95th percentile of 500 letters, on a machine that was in use:

| | Fixed measurer | Real text |
|---|---|---|
| a line of 20 characters | 0.5, 0.7 | 0.8, 1.0 |
| a line of 8,000 | 3.8, 4.6 | 6.5, 7.6 |
| an area of 200 lines, at its end | 0.8, 0.9 | 1.2, 1.3 |
| an area of 10,000 lines, at its end | 4.4, 11.9 | 4.9, 11.4 |

Single letters in 10,000 lines take up to 61 ms, mostly when the garbage collector runs. The time of a whole frame in a hidden window was not steady: 1.4 to 5.3 ms in one run and 16.7 in the next, which looks like waiting for the display. A form beside a log of 24 lines takes 10.7 ms for a letter and 78 at the 95th percentile, nearly all of it in the solver ([ui-layout#10](https://github.com/egao1980/ui-layout/issues/10)).

**Known.** An agent can read a caret only through the core's readers, and cannot set one or insert at it; ui-protocol 0.17.0 has the interface ([the caret](#the-caret-of-a-text-field)), this backend does not implement it yet ([ui-backend-impeller#10](https://github.com/egao1980/ui-backend-impeller/issues/10)). Typing while a resize changes a `choose` shows the old text for a frame ([ui-protocol#87](https://github.com/egao1980/ui-protocol/issues/87)). A wrapped mixed line is laid out by itself (see the limit in the contract). A chord such as `Ctrl+ж` works in the core but does not come from SDL as its hint is set.

**Not seen by anyone:** a real input method, dead keys and AltGr, a Cyrillic layout, the input method in a password field, a second display with another scale.

#### What UI5 gets ([cl-stack#1240](https://github.com/egao1980/cl-stack/issues/1240))

- **Text for a screen reader**: the caret and the selection as indices (`rendered-text-selection`), as rectangles in the window (`rendered-caret-rectangle`, `rendered-selection-rectangles`), and the composition (`rendered-composition`). Indices are characters of a Lisp string; UI Automation and AccessKit count otherwise, so the bridge has to convert.
- **Editing by a client** goes the way of `ui-act … :change`: the whole value, one undo record. A value set while a person composes changes the text under the composition, which stays at the caret.
- **Secrets**: `ui-node-secrecy` and `ui-told-prop` of ui-protocol say what may be told; the readers above answer for the person's host and give places also for a secret field. **They must not go to a client as they are**: a caret's index and a rectangle tell a length.

It must not assume:

- that a field shows the text the program set: a combobox shows what is typed, a chooser its own path, a field its composition;
- that lines of an area are those of the string: they wrap, and their places come from the core's layout, which has no exported reader for lines or characters yet. A text pattern needs one;
- that the focus means that text is taken: read-only and disabled fields have it and take none.

It lacks, and has to add: an exported reader for the lines and the clusters of a field with their rectangles, and an event of the core when a caret, a selection or a value changes, so that updates carry only what changed.

### cl-stack-accesskit contract

*lane* (2026-12-26, [cl-stack#1240](https://github.com/egao1980/cl-stack/issues/1240)). A native package after `cl-stack-impeller`: the AccessKit library for C 0.24.0, a generated CFFI binding, and a Lisp layer that takes accessibility trees as Lisp data. The bridge from `ui-protocol` is in `ui-backend-impeller` (the two contracts after this one). "Checked" below means run by the contract's author on Windows 11, SBCL 2.6.11, on 2026-12-26, with a throwaway prototype that passes the whole suite; "not checked" says so.

#### Systems and files

| System | Holds |
|--------|-------|
| `cl-stack-accesskit` 0.24.0.0 | packages `cl-stack-accesskit` (by hand) and `cl-stack-accesskit.ffi` (generated). Depends on cffi, bordeaux-threads, float-features; asdf-native at definition time |
| `cl-stack-accesskit/generator` | package `cl-stack-accesskit.generator`: `include-directory`, `bindings-file`, `bound-headers`, `generate-bindings`, `write-bindings-file` |
| `cl-stack-accesskit/desktop` | package `cl-stack-accesskit.desktop`: `run-on-private-desktop`, `private-desktop-value`, `require-private-desktop`. Runs a process on a private Windows desktop, for the tests of any system that use a UI Automation client. Windows, SBCL |
| `cl-stack-accesskit/tests` | the suite. Its last case runs the next system |
| `cl-stack-accesskit/client-tests` | the cases with a client, and the client, `tests/uia-client.ps1` |

#### API

| Name | Does |
|------|------|
| `(accesskit-platform)` | the overlay pair, `"windows-amd64"` |
| `(accesskit-library-path)` | the truename of the loaded library, or NIL |
| `(load-accesskit-library &key directory)` | load it, return the truename. Order: `$CL_STACK_ACCESSKIT_NATIVE`, `native/`, `lib/<os>-<arch>/`; with DIRECTORY only there. The same file again answers the same path |
| `(check-accesskit-version &optional expected)` | the library's version if it equals EXPECTED (default: the header's), else `accesskit-version-mismatch`. A library without `cl_stack_accesskit_version` is `"unknown"` |
| `(with-accesskit-float-traps &body)`, `(call-with-accesskit-float-traps thunk)` | `:invalid :divide-by-zero :overflow :inexact` masked; all values returned. The window's message loop belongs inside it (Threads, below) |
| `(accesskit-roles)`, `(accesskit-actions)` | the 182 roles, the 22 actions: keywords in header order, a fresh list |
| `(accesskit-properties)` | a fresh alist of property and type (below) |
| `(accesskit-tree-debug tree)` | check TREE as an adapter would, but for its depth; make the native update, answer AccessKit's own text of it. Holds the values of fields: for tests, never for a log |
| `(read-action-request pointer)` | the plist of a native request, which stays the caller's |
| `(make-accesskit-adapter window &key tree action error-function)` | an `accesskit-adapter` for WINDOW, an HWND as an integer. TREE and ACTION are needed |
| `(update-accesskit-adapter adapter function)` | when a client is there, send what FUNCTION returns: T. NIL when none is there or the window is gone; FUNCTION is not called then |
| `(free-accesskit-adapter adapter)` | T, or NIL when it is freed already (from any thread). On the window's thread, before the window is destroyed |
| `(with-accesskit-adapter (variable window options...) &body)` | freed on every exit |
| `(accesskit-active-p adapter)` | a client has asked and the adapter is not freed. Any thread |
| `(accesskit-adapter-window adapter)`, `(accesskit-adapter-freed-p adapter)`, `(accesskit-adapter-last-error adapter)` | readers |
| `(accesskit-live-counts)` | a fresh plist `(:adapters n :nodes n :updates n :requests n)`. The last three are 0 whenever no function of the layer runs |

#### The data

A **tree** is a plist: `:root` id (needed), `:nodes`, `:focus` (default: the root), `:toolkit-name`, `:toolkit-version`. An **update** is a plist of `:nodes` and `:focus` (default: the last focus) and nothing else: a tree keeps its root. A **node** is a plist: `:id`, an unsigned 64-bit integer; `:role`; any properties. The order of nodes and properties does not matter; of a property given twice the first counts. A node in an update replaces the old one as a whole. A node that no parent lists any more is gone with everything below it, but for what another node of the update lists.

The property names are the header's setters, `accesskit_node_set_read_only` as `:read-only`, and `:actions`, `:child-actions`. `:tree-id` and trees inside trees are left out. NIL leaves a property out, except the two of type `:boolean`, where NIL is false.

| Type | Value | Properties |
|------|-------|------------|
| `:flag` | T | `:hidden :multiselectable :required :visited :busy :live-atomic :modal :touch-transparent :read-only :disabled :italic :clips-children` and the six `:is-…` |
| `:boolean` | T or NIL | `:expanded :selected` |
| `:string` | a string | 21, among them `:label :description :value :author-id :placeholder :tooltip :role-description :keyboard-shortcut`. The words of a node of the role `:label` are its `:value`; with only a `:label` it has an empty name for a client (checked) |
| `:id`, `:ids` | an id; a list or vector of ids | `:active-descendant :error-message :in-page-link-target :member-of :next-on-line :previous-on-line :popup-for`; `:children :controls :details :described-by :flow-to :labelled-by :owns :radio-group` |
| `:double`, `:float` | any real that is finite in that format | 11, among them `:numeric-value :min-numeric-value :scroll-y`; `:font-size :font-weight` |
| `:index` | an unsigned 64-bit integer | `:level :row-count :row-index :row-span :column-count :column-index :column-span :size-of-set :position-in-set`. `:position-in-set` and `:level` count from 0: 0 is announced as 1 (checked) |
| `:color` | `(red green blue alpha)`, octets | `:color-value :background-color :foreground-color` |
| `:decoration` | `(style red green blue alpha)` | `:underline :overline :strikethrough`; style `:solid :dotted :dashed :double :wavy` |
| `:rect` | `(x0 y0 x1 y1)` | `:bounds`, in client pixels of the window, or in the parent's space when a `:transform` is above |
| `:affine` | six reals | `:transform` |
| `:octets`, `:floats` | a list or vector | `:character-lengths :word-starts`; `:character-positions :character-widths` |
| `:selection` | `(anchor-node anchor-index focus-node focus-index)` | `:text-selection` |
| `:actions` | a list or vector of actions | `:actions :child-actions` |
| `:custom-actions` | `((id . "description")…)`, id a signed 32-bit integer | `:custom-actions` |
| `(member word…)` | a word | `:invalid :toggled :live :text-direction :orientation :sort-direction :aria-current :auto-complete :has-popup :list-style :text-align :vertical-offset` |

Strings are UTF-8 outside. A surrogate on its own becomes U+FFFD. A NUL goes through to the node; a UI Automation client sees the text before it (checked).

A **request** is a plist `(:action action :node id)`, with one more pair when it has data: `:custom-action` integer, `:value` string, `:numeric-value` double, `:scroll-unit` `:item`/`:page`, `:scroll-hint` word, `:scroll-to-point` or `:set-scroll-offset` `(x y)`, `:set-text-selection` in the form of `:selection`. Seen from UI Automation: setting a range's value sends `:set-value` with `:numeric-value`; Invoke and Toggle send `:click`. A client that leaves UI Automation's `AutoSetFocus` on, which is the default and all .NET's client can do, sends a `:focus` request before it acts, and Windows brings the window to the front. So a reader takes requests in order and does not count them.

**Text.** A *field* is a node whose role AccessKit serves as text: `:label`, `:document`, `:terminal`, `:spin-button`, `:editable-combo-box` and the 13 text inputs (`:text-input :multiline-text-input :search-input :date-input :date-time-input :week-input :month-input :time-input :email-input :number-input :password-input :phone-number-input :url-input`); a test asks a client for the list. The text of a field is that of all `:text-run`s below it, at any depth; the field of a run is the nearest one above it. A run is a piece of a line: `:value` (left out, it is sent as `""`), and `:character-lengths`, the UTF-8 length of each character in octets. `:word-starts`, `:character-positions` and `:character-widths` count characters. A run has at most 255 characters, because AccessKit counts them in 8 bits when it looks for a word; a longer line is several runs that name each other as `:next-on-line` and `:previous-on-line`. Only the last run of a field may be empty: a client cannot move back over another one.

**The id of a run belongs to its field for good.** A client may hold a range of the field, and AccessKit ends the process when it reads the range after the id came back in another field. A run that would leave a field within one update is refused. An id that goes in one update and comes back in another field in a later one is **not** noticed, and ends the process the same way (checked).

#### What is refused, and with what

Everything is checked in Lisp before anything native is made. Errors are `accesskit-error`s.

| Condition | Readers | Restarts |
|-----------|---------|----------|
| `accesskit-library-not-found` | `-platform -overlay -tried` | `use-value` (a file), `retry`, `continue` (NIL) |
| `accesskit-library-already-loaded` | `-loaded -requested` | |
| `accesskit-version-mismatch` | `-expected -actual` | `continue` (the actual version) |
| `accesskit-invalid-node`, also a `type-error` | `-id -property` | `continue` in `update-accesskit-adapter`: send nothing, NIL |
| `accesskit-invalid-tree` | `-reason -ids` | the same |
| `accesskit-adapter-error` | `-reason -adapter` | `continue`: do nothing, NIL |

`accesskit-invalid-node`: an unknown key, role, action or word, or a value not of its type. The id is NIL for a key of the tree or a wrong id. The datum is the value when that is a number or a symbol and else its type: no text of the application is in a condition.

`accesskit-invalid-tree`, checked in this order:

| Reason | Ids | When |
|--------|-----|------|
| `:text-run` | node | with each node: more than 255 characters, lengths that do not add up to the value's UTF-8 length or end inside a character, a length 0, text without lengths, positions or widths of another count, word starts out of order or past the end. At the end: an empty run with another run after it in its field, also a run the update does not touch |
| `:duplicate-node` | node | an id twice in the nodes |
| `:missing-root` | root | |
| `:duplicate-child`, `:cycle`, `:missing-child` | child | a child twice; the root as a child; a child neither in the tree nor in the nodes |
| `:orphan-node` | node | a new node nobody lists |
| `:cycle` | a node of the ring | nodes that are each other's parents |
| `:duplicate-child` | child | a node moves, and its old parent stays and is not in the update |
| `:moved-text-run` | run | a run stays in the tree and is no longer below a field it was below, by a move of its own or of a node above it |
| `:missing-focus` | focus | the focus is not in the tree afterwards |
| `:missing-reference` | node, target | a property of type `:id` or `:ids` names a node not in the tree afterwards, also from a node the update does not touch |
| `:text-selection` | node, target | an end not in a `:text-run` below the node, or past its last character |
| `:line-link` | node, target | `:next-on-line` or `:previous-on-line` of a text run names something that is no text run of the same field, or a run from which the line comes back to itself. In a node of another role the two are checked as every reference is |
| `:depth` | node | a node deeper than 200 levels, the root counted as 1; also one that moves down without being in the update. For an adapter's tree and updates only, not in `accesskit-tree-debug` |

`accesskit-adapter-error` reasons: `:no-window`, `:other-process`, `:wrong-thread`, `:window-visible`, `:window-has-adapter`, `:freed`, `:busy` (use inside the adapter's own tree function or inside the function of an update), `:unsupported-platform` (not Windows), and `:exit`, which is never signalled: it is the kept condition for a function that was left without an error (below).

After a refused update the tree is what it was: an adapter keeps a table of its nodes (role, parent, children, references, length of a run, the runs beside it) and changes it only when the native update is made.

**What AccessKit does with the same input** (raw calls in child processes; a Rust panic ends the process with code 0xC0000409, no handler runs):

| Input | Result |
|-------|--------|
| a child that is missing; a focus that is missing; a first update without a tree; an orphan; a child twice; a visible window; a second adapter; a window that is gone; WM_GETOBJECT while the tree function runs | **ends the process** (each a case of `abort-test`) |
| a child of two parents in one update; the node with the focus removed; an update while the tree function runs; freeing twice | **ends the process** (seen in probes, no case) |
| `:labelled-by` to a node that is not there; a text selection in no text run | **ends the process later, when a client reads it** (probes) |
| a text run without a value; a text selection in another field's run; `:next-on-line` to another field's run; a run in another field than before, by its id, while a client holds a range | **ends the process when a client reads it** |
| an exit over its frames out of the tree function | **ends the process** at the next message |
| a ring that leaves the tree; the root below another node | **hangs** (probes) |
| runs that name each other, or themselves, as the next on the line | **hangs** the client, then the application |
| an id twice; a child moved without its old parent; a ring beside the tree; the other 13 properties that hold ids, naming nothing; a text run with wrong lengths | goes on, with a wrong tree or a wrong text |
| an empty run between two others; more than 255 characters in a run | goes on, with an error or a wrong word when a client moves |
| a null string | a memory fault, which SBCL reports |
| making or updating an adapter on another thread; updating after the window is gone | went on in the probe; refused here because the header asks for the window's thread |

**The ones that cannot be guarded:**

1. The tree function runs inside AccessKit. If the window gets a client's question or a focus message meanwhile, the process ends. So the function dispatches no messages (a message loop, a dialog, `SendMessage` to a window) and moves no focus (`SetFocus`). The same holds in no other function: an update's function runs before AccessKit is called.
2. A client that sets a value with half a surrogate pair in it ends the process (`accesskit_windows` 0.35.3, `node.rs:1351`); no code of this layer is reached. It is a fault of AccessKit.
3. The id of a run that comes back in another field in a later update (Text, above).
4. A window destroyed before its adapter is freed (Ownership, below).

#### Ownership and order

- Native updates, nodes and requests belong to the layer and are freed on every exit. Pushing a node gives it to the update; answering or sending an update gives it to the library; events are raised, which frees them. A request is copied and freed before the action function is called.
- An update: check thread, freed, busy; NIL when no client is there or the window is gone; call the function; check; make the native update; change the table; send; raise the events. The library's factory callback only hands over the update that is ready.
- **An adapter is freed before its window is destroyed.** In the other order a client that asks for the place of an element between the two ends the process (`util.rs:380`); its other questions are answered. Freeing afterwards works and is right for a window that went by itself, as soon as possible. The adapter never frees itself: a garbage collector's thread is the wrong thread.
- When the native adapter is not made because of any exit, the window does not count as served.
- A callback carries a number, not an object; the adapter is looked up in a table under a lock. A callback that comes after the end finds nothing and does nothing.
- `:active` starts with the first question of a client and lasts until the adapter is freed: the Windows functions of 0.24.0 take no handler for a client that leaves.

#### Errors in the functions

- **A callback always returns to AccessKit.** An exit over its frames would leave its state borrowed. So every exit from the tree and the action function is stopped at the callback: an error, exhausted storage, a `throw`, a restart outside of the function (what an interrupt with `abort` in a REPL does), the end of the thread, `sb-ext:exit`. The exit goes no further, so none of the two functions can leave the program; that is done from the message loop.
- **Tree function**: the callback answers NULL, which the library takes; the client sees the window empty. The condition is kept (`accesskit-adapter-last-error`) and given to the error function with `:tree`; for an exit that is no condition it is an `accesskit-adapter-error` with the reason `:exit`. The next `update-accesskit-adapter` calls the tree function again and sends the whole tree in place of the update; an exit there goes to the caller.
- **Action function**: the request is dropped, the condition is kept and given to the error function with `:action`, as above. The client hears nothing.
- **Function of an update**: the error goes to the caller, nothing is sent, nothing is kept.
- Any exit of the error function is dropped; the last error stays the one it was called for.
- An interrupt for a thread that waits in a foreign function, such as `GetMessage`, runs when a client's question calls into Lisp, before the tree function. It is stopped there in the same way, and the wait goes on.

#### Threads

- The adapter is made, updated and freed on the window's thread. The tree function was always called there.
- **The window's message loop runs inside `with-accesskit-float-traps`.** AccessKit computes with the numbers of the tree when a message arrives. With SBCL's traps on, very large bounds under a transform signal an overflow through its frames, and the next message ends the process; inside the macro they do no harm (a test).
- The action function was always called on a thread of Windows. SBCL takes such a thread. 100 requests in a row arrive while one Lisp thread allocates and another collects (a test).
- During the action function the library holds no lock an update needs: the window's thread updates while the action function waits (a test). The client waits for the action function, so a bridge queues the request and returns.
- The layer calls no function of the caller while it holds its own lock.

#### The binding

Generated from the vendored header; the committed file equals the generator's output (a test).

- **Names**: `accesskit_node_new` is `accesskit-node-new`, a constant `+accesskit-role-button+`, a struct `(:struct accesskit-rect)`, slots are keywords (`_0` is `:-0`). All 448 functions for Windows are bound.
- **Types**: `bool` is `(:boolean :uint8)`; an enum `:uint8`, the tag of `accesskit_action_data` an `int`; `const char *` as a parameter `:string`; `char *` and every other pointer `:pointer`; `size_t` `:size`; `HWND` `:pointer`; `WPARAM` `:uint64`; `LPARAM`, `LRESULT` `:int64`. The union in `accesskit_action_data` has no name: its members are slots of the struct at one offset. Offsets are written out.
- **Structs by value** (117 functions): plain cffi cannot pass them, and Microsoft's x64 convention makes it needless. A struct of 1, 2, 4 or 8 bytes is an unsigned integer of that size, in and out. A larger parameter is a pointer. For a larger result the caller passes a pointer first (`result`), and it is what the function returns. Tests cover 32, 40, 5, 4, 8 and 2 bytes. This holds on Windows x86-64 and nowhere else, so these functions are defined under `#+(and windows x86-64)` only.
- `(accesskit-bindings platform)`, for `:windows`, `:macos`, `:unix`: an alist of C name and symbol. `(accesskit-header-version)`: `"0.24.0"`, given by the generator from the system's version, since the header has none.
- **Refused**: an unknown type, a name twice, an unknown `#if`, a bit field. Nothing is written then. An include guard (`#ifndef …_H`) and `#ifndef __cplusplus` count as true, `#ifdef __cplusplus` as false.

**macOS and Linux: declared, not built, not called.** 339 functions for macOS and 328 for Unix are generated under their own conditions, without those that pass a struct by value. Slice UI6 has to decide about these: colours, rectangles and every getter with an optional value are among them, and on Unix `accesskit_unix_adapter_set_root_window_bounds`. A small C function for each, linked into the library as the version function is, would do; that is not tried. Setters by value include `accesskit_node_set_bounds`, so UI6 cannot start without it. The digests of the archive's libraries for linux-amd64, darwin-arm64, darwin-amd64 and windows-arm64 are data in the build script. The archive has no linux-arm64.

#### The library

`scripts/build-accesskit.ps1` links it from the archive's static library with the C runtime inside (`/MT`), because the DLL of the release needs `VCRUNTIME140.dll`.

| | |
|--|--|
| Size, SHA-256 | 456,192 bytes, `65823584f6b99e1257b74f259b25ae6203a58712fc6dfc826782a2cce5f51934` (MSVC 14.52.37025; the same twice on this machine; another compiler gives another file) |
| Exports | 449: the header's 448 for Windows and `cl_stack_accesskit_version`. The data symbol `ACCESSKIT_TREE_ID_ROOT` is not exported |
| Imports | KERNEL32, ntdll, USER32, OLEAUT32, combase, uiautomationcore, api-ms-win-core-synch-l1-2-0. The script refuses any other |

Not checked: a Windows without Visual C++'s runtime (only the import table was read), and the link on the CI runner.

#### Licence, as found

AccessKit is Apache-2.0 or MIT, with parts from Chromium under BSD 3-clause; its C layer is derived from rustls-ffi (Apache-2.0, ISC or MIT). Compiled in: hashbrown, uuid, static_assertions, the windows crates, rustc-demangle and backtrace (Apache-2.0 or MIT), foldhash (Zlib), the Rust standard library with Unicode data (Unicode-3.0) and compiler-builtins. All allow redistribution with their notices. `LICENSES/` holds 22 texts, unmodified, with source and digest in `LICENSES/ORIGIN`; `NOTICE` says which covers what. No text is missing. The version of backtrace is known only as a commit. Microsoft's C runtime is linked in as object code; its licence text was not read for this.

#### Measured

| | |
|--|--|
| An update with no client | 0.04 µs, no call of the function |
| An update of one node in a tree of 1,001 | 25 to 30 µs; 7 on another day |
| All 1,001 nodes again | 6.7 ms |
| First question of a client, 1,001 nodes | 12 ms |
| An update of one node at the end of a chain of `:group`s, 25 / 50 / 100 / 150 / 200 / 300 levels | 0.5 / 2.5 / 18 / 60 / 130 / 440 ms |
| The same with `:generic-container` | 0.1 / 0.4 / 1.5 / 3.3 / 6 / 13 ms |
| 20 changed nodes below 100 / 200 `:group`s | 350 ms / 2.6 s |
| 200 changed nodes below 25 / 50 `:group`s | 80 / 500 ms |

The time for a depth is AccessKit's. It grows with about the third power of the depth for each changed node, so an interface stays far below the limit of 200. At 10,000 levels AccessKit exhausts the control stack; at 5,000 `:generic-container`s it does not.

One run each on this workstation; events are included, a client that listens is not.

#### Tests

By subject: the library, the bindings, trees, refusals, the adapter, images that die, what the review found, the private desktop, and in `client-tests` what a client sees and does.

- The windows are never shown; two become visible at x = -20000, without activation, because the refusal needs a visible one. Without a client, `wake` sends the window `WM_GETOBJECT`, as Windows does.
- **Every case with a client runs on a private Windows desktop.** UI Automation can bring the window it acts on to the front, a hidden one too, and so take the focus from the person at the machine. `AutoSetFocus` off is not enough: a window came to the front once with it off, and the cause is not known. So these cases are the system `cl-stack-accesskit/client-tests`, and one outer case of the suite, `the-cases-with-a-client-pass-on-a-private-desktop`, starts a second Lisp on a new private desktop that runs them. It passes when all of them passed.
- While that runs, and five seconds after, `cl-stack-accesskit/desktop` watches the foreground of the desktop it was started from. A window of the run in front there ends the run and fails the case. On any other desktop the cases and the client refuse to start. Nothing calls `SwitchDesktop`, which takes the person's whole screen.
- The client is a second process, `tests/uia-client.ps1` in PowerShell 7, on the COM interface `IUIAutomation2` with `AutoSetFocus` off, read back before every command. It takes a window handle and a process id, refuses a window of another process, starts from that window's element, and answers one Lisp form a line. It never uses the root element, the focused element or a global handler.
- `a-client-sets-the-focus` calls `SetFocus`, which always brings the window to the front of its desktop. It is a case of its own, skipped unless `CL_STACK_ACCESSKIT_FOCUS_TEST` is `1`, and runs on the private desktop too.
- The focus cases send `WM_SETFOCUS` to the test's own window. The desktop's focus does not move.
- `abort-test` starts Lisp images that end; `SetErrorMode` keeps error boxes away.

Two interactive images once stopped answering in the middle of work with these tests. The cause was not found and it did not come back. If a suite hangs, take it seriously.

Not checked: Narrator or any other screen reader; high load; more than one client; arm64.

#### Decisions

| Decision | Why |
|----------|-----|
| The subclassing adapter; the plain one is bound only | it needs no place in the window procedure of SDL or of a caller |
| The function of an update runs before the native call, not inside it | errors go to the caller, and messages cannot meet a library in the middle of an update |
| A table of the tree in Lisp | an update is checked against what the library holds; the library ends the process otherwise |
| Every reference is checked, though only `:labelled-by` was seen to end the process | one rule in place of a list of which are not |
| A wrong text run is refused though AccessKit goes on | a client would read a wrong or empty text, and nobody would see why |
| The field of a run is the nearest node with a role that AccessKit serves as text | a run in a paragraph of a document, or a group inside a field, stays possible |
| The limit of 200 levels holds for an adapter and not for `accesskit-tree-debug` | the cost and the stack are those of a served tree |
| NULL from a failed tree function, no minimal tree | the library takes it, and the whole tree can follow |
| `:active` is the layer's own word | the library has no question for it; the first call of the tree function is the moment |
| Properties are the header's setters | a test derives the list from the header, so a new release shows what is new |

### UI5 contract, the core (accessibility as data)

The core (`ui-backend-impeller/core`, package `ui-backend-rendered`) gives the accessibility tree of the window shown as data, and takes what an assistive client asks as data. It has no new dependency and names nothing of `cl-stack-accesskit`. Its words are AccessKit's, as keywords (`CheckBox` is `:check-box`). The window hands the tree to the native adapter and the requests to the core.

Sealed tests: `tests/core/access-*.lisp`. Where this text and a test differ, the test is the contract.

"Checked" below means: read in the sources of accesskit 0.25.2, accesskit_consumer 0.39.3 or accesskit_windows 0.35.3, or run in the core. What is only expected says so. Nothing here was tried with a screen reader.

#### Exports

| Name | What it does |
|---|---|
| `(rendered-accessibility-tree run)` | The whole tree. |
| `(rendered-accessibility-update run token)` | What changed since the answer that had `token`; `NIL` when nothing did. |
| `(rendered-accessibility-act run request)` | Does what a client asks: `(:done EVENT…)` or `(:refused REASON)`. |
| `(rendered-accessibility-words)` | A fresh copy of the tables: `:roles`, `:classes`, `:parts`, `:properties`, `:actions`, `:refusals`. |
| `(rendered-text-lines run key-path &optional first count)` | The lines of a text field with their clusters and places, in units of the window. |
| `(host-accessibility-changed host)` | Generic. The core calls it when there may be something new to ask for. By default it does nothing; the recording host keeps `(:accessibility)`. |
| `(rendered-counts run)` | Gains `:accessibility`, the number of nodes made. |

The four functions that take a run are for the UI thread; elsewhere they signal `ui-wrong-thread`. The tables are in `src/core/accessibility-words.lisp`.

#### The tree

`(:token T :root ID :focus ID :nodes (NODE…))`. A node is `(ID ROLE PROPERTIES CHILDREN)`: a positive integer, a keyword, a plist, a list of ids. A parent stands before its children and nodes stand in the order of the tree. With no window the root, the focus and the nodes are `NIL`. The token is opaque.

Properties stand in the order of `:properties` in the tables, which also has their types. A flag is `T` or absent. `:expanded` and `:selected` are `T` or `NIL` where they apply and absent where they do not. An empty name is absent.

An update has the same form, with only the nodes that are new or not equal to what they were. A node that is gone is no longer in its parent's children. When only the focus changed the update has no nodes but is not `NIL`. After `NIL` the token stays good. With a token that is not the last one given, the answer is the whole tree. The core keeps the last tree given and no other.

Both functions count as asking: after them the host is told once more. A request does not spend the token.

#### Roles

Total over the roles `ui:node-role` answers; a test compares the table with the vocabulary.

| ui-protocol | AccessKit | ui-protocol | AccessKit |
|---|---|---|---|
| `:window` | `:window` | `:text` | `:label` |
| `:dialog` | `:dialog` | `:image` | `:image` |
| `:alert` | `:alert-dialog` | `:heading` | `:heading` |
| `:button` | `:button` | `:progressbar` | `:progress-indicator` |
| `:menubar` | `:menu-bar` | `:link` | `:link` |
| `:menu` | `:menu-item` (the title) | `:toolbar` | `:toolbar` |
| `:menuitem` | `:menu-item` | `:slider` | `:slider` |
| `:menuitemradio` | `:menu-item-radio` | `:switch` | `:switch` |
| `:menuitemcheckbox` | `:menu-item-check-box` | `:radiogroup` | `:radio-group` |
| `:separator` | `:splitter` | `:option` | `:list-box-option` |
| `:textbox` | `:text-input` | `:listbox` | `:list-box` |
| `:spinbutton` | `:spin-button` | `:tree` | `:tree` |
| `:checkbox` | `:check-box` | `:treeitem` | `:tree-item` |
| `:combobox` | `:combo-box` | `:group` | `:group` |
| `:tablist` | `:tab-list` | `:form` | `:form` |
| `:table` | `:table` | `:list` | `:list` |
| `:status` | `:status` | `:code` | `:code` |

`:classes` refines it: submit button `:default-button`, text area `:multiline-text-input`, date `:date-input`, combobox `:editable-combo-box`, scroll `:scroll-view`, pairs `:description-list`. Two rules stand above both tables: a secret text field is `:password-input`, and a `:group` with no name is `:generic-container`, which UI Automation does not show (checked). A role the table lacks becomes `:group` with its name, never an error; the sealed test cannot reach this, because the vocabulary has no such role.

`:splitter` for a separator is what the Windows adapter turns into UI Automation's Separator (checked).

#### Names and states

- **One source.** The core keeps the node object a backend is given and reads `ui:node-role`, `ui:node-name`, `ui:ui-node-secrecy` and `ui:ui-told-prop`. It does not use `ui:ui-tree`, which refuses with `:agent-access :none`. A screen reader is not an agent, so agent access changes nothing here. A test compares names and roles with `ui-tree` where that may be read.
- **`:a11y :merge`.** `ui-protocol` has no public reader for the joined name without agent access. The core joins the names below with a space, as `ui-tree` does; the nodes below are not in the tree. A test holds it to `ui-tree`.
- The name of a `:label` is its `:value`, not its `:label`: AccessKit reads it there (checked).
- `:description` is the error, the description and the tooltip, each once, none equal to the name, joined by a line break. An error also gives `:invalid :true`. `:tooltip` has the tooltip too, but the Windows adapter does not read that property (checked).
- `:live` is `:polite` for the role `:status`; `:a11y :live` wins.
- `:level`, `:position-in-set` and the row and column indices count from 0. `:size-of-set` is on the container.
- An uncertain progress bar has no numbers. Numbers are those of the props: a slider's default range is 0 to 100, its step 1; a progress bar runs from 0 to its maximum, by default 1.
- A number that no double holds (beyond the largest double, infinite, not a number) is left out, alone: AccessKit takes no such number and would refuse the whole update. This holds for `:numeric-value`, its minimum, its maximum and its step. The text of a number field has the digits all the same.
- The `:label` of a data row of a table is the texts of its cells joined with ", " ("Ada, 36"), because a client makes no name for a row from what is below it. A cell with no text gives nothing, not even a comma; a row whose cells all have no text has no `:label`. The row of headers has no name. A cell that changes brings the row's new name in the same update.
- `:keyboard-shortcut` is the text the menu item draws.

#### Parts that are nodes

| Widget | Parts |
|---|---|
| Listbox, tree | Its rows are the option and item nodes, all children of the list, in the order of the rows. A tree's items have `:level`, and `:expanded` when something is below them. |
| Select, combobox | While open: a list with the options. |
| Radio group | The options, with `:toggled`. |
| Tabs | The tabs, then a tab panel named after the active tab, with the content. |
| Table | A row of headers (row index 0, no name), the rows (index + 1), each named by the texts of its cells, with their cells, or the text for an empty table; then the pager: `Previous`, `1 / 2`, `Next`. `:row-count` counts the headers. |
| Split | The divider, between the two panes. |
| Pairs | Terms and definitions in turn. |
| Code | A label for each line that has text. |
| Card | Its footer, last. |
| Menu in a bar | The title; below it, while open, a `:menu` with the items. A context menu is there only while open. |
| Alert | The message and the buttons. |
| File chooser | The field, `Cancel`, `Choose`. |
| Text field | Its runs, see below. |

Of rows, options and lines of code the tree has those in view and one more at each edge. AccessKit keeps the first and the last neighbour out of view of a parent with `:clips-children` in the tree a client walks (checked), so a client can always bring the next row into view. A table of 10,000 rows makes fewer than 60 nodes.

#### Ids

A counter from 1 for each run. A node keeps its id as long as `ui-protocol` keeps the node. An option or an item is a node and goes by its key, wherever it moves. A tab, an option of a select and a header go by their key, a second one with the same key by its number; other parts go by index. No id is given a second time to something else. A run of text keeps its id when lines come or go above or below it.

`ui:table` has no key for a row, so a table's row goes by its index: after sorting, the ids stay and the texts move.

#### Bounds

`(X Y WIDTH HEIGHT)` in physical pixels of the client area: the rectangle as drawn, scrolled, not clipped, times the scale, as rationals. There are no transforms. What scrolls has `:clips-children`, and `:scroll-x`, `:scroll-y` with their minimum and maximum in pixels, for each direction that can move. A node scrolled away stays in the tree with its true bounds. What is hidden (`:a11y :hidden`, not visible, in a closed details or menu) is not in the tree.

#### Focus and modal surfaces

`:focus` is the node that has the core's focus, or the root when nothing has it: AccessKit wants a focus in every update (checked). A list, tree, table, tab list, radio group, open select or combobox, split, alert and file chooser name the row or part in `:active-descendant`. The adapter reports that one as focused (checked in the consumer).

- While a modal surface shows, the window has only the front one below it. The popovers in that surface are its children, after its own, those in front last; a context menu that is open comes behind them. Popovers and dialogs of the window behind it are not in the tree.
- When a menu of the bar is open while a modal surface shows, the title of that menu, with its open list, is a child of the window too, after the surface, as it is drawn. The bar and its other menus are not there. The menu is on top: what it lists is done, and what the surface lists is refused with `:not-now` until the menu is closed, which `:collapse` on the title does.
- The nodes behind keep their ids and come back with them.

#### Telling the host

`host-accessibility-changed` is called after a commit or an event that may have changed the tree, once until the next question, and never before the first. It may be called when the update turns out to be `NIL`; it may not be left out when it is not. An open tooltip changes nothing here: its text is in the node already.

A run nobody asked makes no node and calls nothing. With a client, a key in a field of 2,000 lines makes fewer than 40 nodes, sends at most 12, and lays out and segments what it does without one (the bound of UI4). A commit that changes two of 60 texts makes at most 8.

#### Requests

`(:action A :target ID :data D)`. A client's hand is the person's hand: a request goes through the same rules, the same handlers and the same events as input. `ui-act` and its log are not used. A program sees `ui:*ui-event-origin*` as `:user`, as for the pointer.

| Action | Data | What it does |
|---|---|---|
| `:click` | | What a click on the node does. A select, a menu title and a details open or close. |
| `:focus` | | Moves the focus there. |
| `:expand`, `:collapse` | | Only the one that applies is listed. |
| `:increment`, `:decrement` | | One step. |
| `:set-value` | string or number | A field: the whole text, as one paste; a string of digits is a text, whatever its length. A slider: held to its range and snapped to its step. A divider: the position in percent. |
| `:replace-selected-text` | string | As a paste. An empty string deletes the selection. |
| `:set-text-selection` | `((RUN . INDEX) (RUN . INDEX))` | The anchor and the caret. An index past the end is the end. |
| `:show-context-menu` | | Where the node has one. |
| `:scroll-up`, `-down`, `-left`, `-right` | `:item` or `:page` | A line, or what Page Down does (the viewport less a line). |
| `:set-scroll-offset` | `(X Y)` in pixels | Held to the range. |
| `:scroll-into-view` | | Listed by everything in something that can scroll (the rows of a list that can, too), by the options of an open list and by every run. An option of a radio group scrolls what the group is in. |

A node lists in `:actions` what it takes now, in this order. A surface with another surface or an open menu on top (the window behind a dialog, a dialog behind a menu) does not list its own scrolling. The controls behind an open menu keep their list and answer `:not-now`. A disabled node lists `:scroll-into-view` at most. What is read-only does not list what would change it.

| Control | Takes, besides scrolling and the context menu |
|---|---|
| Button, link, menu item | `:click`, `:focus` |
| Check box, switch | `:click`, `:focus` |
| Radio group; its option | `:focus`; `:click` |
| Slider, divider | `:focus`, `:increment`, `:decrement`, `:set-value` |
| Text field, text area | `:focus`, `:set-value`, `:replace-selected-text`, `:set-text-selection` |
| Number field | the same and `:increment`, `:decrement` |
| Date field | `:focus`, `:increment`, `:decrement`, `:set-text-selection` (a date cannot be typed yet either) |
| Combobox | as a text field, and `:click`, `:expand` or `:collapse` |
| Select, details, menu title | `:click`, `:focus`, `:expand` or `:collapse` |
| List, tree, table, tab list, alert, file chooser | `:focus` |
| Option, row, tab, sortable header, button of a part | `:click` |
| Item of a tree | `:click`, `:expand` or `:collapse` |
| Field of a file chooser | as a text field without `:focus` |

A menu title takes `:focus` only when it can have the focus.

Refusals, the first that holds:

| Reason | When |
|---|---|
| `:gone` | No such node in the tree now: removed, hidden, below a modal surface, or never there. |
| `:disabled` | The node does not list the action and is disabled. |
| `:read-only` | It does not list the action because that would change it. |
| `:unsupported` | It does not list the action for another reason, or a number in the data is one no double holds. |
| `:gone` | `:set-text-selection` on a field that takes it, with an id that is not a run of this field now. |
| `:not-now` | The rules refuse it. A program's own rule on `:refused` holds for a client too. |

Clients ask about nodes that are gone all the time, so none of this is a condition. A request that is no request is a `type-error`: not a plist of at most these three keys, a list without an end, an unknown action, a target that is no positive integer, data of the wrong type. Data of an action that takes none is not looked at. The condition has no text of the request in it: a string stands there as its class.

A request that is not refused enters what is being composed first, as a press of the pointer does, so the program hears the `:change` of the text before what the request does. Only a request that scrolls the field that is composed in (`:scroll-…`, `:set-scroll-offset`, `:scroll-into-view` on it or on one of its runs) leaves the composition as it is. A refused request does nothing to it, except when the answer `:not-now` comes from the rules: the text is entered by then.

Only `:focus` moves the focus, besides what the action itself does (a menu that opens). A request about text is one edit: one `:change`, one undo record.

A `:click` differs from the pointer in one thing. A person's first click elsewhere only closes an open list of options or a popover with `:dismiss :any`; a client's click does what it names and leaves those open.

#### Text

A text field that is not secret has `:text-run` children and never a `:value`. Labels, headings and code need no runs: the Windows adapter reads their name or value (checked). A client can then not walk a label by character.

- One run for each line shown and each piece of one direction in it, in the order of the text, at most 255 characters. Runs of one line are linked by `:next-on-line` and `:previous-on-line`.
- A character is a grapheme cluster. `:character-lengths` has its length in UTF-8 bytes; the sum is the length of `:value`. A length is a u8 in AccessKit (checked), so a cluster of more than 255 bytes is given as several characters.
- A line break belongs to the run it ends and is one character. A caret at the end of such a line is before the break. A text that ends with a break has a last run that is empty. A caret at a soft wrap is at the end of one run or the start of the next, as it is drawn.
- `:word-starts` are the places Ctrl+ArrowRight stops at.
- `:text-selection` is always there: anchor and caret, each a run and an index.
- `:character-positions` and `:character-widths` are in pixels from the left edge of the run, or from its right edge in text from right to left. A line break has the width 0.
- **All text, places for what shows.** A large area gives the text of every line, because a client reads by line and by document. Only runs in view have bounds, positions and widths. UI Automation gives no rectangle for text out of view anyway.
- **Composition.** The client reads what shows: the text with the composed part in it, and the caret in it.

| Text | Characters | Bytes |
|---|---|---|
| `one` | 3 | 1 1 1 |
| Three Cyrillic letters | 3 | 2 2 2 |
| `a`, `e` with a combining accent, `b` | 3 | 1 3 1 |
| `a`, an emoji beyond U+FFFF, `b` | 3 | 1 4 1 |
| `a`, a family of three joined by ZWJ, `b` | 3 | 1 18 1 |
| Two flags | 2 | 8 8 |
| Nothing | 0 | |

`rendered-text-lines` gives for each line `(:start :end :rectangle :clusters)`; a cluster is `(START END X WIDTH DIRECTION)`. Indices are those of the Lisp string, places are units of the window. It is `NIL` for a secret field, for what is no text field and for what does not show.

#### Secrets

`ui-node-secrecy` and `ui-told-prop` decide; the core decides nothing itself. The reason: a screen reader serves the person at the screen, but any process on the machine can read UI Automation, agents included.

- **A secret field** gives its role, its caption if `ui-told-prop` tells it, its flags, and `:focus` and `:set-value`. No value, no runs, no placeholder, no selection, no composition, nothing on whether there is text in it. What is typed makes no update. Setting it works, for a password manager. A secret combobox or number field is a `:password-input` with the same two actions.
- **Any other secret** gives its public label as `ui-protocol` tells it, or eight marks: also when it has no name or its text is empty, when it is marked itself in a marked container, and when it is a group, which is then a `:group` and never a `:generic-container`. So the tree has marks exactly where `ui:ui-tree` says `:redacted`. No numbers, no `:toggled`, no `:selected`, no position, count, level or scroll range. Parts made from its props are not in the tree. Nodes of the program below it are, with marks.
- **A table** can be marked, or what it is in, but no single row, column or cell. A secret table has no rows in the tree, so there is no row name with marks in it.
- **An alert** that is marked itself gives the labels of its buttons (the owner's decision). Below a secret container it does not, and then a client cannot answer it.
- **Bounds** are the drawn rectangle. A field's does not follow its text. A label the screen draws in full does tell its length by its width, and so do its neighbours' places. Hiding that would put a client's focus frame in the wrong place.
- **The cost for a blind person.** They hear marks where a sighted person sees marks too, and there is no "reveal". Worse: the screen shows whether a secret box is checked and which secret option is chosen, and a client does not say it. They can operate it but not check the result.

#### Tests

Sealed: 322 cases in 7 files; `access-support.lisp` has the helpers and the rules every tree keeps (`tree-problems`).

| File | Cases | What |
|---|---|---|
| `access-words-test` | 5 | The tables against the vocabulary. |
| `access-tree-test` | 69 | Eight trees by hand, all gallery programs at two scales after every step, 30 node states, names against `ui-tree`. |
| `access-place-test` | 31 | Bounds, focus, modality, what is hidden, rows, ids, counts, threads. |
| `access-text-test` | 33 | Characters, carets, lines, directions, composition, the reader. |
| `access-update-test` | 39 | Updates applied to the old tree for every step of every program, tokens, the host, work. |
| `access-request-test` | 77 | What each control does, refusals, malformed requests, text, scrolling. |
| `access-secret-test` | 68 | 31 kinds in a secret container, 29 marked themselves, fields, updates, conditions. |

After the seal: `access-more-test` (found while building) and `access-review-test` (one case or more for each finding of the review, and random programs with fixed seeds whose updates are compared with a second run of the same history that nobody asked before).

**Frozen trees.** `tests/core/access-goldens.sexp` has the tree of every gallery program at its start and at the end of its script, at scale 1, with node numbers in the order of the tree in place of ids. `(write-access-goldens)` in `access-golden-test.lisp` writes it again. An agent read the trees before they were frozen; no person has.

#### Decisions

- **`:active-descendant`, not the option as focus.** The focus stays one node per control, as in the core, and the consumer resolves it.
- **`:gone` for hidden and below a modal surface.** The node is not in the tree the client has or will get; a finer reason would tell it about something it cannot see.
- **A flat tree widget.** The core has rows, not nested boxes; `:level` says the rest.
- **The words are tables, the refusals of actions are the rules of UI3.** The order of refusals has no layers a rule would add to.
- **Frozen late.** The file was written from the reviewed core. One made from a prototype would have frozen its mistakes.

#### Limits

- Extending a multiple selection: UI Automation's Select and AddToSelection both arrive as `:click` (checked). A click selects one row alone.
- Activating a row (the double click), and custom actions: `ui-protocol` has nothing a client could be told of.
- The Windows adapter has no Scroll pattern (checked), so the scroll actions are for other platforms and later versions.
- `drawing-view` and `tray` are UI6; the caret for agents is [ui-backend-impeller#10](https://github.com/egao1980/ui-backend-impeller/issues/10).

#### What other libraries lack

- **ui-protocol: the joined name of `:a11y :merge` without agent access.** `(ui:node-name (ui:stack (list (ui:text "Two") (ui:text "words")) :a11y '(:merge t)))` does not give "Two words"; only `ui:ui-tree` does, and it is refused with `:agent-access :none`. The core repeats the rule until there is a reader.
- **ui-protocol: a key for a table's row.** Without it a client loses its place when a table is sorted.
- **canvas-protocol:** nothing found.

#### Open readings for the owner

1. A secret says marks to a screen reader too, and does not say whether a secret box is checked. Is that right, or should the state be told?
2. A secret label's bounds tell how long it is. Keep the drawn rectangle?
3. An alert below a secret container cannot be answered by a client. Should it tell its buttons as an alert marked itself does?

### UI5 contract, the window (AccessKit on Windows)

The window (`ui-backend-impeller`) gives the accessibility tree of the core to Windows and takes what an assistive program asks for. The core has the data and does the asking ("UI5 contract, the core"); `cl-stack-accesskit` has the native adapter. This part joins them. It adds no rule of its own about roles, names or what may be done.

Sealed tests: `tests/window/access-*.lisp` and `tests/window/uia-client.ps1`. Where this text and a test differ, the test is the contract.

"Checked" means: seen in a throwaway prototype on Windows 11, with a UI Automation client in a second process where a client is named. "Read" means read in a source or in Microsoft's documentation and not run. Nothing here was tried with a screen reader.

#### Exports

| Name | What it does |
|---|---|
| `(impeller-accessibility-data answer &key update)` | The core's answer as a tree, or with `:update` as an update, of `cl-stack-accesskit`. Pure. |
| `(impeller-accessibility-request request root)` | A request of `cl-stack-accesskit` as one for `rendered-accessibility-act`, or `NIL` when the core has nothing for it. Pure. |
| `(impeller-accessibility-statistics backend)` | A fresh plist, see below. Any thread. |
| `(impeller-backend-resources backend)` | Gains `:adapters`, 0 or 1. |

`impeller-frame-statistics` stays as it is: it is about frames. The two pure functions are in `src/window/accessibility.lisp`, the bridge in `src/window/bridge.lisp`.

The statistics:

| Key | Value |
|---|---|
| `:state` | `:closed` before the start and after the stop; `:unsupported` on a platform with no adapter; `:failed` when the adapter could not be made; `:waiting` with an adapter nobody asked; `:active` once a client asked |
| `:trees` | how many times the tree function answered with a tree |
| `:updates` | how many updates were sent. "Nothing changed" does not count |
| `:requests` | how many requests the core answered with `:done` |
| `:refused` | how many had no translation, or the core refused, or failed |
| `:dropped` | how many came when the queue was full, or still waited at the stop |
| `:error` | the last error, a condition, or `NIL` |

Every request is in one of the last three counts. The counts and the error are kept over a stop, and go on in the next start of the same backend, so that they can be read after the end.

#### Where it runs

Only on Windows on x86-64, the one platform `cl-stack-accesskit` has a library for. The dependency is `(:feature (:and :os-windows :x86-64) (:version "cl-stack-accesskit" "0.24.0.0"))`. `:os-windows` is a feature of UIOP and is there before any system is loaded; `:windows` comes from `trivial-features`, too late (checked: the resolver understands the form). Elsewhere the package `cl-stack-accesskit` does not exist. So the translation is in a file that names nothing of it, and the native part is in a file of its own. Which platform has an adapter is said in one place of the sources, `src/window/adapter.lisp`. UI6 adds others there, and to the dependency.

#### The words

The core uses AccessKit's words already. What differs:

| The core | The layer |
|---|---|
| `(ID ROLE PROPERTIES CHILDREN)` | `(:id ID :role ROLE PROPERTY… :children CHILDREN)` |
| the root's id, in every place: the root, the focus, children, `:active-descendant`, `:previous-on-line`, `:next-on-line`, `:text-selection` | `0` |
| `:bounds (x y width height)` | `(x0 y0 x1 y1)` |
| `:text-selection ((ID . I) (ID . J))` | `(ID I ID J)` |
| a number no double holds | the property is left out |
| a node `:password-input` | gains `:value ""` |
| `:root NIL`: no window is shown | root 0, focus 0, the one node `(:id 0 :role :window)` |

- **The root is 0.** The core counts ids from 1 and gives another window node another id. A tree of the layer keeps its root for life. So the root has the one id the core never uses (checked: the client sees the second window in place of the first).
- **`:value ""` of a password field.** Without a value UI Automation has no ValuePattern for it, so a person's password manager could not fill it (checked both ways). It is the same whatever is in the field, and the client reads nothing of the text and not its length (checked over all properties of UI Automation).
- An update has `:nodes` and `:focus` and no `:root`.

A request, `(:action A :node ID …)`, becomes `(:action A :target ID :data D)`:

| Action | `:data` from |
|---|---|
| `:set-value` | `:value`, or `:numeric-value` |
| `:replace-selected-text` | `:value` |
| `:set-text-selection` | `:set-text-selection (AN AI FN FI)` as `((AN . AI) (FN . FI))` |
| `:scroll-down` `:scroll-up` `:scroll-left` `:scroll-right` | `:scroll-unit` |
| `:set-scroll-offset` | the list of two numbers |
| the other actions of the core | none; a `:scroll-hint` is dropped |

Node 0 is ROOT (Requests, below). The function answers `NIL` for an action the core's tables do not have, for data that is missing, for a number that is infinite or none (checked: a client can send them), and for node 0 with no root. `NIL` is counted as refused. Nothing is signalled.

`access-words-test` compares every table of the core with those of the layer, both ways. A new role, property or action on either side fails there.

#### The adapter's life

- One for each session, on the window's HWND (SDL's window property `"SDL.window.win32.hwnd"`).
- It is made on the UI thread, after the window, GL and Impeller are there and before the backend watches SDL's events. The window is still hidden: Windows must know the adapter before the window is first shown.
- It is freed early in the stop: after the event watch is taken away, before text input ends and before the renderer, GL and the window go. First the queue is closed, then the adapter is freed. The step is one of those `close-session` runs on every way out, also when another step fails and when the start fails half way.
- If making it fails, the window opens without it. The state is `:failed`, the error is kept and warned of once. It is not tried again in that session.

#### When the tree is asked for

Windows asks by a message to the window. The layer then calls the tree function, on the UI thread, inside SDL's message handling. It can come at any moment at which the thread takes messages. The function does not dispatch messages and calls nothing that does.

| Moment | Answer |
|---|---|
| waiting for events, at rest | the whole tree, at once |
| in the program's `ui-update` or `ui-view` in a turn of the backend, or in a call of `ui-call` | nothing yet |
| the same in a `ui-run-step` that the program calls itself | the whole tree of before the commit; the next turn sends the update |
| between the first of `backend-create`, `-set`, `-insert`, `-remove`, `-destroy` and the end of `backend-commit` | nothing yet |
| in a frame, a frame hook included | nothing yet |
| in a live resize, which draws inside a call of Windows | nothing yet; the tree follows in the turn after it |
| before the first commit is over, and from the start of the stop | nothing yet |
| inside our own `update-accesskit-adapter` | the whole tree: see the trap below |

- **"Nothing yet"** is a private condition, a subclass of `error`, signalled from the tree function. That is the only way the layer has (`cl-stack-accesskit` then gives AccessKit no tree and calls the function again at the next update). The bridge's error function knows it and does not count, keep or warn of it. `accesskit-adapter-last-error` of the layer does hold it: do not show that reader's answer as `:error`.
- After "nothing yet" the tree is *owed*. A turn with something owed does not wait for events, and sends at its end. So the tree follows in the same turn (checked for every row; for the program's functions with `ui-view` and `ui-call`, not with `ui-update`).
- **A trap.** After "nothing yet" the layer calls the tree function again *inside* our call of `update-accesskit-adapter`. The backend's mark for "at work" is set then. The bridge needs a mark of its own that says "this is my question".
- **A second trap.** The window has methods of its own already: `backend-create` `:after`, `backend-set` `:before`, `backend-destroy` `:after`, all on `impeller-backend`. A second method with the same qualifier replaces the first without an error. Put the mark into them.

#### Updates

- `host-accessibility-changed` only sets the mark "owed". It is called inside a commit and must do no more.
- The turn sends at its very end, after the step and the frame, so the places are those of the new layout. At most one update a turn: 20 messages in a turn are one update (checked).
- The live resize sends none.
- With no client the layer does not call the update function, so the core makes nothing. Checked by counting: after 50 commits `rendered-counts` has `:accessibility` 0. Measured: a commit took 0.38 to 0.40 ms with the adapter and 0.39 to 0.43 ms without, five rounds of 3,000.
- A tree of more than 200 levels is refused by the layer (`:depth`). The client keeps its last tree until the depth is within the limit again; then the next turn sends the whole tree. There is one warning.
- An idle window stays idle, with a client too.

#### Requests

- They come on threads of Windows. The callback puts the request in a queue under a lock, wakes the loop with `backend-wake`, and returns. It asks the core nothing and signals nothing.
- The UI thread performs them in order in its next turn, after the native events and before the step, each through `impeller-accessibility-request` and `rendered-accessibility-act`. A turn with a request waiting does not wait for events. The program gets the ordinary events: `:click`, `:change`.
- The queue holds 1,000. When it is full the newest is dropped and counted.
- A request for the root (node 0) is kept with the root the client had when it was queued. When the window has changed by the time it is performed, it is refused, as one for any other node of the old window is.
- At the stop the queue is closed under the lock. What waited is dropped and counted; what comes later is ignored. Nothing is performed after `ui-stop`.
- They are the person's input. They need no agent access and no focus of the window.
- `:gone`, `:disabled`, `:read-only`, `:unsupported` and `:not-now` are answers, not errors. The client is not told: AccessKit has no way back. It sees the state in the next update.

#### The focus

- The adapter follows `WM_SETFOCUS` and `WM_KILLFOCUS` itself. The bridge always gives the focus of the core.
- A window that is not in front has no focused element for the client, whatever the core's focus is. When it comes to the front the client sees the node that has it (checked with the two messages sent to the test's own window).
- **UI Automation takes the focus of the desktop.** Windows brings the window to the front before `Invoke`, `Expand`, `Toggle` and so on, *a hidden window too*, and AccessKit sends a `:focus` request before the request itself. A client can turn that off (`AutoSetFocus` of `IUIAutomation2`), which did not hold every time (see the tests of the [native package](#cl-stack-accesskit-contract)). The element's `SetFocus` does it always. The bridge does nothing about it: it is what a person with a screen reader expects.

#### Errors

| Where | What happens |
|---|---|
| making the adapter | no adapter, state `:failed` |
| the tree function | the client sees an empty window |
| an update | the client keeps what it had |
| performing a request | that request is refused, the others go on |

In all four the error is kept in `:error`, and the first one of a session is told with `warn`. The run goes on.

- **Why not as a frame's error.** That one stops the turn and reaches the program's handlers. A window that cannot be drawn is no use; a window whose tree is wrong is still good for everyone who does not need the tree. And a program that runs `run-ui` in a `handler-case` for `error` would end.
- **Why a warning.** `ui-protocol` has no condition for "the backend has trouble and goes on". Its errors would reach the same handlers. A plain warning is seen, can be muffled with `muffle-warning`, and ends nothing, also when it cannot be written because `*error-output*` is closed.
- The warning says whether the tree or a request was lost, and names the type of the condition and no text of it: the text may hold a name or a value from the window.
- Handlers of the program do not run inside `rendered-accessibility-act`: it queues messages. An error in `ui-update` or `ui-view` comes later, in the step, and is the program's as always.
- **After a failure** the token is forgotten, so the next answer has the whole tree. The next try is at the end of the next turn that took an event or drew a frame. An idle window does not try again and again (checked: the loop sleeps).

#### Tests

| File | What it holds |
|---|---|
| `access-words-test` | the tables of the core against the layer's; both translations; the trees of all gallery programs, taken by the layer |
| `access-moment-test` | nothing is made for nobody; one update a turn; idle; asked at each moment |
| `access-end-test` | the adapter on every way out; before the window is seen; an adapter and a tree that cannot be made |
| `access-order-test` | messages are handled with the float traps masked; the adapter goes before the window; a failure is told at the end of a turn |
| `access-trouble-test` | a warning that cannot be written; what the warning says was lost; the root a request means |
| `access-desktop-test` | the outer case that runs `ui-backend-impeller/client-tests` |
| `access-elsewhere-test` | other platforms: the window opens without an adapter. Never run |
| `access-support` | the messages to the own window |

`ui-backend-impeller/client-tests`, the cases with a client in another process:

| File | What it holds |
|---|---|
| `access-client-test` | names, control types, values, patterns, places, after a move and a new size; press, set, toggle, choose, open, close, scroll; text, the line at the caret, an emoji; the focus; a password; what is refused |
| `access-moment-client-test` | order, thread and bound of requests; no agent access needed; another window node; a late client; a node that is gone; 1,000 commits while a client reads |
| `access-end-client-test` | two sessions; closing while a client asks; nothing after the stop; nothing lost with a failed update |
| `client-cases` | the client's process |

Every case with a client runs on a private Windows desktop, watched through `cl-stack-accesskit/desktop`, as in the tests of the [native package](#cl-stack-accesskit-contract), where the reason and the rules are. A new case with a client goes into `client-tests`. It starts from the HWND of the test and checks its process, never asks for the desktop's root or the focused element, and has no event handler. The cases in the suite itself send `WM_GETOBJECT` to their own hidden window and give requests to the action function; they use no client.

#### Decisions

| # | Decision | Why |
|---|---|---|
| 1 | The root is 0 | The layer's root cannot change; the core's does |
| 2 | "Nothing yet" is a private error | The layer has no other way |
| 3 | A reader of its own, not more keys in the frame statistics | They are about frames and are read for each frame |
| 4 | Trouble of accessibility is a warning, once a session | It must not end a program |
| 5 | The queue is 1,000 long and drops the newest | A person makes a few requests a second; what came first is what was meant first |
| 6 | Requests before the step | The program sees them in the turn in which they came |
| 7 | The client of the tests is a COM client, on a private desktop | .NET's client cannot turn `AutoSetFocus` off, and off is not enough: both took the focus from the person at the machine |

#### Limits

- No case here has a client call `SetFocus`; the native package has one, skipped by default. The way of the request from there on is covered: the layer's own suite for `:focus`, `a-request-is-translated`, and the core's cases.
- No input was found that gives an error inside `rendered-accessibility-act`; the case for it puts another function in its place.
- UI Automation waits before `Invoke` and `Toggle` while the UI thread is busy: 3 seconds for the first calls, half a second for others (checked). The request is in the queue all the same.
- A client that turned up stays `:active`: AccessKit does not say when it has gone.
- `HasKeyboardFocus` was checked with messages sent by the test, not with a window in front.

#### Changed after the seal (UI5)

Sealed expectations and sealed test files that were changed, and who approved it.

| What | Now | Approved by |
|------|-----|-------------|
| The name of a table's row, two cases | the texts of its cells, "Ada, 36"; it was none | the owner, 2026-12-26: "Should a table row be read out as its cells' texts?" "Yes, read the cells" |
| `set-focus` in `a-client-acts` | a case of its own, `a-client-sets-the-focus`, skipped by default | the owner |
| `:sort` in two cases | the input is the string `"n"`; the expectation is as it was | the session coordinator |
| The client | on COM with `AutoSetFocus` off, in place of .NET's; no expectation changed | the session coordinator |
| Where the client runs | on a private desktop, in the two `client-tests` systems; no expectation changed | the session coordinator |

### UI5 as built (`cl-stack-accesskit` 0.24.0.0, `ui-backend-impeller` 0.3.0)

[cl-stack-accesskit PR 1](https://github.com/egao1980/cl-stack-accesskit/pull/1), [ui-backend-impeller PR 11](https://github.com/egao1980/ui-backend-impeller/pull/11). Windows x86-64, SBCL 2.6.11. **The row stays open for one point:** a person's check with a screen reader ([cl-stack#1240](https://github.com/egao1980/cl-stack/issues/1240)).

| | |
|---|---|
| A client reads | names, roles, states, values and places of the widgets; the text of a field by character, word and line, its caret and selection; the focus |
| A client does | press, toggle, choose, open, close, scroll into view, set a text or a number, select text. The program gets the ordinary `:click` and `:change` |
| Switched on | by nobody: the first question of a client makes the tree. Until then no node is made |
| Told of itself | `impeller-accessibility-statistics`: the state, the counts, the last error. The first error of a session is one warning; the program goes on |
| Elsewhere | macOS, Linux and Windows on arm64 have no adapter: the window works, a screen reader sees nothing in it |

**Tests** on the final commits, fresh processes: `cl-stack-accesskit` 62; against its published 0.24.0.0 the window 295 and the core 1914; none failed or skipped. 21 of the window's cases run with a client of UI Automation, on a private desktop. They ran with ui-protocol 0.19.1; the core also with 0.17.1, the least version. No CI leg ran a test.

**Where things are.** In `src/core/`: `accessibility-words` has the tables, `accessibility-nodes` and `-parts` what a node and a part say, `-text` and `-runs` the text, `accessibility` the tree and the updates, `accessibility-requests` what a client asks. In `src/window/`: `accessibility` translates, `bridge` joins the core, the turn and the queue, `adapter` is the one file that calls `cl-stack-accesskit`. That package checks every tree before AccessKit sees it, because AccessKit ends the process for a wrong one.

**What the reviews found**, in short. The native package: a text run without a value, a selection or a line link into another field, a run that changes its field, a window destroyed before its adapter and any exit out of the tree function each ended or hung the process. The core: a popover in a dialog was not in the tree, a menu open over a dialog locked the client out, a table's row had no name. The window: a warning that could not be written ended the program, a request for the root could act on the next window, and a client could not choose a table's row. The last review had a client: 30 runs, several clients at once and scale 2 among them, with no crash and no secret text.

**Cost of accessibility** in the window once a client asked, all of it, ms for each update:

| Window | ms |
|---|---|
| 50 labels, all changed | 0.9 |
| 200 labels, all changed | 2.1 |
| 200 labels, one changed | 0.4 |
| a text area of 2,000 lines beside a changing label | 0.6; the first tree 113 |
| the whole text of that area | 1.6 |

One label sent 60 times: 16.5 ms each, 16.3 without a client, so 60 frames a second hold. With no client a commit costs the same with and without the adapter. These were measured with the window's own question and no client that listens. The native package's part, and what depth costs, is in [its contract](#cl-stack-accesskit-contract).

**What a client is told of secrets.** A secret field: its role, its caption, its flags, and that it can be set; not its text, its length or whether it is empty. Any other secret: eight marks for its name, and no value, state, position or count. So a person who hears the screen is not told whether a secret box is checked or which secret option is chosen, which the screen shows. A drawn label's bounds can tell its length. An alert marked itself tells its buttons; one below a secret container does not, and a client cannot answer it. The reason is that any process can read UI Automation. The lane decided this but for the alert's own buttons; the [three questions](#open-readings-for-the-owner) are open.

**Known limits.**

- A client can end the process in two ways that nothing here can stop: a text with half a surrogate pair, and a range kept on a run whose id comes back in another field. The core gives no id twice, so the second needs another user of the native package.
- More than 200 levels: the client keeps its last tree.
- A client cannot extend a selection of rows, activate a row, type a date or walk through a label by character. After a table is sorted the row nodes stay and the texts move.
- A window that is not in front has no focused element for a client, and a client that has gone is not noticed.
- What AccessKit 0.24.0 does not pass on to UI Automation, though the tree has it: rows as a selection or a grid, an invalid field, a heading's level, what is out of view, the chosen radio button as the group's selection ([ui-backend-impeller#16](https://github.com/egao1980/ui-backend-impeller/issues/16)). A row that can be chosen is therefore a toggle for a client.
- A tree's item is counted among all open rows, "2 of 4" where a person expects "1 of 2" ([#15](https://github.com/egao1980/ui-backend-impeller/issues/15)).
- Many texts whose widths all change make a commit slow, with a client or without ([#12](https://github.com/egao1980/ui-backend-impeller/issues/12)).

**The demo** is [`ui-impeller-a11y`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-impeller-a11y): a client in a second process reads and works a library's front desk, with a video, and a check for a person with Narrator.

**A person's check** was made on 2026-12-27 by the owner, with Narrator on Windows 11, in mouse mode and by keyboard: both worked. Not checked: moving with the Narrator key (Caps Lock or Insert), which the owner's keyboard does not have.

**Not seen by anyone:** NVDA or JAWS; the cost of events with a client that listens; a Windows without Visual C++'s runtime.

#### What UI6 gets ([cl-stack#1241](https://github.com/egao1980/cl-stack/issues/1241))

- **The core needs nothing.** Its tree, updates and requests are data in AccessKit's words, with places in physical pixels, and name no platform.
- **One place says which platform has an adapter:** `src/window/adapter.lisp`. `make-adapter` answers `NIL` elsewhere, and the state is `:unsupported`. A new platform is a branch there with methods on `update-adapter` and `free-adapter`, and its feature in the dependencies of the `.asd`.
- **The bindings for macOS and Unix are declared**, generated from the same header, and neither built nor called. The functions that pass a struct by value are missing, `accesskit_node_set_bounds` among them, so UI6 starts with those ([the binding](#the-binding)).
- **The Lisp layer's adapter is for Windows only** (`:unsupported-platform` elsewhere). Its checks of trees and updates do not depend on the platform.
- **Libraries.** The archive of accesskit-c 0.24.0 has one for linux-amd64, darwin-arm64, darwin-amd64 and windows-arm64; their digests are in the build script. It has none for linux-arm64. Only windows-amd64 is linked and staged.

It must not assume:

- that the tree function is called on the window's thread and requests on another: that is what Windows does. The moments at which "nothing yet" is answered were found there too;
- that the tests with a client carry over: the client and the private desktop are Windows'. What runs anywhere is the core's suite; `access-elsewhere-test`, the window without an adapter, has not been run.

### The look and the core's home (2026-12-25)

The owner on questions 4 and 5: "Impeller - there's a new look in canvas - check that or mimic zed. Keep native free core in impeller for now but check if it can be reused in IUP - then extract it to ui-backend-rendered". What follows is the check; the choices marked *lane* are this contract's. Read for it: canvas-protocol at `93b9a15` (0.9.1), ui-backend-iup at `c2c72fd`, cl-stack-iup at `09c26c5`, and IUP's public headers and documentation at the commit cl-stack-iup pins. Nothing was built or run.

**The look (question 4).** The new look is canvas-protocol 0.9.1's default theme ([canvas-protocol#47](https://github.com/egao1980/canvas-protocol/issues/47), merged as #48 on 2026-12-25; asked for in [ui-backend-webview#12](https://github.com/egao1980/ui-backend-webview/issues/12) as "dense, flat, neutral surfaces, hairline borders, small radii, a restrained accent", in the manner of an editor such as Zed). It is `assets/canvas.css`, and it is the look of every canvas page and every ui-backend-webview window.

| Point | Finding |
|-------|---------|
| Tokens | 24 custom properties of `:root`, each with a light and a dark value where it is a colour: surfaces (`--bg` `--surface` `--raised` `--hover` `--stripe`), text (`--fg` `--muted`), lines (`--line` `--line-strong`), the accent (`--accent` `--accent-fg` `--accent-soft`), status (`--ok` `--warn` `--error` `--info`), overlay (`--shade` `--shadow`), radii (`--radius` 8px, `--radius-s` 6px), the control height (`--control` 28px), the gap (`--gap` 12px), two font stacks (`--font`, `--font-mono`, system fonts only). Chart series colours `--chart-1..8` |
| States | Written as rules: hover, pressed, focus (a 2px accent outline; a field gets an accent border and a 3px soft ring), selected, disabled (opacity 0.45), invalid, read-only, the primary button, the selected tab, sorted column headers |
| Covered | Every class the drawn backend must draw has a rule: text and headings, buttons, text fields, select, checkbox and radio, table, card, fieldset, details, tabs, badge, toolbar, menu bar, menu and items, separator, tree, split panes, dialog and alert, progress, status, key-value list, code |
| What is not a token | The type scale (13px body at 1.5; 12 and 11px; headings 17, 15, 13, 12; weights 400, 500, 600), the paddings of a button, field, cell and card, the 4px and 12px radii, the focus ring's widths, the disabled opacity, the transition time, the checkbox and badge sizes: literals inside rules |
| As data | **Only the chart colours are Lisp data** (`*chart-palette*`, `chart-css`, generated with css-protocol). The rest exists as CSS text alone. Checkbox, radio, range and progress are the browser's own, tinted with `accent-color`: their shapes are not described at all |
| Licence | The stack's own (MIT), no font, icon or image, no external resource |

*Lane's choice: the drawn widgets follow the canvas look. Zed is not studied separately and nothing of Zed's is used.* It is a usable design: it has the tokens for colour, radius, size and gap, the states, and a rule for every class; it is the owner's chosen look for the web already, itself made in Zed's manner; and following it makes a page, a webview window and a drawn window look alike, which a second design drawn from Zed's sources would not. What it lacks is its form, not its content:

- **One source for both.** The theme becomes exported data in canvas-protocol: the tokens of both schemes with typed values, the literals above made tokens, and per component which token each state uses. `canvas.css`'s token blocks are generated from it, as the chart rules already are, and a test holds the committed stylesheet to the data. The drawn core reads the same object. Nothing is copied by hand in either direction ([canvas-protocol#49](https://github.com/egao1980/canvas-protocol/issues/49)). Until that lands, UI3 cannot seal golden draw lists that contain colours or sizes. **Landed 2026-12-25 in canvas-protocol 0.11.0:** `canvas:*default-theme*` holds 54 typed tokens for both schemes, the states and masks, and style facts for thirteen components; `(canvas:component-style theme :button :variant :primary :states '(:hover))` answers which token applies, through a Datalog program; `(canvas:theme-json theme)` is the form for ends that are not Lisp ([canvas.md](canvas.md#canvas-protocol-0110--the-default-theme-as-data-canvas-protocol49)). Still open for UI3: the components without style facts and the shapes a browser draws ([canvas-protocol#52](https://github.com/egao1980/canvas-protocol/issues/52)), and names, delivery, scheme and metrics for a drawn or remote end ([cl-stack#1234](https://github.com/egao1980/cl-stack/issues/1234)).
- **Where the browser draws and we must.** Checkbox, radio, switch, slider, progress, the select's arrow, scroll bars, the caret and the selection have no shape in the stylesheet. The core draws them from the same tokens (the accent, the lines, the small radius, a 15px box); those shapes are the core's and are golden draw lists. *Lane.*
- **Fonts** are the system's, as in the stylesheet: the family lists of `--font` and `--font-mono` are given to the renderer's typography context, which resolves them (Segoe UI and Consolas on Windows). No font is bundled.
- **Light and dark** follow the system appearance, which the host reports (SDL's system theme) as `prefers-color-scheme` does for a page; it is a view fact, so a program may read it.
- **Units.** A CSS pixel is one logical unit of the layout; the host's scale factor turns it into physical pixels.
- **On a host with native controls beside the drawn ones (IUP)** the theme object is the host's: the dialog's background, text colour and font, so a drawn node does not stand out. The token names are the same.

**The core's home (question 5).** `ui-backend-impeller/core` stays in `ui-backend-impeller` through UI3, as the owner says. The check on IUP:

| Point | Finding |
|-------|---------|
| What ui-backend-iup lacks | `drawing-view` and `chart` are not shown (`backend-supports-p` false); the wider vocabulary is shown in native controls since 0.7.0 ([ui-backend-iup#5](https://github.com/egao1980/ui-backend-iup/issues/5)), and drawn widgets are open as [ui-backend-iup#13](https://github.com/egao1980/ui-backend-iup/issues/13); no capture; no HiDPI |
| What IUP 4 has | `iupdraw.h`, in the same directory as the headers cl-stack-iup vendors: drawing on an `IupCanvas` inside its `ACTION` callback. Lines, rectangles, rounded rectangles, arcs, ellipses, polygons, Bézier curves, paths with floating-point coordinates, solid colours with alpha and gradients, layers with opacity, transforms, clips by rectangle, rounded rectangle and path, images, text in a box with wrap, ellipsis and alignment, the size of a string and a font's ascent, descent and line height, the picture read back as an image (`IupDrawGetImage`) and as SVG. One implementation per driver (Direct2D or GDI+ on Windows, Cairo on GTK, Cocoa on macOS, by the `DRAWDRIVER` attribute's documentation) |
| Is it in the library we ship | Its implementation is in IUP's core sources, which cl-stack-iup builds; the `iupgl`, `iupctrl`, `iupweb` and `iupplot` modules are off and are not needed. Bound since cl-stack-iup 4.0.0.4. The build fails on any platform whose library lacks a declared `IupDraw*` function |
| Input on a canvas | Callbacks for buttons, motion, wheel, keys, focus, resize and touch; committed text through `TEXTINPUT_CB`. No composition string and no candidate rectangle found in the canvas's documentation |
| `IupGLCanvas` | Not built and not needed for this. Hosting Impeller itself inside an IUP window would need the `iupgl` module and an OpenGL ES context from it: a different idea, not looked into |

*Reading (lane): the core can be reused in IUP, for the nodes IUP has no control for.* Concretely:

| | |
|---|---|
| **Shared** (the core, unchanged) | A node, its state and its rectangle to a draw list; the theme reader; hit testing inside a drawn node; the pointer and key rules for a drawn widget; the golden draw lists as tests; charts through the draw list |
| **IUP must supply** | The `IupDraw*` bindings and key codes ([cl-stack-iup#7](https://github.com/egao1980/cl-stack-iup/issues/7)). A draw-list renderer on IupDraw; text measurement on `IupDrawGetTextSize` and the font metrics; the canvas callbacks mapped to the core's pointer and key facts; redraw requests; capture through `IupDrawGetImage` ([ui-backend-iup#13](https://github.com/egao1980/ui-backend-iup/issues/13)) |
| **Does not fit** | Text editing in a drawn node: no per-cluster boxes or hit testing inside a string, and no composition events, so IUP's own `text` control stays. Accessibility of what is drawn: a canvas is one opaque element and IUP has no tree to push. Draw operations IupDraw has no call for (blur, shadow, blend modes, image filters): refused through the draw list's condition or drawn in a declared simpler form. Layout of the whole window: IUP lays out its controls itself; a drawn node is one control with the size the core reports. Windows, menus and dialogs drawn in the window: IUP has its own |

So in IUP the core fills gaps one node at a time; it does not replace the backend. `drawing-view` and `chart` need only the draw list and the renderer (after UI2), not the core.

**The extraction** is its own slice, **UIR**, with its own item ([cl-stack#1214](https://github.com/egao1980/cl-stack/issues/1214)), after UI3: a repository `egao1980/ui-backend-rendered` (the owner's name), system `ui-backend-rendered`; `ui-backend-impeller` then depends on it. The repository is created when that slice starts, not before.

**Rules on `ui-backend-impeller/core` from UI3 on, so that UIR is a move and not a rewrite** (*lane*; they are contract tests of UI3):

1. No symbol of `cl-stack-impeller`, `cl-stack-sdl3`, `canvas-backend-impeller` or cffi in it, and none reachable from its dependencies; a test checks the system's dependency closure. The package is named for what it is (`ui-backend-rendered`), so the move renames no symbol. The backend class `impeller-backend` is the native system's, on a class the core exports (this corrects the table of repositories above, which put it in the core).
2. **The renderer is passed in**: the core produces draw lists and calls canvas-protocol's renderer generic on an object the host gives. It never asks what the renderer is.
3. **Text measurement is passed in**: canvas-protocol's measurement protocol on an object the host gives; the fixed measurer in tests. Capabilities are declared by the measurer (whole strings only; or cluster boxes and hit testing): a widget that needs more than the host's measurer has is unsupported on that host, by `backend-supports-p`.
4. **A host protocol**, small and exported, for the rest: request a redraw of a rectangle, set the cursor, clipboard text, the scale factor, the system appearance, the place of the input method's candidate window, the theme object. A host declares what it lacks.
5. Input arrives as facts in the core's own terms (a pointer at a point with buttons and modifiers, a key as canvas-protocol's `key-chord`, committed text, composition state). SDL's and IUP's event codes are translated by the host.
6. Whether the core lays out a whole window (Impeller) or one node (IUP) is the host's choice: every widget draws from a rectangle it is given.
7. Its tests name no backend: they run against the fixed measurer and a recording renderer.

### Open questions for the owner (UI)

1. *Answered 2026-12-25: the prebuilt artifact is accepted* (the owner approved its download for the first slice). **A prebuilt Impeller library** (decision 5): accept Flutter's CI artifact, checked and stripped, as the overlay, against the stack's habit of building natives from source? The alternative is an engine source build per platform.
2. **OpenGL ES on Windows** (decision 7): if the driver's ES profile does not serve, build ANGLE from source into `cl-stack-angle`, or take Vulkan on Windows and give up capture and pixel tests there?
3. *Answered 2026-12-25: from source* (the owner approved the source archive). **Where SDL3's library comes from** (decision 6): a source build as written, or the official Windows binary (`SDL3-3.4.22-win32-x64.zip`, 1,168,379 bytes, SHA-256 `274a51d063f1e66dc4a529af80e52e5f9de382be3f045b84f0560d76b277f417`) for a faster start?
4. *Answered 2026-12-25*: "there's a new look in canvas - check that or mimic zed" (the owner). Checked: the drawn widgets follow canvas-protocol's default theme ([The look and the core's home](#the-look-and-the-cores-home-2026-12-25)). **The look**: one default theme of the backend's, or a design to follow (the system's accent and fonts, a named design system)? Related to open question 22 of this brief. Earlier: the owner on questions 4 and 6 (2026-12-25): "look and text input first". The coordinator's reading: after the vocabulary is drawn (UI3), the look (the theme) and text input come before accessibility; the work starts from one default theme as data, and which design it follows is not decided.
5. *Answered 2026-12-25*: "Keep native free core in impeller for now but check if it can be reused in IUP - then extract it to ui-backend-rendered" (the owner). Checked: it can, for the nodes IUP has no control for; the extraction is slice UIR ([The look and the core's home](#the-look-and-the-cores-home-2026-12-25)). **The core's home** (decision 9): a system of `ui-backend-impeller`, or a repository of its own (first proposed as `ui-backend-drawn`; the owner's name is `ui-backend-rendered`) that takes its renderer as an argument, so the same widgets draw to SVG with no GPU?
6. *Answered 2026-12-25*: "look and text input first" (the owner; the coordinator's reading is under question 4). **Order after UI3**: text input before accessibility as written, or the other way round?

---

## Testing

### U0: headless

`ui-protocol/headless` is a `ui-backend` that applies ops to a Lisp mirror and logs them. It runs on the caller's thread with a virtual clock, so Rove tests run identically on Linux, macOS and Windows with no display.

```lisp
(make-headless-ui program) → run      (ui-step run)         ; drain the queue, view, reconcile, commit
(ui-fire run key-path event &rest payload)                  ; inject a native event
(ui-ops run &key clear) → op log      (ui-snapshot run) → (class key props children) tree
(ui-advance run seconds)              ; virtual clock: due ticks, every, scheduled thunks
```

### Proposed sealed contract (U0)

The system is `ui-protocol/tests` (Rove), run by `ui-protocol`'s test-op.

| File | Covers |
|------|--------|
| `program-test` | init / update / view cycle; one view per batch; `:quit` returns the final model; `batch`, NILs dropped; `task` result and error messages (thread hop checked); `effect` runs after commit; `focus`; the clipboard commands on the headless clipboard; an unknown command → `type-error`; command list shapes are literal (`(:tick 1 :message :tick)`) |
| `tree-test` | every ui constructor yields an instance of its canvas class; plain canvas components accepted; bare strings → `text`; label-like slots refuse nodes; handlers refuse functions and unreadable data; key fallback (key, id, position); `ui-duplicate-key` and `use-positions`; window, menu, dialog, alert, file-chooser and tray validation; `node-props` order per class |
| `reconcile-test` | golden op lists: first mount (bottom-up order), one prop change → one `set`, handler change → `set`, keyed reorder → remove and insert only, class change under the same key → replace, removal → one remove and one destroy, equal view → no ops, handles never reused, determinism over 100 random trees (seeded), echo suppression |
| `events-test` | each handler's payload rule (click, change, submit field plist, toggle, select, sort, page, activate, choose, cancel, resize, focus, drop); stale handles dropped; disabled nodes dropped; closing the last window without `:on-close` quits |
| `subscription-test` | `every` on the virtual clock; subscriptions started and stopped by diff; `app-event` and `shortcut` reach `backend-subscribe`; `tick` timing |
| `thread-test` | `ui-call` from another thread runs on the UI thread; `:wait t` returns values and re-signals errors; `ui-send` from many threads keeps per-thread order; an op off the UI thread → `ui-wrong-thread`; `with-toolkit-float-traps` masks traps (a float division by zero returns infinity inside) |
| `conditions-test` | `ui-update-error` with `retry-message` (after a method redefinition) and `skip-message`; `ui-view-error` and `use-previous-view`; `ui-unsupported-node` with `use-placeholder` and `skip-node` (a headless backend configured to refuse a class); `backend-stop` runs on every exit path; `ui-no-backend` |
| `a11y-test` | `a11y-violations` on a gallery with and without labels; a11y fields appear in props |
| `gallery-test` | every program in `ui-protocol/gallery` mounts, takes its scripted events and ends with the expected snapshot |

**`check-feature.sh`** (team-solve's verdict) runs from the ui-protocol checkout root:

```bash
cl-repo test --system ui-protocol     # test-op → ui-protocol/tests; ui-protocol/headless and /gallery load from the repo
```

The canned `test-system.yml` runs it on the overlay matrix (linux amd64 and arm64, darwin arm64, windows amd64) with SBCL as the gate. CCL and ECL are a smoke run.

### Later slices: backend probes

Each backend repo gets its own sealed tests when its slice starts. They run the same gallery programs.
- **webview (U1):** the gallery through the HTTP transport, checked by browser-protocol against headless Chrome: DOM after each commit, events posted as a browser would, CSP clean, token gate. This needs no webview in CI. A real-window smoke test (`:in-process` and `:helper`) runs on the macOS and Windows runners and under Xvfb on Linux, and is opt-in.
- **IUP (U2):** after each commit the probe reads native state back with `IupGetAttribute` (`VALUE`, `TITLE`, `ACTIVE`, `VISIBLE`, child counts) and compares it with the headless snapshot. Linux runs under Xvfb; macOS and Windows runner GUI sessions are unverified ([§3.6](../research/native-ui.md#36-testability-three-oses-headless)).
- **Terminal (U6):** after each commit the probe reads the backend's own tree back (`ui-tui-snapshot`) and compares it with the headless snapshot, on an in-memory terminal; no console and no display on any OS ([Terminal backend rules](#terminal-backend-rules-u6)).
- **Binding tests** in `cl-stack-iup` and `cl-stack-webview`: the library loads from the overlay at ASDF load, the version matches, no variadic prototype is bound.
- **Manual:** VoiceOver and Accessibility Inspector on macOS, NVDA on Windows, against the gallery, recorded in each backend's README. A person has to do this (open question 1).

---

## API sketch (U0)

```lisp
;; program
(ui-init program) (ui-update program model message) (ui-view program model) (ui-subscriptions program model)
;; commands and subscriptions
:quit (tick seconds &key message) (batch &rest commands) (task function &key message error-message)
(effect function) (focus key-path) (clipboard-write text) (clipboard-read handler)
(query key-path what handler) (notify text &key kind seconds)                 ; 2026-12-12, after U0
(every seconds message) (app-event kind message) (shortcut chord message) (redefined message)
;; run
(run-ui program &key backend on-main-thread) → model     *ui*     *ui-backend*
(ui-send message &optional run)  (ui-call function &key run wait)  (ui-stop &optional run)
(ui-model &optional run)                                  ; a snapshot, read through ui-call
(ui-dispatch run handle event &rest payload)              ; for backends
;; nodes
ui-node node-key node-enabled-p node-visible-p node-a11y (node-props node) (node-children node)
(button label &key on-click …) (text string &key …)
(stack children &key gap direction key enabled visible a11y id) … one per canvas component
(window children &key title width height min-width min-height resizable on-close on-resize on-focus on-drop on-drop-text key)
(menu-bar menus &key key) (menu label items &key key) (menu-item label &key on-click shortcut checked enabled key)
(menu-separator) (dialog children &key title modal on-close key)
(alert text &key title kind buttons on-close key)
(file-chooser &key mode title filters multiple directory on-choose on-cancel key)
(tray &key icon tooltip menu on-click key)
(a11y-violations tree)
;; reconciler
(reconcile mirror tree) → (values ops mirror)
;; agent access (slice UA)
(ui-runs) (find-ui-run name) (ui-run-name run) (ui-run-agent-access run)
(ui-tree &key run root depth) (ui-tree-text tree) (ui-find &key run role name class within)
(ui-act key-path action &key value run) (ui-wait-for spec &key run timeout)
(ui-watch function &key run) (ui-unwatch token) (ui-capture key-path &key run)
(node-role node) (node-name node) (node-actions node)   *ui-event-origin*   *ui-agent*
(agent-access-policy level) (ui-path-string key-path)
(run-ui program &key … name agent-access) (make-ui-run program backend &key name agent-access)
;; views, commits and the outbox (slice UD, 0.4.0)
(ui-run-commit run) (ui-resync run commit) → (values kind ops commit)
(ui-tree …) → (values tree commit) (ui-act …) → (values plist commit) (ui-watch function &key run commit)
(ui-attach-view run &key id class) (ui-view-away run view) (ui-view-back run view) (ui-detach-view run view)
(ui-view-link run view) (ui-views run) (backend-view-link backend run view link)
(view-event message)   *ui-event-view*
(ui-deliver run view events) → results     ; event (:id :commit :handle :event :payload), result (:id :status [:reason])
(ui-event-rules) (ui-run-event-rules run) (ui-offline-rule run class key-path event) (ui-run-offline-rules run)
(ui-run-away-timeout run)
(run-ui program &key … commit-history away-timeout offline-rules event-rules)   ; make-ui-run and make-headless-ui too
;; run keys, collections, choose, restoration (slice UL, 0.6.0)
(run-key name) (run-key-p key) (run-key-name key) (ui-run-key-path name &key run)
(collection rows &key total offset indices on-range gap direction id attrs key enabled visible a11y)
collection-total collection-offset collection-indices (ui-row collection-path index &key run) → (values key-path total)
(ui-dispatch run handle :range offset count) (ui-act path :range :value (offset count))
(choose alternatives &key key) (alternative node &key when name)
choose-alternatives alternative-node alternative-when alternative-name
(ui-set-view-fact run view name value) (ui-view-facts run &optional view) (set-fact name value) (view-fact name message)
(ui-choose-rules) (ui-run-view-rules run) (ui-run-choose-rules run) (ui-choices &key run)
(ui-report-restoration run view entries &key replace) (ui-restoration run view &key secrets) (ui-forget-restoration run view)
(ui-hand-off run from to) (hand-off from to) (backend-view-restoration backend run view record)
(ui-error-collection condition)
(run-ui program &key … restoration view-rules choose-rules)   ; make-ui-run and make-headless-ui too
;; headless: (headless-view-note view key-path state) (headless-view-restoration view); gallery: (gallery-names :all t)
;; headless views: make-headless-view, headless-view-fire / -drop / -return / -resend / -close,
;;   headless-view-id / -class / -link / -commit / -snapshot / -frames / -outbox / -results
;; backend: the GFs above, plus the run engine (make-ui-run, ui-run-start, ui-run-step, ui-run-wait,
;;   ui-run-enqueue-call, ui-run-live-p, ui-run-state, ui-run-ui-thread, check-ui-thread, ui-handle-key)
;; FFI and threads
(with-toolkit-float-traps () &body body) (ui-main-thread-p)
;; conditions: the table above
```

---

## Staged roadmap

Efforts are for one senior developer, from [§4.2](../research/native-ui.md#42-backend-order). Each slice is its own team-solve run, with its contract written when the run starts. Repos are created the day a slice's contract is written (the workspace rule), not with this brief.

| Slice | Delivers | Repos | Needs | Effort |
|-------|----------|-------|-------|--------|
| **U0** | ui-protocol 0.1.0: program GFs, commands, subscriptions, nodes, reconciler, run loop, `ui-call`, conditions, `ui-protocol/headless`, `ui-protocol/gallery`, the sealed tests above | new `egao1980/ui-protocol`; canvas-protocol 0.4.0 (export-only); cl-stack-systems imports: `trivial-main-thread` and its dependencies | canvas-protocol 0.4.0 published | 2–3 weeks |
| **UA** | ui-protocol 0.3.0: [agent access](#agent-access): the agent tree, `ui-act` and `backend-perform`, `ui-wait-for`, `ui-watch`, `ui-runs`, access policy, the four headless suites. Then the lisp-mcp tools and the `lisp-ui://` resource | `egao1980/ui-protocol`; `egao1980/lisp-mcp` (no new repo) | U0; policy-protocol | 1–2 weeks |
| **U1** | ui-backend-webview 0.1.0 ([contract](#u1-contract-ui-backend-webview-010)): tree → canvas HTML; DOM events → htmx POST → `ui-dispatch`; ops → out-of-band swaps over SSE; rpc-backend-htmx on `127.0.0.1:0` with the token gate and strict CSP; `:in-process`, `:helper` and `:browser` modes | new `egao1980/cl-stack-webview` (webview/webview natives for 4 targets, a thin CFFI layer, the helper executable); new `egao1980/ui-backend-webview` | U0; rpc-backend-htmx; WebView2 SDK headers on the Windows builder | 3–4 weeks + overlay CI |
| **U2** | ui-backend-iup 0.1.0: ops → `IupCreate` / `IupSetStrAttribute` / `IupAppend` + `IupMap` / `IupDetach` / `IupDestroy`; one callback per signature dispatching by handle; the probes | new `egao1980/cl-stack-iup` (a CFFI binding generated from the IUP 4.0.0 headers, generated output committed; IUP built from iup-go's C sources with CMake per target: Cocoa, Win32, GTK3; WinUI and GTK4 variants later); new `egao1980/ui-backend-iup` | U0; the manual a11y check | 5–8 weeks |
| **U3** | `cl-repo bundle`: `save-lisp-and-die` plus the overlay natives into a `.app` (`Contents/Frameworks`, `@rpath`, codesign, notarization), a Windows installer and a Linux package; a toplevel that runs `run-ui` on thread 0 | `egao1980/cl-repository` (no new repo) | U1 or U2; an entitlements spike for SBCL under the hardened runtime | 3–5 weeks |
| **U4** | GPU drawing: a canvas-protocol draw-list model (rect, path, text run, image, clip, transform), `canvas-backend-impeller` (charts and draw lists), the `drawing-view` node in a native window or embedded in an IUP or webview window | new `egao1980/cl-stack-sdl3` (zlib), `egao1980/cl-stack-impeller` (BSD-3, pinned per engine SHA), `egao1980/canvas-backend-impeller`; canvas-protocol and ui-protocol minors | U0; a GPU or lavapipe in CI (opt-in) | 4–6 weeks |
| **U5** | ui-backend-rfw: tree → rfw library blobs plus data; a prebuilt Flutter shell with a local widget library ([§6.1](../research/native-ui.md#61-design-canvas--rfw-backend-ui-backend-rfw)) | decided after the separate rfw spike | the spike's result; Flutter and Xcode in CI | 4–6 weeks |

Added 2026-12-12 (no efforts estimated yet):

| Slice | Delivers | Needs |
|-------|----------|-------|
| **U0.x** | ui-protocol minor: `query`, `notify`, the `redefined` subscription, the new `window` slots | U0 |
| **UT** | `ui-protocol/debugger` and the gallery tool windows: an inspection of a run (a second run that reads the first), the snapshot, stops with the run's restarts, the tool window and its panels, `debug-ui`; in ui-protocol itself `:debugger`, `ui-why`, `ui-view-results`, `ui-act-log`. Done: ui-protocol 0.9.0 ([UT contract](#ut-contract), [as built](#ut-as-built-090), [cl-stack#1141](https://github.com/egao1980/cl-stack/issues/1141)). Left: [ui-protocol#45](https://github.com/egao1980/ui-protocol/issues/45), [ui-protocol#46](https://github.com/egao1980/ui-protocol/issues/46), [cl-stack#1149](https://github.com/egao1980/cl-stack/issues/1149) | U0; UA for the agent side; UD, UR, UL, UV for what it shows |
| **UV** | several views per run: a mirror per view class in use, a frame per view per commit, per-view echo suppression, subtree views, the end of a run as a last frame, a transport's seam, access per view. Done: ui-protocol 0.7.0 ([UV contract](#uv-contract), [as built](#uv-as-built-070), [cl-stack#1102](https://github.com/egao1980/cl-stack/issues/1102)) | U1 |
| **UF** | `ui-protocol/forms` | U1; schema-protocol |
| **UD** | ui-protocol 0.4.0 ([UD contract](#ud-contract)): the async, distributed and offline rules in the run engine: views with ids, classes and link states (`:connected`, `:away`, `:detached`), `view-event`, the outbox contract (`ui-deliver`: event ids, base commits, at most once, a result for every event, the event rules as a logic-protocol rule set), offline rules, numbered commits and `ui-resync`, `:away-timeout` and the cancel forms, the headless views that script it; ui-protocol#14. Before UV, which builds on its view list | U0; logic-protocol, logic-backend-datalog |
| **UC** | First part (= command.md K0, [cl-stack#1095](https://github.com/egao1980/cl-stack/issues/1095)): `command-protocol` 0.1.0: declarations, groups, enabling, parse and unparse, pending-argument state. Second part (the ui half of command.md K3): `:command` on `menu-item` and `button`, the command palette, and command actions in the agent tree | First part: schema-protocol, policy-protocol; no ui-protocol. Second part: the first part and U0. Before UT, which uses it |
| **UW** | the wire contract (F15) as a written, versioned spec with a conformance suite any view implementation runs. Done: ui-wire 0.1.0 ([as built](#uw-as-built-ui-wire-010)), wire 1.0 in [`egao1980/ui-wire`](https://github.com/egao1980/ui-wire) ([UW contract](#uw-contract), [cl-stack#1104](https://github.com/egao1980/cl-stack/issues/1104)), with acknowledgements, O11 and O17. View services (F14), O12 and O15 follow in a later minor of the wire ([UW contract decisions](#uw-contract-decisions) 33) | UD, UV |
| **UL** | ui-protocol 0.6.0 ([UL contract](#ul-contract)): re-parenting by run key (`run-key`, F1), a reconciler that is linear in the siblings, restoration records with `ui-hand-off` and `backend-view-restoration` (F5), the windowed `collection` with the `:range` event, `ui-row` and `:outside-window` (F11), `choose` with view facts, view rules and choose rules as logic-protocol rules, and `ui-choices` (F12), the `:catalog` gallery program; ui-protocol#29, ui-protocol#32. **UL.2** ([cl-stack#1132](https://github.com/egao1980/cl-stack/issues/1132)), on UV: the per-view parts (a choice per view, a window per view, an echo per view for rows) | UD, UR; logic-protocol. UL.2: UV |
| **UX** | A2UI bridge (F16); MCP Apps out and in (O27) | UW; ag-ui-protocol, schema-protocol-json; lisp-mcp |

Added 2026-12-24 (decision 24; no efforts estimated yet):

| Slice | Delivers | Needs |
|-------|----------|-------|
| **UN** | the wider vocabulary and node state: O1–O10 and O16. canvas-protocol 0.9.0 for the new components, then ui-protocol 0.8.0. Done: ui-protocol 0.8.0 over canvas-protocol 0.9.0 ([UN contract](#un-contract), [as built](#un-as-built-080), [cl-stack#1130](https://github.com/egao1980/cl-stack/issues/1130)) | U0; canvas-protocol; windowed collections (UL) for `tree`, `listbox` and `combobox`: met, `collection` is in 0.6.0; UV (0.7.0) for the ui half |
| **UA.x** | agent-access vocabulary, the tree-text matcher, axe-rule lints, the secrets path (O23–O26); the resource rename | UA; UN for the new roles |

O11, O12 and O17 join UW, and O18 joins U0.x (they were listed with UD; [UD contract decisions](#ud-contract-decisions) 27 says why they moved). O13, O14 and the new `app-event` kinds join U0.x. O15 and the platform services join UW. O20 and O21 join UC; O19 is command-protocol's.

Added 2026-12-24 (decisions 25 and 26; no efforts estimated yet):

| Slice | Delivers | Needs |
|-------|----------|-------|
| **UR** | ui-protocol 0.5.0 ([UR contract](#ur-contract)): the run's standing fact base (`ui-facts`, `ui-query`), principals and attribution, stale rules (`:last-wins`, `:if-unchanged`, `:rebase`) as logic-protocol rules, `ui-refuse` and speculation, `ui-explain`, `ui-changes-since`, `ui-act :commit :saw` with `ui-stale-change` and its restarts (X1, X2, X5, X8, part of X3). **UR.2** ([ui-protocol#28](https://github.com/egao1980/ui-protocol/issues/28)): atomic groups, `merge-values`, the conflict state (X3, X4) | UD; logic-protocol, policy-protocol, diff-protocol |
| **UP** | presence, the gallery's presence overlays, follow mode, claims with expiry and take-over (X6, X7, X9, X10) | UR; UV |
| **UG** | suggestions: the `:suggest` policy answer, the suggestion overlay with keep and reject, selection of a consistent set through sat-protocol, previews by speculation, checkpoints, expiring approvals (X11–X13); the agent side: versioned reads, intent claims, the MCP tools | UR, UP; UA; sat-protocol |
| **UO** | composition rules: facts and bases per part, rule layers, presence across parts, changing a composition as a commit, the composition check | UR; the answer to open question 16 |
| **UE** | view-side logic in WebAssembly, **only when a browser view needs it**: the compiler from rule data to wasm forms, the module in the attach message, replacement on redefinition, the headless backend running modules on wasm-backend-lisp. Not started until a stated need (latency or offline use of a browser view) names the rules to compile | UL (`choose`), UW; wasm-protocol |
| **UY** | layout constraints (decision 27): the `constrained` container, shorthands, content sizes as view facts, strengths, the core as a report, solving in the headless backend | UN; optimize-protocol OP1. Rules producing constraints need OP4. **Built: `ui-layout` 0.1.0** ([as built](#uy-as-built-010)) |
| **UM** | the checked model (X14): a `defspec` of run, views, outbox, stale rules and claims; Quint invariants; traces replayed against the headless backend | UD; spec-protocol. Written with UD and UR, extended by each later slice. **First part done** (ui-spec 0.1.0: run, views, outbox of UD; [UM contract](#um-contract)), UV and the wire in [0.2.0](#um-views-and-the-wire-ui-spec-020); stale rules with `:rebase` and claims follow UR and UP |

Added 2026-12-24 ([cl-stack#1112](https://github.com/egao1980/cl-stack/issues/1112); no effort estimated yet):

| Slice | Delivers | Needs |
|-------|----------|-------|
| **U6** | ui-backend-tui 0.1.0 ([Terminal backend rules](#terminal-backend-rules-u6)): the node tree drawn in terminal cells through tui-protocol's public interface; keys and mouse → node events through a logic-protocol rule set that is data; dialogs, alerts, a file chooser, menus and a tray in one terminal; agent access with text capture; `run-ui` on any tui-protocol backend, a hosted program for a tui loop, and a driver with no loop; the gallery probes on an in-memory terminal | new `egao1980/ui-backend-tui`. U0, UA, UD (ui-protocol 0.4.0); tui-protocol 0.4.0; logic-protocol; optimize-protocol with the Cassowary backend. No native library |

Added 2026-12-25 ([cl-stack#1200](https://github.com/egao1980/cl-stack/issues/1200); the owner: "Let's do both - widget streaming (A) and Impeller"):

| Slice | Delivers | Needs |
|-------|----------|-------|
| **UFL** | a Flutter view end over ui-wire: `ui_wire` and `ui_flutter` in Dart, a shell for Windows desktop and the web first, Android after, the wire conformance scripts replayed in Dart, golden sessions of the gallery ([UFL contract](#ufl-contract-the-flutter-view-end)). `ui_wire` in Dart is built ([ui-flutter#1](https://github.com/egao1980/ui-flutter/pull/1)); the rest is not | `egao1980/ui-flutter`. UW; `ui-wire/ws` ([ui-wire#3](https://github.com/egao1980/ui-wire/issues/3)); the Flutter SDK. First labelled UF, which is the forms slice's label |

Added 2026-12-25 ([cl-stack#1201](https://github.com/egao1980/cl-stack/issues/1201)). UI1 is built and published ([UI1 as built](#ui1-as-built-cl-stack-sdl3-34220-cl-stack-impeller-1400)); the rest is contract only:

| Slice | Delivers | Needs |
|-------|----------|-------|
| **UI1–UI6** | a self-drawn backend on Impeller ([contract](#self-drawn-backend-on-impeller-ui)): natives and a first frame on Windows (UI1), the draw list and `canvas-backend-impeller` (UI2), the vocabulary as drawn widgets in `ui-backend-impeller` (UI3), text input (UI4), accessibility through AccessKit (UI5), gallery runs and the other platforms (UI6). Takes over U4 | new `egao1980/cl-stack-impeller`, `cl-stack-sdl3`, `canvas-backend-impeller`, `ui-backend-impeller`, `cl-stack-accesskit`; the owner's approval of the downloads; [canvas-protocol#40](https://github.com/egao1980/canvas-protocol/issues/40), [ui-layout#5](https://github.com/egao1980/ui-layout/issues/5) |

The webview backend rules are part of U1. Raw input on `drawing-view` is part of U4.

U1 and U2 are independent once U0 is published. UA needs only U0, and comes before U1 so each backend's probes can drive the gallery through `ui-act`. U4 does not need U1 or U2 for a standalone SDL3 window.

---

## Risks

From [§8](../research/native-ui.md#8-risks), plus what this design adds:

1. **Thread 0 in a live image** (research risk 1). `:helper` mode avoids it for tooling. In-process apps need launcher support, which does not exist yet.
2. **IUP accessibility and look** (risks 2 and 3). This is why the manual check comes before U2 is sealed.
3. **Two ways to render canvas components.** Canvas pages stay hypermedia, while ui windows are message-driven ([§4.1](../research/native-ui.md#41-layers), "one vocabulary, two event models"). A canvas minor that changes markup changes the webview backend's DOM. U1's probes catch it.
4. **Native modal loops** (IUP file dialogs) are the one place where a toolkit runs its own nested loop. The no-re-entry rule must hold, or the reconciler corrupts its mirror.
5. **webview/webview's slow releases** (risk 4). The HTTP transport keeps Saucer, or the `:browser` mode, as fallbacks without a protocol change.
6. **An agent acting in a window a person is using.** Both feed one queue, so the model stays consistent, but the person can be surprised. The default is read-only, `:ask` exists for risky actions, and every agent action is logged. Since decision 25: stale rules, intent claims, the `:suggest` level and checkpoints ([Agents as participants](#agents-as-participants)).
7. **The fact base on every event.** Stale rules, claims and presence run on each event and each presence change. logic-backend-datalog is incremental, but the cost at pointer and typing rates is not measured. UR measures it first; presence changes are coalesced.
8. **Two evaluators of one rule set.** A rule compiled to WebAssembly for the view and evaluated by Datalog in the run must agree. The run is the authority, so a disagreement costs a refused event, not wrong state; UE's tests run both on the same facts.

---

## Open questions

1. **Manual accessibility checks.** Who runs VoiceOver and Accessibility Inspector on macOS, and NVDA on Windows, against the webview and IUP spikes now and against the gallery later? This gates sealing U2.
2. **Clipboard as commands** instead of a node: accept?
3. **Window events as `window` handler slots**, with subscriptions only for app-level events: accept, or move them to subscriptions?
4. **webview `:helper` as the default for live images**, plus the `:browser` mode: accept? The helper is one more native executable in `cl-stack-webview`'s overlays.
5. **`program-protocol`.** Extract the shared program, command and subscription core from tui-protocol and ui-protocol right after U0, or wait until tui-protocol needs subscriptions?
6. **Launchers that serve thread 0** (lisp-mcp's `repl-spawn`, cl-stack-code's session images, the demo harness): file follow-up issues when U0 is sealed, or keep in-process UI out of live images until U3?
7. **`button` and `text`**: keep them in ui-protocol, or add `button` to canvas-protocol (an `hx-post` button) so canvas pages get it too?
8. **`presentation` node** (an object with its type's commands as a context menu, from McCLIM). To be looked into (user, 2026-12-12). The sketch: a node that names an object by id, a per-run object table that keeps the object only while the node is on screen, actions computed from the declared commands whose argument schema the object fits ([clim.md, M3](../research/clim.md)). Open: the id and lifetime rules across images, and whether it belongs to ui-protocol or command-protocol.
9. **IUP drivers:** GTK3 or GTK4 as the Linux default, and Win32 or WinUI 3 on Windows? The research lists both.
10. **Big tables in inspectors:** answered by windowed collections (decision 23, F11), and built: the `collection` node of 0.6.0 ([UL contract](#ul-contract)).
11. **U3 packaging choices:** whether to ship the WebView2 Evergreen bootstrapper, which Windows installer (WiX, Inno or MSIX), and whether to use AppImage or Flatpak. See [§3.5](../research/native-ui.md#35-delivery).
12. **Default agent access:** `:read` for every run, with `:act` opted in? Or `:act` by default in a development image? *(UA contract: `:read`, opted in per run; a development-image default is still open, and question 23's presence rule would replace it.)*
13. **MCP for shipped apps:** a `ui-protocol/mcp` system in this repo, or its own repo, or leave it to lisp-mcp only?
14. **Agent-driven probes:** should U1 and U2 probes drive the gallery through `ui-act` (one script per program, every backend), replacing per-backend event injection? *(UA contract: yes for what an agent can do; `gallery-agent-script` gives each program's script as `ui-act` steps. Platform reports (resize, focus, drop, app events) still need the backend's own injection.)*
15. **Coordinates in the agent tree:** include node bounds (from `backend-capture` backends) for vision models, or keep the tree free of geometry? *(UA contract: no geometry; bounds are view facts, read with `query`.)*
16. **Composition** (decision 22): where do facade, overlay, proxy and aggregate live, for models and for UIs: helper classes in ui-protocol, or a model-composition protocol of its own (shared with tui-protocol, blackboard, session)? And for proxies across images: how runs and models are named and found, and what transport carries their messages.
17. **`query` with several views:** is "the view that caused the message, else the first attached" the right default, or should a program name the view? **Proposed by the [UV contract](#uv-contract) (decisions 23, 24):** both: a program may name the view; else the view that caused the message, when it shows the node; else the display; else the first attached. The order is a rule set a program can change (`ui-request-view`).
18. **Outbox cap:** should a program be able to cap a view's outbox (count or age)? Uncapped by default.
19. *(closed: local state is held by a local model; views need no rule evaluator of their own. Since decision 26 the local model's program may, when needed, be a WebAssembly module a browser view is handed: [View-side logic in WebAssembly](#view-side-logic-in-webassembly).)*
20. **Wire contract (F15):** part of ui-protocol, or a layer of its own between the protocol and the backends? **Answered by the [UW contract](#uw-contract) (decision 1):** a layer of its own, [`egao1980/ui-wire`](https://github.com/egao1980/ui-wire), on what ui-protocol exports. What the wire could not do through the public interface is listed there as additions for ui-protocol.
21. **A2UI bridge (F16):** which direction first: our tree out to A2UI renderers, or agent-made A2UI surfaces in as UI parts?
22. **Left open by the open-source library check** (O1–O27 themselves are decision 24):
    - **Order:** which UN nodes come before U1: all, or the ones the gallery tool windows need (`tree`, `scroll`, `split`, `progress`, `image`)?
    - **Docking:** a `dock` node later, or left to `split`, `tabs` and re-parenting?
    - **Theming:** may a run hand a view a design-token set (DTCG 2025.10), with semantic tone and size on nodes, or is the look entirely the backend's?
    - **Several locales in one run:** is the locale part of the view class, or do strings travel as message references resolved on the view's side through i18n-protocol?
    - **MCP Apps out:** before or after the A2UI bridge?
    - **Record and replay:** a message recorder and a time-travel tool window in the gallery (slice UT)?
23. **Left open in [Concurrent modification](#concurrent-modification)** (X1–X14 are decision 25; the direction is decision 26):
    - **Text edited by two people at once.** `merge-values` on strings merges edits to different parts of a text. For edits to the same part: leave it a conflict; or have a text input report edits (insert and delete at a position) that the run transforms in arrival order; or wrap a co-editing editor as a canvas component (decision 13)?
    - **Suggest or act for agents:** is "act where no person is present in the part, suggest where one is" the right default rule set? It would replace the fixed default of question 12.
    - **Groups across parts:** a group of events that touches parts with different owners: applied atomically (each owner speculates, then all commit), or not supported at first?
    - **Presence:** off by default and enabled per run; may a person hide theirs?
    - **Claims:** claimed on focus for some nodes (a form, a long text), or only by a command?
    - **The same person on several devices:** told "active elsewhere"? May one view detach the others?
    - **The rule compiler to WebAssembly** (only when needed, so only once a browser view shows the need): its own system (rule data to wasm forms, usable by canvas pages too), and how large a subset first: `choose` and enabling rules only?
24. **Left open in [Layout constraints](#layout-constraints)** (decision 27):
    - **The reading:** is the `constrained` container, with constraints as data and content sizes as view facts, what was meant? Or should `stack` and `grid` themselves be defined by constraints?
    - **Where a remote view's layout is solved:** in the run with a round trip per resize, or next to the view?
    - **Pixels:** round the solver's rationals in the backend, or ask for integer variables?
    - **Which native constraint layouts to use** where a toolkit has one, or always our solver for the same result everywhere?
