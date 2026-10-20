# StickyTasks

A small macOS app for checklist notes that live on your desktop like stickers.

- **Boards** (e.g. "Dersler", "Projeler") contain **headings**, headings contain **tasks** with checkboxes, and tasks can have **subtasks**.
- Each task has a small side note field for things like `%30` or `20/20`.
- Use a board inside the app window, or show it on the desktop as a **sticker** — behind your windows, as a normal window, or always on top.
- The palette button in a sticker's top-left corner changes background color, text color, font style, size, and opacity.

## Build and install

Requires macOS 14+ and the Xcode Command Line Tools.

```bash
./build.sh            # builds build/StickyTasks.app
./build.sh --install  # also copies it to ~/Applications
```

## Usage tips

- Return in a task adds a new task below it.
- Hover a row for ➕ (subtask) and 🗑 (delete); right-click to move up/down.
- The ✓ icon in the menu bar toggles stickers and "launch at login".
- Data is saved automatically to `~/Library/Application Support/StickyTasks/boards.json`.

## Project docs

This project follows the Road documentation model: start at `AGENTS.md`, then `docs/00-agent-orientation.md`, and `PROGRESS.md` for current state.

## License

MIT
