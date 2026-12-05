local wow = require("spec.stubs.wow")

describe("minimap button clicks", function()
	local Click

	before_each(function()
		local ns = wow.load()
		wow.run({ "UI/Minimap.lua" }, ns)
		Click = ns.Minimap.ClickAction
	end)

	it("opens the actions menu on left-click and the settings on right-click", function()
		assert.equal("menu", Click("LeftButton", false, true))
		assert.equal("settings", Click("RightButton", false, true))
	end)

	it("opens the settings on either click when no module has an action", function()
		assert.equal("settings", Click("LeftButton", false, false))
		assert.equal("settings", Click("RightButton", false, false))
	end)

	it("gives left-click to a module that took it, and moves the actions menu to right-click", function()
		assert.equal("module", Click("LeftButton", true, true))
		assert.equal("menu", Click("RightButton", true, true))
		assert.equal("settings", Click("RightButton", true, false))
	end)
end)
