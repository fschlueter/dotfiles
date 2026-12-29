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
  -- one stored deflate block holds up to 65535 bytes, plenty for small art
  local zlib = "\x78\x01" .. string.pack("<BI2I2", 1, #raw, (~#raw) & 0xffff) .. raw
               .. string.pack(">I4", adler32(raw))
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

-- Writes a right-pointing powerline arrow as tall as a segment and half as wide (smoothed edges; draw it at
-- scale 0.5). thin: only its outline, else filled.
function M.write_arrow(path, height, color, thin)
  local h = 2 * height
  local w = height
  local line = 3 -- px, horizontally
  return write(path, w, h, function(x, y)
    local edge = w * (1 - math.abs((2 * y - 1) / h - 1)) -- right end of the arrow in this row
    local cover = math.min(1, edge - x + 1)
    if thin then cover = math.min(cover, x - edge + line) end
    return colors.with_alpha(color, math.max(0, cover))
  end)
end

-- Shapes of write_edge: depth (0 to 1) of the painted part at u, the distance from the middle (0) to a side (1)
local shapes = {
  down = function(u) return 1 - u end, -- arrow pointing down
  up = function(u) return u end,       -- its counterpart: leaves out an arrow pointing up
}

-- Writes the top edge of a vertical bar's cell of w x h pt (draw it at scale 0.5): color fills the area
-- above the shape, which is depth pt high; the rest is transparent. thin: only the shape's outline;
-- below: the area below the shape instead.
-- Shapes: down, up, bottom (a bar end rounded at the bottom), top (leaves out one rounded at the top).
function M.write_edge(path, w, h, depth, shape, color, thin, below)
  w, h, depth = 2 * w, 2 * h, 2 * depth
  local function edge(x)
    local from_middle = math.abs(x - 0.5 - w / 2)
    if shapes[shape] then return depth * shapes[shape](from_middle / (w / 2)) end
    local dx = math.max(0, from_middle - (w / 2 - depth)) -- into the round corner (radius: depth)
    local y = math.sqrt(math.max(0, depth ^ 2 - dx ^ 2))
    return shape == "bottom" and y or depth - y
  end
  return write(path, w, h, function(x, y)
    local bottom = edge(x)
    if thin then bottom = 2.5 + bottom * (1 - 3 / depth) end -- keeps the line inside the cell
    local cover = bottom - y + 1
    if thin then cover = math.min(cover, y - bottom + 2.5) end
    cover = math.max(0, math.min(1, cover))
    return colors.with_alpha(color, below and 1 - cover or cover)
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
      image = { string = path, padding_left = 8, scale = 1.5, corner_radius = 0, border_width = 0 },
    },
  }
end

return M
