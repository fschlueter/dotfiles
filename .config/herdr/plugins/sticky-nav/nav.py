#!/usr/bin/env python3
"""Sticky navigation for Herdr: runs in a popup, which receives every key until it closes.

h/j/k/l, arrows  focus pane            n / p, 1..9  next / previous tab, tab N
J / K            next / prev workspace v / -        split right / down
z                zoom                  f            fuzzy finder (herdr-bar; ends this mode)
Esc, q, Enter, prefix (ctrl+s), ctrl+c  leave

Bound in config.toml as a [[keys.command]] of type "popup". Herdr ties a popup to the tab it
was opened in, so tab and workspace switches reopen it (as this plugin's pane "nav").
"""
import json
import os
import select
import signal
import socket
import sys
import termios
import tty

SOCKET = os.environ.get("HERDR_SOCKET_PATH") or os.path.expanduser("~/.config/herdr/herdr.sock")
FOCUS = {
    "h": "left", "j": "down", "k": "up", "l": "right",
    "\x1b[D": "left", "\x1b[B": "down", "\x1b[A": "up", "\x1b[C": "right",
    "\x1bOD": "left", "\x1bOB": "down", "\x1bOA": "up", "\x1bOC": "right",
}
SWITCHES_TAB = set("np123456789JK")
FINDER = "f"
HELP = (
    ("h j k l", "focus pane"),
    ("n p 1-9", "switch tab"),
    ("J K", "workspace"),
    ("v -", "split"),
    ("z", "zoom"),
    ("f", "fuzzy finder"),
    ("Esc", "leave"),
)
LEAVE = {"\x1b", "q", "\r", "\n", "\x13", "\x03", ""}


def call(method, **params):
    """One API request; returns its result, raises RuntimeError on an API error."""
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
        sock.settimeout(3)
        sock.connect(SOCKET)
        request = {"id": "sticky-nav", "method": method, "params": params}
        sock.sendall(json.dumps(request).encode() + b"\n")
        with sock.makefile("rb") as stream:
            response = json.loads(stream.readline())
    if "error" in response:
        raise RuntimeError(response["error"].get("code", "error"))
    return response["result"]


def focused_workspace(workspaces):
    return next(i for i, ws in enumerate(workspaces) if ws["focused"])


def step_workspace(delta):
    workspaces = call("workspace.list")["workspaces"]
    target = workspaces[(focused_workspace(workspaces) + delta) % len(workspaces)]
    call("workspace.focus", workspace_id=target["workspace_id"])


def switch_tab(delta=0, index=None):
    workspaces = call("workspace.list")["workspaces"]
    workspace = workspaces[focused_workspace(workspaces)]
    tabs = call("tab.list", workspace_id=workspace["workspace_id"])["tabs"]
    if index is None:
        active = [tab["tab_id"] for tab in tabs].index(workspace["active_tab_id"])
        index = (active + delta) % len(tabs)
    if index < len(tabs):
        call("tab.focus", tab_id=tabs[index]["tab_id"])


def handle(key):
    if key in FOCUS:
        call("pane.focus_direction", direction=FOCUS[key])
    elif key in ("n", "p"):
        switch_tab(delta=1 if key == "n" else -1)
    elif len(key) == 1 and key in "123456789":
        switch_tab(index=int(key) - 1)
    elif key in ("J", "K"):
        step_workspace(1 if key == "J" else -1)
    elif key in ("v", "-"):
        call("pane.split", direction="right" if key == "v" else "down", focus=True)
    elif key == "z":
        call("pane.zoom", mode="toggle")


def replace_popup(keys):
    """Handles keys in a process that outlives this popup, then opens the next popup: this one
    in the new tab, or the finder (Herdr allows one popup at a time)."""
    if os.fork():
        os.wait()  # normally ended earlier, by the popup closing
        return
    os.setsid()
    signal.signal(signal.SIGHUP, signal.SIG_IGN)
    following = {"plugin_id": "felix.sticky-nav", "entrypoint": "nav"}
    try:
        for key in keys:
            if key in LEAVE:
                following = None
                break
            if key == FINDER:
                following = {"plugin_id": "herdr-bar", "entrypoint": "bar"}
                break
            try:
                handle(key)
            except (RuntimeError, ValueError, StopIteration):
                pass  # e.g. no neighbour pane; go on with the next key
        call("popup.close")
        if following:
            call("plugin.pane.open", **following)
    finally:
        os._exit(0)


def read_keys(fd):
    """The keys of one read; an escape sequence counts as one key. [""] at end of input."""
    data = os.read(fd, 64).decode(errors="ignore")
    if data == "\x1b" and select.select([fd], [], [], 0.03)[0]:
        data += os.read(fd, 64).decode(errors="ignore")
    if not data:
        return [""]
    keys = []
    while data:
        size = 3 if data[:2] in ("\x1b[", "\x1bO") else 1
        keys.append(data[:size])
        data = data[size:]
    return keys


def show(error=""):
    """Draws the key list, with an API error below it."""
    lines = [f" \x1b[1m{keys:<9}\x1b[0m{action}" for keys, action in HELP]
    lines.append(f" \x1b[31m{error[:22]}\x1b[0m")
    sys.stdout.write("\x1b[?25l\x1b[2J\x1b[H" + "\r\n".join(lines))
    sys.stdout.flush()


def main():
    fd = sys.stdin.fileno()
    saved = termios.tcgetattr(fd)
    tty.setraw(fd)
    try:
        show()
        while True:
            keys = read_keys(fd)
            for i, key in enumerate(keys):
                if key in LEAVE:
                    return
                if key in SWITCHES_TAB or key == FINDER:
                    replace_popup(keys[i:])
                    break
                try:
                    handle(key)
                    show()
                except (RuntimeError, OSError, ValueError, StopIteration) as error:
                    show(str(error))
    finally:
        termios.tcsetattr(fd, termios.TCSADRAIN, saved)


if __name__ == "__main__":
    main()
