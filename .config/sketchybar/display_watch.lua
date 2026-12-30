-- Picks the bar's display and its layout (`layout.sh auto`) at load and on
-- display changes; it switches the layout (live, helpers/layout.lua) only when it changes.
-- Once display changes settle (3 s after the last one), display_check.sh restarts
-- sketchybar if its display list is stale.
local dir = "'" .. os.getenv("CONFIG_DIR") .. "/"
local cmd = dir .. "layout.sh' auto"
local check = dir .. "display_check.sh'"

local watcher = sbar.add("item", "display_watch", { drawing = false, updates = true })
local log = require("wake_log")
local gen = 0
watcher:subscribe("display_change", function(env)
  require("helpers.bar_display").active_changed(env.INFO)
  log("display_watch: layout.sh auto")
  sbar.exec(cmd, function()
    log("display_watch: layout.sh done")
    require("items.panel").fit()
  end)
  gen = gen + 1
  local mine = gen
  sbar.delay(3, function() if gen == mine then sbar.exec(check) end end)
end)
-- fit: layout.sh may correct the bar's display without a layout switch
sbar.exec(cmd, function() require("items.panel").fit() end)
