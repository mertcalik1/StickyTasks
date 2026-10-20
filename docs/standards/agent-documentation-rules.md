# Agent Documentation Rules

This file defines the documentation model for consistent, fast, and safe coding-agent work in projects that use Road.

## Source of Truth

- `AGENTS.md`: mandatory rules, validation commands, and first-read entrypoints.
- `PROGRESS.md`: current truth, active follow-ups, and a short changelog.
- `docs/architecture/`: durable architecture and system behavior.
- `docs/contracts/`: public APIs, schemas, data models, wire formats, and external contracts.
- `docs/decisions/`: ADR-style durable decision records.
- `docs/history/`: archive only. This is not current truth.

## Agent Reading Order

1. `AGENTS.md`
2. `docs/00-agent-orientation.md`
3. Task-specific docs notes
4. `PROGRESS.md`
5. `docs/history/` only when historical detail is needed

## Update Matrix

- Runtime behavior change: update the related architecture or module docs and `PROGRESS.md`.
- API, contract, or data model change: update contract docs, consumer notes, and `PROGRESS.md`.
- Permanent decision: add or update a record under `docs/decisions/`; summarize it briefly in `PROGRESS.md`.
- Docs-only cleanup: update links, `Related` sections, and `PROGRESS.md` when meaningful.
- Old detailed changelog entries: move them to `docs/history/progress-archive.md`.

## PROGRESS.md Rules

- Keep it short enough for fast first-read context.
- Put current truth at the top.
- Keep the recent changelog short.
- Do not write real secrets, hostnames, production config, or private customer data.
- Do not use archived history as current guidance.

## Obsidian Rules

- Open `docs/` as the vault root.
- Every durable note should link to at least one hub or `Related` section.
- Use vault-root wikilinks such as `[[architecture/README]]`.
- Do not use parent-directory wikilinks.
- Do not commit `.obsidian/`.

## Related

- [[00-agent-orientation]]
- [[README]]
- [[architecture/README]]
- [[contracts/README]]
- [[decisions/README]]
