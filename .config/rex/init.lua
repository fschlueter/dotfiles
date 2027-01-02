-- Rex terminal config: only what differs from Rex's defaults.
-- Check with `rex config check`, load with `rex config reload`.
-- Bind no sequence starting with ctrl+b (tmux on remote machines) or ctrl+s (Herdr):
-- Rex would then catch the prefix instead of passing it to the program.

-- Direct keys. macos/setup.sh hidekey takes cmd+h off macOS's "Hide Rex".
rex.bind("cmd+h", "pane.focus", { direction = "left" })
rex.bind("cmd+j", "pane.focus", { direction = "down" })
rex.bind("cmd+k", "pane.focus", { direction = "up" }) -- Rex default: session picker
rex.bind("cmd+l", "pane.focus", { direction = "right" })
-- The same letters with shift: j/k tabs (listed vertically), h/l sessions
rex.bind("shift+cmd+j", "client.tab.next")
rex.bind("shift+cmd+k", "client.tab.previous")
rex.bind("shift+cmd+l", "session.next")
rex.bind("shift+cmd+h", "session.previous")
rex.bind("cmd+f", "session.switch") -- Rex default: find
rex.bind("shift+cmd+f", "client.find.open")
rex.bind("cmd+p", "pane.go_to") -- go to anything; this and the next are also Rex's defaults
rex.bind("shift+cmd+p", "client.palette.toggle")
rex.bind("cmd+o", "pane.new_floating")
rex.bind("shift+cmd+t", "client.tab.rename") -- Rex default: reopen the last closed pane

-- Prefix: cmd+s for one command, shift+cmd+s stays on until esc.
-- Key modes rather than key sequences, so that both share the bindings below.
-- exclusive: other keys are ignored meanwhile, not typed into the terminal.
rex.mode("prefix", { exclusive = true })
rex.mode("sticky", { exclusive = true })
rex.bind("cmd+s", "client.mode.enter", { name = "prefix", once = true })
rex.bind("shift+cmd+s", "client.mode.enter", { name = "sticky" }) -- Rex default: toggle the toolbar layout

local function both(key, action)
  rex.bind("prefix/" .. key, action)
  rex.bind("sticky/" .. key, action)
end

-- Sessions
both("n", "session.next")
both("p", "session.previous")
both("shift+r", "session.rename")
both("shift+x", "session.close")

-- Tabs
both("tab", "client.tab.next")
both("shift+tab", "client.tab.previous")
both("r", "client.tab.rename")
both("o", "client.tab.close_others")
both("w", "client.tab.move_to_new_window")

-- Panes
both("v", "pane.split.right") -- v and -: as in Herdr
both("-", "pane.split.down")
both("]", "pane.focus_next")
both("[", "pane.focus_previous")
both("e", "pane.rename")
both("t", "pane.move_to_new_tab")
both("f", "pane.new_floating")
both("b", "pane.balance")
both("k", "com.superlogical.terminal.clear")

both("c", "client.config.reload")

-- Annotate a Typst deck or PDF beside the focused agent and send it the notes:
-- lists the decks in the agent's working directory. Keys and options: pdf-annotate --help
rex.action{
  name = "pdf_annotate",
  title = "Annotate PDF for Agent",
  run = function(ctx)
    local _, err = rex.session.new_split{
      anchor_id = ctx.block_id,
      direction = "horizontal",
      side = "after",
      focus = true,
      layout = rex.layout.block{
        flavor = "com.superlogical.terminal.shell",
        label = "annotate",
        options = {
          command = { os.getenv("HOME") .. "/cowork/presentations/tools/pdf-annotate", "--target", ctx.block_id },
        },
      },
    }
    if err ~= nil then error(err, 0) end
  end,
}
both("a", "pdf_annotate")

-- cmd+a: focus Claude Code's band above the prompt (open questions), as in Ghostty; sends ctrl+x tab
rex.action{
  name = "focus_questions",
  title = "Focus Claude Code Questions",
  run = function()
    rex.client.queue("pane.send_key", { key = "ctrl+x" })
    rex.client.queue("pane.send_key", { key = "tab" })
  end,
}
rex.bind("cmd+a", "focus_questions")

-- cmd+y: yazi in a floating pane, in the focused pane's folder; q closes both
rex.action{
  name = "yazi_float",
  title = "Yazi in Floating Pane",
  run = function(ctx)
    local proc = rex.block.call("com.superlogical.terminal", "process", {}) or {}
    local _, err = rex.session.new_layer{
      bounds = { 0.1, 0.1, 0.8, 0.8 },
      focus = true,
      layout = rex.layout.block{
        flavor = "com.superlogical.terminal.shell",
        label = "yazi",
        -- interactive shell: y() and EDITOR come from the dotfiles
        options = { command = { "/bin/zsh", "-ic", "y" }, shell = "none", cwd = (proc.foreground or {}).cwd },
      },
    }
    if err ~= nil then error(err, 0) end
  end,
}
rex.bind("cmd+y", "yazi_float") -- Rex default: Quick Look of the links on screen

-- cmd+r: reviewr beside the focused agent, in its folder: read the diff, comment on lines (c), copy
-- the comments for the agent (y); cmd+r again or q closes it, asking first if there are unsent comments. Outside herdr it cannot send or show the last turn.
rex.action{
  name = "reviewr",
  title = "Review Diff Beside Agent",
  run = function(ctx)
    for _, window in ipairs(rex.session.view().windows or {}) do
      local here, open = false, nil
      for _, layer in ipairs(window.layers or {}) do
        for _, block in ipairs(layer.blocks or {}) do
          here = here or block.block_id == ctx.block_id
          if block.label == "reviewr" then open = block.block_id end
        end
      end
      if here and open then
        -- q rather than closing the pane: reviewr then asks about comments; focused so that the question is seen
        rex.session.focus_block{ block_id = open }
        rex.call("com.superlogical.terminal.write",
          { session_id = ctx.session_id, block_id = open, args = { data = "q" } })
        return
      end
    end
    local proc = rex.block.call("com.superlogical.terminal", "process", {}) or {}
    local _, err = rex.session.new_split{
      anchor_id = ctx.block_id,
      direction = "horizontal",
      side = "after",
      focus = true,
      layout = rex.layout.block{
        flavor = "com.superlogical.terminal.shell",
        label = "reviewr",
        -- interactive shell: reviewr() in .env/tools/reviewr installs the program if missing
        options = { command = { "/bin/zsh", "-ic", "reviewr" }, shell = "none", cwd = (proc.foreground or {}).cwd },
      },
    }
    if err ~= nil then error(err, 0) end
  end,
}
rex.bind("cmd+r", "reviewr") -- Rex default: refresh sessions

-- Resizing takes several steps: sticky only
rex.bind("sticky/left", "pane.resize", { direction = "left" })
rex.bind("sticky/right", "pane.resize", { direction = "right" })
rex.bind("sticky/up", "pane.resize", { direction = "up" })
rex.bind("sticky/down", "pane.resize", { direction = "down" })
rex.bind("sticky/shift+left", "pane.resize", { direction = "left", amount = 15 })
rex.bind("sticky/shift+right", "pane.resize", { direction = "right", amount = 15 })
rex.bind("sticky/shift+up", "pane.resize", { direction = "up", amount = 15 })
rex.bind("sticky/shift+down", "pane.resize", { direction = "down", amount = 15 })
