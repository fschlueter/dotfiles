-- Background of the left bar, from the first cell to the bar's bottom. The bar's own one always has the same
-- distance to both ends of the screen, and a bracket takes its height from a single item in a vertical bar
-- (v2.24.1 src/bar.c, src/group.c). So it is an item as long as the bar, added first to lie below the cells;
-- its negative padding lets the cells start at its top.
local colors = require("colors")
local settings = require("settings")
local layout = require("helpers.layout")
local bar_display = require("helpers.bar_display")

local panel = sbar.add("item", "panel", {
  padding_left = 0,
  icon = { drawing = false },
  label = { width = settings.bar_width, padding_left = 0, padding_right = 0 },
  background = { color = colors.bg, border_color = colors.accent, border_width = 1,
                 corner_radius = 14 }, -- larger: the square corners of the end cells would cover the border
})

local M = {}

-- Fits it to the bar's display; also after a display change (display_watch.lua)
function M.fit()
  local left = layout.is_left()
  panel:set({ drawing = left })
  if not left then return end
  local id = tonumber(bar_display.display()) or 1 -- the main display is the first
  for _, display in ipairs(sbar.query("displays") or {}) do
    if display["arrangement-id"] == id then
      local top = settings.bar_top[bar_display.is_builtin() and "builtin" or "other"]
      local length = math.floor(display.frame.h) - top - settings.bar_bottom
      sbar.bar({ padding_left = top - settings.bar_bottom })
      panel:set({ padding_right = settings.cell_margin - length, background = { height = length } })
    end
  end
end
layout.on(M.fit)

return M
