-- Rex terminal config, migrated from tmux, Herdr and iTerm2.
-- Only what differs from Rex's defaults. Check with `rex config check`, load with `rex config reload`.

-- tmux, prefix ctrl+b
rex.bind("ctrl+b>ctrl+s", "pane.send_key", { key = "ctrl+b" })
rex.bind("ctrl+b>ctrl+b", "pane.send_key", { key = "ctrl+b" }) -- prefix twice sends it to the program

-- Herdr, prefix ctrl+s
rex.bind("ctrl+s>a", "session.switch")
rex.bind("ctrl+s>ctrl+s", "pane.send_key", { key = "ctrl+s" }) -- prefix twice sends it to the program

-- iTerm2; these four replace Rex defaults
rex.bind("alt+left", "pane.focus_previous")
rex.bind("alt+right", "pane.focus_next")
rex.bind("shift+cmd+left", "client.tab.move", { direction = "backward" })
rex.bind("shift+cmd+right", "client.tab.move", { direction = "forward" })
