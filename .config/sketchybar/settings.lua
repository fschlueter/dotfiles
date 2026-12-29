-- Bar layout: "top" (horizontal) or "left" (vertical), the one at load; helpers/layout.lua
-- updates it on a live switch. Read from the state file `layout` (written by layout.sh), default "top".
local function read_layout()
  local dir = os.getenv("CONFIG_DIR") or "."
  local f = io.open(dir .. "/layout", "r")
  if not f then return "top" end
  local layout = f:read("l")
  f:close()
  return layout == "left" and "left" or "top"
end

-- Left layout
local cell_width = 40
local cell_margin = 5 -- between the cells and the bar's edge

return {
  layout = read_layout(),
  -- Colors: the theme selected with `theme` for the "terminal" or for "herdr"
  theme_source = "terminal",
  paddings = 2,

  -- Top layout: bar thickness (macOS menu bar: 30 pt on the external displays)
  bar_height = 34,
  menu_bar_height = 30,
  -- Left layout: distances of the bar from the screen's top and bottom edge. On the built-in display the same
  -- as of the tiled windows (top: its menu bar with the notch, 38, and AeroSpace's gap, 12); on others the
  -- auto-hidden menu bar must not cover the bar when it unfolds.
  bar_top = { builtin = 50, other = 30 },
  bar_bottom = 11,
  -- Left layout: the cells are centred in the bar
  bar_width = cell_width + 2 * cell_margin,
  cell_width = cell_width,
  cell_margin = cell_margin,
  -- The bar floats this far from the screen's edge (left layout: the left one, top: the top one) ...
  bar_inset = 6,
  bar_side_inset = 10, -- ... and on top this far from the sides, like the windows (AeroSpace's gap)
  bar_radius = 14, -- of the background; larger: the corners of the left bar's end cells would cover its border

  -- One monospaced Nerd Font for everything, as in Ghostty; it holds the icons and the powerline glyphs too.
  -- Its only weights are Regular and Bold. App icons use sketchybar-app-font.
  font = "MesloLGS Nerd Font",
}
