-- Amphetamine: a cup, dim without a session and colored with one, plus the time
-- left of a timed session. The state is polled every 30 s (helpers/amphetamine.sh), so a session
-- started or ended in Amphetamine itself shows up to 30 s late.
-- Not an alias of its menu bar extra: sketchybar captures an alias's image every second on its
-- main thread, and around wake and unlock single captures blocked the bar for seconds.
--   left click: popup with the session state, durations to start, end, Amphetamine's menu
--   right click: toggle a session (Amphetamine's default duration)
-- Session control: helpers/amphetamine.sh (AppleScript, Automation permission).
-- Used by both layouts.
local colors = require("colors")
local icons = require("icons")
local segment = require("helpers.segment")
local pixel_art = require("helpers.pixel_art")
local popup = require("helpers.popup")

local seg = segment.add("widgets.amphetamine", {
  text = icons.coffee.off, fg = colors.dim,
  props = { update_freq = 30, popup = { height = 26 } }, -- height of the popup's rows
})
local amphetamine = seg.item

local control = "$CONFIG_DIR/helpers/amphetamine.sh"

-- 12x12 row icons: "." transparent, "#" fg (dim when inactive), "+" accent
local art = {
  cup = {
    "...+..+.....",
    "..+..+......",
    "...+..+.....",
    "..+..+......",
    "............",
    "#########...",
    "##########..",
    "#########.#.",
    "##########..",
    ".#######....",
    "############",
    "............",
  },
  indefinite = {
    "............",
    "............",
    "............",
    ".###....###.",
    "##.##..##.##",
    "#...####...#",
    "#....++....#",
    "#...####...#",
    "##.##..##.##",
    ".###....###.",
    "............",
    "............",
  },
  minutes = { -- clock, half filled: 30 minutes
    "....####....",
    "..##..++##..",
    ".#....+++.#.",
    ".#....++++#.",
    "#.....+++++#",
    "#.....+++++#",
    "#.....+++++#",
    "#.....+++++#",
    ".#....++++#.",
    ".#....+++.#.",
    "..##..++##..",
    "....####....",
  },
  hours = { -- hourglass
    "############",
    ".#........#.",
    ".#++++++++#.",
    "..#++++++#..",
    "...#++++#...",
    "....#++#....",
    "....#..#....",
    "...#....#...",
    "..#..++..#..",
    ".#.++++++.#.",
    ".#++++++++#.",
    "############",
  },
  stop = { -- moon: let the Mac sleep again
    "....#####...",
    "..###....+..",
    ".###....+++.",
    "###......+..",
    "###.........",
    "###.........",
    "###.........",
    "###.........",
    ".###......#.",
    "..###...###.",
    "...######...",
    "............",
  },
  pill = {
    "............",
    "............",
    "............",
    "..++++####..",
    ".+++++#####.",
    "++++++######",
    "++++++######",
    ".+++++#####.",
    "..++++####..",
    "............",
    "............",
    "............",
  },
}

-- PNGs of the art, written at load: png[name] in the theme's colors, png_off[name] all dim
local png, png_off = {}, {}
for name, rows in pairs(art) do
  png[name] = pixel_art.dir .. "/amphetamine_" .. name .. ".png"
  png_off[name] = pixel_art.dir .. "/amphetamine_" .. name .. "_off.png"
  pixel_art.write_png(png[name], rows, { ["#"] = colors.fg, ["+"] = colors.accent })
  pixel_art.write_png(png_off[name], rows, { ["#"] = colors.dim, ["+"] = colors.dim })
end

local session_active = false
local countdown = nil  -- "H:MM" left of a timed session
local status_text = "…" -- the popup's status row

local function draw()
  local icon = session_active and icons.coffee.on or icons.coffee.off
  seg.update({
    text = icon .. (countdown and " " .. countdown or ""), left = icon, left2 = countdown,
    fg = session_active and colors.accent or colors.dim,
  })
end

-- Popup; its rows exist only while it is open (helpers/popup.lua).
local p = popup(amphetamine)
local status_row, end_row -- of the open popup
local refresh             -- defined below

local function add_row(name, art_name, label, on_click)
  local row = p.row(name, {
    icon = pixel_art.icon(png[art_name]),
    label = { string = label, color = colors.fg, padding_right = 14 },
    background = { color = colors.transparent, height = 26 },
  })
  if on_click then
    row:subscribe("mouse.clicked", on_click)
    p.hover(row)
  end
  return row
end

local function draw_rows()
  if not p.is_open then return end
  status_row:set({
    icon = { background = { image = { string = (session_active and png or png_off).cup } } },
    label = { string = status_text },
  })
  end_row:set({
    icon = { background = { image = { string = (session_active and png or png_off).stop } } },
    label = { color = session_active and colors.fg or colors.dim },
  })
end

local function start(minutes)
  return function()
    p.close()
    sbar.exec(control .. " start " .. minutes, refresh)
  end
end

function p.build()
  status_row = add_row("status", "cup", status_text)
  status_row:set({ label = { color = colors.dim } })
  add_row("start.0", "indefinite", "Start: indefinitely", start(0))
  add_row("start.30", "minutes", "Start: 30 minutes", start(30))
  add_row("start.120", "hours", "Start: 2 hours", start(120))
  end_row = add_row("end", "stop", "End session", function()
    if not session_active then return end
    p.close()
    sbar.exec(control .. " end", refresh)
  end)
  add_row("menu", "pill", "Amphetamine menu…", function()
    p.close()
    sbar.exec("$CONFIG_DIR/helpers/menus/bin/menus -s 'Control Centre,Amphetamine'")
  end)
  draw_rows()
end

-- Status text, session active, time left ("H:MM", timed sessions only) from the status output:
-- "on 5400" -> 1:30 left; 0 seconds = indefinite session; negative = session until a trigger,
-- app or date ends it (no countdown)
local function describe(out)
  out = tostring(out):gsub("%s+$", "")
  if out == "off" then return "No session", false end
  if out == "not running" then return "Amphetamine not running", false end
  local seconds = tonumber(out:match("^on (%-?%d+)"))
  if not seconds then return out, false end
  if seconds == 0 then return "Session: indefinite", true end
  if seconds < 0 then return "Session: until trigger/app/date", true end
  local left = string.format("%d:%02d", seconds // 3600, seconds % 3600 // 60)
  return "Session: " .. left .. " h left", true, left
end

refresh = function()
  sbar.exec(control .. " status 2>&1", function(out)
    local text, active, left = describe(out)
    local changed = active ~= session_active or left ~= countdown
    session_active, countdown, status_text = active, left, text
    if changed then draw() end
    draw_rows()
  end)
end
-- no system_woke: its osascript can take seconds right after wake; routine follows within 30 s
amphetamine:subscribe({ "routine", "forced" }, refresh)

p.on_toggle = function()
  if not p.is_open then refresh() end
  p.toggle()
end
amphetamine:subscribe("mouse.clicked", function(env)
  if env.BUTTON == "right" then
    p.close()
    sbar.exec(control .. " toggle", refresh)
    return
  end
  p.on_toggle()
end)

refresh()
