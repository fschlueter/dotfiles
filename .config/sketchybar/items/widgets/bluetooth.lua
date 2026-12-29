-- Bluetooth widget: icon only. dim = Bluetooth off, fg = on, accent = a device connected.
--   click: popup with the paired devices, the 5 most recently used first (with battery level),
--          the others behind a "More devices" row; click a device to connect / disconnect it,
--          plus rows to switch Bluetooth on/off and to open Control Centre's Bluetooth menu.
-- State comes from `system_profiler SPBluetoothDataType` (~0.2 s, polled every 30 s and on
-- opening the popup); switching uses blueutil (`brew install blueutil`).

local colors = require("colors")
local settings = require("settings")
local segment = require("helpers.segment")
local popup = require("helpers.popup")

local popup_width = 250
local max_devices = 16
local shown_devices = 5 -- the rest behind "More devices"
local blueutil = "/opt/homebrew/bin/blueutil"

local nerd_font = { family = settings.font.text, style = "Regular", size = 16.0 }
local glyphs = {
  on = "󰂯", off = "󰂲", connected = "󰂱",
  Headphones = "󰋋", Headset = "󰋎", Keyboard = "󰌌", Mouse = "󰍽",
  ["Magic Trackpad"] = "󰟸", Speaker = "󰓃", Gamepad = "󰊗", other = "󰾰",
}

local seg = segment.add("widgets.bluetooth", { text = glyphs.on, fg = colors.dim, props = { update_freq = 30 } })
local bluetooth = seg.item

local p = popup(bluetooth)
local powered = false
local devices = {} -- { name, address, type, connected, battery }, most recently used first
local expanded = false -- "More devices" open

-- Neither system_profiler nor blueutil knows when a device was last used (blueutil's
-- recentAccessDate is always "now"), so the widget records it: address -> last poll time at
-- which the device was connected, kept in a small tab-separated file.
local recent_file = os.getenv("HOME") .. "/.cache/sketchybar/bluetooth_recent"
local last_used = {}
do
  local f = io.open(recent_file)
  if f then
    for line in f:lines() do
      local addr, t = line:match("^(%S+)\t(%d+)$")
      if addr then last_used[addr] = tonumber(t) end
    end
    f:close()
  end
end

-- once, via sbar.exec: os.execute switches off SbarLua's child reaping, leaving zombies
sbar.exec("mkdir -p \"$HOME/.cache/sketchybar\"")
local function save_last_used()
  local f = io.open(recent_file, "w")
  if not f then return end
  for addr, t in pairs(last_used) do f:write(addr, "\t", t, "\n") end
  f:close()
end

local function sh_quote(s)
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

-- Parses the text output of `system_profiler SPBluetoothDataType`: "State: On|Off", then
-- devices (10-space indent, "Name:") under "Connected:" / "Not Connected:" (6-space indent)
-- with their properties (14-space indent, "Key: value").
local function parse(out)
  local state, list, section, dev = false, {}, nil, nil
  for line in tostring(out):gmatch("[^\n]+") do
    local indent, text = line:match("^( *)(.-)%s*$")
    if text:match("^State: ") then
      state = text == "State: On"
    elseif #indent == 6 then
      section = (text == "Connected:" and "on") or (text == "Not Connected:" and "off") or nil
      dev = nil
    elseif section and #indent == 10 and text:match(":$") then
      dev = { name = text:sub(1, -2), connected = section == "on", order = #list + 1 }
      list[#list + 1] = dev
    elseif dev and #indent == 14 then
      local key, value = text:match("^(.-): (.*)$")
      if key == "Address" then
        dev.address = value
      elseif key == "Minor Type" then
        dev.type = value
      elseif key and key:match("Battery Level$") and key ~= "Case Battery Level" then
        -- AirPods report left/right/case; show the lower earbud
        local pct = tonumber(value:match("%d+"))
        if pct and (not dev.battery or pct < dev.battery) then dev.battery = pct end
      end
    end
  end
  return state, list
end

-- Records the connected devices as used now and sorts: connected, then most recently used,
-- then never seen connected in system_profiler's order.
local function sort_by_recent(list)
  local now, changed = os.time(), false
  for _, d in ipairs(list) do
    if d.connected and d.address then
      last_used[d.address] = now
      changed = true
    end
  end
  if changed then save_last_used() end
  table.sort(list, function(a, b)
    if a.connected ~= b.connected then return a.connected end
    local ta, tb = last_used[a.address or ""] or 0, last_used[b.address or ""] or 0
    if ta ~= tb then return ta > tb end
    return a.order < b.order
  end)
  return list
end

-- Popup rows, added per opening (helpers/popup.lua): header, the devices shown, "More
-- devices", power, menu.
local rows -- of the open popup: { devices = { item, ... }, more = item, power = item }

-- Device rows shown: none while Bluetooth is off, the rest behind "More devices" until expanded
local function shown_count()
  if not powered then return 0 end
  return math.min(#devices, expanded and max_devices or shown_devices)
end

-- Texts and colors of the rows for the current state
local function fill_rows()
  for i, row in ipairs(rows.devices) do
    local d = devices[i]
    row:set({
      icon = { string = glyphs[d.type or ""] or glyphs.other, color = d.connected and colors.accent or colors.dim },
      label = {
        string = d.name .. ((d.connected and d.battery) and ("  " .. d.battery .. "%") or ""),
        color = d.connected and colors.fg or colors.dim,
      },
    })
  end
  local hidden = math.min(#devices, max_devices) - shown_devices
  rows.more:set({
    drawing = powered and hidden > 0,
    icon = expanded and "−" or "+",
    label = expanded and "Fewer devices" or ("More devices (" .. hidden .. ")"),
  })
  rows.power:set({ label = powered and "Turn Bluetooth Off" or "Turn Bluetooth On" })
end

-- The bar icon, and the rows of an open popup (rebuilt when the number of device rows changes)
local function render()
  local any_connected = false
  for _, d in ipairs(devices) do any_connected = any_connected or d.connected end
  seg.update({
    text = (not powered and glyphs.off) or (any_connected and glyphs.connected) or glyphs.on,
    fg = (not powered and colors.dim) or (any_connected and colors.accent) or colors.fg,
  })
  if not p.is_open then return end
  if #rows.devices ~= shown_count() then p.rebuild() else fill_rows() end
end

local function refresh(done)
  sbar.exec("system_profiler SPBluetoothDataType 2>/dev/null", function(out)
    local state, list = parse(out)
    powered, devices = state, sort_by_recent(list)
    render()
    if type(done) == "function" then done() end
  end)
end

-- connect / disconnect and power changes take a moment; refresh twice
local function run_then_refresh(cmd)
  sbar.exec(cmd .. " 2>&1", function(out)
    out = tostring(out):gsub("%s+$", "")
    if out ~= "" then
      sbar.exec("osascript -e 'on run argv' -e 'display notification (item 1 of argv) with title \"Bluetooth\"' -e 'end run' " .. sh_quote(out))
    end
    refresh()
    sbar.delay(3, refresh)
  end)
end

function p.build()
  rows = { devices = {} }
  p.row("header", {
    icon = { string = glyphs.on, font = nerd_font },
    width = popup_width,
    align = "center",
    label = {
      string = "Bluetooth",
      font = { size = 15, style = settings.font.style_map["Bold"] },
    },
    background = { height = 2, color = colors.dim, y_offset = -15 },
  })

  for i = 1, shown_count() do
    local row = p.row("device." .. i, {
      icon = { font = nerd_font, width = 30, align = "left" },
      label = { max_chars = 30, width = popup_width - 30, align = "left" },
    })
    row:subscribe("mouse.clicked", function()
      local d = devices[i]
      if not d or not d.address then return end
      run_then_refresh(blueutil .. (d.connected and " --disconnect " or " --connect ") .. sh_quote(d.address))
    end)
    rows.devices[i] = row
  end

  rows.more = p.row("more", {
    drawing = false,
    icon = { width = 30, align = "left", color = colors.dim },
    label = { width = popup_width - 30, align = "left", color = colors.dim },
  })
  rows.more:subscribe("mouse.clicked", function()
    expanded = not expanded
    render()
  end)

  rows.power = p.row("power", {
    icon = { string = glyphs.off, font = nerd_font, width = 30, align = "left", color = colors.dim },
    label = { width = popup_width - 30, align = "left", color = colors.dim },
  })
  rows.power:subscribe("mouse.clicked", function()
    run_then_refresh(blueutil .. " --power " .. (powered and "0" or "1"))
  end)

  -- Opens Control Centre's Bluetooth menu (the menu bar item, also when the menu bar is hidden).
  -- The alias is localized ("Control Centre" here); see `sketchybar --query default_menu_items`.
  local menu_row = p.row("menu", {
    icon = { string = glyphs.on, font = nerd_font, width = 30, align = "left", color = colors.dim },
    label = { string = "Bluetooth Menu…", width = popup_width - 30, align = "left", color = colors.dim },
  })
  menu_row:subscribe("mouse.clicked", function()
    p.close()
    sbar.exec("$CONFIG_DIR/helpers/menus/bin/menus -s 'Control Centre,Bluetooth'")
  end)

  fill_rows()
end

-- "More devices" is folded again at every opening
p.on_toggle = function()
  if p.is_open then return p.close() end
  expanded = false
  p.open()
  refresh()
end

bluetooth:subscribe({ "routine", "forced" }, refresh)
-- after wake: wait until the rest of the bar has settled (wake_log.lua logs when it runs)
local log = require("wake_log")
bluetooth:subscribe("system_woke", function()
  sbar.delay(5, function()
    log("bluetooth: refresh")
    refresh(function() log("bluetooth: done") end)
  end)
end)
bluetooth:subscribe("mouse.clicked", function() p.on_toggle() end)
