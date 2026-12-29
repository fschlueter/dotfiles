-- AeroSpace workspaces, for both layouts.
-- One item per workspace: its name plus the app icons of its windows. Shown when it
-- has windows or is visible; the focused one is highlighted. Top: a quiet
-- strip with an arrow before each workspace but the first. The arrow is an image behind the name (icon
-- background): an item has only two texts, and an item per arrow would cost a window each. Click switches to it,
-- right click opens a popup listing all windows.
-- Updated on `aerospace_workspace_change` (exec-on-workspace-change in aerospace.toml)
-- and on macOS window/app events.
local colors = require("colors")
local settings = require("settings")
local layout = require("helpers.layout")
local popup = require("helpers.popup")
local segment = require("helpers.segment")
local pixel_art = require("helpers.pixel_art")
local front_app_name = require("helpers.front_app_name")
local app_name, app_icon = front_app_name.name, front_app_name.icon

local aerospace = require("helpers.shell").aerospace

sbar.add("event", "aerospace_workspace_change")

-- The workspace set: the `workspace X` bindings in aerospace.toml, read at load.
-- Read from the file, not `aerospace list-workspaces`: blocking on a process here delays
-- end_config (bar load).
local names = {}
do
  local f = io.open(os.getenv("HOME") .. "/.config/aerospace/aerospace.toml", "r")
  if f then
    local seen = {}
    for name in f:read("a"):gmatch("'workspace ([^'%s]+)'") do
      if not seen[name] then seen[name] = true; names[#names + 1] = name end
    end
    f:close()
  end
  -- AeroSpace's order: digits first, then letters
  table.sort(names, function(a, b)
    local da, db = a:match("^%d+$"), b:match("^%d+$")
    if da and db then return tonumber(a) < tonumber(b) end
    if da or db then return da ~= nil end
    return a < b
  end)
end

-- Arrows: thin between two quiet workspaces, else filled in the color of the left one
local arrow_width = segment.height / 2
local arrows = {
  thin = pixel_art.dir .. "/arrow_thin.png",
  [colors.strip] = pixel_art.dir .. "/arrow_strip.png",
  [colors.green] = pixel_art.dir .. "/arrow_focused.png",
}
pixel_art.write_arrow(arrows.thin, segment.height, colors.dim, true)
pixel_art.write_arrow(arrows[colors.strip], segment.height, colors.strip)
pixel_art.write_arrow(arrows[colors.green], segment.height, colors.green)

local function props(name)
  return {
    drawing = false,
    icon = {
      string = name,
      font = segment.text_font,
      color = colors.dim,
      background = {
        color = colors.transparent,
        height = segment.height,
        image = { scale = 0.5 },
      },
    },
    label = { color = colors.dim },
    background = { color = colors.strip, height = segment.height },
    padding_left = 0,
    padding_right = 0,
  }
end

-- Layout part of a workspace item's properties (draw() sets the icon's padding_left and, on the left bar, both widths)
local function layout_props(left)
  if left then
    -- one row across the cell: name, then the app icons
    return {
      icon = { align = "center", padding_right = 0, y_offset = segment.cell_offset },
      label = {
        align = "center",
        padding_left = 0,
        padding_right = 0,
        y_offset = segment.cell_offset,
        font = "sketchybar-app-font:Regular:10.0",
      },
    }
  end
  return {
    icon = { width = "dynamic", align = "left", padding_right = 5, y_offset = 0 },
    background = { height = segment.height, image = { drawing = false } },
    label = {
      width = "dynamic",
      align = "left",
      padding_left = 0,
      padding_right = 7,
      y_offset = 0,
      font = "sketchybar-app-font:Regular:13.0",
    },
  }
end

-- Right-click popup: all windows, grouped by workspace; click a row to focus that window.
local spaces, index_of = {}, {}  -- name -> item / bar position
local open_list -- the popup of the last opened window list

local function close_list()
  if open_list then open_list.close() end
end

local function add_window_list(space, current)
  space:set({ popup = { height = 18 } })  -- compact rows
  local p = popup(space)
  local groups, order -- workspace -> its windows; the workspaces in bar order

  function p.build()
    for _, ws in ipairs(order) do
      p.row("workspace." .. ws, {
        icon = { drawing = false },
        label = {
          string = ws,
          color = ws == current and colors.accent or colors.dim,
          font = { style = "Bold", size = 11.0 },
          padding_left = 6,
        },
      })
      for _, w in ipairs(groups[ws]) do
        local row = p.row("window." .. w.id, {
          icon = {
            string = app_icon(app_name(w.app, w.title)),
            font = "sketchybar-app-font:Regular:12.0",
            color = colors.fg,
            padding_left = 12,
            padding_right = 2,
          },
          label = {
            string = w.title ~= "" and w.title or w.app,
            color = colors.fg,
            font = { size = 11.0 },
            max_chars = 60,
            padding_right = 8,
          },
        })
        row:subscribe("mouse.clicked", function()
          p.close()
          sbar.exec(aerospace .. " focus --window-id " .. w.id)
        end)
      end
    end
  end

  local asked = 0 -- counts the clicks: only the latest one's result opens the popup
  p.on_toggle = function()
    asked = asked + 1
    if p.is_open then return p.close() end
    close_list()
    local mine = asked
    sbar.exec(aerospace .. " list-windows --all --format "
      .. "'%{workspace}|%{window-id}|%{app-name}|%{window-title}'", function(out)
      if mine ~= asked or type(out) ~= "string" then return end
      groups, order = {}, {}
      for line in out:gmatch("[^\r\n]+") do
        local ws, id, app, title = line:match("^(.-)|(%d+)|(.-)|(.*)$")
        if ws then
          if not groups[ws] then groups[ws] = {}; order[#order + 1] = ws end
          table.insert(groups[ws], { id = id, app = app, title = title })
        end
      end
      table.sort(order, function(a, b) return (index_of[a] or 99) < (index_of[b] or 99) end)
      close_list()
      open_list = p
      p.open()
    end)
  end
  return p
end

for i, name in ipairs(names) do
  local space = sbar.add("item", "spaces." .. name, props(name))
  local list = add_window_list(space, name)
  space:subscribe("mouse.clicked", function(env)
    if env.BUTTON == "right" then
      list.on_toggle()
    else
      close_list()
      sbar.exec(aerospace .. " workspace '" .. name .. "'")
    end
  end)
  spaces[name] = space
  index_of[name] = i
end

local strip_end = segment.tip("spaces.end", "left", segment.glyphs.right, colors.strip)

local state = {}  -- last parsed state: name -> { focused, visible, icons = one per app }
local sent = {}   -- name -> key of what draw() last sent, so it sets only items that changed

local function draw()
  local left = layout.is_left()
  local max_apps = left and 2 or 6 -- icons per workspace (left: what fits the cell)
  local prev = left and segment.path_color() or nil -- color of the visible workspace before (left: first the front app)
  local first
  for _, name in ipairs(names) do
    local space, s = spaces[name], state[name]
    local apps = s and table.concat(s.icons, "", 1, math.min(#s.icons, max_apps)) or ""
    local shown = s and (apps ~= "" or s.focused or s.visible) or false
    local color = s and s.focused and colors.green or colors.strip
    local key = shown and table.concat({ color, tostring(s.visible), apps, prev or "" }, "|") or "-"
    if key ~= sent[name] then
      sent[name] = key
      if not shown then
        space:set({ drawing = false })
      else
        local arrow = not left and prev and (prev == color and arrows.thin or arrows[prev]) or nil
        local text = s.focused and colors.bg or (s.visible and colors.fg or colors.dim)
        -- left bar: the name moves aside for a second app icon
        local name_width = left and (#s.icons > 1 and 14 or 19) or "dynamic"
        space:set({
          drawing = true,
          icon = {
            color = text,
            width = name_width,
            padding_left = left and 0 or 7 + (arrow and arrow_width or 0),
            background = { drawing = arrow ~= nil, image = { string = arrow, drawing = arrow ~= nil } },
          },
          label = { string = apps, drawing = apps ~= "", color = text,
                    width = left and settings.cell_width - name_width or "dynamic" },
          background = left and segment.edge("down", segment.cell_height, color, prev) or { color = color },
        })
      end
    end
    if shown then
      first = first or color
      prev = color
    end
  end
  -- the arrows at both ends of the strip
  local ends = (first or "") .. "|" .. (prev or "")
  if first and ends ~= sent[strip_end] then
    sent[strip_end] = ends
    segment.set_after_path(first)
    strip_end:set({ icon = { color = prev } })
    if left then strip_end:set({ background = segment.edge("down", segment.arrow_depth, colors.bg, prev) }) end
  end
end

-- Highlight the focused workspace at once from the event's FOCUSED_WORKSPACE (aerospace.toml),
-- before the query below confirms it. The old one keeps its visibility until then (on another
-- monitor it stays visible).
local function focus(ws)
  local new = ws and state[ws]
  if not new or new.focused then return end
  for _, s in pairs(state) do s.focused = false end
  new.focused, new.visible = true, true
  draw()
end

local query = aerospace .. " list-workspaces --all --format "
  .. "'%{workspace}|%{workspace-is-focused}|%{workspace-is-visible}'; echo '#'; "
  .. aerospace .. " list-windows --all --format '%{workspace}|%{app-name}|%{window-title}'"

-- At most one query runs; events arriving meanwhile (a switch fires up to three) share one rerun.
-- A query that never returns would block all later ones: its guard is cleared after 5 s, and
-- a result that arrives after that (an older generation) is ignored.
local busy, again, gen = false, false, 0
local log = require("wake_log")

local function update(env)
  local reason = type(env) == "table" and env.SENDER
  local logged = reason == "system_woke" or reason == "display_change"
  if reason == "aerospace_workspace_change" then focus(env.FOCUSED_WORKSPACE) end
  if busy then again = true; return end
  busy, gen = true, gen + 1
  local mine = gen
  sbar.delay(5, function() if busy and gen == mine then busy = false end end)
  if logged then log("spaces: query (" .. reason .. ")") end
  sbar.exec(query, function(out)
    if mine ~= gen then return end
    busy = false
    if logged then log("spaces: done") end
    -- events arrived meanwhile: this result predates them (it could undo focus()), so only rerun
    if again then again = false; update(); return end
    if type(out) ~= "string" then return end
    local new, seen, windows = {}, {}, false
    for line in out:gmatch("[^\r\n]+") do
      if line == "#" then
        windows = true
      elseif not windows then
        local name, focused, visible = line:match("^(.-)|(%a+)|(%a+)$")
        if name then
          new[name] = { focused = focused == "true", visible = visible == "true", icons = {} }
          seen[name] = {}
        end
      else
        local name, app, title = line:match("^(.-)|(.-)|(.*)$")
        local s = name and new[name]
        if s then
          app = app_name(app, title)
          if not seen[name][app] then
            seen[name][app] = true
            s.icons[#s.icons + 1] = app_icon(app)
          end
        end
      end
    end
    state = new
    draw()
  end)
end

layout.on(function(left)
  local p = layout_props(left)
  for _, space in pairs(spaces) do space:set(p) end
  close_list()
  sent = {}
  draw()
end)

local watcher = sbar.add("item", "spaces.watcher", { drawing = false, updates = true })
watcher:subscribe({
  "aerospace_workspace_change",
  "front_app_switched",
  "front_window_changed",  -- window titles: herdr/yazi icons (helpers/front_app_name.lua)
  "space_windows_change",
  "display_change",
  "system_woke",
  "forced",  -- also at the end of the load: the first update
}, update)
