-- For commands run with sbar.exec, whose PATH lacks Homebrew
local M = { aerospace = "/opt/homebrew/bin/aerospace" }

-- s as one shell argument
function M.quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end

return M
