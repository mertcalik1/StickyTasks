# AGENTS.md

## Project Identity

- Project name: `StickyTasks`
- Purpose: macOS sticky-note checklist app — desktop stickers with headed sections of checkbox tasks and subtasks, edited in place (no main window).
- Primary stack/runtime: Swift 6 toolchain in Swift 5 mode, AppKit + SwiftUI, macOS 14+, Apple silicon. No Xcode project; built with `swiftc`.
- Owner/context: Mert

## Must-follow constraints

- Start every task by reading `docs/00-agent-orientation.md` and the task-relevant docs.
- Keep `AGENTS.md` short: mandatory rules, validation commands, and entrypoints only.
- Do not put long architecture explanations in `AGENTS.md`; keep durable knowledge under `docs/`.
- Never write real hostnames, usernames, passwords, tokens, API keys, private keys, certificates, VPN details, production config values, or private customer data.
- Preserve user changes. Do not revert unrelated work unless Mert explicitly asks.
- Follow existing project patterns before adding new abstractions.
- New `Board`/`TaskSection`/`TaskItem` fields must decode with a default so existing `boards.json` files keep loading (see [[contracts/boards-json]]).
- UI text and menus are English (board content is whatever the user types).
- If behavior changes, update the relevant docs and add a short dated changelog entry to `PROGRESS.md`.
- If a decision should be remembered after the current task, add an ADR under `docs/decisions/`.

## Read first

- Agent entrypoint: `docs/00-agent-orientation.md`
- Documentation rules: `docs/standards/agent-documentation-rules.md`
- Architecture docs: `docs/architecture/`
- Contracts: `docs/contracts/`
- Decisions: `docs/decisions/`
- Current status: `PROGRESS.md`
- Optional historical detail: `docs/history/progress-archive.md`

## Validation before finishing

- Code validation:
  - `./test.sh` must print "All tests passed." (model logic: Smart Sort, text export/import, line editing, saved-data compatibility).
  - `./build.sh` must compile with no errors.
  - Test from the terminal only; do not take over Mert's screen (clicking/typing in the app) to test. If something can only be checked in the UI, ask Mert to try it.
  - `./build.sh --install` then open `~/Applications/StickyTasks.app` and check the stickers and menus.
- Docs-only validation:
  - Review Markdown files.
  - Check links and wikilinks.
- Secret/link checks:
  - Check that no real tokens, passwords, private keys, production hostnames, or private config values are present.
- For docs-only changes, runtime build/test is not required; if code, APIs, or contracts changed, run the project's validation commands.

## Important locations

- Source root: `Sources/`
- Main entrypoint: `Sources/main.swift` (bottom of file starts `NSApplication`)
- Build script: `build.sh`; bundle metadata: `Info.plist`
- Tests: `Tests/Tests.swift`, run by `./test.sh` (compiles it with `Sources/main.swift` minus the app start-up block).
- User data (not in repo): `~/Library/Application Support/StickyTasks/boards.json`
