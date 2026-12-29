#!/bin/sh
# Copy files to the system clipboard (macOS + Linux)

case "$(uname)" in
  Darwin)
    # Built-in on macOS; handles only the first file. The path goes in as an argument:
    # inside the script text, a quote in a file name would end the string and run the rest.
    osascript -e 'on run argv' -e 'set the clipboard to (POSIX file (item 1 of argv))' -e 'end run' -- "$1"
    ;;
  Linux)
    if ! command -v xclip >/dev/null; then
      echo "Error: xclip is not installed" >&2
      exit 1
    fi
    for f in "$@"; do printf 'file://%s\n' "$f"; done \
      | xclip -selection clipboard -t text/uri-list
    ;;
esac
