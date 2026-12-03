-- Seals: which paladin seal is on, and until when.
--
-- In combat (and boss fights) the game may hide auras from addons, so the
-- seal is looked for in three places, best first:
--   1. the Cooldown Manager's tracked buffs (Blizzard's own frames keep the
--      seal's aura data, when the seal is set as a tracked buff or bar);
--   2. the aura API, when the game doesn't hide that aura;
--   3. the last seal seen by either, or the player's own seal cast (on for
--      its last seen duration, 30s by default): counted down while the game
--      hides the aura, and checked by its aura instance ID when the game
--      allows. On Forever, Judgement does not consume the seal (seen in game
--      2026-12-03: the seal stayed on, on its own timer), so it ends only by
--      running out, another seal replacing it, or death.
local _, ns = ...

local L = {
	TITLE = "Seal Timer",
	NO_SEAL = "No seal",
	EDIT_MODE_HINT = "Move it in Edit Mode.",
	SOURCE = "Timer from: %s",
	SOURCE_CDM = "Cooldown Manager",
	SOURCE_AURA = "your buffs",
	SOURCE_CAST = "a countdown from when it was last seen or cast (the game hides the buff in combat)",
	SOURCE_PREVIEW = "preview",
	MISSING = "Show \"No seal\" in combat",
	MISSING_TOOLTIP = "In combat, keep the bar up with \"No seal\" when none is active.",
	PREVIEW_ON = "Preview on: each seal runs on the bar in turn. Place it in Edit Mode, then run %s again.",
	PREVIEW_OFF = "Preview off.",
	RESET = "Bar back at its default spot in this Edit Mode layout.",
	HELP_PREVIEW = "Show each seal on the bar in turn",
	HELP_RESET = "Put the bar back at its default spot",
	MARK_HINT = "Shift-right-click: note this moment in the log.",
}

local M = ns:NewModule("seals", {
	title = L.TITLE,
	defaults = {
		missing = true,
		learned = {},   -- [spellID] = true: seal aura IDs seen on the player
		durations = {}, -- [seal name] = its last seen duration, in seconds
	},
	actions = {
		preview = {
			help = L.HELP_PREVIEW,
			menu = true,
			fn = function(seals)
				ns.Preview:Toggle(seals)
				ns:Print(seals.preview and L.PREVIEW_ON:format(ns.SLASH .. " seals preview") or L.PREVIEW_OFF)
			end,
		},
		reset = {
			help = L.HELP_RESET,
			fn = function()
				ns.EditMode:Reset("sealBar")
				ns:Print(L.RESET)
			end,
		},
	},
})
M.L = L

local playerClass = select(2, UnitClass("player"))
M.isPaladin = playerClass == "PALADIN"
M.preview = false

-- Every rank's spell ID (checked against Forever's spell data; ranks share
-- the name, and names are matched too, so a different ID is still caught
-- out of combat and remembered in db.learned).
-- Each seal's bar color tints the cast bar's fill.
local SEAL_RANKS = {
	{20154, 21084, 20287, 20288, 20289, 20290, 20291, 20292, 20293, color = CreateColor(1.00, 0.82, 0.20)}, -- Righteousness: gold
	{21082, 20162, 20305, 20306, 20307, 20308, color = CreateColor(1.00, 0.30, 0.20)},                      -- the Crusader: red
	{20375, 20915, 20918, 20919, 20920, color = CreateColor(1.00, 0.55, 0.10)},                             -- Command: orange
	{20164, color = CreateColor(0.70, 0.40, 1.00)},                                                         -- Justice: purple
	{20165, 20347, 20348, 20349, color = CreateColor(0.40, 0.90, 0.40)},                                    -- Light: green
	{20166, 20356, 20357, color = CreateColor(0.35, 0.65, 1.00)},                                           -- Wisdom: blue
	-- New in Forever (1311649 and 1311656 are Forever's own IDs).
	{20163, 20419, 20421, 20422, 20423, 1311649, 1311656, color = CreateColor(0.85, 0.15, 0.50)},          -- Fury: crimson
}
local JUDGEMENT = 20271
local DEFAULT_DURATION = 30
local PREVIEW_DURATION = 10
local previewIndex = 0

local sealIDs = {}
for _, ranks in ipairs(SEAL_RANKS) do
	for _, spellID in ipairs(ranks) do
		sealIDs[spellID] = true
	end
end

local IsSecret = ns.IsSecret

-- Seal names, [name] = color; resolved lazily (spell data can load late).
local sealNames = {}
local function SealNames()
	for _, ranks in ipairs(SEAL_RANKS) do
		local name = C_Spell.GetSpellName(ranks[1])
		if name then
			sealNames[name] = ranks.color
		end
	end
	return sealNames
end

local function IsSeal(spellID)
	if not spellID or IsSecret(spellID) then
		return false
	end
	if sealIDs[spellID] or M.db.learned[spellID] then
		return true
	end
	local name = C_Spell.GetSpellName(spellID)
	return name ~= nil and SealNames()[name] ~= nil
end

-- The current seal, M.seal: {spellID, name, icon, expires, duration, source} or nil.
-- The fallback: the last seal seen (by aura or cast) and when it runs out.
local last = nil

local function NewSeal(spellID, expires, duration, source, instanceID)
	return {
		instanceID = instanceID,
		spellID = spellID,
		name = C_Spell.GetSpellName(spellID) or "?",
		color = SealNames()[C_Spell.GetSpellName(spellID) or ""] or WHITE_FONT_COLOR,
		icon = C_Spell.GetSpellTexture(spellID),
		expires = expires,
		duration = duration,
		source = source,
	}
end

-- A seal from aura data, if none of the fields we use are secret.
local function FromAura(aura, source)
	if not aura or IsSecret(aura) then
		return nil
	end
	local spellID, expires, duration = aura.spellId, aura.expirationTime, aura.duration
	if IsSecret(spellID) or IsSecret(expires) or IsSecret(duration) then
		return nil
	end
	if not IsSeal(spellID) then
		return nil
	end
	M.db.learned[spellID] = true
	local name = C_Spell.GetSpellName(spellID)
	-- Last real duration per seal name, for the countdown in combat (Forever
	-- may change durations, and Seal of Fury is new).
	if name and duration and duration > 0 then
		M.db.durations[name] = duration
	end
	local instanceID = aura.auraInstanceID
	if IsSecret(instanceID) then
		instanceID = nil
	end
	return NewSeal(spellID, expires, duration, source, instanceID)
end

-- 1. The Cooldown Manager. Its buff items cache the aura they show.
local VIEWERS = {"BuffBarCooldownViewer", "BuffIconCooldownViewer"}

local function ForEachViewerItem(fn)
	for _, viewerName in ipairs(VIEWERS) do
		local viewer = _G[viewerName]
		if viewer and viewer.GetItemFrames then
			local ok, items = pcall(viewer.GetItemFrames, viewer)
			if ok and items then
				for _, item in ipairs(items) do
					if fn(item, viewerName) then
						return
					end
				end
			end
		end
	end
end

local function FromCooldownManager()
	local found
	ForEachViewerItem(function(item)
		local ok, active = pcall(item.IsActive, item)
		if not ok or not active or IsSecret(active) then
			return
		end
		local auraOK, aura = pcall(item.GetAuraDataCached, item)
		if not auraOK then
			return
		end
		local seal = FromAura(aura, "CDM")
		if seal and (seal.expires == 0 or seal.expires > GetTime()) then
			found = seal
			return true
		end
	end)
	return found
end

-- 2. The aura API, by spell ID and (out of combat) by name. Also says
-- whether "nothing found" can be trusted: false when the game might be
-- hiding the seal's aura.
local function AurasTrusted()
	if M.inCombat or (C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()) then
		if not (C_Secrets and C_Secrets.ShouldSpellAuraBeSecret) then
			return false
		end
		for spellID in pairs(sealIDs) do
			local ok, secret = pcall(C_Secrets.ShouldSpellAuraBeSecret, spellID)
			if not ok or secret then
				return false
			end
		end
	end
	return true
end

local function FromAuras()
	local function Try(spellID)
		local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spellID)
		return ok and FromAura(aura, "AURA") or nil
	end
	for spellID in pairs(M.db.learned) do
		local seal = Try(spellID)
		if seal then
			return seal
		end
	end
	for spellID in pairs(sealIDs) do
		local seal = Try(spellID)
		if seal then
			return seal
		end
	end
	for name in pairs(SealNames()) do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
		local seal = ok and FromAura(aura, "AURA") or nil
		if seal then
			return seal
		end
	end
end

-- Whether the aura with this instance ID is still on; nil when the game
-- won't say (in boss fights asking can be an error, not a nil).
local function StillOn(instanceID)
	if C_Secrets and C_Secrets.ShouldUnitAuraInstanceBeSecret then
		local ok, secret = pcall(C_Secrets.ShouldUnitAuraInstanceBeSecret, "player", instanceID)
		if not ok or secret then
			return nil
		end
	end
	local ok, aura = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, "player", instanceID)
	if not ok or IsSecret(aura) then
		return nil
	end
	return aura ~= nil
end

-- 3. The last seal seen, counted down.
local function FromLast()
	if not last or (last.expires ~= 0 and GetTime() >= last.expires) then
		last = nil
		return nil
	end
	local on = last.instanceID and StillOn(last.instanceID)
	if on == false then
		last = nil
		return nil
	end
	-- Shown as what it is now: a countdown the game can't confirm.
	last.source = "CAST"
	return last
end

-- What the log last said about the seal, to log only changes.
local logged = {}
local function SealText(seal)
	return ("%s (%d) from %s, %.1fs of %.0fs left"):format(seal.name, seal.spellID, seal.source,
		seal.expires - GetTime(), seal.duration or 0)
end

local function LogChange(seal)
	if seal then
		if seal.name ~= logged.name or seal.source ~= logged.source
			or math.abs((seal.expires or 0) - (logged.expires or 0)) > 0.5 then
			M:Log("seal: %s", SealText(seal))
		end
		logged.name, logged.source, logged.expires = seal.name, seal.source, seal.expires
	elseif logged.name then
		M:Log("seal: none (was %s from %s, %.1fs left)", logged.name, logged.source,
			(logged.expires or 0) - GetTime())
		wipe(logged)
	end
end

function M:Resolve()
	if self.preview then
		wipe(logged)
		local now = GetTime()
		if not (self.seal and self.seal.source == "PREVIEW" and self.seal.expires > now) then
			previewIndex = previewIndex % #SEAL_RANKS + 1
			self.seal = NewSeal(SEAL_RANKS[previewIndex][1], now + PREVIEW_DURATION, PREVIEW_DURATION, "PREVIEW")
		end
		return
	end
	if not self.isPaladin or UnitIsDeadOrGhost("player") then
		self.seal, last = nil, nil
		return
	end
	local seal = FromCooldownManager() or FromAuras()
	if seal then
		last = seal
	elseif AurasTrusted() then
		last = nil
	else
		seal = FromLast()
	end
	self.seal = seal
	LogChange(seal)
end

-- Bursts of events (UNIT_AURA) check once.
local Queue = ns.Debounce(0, function()
	M:Resolve()
	if M.bar then
		M.bar:Refresh()
	end
end)

function M:SetPreview(shown)
	self.preview = shown
	self.seal = nil
	Queue()
end

local function OnCombatStart()
	M.inCombat = true
	M:Log("combat start: auras trusted %s, auras secret %s, seal %s", tostring(AurasTrusted()),
		tostring(C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()),
		M.seal and SealText(M.seal) or "none")
	Queue()
end

local function OnCombatEnd()
	M.inCombat = false
	M:Log("combat end: seal %s", M.seal and SealText(M.seal) or "none")
	Queue()
end

-- A seal cast starts the fallback timer. Judgement is only logged: it
-- doesn't consume the seal on Forever.
local function OnCast(_, _, spellID)
	if IsSecret(spellID) then
		if not M.lastCastSecret then
			M:Log("cast: the game hides your casts' spell IDs now")
		end
		M.lastCastSecret = true
		return
	end
	M.lastCastSecret = false
	if IsSeal(spellID) then
		local name = C_Spell.GetSpellName(spellID)
		local duration = name and M.db.durations[name] or DEFAULT_DURATION
		last = NewSeal(spellID, GetTime() + duration, duration, "CAST")
		M:Log("cast: %s (%d), counting %.0fs", name or "?", spellID, duration)
		Queue()
	elseif spellID == JUDGEMENT or C_Spell.GetSpellName(spellID) == C_Spell.GetSpellName(JUDGEMENT) then
		M:Log("cast: Judgement (seal %s)", M.seal and SealText(M.seal) or "none")
	end
end

-- Non-paladins get the bar for the preview and Edit Mode, and nothing else.
function M:OnEnable()
	self:CreateBar()
	if self.isPaladin then
		self.inCombat = InCombatLockdown()
		self:On("UNIT_AURA", Queue, "player")
		for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
			"ADDON_RESTRICTION_STATE_CHANGED"}) do
			self:On(event, Queue)
		end
		self:On("PLAYER_REGEN_DISABLED", OnCombatStart)
		self:On("PLAYER_REGEN_ENABLED", OnCombatEnd)
		self:On("UNIT_SPELLCAST_SUCCEEDED", OnCast, "player")
	end
	Queue()
end

function M:RegisterSettings(category)
	local setting = Settings.RegisterAddOnSetting(category, "BREXUI_SEALS_MISSING", "missing", self.db,
		Settings.VarType.Boolean, L.MISSING, true)
	setting:SetValueChangedCallback(Queue)
	Settings.CreateCheckbox(category, setting, L.MISSING_TOOLTIP)
end

local function Position(position)
	return position and ("%s %.0f %.0f"):format(position.point, position.x, position.y) or "default"
end

-- The /bui debug and /bui mark report.
function M:Snapshot(add)
	local layoutKey, saved = ns.EditMode:Describe("sealBar")
	add("edit mode layout %s, position %s", layoutKey or "?", Position(saved))
	add("class %s%s, combat %s, auras trusted %s, auras secret %s, last cast hidden %s", playerClass,
		self.isPaladin and "" or " (not a paladin)", tostring(self.inCombat), tostring(AurasTrusted()),
		tostring(C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()),
		tostring(self.lastCastSecret))
	add("cooldown manager enabled: %s", tostring(C_CVar.GetCVarBool("cooldownViewerEnabled")))
	add("preview %s", tostring(self.preview))
	for _, ranks in ipairs(SEAL_RANKS) do
		local name = C_Spell.GetSpellName(ranks[1]) or tostring(ranks[1])
		local known = C_SpellBook.FindSpellBookSlotForSpell(name, true) ~= nil
		local secret = C_Secrets and C_Secrets.ShouldSpellAuraBeSecret
			and select(2, pcall(C_Secrets.ShouldSpellAuraBeSecret, ranks[1]))
		add("%s: known %s, aura secret %s", name, tostring(known), tostring(secret))
	end
	-- Which seals the Cooldown Manager can track at all, and which it shows.
	local category = Enum.CooldownViewerCategory
	if C_CooldownViewer and category then
		for _, cat in ipairs({category.TrackedBuff, category.TrackedBar}) do
			local ok, ids = pcall(C_CooldownViewer.GetCooldownViewerCategorySet, cat, true)
			for _, cooldownID in ipairs(ok and ids or {}) do
				local info = C_CooldownViewer.GetCooldownViewerCooldownInfo(cooldownID)
				local linked = false
				for _, id in ipairs(info and info.linkedSpellIDs or {}) do
					if IsSeal(id) then
						linked = true
					end
				end
				if info and (IsSeal(info.spellID) or linked) then
					add("CDM can track %s (cooldown %d, category %d, known %s)",
						C_Spell.GetSpellName(info.spellID) or "?", cooldownID, cat, tostring(info.isKnown))
				end
			end
		end
	end
	ForEachViewerItem(function(item, viewerName)
		local ok, spellID = pcall(item.GetSpellID, item)
		if ok and IsSeal(spellID) then
			add("%s shows %s, active %s", viewerName, C_Spell.GetSpellName(spellID) or "?",
				tostring(select(2, pcall(item.IsActive, item))))
		end
	end)
	local learned = {}
	for spellID in pairs(self.db.learned) do
		table.insert(learned, spellID)
	end
	add("seal aura IDs seen: %s", #learned > 0 and table.concat(learned, ", ") or "none")
	self:Resolve()
	local seal = self.seal
	add("now: %s", seal and ("%s (%d), %.1fs of %.0fs left, from %s"):format(seal.name, seal.spellID,
		seal.expires - GetTime(), seal.duration, seal.source) or "no seal")
end
