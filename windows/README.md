# StickyTasks for Windows

The Windows version of StickyTasks, built with Electron. It has the same stickers, checkbox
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
   File / Edit / Font / Color / Window menus.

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
- `npm install` finishes with `scripts/ensure-electron.js`: on new Node versions (seen on Node 26)
  Electron's own install step leaves `node_modules\electron\dist` without `electron.exe` and
  reports no error, so the script unpacks the same verified download with Windows' built-in `tar`.
- The Mac app (`Sources/`, `build.sh`, `test.sh`) only builds on a Mac.
