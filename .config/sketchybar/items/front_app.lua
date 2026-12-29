local colors = require("colors")
local settings = require("settings")
local layout = require("helpers.layout")
local segment = require("helpers.segment")
local app_icons = require("helpers.app_icons")
local front_app_name = require("helpers.front_app_name")
local app_menu = require("items.app_menu")

-- The focused app, as the path in the prompt. Top: name (icon) and arrow (label); left: the app's icon in a cell.
-- Left click: popup with the app's menus (items/app_menu.lua), right click: the native app menu.
local front_app = sbar.add("item", "front_app", {
  padding_left = 0,
  padding_right = 0,
  icon = { color = colors.bg },
  label = {
    string = segment.glyphs.right,
    font = segment.glyph_font,
    color = colors.blue,
    padding_left = 0,
    padding_right = 0,
    background = { color = colors.strip, height = segment.height }, -- the spaces' color
  },
  background = { color = colors.blue, height = segment.height },
  updates = true,
})

local current_name
local function draw()
  local name = current_name or ""
  front_app:set({
    icon = { string = layout.is_left() and (app_icons[name] or app_icons["Default"]) or name },
  })
end

layout.on(function(left)
  front_app:set({
    icon = {
      font = left and "sketchybar-app-font:Regular:16.0" or segment.text_font,
      width = left and settings.cell_width or "dynamic",
      align = left and "center" or "left",
      padding_left = left and 0 or 7,
      padding_right = left and 0 or 7,
    },
    label = { drawing = not left },
  })
  draw()
end)

local current_app
local gen = 0  -- a slow Ghostty title query must not overwrite a newer app's name
local function update()
  gen = gen + 1
  local my_gen = gen
  front_app_name.focused(current_app, function(name)
    if my_gen ~= gen then return end
    current_name = name
    draw()
  end)
end

front_app:subscribe("front_app_switched", function(env)
  current_app = env.INFO
  update()
end)
front_app:subscribe("front_window_changed", function()
  if current_app then update() end
end)
local menu = app_menu(front_app)
front_app:subscribe("mouse.clicked", function(env)
  if env.BUTTON == "right" then
    sbar.exec("$CONFIG_DIR/helpers/menus/bin/menus -s 1")
  else
    menu.on_toggle()
  end
end)
