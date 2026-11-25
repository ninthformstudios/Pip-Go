#!/bin/bash
# Use an installed simulator ID from xcrun simctl list devices available.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${WATCH_SIMULATOR_ID:?Set WATCH_SIMULATOR_ID to an installed watchOS simulator UUID}"
xcodebuild -version
swift test
xcodegen generate --spec project.yml
xcodebuild -project PipGo.xcodeproj -scheme PIP-GO -destination "platform=watchOS Simulator,id=$WATCH_SIMULATOR_ID" -derivedDataPath DerivedData CODE_SIGNING_ALLOWED=NO build
app=$(find DerivedData/Build/Products -name 'PIP-GO.app' -type d -print -quit)
test -n "$app"
test -s "$app/module-registry.json"
for key in NSMicrophoneUsageDescription NSContactsUsageDescription NSLocationWhenInUseUsageDescription; do
  /usr/libexec/PlistBuddy -c "Print :$key" "$app/Info.plist" >/dev/null
done
xcrun simctl bootstatus "$WATCH_SIMULATOR_ID" -b
xcrun simctl install "$WATCH_SIMULATOR_ID" "$app"
bundle=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")
xcrun simctl launch "$WATCH_SIMULATOR_ID" "$bundle"
