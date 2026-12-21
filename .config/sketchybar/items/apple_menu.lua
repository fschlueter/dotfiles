-- Apple logo popup menu, shared by both layouts (items/apple.lua).
-- Entry icons are pixel art: written as PNGs in the theme's colors at every bar
-- load (theme_watch reloads the bar), drawn by sketchybar without smoothing.
-- Below them, a theme picker lists the repo's own Ghostty themes (swatch in
-- each theme's colors), folded under a "Theme" row that a click unfolds; a
-- click on a theme runs `theme NAME` and reloads the bar.
-- The rows exist only while the popup is open (helpers/popup.lua).
local colors = require("colors")
local theme = require("helpers.theme")
local pixel_art = require("helpers.pixel_art")
local popup = require("helpers.popup")

local M = {}

-- 12x12 art, shown at 1.5x (one art pixel = 3 device pixels on Retina).
-- "." transparent, "#" fg, "+" accent
local art = {
  settings = {
    ".....##.....",
    ".##.####.##.",
    ".##########.",
    "..###..###..",
    ".###....###.",
    "####.++.####",
    "####.++.####",
    ".###....###.",
    "..###..###..",
    ".##########.",
    ".##.####.##.",
    ".....##.....",
  },
  force_quit = {
    "...######...",
    ".##########.",
    ".##########.",
    "##..####..##",
    "#.++.##.++.#",
    "##..####..##",
    "############",
    ".####..####.",
    "..########..",
    "..#.#..#.#..",
    "..########..",
    "............",
  },
  restart = {
    "....####....",
    "..########..",
    ".###....##+.",
    ".##......+++",
    "##......++++",
    "##..........",
    "##........##",
    "##........##",
    ".##......##.",
    ".###....###.",
    "..########..",
    "....####....",
  },
  shutdown = {
    ".....++.....",
    ".....++.....",
    "..##.++.##..",
    ".##..++..##.",
    "##...++...##",
    "##........##",
    "##........##",
    "##........##",
    ".##......##.",
    ".###....###.",
    "..########..",
    "....####....",
  },
  apple = {
    "......++....",
    ".....++.....",
    "..###.###...",
    ".##########.",
    "##########..",
    "#########...",
    "#########...",
    "##########..",
    ".##########.",
    ".##########.",
    "..###..###..",
    "............",
  },
  -- theme swatch: "#" fg, "b" background, "a" accent, "1"/"5" ANSI slots
  swatch = {
    "############",
    "#bbbbbbbbbb#",
    "#baab11b55b#",
    "#baab11b55b#",
    "#baab11b55b#",
    "#baab11b55b#",
    "#baab11b55b#",
    "#baab11b55b#",
    "#baab11b55b#",
    "#baab11b55b#",
    "#bbbbbbbbbb#",
    "############",
  },
}

local write_png = pixel_art.write_png

local icon_dir = os.getenv("HOME") .. "/.cache/sketchybar/apple"
os.execute("mkdir -p '" .. icon_dir .. "'")
local palette = { ["#"] = colors.fg, ["+"] = colors.accent }

local entries = {
  { "settings", "System Settings…", "open -a 'System Settings'" },
  { "force_quit", "Force Quit…",
    "osascript -e 'tell application \"System Events\" to key code 53 using {command down, option down}'" },
  { "restart", "Restart…", "osascript -e 'tell application \"loginwindow\" to «event aevtrrst»'" },
  { "shutdown", "Shut Down…", "osascript -e 'tell application \"loginwindow\" to «event aevtrsdn»'" },
  { "apple", "Apple Menu", "$CONFIG_DIR/helpers/menus/bin/menus -s 0" },
}

-- PNGs and the theme list are made once, at load; the popup rows are added per opening
-- (helpers/popup.lua).
for _, e in ipairs(entries) do
  write_png(icon_dir .. "/" .. e[1] .. ".png", art[e[1]], palette)
end

local current_theme = theme.name("terminal")
local themes = {} -- the repo's own Ghostty themes: { name, path = swatch PNG }
do
  local ls = io.popen("ls '" .. theme.own_dir .. "' 2>/dev/null") -- blocking: load-time setup
  if ls then
    for name in ls:lines() do
      local t = theme.load_file(theme.own_dir .. "/" .. name)
      if t then
        local path = icon_dir .. "/theme_" .. (#themes + 1) .. ".png"
        write_png(path, art.swatch, {
          ["#"] = t.foreground, b = t.background, a = t["cursor-color"] or t.slot[2],
          ["1"] = t.slot[1], ["5"] = t.slot[5],
        })
        themes[#themes + 1] = { name = name, path = path }
      end
    end
    ls:close()
  end
end

local function hover(row)
  row:subscribe("mouse.entered", function(_)
    row:set({ background = { color = colors.bg2 } })
  end)
  row:subscribe("mouse.exited", function(_)
    row:set({ background = { color = colors.transparent } })
  end)
end

-- Adds a row to the popup p: pixel-art icon (PNG at `path`), label; a click closes the popup
-- and runs `cmd`. Returns the item.
local function add_entry(p, id, path, label, cmd, label_color, hidden)
  local entry = p.row("entry." .. id, {
    icon = pixel_art.icon(path),
    label = { string = label, padding_right = 10, color = label_color or colors.fg },
    background = { color = colors.transparent, height = 26, border_width = 0 },
    drawing = not hidden,
  })
  entry:subscribe("mouse.clicked", function(_)
    p.close()
    sbar.exec(cmd)
  end)
  hover(entry)
  return entry
end

-- Theme picker: a "Theme" row (current theme's name) that a click unfolds into the themes,
-- the selected one in the accent color; a click on a theme runs `theme NAME` and reloads the bar.
local function add_themes(p)
  local header = p.row("theme_header", {
    icon = { string = "􀆊", color = colors.dim, width = 44, padding_left = 14 },
    label = { string = "Theme: " .. (current_theme or "?"), padding_right = 10 },
    background = { color = colors.transparent, height = 26, border_width = 0 },
  })
  local rows = {}
  for i, t in ipairs(themes) do
    local quoted = "'" .. t.name:gsub("'", "'\\''") .. "'"
    rows[i] = add_entry(p, "theme_" .. i, t.path, t.name,
                        "'" .. theme.cmd .. "' " .. quoted .. " && sketchybar --reload",
                        t.name == current_theme and colors.accent or nil, true)
  end

  local open = false
  header:subscribe("mouse.clicked", function(_)
    open = not open
    header:set({ icon = { string = open and "􀆈" or "􀆊" } })
    for _, row in ipairs(rows) do row:set({ drawing = open }) end
  end)
  hover(header)
end

-- Turns `apple` (the logo item) into the menu's anchor:
-- left click toggles the popup, right click switches the bar layout.
function M.attach(apple)
  apple:set({ popup = { align = "left" } })
  local p = popup(apple)

  local function build()
    for _, e in ipairs(entries) do
      add_entry(p, e[1], icon_dir .. "/" .. e[1] .. ".png", e[2], e[3])
    end
    add_themes(p)
  end
  p.on_toggle = function() p.toggle(build) end

  apple:subscribe("mouse.clicked", function(env)
    if env.BUTTON == "right" then
      p.close()
      sbar.exec("$CONFIG_DIR/layout.sh toggle")
    else
      p.toggle(build)
    end
  end)
  apple:subscribe("mouse.exited.global", p.close)
end

return M
