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
# Runs a command for at most N seconds (macOS has no timeout(1)); a stuck step can never hold a session again.
limit() { local n=$1; shift; "$@" & local pid=$!; ( sleep "$n"; kill -9 "$pid" 2>/dev/null ) & local w=$!; wait "$pid"; local rc=$?; kill "$w" 2>/dev/null; return $rc; }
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
# Open the Simulator window inside the logged-in desktop session.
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
caffeinate -dimsu > /dev/null 2>&1 &
caffeinate -u -t 3 > /dev/null 2>&1

# Lit share of a screen image (0–100), measured and deleted at once; the image is never kept or viewed.
lit() { .venv-art/bin/python -c 'import sys;from PIL import Image;im=Image.open(sys.argv[1]).convert("L");h=im.histogram();print(round(100*sum(h[24:])/sum(h),1))' "$1" 2>/dev/null; rm -f "$1"; }

# Screen Sharing's service has no Screen Recording permission on these runners, so it streams black (run 6:
# Mac screen 13.5 % lit, stream 0.0 %). GitHub's images grant their own permissions the same way: add rows to the
# system TCC database when it is writable (SIP off), then restart the services.
say "- SIP: $(csrutil status 2>/dev/null | sed 's/System Integrity Protection status: //')"
TCCDB="/Library/Application Support/com.apple.TCC/TCC.db"
grant() {  # service, client, client_type (0 = bundle id, 1 = path)
  sudo sqlite3 "$TCCDB" "INSERT OR REPLACE INTO access (service, client, client_type, auth_value, auth_reason, auth_version, indirect_object_identifier, flags, last_modified) VALUES ('$1', '$2', $3, 2, 4, 1, 'UNUSED', 0, $(date +%s));" 2>&1
}
GRANTED=0
for svc in kTCCServiceScreenCapture kTCCServicePostEvent kTCCServiceAccessibility; do
  for c in com.apple.screensharing.agent com.apple.screensharing com.apple.RemoteDesktopAgent com.apple.RemoteManagementAgent; do
    out=$(grant "$svc" "$c" 0) && GRANTED=$((GRANTED + 1)) || echo "    tcc $svc $c: $out"
  done
  for c in /System/Library/CoreServices/RemoteManagement/screensharingd.bundle/Contents/MacOS/screensharingd \
           /System/Library/CoreServices/RemoteManagement/ScreensharingAgent.bundle/Contents/MacOS/ScreensharingAgent \
           /System/Library/CoreServices/RemoteManagement/ARDAgent.app/Contents/MacOS/ARDAgent; do
    [ -e "$c" ] || continue
    out=$(grant "$svc" "$c" 1) && GRANTED=$((GRANTED + 1)) || echo "    tcc $svc $c: $out"
  done
done
say "- Screen Recording / input permissions written for Screen Sharing: $GRANTED rows"
# System Events types the unlock password below; let it (and osascript) post keystrokes.
for svc in kTCCServiceAccessibility kTCCServicePostEvent; do
  grant "$svc" com.apple.systemevents 0 > /dev/null; grant "$svc" /usr/bin/osascript 1 > /dev/null
  grant "$svc" /System/Library/CoreServices/System\ Events.app/Contents/MacOS/System\ Events 1 > /dev/null
done
grant kTCCServiceAppleEvents /usr/bin/osascript 1 > /dev/null
sudo killall tccd > /dev/null 2>&1

# 2b. Unlock the desktop. Session 8 showed the runner's session logged in but LOCKED (the lock screen asks for an
# account password nobody has). Set a random password (never printed), type it at the lock screen through System
# Events (read from the environment, not the command line), then turn screen locking off for this session.
limit 240 pip3 -q install --break-system-packages pyobjc-framework-Quartz > /dev/null 2>&1
session() { python3 -c 'import Quartz; d = Quartz.CGSessionCopyCurrentDictionary() or {}; print("user=%s locked=%s" % (d.get("kCGSSessionUserNameKey", "?"), "yes" if d.get("CGSSessionScreenIsLocked") else "no"))' 2>/dev/null || echo "unknown"; }
say "- Desktop session: $(session)"
say "- Accounts: $(dscl . list /Users UniqueID | awk '$2 >= 500 {printf "%s(%s) ", $1, $2}')· console: $(stat -f%Su /dev/console) · loginwindow runs as: $(ps -axo user=,comm= | awk '/loginwindow$/ {print $1}' | sort -u | tr '\n' ' ')"
DESK=$(openssl rand -hex 12); echo "::add-mask::$DESK"
if limit 30 sudo sysadminctl -resetPasswordFor "$ME" -newPassword "$DESK" >> "$OUT/desktop.log" 2>&1; then say "- Account password set for unlocking"; else say "- WARN · could not set the account password (desktop.log)"; fi
caffeinate -u -t 2 > /dev/null 2>&1
export DESK
limit 20 osascript -e 'tell application "System Events" to keystroke (system attribute "DESK")' -e 'delay 0.4' \
  -e 'tell application "System Events" to key code 36' >> "$OUT/desktop.log" 2>&1
sleep 4
limit 20 sysadminctl -screenLock off -password "$DESK" >> "$OUT/desktop.log" 2>&1
defaults write com.apple.screensaver askForPassword -int 0 > /dev/null 2>&1
unset DESK
say "- Desktop session after unlock: $(session)"

# 3. Screen Sharing with a VNC password (the runner's GUI session is already logged in). kickstart's -setvncpw and dscl do not take effect on GitHub's macOS 26
# runners (run 2), so write the VNC password file directly (the documented obfuscated format), allow VNC-password
# sign-ins, and restart the service. The browser viewer then asks for the password only.
KICK=/System/Library/CoreServices/RemoteManagement/ARDAgent.app/Contents/Resources/kickstart
sudo "$KICK" -configure -allowAccessFor -allUsers -privs -all > "$OUT/kickstart.log" 2>&1
sudo "$KICK" -activate -configure -access -on -restart -agent -console >> "$OUT/kickstart.log" 2>&1
PW="$PW" python3 -c '
import os
key = bytes.fromhex("1734516E8BA8C5E2FF1C39567390ADCA")
pw = os.environ["PW"].encode()[:8].ljust(16, b"\0")
print(bytes(a ^ b for a, b in zip(pw, key)).hex().upper())' | sudo tee /Library/Preferences/com.apple.VNCSettings.txt > /dev/null
sudo chmod 600 /Library/Preferences/com.apple.VNCSettings.txt
sudo defaults write /Library/Preferences/com.apple.RemoteManagement VNCLegacyConnectionsEnabled -bool true
sudo defaults write /Library/Preferences/com.apple.RemoteManagement ScreenSharingReqPermEnabled -bool false
sudo launchctl enable system/com.apple.screensharing >/dev/null 2>&1
sudo launchctl load -w /System/Library/LaunchDaemons/com.apple.screensharing.plist >/dev/null 2>&1
sudo launchctl kickstart -k system/com.apple.screensharing >/dev/null 2>&1
for _ in $(seq 1 30); do nc -z localhost 5900 2>/dev/null && break; sleep 2; done
TYPES=$(python3 -c '
import socket
s = socket.create_connection(("127.0.0.1", 5900), 10)
s.recv(12); s.sendall(b"RFB 003.008\n")
n = s.recv(1)[0]; print(" ".join(str(t) for t in s.recv(n)))' 2>&1)
say "- Screen Sharing offers sign-in types: ${TYPES:-none} (2 = VNC password)"
case " $TYPES " in *" 2 "*) ;; *) die "Screen Sharing does not offer VNC-password sign-in on this runner (types: $TYPES)";; esac

# Screen Sharing lists Apple's username sign-ins before the VNC password, and viewers take the first one they
# support. A small relay on 5901 offers only the VNC password (tools/rfb-vnc-only.py); everything goes through it.
python3 tools/rfb-vnc-only.py 5901 5900 > "$OUT/relay.log" 2>&1 &
for _ in $(seq 1 15); do nc -z localhost 5901 2>/dev/null && break; sleep 1; done

# Prove the password signs in through the relay: connect and authenticate only (no screen capture).
pip3 -q install --break-system-packages vncdotool websockify >/dev/null 2>&1 || pip3 -q install vncdotool websockify >/dev/null 2>&1
if vncdo -s 127.0.0.1::5901 -p "$PW" -t 30 pause 0.2 > "$OUT/vnc-check.log" 2>&1; then
  say "- VNC password accepted by Screen Sharing"
  # Is the Mac's own screen lit, and does the stream carry it? (numbers only)
  screencapture -x /tmp/console-check.png > /dev/null 2>&1; CONSOLE=$(lit /tmp/console-check.png)
  vncdo -s 127.0.0.1::5901 -p "$PW" -t 30 capture /tmp/stream-check.png > /dev/null 2>&1; STREAM=$(lit /tmp/stream-check.png)
  say "- Lit share: Mac screen ${CONSOLE:-?} %, Screen Sharing stream ${STREAM:-?} %"
  # Same desktop on both? A big gap means the viewer gets a different screen (lock or login window).
  GAP=$(python3 -c "print(abs(float('${CONSOLE:-0}') - float('${STREAM:-0}')))" 2>/dev/null || echo "?")
  say "- Stream vs desktop gap: ${GAP} points (small = the viewer sees the runner's desktop)"
  if [ "${STREAM%.*}" = "0" ] && [ "${CONSOLE%.*}" != "0" ]; then
    # Restart the Screen Sharing processes so they pick up the new permission, then measure again.
    sudo killall screensharingd ScreensharingAgent > /dev/null 2>&1
    sudo launchctl kickstart -k system/com.apple.screensharing > /dev/null 2>&1
    for _ in $(seq 1 20); do nc -z localhost 5900 2>/dev/null && break; sleep 2; done; sleep 3
    vncdo -s 127.0.0.1::5901 -p "$PW" -t 30 capture /tmp/stream-check.png > /dev/null 2>&1; STREAM=$(lit /tmp/stream-check.png)
    say "- After restarting Screen Sharing: stream ${STREAM:-?} %"
  fi
  [ "${STREAM%.*}" = "0" ] && die "Screen Sharing still streams black on this runner (no Screen Recording permission); no link posted"
else
  scrub; tail -8 "$OUT/vnc-check.log"
  die "the VNC password was not accepted by Screen Sharing (log above); no link posted"
fi

# 4. noVNC in the browser + Cloudflare quick tunnel (no account).
git clone -q --depth 1 --branch v1.5.0 https://github.com/novnc/noVNC.git noVNC 2>/dev/null || git clone -q --depth 1 https://github.com/novnc/noVNC.git noVNC
websockify --web noVNC 6080 127.0.0.1:5901 > "$OUT/websockify.log" 2>&1 &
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
say "Enter your REMOTE_VNC_PASSWORD (password only, no username). Click = tap, scroll wheel = Digital Crown (hover the watch), drag = swipe."
say "In the Simulator menu: Device › Home for the watch face; Features › Toggle Appearance not needed."
say "Session ends at $(date -u -v+${MINUTES}M '+%H:%M UTC') or when you cancel this run."

# 5. Keep the session alive; relaunch nothing (your taps drive the app).
END=$(( $(date +%s) + MINUTES * 60 ))
while [ "$(date +%s)" -lt "$END" ]; do
  sleep 60; caffeinate -u -t 1 > /dev/null 2>&1      # keep the display awake
  echo "alive · $(( (END - $(date +%s)) / 60 )) min left"
done
say "- Session ended after $MINUTES minutes"
