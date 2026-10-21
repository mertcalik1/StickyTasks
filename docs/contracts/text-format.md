# Text Export / Import Format

- Owner: `TextFormat` in `Sources/main.swift`.
- Consumers: File ▸ Export Text…, Import Text…, Copy as Text, New Sticker from Clipboard.

## Export

```markdown
# Dersler

## Mekatronik Sistem Tasarımı
- [x] Ders Notlarını Güncelle
- [ ] Midterm — %25
  - [ ] Chapter 3
```

- `# ` line: sticker name.
- `## ` line: heading.
- `- [ ]` / `- [x]`: task; two spaces of indent per subtask level.
- ` — ` (space, em dash, space): separates a task's side note. An em dash inside a title or note is written as `\—`, so it is never read as the separator.

## Import

Reads the export format exactly (round-trip safe) and is lenient with plain text:

- Bullets `-`, `*`, `+`, `•` and marks `[ ]`, `[x]`, `☐`, `☑`, `✓`, `✅` are understood.
- Any other non-empty line becomes a task; indentation (2 spaces or a tab) makes it a subtask.
- An unindented plain line ending in `:` becomes a heading.
- Tasks before any heading go under a heading called "Notes".
- Without a `# ` line, the file name (or "Pasted") becomes the sticker name.
- Each imported file becomes a new visible sticker.

## Related

- [[contracts/README]]
- [[architecture/overview]]
