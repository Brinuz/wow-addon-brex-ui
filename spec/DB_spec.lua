local wow = require("spec.stubs.wow")

describe("saved variables", function()
	local ns

	before_each(function()
		ns = wow.load()
	end)

	describe("FillMissing", function()
		it("fills missing keys at every depth and keeps the saved values", function()
			local db = { general = { log = true, minimap = { angle = 90 } } }

			ns.DB.FillMissing(db, ns.DB.DEFAULTS)

			assert.same({
				general = { log = true, minimap = { show = true, angle = 90 } },
				modules = {},
				layouts = {},
			}, db)
		end)

		it("copies default tables instead of sharing them", function()
			local db = ns.DB.FillMissing({}, ns.DB.DEFAULTS)

			db.general.minimap.angle = 10

			assert.equal(225, ns.DB.DEFAULTS.general.minimap.angle)
		end)
	end)

	describe("Migrate", function()
		it("starts a new table at the current version without migrating", function()
			local ran = false
			local db = {}

			ns.DB.Migrate(db, { [2] = function() ran = true end }, 2)

			assert.equal(2, db._version)
			assert.is_false(ran)
		end)

		it("runs each migration after the saved version, in order", function()
			local ran = {}
			local migrations = {}
			for v = 1, 4 do
				migrations[v] = function(db)
					table.insert(ran, v)
					assert.equal(v - 1, db._version)
				end
			end
			local db = { _version = 1 }

			ns.DB.Migrate(db, migrations, 4)

			assert.same({ 2, 3, 4 }, ran)
			assert.equal(4, db._version)
		end)

		it("keeps a newer table's version when an older addon version loads it", function()
			local db = { _version = 3 }

			ns.DB.Migrate(db, {}, 1)

			assert.equal(3, db._version)
		end)
	end)

	it("loads BrexUIDB at version 1 with the defaults", function()
		ns.DB:Load()

		assert.equal(BrexUIDB, ns.db)
		assert.equal(1, ns.db._version)
		assert.is_false(ns.db.general.log)
		assert.is_true(ns.db.general.minimap.show)
	end)
end)
