-- Checks of the config without the bar, on a stand-in for SbarLua (mock_bar.lua). Run it through offline.sh.
-- They see properties and calls, not what sketchybar draws.
local conf, mode = arg[1], arg[2]
package.path = arg[0]:match("^(.*)/") .. "/?.lua;" .. conf .. "/?.lua;" .. conf .. "/?/init.lua;" .. package.path
local mock = require("mock_bar")
local displays = { { ["arrangement-id"] = 1, frame = { x = 0, y = 0, w = 1512, h = 982 } } }
local failures = 0

local function fail(...)
  failures = failures + 1
  print("FAILED", ...)
end

-- Runs init.lua in a layout and returns the stand-in
local function load_config(layout)
  for name in pairs(package.loaded) do
    if package.searchpath(name, conf .. "/?.lua;" .. conf .. "/?/init.lua") then package.loaded[name] = nil end
  end
  local bar = mock.new(displays)
  package.loaded.sketchybar = sbar
  require("settings").layout = layout
  require("helpers.bar_display").is_builtin = function() return true end -- the case with a notch
  dofile(conf .. "/init.lua")
  return bar
end

local function flat(t, prefix, out)
  for k, v in pairs(t) do
    if type(v) == "table" then flat(v, prefix .. k .. ".", out) else out[prefix .. k] = v end
  end
  return out
end

-- Is the property inside a part that is not drawn, or the look of an empty text?
local function undrawn(props, key)
  if props.drawing == false then return true end
  local text, look = key:match("^(%a+)%.(%a+)")
  if (look == "font" or look == "color") and type(props[text]) == "table" and props[text].string == "" then return true end
  local t = props
  for part in key:gmatch("([^.]+)%.") do
    t = type(t) == "table" and t[part] or nil
    if type(t) == "table" and t.drawing == false then return true end
  end
  return false
end

-- Answers for commands: { pattern of the command, output }; every other command fails
local answers = {
  { "list%-windows %-%-all", "1|12|Safari|A page\n2|13|Ghostty|herdr: x\n" },
  { "menus/bin/menus %-l", "yes\nwindow 12\n345\n1\tFile\n2\tEdit\n" },
  { "menus/bin/menus %-e", "1\te\t⌘N\tNew\n2\ts\t\tOpen Recent\nmore\n" },
}

-- Runs the callbacks of all commands started so far
local function answer(bar, what)
  local execs = bar.execs
  bar.execs = {}
  for _, e in ipairs(execs) do
    local out, code = "", 1
    for _, a in ipairs(answers) do if e.cmd:find(a[1]) then out, code = a[2], 0 end end
    if e.cb then
      local ok, err = pcall(e.cb, out, code)
      if not ok then fail(what, e.cmd:sub(1, 60), err) end
    end
  end
end

local load_values = { CPU = "12", GPU = "85", WIRED = "4000000000", APP = "20000000000", COMPRESSED = "6000000000",
                      TOTAL = "51539607552", DOWN = "12000", UP = "2300000" }

local modes = {}

-- A fresh load in a layout and a live switch to it must give the same properties
function modes.switch()
  for _, to in ipairs({ "left", "top" }) do
    local fresh = load_config(to)
    local switched = load_config(to == "left" and "top" or "left")
    require("helpers.layout").switch(to)
    fresh.items.bar, switched.items.bar = { props = fresh.bar }, { props = switched.bar }
    for _, name in ipairs({ "bar", table.unpack(fresh.order) }) do
      local pa, pb = fresh.items[name].props, (switched.items[name] or { props = {} }).props
      local a, b, keys = flat(pa, "", {}), flat(pb, "", {}), {}
      for k in pairs(a) do keys[k] = true end
      for k in pairs(b) do keys[k] = true end
      for k in pairs(keys) do
        if a[k] ~= b[k] and not (undrawn(pa, k) and undrawn(pb, k)) then
          fail(to, name, k, "fresh: " .. tostring(a[k]), "switched: " .. tostring(b[k]))
        end
      end
    end
    if #fresh.order ~= #switched.order then fail(to, "items", #fresh.order, #switched.order) end
  end
end

-- Every popup opens with rows, closes without leftovers and touches no removed row, also when its commands fail
function modes.popups()
  for _, layout in ipairs({ "top", "left" }) do
    local bar = load_config(layout)
    bar.fire("load_update", load_values)
    local anchors = {}
    for _, n in ipairs(bar.order) do if bar.items[n].subs.popup_toggle then anchors[#anchors + 1] = n end end
    if #anchors == 0 then fail(layout, "no popups found") end
    for _, n in ipairs(anchors) do
      local what, before = layout .. " " .. n, #bar.order
      bar.execs = {}
      bar.fire("popup_toggle", { ITEM = n })
      answer(bar, what)
      if n == "front_app" then bar.fire("app_menu_unfold", { MENU = "1" }) end
      answer(bar, what)
      bar.fire("load_update", load_values)
      if #bar.order == before then fail(what, "popup has no rows") end
      if not (bar.items[n].props.popup or {}).drawing then fail(what, "popup not shown") end
      bar.fire("popup_toggle", { ITEM = n })
      answer(bar, what)
      -- once more, closed before its commands have answered
      bar.fire("popup_toggle", { ITEM = n })
      if #bar.order == before then answer(bar, what) end -- opens only with the first answer
      bar.fire("popup_toggle", { ITEM = n })
      answer(bar, what)
      if #bar.order ~= before then fail(what, #bar.order - before .. " rows left over") end
    end
    for _, w in ipairs(bar.warnings) do fail(layout, w) end
  end
end

-- The cost of a load: Lua's CPU time and the calls to sketchybar
function modes.load()
  load_config("top")
  local t = os.clock()
  local bar = load_config("top")
  print(string.format("Lua CPU %.1f ms, %d items", (os.clock() - t) * 1e3, #bar.order))
  for name, n in pairs(bar.calls) do print("  " .. name, n) end
end

if mode == "check" then
  modes.switch()
  modes.popups()
elseif modes[mode] then
  modes[mode]()
else
  error("unknown mode " .. tostring(mode))
end
if failures > 0 then os.exit(1) end
if mode ~= "load" then print("ok") end
