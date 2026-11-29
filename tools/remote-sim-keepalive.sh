#!/usr/bin/env bash
# Keeps the live simulator open for MINUTES. Every minute it checks the viewer and the public link; if the link stops
# answering (free tunnels can drop), it restarts Cloudflare and prints the NEW link in this log.
MINUTES=${MINUTES:-60}
OUT=${OUT:-remote-out}
END=$(( $(date +%s) + MINUTES * 60 ))
echo "Session open until $(date -u -v+${MINUTES}M '+%H:%M UTC'): ${URL:-$(cat "$OUT/link.txt" 2>/dev/null)}"
misses=0
while [ "$(date +%s)" -lt "$END" ]; do
  sleep 60; caffeinate -u -t 1 > /dev/null 2>&1
  curl -s -o /dev/null --max-time 5 http://127.0.0.1:6080/ || echo "viewer not answering"
  if [ "$(curl -s -o /dev/null -w '%{http_code}' --max-time 15 "${URL}/")" = 200 ]; then misses=0; else misses=$((misses + 1)); fi
  if [ "$misses" -ge 2 ]; then
    echo "link stopped answering; opening a new Cloudflare link"
    pkill -f "cloudflared tunnel" > /dev/null 2>&1; pkill -f "localhost.run|pinggy" > /dev/null 2>&1
    nohup cloudflared tunnel --no-autoupdate --url http://127.0.0.1:6080 > "$OUT/cloudflared-2.log" 2>&1 &
    for _ in $(seq 1 45); do NEW=$(grep -ao 'https://[a-z0-9-]*\.trycloudflare\.com' "$OUT/cloudflared-2.log" | head -1); [ -n "$NEW" ] && break; sleep 2; done
    if [ -n "$NEW" ]; then URL=$NEW; misses=0; echo ""; echo "### NEW link (the old one stopped): $URL/"; echo "::notice title=New live simulator link::$URL/"
      bash tools/publish-link.sh "$URL/" "Open now (new link: the previous one stopped), until $(date -u -r "$END" '+%H:%M UTC')."; fi
  fi
  echo "alive · $(( (END - $(date +%s)) / 60 )) min left · link ${URL}/ $([ "$misses" = 0 ] && echo ok || echo "not answering ($misses)")"
done
echo "Session ended after $MINUTES minutes"
bash tools/publish-link.sh "" "**Session ended** at $(date -u '+%H:%M UTC'). Start a new one from Actions › Remote watch simulator › Run workflow."
