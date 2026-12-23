# boards.json

- Owner: `Store` in `Sources/main.swift`.
- Consumer: the app itself (and any future sync or widget).
- Location: `~/Library/Application Support/StickyTasks/boards.json`. User data — never commit it.

## Shape

A JSON array of boards:

```json
[
  {
    "id": "UUID",
    "name": "Dersler",
    "color": "blue",
    "customColor": "#A1B2C3",
    "textColor": "#1F3A93",
    "fontStyle": "noteworthy",
    "customFontName": "AvenirNext-Regular",
    "italic": false,
    "bold": false,
    "underline": false,
    "strikethrough": false,
    "outline": false,
    "kern": 0,
    "showCheckboxes": true,
    "opacity": 0.95,
    "fontSize": 13,
    "hideDone": false,
    "smartSort": false,
    "stickyVisible": true,
    "level": "desktop",
    "collapsedSticker": false,
    "expandedHeight": 520,
    "createdAt": 783000000,
    "sections": [
      {
        "id": "UUID",
        "title": "Mekatronik Sistem Tasarımı",
        "collapsed": false,
        "items": [
          { "id": "UUID", "title": "Midterm", "note": "%25", "done": false, "collapsed": false, "children": [] }
        ]
      }
    ]
  }
]
```

- `color`: `blue | yellow | pink | green | purple | orange | gray`. `customColor` (hex) overrides it when present.
- `textColor`: hex; missing means black.
- `fontStyle`: `system | rounded | serif | mono | marker | noteworthy | chalkboard`.
- `level`: `desktop | normal | floating`.
- `customFontName`: overrides `fontStyle` when present. The Mac app writes the PostScript name from the Fonts panel, the Windows app the family name (e.g. `Segoe UI`). A font the computer doesn't have falls back: to `fontStyle` on Windows, to the system font on the Mac.
- `kern`: letter spacing in points. The old `wide` flag is read once and converted to `kern`.
- `createdAt`: seconds since 2001 (Foundation `Date`); older stickers get the distant past.
- The "Use as Default" appearance is stored separately in `UserDefaults` (`defaultAppearance`), not in this file.

## Compatibility

- Every `Board` field is decoded with `decodeIfPresent` and a default, so older files load. Keep this when adding fields.
- `TaskItem` decodes every field with a default (`collapsed` = subtasks folded away). `TaskSection` still uses synthesized decoding; adding a field there needs a custom decoder too.

## Related

- [[contracts/README]]
- [[architecture/overview]]
