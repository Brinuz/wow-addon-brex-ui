local wow = require("spec.stubs.wow")

local SPELLS = {
	[20154] = "Seal of Righteousness",
	[21082] = "Seal of the Crusader",
	[20375] = "Seal of Command",
	[20164] = "Seal of Justice",
	[20165] = "Seal of Light",
	[20166] = "Seal of Wisdom",
	[20163] = "Seal of Fury",
	[20271] = "Judgement",
	[99999] = "Seal of Righteousness", -- a rank the addon doesn't list
	[133] = "Fireball",
}

local RIGHTEOUSNESS, LIGHT, JUDGEMENT, UNLISTED_RANK = 20154, 20165, 20271, 99999

local SEALS = { "Shared/Timer.lua", "Shared/Auras.lua", "Shared/Preview.lua", "Modules/Seals/Seals.lua", "Modules/Seals/Bar.lua" }

describe("seals", function()
	local ns, M, auras, cdmAuras, secrets, instances

	local function Aura(spellID, expires, duration, instanceID)
		return { spellId = spellID, expirationTime = expires, duration = duration or 30, auraInstanceID = instanceID }
	end

	local function Start(class)
		wow.reset()
		auras, cdmAuras, instances = {}, {}, {}
		secrets = { auras = false, spellAura = false, instance = false }
		_G.UnitClass = function()
			return class, class
		end
		_G.CreateColor = function(r, g, b)
			return { GetRGB = function() return r, g, b end }
		end
		_G.WHITE_FONT_COLOR = CreateColor(1, 1, 1)
		_G.C_Spell = {
			GetSpellName = function(id) return SPELLS[id] end,
			GetSpellTexture = function(id) return id end,
		}
		_G.C_UnitAuras = {
			GetPlayerAuraBySpellID = function(id) return auras[id] end,
			GetAuraDataBySpellName = function(_, name)
				for id, aura in pairs(auras) do
					if SPELLS[id] == name then return aura end
				end
			end,
			GetAuraDataByAuraInstanceID = function(_, id) return instances[id] end,
		}
		_G.C_Secrets = {
			ShouldAurasBeSecret = function() return secrets.auras end,
			ShouldSpellAuraBeSecret = function() return secrets.spellAura end,
			ShouldUnitAuraInstanceBeSecret = function() return secrets.instance end,
		}
		_G.BuffBarCooldownViewer = {
			GetItemFrames = function()
				local items = {}
				for _, aura in ipairs(cdmAuras) do
					table.insert(items, {
						IsActive = function() return true end,
						GetAuraDataCached = function() return aura end,
						GetSpellID = function() return aura.spellId end,
					})
				end
				return items
			end,
		}
		_G.UnitIsDeadOrGhost = function() return false end
		_G.C_CVar = { GetCVarBool = function() return true end }
		_G.C_SpellBook = { FindSpellBookSlotForSpell = function() return 1 end }

		local files = { unpack(wow.CORE) }
		for _, file in ipairs(SEALS) do
			table.insert(files, file)
		end
		ns = wow.run(files)
		ns.EditMode = { Describe = function() return "Modern", nil end }
		M = ns.Modules:Get("seals")
		M.CreateBar = function() end
		ns.DB:Load()
		ns.Modules:Initialize(ns.db)
		ns.Modules:Enable()
	end

	local function sealLines()
		local found = {}
		for _, line in ipairs(BrexUILog.lines) do
			if line:find("[seals] seal:", 1, true) then
				table.insert(found, line)
			end
		end
		return found
	end

	describe("on a paladin", function()
		before_each(function()
			Start("PALADIN")
		end)

		it("takes the Cooldown Manager's seal over the aura API's", function()
			cdmAuras[1] = Aura(LIGHT, wow.time + 20)
			auras[RIGHTEOUSNESS] = Aura(RIGHTEOUSNESS, wow.time + 20)

			M:Resolve()

			assert.equal("Seal of Light", M.seal.name)
			assert.equal("CDM", M.seal.source)
		end)

		it("reads the aura API and remembers the seal's id and duration", function()
			auras[UNLISTED_RANK] = Aura(UNLISTED_RANK, wow.time + 25, 25)

			M:Resolve()

			assert.equal("AURA", M.seal.source)
			assert.is_true(M.db.learned[UNLISTED_RANK])
			assert.equal(25, M.db.durations["Seal of Righteousness"])
		end)

		it("ignores aura data with a secret field", function()
			auras[RIGHTEOUSNESS] = Aura(RIGHTEOUSNESS, wow.SECRET)

			M:Resolve()

			assert.is_nil(M.seal)
		end)

		it("counts the last seen seal down while the game hides auras, and clears it once trusted", function()
			auras[RIGHTEOUSNESS] = Aura(RIGHTEOUSNESS, wow.time + 20, 30, 7)
			M:Resolve()
			wow.fire("PLAYER_REGEN_DISABLED")
			secrets.auras, secrets.spellAura, secrets.instance = true, true, true
			auras[RIGHTEOUSNESS] = nil

			M:Resolve()
			assert.equal("CAST", M.seal.source)
			assert.equal("Seal of Righteousness", M.seal.name)

			secrets.auras, secrets.spellAura = false, false
			wow.fire("PLAYER_REGEN_ENABLED")
			M:Resolve()
			assert.is_nil(M.seal)
		end)

		it("starts a countdown on a seal cast, with the last seen duration or 30 s", function()
			wow.fire("PLAYER_REGEN_DISABLED")
			secrets.auras, secrets.spellAura = true, true

			wow.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", RIGHTEOUSNESS)
			M:Resolve()
			assert.equal(30, M.seal.duration)

			M.db.durations["Seal of Light"] = 18
			wow.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-2", LIGHT)
			M:Resolve()
			assert.equal("Seal of Light", M.seal.name)
			assert.equal(18, M.seal.duration)
		end)

		it("keeps the seal through Judgement", function()
			wow.fire("PLAYER_REGEN_DISABLED")
			secrets.auras, secrets.spellAura = true, true
			wow.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", RIGHTEOUSNESS)

			wow.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-2", JUDGEMENT)
			M:Resolve()

			assert.equal("Seal of Righteousness", M.seal.name)
		end)

		it("logs the seal only when it changes", function()
			ns:StartLog(true)
			auras[RIGHTEOUSNESS] = Aura(RIGHTEOUSNESS, wow.time + 20)

			M:Resolve()
			M:Resolve()
			auras[RIGHTEOUSNESS] = nil
			M:Resolve()

			local lines = sealLines()
			assert.equal(2, #lines)
			assert.matches("seal: Seal of Righteousness", lines[1])
			assert.matches("seal: none %(was Seal of Righteousness", lines[2])
		end)

		it("previews each of the 7 seals in turn", function()
			M:SetPreview(true)
			local names = {}
			for _ = 1, 7 do
				M:Resolve()
				assert.equal("PREVIEW", M.seal.source)
				names[M.seal.name] = true
				wow.time = wow.time + 11
			end
			local count = 0
			for _ in pairs(names) do count = count + 1 end
			assert.equal(7, count)
		end)

		it("snapshots the Edit Mode layout and the class first", function()
			local lines = {}
			M:Snapshot(function(fmt, ...) table.insert(lines, fmt:format(...)) end)

			assert.equal("edit mode layout Modern, position default", lines[1])
			assert.matches("^class PALADIN, combat false", lines[2])
		end)
	end)

	describe("on another class", function()
		before_each(function()
			Start("MAGE")
		end)

		it("shows no seal and listens to no events", function()
			auras[RIGHTEOUSNESS] = Aura(RIGHTEOUSNESS, wow.time + 20)

			M:Resolve()

			assert.is_nil(M.seal)
			for _, frame in ipairs(wow.frames) do
				assert.is_nil(frame.events.UNIT_AURA)
				assert.is_nil(frame.events.UNIT_SPELLCAST_SUCCEEDED)
			end
		end)

		it("still previews", function()
			M:SetPreview(true)
			M:Resolve()

			assert.equal("PREVIEW", M.seal.source)
		end)

		it("says so in the snapshot", function()
			local lines = {}
			M:Snapshot(function(fmt, ...) table.insert(lines, fmt:format(...)) end)

			assert.matches("^class MAGE %(not a paladin%)", lines[2])
		end)
	end)

	describe("time text", function()
		before_each(function()
			Start("PALADIN")
		end)

		local function text(left)
			local fmt, value, warn = M.TimeFormat(left)
			return { fmt:format(value), warn }
		end

		it("shows whole seconds from 10, tenths below, and warns from 5", function()
			assert.same({ "12", false }, text(12.7))
			assert.same({ "10", false }, text(10))
			assert.same({ "9.5", false }, text(9.46))
			assert.same({ "5.0", true }, text(5))
		end)
	end)

	describe("bar", function()
		local container, bar

		local function Region()
			local region = { shown = false }
			function region:Show() self.shown = true end
			function region:Hide() self.shown = false end
			function region:SetText(value) self.text = value end
			function region:SetFormattedText(fmt, ...) self.text = fmt:format(...) end
			function region:GetWidth() return 208 end
			return setmetatable(region, { __index = function() return function() end end })
		end

		before_each(function()
			Start("PALADIN")
			_G.HIGHLIGHT_FONT_COLOR = CreateColor(1, 1, 1)
			_G.RED_FONT_COLOR = CreateColor(1, 0, 0)
			container = Region()
			bar = Mixin(Region(), BrexUISealBarMixin)
			bar.GetParent = function() return container end
			bar.StatusBar = Region()
			bar.StatusBar.TypeLabel, bar.StatusBar.TimeLabel, bar.StatusBar.Pip = Region(), Region(), Region()
			bar.IconFrame, bar.TimeFrame = Region(), Region()
			bar.IconFrame.Icon = Region()
		end)

		it("shows the seal's name and time left", function()
			M.seal = { name = "Seal of Light", color = CreateColor(0, 1, 0), expires = wow.time + 20, duration = 30 }

			bar:Refresh()

			assert.is_true(container.shown)
			assert.equal("Seal of Light", bar.StatusBar.TypeLabel.text)
			assert.equal("20", bar.StatusBar.TimeLabel.text)
		end)

		it("shows \"No seal\" in combat with the setting on", function()
			M.inCombat = true

			bar:Refresh()

			assert.is_true(container.shown)
			assert.equal("No seal", bar.StatusBar.TypeLabel.text)
		end)

		it("hides with no seal when the setting is off, or out of combat", function()
			container.shown = true
			M.inCombat = true
			M.db.missing = false
			bar:Refresh()
			assert.is_false(container.shown)

			container.shown = true
			M.inCombat = false
			M.db.missing = true
			bar:Refresh()
			assert.is_false(container.shown)
		end)
	end)
end)
