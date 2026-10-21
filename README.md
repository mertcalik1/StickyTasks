# StickyTasks

A small macOS app for checklist notes that live on your desktop like stickers.

- **Stickers** (e.g. "Dersler", "Projeler") contain **headings**, headings contain **tasks** with checkboxes, and tasks can have **subtasks**.
- **Edit ▸ Smart Sort** keeps numbered items with the same name in order: "Homework 1" moves ahead of "Homework 2", everything else stays put.
- Each task has a small side note field for things like `%30` or `20/20`.
- Everything is a **sticker** on the desktop — behind your windows, as a normal window, or always on top. There is no main window.
- **File ▸ Export Text…** saves a sticker as a Markdown checklist; **Import Text…** or **New Sticker from Clipboard** turns text into a sticker.
- Like Apple's Stickies, the **Font** and **Color** menus in the menu bar change the sticker you clicked last: font style, italic, size, text color, note color, custom color, and opacity. Hovering a sticker's top edge shows smaller/bigger text buttons. The **Window** menu sets where a sticker sits and lists hidden stickers.

## Build and install

Requires macOS 14+ and the Xcode Command Line Tools.

```bash
./build.sh            # builds build/StickyTasks.app
./build.sh --install  # also copies it to ~/Applications
```

## Usage tips

- Type like in a text editor: Return adds a line under the current one, Delete on an empty line removes it and jumps to the line above, ↑/↓ move between lines.
- Tab makes a line a subtask of the line above; Shift-Tab moves it back out.
- Hover a row for ➕ (subtask); right-click to move or delete it.
- **Edit ▸ Show Checkboxes** switches between a checklist and plain text that reads like a normal note; **Font** has Bold, Italic, Underline and Wide Spacing.
- The ✓ icon in the menu bar shows hidden stickers and toggles "launch at login".
- Data is saved automatically to `~/Library/Application Support/StickyTasks/boards.json`.

## Project docs

This project follows the Road documentation model: start at `AGENTS.md`, then `docs/00-agent-orientation.md`, and `PROGRESS.md` for current state.

## License

MIT
