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
  -- Colors: the theme selected with `theme` for the "terminal" or for "herdr" (`theme` reloads the bar only for "terminal")
  theme_source = "terminal",
  paddings = 2,

  -- Top layout: bar thickness
  bar_height = 34,
  bar_top_inset = 2, -- distance to the screen's top edge
  -- Height the built-in display keeps free for its menu bar with the notch, also while that is hidden
  notch_height = 38,
  notch_width = 0.1222, -- of the display's width (220 of 1800 pt)
  notch_fade = 150, -- top layout: pt over which the bar's background fades out on both sides of the notch
  -- Left layout: distances of the bar from the screen's top and bottom edge. On the built-in display the same
  -- as of the tiled windows (top: notch_height and AeroSpace's gap, 12); on others the
  -- auto-hidden menu bar must not cover the bar when it unfolds.
  bar_top = { builtin = 50, other = 30 },
  bar_bottom = 11,
  left_gap = 100, -- pt without background in the bar's middle ...
  left_fade = 150, -- ... and over which it fades out above and below
  -- Left layout: the cells are centred in the bar
  bar_width = cell_width + 2 * cell_margin,
  cell_width = cell_width,
  cell_margin = cell_margin,
  bar_inset = 6, -- left layout: distance to the screen's left edge
  bar_side_inset = 10, -- top layout: distance to the sides, like the windows (AeroSpace's gap)
  bar_radius = 14, -- of the background

  -- One monospaced Nerd Font for everything, as in Ghostty; it holds the icons too.
  -- Its only weights are Regular and Bold. App icons use sketchybar-app-font.
  font = "MesloLGS Nerd Font",
}
