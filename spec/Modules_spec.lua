local wow = require("spec.stubs.wow")

describe("module registry", function()
	local ns, db, calls

	local function Fake(id, enabled)
		local M = ns:NewModule(id, { title = id:upper(), defaults = { bar = true } })
		function M:OnInitialize()
			table.insert(calls, id .. ":init")
		end
		function M:OnEnable()
			table.insert(calls, id .. ":enable")
		end
		if enabled ~= nil then
			db.modules[id] = { enabled = enabled }
		end
		return M
	end

	before_each(function()
		ns = wow.load()
		db = { modules = {} }
		calls = {}
	end)

	it("initializes every module with its defaults, then enables only the enabled ones", function()
		local on = Fake("seals")
		local off = Fake("buffs", false)

		ns.Modules:Initialize(db)
		ns.Modules:Enable()

		assert.same({ "seals:init", "buffs:init", "seals:enable" }, calls)
		assert.same({ bar = true, enabled = true }, on.db)
		assert.equal(db.modules.seals, on.db)
		assert.is_true(on.enabled)
		assert.is_false(off.enabled)
	end)

	it("keeps saved values over the defaults", function()
		db.modules.seals = { bar = false }
		local M = Fake("seals")

		ns.Modules:Initialize(db)

		assert.is_false(M.db.bar)
	end)

	it("isolates one module's error from the others", function()
		local broken = Fake("seals")
		function broken:OnEnable()
			error("boom")
		end
		Fake("buffs")

		ns.Modules:Initialize(db)
		ns.Modules:Enable()

		assert.same({ "seals:init", "buffs:init", "buffs:enable" }, calls)
		assert.equal(1, #wow.errors)
	end)

	it("only lets an enabled module register events", function()
		local M = Fake("seals", false)
		ns.Modules:Initialize(db)

		assert.has_error(function()
			M:On("PLAYER_LOGIN", function() end)
		end)
	end)

	it("rejects a duplicate id and an id taken by a /bui command", function()
		Fake("seals")

		assert.has_error(function() ns:NewModule("seals", {}) end)
		assert.has_error(function() ns:NewModule("mark", {}) end)
	end)

	it("tags a module's log lines with its id", function()
		local M = Fake("seals")
		ns:StartLog(true)

		M:Log("bar %s", "shown")

		assert.matches("%[seals%] bar shown$", BrexUILog.lines[#BrexUILog.lines])
	end)

	it("collects snapshots from enabled modules only", function()
		for _, id in ipairs({ "seals", "buffs" }) do
			local M = Fake(id, id == "seals")
			function M:Snapshot(add)
				add("state %d", 1)
			end
		end
		ns.Modules:Initialize(db)
		ns.Modules:Enable()

		local written = {}
		ns.Modules:Snapshot(function(id, fmt, ...)
			table.insert(written, id .. " " .. fmt:format(...))
		end)

		assert.same({ "seals state 1" }, written)
	end)

	it("asks for a reload to turn a module on or off", function()
		ns.Modules:AskReload()

		assert.same({ "BREXUI_RELOAD" }, wow.popups)
		assert.equal("Reload UI", StaticPopupDialogs.BREXUI_RELOAD.button1)
	end)
end)
