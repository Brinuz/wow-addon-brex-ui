-- Bar: the seal timer, drawn like the player cast bar, its fill tinted in the seal's color.
local _, ns = ...

local M = ns.Modules:Get("seals")
local L = M.L

-- The cast bar's gray fill, tinted per seal.
local FILL = "ui-castingbar-uninterruptable"
local DEFAULT_POINT = { point = "BOTTOM", x = 0, y = 260 }
local WARN_SECONDS = 5
-- How often the bar asks again while shown (the Cooldown Manager updates
-- its items on its own schedule).
local REFRESH_INTERVAL = 0.2

-- The icon spans the bar's frame and the text box under it: the 45px
-- action button art, scaled. The timer's box on the right mirrors it.
local ICON_ART_SIZE = 45
local ICON_GAP = 5
local FRAME_TOP, TEXT_BOX = 2, 12

local SOURCES = {
	CDM = L.SOURCE_CDM, AURA = L.SOURCE_AURA, CAST = L.SOURCE_CAST, PREVIEW = L.SOURCE_PREVIEW,
}

-- Whole seconds from 10 up, tenths below, so it fits the box. Whole seconds
-- drop the fraction, as the buff frame's SecondsToTimeAbbrev does, so both
-- show the same number. Red for the last seconds. Returns the format and its
-- value for SetFormattedText, so the per-frame update builds no string.
function M.TimeFormat(left)
	if left >= 10 then
		return "%d", math.floor(left), false
	end
	return "%.1f", left, left <= WARN_SECONDS
end

BrexUISealBarMixin = {}

function BrexUISealBarMixin:OnLoad()
	self.StatusBar:SetStatusBarTexture(FILL)
	self.sinceRefresh = 0
end

-- The container Edit Mode moves spans the icon, the bar with its text box,
-- and the timer box. It stays at scale 1, so the positions LibEditMode saves
-- are in UIParent units whatever the cast bar's scale.
function BrexUISealBarMixin:Layout()
	local width, height, scale = self:GetWidth(), self:GetHeight(), self:GetScale()
	local box = height + FRAME_TOP + TEXT_BOX
	local boxScale = box / ICON_ART_SIZE
	local icon, timeBox = self.IconFrame, self.TimeFrame
	-- Offsets are in the boxes' own (scaled) units.
	icon:SetScale(boxScale)
	icon:ClearAllPoints()
	icon:SetPoint("TOPRIGHT", self, "TOPLEFT", -ICON_GAP / boxScale, FRAME_TOP / boxScale)
	timeBox:SetScale(boxScale)
	timeBox:ClearAllPoints()
	timeBox:SetPoint("TOPLEFT", self, "TOPRIGHT", ICON_GAP / boxScale, FRAME_TOP / boxScale)

	local container = self:GetParent()
	self:ClearAllPoints()
	self:SetPoint("TOPLEFT", container, "TOPLEFT", box + ICON_GAP, -FRAME_TOP)
	container:SetSize((width + 2 * (box + ICON_GAP)) * scale, box * scale)
end

-- The same width, height and scale as the player cast bar, which Edit Mode
-- sizes. Checked on every refresh, so Edit Mode changes follow without
-- hooking Blizzard's frame.
function BrexUISealBarMixin:MatchCastBar()
	local castBar = PlayerCastingBarFrame
	if not castBar then
		return
	end
	local width, height, scale = castBar:GetWidth(), castBar:GetHeight(), castBar:GetScale()
	if not (width > 0 and height > 0 and scale > 0) then
		return
	end
	if self:GetWidth() ~= width or self:GetHeight() ~= height or self:GetScale() ~= scale then
		self:SetSize(width, height)
		self:SetScale(scale)
		self:Layout()
	end
end

-- Shows the seal (or "No seal"); hides the bar when there's nothing to show.
function BrexUISealBarMixin:Refresh()
	local seal = M.seal
	local showMissing = M.db.missing and M.inCombat and M.isPaladin
	local container = self:GetParent()
	if not (seal or showMissing) then
		container:Hide()
		return
	end
	local bar = self.StatusBar
	self:MatchCastBar()
	if seal then
		bar:SetStatusBarColor(seal.color:GetRGB())
		self.IconFrame.Icon:SetTexture(seal.icon)
		self.IconFrame:Show()
		self.TimeFrame:Show()
		bar.TypeLabel:SetText(seal.name)
		bar.TypeLabel:SetTextColor(HIGHLIGHT_FONT_COLOR:GetRGB())
		bar.Pip:Show()
		self:UpdateTime()
	else
		self.IconFrame:Hide()
		self.TimeFrame:Hide()
		bar.TypeLabel:SetText(L.NO_SEAL)
		bar.TypeLabel:SetTextColor(RED_FONT_COLOR:GetRGB())
		bar.TimeLabel:SetText("")
		bar.Pip:Hide()
		bar:SetValue(0)
	end
	container:Show()
end

function BrexUISealBarMixin:UpdateTime()
	local seal = M.seal
	if not seal then
		return
	end
	local bar = self.StatusBar
	if seal.expires == 0 or not seal.duration or seal.duration <= 0 then
		bar:SetValue(1)
		bar.TimeLabel:SetText("")
		return
	end
	local left = math.max(seal.expires - GetTime(), 0)
	local fill = left / seal.duration
	bar:SetValue(fill)
	-- The pip at the fill's edge, placed as CastingBarMixin places its spark.
	bar.Pip:ClearAllPoints()
	bar.Pip:SetPoint("CENTER", bar, "LEFT", fill * bar:GetWidth(), 0)
	local fmt, seconds, warn = M.TimeFormat(left)
	bar.TimeLabel:SetFormattedText(fmt, seconds)
	bar.TimeLabel:SetTextColor((warn and RED_FONT_COLOR or HIGHLIGHT_FONT_COLOR):GetRGB())
end

function BrexUISealBarMixin:OnUpdate(elapsed)
	ns:Safe(self.Tick, self, elapsed)
end

function BrexUISealBarMixin:Tick(elapsed)
	self.sinceRefresh = self.sinceRefresh + elapsed
	local seal = M.seal
	if self.sinceRefresh >= REFRESH_INTERVAL or (seal and seal.expires ~= 0 and GetTime() >= seal.expires) then
		self.sinceRefresh = 0
		M:Resolve()
		self:Refresh()
	else
		self:UpdateTime()
	end
end

function BrexUISealBarMixin:OnEnter()
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	local seal = M.seal
	if seal then
		GameTooltip:SetSpellByID(seal.spellID)
		GameTooltip_AddBlankLineToTooltip(GameTooltip)
		GameTooltip_AddNormalLine(GameTooltip, L.SOURCE:format(SOURCES[seal.source] or seal.source))
	else
		GameTooltip_SetTitle(GameTooltip, L.NO_SEAL)
	end
	GameTooltip_AddInstructionLine(GameTooltip, L.EDIT_MODE_HINT)
	if ns:IsLogging() then
		GameTooltip_AddInstructionLine(GameTooltip, L.MARK_HINT)
	end
	GameTooltip:Show()
end

function BrexUISealBarMixin:OnLeave()
	GameTooltip_Hide()
end

function BrexUISealBarMixin:OnMouseUp(button)
	if button == "RightButton" and IsShiftKeyDown() then
		ns:Mark("seal bar")
	end
end

function M:CreateBar()
	local container = CreateFrame("Frame", "BrexUISealBar", UIParent)
	container:SetFrameStrata("MEDIUM")
	container:SetMovable(true)
	container:Hide()
	self.bar = CreateFrame("Frame", nil, container, "BrexUISealBarTemplate")
	self.bar:Layout()
	self.bar:MatchCastBar()
	ns.EditMode:Register(container, "sealBar", DEFAULT_POINT, L.TITLE)
end
