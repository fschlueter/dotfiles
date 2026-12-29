-- Items of both layouts: each file sets its layout-dependent properties with
-- helpers/layout.lua, so the layout can switch without a reload.
require("items.panel")  -- first: below the others
require("items.apple")
require("items.front_app")  -- with items.app_menu: popup with the app's menus
require("items.spaces")
require("items.calendar")
require("items.widgets")
require("helpers.segment").refresh()
