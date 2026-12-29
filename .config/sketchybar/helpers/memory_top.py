"""Prints the programs using the most memory, largest first: "<GB>\t<name>" per line.

Usage: memory_top.py <number of programs>

Memory is top's MEM, the footprint shown as "Memory" in Activity Monitor (with compressed memory). top may
read it for all processes (setuid root) and needs about 1 s for that. The processes of a program are summed:
those of an app bundle under the app's name, others under their executable's.
"""
import ctypes
import os
import re
import subprocess
import sys

GB = {"B": 2**-30, "K": 2**-20, "M": 2**-10, "G": 1, "T": 2**10}
libc = ctypes.CDLL(None)


def path_of(pid):
    buffer = ctypes.create_string_buffer(4096)
    libc.proc_pidpath(pid, buffer, len(buffer))
    return os.fsdecode(buffer.value)


def program(pid, command):
    path = path_of(pid)
    if "/com.apple.WebKit." in path:  # web pages: launchd's children, so ask for the app they work for
        try:  # not in the SDK's headers
            path = path_of(libc.responsibility_get_pid_responsible_for_pid(pid)) or path
        except AttributeError:
            pass
    app = re.search(r"/([^/]+)\.app/", path)  # the outermost one: helpers have bundles of their own
    if app:
        return app[1]
    if "/claude/versions/" in path:  # the executable's name is the version
        return "Claude Code"
    name = os.path.basename(path) or command  # the kernel has no path
    return "Python" if re.fullmatch(r"python[\d.]*", name) else name


top = subprocess.run(["/usr/bin/top", "-l", "1", "-stats", "pid,mem,command"], stdout=subprocess.PIPE,
                     universal_newlines=True, errors="replace", check=True).stdout
used = {}
for pid, size, unit, command in re.findall(r"^(\d+)\s+(\d+)([BKMGT])[+-]?\s+(.*?)\s*$", top, re.MULTILINE):
    name = program(int(pid), command)
    used[name] = used.get(name, 0) + int(size) * GB[unit]
for name in sorted(used, key=used.get, reverse=True)[:int(sys.argv[1])]:
    print(f"{used[name]:.1f}\t{name}")
