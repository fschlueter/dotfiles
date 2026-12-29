local colors = require("colors")
local segment = require("helpers.segment")

local function text()
  return { text = os.date("%a %d %b  %H:%M"), lines = { os.date("%H:%M"), os.date("%d.%m") } }
end

-- Date and time; left bar: time above day and month
segment.cap("right", colors.cyan)
local first = text()
local cal = segment.add("calendar", {
  color = colors.cyan, fg = colors.bg, align = "right",
  text = first.text, lines = first.lines, line_size = 11.5, lift = -3,
  props = { update_freq = 30 },
})

local popup_tick = require("items.calendar_popup")(cal.item)

cal.item:subscribe({ "forced", "routine", "system_woke" }, function()
  cal.update(text())
  popup_tick()
end)
