#!/bin/bash

# @raycast.schemaVersion 1
# @raycast.title yazi
# @raycast.mode silent
# @raycast.currentDirectoryPath ~
# @raycast.icon 🦆

# Colors of the Ghostty theme as kitty options (kitty.conf sets none); without a theme file kitty keeps its own
colors=()
theme_file="$("$HOME/.local/bin/theme" --file terminal)"
if [[ -f $theme_file ]]; then
    while read -r option; do
        colors+=(-o "$option")
    done < <(sed -nE \
        -e 's/^palette *= *([0-9]+) *= *#?([0-9a-fA-F]{6}) *$/color\1=#\2/p' \
        -e 's/^(background|foreground) *= *#?([0-9a-fA-F]{6}) *$/\1=#\2/p' \
        -e 's/^cursor-color *= *#?([0-9a-fA-F]{6}) *$/cursor=#\1/p' \
        -e 's/^cursor-text *= *#?([0-9a-fA-F]{6}) *$/cursor_text_color=#\1/p' \
        -e 's/^selection-(background|foreground) *= *#?([0-9a-fA-F]{6}) *$/selection_\1=#\2/p' "$theme_file")
fi

open -na kitty --args "${colors[@]}" --title=yazi -e /opt/homebrew/bin/yazi

