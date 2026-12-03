local wow = require("spec.stubs.wow")

describe("events", function()
	local ns

	before_each(function()
		ns = wow.load()
	end)

	it("passes the event's arguments to every handler, in order", function()
		local calls = {}
		ns:On("PLAYER_LOGIN", function(...) table.insert(calls, { "a", ... }) end)
		ns:On("PLAYER_LOGIN", function(...) table.insert(calls, { "b", ... }) end)

		wow.fire("PLAYER_LOGIN", 1, 2)

		assert.same({ { "a", 1, 2 }, { "b", 1, 2 } }, calls)
	end)

	it("delivers a unit event only for its unit", function()
		local units = {}
		ns:On("UNIT_AURA", function(unit) table.insert(units, unit) end, "player")

		wow.fire("UNIT_AURA", "target")
		wow.fire("UNIT_AURA", "player")

		assert.same({ "player" }, units)
	end)

	it("lets a handler unregister itself without skipping the next one", function()
		local calls = 0
		local function once()
			calls = calls + 1
			ns:Off("PLAYER_LOGIN", once)
		end
		local other = 0
		ns:On("PLAYER_LOGIN", once)
		ns:On("PLAYER_LOGIN", function() other = other + 1 end)

		wow.fire("PLAYER_LOGIN")
		wow.fire("PLAYER_LOGIN")

		assert.equal(1, calls)
		assert.equal(2, other)
	end)

	it("unregisters the event when its last handler goes", function()
		local function handler() end
		ns:On("PLAYER_LOGIN", handler)
		ns:Off("PLAYER_LOGIN", handler)

		for _, frame in ipairs(wow.frames) do
			assert.is_nil(frame.events.PLAYER_LOGIN)
		end
	end)

	it("keeps calling handlers after one errors, and reports the error", function()
		local reached = false
		ns:On("PLAYER_LOGIN", function() error("boom") end)
		ns:On("PLAYER_LOGIN", function() reached = true end)

		wow.fire("PLAYER_LOGIN")

		assert.is_true(reached)
		assert.equal(1, #wow.errors)
	end)
end)
