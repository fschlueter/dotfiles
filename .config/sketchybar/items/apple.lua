local colors = require("colors")
local icons = require("icons")
local settings = require("settings")
local layout = require("helpers.layout")
local segment = require("helpers.segment")
local apple_menu = require("items.apple_menu")

-- First segment, as the host name in the prompt. Top: logo (icon) and arrow (label); left: a cell.
segment.cap("left", colors.white)
local apple = segment.path("apple", {
  color = colors.white,
  pad_left = 5, pad_right = 7,
  props = { icon = { font = { family = settings.font, style = "Regular" }, string = icons.apple } },
})

layout.on(function(left) apple:set({ icon = { font = { size = left and 21.0 or 16.0 } } }) end)

-- left click: popup menu; right click: switch bar layout (top <-> left)
apple_menu.attach(apple)
