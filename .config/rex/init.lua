-- Rex terminal config: only what differs from Rex's defaults.
-- Check with `rex config check`, load with `rex config reload`.
-- Bind no sequence starting with ctrl+b (tmux on remote machines) or ctrl+s (Herdr):
-- Rex would then catch the prefix instead of passing it to the program.

-- Prefix: cmd+s for one command, shift+cmd+s stays on until esc (or either key again).
-- A key mode rather than key sequences, so that both share the bindings below.
-- exclusive: other keys are ignored meanwhile, not typed into the terminal.
rex.mode("prefix", { exclusive = true })
rex.bind("cmd+s", "client.mode.enter", { name = "prefix", once = true })
rex.bind("shift+cmd+s", "client.mode.enter", { name = "prefix" }) -- Rex default: toggle the toolbar layout
rex.bind("prefix/cmd+s", "client.mode.exit")
rex.bind("prefix/shift+cmd+s", "client.mode.exit")

-- Sessions
rex.bind("prefix/n", "session.next")
rex.bind("prefix/p", "session.previous")
rex.bind("prefix/shift+r", "session.rename")
rex.bind("prefix/shift+x", "session.close")

-- Tabs
rex.bind("prefix/tab", "client.tab.next")
rex.bind("prefix/shift+tab", "client.tab.previous")
rex.bind("prefix/r", "client.tab.rename")
rex.bind("prefix/o", "client.tab.close_others")
rex.bind("prefix/w", "client.tab.move_to_new_window")

-- Panes
rex.bind("prefix/]", "pane.focus_next")
rex.bind("prefix/[", "pane.focus_previous")
rex.bind("prefix/e", "pane.rename")
rex.bind("prefix/t", "pane.move_to_new_tab")
rex.bind("prefix/f", "pane.new_floating")
rex.bind("prefix/b", "pane.balance")
rex.bind("prefix/k", "com.superlogical.terminal.clear")
rex.bind("prefix/left", "pane.resize", { direction = "left" })
rex.bind("prefix/right", "pane.resize", { direction = "right" })
rex.bind("prefix/up", "pane.resize", { direction = "up" })
rex.bind("prefix/down", "pane.resize", { direction = "down" })
rex.bind("prefix/shift+left", "pane.resize", { direction = "left", amount = 15 })
rex.bind("prefix/shift+right", "pane.resize", { direction = "right", amount = 15 })
rex.bind("prefix/shift+up", "pane.resize", { direction = "up", amount = 15 })
rex.bind("prefix/shift+down", "pane.resize", { direction = "down", amount = 15 })

rex.bind("prefix/c", "client.config.reload")
