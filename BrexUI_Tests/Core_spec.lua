local _, T = ...

local function FakeModule(core, calls, enabled)
	local M = core.Modules.Create("testfake", { title = "Test fake" })
	function M:OnInitialize()
		table.insert(calls, "init")
	end
	function M:OnEnable()
		table.insert(calls, "enable")
	end
	core.Modules:InitializeModule(M, { modules = { testfake = { enabled = enabled } } })
	core.Modules:EnableModule(M)
	return M
end

T:Add("registry initializes and enables an enabled module", function(t, core)
	local calls = {}
	local M = FakeModule(core, calls, true)
	t.eq("init,enable", table.concat(calls, ","), "lifecycle")
	t.ok(M.enabled, "module is on")
end)

T:Add("registry initializes a disabled module without enabling it", function(t, core)
	local calls = {}
	local M = FakeModule(core, calls, false)
	t.eq("init", table.concat(calls, ","), "lifecycle")
	t.ok(not M.enabled, "module is off")
end)

T:Add("/bui is the only slash command and unknown input prints help", function(t, core)
	t.eq("/bui", SLASH_BRUI1, "SLASH_BRUI1")
	t.eq(nil, rawget(_G, "SLASH_BRUI2"), "SLASH_BRUI2")
	t.eq(core.Slash.Run, SlashCmdList.BRUI, "handler")
	local printHelp = core.Slash.PrintHelp
	local helped = 0
	core.Slash.PrintHelp = function()
		helped = helped + 1
	end
	SlashCmdList.BRUI("nonsense")
	SlashCmdList.BRUI("nonsense action")
	core.Slash.PrintHelp = printHelp
	t.eq(2, helped, "help printed")
end)

T:Add("log adds nothing while off", function(t, core)
	local before = #BrexUILog.lines
	core:SetLogging(false)
	core:Log("test", "should not be written")
	local after = #BrexUILog.lines
	core:SetLogging(true)
	t.eq(before, after, "lines while off")
end)

T:Add("settings has the Brex UI category and a page per module", function(t, core)
	local category = core.Settings:Category()
	t.ok(category, "category registered")
	t.eq(core.TITLE, category:GetName(), "category name")
	t.eq(#core.Modules:List(), #category:GetSubcategories(), "module pages")
end)

local dummy
local function Dummy()
	if not dummy then
		dummy = CreateFrame("Frame", nil, UIParent, "TooltipBackdropTemplate")
		dummy:SetSize(220, 40)
		dummy.Text = dummy:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		dummy.Text:SetPoint("CENTER")
		dummy.Text:SetText("Brex UI test frame")
	end
	return dummy
end

T:Add("Edit Mode places a registered frame and saves its position per layout", function(t, core)
	local frame = Dummy()
	local default = { point = "CENTER", x = 0, y = -150 }
	local lib = core.LibEditMode
	if not lib.frameSelections[frame] then
		core.EditMode:Register(frame, "testDummy", default, "Brex UI test frame")
	end
	t.ok(lib.frameSelections[frame], "registered with LibEditMode")

	local layoutName = lib:GetActiveLayoutName()
	t.ok(layoutName, "active layout known")
	local layout = core.db.layouts[layoutName]
	local saved = layout and layout.testDummy
	local expected = saved or default
	t.anchored(frame, expected.point, expected.x, expected.y)

	lib.frameCallbacks[frame](frame, layoutName, "CENTER", 12, -140)
	local stored = core.db.layouts[layoutName].testDummy
	core.db.layouts[layoutName].testDummy = saved
	t.eq(12, stored.x, "saved x")
	t.eq(-140, stored.y, "saved y")
end)

T:Add("minimap button follows its setting", function(t, core)
	-- Button collectors (HidingBar...) put their own Show/Hide/IsShown on the buttons they take.
	if rawget(BrexUIMinimapButton, "IsShown") then
		t.skip("another addon manages the minimap button")
	end
	local settings = core.db.general.minimap
	local was = settings.show
	settings.show = false
	core.Minimap:Apply()
	local hiddenWhenOff = not BrexUIMinimapButton:IsShown()
	settings.show = true
	core.Minimap:Apply()
	local shownWhenOn = BrexUIMinimapButton:IsShown()
	settings.show = was
	core.Minimap:Apply()
	t.ok(hiddenWhenOff, "hidden when off")
	t.ok(shownWhenOn, "shown when on")
end)
