#!/usr/bin/env bash
# Second step of the remote simulator: keeps the viewer, tunnel and simulator running for MINUTES, then ends.
MINUTES=${MINUTES:-60}
END=$(( $(date +%s) + MINUTES * 60 ))
echo "Session open until $(date -u -v+${MINUTES}M '+%H:%M UTC'): $(cat remote-out/link.txt 2>/dev/null)"
while [ "$(date +%s)" -lt "$END" ]; do
  sleep 60; caffeinate -u -t 1 > /dev/null 2>&1
  curl -s -o /dev/null http://127.0.0.1:6080/ || echo "viewer not answering"
  echo "alive · $(( (END - $(date +%s)) / 60 )) min left"
done
echo "Session ended after $MINUTES minutes"
