#!/usr/bin/env bash
# Restarts sketchybar when its display list is stale: after a wake or display change it
# sometimes keeps old display data (e.g. one display, sized like another one) and lays out
# the bar for the wrong screen; a reload keeps that data, only a restart refreshes it.
# Run by display_watch.lua once display changes settle. Compares only the display count
# (sketchybar vs AeroSpace); at most one restart per minute, logged to wake.log.
set -uo pipefail

# sketchybar runs scripts with a minimal PATH
export PATH="/opt/homebrew/bin:$PATH"

cache="$HOME/.cache/sketchybar"
stamp="$cache/display_restart"
log() { printf '%s display_check: %s\n' "$(gdate '+%F %T.%3N')" "$*" >> "$cache/wake.log"; }

bar="$(sketchybar --query displays | grep -c '"UUID"')"
real="$(aerospace list-monitors --count)" || exit 0
[ -n "$real" ] && [ "$bar" != "$real" ] || exit 0

if [ -f "$stamp" ] && [ $(( $(date +%s) - $(stat -f %m "$stamp") )) -lt 60 ]; then
  log "sketchybar $bar displays, AeroSpace $real; restarted < 60 s ago, skipped"
  exit 0
fi
mkdir -p "$cache"
touch "$stamp"
log "sketchybar $bar displays, AeroSpace $real; restarting"
# launchd stops and starts the job itself, so this also completes when run by sketchybar
launchctl kickstart -k "gui/$(id -u)/sh.brew.sketchybar"
