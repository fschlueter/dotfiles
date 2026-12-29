-- Coding agents in herdr, by what they need: number of those that ask something (red), else of those that
-- have just finished (green), else of the working ones (quiet). Hidden without any. A click goes to the
-- longest known one, the next click to the next.
local colors = require("colors")
local icons = require("icons")
local segment = require("helpers.segment")
local aerospace = require("helpers.shell").aerospace

local herdr = "$HOME/.local/bin/herdr"
local list = herdr .. " agent list 2>/dev/null | /opt/homebrew/bin/jq -r"
  .. " '.result.agents[]? | .agent_status + \" \" + .pane_id'"
-- herdr keeps agents "done" until they are focused in it, also for days: only new ones count, this long
local fresh_time = 30 * 60

local seg = segment.add("widgets.agents", { hidden = true, props = { update_freq = 5, updates = true } })
local before = {}   -- pane -> status at the last poll
local finished = {} -- pane -> time it became done
local shown = {}    -- the panes counted now
local clicks = 0

local looks = {
  blocked = { color = colors.red, fg = colors.bg },
  done = { color = colors.green, fg = colors.bg },
  working = { color = colors.strip, fg = colors.fg },
}

local last_state
local function show(out)
  local panes, now = { blocked = {}, done = {}, working = {} }, {}
  for status, pane in tostring(out):gmatch("(%S+) (%S+)") do
    now[pane] = status
    if status ~= "done" then
      finished[pane] = nil
    elseif before[pane] and before[pane] ~= "done" then
      finished[pane] = os.time()
    end
    if panes[status] and (status ~= "done" or os.time() - (finished[pane] or 0) < fresh_time) then
      table.insert(panes[status], pane)
    end
  end
  before = now
  local state = panes.blocked[1] and "blocked" or panes.done[1] and "done" or panes.working[1] and "working"
  if state ~= last_state then clicks, last_state = 0, state end
  shown = panes[state] or {}
  if not state then return seg.update({ hidden = true }) end
  seg.update({ hidden = false, lines = { icons.agent, tostring(#shown) }, color = looks[state].color, fg = looks[state].fg })
end
seg.item:subscribe({ "routine", "forced" }, function() sbar.exec(list, show) end)

seg.item:subscribe("mouse.clicked", function()
  if #shown == 0 then return end
  local pane = shown[clicks % #shown + 1]
  clicks = clicks + 1
  sbar.exec(herdr .. " agent focus " .. pane .. " >/dev/null; id=$(" .. aerospace
    .. " list-windows --all --format '%{window-id}|%{app-name}|%{window-title}' | sed -n 's/|Ghostty|herdr.*//p' | head -1);"
    .. " [ -n \"$id\" ] && " .. aerospace .. " focus --window-id \"$id\"")
end)
