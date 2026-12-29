local icons = require("icons")
local colors = require("colors")
local segment = require("helpers.segment")
local popup = require("helpers.popup")
local shell = require("helpers.shell")

local popup_width = 290

local seg = segment.add("widgets.wifi", {
  text = icons.wifi.connected,
  props = { popup = { height = 30 } },
})
local wifi = seg.item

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
-- Right click: popup with the connection details (click a row to copy it) and eduVPN's state (a click connects or
-- disconnects, a right click opens the app).
-- The rows exist only while the popup is open (helpers/popup.lua).
local p = popup(wifi)

local copying = {}  -- row name -> true while the clipboard glyph is shown
local function copy_label_to_clipboard(env)
  local name = env.NAME
  if copying[name] then return end  -- a second click would copy the glyph
  local label = (sbar.query(name).label or {}).value  -- no "label" when a query fails
  if not label then return end
  copying[name] = true
  sbar.exec("printf %s " .. shell.quote(label) .. " | pbcopy")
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

-- eduVPN: a quiet cell, visible only while the VPN is connected, with a popup to disconnect, and a row in the
-- Wi-Fi popup.
-- macOS lists the VPN services of all apps with their bundle id, so other VPNs and utun interfaces do not count:
-- * (Disconnected)   <service id> VPN (org.eduvpn.app) "<name>" [VPN:org.eduvpn.app]
local list_vpns = "/usr/sbin/scutil --nc list" -- about 15 ms
local vpn = segment.add("widgets.vpn", {
  text = icons.vpn, hidden = true, props = { update_freq = 5, updates = true, popup = { height = 30 } },
})
local vpn_popup = popup(vpn.item)
local vpn_state, vpn_service, vpn_row
local busy -- text while a click takes effect
local function vpn_is_on() return vpn_state == "Connected" or vpn_state == "Connecting" end

-- The row names what a click does, since the other rows copy their value
local function draw_vpn()
  vpn.update({ hidden = vpn_state ~= "Connected" })
  if vpn_state ~= "Connected" then vpn_popup.close() end
  if not p.is_open then return end
  local action = vpn_is_on() and "disconnect" or vpn_state and "connect" or "open app"
  vpn_row:set({ label = { string = busy or (vpn_state or "Not set up") .. " · " .. action } })
end

local function read_vpn(out, exit_code)
  if exit_code ~= 0 then return end -- keeps the last state
  local line = tostring(out):match("[^\n]*%[VPN:org%.eduvpn%.app%]") or ""
  vpn_state, vpn_service = line:match("%((%a+)%)%s+([%x-]+)")
  draw_vpn()
end
vpn.item:subscribe({ "routine", "forced" }, function() sbar.exec(list_vpns, read_vpn) end)
vpn.item:subscribe("mouse.clicked", vpn_popup.toggle)

local function vpn_done(out, exit_code)
  busy = nil
  read_vpn(out, exit_code)
  draw_vpn()
end

local function disconnect_vpn()
  busy = "Disconnecting…"
  draw_vpn()
  -- the state may change only after stop has returned
  sbar.exec("/usr/sbin/scutil --nc stop " .. vpn_service .. "; sleep 1; " .. list_vpns, vpn_done)
end

local function connect_vpn()
  busy = "Connecting…"
  draw_vpn()
  -- without a server to press: the app, to see why
  sbar.exec("$CONFIG_DIR/helpers/eduvpn_connect.sh || open -b org.eduvpn.app; sleep 2; " .. list_vpns, vpn_done)
end

local function open_vpn_app() sbar.exec("open -b org.eduvpn.app") end

function vpn_popup.build()
  local function row(id, text, on_click)
    vpn_popup.button(id, {
      icon = { drawing = false },
      label = { string = text, width = 180, align = "left", padding_left = 10 },
      background = { height = 26 },
    }, function()
      vpn_popup.close()
      on_click()
    end)
  end
  row("disconnect", "Disconnect eduVPN", disconnect_vpn)
  row("app", "Open eduVPN…", open_vpn_app)
end

function p.build()
  p.row("header", {
    icon = {
      font = {
        style = "Bold"
      },
      string = icons.wifi.router,
    },
    width = popup_width,
    align = "center",
    label = {
      font = {
        size = 15,
        style = "Bold"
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
  vpn_row = p.button("eduvpn", {
    icon = { align = "left", string = "eduVPN:", width = 80 },
    label = { width = popup_width - 80, align = "right" },
    background = { height = 26 },
  }, function(env)
    if busy then return end
    if env.BUTTON == "right" or not vpn_state then
      p.close() -- the app comes to the front
      open_vpn_app()
    elseif vpn_is_on() then disconnect_vpn()
    else connect_vpn() end
  end)
  draw_vpn()
  sbar.exec(list_vpns, read_vpn)
end

local function on_click(env)
  if env.BUTTON == "right" then
    p.toggle()
  else
    p.close()
    sbar.exec(shell.menus .. " -s 'Control Centre,WiFi'")
  end
end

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
  seg.update({ text = string, fg = color })
end)

wifi:subscribe("mouse.clicked", on_click)
