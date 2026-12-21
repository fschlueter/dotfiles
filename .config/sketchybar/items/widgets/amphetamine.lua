-- Amphetamine: a cup (pixel art), dim without a session and colored with one, plus the time
-- left of a timed session. The state is polled every 30 s (helpers/amphetamine.sh), so a session
-- started or ended in Amphetamine itself shows up to 30 s late.
-- Not an alias of its menu bar extra: sketchybar captures an alias's image every second on its
-- main thread, and around wake and unlock single captures blocked the bar for seconds.
--   left click: popup with the session state, durations to start, end, Amphetamine's menu
--   right click: toggle a session (Amphetamine's default duration)
-- Session control: helpers/amphetamine.sh (AppleScript, Automation permission).
-- Used by both layouts.
local colors = require("colors")
local settings = require("settings")
local layout = require("helpers.layout")
local pixel_art = require("helpers.pixel_art")
local popup = require("helpers.popup")

local amphetamine = sbar.add("item", "widgets.amphetamine", {
  position = "right",
  update_freq = 30,
  label = {
    font = { family = settings.font.numbers, style = settings.font.style_map["Bold"] },
    padding_left = 0,
  },
  popup = { align = "center", height = 26 }, -- row height
})

local bracket = layout.top_only("bracket", "widgets.amphetamine.bracket", { amphetamine.name }, {
  background = { color = colors.bg1 }
})

local padding = sbar.add("item", "widgets.amphetamine.padding", { position = "right" })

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

-- PNG of `art[name]` (written once per load); inactive = all dim
local written = {}
local function icon(name, inactive)
  local path = pixel_art.dir .. "/amphetamine_" .. name .. (inactive and "_off" or "") .. ".png"
  if not written[path] then
    pixel_art.write_png(path, art[name], {
      ["#"] = inactive and colors.dim or colors.fg,
      ["+"] = inactive and colors.dim or colors.accent,
    })
    written[path] = true
  end
  return path
end

local cup_on, cup_off = icon("cup"), icon("cup", true)
local stop_on, stop_off = icon("stop"), icon("stop", true)

local session_active = false
local countdown = nil  -- "H:MM" left of a timed session
local status_text = "…" -- the popup's status row

-- The bar item for the state and the layout: the cup centred in icon_width, the countdown
-- right of it. Left: both fill the cell, so its background spans it (it ends with the content).
local art_size = 18 -- pt: 12 px art at scale 1.5
local drawn        -- state last drawn: redrawn only when it changes
local function draw()
  local left = layout.is_left()
  local key = table.concat({ tostring(left), tostring(session_active), countdown or "" }, "|")
  if key == drawn then return end
  drawn = key
  local icon_width = left and (countdown and 24 or settings.cell_width) or 30
  amphetamine:set({
    icon = {
      string = "",
      width = icon_width,
      padding_left = 0,
      padding_right = 0,
      background = {
        color = colors.transparent,
        image = {
          string = session_active and cup_on or cup_off,
          scale = 1.5,
          padding_left = (icon_width - art_size) // 2,
          corner_radius = 0,
          border_width = 0,
        },
      },
    },
    label = {
      string = countdown or "",
      drawing = countdown ~= nil,
      color = colors.fg,
      font = { size = left and 10.0 or 12.0 },
      width = left and settings.cell_width - icon_width or "dynamic",
      align = left and "center" or "left",
      padding_right = left and 0 or 8,
    },
  })
end

-- Left: own bg1 cell. Top: bg1 bracket.
layout.on(function(left)
  bracket(left)
  padding:set({ width = left and settings.group_paddings or 6 }) -- top: gap to the next background: 10 pt
  amphetamine:set({
    padding_left = left and 5 or 4, -- left: default item padding, as the other cells
    padding_right = left and 5 or 4,
    background = left and { drawing = true, color = colors.bg1, height = 28 }
                       or { drawing = false, color = 0, height = 26 },
  })
  if not left then -- after the color, which turns it on
    amphetamine:set({ background = { drawing = false } })
  end
  draw()
end)

-- Popup; its rows exist only while it is open (helpers/popup.lua).
local p = popup(amphetamine)
local status_row, end_row -- of the open popup
local refresh             -- defined below

local function add_row(name, art_name, label, on_click)
  local row = p.row(name, {
    icon = pixel_art.icon(icon(art_name)),
    label = { string = label, color = colors.fg, padding_right = 14 },
    background = { color = colors.transparent, height = 26, border_width = 0 },
  })
  if on_click then
    row:subscribe("mouse.clicked", on_click)
    row:subscribe("mouse.entered", function()
      row:set({ background = { color = colors.bg2 } })
    end)
    row:subscribe("mouse.exited", function()
      row:set({ background = { color = colors.transparent } })
    end)
  end
  return row
end

local function draw_rows()
  if not p.is_open then return end
  status_row:set({
    icon = { background = { image = { string = session_active and cup_on or cup_off } } },
    label = { string = status_text },
  })
  end_row:set({
    icon = { background = { image = { string = session_active and stop_on or stop_off } } },
    label = { color = session_active and colors.fg or colors.dim },
  })
end

local function start(minutes)
  return function()
    p.close()
    sbar.exec(control .. " start " .. minutes, refresh)
  end
end

local function build()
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

-- "on 5400" -> "1:30 h left"; 0 seconds = indefinite session; negative =
-- session until a trigger, app or date ends it (no countdown)
local function describe(out)
  out = tostring(out):gsub("%s+$", "")
  if out == "off" then return "No session", false end
  if out == "not running" then return "Amphetamine not running", false end
  local seconds = tonumber(out:match("^on (%-?%d+)"))
  if not seconds then return out, false end
  if seconds == 0 then return "Session: indefinite", true, 0 end
  if seconds < 0 then return "Session: until trigger/app/date", true, seconds end
  return string.format("Session: %d:%02d h left", seconds // 3600, seconds % 3600 // 60), true,
         seconds
end

refresh = function()
  sbar.exec(control .. " status 2>&1", function(out)
    local text, active, seconds = describe(out)
    session_active, status_text = active, text
    countdown = (active and (seconds or 0) > 0)
      and string.format("%d:%02d", seconds // 3600, seconds % 3600 // 60) or nil
    draw()
    draw_rows()
  end)
end
-- no system_woke: its osascript can take seconds right after wake; routine follows within 30 s
amphetamine:subscribe({ "routine", "forced" }, refresh)

p.on_toggle = function()
  if not p.is_open then refresh() end
  p.toggle(build)
end
amphetamine:subscribe("mouse.clicked", function(env)
  if env.BUTTON == "right" then
    p.close()
    sbar.exec(control .. " toggle", refresh)
    return
  end
  p.on_toggle()
end)
amphetamine:subscribe("mouse.exited.global", p.close)

refresh()
