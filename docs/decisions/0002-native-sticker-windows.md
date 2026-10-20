# 0002 - Native Sticker Windows Instead of WidgetKit

## Context

Mert wanted checklist notes on the desktop like his existing sticker app, editable both in place and inside an app. macOS WidgetKit widgets cannot take text input and need an Xcode project, an app extension, and signing.

## Decision

- Build a plain AppKit + SwiftUI app compiled with `swiftc` from one source file, ad-hoc signed by `build.sh`.
- Show boards on the desktop as regular windows placed at desktop-icon level + 1 (or normal / floating, chosen per board).

## Consequences

- Stickers are fully editable and need no Xcode project.
- They are not in Notification Center or the widget gallery.
- A future read-only widget would need an Xcode project and a shared app group for `boards.json`.

## Related

- [[decisions/README]]
- [[architecture/overview]]
