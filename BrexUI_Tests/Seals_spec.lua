local _, T = ...

local function Seals(t, core)
	local M = core.Modules:Get("seals")
	t.ok(M, "seals module registered")
	if not M.enabled then
		t.skip("Seal Timer is turned off")
	end
	return M
end

T:Add("seals is registered with its title, actions and settings page", function(t, core)
	local M = core.Modules:Get("seals")
	t.ok(M, "seals module registered")
	t.eq("Seal Timer", M.title, "title")
	t.eq("preview,reset", table.concat(M.actionNames, ","), "actions")
	t.ok(M.actions.preview.menu, "preview in the minimap menu")
	local found = false
	for _, subcategory in ipairs(core.Settings:Category():GetSubcategories()) do
		if subcategory:GetName() == M.title then
			found = true
		end
	end
	t.ok(found, "settings page")
end)

T:Add("seal bar is registered with Edit Mode and clamped to the screen", function(t, core)
	Seals(t, core)
	t.ok(core.LibEditMode.frameSelections[BrexUISealBar], "registered with LibEditMode")
	t.ok(BrexUISealBar:IsClampedToScreen(), "clamped")
end)

T:AddAsync("seal preview shows the bar with a preview seal, and turns off again", function(t, core)
	local M = Seals(t, core)
	local wasOn = M.preview
	if wasOn then
		core.Preview:Toggle(M)
	end
	core.Preview:Toggle(M)
	C_Timer.After(0.1, t.check(function()
		local seal = M.seal
		core.Preview:Toggle(M)
		if wasOn then
			core.Preview:Toggle(M)
		end
		t.ok(BrexUISealBar:IsShown(), "bar shown")
		t.ok(seal and seal.source == "PREVIEW", "preview seal")
		t.ok(seal and seal.name ~= "", "seal name")
		t.ok(M.preview == wasOn, "preview restored")
		t.done()
	end))
end)

T:Add("seals reset puts the bar back at its default spot", function(t, core)
	local M = Seals(t, core)
	local layoutKey, saved = core.EditMode:Describe("sealBar")
	M.actions.reset.fn(M)
	local point, _, _, x, y = BrexUISealBar:GetPoint(1)
	if saved then
		core.db.layouts[layoutKey].sealBar = saved
		BrexUISealBar:ClearAllPoints()
		BrexUISealBar:SetPoint(saved.point, saved.x, saved.y)
	end
	t.eq("BOTTOM", point, "point")
	t.eq(0, math.floor(x + 0.5), "x")
	t.eq(260, math.floor(y + 0.5), "y")
end)

T:Add("seals snapshot writes the layout and class lines", function(t, core)
	local M = Seals(t, core)
	local lines = {}
	M:Snapshot(function(fmt, ...)
		table.insert(lines, fmt:format(...))
	end)
	t.ok(lines[1] and lines[1]:find("^edit mode layout "), "layout line")
	t.ok(lines[2] and lines[2]:find("^class "), "class line")
end)

T:Add("a paladin's active seal shows on the bar", function(t, core)
	local M = Seals(t, core)
	if not M.isPaladin then
		t.skip("not a paladin")
	end
	if M.preview then
		t.skip("preview is on")
	end
	M:Resolve()
	if not M.seal then
		t.skip("no seal on")
	end
	M.bar:Refresh()
	t.ok(BrexUISealBar:IsShown(), "bar shown")
	t.eq(M.seal.name, M.bar.StatusBar.TypeLabel:GetText(), "seal name on the bar")
end)
