local wow = require("spec.stubs.wow")

local FILES = {
	"Shared/Combat.lua", "Shared/Timer.lua",
	"Modules/Buttons/Buttons.lua", "Modules/Buttons/Collect.lua", "Modules/Buttons/Drawer.lua",
}

local function Frame(name, fields)
	local frame = {
		name = name, width = 31, height = 31, protected = false,
		scripts = { OnClick = function() end }, children = {},
	}
	for k, v in pairs(fields or {}) do
		frame[k] = v
	end
	function frame:GetName() return self.name end
	function frame:GetWidth() return self.width end
	function frame:GetHeight() return self.height end
	function frame:IsProtected() return self.protected end
	function frame:HasScript() return true end
	function frame:GetScript(script) return self.scripts[script] end
	function frame:GetChildren() return unpack(self.children) end
	return frame
end

describe("minimap buttons", function()
	local M

	before_each(function()
		local ns = wow.load()
		wow.run(FILES, ns)
		M = ns.Modules:Get("buttons")
	end)

	describe("which minimap children the drawer takes", function()
		local function Skip(frame)
			return M.Collect.SkipReason(frame, 140, 140)
		end

		it("takes a LibDBIcon button and any other named, clickable, button-shaped frame", function()
			assert.is_nil(Skip(Frame("LibDBIcon10_DBM")))
			assert.is_nil(Skip(Frame("LibDBIcon10_Questie2")))
			assert.is_nil(Skip(Frame("AtlasLootMinimapButton", { width = 33, height = 32 })))
		end)

		it("takes a frame whose click handler is on a child", function()
			local child = Frame(nil)
			assert.is_nil(Skip(Frame("SomeButton", { scripts = {}, children = { child } })))
		end)

		it("leaves Blizzard's buttons, ours and unnamed frames alone", function()
			assert.equal("Blizzard's or ours", Skip(Frame("GameTimeFrame")))
			assert.equal("Blizzard's or ours", Skip(Frame("AddonCompartmentFrame")))
			assert.equal("Blizzard's or ours", Skip(Frame("BrexUIMinimapButton")))
			assert.equal("no name", Skip(Frame(nil)))
		end)

		it("leaves numbered map pins alone", function()
			assert.equal("a map pin", Skip(Frame("QuestieFrame12")))
			assert.equal("a map pin", Skip(Frame("GatherMatePin3")))
		end)

		it("leaves protected frames alone", function()
			assert.equal("protected", Skip(Frame("SecureThing", { protected = true })))
		end)

		it("leaves frames that aren't button-shaped alone", function()
			assert.equal("not button-shaped", Skip(Frame("Tiny", { width = 12, height = 12 })))
			assert.equal("not button-shaped", Skip(Frame("Wide", { width = 40, height = 20 })))
			assert.equal("not button-shaped", Skip(Frame("Overlay", { width = 80, height = 80 })))
			assert.equal("not button-shaped", Skip(Frame("Hidden", { width = wow.SECRET })))
		end)

		it("leaves frames nothing can click alone", function()
			assert.equal("not clickable", Skip(Frame("Decoration", { scripts = {} })))
		end)
	end)

	describe("the drawer's grid", function()
		it("lays buttons out six to a row from the top left", function()
			assert.same({ 25.5, -25.5 }, { M.Drawer.Slot(1) })
			assert.same({ 200.5, -25.5 }, { M.Drawer.Slot(6) })
			assert.same({ 25.5, -60.5 }, { M.Drawer.Slot(7) })
		end)

		it("fits its size to the buttons it holds", function()
			assert.same({ 51, 51 }, { M.Drawer.Size(1) })
			assert.same({ 226, 51 }, { M.Drawer.Size(6) })
			assert.same({ 226, 86 }, { M.Drawer.Size(7) })
		end)

		it("opens towards the middle of the screen", function()
			assert.same({ "TOPRIGHT", "TOPLEFT" }, { M.Drawer.Anchor(1800, 900, 1920, 1080) })
			assert.same({ "BOTTOMLEFT", "BOTTOMRIGHT" }, { M.Drawer.Anchor(100, 100, 1920, 1080) })
		end)
	end)
end)
