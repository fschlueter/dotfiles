#!/usr/bin/env bash
# Restarts sketchybar when its display list is stale: after a wake or display change it
# sometimes keeps old display data (e.g. one display, sized like another one) and lays out
# the bar for the wrong screen; a reload keeps that data, only a restart refreshes it.
# Run by display_watch.lua once display changes settle. Compares only the display count
# (sketchybar vs AeroSpace), twice 1 s apart; at most one restart per minute, logged to
# wake.log.
set -uo pipefail

# sketchybar runs scripts with a minimal PATH
export PATH="/opt/homebrew/bin:$PATH"

cache="$HOME/.cache/sketchybar"
stamp="$cache/display_restart"
log() { printf '%s display_check: %s\n' "$(gdate '+%F %T.%3N')" "$*" >> "$cache/wake.log"; }

# Counts "sketchybar AeroSpace"; returns 1 when a query fails (an empty sketchybar answer
# counts as a failure, so a busy bar is not mistaken for a stale one)
counts() {
  local bar real
  bar="$(sketchybar --query displays | grep -c '"UUID"')"
  real="$(aerospace list-monitors --count)" || return 1
  [ "$bar" -gt 0 ] && [ -n "$real" ] || return 1
  echo "$bar $real"
}
stale() { local bar real; read -r bar real <<< "$1"; [ "$bar" != "$real" ]; }

c="$(counts)" && stale "$c" || exit 0
# AeroSpace may lag behind right after a wake: restart only if the mismatch persists
sleep 1
c="$(counts)" && stale "$c" || exit 0
read -r bar real <<< "$c"

if [ -f "$stamp" ] && [ $(( $(date +%s) - $(stat -f %m "$stamp") )) -lt 60 ]; then
  log "sketchybar $bar displays, AeroSpace $real; restarted < 60 s ago, skipped"
  exit 0
fi
mkdir -p "$cache"
log "sketchybar $bar displays, AeroSpace $real; restarting"
# launchd stops and starts the job itself (and KeepAlive restarts it if this gets killed
# along with sketchybar); the stamp only after a successful request
if out="$(launchctl kickstart -k "gui/$(id -u)/sh.brew.sketchybar" 2>&1)"; then
  touch "$stamp"
else
  log "kickstart failed: $out"
fi
