# 0003 - Electron for the Windows Version

## Context

The Mac app is built on AppKit and SwiftUI, which don't exist on Windows. Mert wants StickyTasks on Windows too, developed and tested on a Windows PC, and also built from the Mac.

## Decision

- The Windows version lives in `windows/` and uses Electron (Node.js + Chromium).
- Shared logic (Smart Sort, text export/import, line editing, folding, reopen rule) is in `windows/src/model.js` and mirrors the Swift model, so both apps read the same `boards.json` and the same exported text.
- Tests are terminal-only: `npm test` (unit) and `npm run smoke` (the real app with hidden windows and a temporary data folder).
- The installer is NSIS via `electron-builder` (`npm run dist`).

## Consequences

- Features added to the Mac app have to be added to `windows/src/model.js` and `sticker.js` as well; the JS tests mirror the Swift ones.
- Electron can be developed and smoke-tested on the Mac too.
- Windows has no desktop-level window, so "On Desktop" there means "not on top".
- The installer is unsigned until a Windows code-signing certificate is bought.

## Related

- [[decisions/README]]
- [[decisions/0002-native-sticker-windows]]
- [[architecture/overview]]
