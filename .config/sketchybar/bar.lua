local colors = require("colors")
local settings = require("settings")
local layout = require("helpers.layout")
local bar_display = require("helpers.bar_display")

-- Equivalent to the --bar domain: a flat strip in the terminal's background color, floating on the left. With position "left"
-- the bar is vertical: `height` is its thickness, items with position "left" stack from the top, "right"
-- from the bottom, and an item's `width` is its vertical extent.
-- It is opaque: on top, segment.lua paints the bar's color behind the arrows.
sbar.bar({
  display = bar_display.display(),
  topmost = "on", -- above the auto-hidden macOS menu bar
  color = colors.bg,
  border_width = 0,
})
layout.on(function(left)
  sbar.bar({
    position = left and "left" or "top",
    height = left and settings.bar_width or settings.bar_height,
    -- left: the bar floats. margin: away from the screen edge, y_offset: along it, at both ends
    margin = left and settings.bar_inset or 0,
    y_offset = left and settings.bar_inset or 0,
    corner_radius = left and 16 or 0, -- around the round ends of the cells
    -- left: the first cell is clear of the unfolded macOS menu bar; top: of the built-in display's round corners
    padding_left = left and settings.menu_bar_height + settings.cell_margin - settings.bar_inset or 12,
    padding_right = left and settings.cell_margin or 12,
  })
end)
