#!/bin/bash
# Build, test, install and exercise PIP-GO on a watchOS simulator (Apple Watch SE 40 mm 2nd gen).
# Runs on any Mac with Xcode 26+ and XcodeGen. Every step is logged to $OUT; failures are recorded
# rather than hidden, and the script exits non-zero if a required step failed.
set -uo pipefail
cd "$(dirname "$0")/.."
OUT=${OUT:-ci-out}
mkdir -p "$OUT/screens"
SUMMARY="$OUT/summary.md"
: > "$SUMMARY"
FAILED=0
FULL=${PIPGO_FULL:-true}
note() { echo "$*" | tee -a "$SUMMARY"; }
step() { # step <name> <required:1|0> <log> -- command...
  local name=$1 required=$2 log=$3; shift 4
  local t0=$(date +%s)
  "$@" > "$OUT/$log" 2>&1; local rc=$?
  local dt=$(( $(date +%s) - t0 ))
  if [ $rc -eq 0 ]; then note "- PASS · $name (${dt}s) · $log"
  else
    note "- FAIL($rc) · $name (${dt}s) · $log"
    grep -m 20 -E "error:|Test Case .* failed|FAIL" "$OUT/$log" | sed 's/^/    /' | tee -a "$SUMMARY"
    [ "$required" = 1 ] && FAILED=1
  fi
  return $rc
}

note "# PIP-GO watch evidence · $(date -u +%FT%TZ) · commit ${GITHUB_SHA:-$(git rev-parse --short HEAD)}"
{ sw_vers; uname -m; xcodebuild -version; xcodebuild -showsdks; xcrun simctl list runtimes; } > "$OUT/toolchain.txt" 2>&1
note "- Toolchain: $(xcodebuild -version | tr '\n' ' ')"

step "32-bit safety (arm64_32: no Int of whole-date seconds)" 1 check-32bit.log -- python3 tools/check-32bit.py
step "Swift package tests (PipGoCore, macOS host)" 1 swift-test.log -- swift test
grep -E "Executed [0-9]+ tests|Test run with" "$OUT/swift-test.log" | tail -2 | sed 's/^/    /' | tee -a "$SUMMARY"

# Owner reference images (Design/SlotArt) -> Apps/PipGoWatch/OwnerArt.xcassets, before any project is generated.
if [ ! -x .venv-art/bin/python ]; then python3 -m venv .venv-art >/dev/null 2>&1 && .venv-art/bin/pip -q install pillow >/dev/null 2>&1; fi
step "Import owner slot art" 1 slot-art.log -- .venv-art/bin/python tools/import-slot-art.py
step "Animation coverage (every moment → clip)" 1 coverage.log -- python3 tools/check-animation-coverage.py
step "Preview HTML from the app mappings" 0 preview.log -- .venv-art/bin/python tools/build-preview.py "$OUT/PIP-GO Preview.html"
sed 's/^/    /' "$OUT/slot-art.log" | tee -a "$SUMMARY" >/dev/null
step "Walk report (numeric, no images)" 0 walk-report.log -- .venv-art/bin/python tools/walk-report.py
sed 's/^/    /' "$OUT/walk-report.log" | tee -a "$SUMMARY" >/dev/null
step "XcodeGen default project" 1 xcodegen.log -- xcodegen generate --spec project.yml
DD=DerivedData
SIM_OK=0
step "Build PIP-GO (watchOS Simulator, unsigned)" 1 build-sim.log -- \
  xcodebuild -project PipGo.xcodeproj -scheme PIP-GO -configuration Debug \
  -destination 'generic/platform=watchOS Simulator' -derivedDataPath $DD CODE_SIGNING_ALLOWED=NO build && SIM_OK=1
[ "$FULL" = true ] && step "Build PIP-GO (watchOS device arm64, Release, unsigned)" 1 build-device.log -- \
  xcodebuild -project PipGo.xcodeproj -scheme PIP-GO -configuration Release \
  -destination 'generic/platform=watchOS' -derivedDataPath DD-device CODE_SIGNING_ALLOWED=NO build

for variant in $([ "$FULL" = true ] && echo health weather); do
  step "XcodeGen $variant variant" 0 xcodegen-$variant.log -- xcodegen generate --spec $variant-project.yml
  proj=$( [ $variant = health ] && echo PipGoHealth || echo PipGoWeather )
  step "Build $variant variant (Simulator, unsigned)" 0 build-$variant.log -- \
    xcodebuild -project $proj.xcodeproj -scheme PIP-GO -destination 'generic/platform=watchOS Simulator' \
    -derivedDataPath DD-$variant CODE_SIGNING_ALLOWED=NO build
done

# ---- Companion .ipa files for Windows signing tools (iPhone container embedding the watch app) ----
# Default and Health variants. Each is ad-hoc signed here so the entitlements (HealthKit for the Health
# variant) are embedded for the Windows signing tool to carry over; that tool replaces the signature.
step "Generate companion specs" 1 companion-spec.log -- python3 tools/make-companion-spec.py
for variant in default health; do
  if [ $variant = default ]; then spec=companion-project.yml; proj=PipGoCompanion; ipa=PIP-GO-unsigned.ipa; ent=""
  else spec=companion-health-project.yml; proj=PipGoCompanionHealth; ipa=PIP-GO-health-unsigned.ipa; ent=Health/PipGo.entitlements; fi
  step "XcodeGen companion ($variant)" 1 xcodegen-companion-$variant.log -- xcodegen generate --spec $spec
  step "Build companion $variant (iOS device + embedded watchOS app, Release)" 1 build-companion-$variant.log -- \
    xcodebuild -project $proj.xcodeproj -scheme PIP-GO-iPhone -configuration Release \
    -destination 'generic/platform=iOS' -derivedDataPath DD-companion-$variant CODE_SIGNING_ALLOWED=NO build
  IOSAPP=$(find DD-companion-$variant/Build/Products -path '*iphoneos*' -maxdepth 3 -name 'PIP-GO.app' -type d -print -quit)
  if [ -z "$IOSAPP" ]; then note "- FAIL · companion $variant PIP-GO.app not found"; FAILED=1; continue; fi
  W="$IOSAPP/Watch/PIP-GO.app"
  {
    for appex in "$W"/PlugIns/*.appex; do codesign --force --sign - "$appex"; done
    if [ -n "$ent" ]; then codesign --force --sign - --entitlements "$ent" "$W"; else codesign --force --sign - "$W"; fi
    codesign --force --sign - "$IOSAPP"
    echo "--- watch app entitlements ($variant)"; codesign -d --entitlements - "$W" 2>&1
  } > "$OUT/adhoc-$variant.log" 2>&1
  rm -rf "$OUT/ipa" && mkdir -p "$OUT/ipa/Payload" && cp -R "$IOSAPP" "$OUT/ipa/Payload/"
  (cd "$OUT/ipa" && /usr/bin/zip -qry ../$ipa Payload)
  rm -rf "$OUT/ipa"
  step "Check $ipa structure" 1 check-ipa-$variant.log -- python3 tools/check-ipa.py "$OUT/$ipa"
  [ -n "$ent" ] && { grep -q "com.apple.developer.healthkit" "$OUT/adhoc-$variant.log" && note "    PASS HealthKit entitlement embedded in watch app" || { note "    FAIL HealthKit entitlement missing"; FAILED=1; }; }
  shasum -a 256 "$OUT/$ipa" | tee "$OUT/$ipa.sha256" | sed 's/^/    sha256 /' | tee -a "$SUMMARY"
  note "    size $ipa: $(du -h "$OUT/$ipa" | cut -f1) · watch app $(du -sh "$W" | cut -f1)"
done

# Trace and preview from the same packaged manifest the watch uses.
IPA="$OUT/PIP-GO-health-unsigned.ipa"
if [ -s "$IPA" ]; then
  step "Clip trace" 0 trace.log -- .venv-art/bin/python tools/trace-art.py "$IPA"
  cp Testing/ART_TRACE.md "$OUT/ART_TRACE.md" 2>/dev/null
  step "Event preview HTML" 0 preview.log -- .venv-art/bin/python tools/build-event-preview.py "$IPA" "$OUT/event-preview.html"
fi
APP=$(find $DD/Build/Products -path '*watchsimulator*' -name 'PIP-GO.app' -type d -print -quit)
DEVAPP=$(find DD-device/Build/Products -path '*watchos*' -name 'PIP-GO.app' -type d -print -quit)
if [ -n "$DEVAPP" ]; then
  (cd "$(dirname "$DEVAPP")" && ditto -c -k --keepParent PIP-GO.app "$OLDPWD/$OUT/PIP-GO-watchos-device-unsigned.zip")
  find "$DEVAPP" -maxdepth 3 | sed "s|$DEVAPP|PIP-GO.app|" > "$OUT/device-app-contents.txt"
fi
if [ $SIM_OK = 0 ]; then APP=""; fi
if [ -z "$APP" ]; then note "- SKIP · simulator run: no simulator app was built"; exit 1; fi
(cd "$(dirname "$APP")" && ditto -c -k --keepParent PIP-GO.app "$OLDPWD/$OUT/PIP-GO-watchsimulator.zip")
test -s "$APP/module-registry.json" && note "- PASS · module-registry.json bundled" || { note "- FAIL · module-registry.json missing"; FAILED=1; }
ls "$APP/PlugIns" 2>/dev/null | sed 's/^/    embedded: /' | tee -a "$SUMMARY"
BUNDLE=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist")

if [ "$FULL" != true ]; then
  note "- QUICK build: simulator run and UI tests skipped (start the workflow by hand with 'full', or use [full ci])"
  note ""; note "Overall: $([ $FAILED = 0 ] && echo PASS || echo FAIL)"; exit $FAILED
fi
# ---- Simulator: Apple Watch SE (40mm) (2nd generation) ----
RUNTIME=$(xcrun simctl list runtimes -j | /usr/bin/python3 -c 'import json,sys
r=[x for x in json.load(sys.stdin)["runtimes"] if x["platform"]=="watchOS" and x["isAvailable"]]
r.sort(key=lambda x:[int(p) for p in x["version"].split(".")]); print(r[-1]["identifier"] if r else "")')
if [ -z "$RUNTIME" ]; then
  step "Download watchOS simulator runtime" 0 runtime-download.log -- xcodebuild -downloadPlatform watchOS
  RUNTIME=$(xcrun simctl list runtimes -j | /usr/bin/python3 -c 'import json,sys
r=[x for x in json.load(sys.stdin)["runtimes"] if x["platform"]=="watchOS" and x["isAvailable"]]
print(r[-1]["identifier"] if r else "")')
fi
DEVTYPE=$(xcrun simctl list devicetypes -j | /usr/bin/python3 -c 'import json,sys
t=json.load(sys.stdin)["devicetypes"]
m=[d for d in t if "SE" in d["name"] and "40mm" in d["name"] and "2nd" in d["name"]]
print(m[0]["identifier"] if m else "")')
note "- Simulator runtime: ${RUNTIME:-none} · device type: ${DEVTYPE:-none}"
if [ -z "$RUNTIME" ] || [ -z "$DEVTYPE" ]; then note "- SKIP · simulator run: runtime or SE 40mm device type unavailable"; exit $FAILED; fi
UDID=$(xcrun simctl create "PIP-GO SE 40mm" "$DEVTYPE" "$RUNTIME")
xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b > "$OUT/boot.log" 2>&1
xcrun simctl status_bar "$UDID" override --time 10:09 >/dev/null 2>&1 || true
step "Install on SE 40mm simulator" 1 install.log -- xcrun simctl install "$UDID" "$APP"
shot() { sleep "${2:-3}"; xcrun simctl io "$UDID" screenshot "$OUT/screens/$1.png" >/dev/null 2>&1 && note "    screenshot: screens/$1.png"; }
prefs() { local c; c=$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data 2>/dev/null) && \
  plutil -p "$c/Library/Preferences/$BUNDLE.plist" > "$OUT/prefs-$1.txt" 2>&1; }

step "Cold launch" 1 launch-1.log -- xcrun simctl launch "$UDID" "$BUNDLE" -pipgo-no-splash -pipgo-test-figure
shot 01-cold-launch 5
# Deep links (same URLs the complication uses). `simctl openurl` is tried first; watchOS simulators may refuse
# it (exit 115), so each link is also delivered through the app's -pipgo-open launch argument.
for target in "inv/TOOLS" "map/WORLD" "radio/NOW%20PLAYING" "data/LOGS"; do
  tab=${target%%/*}; sec=${target#*/}; url="pipgo://open?tab=$tab&section=$sec"
  step "simctl openurl $url" 0 openurl-$tab.log -- xcrun simctl openurl "$UDID" "$url"
  xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1
  step "Launch with -pipgo-open $url" 1 link-$tab.log -- xcrun simctl launch "$UDID" "$BUNDLE" -pipgo-no-splash -pipgo-test-figure -pipgo-open "$url"
  shot "02-link-${tab}-$(echo "$sec" | tr -cd 'A-Za-z')" 4
done
prefs before-leave
# Leave the app for another app, then return (warm resume)
LEFT=""
for other in com.apple.NanoAlarm com.apple.NanoWorldClock com.apple.NanoSettings com.apple.NanoTimer com.apple.NanoCompass.watchkitapp; do
  if xcrun simctl launch "$UDID" "$other" > "$OUT/leave.log" 2>&1; then LEFT=$other; break; fi
done
note "- Left PIP-GO for: ${LEFT:-no system app could be launched}"
shot 03-other-app 3
step "Return to PIP-GO (warm resume)" 1 launch-2.log -- xcrun simctl launch "$UDID" "$BUNDLE" -pipgo-test-figure
shot 04-warm-resume 3
prefs after-return
# Terminate and relaunch: a fresh launch powers on into STAT › STATUS (0.9.7; tabs keep their saved sections)
xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1
step "Relaunch after terminate" 1 launch-3.log -- xcrun simctl launch "$UDID" "$BUNDLE" -pipgo-no-splash -pipgo-test-figure
shot 05-cold-restore 5
prefs after-relaunch
xcrun simctl spawn "$UDID" log show --last 5m --predicate "subsystem == 'pipgo'" --style compact > "$OUT/app-log.txt" 2>&1 || true

# UI tests (touch + Crown) when the scheme has a test target
if grep -q "PipGoUITests" project.yml; then
  step "UI tests on SE 40mm simulator" 1 uitest.log -- xcodebuild test -project PipGo.xcodeproj -scheme PIP-GO \
    -destination "platform=watchOS Simulator,id=$UDID" -derivedDataPath $DD CODE_SIGNING_ALLOWED=NO \
    -resultBundlePath "$OUT/uitests.xcresult"
  grep -E "Test Case .*(passed|failed)" "$OUT/uitest.log" | sed 's/^/    /' | tee -a "$SUMMARY"
  # Where taps start to arrive below the hidden system clock (test23 prints one line per menu height).
  grep -E "^TOUCH-PROBE|^top [0-9]+: " "$OUT/uitest.log" | sort -u | sed 's/^/    /' | tee -a "$SUMMARY" || true
  # Screen recording of the scenario with the original stand-in figure (no character artwork).
  xcrun simctl io "$UDID" recordVideo --codec h264 --force "$OUT/status-recording.mp4" > "$OUT/record.log" 2>&1 &
  REC=$!
  sleep 2
  step "Recorded scenario (stand-in figure)" 0 uitest-recording.log -- xcodebuild test -project PipGo.xcodeproj -scheme PIP-GO \
    -destination "platform=watchOS Simulator,id=$UDID" -derivedDataPath $DD CODE_SIGNING_ALLOWED=NO \
    -only-testing:PipGoUITests/PipGoUITests/test16_AnimationPassRecording
  kill -INT $REC 2>/dev/null; wait $REC 2>/dev/null
  [ -s "$OUT/status-recording.mp4" ] && note "    recording: status-recording.mp4 ($(du -h "$OUT/status-recording.mp4" | cut -f1))"
  # The review tour on video as well (its screenshots come from the main UI-test run above).
  xcrun simctl io "$UDID" recordVideo --codec h264 --force "$OUT/tour-recording.mp4" > "$OUT/record-tour.log" 2>&1 &
  REC=$!
  sleep 2
  step "Recorded review tour (stand-in figure)" 0 uitest-tour.log -- xcodebuild test -project PipGo.xcodeproj -scheme PIP-GO \
    -destination "platform=watchOS Simulator,id=$UDID" -derivedDataPath $DD CODE_SIGNING_ALLOWED=NO \
    -only-testing:PipGoUITests/PipGoUITests/test19_ReviewTour
  kill -INT $REC 2>/dev/null; wait $REC 2>/dev/null
  [ -s "$OUT/tour-recording.mp4" ] && note "    recording: tour-recording.mp4 ($(du -h "$OUT/tour-recording.mp4" | cut -f1))"
fi
note ""
note "Overall: $([ $FAILED = 0 ] && echo PASS || echo FAIL)"
exit $FAILED
