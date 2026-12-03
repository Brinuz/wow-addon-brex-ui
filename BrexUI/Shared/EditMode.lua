local _, ns = ...

-- Modules go through this file, never LibEditMode, so the library can be swapped here alone.
local LibEditMode = ns.LibEditMode

ns.EditMode = {}

local registered = {} -- frameKey -> { frame, default }

local function Place(frameKey, layoutName)
	local entry = registered[frameKey]
	local layout = layoutName and ns.db.layouts[layoutName]
	local position = layout and layout[frameKey] or entry.default
	entry.frame:ClearAllPoints()
	entry.frame:SetPoint(position.point, position.x, position.y)
end

-- defaultPoint is { point = "CENTER", x = 0, y = 0 }; settings are LibEditMode setting objects for the frame's dialog.
function ns.EditMode:Register(frame, frameKey, defaultPoint, name, settings)
	registered[frameKey] = { frame = frame, default = defaultPoint }
	frame:SetClampedToScreen(true)
	LibEditMode:AddFrame(frame, function(_, layoutName, point, x, y)
		ns.db.layouts[layoutName] = ns.db.layouts[layoutName] or {}
		ns.db.layouts[layoutName][frameKey] = { point = point, x = x, y = y }
	end, defaultPoint, name)
	if settings then
		LibEditMode:AddFrameSettings(frame, settings)
	end
	Place(frameKey, LibEditMode:GetActiveLayoutName())
end

LibEditMode:RegisterCallback("layout", function(layoutName)
	for frameKey in pairs(registered) do
		Place(frameKey, layoutName)
	end
end)

-- A new layout copies the source's positions, like Blizzard's frames. Without a source,
-- Blizzard copied the active layout, still the old one here. LibEditMode spots new layouts
-- by index, so it can name an existing one: never overwrite saved positions.
LibEditMode:RegisterCallback("create", function(layoutName, _, sourceName)
	local source = ns.db.layouts[sourceName or LibEditMode:GetActiveLayoutName()]
	if source and not ns.db.layouts[layoutName] then
		ns.db.layouts[layoutName] = CopyTable(source)
	end
end)

LibEditMode:RegisterCallback("rename", function(oldName, newName)
	ns.db.layouts[newName] = ns.db.layouts[oldName]
	ns.db.layouts[oldName] = nil
end)

LibEditMode:RegisterCallback("delete", function(layoutName)
	ns.db.layouts[layoutName] = nil
end)
