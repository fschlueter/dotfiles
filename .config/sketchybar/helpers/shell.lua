-- For commands run with sbar.exec, whose PATH lacks Homebrew
local M = {
  aerospace = "/opt/homebrew/bin/aerospace",
  menus = "$CONFIG_DIR/helpers/menus/bin/menus",
}

-- s as one shell argument
function M.quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end

return M
