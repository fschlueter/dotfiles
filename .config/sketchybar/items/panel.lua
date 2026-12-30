-- Background of the bar. Top: the bar's own, a floating strip in the terminal's background color, which segment.lua
-- also paints behind the arrows; on the built-in display an image that fades out toward the notch.
-- Left: the item `panel`, from the first cell to the bar's bottom, faded out in the middle. The bar's own one always has the same
-- distance to both ends of the screen, and a bracket takes its height from a single item in a vertical bar
-- (v2.24.1 src/bar.c, src/group.c). So it is an item as long as the bar, added first to lie below the cells;
-- its negative padding lets the cells start at its top.
local colors = require("colors")
local settings = require("settings")
local layout = require("helpers.layout")
local bar_display = require("helpers.bar_display")
local pixel_art = require("helpers.pixel_art")

local panel = sbar.add("item", "panel", {
  padding_left = 0,
  icon = { drawing = false },
  label = { width = settings.bar_width, padding_left = 0, padding_right = 0 },
  background = { color = colors.transparent },
})

local M = {}

-- The bar's display, as sketchybar lists it
local function display()
  local id = tonumber(bar_display.display()) or 1 -- the main display is the first
  for _, d in ipairs(sbar.query("displays") or {}) do
    if d["arrangement-id"] == id then return d end
  end
end

-- Image properties of a w x h pt background that fades out toward its middle
local written = {}
local function faded(w, h, gap, fade)
  local path = string.format("%s/bar_fade_%dx%d_%08x.png", pixel_art.dir, w, h, colors.bg)
  if not written[path] then written[path] = pixel_art.write_fade(path, w, h, colors.bg, gap, fade) end
  return { drawing = true, string = path, corner_radius = settings.bar_radius }
end

local function top_background()
  local d = bar_display.is_builtin() and display()
  if not d then return sbar.bar({ color = colors.bg, image = { drawing = false } }) end
  local screen = math.floor(d.frame.w)
  sbar.bar({ color = colors.transparent, image = faded(screen - 2 * settings.bar_side_inset, settings.bar_height,
                                                       screen * settings.notch_width, settings.notch_fade) })
end

-- Fits it to the bar's display; also after a display change (display_watch.lua)
function M.fit()
  local left = layout.is_left()
  panel:set({ drawing = left })
  if not left then return top_background() end
  sbar.bar({ color = colors.transparent, image = { drawing = false } })
  local d = display()
  if not d then return end
  local top = settings.bar_top[bar_display.is_builtin() and "builtin" or "other"]
  local length = math.floor(d.frame.h) - top - settings.bar_bottom
  sbar.bar({ padding_left = top - settings.bar_bottom })
  panel:set({ padding_right = settings.cell_margin - length, background = {
    height = length, image = faded(settings.bar_width, length, settings.left_gap, settings.left_fade) } })
end
layout.on(M.fit)

return M
