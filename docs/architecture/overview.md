# Architecture Overview

All code lives in `Sources/main.swift`, split by `// MARK:` sections.

## Components

- **Model** — `Board` → `TaskSection` → `TaskItem` (recursive `children`). `FontStyle`, `NoteColor`, and `StickyLevel` are enums stored by raw value. `Board.style` builds a `NoteStyle` (font, size, italic, text color) that views read from the environment.
- **Store** — `ObservableObject` singleton. Loads `boards.json` on launch (moves an unreadable file aside as `boards-backup-<timestamp>.json` instead of overwriting it), saves 0.4 s after each change, and handles focus requests so a newly added row gets keyboard focus in the window where it was created (`editContext` is `"main"` or `"sticky"`).
- **Smart Sort** — `SmartSort.ordered` groups siblings whose titles match once numbers are masked (`baseName`, case-insensitive) and refills each group's slots in numeric order, so unrelated items never move. `Board.applySmartSort()` applies it to headings and tasks recursively; it runs when the setting is turned on and, through the `resort` environment action, when a title field loses focus.
- **Line navigation** — `BoardView` builds `LineNavigator` (headings and visible tasks in reading order) into the environment. Rows use `onKeyPress` for ↑/↓, Delete on an empty line, and Tab / Shift-Tab (`indent` / `onOutdent`). Focus moves through `Store.requestFocus`; `placeCaretAtEnd()` stops AppKit from selecting the whole line on focus.
- **Views** — `BoardView` → `SectionView` → `TaskRow` (recursive through `AnyView`). `StickyView` wraps them in a sticker with an editable name and hover buttons. There is no main window. `TextFormat` converts a board to and from Markdown checklist text ([[contracts/text-format]]).
- **AppDelegate** — builds the main menu and the menu bar item. The main menu follows Apple's Stickies: File, Edit, Font, Color, Window, Help. Its board actions apply to the *active board*: the focused sticker, else the one focused last, else the first visible one. The Window and status menus are rebuilt on open (`menuNeedsUpdate`) to list every sticker, hidden or not. A Dock click shows all stickers. `validateMenuItem` sets the checkmarks; custom colors use the shared `NSColorPanel`. It subscribes to `store.$boards` and keeps one sticker window per board with `stickyVisible == true`.

## Sticker windows

- Titled, transparent-titlebar `NSWindow` with hidden traffic lights, so it can be resized natively and dragged by its background.
- Level per `StickyLevel`: desktop icon level + 1 (behind normal windows, on all Spaces), `.normal`, or `.floating`.
- Frame is remembered per board via `setFrameAutosaveName("Sticky-<board id>")`.
- Closing a sticker window sets `stickyVisible = false` on its board.

## Related

- [[contracts/text-format]]

- [[architecture/README]]
- [[contracts/boards-json]]
- [[decisions/0002-native-sticker-windows]]
