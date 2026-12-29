local colors = require("colors")
local settings = require("settings")
local layout = require("helpers.layout")
local bar_display = require("helpers.bar_display")

-- Equivalent to the --bar domain. With position "left" the bar is vertical: `height` is its thickness,
-- items with position "left" stack from the top, "right" from the bottom, and an item's `width` is its
-- vertical extent.
-- Top: a floating strip in the terminal's background color, which segment.lua also paints behind the arrows.
-- Left: invisible, its background is the item `panel` (items/panel.lua).
sbar.bar({
  display = bar_display.display(),
  topmost = "on", -- above the auto-hidden macOS menu bar
  border_color = colors.accent,
  corner_radius = settings.bar_radius,
})
layout.on(function(left)
  sbar.bar({
    position = left and "left" or "top",
    color = left and colors.transparent or colors.bg,
    height = left and settings.bar_width or settings.bar_height,
    border_width = left and 0 or 1,
    -- distances to the screen. margin: left: away from the edge, top: at both ends; y_offset: the other way round
    margin = left and settings.bar_inset or settings.bar_side_inset,
    y_offset = left and settings.bar_bottom or settings.bar_inset,
    -- left: set with the panel's length (items/panel.lua)
    padding_left = not left and settings.cell_margin or nil,
    padding_right = settings.cell_margin,
  })
end)
