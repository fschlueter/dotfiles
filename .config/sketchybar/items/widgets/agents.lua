-- Coding agents in the terminal, after the spaces: a robot that sets them apart from the spaces, then one cell per state
-- with their number: those that ask something, have just finished, and work. A state without agents is hidden,
-- without any also the robot. A click goes to the
-- state's first agent, the next click to the next one.
local colors = require("colors")
local icons = require("icons")
local segment = require("helpers.segment")
local aerospace = require("helpers.shell").aerospace

-- Whose agents: "rex", or "herdr" as the way back until the move to Rex is complete
local multiplexer = "rex"
-- The script through which everything reaches the terminal multiplexer
local term = "$HOME/.agents/scripts/term --in " .. multiplexer
-- First line: the focused window; then one line per agent, with tabs between the fields
local list = aerospace .. " list-windows --focused --format '%{window-id}|%{app-name}|%{window-title}' 2>/dev/null | head -1 | grep . || echo;"
  .. term .. " agents 2>/dev/null | /opt/homebrew/bin/jq -r"
  .. " '.[] | [.state, .pane, (.front // false | tostring), .session // \"\"] | join(\"\\t\")'"
-- Is this the window that shows the agents (Rex: of this session)?
local shows = {
  rex = function(app, title, session) return app == "Rex" and title:sub(-#session - 3) == " - " .. session end,
  herdr = function(app, title) return app == "Ghostty" and title:match("^herdr") ~= nil end,
}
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
local seen = {}     -- panes looked at since then. herdr calls them idle by itself, Rex does not
local shown = {}    -- state -> its agents { pane, session }

local function show(out)
  local panes, now = { blocked = {}, done = {}, working = {} }, {}
  local app, title = tostring(out):match("^%d+|([^|\n]*)|([^\n]*)")
  for status, pane, front, session in tostring(out):gmatch("(%l+)\t(%S+)\t(%l+)\t([^\n]*)") do
    now[pane] = status
    if status ~= "done" then
      finished[pane], seen[pane] = nil, nil
    elseif before[pane] and before[pane] ~= "done" then
      finished[pane] = os.time()
    end
    if status == "done" and front == "true" and app and shows[multiplexer](app, title, session) then seen[pane] = true end
    if panes[status] and (status ~= "done" or not seen[pane] and os.time() - (finished[pane] or 0) < fresh_time) then
      table.insert(panes[status], { pane = pane, session = session })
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
    local agent = panes[clicks % #panes + 1]
    clicks = clicks + 1
    -- The pause: Rex needs a moment to show the session and change the window's title
    sbar.exec(term .. " focus " .. agent.pane .. " >/dev/null; sleep 0.3; " .. aerospace
      .. " list-windows --all --format '%{window-id}|%{app-name}|%{window-title}'", function(out)
      for id, app, title in tostring(out):gmatch("(%d+)|([^|\n]*)|([^\n]*)") do
        if shows[multiplexer](app, title, agent.session) then
          sbar.exec(aerospace .. " focus --window-id " .. id)
          return
        end
      end
    end)
  end)
end
