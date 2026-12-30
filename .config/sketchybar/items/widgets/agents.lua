-- Coding agents in the terminal, after the spaces: a robot that sets them apart from the spaces, then one cell per state
-- with their number: those that ask something, have just finished, and work. A state without agents is hidden,
-- without any also the robot. A click goes to the
-- state's first agent, the next click to the next one.
local colors = require("colors")
local icons = require("icons")
local segment = require("helpers.segment")
local aerospace = require("helpers.shell").aerospace

-- The script through which everything reaches the terminal multiplexer (herdr)
local term = "$HOME/.agents/scripts/term"
local list = term .. " agents 2>/dev/null | /opt/homebrew/bin/jq -r '.[] | .state + \" \" + .pane'"
-- Agents stay "done" until they are focused, also for days: only new ones count, this long
local fresh_time = 30 * 60

local states = { "blocked", "done", "working" }
local segments = segment.tail({
  { "agents", { hidden = true, color = colors.magenta, fg = colors.bg, text = icons.agent.robot,
                text_size = 17.0, rise = 1 } },
  { "agents.blocked", { hidden = true, color = colors.alert, fg = 0xffffffff, text_size = 16.0, line_size = 18.0,
                        props = { update_freq = 5, updates = true } } },
  { "agents.done", { hidden = true, color = colors.green, fg = colors.bg } },
  { "agents.working", { hidden = true, rise = 1 } },
})
local robot, cells = segments[1], { table.unpack(segments, 2) }
local before = {}   -- pane -> status at the last poll
local finished = {} -- pane -> time it became done
local shown = {}    -- state -> its panes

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
  before, shown = now, panes
  robot.update({ hidden = not (panes.blocked[1] or panes.done[1] or panes.working[1]) })
  for i, state in ipairs(states) do
    local count = #panes[state]
    local lines = { icons.agent[state], tostring(count) }
    if count == 0 then lines = nil end -- keeps the old text
    cells[i].update({ hidden = count == 0, lines = lines })
  end
end
cells[1].item:subscribe({ "routine", "forced" }, function() sbar.exec(list, show) end)

for i, state in ipairs(states) do
  local clicks = 0
  cells[i].item:subscribe("mouse.clicked", function()
    local panes = shown[state] or {}
    if #panes == 0 then return end
    local pane = panes[clicks % #panes + 1]
    clicks = clicks + 1
    sbar.exec(term .. " focus " .. pane .. " >/dev/null; id=$(" .. aerospace
      .. " list-windows --all --format '%{window-id}|%{app-name}|%{window-title}' | sed -n 's/|Ghostty|herdr.*//p' | head -1);"
      .. " [ -n \"$id\" ] && " .. aerospace .. " focus --window-id \"$id\"")
  end)
end
