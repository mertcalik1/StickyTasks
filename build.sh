#!/bin/zsh
# Builds StickyTasks.app into build/. Pass --install to copy it into ~/Applications.
set -e
cd "$(dirname "$0")"

# Sign outside the project folder: iCloud-synced folders (like Desktop) add
# Finder metadata that codesign rejects.
WORK="${TMPDIR:-/tmp}/StickyTasks-build"
APP="$WORK/StickyTasks.app"
rm -rf "$WORK"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -O -swift-version 5 -target arm64-apple-macos14.0 \
  Sources/main.swift -o "$APP/Contents/MacOS/StickyTasks"
cp Info.plist "$APP/Contents/"
[[ -f AppIcon.icns ]] && cp AppIcon.icns "$APP/Contents/Resources/"
xattr -cr "$APP"
codesign --force --sign - "$APP"

rm -rf build && mkdir -p build && ditto "$APP" build/StickyTasks.app
echo "Derlendi: build/StickyTasks.app"

if [[ "$1" == "--install" ]]; then
  mkdir -p ~/Applications
  pkill -x StickyTasks 2>/dev/null || true
  rm -rf ~/Applications/StickyTasks.app
  ditto "$APP" ~/Applications/StickyTasks.app
  echo "Kuruldu: ~/Applications/StickyTasks.app"
fi
