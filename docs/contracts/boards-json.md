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
    "italic": false,
    "bold": false,
    "underline": false,
    "wide": false,
    "showCheckboxes": true,
    "opacity": 0.95,
    "fontSize": 13,
    "hideDone": false,
    "smartSort": false,
    "stickyVisible": true,
    "level": "desktop",
    "sections": [
      {
        "id": "UUID",
        "title": "Mekatronik Sistem Tasarımı",
        "collapsed": false,
        "items": [
          { "id": "UUID", "title": "Midterm", "note": "%25", "done": false, "children": [] }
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

## Compatibility

- Every `Board` field is decoded with `decodeIfPresent` and a default, so older files load. Keep this when adding fields.
- `TaskSection` and `TaskItem` use synthesized decoding; adding a field there needs a custom decoder too.

## Related

- [[contracts/README]]
- [[architecture/overview]]
