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
	return frame
end

describe("Edit Mode wrapper", function()
	local DEFAULT = { point = "CENTER", x = 0, y = -150 }
	local ns, lib, frame

	before_each(function()
		lib = FakeLibEditMode()
		local files = { unpack(wow.CORE) }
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
end)
