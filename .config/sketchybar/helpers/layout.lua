-- Bar layout, "top" (horizontal) or "left" (vertical), switched live without a reload:
-- layout.sh triggers the event `layout_switch` (LAYOUT=top|left), and switch() re-applies
-- the appliers the item files registered with on().
-- An applier must set every property it sets for one layout also for the other (to that
-- layout's value or the default), or the value sticks after a switch. Check a change with
-- tools/item_diff.sh: a fresh load in a layout and a switch to it must dump the same.
local settings = require("settings")

local M = { appliers = {} }

local function is_left() return settings.layout == "left" end
M.is_left = is_left

-- Deep merge of extra into base (returns base)
function M.merge(base, extra)
  for k, v in pairs(extra or {}) do
    if type(v) == "table" and type(base[k]) == "table" then
      M.merge(base[k], v)
    else
      base[k] = v
    end
  end
  return base
end

-- fn(left) runs now and on every switch
function M.on(fn)
  M.appliers[#M.appliers + 1] = fn
  fn(is_left())
end

-- At the end of the load
function M.loaded()
  sbar.add("event", "layout_switch")
  local watcher = sbar.add("item", "layout_watch", { drawing = false, updates = true })
  watcher:subscribe("layout_switch", function(env) M.switch(env.LAYOUT) end)
end

function M.switch(layout)
  if (layout ~= "top" and layout ~= "left") or layout == settings.layout then return end
  settings.layout = layout
  local left = is_left()
  for _, fn in ipairs(M.appliers) do fn(left) end
end

return M
