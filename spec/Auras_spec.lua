local wow = require("spec.stubs.wow")

describe("Auras.StillOn", function()
	local ns, auras, secret, fails

	before_each(function()
		local files = { unpack(wow.CORE) }
		table.insert(files, "Shared/Auras.lua")
		ns = wow.load(files)
		auras, secret, fails = { [7] = { name = "Seal" } }, false, false
		_G.C_Secrets = {
			ShouldUnitAuraInstanceBeSecret = function()
				if fails then error("restricted") end
				return secret
			end,
		}
		_G.C_UnitAuras = {
			GetAuraDataByAuraInstanceID = function(_, id) return auras[id] end,
		}
	end)

	it("says whether the aura is still on", function()
		assert.is_true(ns.Auras.StillOn("player", 7))
		assert.is_false(ns.Auras.StillOn("player", 8))
	end)

	it("can't say when the instance is secret, or asking errors", function()
		secret = true
		assert.is_nil(ns.Auras.StillOn("player", 7))

		secret, fails = false, true
		assert.is_nil(ns.Auras.StillOn("player", 7))
	end)

	it("can't say when the aura data comes back secret", function()
		auras[7] = wow.SECRET
		assert.is_nil(ns.Auras.StillOn("player", 7))
	end)
end)
