local colors = require("colors")
local settings = require("settings")
local layout = require("helpers.layout")
local segment = require("helpers.segment")
local app_icons = require("helpers.app_icons")
local front_app_name = require("helpers.front_app_name")
local menus = require("items.menus")

-- The focused app, as the path in the prompt. Top: name (icon) and arrow (label); left click shows the
-- app's menus next to it (items/menus.lua), right click opens the native app menu.
-- Left: the app's icon in a cell; any click opens the native app menu.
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
  menus.app_switched()
end)
front_app:subscribe("front_window_changed", function()
  if current_app then update() end
end)
-- top: shows or hides the app's menu row (also from the shell, by --trigger)
sbar.add("event", "swap_menus_and_spaces")
front_app:subscribe("swap_menus_and_spaces", menus.toggle)

front_app:subscribe("mouse.clicked", function(env)
  if layout.is_left() or env.BUTTON == "right" then
    sbar.exec("$CONFIG_DIR/helpers/menus/bin/menus -s 1")
  else
    sbar.trigger("swap_menus_and_spaces")
  end
end)
