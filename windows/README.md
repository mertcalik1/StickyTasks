# StickyTasks for Windows

The Windows version of StickyTasks. It has the same stickers, checkbox
tasks, Smart Sort, folding, fonts, colors and text export/import as the Mac app, and reads the
same `boards.json` format.

## Set up a Windows PC for development

1. **Install the tools** (once):
   - [Git for Windows](https://git-scm.com/download/win) — keep the default options.
   - [Node.js LTS](https://nodejs.org/) — the "LTS" installer, default options.
   - Optional: [Visual Studio Code](https://code.visualstudio.com/) and the Claude desktop app.
2. **Get the code.** Open *PowerShell* and run:

   ```powershell
   cd $HOME\Desktop
   git clone https://github.com/mertcalik1/StickyTasks.git
   cd StickyTasks\windows
   ```

   The repository is private: Git opens a browser window the first time so you can sign in to GitHub.
3. **Install the app's packages** (once, and again whenever `package.json` changes):

   ```powershell
   npm install
   ```

4. **Run it:**

   ```powershell
   npm start
   ```

   Stickers appear on the desktop and a StickyTasks icon appears in the system tray (bottom-right,
   possibly under the `^` arrow). Right-click a sticker's title (or click `⋯`) for the
   File / Edit / Font / Color / Window menus. Right-click a heading or a task for its own menu.

## Everyday commands (run inside `StickyTasks\windows`)

| Command | What it does |
|---|---|
| `npm start` | Runs the app from the source code. |
| `npm test` | Unit tests for the shared logic (Smart Sort, text format, line editing, folding). |
| `npm run smoke` | Full end-to-end test with hidden windows and a throw-away data folder. |
| `npm run dist` | Builds the installer: `dist\StickyTasks-Setup-<version>.exe`. |
| `git pull` | Gets the latest changes (for example ones made on the Mac). |

## Bringing your Mac notes over

Either:

- copy `~/Library/Application Support/StickyTasks/boards.json` from the Mac to
  `%APPDATA%\StickyTasks\boards.json` on Windows (quit StickyTasks first), or
- on the Mac use **File ▸ Export Text…**, then on Windows **File ▸ Import Text…** (one sticker per file).

## Notes

- The installer is not code-signed yet, so Windows SmartScreen shows "Windows protected your PC":
  click **More info ▸ Run anyway**.
- "On Desktop" stickers on Windows are ordinary windows that aren't kept on top; Windows has no
  desktop-level window like macOS.
- The app's runtime (about 120 MB) is downloaded the first time you run `npm start` or
  `npm run smoke` after `npm install`, so the first start takes a little longer.
- Run from source, Task Manager lists the app under its runtime's name (`electron.exe`); the
  taskbar says StickyTasks. The installed app is `StickyTasks.exe` everywhere.
- The Mac app (`Sources/`, `build.sh`, `test.sh`) only builds on a Mac.
