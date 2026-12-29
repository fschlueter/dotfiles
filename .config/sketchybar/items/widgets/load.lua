-- Load as text, like the prompt's sysinfo: network rates, memory available, CPU, and the GPU only from
-- 80 %. Quiet segments that take a warning color above their levels.
-- One command polls network, memory and GPU every 5 s; CPU comes from the event provider cpu_load.
local colors = require("colors")
local icons = require("icons")
local segment = require("helpers.segment")

local interval = 5
sbar.exec("killall cpu_load >/dev/null; $CONFIG_DIR/helpers/event_providers/cpu_load/bin/cpu_load cpu_update "
  .. interval .. ".0")

-- Segment colors for a load in %; levels: { yellow, orange, red }
local function level(load, levels)
  local color = load >= levels[3] and colors.red or load >= levels[2] and colors.orange
    or load >= levels[1] and colors.yellow or nil
  return color or colors.strip, color and colors.bg or colors.fg
end

local cpu = segment.add("widgets.cpu", { text = icons.load.cpu .. " ?", left = icons.load.cpu, left2 = "?" })
local gpu = segment.add("widgets.gpu", { hidden = true })
local memory = segment.add("widgets.memory", { text = icons.load.memory .. " ?", left = icons.load.memory, left2 = "?" })
local network = segment.add("widgets.network", { text = "↓? ↑?", left = "↓?", left2 = "↑?", left_size = 10.0, props = { update_freq = interval } })

cpu.item:subscribe("cpu_update", function(env)
  local load = tonumber(env.total_load) or 0
  local color, fg = level(load, { 30, 60, 80 })
  cpu.update({ text = string.format("%s %d%%", icons.load.cpu, load), left = icons.load.cpu,
               left2 = string.format("%d%%", load), color = color, fg = fg })
end)

-- Rate: kB/s below 0.1 MB/s ("12k"), else MB/s ("2.3M", "12M")
local function fmt(rate)
  local mb = rate / 1e6
  if mb < 0.1 then return string.format("%.0fk", rate / 1e3) end
  return string.format(mb < 10 and "%.1fM" or "%.0fM", mb)
end

-- Prints "net <bytes in> <bytes out>", "time <s>", "gpu <%>", "mem <used %> <GB available>".
-- Memory used = app (anonymous - purgeable) + wired + compressed, like Activity Monitor.
local command = [[netstat -ibI en0 | awk '/<Link#/ {print "net", $7, $10; exit}'
/usr/bin/perl -MTime::HiRes=time -e 'printf "time %.3f\n", time'
ioreg -r -c IOAccelerator | awk 'match($0, /"Device Utilization %"=[0-9]+/) {s = substr($0, RSTART, RLENGTH); sub(/.*=/, "", s); print "gpu", s; exit}'
vm_stat | awk -v m="$(sysctl -n hw.memsize)" '/page size of/ {ps = $8} /^Anonymous/ {a = $3} /purgeable/ {p = $3} /wired/ {w = $4} /occupied by compressor/ {c = $5} END {u = (a - p + w + c) * ps; printf "mem %d %.0f\n", u * 100 / m, (m - u) / 2^30}']]

local last -- { rx, tx, t } of the previous read
network.item:subscribe({ "routine", "forced" }, function()
  sbar.exec(command, function(out)
    out = tostring(out)
    local used, free = out:match("mem (%d+) (%d+)")
    if used then
      local color, fg = level(tonumber(used), { 60, 75, 90 })
      memory.update({ text = icons.load.memory .. " " .. free .. "G", left = icons.load.memory, left2 = free .. "G",
                      color = color, fg = fg })
    end
    local busy = tonumber(out:match("gpu (%d+)"))
    if busy then
      gpu.update({ hidden = busy < 80, text = string.format("%s %d%%", icons.load.gpu, busy),
                   left = icons.load.gpu, left2 = busy .. "%",
                   color = colors.red, fg = colors.bg })
    end
    local rx, tx, t = out:match("net (%d+) (%d+)%s+time ([%d.]+)")
    if not rx then return end
    rx, tx, t = tonumber(rx), tonumber(tx), tonumber(t)
    if last and t > last.t then
      -- counters can reset (interface down/up): treat negative deltas as 0
      local dt = t - last.t
      local down, up = fmt(math.max(0, rx - last.rx) / dt), fmt(math.max(0, tx - last.tx) / dt)
      network.update({ text = "↓" .. down .. " ↑" .. up, left = "↓" .. down, left2 = "↑" .. up })
    end
    last = { rx = rx, tx = tx, t = t }
  end)
end)
