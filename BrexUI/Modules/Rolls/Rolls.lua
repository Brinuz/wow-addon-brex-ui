-- Let It Roll: one window for group rolls. Need/Greed/Pass on every item up
-- for a roll, each player's pick live, and a history of who won. Chat.lua and
-- Data.lua gather the rolls, Window.lua shows them, Preview.lua fakes a group.
local _, ns = ...

-- Words Blizzard already translates come from its globals; the rest is ours.
local L = {
	TITLE = "Let It Roll",
	ROLLING = "Rolling",
	HISTORY = HISTORY,
	CLEAR = CLEAR_ALL,
	NO_ROLLS = "Nothing is being rolled on.\nItems show up here when a group roll starts.",
	NO_HISTORY = "No rolls yet.",
	CLEAR_CONFIRM = "Clear the whole roll history?",
	PREVIEW = "Preview",
	CANT_USE = "Can't use this item",
	CANT_USE_TYPE = "%s can't use %s",
	PREVIEW_STARTED = "Preview started: sample rolls with a made-up group. Nothing is sent or saved. Type /bui rolls preview again to stop.",
	PREVIEW_STOPPED = "Preview stopped.",
	REPLACE_POPUPS = "Replace the default roll popups",
	REPLACE_POPUPS_TOOLTIP = "Roll in the Let It Roll window instead of Blizzard's Need/Greed popups.",
	AUTO_OPEN = "Open when a roll starts",
	AUTO_OPEN_TOOLTIP = "Show the window on the Rolling tab whenever an item is put up for a roll.",
	HELP_WINDOW = "Open or close the roll window",
	HELP_HISTORY = "Open the roll history",
	HELP_PREVIEW = "Start or stop sample rolls with a made-up group",
}

local M = ns:NewModule("rolls", {
	title = L.TITLE,
	defaults = {
		replacePopups = true,
		autoOpen = true,
		window = {},   -- point, relativePoint, x, y, width, height once moved or resized
		history = {},  -- newest first, drops shaped like EncounterLootDropInfo, plus time, key, encounterName
		archived = {}, -- [key] = true, so a drop is never stored twice
	},
	default = "window",
	actions = {
		window = { help = L.HELP_WINDOW, menu = true, fn = function(rolls) rolls:ToggleWindow() end },
		history = { help = L.HELP_HISTORY, menu = true, fn = function(rolls) rolls:ShowWindow(2) end },
		preview = { help = L.HELP_PREVIEW, menu = true, fn = function(rolls) rolls.Preview:Toggle() end },
	},
})
M.L = L

-- Blizzard routes START_LOOT_ROLL through GameEvent to GroupLootContainer_AddRoll
-- (Blizzard_Game/Mainline/EventRouting.lua). Unregistering that one route stops
-- the popups without replacing any Blizzard function.
local function StartLootRollRoute(...)
	GameEvent.HandleStartLootRoll(...)
end

function M:ApplyReplacePopups()
	if not (GameEvent and GameEvent.UnregisterInternalEvent) then
		return
	end
	if self.db.replacePopups then
		GameEvent.UnregisterInternalEvent("START_LOOT_ROLL")
		if GroupLootContainer and GroupLootContainer_RemoveAllRolls then
			GroupLootContainer_RemoveAllRolls(GroupLootContainer)
		end
		self:Log("default roll popups replaced")
	else
		GameEvent.RegisterInternalEvent("START_LOOT_ROLL", StartLootRollRoute)
		self:Log("default roll popups restored")
	end
	self.popupsReplaced = self.db.replacePopups
end

-- While the module is off, Blizzard's popups are left alone.
function M:OnEnable()
	self:CreateWindow()
	self:ApplyReplacePopups()
	self.Data:Enable()
	self.Chat:Enable()
end

function M:RegisterSettings(category)
	local replace = Settings.RegisterAddOnSetting(category, "BREXUI_ROLLS_REPLACE_POPUPS", "replacePopups",
		self.db, Settings.VarType.Boolean, L.REPLACE_POPUPS, true)
	replace:SetValueChangedCallback(function()
		if self.enabled then
			self:ApplyReplacePopups()
		end
	end)
	Settings.CreateCheckbox(category, replace, L.REPLACE_POPUPS_TOOLTIP)

	local autoOpen = Settings.RegisterAddOnSetting(category, "BREXUI_ROLLS_AUTO_OPEN", "autoOpen",
		self.db, Settings.VarType.Boolean, L.AUTO_OPEN, true)
	Settings.CreateCheckbox(category, autoOpen, L.AUTO_OPEN_TOOLTIP)
end

function M:Snapshot(add)
	local frame = self.frame
	add("window shown %s, tab %s, preview %s", tostring(frame and frame:IsShown() or false),
		tostring(frame and frame.selectedTabID), tostring(self.Preview:IsActive()))
	add("default popups replaced: %s, loot threshold: %s", tostring(self.popupsReplaced), tostring(GetLootThreshold()))
	self.Data:Snapshot(add)
end
