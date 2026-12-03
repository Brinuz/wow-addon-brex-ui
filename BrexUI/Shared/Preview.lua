local _, ns = ...

-- A module with M:SetPreview(shown) shows sample data while its preview is toggled on
-- (/bui <id> preview) and while Edit Mode is open, so its frames can be placed.
ns.Preview = {}
local Preview = ns.Preview

local toggled = {}
local editMode = false

function Preview:IsShown(M)
	return toggled[M] or editMode
end

local function Apply(M)
	if M.enabled and M.SetPreview then
		ns:Safe(M.SetPreview, M, Preview:IsShown(M))
	end
end

function Preview:Toggle(M)
	toggled[M] = not toggled[M]
	Apply(M)
end

local function SetEditMode(open)
	editMode = open
	for _, M in ipairs(ns.Modules:List()) do
		Apply(M)
	end
end

EventRegistry:RegisterCallback("EditMode.Enter", function()
	SetEditMode(true)
end, Preview)
EventRegistry:RegisterCallback("EditMode.Exit", function()
	SetEditMode(false)
end, Preview)
