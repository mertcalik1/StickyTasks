#!/bin/zsh
# Runs the command-line tests in Tests/Tests.swift against the app's model code.
set -e
cd "$(dirname "$0")"

WORK="${TMPDIR:-/tmp}/StickyTasks-tests"
rm -rf "$WORK" && mkdir -p "$WORK"

# Everything in main.swift except the final block that starts the app.
sed '/^MainActor.assumeIsolated {$/,$d' Sources/main.swift > "$WORK/App.swift"
cp Tests/Tests.swift "$WORK/main.swift"

swiftc -swift-version 5 -suppress-warnings "$WORK/App.swift" "$WORK/main.swift" -o "$WORK/tests"
"$WORK/tests"
