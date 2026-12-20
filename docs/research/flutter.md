# Flutter: design lessons for `ui-protocol`

**Target:** the draft briefs [ui.md](../capabilities/ui.md) (cl-stack#524) and [command.md](../capabilities/command.md) (cl-stack#801).
**Question (user):** "research Flutter integration", then: "this is for ui protocol design".
**Date:** 2026-12-12
**Method:** three research passes over primary pages (docs.flutter.dev, api.flutter.dev, flutter.dev/blog, pub.dev, the flet-dev/flet and google/A2UI repositories), each claim with its URL in the pass reports:
- Flutter's own architecture (framework docs and API pages);
- server-driven UI on Flutter: Flet, A2UI, rfw, Stac, Duit, json_dynamic_widget;
- Flutter's state on 2026-12-12 (3.50.3, Dart 3.14.3).

I checked three facts against the sources myself: Flet's message actions and patch operations, and the A2UI version list. The rest is as the passes reported it; items they could not confirm are marked **(unverified)**. Nothing was built or run.

Follows [native-ui.md §6](native-ui.md#6-flutter-alive-and-how-it-could-integrate) (integration routes, the rfw spike), [clog.md](clog.md) and [clim.md](clim.md). Proposals are numbered **F1–F16**. None is in the briefs yet.

---

## 1. How Flutter is designed

### Three trees

| Tree | Holds | Our counterpart |
|------|-------|-----------------|
| **Widget** | immutable description, rebuilt freely | the value `ui-view` returns |
| **Element** | identity, lifecycle, local `State`; "persistent from frame to frame" | the mirror, plus view-local state |
| **RenderObject** | layout and paint | the backend's native objects |

- **Matching rule:** `Widget.canUpdate` = same `runtimeType` and same `key`. Unkeyed children match by type and position.
- **No tree diff.** Flutter's own words: "does not employ a tree-diffing algorithm". Each child list is reconciled alone, in O(N): match the common start and end, hash the old middle by key, look up the new middle.
- **Cut-off by identity:** a subtree whose widget is the *identical* object as last frame is not visited.
- **Keys:** `ValueKey` (equal values), `ObjectKey` (identical object), `UniqueKey`, and `GlobalKey`: unique in the app, and moving a widget that has one **re-parents its element with the whole subtree and its state**.
- **`PageStorageKey`:** keeps a widget's local state (a scroll position) after the widget is destroyed, to give it back when it returns.

### State

- Local state lives in `State` objects on elements. Shared state goes down through `InheritedWidget`: a dependent registers, and only dependents rebuild. `InheritedModel` narrows it to an *aspect* (rebuild only if the part you read changed).
- **State restoration:** `RestorationMixin` with `restorationId`s and `RestorableProperty` values, in a tree of buckets. Saved "at the end of a frame in which the data … has changed". Kept small on purpose: identifiers, not content. It can be applied to a running app.

### Layout and lists

- "Constraints go down. Sizes go up. Parent sets position." One pass.
- **Slivers:** list children are *built on demand* during layout, only those near the viewport. The delegate has a child count, a way to find a child's new index by key, keep-alive for children that must survive scrolling away, and **semantic indexes** so assistive technology knows "item 5,000 of 100,000" for children that do not exist.

### Actions, intents, shortcuts

Flutter's command system, in three parts:

- **`Intent`:** data that says *what* is wanted, with per-invocation parameters.
- **`Action`:** *how*, in some context. It has `isEnabled(intent)` and `invoke`. `Actions` widgets hold a map from intent type to action; lookup goes **up the tree from the focused context**.
- **`Shortcuts`:** key activator → intent, also resolved from the focus upward.

The stated reason for the split: key maps sit high in the tree and actions low, so one key combination becomes "whichever action fulfills that intended operation for the focused context".

- `Action.overridable`: a leaf ships a default that an ancestor can replace, and the replacement can call the default.
- `ActionDispatcher`: the single point every invocation passes, meant for logging and undo.
- A button disables itself when no enabled action is found for its intent.
- A set of standard text-editing intents (select all, copy, paste, undo, redo, …) with per-platform shortcut maps.
- A wart: a menu item's `shortcut` is display-only ("shortcuts are not automatically handled"); it must be registered a second time. Only the native macOS menu bar handles it itself.
- What Flutter lacks: a registry of commands with names and argument schemas. Intents are Dart types.

### Semantics

- A separate **semantics tree**, derived from the render tree after layout, sent to the platform as updates; the platform sends actions back by node id.
- Properties: label, value, hint, tooltip, a stable `identifier`, role, heading level, validation result, input type, live region, required, min and max, "controls these nodes".
- A fixed **action vocabulary** (26 values): tap, long press, the scrolls, increase, decrease, set text, set selection, copy, cut, paste, focus, dismiss, expand, collapse, show on screen, plus `customAction` with a label.
- A **role** enumeration (34 values: tab, dialog, table, cell, menu, menu item, list, form, alert, status, the landmark roles, …), added in 2025 because flags alone were not enough.
- `MergeSemantics` (a row of small widgets is one node to a screen reader) and `ExcludeSemantics`.
- On the web it is **opt-in**: nothing is built until someone asks.
- **In release builds every inspection tool is off** (inspector, VM service, driver, the MCP runtime tools). Only the platform accessibility tree remains, or a channel the app provides.

### Focus

- A focus tree that "sparsely mirrors" the widget tree. Scopes remember their last focused child. Traversal has groups and ordering policies.
- Key events start at the focused node and bubble up until handled; unhandled ones go back to the platform.

### Navigation and overlays

- `Router`: the page stack is a function of state; route information is parsed from and reported to the platform (URL bar, back button, deep links).
- `OverlayPortal`: something drawn on top (menu, tooltip, dialog) is declared *where it logically belongs* in the tree and keeps that context.

### Views, windows, platform

- One engine, **one widget tree, several views**: `View` widgets in a `ViewCollection`. On the web, `addView({hostElement, initialData, viewConstraints})` attaches another view to the running app.
- Desktop multi-window is still experimental (main channel, a flag), with typed windows: regular, dialog, tooltip, popup, satellite. "All windows share one widget tree."
- **Platform channels:** request and response (`MethodChannel`), streams (`EventChannel`), and generated typed bindings (Pigeon) because the raw channel is "not type safe".

### Adaptive design

- Official wording: "responsive design is about fitting the UI into the space and adaptive design is about the UI being usable in the space."
- Guidance: branch on the *window size*, never on the device type; standard width classes (a 600-pixel breakpoint for compact).

### Developer loop

- Hot reload keeps state and re-runs `build`.
- **Widget previews:** an annotation renders a widget with sample data under several sizes, themes and text scales, without running the app.

---

## 2. How others ship a tree to a thin Flutter client

| | Structure updates | Values | Events back | Reconnect | Notes |
|---|---|---|---|---|---|
| **Flet** 1.1.4 (Apache-2.0) | server diffs; `patchControl {id, patch}` with ops replace, add, remove, **move**; lists matched by key | in the patch | `controlEvent {target, name, data}`; `invokeControlMethod` with a call id | re-register with a session id, get a patch; no commit numbers, no outbox | MessagePack `[action, payload]`; a second frame type for bulk data; controls extended by "type name → widget builder" packages. The wire format is undocumented and broke between 0.85 and 0.86 |
| **A2UI** v1.0 (Apache-2.0; Google) | `updateComponents`: flat list, upsert by id | a separate **data model**, `updateDataModel {path, value}`, bound by JSON Pointer | `action {name, sourceComponentId, context}`; input values **stay local until an action fires** | not in the spec | a spec with renderers for Flutter, Lit, Angular, React, SwiftUI; 18 components (no table, no menu); custom catalogs are JSON Schema documents; functions callable in both directions; carried by AG-UI among others |
| **rfw** 2.0.0 (BSD-3) | replace a whole library | separate data blobs | named events with arguments | none (no transport) | no text field, checkbox or table; "cannot represent executable closures" |
| Stac, Duit, json_dynamic_widget | fetch whole screens; frozen; discontinued | | | | not useful here |

Three independent designs agree on four points: ids on nodes, patches not screens, events as data, and **typed calls in both directions** between program and view. Two of them separate values from structure.

Store policy, for the record: Apple's guideline 2.5.2 forbids downloaded code that changes functionality. Declarative data rendered by bundled widgets is the lower-risk shape; downloaded scripts are the higher-risk one. Our thin view with data handlers is on the safe side; a local worker has to ship inside the app.

---

## 3. Applicability

### Already the same

- Description, identity and native object as three layers; matching by class and key; unkeyed children by position.
- Per-list reconciliation instead of a general tree diff.
- One program, one tree, several views.
- Hot reload that keeps state (our `redefined` message).
- Agent access in the protocol and not in debug tooling: Flutter shows why, since its tools vanish in release builds.

### Not taking

- The layout engine, the gesture arena, painting, animation machinery: backends own those.
- `State` objects per widget and closures as callbacks.
- Intents as language types: ours are declared commands with schemas.
- A second registration for menu shortcuts.

---

## 4. Ideas

### Reconciler

- **F1. Re-parenting by a run-unique key.** Today a node that moves to another parent is destroyed and created again, losing scroll, focus and typed text. Flutter's `GlobalKey` and Flet's `move` op keep the subtree. A key marked unique in the run lets the reconciler emit `remove` then `insert` under the new parent, with no `destroy`. Needed for docking panels and for moving a panel between windows.
- **F2. Skip identical subtrees.** If a child is the same object (`eq`) as in the previous tree, the reconciler does not walk it. This is the cheap first step of memoized subtrees (clim.md M9, deferred "when needed"): it costs one comparison and needs no new API.
- **F3. State the list algorithm.** Write Flutter's rule into the brief: per child list, O(N), common start and end first, then by key. It fixes the op order for moves and gives a complexity promise.

### View-local state

- **F4. A resync is not a reset.** Scroll position, focus, selection, expansion and window geometry are view-local (decision in "Several views"). With reconnects, full-tree resyncs and image restarts they would be lost every time. Rule: the view keeps them by key path and reapplies them after a full tree. Flutter's `PageStorageKey` is this for scroll alone.
- **F5. Restoration data, and hand-off between devices.** A small per-view record (key path → local state), which the view reports when it changes and the run stores by view. A reloaded view gets it back. A *different* view may be given it: continue on the phone where the desktop was. Flutter's restoration rules apply: identifiers only, kept small, usable on a running UI.

### Commands (for command.md)

- **F6. Scope.** Flutter resolves an intent from the focused context upward. With composed UIs (decision 22) the same question arises: "copy" or "delete" means something else in each part. Add to command-protocol: an invocation is resolved against a **scope** (the focused key path); the groups in force and the availability rule see it. An aggregate routes by scope; an overlay or facade may **override** a command of the part under it and still call the original (`Action.overridable`).
- **F7. Standard commands.** One built-in group every UI has: activate, dismiss, copy, cut, paste, select all, undo, redo, next and previous focus, scroll. Backends map native text editing, the platform Edit menu and assistive actions onto them. Without it each program names "copy" itself and nothing lines up.
- **Confirmed by Flutter's wart:** declare the shortcut once on the command; the backend binds it and shows it.

### Agent tree and accessibility (slice UA)

- **F8. Borrow the vocabularies.** Roles and actions in the agent tree follow existing lists (ARIA roles; Flutter's 34 roles and 26 actions are a close match) instead of new names. Standard actions are the F7 commands; anything else is a declared command.
- **F9. Merge and exclude.** `:a11y :merge` makes a subtree one node for agents and screen readers (a table row of small parts). `:hidden` exists already.
- **F10. Derive it lazily.** The agent tree is computed only while someone reads or watches it, as Flutter does on the web.

### Large collections (answers open question 10)

- **F11. Windowed collections.** A list or table node declares its total count; the run sends only a window of children. The view asks for ranges as it scrolls (a message, so it is asynchronous and can go unanswered); items are keyed so they survive re-windowing; an item can be marked keep-alive. The agent tree reports the total and each item's index, so "row 5,000 of 100,000" is known without materializing it. While away, the view shows what it has and placeholders for the rest.

### Views and devices

- **F12. Responsive choices made in the view.** Views of one logical class share one tree but differ in size. A node that holds alternatives by **width class** (compact, medium, expanded) lets each view pick locally: no round trip, works while away, and one tree still serves them all. Logical view classes (decision 19) stay the *adaptive* axis; this is the *responsive* one. Flutter's rule applies: branch on space, not on device type.
- **F13. Location per view.** A serializable location (a path) that a view can report (back button, deep link, URL bar) and the run can set. Per-view navigation then needs no special mechanism: the view attaches to a **facade** of the model that holds its location (decision 22).
- **F14. View services: typed calls to the view.** `query`, the clipboard commands, `notify` and the native file dialog are all the same thing: the program asks a view to do something only the view's device can do, and gets an answer later or never. Flet (`invokeControlMethod`), A2UI (`callRendererFunction`) and Flutter itself (Pigeon over channels) converged on typed, named calls. One mechanism: a view lists the services it offers when it attaches (clipboard, notification, file dialog, later camera or share sheet); the program calls one by name with schema-typed arguments; the reply is a message; detach cancels it. With several devices this matters more: "take the photo on the phone view". The declarations can be command-protocol declarations pointing the other way.

### Wire

- **F15. One view wire contract, versioned.** With remote views the wire is part of the design, not a detail of one backend. A neutral contract that a web page, a Flutter shell, a native helper or an agent can implement:
  - attach with versions and the node classes the view knows (its catalog), so the run can refuse or adapt (`ui-unsupported-node`);
  - commits (numbered ops), events (id, commit, node, name, payload), requests and replies, link states, resync;
  - a side channel for bulk data.

  Flet is the warning: an undocumented format that broke between two minor releases. Whether this contract belongs in ui-protocol or in a layer of its own is an open question.
- **F16. A2UI bridge.** A2UI is the nearest thing to a standard for this.
  - *Out:* render a ui-protocol tree as A2UI messages, and every A2UI renderer (Flutter, Lit, Angular, React, SwiftUI) becomes a view, within its small catalog. Our node-class registry (clog.md C16) exports as an A2UI custom catalog through schema-protocol-json.
  - *In:* an agent-generated A2UI surface is a UI part like any other: a proxy in an aggregate (decision 22). The stack already has ag-ui-protocol to carry it.
  - Gaps to cover ourselves: no delete message, no resync, no table or menu.
- **Outbox coalescing** (small, for "Offline and reconnect"): queued value changes collapse to the last value per node and property, as A2UI keeps input values local until an action fires. Commands do not collapse.

### Tooling

- **Previews.** `(define-preview name view-form &key model view-class width-class)` renders a view function with a sample model through the headless backend and the SVG export (clim.md M12). A gallery of previews is documentation and a regression check at once.

---

## 5. Flutter as a view (integration, short)

Unchanged from native-ui.md: no custom embedder, no McCLIM-style port; a **generic shell** is the only route, and it stays parked (U5). What the current state adds:

- The shell would be one more implementer of the wire contract (F15): a widget registry keyed by node class, the outbox, the service list. Flet proves the shape works at scale; its client is not reusable (unstable wire).
- The cheapest first step is the A2UI bridge (F16), since `a2ui_flutter` exists and takes messages from any server.
- Costs that remain: desktop multi-window still experimental; Linux accessibility weak (Ubuntu's own docs say the engine "has compatibility issues with AT-SPI"); web accessibility opt-in; no default service worker any more, so an offline web shell writes its own; minimal app sizes are not published.
- Lisp inside a Flutter app (a local worker on the phone): no precedent found. Build hooks do dynamic libraries only; iOS needs static linking by the older route, and all Lisp code prelinked. Feasibility there is inference, not tested.

---

## 6. Open questions

1. F1 (re-parenting) and F2 (skip identical subtrees): take both into the reconciler rules?
2. F4 and F5: view-local state survives resync; restoration data stored per view; hand-off between devices: wanted?
3. F6 and F7: scope and a standard command group in command-protocol?
4. F11: is the windowed collection the answer to open question 10?
5. F12: responsive alternatives chosen in the view, by width class?
6. F14: one "view services" mechanism replacing the separate `query`, clipboard, `notify` and file-dialog pieces?
7. F15: a versioned wire contract: part of ui-protocol, or its own layer?
8. F16: an A2UI bridge: out, in, both, or neither? And is it the first Flutter step?
