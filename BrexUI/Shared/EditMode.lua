local _, ns = ...

-- Modules go through this file, never LibEditMode, so the library can be swapped here alone.
local LibEditMode = ns.LibEditMode

ns.EditMode = {}

local registered = {} -- frameKey -> { frame, default }

local function CharacterKey(layoutName)
	return ("%s@%s-%s"):format(layoutName, UnitName("player"), GetNormalizedRealmName())
end

-- Positions are saved account-wide, so a Character layout's are keyed by character too:
-- two characters can each have a Character layout with the same name.
local function LayoutKey(layoutName)
	for _, layout in ipairs(C_EditMode.GetLayouts().layouts) do
		if layout.layoutName == layoutName then
			return layout.layoutType == Enum.EditModeLayoutType.Character and CharacterKey(layoutName) or layoutName
		end
	end
	return layoutName
end

local function Saved(frameKey, layoutName)
	local layout = layoutName and ns.db.layouts[LayoutKey(layoutName)]
	return layout and layout[frameKey]
end

-- A protected frame (the buff row, through its secure buttons) can't move in combat.
local function Place(frameKey, layoutName)
	local entry = registered[frameKey]
	local position = Saved(frameKey, layoutName) or entry.default
	local function Move()
		entry.frame:ClearAllPoints()
		entry.frame:SetPoint(position.point, position.x, position.y)
	end
	if entry.frame:IsProtected() then
		ns:RunOutOfCombat(Move)
	else
		Move()
	end
end

-- defaultPoint is { point = "CENTER", x = 0, y = 0 }; settings are LibEditMode setting objects for the frame's dialog.
function ns.EditMode:Register(frame, frameKey, defaultPoint, name, settings)
	registered[frameKey] = { frame = frame, default = defaultPoint }
	frame:SetClampedToScreen(true)
	LibEditMode:AddFrame(frame, function(_, layoutName, point, x, y)
		local key = LayoutKey(layoutName)
		ns.db.layouts[key] = ns.db.layouts[key] or {}
		ns.db.layouts[key][frameKey] = { point = point, x = x, y = y }
	end, defaultPoint, name)
	if settings then
		LibEditMode:AddFrameSettings(frame, settings)
	end
	Place(frameKey, LibEditMode:GetActiveLayoutName())
end

-- Back to the default spot in the active layout.
function ns.EditMode:Reset(frameKey)
	local layoutName = LibEditMode:GetActiveLayoutName()
	local layout = layoutName and ns.db.layouts[LayoutKey(layoutName)]
	if layout then
		layout[frameKey] = nil
	end
	Place(frameKey, layoutName)
end

-- For snapshots: the active layout's key, and the frame's saved position there or nil.
function ns.EditMode:Describe(frameKey)
	local layoutName = LibEditMode:GetActiveLayoutName()
	return layoutName and LayoutKey(layoutName), Saved(frameKey, layoutName)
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
	local source = ns.db.layouts[LayoutKey(sourceName or LibEditMode:GetActiveLayoutName())]
	local key = LayoutKey(layoutName)
	if source and not ns.db.layouts[key] then
		ns.db.layouts[key] = CopyTable(source)
	end
end)

-- A rename keeps the layout's type, so the old name is keyed the way the new one is.
LibEditMode:RegisterCallback("rename", function(oldName, newName)
	local newKey = LayoutKey(newName)
	local oldKey = newKey == newName and oldName or CharacterKey(oldName)
	ns.db.layouts[newKey] = ns.db.layouts[oldKey]
	ns.db.layouts[oldKey] = nil
end)

-- The deleted layout is gone from Blizzard's list; a Character key wins if this character has one.
LibEditMode:RegisterCallback("delete", function(layoutName)
	local characterKey = CharacterKey(layoutName)
	if ns.db.layouts[characterKey] then
		ns.db.layouts[characterKey] = nil
	else
		ns.db.layouts[layoutName] = nil
	end
end)
