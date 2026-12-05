-- Minimap Buttons: the other addons' minimap buttons move into a drawer that
-- the Brex UI minimap button opens, like HidingBar's bar on a minimap button.
-- Collect.lua picks and holds the buttons, Drawer.lua lays them out.
local _, ns = ...

local L = {
	TITLE = "Minimap Buttons",
	LEFT_CLICK = "Left-click: minimap buttons",
	EMPTY = "No addon buttons on the minimap.",
	HELP_TOGGLE = "Open or close the minimap button drawer",
	IN_DRAWER = "In the drawer",
	IN_DRAWER_TOOLTIP = "Untick to leave this button on the minimap. Takes effect after a reload.",
	NONE_SEEN = "No addon buttons seen yet: they show up here after a reload.",
}

local M = ns:NewModule("buttons", {
	title = L.TITLE,
	defaults = {
		buttons = {}, -- [frame name] = true in the drawer, false left on the minimap
	},
	default = "toggle",
	actions = {
		toggle = { help = L.HELP_TOGGLE, fn = function(buttons) buttons:Toggle() end },
	},
})
M.L = L
M.skipped = {}

function M:Toggle()
	self.drawer:SetShown(not self.drawer:IsShown())
end

function M:Scan()
	wipe(self.skipped)
	local width, height = ns.Plain(Minimap:GetWidth()), ns.Plain(Minimap:GetHeight())
	if not (width and height) then
		return
	end
	for _, child in ipairs({ Minimap:GetChildren() }) do
		local name = child:GetName()
		local reason = self.Collect.SkipReason(child, width, height)
		if not reason and self.db.buttons[name] == false then
			reason = "kept on the minimap"
		end
		if reason then
			table.insert(self.skipped, { name = name or "?", reason = reason })
		else
			self.db.buttons[name] = true
			self:Take(child)
		end
	end
	self:Layout()
end

function M:OnEnable()
	self.drawer = CreateFrame("Frame", "BrexUIButtonDrawer", UIParent, "BrexUIButtonDrawerTemplate")
	self.drawer.Empty:SetText(L.EMPTY)
	table.insert(UISpecialFrames, self.drawer:GetName())
	ns.Minimap:SetLeftClick(function() self:Toggle() end, L.LEFT_CLICK)

	-- Addons make their buttons at login or when they load, some after this module.
	local scan = ns.Debounce(0.5, function()
		ns:RunOutOfCombat(function() self:Scan() end)
	end)
	self:On("PLAYER_ENTERING_WORLD", scan)
	self:On("ADDON_LOADED", scan)
	scan()
end

local function Label(name)
	return (name:gsub("^LibDBIcon10_", ""))
end

function M:RegisterSettings(category, layout)
	local names = {}
	for name in pairs(self.db.buttons) do
		table.insert(names, name)
	end
	table.sort(names)
	layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(#names > 0 and L.IN_DRAWER or L.NONE_SEEN))
	for _, name in ipairs(names) do
		local setting = Settings.RegisterAddOnSetting(category, "BREXUI_BUTTONS_" .. name:upper(), name,
			self.db.buttons, Settings.VarType.Boolean, Label(name), true)
		setting:SetValueChangedCallback(function()
			ns.Modules:AskReload()
		end)
		Settings.CreateCheckbox(category, setting, L.IN_DRAWER_TOOLTIP)
	end
end

function M:Snapshot(add)
	add("drawer shown %s, %d buttons taken", tostring(self.drawer:IsShown()), #self.taken)
	for _, button in ipairs(self.taken) do
		add("took %s, shown %s", button:GetName(), tostring(button:IsShown()))
	end
	for _, skip in ipairs(self.skipped) do
		add("left %s: %s", skip.name, skip.reason)
	end
end
