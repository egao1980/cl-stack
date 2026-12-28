# theme-protocol: one look for every end

**Item:** [cl-stack#1391](https://github.com/egao1980/cl-stack/issues/1391); the open points are those of [cl-stack#1234](https://github.com/egao1980/cl-stack/issues/1234).
**Repo:** new [`egao1980/theme-protocol`](https://github.com/egao1980/theme-protocol) (nickname `stack-theme`).
**Status:** built: theme-protocol 0.1.0 and canvas-protocol 0.22.0, published 2026-12-27, and ui-backend-rendered 0.1.2, published 2026-12-28 ([as built](#as-built-t1-to-t3-2026-12-28)). The other slices are open. The contract below was written before the move. The owner accepted the four recommendations on 2026-12-27; they are listed under [Decisions](#decisions-owner-2026-12-27).

The theme exists: values, tokens, states, masks, style facts, `component-style`, `derive-theme`, the JSON form and the default theme were built in canvas-protocol 0.11.0 and 0.14.0 and are described in [canvas.md](canvas.md#canvas-protocol-0110--the-default-theme-as-data-canvas-protocol49). It is moved, not designed again. New here is what other ends need: one table from widget to theme component, and the rules in a form that an end in another language can test itself against.

## Who owns what

| System | Owns |
|--------|------|
| `theme-protocol` | The theme as data, the rules that pick a token, the JSON form, the default theme, the widget table, the vectors. Depends on logic-protocol, logic-backend-datalog and json-protocol. Knows no CSS sheet, no HTML, no ui-protocol |
| `canvas-protocol` 0.22.0 | `canvas.css`, `*canvas-theme*`, `theme-stylesheet`, `theme-token-stylesheet`, `theme-token-css` (they need css-protocol), the chart palettes, and the test that holds the facts to the sheet. It re-exports the moved symbols: `canvas:make-theme` **is** `theme-protocol:make-theme` |
| a backend | From a node to its kind, and the states only it knows (below) |

ui-backend-iup keeps the system's look and does not use the theme.

## What moves

All of it exported from `theme-protocol` and re-exported from `canvas-protocol`, the same symbols:

- **Theme:** `theme` `make-theme` `derive-theme` `*default-theme*` `theme-name` `theme-tokens` `theme-states` `theme-masks` `theme-styles` `theme-components` `find-theme-token` `theme-value` `theme-css-value`
- **Tokens and values:** `theme-token` `make-theme-token` `theme-token-name` `theme-token-kind` `theme-token-light` `theme-token-dark` `theme-token-css-name` `theme-color` `make-theme-color` `parse-theme-color` `theme-color-red` `theme-color-green` `theme-color-blue` `theme-color-alpha` `theme-color-hex` `theme-shadow` `make-theme-shadow` `theme-shadow-x` `theme-shadow-y` `theme-shadow-blur` `theme-shadow-color`
- **Which token applies:** `component-style` `theme-style-program` `theme-style-assumptions`
- **JSON:** `theme-document` `theme-json` `parse-theme-json`; the format stays `canvas-theme`, version 1
- **Conditions:** `canvas-theme-error` `canvas-unknown-token` `canvas-unknown-token-name`, with their root `canvas-error` `canvas-error-message` (decision 1)

New in `theme-protocol`, not re-exported by canvas-protocol:

| Symbol | What it is |
|--------|-----------|
| `(theme-widgets)` | a fresh copy of the widget table |
| `(widget-theme kind props states &optional (part :self))` | three values: component, variant, theme states |
| `(theme-annotation theme key)`, setf-able | data that a user derives from a theme and keeps with it, NIL when none. A theme is immutable, so such data stays right. Two threads that set the same key: one value stays. First user: canvas-protocol's built sheet, which was a slot of the class |
| `(theme-vectors-pathname name)` | the pathname of a vector file |

## The widget table

A row is `(KIND (PART COMPONENT [VARIANT])...)`, plain keywords. KIND is the name of a node class of ui-protocol as a keyword. COMPONENT is one of the theme's, or NIL for a part the theme says nothing of. VARIANT is a variant, or `(PROP (VALUE VARIANT)...)`: chosen by the value of a prop, `:base` when no row fits.

What stays in a backend: from a class to its kind (`widget-kind` in ui-backend-rendered needs ui-protocol's classes), and how far it draws a kind (`:drawn`, `:partial`, `:refused`).

**Who computes which state.**

| State | From | By |
|-------|------|----|
| `:disabled` | `:enabled` NIL, a row in `:off-rows`; or `:disabled` in STATES when something above the node is off | `widget-theme`; the part about ancestors, the caller |
| `:invalid`, `:read-only` | `:error`, `:read-only` of an entry (`:field` `:checkbox` `:radio` `:slider`) | `widget-theme` |
| `:selected` of a checkbox or switch | `:checked` | `widget-theme` |
| `:selected` of a row, a tab, a radio button, a sorted header | **the caller**, `:selected` in STATES. How rows, options and tabs are written in the props is ui-protocol's, and a backend reads them anyway to draw them | the backend |
| `:hover`, `:pressed`, `:focused` | the pointer, the keyboard | the caller |
| `:toolbar` | the node is a child of a toolbar: a button becomes the component `:toolbar-button` | the caller, which knows the tree |
| `:primary` | the button is the one Enter presses: variant `:primary` | the caller |

A state is T, for the whole node, which is every part that is not one of a row, or `(PART INDEX)`. The parts of an entry share theirs: `:text`, `:arrow`, `:up` and `:down` are as focused as `:control`, a `:box` as its `:option`.

## The rules as text

For an end that is not Lisp. Input: a theme, a component, a variant, the set of active states.

1. `normal` is always active.
2. An active state is **live** unless a pair `[masker, masked]` names it as masked and its masker is active. A masker counts when it is active, masked itself or not.
3. **Candidates** are the style facts of the component whose state is live and whose variant is the one asked for, or `base`.
4. For each property: if the asked variant has a candidate, the base's are dropped. Of the rest the one whose state comes **last** in `states` wins. Its token is the answer.
5. A property without a candidate is not in the answer, and is not drawn.
6. An unknown component gives nothing. An unknown variant gives the base's style. A state the theme does not have is an error.
7. A token's value is that of the scheme shown, `light` or `dark`. Lengths are logical pixels; the end multiplies by its scale.

In Lisp these are Datalog rules (`theme-style-program`), and they stay the source. A test compares them with a plain reading of the text above over every subset of the states.

**Vectors**, data files of the system, with a README that says what each member means:

| File | Rows |
|------|------|
| `vectors/component-style.json` | a small theme made to tell the rules apart, and the default theme: component, variant, states, the style as property to token |
| `vectors/default-theme.json` | the default theme in the JSON form |
| `vectors/widgets.json` | the widget table |
| `vectors/widget-theme.json` | kind, props, states, part; component, variant, theme states |
| `vectors/fonts.json` | a family list, the families installed, the one to use |

A row that changes its answer changes the file's `version`. New rows do not.

## Fonts

Decision 3. The rule:

- A `:font-family` value is a list in order of preference. **The first family that exists is used.** Names are compared without case.
- A generic name (`system-ui`, `ui-monospace`, `sans-serif`, `serif`, `monospace`, with or without `ui-`) always exists: it is the platform's font of that kind. `-apple-system` exists on Apple platforms only.
- When nothing in the list exists, the platform's UI font is used. That is no error: a text is always drawn.
- Fonts that a program registers with a text engine do not come before others because of that ([canvas-backend-impeller#8](https://github.com/egao1980/canvas-backend-impeller/issues/8)).

## A remote end

Decision 2: a new ui-wire message `theme`, run to view, in wire 1.4. An end of an older minor is not sent it. The message carries `(theme-document theme)`, and an end is told:

- once after `welcome`, before the first tree, and
- again when the program changes the theme, the whole document each time. It has 24 KB for the default theme.

Light or dark stays the view's: it reports the view fact `theme`, and picks the scheme itself. An end that gets no theme keeps its own look.

## Facts that are missing

[canvas-protocol#73](https://github.com/egao1980/canvas-protocol/issues/73). None is added by the move: a new default token would change `canvas.css`, and the move leaves it byte for byte as it is. Decision 4: the first group comes first.

- First, with tokens that exist (`canvas.css` stays the same, drawn windows change slightly): scroll bar and its thumb, caret, popover, tooltip, listbox row, a menu's shortcut, a dialog's close control; hover of tree rows, links, checkboxes and dividers; pressed rows and primary buttons.
- Later, with new tokens (new custom properties in the sheet, the same look): the widths of a dialog, a menu and a field; upper case for table headers.
- Not the theme's: the key name `ContextMenu`, which stays with canvas-protocol.

## Slices

| Slice | What | Depends on |
|-------|------|------------|
| T1 (built) | `theme-protocol` 0.1.0: the move, the table, the text rules' vectors | — |
| T2 (built) | `canvas-protocol` 0.22.0 on it. Its users change nothing; `canvas.css`, charts and goldens stay as they are | T1 |
| T3 (built) | `ui-backend-rendered` 0.1.2 reads the shared table; its `widget-theme` works out `:selected` and calls the shared one | T1, T2 |
| T4 | the facts of canvas-protocol#73 ([theme-protocol#1](https://github.com/egao1980/theme-protocol/issues/1)) | T1 |
| T5 | ui-wire carries the theme ([ui-wire#45](https://github.com/egao1980/ui-wire/issues/45)) | T1 |
| T6 | `:theme` for ui-backend-webview ([#46](https://github.com/egao1980/ui-backend-webview/issues/46)) | T2 |
| T7 | ui-flutter: theme document, vectors, table ([ui-flutter#43](https://github.com/egao1980/ui-flutter/issues/43)) | T5 |
| T8 | ui-backend-tui: the theme's colours as a terminal has them ([ui-backend-tui#35](https://github.com/egao1980/ui-backend-tui/issues/35)) | T1 |

## Decisions (owner, 2026-12-27)

"Accept all four":

1. **The root of the theme's conditions.** `canvas-error` moves to theme-protocol with the two theme conditions, names unchanged. A handler for `canvas-error` still catches a theme's error.
2. **How a remote end gets the theme.** A new ui-wire message `theme`, wire 1.4, after `welcome` and on each change.
3. **A font family that is not installed.** The first family of the list that is installed; if none is, the platform's UI font, silently.
4. **Which missing facts come first.** Those of canvas-protocol#73 that need only existing tokens. A golden that this changes is shown to the owner before it is changed.

## As built (T1 to T3, 2026-12-28)

theme-protocol 0.1.0 (120 tests) and canvas-protocol 0.22.0 ([PR 88](https://github.com/egao1980/canvas-protocol/pull/88)). All 1214 earlier tests of canvas-protocol pass unchanged, and `canvas.css` is the same, byte for byte.

- **History.** The moved files keep theirs in the new repository. An issue number in an old commit message reads `canvas-protocol#N` there.
- **`component-style` of the component `NIL`** is `NIL`, so that the values of `widget-theme` can be passed on as they are. It signalled an error of the logic engine before.
- **`:selected` for `widget-theme`** is matched on the very part, not on the part's group: the label beside a chosen radio button is not selected. Of a checkbox or switch the box is selected when `:checked` is true or `:mixed`.
- **`theme-annotation`** holds the finished stylesheet that canvas-protocol keeps with a theme. It was a slot of the class before.
- **The table** is that of ui-backend-rendered, 52 rows, without its column that says how far a widget is drawn.
- **ui-backend-rendered 0.1.2** ([PR 4](https://github.com/egao1980/ui-backend-rendered/pull/4)) reads the shared table and calls the shared `widget-theme`. It keeps how far each widget is drawn, and works out which rows, tabs and radio buttons are selected. A kind that the shared table gains later is `:refused` there until it is listed. No golden changed. Its list of allowed direct dependencies got the name `theme-protocol` (the owner, 2026-12-28).
- Demo: cl-stack-demos [`harness/ui-theme`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/ui-theme): one token changed, seen in a page and in drawn widgets.
