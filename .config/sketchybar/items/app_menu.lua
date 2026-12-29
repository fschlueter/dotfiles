-- Popup with the front app's menus, on the front app item (items/front_app.lua). A click on a menu unfolds
-- its entries, a click on an entry runs it. The helper `menus` reads them through Accessibility: the titles
-- when the popup opens, the entries only of the unfolded menu. An entry with a submenu, and "Show all…" of a
-- long menu, open the app's native menu.
local colors = require("colors")
local icons = require("icons")
local popup = require("helpers.popup")
local bar_display = require("helpers.bar_display")

local max_entries = 30 -- rows that fit on the built-in display together with the titles
local title_width, shortcut_width = 270, 70
local menus_bin = "$CONFIG_DIR/helpers/menus/bin/menus"

-- Cuts s to n characters: sketchybar's own max_chars clips the text of rows that are rebuilt
local function shorten(s, n)
  local cut = utf8.len(s) and utf8.len(s) > n and utf8.offset(s, n)
  return cut and s:sub(1, cut - 1) .. "…" or s
end

local function quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end

return function(front_app)
  front_app:set({ popup = { align = "left", height = 22 } })
  local p = popup(front_app)
  -- pid, window: the app and its window when the popup opened (opening it can move the focus)
  -- menus: { id, title }; open: id of the unfolded one, with its entries
  -- stays: opening the popup leaves the app focused; else it lists most entries as disabled, so none is dimmed
  local pid, window, menus, open, entries, stays

  -- Runs the helper's -p on the app, with its window focused again
  local function press(args)
    p.close()
    local focus = window and "/opt/homebrew/bin/aerospace focus --window-id " .. window .. "; " or ""
    sbar.exec(focus .. menus_bin .. " -p " .. pid .. " " .. args)
  end

  local function row(id, text, color, shortcut, on_click)
    local item = p.row(id, {
      icon = { string = shorten(text, 34), color = color, width = title_width, align = "left", padding_left = 10,
               font = { style = "Regular", size = 12.0 } },
      label = { string = shortcut, color = colors.dim, width = shortcut_width, align = "right", padding_right = 10 },
      background = { color = colors.transparent, height = 22 },
    })
    item:subscribe("mouse.clicked", on_click)
    p.hover(item)
  end

  local function unfold(id)
    open, entries = id, {}
    sbar.exec(menus_bin .. " -e " .. pid .. " " .. id .. " " .. max_entries, p.live(function(out)
      if open ~= id then return end
      for line in tostring(out):gmatch("[^\n]+") do
        local index, flags, shortcut, title = line:match("^(%d+)\t(%a*)\t([^\t]*)\t(.*)$")
        if index then
          entries[#entries + 1] = { index = index, title = title, shortcut = shortcut,
                                    enabled = flags:find("e"), sub = flags:find("s"), marked = flags:find("m") }
        elseif line == "more" then
          entries.more = true
        end
      end
      p.rebuild()
    end))
  end

  function p.build()
    for _, menu in ipairs(menus) do
      local id, is_open = menu.id, menu.id == open
      row("menu." .. id, (is_open and icons.chevron.down or icons.chevron.right) .. "  " .. menu.title,
          is_open and colors.accent or colors.fg, "", function()
        if open == id then
          open = nil
          p.rebuild()
        else
          unfold(id)
        end
      end)
      if is_open then
        for _, e in ipairs(entries) do
          row("entry." .. e.index, "   " .. (e.marked and "✓ " or "  ") .. e.title,
              (e.enabled or not stays) and colors.fg or colors.dim, e.sub and icons.chevron.right or e.shortcut, function()
            press(e.sub and id or id .. " " .. e.index .. " " .. quote(e.title))
          end)
        end
        if entries.more then
          row("more", "     Show all…", colors.dim, "", function() press(id) end)
        end
      end
    end
  end

  local asked = 0 -- counts the clicks: only the latest one's result opens the popup
  p.on_toggle = function()
    asked = asked + 1
    if p.is_open then return p.close() end
    local mine = asked
    sbar.exec(bar_display.is_focused_cmd() .. "; /opt/homebrew/bin/aerospace list-windows --focused --format 'window %{window-id}' 2>/dev/null; "
      .. menus_bin .. " -l", function(out)
      if mine ~= asked then return end
      out = tostring(out)
      pid, window, menus, open = out:match("%f[^\n\0](%d+)\n"), out:match("window (%d+)"), {}, nil
      stays = out:match("^%a+") == "yes"
      for id, title in out:gmatch("(%d+)\t([^\n]+)") do menus[#menus + 1] = { id = id, title = title } end
      if pid and #menus > 0 then p.open() end
    end)
  end
  -- For tests from the shell: sketchybar --trigger app_menu_unfold MENU=<id>
  sbar.add("event", "app_menu_unfold")
  front_app:subscribe("app_menu_unfold", function(env)
    if p.is_open then unfold(env.MENU) end
  end)
  return p
end
