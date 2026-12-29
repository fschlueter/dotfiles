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
  bar_height = 38,
  -- Left layout: the cells start this far below the screen's top edge, so the auto-hidden
  -- macOS menu bar doesn't cover it when it unfolds (bar.lua)
  menu_bar_height = 30,
  -- Left layout: the cells are centred in the bar
  bar_width = cell_width + 2 * cell_margin,
  cell_width = cell_width,
  cell_margin = cell_margin,
  bar_inset = 6, -- the bar floats this far from the screen edges

  -- One monospaced Nerd Font for everything, as in Ghostty; it holds the icons and the powerline glyphs too.
  -- Its only weights are Regular and Bold. App icons use sketchybar-app-font.
  font = "MesloLGS Nerd Font",
}
