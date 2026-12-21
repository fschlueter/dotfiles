local icons = require("icons")
local colors = require("colors")
local settings = require("settings")
local layout = require("helpers.layout")
local popup = require("helpers.popup")

-- No up/down rates (dropped): stop the network_load event provider an older config may have
-- left running.
sbar.exec("killall network_load >/dev/null 2>&1")

local popup_width = 250

local wifi = sbar.add("item", "widgets.wifi", {
  position = "right",
  icon = { string = icons.wifi.connected },
  label = { drawing = false },
  popup = { height = 30 },
})
-- One background with Bluetooth (items/widgets/bluetooth.lua, required after this file, which
-- adds the group padding). Top: its bracket. Left (no brackets): one cell; Wi-Fi draws it (an
-- empty label fills the right half) and Bluetooth lies over it with a transparent background.
layout.on(function(left)
  if left then
    wifi:set({
      -- Side by side with Bluetooth in one cell: Wi-Fi draws the cell and its icon in the left
      -- half; Bluetooth (items/widgets/bluetooth.lua) overlaps this row with its icon in the right half.
      -- an empty label fills the right half, so the background spans the whole cell
      icon = { width = settings.cell_width / 2, align = "center", padding_left = 0,
               padding_right = 0, y_offset = 0 },
      label = { drawing = true, string = "", width = settings.cell_width / 2, padding_left = 0,
                padding_right = 0 },
      background = { drawing = true, color = colors.bg1, height = 28, y_offset = 0 },
      padding_left = 0, -- the side facing Bluetooth
      padding_right = 5,
      -- vertical bar: "right" aligns the popup's bottom with the item's, so it grows upwards
      popup = { align = "right" },
    })
  else
    wifi:set({
      icon = { width = "dynamic", align = "left", padding_left = 8, padding_right = 6, y_offset = 0 },
      label = { drawing = false, string = "", width = "dynamic", padding_left = 0, padding_right = 0 },
      background = { drawing = false, color = 0, height = 26, y_offset = 0 },
      padding_left = 5,
      padding_right = 5,
      popup = { align = "center" },
    })
    wifi:set({ background = { drawing = false } }) -- after the color, which turns it on
  end
end)

-- State comes from helpers/wifi_scan (see its README.md), started once per bar load in --watch
-- mode: it triggers `wifi_state` (STATE, SSID, RSSI) on every change of power, network or signal
-- level, so the item never polls. SSIDs need its Location Services permission.
sbar.add("event", "wifi_state")
sbar.exec("make -C $CONFIG_DIR/helpers/wifi_scan >/dev/null 2>&1;"
  .. " pkill -f 'WifiScan.app/Contents/MacOS/wifi_scan --watch';"
  -- $PPID: the Lua config process (the watcher exits with it, e.g. on reload); `open` for the permission
  .. " open -g -n $CONFIG_DIR/helpers/wifi_scan/bin/WifiScan.app --args --watch \"$(command -v sketchybar)\" $PPID")

local current_ssid = ""

-- Left click: the native Wi-Fi menu of Control Centre (the menu bar item, also when the menu
-- bar is hidden; the alias is localized, see `sketchybar --query default_menu_items`).
-- Right click (left bar: ⌥+left click, see README): popup with the connection details (click a row to copy it).
-- The rows exist only while the popup is open (helpers/popup.lua).
local p = popup(wifi)

local copying = {}  -- row name -> true while the clipboard glyph is shown
local function copy_label_to_clipboard(env)
  local name = env.NAME
  if copying[name] then return end  -- a second click would copy the glyph
  local label = (sbar.query(name).label or {}).value  -- no "label" when a query fails
  if not label then return end
  copying[name] = true
  sbar.exec("printf %s '" .. label:gsub("'", "'\\''") .. "' | pbcopy")
  sbar.set(name, { label = { string = icons.clipboard, align="center" } })
  local restore = p.live(function()
    sbar.set(name, { label = { string = label, align = "right" } })
  end)
  sbar.delay(1, function()
    copying[name] = nil
    restore()
  end)
end

-- A detail row; cmd prints its value. A click copies the value.
local function detail_row(name, title, cmd, max_chars)
  local row = p.row(name, {
    icon = {
      align = "left",
      string = title,
      width = popup_width / 2,
    },
    label = {
      max_chars = max_chars,
      string = "???.???.???.???",
      width = popup_width / 2,
      align = "right",
    }
  })
  row:subscribe("mouse.clicked", copy_label_to_clipboard)
  sbar.exec(cmd, p.live(function(result) row:set({ label = result }) end))
end

local function build()
  p.row("header", {
    icon = {
      font = {
        style = settings.font.style_map["Bold"]
      },
      string = icons.wifi.router,
    },
    width = popup_width,
    align = "center",
    label = {
      font = {
        size = 15,
        style = settings.font.style_map["Bold"]
      },
      max_chars = 18,
      string = current_ssid ~= "" and current_ssid or "Not connected",
    },
    background = {
      height = 2,
      color = colors.dim,
      y_offset = -15
    }
  })
  detail_row("hostname", "Hostname:", "networksetup -getcomputername", 20)
  detail_row("ip", "IP:", "ipconfig getifaddr en0")
  detail_row("mask", "Subnet mask:",
             "networksetup -getinfo Wi-Fi | awk -F 'Subnet mask: ' '/^Subnet mask: / {print $2}'")
  detail_row("router", "Router:",
             "networksetup -getinfo Wi-Fi | awk -F 'Router: ' '/^Router: / {print $2}'")
end

local function on_click(env)
  if env.BUTTON == "right" then
    p.toggle(build)
  else
    p.close()
    sbar.exec("$CONFIG_DIR/helpers/menus/bin/menus -s 'Control Centre,WiFi'")
  end
end
p.on_toggle = function() p.toggle(build) end

-- Icon: off (slash, dim), on but not connected (slash, red), connected colored by signal level
-- (LEVEL from the helper: 4 >= -55 dBm, 3 >= -67, 2 >= -75, 1 below).
local level_colors = { colors.orange, colors.yellow, colors.fg, colors.accent }
wifi:subscribe("wifi_state", function(env)
  current_ssid = env.SSID or ""
  local level = tonumber(env.LEVEL) or 0
  local string, color
  if env.STATE ~= "on" then
    string, color = icons.wifi.disconnected, colors.dim
  elseif current_ssid == "" or level == 0 then
    string, color = icons.wifi.disconnected, colors.red
  else
    string, color = icons.wifi.connected, level_colors[level]
  end
  wifi:set({ icon = { string = string, color = color } })
end)

wifi:subscribe("mouse.clicked", on_click)
wifi:subscribe("mouse.exited.global", p.close)
-- Left bar: Bluetooth lies over this item and gets its clicks (items/widgets/bluetooth.lua) and
-- forwards its left clicks here: plain = native Wi-Fi menu, with a modifier = details.
sbar.add("event", "wifi_details")
sbar.add("event", "wifi_menu")
wifi:subscribe("wifi_details", function() on_click({ BUTTON = "right" }) end)
wifi:subscribe("wifi_menu", function() on_click({ BUTTON = "left" }) end)
sbar.add("event", "wifi_hide")
wifi:subscribe("wifi_hide", p.close)
