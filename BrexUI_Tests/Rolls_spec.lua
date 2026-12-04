local _, T = ...

local function Rolls(t, core)
	local M = core.Modules:Get("rolls")
	t.ok(M, "rolls module registered")
	if not M.enabled then
		t.skip("Let It Roll is turned off")
	end
	return M
end

T:Add("rolls is registered with its window, history and preview actions", function(t, core)
	local M = core.Modules:Get("rolls")
	t.ok(M, "rolls module registered")
	t.eq("Let It Roll", M.title, "title")
	t.eq("history,preview,window", table.concat(M.actionNames, ","), "actions")
	t.eq("window", M.default, "default action")
	for _, name in ipairs(M.actionNames) do
		t.ok(M.actions[name].menu, name .. " in the minimap menu")
	end
	local found = false
	for _, subcategory in ipairs(core.Settings:Category():GetSubcategories()) do
		if subcategory:GetName() == M.title then
			found = true
		end
	end
	t.ok(found, "settings page")
end)

T:Add("rolls window toggles, opens on History, and closes with Escape", function(t, core)
	local M = Rolls(t, core)
	local frame = BrexUIRollsFrame
	local wasShown, wasTab = frame:IsShown(), frame.selectedTabID
	SlashCmdList.BRUI("rolls")
	local toggled = frame:IsShown() ~= wasShown
	M.actions.history.fn(M)
	local onHistory = frame:IsShown() and frame.selectedTabID == 2
	frame:SetTab(wasTab)
	frame:SetShown(wasShown)
	t.ok(toggled, "/bui rolls toggles the window")
	t.ok(onHistory, "history opens tab 2")
	t.ok(tContains(UISpecialFrames, "BrexUIRollsFrame"), "Escape closes it")
end)

T:AddAsync("rolls preview shows sample rolls and leaves the history alone", function(t, core)
	local M = Rolls(t, core)
	if M.Preview:IsActive() then
		t.skip("the preview is already on")
	end
	local frame = BrexUIRollsFrame
	local wasShown = frame:IsShown()
	local saved = #M.db.history
	M.Preview:Start()
	C_Timer.After(1, t.check(function()
		local entries = #M.Data:GetActive()
		local title = frame.TitleContainer.TitleText:GetText()
		frame:Hide()
		local stopped = not M.Preview:IsActive()
		frame:SetShown(wasShown)
		t.ok(entries > 0, "sample rolls listed")
		t.ok(title:find(M.L.PREVIEW, 1, true), "preview title")
		t.ok(stopped, "hiding the window stops it")
		t.eq(saved, #M.db.history, "saved history count")
		t.done()
	end))
end)

T:Add("rolls replaces the default popups when set to", function(t, core)
	local M = Rolls(t, core)
	t.eq(M.db.replacePopups, M.popupsReplaced, "popups follow the setting")
end)

T:Add("rolls snapshot writes the window and history lines", function(t, core)
	local M = Rolls(t, core)
	local lines = {}
	M:Snapshot(function(fmt, ...)
		table.insert(lines, fmt:format(...))
	end)
	local text = table.concat(lines, "\n")
	t.ok(lines[1] and lines[1]:find("^window shown "), "window line")
	t.ok(text:find(("saved history: %d of %d"):format(#M.db.history, M.Data.HISTORY_MAX), 1, true), "history count")
end)
