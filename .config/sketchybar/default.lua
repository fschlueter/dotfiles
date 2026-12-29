local settings = require("settings")
local colors = require("colors")

local layout = require("helpers.layout")

-- Equivalent to the --default domain.
sbar.default({
  updates = "when_shown",
  icon = {
    font = {
      family = settings.font.text,
      style = settings.font.style_map["Bold"],
      size = 14.0
    },
    color = colors.fg,
    padding_left = settings.paddings,
    padding_right = settings.paddings,
    background = { image = { corner_radius = 9 } },
  },
  label = {
    font = {
      family = settings.font.text,
      style = settings.font.style_map["Semibold"],
      size = 12.0
    },
    color = colors.fg,
    padding_left = settings.paddings,
    padding_right = settings.paddings,
  },
  background = {
    corner_radius = 0,
    border_width = 0,
    border_color = colors.bg2,
    image = {
      corner_radius = 9,
      border_color = colors.dim,
      border_width = 1
    }
  },
  popup = {
    background = {
      border_width = 1,
      corner_radius = 0,
      border_color = colors.popup.border,
      color = colors.popup.bg,
      shadow = { drawing = false },
    },
  },
  padding_left = 5,
  padding_right = 5,
  scroll_texts = true,
})
-- Per layout (helpers/layout.lua re-applies them on a switch)
layout.defaults(function(left)
  return { y_offset = 0, background = { height = left and 28 or 26 } }
end)
