-- Volume: speaker icon, dim when muted. Click: Sound settings; scroll: volume (ctrl: 10x finer).
local colors = require("colors")
local icons = require("icons")
local segment = require("helpers.segment")

local seg = segment.add("widgets.volume", { text = icons.volume.high })

local function show(vol, muted)
  local icon = icons.volume.off
  if vol > 60 then
    icon = icons.volume.high
  elseif vol > 30 then
    icon = icons.volume.medium
  elseif vol > 0 or not muted then
    icon = icons.volume.low
  end
  seg.update({ text = icon, fg = muted and colors.dim or colors.fg })
end

-- sketchybar reports mute as volume 0; ask the system which one it is
seg.item:subscribe("volume_change", function(env)
  local vol = tonumber(env.INFO) or 0
  if vol > 0 then return show(vol, false) end
  sbar.exec('osascript -e "output muted of (get volume settings)"', function(out)
    show(vol, tostring(out):match("true") ~= nil)
  end)
end)

seg.item:subscribe("mouse.clicked", function()
  sbar.exec("open /System/Library/PreferencePanes/Sound.prefpane")
end)

seg.item:subscribe("mouse.scrolled", function(env)
  local delta = env.INFO.delta
  if env.INFO.modifier ~= "ctrl" then delta = delta * 10.0 end
  sbar.exec('osascript -e "set volume output volume (output volume of (get volume settings) + ' .. delta .. ')"')
end)
