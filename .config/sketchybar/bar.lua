local colors = require("colors")
local settings = require("settings")
local layout = require("helpers.layout")
local bar_display = require("helpers.bar_display")

-- Equivalent to the --bar domain. With position "left" the bar is vertical: `height` is its thickness,
-- items with position "left" stack from the top, "right" from the bottom, and an item's `width` is its
-- vertical extent.
-- Top: a flat strip in the terminal's background color, which segment.lua also paints behind the arrows.
-- Left: invisible, its background is the item `panel` (items/panel.lua).
sbar.bar({
  display = bar_display.display(),
  topmost = "on", -- above the auto-hidden macOS menu bar
  border_width = 0,
})
layout.on(function(left)
  sbar.bar({
    position = left and "left" or "top",
    color = left and colors.transparent or colors.bg,
    height = left and settings.bar_width or settings.bar_height,
    -- left: the bar floats. margin: away from the screen edge, y_offset: along it, at both ends
    margin = left and settings.bar_inset or 0,
    y_offset = left and settings.bar_bottom or 0,
    -- top: clear of the built-in display's round corners; left: set with the panel's length (items/panel.lua)
    padding_left = not left and 12 or nil,
    padding_right = left and settings.cell_margin or 12,
  })
end)
