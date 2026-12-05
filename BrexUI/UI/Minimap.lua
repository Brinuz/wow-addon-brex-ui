-- The suite's minimap button, built by hand from Blizzard's minimap art and laid out
-- like every LibDBIcon button on this client (31x31, ring 50, backing 24, icon 18).
local _, ns = ...

local L = ns.L

ns.Minimap = {}

local ICON_FILE = "Interface\\AddOns\\BrexUI\\Media\\Icon"
local BORDER_FILE = "Interface\\Minimap\\MiniMap-TrackingBorder"
local BACKGROUND_FILE = "Interface\\Minimap\\UI-Minimap-Background"
local HIGHLIGHT_FILE = "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight"
local RADIUS_PADDING = 5
local CORNER_INSET = 10

local button

local function Saved()
	return ns.db.general.minimap
end

-- Round by default; minimap skin addons report a square map through the global GetMinimapShape.
local function Place(angle)
	local radians = math.rad(angle)
	local x, y = math.cos(radians), math.sin(radians)
	local halfWidth = Minimap:GetWidth() / 2 + RADIUS_PADDING
	local halfHeight = Minimap:GetHeight() / 2 + RADIUS_PADDING
	if type(GetMinimapShape) == "function" and GetMinimapShape() == "SQUARE" then
		local reachX = math.sqrt(2 * halfWidth * halfWidth) - CORNER_INSET
		local reachY = math.sqrt(2 * halfHeight * halfHeight) - CORNER_INSET
		x = math.max(-halfWidth, math.min(x * reachX, halfWidth))
		y = math.max(-halfHeight, math.min(y * reachY, halfHeight))
	else
		x, y = x * halfWidth, y * halfHeight
	end
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

-- The cursor is in unscaled pixels; the minimap's centre is in its own scale.
local function FollowCursor(self)
	local centerX, centerY = Minimap:GetCenter()
	local scale = ns.Plain(Minimap:GetEffectiveScale())
	centerX, centerY = ns.Plain(centerX), ns.Plain(centerY)
	if not (centerX and centerY and scale) then
		return
	end
	local cursorX, cursorY = GetCursorPosition()
	cursorX, cursorY = cursorX / scale, cursorY / scale
	self.dragAngle = math.deg(math.atan2(cursorY - centerY, cursorX - centerX)) % 360
	Place(self.dragAngle)
end

local function Press(self)
	if not self.isDown then
		self.isDown = true
		self.Icon:AdjustPointsOffset(1, -1)
	end
end

local function Release(self)
	if self.isDown then
		self.isDown = false
		self.Icon:AdjustPointsOffset(-1, 1)
	end
end

local function StartDrag(self)
	self.dragging = true
	self.dragAngle = Saved().angle
	self:LockHighlight()
	GameTooltip_Hide()
	self:SetScript("OnUpdate", FollowCursor)
end

local function StopDrag(self)
	self:SetScript("OnUpdate", nil)
	self:UnlockHighlight()
	self.dragging = false
	Saved().angle = self.dragAngle
	Place(self.dragAngle)
end

local function MenuItems()
	local items = {}
	for _, M in ipairs(ns.Modules:List()) do
		if M.enabled then
			for _, name in ipairs(M.actionNames) do
				local action = M.actions[name]
				if action.menu then
					table.insert(items, { module = M, action = action })
				end
			end
		end
	end
	return items
end

-- A module that took left-click: { fn = fn(button), tooltip = line }.
local leftClick

function ns.Minimap:SetLeftClick(fn, tooltip)
	leftClick = { fn = fn, tooltip = tooltip }
end

function ns.Minimap.ClickAction(mouseButton, moduleTookLeftClick, hasActions)
	if mouseButton == "LeftButton" then
		if moduleTookLeftClick then
			return "module"
		end
		return hasActions and "menu" or "settings"
	end
	if moduleTookLeftClick and hasActions then
		return "menu"
	end
	return "settings"
end

local function OpenMenu(self, items)
	MenuUtil.CreateContextMenu(self, function(_, root)
		root:CreateTitle(ns.TITLE)
		for _, item in ipairs(items) do
			root:CreateButton(("%s: %s"):format(item.module.title, item.action.help), function()
				ns:Safe(item.action.fn, item.module, "")
			end)
		end
		root:CreateButton(SETTINGS, function()
			ns:OpenSettings()
		end)
	end)
end

local function OnClick(self, mouseButton)
	local items = MenuItems()
	local action = ns.Minimap.ClickAction(mouseButton, leftClick ~= nil, #items > 0)
	if action == "module" then
		ns:Safe(leftClick.fn, self)
	elseif action == "menu" then
		OpenMenu(self, items)
	else
		ns:OpenSettings()
	end
end

local function OnEnter(self)
	if self.dragging then
		return
	end
	local hasActions = #MenuItems() > 0
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip_SetTitle(GameTooltip, ns.TITLE)
	if leftClick then
		GameTooltip_AddNormalLine(GameTooltip, leftClick.tooltip)
		GameTooltip_AddNormalLine(GameTooltip, hasActions and L.MINIMAP_RIGHT_CLICK_MENU or L.MINIMAP_RIGHT_CLICK)
	else
		GameTooltip_AddNormalLine(GameTooltip, hasActions and L.MINIMAP_LEFT_CLICK_MENU or L.MINIMAP_LEFT_CLICK_SETTINGS)
		GameTooltip_AddNormalLine(GameTooltip, L.MINIMAP_RIGHT_CLICK)
	end
	GameTooltip_AddNormalLine(GameTooltip, L.MINIMAP_DRAG)
	GameTooltip:Show()
end

function ns.Minimap:Create()
	button = CreateFrame("Button", "BrexUIMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFixedFrameStrata(true)
	button:SetFrameLevel(8)
	button:SetFixedFrameLevel(true)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture(HIGHLIGHT_FILE)

	button.Background = button:CreateTexture(nil, "BACKGROUND")
	button.Background:SetTexture(BACKGROUND_FILE)
	button.Background:SetSize(24, 24)
	button.Background:SetPoint("CENTER")

	button.Icon = button:CreateTexture(nil, "ARTWORK")
	button.Icon:SetTexture(ICON_FILE)
	button.Icon:SetSize(18, 18)
	button.Icon:SetPoint("CENTER")

	button.Border = button:CreateTexture(nil, "OVERLAY")
	button.Border:SetTexture(BORDER_FILE)
	button.Border:SetSize(50, 50)
	button.Border:SetPoint("TOPLEFT")

	button:SetScript("OnClick", OnClick)
	button:SetScript("OnMouseDown", Press)
	button:SetScript("OnMouseUp", Release)
	button:SetScript("OnHide", Release)
	button:SetScript("OnEnter", OnEnter)
	button:SetScript("OnLeave", GameTooltip_Hide)

	button:SetScript("OnDragStart", StartDrag)
	button:SetScript("OnDragStop", StopDrag)

	Place(Saved().angle)
	self:Apply()
end

function ns.Minimap:Apply()
	button:SetShown(Saved().show)
end
