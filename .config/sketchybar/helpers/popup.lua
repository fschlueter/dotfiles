-- Popup rows that exist only while their popup is open. sketchybar keeps a window for every
-- item, hidden popup rows included, and recreates all of them on every wake and display change
-- (README, Known limits), so the rows are added on open and removed on close.
--   local p = popup(anchor)   anchor: the bar item that owns the popup
--   function p.build() ... end   adds the rows with p.row; the item file defines it
--   p.row(id, props)  adds the row "<anchor>.popup.<id>"; rows stack in the order added
--   p.open()          runs p.build(), focuses the bar's display (bar_display.lua), then shows the popup
--   p.rebuild()       replaces the rows of the open popup
--   p.close()         hides the popup and removes its rows
--   p.toggle()        opens or closes
--   p.is_open
--   p.live(fn)        for callbacks of sbar.exec / sbar.delay: fn runs only while the opening
--                     that started it is still open (its rows exist)
--   p.button(id, props, on_click), p.hover(row), p.separator(width)   common rows
-- The popup closes when the mouse leaves item and popup, or another display becomes the active one (sketchybar
-- would leave its window there, empty). From the shell (screenshots, tests):
-- `sketchybar --trigger popup_toggle ITEM=<anchor>` calls p.on_toggle (default: p.toggle).
local colors = require("colors")
local bar_display = require("helpers.bar_display")

sbar.add("event", "popup_toggle")

return function(anchor)
  local p = { is_open = false }
  local opening = 0 -- counts the openings
  local shown = false
  local prefix = anchor.name .. ".popup."
  local pattern = "/" .. (prefix:gsub("%.", "\\.")) .. ".*/"

  function p.row(id, props)
    props.position = "popup." .. anchor.name
    return sbar.add("item", prefix .. id, props)
  end

  local function show()
    if shown then return end
    shown = true
    anchor:set({ popup = { drawing = true } })
  end

  function p.open()
    if p.is_open then return end
    p.is_open, opening = true, opening + 1
    p.build()
    sbar.exec(bar_display.focus_cmd(), p.live(show))
  end

  function p.rebuild()
    if not p.is_open then return end
    sbar.remove(pattern)
    p.build()
  end

  function p.close()
    if not p.is_open then return end
    p.is_open, shown = false, false
    anchor:set({ popup = { drawing = false } })
    sbar.exec(bar_display.release_cmd)
    sbar.remove(pattern)
  end

  function p.toggle()
    if p.is_open then p.close() else p.open() end
  end

  function p.live(fn)
    local mine = opening
    return function(...)
      if p.is_open and mine == opening then return fn(...) end
    end
  end

  -- Highlights the row under the mouse
  function p.hover(row)
    row:subscribe("mouse.entered", function()
      row:set({ background = { color = colors.bg2 } })
    end)
    row:subscribe("mouse.exited", function()
      row:set({ background = { color = colors.transparent } })
    end)
  end

  -- A clickable row, highlighted under the mouse (on_click nil: neither)
  function p.button(id, props, on_click)
    props.background.color = colors.transparent
    local row = p.row(id, props)
    if on_click then
      row:subscribe("mouse.clicked", on_click)
      p.hover(row)
    end
    return row
  end

  -- A thin line across the popup
  function p.separator(width)
    return p.row("separator", {
      width = width,
      icon = { drawing = false },
      label = { drawing = false },
      background = {
        drawing = true,
        height = 1,
        color = colors.dim,
      },
    })
  end

  anchor:subscribe("popup_toggle", function(env)
    if env.ITEM == anchor.name then (p.on_toggle or p.toggle)() end
  end)
  anchor:subscribe("mouse.exited.global", function() p.close() end)
  bar_display.on_active(function(on_bar)
    if not p.is_open then return end
    if on_bar then show() elseif shown then p.close() end -- not shown yet: the bar's display is about to follow
  end)

  return p
end
