-- Where layout.sh auto put the bar (file `bar_display`)
local aerospace = require("helpers.shell").aerospace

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

function M.is_builtin()
  local _, screen = read()
  return screen == "built-in"
end

-- Shell test: is the bar's display focused?
local function is_focused(screen)
  return aerospace .. " list-monitors --focused --format '%{monitor-is-main}|%{monitor-name}'"
    .. " | grep -q '" .. (screen == "built-in" and "|Built-in" or "^true") .. "'"
end

-- Shell command that prints "yes" if the bar's display is focused, else "no"
function M.is_focused_cmd()
  local _, screen = read()
  return is_focused(screen) .. " && echo yes || echo no"
end

-- Shell command that focuses the bar's display if it is not focused. Needed before a popup:
-- sketchybar draws popups only on the active display (v2.24.1 src/bar.c).
function M.focus_cmd()
  local _, screen = read()
  -- after a change, wait until sketchybar has noticed it too
  return is_focused(screen) .. " || { " .. aerospace .. " focus-monitor "
    .. (screen == "built-in" and "built-in" or "main") .. "; sleep 0.4; }"
end

return M
