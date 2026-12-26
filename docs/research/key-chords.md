# Key chord notation: a survey against `key-chord`

**Target:** `canvas-protocol:key-chord` and `key-chord-p` (canvas-protocol 0.9.0), their uses in ui-protocol and its backends, and command.md O19 (key-binding resolution).
**Question (user, 2026-12-25):** on keeping `key-chord`'s refusal of a literal `+` and a space (spelled `Plus`, `Space`): "yes, look at how it's done in Emacs, Zed etc".
**Issue:** [canvas-protocol#41](https://github.com/egao1980/canvas-protocol/issues/41)
**Date:** 2026-12-25
**Status:** R1 kept by the owner. R2 decided by the owner on 2026-12-25 ("allow unicode chords") and published in canvas-protocol 0.10.0 ([contract](../capabilities/canvas.md#canvas-protocol-0100--unicode-chords-canvas-protocol42)). R3 (`key-sequence`), R4 (`Mod`) and R6 (`vectors/key-chords.json`) are published in canvas-protocol 0.15.0. The text below describes 0.9.0. R5 waits for raw key events; R7 is open.
**Method:** one pass over primary pages and source files, listed under [Sources](#sources). Each page was read through a fetch tool that answers questions about the page, so a detail the tool did not report is marked **(unconfirmed)** and collected under [Not confirmed](#not-confirmed). Our own code was read at canvas-protocol 0.9.0 (commit `6e7d2c3`) and ui-protocol's `agent/ui-un-5c1a` branch, both in lane worktrees, and in the ui-backend-tui, ui-backend-webview, ui-backend-iup, command-protocol and ui-wire checkouts. Nothing was built or run.

Readings marked **(mine)** are the author's (the survey lane), not a source's and not the owner's. Recommendations are numbered **R1–R7**. R1 is the owner's decision as it stands; the others are proposals, each with its own queue item.

---

## 1. What `key-chord` is today

- **Grammar.** `+`-separated tokens: zero or more modifiers, then exactly one key. One stroke only.
- **Modifiers.** `ctrl` or `control`, `alt`, `shift`, `meta`, in any order and any case on input. Printed as `Ctrl`, `Alt`, `Shift`, `Meta`, in that order. A repeated or unknown modifier is an error.
- **Key.** One of 28 names, matched in any case and printed as listed: `Enter Tab Escape Backspace Delete Insert Home End PageUp PageDown ArrowUp ArrowDown ArrowLeft ArrowRight Space Plus F1`–`F12`. Or one ASCII graphic character other than `+`; a letter is printed in lower case.
- **Shift rule.** Shift with a one-character key that is not a letter, or with `Plus`, is an error: the browser reports the shifted character itself (`?`, not Shift+`/`), so such a chord could never match.
- **Refused.** `+`, a space, `Ctrl++`, `Ctrl+ `, a key above ASCII, `F13`, an empty token, a non-string. `key-chord` signals `canvas-error`; `key-chord-p` answers NIL.
- **Where the names come from.** The page script `canvas-keys.js` builds the same string from a `keydown` event: `KeyboardEvent.key`, with `" "` named `Space` and `"+"` named `Plus`. Modifier keys alone, `Dead`, `Process`, `Unidentified` and events during composition produce no chord.
- **Why a space is refused.** The attribute `data-canvas-keys` holds several chords separated by spaces (`hx-get :keys`), so a space inside a chord would split it.

**Users.**

| Where | Use |
|-------|-----|
| canvas-protocol `hx-get` / `hx-post` `:keys` | each chord canonicalized, joined with spaces into `data-canvas-keys` |
| ui-protocol `(shortcut chord message)`, `menu-item :shortcut` | canonicalized with `key-chord` at construction; an invalid chord signals there |
| ui-backend-tui | turns each terminal key message into a chord (`ui-tui-chord`: `:super` is Meta, `"+"` is `Plus`) and compares; wraps `key-chord` in `handler-case` in two places (it does not use `key-chord-p` yet) |
| ui-backend-webview | `ui-webview.js` carries a copy of `canvas-keys.js`'s chord function; posts the application event `shortcut` with the chord |
| ui-backend-iup | shows a menu item's chord in its title; binds nothing natively in 0.1 |
| command-protocol | `:shortcut` is a string it does not check; O19 says a binding is "a chord or chord sequence" |
| ui-wire | carries the chord string in props and in the `shortcut` event; no key data of its own |

---

## 2. Comparison

| | Modifiers, order | Separator; the separator key itself | Named keys, case | Sequences | Above ASCII, dead keys | Logical or physical | Platform modifier | Invalid input |
|---|---|---|---|---|---|---|---|---|
| **canvas `key-chord`** | Ctrl Alt Shift Meta; any order in, fixed order out | `+`; the key is `Plus` | UI Events `key` names; any case in, listed case out; `Space` | none | refused; dead keys and composition give no chord | logical (`key`) | none | `canvas-error`; `key-chord-p` NIL |
| **Emacs** `key-valid-p` | `A- C- H- M- S- s-`, **order required** | `-` after each modifier; the key `-` is just `-` (`C--`; read off the validating expression, **mine**) | `NUL RET TAB LFD ESC SPC DEL`, matched case-sensitively; function keys `<f1>`, `<left>` in angle brackets | strokes separated by one space (`C-x C-s`) | any character from code 32 up as itself; input methods are outside key syntax | logical (events as the window system gives them) | none; `s-` is super, whichever key sends it | `keymap-set` signals an error naming `key-valid-p`; `kbd` is permissive |
| **Zed** keymap | `ctrl alt shift fn cmd`/`super`/`win`, any order, repeats accepted | `-`; the key `-` is a trailing `-` (`ctrl--`, from the parser) | lower case (`space`, `enter`, `escape`, `f1`); the parser does not check key names | strokes separated by a space (`cmd-k cmd-s`); a prefix that is also a binding waits 1 s | any character the keyboard produces (`£`, `ç`); `alt-c->ç` form in the parser | logical, plus `use_key_equivalents` and per-layout remapping | `secondary-` = cmd on macOS, ctrl elsewhere | `InvalidKeystrokeError` with the expected form |
| **VS Code** keybindings | `ctrl shift alt` and `cmd`/`win`/`meta` (one flag), any order, repeats accepted | `+` (the parser also takes `-`); the `+` key is the virtual key `=` (`oem_plus`), so "plus" would be `shift+=` (**mine**; the page does not say) | lower-cased on input; a fixed list of virtual-key names (`space`, `enter`, `left`, `pageup`, `numpad_add`) | chords separated by a space (`ctrl+k ctrl+s`) | no: the names are virtual keys | virtual key by default; `[KeyA]` is the physical key (`code`) | per-platform spellings in the file; `KeyMod.CtrlCmd` inside | an unknown name becomes `KeyCode.Unknown` without an error from the parser |
| **Vim** `<…>` | `S- C- M-`/`A- D-`; order **(unconfirmed)** | `-` inside `<>`; `<` is `<lt>`, `\|` is `<Bar>`, `\` is `<Bslash>` | `<CR> <Esc> <Space> <Tab> <BS> <Del> <Up> <F1> <kPlus>`; no `<Plus>`: `+` is typed as itself | concatenation, no separator (not on the page read) | characters as themselves; `<M-…>` with a multibyte character may not work | logical | `<D-…>` is Command on a Mac, super on GTK | **(unconfirmed)** |
| **UI Events** `key` / `code` | modifier keys are keys: `Alt AltGraph Control Meta Shift` (`Hyper`, `Super` legacy) | not a notation: one value per event | `key`: CamelCase names (`Enter`, `ArrowUp`, `PageDown`, `F1`); the space bar is `" "`; `+` is `"+"` | n/a | `key` is a character with combining marks in NFC; a dead key is `Dead`; IME gives `Process` | `key` is logical (layout, Shift, AltGr applied); `code` is the physical key named after US QWERTY (`KeyA`, `Digit1`, `Slash`) | `Meta` is Command and the Windows key | `Unidentified` |
| **ARIA** `aria-keyshortcuts` | `Alt Control Shift Meta AltGraph`, first, any order | `+`; the key is **`Plus`** | UI Events `key` names; **`Space`**; letters in either case | none; a space separates **alternative** shortcuts | printable characters; advice to avoid non-letter keys | asks for the unshifted key with `Shift` on a US layout (`Shift+5`, not `%`), and admits it varies by layout | `Meta` | not said; user agents must not act on the attribute |
| **GTK 4** accelerators | `<Shift> <Ctrl> <Alt> <Meta> <Super> <Hyper>`, each in angle brackets | none; the key is a keyval name, so `-` is `minus` | keyval names; case-insensitive parse | none; `\|` joins alternatives in a shortcut trigger | keyval names | logical (keyval) | none on the GTK 4 page (GTK 3's `<Primary>` **unconfirmed**) | parse gives key 0 and no modifiers; trigger parse gives NULL |
| **Qt** `QKeySequence` | `Ctrl Shift Alt Meta` | `+`; the page itself writes `Ctrl++` and `Ctrl+-` | Qt key names; letters in either case | up to four, separated by commas (`Ctrl+X, Ctrl+C`) | translated names in native text | logical; the page warns that `Ctrl++` and `Ctrl+Shift+=` mean different keys on different layouts | portable `Ctrl` is Command on Apple platforms, `Meta` is Control there; `StandardKey` | not documented on the page |
| **Flutter** (for a view end) | flags `control shift alt meta` on `SingleActivator` | not a string notation | `LogicalKeyboardKey` constants | none in `SingleActivator` | `CharacterActivator` matches the produced character (`?`) | both: `LogicalKeyboardKey` and `PhysicalKeyboardKey` | none in the activator | n/a |

---

## 3. Where `key-chord` already agrees

- **It is `aria-keyshortcuts`' notation.** Modifiers first, joined with `+`, key names from UI Events `key`, the `+` key spelled `Plus` and the space bar spelled `Space`, a space between alternative shortcuts. WAI-ARIA gives the same reason for `Space` as ours: a literal space would read as a separator. This is the strongest finding for the owner's question: the two refusals are not a private quirk, they are the W3C spelling.
- **Named keys are the UI Events names**, so a browser view compares without a table, and a Flutter view has a one-to-one map from `LogicalKeyboardKey`.
- **No system surveyed writes the separator key as itself without a cost.** Emacs and Zed can (`C--`, `ctrl--`) because their parsers special-case a trailing separator; Qt writes `Ctrl++` and its page then explains that this is layout-dependent; VS Code and GTK name the key (`=` / `oem_plus`, `minus`, `plus`); Vim names its own delimiters (`<lt>`, `<Bar>`). A name is the common answer **(mine)**.
- **Strict parsing with a predicate** is what Emacs moved to: `keymap-set` signals on an invalid key and `key-valid-p` is the test, with the older `kbd` kept as the permissive one. Zed also returns an error that states the expected form. `key-chord` / `key-chord-p` are the same pair.
- **Case.** Any case in, one canonical case out; letters lower. VS Code and GTK also fold case on input; Zed lower-cases key names. Emacs and Vim are case-sensitive in places (`RET`, `<M-a>` against `<M-A>`), which is the trap to avoid.
- **Dead keys and composition produce no chord.** UI Events gives `Dead` and `Process` for them; none of the editors binds a dead key as such.
- **The character, not the shifted key.** Zed says the same in its own words: `shift-` goes with letters only, and shifted punctuation is written as the character produced.

## 4. Where it differs

1. **Keys above ASCII are refused.** Emacs, Zed, UI Events and ARIA take the character. Only VS Code's fixed virtual-key list does not. → R2.
2. **No sequences.** Emacs, Zed and VS Code write strokes separated by a space; Qt by a comma. O19 already accepts sequences. The trap: in ARIA and in `data-canvas-keys` a space means *or*, not *then*. → R3.
3. **No platform modifier.** Zed has `secondary`, Qt redefines `Ctrl` on a Mac, VS Code has it inside. And our input does not know `cmd`, `super`, `win` or `option`. → R4.
4. **No physical-key form.** VS Code's `[KeyA]`, UI Events `code`, Flutter's `PhysicalKeyboardKey`. → R5.
5. **`Ctrl`, where ARIA and UI Events say `Control`.** We accept `control` and print `Ctrl`; so do VS Code, Zed, GTK and Qt. Only a view that writes `aria-keyshortcuts` needs the long form. → R7.
6. **The shifted-character rule is the opposite of ARIA's advice** (`Shift+5`, not `%`). ARIA says in the same paragraph that this depends on the layout; UI Events `key` gives the character, and so does Zed. Ours follows what the event reports, which is the only form a view can match without a layout table **(mine)**. No change proposed.
7. **Function keys stop at `F12`.** UI Events requires `F1`–`F12` and allows more; VS Code lists `f1`–`f19`. Not worth a change until someone has the key **(mine)**.
8. **The grammar exists in four places** (Lisp, two page scripts, the tui table). Not a notation difference, but each change above multiplies by it. → R6.

---

## 5. Recommendations

Costs are to published programs: canvas-protocol 0.9.0, ui-protocol 0.9.0, command-protocol, ui-backend-tui, ui-backend-webview, ui-backend-iup.

| | Recommendation | Verdict | Cost to published programs | Item |
|---|---|---|---|---|
| **R1** | **Keep the notation and the names.** `+` as separator, `Plus` and `Space`, UI Events names, strict parse with `key-chord-p`. No rename | keep (owner, 2026-12-25); the survey supports it | none | — |
| **R2** | Take one character above ASCII as the key | add; **done** in canvas-protocol 0.10.0 after the owner's yes (2026-12-25) | additive (errors become chords); changes one sealed test; ui-backend-tui starts to match such keys | [canvas-protocol#42](https://github.com/egao1980/canvas-protocol/issues/42) |
| **R3** | Sequences as a separate type, `key-sequence`: a list of chords, written with single spaces. `key-chord` stays one stroke and still refuses a space; attributes keep meaning alternatives | add | additive; ui-protocol, command-protocol and the binding backends take it in their own later slices | [canvas-protocol#43](https://github.com/egao1980/canvas-protocol/issues/43) |
| **R4** | A platform modifier `Mod` (Meta on Apple platforms, Ctrl elsewhere), kept unresolved in the chord and resolved by the view; accept `cmd`, `super`, `win`, `option` on input | add | additive, but every matcher (two page scripts, the tui) must resolve before comparing, or a `Mod` chord never fires | [canvas-protocol#44](https://github.com/egao1980/canvas-protocol/issues/44) |
| **R5** | A physical-key form `[KeyA]` with UI Events `code` names | add later, with raw key events on `drawing-view`; not before | additive; page scripts must compare `code` too; a terminal cannot bind it | [canvas-protocol#45](https://github.com/egao1980/canvas-protocol/issues/45) |
| **R6** | Chord test vectors as data (parse vectors, event vectors), run by every implementation; one chord function in the page instead of two | add, **before** R2–R5 | none to callers | [canvas-protocol#46](https://github.com/egao1980/canvas-protocol/issues/46) |
| **R7** | A view renders `aria-keyshortcuts` from the chord, `Ctrl` written `Control` | add | none | [ui-backend-webview#11](https://github.com/egao1980/ui-backend-webview/issues/11) |

**Not recommended** **(mine)**:

- **Renaming to another notation** (Emacs `C-x`, Zed `ctrl-x`, GTK `<Control>x`). Each would break every chord string in published programs and tests, and none handles its own separator key better than a name does.
- **Qt's meaning of `Ctrl` on a Mac.** It changes what `Ctrl+c` means in a terminal view and hides the platform from the program; `Mod` says it openly.
- **A permissive parser** (Zed and VS Code accept repeated modifiers, VS Code turns an unknown key into "unknown" silently). A chord that can never fire should fail where it is written.
- **Following ARIA's `Shift+5` advice.** See difference 6.

### Order **(mine)**

R6 first (it makes the rest cheap to check in every implementation), then R4 with the wire item below (a remote view is where it matters), R3 when command-protocol's O19 slice is contracted, R2 when the owner answers, R5 with raw key events.

---

## 6. What the wire and a remote view need

A view behind `ui-wire` (a browser page, a Flutter shell) owns the keyboard and knows the platform; the run owns the declarations. Item: [ui-wire#5](https://github.com/egao1980/ui-wire/issues/5).

The Flutter column is the author's reading of two API pages and of general knowledge of the framework (`HardwareKeyboard`, `defaultTargetPlatform`, HID usages); treat it as a starting list for whoever builds that view end, not as checked fact.

| Need | Browser view | Flutter view | Wire |
|------|--------------|--------------|------|
| Chord from an event | `KeyboardEvent.key` plus four flags; `" "` → `Space`, `"+"` → `Plus`, letters lower; skip `Dead`, `Process`, `Unidentified`, `isComposing` (what `canvas-keys.js` does) | `LogicalKeyboardKey`: a key with a character gives that character, the named constants map one-to-one to our names (`arrowUp` → `ArrowUp`, `space` → `Space`); `HardwareKeyboard` gives the modifier state; the event's `character` being absent during composition is the skip rule **(mine, unconfirmed on a primary page)** | nothing new: the chord string travels as today |
| `Mod` (R4) | resolve from the platform the browser reports | resolve from `defaultTargetPlatform` | the chord travels unresolved; the view reports its platform as a view fact |
| Which chords to stop | prevent the default action only for bound chords | return "handled" only for bound chords | the run tells the view the subscribed chords |
| Physical keys (R5), raw key events | `KeyboardEvent.code` | `PhysicalKeyboardKey` (USB HID usage; a table to `code` names is needed) | raw key events carry `key`, `code`, flags, `repeat`, composing; never only a chord |
| Sequences (R3) | prefix state and timeout live where the resolver is: the run (O19), with the view showing the pending prefix | the same | a pending-prefix notice from run to view, or the view runs the automaton from a table it was sent: to decide in R3's contract |
| Showing a chord | `⌘S` on a Mac, `Ctrl+S` elsewhere: the view's choice from the canonical chord | the same | none |
| Assistive technology | `aria-keyshortcuts` (R7) | `Semantics` has no shortcut field that I confirmed; a tooltip or label **(unconfirmed)** | none |

Tests for a view end in another language are R6's vectors, next to what [ui-wire#4](https://github.com/egao1980/ui-wire/issues/4) lists.

---

## Not confirmed

- **Emacs:** the manual on gnu.org did not answer (connection timed out); read instead were the manual's Texinfo sources and `lisp/keymap.el` in the emacs-mirror repository at `master`, so the Emacs version is whatever `master` was on 2026-12-25. `key-description` was read in `help.texi` only for its examples.
- **Zed:** the documentation page gives no list of named keys and does not say how the `-` key is written; `ctrl--` comes from the parser source (`keystroke.rs`, now in the `zed-industries/gpui` repository). Dead keys and IME are not covered by the page. Whether Zed's keymap loader checks key names after the parser was not read.
- **VS Code:** the page does not say how to bind the `+` key, does not mention `keyboard.dispatch`, and does not say how an invalid key is reported; `oem_plus` → `=` and `KeyCode.Unknown` come from `keyCodes.ts` and `keybindingParser.ts`. What the keybindings editor shows for an unknown key was not read.
- **Vim:** whether modifier order inside `<…>` matters, whether the names are case-insensitive, and how an invalid notation is treated were not on the page read (`intro.txt`, key-notation). `map.txt` was not read.
- **GTK:** `<Primary>` is not on the GTK 4 page; the keyval names `plus` and `space` were not on the page (only `minus`).
- **Qt:** how the parser tells the key in `Ctrl++` from a separator, and what an unparseable string gives.
- **Flutter:** only the `SingleActivator` and `LogicalKeyboardKey` API pages were read; the mapping notes in section 6 marked so are the author's.
- **Our side:** ui-backend-webview's Lisp side was not searched for `aria-keyshortcuts` (only its script and README). canvas-protocol and ui-protocol were read in lane worktrees, not in a checkout of `main`.

## Sources

- Emacs: [`lisp/keymap.el`](https://github.com/emacs-mirror/emacs/blob/master/lisp/keymap.el) (`key-valid-p`, `key-parse`, `keymap--check`); [`doc/lispref/keymaps.texi`](https://github.com/emacs-mirror/emacs/blob/master/doc/lispref/keymaps.texi) (Key Sequences, Changing Key Bindings); [`doc/lispref/help.texi`](https://github.com/emacs-mirror/emacs/blob/master/doc/lispref/help.texi) (Describing Characters); [`doc/emacs/custom.texi`](https://github.com/emacs-mirror/emacs/blob/master/doc/emacs/custom.texi) (Modifier Keys, Init Rebinding).
- Zed: [Key bindings](https://zed.dev/docs/key-bindings); [`crates/gpui/src/platform/keystroke.rs`](https://github.com/zed-industries/gpui/blob/main/crates/gpui/src/platform/keystroke.rs).
- VS Code: [Keyboard shortcuts](https://code.visualstudio.com/docs/configure/keybindings); [`keybindingParser.ts`](https://github.com/microsoft/vscode/blob/main/src/vs/base/common/keybindingParser.ts); [`keyCodes.ts`](https://github.com/microsoft/vscode/blob/main/src/vs/base/common/keyCodes.ts).
- Vim: [`intro.txt`, key-notation](https://vimhelp.org/intro.txt.html#key-notation).
- W3C: [UI Events KeyboardEvent key Values](https://www.w3.org/TR/uievents-key/) and [code Values](https://www.w3.org/TR/uievents-code/) (both Recommendations, 22 April 2025); [WAI-ARIA 1.2, `aria-keyshortcuts`](https://www.w3.org/TR/wai-aria-1.2/#aria-keyshortcuts).
- GTK 4: [`gtk_accelerator_parse`](https://docs.gtk.org/gtk4/func.accelerator_parse.html); [`gtk_shortcut_trigger_parse_string`](https://docs.gtk.org/gtk4/ctor.ShortcutTrigger.parse_string.html).
- Qt 6: [`QKeySequence`](https://doc.qt.io/qt-6/qkeysequence.html).
- Flutter: [`SingleActivator`](https://api.flutter.dev/flutter/widgets/SingleActivator-class.html); [`LogicalKeyboardKey`](https://api.flutter.dev/flutter/services/LogicalKeyboardKey-class.html).
- Ours: canvas-protocol `src/htmx.lisp` and `assets/canvas-keys.js`; ui-protocol `src/commands.lisp`, `src/nodes.lisp`; ui-backend-tui `src/backend.lisp`, `src/intents.lisp`, `src/judge.lisp`; ui-backend-webview `assets/ui-webview.js`; [canvas.md](../capabilities/canvas.md), [ui.md](../capabilities/ui.md), [command.md](../capabilities/command.md) (O19); [canvas-protocol#36](https://github.com/egao1980/canvas-protocol/issues/36).
