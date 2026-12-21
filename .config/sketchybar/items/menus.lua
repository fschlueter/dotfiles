local colors = require("colors")
local settings = require("settings")
local layout = require("helpers.layout")

-- Top layout only: the front app's menu row. It replaces the front app's name while shown
-- (left click on front_app: event swap_menus_and_spaces, items/front_app.lua); the left bar
-- opens the native menu instead.
-- The row's items exist only while it is shown (sketchybar keeps a window per item, README,
-- Known limits): toggle() adds or removes them.
local M = {}

local max_items = 15
local pattern = '/menu\\..*/' -- menu.1 .. menu.N and menu.padding
local menu_items = {}
local bracket, menu_padding

local function create()
  for i = 1, max_items, 1 do
    menu_items[i] = sbar.add("item", "menu." .. i, {
      padding_left = settings.paddings,
      padding_right = settings.paddings,
      drawing = false,
      icon = { drawing = false },
      label = {
        font = {
          style = settings.font.style_map["Semibold"]
        },
        padding_left = 6,
        padding_right = 6,
      },
      click_script = "$CONFIG_DIR/helpers/menus/bin/menus -s " .. i,
    })
  end

  bracket = sbar.add("bracket", { pattern }, {
    background = { color = colors.bg1 }
  })

  -- Gap after the menu block, same as front_app's to the spaces
  menu_padding = sbar.add("item", "menu.padding", {
    drawing = false,
    width = 15
  })
end

local function destroy()
  sbar.remove(bracket.name)
  sbar.remove(pattern)
end

-- Items added after the load come last in the bar's order (right of the spaces), but the row
-- belongs right of front_app. SbarLua has no move command, so the CLI moves them.
local move_cmd = "sketchybar"
do
  local prev = "front_app"
  for i = 1, max_items do
    move_cmd = move_cmd .. " --move menu." .. i .. " after " .. prev
    prev = "menu." .. i
  end
  move_cmd = move_cmd .. " --move menu.padding after " .. prev
end

-- The space before the first menu goes into front_app's padding_right (outside the
-- bracket background); only `inner_gap` stays inside the block.
local inner_gap = 8
local app_pad = nil  -- front_app's own padding_right

-- Screen x right of front_app at its own padding (where the row would start)
local function row_start()
  local app = sbar.query("front_app")
  app_pad = app_pad or app.geometry.padding_right
  for _, rect in pairs(app.bounding_rects or {}) do
    return rect.origin[1] + rect.size[1] + app_pad
  end
end

-- Clicks press the hidden native menu bar item, so its popup opens at the native x.
-- Each menu.i therefore gets the native item's x/width (`menus -L`: title, x, width).
-- menu.1 (the app-name menu) lies under apple/front_app: hidden here, right-click front_app.
local menus_gen = 0  -- bumped per update and on hide: a late `menus -L` result is dropped
local function update_menus()
  menus_gen = menus_gen + 1
  local gen = menus_gen
  sbar.exec("$CONFIG_DIR/helpers/menus/bin/menus -L", function(menus)
    if gen ~= menus_gen then return end
    sbar.set(pattern, { drawing = false })
    menu_padding:set({ drawing = true })
    local cursor = row_start()
    local first = true
    local id = 1
    for line in string.gmatch(menus, '[^\r\n]+') do
      if id > max_items then break end
      local title, x, w = line:match("^(.-)\t(%-?%d+)\t(%d+)$")
      x, w = tonumber(x), tonumber(w)
      if id > 1 then
        local gap = (cursor and x) and x - cursor or -1
        if gap >= 0 then
          if first then
            local inside = math.min(gap, inner_gap)
            sbar.set("front_app", { padding_right = app_pad + gap - inside })
            gap, first = inside, false
          end
          menu_items[id]:set({
            label = { string = title, width = w, align = "center",
                      padding_left = 0, padding_right = 0 },
            padding_left = gap, padding_right = 0, drawing = true,
          })
          cursor = x + w
        else  -- no position or no room: plain layout
          menu_items[id]:set({
            label = { string = title or line, width = "dynamic", align = "left",
                      padding_left = 6, padding_right = 6 },
            padding_left = settings.paddings, padding_right = settings.paddings,
            drawing = true,
          })
          cursor = nil
        end
      end
      id = id + 1
    end
  end)
end

local shown = false  -- the row's items exist
local placed = false -- ... and are in place (move_cmd is through)

-- restore_app: give front_app its name and padding back (not on a layout switch: front_app's
-- applier has set them for the new layout already)
local function hide(restore_app)
  menus_gen = menus_gen + 1
  shown, placed = false, false
  destroy()
  if restore_app then
    sbar.set("front_app", { label = { drawing = true }, padding_right = app_pad })
  end
end

-- Swaps the front app's name and its menus; the icon stays as the toggle back
function M.toggle()
  if layout.is_left() then return end
  if shown then return hide(true) end
  shown = true
  create()
  sbar.set("front_app", { label = { drawing = false } })
  sbar.exec(move_cmd, function()
    if not shown then return end
    placed = true
    update_menus()
  end)
end

-- The front app changed (called by items/front_app.lua)
function M.app_switched()
  if placed then update_menus() end
end

layout.on(function(_)
  if shown then hide(false) end
end)

return M
