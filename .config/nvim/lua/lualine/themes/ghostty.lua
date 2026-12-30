-- Everforest's lualine theme, which takes its colors from the palette that colors/ghostty.lua has set. It must be
-- the one of everforest-nvim: lualine brings a file of the same name with fixed colors.
for _, file in ipairs(vim.api.nvim_get_runtime_file("lua/lualine/themes/everforest.lua", true)) do
  if file:find("everforest-nvim", 1, true) then
    return dofile(file)
  end
end
error("everforest-nvim has no lualine theme") -- lualine then derives one from the highlight groups
