#!/bin/bash
# Connects eduVPN through the app's own menu bar menu (its tunnel refuses a start from outside the app), to the
# first server listed there. Starts the app if needed. Exit code 1: no server to press within 15 s.
menus="$(dirname "$0")/menus/bin/menus"
is_off() { /usr/sbin/scutil --nc list | grep -q '(Disconnected).*\[VPN:org.eduvpn.app\]'; }

pgrep -xq eduVPN || { open -g -b org.eduvpn.app; sleep 2; }
for _ in {1..30}; do
  is_off || exit 0 # the app may connect by itself when it starts
  pid="$(pgrep -x eduVPN)" && "$menus" -x "$pid" 1 && exit 0 # group 1 of the menu: the servers
  sleep 0.5
done
exit 1
