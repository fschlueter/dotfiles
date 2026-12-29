-- Powerline segments, like the oh-my-posh prompt: flat colored blocks joined by arrows. M.add makes those of
-- the bar's right side (left bar: the bottom), one sketchybar item each. Top bar: its icon is the arrow at the
-- left edge, its label the text. Left bar: the arrow is an image at the cell's top edge (M.edge).
--   local s = segment.add(name, { color, fg, text, left, left2, hidden, align, props })
--     color  background (default colors.strip: a quiet segment); fg: text color (default colors.fg)
--     text   top bar's text; left: the left bar's (default text); left2: its second line, below
--     left_size  font size of left if there is a left2 (default 14, for an icon)
--     align  of the popup on the top bar (default center); props: further item properties
--   s.item             the sketchybar item
--   s.update({ ... })  changes color, fg, hidden or text (with left and left2, else they are dropped)
-- M.path and M.cap: the segments at the left end and the round ends.
-- An arrow has its own segment's color on the color of the next segment to the left, so a changed color
-- or a hidden segment also redraws its neighbour (refresh()). The glyphs end 1 px before their advance width:
-- the negative padding_right closes that seam.
local colors = require("colors")
local settings = require("settings")
local layout = require("helpers.layout")
local pixel_art = require("helpers.pixel_art")

local M = {}
local segments = {} -- in the order added: rightmost first

M.glyphs = { right = "\u{E0B0}", left = "\u{E0B2}", left_thin = "\u{E0B3}",
             cap_left = "\u{E0B6}", cap_right = "\u{E0B4}" }
M.height = 24
M.glyph_font = { family = settings.font, style = "Regular", size = 18.5 }
M.text_font = { family = settings.font, style = "Bold", size = 13.0 }

-- Left bar: a cell is its arrow and below it the text, whose middle is therefore lower than the cell's
M.arrow_depth = 8
M.cell_height = 22 + M.arrow_depth
M.cell_offset = -M.arrow_depth / 2
local cell_height2 = 32 + M.arrow_depth -- with two lines
local cap_depth = 12

-- Left bar: background properties with an image at the cell's top edge in the color above it (none: no image).
-- shape: see pixel_art.write_edge; between equal colors the arrow is only a line. Below a transparent color
-- the image is the cell itself, cut off at the shape.
local written = {}
function M.edge(shape, height, color, above, depth)
  if not above then return { color = color, height = height, image = { drawing = false } } end
  local thin, cut = above == color, above == colors.transparent
  local paint = thin and colors.dim or cut and color or above
  local name = string.format("edge_%s_%d_%08x%s.png", shape, height, paint, thin and "_thin" or cut and "_cut" or "")
  local path = pixel_art.dir .. "/" .. name
  if not written[name] then
    written[name] = pixel_art.write_edge(path, settings.cell_width, height, depth or M.arrow_depth, shape,
                                         paint, thin, cut)
  end
  return { color = cut and colors.transparent or color, height = height,
           image = { drawing = true, string = path, scale = 0.5, corner_radius = 0, border_width = 0 } }
end

-- Color of the next visible segment to the left (left bar: above), or the bar's
local function neighbour(i)
  for j = i + 1, #segments do
    if not segments[j].hidden then return segments[j].color end
  end
  return layout.is_left() and colors.transparent or colors.bg
end

local function structure(s, left)
  s.two_lines = left and s.left2 ~= nil
  if s.two_lines then
    -- One column, the icon above the label: sketchybar places the label right of the icon, so icon.width = 0
    -- and padding_left = column width move the icon's centre onto the label's.
    s.item:set({
      icon = { drawing = true, width = 0, align = "center", padding_left = settings.cell_width, padding_right = 0,
               y_offset = M.cell_offset + 7, font = { family = settings.font, style = "Bold", size = s.left_size },
               background = { drawing = false } },
      label = { width = settings.cell_width, align = "center", padding_left = 0, padding_right = 0,
                y_offset = M.cell_offset - 7, font = { family = settings.font, style = "Bold", size = 10.0 } },
    })
  elseif left then
    s.item:set({
      icon = { drawing = false },
      label = { width = settings.cell_width, align = "center", padding_left = 0, padding_right = 0,
                y_offset = M.cell_offset, font = { family = settings.font, style = "Bold", size = 14.0 } },
    })
  else
    s.item:set({
      icon = { drawing = true, width = "dynamic", align = "left", padding_left = 0, padding_right = -2,
               y_offset = 0, font = M.glyph_font, background = { drawing = true, height = M.height } },
      label = { width = "dynamic", align = "left", padding_left = 5, padding_right = 7, y_offset = 0,
                font = M.text_font },
      background = { height = M.height, image = { drawing = false } },
    })
  end
  -- vertical bar: "right" aligns the popup's bottom with the item's, so it grows upwards
  s.item:set({ popup = { align = left and "right" or s.align } })
  s.sent = nil
end

local function refresh()
  local left = layout.is_left()
  for i, s in ipairs(segments) do
    if s.two_lines ~= (left and s.left2 ~= nil) then structure(s, left) end
    local next_color = neighbour(i)
    local text = left and s.left or s.text
    local key = table.concat({ tostring(s.hidden), s.color, s.fg, text, s.left2 or "", next_color }, "|")
    if key ~= s.sent then
      s.sent = key
      local props = { drawing = not s.hidden, label = { string = text, color = s.fg } }
      if left then
        props.background = M.edge("up", s.two_lines and cell_height2 or M.cell_height, s.color, next_color)
        if s.two_lines then
          props.icon = { string = text, color = s.fg }
          props.label.string = s.left2
        end
      else
        local thin = next_color == s.color -- same color: a thin line instead of an invisible arrow
        props.background = { color = s.color }
        props.icon = {
          string = thin and M.glyphs.left_thin or M.glyphs.left,
          color = thin and colors.dim or s.color,
          background = { color = next_color },
        }
      end
      s.item:set(props)
    end
  end
end

layout.on(function(left)
  for _, s in ipairs(segments) do structure(s, left) end
  refresh()
end)

function M.add(name, opts)
  local s = {
    color = opts.color or colors.strip, fg = opts.fg or colors.fg, text = opts.text or "",
    left = opts.left, left2 = opts.left2, left_size = opts.left_size or 14.0, hidden = opts.hidden or false,
    align = opts.align or "center",
  }
  s.item = sbar.add("item", name, layout.merge({
    position = "right",
    padding_left = 0,
    padding_right = 0,
    icon = { background = { corner_radius = 0, border_width = 0 } },
    background = { drawing = true },
  }, opts.props))
  function s.update(values)
    for k, v in pairs(values) do s[k] = v end
    if values.text then s.left, s.left2 = values.left, values.left2 end
    refresh()
  end
  segments[#segments + 1] = s
  structure(s, layout.is_left())
  refresh()
  return s
end

-- A segment at the left end of the top bar, its arrow (label) pointing right onto the color `after`; on the left
-- bar a cell with the icon, below the color `before`. pad_left, pad_right: the icon's paddings on the top bar.
function M.path(name, opts)
  local item = sbar.add("item", name, layout.merge({
    padding_left = 0,
    padding_right = 0,
    icon = { color = colors.bg },
    label = {
      string = M.glyphs.right,
      font = M.glyph_font,
      color = opts.color,
      padding_left = 0,
      padding_right = 0,
      background = { color = opts.after, height = M.height },
    },
    background = { drawing = true },
  }, opts.props))
  layout.on(function(left)
    item:set({
      icon = {
        width = left and settings.cell_width or "dynamic",
        align = left and "center" or "left",
        padding_left = left and 0 or opts.pad_left,
        padding_right = left and 0 or opts.pad_right,
        y_offset = left and opts.before and M.cell_offset or 0,
      },
      label = { drawing = not left },
      background = left and M.edge("down", opts.before and M.cell_height or 22, opts.color, opts.before)
        or { color = opts.color, height = M.height, image = { drawing = false } },
    })
  end)
  return item
end

-- A round end of the bar: "left" (left bar: the top) or "right" (the bottom)
function M.cap(side, color)
  local cap = sbar.add("item", "cap." .. side, {
    position = side,
    padding_left = 0,
    padding_right = 0,
    icon = { string = M.glyphs["cap_" .. side], color = color, font = M.glyph_font,
             padding_left = 0, padding_right = side == "left" and -2 or 0 },
    label = { drawing = false },
  })
  layout.on(function(left)
    if not left then
      cap:set({ icon = { drawing = true }, label = { drawing = false }, background = { drawing = false } })
      return
    end
    local background = side == "left" and M.edge("top", cap_depth, color, colors.transparent, cap_depth)
      or M.edge("bottom", cap_depth, colors.transparent, color, cap_depth)
    background.drawing = true
    cap:set({ icon = { drawing = false }, background = background,
              label = { drawing = true, string = "", width = settings.cell_width, padding_left = 0, padding_right = 0 } })
  end)
end

return M
