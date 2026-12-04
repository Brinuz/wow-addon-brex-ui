-- Buff Reminder: warns when a watched buff falls off, with a click-to-cast row
-- of the missing ones and icons on the party frames. Data.lua lists the
-- buffs, Watch.lua checks them, Row.lua and Party.lua show them.
local _, ns = ...

local L = {
	TITLE = "Buff Reminder",
	MISSING = "Missing buffs",
	EXPIRED = "%s expired",
	ARMOR = "Armor",
	BLESSING = "Blessing",
	AURA = "Aura",
	ASPECT = "Aspect",
	WEAPON_IMBUE = "Weapon imbue",
	POISONS = "Poisons",
	WEAPON_STONE = "Sharpening stone or oil",
	ITEMS = "Items",
	BUFF_TOOLTIP = "Warn when none of these is on you:",
	WEAPON_TOOLTIP = "Warn when an equipped weapon has none of these:",
	POISONS_TOOLTIP = "Warn when an equipped weapon has no poison (from level 20). Click to apply the poison you used last.",
	WEAPON_STONE_TOOLTIP = "Warn when an equipped weapon has no sharpening stone, weightstone or oil on it, while you carry one. Click to apply the one you used last.",
	CLICK_TO_APPLY = "Click to apply it to your %s.",
	CLICK_TO_CAST = "Click to cast.",
	CLICK_NONE = "Apply it from your bags.",
	EDIT_MODE_HINT = "Move the row in Edit Mode.",
	MARK_HINT = "Shift-right-click: note this moment in the log.",
	SOUND = "Play a sound when a buff expires",
	SOUND_TOOLTIP = "Plays the raid warning sound when a watched buff falls off.",
	MESSAGE = "Show a message when a buff expires",
	MESSAGE_TOOLTIP = "Shows \"<buff> has expired\" in the middle of the screen, like a raid warning.",
	BAR = "Show the missing buffs row",
	BAR_TOOLTIP = "A row of the missing buffs, out of combat. Click one to cast it; move the row in Edit Mode.",
	PARTY = "Show missing buffs on party frames",
	PARTY_TOOLTIP = "Icons beside each raid-style party frame for the buffs you can give that member and it lacks. Click one to cast it on them.\n\nOut of combat only: in combat and boss fights the game hides other players' buffs, so the icons stay as they were and fade once you cast one.",
	PARTY_BUFFS = "On party frames",
	PARTY_BUFF_TOOLTIP = "Show it beside party members who lack it.",
	BLESSINGS = "Blessing per class",
	BLESSING_CLASS_TOOLTIP = "The blessing party members of this class get on the party frames.",
	CLICK_TO_CAST_ON = "Click to cast on %s.",
	CLASS_BUFFS = "Buffs to watch",
	PROFESSIONS = "Professions",
	MODE_OFF = "Off",
	MODE_OUT_OF_COMBAT = "Out of combat",
	MODE_IN_COMBAT = "In combat",
	MODE_ALWAYS = "Always",
	MODE_TOOLTIP = "When to warn about it: out of combat, in combat, or both.",
	PREVIEW_ON = "Preview on: every buff of your class shows in the row, and on the party frames. Place the row in Edit Mode, then run %s again.",
	PREVIEW_PARTY = "No party frames showing: open Edit Mode to see the party frame icons (it shows the party frames without a party).",
	PREVIEW_OFF = "Preview off.",
	PREVIEW_COMBAT = "The row can't change in combat: the preview follows when combat ends.",
	RESET = "Row back at its default spot in this Edit Mode layout.",
	HELP_PREVIEW = "Show every buff of your class in the row and on the party frames",
	HELP_RESET = "Put the row back at its default spot",
}

-- When a buff is watched (the per-buff setting).
local MODE = { OFF = 0, OUT_OF_COMBAT = 1, IN_COMBAT = 2, ALWAYS = 3 }

local M = ns:NewModule("buffs", {
	title = L.TITLE,
	defaults = {
		sound = true,
		message = true,
		bar = true,
		party = true,
		partyBuffs = {}, -- [OWNER][buffKey] = shown on the party frames
		blessings = {},  -- [target CLASS] = blessing spellID (rank 1), 0 for none
		modes = {},      -- [OWNER][buffKey] = MODE
		last = {},       -- [OWNER][buffKey] = spellID or itemID last used for that buff
	},
	actions = {
		preview = {
			help = L.HELP_PREVIEW,
			menu = true,
			fn = function(buffs)
				if InCombatLockdown() then
					ns:Print(L.PREVIEW_COMBAT)
				end
				ns.Preview:Toggle(buffs)
				local shown = ns.Preview:IsShown(buffs)
				ns:Print(shown and L.PREVIEW_ON:format(ns.SLASH .. " buffs preview") or L.PREVIEW_OFF)
				if shown and buffs.db.party and not buffs:PartyFramesShown() then
					ns:Print(L.PREVIEW_PARTY)
				end
			end,
		},
		reset = {
			help = L.HELP_RESET,
			fn = function()
				ns.EditMode:Reset("buffRow")
				ns:Print(L.RESET)
			end,
		},
	},
})
M.L = L
M.MODE = MODE
M.preview = false

-- Each owner's buffs get their defaults: OWNER is a class, PROFESSIONS or ITEMS.
function M:OnInitialize()
	local db = self.db
	for class, spellID in pairs(self.BLESSING_DEFAULTS) do
		if db.blessings[class] == nil then
			db.blessings[class] = spellID
		end
	end
	for owner, buffs in pairs(self.BUFFS) do
		db.modes[owner] = db.modes[owner] or {}
		db.last[owner] = db.last[owner] or {}
		db.partyBuffs[owner] = db.partyBuffs[owner] or {}
		for _, buff in ipairs(buffs) do
			if db.modes[owner][buff.key] == nil then
				db.modes[owner][buff.key] = buff.mode or MODE.ALWAYS
			end
			if buff.party ~= nil and db.partyBuffs[owner][buff.key] == nil then
				db.partyBuffs[owner][buff.key] = buff.party
			end
		end
	end
end

function M:OnEnable()
	self:CreateRow()
	self:EnableWatch()
	self:EnableParty()
end

-- In combat the row and party icons only fade; they catch up when combat ends.
function M:SetPreview(shown)
	self.preview = shown
	self:QueueCheck()
	self:QueuePartyUpdate()
end

function M:Snapshot(add)
	local layoutKey, saved = ns.EditMode:Describe("buffRow")
	add("edit mode layout %s, position %s", layoutKey or "?",
		saved and ("%s %.0f %.0f"):format(saved.point, saved.x, saved.y) or "default")
	self:WatchSnapshot(add)
	self:PartySnapshot(add)
end

-- ---------------------------------------------------------------- settings
-- The module page, then a page per class (your own first), Professions and Items.
-- The pages exist while the module is off too; then nothing runs.
local function Recheck()
	if M.enabled then
		M:QueueCheck()
		M:QueuePartyUpdate()
	end
end

local function BuffTooltip(buff)
	if buff.tooltip then
		return L[buff.tooltip]
	end
	local intro = buff.weapon and L.WEAPON_TOOLTIP or L.BUFF_TOOLTIP
	return intro .. "\n" .. HIGHLIGHT_FONT_COLOR:WrapTextInColorCode(table.concat(M:BuffSpellNames(buff), "\n"))
end

local function ModeOptions()
	local container = Settings.CreateControlTextContainer()
	container:Add(MODE.OFF, L.MODE_OFF)
	container:Add(MODE.OUT_OF_COMBAT, L.MODE_OUT_OF_COMBAT)
	container:Add(MODE.IN_COMBAT, L.MODE_IN_COMBAT)
	container:Add(MODE.ALWAYS, L.MODE_ALWAYS)
	return container:GetData()
end

local function BlessingOptions(buff)
	return function()
		local container = Settings.CreateControlTextContainer()
		container:Add(0, L.MODE_OFF)
		for _, spellID in ipairs(buff.spells) do
			container:Add(spellID, C_Spell.GetSpellName(spellID) or tostring(spellID))
		end
		return container:GetData()
	end
end

local function ClassName(class)
	local color = C_ClassColor.GetClassColor(class)
	local name = LOCALIZED_CLASS_NAMES_MALE[class] or class
	return color and color:WrapTextInColorCode(name) or name
end

-- The class page's party frame section: a checkbox per buff it can give,
-- and for blessings the one each class gets.
local function RegisterParty(category, layout, owner, buffs)
	local header = false
	for _, buff in ipairs(buffs) do
		if buff.party ~= nil then
			if not header then
				layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(L.PARTY_BUFFS))
				header = true
			end
			local setting = Settings.RegisterAddOnSetting(category, "BREXUI_BUFFS_PARTY_" .. owner .. "_" .. buff.key,
				buff.key, M.db.partyBuffs[owner], Settings.VarType.Boolean, M:BuffName(buff), buff.party)
			setting:SetValueChangedCallback(Recheck)
			Settings.CreateCheckbox(category, setting, L.PARTY_BUFF_TOOLTIP)
			if buff.byClass then
				layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(L.BLESSINGS))
				for _, target in ipairs(CLASS_SORT_ORDER) do
					local default = M.BLESSING_DEFAULTS[target]
					if default then
						local blessing = Settings.RegisterAddOnSetting(category, "BREXUI_BUFFS_BLESSING_" .. target, target,
							M.db.blessings, Settings.VarType.Number, ClassName(target), default)
						blessing:SetValueChangedCallback(Recheck)
						Settings.CreateDropdown(category, blessing, BlessingOptions(buff), L.BLESSING_CLASS_TOOLTIP)
					end
				end
			end
		end
	end
end

local function RegisterOwner(parent, owner, title)
	local buffs = M.BUFFS[owner]
	if not buffs then
		return
	end
	local category, layout = Settings.RegisterVerticalLayoutSubcategory(parent, title or ClassName(owner))
	layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(L.CLASS_BUFFS))
	for _, buff in ipairs(buffs) do
		local setting = Settings.RegisterAddOnSetting(category, "BREXUI_BUFFS_" .. owner .. "_" .. buff.key, buff.key,
			M.db.modes[owner], Settings.VarType.Number, M:BuffName(buff), buff.mode or MODE.ALWAYS)
		setting:SetValueChangedCallback(Recheck)
		Settings.CreateDropdown(category, setting, ModeOptions, BuffTooltip(buff) .. "\n\n" .. L.MODE_TOOLTIP)
	end
	RegisterParty(category, layout, owner, buffs)
end

local function Checkbox(category, key, label, tooltip)
	local setting = Settings.RegisterAddOnSetting(category, "BREXUI_BUFFS_" .. key:upper(), key, M.db,
		Settings.VarType.Boolean, label, true)
	setting:SetValueChangedCallback(Recheck)
	Settings.CreateCheckbox(category, setting, tooltip)
end

function M:RegisterSettings(category)
	Checkbox(category, "bar", L.BAR, L.BAR_TOOLTIP)
	Checkbox(category, "party", L.PARTY, L.PARTY_TOOLTIP)
	Checkbox(category, "message", L.MESSAGE, L.MESSAGE_TOOLTIP)
	Checkbox(category, "sound", L.SOUND, L.SOUND_TOOLTIP)

	local playerClass = select(2, UnitClass("player"))
	RegisterOwner(category, playerClass)
	RegisterOwner(category, "PROFESSIONS", L.PROFESSIONS)
	RegisterOwner(category, "ITEMS", L.ITEMS)
	for _, class in ipairs(CLASS_SORT_ORDER) do
		if class ~= playerClass then
			RegisterOwner(category, class)
		end
	end
end
