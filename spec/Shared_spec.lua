local wow = require("spec.stubs.wow")

local SHARED = { "Shared/Combat.lua", "Shared/Timer.lua", "Shared/Preview.lua" }

describe("shared services", function()
	local ns

	before_each(function()
		local files = {}
		for _, file in ipairs(wow.CORE) do
			table.insert(files, file)
		end
		for _, file in ipairs(SHARED) do
			table.insert(files, file)
		end
		ns = wow.load(files)
	end)

	describe("RunOutOfCombat", function()
		it("runs right away out of combat", function()
			local ran = false

			ns:RunOutOfCombat(function() ran = true end)

			assert.is_true(ran)
		end)

		it("waits for the end of combat, then runs each queued call once", function()
			local ran = {}
			wow.inCombat = true
			ns:RunOutOfCombat(function() table.insert(ran, 1) end)
			ns:RunOutOfCombat(function() table.insert(ran, 2) end)
			assert.same({}, ran)

			wow.inCombat = false
			wow.fire("PLAYER_REGEN_ENABLED")
			wow.fire("PLAYER_REGEN_ENABLED")

			assert.same({ 1, 2 }, ran)
		end)

		it("keeps the rest queued when combat starts again mid-flush", function()
			local ran = {}
			wow.inCombat = true
			ns:RunOutOfCombat(function()
				table.insert(ran, 1)
				wow.inCombat = true
			end)
			ns:RunOutOfCombat(function() table.insert(ran, 2) end)

			wow.inCombat = false
			wow.fire("PLAYER_REGEN_ENABLED")
			assert.same({ 1 }, ran)

			wow.inCombat = false
			wow.fire("PLAYER_REGEN_ENABLED")
			assert.same({ 1, 2 }, ran)
		end)
	end)

	describe("Debounce", function()
		it("cancels the pending run on each call, keeping only the last", function()
			local runs = 0
			local debounced = ns.Debounce(0.2, function() runs = runs + 1 end)

			debounced()
			debounced()

			assert.is_true(wow.timers[1].cancelled)
			assert.is_nil(wow.timers[2].cancelled)
			wow.timers[2].fn()
			assert.equal(1, runs)
		end)
	end)

	describe("Preview", function()
		local shown

		before_each(function()
			shown = {}
			local M = ns:NewModule("seals", { title = "Seals" })
			function M:SetPreview(on)
				table.insert(shown, on)
			end
			ns.Modules:Initialize({ modules = {} })
			ns.Modules:Enable()
		end)

		it("toggles a module's preview", function()
			local M = ns.Modules:Get("seals")

			ns.Preview:Toggle(M)
			ns.Preview:Toggle(M)

			assert.same({ true, false }, shown)
		end)

		it("shows every module's preview while Edit Mode is open", function()
			wow.registryCallbacks["EditMode.Enter"]()
			wow.registryCallbacks["EditMode.Exit"]()

			assert.same({ true, false }, shown)
		end)

		it("keeps a toggled preview on when Edit Mode closes", function()
			ns.Preview:Toggle(ns.Modules:Get("seals"))
			wow.registryCallbacks["EditMode.Enter"]()
			wow.registryCallbacks["EditMode.Exit"]()

			assert.same({ true, true, true }, shown)
		end)
	end)
end)
