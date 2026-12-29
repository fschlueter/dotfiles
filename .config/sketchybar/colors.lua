-- Colors follow the Ghostty theme selected with `theme` (settings.theme_source,
-- see helpers/theme.lua),
-- like herdr, oh-my-posh and borders: every role is an ANSI slot or one of
-- the theme's base colors, so a palette change recolors the bar.
-- Without a readable theme the fixed fallback below is used.
local settings = require("settings")
local t = require("helpers.theme").load(settings.theme_source)

local function with_alpha(color, alpha)
  if alpha > 1.0 or alpha < 0.0 then return color end
  return (color & 0x00ffffff) | (math.floor(alpha * 255.0) << 24)
end

-- Segments (helpers/segment.lua) have dark text (bg) on a color, or fg on the quiet strip
local c
if t then
  local s = t.slot
  c = {
    fg = t.foreground,                    -- regular text
    dim = s[8],                           -- muted text, inactive icons
    accent = t["cursor-color"] or s[2],   -- Apple logo, front app, highlights
    red = s[1],                           -- critical (battery low, high load)
    green = s[2],                         -- good (battery)
    yellow = s[3],                        -- elevated load
    orange = s[11],                       -- warning
    blue = s[4],                          -- front app
    magenta = s[5],                       -- agents, compressed memory (memory_popup.lua)
    cyan = s[6],
    white = s[7],
    bg = t.background,
    strip = s[0],                         -- quiet segments
    bg2 = t["selection-background"] or s[0], -- row under the mouse
  }
else
  c = {
    fg = 0xffe2e2e3,
    dim = 0xff7f8490,
    accent = 0xfff39660,
    red = 0xfffc5d7c,
    green = 0xff9ed072,
    yellow = 0xffe7c664,
    orange = 0xfff39660,
    blue = 0xff76cce0,
    magenta = 0xffb39df3,
    cyan = 0xff85d3f2,
    white = 0xffc1c2c9,
    bg = 0xff2c2e34,
    strip = 0xff363944,
    bg2 = 0xff414550,
  }
end

c.alert = 0xffff3b30 -- needs the user now, with white text; fixed: in Matrix Contrast no slot is red (slot 1 is lime-yellow)
c.transparent = 0x00000000
c.popup = { bg = c.bg, border = c.accent }
c.with_alpha = with_alpha

return c
