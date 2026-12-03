local wow = require("spec.stubs.wow")

describe("old addons warning", function()
	it("names each old addon that is still enabled, once", function()
		local ns = wow.load()
		wow.addons = { MyAuras = 2, LetItRoll = 0 }

		ns:WarnOldAddons()

		assert.equal(1, #wow.printed)
		assert.matches("MyAuras is enabled%. A Brex UI module will replace it", wow.printed[1])
	end)
end)
