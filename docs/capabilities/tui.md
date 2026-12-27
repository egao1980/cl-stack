# tui-protocol (P2) — terminal user interfaces

**Issues:** [#274](https://github.com/egao1980/cl-stack/issues/274) for this brief, and [#264](https://github.com/egao1980/cl-stack/issues/264) for the terminal layer.
**Current (2026-12-27):** `tui-protocol` **0.11.0**, `tui-backend-terminal` **0.3.0**, `tui-backend-tty` **0.2.1**.  
**Status:** the brief is a **draft**. Wave 1 shipped: [`tui-protocol`](https://github.com/egao1980/tui-protocol) 0.1.0 (`stack-tui`: init / update / view over a cell canvas) and [`tui-backend-terminal`](https://github.com/egao1980/tui-backend-terminal) 0.1.0 (headless, on any `terminal-protocol` emulator: `make-headless-tui`, `tui-type`, `tui-press`, `tui-wait-for`). There is no cookbook yet, so see the repo READMEs. The H1b widgets contract is locked (section below). The H1c markdown and diff rendering brief is [tui-markdown.md](tui-markdown.md), and its contract is locked in [`tui-markdown`](https://github.com/egao1980/tui-markdown).

tui-protocol is a CLOS protocol for full-screen terminal programs. The program is a model with `update` and `view` (the Elm architecture, as in bubbletea and [cl-tuition](https://github.com/atgreen/cl-tuition)). `view` returns a **canvas**: a grid of [`terminal-protocol`](terminal.md) cells and styles. A renderer diffs successive canvases into minimal VT output. An input decoder turns the terminal's bytes into key, mouse, paste, focus and resize messages.

Backends are the terminals the program runs on:

| Backend | Terminal | Use |
|---------|----------|-----|
| `tui-backend-terminal` | A `terminal-protocol` emulator (ghostty or pure Lisp), headless | Tests, agents, embedding a TUI in another program, recordings |
| `tui-backend-tty` | The real controlling terminal: raw mode, `SIGWINCH`; Windows console VT mode | Interactive programs |

The headless backend makes the stack check itself. The renderer's VT output goes through a real emulator, and the emulator's snapshot must equal the canvas the program drew. Input is checked the same way: every byte sequence `encode-key` / `encode-mouse` produce must decode back to the same event.

This supersedes `ag-ui-backend-tui`'s "no `tui-protocol`" note. That repo's tuition painter stays, and a `tui-protocol` painter can sit beside it.

---

## Prior art (intersection, not a clone)

| Source | Took | Left |
|--------|------|------|
| bubbletea / cl-tuition | `init` / `update` / `view`, messages, commands (`tick`, `quit`, async work) | String-concatenation views (we draw on a cell grid) |
| ratatui / tui-rs | Cell buffer + diff rendering, rectangles, layout constraints | Its widget zoo in wave 1 |
| notcurses / crossterm | Input decoding (CSI-u, SGR mouse, bracketed paste), raw-mode handling, synchronized output (DEC 2026) | Planes and multimedia |
| `terminal-protocol` | `cell`, `style`, `rgb`, key names, mode names | — |

---

## Locked decisions (proposed)

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Program shape** | Generic functions `tui-init`, `tui-update (program model message) → (values model command)` and `tui-view (program model) → canvas` | Pure functions, easy to test |
| **Drawing** | A `canvas` of `terminal-protocol:cell`s. `draw-text` / `fill-rect` / `draw-box` / sub-canvas regions work with styles, wide characters and graphemes. | One cell model across the stack |
| **Rendering** | Diff the previous canvas against the next, emit the minimal CUP/SGR/text, and wrap the frame in synchronized output (DEC 2026) when the terminal supports it | Flicker-free over slow links |
| **Input** | A pure-Lisp decoder for the bytes a terminal sends: legacy and xterm-modified keys, SS3, CSI-u (Kitty keyboard), SGR / X10 mouse, bracketed paste, focus in/out | The inverse of `encode-key`; round-trips are the test |
| **Messages** | `key-message` (key name, text, modifiers, action), `mouse-message`, `paste-message`, `focus-message`, `resize-message`, `tick-message`, plus user messages sent with `tui-send` | Key names are `terminal-protocol`'s W3C names |
| **Commands** | `:quit`, `(tick seconds)`, `(batch …)`, `(task function)`, where the function runs off the UI thread and its result comes back as a message | As in bubbletea. No callbacks into the view |
| **Loop** | `run-tui (program &key backend)` owns its thread. The backend supplies bytes in, bytes out, size, and modes on start and stop (alt screen, cursor, mouse, bracketed paste). | The backend is only the transport |
| **Errors** | `tui-error` → `tui-backend-error`. A condition in `tui-update` restores the terminal before it propagates | A crash must not leave the tty in raw mode |

---

## Repo layout

| Repo / system | Role |
|---------------|------|
| [`tui-protocol`](https://github.com/egao1980/tui-protocol) (`stack-tui`) | Program GFs, messages, commands, canvas, renderer (diff → VT), input decoder, `run-tui` |
| `tui-protocol/widgets` (`stack-tui-widgets`, same repo) | Widget protocol, styled runs, text-input, viewport, select-list, confirm-dialog, spinner, status-line (H1b, locked below) |
| [`tui-backend-terminal`](https://github.com/egao1980/tui-backend-terminal) | Headless backend on any `terminal-protocol` backend: `make-headless-tui`, `tui-press`, `tui-screen`, `tui-snapshot` |
| [`tui-markdown`](https://github.com/egao1980/tui-markdown) (`stack-tui-md`) | Markdown (streaming CommonMark subset) and diff renderers emitting styled runs (H1c, [tui-markdown.md](tui-markdown.md)) |
| [`tui-backend-tty`](https://github.com/egao1980/tui-backend-tty) | Real terminal: termios raw mode + `SIGWINCH` (Unix), console VT mode (Windows), CFFI into libc / kernel32 (locked below) |

---

## `tui-backend-tty` (locked)

Contract: [`egao1980/tui-backend-tty`](https://github.com/egao1980/tui-backend-tty). It is a skeleton plus the tests that define it (harness plan H1).

### Natives: CFFI into the system libraries (no C shim)

The C shim proposed earlier is dropped. The backend calls libc (Unix) and kernel32 (Windows) through CFFI. The package is source-only: no Zig build, no `:cl-repo` overlays, no `asdf-native`, no cffi-grovel.

Why this has less build risk:

- **Nothing to cross-build or publish per platform.** A shim needs `natives.yml`, four overlays (linux amd64/arm64, darwin arm64, windows amd64), `publish-native-package` and an ABI check. The canned `test-system.yml` / `publish-source.yml` cover the source-only package.
- **No struct layouts.** `struct termios` differs (60 bytes on glibc, 72 on macOS, with different flag values). The backend never reads it: it is an opaque buffer of at least 256 bytes passed to `tcgetattr`, copied, passed to `cfmakeraw` and then `tcsetattr`. `cfmakeraw` exists in glibc, musl and macOS libc.
- **Few constants, all ABI-stable.**

  | Constant | Linux (amd64, arm64) | macOS |
  |----------|----------------------|-------|
  | `TIOCGWINSZ` | `#x5413` | `#x40087468` |
  | `SIGWINCH` | 28 | 28 |
  | `TCSANOW` | 0 | 0 |

  `struct winsize` is four `unsigned short`s (`ws_row`, `ws_col`, …) on both. The Linux values were checked against zig's glibc headers and the macOS ones on macOS 26.
- **The Windows console ABI is fixed:** `CONSOLE_SCREEN_BUFFER_INFO` (22 bytes), `INPUT_RECORD` (20 bytes; `KEY_EVENT_RECORD` holds `bKeyDown`, repeat, vk, scan, `UnicodeChar`, control state).
- **cffi-grovel is rejected** because it needs a C toolchain on the consumer's machine.

### Unix

| Step | Calls |
|------|-------|
| Terminal check | `isatty(input)` first, then `isatty(output)`. A non-terminal signals `tty-not-a-terminal` (`:stream` `:input` / `:output`) before any state changes. |
| Raw mode | Save the termios buffer, then `cfmakeraw` on a copy and `tcsetattr(TCSANOW)`. That gives `-icanon -echo -isig -iexten -opost`, `cs8`, `VMIN=1 VTIME=0`. The renderer positions with CUP, so `-opost` is safe. |
| Size | `ioctl(output, TIOCGWINSZ)` on every `backend-size` call |
| Resize | A `SIGWINCH` handler through the implementation's signal API (SBCL `sb-sys:enable-interrupt sb-unix:sigwinch`). It only sets a flag and wakes the reader. The previous handler is put back on stop. Implementations without a signal API read in slices of 100 ms or less and compare sizes. |
| Read | Wait on the input fd (select(2) on macOS, where poll rejects ttys; SBCL `sb-sys:wait-until-fd-usable` is fine), then `read(2)` up to 4096 bytes. Returns octets, an empty vector on timeout or when a resize woke the wait, and `NIL` at EOF. `EINTR` returns empty. |
| Write | `write(2)` on the output fd until every octet is written, retrying on `EINTR`. No Lisp streams. |

### Windows (10 1809+)

| Step | Calls |
|------|-------|
| Handles | `GetStdHandle(STD_INPUT_HANDLE / STD_OUTPUT_HANDLE)`. When a handle is NULL or `INVALID_HANDLE_VALUE` (as under ConPTY with `STARTF_USESTDHANDLES`), open `CONIN$` / `CONOUT$`. A redirected handle (pipe, file, NUL) fails `GetConsoleMode`, and that signals `tty-not-a-terminal`. |
| Raw mode | Save both console modes and `GetConsoleCP` / `GetConsoleOutputCP`. Input mode: clear `ENABLE_LINE_INPUT` `#x2`, `ENABLE_ECHO_INPUT` `#x4` and `ENABLE_PROCESSED_INPUT` `#x1`; set `ENABLE_VIRTUAL_TERMINAL_INPUT` `#x200` and `ENABLE_WINDOW_INPUT` `#x8`. Output mode: set `ENABLE_VIRTUAL_TERMINAL_PROCESSING` `#x4` and `DISABLE_NEWLINE_AUTO_RETURN` `#x8`. Both code pages become 65001. If VT processing is refused, signal `tty-system-error` (pre-1809). |
| Size | `GetConsoleScreenBufferInfo`, from `srWindow` (not `dwSize`) |
| Read | `WaitForSingleObject(input, timeout)`, then `ReadConsoleInputW`. Key-down `UnicodeChar`s, which carry the VT sequences, are UTF-8 encoded; so is the `UnicodeChar` of an Alt release, where the console puts a character that no key gives (an emoji, one surrogate at a time; 0.2.1). `WINDOW_BUFFER_SIZE_EVENT` returns empty, so the loop rereads the size. `ReadFile` is not used: it blocks when only non-key records are queued. |
| Write | `WriteFile` on the output handle until every octet is written |

### Restore, resize, errors

- **Restore on any condition.** `run-tui` already calls `backend-stop` in its `unwind-protect`. `backend-stop` restores the saved termios bytes or console modes and code pages exactly. It is idempotent and a no-op when start failed or never ran.
- **Restore on exit.** `backend-start` registers an implementation exit hook (SBCL `sb-ext:*exit-hooks*`) and `backend-stop` removes it. The hook covers an exit that does not unwind `run-tui`'s frame, such as `exit` from another thread. An uncaught error under `--disable-debugger` and SBCL's default `SIGTERM` both unwind and so restore. `SIGKILL` cannot be covered.
- **Resize is a `resize-message`.** The backend wakes `backend-read`. `run-tui` compares `backend-size` after each read and sends `resize-message`. The protocol does not change.
- **Not a tty.** `tty-not-a-terminal` (a `tui-backend-error`) is signalled from `backend-start`, so it propagates out of `run-tui`. `tty-available-p` lets callers pick the headless backend first. No restart is offered: the recovery (choosing another backend) belongs to the caller.
- **OS call failures** signal `tty-system-error` with `:operation` (`:tcsetattr`, `:set-console-mode`, …) and `:code` (errno / `GetLastError`).
- **Out of scope for now:** `SIGTSTP` / `SIGCONT`. Ctrl-Z arrives as a byte, because `-isig`.

### Surface

`tty-backend`, `make-tty-backend &key input output`, `tty-backend-input`, `tty-backend-output`, `tty-backend-active-p`, `tty-available-p`, `tty-not-a-terminal` (`tty-not-a-terminal-stream`), `tty-system-error` (`tty-system-error-operation`, `tty-system-error-code`).

### Tests (CI, no real terminal)

Each test starts a child SBCL (same runtime and core, the source registry of the parent's loaded systems). The child runs `tests/child.lisp` on a pty from `pty-backend-native`: forkpty-style on Linux and macOS, ConPTY on Windows. The terminal state is read with an oracle the backend does not control: `stty -g` / `stty -a` on Unix, `GetConsoleMode` on `CONIN$` / `CONOUT$` on Windows. The checks:

- raw while running, restored exactly on `:quit`
- the first frame reaches the terminal
- a key arrives as a `key-message`
- `pty-resize` gives a `resize-message` and a redraw at the new size
- an error in `tui-update` is restored before the caller's handler runs
- stdin from the null device signals `tty-not-a-terminal :stream :input`
- an uncaught crash that kills the process leaves `stty -g` unchanged. This one runs under `sh` and is **Unix only**.

---

## H1b — widgets, locked

Contract: the system `tui-protocol/widgets` (package `tui-protocol/widgets`, nickname `stack-tui-widgets`) in [`egao1980/tui-protocol`](https://github.com/egao1980/tui-protocol) 0.2.0, branch `agent/tui-widgets-h1b-2da5`. It is stubs plus the Rove tests that define it (`tui-protocol/widgets/tests`, run by `tui-protocol`'s test-op). This is harness plan track H, row H1. The docstrings and file headers in `widgets/` carry the key tables and the exact layout rules. This section is the summary.

### Shape

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Protocol** | A `widget` class with three GFs: `widget-init (w) → command`, `widget-update (w message) → (values w command event)`, `widget-view (w canvas)`. Not the program GFs. | A program has a separate model. A widget is its own model, so a parent keeps a widget in its model and forwards messages to it. |
| **State** | `widget-update` changes the widget in place and returns it. Callers use the returned value | Idiomatic CLOS. Immutable copies of a text buffer per key buy nothing |
| **Results** | The third value is a `widget-event` struct or NIL: `submit-event` (text), `cancel-event`, `edit-event` (text, for the external editor), `select-event` (index, item), `confirm-event` (choice, feedback). `widget-event-widget` names the source. | The parent reacts synchronously, with no user messages through the loop |
| **Size** | `widget-view` records the canvas size as `widget-width` / `widget-height` (initargs before the first draw). Paging and follow-tail use the last size. | `run-tui` sends no resize at start. The canvas is the layout |
| **Focus** | `widget-focused-p`. An unfocused widget ignores key and paste messages and draws no cursor. Key `:release` is ignored everywhere. | One focus rule for every widget |
| **Cursor** | The cursor cell gets the inverse attribute added (both cells of a wide character). There is no hardware cursor in H1b. | No renderer change, and snapshots can see it |
| **One-widget program** | `make-widget-program widget &key quit-on` is a tui-protocol program whose model is the widget. `widget-program-events` returns the events (oldest first, thread-safe). The program quits on an event of a `quit-on` type. | Tests and one-widget tools run on `run-tui` / the headless driver as they are |
| **Errors** | No new conditions. Bad arguments signal `type-error` (`check-type`). A completion function's errors propagate. | Nothing to recover from inside a widget |

### Styled text runs

`text-run text &key style bold dim italic underline inverse foreground background` makes a run (`text-run-text`, `text-run-style`, a `tp:style`). A line is a list of runs, and a string stands for one default run (`as-runs`). The helpers are `runs-string`, `runs-width` (TP widths), `draw-runs canvas x y runs`, `truncate-runs runs width &key (ellipsis "…")` and `wrap-runs runs width`. `wrap-runs` follows these rules:

1. Newlines split hard lines.
2. A line breaks at the last space whose non-empty prefix fits, and that one space is dropped.
3. Without such a space, the break falls after the longest run of whole characters that fits. A combining mark stays with its base, a wide character moves down whole, and a line holds at least one character.
4. Runs are split, never merged.

This is the interface a later markdown / diff renderer emits. There is no markdown parser in H1b.

### Widgets

| Widget | Keys and behaviour (summary) | View |
|--------|------------------------------|------|
| `text-input` | A multi-line buffer. The cursor (row, char col) sits on cluster boundaries (base + combining marks), and `text-input-cursor-column` is the display column. **Submit and newline:** Enter submits. Empty text submits nothing, and after `\` Enter becomes a newline. Alt/Shift/Ctrl+Enter and Ctrl+J insert a newline (legacy terminals send Shift+Enter as plain Enter). **Moving and editing:** Left/Right, Ctrl/Alt+Left/Right and Alt+B/F by word, Home/End and Ctrl+A/E, Backspace/Delete joining lines, Ctrl+K/U/W. Up/Down move a line (same display column, snapped left). **History:** on the first/last row Up/Down browse history. The draft is saved and restored, any edit ends browsing, and submit appends unless it equals the newest. **Paste** is one insert: CRLF/CR becomes LF, Tab becomes 4 spaces, and other controls are dropped. **Other keys:** Ctrl+G gives an `edit-event`. Escape closes the menu, else it gives a `cancel-event`. | The prompt is on the first row and the other rows are indented by its width. Each line wraps by cells. With a completion menu, `> ` / `  ` rows follow the text (at most `completion-max-items`, H − 1). When the text is taller than the canvas, the window is `clamp(cursor-row − R + 1, 0, rows − R)`. The placeholder is faint. |
| completion hook | `:completion-function` (token → candidate strings). The token is the text after the last space/tab before the cursor. Typed text whose token starts with a trigger (`:completion-triggers`, default `("@")`) opens the menu. While it is open, each edit re-queries once, and NIL closes it. Up/Down wrap, Tab/Enter accept (replacing the token), and Escape or cursor motion closes it. Tab when closed completes one candidate at once or opens the menu for several. | — |
| `viewport` | Takes `:lines`, `:wrap` (default T) and `:follow`. Scrolling: Up/Down 1 row, PgUp/PgDn one height, Home/End, mouse wheel 3 rows. After a scroll, `follow-p` = at bottom. Functions: `viewport-append` (strings split at newlines), `viewport-append-text` (streams onto the last line), `viewport-offset` (setf clamps), `viewport-row-count`, `viewport-max-offset`, `viewport-at-bottom-p`. While following, appends, replacements and new sizes keep the tail. | Visual rows `[offset, offset + H)`, no scrollbar |
| `select-list` | Takes `:items`, `:label-function` and `:selected`. Up/Down clamp, and there are Home/End and PgUp/PgDn. Enter gives a `select-event` (not when the list is empty). Escape gives a `cancel-event`. | `> ` (bold) / `  ` and the label cut to W − 2. The window is `clamp(sel − H + 1, 0, n − H)` |
| `confirm-dialog` | A permission prompt. Takes `:choices` (default allow once / always allow / deny), `:feedback-choice` (default `:deny`, NIL for none), `:title` and `:message`. Keys: Up/Down, digits 1–9, Enter. The feedback choice opens a `text-input`, where Enter gives `confirm-event :deny "text"` (empty allowed) and Escape goes back. Other choices give a `confirm-event` with feedback NIL. Escape gives a `cancel-event`. | `draw-box` with the title. The message is wrapped at W − 4 from row 1. Then come a blank row and the `> N. label` rows. In feedback mode the prompt line follows, then the input |
| `spinner` | Takes `:frames` (default 10 braille), `:interval` 0.1, `:label` and `:active`. `widget-init` returns `(tick interval)`. Each tick advances and re-arms. An inactive spinner ignores ticks, so the chain ends. `spinner-start` returns the tick command. The other function is `spinner-stop`. | `frame label`. An inactive spinner draws nothing |
| `status-line` | Takes `:left`, `:right` (strings or runs) and `:style`. It ignores messages. | Row 0 is filled with the style. The right part is right-aligned. The left part is cut with `…` to W − RW − 1, and the right part is dropped when RW + 2 > W |

### Tests (the contract)

- **Model level:** messages built by hand, `widget-update`, then `widget-view` on a fixed canvas. The checks are exact `canvas-lines`, cell styles (bold / faint / inverse cursor cells) and accessor state.
- **End to end:** a `widget-program` on `tui-backend-terminal`'s headless driver with the pure-Lisp emulator. Keys, text and paste go through the emulator's encoders and the decoder. The checks are exact `tui-screen` snapshots (a wide character is one string character and a combining mark follows its base, as the emulator reports them) plus the final model and the recorded events.
- 79 deftests (≈450 assertions). Before implementation, the old 19 tui-protocol tests pass, and 2 widget tests pass: the `boxed` helper checked against `draw-box`, and `status-line` ignoring messages, which the protocol default already gives. The other 77 fail.

### Deferred

- Running the external editor (suspending the tty is `tui-backend-tty`'s job). H1b only emits `edit-event`.
- The markdown / diff renderers, which emit runs: H1c, [tui-markdown.md](tui-markdown.md).
- Sticky goal column, kill ring, mouse in `text-input`.
- Layout helpers.

## Control characters (tui-protocol 0.4.0, #4)

A control in a cell makes the terminal act instead of draw: screen and canvas disagree, and text can inject escape sequences. Since 0.4.0 no control reaches the terminal.

- Tab: blank cells up to the next tab stop, a multiple of `canvas-tab-width` (`make-canvas … :tab-width`, default 8) from the canvas's left edge; a sub-canvas keeps the width.
- Other C0, DEL, C1 (ESC, CR, BS, NEL, CSI, …): `+control-replacement+` (U+FFFD), one narrow cell. Combining marks after it join it.
- Applied in `draw-text`, `fill-rect` (tab → blank cell), `(setf canvas-cell)`, and again by the renderer on cell text and OSC 8 targets.
- The class → action table is the policy-protocol policy `*control-char-policy*` (action `"draw"`, resource the class; fails closed). `control-char-class`, `control-char-action`, `control-class-decision` (for `policy-explain`).

```lisp
(let ((c (stack-tui:make-canvas 20 1)))
  (stack-tui:draw-text c 0 0 (format nil "a~Cb~C[31m" #\Tab #\Esc))
  (stack-tui:canvas-lines c))   ; → ("a       b�[31m")
```

Demo: [cl-stack-demos `harness/tui-controls/`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/tui-controls).

## Since 0.5.0 (0.5.0 to 0.11.0)

The loop:

- `(suspend fn)` is a command: the terminal is given back, `fn` runs (an editor, a pager), the terminal is taken again and drawn in full. A non-NIL value comes back as a message.
- `(tui-end program model reason)` is called once when `run-tui` is over, after the terminal was given back. `reason` is `:quit`, `:input-end` or `:error`.
- `tui-send` wakes the loop through `(backend-wake backend)`. The default does nothing and the loop polls every 50 ms; `tui-backend-tty` and `tui-backend-terminal` implement it since 0.2.0 (below).
- `(tick seconds :id id)` and `tick-message-id`. A spinner or progress bar answers only ticks of its own.
- An error in a `task` function is signalled by `run-tui`, like one in `tui-update`.
- A frame is drawn after messages. A model that another thread changes needs a `tui-send`, one that shows time a `tick`.
- Malformed UTF-8 becomes U+FFFD; no input ends the program.
- 0.11.0: an error that nobody handles is reported on the normal screen. `run-tui` gives the terminal back before the debugger, or the message of a process that ends, is printed ([#36](https://github.com/egao1980/tui-protocol/issues/36)).
- `run-tui` logs through log-protocol: start, end, suspend and resume at `:debug`, a failed terminal reset at `:error`, never typed text. The default log goes to standard error, which is the screen: log to a file while a TUI runs, or give `tui-backend-tty` a `:stderr` file (below).

The widgets:

- `runs-width`, `wrap-runs` and `truncate-runs` count a tab as it is drawn (`:column`, `:tab-width`). `wrap-runs … :words nil` breaks by cells only. `expand-tabs` turns tabs into spaces.
- 0.9.0: `text-input` has a selection and undo. `(text-input-selection input)` → the anchor and the caret as character indices, `(text-input-select input anchor &optional caret)` sets them, `text-input-undo` and `text-input-redo`. Shift with a motion key selects; text, a paste and `text-input-insert` go in place of the selection. Ctrl+Z undoes, Ctrl+Y and Ctrl+Shift+Z redo.
- 0.10.0: `(key-message-char message)` is the character of a key whose chord types no text, such as Ctrl+é. `key-message-text` stays `NIL` for it, so a field does not take it ([#32](https://github.com/egao1980/tui-protocol/issues/32)).
- 0.12.0: with the system `tui-protocol/graphemes` loaded (it brings `cl-stack-unicode`, 38 MB of ICU), `text-input`, wrapping and cutting take a grapheme cluster as one character: a skin tone, a family, a flag ([#38](https://github.com/egao1980/tui-protocol/issues/38)). Without a Unicode backend a character is a letter with its combining marks. A cluster is as wide as its parts together, as a terminal without mode 2027 draws it.
- `text-input-refresh-completion` asks the completion function again, for candidates that arrive late.
- Tables: a footer per column, `:ratio` widths, `:vertical` alignment, `:row-styles`, cells of styled runs.
- `format-meter` and progress bars take tqdm's `bar_format` as `:bar-format`. A wrong field signals `meter-format-error` with the restart `use-value`.

```lisp
(defmethod stack-tui:tui-update ((p notes) model (message stack-tui:key-message))
  (if (equal (stack-tui:key-message-text message) "e")
      (values model (stack-tui:suspend (lambda () (edit-file "note.txt"))))
      (values model nil)))
```

Demo with a video: [cl-stack-demos `harness/tui-loop/`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/tui-loop).

---

## Backends since 0.2.0

`tui-backend-tty` and `tui-backend-terminal` 0.2.0 (both need `tui-protocol` 0.5.0 or later).

- **Wakes.** Both implement `backend-wake`: it ends the running `backend-read` or the next one, so a `tui-send` or a finished `task` is handled at once. It never blocks, a wake while the backend is stopped is kept, and whatever read returns first uses it up. On a tty: a pipe next to the input in `select(2)` (Unix), an event next to the console handle in `WaitForMultipleObjects` (Windows). Median from `tui-send` to `tui-update`: about 30 ms before, 0.1 to 0.2 ms after.
- **Size without a backend.** `(tui-backend-tty:terminal-size &key output)` returns columns and rows, or `NIL` when the output is no terminal or does not know its size.
- **Native standard error.** `(make-tty-backend :stderr file)` sends the process's standard error to `file` while the backend runs, so that a native library or a child process cannot write over the screen. Off by default. It is put back by `backend-stop`, after an error and by the exit hook. A new file is readable by its owner only. A file that does not open signals `tty-stderr-error` before the terminal is touched; the restart `continue` starts without it. On Windows a library with its own statically linked C runtime keeps its own descriptor 2.

`tui-backend-terminal` 0.3.0:

- **A loop of your own.** `(open-headless-tui &key cols rows terminal-backend)` answers a `headless-tui` without a program. Run the loop yourself, on any thread, with `(headless-tui-backend tui)` as its backend: `run-tui`, or `run-ui` of ui-protocol. `tui-press`, `tui-type`, `tui-screen`, `tui-wait-for` and the rest work on it; input given before the loop starts is kept for it.
- `(tui-hang-up tui)` ends the input, as a terminal that is closed does. It does not wait; `tui-stop` also waits for the end of the loop and closes the emulator.
- The final model and an error of the program go to whoever called the loop; `tui-stop` and `tui-result` answer `NIL` for such a terminal.

Demo: [cl-stack-demos `harness/tui-wake/`](https://github.com/egao1980/cl-stack-demos/tree/main/harness/tui-wake).

## Protocol surface (sketch)

```lisp
;;; Program
(defgeneric tui-init (program))                        ; → (values model command)
(defgeneric tui-update (program model message))        ; → (values model command)
(defgeneric tui-view (program model))                  ; → canvas
(defun run-tui (program &key backend alt-screen mouse)) ; → final model

;;; Canvas
(defun make-canvas (cols rows &key tab-width))
(defun draw-text (canvas x y string &key style clip))  ; → x after the text (wide chars count 2)
(defun fill-rect (canvas x y w h &key char style))
(defun draw-box (canvas x y w h &key style title))
(defun sub-canvas (canvas x y w h))                     ; view into a region, clipped

;;; Rendering and input (pure, usable without a backend)
(defun render-diff (old new &key synchronized))        ; → octets
(defun make-input-decoder ())
(defun decode-input (decoder octets))                  ; → messages; holds partial sequences

;;; Backend
(defclass tui-backend () ())
(defgeneric backend-start (backend &key alt-screen mouse))  ; → (values cols rows)
(defgeneric backend-stop (backend))
(defgeneric backend-read (backend &key timeout))       ; → octets | empty | NIL
(defgeneric backend-write (backend octets))
(defgeneric backend-size (backend))
```

---

## Non-goals (wave 1)

- Widgets beyond the H1b set (text-input, viewport, select-list, confirm-dialog, spinner, status-line). Tables, trees, tabs and forms can grow later on the same protocol.
- Layout engines (flexbox / constraints), which are P1
- Images in TUIs (Kitty graphics through the canvas), which is P1 once `image-protocol` lands

---

## Implementation tasks

- [ ] Brief lock (this doc)
- [ ] `tui-protocol`: canvas, renderer, input decoder, loop, messages, commands + Rove
- [ ] `tui-backend-terminal`: headless driver on `terminal-protocol`; canvas ⇄ emulator snapshot and `encode-*` ⇄ decoder round-trips on both terminal backends
- [x] `tui-backend-tty` contract locked (below): repo, stubs, pty tests
- [ ] `tui-backend-tty` implementation (CFFI raw mode / console mode) passing its pty tests
- [x] H1b widgets contract locked (above): `tui-protocol/widgets` stubs + Rove tests
- [ ] H1b widgets implementation passing `tui-protocol/widgets/tests`
- [x] H1c markdown / diff rendering contract locked: [tui-markdown.md](tui-markdown.md)
- [ ] H1c implementation passing `tui-markdown/tests`
- [ ] Cookbook `cookbooks/tui.md`
