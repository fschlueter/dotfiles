local colors = require("colors")
local settings = require("settings")
local layout = require("helpers.layout")
local bar_display = require("helpers.bar_display")

-- Equivalent to the --bar domain: a flat strip in the terminal's background color. With position "left"
-- the bar is vertical: `height` is its thickness, items with position "left" stack from the top, "right"
-- from the bottom, and an item's `width` is its vertical extent.
-- On top it is opaque: segment.lua paints the bar's color behind the arrows. On the left it is invisible.
sbar.bar({
  display = bar_display.display(),
  topmost = "on", -- above the auto-hidden macOS menu bar
  border_width = 0,
  corner_radius = 0,
  margin = 0,
})
layout.on(function(left)
  sbar.bar({
    position = left and "left" or "top",
    height = left and settings.bar_width or settings.bar_height,
    color = left and colors.transparent or colors.bg,
    -- left: the first cell is clear of the unfolded macOS menu bar; top: of the built-in display's round corners
    padding_left = left and settings.menu_bar_height + 4 or 12,
    padding_right = left and settings.cell_margin or 12,
  })
end)
