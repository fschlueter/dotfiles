local colors = require("colors")
local icons = require("icons")
local settings = require("settings")
local segment = require("helpers.segment")
local apple_menu = require("items.apple_menu")

-- First segment, as the host name in the prompt. Top: logo (icon) and arrow (label); left: a cell.
segment.cap("left", colors.white)
local apple = segment.path("apple", colors.white, colors.blue, 5, 7, { -- blue: the front app
  icon = { font = { family = settings.font, style = "Regular", size = 16.0 }, string = icons.apple },
})

-- left click: popup menu; right click: switch bar layout (top <-> left)
apple_menu.attach(apple)
