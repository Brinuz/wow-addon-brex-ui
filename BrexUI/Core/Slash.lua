local _, ns = ...

local L = ns.L

ns.Slash = {}
local Slash = ns.Slash

local function RunTests()
	local loaded = C_AddOns.LoadAddOn("BrexUI_Tests")
	if loaded and BrexUI_RunTests then
		BrexUI_RunTests(ns)
	else
		ns:Print(L.TESTS_MISSING)
	end
end

local SUITE = {
	{ name = "help", help = L.HELP_HELP, run = function() Slash.PrintHelp() end },
	{ name = "mark", help = L.HELP_MARK, run = function(args) ns:Mark(args) end },
	{ name = "debug", help = L.HELP_DEBUG, run = function() ns:Debug() end },
	{ name = "test", help = L.HELP_TEST, run = RunTests },
}

local suiteByName = {}
for _, command in ipairs(SUITE) do
	suiteByName[command.name] = command
end

function Slash.IsSuiteCommand(name)
	return suiteByName[name] ~= nil
end

function Slash.Split(text)
	local word, rest = text:match("^%s*(%S*)%s*(.-)%s*$")
	return word:lower(), rest
end

function Slash.PrintHelp()
	ns:Print(L.HELP_TITLE)
	print(L.HELP_LINE:format(ns.SLASH, "", L.HELP_SETTINGS))
	for _, command in ipairs(SUITE) do
		print(L.HELP_LINE:format(ns.SLASH, command.name, command.help))
	end
	for _, M in ipairs(ns.Modules:List()) do
		if M.default then
			print(L.HELP_LINE:format(ns.SLASH, M.id, M.actions[M.default].help))
		end
		for _, name in ipairs(M.actionNames) do
			print(L.HELP_LINE:format(ns.SLASH, M.id .. " " .. name, M.actions[name].help))
		end
	end
end

function Slash.Run(msg)
	local command, args = Slash.Split(msg or "")
	if command == "" then
		ns:OpenSettings()
		return
	end
	local suite = suiteByName[command]
	if suite then
		suite.run(args)
		return
	end
	local M = ns.Modules:Get(command)
	local actionName, rest = Slash.Split(args)
	if actionName == "" and M then
		actionName = M.default
	end
	local action = M and actionName and M.actions[actionName]
	if not action then
		Slash.PrintHelp()
	elseif not M.enabled then
		ns:Print(L.MODULE_DISABLED:format(M.title))
	else
		ns:Safe(action.fn, M, rest)
	end
end

SLASH_BRUI1 = ns.SLASH
SlashCmdList.BRUI = Slash.Run
