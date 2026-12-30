require("full-border"):setup()

require("git"):setup({
	-- Order of status signs showing in the linemode
	order = 1500,
})

Status:children_add(function(self)
	local h = self._current.hovered
	if h and h.link_to then
		return " -> " .. tostring(h.link_to)
	else
		return ""
	end
end, 3300, Status.LEFT)

Status:children_add(function()
	local h = cx.active.current.hovered
	if not h or ya.target_family() ~= "unix" then
		return ""
	end

	return ui.Line({
		ui.Span(ya.user_name(h.cha.uid) or tostring(h.cha.uid)):fg("magenta"),
		":",
		ui.Span(ya.group_name(h.cha.gid) or tostring(h.cha.gid)):fg("magenta"),
		" ",
	})
end, 500, Status.RIGHT)

-- Icons take the color of their file name: yazi's own icon colors are fixed hex values, which ignore the terminal theme
function Entity:icon()
	local icon = th.icon:match(self._file, { hovered = self._file.is_hovered })
	return icon and icon.text .. " " or ""
end

-- Show size and mtime on the right hand side
function Linemode:size_and_mtime()
	local time = math.floor(self._file.cha.mtime or 0)
	if time == 0 then
		time = ""
	elseif os.date("%Y", time) == os.date("%Y") then
		time = os.date("%b %d %H:%M", time)
	else
		time = os.date("%b %d  %Y", time)
	end

	local size = self._file:size()
	return string.format("%s %s", size and ya.readable_size(size) or "-", time)
end

-- Visible footer to indicate a FILTER
local old_redraw = Status.redraw
function Status:redraw()
  local elements = old_redraw(self)
  local f = cx.active.current.files.filter
  if f then
    elements[#elements + 1] = ui.Line(
      ui.Span(" FILTER: " .. tostring(f) .. " "):fg("black"):bg("red")
    ):area(self._area):align(ui.Align.CENTER)
  end
  return elements
end
