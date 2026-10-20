# Contracts

This folder is for public API, data model, schema, wire format, and cross-project contract notes.

## When to use this

- An endpoint, event, schema, or model affects an external user.
- A shared data shape exists between frontend and backend.
- Behavior that other services depend on is being defined.
- A change may create backward compatibility risk.

## Writing principles

- State the contract owner and consumer.
- Clearly document field names, requirements, and example payloads.
- If a breaking change is possible, add migration or compatibility notes.
- If behavior changes, leave a short changelog entry in `PROGRESS.md`.

## Notes

- [[contracts/boards-json]]
- [[contracts/text-format]]

## Related

- [[00-agent-orientation]]
- [[architecture/README]]
- [[decisions/README]]
