# 0001 - Road Documentation Operating Model

## Context

Mert wants to reuse the same structure in coding-agent-assisted projects and help agents understand project context quickly. Information needs to stay short, current, and task-relevant.

## Decision

Road will be used as a personal agent documentation scaffold.

- `AGENTS.md` will stay short and contain mandatory rules and entrypoints.
- `PROGRESS.md` will be used for current truth, active follow-ups, and a short changelog.
- Durable architecture knowledge will live under `docs/architecture/`.
- API, data model, and contract knowledge will live under `docs/contracts/`.
- Durable decisions will be kept as ADRs under `docs/decisions/`.
- Old details will be archived under `docs/history/`.

## Consequences

- Agents can follow a similar reading order in every project.
- Current information is separated from historical archives.
- Project-specific stack, validation commands, and entrypoint details are filled in later.
- If documentation is not kept small, first-read cost can increase; therefore `PROGRESS.md` and `AGENTS.md` should remain short.

## Related

- [[00-agent-orientation]]
- [[standards/agent-documentation-rules]]
- [[README]]
