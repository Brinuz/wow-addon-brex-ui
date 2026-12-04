local wow = require("spec.stubs.wow")

local function FakeLibEditMode()
	local lib = { callbacks = {}, positionCallbacks = {}, active = "Modern" }
	function lib:RegisterCallback(event, fn)
		self.callbacks[event] = fn
	end
	function lib:AddFrame(frame, fn)
		self.positionCallbacks[frame] = fn
	end
	function lib:AddFrameSettings() end
	function lib:GetActiveLayoutName()
		return self.active
	end
	return lib
end

local function FakeFrame()
	local frame = {}
	function frame:ClearAllPoints()
		self.point = nil
	end
	function frame:SetPoint(point, x, y)
		self.point = { point = point, x = x, y = y }
	end
	function frame:SetClampedToScreen(clamped)
		self.clamped = clamped
	end
	function frame:IsProtected()
		return self.protected or false
	end
	return frame
end

describe("Edit Mode wrapper", function()
	local DEFAULT = { point = "CENTER", x = 0, y = -150 }
	local ns, lib, frame

	before_each(function()
		lib = FakeLibEditMode()
		local files = { unpack(wow.CORE) }
		table.insert(files, "Shared/Combat.lua")
		table.insert(files, "Shared/EditMode.lua")
		ns = wow.load(files, { LibEditMode = lib })
		ns.DB:Load()
		frame = FakeFrame()
	end)

	local function at(point, x, y)
		return { point = point, x = x, y = y }
	end

	it("places a new frame at its default, clamped to the screen", function()
		ns.EditMode:Register(frame, "bar", DEFAULT, "Bar")

		assert.same(DEFAULT, frame.point)
		assert.is_true(frame.clamped)
	end)

	it("places a frame where the active layout saved it", function()
		ns.db.layouts.Modern = { bar = at("TOP", 5, -5) }

		ns.EditMode:Register(frame, "bar", DEFAULT, "Bar")

		assert.same(at("TOP", 5, -5), frame.point)
	end)

	it("saves a moved frame under its layout", function()
		ns.EditMode:Register(frame, "bar", DEFAULT, "Bar")

		lib.positionCallbacks[frame](frame, "Modern", "LEFT", 10, 20)

		assert.same({ bar = at("LEFT", 10, 20) }, ns.db.layouts.Modern)
	end)

	it("moves the frames when the layout changes", function()
		ns.db.layouts.Classic = { bar = at("RIGHT", 1, 2) }
		ns.EditMode:Register(frame, "bar", DEFAULT, "Bar")

		lib.callbacks.layout("Classic")
		assert.same(at("RIGHT", 1, 2), frame.point)

		lib.callbacks.layout("Empty")
		assert.same(DEFAULT, frame.point)
	end)

	describe("a new layout", function()
		before_each(function()
			ns.db.layouts.Modern = { bar = at("TOP", 5, -5) }
			ns.db.layouts.Classic = { bar = at("RIGHT", 1, 2) }
		end)

		it("copies the positions of the layout it was copied from", function()
			lib.callbacks.create("Copy", 3, "Classic")

			assert.same({ bar = at("RIGHT", 1, 2) }, ns.db.layouts.Copy)
			assert.are_not.equal(ns.db.layouts.Classic, ns.db.layouts.Copy)
		end)

		it("copies the active layout when no source is given", function()
			lib.callbacks.create("Copy", 3, nil)

			assert.same({ bar = at("TOP", 5, -5) }, ns.db.layouts.Copy)
		end)

		it("never overwrites a layout that already has positions", function()
			lib.callbacks.create("Classic", 2, "Modern")

			assert.same({ bar = at("RIGHT", 1, 2) }, ns.db.layouts.Classic)
		end)
	end)

	it("follows a renamed layout", function()
		ns.db.layouts.Old = { bar = at("TOP", 5, -5) }

		lib.callbacks.rename("Old", "New")

		assert.is_nil(ns.db.layouts.Old)
		assert.same({ bar = at("TOP", 5, -5) }, ns.db.layouts.New)
	end)

	it("forgets a deleted layout", function()
		ns.db.layouts.Old = { bar = at("TOP", 5, -5) }

		lib.callbacks.delete("Old")

		assert.is_nil(ns.db.layouts.Old)
	end)

	it("resets a frame to its default in the active layout only", function()
		ns.db.layouts.Modern = { bar = at("TOP", 5, -5), other = at("LEFT", 1, 1) }
		ns.db.layouts.Classic = { bar = at("RIGHT", 1, 2) }
		ns.EditMode:Register(frame, "bar", DEFAULT, "Bar")

		ns.EditMode:Reset("bar")

		assert.same(DEFAULT, frame.point)
		assert.same({ other = at("LEFT", 1, 1) }, ns.db.layouts.Modern)
		assert.same({ bar = at("RIGHT", 1, 2) }, ns.db.layouts.Classic)
	end)

	it("describes the active layout and the frame's saved position", function()
		ns.db.layouts.Modern = { bar = at("TOP", 5, -5) }

		local key, saved = ns.EditMode:Describe("bar")

		assert.equal("Modern", key)
		assert.same(at("TOP", 5, -5), saved)
	end)

	it("moves a plain frame in combat at once", function()
		ns.db.layouts.Classic = { bar = at("RIGHT", 1, 2) }
		ns.EditMode:Register(frame, "bar", DEFAULT, "Bar")
		wow.inCombat = true

		lib.callbacks.layout("Classic")

		assert.same(at("RIGHT", 1, 2), frame.point)
	end)

	it("waits for the end of combat to move a protected frame", function()
		ns.db.layouts.Classic = { bar = at("RIGHT", 1, 2) }
		frame.protected = true
		ns.EditMode:Register(frame, "bar", DEFAULT, "Bar")
		wow.inCombat = true

		lib.callbacks.layout("Classic")
		assert.same(DEFAULT, frame.point)

		wow.inCombat = false
		wow.fire("PLAYER_REGEN_ENABLED")
		assert.same(at("RIGHT", 1, 2), frame.point)
	end)

	describe("Character layouts", function()
		local CHARACTER, ACCOUNT = Enum.EditModeLayoutType.Character, Enum.EditModeLayoutType.Account

		before_each(function()
			wow.editModeLayouts = {
				{ layoutName = "Main", layoutType = CHARACTER },
				{ layoutName = "Shared", layoutType = ACCOUNT },
			}
		end)

		it("keep their positions per character, Account layouts by name", function()
			ns.EditMode:Register(frame, "bar", DEFAULT, "Bar")

			lib.positionCallbacks[frame](frame, "Main", "LEFT", 10, 20)
			lib.positionCallbacks[frame](frame, "Shared", "TOP", 1, 2)

			assert.same({ bar = at("LEFT", 10, 20) }, ns.db.layouts["Main@Brex-Realm"])
			assert.same({ bar = at("TOP", 1, 2) }, ns.db.layouts.Shared)
			assert.is_nil(ns.db.layouts.Main)
		end)

		it("don't share positions with another character's layout of the same name", function()
			ns.db.layouts["Main@Other-Realm"] = { bar = at("RIGHT", 9, 9) }
			ns.EditMode:Register(frame, "bar", DEFAULT, "Bar")

			lib.callbacks.layout("Main")

			assert.same(DEFAULT, frame.point)
		end)

		it("are copied, renamed and deleted under their character's key", function()
			ns.db.layouts["Main@Brex-Realm"] = { bar = at("LEFT", 10, 20) }
			ns.db.layouts["Main@Other-Realm"] = { bar = at("RIGHT", 9, 9) }

			table.insert(wow.editModeLayouts, { layoutName = "Copy", layoutType = ACCOUNT })
			lib.callbacks.create("Copy", 3, "Main")
			assert.same({ bar = at("LEFT", 10, 20) }, ns.db.layouts.Copy)

			wow.editModeLayouts[1].layoutName = "Renamed"
			lib.callbacks.rename("Main", "Renamed")
			assert.is_nil(ns.db.layouts["Main@Brex-Realm"])
			assert.same({ bar = at("LEFT", 10, 20) }, ns.db.layouts["Renamed@Brex-Realm"])

			table.remove(wow.editModeLayouts, 1)
			lib.callbacks.delete("Renamed")
			assert.is_nil(ns.db.layouts["Renamed@Brex-Realm"])
			assert.same({ bar = at("RIGHT", 9, 9) }, ns.db.layouts["Main@Other-Realm"])
		end)
	end)
end)
