-- Thin stand-ins for the WoW API at the addon's boundary, and a loader that
-- runs addon files the way the client does: each gets (addonName, ns) as `...`.
local wow = {}

local nativeXpcall = xpcall

wow.SECRET = setmetatable({}, {
	__tostring = function()
		error("secret value used as a string")
	end,
})

local function NewFrame()
	local frame = { events = {}, scripts = {} }
	function frame:RegisterEvent(event)
		self.events[event] = true
	end
	function frame:RegisterUnitEvent(event, unit)
		self.events[event] = unit
	end
	function frame:UnregisterEvent(event)
		self.events[event] = nil
	end
	function frame:SetScript(name, fn)
		self.scripts[name] = fn
	end
	table.insert(wow.frames, frame)
	return frame
end

function wow.fire(event, ...)
	for _, frame in ipairs(wow.frames) do
		local registered = frame.events[event]
		if registered == true or (registered and registered == ...) then
			frame.scripts.OnEvent(frame, event, ...)
		end
	end
end

local function DeepCopy(t)
	local copy = {}
	for k, v in pairs(t) do
		copy[k] = type(v) == "table" and DeepCopy(v) or v
	end
	return copy
end

function wow.reset()
	wow.frames = {}
	wow.printed = {}
	wow.errors = {}
	wow.popups = {}
	wow.time = 100
	wow.addons = {}

	_G.print = function(...)
		local parts = {}
		for i = 1, select("#", ...) do
			parts[i] = tostring((select(i, ...)))
		end
		table.insert(wow.printed, table.concat(parts, " "))
	end
	-- WoW's xpcall passes extra arguments to the function; Lua 5.1's doesn't.
	_G.xpcall = function(fn, handler, ...)
		local count, args = select("#", ...), { ... }
		return nativeXpcall(function()
			return fn(unpack(args, 1, count))
		end, handler)
	end
	_G.geterrorhandler = function()
		return function(err)
			table.insert(wow.errors, err)
		end
	end
	_G.debugstack = function()
		return "stack"
	end
	_G.issecretvalue = function(v)
		return v == wow.SECRET
	end
	_G.date = os.date
	_G.GetTime = function()
		return wow.time
	end
	_G.GetBuildInfo = function()
		return "1.60.1", "70888"
	end
	_G.UnitClass = function()
		return "Paladin", "PALADIN"
	end
	_G.UnitLevel = function()
		return 60
	end
	wow.player = "Brex"
	_G.UnitName = function()
		return wow.player
	end
	_G.GetNormalizedRealmName = function()
		return "Realm"
	end
	wow.editModeLayouts = {}
	_G.C_EditMode = {
		GetLayouts = function()
			return { layouts = wow.editModeLayouts, activeLayout = 1 }
		end,
	}
	_G.Enum = { EditModeLayoutType = { Preset = 0, Account = 1, Character = 2 } }
	_G.CreateFrame = NewFrame
	_G.wipe = function(t)
		for k in pairs(t) do
			t[k] = nil
		end
		return t
	end
	_G.CopyTable = DeepCopy
	_G.Mixin = function(object, ...)
		for i = 1, select("#", ...) do
			for k, v in pairs((select(i, ...))) do
				object[k] = v
			end
		end
		return object
	end
	_G.CreateFromMixins = function(...)
		return Mixin({}, ...)
	end
	_G.CallbackRegistryMixin = {
		OnLoad = function() end,
		SetUndefinedEventsAllowed = function() end,
	}
	_G.NORMAL_FONT_COLOR = {
		WrapTextInColorCode = function(_, text)
			return text
		end,
	}
	_G.C_AddOns = {
		GetAddOnMetadata = function()
			return "0.1.0"
		end,
		DoesAddOnExist = function(name)
			return wow.addons[name] ~= nil
		end,
		GetAddOnEnableState = function(name)
			return wow.addons[name] or 0
		end,
		LoadAddOn = function(name)
			return wow.addons[name] ~= nil and wow.addons[name] > 0
		end,
	}
	_G.RELOADUI = "Reload UI"
	_G.CANCEL = "Cancel"
	_G.StaticPopupDialogs = {}
	_G.StaticPopup_Show = function(which)
		table.insert(wow.popups, which)
	end
	_G.SlashCmdList = {}
	_G.C_Secrets = nil
	wow.inCombat = false
	_G.InCombatLockdown = function()
		return wow.inCombat
	end
	wow.timers = {}
	_G.C_Timer = {
		NewTimer = function(delay, fn)
			local timer = { delay = delay, fn = fn }
			function timer:Cancel()
				self.cancelled = true
			end
			table.insert(wow.timers, timer)
			return timer
		end,
	}
	wow.registryCallbacks = {}
	_G.EventRegistry = {
		RegisterCallback = function(_, event, fn)
			wow.registryCallbacks[event] = fn
		end,
	}
	_G.BrexUIDB = nil
	_G.BrexUILog = nil
	_G.BrexUI_RunTests = nil
end

wow.CORE = {
	"Core/Namespace.lua",
	"Shared/Secret.lua",
	"Core/Log.lua",
	"Core/Events.lua",
	"Core/Callbacks.lua",
	"Core/DB.lua",
	"Core/Modules.lua",
	"Core/Slash.lua",
	"Core/OldAddons.lua",
}

-- Resets the stubs and loads the given files (the core by default) into ns, a new namespace by default.
function wow.load(files, ns)
	wow.reset()
	return wow.run(files, ns)
end

-- Loads the files without resetting, for specs that stub more of the API first.
function wow.run(files, ns)
	ns = ns or {}
	for _, file in ipairs(files or wow.CORE) do
		local chunk = assert(loadfile("BrexUI/" .. file))
		chunk("BrexUI", ns)
	end
	return ns
end

function wow.printedText()
	return table.concat(wow.printed, "\n")
end

return wow
