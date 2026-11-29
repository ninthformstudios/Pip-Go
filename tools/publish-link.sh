#!/usr/bin/env bash
# Saves the live simulator link to Testing/live/LINK.md on the branch, so it can be opened from a phone (GitHub's
# mobile view cannot expand a running step's log) and read by anyone helping. Uses a separate worktree so the
# running session's files are untouched; the commit carries [skip ci] and Testing/** is ignored by the build.
# Usage: publish-link.sh "<link or empty>" "<status line>"
set -uo pipefail
LINK=${1:-}; STATUS=${2:-}
REF=${GITHUB_REF_NAME:-$(git rev-parse --abbrev-ref HEAD)}
WT=$(mktemp -d)/live
git fetch -q --depth 1 origin "$REF" && git worktree add -q -f "$WT" FETCH_HEAD || exit 0
mkdir -p "$WT/Testing/live"
{
  echo "# PIP-GO live simulator"
  echo
  if [ -n "$LINK" ]; then echo "## [Open the live watch simulator]($LINK)"; echo; echo "$LINK"; echo; fi
  echo "$STATUS"
  echo
  echo "Password: your \`REMOTE_VNC_PASSWORD\` secret. Click = tap, drag = swipe, mouse wheel or ▲/▼ = Digital Crown."
  echo
  echo "Run: ${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-}/actions/runs/${GITHUB_RUN_ID:-} · updated $(date -u '+%Y-%m-%d %H:%M UTC')"
} > "$WT/Testing/live/LINK.md"
cd "$WT" || exit 0
git config user.name "pipgo-ci"; git config user.email "pipgo-ci@users.noreply.github.com"
git add Testing/live/LINK.md
git commit -q -m "Live simulator link [skip ci]" || exit 0
for _ in 1 2 3; do
  git push -q origin "HEAD:$REF" 2>/dev/null && { echo "link page updated: Testing/live/LINK.md"; exit 0; }
  git fetch -q --depth 1 origin "$REF" && git reset -q --soft FETCH_HEAD && git commit -q -m "Live simulator link [skip ci]"
  sleep 3
done
echo "could not update the link page"
