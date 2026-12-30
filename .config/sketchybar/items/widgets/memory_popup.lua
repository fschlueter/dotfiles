-- Popup of the memory segment, laid out like the Memory panel in oMLX's menu bar menu (System Stats):
-- title, used / total and %, a bar of the used parts, then a row for each part with its color.
-- These values come from load.lua's event, so they always agree with the segment. Below them, the programs using
-- the most memory (helpers/memory_top.py, takes about 1 s): read at load and once per opening, which shows the last
-- list until the new one is there.
-- Unlike in oMLX the parts are load.lua's: Apps (anonymous - purgeable) in place of all active pages, which
-- include the file cache and miss inactive app memory; and what is left is called Available, not Free.
--   local show = require("items.widgets.memory_popup")(item)
--   show(mem)   mem: bytes { wired, app, compressed, used, available, total }; redraws the popup if it is open
local colors = require("colors")
local pixel_art = require("helpers.pixel_art")
local popup = require("helpers.popup")
local shorten = require("helpers.shorten")

local width, inset = 230, 10 -- of the rows, and of their content from both sides
local value_width = 72
local programs, name_chars = 5, 20 -- rows of the list, and what fits in one beside the value
local list_programs = '/usr/bin/python3 -I "$CONFIG_DIR/helpers/memory_top.py" ' .. programs
local bar_width, bar_height = width - 2 * inset, 9 -- pt, one art pixel each
local swatch_size, swatch_gap = 8, 6
local row_height = 20 -- also set on the backgrounds: turned on by their color, they would be 26 high (default.lua)

-- In the bar's order; the last one is its empty rest
local parts = {
  { key = "wired", name = "Wired", color = colors.blue },
  { key = "app", name = "Apps", color = colors.red },
  { key = "compressed", name = "Compressed", color = colors.magenta },
  { key = "available", name = "Available", color = colors.strip },
}
local palette = {}
for i, part in ipairs(parts) do
  local char = tostring(i)
  palette[char] = part.color
  part.swatch = pixel_art.dir .. "/memory_" .. part.key .. ".png"
  local rows = {}
  for y = 1, swatch_size do rows[y] = char:rep(swatch_size) end
  pixel_art.write_png(part.swatch, rows, palette)
end

local bar_file = pixel_art.dir .. "/memory_bar.png"
local function write_bar(mem)
  local rest = tostring(#parts)
  local line = ""
  for i = 1, #parts - 1 do
    local w = math.floor(bar_width * mem[parts[i].key] / mem.total + 0.5)
    line = line .. tostring(i):rep(math.max(2, w)) .. rest -- 1 pt gap
  end
  line = (line .. rest:rep(bar_width)):sub(1, bar_width)
  local rows = {}
  for y = 1, bar_height do rows[y] = line end
  pixel_art.write_png(bar_file, rows, palette)
end

local function gb(bytes) return string.format("%.1f", bytes / 2^30) end

return function(item)
  local p = popup(item)
  item:set({ popup = { height = row_height } })

  local mem -- the last values
  local usage, bar, values, top -- rows of the open popup

  local function fill()
    if not (p.is_open and mem) then return end
    usage:set({
      icon = { string = string.format("%s / %.0f GB", gb(mem.used), mem.total / 2^30) },
      label = { string = string.format("%.0f%%", mem.used * 100 / mem.total) },
    })
    write_bar(mem)
    bar:set({ background = { image = { string = bar_file } } })
    for i, part in ipairs(parts) do values[i]:set({ label = { string = gb(mem[part.key]) .. " GB" } }) end
  end

  -- A row with a text at the left and one at the right edge; swatch: PNG before the left one
  local function text_row(id, left, right, swatch)
    left.width, left.align = width - value_width, "left"
    left.padding_left, left.padding_right = inset + (swatch and swatch_size + swatch_gap or 0), 0
    right.width, right.align = value_width, "right"
    right.padding_left, right.padding_right = 0, inset
    return p.row(id, {
      icon = left,
      label = right,
      background = swatch and { color = colors.transparent, height = row_height, image = { string = swatch, padding_left = inset } },
    })
  end

  local used -- the last list: { GB, name } each
  local function draw_top()
    if not (p.is_open and used) then return end
    for i, program in ipairs(used) do
      top[i]:set({ icon = { string = shorten(program[2], name_chars) }, label = { string = program[1] .. " GB" } })
    end
    if not used[1] then top[1]:set({ icon = { string = "not readable" } }) end
  end

  -- One function for all readings (SbarLua keeps callbacks)
  local function read_top(out)
    local new = {}
    for size, name in tostring(out):gmatch("([%d.]+)\t([^\n]+)") do new[#new + 1] = { size, name } end
    if new[1] or not used then used = new end -- a failed reading keeps the last list
    draw_top()
  end
  sbar.exec(list_programs, read_top)

  function p.build()
    p.row("title", {
      icon = { string = "MEMORY", color = colors.accent, font = { size = 12.0 }, width = width, align = "center",
               padding_left = 0, padding_right = 0 },
      label = { drawing = false },
    })
    usage = text_row("usage", { string = "?", font = { size = 13.0 } }, { color = colors.dim })
    bar = p.row("bar", {
      width = width,
      icon = { drawing = false },
      label = { drawing = false },
      background = { color = colors.transparent, height = row_height, image = { padding_left = inset } },
    })
    values = {}
    for i, part in ipairs(parts) do
      values[i] = text_row(part.key, { string = part.name, color = colors.dim, font = { style = "Regular", size = 12.0 } },
        { string = "?" }, part.swatch)
    end
    p.separator(width)
    top = {}
    for i = 1, programs do
      top[i] = text_row("top." .. i, { string = "…", color = colors.dim, font = { style = "Regular", size = 12.0 } }, {})
    end
    fill()
    draw_top()
    sbar.exec(list_programs, read_top)
  end

  item:subscribe("mouse.clicked", p.toggle)

  return function(new)
    mem = new
    fill()
  end
end
