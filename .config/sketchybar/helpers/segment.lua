-- Powerline segments, like the oh-my-posh prompt: flat colored blocks joined by arrows. M.add makes those of
-- the bar's right side (left bar: the bottom), one sketchybar item each. Top bar: its icon is the arrow at the
-- left edge, its label the text. Left bar: the arrow is an image at the cell's top edge (M.edge).
--   local s = segment.add(name, { color, fg, text, lines, line_size, hidden, align, props })
--     color  background (default colors.strip: a quiet segment); fg: text color (default colors.fg)
--     lines  one or two texts, below each other on the left bar; line_size: font size of the first of
--            two (default 14, for an icon)
--     lift   moves the texts up on the left bar (pt)
--     text   the top bar's text (default: the lines joined by a space); alone, it is the only line too
--     align  of the popup on the top bar (default center); props: further item properties
--   s.item             the sketchybar item
--   s.update({ ... })  changes color, fg, hidden, text or lines
--   segment.refresh()  draws them; needed once, after the last add
-- M.pill: a group of its own, with round ends. M.path, M.tip and M.cap: the segments at the left end and the
-- ends of the rows.
-- An arrow has its own segment's color on the color of the next segment to the left, so a changed color
-- or a hidden segment also redraws its neighbour (refresh()). The glyphs end 1 px before their advance width:
-- the negative padding_right closes that seam.
local colors = require("colors")
local settings = require("settings")
local layout = require("helpers.layout")
local pixel_art = require("helpers.pixel_art")

local M = {}
local segments = {} -- those of M.add in the order added: rightmost first
local pills = {}    -- { cells = segments from the left, tip = item of the right end, position }

M.glyphs = { right = "\u{E0B0}", left = "\u{E0B2}", left_thin = "\u{E0B3}",
             cap_left = "\u{E0B6}", cap_right = "\u{E0B4}" }
M.height = 24
M.glyph_font = { family = settings.font, style = "Regular", size = 18.5 }
M.text_font = { family = settings.font, style = "Bold", size = 13.0 }

-- Left bar: a cell is its arrow and below it the text, whose middle is therefore lower than the cell's
M.arrow_depth = 8
local text_height, text_height2 = 22, 32 -- with one and two lines
M.cell_height = text_height + M.arrow_depth
M.cell_offset = -M.arrow_depth / 2
local cap_depth = 12
local pill_gap = { left = 40, right = 14 } -- empty space between a pill and the row beside it, by side
-- Top bar: a left pill keeps a fixed place, its middle this far left of the bar's: about halfway between
-- the spaces and the notch. So it does not move when the spaces or the app's name change.
local pill_shift = 260

-- Left bar: background properties of a cell with an image at its top edge, in the color above it. shape: see
-- pixel_art.write_edge; between equal colors the arrow is only a line.
local written = {}
function M.edge(shape, height, color, above, depth)
  depth = depth or M.arrow_depth
  local thin = above == color
  local paint = thin and colors.dim or above
  local name = string.format("edge_%s_%d_%08x%s.png", shape, depth, paint, thin and "_thin" or "")
  local path = pixel_art.dir .. "/" .. name
  if not written[name] then
    written[name] = pixel_art.write_edge(path, settings.cell_width, depth, shape, paint, thin)
  end
  return { color = color, height = height,
           image = { drawing = true, string = path, scale = 0.5, y_offset = (height - depth) // 2 } }
end

-- Color of the next visible segment to the left (left bar: above)
local function neighbour(i)
  for j = i + 1, #segments do
    if not segments[j].hidden then return segments[j].color end
  end
end

-- The properties of a form: "top" (top bar), "one" or "two" lines (left bar)
local function structure(s, form)
  -- vertical bar: "right" aligns the popup's bottom with the item's, so it grows upwards
  local props = { popup = { align = form == "top" and s.align or "right" } }
  local offset = M.cell_offset + s.lift
  if form == "two" then
    -- One column, the icon above the label: sketchybar places the label right of the icon, so icon.width = 0
    -- and padding_left = column width move the icon's centre onto the label's.
    props.icon = { drawing = true, width = 0, align = "center", padding_left = settings.cell_width, padding_right = 0,
                   y_offset = offset + 7, font = { family = settings.font, style = "Bold", size = s.line_size },
                   background = { drawing = false } }
    props.label = { width = settings.cell_width, align = "center", padding_left = 0, padding_right = 0,
                    y_offset = offset - 7, font = { family = settings.font, style = "Bold", size = 10.0 } }
  elseif form == "one" then
    props.icon = { drawing = false }
    props.label = { width = settings.cell_width, align = "center", padding_left = 0, padding_right = 0,
                    y_offset = offset, font = { family = settings.font, style = "Bold", size = 14.0 } }
  else
    props.icon = { drawing = true, width = "dynamic", align = "left", padding_left = 0, padding_right = -2,
                   y_offset = 0, font = M.glyph_font, background = { drawing = true, height = M.height } }
    props.label = { width = "dynamic", align = "left", padding_left = 5, padding_right = 7, y_offset = 0,
                    font = M.text_font }
    props.background = { height = M.height, image = { drawing = false } }
  end
  s.item:set(props)
end

-- Draws a segment if something changed. before: color of the visible one at its arrow's side (nil: none).
-- pill: the arrow points right (left bar: down) and is the previous cell's; the first cell has a round end.
local function draw(s, before, pill)
  local form = not layout.is_left() and "top" or s.lines[2] and "two" or "one"
  if form ~= s.form then
    structure(s, form)
    s.form, s.sent = form, nil
  end
  local key = table.concat({ tostring(s.hidden), s.color, s.fg, s.text, s.lines[1], s.lines[2] or "", before or "" }, "|")
  if key == s.sent then return end
  s.sent = key
  local props = { drawing = not s.hidden, label = { color = s.fg } }
  if pill then
    props.padding_left = pill.position == "left" and form ~= "top" and not before and pill_gap.left or 0
  end
  if form == "top" then
    local thin = before == s.color -- same color: a thin line instead of an invisible arrow
    props.label.string = s.text
    props.background = { color = s.color }
    if not pill then
      props.icon = { string = thin and M.glyphs.left_thin or M.glyphs.left, color = thin and colors.dim or s.color,
                     background = { color = before or colors.bg } }
    elseif before then
      props.icon = { string = M.glyphs.right, color = before, background = { color = s.color } }
    else
      props.icon = { string = M.glyphs.cap_left, color = s.color, background = { color = colors.bg } }
    end
  else
    local height = form == "two" and text_height2 or text_height
    props.label.string = s.lines[2] or s.lines[1]
    if pill and not before then
      props.background = M.edge("top", height + cap_depth, s.color, colors.bg, cap_depth)
    else
      props.background = M.edge(pill and "down" or "up", height + M.arrow_depth, s.color, before or colors.bg)
    end
    if form == "two" then props.icon = { string = s.lines[1], color = s.fg } end
  end
  s.item:set(props)
end

function M.refresh()
  for i, s in ipairs(segments) do draw(s, neighbour(i)) end
  for _, pill in ipairs(pills) do
    local before
    for _, s in ipairs(pill.cells) do
      draw(s, before, pill)
      if not s.hidden then before = s.color end
    end
    local key = (before or "none") .. tostring(layout.is_left())
    if key ~= pill.sent then
      pill.sent = key
      local props = { drawing = before ~= nil }
      if before and layout.is_left() then
        props.background = M.edge("bottom", cap_depth, colors.bg, before, cap_depth)
      elseif before then
        props.icon = { color = before }
      end
      pill.tip:set(props)
    end
  end
end
layout.on(M.refresh)

local function set_text(s, values)
  if not (values.text or values.lines) then return end
  s.text = values.text or table.concat(values.lines, " ")
  s.lines = values.lines or { values.text }
end

local function new(name, opts, position)
  local s = {
    color = opts.color or colors.strip, fg = opts.fg or colors.fg, text = "", lines = { "" },
    line_size = opts.line_size or 14.0, lift = opts.lift or 0, hidden = opts.hidden or false, align = opts.align or "center",
  }
  set_text(s, opts)
  s.item = sbar.add("item", name, layout.merge({
    position = position,
    padding_left = 0,
    padding_right = 0,
    icon = { background = { corner_radius = 0, border_width = 0 } },
    background = { drawing = true },
  }, opts.props))
  function s.update(values)
    for k, v in pairs(values) do s[k] = v end
    set_text(s, values)
    M.refresh()
  end
  return s
end

function M.add(name, opts)
  local s = new(name, opts, "right")
  segments[#segments + 1] = s
  return s
end

-- A segment at the left end of the top bar, its arrow (label) pointing right onto the next one's color; on the
-- left bar a cell with the icon. Added from the left end on, before the spaces.
-- opts: color, props, pad_left and pad_right (the icon's paddings on the top bar)
local last_path -- { item, color }
function M.path(name, opts)
  local before = last_path and last_path.color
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
      background = { color = colors.strip, height = M.height },
    },
    background = { drawing = true },
  }, opts.props))
  if last_path then M.set_after_path(opts.color) end
  last_path = { item = item, color = opts.color }
  layout.on(function(left)
    item:set({
      icon = {
        width = left and settings.cell_width or "dynamic",
        align = left and "center" or "left",
        padding_left = left and 0 or opts.pad_left,
        padding_right = left and 0 or opts.pad_right,
        y_offset = left and (before and M.cell_offset or -2) or 0,
      },
      label = { drawing = not left },
      background = not left and { color = opts.color, height = M.height, image = { drawing = false } }
        or before and M.edge("down", M.cell_height, opts.color, before)
        or M.edge("top", text_height + cap_depth, opts.color, colors.bg, cap_depth), -- the bar's round end
    })
  end)
  return item
end

-- Color of the last path segment, and the color its arrow points onto
function M.path_color() return last_path.color end
function M.set_after_path(color) last_path.item:set({ label = { background = { color = color } } }) end

-- An end of a row without text. Top bar: a glyph; left bar: an empty cell, whose background the caller sets.
function M.tip(name, position, glyph, color)
  local tip = sbar.add("item", name, {
    position = position,
    padding_left = 0,
    padding_right = 0,
    icon = { string = glyph, color = color, font = M.glyph_font, padding_left = 0, padding_right = 0 },
    label = { padding_left = 0, padding_right = 0 },
  })
  layout.on(function(left)
    tip:set({
      icon = { drawing = not left },
      label = { drawing = left, width = left and settings.cell_width or "dynamic" },
      background = { drawing = left },
    })
  end)
  return tip
end

-- A group with round ends beside the row at that side, hidden while all its cells are. cells: { name, opts }
-- from the left (at the right side: only one), opts as for M.add. Returns their segments in this order.
function M.pill(name, position, cells)
  local pill = { cells = {}, position = position }
  local function add_tip()
    pill.tip = M.tip(name .. ".end", position, M.glyphs.cap_right, colors.strip)
    pill.tip:set({ drawing = false, padding_right = position == "right" and pill_gap.right or 0 })
  end
  if position == "right" then add_tip() end
  for i, cell in ipairs(cells) do pill.cells[i] = new(cell[1], cell[2], position) end
  if position == "left" then
    add_tip()
    layout.on(function(left)
      local side = left and "left" or "center"
      for _, s in ipairs(pill.cells) do s.item:set({ position = side }) end
      -- the padding counts as part of the centred group, which moves it by half
      pill.tip:set({ position = side, padding_right = left and 0 or 2 * pill_shift })
    end)
  end
  pills[#pills + 1] = pill
  return pill.cells
end

-- A round end of the bar: "left" (only on the top bar, see M.path) or "right" (left bar: the bottom)
function M.cap(side, color)
  local cap = M.tip("cap." .. side, side, M.glyphs["cap_" .. side], color)
  if side == "left" then cap:set({ icon = { padding_right = -2 } }) end
  layout.on(function(left)
    if side == "left" then
      cap:set({ drawing = not left })
    elseif left then
      cap:set({ background = M.edge("bottom", cap_depth, colors.bg, color, cap_depth) })
    end
  end)
end

return M
