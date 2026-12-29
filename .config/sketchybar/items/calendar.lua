local colors = require("colors")
local segment = require("helpers.segment")

local function text()
  return { text = os.date("%a %d %b  %H:%M"), left = os.date("%H:%M"), left2 = os.date("%a %d") }
end

-- Date and time; left bar: time above weekday and day
segment.cap("cap.right", "right", "right", colors.cyan)
local first = text()
local cal = segment.add("calendar", {
  color = colors.cyan, fg = colors.bg, align = "right",
  text = first.text, left = first.left, left2 = first.left2,
  props = { update_freq = 30 },
})

local popup_tick = require("items.calendar_popup")(cal.item)

cal.item:subscribe({ "forced", "routine", "system_woke" }, function()
  cal.update(text())
  popup_tick()
end)
