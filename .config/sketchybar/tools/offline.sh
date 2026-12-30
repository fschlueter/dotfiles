#!/usr/bin/env bash
# Checks the config without touching the bar: runs it on a stand-in for SbarLua (offline.lua, mock_bar.lua).
#   offline.sh [check] [CONFIG_DIR]   switch and popups (also run by .githooks/pre-commit)
#   offline.sh switch  [CONFIG_DIR]   a fresh load in a layout and a live switch to it set the same properties
#   offline.sh popups  [CONFIG_DIR]   every popup opens and closes cleanly in both layouts
#   offline.sh load    [CONFIG_DIR]   Lua time and number of calls of a load
# HOME is redirected, so the files the config writes to ~/.cache/sketchybar stay untouched.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
conf="$(cd "${2:-$here/..}" && pwd)"
home="$(mktemp -d "${TMPDIR:-/tmp}/sketchybar-offline.XXXXXX")"
trap 'rm -rf "$home"' EXIT
mkdir -p "$home/.cache"
ln -s "$HOME/.config" "$home/.config"
ln -s "$HOME/.local" "$home/.local"
env HOME="$home" CONFIG_DIR="$conf" lua "$here/offline.lua" "$conf" "${1:-check}"
