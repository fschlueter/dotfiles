-- A stand-in for SbarLua: records items and properties, never runs a command or talks to the bar.
--   local bar = require("mock_bar").new()   sets the global sbar
-- bar.items[name] = { props, subs }, bar.calls (count per function), bar.execs ({ cmd, cb }), bar.refs (callbacks, kept as SbarLua does)
local M = {}

local function merge(a, b)
  for k, v in pairs(b) do
    if type(v) == "table" then
      if type(a[k]) ~= "table" then a[k] = {} end
      merge(a[k], v)
    elseif (k == "icon" or k == "label") then
      if type(a[k]) ~= "table" then a[k] = {} end
      a[k].string = v
    else
      a[k] = v
    end
  end
  return a
end
M.merge = merge

-- Setting a background color turns its drawing on (README, Known limits)
local function set(props, new)
  for _, part in ipairs({ new, type(new.icon) == "table" and new.icon or {}, type(new.label) == "table" and new.label or {} }) do
    if type(part.background) == "table" and part.background.color and part.background.drawing == nil then part.background.drawing = true end
  end
  merge(props, new)
end

function M.new(displays)
  local bar = { items = {}, order = {}, calls = {}, execs = {}, refs = {}, bar = {}, default = {}, warnings = {} }
  local function count(name) bar.calls[name] = (bar.calls[name] or 0) + 1 end
  local function keep(fn) bar.refs[#bar.refs + 1] = fn end
  local api = {
    begin_config = function() end, end_config = function() end, event_loop = function() end,
    bar = function(p) count("bar"); set(bar.bar, p) end,
    default = function(p) count("default"); merge(bar.default, p) end,
    trigger = function() count("trigger") end,
    exec = function(cmd, cb) count("exec"); bar.execs[#bar.execs + 1] = { cmd = cmd, cb = cb }; if cb then keep(cb) end end,
    delay = function(_, cb) count("delay"); keep(cb) end,
    query = function(what) count("query"); return what == "displays" and (displays or {}) or {} end,
    remove = function(pattern)
      count("remove")
      local prefix = pattern:match("^/(.*)%.%*/$")
      prefix = prefix and prefix:gsub("\\%.", ".") or nil
      for i = #bar.order, 1, -1 do
        local n = bar.order[i]
        if n == pattern or prefix and n:sub(1, #prefix) == prefix then bar.items[n] = nil; table.remove(bar.order, i) end
      end
    end,
  }
  local function set_item(name, p)
    count("set")
    local it = bar.items[name]
    if not it then bar.warnings[#bar.warnings + 1] = "set on missing item " .. name; return end
    set(it.props, p)
  end
  api.set = set_item
  function api.add(kind, name, props)
    count("add " .. kind)
    if kind == "event" then return end
    if bar.items[name] then bar.warnings[#bar.warnings + 1] = "added twice: " .. name end
    if props and next(props) == nil then bar.warnings[#bar.warnings + 1] = "empty props: " .. name end
    local it = { name = name, props = {}, subs = {} }
    bar.items[name] = it
    bar.order[#bar.order + 1] = name
    set(it.props, props or {})
    return {
      name = name,
      set = function(_, p) set_item(name, p) end,
      subscribe = function(_, events, fn)
        count("subscribe")
        keep(fn)
        for _, e in ipairs(type(events) == "table" and events or { events }) do it.subs[e] = fn end
      end,
      query = function() return {} end,
    }
  end
  -- Sends an event to every item that subscribed to it, or only to item
  function bar.fire(event, env, item)
    env = env or {}
    env.SENDER = event
    for _, n in ipairs({ table.unpack(bar.order) }) do
      local it = bar.items[n]
      if it and it.subs[event] and (not item or item == n) then env.NAME = n; it.subs[event](env) end
    end
  end
  sbar = api
  return bar
end

return M
