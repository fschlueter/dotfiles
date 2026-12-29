-- Next calendar event of today, from 90 minutes before its start until 5 minutes after it: title (top bar
-- only; +1, +2, ... for further events in that time) and time left, on its calendar's color; yellow in the last
-- 10 minutes. A click opens the calendar's popup.
local colors = require("colors")
local icons = require("icons")
local segment = require("helpers.segment")
local shorten = require("helpers.shorten")

local ahead, soon, after = 90, 10, 5 -- minutes
local max_title = 16 -- characters: the top bar's right side ends at the notch
local query_interval = 5 * 60
local calendar_colors = { ["Work"] = colors.red, ["Regular Meetings"] = colors.orange, ["Privat"] = colors.green }
local other_color = colors.blue
local command = "/opt/homebrew/bin/icalBuddy -n -ea -b '' -iep datetime,title -po datetime,title"
  .. " -ps '| ~~ |' -tf '%H:%M' eventsToday 2>/dev/null"

local seg = segment.add("next_event", {
  hidden = true, color = other_color, fg = colors.bg, props = { update_freq = 30, updates = true },
})
local events = {} -- { minute of the day, title, color }, in order
local queried = 0

local function draw()
  local now = os.date("*t")
  now = now.hour * 60 + now.min
  local event, more = nil, 0
  for _, e in ipairs(events) do
    local left = e[1] - now
    if left >= -after and left <= ahead then
      if event then more = more + 1 else event = e end
    end
  end
  if not event then return seg.update({ hidden = true }) end
  local left = event[1] - now
  local time = left > 0 and left .. "m" or "now"
  local others = more > 0 and " +" .. more or ""
  local title = shorten(event[2], max_title - #others) .. others
  seg.update({
    hidden = false, lines = { icons.event, time }, text = icons.event .. " " .. title .. " " .. time,
    color = left <= soon and colors.yellow or event[3],
  })
end

local function read(out)
  events = {}
  for line in tostring(out):gmatch("[^\n]+") do
    local datetime, title = line:match("^(.-) ~~ (.*)$")
    -- "..." first: began before today
    local hour, min = (datetime or ""):match("^[^.]-(%d%d?):(%d%d)")
    if hour then
      -- icalBuddy ends the title with the calendar's name: "title (Work)"
      local name, calendar = title:match("^(.*) (%b())$")
      local color = calendar and calendar_colors[calendar:sub(2, -2)] or other_color
      events[#events + 1] = { hour * 60 + min, name or title, color }
    end
  end
  table.sort(events, function(a, b) return a[1] < b[1] end)
  draw()
end

seg.item:subscribe({ "routine", "forced", "system_woke" }, function(env)
  if env.SENDER ~= "routine" or os.time() - queried >= query_interval then
    queried = os.time()
    sbar.exec(command, read)
  else
    draw()
  end
end)
seg.item:subscribe("mouse.clicked", function() sbar.exec("sketchybar --trigger popup_toggle ITEM=calendar") end)
