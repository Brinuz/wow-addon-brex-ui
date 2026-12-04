-- Party: icons beside each raid-style party frame for the buffs you can
-- give that member and it lacks (Mark of the Wild, Fortitude, the blessing
-- its class gets ...). Click one to cast it on them.
--
-- The icons are secure buttons on Blizzard's party frames, so they are only
-- laid out out of combat. In combat (and boss fights) the game hides other
-- players' auras: the icons stay as they were, and fade once their buff is
-- cast.
local _, ns = ...

local M = ns.Modules:Get("buffs")
local L = M.L
local IsSecret = ns.IsSecret

-- The template's size; the icons are drawn smaller, to fit the frames.
local BUTTON_SIZE = 45
local ICON_MAX = 24
-- Gaps in the party frames' units: icon to frame, icon to icon.
local FRAME_GAP, ICON_GAP = 3, 2
-- How long after a click in combat its cast may succeed.
local CAST_WINDOW = 1
-- Faded while the member is out of the spell's range.
local OUT_OF_RANGE_ALPHA = 0.4
-- Classes without mana skip the buffs marked manaOnly.
local NO_MANA = {WARRIOR = true, ROGUE = true}

local pools = {}    -- [member frame] = its buttons
local pending       -- {button, time}: a click while auras are hidden, not yet cast

-- ---------------------------------------------------------------- buttons
BrexUIBuffPartyButtonMixin = {}

function BrexUIBuffPartyButtonMixin:OnLoad()
	-- Act on the press or the release, following "cast on key down".
	self:RegisterForClicks("AnyDown", "AnyUp")
end

function BrexUIBuffPartyButtonMixin:Init(buff, castID, unit)
	self.buff, self.castID, self.unit = buff, castID, unit
	self.cast = nil
	self.Icon:SetTexture(C_Spell.GetSpellTexture(castID))
	self:SetAttribute("type1", "spell")
	self:SetAttribute("spell", C_Spell.GetSpellName(castID))
	self:SetAttribute("unit", unit)
end

function BrexUIBuffPartyButtonMixin:OnEnter()
	-- Its own flag: GetAlpha can be secret here, as Blizzard fades the
	-- party frame by range with a secret alpha.
	if self.cast then
		return
	end
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:SetSpellByID(self.castID)
	local name = UnitName(self.unit)
	if name and not IsSecret(name) then
		GameTooltip_AddInstructionLine(GameTooltip, L.CLICK_TO_CAST_ON:format(name))
	else
		GameTooltip_AddInstructionLine(GameTooltip, L.CLICK_TO_CAST)
	end
	GameTooltip:Show()
end

-- Out of combat the member's aura update hides the icon; while auras are
-- hidden, the cast succeeding does (see Confirm).
function BrexUIBuffPartyButtonMixin:PostClick()
	if M:AurasHidden() then
		pending = {button = self, time = GetTime()}
	end
end

-- Faded while out of range; full when the game won't say.
local function RangeAlpha(button)
	local inRange = C_Spell.IsSpellInRange(button:GetAttribute("spell"), button.unit)
	if IsSecret(inRange) or inRange ~= false then
		return 1
	end
	return OUT_OF_RANGE_ALPHA
end

-- ---------------------------------------------------------------- watch
-- The party buffs your character can give, as switched on in the settings.
local function PartyBuffs()
	local list = {}
	for _, buff in ipairs(M:PlayerBuffs()) do
		if buff.party ~= nil and M.db.partyBuffs[buff.owner][buff.key] then
			table.insert(list, buff)
		end
	end
	return list
end

-- The spell to cast on `unit` for this buff (rank 1, known), and the names
-- that count as it on them; nil when the member doesn't get it.
function M:SpellFor(buff, unit)
	local class = select(2, UnitClass(unit))
	if buff.byClass then
		local spellID = self.db.blessings[class]
		local i = spellID and tIndexOf(buff.spells, spellID)
		if not (i and M.IsSpellKnown(spellID)) then
			return nil
		end
		local names = {C_Spell.GetSpellName(spellID)}
		local group = buff.also and buff.also[i]
		if group then
			table.insert(names, C_Spell.GetSpellName(group))
		end
		return spellID, names
	end
	if buff.manaOnly and NO_MANA[class] then
		return nil
	end
	for _, spellID in ipairs(buff.spells) do
		if M.IsSpellKnown(spellID) then
			return spellID, self:BuffSpellNames(buff)
		end
	end
end

-- The names of the unit's buffs, [name] = true; nil when the game hides
-- them. Read from the full list: a lookup by name can come back empty
-- while hidden, which would look like a missing buff.
local function BuffNames(unit, into)
	wipe(into)
	local ok, auras = pcall(C_UnitAuras.GetUnitAuras, unit, "HELPFUL")
	if not ok or type(auras) ~= "table" then
		return nil
	end
	for _, aura in ipairs(auras) do
		local name = aura.name
		if IsSecret(name) then
			return nil
		end
		if name then
			into[name] = true
		end
	end
	return into
end

local function HasAny(present, names)
	for _, name in ipairs(names) do
		if present[name] then
			return true
		end
	end
	return false
end

-- A member who can be buffed: there, online, alive and near enough for the
-- game to report their auras.
local function CanBuff(unit)
	return UnitExists(unit) and UnitIsConnected(unit) and not UnitIsDeadOrGhost(unit) and UnitIsVisible(unit)
end

-- The buffs `unit` lacks, as {buff, castID} entries, into `into`; nil when
-- the game hides its buffs.
local present = {}
function M:Missing(unit, buffs, into)
	wipe(into)
	if not (unit and unit:match("^party%d$") and CanBuff(unit)) then
		return into
	end
	if not BuffNames(unit, present) then
		return nil
	end
	for _, buff in ipairs(buffs) do
		local castID, names = self:SpellFor(buff, unit)
		if castID and not HasAny(present, names) then
			table.insert(into, {buff = buff, castID = castID})
		end
	end
	return into
end

-- Preview: every party buff switched on, on every member frame that shows
-- (Edit Mode shows them without a party, as you), known or not. Blessings
-- show the one the member's class gets.
function M:PreviewList(unit, buffs, into)
	wipe(into)
	if not (unit and UnitExists(unit)) then
		return into
	end
	local class = select(2, UnitClass(unit))
	for _, buff in ipairs(buffs) do
		local castID = self:SpellFor(buff, unit)
		if not castID and buff.byClass then
			local chosen = self.db.blessings[class]
			castID = chosen ~= 0 and (chosen or buff.spells[1]) or nil
		elseif not castID then
			castID = buff.spells[1]
		end
		if castID then
			table.insert(into, {buff = buff, castID = castID})
		end
	end
	return into
end

-- ---------------------------------------------------------------- layout
-- Blizzard's raid-style party frames, while they show (not in a raid).
local function MemberFrames()
	local party = CompactPartyFrame
	if not party or IsInRaid() or not party:IsShown() then
		return nil
	end
	return party.memberUnitFrames
end

-- Beside the frame: to the left, going left, or above it, going right,
-- when the frames sit side by side.
local function Place(frame, unit, list)
	local pool = pools[frame]
	if not pool then
		pool = {}
		pools[frame] = pool
	end
	local size = math.min(frame:GetHeight() - 4, ICON_MAX)
	if #list > 0 and size > 8 then
		local scale = size / BUTTON_SIZE
		local horizontal = EditModeManagerFrame:ShouldRaidFrameUseHorizontalRaidGroups(frame.groupType)
		for i, entry in ipairs(list) do
			local button = pool[i]
			if not button then
				button = CreateFrame("Button", nil, frame, "BrexUIBuffPartyButtonTemplate")
				pool[i] = button
			end
			-- Offsets are in the button's own (scaled) units.
			button:SetScale(scale)
			button:ClearAllPoints()
			if i == 1 and horizontal then
				button:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, FRAME_GAP / scale)
			elseif i == 1 then
				button:SetPoint("RIGHT", frame, "LEFT", -FRAME_GAP / scale, 0)
			elseif horizontal then
				button:SetPoint("LEFT", pool[i - 1], "RIGHT", ICON_GAP / scale, 0)
			else
				button:SetPoint("RIGHT", pool[i - 1], "LEFT", -ICON_GAP / scale, 0)
			end
			button:Init(entry.buff, entry.castID, unit)
			button:SetAlpha(RangeAlpha(button))
			button:Show()
		end
	else
		list = {}
	end
	for i = #list + 1, #pool do
		pool[i]:Hide()
	end
end

local function HideAll()
	for _, pool in pairs(pools) do
		for _, button in ipairs(pool) do
			button:Hide()
		end
	end
end

local QueueUpdate
local hookedLayout = false

-- Rebuilt out of combat, while the game shows auras; otherwise the icons
-- stay as they are.
local missing = {}
local function Update()
	if InCombatLockdown() then
		return
	end
	-- Edit Mode resizes and rearranges the frames.
	if CompactPartyFrame and not hookedLayout then
		hooksecurefunc(CompactPartyFrame, "updateLayoutFunc", function()
			QueueUpdate()
		end)
		hookedLayout = true
	end
	local frames = M.db.party and MemberFrames()
	if not frames then
		HideAll()
		return
	end
	local buffs = PartyBuffs()
	if M.preview then
		for _, frame in ipairs(frames) do
			Place(frame, frame.unit, frame:IsShown() and M:PreviewList(frame.unit, buffs, missing) or wipe(missing))
		end
		return
	end
	-- A member whose buffs the game hides keeps the icons it had.
	for _, frame in ipairs(frames) do
		local list = M:Missing(frame.unit, buffs, missing)
		if list then
			Place(frame, frame.unit, list)
		end
	end
end

QueueUpdate = ns.Debounce(0, Update)

function M:QueuePartyUpdate()
	QueueUpdate()
end

-- Whether the preview has frames to show on.
function M:PartyFramesShown()
	return MemberFrames() ~= nil
end

-- A click while auras were hidden: its cast went through, so the icon goes.
-- In combat the cast spell can be secret; then the click is trusted.
local function Confirm(_, _, spellID)
	local click = pending
	pending = nil
	if not click or GetTime() - click.time > CAST_WINDOW then
		return
	end
	if not IsSecret(spellID) and C_Spell.GetSpellName(spellID) ~= click.button:GetAttribute("spell") then
		return
	end
	click.button.cast = true
	click.button:SetAlpha(0)
	M:Log("party: %s cast while auras are hidden, icon hidden", click.button:GetAttribute("spell") or "?")
end

local function OnCastFailed()
	pending = nil
end

local function OnMemberChanged(unit)
	if not IsSecret(unit) and type(unit) == "string" and unit:match("^party%d$") then
		QueueUpdate()
	end
end

function M:EnableParty()
	for _, event in ipairs({"GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
		"ADDON_RESTRICTION_STATE_CHANGED", "SPELLS_CHANGED"}) do
		self:On(event, QueueUpdate)
	end
	self:On("UNIT_AURA", OnMemberChanged)
	self:On("UNIT_CONNECTION", OnMemberChanged)
	self:On("UNIT_SPELLCAST_SUCCEEDED", Confirm, "player")
	self:On("UNIT_SPELLCAST_FAILED", OnCastFailed, "player")
	-- The party frames change members (the sort, someone joining).
	hooksecurefunc("CompactUnitFrame_SetUnit", function(frame)
		if frame:IsForbidden() then
			return
		end
		if CompactPartyFrame and frame:GetParent() == CompactPartyFrame then
			QueueUpdate()
		end
	end)
	-- Range, death and resurrection have no event of their own: look again
	-- every second while in a party (or previewing), out of combat.
	C_Timer.NewTicker(1, function()
		if (self.preview or IsInGroup() and not IsInRaid()) and not InCombatLockdown() then
			QueueUpdate()
		end
	end)
	QueueUpdate()
end

function M:PartySnapshot(add)
	local frames = MemberFrames()
	add("party frames: %s, setting %s, auras hidden %s", frames and "shown" or "not shown",
		tostring(self.db.party), tostring(self:AurasHidden()))
	if not frames then
		return
	end
	local buffs = PartyBuffs()
	for _, frame in ipairs(frames) do
		local unit = frame.unit
		if unit and unit:match("^party%d$") and UnitExists(unit) then
			local list = self:Missing(unit, buffs, {})
			local names = {}
			for _, entry in ipairs(list or {}) do
				table.insert(names, C_Spell.GetSpellName(entry.castID) or entry.castID)
			end
			add("%s (%s): %s", UnitName(unit) or unit, select(2, UnitClass(unit)) or "?",
				not CanBuff(unit) and "can't buff" or not list and "buffs hidden by the game"
				or #names > 0 and table.concat(names, ", ") or "nothing missing")
		end
	end
end
