-- The palette of the current Ghostty theme (lua/config/ghostty.lua) in everforest-nvim's highlight groups, which cover
-- the plugins as well. What each slot is used for: .config/ghostty/themes/Matrix Contrast.
local c = require("config.ghostty").colors()
if not c then
  error("no Ghostty theme found (see `theme`)")
end

local everforest = require("everforest")

-- Color `amount` of the way from a to b
local function mix(a, b, amount)
  return require("everforest.colour_utility").blend(b, amount, a)
end

local bg = c.background
local r, g, b = bg:match("#(%x%x)(%x%x)(%x%x)")
local light = 0.299 * tonumber(r, 16) + 0.587 * tonumber(g, 16) + 0.114 * tonumber(b, 16) > 127
vim.g.colors_name = nil -- else changing 'background' reloads the old colorscheme
vim.o.background = light and "light" or "dark"

everforest.setup({
  colours_override = function(p)
    p.fg = c.foreground
    p.red, p.orange, p.yellow, p.green = c[1], c[11], c[3], c[2]
    -- Slot 12, not 4: slot 4 is too dark for code in Cyberpunk Scarlet
    p.aqua, p.blue, p.purple = c[6], c[12], c[5]
    p.grey0, p.grey1, p.grey2 = mix(c[8], bg, 0.25), c[8], mix(c[8], c[7], 0.5)

    p.bg_dim, p.bg0 = mix(bg, "#000000", 0.2), bg
    for i, amount in ipairs({ 0.05, 0.09, 0.15, 0.2, 0.28 }) do
      p["bg" .. i] = mix(bg, c[7], amount)
    end
    p.bg_visual = c["selection-background"] or c[0]
    for _, name in ipairs({ "red", "green", "blue", "yellow", "purple" }) do
      p["bg_" .. name] = mix(bg, p[name], 0.2)
    end

    -- Accent as in herdr and yazi: slot 5, visual mode yellow
    p.statusline1, p.statusline2, p.statusline3 = c[5], c[2], c[3]
  end,
  on_highlights = function(hl)
    hl.Directory = { fg = c[4] } -- as in ls and yazi
  end,
})
everforest.load()
vim.g.colors_name = "ghostty"

-- Programs in Neovim's terminal (yazi, ...) get the real slots; Everforest swaps black and white
for slot = 0, 15 do
  vim.g["terminal_color_" .. slot] = c[slot]
end
