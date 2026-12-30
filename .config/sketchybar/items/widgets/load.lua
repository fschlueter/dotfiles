-- Load as text, like the prompt's sysinfo: network rates, memory available, CPU, and the GPU only from
-- 80 %. Quiet segments that take a warning color above their levels.
-- Click on the memory: popup with its parts (memory_popup.lua).
-- The event provider system_load reads everything every 5 s and sends it as one event.
local colors = require("colors")
local icons = require("icons")
local segment = require("helpers.segment")

-- First builds the helpers (system_load, menus) if needed. After the load, so that the first event finds the segments.
sbar.delay(0, function()
  sbar.exec("make -C $CONFIG_DIR/helpers >/dev/null 2>&1; killall system_load >/dev/null 2>&1;"
    .. " $CONFIG_DIR/helpers/event_providers/system_load/bin/system_load load_update 5")
end)

-- Segment colors for a load in %; levels: { yellow, orange, red }
local function level(load, levels)
  local color = load >= levels[3] and colors.red or load >= levels[2] and colors.orange
    or load >= levels[1] and colors.yellow or nil
  return color or colors.strip, color and colors.bg or colors.fg
end

local cpu = segment.add("widgets.cpu", { lines = { icons.load.cpu, "?" } })
local gpu = segment.add("widgets.gpu", { hidden = true })
local memory = segment.add("widgets.memory", { lines = { icons.load.memory, "?" } })
local show_memory = require("items.widgets.memory_popup")(memory.item)
local network = segment.add("widgets.network", { lines = { "↓?", "↑?" }, line_size = 10.0, lift = 3 })

-- Rate: kB/s below 0.1 MB/s ("12k"), else MB/s ("2.3M", "12M")
local function fmt(rate)
  local mb = rate / 1e6
  if mb < 0.1 then return string.format("%.0fk", rate / 1e3) end
  return string.format(mb < 10 and "%.1fM" or "%.0fM", mb)
end

-- env: see system_load.c; a value that could not be read is missing, its segment keeps the last one
cpu.item:subscribe("load_update", function(env)
  local load, busy = tonumber(env.CPU), tonumber(env.GPU)
  if load then
    local color, fg = level(load, { 30, 60, 80 })
    cpu.update({ lines = { icons.load.cpu, string.format("%d%%", load) }, color = color, fg = fg })
  end
  if busy then
    gpu.update({ hidden = busy < 80, lines = { icons.load.gpu, busy .. "%" }, color = colors.red, fg = colors.bg })
  end
  local mem = { wired = tonumber(env.WIRED), app = tonumber(env.APP), compressed = tonumber(env.COMPRESSED),
                total = tonumber(env.TOTAL) }
  if mem.total then
    mem.used = mem.wired + mem.app + mem.compressed
    mem.available = mem.total - mem.used
    local color, fg = level(mem.used * 100 // mem.total, { 60, 75, 90 })
    memory.update({ lines = { icons.load.memory, string.format("%.0fG", mem.available / 2^30) }, color = color, fg = fg })
    show_memory(mem)
  end
  local down, up = tonumber(env.DOWN), tonumber(env.UP)
  if down then network.update({ lines = { "↓" .. fmt(down), "↑" .. fmt(up) } }) end
end)
