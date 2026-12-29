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

-- Shell test: does this aerospace command list the bar's display?
local function lists_bar(command, screen)
  return aerospace .. command .. " --format '%{monitor-is-main}|%{monitor-name}'"
    .. " | grep -q '" .. (screen == "built-in" and "|Built-in" or "^true") .. "'"
end

local function is_focused(screen) return lists_bar(" list-monitors --focused", screen) end

-- Shell command that prints "yes" if the bar's display is focused, else "no"
function M.is_focused_cmd()
  local _, screen = read()
  return is_focused(screen) .. " && echo yes || echo no"
end

-- Shell command that focuses the bar's display if it is not focused. Needed before a popup:
-- sketchybar draws popups only on the active display (v2.24.1 src/bar.c). Without a window there, macOS keeps the
-- old one active: then helpers/focus_display takes the focus until release_cmd.
function M.focus_cmd()
  local _, screen = read()
  local name = screen == "built-in" and "built-in" or "main"
  -- after a change, wait until sketchybar has noticed it too: at most this long, see on_active
  return "if " .. lists_bar(" list-windows --workspace visible", screen) .. "; then "
    .. is_focused(screen) .. " || { " .. aerospace .. " focus-monitor " .. name .. "; sleep 0.4; }; "
    .. "else $CONFIG_DIR/helpers/focus_display/bin/focus_display " .. name .. " >/dev/null 2>&1 & sleep 0.4; fi"
end

M.release_cmd = "pkill -x focus_display"

-- fn(on_bar) runs when another display has become the active one; on_bar: it is the bar's
local listeners = {}
function M.on_active(fn) listeners[#listeners + 1] = fn end

-- For display_watch.lua. adid: arrangement id of the active display
function M.active_changed(adid)
  local on_bar = tonumber(adid) == (tonumber(M.display()) or 1) -- the main display is the first
  for _, fn in ipairs(listeners) do fn(on_bar) end
end

return M
