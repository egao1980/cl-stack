# What open-source UI libraries offer: a capability check for `ui-protocol`

**Target:** the briefs [ui.md](../capabilities/ui.md) and [command.md](../capabilities/command.md).
**Question (user):** "work on UI capabilities design", then: "check what is offered by oss libraries".
**Issue:** [cl-stack#1051](https://github.com/egao1980/cl-stack/issues/1051)
**Date:** 2026-12-24
**Method:** four research passes over primary pages (project docs, release pages, the npm, PyPI, Hex and crates.io registries), each given the brief's current contents and asked for what the libraries have that the brief lacks:
- server-driven and live frameworks;
- declarative native and cross-platform toolkits;
- web component, headless-behaviour and accessibility libraries, design tokens, UI testing tools;
- application shells and agent-facing UI protocols.

I checked three facts against the sources myself: AccessKit's action list (22 variants), LiveView's in-flight event rule, and that the MCP Apps repository carries a dated specification. The rest is as the passes reported it. Items they could not confirm on a primary source are marked **(unverified)**. Nothing was built or run.

Follows [native-ui.md](native-ui.md) (binding candidates, licences, payloads), [clog.md](clog.md), [clim.md](clim.md) and [flutter.md](flutter.md). Those asked "what can we build on" and "how is it designed". This note asks "what do users of these libraries get that ours would not". Proposals are numbered **O1–O27**.

**Accepted (user, 2026-12-24):** all of O1–O27. They are ui.md decision 24 and the "Accepted from the open-source library check" section of command.md. The text below is the note as written before that answer.

---

## 1. What was read

Versions are the latest release each registry or release page showed on 2026-12-24.

| Group | Libraries |
|-------|-----------|
| **Server-driven, live** | Phoenix LiveView 1.2.18 · Turbo 8.0.23 and Stimulus 3.2.2 · Livewire 4.4.13 · Blazor Server (.NET 11.0.1) · Vaadin Flow 25.4.1 · NiceGUI 4.2.0 · Reflex 0.12.1 · Streamlit 1.69.0 · Shiny for Python 1.11.0 · ipywidgets 8.1.9 and anywidget 0.11.0 · Datastar 1.0.5 · htmx 4.0.2 · Unpoly 3.15.0 |
| **Native and cross-platform toolkits** | React Native 0.89.1 (Windows 0.85.0, macOS 0.81.13) · Avalonia 12.2.2 · .NET MAUI 11.0.20 · Uno 7.0.65 · Compose Multiplatform 1.13.0 · Qt Quick 6.12 (feature reference) · Iced 0.14.0 · egui 0.38.1 · Dioxus 0.7.12 · Xilem and Masonry 0.5.0 · GPUI 0.3.0 (Zed's framework, now in its own repository) and gpui-component · Makepad · Tauri 2 plugins · Wails 3.2.0 · Electron 45.8.2 · Textual 8.2.8 · Slint 1.19.1 (features only) · Gio 0.10.3 · Fyne 2.8.5 · Lazarus LCL 4.8 · AccessKit 0.25.2 |
| **Components, behaviour, accessibility, testing** | WAI-ARIA Authoring Practices (30 patterns) · the Open UI work that reached HTML (popover, `dialog closedby`, invoker commands, anchor positioning) · Radix 1.9.1 · React Aria Components 1.23.0 · Ark UI 5.40.3 and Zag 1.49.5 · Base UI 1.10.0 · Headless UI 2.2.10 · TanStack Table 9.3.7, Virtual 3.22.2, Form 1.33.6 · AG Grid Community 37.0.0 · cmdk 1.1.1 · dnd-kit and Pragmatic drag and drop 4.0.2 · Floating UI 1.8.1 · Design Tokens (DTCG) 2025.10 · Testing Library 10.4.2 · Playwright 1.66.1 · axe-core 4.14.1 |
| **App shells** | VS Code 1.151.1 extension API · Eclipse Theia 1.78.1 · JupyterLab 4.7.0 and Lumino · Zed 1.33.0 · Emacs 31.1 with Embark and Transient · Neovim 0.13.0 remote UI · Lem 2.3.0 · Raycast API 2.18.1 |
| **Agent-facing UI** | MCP Apps (specification 2026-01-26, SDK 2.2.0) · MCP elicitation (core specification 2026-07-28) · MCP-UI 7.1.1 · OpenAI Apps SDK · AG-UI 1.0.7 · json-render 0.24.0 · Adaptive Cards · Playwright MCP 0.0.88 · browser-use 1.0.12 · the Anthropic and OpenAI computer-use tools |

Licences matter only where we would depend on something; this note proposes no dependency. Tokamak (SwiftUI in Swift) is archived and was dropped.

---

## 2. Where the design already matches

The passes were told what the brief has, and still reported these as things the field offers. They confirm choices already made.

| The field offers | The brief has |
|------------------|---------------|
| Small diffs: LiveView's per-item comprehension diffs, ipywidgets sending only changed state, Datastar's two patch events | Five ops from a keyed reconciler; numbered commits; one frame per commit |
| Reconnect with replay (NiceGUI replays up to 1,000 messages) | Resync by commit number, the outbox with event ids, at most once |
| Several front ends of one model kept consistent (ipywidgets `echo_update`) | Several views per run, echo suppression per view |
| Virtualised lists with a provider that gets a start index and a count (Blazor `Virtualize`), server-light streams (LiveView) | Windowed collections (F11) |
| Binary values on a side channel (ipywidgets `buffer_paths`) | The wire contract's side channel for bulk data (F15) |
| Lazy, polled or separately refreshed regions (Livewire islands, Streamlit fragments) | UI composition (aggregate), the `eq` subtree skip (F2), `every` |
| Presence and cross-user shared state (Vaadin shared signals, LiveView Presence) | One model per run; `view-event` attach and detach |
| Capability negotiation per client (Neovim's `ext_*` flags, intersected across attached UIs) | A view's catalog and services at attach; `ui-unsupported-node` per view |
| A widget shown by an external client in its own way (Neovim `ext_popupmenu`, `ext_cmdline`) | Logical view classes (decision 19) |
| One action bound to a shortcut, a menu item and a button (GPUI `actions!`, Textual bindings, VS Code commands) | Declared commands (decision 17) |
| Headless tests with no browser (LiveViewTest, Avalonia.Headless, iced_test, Textual Pilot) | `ui-protocol/headless` |
| Semantic queries by role and name (Testing Library, Playwright, egui_kittest) | `ui-find` by role and name on the agent tree |
| Stable node ids in the accessibility tree (AccessKit `NodeId`); Playwright MCP's refs go stale when the page changes | Key paths, which stay valid across commits |
| Code editors and terminals as embeddable parts (Monaco, CodeMirror, xterm.js) | Canvas components over the HTTP stack (decision 13) |
| Per-tool approval flows (AG-UI interrupt and resume, MCP elicitation) | `ui-action-needs-approval`; pending input as model state |
| Hot reload that keeps state (Dioxus, anywidget) | The `redefined` subscription |

---

## 3. Gaps and proposals

Each proposal says where it would land. Two tests from the earlier reviews are applied to every one: does a local model or a composition already cover it, and is it a backend mechanic that does not belong in the protocol brief.

### 3.1 Vocabulary

The node list is the largest gap. It was sized for the first tool windows; every toolkit read has the nodes below, and the ARIA patterns name most of them.

- **O1. A second tier of leaf nodes.** In the order of how many of the toolkits have them:
  - `slider`, `progress` (a value, or indeterminate), `switch`, `radio-group`: ten of the toolkits.
  - `image` and `icon` (an asset name, as `tray` already uses): all of them.
  - `link`, `heading` (with a level), `list` with items, `separator`: plain document structure; ARIA has a role for each.
  - `toolbar` and `status-bar` (Textual's footer of active key hints is a status bar fed by the command declarations).
  - They are canvas-protocol components first, since the vocabulary is shared, with ui subclasses as for the existing ones. IUP has a native control for each (`IupVal`, `IupProgressBar`, `IupToggle`, `IupRadio`, `IupLabel`, `IupLink`) **(unverified against IUP 4)**.
- **O2. Containers the layout rule left out.** "Layout is the canvas containers" still holds, but two containers are missing from every tool window:
  - `scroll`: a scroll container. Eight toolkits make it a node. It gives the `query :scroll` command and scroll restoration something to point at.
  - `split`: resizable panes. Seven toolkits. The divider position is view-local state (F5).
  - Docking (gpui-component, Lumino's dock panel, iced `pane_grid`) builds on `split`, tabs and re-parenting by run key (F1). It is not proposed as a node yet (open question 3).
- **O3. Collections that are not tables.**
  - `tree`: lazy children, expanded state, levels. VS Code's `TreeDataProvider` and Textual's `Tree` both ask for children only when a node is opened. Children are a windowed collection per parent (F11).
  - `listbox` and a searchable `combobox`: `select-input` cannot filter or load options. The option list is a windowed collection; the typed text is a value like any other.
  - Inspectors need the tree before anything else here.
- **O4. Things anchored to a node.**
  - `:tooltip` as a common slot holding a string. A tooltip is a description, never interactive (the ARIA rule); it is not a node.
  - `:context-menu` as a common slot holding a `menu`. Seven toolkits; AccessKit has the action `ShowContextMenu`.
  - `popover`: a non-modal child shown next to its parent while it is in the tree, like `dialog`.
  - Where it is placed, and what happens at the screen edge, is the backend's (Floating UI and CSS anchor positioning are that mechanic).
  - `menu-item` gains a radio kind beside `checked`.
- **O5. Overlay dismissal as a prop.** `dialog` and `popover` get `:dismiss`, one of `:any` (Escape or a press outside), `:request` (Escape only) or `:none`. HTML standardised exactly these three as `closedby`. Focus trapping and focus return are the backend's job and are not props.
- **O6. Pickers by schema, not by node.** Time, date range, colour, rating, tags and one-time codes exist in many libraries. Decision 18 already says what to do: the input node is chosen from the argument's schema-protocol schema (a `format` or a refinement), and a backend without a native picker falls back to text with validation. `date-input` stays as the one built-in. No new nodes.

### 3.2 Node state

Component libraries standardise states the common slots cannot express today.

- **O7. Field states.** Inputs gain `:required`, `:read-only` (three different things with `:enabled`), `:invalid` with an `:error` string, and `:description`. `checkbox` gains a third, mixed value. `ui-protocol/forms` already keeps an error per slot; this is where it shows. Screen readers and agents get the error through the tree.
- **O8. Selection as a prop.** `table`, `tree`, `listbox` and `tabs` share one model, as in React Aria:
  - `:selection-mode` is `:none`, `:single` or `:multiple`;
  - `:selected` is a list of keys, echo-suppressed like an input value;
  - `:on-select` reports the new list; `:on-activate` (Enter, double click) stays a separate event;
  - focus is view-local and is not selection.
  - Range and select-all are the view's work; the program sees only the resulting list.
- **O9. Busy.** `:busy` as a common slot: the node is waiting for the program. A view shows it as it likes (a spinner in a button, a skeleton for a region). It answers "loading states" in every live framework, and ARIA has `aria-busy`.
- **O10. View-owned props.** LiveView's client-side commands (show, hide, set a class, with no round trip) exist because a round trip per disclosure is too slow over a network. Here most of that is native widget state plus echo suppression, and real client logic is a local worker (decision 21). One piece is missing: a way to say "the program sets this once and the view owns it afterwards". Proposal: an initial-value form of a prop (`:initial-open`, `:initial-value`); the view keeps the state in its restoration record (F5), and no event is sent unless a handler is given. React calls these uncontrolled components.

### 3.3 Events and latency

- **O11. Hold ops behind unacknowledged input.** Echo suppression compares values, which is enough when the view and the run are one process. With a link in between, LiveView's rule is needed:
  - the view is the source of truth for an input's value while it has events for that node in flight;
  - each commit says which of the view's event ids it has seen;
  - a `set` on that prop is applied in the view's mirror at once but shown only when the last in-flight event for the node is acknowledged;
  - IME composition counts as in flight.
  - Without it, a commit computed before the user's latest keystroke arrives rolls the field back. This goes into the wire contract (F15) and the headless scripts.
- **O12. Rate rules per handler.** Beside the offline rule (`:queue`, `:drop`, `:block`) a handler may declare when its event is sent: `(:debounce seconds)`, `(:throttle seconds)` or `:on-blur`. LiveView and Livewire both have exactly these. The view applies them; they are data, so the tree still compares with `equal`. `drawing-view`'s `pointer-rate` becomes one case of this.
- **O13. Latest wins, and cancel, for tasks.** `task` gains `:id`. A later task with the same id supersedes the earlier one (its result is dropped), and `(cancel-task id)` is a command. LiveView's `start_async` and Shiny's `ExtendedTask` both have this. A cancellable progress display then needs nothing new: a `progress` node (O1) and a button that sends the cancel.
- **O14. Notifications with actions.** `notify` and `alert` cover severity. Missing, and present in VS Code, Electron and every toast library: action buttons on a `notify` (label and handler, as `alert` has), and replacing a notification in place by key (a "loading" toast that becomes the result). OS notification actions follow where the backend has them.
- **O15. File transfer from the view's device.** `file-chooser` delivers pathlib paths from a source. When the view is on another machine and the file is on the view's device, the bytes must travel. LiveView and Livewire treat this as a feature of its own: chunks, progress, cancel, validation before transfer. By the composition test it is not a new mechanism: the view offers a `files` service (F14) that exposes what the user picked or dropped as a pathlib source; reading from it is a `task` (so O13 gives progress and cancel) over the bulk side channel. To add: `:on-drop` on any node, not only `window`.
- **O16. Drag and drop inside the app.** No part of the brief covers it. Avalonia, Slint, Qt, egui and the web libraries agree on the shape:
  - `:drag` on a node: a payload (readable data) it offers;
  - `:on-drop` with a position (`:before`, `:after`, `:on` and the target key) and the payload;
  - reordering a list is the common case.
  - The keyboard path the accessibility guides require is already there: declared commands (move up, move down) on the same items.

### 3.4 Recovery

- **O17. Replay input into a new run.** The brief says a program that wants to survive a restart saves its model. LiveView adds a view-side half: after a reconnect to a fresh process, the client re-sends the current values of its forms. Proposal: when a view receives a full tree from a run with a new run id, it sends a change event for each input whose local value differs from the tree, before the outbox. A node opts out with its offline rule. This restores drafts with no saved model.
- **O18. Hibernate and resume.** Blazor on .NET 11 lets idle circuits be paused, their declared state stored, and resumed on demand; a deploy can ask clients to pause first. For us this would be a pair of optional program generic functions (model to serializable state and back) that a run calls when it has had no view for a while. The brief currently says the protocol does not save models. Wanted or not is open question 6.

### 3.5 Commands and keys (for command.md)

- **O19. A key-binding resolution rule.** command.md says a shortcut is a hint the consumer binds. With composed UIs somebody has to say which binding wins. Zed and VS Code answer it the same way:
  - a binding is data: chord or chord sequence, command, optional arguments, a context rule;
  - the context is the scope (the focused key path, F6); a deeper context wins, then the later definition;
  - a user layer comes last and can unbind (`null` in Zed, `-command` in VS Code);
  - a chord prefix that is also a complete binding waits for a short time, and the pending prefix is shown.
  - Context rules are logic-protocol rules over scope facts, per the rules-and-logic rule; no bespoke precedence code. Home: command-protocol, with ui-protocol and tui-protocol as consumers.
- **O20. Slots: contributing to another program's UI.** VS Code's contribution points and JupyterLab's settings-held menus let a second system add menu items at a named location, views into a named container and items into the status bar, each with a group, an order and a condition. The brief has the ingredients (command groups with inheritance, UI aggregates) but no named places. Proposal: a `slot` node, a named place in a tree; a contribution is data (a command for a menu or toolbar slot, a UI part for a view slot) with an order and an availability rule. Tool windows that agents or other systems extend need it.
- **O21. A picker for arguments.** VS Code's quick pick and Raycast's lists are the same thing: a filterable list with asynchronous items, single or multiple choice, a step counter and a back step for a sequence. The planned command palette is one instance. Generalise it: the missing-argument flow uses a picker when the argument's schema is a choice from a source, and a `form-dialog` otherwise. The steps are the pending-argument state that already lives in the run.
- **O22. Input to open question 8 (`presentation`).** Embark is the working model of acting on an object by its type, and shows what the sketch lacks: a default action per type, acting on a selected set at once, cycling between candidate targets when several types fit, exporting a candidate set to a view of its own, and a confirmation step for destructive commands (ours: `command-effect`). Raycast's action panel adds a fixed primary and secondary action per item. No decision proposed; the open question gets these as requirements.

### 3.6 Agent access (slice UA)

- **O23. Fix the vocabulary to ARIA and AccessKit.** F8 said to follow existing lists. The lists, concretely:
  - roles to add: link, heading, list and listitem, listbox and option, radio and radiogroup, switch, slider, spinbutton, progressbar, tree and treeitem, the grid family (row, cell, columnheader), toolbar, tooltip, status, log, separator, and the landmarks;
  - states: expanded, selected, pressed, checked (with mixed), invalid, required, read-only, busy, current, level, position in set and set size, value now, minimum, maximum and text. Testing Library and Playwright both query on these;
  - actions: AccessKit's 22, among them expand and collapse, increment and decrement, set value, set text selection, scroll into view, show context menu, and a custom action that carries a declared command.
- **O24. Tree text that tests can match.** Playwright's aria snapshot is a YAML outline of role and name with states in brackets, matched partially by default, with regular expressions allowed in names. `ui-tree-text` is the same idea. Add the matcher: `(ui-tree-matches tree template)` with partial matching, and name matching in `ui-find` by exact string, substring or regular expression (Playwright: substring unless `exact`).
- **O25. More accessibility lints.** `a11y-violations` has two kinds. axe-core has about 25 rules that need no rendering and apply to a tree as it stands:
  - naming: `button-name`, `label`, `select-name`, `image-alt`, `link-name`, `aria-dialog-name`, `aria-progressbar-name`, `aria-treeitem-name`;
  - structure: `aria-required-children`, `aria-required-parent`, `nested-interactive`, `aria-hidden-focus`, `heading-order`, `empty-table-header`, `accesskeys` (duplicate shortcuts).
  - Use axe's rule ids as the kind names. Rules that need pixels (`color-contrast`, `target-size`) stay out.
- **O26. A secrets path.** MCP makes URL-mode elicitation mandatory for secrets, and browser-use has `type_secret`: the value never passes through the model. The brief redacts password values in the agent tree but lets an agent type one. Proposal: `ui-act … :change` on a secret field takes a reference that the image resolves, never a literal; a literal is refused (`ui-not-actionable`, reason `:denied`). The log line carries the reference only.
- **O27. MCP Apps, in both directions.** MCP Apps is now a dated, stable extension (`io.modelcontextprotocol/ui`): an HTML view at a `ui://` resource linked from a tool, a JSON-RPC bridge over `postMessage`, a host context (theme variables, locale, display mode, container size), a sandbox with a declared CSP and permissions. The OpenAI Apps SDK implements the same standard.
  - *Out:* a ui-protocol window served by the webview backend is already an HTML page with a strict CSP and no `eval`. Offered as an MCP App it shows inline in any compliant chat client: the tool windows reach the agent's user with no desktop window at all. lisp-mcp is the natural server.
  - *In:* an MCP App from another server is a UI part: a proxy in an aggregate, shown where the view has a web engine.
  - This extends F16 (the A2UI bridge) and slice UX. AG-UI carries A2UI and MCP-UI payloads and the stack has ag-ui-protocol.
  - The `ui://` resource scheme in the brief's lisp-mcp section (`ui://{run}/tree`) collides with MCP Apps' use of `ui://`; rename ours.

### 3.7 Platform (view services, F14)

Electron, Tauri and Wails agree on what a desktop app expects from its shell. None of it needs a new mechanism: each is an `app-event` kind, a view service or part of delivery.

| Capability | Where it goes |
|------------|---------------|
| Second launch of a single-instance app, with its arguments; deep links (a URL scheme) | `app-event` kinds `:second-instance` and `:open-url`; registration is `cl-repo bundle` (U3) |
| Sleep, resume, lock; displays added, removed or rescaled | `app-event` kinds `:power` and `:displays` |
| The system's accessibility settings: reduced motion, high contrast, text scale, screen reader running | facts about the view, for `choose` rules (F12) |
| Badge count, recent documents, dock or jump-list menu | view services; the menu is a `menu` |
| Printing, share sheet | view services |
| Autostart, auto-update | delivery (U3), not the protocol |
| Window state saved between launches | the restoration record (F5) |

---

## 4. Not taking

- **Style classes, selectors and a cascade** (Avalonia, Textual, GPUI's Tailwind-style methods). The tree carries meaning; a backend supplies the look. What may be worth carrying is in open question 4.
- **Animation and transition machinery** (Qt, Slint, Iced, React Native). Backends own it, as flutter.md said. The reduced-motion setting is a view fact (§3.7).
- **Flexbox, constraint and absolute layout.** The non-goal stands; O2 adds two containers and no engine.
- **Whole-script rerun and reactive graphs** (Streamlit, Shiny). The Elm shape and spreadsheet-style rule revalidation cover the same ground.
- **Signed client-held state** (Livewire snapshots). State is in the run.
- **Extension sandboxes and capability grants** (Zed, VS Code Workspace Trust). Code loaded into a Lisp image is trusted; access to a running UI is policy-protocol's.
- **Coordinate-level agent control** as a primary path (the computer-use tools). It remains input to open question 15 for `drawing-view` only: Playwright's snapshot can include boxes on request, and the Anthropic tool can zoom into a region.
- **A media player and a webview-as-widget node.** No tooling use yet; decision 13 covers the web side.

---

## 5. Open questions

1. **O1–O3:** which of the new nodes go in before U1: all, or the ones the gallery tool windows need (`tree`, `scroll`, `split`, `progress`, `image`)?
2. *(closed: O7–O9 accepted.)*
3. **Docking:** a `dock` node later, or left to `split`, `tabs` and re-parenting?
4. **Theming.** The Design Tokens format reached a stable report (2025.10: colour, dimension, typography, shadow and other types; sets and modifiers for light, dark and density). canvas-protocol already has a theme through css-protocol. Should a run be able to hand a view a token set, with semantic tone and size on nodes (`badge` has `status` today), or is the look entirely the backend's?
5. **One tree, several locales.** Views of one run may differ in language and direction. Is the locale part of the view class (one mirror per locale), or do strings travel as message references that the view's side resolves through i18n-protocol?
6. *(closed: O18 accepted.)*
7. **O19 and O20:** key-binding resolution and slots: in command-protocol's first contract (K0), or a later slice?
8. **O27:** MCP Apps out (our windows inline in chat clients): wanted, and before or after the A2UI bridge?
9. **Record and replay.** Messages are data, so a run can be recorded and replayed. Iced 0.14 ships a time-travel debugger and shareable end-to-end test files on the same property. Add a recorder and a replay tool window to the gallery (slice UT)?
10. **Concurrent modification** (user, 2026-12-24) was not surveyed: merging simultaneous edits to one value (Yjs, Automerge), edit locks and "someone else is editing" indicators, version checks when an overlay is accepted. The passes touched only Vaadin's shared signals and ipywidgets' echo updates.
