-- Pixel art for popup rows: character grids written as PNGs in the theme's
-- colors (at every bar load, so theme changes recolor them), drawn by
-- sketchybar without smoothing at scale 1.5 (one art pixel = 3 device pixels).
local colors = require("colors")

local M = {}

M.dir = os.getenv("HOME") .. "/.cache/sketchybar/art"
os.execute("mkdir -p '" .. M.dir .. "'")

-- Minimal PNG writer (RGBA, uncompressed deflate blocks)
local crc_table = {}
for i = 0, 255 do
  local c = i
  for _ = 1, 8 do
    c = (c & 1 == 1) and (0xedb88320 ~ (c >> 1)) or (c >> 1)
  end
  crc_table[i] = c
end

local function crc32(s)
  local c = 0xffffffff
  for i = 1, #s do
    c = crc_table[(c ~ s:byte(i)) & 0xff] ~ (c >> 8)
  end
  return c ~ 0xffffffff
end

local function adler32(s)
  local a, b = 1, 0
  for i = 1, #s do
    a = (a + s:byte(i)) % 65521
    b = (b + a) % 65521
  end
  return (b << 16) | a
end

local function chunk(kind, data)
  return string.pack(">I4", #data) .. kind .. data .. string.pack(">I4", crc32(kind .. data))
end

local function rgba(argb)
  return string.pack("BBBB", (argb >> 16) & 0xff, (argb >> 8) & 0xff, argb & 0xff,
                     (argb >> 24) & 0xff)
end

-- Writes a w x h PNG; pixel(x, y) returns its ARGB color (x, y from 1)
local function write(path, w, h, pixel)
  local raw = {}
  for y = 1, h do
    raw[#raw + 1] = "\0"
    for x = 1, w do
      raw[#raw + 1] = rgba(pixel(x, y))
    end
  end
  raw = table.concat(raw)
  local blocks, size = {}, 65535 -- the most a stored deflate block holds
  for from = 1, #raw, size do
    local data = raw:sub(from, from + size - 1)
    blocks[#blocks + 1] = string.pack("<BI2I2", from + size > #raw and 1 or 0, #data, (~#data) & 0xffff) .. data
  end
  local zlib = "\x78\x01" .. table.concat(blocks) .. string.pack(">I4", adler32(raw))
  local f = io.open(path, "wb")
  if not f then return false end
  f:write("\x89PNG\r\n\x1a\n",
          chunk("IHDR", string.pack(">I4I4BBBBB", w, h, 8, 6, 0, 0, 0)),
          chunk("IDAT", zlib), chunk("IEND", ""))
  f:close()
  return true
end

-- Writes `rows` (strings of equal length, one char per pixel) to `path`;
-- `palette` maps chars to ARGB colors, unmapped chars are transparent.
function M.write_png(path, rows, palette)
  return write(path, #rows[1], #rows, function(x, y) return palette[rows[y]:sub(x, x)] or 0 end)
end

-- Writes the end of a powerline segment, as tall as the segment and half as wide (smoothed edges; draw it at scale 0.5).
-- shape: "right" or "left" (arrows that point there), "round_right" or "round_left" (half circles).
-- thin: only the arrow's outline, else filled.
function M.write_tip(path, height, shape, color, thin)
  local h = 2 * height
  local w = height
  local line = 3 -- px, horizontally
  local round, left = shape:find("^round") ~= nil, shape:find("left$") ~= nil
  return write(path, w, h, function(x, y)
    if left then x = w + 1 - x end
    local from_middle = math.abs((2 * y - 1) / h - 1)
    local edge = w * (round and math.sqrt(1 - from_middle ^ 2) or 1 - from_middle) -- end of the shape in this row
    local cover = math.min(1, edge - x + 1)
    if thin then cover = math.min(cover, x - edge + line) end
    return colors.with_alpha(color, math.max(0, cover))
  end)
end

-- Writes a w x h pt strip (draw it at scale 1) in color that fades out over `fade` pt toward a gap in the middle of
-- its longer side.
function M.write_fade(path, w, h, color, gap, fade)
  local length, steps = math.max(w, h), {}
  for i = 1, length do
    local t = math.max(0, math.min(1, (math.abs(i - 0.5 - length / 2) - gap / 2) / fade)) -- 0 at the gap, 1 where it is opaque
    steps[i] = colors.with_alpha(color, t * t * (3 - 2 * t))
  end
  return write(path, w, h, function(x, y) return steps[w > h and x or y] end)
end

-- Writes the top edge of a vertical bar's cell, w x depth pt (draw it at scale 0.5): color fills the area above
-- the shape, the rest is transparent. thin: only the shape's outline.
-- Shapes: "down" (an arrow) and "bottom" (a round end); "up" and "top" leave out the same, turned upside down.
-- height: a whole cell this tall instead, color fills the area below the shape.
function M.write_edge(path, w, depth, shape, color, thin, height)
  w, depth = 2 * w, 2 * depth
  local round, inverse = shape == "bottom" or shape == "top", shape == "up" or shape == "top"
  local function edge(x)
    local from_middle = math.abs(x - 0.5 - w / 2)
    local y = depth * (1 - from_middle / (w / 2))
    if round then
      local dx = math.max(0, from_middle - (w / 2 - depth)) -- into the round corner (radius: depth)
      y = math.sqrt(math.max(0, depth ^ 2 - dx ^ 2))
    end
    return inverse and depth - y or y
  end
  return write(path, w, height and 2 * height or depth, function(x, y)
    local bottom = edge(x)
    if height then return colors.with_alpha(color, math.max(0, math.min(1, y - bottom))) end
    if thin then bottom = 2.5 + bottom * (1 - 3 / depth) end -- keeps the line inside the cell
    local cover = bottom - y + 1
    if thin then cover = math.min(cover, y - bottom + 2.5) end
    return colors.with_alpha(color, math.max(0, math.min(1, cover)))
  end)
end

-- Icon properties showing the PNG at `path` in a popup row; the gap to the
-- label is width - padding_left - 18 pt (12 px art at scale 1.5).
function M.icon(path)
  return {
    string = "",
    width = 44,
    background = {
      color = 0x00000000,
      image = { string = path, padding_left = 8, scale = 1.5 },
    },
  }
end

return M
