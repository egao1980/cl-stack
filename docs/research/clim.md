# CLIM and McCLIM: architecture, applicability, ideas for `ui-protocol`

**Target:** the draft brief [ui.md](../capabilities/ui.md) (cl-stack#524): open question 8 (`presentation`), live-image tooling, several views, agent access.
**Question (user):** "CLIM and McCLIM - conceptual architecture, applicability, ideas".
**Date:** 2026-12-12
**Method:**
- read the source of [McCLIM](https://codeberg.org/McCLIM/McCLIM) at `f2230fc` (2026-11-26; about 160k lines of Lisp), through three read-only passes: substrate and backends (`Silex/`, `Backends/`), the semantic layer (`Toolkits/CLIM/`), applications and project state (`Applications/`, `NEWS`, `Documentation/`);
- spot-checked the key claims against the files myself (presentation record, input context, redisplay theory comment, `execute-frame-command`, Clouseau's protocol, the debugger's restart path, the dialog's `stream-accept`, licence);
- nothing was run. The CLIM II specification (in the tree as LaTeX) was not re-read; statements about "CLIM" are about what McCLIM implements.

Follows [native-ui.md](native-ui.md) (which ruled McCLIM out as a dependency and kept "presentations" as an idea) and [clog.md](clog.md). Paths below are relative to the McCLIM tree; `T/` is `Toolkits/CLIM/`.

Proposals are numbered **M1–M14**. None is in the brief yet.

---

## 1. Conceptual architecture

CLIM is two things stacked: a portable window system, and on top of it a **semantic** UI layer in which the program says what an object *is* and what input it *wants*, and the toolkit works out what the user may click.

```text
8  Application frames      state + panes + layouts + command table; top-level loop
7  Commands                named operations with typed arguments; command tables
6  Translators, gestures   "an X under the pointer can become a Y" (or a command)
5  Presentations           output tagged with (object, type, view); present / accept
4  Extended streams        output recording, replay, incremental redisplay; input editing
3  Gadgets and panes       abstract widgets, layout protocol, frame managers realize them
2  Drawing                 medium, designs (inks), text styles, transformations
1  Windowing (Silex)       sheets, mirrors, ports, grafts, events, repaint
0  Geometry                regions, transformations
```

McCLIM now names the split: **Silex** (layers 0–2, "resembles Genera's Silica") and **Toolkits** (3–8). The split is recent and not clean yet: every backend still depends on `clim-core`.

### Layers 0–2: the window system

- **Sheet:** a node in a window hierarchy. Only *mirrored* sheets have a native window. CLX mirrors just the top-level sheet by default (`:mirroring :single`); every other pane is drawn by Lisp into it.
- **Port / graft / medium:** connection to a display server, a screen root, a drawing context. A backend implements `process-next-event`, mirror operations, about a dozen `medium-draw-*` functions and text metrics. The backend-facing export list is about 112 symbols.
- **Threads:** one port thread reads native events and distributes them; each frame has one event queue and runs its loop on its own thread.
- **Widgets are drawn by Lisp.** There is no native-widget backend. Gadgets are abstract classes (`push-button`, `slider`, `list-pane`, `text-field`, …) that a *frame manager* realizes into concrete panes (`find-concrete-pane-class`).

### Layer 4: output recording and incremental redisplay

- Everything drawn on a stream pane is also stored as an **output record**. Repaint and scrolling replay records; nothing asks the application to redraw.
- **Incremental redisplay:** a display function wraps parts of its output in `updating-output` with a `:unique-id` and a `:cache-value`. On redisplay the function runs again; a part whose cache value is unchanged is not re-run, a changed one is re-run and its screen area replaced (`T/extended-output/redisplay.lisp`, "Theory of Operation").
- This is a keyed diff with memoization, from 1990. It is the same idea as `ui-view` plus the reconciler, working on drawing records instead of widget nodes.

### Layers 5–6: presentations and translators

- A **presentation** is an output record with `object`, `type`, `view` (`T/presentations/presentation-types.lisp:27`). The object on screen stays the Lisp object.
- A **presentation type** is a type with parameters (`(integer 0 10)`, `(member :a :b)`) and options, a class-like inheritance graph, and methods: `present` (object → output) and `accept` (input → object), plus `describe`, `highlight`, a position test.
- A **view** is a second dispatch argument: the same type presents and accepts differently in a `textual-view`, a `gadget-dialog-view`, a `slider-view`. `(integer slider-view)` and `(completion radio-box-view)` are literally method pairs (`T/dialogs/dialog-views.lisp`).
- **Input context:** `accept` says "I want a `pathname`". While it waits, every presentation on screen whose type can be *translated* to `pathname` is sensitive: it highlights under the pointer, and a click returns its object. The context is a dynamic stack of `(type . continuation)`.
- **Translators** are the edges: from-type, to-type, gesture (`:select`, `:menu`, `:describe`, `:edit`, `:delete`), tester, priority, documentation, menu group. Variants: to-command translators, actions (side effect only), drag-and-drop translators. The right-click menu and the "pointer documentation" line are computed from the applicable translators.

### Layer 7: commands

- A **command** is a plain list `(com-name arg…)`. `define-command` declares each argument with a presentation type.
- From that one declaration McCLIM generates a parser that is used four ways (`T/commands/processor.lisp`): typed at a command line (arguments read with `accept`), unparsed back to text (`present`), a partial command completed in a generated dialog, chosen from a menu.
- **Command tables** group commands, inherit, and carry menus and keystrokes. Enabling is per frame (`command-enabled`); the frame manager is told when it changes.
- The top-level loop is: **redisplay panes → read a command → execute it**. That is view → message → update.

### Layer 8 and dialogs

- `define-application-frame`: a class whose slots are the application state, with pane and layout constructors and a command table.
- `accepting-values`: a dialog written as a sequence of `accept` calls. The body is **re-run on every pass**; inside it `accept` does not block, it looks up a query by `query-identifier` and returns the current value, drawn inside `updating-output` (`T/dialogs/accept-values-mixin.lisp:273`). It is an immediate-mode form.

### The tools

- **Clouseau** (inspector, 5.7k lines): first-class **places** (a location with `value`, `(setf value)`, `remove-value`, `supportsp`), one **object state** per (place, object), a display **style** per state (`:collapsed`, `:expanded`, custom), extension by methods on `inspect-object-using-state (object state style stream)`. Long sequences page. The pane is embeddable.
- **Debugger** (470 lines): restarts and stack frames are presentations; locals are Clouseau places; the debugger pane *is* an inspector pane. A chosen restart is invoked after the frame exits, with `invoke-restart-interactively`. Hooks are set per implementation and inherited by new threads.
- **Listener** (3.3k lines): a REPL where each returned value is a presentation in the transcript, so an old result can be clicked as an argument to a later command. Input is `command-or-form` (a leading `,` means a command).

---

## 2. Project state

| | |
|---|---|
| Licence | LGPL-2.1+ in file headers and the `.asd`; the `Copyright` file is the Library GPL v2 text |
| Hosting, releases | Codeberg since 2023. 1.0.0 "Koliada" tagged 2026-05-05; 0.9.9 in 2025-03 |
| Activity | 628 commits from 2024-10 to 2026-11: Daniel Kochmański 560, the next author 38. One maintainer in practice |
| Supported backend | CLX (X11). README: "the only backend supported by McCLIM is CLX" |
| Other backends in tree | CLX-fb, SDL2 (README: "alpha quality"), Null (headless, "not currently a complete backend"), and output-only PDF, PostScript, SVG, raster image |
| Not in the tree | Wayland (work started elsewhere), Windows, macOS/Cocoa (old "beagle" backend removed), any web backend |
| Accessibility | none found (no screen-reader interface of any kind) |
| HiDPI | no device-scale support found |
| IME | an extension spec from 2026-06; only SDL2 references it |
| Scale limit | its own stress demo: "dog-slow very fast (above 100K records)" (`Examples/concurrent-grid.lisp`) |
| Memory | presented objects are held by the output history until it is cleared; no weak references found (inferred from the code, no statement in the docs) |
| Tests | Null backend for event flow; output backends as smoke tests ("finishes"); no golden images |

---

## 3. Applicability

### As a dependency or backend: no

The earlier decision stands, now with evidence:
- LGPL (licence policy);
- X11 only in practice, so no macOS or Windows window without XQuartz or an X server;
- self-drawn widgets with no accessibility interface: this fails the brief's accessibility goal outright;
- one maintainer, and the 1.0 scope does not include the platforms we need.

A `ui-backend-mcclim` would add nothing over IUP or the webview.

### As a model: closer than expected

| CLIM | ui-protocol | Verdict |
|------|-------------|---------|
| Display function re-run, `updating-output` keyed by `unique-id`, skipped on equal `cache-value` | `ui-view` re-run, nodes keyed, reconciler diffs | Same idea. CLIM adds memoization (M9) |
| Loop: redisplay → read command → execute | view → message → update | Same shape |
| Command = list `(name arg…)` | Message = list, handlers are data | Same data. CLIM adds a declaration per command (M1) |
| Frame manager realizes abstract gadgets | Backend realizes node classes | Same |
| `headless-frame-manager`, Null port | `ui-protocol/headless` | Same; ours is complete and tested |
| `execute-frame-command` from another thread queues an event | `ui-send` | Same |
| `accepting-values`: body re-run, queries keyed by id | forms (decision 11) | Same; CLIM derives the widget from the type (M4) |
| Output-only backends (PDF, SVG) | canvas-backend-svg | Same split; a use for it in M12 |

### What does not carry over

- **Blocking `accept` and nested loops.** `accept`, `accepting-values`, `menu-choose`, partial-command dialogs and drag-and-drop each run their own event loop. ui-protocol has one queue and no re-entry (risk 4 in the brief).
- **Closures everywhere.** Translator bodies and testers, gadget callbacks, display functions, input-context continuations (non-local `return-from`). Ours must be data: for `equal` diffing, for agents, for several views and devices.
- **Identity by screen geometry.** "What is under the pointer" is a walk over record rectangles. Ours is node keys.
- **Stream-shaped output.** Cursor position, replay, drawing records. Our tree is widgets and canvas components; drawing is confined to `drawing-view`.
- **The window substrate** (sheets, mirrors, mediums, regions): platform toolkits and the webview do this for us.

So: take the **semantic layer** (types, presentations, translators, commands), re-expressed as data over node ids and messages. Leave the window system and the stream model.

---

## 4. Ideas

### Commands

- **M1. Declared commands.** Today a message is any data and nothing describes it. Add a declaration: name, arguments with types, documentation, the group it belongs to. The message stays the same list. One declaration then feeds:
  - menu items, shortcuts and a command palette (label, chord, enabled state from one place);
  - context menus on presentations (M3);
  - agent actions with argument schemas (slice UA), in place of per-node guesses;
  - a text form, parse and unparse (CLIM's command line; ours for agents, logs and replay);
  - a generated form dialog for missing arguments (CLIM's partial command; our `form-dialog`).
- **M2. Command enabling in one place.** CLIM keeps a per-frame enabled set and tells the frame manager. Ours: a command's enabled state is a policy-protocol or logic-protocol rule over the model, evaluated once per commit; every button, menu item and agent action that names the command follows it. This is the workspace's rules-and-logic rule applied at the command, not at each widget.
- **Types for arguments:** schema-protocol, not a new presentation-type system. CLIM's parameterized types (`(integer 0 10)`, `(member …)`, `(sequence T)`, `or`) are schema shapes we already have. What CLIM adds on top is in M4.

### Presentations (answers open question 8)

- **M3. `presentation` node.** `(present object type &key view key)` puts a node in the tree that stands for a Lisp object.
  - The tree holds an **object reference** (an id), never the object: the run keeps a table from id to object. An entry lives while a node that names it is in the mirror, and goes when the node is destroyed. This bounds memory by what is on screen, where McCLIM's history holds every printed value until cleared.
  - Its subtree comes from a generic function on (object, type, view): the `present` method.
  - Its actions are the commands with an argument its type fits. The default gesture runs the highest-priority one; the menu gesture lists them with their documentation. Both are computed, not written per node.
  - The reference is what crosses the wire to a view, a device or an agent, and it matches the object-lifetime rules in the workspace's lisp-presentations skill (name the object, its owner, when it expires; revalidate before acting).
- **M4. Type × view decides the widget.** CLIM's `(integer slider-view)` pairing. For input: `field` (decision 11) picks the input node from the schema and a view hint: bounded integer → slider or spin box, enumeration → radio group or select, boolean → toggle. Programs override per field.
- **M5. Views as a dispatch argument, for several devices.** CLIM uses views for "textual vs gadget vs menu". With decision 8 a view class also says *where*: desktop window, phone, terminal, agent text. `present` methods specialize on it, so one program gives a compact presentation to a phone and plain text to an agent. This is the piece of CLIM that fits the multi-view goal best.
- **M6. Translators as data.** A translator record: from-type, to-type or command, gesture, priority, documentation, menu group, and a *named* tester (a policy rule or a function designator, never a closure). Conversions ("a stack frame can supply a function name") live in one table and serve pointer, keyboard and agent alike.
- **M7. Gesture names.** Handlers on presentations are keyed by abstract gestures (`:select`, `:menu`, `:describe`, `:edit`, `:delete`). Each backend and device maps them: right-click or long-press for `:menu`. Widget nodes keep `:on-click`.
- **M8. Argument picking without blocking** (CLIM's input context). When a command lacks an argument of type T, the run records "wanting T". Presentations whose type translates to T are marked sensitive in every view; choosing one supplies the argument and the command proceeds. It is state in the command layer, not a nested loop. With several views it works across devices: pick on one, complete on another. Later than M1–M3.

### Redisplay

- **M9. Memoized subtrees.** CLIM's `cache-value`. `(cached key value thunk)` in `ui-view`: when VALUE is `equal` to last time, the previous subtree is reused and the reconciler skips it without walking. Needed once inspectors and transcripts get large; McCLIM's own ceiling near 100k records is the warning.

### Tooling (extends decision 9)

- **M10. Inspector: places, states, styles.** Take Clouseau's design for the `inspector` gallery program:
  - a place is a first-class location (read, write, remove, "supports this operation?"), so immutable values are still editable where they sit;
  - display state is kept per (place, object), so the same object shown twice expands independently and cycles unfold step by step;
  - extension is one generic function on (object, state, style) returning a subtree;
  - long sequences page;
  - the inspector is a component other tools embed: the debugger shows locals and the condition with it.
- **M11. Debugger details.**
  - Restarts and frames are presentations; frame locals are inspector places.
  - The hook list to cover: `*debugger-hook*` plus the implementation hooks (`sb-ext:*invoke-debugger-hook*`, `ccl:*break-hook*`, ECL's and ABCL's `*invoke-debugger-hook*`), and new threads must inherit the binding.
  - McCLIM invokes an interactive restart only after its window has closed, so prompts fall back to the console. Our `*query-io*` window (decision 9) closes that gap.
- **Listener:** a transcript whose entries are presentations is the REPL tool window. M3's lifetime rule plus a bounded transcript replaces "clear output history".

### Backends

- **M12. Export through an output-only backend.** McCLIM renders the same output to PDF, SVG or PNG with no display. For us: render a tree with canvas-backend-svg for reports, documentation screenshots and `ui-capture` on the headless backend (agents get a picture without a window).
- **M13. Golden output for output-only backends.** McCLIM's output backends are only smoke-tested. If M12 lands, compare SVG text against goldens; it is deterministic.

### Canvas

- **M14. Graph from roots.** `format-graph-from-roots` takes roots, a child function and a node printer and lays out a tree or DAG (the `dot` extension delegates layout to Graphviz). A canvas-protocol `graph` component with the same inputs serves class hierarchies, system dependencies and object graphs in the tools. Canvas-side, not ui-protocol.

---

## 5. Where it would live

M1, M2, M6 and M8 are not about windows. Commands with typed arguments, tables, enabling and text forms serve tui-protocol, MCP tools and cl-stack-code as much as ui-protocol.

- Option A: a small first-party **`command-protocol`** (declarations, tables, enabling through policy-protocol, parse and unparse, argument state), with ui-protocol, tui-protocol and lisp-mcp as consumers. The `presentation` node, views and gestures stay in ui-protocol.
- Option B: everything in ui-protocol first, extracted when tui-protocol needs it (the same choice as `program-protocol`, open question 5).

The lisp-presentations skill already asks for this sharing ("keyboard input, pointer selection, and an agent tool call can share it"), which argues for A.

---

## 6. Open questions

1. Declared commands: take M1 and M2? If yes, option A or B?
2. `presentation` node (M3) with an object table tied to node lifetime: accept as the answer to open question 8? In which slice: with the tooling (UT), since the inspector and debugger need it?
3. Views as a device dispatch (M5): one view class per device kind, or per backend?
4. Argument types: schema-protocol only, or does it need parameterized subtyping (`presentation-subtypep`) that schema-protocol lacks today?
5. M8 (argument picking across views): wanted, and when?
6. M9 (`cached`): in the next ui-protocol minor, or wait for a measured need?

---

## 7. Not taking

- McCLIM as a dependency, backend or source of code (licence; platforms; accessibility).
- Blocking `accept`, nested command loops, modal `menu-choose`.
- Closures as translator bodies, testers and callbacks.
- Sheets, mirrors, mediums, regions, the layout protocol (`compose-space` / `allocate-space`).
- Output recording as the display model.
- A CLIM-compatible API. CAPI and CLIM facades stay out (decision 7).

## 8. Worth reading in the McCLIM tree

- `Documentation/Notes/presentation-types.org`: history and theory of presentation types.
- `Documentation/Notes/input-editing.org`: design log of the input editor rewrite.
- `Applications/Clouseau/DESIGN.org`: the inspector's requirements and protocol.
- `Toolkits/CLIM/extended-output/redisplay.lisp`: the incremental redisplay theory comment.
- `Documentation/Manual/developer-manual.texi`, "Writing backends": draw-only, basic and native backends.
- Examples: `views.lisp`, `presentation-translators-test.lisp`, `address-book.lisp`, `file-manager.lisp`, `method-browser.lisp`.
