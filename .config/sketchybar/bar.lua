local colors = require("colors")
local settings = require("settings")
local layout = require("helpers.layout")
local bar_display = require("helpers.bar_display")

-- Equivalent to the --bar domain: invisible itself, only its items show. With position "left"
-- the bar is vertical: `height` is its thickness, items with position "left" stack from the top, "right"
-- from the bottom, and an item's `width` is its vertical extent.
-- The macOS menu bar would show through, so layout.sh keeps it auto-hidden.
sbar.bar({
  display = bar_display.display(),
  topmost = "on", -- above the auto-hidden macOS menu bar
  color = colors.transparent,
  border_width = 0,
  corner_radius = 0,
  margin = 0,
})
layout.on(function(left)
  sbar.bar({
    position = left and "left" or "top",
    height = left and settings.bar_width or settings.bar_height,
    -- left: along the bar, starts below the unfolded macOS menu bar (applied at both ends)
    y_offset = left and settings.menu_bar_height or 0,
    padding_left = left and 4 or 12, -- top: clear of the built-in display's round corners
    padding_right = left and 4 or 12,
  })
end)
