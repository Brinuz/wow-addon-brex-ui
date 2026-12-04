local wow = require("spec.stubs.wow")

describe("/bui", function()
	local ns, received, settingsOpened

	before_each(function()
		ns = wow.load()
		settingsOpened = 0
		function ns:OpenSettings()
			settingsOpened = settingsOpened + 1
		end
		received = nil
		ns:NewModule("seals", {
			title = "Seal Timer",
			actions = {
				preview = { help = "Toggle the preview", fn = function(M, args) received = { M.id, args } end },
				reset = { help = "Reset the position", fn = function() end },
			},
		})
		ns.Modules:Initialize({ modules = {} })
		ns.Modules:Enable()
	end)

	local function run(msg)
		SlashCmdList.BRUI(msg)
	end

	it("is the only slash command", function()
		assert.equal("/bui", SLASH_BRUI1)
		assert.same({ "BRUI" }, (function()
			local names = {}
			for name in pairs(SlashCmdList) do table.insert(names, name) end
			return names
		end)())
	end)

	it("opens the settings with no arguments", function()
		run("  ")

		assert.equal(1, settingsOpened)
	end)

	it("routes a module action with the rest of the line, ignoring the case of the names", function()
		run("Seals PREVIEW  Fast Mode ")

		assert.same({ "seals", "Fast Mode" }, received)
	end)

	it("lists the suite commands and each module's actions in help", function()
		run("help")

		local text = wow.printedText()
		for _, line in ipairs({
			"/bui  - Open the settings",
			"/bui mark - ",
			"/bui debug - ",
			"/bui test - ",
			"/bui seals preview - Toggle the preview",
			"/bui seals reset - Reset the position",
		}) do
			assert.is_truthy(text:find(line, 1, true), line)
		end
	end)

	it("prints help for an unknown module or action", function()
		run("nonsense")
		run("seals nonsense")

		local helps = select(2, wow.printedText():gsub("commands:", ""))
		assert.equal(2, helps)
		assert.is_nil(received)
	end)

	it("runs a module's default action when none is given, and lists it in help", function()
		local toggled = 0
		ns:NewModule("rolls", {
			title = "Let It Roll",
			default = "window",
			actions = { window = { help = "Open or close the window", fn = function() toggled = toggled + 1 end } },
		})
		ns.Modules:Initialize({ modules = {} })
		ns.Modules:Enable()

		run("rolls")
		run("help")

		assert.equal(1, toggled)
		assert.is_truthy(wow.printedText():find("/bui rolls - Open or close the window", 1, true))
	end)

	it("prints help for a module with no default action and none given", function()
		run("seals")

		assert.is_nil(received)
		assert.matches("commands:", wow.printedText())
	end)

	it("rejects a default action the module doesn't have", function()
		assert.has_error(function()
			ns:NewModule("broken", { title = "Broken", default = "nope", actions = {} })
		end)
	end)

	it("says a turned-off module is off instead of running its action", function()
		ns.Modules:Get("seals").enabled = false

		run("seals preview")

		assert.is_nil(received)
		assert.matches("Seal Timer is turned off", wow.printedText())
	end)

	it("passes the rest of the line to mark as the reason", function()
		ns:StartLog(true)

		run("mark boss pulled")

		assert.matches("MARK boss pulled$", BrexUILog.lines[#BrexUILog.lines])
	end)

	describe("test", function()
		it("says the tests addon is dev only when it can't load", function()
			run("test")

			assert.matches("dev%-only addon", wow.printedText())
		end)

		it("loads the tests addon and runs it with the namespace", function()
			wow.addons.BrexUI_Tests = 2
			local ranWith
			_G.BrexUI_RunTests = function(core) ranWith = core end

			run("test")

			assert.equal(ns, ranWith)
		end)
	end)
end)
