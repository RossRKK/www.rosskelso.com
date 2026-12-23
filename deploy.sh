#!/usr/bin/env bash
# deploy.sh — publish www.rosskelso.com.
#
# styx rebuilds main every 5 minutes; this pushes, then kicks the rebuild so
# you don't wait for the tick.
#
#   ./deploy.sh          push main, trigger the build on styx, show the log
#   ./deploy.sh --status what's live right now, no push
set -euo pipefail
cd "$(dirname "$0")"

# The tailnet name: styx does not accept SSH from the public internet.
TARGET="${STYX:-root@styx}"
SSH=(ssh -o StrictHostKeyChecking=accept-new "$TARGET")

if [ "${1:-}" = "--status" ]; then
  "${SSH[@]}" 'cat /var/lib/website/deployed; systemctl status website-update --no-pager -n 20'
  exit
fi

# This repo is colocated git+jj. Under jj the git HEAD is detached, so the
# branch check below never passes — what deploys is the main bookmark, and the
# thing to guard is work sitting ahead of it.
if [ -d .jj ]; then
  ahead=$(jj log --no-graph --ignore-working-copy -r 'main..@ ~ empty()' \
    -T 'change_id.short() ++ " " ++ description.first_line() ++ "\n"')
  if [ -n "$ahead" ]; then
    echo "these commits are ahead of the main bookmark and won't deploy:"
    echo "$ahead"
    echo "move it first:  jj bookmark set main -r @   (or -r @- to leave the working copy out)"
    exit 1
  fi
  echo ">> pushing main"
  jj git push --bookmark main
else
  branch=$(git rev-parse --abbrev-ref HEAD)
  [ "$branch" = "main" ] || { echo "on branch '$branch' — styx deploys main"; exit 1; }

  echo ">> pushing main"
  git push origin main
fi

echo ">> building on styx"
# --wait: exit status follows the build, so a broken commit fails here. The
# previous build stays live either way; the unit only moves the symlink on success.
"${SSH[@]}" 'systemctl start --wait website-update.service' \
  || { "${SSH[@]}" 'journalctl -u website-update -n 40 --no-pager'; exit 1; }
"${SSH[@]}" 'journalctl -u website-update -n 5 --no-pager -o cat'
