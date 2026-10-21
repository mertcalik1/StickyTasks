# PROGRESS

## Current Truth

- Project: `StickyTasks`
- Purpose: macOS sticky-note checklist app for course and project tasks. Stickers only — no main window.
- Branch: `main`
- Runtime/stack: Swift (AppKit + SwiftUI), macOS 14+, built with `swiftc` via `build.sh`.
- Current architecture summary: single-file app (`Sources/main.swift`). A `Store` holds boards and saves them to JSON; an `AppDelegate` owns one sticker window per visible board, the Stickies-style menu bar, and a menu bar (status) item. See [[architecture/overview]].
- Code validation: `./test.sh` (command-line tests) and `./build.sh`; testing is done from the terminal, not by driving the UI.
- Docs-only validation: Review Markdown files, links, and wikilinks.
- Secret/link checks: Check that no real tokens, passwords, private keys, production hostnames, or private config values are present.

## Active Follow-ups

- UI-only behavior (focus, scrolling, window levels) is not covered by `./test.sh`; Mert checks it by hand.
- No app icon yet (`build.sh` copies `AppIcon.icns` if one is added).
- Optional: a read-only WidgetKit widget would need an Xcode project and signing (see [[decisions/0002-native-sticker-windows]]).

## Recent Changelog

- 2026-10-21: **Held ↑/↓ still ran on after release.** Repeats were also piling up in the system event queue (each move redraws the sticker and can take longer than the ~33 ms repeat interval). Repeat events of the line keys that waited longer than 40 ms (`KeyRepeat.isStale`) are now dropped. Simulated in `./test.sh`; 38 checks.
- 2026-10-21: **Bug sweep.** (1) Holding a key kept moving the cursor after release: auto-repeat events arriving while the cursor moves are now dropped instead of queued. (2) Export/import corrupted titles or notes containing " — " (em dash); dashes inside text are now written as "\\—" and the first unescaped separator splits title/note. (3) Delete Sticker… was on ⌘⌫, which is "delete to line start" in text fields; now ⇧⌘⌫. (4) Float on Top off now restores the previous level instead of always the desktop. (5) Export file names drop "/" and ":". (6) Fonts/Colors panels apply to the sticker clicked last. (7) Return while composing an accented character no longer holds keys. Tests: 33 checks in `./test.sh`.
- 2026-10-21: **↑/↓ keep the caret column.** Moving between lines with the arrows keeps the caret at the same character position (clamped to shorter lines), and remembers the starting column across consecutive ↑/↓ like a text editor. Delete still jumps to the end of the line above; Tab keeps the caret where it was. Logic in `CaretColumn`, covered by `./test.sh` (30 checks).
- 2026-10-21: **Command-line tests.** Added `./test.sh` + `Tests/Tests.swift` (23 checks: Smart Sort, text export/import round trip, line editing, old `boards.json` loading, Copy/Paste Style). Testing is now terminal-only.
- 2026-10-21: **Side notes grow to the left.** The note field on the right of a task sizes itself to its text (min the old column width, max 20× font size), anchored to the right edge, so longer notes extend leftward instead of being cut off on the right. Verified live.
- 2026-10-21: **No lag on fast Return, collapse button, follow cursor.** Keys typed while the cursor is moving to a new line (after Return, Delete, ↑/↓, Tab) are held and replayed once the new field has the cursor, so fast typing never lands in the old line. The sticker scrolls to keep the cursor's line in view. A ⌃/⌄ button next to ✕ collapses the sticker to its title. Verified live: "a1⏎b2⏎c3⏎d4⏎e5" typed in one burst lands in order; collapse/expand restores the height.
- 2026-10-21: **Smoother typing.** Each sticker now has one `FocusState` (`BoardView.focusedLine`) instead of one per row; Return focuses the new line directly. Rows no longer observe the whole `Store`; focus requests live in `FocusCenter`. `BoardHost` (Equatable) skips redrawing stickers whose board didn't change, so typing in one sticker no longer re-renders the others. Verified live: Return, Delete on an empty line, ↑, and Smart Sort on leaving a line.
- 2026-10-21: **Fix: last sticker could not be closed.** Hiding the last open sticker made macOS send a reopen (window-less app activated by the same click), and the reopen handler showed every sticker again. Reopens within 1.5 s of a hide are now ignored; a later Dock click still shows all. Stickers also accept the first click when inactive (`FirstClickHostingView`), the empty title-bar strip no longer covers the header, and the ✕ is larger and always faintly visible.
- 2026-10-21: **Stickies menu parity.** Font: Show Fonts (⌘T, any installed font via the Fonts panel), Bold/Italic/Underline/Strikethrough/Outline, Bigger/Smaller stepping through a Size list shown as "pt — %" (8–64 pt, 13 pt = 100%), Kern (Default/None/Tighten/Loosen, replaces Wide Spacing), Text Color, Show Colors (⇧⌘C), Copy/Paste Style (⌥⌘C/⌥⌘V). Color: Stickies order with ⌘1–⌘7 and color chips. Window: Collapse/Expand (⌘M), Minimize, Zoom (⇧⌘M), Fill, Center, Move & Resize halves/quarters, Float on Top (⌥⌘F), Translucent (⌥⌘T), Use as Default, Arrange By Color/Name/Date Created, Bring All to Front. Copy as Text / New Sticker from Clipboard moved to ⇧⌥⌘C / ⇧⌥⌘V. Not ported: Ligatures, Baseline, Full Screen Tile (stickers share one style per sticker, so per-selection text effects don't apply).
- 2026-10-21: **Size controls moved to the Font menu.** Removed the smaller/bigger buttons from the sticker header (only the hide ✕ remains on hover). Font menu has Bigger (⌘+), Smaller (⌘−) and a Size submenu (10–24 pt).
- 2026-10-21: **Plain-text mode.** With Show Checkboxes off, lines have no bullet or extra indent (they line up with the heading text), no done styling, and no hover + button, so a sticker reads like a normal text note.
- 2026-10-21: **Editor keys fixed, Smart Sort matching fixed.** Backspace/↑/↓/Tab never reached SwiftUI `onKeyPress` (AppKit text fields consume them), so empty lines could not be deleted. They are now handled by an app-wide key monitor in `AppDelegate` using `Board` line operations (`lineOrder`, `removeLine`, `indentTask`, `outdentTask`). An emptied task is removed even if it has a side note. Smart Sort now ignores spaces and punctuation when matching names ("(Grup)Ödev 1" pairs with "(Grup) Ödev 2") and also runs at launch.
- 2026-10-21: **Text-editor typing, checkbox toggle, more font styles.** Removed the done/total count beside headings and the trash button on rows. Return adds a line under the current one, Delete on an empty line removes it and moves to the line above, ↑/↓ move between lines, Tab / Shift-Tab indent and outdent. Edit ▸ Show Checkboxes (⇧⌘K) switches checkboxes and bullets. Font ▸ Bold (⌘B), Underline (⌘U), Wide Spacing. Underline and strikethrough are drawn as an overlay because editable text fields ignore them. New `boards.json` fields: `bold`, `underline`, `wide`, `showCheckboxes`.
- 2026-10-21: **Smart Sort.** Edit ▸ Smart Sort (per sticker, off by default) puts numbered tasks and headings that share a name in number order — "Ödev 1" before "Ödev 2", "Week 2" before "Week 10" — while other items keep their places. Runs when turned on and whenever a title edit finishes. New `boards.json` field `smartSort`.
- 2026-10-21: **Sticker-only app, text export/import.** Removed the main window: File ▸ New Sticker (⌘N) puts a new sticker straight on the desktop, sticker names are edited in place, and hidden stickers come back from the Window menu, the status item, or a Dock click. Sticker header has smaller/bigger text buttons. File menu gained Import Text… (⌘O), Export Text… (⌘E), Copy as Text (⌥⌘C) and New Sticker from Clipboard (⌥⌘V) using a Markdown checklist format ([[contracts/text-format]]).
- 2026-10-21: **Stickies-style menu bar, English UI.** Appearance settings moved from the sticker popover to the menu bar: File, Edit, Font (font styles, Italic, Bigger/Smaller, Text Color), Color (note colors, Custom Color…, Opacity), Window (sticker position), Help. Menus act on the focused sticker or the board open in the main window. All UI text is now English.
- 2026-10-21: **Appearance panel.** (Replaced by the menu bar the same day.) Palette button in the top-left corner of each sticker and board opened a popover for background color (presets + custom picker), text color, font style (7 styles + italic), size, opacity, sticker position, and hiding done tasks. New optional `boards.json` fields: `customColor`, `textColor`, `fontStyle`, `italic`.
- 2026-10-21: **First version.** Boards → sections → tasks → subtasks with checkboxes and side notes; desktop/normal/always-on-top stickers; menu bar item; launch at login; JSON persistence.
- 2026-10-21: **Road documentation model applied.**

## Archive

- Older detailed entries belong in `docs/history/progress-archive.md`.
- Archive files are only for understanding history; they are not current truth.
