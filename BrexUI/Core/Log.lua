local addonName, ns = ...

local L = ns.L

local LOG_MAX = 1000

-- Until the saved variables load, lines are kept here and the setting is unknown.
local lines = {}
local logging = true
local errorsSeen = {}

local function Format(fmt, ...)
	local count = select("#", ...)
	local args = { ... }
	for i = 1, count do
		if ns.IsSecret(args[i]) then
			args[i] = "<secret>"
		end
	end
	local ok, msg = pcall(string.format, fmt, unpack(args, 1, count))
	return ok and msg or fmt
end

local function Append(line)
	table.insert(lines, line)
	for _ = 1, #lines - LOG_MAX do
		table.remove(lines, 1)
	end
end

function ns:Log(tag, fmt, ...)
	if not logging then
		return
	end
	Append(("%s %.1f [%s] %s"):format(date("%H:%M:%S"), GetTime(), tag, Format(fmt, ...)))
end

function ns:IsLogging()
	return logging
end

local function WriteSessionHeader()
	local _, build = GetBuildInfo()
	local _, class = UnitClass("player")
	ns:Log("core", "--- session: %s %s, client %s, %s level %d",
		addonName, ns.VERSION, build, class or "?", UnitLevel("player") or 0)
end

function ns:SetLogging(enabled)
	local turningOn = enabled and not logging
	logging = enabled
	if turningOn then
		WriteSessionHeader()
	end
end

function ns:StartLog(enabled)
	BrexUILog = BrexUILog or {}
	BrexUILog.lines = BrexUILog.lines or {}
	local early = lines
	lines = BrexUILog.lines
	logging = false
	self:SetLogging(enabled)
	if enabled then
		for _, line in ipairs(early) do
			Append(line)
		end
	end
end

local function OnError(err)
	local msg = tostring(err)
	if logging and not errorsSeen[msg] then
		errorsSeen[msg] = true
		ns:Log("error", "%s\n%s", msg, debugstack(2) or "")
	end
	geterrorhandler()(err)
	return err
end

-- One caller's error is logged and shown, and never stops the code that called Safe.
function ns:Safe(fn, ...)
	return xpcall(fn, OnError, ...)
end

function ns:Mark(reason)
	if not logging then
		self:Print(L.MARK_LOG_OFF)
		return
	end
	self:Log("core", "MARK %s", reason or "")
	ns.Modules:Snapshot(function(id, fmt, ...)
		ns:Log(id, fmt, ...)
	end)
	self:Print(L.MARKED)
end

function ns:Debug()
	local modules = ns.Modules:List()
	local enabled = 0
	for _, M in ipairs(modules) do
		if M.enabled then
			enabled = enabled + 1
		end
	end
	self:Print(L.DEBUG_HEADER:format(logging and L.ON or L.OFF, enabled, #modules))
	if enabled == 0 then
		print(L.DEBUG_EMPTY)
	end
	ns.Modules:Snapshot(function(id, fmt, ...)
		print(("[%s] %s"):format(id, Format(fmt, ...)))
	end)
end
