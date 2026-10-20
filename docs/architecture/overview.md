# Architecture Overview

All code lives in `Sources/main.swift`, split by `// MARK:` sections.

## Components

- **Model** — `Board` → `TaskSection` → `TaskItem` (recursive `children`). `FontStyle`, `NoteColor`, and `StickyLevel` are enums stored by raw value. `Board.style` builds a `NoteStyle` (font, size, italic, text color) that views read from the environment.
- **Store** — `ObservableObject` singleton. Loads `boards.json` on launch (moves an unreadable file aside as `boards-backup-<timestamp>.json` instead of overwriting it), saves 0.4 s after each change, and handles focus requests so a newly added row gets keyboard focus in the window where it was created (`editContext` is `"main"` or `"sticky"`).
- **Views** — `BoardView` → `SectionView` → `TaskRow` (recursive through `AnyView`). The same views render in the main window (`BoardEditor`) and in stickers (`StickyView`).
- **AppDelegate** — builds the main menu, the menu bar item, and the main window. The main menu follows Apple's Stickies: File, Edit, Font, Color, Window, Help. Its board actions apply to the *active board*: the focused sticker, else the board selected in the main window, else the last one focused. `validateMenuItem` sets the checkmarks; custom colors use the shared `NSColorPanel`. It subscribes to `store.$boards` and keeps one sticker window per board with `stickyVisible == true`.

## Sticker windows

- Titled, transparent-titlebar `NSWindow` with hidden traffic lights, so it can be resized natively and dragged by its background.
- Level per `StickyLevel`: desktop icon level + 1 (behind normal windows, on all Spaces), `.normal`, or `.floating`.
- Frame is remembered per board via `setFrameAutosaveName("Sticky-<board id>")`.
- Closing a sticker window sets `stickyVisible = false` on its board.

## Related

- [[architecture/README]]
- [[contracts/boards-json]]
- [[decisions/0002-native-sticker-windows]]
