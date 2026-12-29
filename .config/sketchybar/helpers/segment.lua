-- Powerline segments of the bar's right side, like the oh-my-posh prompt: flat colored blocks joined
-- by arrows. One sketchybar item per segment: its icon is the arrow at the left edge, its label the text.
--   local s = segment.add(name, { color, fg, text, left, left2, hidden, align, props })
--     color  background (default colors.strip: a quiet segment); fg: text color (default colors.fg)
--     text   top bar's text; left: the left bar's (default text); left2: its second, small line
--     align  of the popup on the top bar (default center); props: further item properties
--   s.item             the sketchybar item
--   s.update({ ... })  changes color, fg, text, left, left2 or hidden
-- An arrow has its own segment's color on the color of the next segment to the left, so a changed color
-- or a hidden segment also redraws its neighbour (refresh()). The glyphs end 1 px before their advance width:
-- the negative padding_right closes that seam.
local colors = require("colors")
local settings = require("settings")
local layout = require("helpers.layout")
local cell = require("helpers.cell")

local M = {}
local segments = {} -- in the order added: rightmost first

M.glyphs = { right = "\u{E0B0}", left = "\u{E0B2}", left_thin = "\u{E0B3}",
             cap_left = "\u{E0B6}", cap_right = "\u{E0B4}" }
M.height = 24
M.glyph_font = { family = settings.font.text, style = "Regular", size = 18.5 }
M.text_font = { family = settings.font.text, style = "Bold", size = 13.0 }

-- Color of the next visible segment to the left, or none
local function neighbour(i)
  for j = i + 1, #segments do
    if not segments[j].hidden then return segments[j].color end
  end
  return colors.transparent
end

local function refresh()
  local left = layout.is_left()
  for i, s in ipairs(segments) do
    local next_color = neighbour(i)
    local text = left and s.left or s.text
    local key = table.concat({ tostring(left), tostring(s.hidden), s.color, s.fg, text, s.left2 or "",
                               next_color }, "|")
    if key ~= s.sent then
      s.sent = key
      local props = { drawing = not s.hidden, label = { string = text, color = s.fg } }
      if left then
        props.background = { color = s.color }
      else
        -- behind the text only: behind the arrow lies the neighbour's color
        props.label.background = { color = s.color }
        local thin = next_color == s.color -- same color: a thin line instead of an invisible arrow
        props.icon = {
          string = thin and M.glyphs.left_thin or M.glyphs.left,
          color = thin and colors.dim or s.color,
          background = { color = next_color },
        }
      end
      if left and s.left2 then
        props.icon = { string = text, color = s.fg }
        props.label.string = s.left2
      end
      s.item:set(props)
    end
  end
end

local function structure(s, left)
  if left and s.left2 then
    s.item:set(cell({
      icon = { drawing = true, font = { family = settings.font.text, style = "Bold", size = 15.0 } },
      label = { font = { family = settings.font.text, style = "Regular", size = 9.0 } },
      background = { height = 38 },
      popup = { align = "right" },
    }))
    s.item:set({ icon = { background = { drawing = false } }, label = { background = { drawing = false } } })
  elseif left then
    s.item:set({
      icon = { drawing = false },
      label = { width = settings.cell_width, align = "center", padding_left = 0, padding_right = 0,
                y_offset = 0, font = { family = settings.font.text, style = "Bold", size = 12.0 }, background = { drawing = false } },
      background = { drawing = true, height = M.height },
      -- vertical bar: "right" aligns the popup's bottom with the item's, so it grows upwards
      popup = { align = "right" },
    })
  else
    s.item:set({
      icon = { drawing = true, width = "dynamic", align = "left", padding_left = 0, padding_right = -2,
               y_offset = 0, font = M.glyph_font, background = { drawing = true, height = M.height } },
      label = { width = "dynamic", align = "left", padding_left = 5, padding_right = 7, y_offset = 0,
                font = M.text_font, background = { drawing = true, height = M.height } },
      background = { drawing = false },
      popup = { align = s.align },
    })
  end
  s.sent = nil
end

function M.add(name, opts)
  local s = {
    color = opts.color or colors.strip, fg = opts.fg or colors.fg, text = opts.text or "",
    left = opts.left or opts.text or "", left2 = opts.left2, hidden = opts.hidden or false,
    align = opts.align or "center",
  }
  s.item = sbar.add("item", name, layout.merge({
    position = "right",
    padding_left = 0,
    padding_right = 0,
    icon = { background = { corner_radius = 0, border_width = 0 } },
    label = { background = { corner_radius = 0, border_width = 0 } },
    background = { drawing = true, corner_radius = 0, border_width = 0 },
  }, opts.props))
  function s.update(values)
    for k, v in pairs(values) do s[k] = v end
    if values.text and not values.left then s.left = values.text end
    refresh()
  end
  segments[#segments + 1] = s
  layout.on(function(left)
    structure(s, left)
    refresh()
  end)
  return s
end

-- A round end of a row of segments (top bar only)
function M.cap(name, side, position, color)
  local cap = sbar.add("item", name, {
    position = position,
    padding_left = 0,
    padding_right = 0,
    icon = { string = M.glyphs["cap_" .. side], color = color, font = M.glyph_font,
             padding_left = 0, padding_right = side == "left" and -2 or 0 },
    label = { drawing = false },
  })
  layout.on(function(left) cap:set({ drawing = not left }) end)
end

return M
