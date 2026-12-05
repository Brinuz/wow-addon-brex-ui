local _, T = ...

local function Buttons(t, core)
	local M = core.Modules:Get("buttons")
	t.ok(M, "buttons module registered")
	if not M.enabled then
		t.skip("Minimap Buttons is turned off")
	end
	return M
end

T:Add("buttons is registered with its toggle action and settings page", function(t, core)
	local M = core.Modules:Get("buttons")
	t.ok(M, "buttons module registered")
	t.eq("Minimap Buttons", M.title, "title")
	t.eq("toggle", table.concat(M.actionNames, ","), "actions")
	t.eq("toggle", M.default, "default action")
	local found = false
	for _, subcategory in ipairs(core.Settings:Category():GetSubcategories()) do
		if subcategory:GetName() == M.title then
			found = true
		end
	end
	t.ok(found, "settings page")
end)

T:Add("buttons drawer opens from /bui and the minimap button, and closes with Escape", function(t, core)
	Buttons(t, core)
	local drawer = BrexUIButtonDrawer
	local wasShown = drawer:IsShown()
	drawer:Hide()
	SlashCmdList.BRUI("buttons")
	local openedBySlash = drawer:IsShown()
	drawer:Hide()
	local clicked = false
	if BrexUIMinimapButton:IsVisible() then
		BrexUIMinimapButton:Click("LeftButton")
		clicked = drawer:IsShown()
	end
	drawer:SetShown(wasShown)
	t.ok(openedBySlash, "/bui buttons opens it")
	t.ok(clicked or not BrexUIMinimapButton:IsVisible(), "left-click opens it")
	t.ok(tContains(UISpecialFrames, "BrexUIButtonDrawer"), "Escape closes it")
end)

T:Add("buttons drawer holds every button it took in a slot", function(t, core)
	local M = Buttons(t, core)
	if #M.taken == 0 then
		t.skip("no addon buttons on the minimap")
	end
	for _, button in ipairs(M.taken) do
		t.eq(BrexUIButtonDrawer, button:GetParent(), button:GetName() .. " parent")
		if button:IsShown() then
			local _, relativeTo = button:GetPoint(1)
			t.eq(BrexUIButtonDrawer, relativeTo, button:GetName() .. " anchor")
			t.eq(1, button:GetNumPoints(), button:GetName() .. " points")
		end
	end
end)
