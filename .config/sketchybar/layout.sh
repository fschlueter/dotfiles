#!/usr/bin/env bash
# Switch the sketchybar layout: layout.sh [top|left|toggle|auto] (default: toggle)
# Also sets AeroSpace's left/top gaps so windows don't cover the bar.
# auto (run at load and on display changes): puts the bar on the built-in display, or on the main one
# while the built-in is off (lid closed). When the bar moved to another screen since the last auto run,
# picks top for the built-in, left for any other; so a manual switch stays until the bar moves.
set -euo pipefail

# sketchybar click scripts run with a minimal PATH
export PATH="/opt/homebrew/bin:$PATH"

dir="$(cd "$(dirname "$0")" && pwd)"

# One run at a time: a display change sends several display_change events at once. Later runs wait,
# then see bar_display already updated and exit (auto). A lock older than 5 s is taken over; the
# PID in it keeps an overtaken run's exit from removing its successor's lock.
lock="${TMPDIR:-/tmp}/sketchybar-layout.lock"
for _ in $(seq 50); do
  mkdir "$lock" 2>/dev/null && break
  sleep 0.1
done
mkdir -p "$lock"
echo $$ > "$lock/pid"
trap '[ "$(cat "$lock/pid" 2>/dev/null)" = $$ ] && rm -rf "$lock"' EXIT
trap 'exit 1' INT TERM HUP

state="$dir/layout"
current="$(cat "$state" 2>/dev/null || echo top)"

# Where the bar is, read by bar.lua at load. Line 1: sketchybar's `display` (arrangement id or
# "main"); line 2: the screen's name
where="$dir/bar_display"
builtin_uuid=37D8832A-2D66-02CA-B9F7-8F30A301B230 # sketchybar --query displays
{ read -r display; read -r screen; } 2>/dev/null < "$where" || true

case "${1:-toggle}" in
  top|left) next="$1" ;;
  toggle) [ "$current" = left ] && next=top || next=left ;;
  auto)
    main="$(aerospace list-monitors --format '%{monitor-is-main}|%{monitor-name}' \
      | sed -n 's/^true|//p')"
    displays="$(sketchybar --query displays)"
    [ -n "$main" ] && [ -n "$displays" ] || exit 0
    old_display="${display-}" old_screen="${screen-}"
    display="$(jq -r --arg u "$builtin_uuid" '.[] | select(.UUID == $u) | ."arrangement-id"' <<< "$displays")"
    if [ -n "$display" ]; then screen=built-in; else display=main screen="$main"; fi
    [ "$display" = "$old_display" ] || sketchybar --bar display="$display"
    if [ "$screen" = "$old_screen" ]; then
      printf '%s\n' "$display" "$screen" > "$where" # the arrangement id can change alone
      exit 0
    fi
    [ "$screen" = built-in ] && next=top || next=left
    ;;
  *) echo "usage: $0 [top|left|toggle|auto]" >&2; exit 1 ;;
esac

# AeroSpace outer gaps: the usual 10 (left) / 12 (top); on the display the bar is on they start 10 below or beside
# the bar (settings.lua). The built-in display's gap counts from below its notch. External monitors get
# `extra` more everywhere (inner, right and bottom gaps: ../aerospace/aerospace.toml.in).
extra=5
read -r gap_left gap_top gap_notch < <(lua -e "s = dofile('$dir/settings.lua')
  print(s.bar_inset + s.bar_width + 10, s.bar_top_inset + s.bar_height + 10,
    s.bar_top_inset + s.bar_height + 10 - s.notch_height)")
# hidden in both layouts; the setting covers all displays
osascript -e 'tell application "System Events" to set autohide menu bar of dock preferences to true' \
  || echo "layout.sh: menu bar not hidden: allow sketchybar to control System Events (Automation)" >&2
left="[{ monitor.\"built-in\" = 10 }, $((10 + extra))]"
top="[{ monitor.\"built-in\" = 12 }, $((12 + extra))]"
if [ "$next" = left ]; then
  [ "${screen-}" = built-in ] && left="[{ monitor.\"built-in\" = $gap_left }, $((10 + extra))]" \
    || left="[{ monitor.main = $((gap_left + extra)) }, { monitor.\"built-in\" = 10 }, $((10 + extra))]"
else
  [ "${screen-}" = built-in ] && top="[{ monitor.\"built-in\" = $gap_notch }, $((12 + extra))]" \
    || top="[{ monitor.\"built-in\" = 12 }, { monitor.main = $((gap_top + extra)) }, $((12 + extra))]"
fi

# aerospace.toml is rendered from the tracked aerospace.toml.in, so the gaps leave the repo clean
aero="$dir/../aerospace/render.sh"
if [ -x "$aero" ]; then
  "$aero" "$left" "$top"
  aerospace reload-config || true
fi

echo "$next" > "$state"
# only after a done switch, so that a failed one is retried
[ -n "${main-}" ] && printf '%s\n' "$display" "$screen" > "$where"
# live switch, no reload (helpers/layout.lua)
sketchybar --trigger layout_switch LAYOUT="$next"
