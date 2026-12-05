local _, ns = ...

local M = ns.Modules:Get("buttons")

-- LibDBIcon's button size, on a tooltip's padding.
local SIZE, GAP, PADDING, COLUMNS = 31, 4, 10, 6
local EMPTY_WIDTH, EMPTY_HEIGHT = 240, 40
local CLOSE_DELAY = 1

local Drawer = {}
M.Drawer = Drawer

-- The centre of slot index, from the drawer's top left.
function Drawer.Slot(index)
	local column, row = (index - 1) % COLUMNS, math.floor((index - 1) / COLUMNS)
	return PADDING + column * (SIZE + GAP) + SIZE / 2, -(PADDING + row * (SIZE + GAP) + SIZE / 2)
end

function Drawer.Size(count)
	if count == 0 then
		return EMPTY_WIDTH, EMPTY_HEIGHT
	end
	local columns, rows = math.min(count, COLUMNS), math.ceil(count / COLUMNS)
	return 2 * PADDING + columns * SIZE + (columns - 1) * GAP, 2 * PADDING + rows * SIZE + (rows - 1) * GAP
end

-- The drawer's point and the opener's, so it opens towards the middle of the screen.
function Drawer.Anchor(x, y, screenWidth, screenHeight)
	local vertical = y > screenHeight / 2 and "TOP" or "BOTTOM"
	if x > screenWidth / 2 then
		return vertical .. "RIGHT", vertical .. "LEFT"
	end
	return vertical .. "LEFT", vertical .. "RIGHT"
end

BrexUIButtonDrawerMixin = {}

-- The Brex UI button, or the minimap when that button is turned off.
local function Opener()
	return BrexUIMinimapButton and BrexUIMinimapButton:IsVisible() and BrexUIMinimapButton or Minimap
end

function BrexUIButtonDrawerMixin:OnShow()
	local opener = Opener()
	local x, y = opener:GetCenter()
	local scale = opener:GetEffectiveScale() / UIParent:GetEffectiveScale()
	x, y = (ns.Plain(x) or 0) * scale, (ns.Plain(y) or 0) * scale
	local point, relativePoint = Drawer.Anchor(x, y, UIParent:GetWidth(), UIParent:GetHeight())
	self:ClearAllPoints()
	self:SetPoint(point, opener, relativePoint)
	self.opener, self.hovered, self.away = opener, false, 0
end

-- Closes a moment after the mouse leaves; opened from /bui, it waits for the mouse first.
function BrexUIButtonDrawerMixin:OnUpdate(elapsed)
	if self:IsMouseOver() or self.opener:IsMouseOver() then
		self.hovered, self.away = true, 0
	elseif self.hovered then
		self.away = self.away + elapsed
		if self.away > CLOSE_DELAY then
			self:Hide()
		end
	end
end
