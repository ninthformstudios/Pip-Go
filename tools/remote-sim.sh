#!/usr/bin/env bash
# Interactive PIP-GO on an Apple Watch SE (40 mm) simulator, reachable from any browser.
# Runs on a GitHub-hosted macOS runner (free for public repositories): builds the current watch app, boots the
# simulator, launches PIP-GO and serves tools/sim-web.py (live watch frames + mouse input) through a Cloudflare
# quick tunnel, protected by the REMOTE_VNC_PASSWORD secret. The link goes to the log; the password is never printed.
# Click = tap, drag = swipe, scroll wheel = Digital Crown. Ends after MINUTES, or cancel the run.
# (Screen Sharing was tried in sessions 1–10: on these runners it shows the VM's login screen, not this session.)
set -uo pipefail
MINUTES=${MINUTES:-60}
OUT=${OUT:-remote-out}; mkdir -p "$OUT"
SUMMARY=${GITHUB_STEP_SUMMARY:-$OUT/summary.md}
say() { echo "$*"; echo "$*" >> "$SUMMARY"; }
# Runs a command for at most N seconds (macOS has no timeout(1)); a stuck step can never hold a session again.
limit() { local n=$1; shift; "$@" & local pid=$!; ( sleep "$n"; kill -9 "$pid" 2>/dev/null ) & local w=$!; wait "$pid"; local rc=$?; kill "$w" 2>/dev/null; return $rc; }
die() { say "FAIL · $*"; bash tools/publish-link.sh "" "**This session failed:** $* — start a new one, or send this message to Claude." > /dev/null 2>&1; exit 1; }
PW=${REMOTE_VNC_PASSWORD:-}
[ -n "$PW" ] || die "add a repository secret REMOTE_VNC_PASSWORD (Settings › Secrets and variables › Actions); 6–8 characters"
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

# 1b. A logged-in desktop. GitHub's macOS 26 runners sit at the login window (run 7 streamed it), so the simulator
# window had nowhere to appear. Give this account a random password (never printed), turn on automatic login for it
# and restart the login window, so the desktop belongs to the account that runs the simulator.
ME=$(whoami)
say "- Desktop user before: $(stat -f%Su /dev/console)"
if [ "$(stat -f%Su /dev/console)" != "$ME" ]; then
  DESK=$(openssl rand -hex 12)
  echo "::add-mask::$DESK"
  sudo sysadminctl -resetPasswordFor "$ME" -newPassword "$DESK" > "$OUT/desktop.log" 2>&1 \
    || sudo dscl . -passwd "/Users/$ME" "$DESK" >> "$OUT/desktop.log" 2>&1
  DESK="$DESK" python3 -c '
import os, sys
key = [125, 137, 82, 35, 210, 188, 221, 234, 163, 185, 31]
pw = list(os.environ["DESK"].encode())
pw += [0] * (12 - len(pw) % 12)
sys.stdout.buffer.write(bytes(b ^ key[i % len(key)] for i, b in enumerate(pw)))' | sudo tee /etc/kcpassword > /dev/null
  sudo chmod 600 /etc/kcpassword
  sudo defaults write /Library/Preferences/com.apple.loginwindow autoLoginUser "$ME"
  sudo killall loginwindow > /dev/null 2>&1
  for _ in $(seq 1 60); do [ "$(stat -f%Su /dev/console)" = "$ME" ] && break; sleep 2; done
  unset DESK
fi
say "- Desktop user now: $(stat -f%Su /dev/console)"
[ "$(stat -f%Su /dev/console)" = "$ME" ] || die "could not log the runner's desktop in, so the simulator would not be visible; no link posted"
sleep 5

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
# Open the Simulator window inside the logged-in desktop session, without the device frame, so the window's
# content is exactly the watch screen (the viewer maps browser clicks onto it).
defaults write com.apple.iphonesimulator ShowChrome -bool false > /dev/null 2>&1
sudo launchctl asuser "$(id -u)" sudo -u "$ME" open -a Simulator --args -CurrentDeviceUDID "$UDID" \
  || open -a Simulator --args -CurrentDeviceUDID "$UDID"
sleep 8
xcrun simctl install "$UDID" "$APP" || die "install"
BUNDLE=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist")
xcrun simctl launch "$UDID" "$BUNDLE" > "$OUT/launch.log" 2>&1 || die "launch"
osascript -e 'tell application "Simulator" to activate' >/dev/null 2>&1 || true
say "- Simulator: $(xcrun simctl list devices | grep "$UDID" | sed 's/^ *//') · PIP-GO launched"

# Keep the runner's display awake: a sleeping display streams as a black screen.
sudo pmset -a displaysleep 0 sleep 0 disksleep 0 > /dev/null 2>&1
defaults -currentHost write com.apple.screensaver idleTime 0 > /dev/null 2>&1
nohup caffeinate -dimsu > /dev/null 2>&1 &
caffeinate -u -t 3 > /dev/null 2>&1

# 3. Permissions for the viewer: post mouse events and read window positions (SIP is off on these runners, so the
# system TCC database can be written the way GitHub's own images do it).
say "- SIP: $(csrutil status 2>/dev/null | sed 's/System Integrity Protection status: //')"
limit 300 pip3 -q install --break-system-packages pillow pyobjc-framework-Quartz > "$OUT/pip.log" 2>&1
PY=$(python3 -c 'import os, sys; print(os.path.realpath(sys.executable))')
TCCDB="/Library/Application Support/com.apple.TCC/TCC.db"
grant() {  # service, client, client_type (0 = bundle id, 1 = path)
  sudo sqlite3 "$TCCDB" "INSERT OR REPLACE INTO access (service, client, client_type, auth_value, auth_reason, auth_version, indirect_object_identifier, flags, last_modified) VALUES ('$1', '$2', $3, 2, 4, 1, 'UNUSED', 0, $(date +%s));" > /dev/null 2>&1
}
for svc in kTCCServicePostEvent kTCCServiceAccessibility kTCCServiceScreenCapture; do
  for c in "$PY" /bin/bash /usr/bin/osascript; do grant "$svc" "$c" 1; done
done
grant kTCCServiceAppleEvents "$PY" 1; grant kTCCServiceAppleEvents /usr/bin/osascript 1
sudo killall tccd > /dev/null 2>&1; sleep 2
say "- Input permission (macOS check): post events $(python3 -c 'import Quartz; print("yes" if Quartz.CGPreflightPostEventAccess() else "no")' 2>/dev/null || echo "?")"

# 4. The viewer, then a self-test with numbers only: tap Current Quest, measure how much the watch screen changed,
# close the sheet, and relaunch PIP-GO so the session starts at the boot sequence.
PW="$PW" nohup python3 tools/sim-web.py "$UDID" "$BUNDLE" 6080 > "$OUT/sim-web.log" 2>&1 &
for _ in $(seq 1 20); do [ "$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:6080/)" = 200 ] && break; sleep 1; done
FRAME=$(curl -s -o /dev/null -w '%{http_code}/%{size_download}' -H "X-Pass: $PW" http://127.0.0.1:6080/frame.jpg)
say "- Viewer frame: HTTP ${FRAME%/*}, ${FRAME#*/} bytes"
[ "${FRAME%/*}" = 200 ] || die "the viewer could not read the simulator screen; no link posted"
CHANGE=$(PW="$PW" python3 - <<'PY' 2>> "$OUT/sim-web.log"
import io, json, os, time, urllib.request
from PIL import Image, ImageChops, ImageStat
H = {"X-Pass": os.environ["PW"], "Content-Type": "application/json"}
def shot():
    time.sleep(0.4)
    return Image.open(io.BytesIO(urllib.request.urlopen(urllib.request.Request("http://127.0.0.1:6080/frame.jpg?%f" % time.time(), headers=H)).read())).convert("L")
def post(path, body):
    return urllib.request.urlopen(urllib.request.Request("http://127.0.0.1:6080" + path, json.dumps(body).encode(), H)).read().decode()
before = shot()
r = post("/tap", {"x": 0.2, "y": 0.95})          # Current Quest, left half of the bottom strip
time.sleep(2.5)
after = shot()
print(round(ImageStat.Stat(ImageChops.difference(before, after)).mean[0], 1), r)
post("/tap", {"x": 0.13, "y": 0.09})             # the sheet's close button
PY
)
say "- Self-test: tap on Current Quest changed the screen by ${CHANGE:-?} (0 = input not reaching the simulator)"
sleep 2; xcrun simctl terminate "$UDID" "$BUNDLE" > /dev/null 2>&1; xcrun simctl launch "$UDID" "$BUNDLE" > /dev/null 2>&1

# 5. A public link. Cloudflare quick tunnels (no account) failed to start once (run 14), so try Cloudflare twice,
# then localhost.run, then Pinggy; all are free and need no account. Each tunnel's log tail is shown on failure.
cloudflare() {
  if ! command -v cloudflared > /dev/null; then
    limit 120 curl -sSL -o /tmp/cf.tgz https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-darwin-arm64.tgz \
      && tar -xzf /tmp/cf.tgz -C /tmp && sudo install -m 755 /tmp/cloudflared /usr/local/bin/cloudflared \
      || limit 300 brew install -q cloudflared > "$OUT/brew.log" 2>&1
  fi
  pkill -f "cloudflared tunnel" > /dev/null 2>&1
  nohup cloudflared tunnel --no-autoupdate --url http://127.0.0.1:6080 > "$OUT/cloudflared.log" 2>&1 &
  for _ in $(seq 1 45); do URL=$(grep -ao 'https://[a-z0-9-]*\.trycloudflare\.com' "$OUT/cloudflared.log" | head -1); [ -n "$URL" ] && return 0; sleep 2; done
  return 1
}
localhostrun() {
  nohup ssh -T -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ServerAliveInterval=30 -o ExitOnForwardFailure=yes \
    -R 80:127.0.0.1:6080 nokey@localhost.run > "$OUT/localhostrun.log" 2>&1 < /dev/null &
  for _ in $(seq 1 30); do URL=$(grep -ao 'https://[a-z0-9.-]*\.lhr\.life' "$OUT/localhostrun.log" | head -1); [ -n "$URL" ] && return 0; sleep 2; done
  return 1
}
pinggy() {
  nohup ssh -T -p 443 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ServerAliveInterval=30 \
    -R0:127.0.0.1:6080 a.pinggy.io > "$OUT/pinggy.log" 2>&1 < /dev/null &
  for _ in $(seq 1 30); do URL=$(grep -ao 'https://[a-z0-9.-]*\.pinggy\.link' "$OUT/pinggy.log" | head -1); [ -n "$URL" ] && return 0; sleep 2; done
  return 1
}
# Whether a public link answers, looked up through a public DNS resolver: a brand-new trycloudflare.com name does not
# resolve for its first minute or so, and the runner's own resolver then remembers "not found", which made every
# Cloudflare link fail this check and the session fall back to localhost.run links that drop after a few minutes.
answers() {
  [ "$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 --doh-url https://1.1.1.1/dns-query "$1" 2>/dev/null)" = 200 ] \
    || [ "$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "$1")" = 200 ]
}
export -f answers
URL=""; VIA=""
for t in cloudflare cloudflare pinggy localhostrun; do
  if $t; then
    answered=""
    for _ in $(seq 1 36); do answers "$URL/" && { answered=1; break; }; sleep 5; done
    if [ -n "$answered" ]; then VIA=$t; break; fi
    say "- $t gave $URL but it did not answer yet; trying the next tunnel"; URL=""
  else
    say "- $t tunnel did not start"
  fi
done
if [ -z "$URL" ]; then
  for f in cloudflared localhostrun pinggy brew; do [ -s "$OUT/$f.log" ] && { echo "--- $f.log (last lines)"; tail -6 "$OUT/$f.log"; }; done
  die "no tunnel could be opened (logs above); the simulator itself was working"
fi
say "- Public link via $VIA"
say ""
say "### Open on your laptop or phone: $URL/"
say ""
say "Enter your REMOTE_VNC_PASSWORD. Click = tap, drag = swipe, mouse wheel over the watch (or ▲/▼) = Digital Crown."
say "'Restart app (boot)' relaunches PIP-GO from its boot sequence."
say "Session ends at $(date -u -v+${MINUTES}M '+%H:%M UTC') or when you cancel this run."

echo "$URL/" > "$OUT/link.txt"
# The link page any phone can open: https://github.com/<repo>/blob/<branch>/Testing/live/LINK.md
bash tools/publish-link.sh "$URL/" "Open now, until $(date -u -v+${MINUTES}M '+%H:%M UTC'). Built from commit $(git rev-parse --short HEAD)."
echo "::notice title=Open the live watch simulator::$URL/  (enter your REMOTE_VNC_PASSWORD; open until $(date -u -v+${MINUTES}M '+%H:%M UTC'))"
# Keep the session open in this same step: GitHub stops a step's background processes when the step ends, so a
# separate keep-alive step left the link dead (run 15).
export URL VIA OUT MINUTES
MINUTES="$MINUTES" bash tools/remote-sim-keepalive.sh
