local _, T = ...

local function Buffs(t, core)
	local M = core.Modules:Get("buffs")
	t.ok(M, "buffs module registered")
	if not M.enabled then
		t.skip("Buff Reminder is turned off")
	end
	return M
end

local function SettingsPage(core, title)
	for _, subcategory in ipairs(core.Settings:Category():GetSubcategories()) do
		if subcategory:GetName() == title then
			return subcategory
		end
	end
end

T:Add("buffs is registered with its actions and 11 class pages, yours first", function(t, core)
	local M = core.Modules:Get("buffs")
	t.ok(M, "buffs module registered")
	t.eq("Buff Reminder", M.title, "title")
	t.eq("preview,reset", table.concat(M.actionNames, ","), "actions")
	t.ok(M.actions.preview.menu, "preview in the minimap menu")
	local page = SettingsPage(core, M.title)
	t.ok(page, "settings page")
	local classPages = page:GetSubcategories()
	t.eq(11, #classPages, "class pages")
	local class = select(2, UnitClass("player"))
	t.ok(classPages[1]:GetName():find(LOCALIZED_CLASS_NAMES_MALE[class], 1, true), "your class first")
end)

T:Add("buff row is registered with Edit Mode and clamped to the screen", function(t, core)
	local M = Buffs(t, core)
	t.ok(core.LibEditMode.frameSelections[M.row], "registered with LibEditMode")
	t.ok(M.row:IsClampedToScreen(), "clamped")
end)

T:AddAsync("buffs preview shows every buff of yours in the row, and turns off again", function(t, core)
	local M = Buffs(t, core)
	local wasOn = M.preview
	if wasOn then
		core.Preview:Toggle(M)
	end
	core.Preview:Toggle(M)
	C_Timer.After(0.1, t.check(function()
		local shownCount = 0
		for _, button in ipairs(M.row.buttons) do
			if button:IsShown() then
				shownCount = shownCount + 1
			end
		end
		core.Preview:Toggle(M)
		if wasOn then
			core.Preview:Toggle(M)
		end
		t.ok(M.row:IsShown(), "row shown")
		t.eq(#M:PlayerBuffs(), shownCount, "one button per buff")
		t.done()
	end))
end)

T:Add("buffs reset puts the row back at its default spot", function(t, core)
	local M = Buffs(t, core)
	local layoutKey, saved = core.EditMode:Describe("buffRow")
	M.actions.reset.fn(M)
	local point, _, _, x, y = M.row:GetPoint(1)
	if saved then
		core.db.layouts[layoutKey].buffRow = saved
		M.row:ClearAllPoints()
		M.row:SetPoint(saved.point, saved.x, saved.y)
	end
	t.eq("CENTER", point, "point")
	t.eq(0, math.floor(x + 0.5), "x")
	t.eq(160, math.floor(y + 0.5), "y")
end)

T:Add("buffs snapshot writes the layout, class and party lines", function(t, core)
	local M = Buffs(t, core)
	local lines = {}
	M:Snapshot(function(fmt, ...)
		table.insert(lines, fmt:format(...))
	end)
	local text = table.concat(lines, "\n")
	t.ok(lines[1] and lines[1]:find("^edit mode layout "), "layout line")
	t.ok(lines[2] and lines[2]:find("^class "), "class line")
	t.ok(text:find("party frames: ", 1, true), "party line")
end)

T:AddAsync("buffs preview puts icons on every shown party frame", function(t, core)
	local M = Buffs(t, core)
	if not M:PartyFramesShown() then
		t.skip("no party frames showing")
	end
	if not M.db.party then
		t.skip("party icons are turned off")
	end
	local wasOn = M.preview
	if not wasOn then
		core.Preview:Toggle(M)
	end
	C_Timer.After(0.1, t.check(function()
		local bare = 0
		for _, frame in ipairs(CompactPartyFrame.memberUnitFrames) do
			if frame:IsShown() and UnitExists(frame.unit) then
				local icons = 0
				for _, child in ipairs({ frame:GetChildren() }) do
					if child.castID and child:IsShown() then
						icons = icons + 1
					end
				end
				if icons == 0 then
					bare = bare + 1
				end
			end
		end
		if not wasOn then
			core.Preview:Toggle(M)
		end
		t.eq(0, bare, "frames without icons")
		t.done()
	end))
end)
