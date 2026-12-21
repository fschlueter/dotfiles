-- Popup rows that exist only while their popup is open. sketchybar keeps a window for every
-- item, hidden popup rows included, and recreates all of them on every wake and display change
-- (README, Known limits), so the rows are added on open and removed on close.
--   local p = popup(anchor)   anchor: the bar item that owns the popup
--   p.open(build)     runs build() (it adds the rows with p.row), then shows the popup
--   p.row(id, props)  adds the row "<anchor>.popup.<id>"; rows stack in the order added
--   p.rebuild(build)  replaces the rows of the open popup
--   p.close()         hides the popup and removes its rows
--   p.toggle(build)   opens or closes
--   p.is_open
--   p.live(fn)        for callbacks of sbar.exec / sbar.delay: fn runs only while the opening
--                     that started it is still open (its rows exist)
-- From the shell (screenshots, tests): `sketchybar --trigger popup_toggle ITEM=<anchor>` calls
-- p.on_toggle, which the item file sets.
sbar.add("event", "popup_toggle")

return function(anchor)
  local p = { is_open = false }
  local gen = 0 -- bumped on every open and close
  local prefix = anchor.name .. ".popup."
  local pattern = "/" .. (prefix:gsub("%.", "\\.")) .. ".*/"

  function p.row(id, props)
    props.position = "popup." .. anchor.name
    return sbar.add("item", prefix .. id, props)
  end

  function p.open(build)
    if p.is_open then return end
    p.is_open, gen = true, gen + 1
    build()
    anchor:set({ popup = { drawing = true } })
  end

  function p.rebuild(build)
    if not p.is_open then return end
    sbar.remove(pattern)
    build()
  end

  function p.close()
    if not p.is_open then return end
    p.is_open, gen = false, gen + 1
    anchor:set({ popup = { drawing = false } })
    sbar.remove(pattern)
  end

  function p.toggle(build)
    if p.is_open then p.close() else p.open(build) end
  end

  function p.live(fn)
    local mine = gen
    return function(...)
      if p.is_open and mine == gen then return fn(...) end
    end
  end

  anchor:subscribe("popup_toggle", function(env)
    if env.ITEM == anchor.name and p.on_toggle then p.on_toggle() end
  end)

  return p
end
