-- Two colorschemes: "ghostty" follows the terminal theme (colors/ghostty.lua), "everforest" is fixed.
-- For one session: `:colorscheme everforest`; for good: set `preferred`.
local preferred = "ghostty"

return {
  {
    "neanias/everforest-nvim",
    version = false,
    lazy = false,
    priority = 1000, -- make sure to load this before all the other start plugins
    config = function()
      local function setup()
        require("everforest").setup({
          background = "hard", -- darkest of soft/medium/hard
        })
      end
      setup()
      -- ghostty puts its own palette into Everforest's setup: undo that when switching back
      vim.api.nvim_create_autocmd("ColorSchemePre", { pattern = "everforest", callback = setup })
    end,
  },
  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = function()
        local ghostty = require("config.ghostty")
        if preferred == "ghostty" and not ghostty.colors() then
          vim.cmd.colorscheme("everforest") -- no Ghostty theme on this host
        else
          vim.cmd.colorscheme(preferred)
        end
        vim.api.nvim_create_autocmd("FocusGained", { callback = ghostty.refresh })
      end,
    },
  },
}
