# Architecture Overview

All code lives in `Sources/main.swift`, split by `// MARK:` sections.

## Components

- **Model** — `Board` → `TaskSection` → `TaskItem` (recursive `children`). `FontStyle`, `NoteColor`, and `StickyLevel` are enums stored by raw value. `Board.style` builds a `NoteStyle` (font, size, italic, text color) that views read from the environment.
- **Store** — `ObservableObject` singleton. Loads `boards.json` on launch (moves an unreadable file aside as `boards-backup-<timestamp>.json` instead of overwriting it), saves 0.4 s after each change, and handles focus requests so a newly added row gets keyboard focus in the window where it was created (`editContext` is `"main"` or `"sticky"`).
- **Smart Sort** — `SmartSort.ordered` groups siblings whose titles match once numbers are masked and spaces/punctuation dropped (`baseName`, case-insensitive) and refills each group's slots in numeric order, so unrelated items never move. `Board.applySmartSort()` applies it to headings and tasks recursively; it runs at launch, when the setting is turned on, and when the cursor leaves a line (`BoardView` watches its focused line).
- **Text-editor keys** — AppKit text fields consume Backspace, arrows and Tab before SwiftUI `onKeyPress` sees them, so `AppDelegate.handleEditorKey` handles them in an `NSEvent` local monitor. `BoardView` owns one `FocusState` for all its lines and mirrors it into `Store.focusedLine`; the handler checks the field editor text matches that line, then uses `Board.lineOrder` / `insertLine` (Return) / `removeLine` / `indentTask` / `outdentTask` and moves focus with `Store.requestFocus`, which goes through `FocusCenter` so only `BoardView`s (not every row) observe it. `placeCaretAtEnd()` stops AppKit from selecting the whole line on focus. ↑/↓ carry the caret column (`CaretColumn`, with a remembered "sticky" column across consecutive moves), set on arrival by `placePendingCaret`. While the cursor is moving (`beginCursorMove`), further key events are held and re-posted with `NSApp.postEvent` once the field editor's delegate changes (or after ~0.3 s).
- **Rendering** — rows don't observe `Store`; `BoardView` measures its width in a background `GeometryReader` (rounded to 4 pt) so height-only resizes don't re-render rows; collapsed stickers keep their rows mounted at zero height; `StickyView` wraps `BoardView` in the Equatable `BoardHost` so a sticker only redraws when its own board changed. Smart Sort runs from `BoardView` when the focused line changes.
- **Views** — `BoardView` → `SectionView` → `TaskRow` (recursive through `AnyView`). `StickyView` wraps them in a sticker with an editable name and hover buttons. There is no main window. `TextFormat` converts a board to and from Markdown checklist text ([[contracts/text-format]]).
- **AppDelegate** — builds the main menu and the menu bar item. The main menu follows Apple's Stickies: File, Edit, Font, Color, Window, Help. Its board actions apply to the *active board*: the focused sticker, else the one focused last, else the first visible one. The Window and status menus are rebuilt on open (`menuNeedsUpdate`) to list every sticker, hidden or not. `validateMenuItem` sets the checkmarks; custom colors use the shared `NSColorPanel`. It subscribes to `store.$boards` and keeps one sticker window per board with `stickyVisible == true`.

## Sticker windows

- Titled, transparent-titlebar `NSWindow` with hidden traffic lights, so it can be resized natively and dragged by its background.
- Level per `StickyLevel`: desktop icon level + 1 (behind normal windows, on all Spaces), `.normal`, or `.floating`.
- Frame is remembered per board via `setFrameAutosaveName("Sticky-<board id>")`.
- Closing a sticker window sets `stickyVisible = false` on its board.
- The hosting view accepts the first mouse click, and the (empty) title bar container is hidden so it never covers the header controls.
- A Dock click (reopen) brings open stickers forward; if all are hidden it shows only the one used last (`Reopen.stickerToShow`). Reopens within 1.5 s of hiding a sticker are ignored: hiding the last sticker itself triggers a reopen from macOS.

## Related

- [[contracts/text-format]]

- [[architecture/README]]
- [[contracts/boards-json]]
- [[decisions/0002-native-sticker-windows]]
