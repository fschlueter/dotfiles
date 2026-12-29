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

local bar_width = 46 -- layout.sh reads it too
local cell_background_inset = 3

return {
  layout = read_layout(),
  -- Colors: the theme selected with `theme` for the "terminal" or for "herdr"
  theme_source = "terminal",
  paddings = 2,

  -- Top layout: bar thickness (macOS menu bar: 30 pt on the external displays)
  bar_height = 38,
  -- Left layout: the bar starts this far below the screen's top edge, so the auto-hidden
  -- macOS menu bar doesn't cover it when it unfolds (bar.lua)
  menu_bar_height = 30,
  -- Left layout: cells are this much narrower than the bar.
  bar_width = bar_width,
  cell_width = bar_width - 2 * cell_background_inset,

  -- One monospaced Nerd Font for everything, as in Ghostty; it holds the icons and the powerline glyphs too.
  -- Its only weights are Regular and Bold. App icons use sketchybar-app-font.
  font = "MesloLGS Nerd Font",
}
