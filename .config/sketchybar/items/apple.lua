local colors = require("colors")
local icons = require("icons")
local settings = require("settings")
local layout = require("helpers.layout")
local segment = require("helpers.segment")
local apple_menu = require("items.apple_menu")

-- First segment, as the host name in the prompt. Top: logo (icon) and arrow (label); left: a cell.
segment.cap("cap.left", "left", "left", colors.white)
local apple = sbar.add("item", "apple", {
  padding_left = 0,
  padding_right = 0,
  icon = {
    font = { family = settings.font.text, style = "Regular", size = 16.0 },
    string = icons.apple,
    color = colors.bg,
  },
  label = {
    string = segment.glyphs.right,
    font = segment.glyph_font,
    color = colors.white,
    padding_left = 0,
    padding_right = 0,
    background = { color = colors.blue, height = segment.height }, -- the front app's color
  },
  background = { color = colors.white, height = segment.height },
})

layout.on(function(left)
  apple:set({
    icon = {
      width = left and settings.cell_width or "dynamic",
      align = left and "center" or "left",
      padding_left = left and 0 or 5,
      padding_right = left and 0 or 7,
    },
    label = { drawing = not left },
  })
end)

-- left click: popup menu; right click: switch bar layout (top <-> left)
apple_menu.attach(apple)
