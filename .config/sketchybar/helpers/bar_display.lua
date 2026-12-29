-- Where layout.sh auto put the bar (file `bar_display`)
local path = (os.getenv("CONFIG_DIR") or ".") .. "/bar_display"

local function read()
  local f = io.open(path, "r")
  if not f then return nil, nil end
  local display, screen = f:read("l", "l")
  f:close()
  return display, screen
end

local M = {}

-- Value for the bar's `display`
function M.display()
  local display = read()
  return display and display:match("^%d+$") or "main"
end

-- Shell command that prints "yes" if the bar's display is focused, else "no"
function M.is_focused_cmd()
  local _, screen = read()
  return "/opt/homebrew/bin/aerospace list-monitors --focused --format '%{monitor-is-main}|%{monitor-name}'"
    .. " | grep -q '" .. (screen == "built-in" and "|Built-in" or "^true") .. "' && echo yes || echo no"
end

-- Shell command that focuses the bar's display (nothing to do if it is focused already). Needed before
-- a popup: sketchybar draws popups only on the active display (v2.24.1 src/bar.c).
function M.focus_cmd()
  local _, screen = read()
  local monitor = screen == "built-in" and "built-in" or "main"
  -- after a change, wait until sketchybar has noticed it too
  return "PATH=/opt/homebrew/bin:$PATH; before=$(aerospace list-monitors --focused); aerospace focus-monitor "
    .. monitor .. '; [ "$before" = "$(aerospace list-monitors --focused)" ] || sleep 0.4'
end

return M
