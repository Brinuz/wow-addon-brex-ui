local _, ns = ...

local L = ns.L

ns.Modules = {}
local Modules = ns.Modules

local byId, order = {}, {}

local ModuleMixin = {}

function ModuleMixin:Log(fmt, ...)
	ns:Log(self.id, fmt, ...)
end

function ModuleMixin:On(event, fn, unit)
	assert(self.enabled, "M:On is for enabled modules, from OnEnable on")
	ns:On(event, fn, unit)
end

-- A module outside the registry; the in-game tests drive one through the lifecycle below.
function Modules.Create(id, info)
	local M = Mixin({
		id = id,
		title = info.title,
		defaults = info.defaults or {},
		actions = info.actions or {},
		actionNames = {},
		default = info.default,
		enabled = false,
	}, ModuleMixin)
	assert(not M.default or M.actions[M.default], "default action not found: " .. tostring(M.default))
	for name in pairs(M.actions) do
		table.insert(M.actionNames, name)
	end
	table.sort(M.actionNames)
	return M
end

function ns:NewModule(id, info)
	assert(not byId[id], "module already registered: " .. id)
	assert(not ns.Slash.IsSuiteCommand(id), "module id is a /bui command: " .. id)
	local M = Modules.Create(id, info)
	byId[id] = M
	table.insert(order, M)
	return M
end

function Modules:Get(id)
	return byId[id]
end

function Modules:List()
	return order
end

function Modules:InitializeModule(M, db)
	M.db = ns.DB.FillMissing(db.modules[M.id] or {}, M.defaults)
	if M.db.enabled == nil then
		M.db.enabled = true
	end
	db.modules[M.id] = M.db
	if M.OnInitialize then
		ns:Safe(M.OnInitialize, M)
	end
end

function Modules:EnableModule(M)
	if not M.db.enabled then
		return
	end
	M.enabled = true
	if M.OnEnable then
		ns:Safe(M.OnEnable, M)
	end
end

-- After the saved variables load. Every module initializes, on or off, so its settings page exists.
function Modules:Initialize(db)
	for _, M in ipairs(order) do
		self:InitializeModule(M, db)
	end
end

function Modules:Enable()
	for _, M in ipairs(order) do
		self:EnableModule(M)
	end
end

function Modules:Snapshot(write)
	for _, M in ipairs(order) do
		if M.enabled and M.Snapshot then
			ns:Safe(M.Snapshot, M, function(fmt, ...)
				write(M.id, fmt, ...)
			end)
		end
	end
end

-- Hooks can't be undone, so a module only turns on or off with a reload.
StaticPopupDialogs.BREXUI_RELOAD = {
	text = L.RELOAD_TO_APPLY,
	button1 = RELOADUI,
	button2 = CANCEL,
	OnAccept = function()
		ReloadUI()
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

function Modules:AskReload()
	StaticPopup_Show("BREXUI_RELOAD")
end
