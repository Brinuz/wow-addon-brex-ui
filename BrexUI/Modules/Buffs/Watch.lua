-- Watch: which of the watched buffs are missing, a warning when one falls
-- off, and the spell to cast for each missing one.
local _, ns = ...

local M = ns.Modules:Get("buffs")
local L, MODE = M.L, M.MODE
local IsSecret = ns.IsSecret
local playerClass = select(2, UnitClass("player"))

-- What the row shows: parallel lists, reused on every check.
M.missing, M.missingCast = {}, {}

-- The buffs on the player at the last check, [key] = aura name (or true for
-- a weapon enchant). A buff that was here and is gone has expired.
local present = {}

-- Known at any rank. Once a higher rank is learned the spellbook stops
-- reporting rank 1's ID as known, so look the spell up by name.
function M.IsSpellKnown(spellID)
	local name = C_Spell.GetSpellName(spellID)
	if name and C_SpellBook.FindSpellBookSlotForSpell(name, true) then
		return true
	end
	return C_SpellBook.IsSpellKnown(spellID)
end

-- Rank 1 of the spell to cast: the one last cast for this buff (groups like
-- armors and aspects), else the first one known.
function M:CastSpell(buff)
	if not buff.spells then
		return nil
	end
	local last = self.db.last[buff.owner][buff.key]
	if last and M.IsSpellKnown(last) then
		return last
	end
	for _, spellID in ipairs(buff.spells) do
		if M.IsSpellKnown(spellID) then
			return spellID
		end
	end
end

-- The item to apply from the bags: the one last used, else the first one
-- carried.
function M:UseItem(buff)
	if not buff.items then
		return nil
	end
	local last = self.db.last[buff.owner][buff.key]
	if last and C_Item.GetItemCount(last) > 0 then
		return last
	end
	for _, itemID in ipairs(buff.items) do
		if C_Item.GetItemCount(itemID) > 0 then
			return itemID
		end
	end
end

local function IsKnown(buff, castID)
	if buff.minLevel then
		return UnitLevel("player") >= buff.minLevel
	end
	if not buff.spells and buff.items then
		return M:UseItem(buff) ~= nil
	end
	return castID ~= nil
end

-- In combat (and boss encounters, see AurasHidden) the game hides most auras
-- from lookups by name: they come back nil even when on. What the game still
-- allows: asking whether an aura seen before (by its instance ID) is still
-- there, and knowing a buff was just cast. [buff] = {name, instanceID or
-- expires}; expires nil = until auras show again.
local seen = {}

-- Besides combat, the game hides auras for a whole boss encounter (also
-- while the player is out of combat in it), a keystone run or a PvP match.
local RESTRICTIONS = Enum.AddOnRestrictionType and {
	Enum.AddOnRestrictionType.Encounter, Enum.AddOnRestrictionType.ChallengeMode,
	Enum.AddOnRestrictionType.PvPMatch, Enum.AddOnRestrictionType.Map,
} or {}

function M:AurasHidden()
	if self.inCombat then
		return true
	end
	if not (C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive) then
		return false
	end
	for _, restriction in ipairs(RESTRICTIONS) do
		if C_RestrictedActions.IsAddOnRestrictionActive(restriction) then
			return true
		end
	end
	return false
end

-- The aura's name if the player has any spell that counts, false if none,
-- nil when the game won't say.
function M:FindAura(buff)
	-- Spell names are cached once all of them resolved.
	local names = buff.names or self:BuffSpellNames(buff)
	if #names == #(buff.spells or {}) + #(buff.also or {}) then
		buff.names = names
	end
	for _, name in ipairs(names) do
		local aura = C_UnitAuras.GetAuraDataBySpellName("player", name, "HELPFUL")
		if IsSecret(aura) then
			break
		end
		if aura then
			if not IsSecret(aura.auraInstanceID) then
				seen[buff] = {name = name, instanceID = aura.auraInstanceID}
			end
			if not IsSecret(aura.duration) and (aura.duration or 0) > 0 then
				buff.seenDuration = aura.duration
			end
			return name
		end
	end
	if not self:AurasHidden() then
		seen[buff] = nil
		return false
	end

	local last = seen[buff]
	if not last then
		return false
	end
	if last.instanceID then
		local on = ns.Auras.StillOn("player", last.instanceID)
		if on == nil then
			return nil
		end
		if on then
			return last.name
		end
		seen[buff] = nil
		return false
	end
	if not last.expires or GetTime() < last.expires then
		return last.name
	end
	seen[buff] = nil
	return false
end

-- A buff just cast counts as on, for its last known duration.
local function Cast(buff, name)
	local duration = buff.seenDuration or buff.duration
	seen[buff] = {name = name, expires = duration and GetTime() + duration}
	M:Log("cast: %s counts as on for %s", name, duration and ("%.0fs"):format(duration) or "until auras show")
	if duration then
		C_Timer.After(duration + 0.1, function()
			M:QueueCheck()
		end)
	end
	M:QueueCheck()
end

-- A fishing pole doesn't count: no imbue, stone or poison is wanted on it.
-- (Profession-tool poles aren't weapons at all.)
local function IsWeapon(slot)
	local itemID = GetInventoryItemID("player", slot)
	if not itemID then
		return false
	end
	local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(itemID)
	return classID == Enum.ItemClass.Weapon and subclassID ~= Enum.ItemWeaponSubclass.Fishingpole
end

-- An enchant of this type on the weapon (any type when `enchantType` is
-- nil, or when the game gives no types).
local function HasEnchant(weaponSlot, enchantType)
	local None = Enum.ItemEnchantType.None
	for _, enchant in ipairs(C_Item.GetWeaponEnchantInfo(weaponSlot)) do
		if enchant.hasEnchant and (not enchantType or enchant.enchantType == enchantType
			or (enchant.enchantType or None) == None) then
			return true
		end
	end
	return false
end

-- The active minimap tracking's name if it's one that counts, else false.
local function FindTracking(buff)
	local names = buff.names or M:BuffSpellNames(buff)
	for i = 1, C_Minimap.GetNumTrackingTypes() do
		local info = C_Minimap.GetTrackingInfo(i)
		if info and info.active and tContains(names, info.name) then
			return info.name
		end
	end
	return false
end

-- True when every weapon that should be enchanted is; no weapon counts as
-- nothing missing. Otherwise false and the slot to apply an item to.
function M.HasWeaponBuff(buff)
	if not IsWeapon(INVSLOT_MAINHAND) then
		return true
	end
	if not HasEnchant(Enum.WeaponSlot.MainHand, buff.enchantType) then
		return false, INVSLOT_MAINHAND
	end
	if buff.bothHands and IsWeapon(INVSLOT_OFFHAND) and not HasEnchant(Enum.WeaponSlot.OffHand, buff.enchantType) then
		return false, INVSLOT_OFFHAND
	end
	return true
end

-- Whether the buff is up: an aura's name, true for weapon enchants, the
-- tracking's name; false if not, nil when the game won't say.
function M:FindBuff(buff)
	if buff.weapon then
		local found, slot = M.HasWeaponBuff(buff)
		-- What the row applies (Row.lua): this item, to this weapon.
		buff.useItem, buff.useSlot = self:UseItem(buff), slot or INVSLOT_MAINHAND
		return found and true
	elseif buff.tracking then
		return FindTracking(buff) or self:FindAura(buff)
	end
	return self:FindAura(buff)
end

local function Expired(name, mode)
	M:Log("expired: %s (mode %d)", name, mode)
	if M.db.message then
		RaidWarningUtil.AddMessage(L.EXPIRED:format(name), ChatTypeInfo.RAID_WARNING)
	end
	if M.db.sound then
		PlaySound(SOUNDKIT.RAID_WARNING)
	end
end

-- Buffs fall off on death and can't be cast on a flight path; neither is
-- worth a warning.
local function IsSuppressed()
	return UnitIsDeadOrGhost("player") or UnitOnTaxi("player")
end

-- Whether a buff's setting asks for a warning right now.
function M:IsWanted(mode)
	return mode == MODE.ALWAYS
		or (mode == MODE.IN_COMBAT and self.inCombat)
		or (mode == MODE.OUT_OF_COMBAT and not self.inCombat)
end

local wasHidden = false

function M:Check()
	local missing, missingCast = self.missing, self.missingCast
	wipe(missing)
	wipe(missingCast)
	local suppressed = IsSuppressed()
	local modes = self.db.modes
	local hidden = self:AurasHidden()
	if hidden ~= wasHidden then
		self:Log("auras hidden: %s", tostring(hidden))
		wasHidden = hidden
	end

	for _, buff in ipairs(self:PlayerBuffs()) do
		local mode = modes[buff.owner][buff.key] or MODE.OFF
		local castID = self:CastSpell(buff)
		if self.preview then
			table.insert(missing, buff)
			missingCast[#missing] = castID or (buff.spells and buff.spells[1]) or false
		elseif mode ~= MODE.OFF and IsKnown(buff, castID) then
			-- Followed in every state, so a buff that dropped out of combat
			-- shows once combat starts; warned about only when wanted.
			local wanted = self:IsWanted(mode) and not suppressed
			local found = self:FindBuff(buff)
			if found ~= nil then
				local before = present[buff.key]
				if not found and before and wanted then
					Expired(before == true and self:BuffName(buff) or before, mode)
				end
				present[buff.key] = found or nil
			end
			-- Unknown (secret) counts as missing only if it was missing before.
			if not present[buff.key] and wanted then
				table.insert(missing, buff)
				missingCast[#missing] = castID or false
			end
		else
			present[buff.key] = nil
		end
	end
	if suppressed then
		wipe(present)
	end
	self:UpdateRow()
end

-- The buffs the row can show during combat: known, and set to warn in
-- combat. Fills the two lists (buff, spell to cast) like M.missing.
function M:FillCombatBuffs(buffs, casts)
	wipe(buffs)
	wipe(casts)
	for _, buff in ipairs(self:PlayerBuffs()) do
		local mode = self.db.modes[buff.owner][buff.key]
		local castID = self:CastSpell(buff)
		if (mode == MODE.IN_COMBAT or mode == MODE.ALWAYS) and IsKnown(buff, castID) then
			table.insert(buffs, buff)
			casts[#buffs] = castID or false
		end
	end
end

local QueueCheck = ns.Debounce(0, function()
	M:Check()
end)

function M:QueueCheck()
	QueueCheck()
end

-- Combat start is the last moment the row's secure buttons can change, so
-- this lays them out right away (Row.lua), before the queued check fades them.
local function OnCombatStart()
	M.inCombat = true
	M:LayoutCombatRow()
	QueueCheck()
end

local function OnCombatEnd()
	M.inCombat = false
	QueueCheck()
end

-- Remember which spell of a group was cast last (Ice Armor or Mage Armor,
-- which Aspect), so the row casts that one, and count it as on (in combat
-- the aura itself can't be seen). Higher ranks have their own IDs; they
-- share the name with rank 1.
local function OnCast(_, _, spellID)
	if IsSecret(spellID) then
		if not M.lastCastSecret then
			M:Log("cast: the game hides your casts' spell IDs now")
		end
		M.lastCastSecret = true
		return
	end
	M.lastCastSecret = false
	local name = C_Spell.GetSpellName(spellID)
	if not name then
		return
	end
	for _, buff in ipairs(M:PlayerBuffs()) do
		for _, rankOne in ipairs(buff.spells or {}) do
			if C_Spell.GetSpellName(rankOne) == name then
				M.db.last[buff.owner][buff.key] = rankOne
				if not buff.weapon and not buff.tracking then
					Cast(buff, name)
				end
				return
			end
		end
	end
end

-- The same for items applied from the bags: which stone, oil or poison.
local function OnUseContainerItem(bag, slot)
	local itemID = C_Container.GetContainerItemID(bag, slot)
	if not itemID then
		return
	end
	for _, buff in ipairs(M:PlayerBuffs()) do
		if buff.items and tContains(buff.items, itemID) then
			M.db.last[buff.owner][buff.key] = itemID
			return
		end
	end
end

-- Kept from the REGEN events rather than read from InCombatLockdown: the row
-- changes over on these events, when lockdown isn't set yet (or anymore).
function M:EnableWatch()
	self.inCombat = InCombatLockdown()
	self:On("UNIT_AURA", QueueCheck, "player")
	self:On("UNIT_INVENTORY_CHANGED", QueueCheck, "player")
	for _, event in ipairs({"PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "WEAPON_ENCHANT_CHANGED", "PLAYER_LEVEL_UP",
		"MINIMAP_UPDATE_TRACKING", "BAG_UPDATE_DELAYED", "ADDON_RESTRICTION_STATE_CHANGED",
		"PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_CONTROL_GAINED", "PLAYER_CONTROL_LOST"}) do
		self:On(event, QueueCheck)
	end
	self:On("PLAYER_REGEN_DISABLED", OnCombatStart)
	self:On("PLAYER_REGEN_ENABLED", OnCombatEnd)
	self:On("UNIT_SPELLCAST_SUCCEEDED", OnCast, "player")
	hooksecurefunc(C_Container, "UseContainerItem", OnUseContainerItem)
	-- Weapon enchants run out without an event on some clients; look again
	-- every few seconds for classes that watch one.
	for _, buff in ipairs(self:PlayerBuffs()) do
		if buff.weapon then
			C_Timer.NewTicker(5, QueueCheck)
			break
		end
	end
	QueueCheck()
end

function M:WatchSnapshot(add)
	add("class %s, level %d, suppressed %s, combat %s, auras hidden %s, preview %s", playerClass,
		UnitLevel("player"), tostring(IsSuppressed() and true or false), tostring(InCombatLockdown()),
		tostring(self:AurasHidden()), tostring(self.preview))
	add("last cast hidden by the game: %s", tostring(self.lastCastSecret))
	if C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive and Enum.AddOnRestrictionType then
		local active = {}
		for name, restriction in pairs(Enum.AddOnRestrictionType) do
			if C_RestrictedActions.IsAddOnRestrictionActive(restriction) then
				table.insert(active, name)
			end
		end
		add("restrictions active: %s", #active > 0 and table.concat(active, ", ") or "none")
	end
	for _, buff in ipairs(self:PlayerBuffs()) do
		local castID = self:CastSpell(buff)
		local found = self:FindBuff(buff)
		local last = seen[buff]
		add("%s: mode %s, known %s, cast %s, on you %s, seen %s", self:BuffName(buff),
			tostring(self.db.modes[buff.owner][buff.key]), tostring(IsKnown(buff, castID)),
			castID and (C_Spell.GetSpellName(castID) or castID) or "-", tostring(found),
			last and (last.instanceID and "aura " .. last.instanceID or "cast, "
				.. (last.expires and ("%.0fs left"):format(last.expires - GetTime()) or "until combat ends")) or "-")
	end
	for name, slot in pairs(Enum.WeaponSlot) do
		for _, enchant in ipairs(C_Item.GetWeaponEnchantInfo(slot)) do
			if enchant.hasEnchant then
				add("%s enchant %d: type %s, %.0fs left", name, enchant.enchantID,
					tostring(enchant.enchantType), (enchant.timeLeft or 0) / 1000)
			end
		end
	end
end
