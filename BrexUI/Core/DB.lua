local _, ns = ...

ns.DB = {}
local DB = ns.DB

DB.VERSION = 1

DB.DEFAULTS = {
	general = {
		log = false,
		minimap = { show = true, angle = 225 },
	},
	modules = {},
	layouts = {},
}

-- MIGRATIONS[v] turns a version v - 1 table into version v.
DB.MIGRATIONS = {}

function DB.FillMissing(target, defaults)
	for key, value in pairs(defaults) do
		if target[key] == nil then
			target[key] = type(value) == "table" and CopyTable(value) or value
		elseif type(value) == "table" and type(target[key]) == "table" then
			DB.FillMissing(target[key], value)
		end
	end
	return target
end

-- A table without _version is new, so it starts at the current version. A newer table
-- (an older addon version loaded) keeps its version, so its migrations don't run twice.
function DB.Migrate(db, migrations, version)
	db._version = db._version or version
	for v = db._version + 1, version do
		migrations[v](db)
		db._version = v
	end
end

function DB:Load()
	BrexUIDB = BrexUIDB or {}
	self.Migrate(BrexUIDB, self.MIGRATIONS, self.VERSION)
	ns.db = self.FillMissing(BrexUIDB, self.DEFAULTS)
end
