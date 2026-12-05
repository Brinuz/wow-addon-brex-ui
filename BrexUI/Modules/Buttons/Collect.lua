local _, ns = ...

local M = ns.Modules:Get("buttons")

local Collect = {}
M.Collect = Collect
M.taken = {}

local LEFT_ALONE = {
	AddonCompartmentFrame = true,
	BrexUIMinimapButton = true,
	ExpansionLandingPageMinimapButton = true,
	GameTimeFrame = true,
	HelpOpenWebTicketButton = true,
	MinimapBackdrop = true,
	QueueStatusButton = true,
}
local CLICK_SCRIPTS = { "OnClick", "OnMouseUp", "OnMouseDown" }

local function Clickable(frame)
	for _, script in ipairs(CLICK_SCRIPTS) do
		if frame:HasScript(script) and frame:GetScript(script) then
			return true
		end
	end
	for _, child in ipairs({ frame:GetChildren() }) do
		if Clickable(child) then
			return true
		end
	end
	return false
end

-- Why the drawer leaves a minimap child alone, or nil to take it. The shape test is HidingBar's.
function Collect.SkipReason(frame, minimapWidth, minimapHeight)
	local name = frame:GetName()
	if not name then
		return "no name"
	end
	if LEFT_ALONE[name] then
		return "Blizzard's or ours"
	end
	-- Questie, GatherMate and TomTom number their map pins.
	if name:match("%d$") and not name:match("^LibDBIcon10_") then
		return "a map pin"
	end
	if frame:IsProtected() then
		return "protected"
	end
	local width, height = ns.Plain(frame:GetWidth()), ns.Plain(frame:GetHeight())
	if not (width and height) or width > minimapWidth / 2 or height > minimapHeight / 2
		or math.max(width, height) <= 16 or math.abs(width - height) >= 5 then
		return "not button-shaped"
	end
	if not Clickable(frame) then
		return "not clickable"
	end
end

local slots = {}
local placing = false

-- The owner moves its button on login, zoning and drags: put it back in its slot.
local function Pin(button)
	if placing or not slots[button] then
		return
	end
	placing = true
	button:ClearAllPoints()
	button:SetPoint("CENTER", M.drawer, "TOPLEFT", M.Drawer.Slot(slots[button]))
	placing = false
end

local Relayout = ns.Debounce(0, function()
	M:Layout()
end)

function M:Take(button)
	button:SetParent(self.drawer)
	button:RegisterForDrag()
	hooksecurefunc(button, "SetPoint", Pin)
	hooksecurefunc(button, "ClearAllPoints", Pin)
	hooksecurefunc(button, "Show", Relayout)
	hooksecurefunc(button, "Hide", Relayout)
	hooksecurefunc(button, "SetShown", Relayout)
	table.insert(self.taken, button)
	self:Log("took %s", button:GetName())
end

-- A button its addon hides leaves no gap.
function M:Layout()
	local shown = 0
	for _, button in ipairs(self.taken) do
		if button:IsShown() then
			shown = shown + 1
			slots[button] = shown
			Pin(button)
		end
	end
	self.drawer:SetSize(self.Drawer.Size(shown))
	self.drawer.Empty:SetShown(shown == 0)
end
