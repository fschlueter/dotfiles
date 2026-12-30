-- Colors of the Ghostty theme selected with `theme` (~/.local/bin/theme), for colors/ghostty.lua. Hosts without
-- Ghostty's theme files (Linux servers) have none.
local M = {}

-- Inside herdr the pane theme counts, elsewhere the terminal theme
local cmd = { vim.fn.expand("~/.local/bin/theme"), "--file", vim.env.HERDR_ENV == "1" and "herdr" or "terminal" }

-- { [0..15] = "#rrggbb", background = ..., ["selection-background"] = ..., ... }, or nil if the theme is incomplete
local function read(path)
  local ok, lines = pcall(vim.fn.readfile, path)
  if not ok then
    return nil
  end
  local colors = {}
  for _, line in ipairs(lines) do
    local slot, hex = line:match("^palette%s*=%s*(%d+)%s*=%s*#?(%x%x%x%x%x%x)%s*$")
    if slot then
      colors[tonumber(slot)] = "#" .. hex
    else
      local key, value = line:match("^([%l-]+)%s*=%s*#?(%x%x%x%x%x%x)%s*$")
      if key then
        colors[key] = "#" .. value
      end
    end
  end
  for slot = 0, 15 do
    if not colors[slot] then
      return nil
    end
  end
  return colors.background and colors.foreground and colors or nil
end

local function parse(result)
  return result.code == 0 and read(vim.trim(result.stdout)) or nil
end

local cache

-- Colors of the current theme or nil; read once, then kept up to date by M.refresh
function M.colors()
  if cache == nil then
    local ok, job = pcall(vim.system, cmd, { text = true })
    cache = ok and parse(job:wait(2000)) or false
  end
  return cache or nil
end

-- Reapplies the colorscheme if the Ghostty theme has changed
function M.refresh()
  if vim.g.colors_name ~= "ghostty" then
    return
  end
  vim.system(cmd, { text = true }, function(result)
    vim.schedule(function()
      local new = parse(result)
      if new and vim.g.colors_name == "ghostty" and not vim.deep_equal(new, cache) then
        cache = new
        vim.cmd.colorscheme("ghostty")
      end
    end)
  end)
end

return M
