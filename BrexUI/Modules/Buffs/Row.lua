-- Row: the row of missing buffs. Each button casts its buff. The buttons are
-- secure: in combat they can't be added, moved or hidden, only faded.
local _, ns = ...

local M = ns.Modules:Get("buffs")
local L = M.L

local BUTTON_SIZE, BUTTON_SPACING = 45, 6
local TITLE_HEIGHT = 18
local DEFAULT_POINT = { point = "CENTER", x = 0, y = 160 }

-- ---------------------------------------------------------------- buttons
BrexUIBuffButtonMixin = {}

function BrexUIBuffButtonMixin:OnLoad()
	-- Secure buttons act on the press or the release, following the "cast on
	-- key down" option (ActionButtonUseKeyDown); listen for both.
	self:RegisterForClicks("AnyDown", "AnyUp")
	self:HookScript("OnMouseUp", self.OnMouseUp)
end

-- What a button does: cast a spell, or apply an item from the bags to a
-- weapon (stones, oils, poisons: use it, then pick the weapon's slot).
local APPLY_MACRO = "/use item:%d\n/use %d"

-- The plain left click acts; "type1" is only read with no modifier held,
-- so a shift-right-click (the log mark) never casts.
function BrexUIBuffButtonMixin:Init(buff, castID)
	self.buff, self.castID = buff, castID
	self.itemID = not castID and buff.useItem or nil
	if castID then
		self.Icon:SetTexture(C_Spell.GetSpellTexture(castID))
		self:SetAttribute("type1", "spell")
		self:SetAttribute("spell", C_Spell.GetSpellName(castID))
		self:SetAttribute("macrotext", nil)
	elseif self.itemID then
		self.Icon:SetTexture(C_Item.GetItemIconByID(self.itemID))
		self:SetAttribute("type1", "macro")
		self:SetAttribute("macrotext", APPLY_MACRO:format(self.itemID, buff.useSlot))
		self:SetAttribute("spell", nil)
	else
		-- Nothing to apply in the bags: show the weapon that needs it.
		self.Icon:SetTexture(GetInventoryItemTexture("player", buff.useSlot or INVSLOT_MAINHAND) or 134400)
		self:SetAttribute("type1", nil)
		self:SetAttribute("spell", nil)
		self:SetAttribute("macrotext", nil)
	end
end

function BrexUIBuffButtonMixin:OnEnter()
	-- A faded combat button: its buff is on.
	if self:GetAlpha() == 0 then
		return
	end
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	if self.castID then
		GameTooltip:SetSpellByID(self.castID)
		GameTooltip_AddInstructionLine(GameTooltip, L.CLICK_TO_CAST)
	elseif self.itemID then
		GameTooltip:SetItemByID(self.itemID)
		local weapon = GetInventoryItemID("player", self.buff.useSlot)
		GameTooltip_AddInstructionLine(GameTooltip, L.CLICK_TO_APPLY:format(weapon and C_Item.GetItemNameByID(weapon) or ""))
	else
		GameTooltip_SetTitle(GameTooltip, M:BuffName(self.buff))
		GameTooltip_AddNormalLine(GameTooltip, L.CLICK_NONE)
	end
	GameTooltip_AddDisabledLine(GameTooltip, L.EDIT_MODE_HINT)
	if ns:IsLogging() then
		GameTooltip_AddDisabledLine(GameTooltip, L.MARK_HINT)
	end
	GameTooltip:Show()
end

function BrexUIBuffButtonMixin:OnMouseUp(button)
	if button == "RightButton" and IsShiftKeyDown() then
		ns:Mark("buff row")
	end
end

-- ---------------------------------------------------------------- row
BrexUIBuffRowMixin = {}

function BrexUIBuffRowMixin:OnLoad()
	self.Title:SetText(L.MISSING)
	self.buttons = {}
end

-- One button per buff in the list, in order.
function BrexUIBuffRowMixin:Layout(buffs, casts)
	for i, buff in ipairs(buffs) do
		local button = self.buttons[i]
		if not button then
			button = CreateFrame("Button", nil, self, "BrexUIBuffButtonTemplate")
			button:SetPoint("TOPLEFT", (i - 1) * (BUTTON_SIZE + BUTTON_SPACING), -TITLE_HEIGHT)
			self.buttons[i] = button
		end
		button:Init(buff, casts[i] or nil)
		button:SetAlpha(1)
		button:Show()
	end
	for i = #buffs + 1, #self.buttons do
		self.buttons[i]:Hide()
	end
	self.Title:SetAlpha(1)
	local count = math.max(#buffs, 1)
	self:SetSize(count * BUTTON_SIZE + (count - 1) * BUTTON_SPACING, TITLE_HEIGHT + BUTTON_SIZE)
end

-- In combat: the buttons stay where they are; the ones whose buff is on
-- turn invisible (alpha is the one thing the game lets change).
local missingSet = {}
function BrexUIBuffRowMixin:Fade()
	wipe(missingSet)
	for _, buff in ipairs(M.missing) do
		missingSet[buff] = true
	end
	local any = false
	for _, button in ipairs(self.buttons) do
		local missing = button:IsShown() and missingSet[button.buff] or false
		button:SetAlpha(missing and 1 or 0)
		any = any or missing
	end
	self.Title:SetAlpha(any and 1 or 0)
end

-- Called after every check (Watch.lua). Out of combat: the missing buffs.
function M:UpdateRow()
	local row = self.row
	if not row then
		return
	end
	if self.inCombat then
		if row:IsShown() then
			row:Fade()
		end
	elseif not InCombatLockdown() then
		if (self.db.bar or self.preview) and #self.missing > 0 then
			row:Layout(self.missing, self.missingCast)
			row:Show()
		else
			row:Hide()
		end
	end
end

-- The last moment the secure buttons can change: lay out one per buff that
-- warns in combat, all faded until the check queued with it shows the
-- missing ones. Synchronous: no timer may come between the event and this.
local combatBuffs, combatCasts = {}, {}
function M:LayoutCombatRow()
	local row = self.row
	if not row then
		return
	end
	self:FillCombatBuffs(combatBuffs, combatCasts)
	if self.db.bar and #combatBuffs > 0 then
		row:Layout(combatBuffs, combatCasts)
		row:Show()
		row:Fade()
		self:Log("combat row: %d buffs", #combatBuffs)
	else
		row:Hide()
	end
end

-- The row holds no secure buttons until its first layout, out of combat.
function M:CreateRow()
	self.row = CreateFrame("Frame", "BrexUIBuffRow", UIParent, "BrexUIBuffRowTemplate")
	ns.EditMode:Register(self.row, "buffRow", DEFAULT_POINT, L.MISSING)
end
