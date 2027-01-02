#!/usr/bin/env bash
# Opens a Rex window with a new session in $HOME on the focused AeroSpace workspace (alt-enter in aerospace.toml.in).
# Rex's own "New Window" shows the session of the last window, hence the separate session.
# Needs Remote Control (Rex: Settings > General > Client Info); without it, or if Rex isn't running, it only brings Rex up.
set -euo pipefail
PATH="/opt/homebrew/bin:$PATH"

# the Rex app on this Mac: with others connected (iPhone), rex asks for a target
client="$(rex --autostart=false --timeout 3s client ls --json |
    jq -r '[.clients[] | select(.info.kind == "app" and .principal.transport == "unix") | .client_id][0] // empty')" || client=""
rex_do() { rex --autostart=false --timeout 3s -C "$client" "do" "$@" >/dev/null; }
windows() { aerospace list-windows --monitor all --app-bundle-id com.superlogical.rex --format '%{window-id}' | sort; }

workspace="$(aerospace list-workspaces --focused)"
old="$(windows)"
if [[ -z $old || -z $client ]] || ! rex_do client.window.new; then
    open -a Rex
    exit
fi

new=""
for _ in {1..30}; do
    new="$(comm -13 <(echo "$old") <(windows) | head -1)"
    [[ -n $new ]] && break
    sleep 0.1
done
[[ -n $new ]] || { echo "rex-window: no new Rex window appeared" >&2; exit 1; }

aerospace move-node-to-workspace --window-id "$new" "$workspace" 2>/dev/null # "already there" is fine
aerospace focus --window-id "$new"
session="$(rex --autostart=false new --cwd "$HOME")"
# acts on the window used last, i.e. the new one
rex_do session.select session_id="$session"
