local wow = require("spec.stubs.wow")

describe("log", function()
	local ns

	before_each(function()
		ns = wow.load()
	end)

	local function lines()
		return BrexUILog.lines
	end

	it("does nothing while off, not even read the clock", function()
		ns:StartLog(false)
		local clockRead = false
		_G.GetTime = function()
			clockRead = true
			return 0
		end

		ns:Log("core", "hello %s", "there")

		assert.same({}, lines())
		assert.is_false(clockRead)
	end)

	it("writes the session header first, then the lines from before the saved variables loaded", function()
		ns:Log("core", "early %d", 1)

		ns:StartLog(true)
		ns:Log("seals", "later")

		assert.equal(3, #lines())
		assert.matches("%[core%] %-%-%- session: BrexUI 0%.1%.0, client 70888, PALADIN level 60$", lines()[1])
		assert.matches("%[core%] early 1$", lines()[2])
		assert.matches("^%d%d:%d%d:%d%d 100%.0 %[seals%] later$", lines()[3])
	end)

	it("drops the early lines when logging is off", function()
		ns:Log("core", "early")

		ns:StartLog(false)

		assert.same({}, lines())
	end)

	it("keeps the last 1000 lines", function()
		ns:StartLog(true)
		for i = 1, 1005 do
			ns:Log("core", "line %d", i)
		end

		assert.equal(1000, #lines())
		assert.matches("line 6$", lines()[1])
		assert.matches("line 1005$", lines()[1000])
	end)

	it("logs a secret value as <secret>", function()
		ns:StartLog(true)

		ns:Log("core", "text %s", wow.SECRET)

		assert.matches("text <secret>$", lines()[#lines()])
	end)

	it("writes the session header again when logging is turned on", function()
		ns:StartLog(false)

		ns:SetLogging(true)

		assert.equal(1, #lines())
		assert.matches("session:", lines()[1])
	end)

	describe("Safe", function()
		it("logs each distinct error once and always passes it to the game", function()
			ns:StartLog(true)
			local function fail()
				error("boom", 0)
			end

			ns:Safe(fail)
			ns:Safe(fail)

			local errorLines = 0
			for _, line in ipairs(lines()) do
				if line:find("[error] boom", 1, true) then
					errorLines = errorLines + 1
				end
			end
			assert.equal(1, errorLines)
			assert.equal(2, #wow.errors)
		end)

		it("passes arguments and returns the results", function()
			assert.same({ true, 5 }, { ns:Safe(function(a, b) return a + b end, 2, 3) })
		end)
	end)

	describe("Mark", function()
		it("writes MARK and each enabled module's snapshot, tagged with its id", function()
			local M = ns:NewModule("seals", { title = "Seals" })
			function M:Snapshot(add)
				add("seal %s", "Righteousness")
			end
			ns.Modules:Initialize({ modules = {} })
			ns.Modules:Enable()
			ns:StartLog(true)

			ns:Mark("pull")

			assert.matches("%[core%] MARK pull$", lines()[#lines() - 1])
			assert.matches("%[seals%] seal Righteousness$", lines()[#lines()])
			assert.matches("Noted in the log", wow.printedText())
		end)

		it("says logging is off instead of marking", function()
			ns:StartLog(false)

			ns:Mark()

			assert.same({}, lines())
			assert.matches("Logging is off", wow.printedText())
		end)
	end)
end)
