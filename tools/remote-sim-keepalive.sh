#!/usr/bin/env bash
# Keeps the live simulator open for MINUTES. Every minute it checks the viewer and the public link. If the link stops
# answering (free tunnels can drop), it opens a new Cloudflare link and publishes it once it answers. If the session
# had to fall back to localhost.run or Pinggy (they drop after a few minutes), it keeps trying Cloudflare alongside
# and moves the link page to Cloudflare as soon as that answers, leaving the old link up for anyone already on it.
MINUTES=${MINUTES:-60}
OUT=${OUT:-remote-out}
VIA=${VIA:-cloudflare}
END=$(( $(date +%s) + MINUTES * 60 ))
UNTIL=$(date -u -r "$END" '+%H:%M UTC')
echo "Session open until $UNTIL: ${URL:-$(cat "$OUT/link.txt" 2>/dev/null)}"
type answers > /dev/null 2>&1 || answers() {
  [ "$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 --doh-url https://1.1.1.1/dns-query "$1" 2>/dev/null)" = 200 ] \
    || [ "$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "$1")" = 200 ]
}
PENDING=""; PENDING_SINCE=0; n=1
start_cloudflare() {   # a new quick tunnel, checked on later rounds (it can take a minute or two to resolve)
  n=$((n + 1)); pkill -f "cloudflared tunnel" > /dev/null 2>&1
  nohup cloudflared tunnel --no-autoupdate --url http://127.0.0.1:6080 > "$OUT/cloudflared-$n.log" 2>&1 &
  PENDING=""
  for _ in $(seq 1 45); do PENDING=$(grep -ao 'https://[a-z0-9-]*\.trycloudflare\.com' "$OUT/cloudflared-$n.log" | head -1); [ -n "$PENDING" ] && break; sleep 2; done
  PENDING_SINCE=$(date +%s)
  echo "opened Cloudflare link ${PENDING:-(none)}; publishing it once it answers"
}
if [ "$VIA" != cloudflare ] && command -v cloudflared > /dev/null; then
  # The start-up Cloudflare tunnel may still be running and simply not resolving yet: give it the first chance.
  if pgrep -f "cloudflared tunnel" > /dev/null && PENDING=$(grep -ao 'https://[a-z0-9-]*\.trycloudflare\.com' "$OUT/cloudflared.log" 2>/dev/null | tail -1) && [ -n "$PENDING" ]; then
    PENDING_SINCE=$(date +%s); echo "waiting for Cloudflare link $PENDING to answer"
  else
    start_cloudflare
  fi
fi
misses=0; told=""
while [ "$(date +%s)" -lt "$END" ]; do
  sleep 60; caffeinate -u -t 1 > /dev/null 2>&1
  curl -s -o /dev/null --max-time 5 http://127.0.0.1:6080/ || echo "viewer not answering"
  if answers "${URL}/"; then misses=0; else misses=$((misses + 1)); fi
  if [ -n "$PENDING" ] && answers "$PENDING/"; then
    URL=$PENDING; PENDING=""; misses=0; VIA=cloudflare
    echo ""; echo "### NEW link: $URL/"; echo "::notice title=New live simulator link::$URL/"
    bash tools/publish-link.sh "$URL/" "Open now (new link, more stable than the previous one), until $UNTIL."
  elif [ -n "$PENDING" ] && [ $(( $(date +%s) - PENDING_SINCE )) -gt 300 ]; then
    echo "Cloudflare link did not answer in 5 minutes; trying another"; start_cloudflare
  fi
  if [ "$misses" -ge 2 ] && [ -z "$told" ]; then
    told=1; echo "link stopped answering; a new Cloudflare link replaces it once it answers"
    bash tools/publish-link.sh "" "The link stopped working; a new one is being opened (a few minutes). Refresh this page."
    [ -z "$PENDING" ] && start_cloudflare
  fi
  [ "$misses" = 0 ] && told=""
  echo "alive · $(( (END - $(date +%s)) / 60 )) min left · link ${URL}/ $([ "$misses" = 0 ] && echo ok || echo "not answering ($misses)")"
done
echo "Session ended after $MINUTES minutes"
bash tools/publish-link.sh "" "**Session ended** at $(date -u '+%H:%M UTC'). Start a new one from Actions › Remote watch simulator › Run workflow."
