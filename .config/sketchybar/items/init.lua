-- Items of both layouts: each file sets its layout-dependent properties with
-- helpers/layout.lua, so the layout can switch without a reload.
require("items.apple")
require("items.front_app")  -- with items.menus: the top bar's menu row, added while shown
require("items.spaces")
require("items.calendar")
-- require("items.control")
require("items.widgets")
