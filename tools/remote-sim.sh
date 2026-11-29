#!/usr/bin/env bash
# Interactive PIP-GO on an Apple Watch SE (40 mm) simulator, reachable from any browser.
# Runs on a GitHub-hosted macOS runner (free for public repositories): builds the current watch app, boots the
# simulator, launches PIP-GO, turns on Screen Sharing with the password from the REMOTE_VNC_PASSWORD secret, serves
# it through noVNC and opens a Cloudflare quick tunnel. The browser link goes to the job summary; the password is
# never printed. Mouse = touch, scroll wheel = Digital Crown. Ends after MINUTES, or cancel the run.
set -uo pipefail
MINUTES=${MINUTES:-60}
OUT=${OUT:-remote-out}; mkdir -p "$OUT"
SUMMARY=${GITHUB_STEP_SUMMARY:-$OUT/summary.md}
say() { echo "$*"; echo "$*" >> "$SUMMARY"; }
die() { say "FAIL · $*"; exit 1; }
PW=${REMOTE_VNC_PASSWORD:-}
[ -n "$PW" ] || die "add a repository secret REMOTE_VNC_PASSWORD (Settings › Secrets and variables › Actions); 6–8 characters"
[ ${#PW} -le 8 ] || die "REMOTE_VNC_PASSWORD must be at most 8 characters (macOS VNC password limit)"
echo "::add-mask::$PW"
# The log files are uploaded from a public repository: remove the password from every one of them on exit.
scrub() { PW="$PW" python3 - "$OUT" <<'PY'
import os, sys, pathlib
pw = os.environ["PW"]
for f in pathlib.Path(sys.argv[1]).glob("*.log"):
    t = f.read_text(errors="replace")
    if pw in t: f.write_text(t.replace(pw, "***"))
PY
}
trap scrub EXIT

say "## PIP-GO remote simulator · $(git rev-parse --short HEAD)"

# 1. Build the current app for the watchOS Simulator (same steps as tools/ci-watch.sh).
python3 -m venv .venv-art >/dev/null 2>&1 && .venv-art/bin/pip -q install pillow >/dev/null 2>&1
.venv-art/bin/python tools/import-slot-art.py > "$OUT/slot-art.log" 2>&1 || die "art import (see $OUT/slot-art.log)"
xcodegen generate --spec project.yml > "$OUT/xcodegen.log" 2>&1 || die "xcodegen"
xcodebuild -project PipGo.xcodeproj -scheme PIP-GO -configuration Debug -destination 'generic/platform=watchOS Simulator' \
  -derivedDataPath DD CODE_SIGNING_ALLOWED=NO build > "$OUT/build.log" 2>&1 || { tail -40 "$OUT/build.log"; die "build"; }
APP=$(find DD/Build/Products -path '*watchsimulator*' -name 'PIP-GO.app' -type d -print -quit)
[ -n "$APP" ] || die "PIP-GO.app not found"
say "- Built $(basename "$APP") from $(git rev-parse HEAD)"

# 2. Boot the SE 40 mm simulator and launch PIP-GO (fresh install: the boot sequence plays, then STATUS).
RUNTIME=$(xcrun simctl list runtimes -j | python3 -c 'import json,sys
r=[x for x in json.load(sys.stdin)["runtimes"] if x["platform"]=="watchOS" and x["isAvailable"]]
r.sort(key=lambda x:[int(p) for p in x["version"].split(".")]); print(r[-1]["identifier"] if r else "")')
if [ -z "$RUNTIME" ]; then xcodebuild -downloadPlatform watchOS > "$OUT/runtime.log" 2>&1
  RUNTIME=$(xcrun simctl list runtimes -j | python3 -c 'import json,sys
r=[x for x in json.load(sys.stdin)["runtimes"] if x["platform"]=="watchOS" and x["isAvailable"]]
print(r[-1]["identifier"] if r else "")'); fi
DEVTYPE=$(xcrun simctl list devicetypes -j | python3 -c 'import json,sys
m=[d for d in json.load(sys.stdin)["devicetypes"] if "SE" in d["name"] and "40mm" in d["name"] and "2nd" in d["name"]]
print(m[0]["identifier"] if m else "")')
[ -n "$RUNTIME" ] && [ -n "$DEVTYPE" ] || die "watchOS runtime or SE 40mm device type unavailable"
UDID=$(xcrun simctl create "PIP-GO SE 40mm" "$DEVTYPE" "$RUNTIME")
xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b > "$OUT/boot.log" 2>&1
open -a Simulator --args -CurrentDeviceUDID "$UDID"
sleep 8
xcrun simctl install "$UDID" "$APP" || die "install"
BUNDLE=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist")
xcrun simctl launch "$UDID" "$BUNDLE" > "$OUT/launch.log" 2>&1 || die "launch"
osascript -e 'tell application "Simulator" to activate' >/dev/null 2>&1 || true
say "- Simulator: $(xcrun simctl list devices | grep "$UDID" | sed 's/^ *//') · PIP-GO launched"

# 3. Screen Sharing with a VNC password (the runner's GUI session is already logged in).
# The browser viewer prefers Apple's sign-in (username + account password) over the VNC-only password, so the
# runner account's password is set to the same secret: sign in as "runner" with REMOTE_VNC_PASSWORD.
sudo dscl . -passwd "/Users/$(whoami)" "$PW" > /dev/null 2>&1 || say "- WARN · could not set the $(whoami) account password"
KICK=/System/Library/CoreServices/RemoteManagement/ARDAgent.app/Contents/Resources/kickstart
sudo "$KICK" -configure -allowAccessFor -allUsers -privs -all > "$OUT/kickstart.log" 2>&1
sudo "$KICK" -configure -clientopts -setvnclegacy -vnclegacy yes -setvncpw -vncpw "$PW" >> "$OUT/kickstart.log" 2>&1
sudo "$KICK" -activate -configure -access -on -restart -agent -console >> "$OUT/kickstart.log" 2>&1
# Fallback for macOS versions where kickstart alone does not start the VNC listener.
sudo launchctl enable system/com.apple.screensharing >/dev/null 2>&1
sudo launchctl load -w /System/Library/LaunchDaemons/com.apple.screensharing.plist >/dev/null 2>&1
for _ in $(seq 1 20); do nc -z localhost 5900 2>/dev/null && break; sleep 2; done
BANNER=$(python3 -c 'import socket;s=socket.create_connection(("127.0.0.1",5900),5);print(s.recv(12).decode().strip())' 2>/dev/null)
case "$BANNER" in RFB*) say "- Screen Sharing listening ($BANNER)";; *) die "Screen Sharing did not start on port 5900 (see kickstart.log)";; esac

# Prove the password is accepted and the screen is not black, without saving or uploading any image.
pip3 -q install --break-system-packages vncdotool websockify >/dev/null 2>&1 || pip3 -q install vncdotool websockify >/dev/null 2>&1
if vncdo -s 127.0.0.1::5900 -p "$PW" -t 30 capture /tmp/vnc-check.png > "$OUT/vnc-check.log" 2>&1; then
  LIT=$(python3 -c 'from PIL import Image;im=Image.open("/tmp/vnc-check.png").convert("L");h=im.histogram();print(round(100*sum(h[24:])/sum(h),1))' 2>/dev/null \
        || .venv-art/bin/python -c 'from PIL import Image;im=Image.open("/tmp/vnc-check.png").convert("L");h=im.histogram();print(round(100*sum(h[24:])/sum(h),1))')
  rm -f /tmp/vnc-check.png
  say "- VNC password accepted; screen ${LIT:-?} % lit (not black)"
else
  say "- WARN · VNC sign-in check failed (see vnc-check.log); the browser link may still work"
fi

# 4. noVNC in the browser + Cloudflare quick tunnel (no account).
git clone -q --depth 1 --branch v1.5.0 https://github.com/novnc/noVNC.git noVNC
websockify --web noVNC 6080 127.0.0.1:5900 > "$OUT/websockify.log" 2>&1 &
brew install -q cloudflared > "$OUT/brew.log" 2>&1
cloudflared tunnel --no-autoupdate --url http://127.0.0.1:6080 > "$OUT/cloudflared.log" 2>&1 &
URL=""
for _ in $(seq 1 45); do URL=$(grep -o 'https://[a-z0-9-]*\.trycloudflare\.com' "$OUT/cloudflared.log" | head -1); [ -n "$URL" ] && break; sleep 2; done
[ -n "$URL" ] || die "tunnel did not start (see cloudflared.log)"
LINK="$URL/vnc.html?autoconnect=1&resize=scale&reconnect=1"
for _ in $(seq 1 30); do [ "$(curl -s -o /dev/null -w '%{http_code}' "$URL/vnc.html")" = 200 ] && break; sleep 3; done
say ""
say "### Open on your laptop: $LINK"
say ""
say "Sign in with username **$(whoami)** and your REMOTE_VNC_PASSWORD (or just the password if only one box appears). Click = tap, scroll wheel = Digital Crown (hover the watch), drag = swipe."
say "In the Simulator menu: Device › Home for the watch face; Features › Toggle Appearance not needed."
say "Session ends at $(date -u -v+${MINUTES}M '+%H:%M UTC') or when you cancel this run."

# 5. Keep the session alive; relaunch nothing (your taps drive the app).
END=$(( $(date +%s) + MINUTES * 60 ))
while [ "$(date +%s)" -lt "$END" ]; do sleep 60; echo "alive · $(( (END - $(date +%s)) / 60 )) min left"; done
say "- Session ended after $MINUTES minutes"
