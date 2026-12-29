local icons = require("icons")
local colors = require("colors")
local segment = require("helpers.segment")
local popup = require("helpers.popup")

local seg = segment.add("widgets.battery", {
  color = colors.green, fg = colors.bg, text = "?",
  props = {
    update_freq = 180,
    -- small cell size so the separator row stays thin; rows get their height
    -- from a transparent background
    popup = { height = 9 },
  },
})
local battery = seg.item

-- Popup: time remaining, a separator, one row per energy mode. A mode row is
-- a level meter in block characters (pixel art that follows the theme
-- colors) plus the mode name. The rows exist only while it is open (helpers/popup.lua).
local p = popup(battery)
local popup_width = 190
local art_width = 46 -- 37 px art + gap
local name_width = 80 -- longest name, "High Power"
-- centres the art + name block in the popup (a fixed text width includes
-- its padding)
local row_inset = (popup_width - art_width - name_width) // 2
local row_background = {
  drawing = true,
  height = 26,
  color = colors.transparent,
}

-- Energy mode on battery (pmset powermode). Setting it needs root; a sudoers
-- rule allows `sudo -n pmset -b powermode [012]` without a password.
local modes = {
  { value = 1, name = "Low Power", art = "▂▃▁▁" },
  { value = 0, name = "Automatic", art = "▃▆▂▅" }, -- varies with load
  { value = 2, name = "High Power", art = "▂▃▅▇" },
}
local mode_rows = {} -- of the open popup

-- Highlights the battery mode in the popup.
local function refresh_modes()
  if not p.is_open then return end
  sbar.exec("pmset -g custom", p.live(function(custom)
    local batt = custom:match("Battery Power:(.-)AC Power:") or custom
    local current = tonumber(batt:match("powermode%s+(%d)"))
    for _, mode in ipairs(modes) do
      local active = mode.value == current
      local color = active and colors.accent or colors.dim
      mode_rows[mode.value]:set({
        icon = { color = color },
        label = { string = mode.name, color = color },
      })
    end
  end))
end

function p.build()
  local remaining_time = p.row("remaining", {
    icon = { drawing = false },
    label = {
      string = "??:??h",
      width = popup_width,
      align = "center",
      padding_left = 0,
      padding_right = 0,
    },
    background = row_background,
  })

  p.separator(popup_width)

  for _, mode in ipairs(modes) do
    local row = p.row("mode." .. mode.value, {
      icon = {
        string = mode.art,
        font = { family = "Menlo", style = "Regular", size = 15.0 },
        width = row_inset + art_width,
        align = "left",
        padding_left = row_inset,
        padding_right = 0,
      },
      label = {
        string = mode.name,
        width = name_width + row_inset,
        align = "left",
        padding_left = 0,
        padding_right = row_inset,
      },
      background = row_background,
    })
    row:subscribe("mouse.clicked", function()
      sbar.exec("sudo -n pmset -b powermode " .. mode.value .. " && echo ok",
        function(out)
          if not tostring(out):find("ok") then
            if p.is_open then row:set({ label = { string = "no sudo rule", color = colors.red } }) end
            return
          end
          refresh_modes()
          sbar.trigger("power_source_change")
        end)
    end)
    mode_rows[mode.value] = row
  end

  sbar.exec("pmset -g batt", p.live(function(batt_info)
    local found, _, remaining = batt_info:find(" (%d+:%d+) remaining")
    local label = "Time remaining: " .. (found and remaining .. "h" or "no estimate")
    remaining_time:set({ label = label })
  end))
  refresh_modes()
end


local log = require("wake_log")
battery:subscribe({"routine", "power_source_change", "system_woke"}, function(env)
  local woke = env.SENDER == "system_woke"
  if woke then log("battery: pmset") end
  -- `pmset -g` shows the powermode of the active power source
  sbar.exec("pmset -g batt; pmset -g", function(batt_info)
    if woke then log("battery: done") end
    local charge = tonumber(batt_info:match("(%d+)%%"))
    local charging = batt_info:find("AC Power")
    local low_power = batt_info:match("powermode%s+(%d)") == "1"

    local icon, color = icons.battery._0, colors.green
    if charging then
      icon = icons.battery.charging
    elseif charge and charge > 80 then
      icon = icons.battery._100
    elseif charge and charge > 60 then
      icon = icons.battery._75
    elseif charge and charge > 40 then
      icon = icons.battery._50
    elseif charge and charge > 20 then
      icon, color = icons.battery._25, colors.orange
    else
      color = colors.red
    end
    if low_power and color == colors.green then color = colors.yellow end

    local percent = (charge or "?") .. "%"
    seg.update({ text = icon .. " " .. percent, left = icon, left2 = percent, color = color })
  end)
end)

battery:subscribe("mouse.clicked", p.toggle)
