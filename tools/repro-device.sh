#!/usr/bin/env bash
# Reproduces watch-only crashes in the simulator with the configuration the owner installs: Release, the Health
# variant (and the default variant for comparison), the owner's imported art. Every simulator UI test runs the
# Debug default build, so this path had never been opened. Each screen is opened by deep link (as a complication
# does), the app is left running 15 s, and the result is recorded: alive or not, memory, the simulator crash
# report (exception, termination reason, crashed thread with symbols) and PIP-GO's own run log. Text only: no
# screenshots, so no character art is published.
set -uo pipefail
OUT=${OUT:-repro-out}; mkdir -p "$OUT"
SUMMARY=${GITHUB_STEP_SUMMARY:-$OUT/summary.md}
say() { echo "$*"; echo "$*" >> "$SUMMARY"; }
say "## PIP-GO device-configuration repro · $(git rev-parse --short HEAD)"

python3 -m venv .venv-art > /dev/null 2>&1 && .venv-art/bin/pip -q install pillow > /dev/null 2>&1
.venv-art/bin/python tools/import-slot-art.py > "$OUT/slot-art.log" 2>&1 || say "- art import failed (see slot-art.log)"
say "- art: $(grep -E '^frames:' "$OUT/slot-art.log")"

RUNTIME=$(xcrun simctl list runtimes -j | python3 -c 'import json,sys
r=[x for x in json.load(sys.stdin)["runtimes"] if x["platform"]=="watchOS" and x["isAvailable"]]
r.sort(key=lambda x:[int(p) for p in x["version"].split(".")]); print(r[-1]["identifier"] if r else "")')
DEVTYPE=$(xcrun simctl list devicetypes -j | python3 -c 'import json,sys
m=[d for d in json.load(sys.stdin)["devicetypes"] if "SE" in d["name"] and "40mm" in d["name"] and "2nd" in d["name"]]
print(m[0]["identifier"] if m else "")')
[ -n "$RUNTIME" ] && [ -n "$DEVTYPE" ] || { say "FAIL · watchOS runtime or SE 40mm device type unavailable"; exit 1; }
UDID=$(xcrun simctl create "PIP-GO repro" "$DEVTYPE" "$RUNTIME")
xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b > /dev/null 2>&1
say "- simulator: SE 40mm, $RUNTIME"

REPORTS=~/Library/Logs/DiagnosticReports
crash_summary() {   # newest PIP-GO crash report since the marker file, summarized
  local ips
  ips=$(find "$REPORTS" -name 'PIP-GO*.ips' -newer "$OUT/.marker" 2>/dev/null | sort | tail -1)
  [ -n "$ips" ] || return 1
  cp "$ips" "$OUT/"
  python3 - "$ips" <<'PY'
import json, sys
text = open(sys.argv[1]).read()
body = json.loads(text[text.index("\n") + 1:])
exc = body.get("exception", {}); term = body.get("termination", {})
print(f"    exception: {exc.get('type')} {exc.get('signal', '')} {exc.get('subtype', '')}".rstrip())
print(f"    termination: {term.get('namespace')} {term.get('indicator', '')} {' '.join(term.get('reasons', []))[:300]}")
asi = body.get("asi") or {}
for k, v in asi.items():
    print(f"    message ({k}): {' | '.join(v)[:600]}")
images = body.get("usedImages", [])
for t in body.get("threads", []):
    if t.get("triggered"):
        for f in t.get("frames", [])[:25]:
            img = images[f["imageIndex"]].get("name", "?") if f.get("imageIndex") is not None and f["imageIndex"] < len(images) else "?"
            print(f"      {img:<22} {f.get('symbol', '0x%x' % f.get('imageOffset', 0))}"
                  + (f" + {f['symbolLocation']}" if 'symbolLocation' in f else "")
                  + (f"  ({f['sourceFile']}:{f['sourceLine']})" if 'sourceFile' in f else ""))
PY
}

for variant in health default; do
  if [ $variant = health ]; then spec=health-project.yml; proj=PipGoHealth; else spec=project.yml; proj=PipGo; fi
  xcodegen generate --spec $spec > "$OUT/xcodegen-$variant.log" 2>&1
  if ! xcodebuild -project $proj.xcodeproj -scheme PIP-GO -configuration Release -destination 'generic/platform=watchOS Simulator' \
       -derivedDataPath DD-repro-$variant CODE_SIGNING_ALLOWED=NO build > "$OUT/build-$variant.log" 2>&1; then
    say "FAIL · Release $variant build (tail below)"; tail -30 "$OUT/build-$variant.log"; continue
  fi
  APP=$(find DD-repro-$variant/Build/Products -path '*Release-watchsimulator*' -name 'PIP-GO.app' -type d -print -quit)
  BID=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$APP/Info.plist")
  say ""
  say "### $variant · Release · $(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Info.plist") ($BID)"
  xcrun simctl uninstall "$UDID" "$BID" > /dev/null 2>&1
  xcrun simctl install "$UDID" "$APP" || { say "FAIL · install"; continue; }
  for screen in "boot|" "stat|STATUS" "stat|APPS" "stat|SPECIAL" "stat|PERKS" "inv|APPS" "data|QUESTS" "map|WORLD" "radio|NOW%20PLAYING"; do
    tab=${screen%%|*}; section=${screen#*|}
    touch "$OUT/.marker"; sleep 1
    if [ "$tab" = boot ]; then args=(); label="fresh launch (boot splash, then STAT › STATUS)"
    else args=(-pipgo-open "pipgo://open?tab=$tab&section=$section"); label="$tab › ${section//%20/ }"; fi
    launched=$(xcrun simctl launch "$UDID" "$BID" ${args[@]+"${args[@]}"} 2>&1)   # bash 3.2: empty array under set -u
    pid=$(echo "$launched" | sed -n 's/.*: \([0-9][0-9]*\)$/\1/p')
    sleep 15
    if [ -n "$pid" ] && ps -p "$pid" > /dev/null 2>&1; then
      say "- $label: **alive** after 15 s · memory $(( $(ps -o rss= -p "$pid" | tr -d ' ') / 1024 )) MB"
    else
      say "- $label: **CLOSED** ($launched)"
      crash_summary | tee -a "$SUMMARY" || say "    (no crash report found)"
    fi
    DATA=$(xcrun simctl get_app_container "$UDID" "$BID" data 2>/dev/null)
    if [ -f "$DATA/Library/Application Support/pipgo-run.log" ]; then
      echo "--- $variant $label: run log tail" >> "$OUT/run-logs.txt"
      tail -12 "$DATA/Library/Application Support/pipgo-run.log" >> "$OUT/run-logs.txt"
    fi
    xcrun simctl terminate "$UDID" "$BID" > /dev/null 2>&1; sleep 2
  done
done
say ""
say "Run-log tails: repro-out/run-logs.txt (artifact)"
cat "$OUT/run-logs.txt" 2>/dev/null | tail -60
