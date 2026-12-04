local wow = require("spec.stubs.wow")

local FILES = {
	"Shared/Combat.lua", "Shared/Timer.lua", "Shared/Auras.lua", "Shared/Preview.lua",
	"Modules/Buffs/Buffs.lua", "Modules/Buffs/Data.lua", "Modules/Buffs/Watch.lua",
	"Modules/Buffs/Row.lua", "Modules/Buffs/Party.lua",
}

local SPELLS = {
	[1459] = "Arcane Intellect", [23028] = "Arcane Brilliance",
	[7302] = "Ice Armor", [168] = "Frost Armor", [6117] = "Mage Armor",
	[604] = "Dampen Magic", [1008] = "Amplify Magic",
	[19740] = "Blessing of Might", [25782] = "Greater Blessing of Might",
	[19742] = "Blessing of Wisdom", [25894] = "Greater Blessing of Wisdom",
	[1243] = "Power Word: Fortitude", [21562] = "Prayer of Fortitude",
}
local ARCANE_INTELLECT, FROST_ARMOR, ICE_ARMOR, MAGE_ARMOR, MIGHT = 1459, 168, 7302, 6117, 19740
local MAINHAND, OFFHAND, POLE, SWORD = 16, 17, 6256, 2000

describe("buffs", function()
	local ns, M, known, auras, instances, items, inventory, enchants, warnings, sounds, classes

	local function Start(class)
		wow.reset()
		known, auras, instances, items, inventory, enchants = {}, {}, {}, {}, {}, { [1] = {}, [2] = {} }
		warnings, sounds = {}, 0
		classes = { player = class }
		_G.UnitClass = function(unit) return classes[unit], classes[unit] end
		_G.Enum.ItemEnchantType = { None = 0, Temporary = 1, Imbue = 2 }
		_G.Enum.ItemClass = { Weapon = 2 }
		_G.Enum.ItemWeaponSubclass = { Fishingpole = 20 }
		_G.Enum.WeaponSlot = { MainHand = 1, OffHand = 2 }
		_G.INVSLOT_MAINHAND, _G.INVSLOT_OFFHAND = MAINHAND, OFFHAND
		_G.tContains = function(t, v)
			for _, x in ipairs(t) do if x == v then return true end end
			return false
		end
		_G.tIndexOf = function(t, v)
			for i, x in ipairs(t) do if x == v then return i end end
		end
		_G.C_Spell = {
			GetSpellName = function(id) return SPELLS[id] end,
			GetSpellTexture = function(id) return id end,
		}
		_G.C_SpellBook = {
			FindSpellBookSlotForSpell = function(name)
				for id in pairs(known) do if SPELLS[id] == name then return 1 end end
			end,
			IsSpellKnown = function(id) return known[id] or false end,
		}
		_G.C_UnitAuras = {
			GetAuraDataBySpellName = function(_, name) return auras[name] end,
			GetAuraDataByAuraInstanceID = function(_, id) return instances[id] end,
		}
		_G.C_Item = {
			GetItemCount = function(id) return items[id] or 0 end,
			GetItemInfoInstant = function(id)
				return nil, nil, nil, nil, nil, 2, id == POLE and 20 or 7
			end,
			GetWeaponEnchantInfo = function(slot) return enchants[slot] end,
		}
		_G.GetInventoryItemID = function(_, slot) return inventory[slot] end
		_G.UnitLevel = function() return 60 end
		_G.UnitIsDeadOrGhost = function() return false end
		_G.UnitOnTaxi = function() return false end
		_G.UnitExists = function(unit) return classes[unit] ~= nil end
		_G.RaidWarningUtil = { AddMessage = function(text) table.insert(warnings, text) end }
		_G.ChatTypeInfo = { RAID_WARNING = {} }
		_G.SOUNDKIT = { RAID_WARNING = 1 }
		_G.PlaySound = function() sounds = sounds + 1 end
		_G.C_Timer.After = function() end
		_G.C_Timer.NewTicker = function() end
		_G.hooksecurefunc = function() end
		_G.C_Container = {}

		local files = { unpack(wow.CORE) }
		for _, file in ipairs(FILES) do
			table.insert(files, file)
		end
		ns = wow.run(files, { EditMode = {} })
		M = ns.Modules:Get("buffs")
		ns.DB:Load()
		ns.Modules:Initialize(ns.db)
		M.db = ns.db.modules.buffs
	end

	local function missingKeys()
		local keys = {}
		for i, buff in ipairs(M.missing) do
			table.insert(keys, buff.key .. ":" .. tostring(M.missingCast[i]))
		end
		return table.concat(keys, ",")
	end

	describe("defaults", function()
		before_each(function() Start("MAGE") end)

		it("fill each owner's modes, party buffs and blessings", function()
			local MODE = M.MODE
			assert.equal(MODE.IN_COMBAT, M.db.modes.WARRIOR.BATTLE_SHOUT)
			assert.equal(MODE.ALWAYS, M.db.modes.MAGE.ARCANE_INTELLECT)
			assert.equal(MODE.OFF, M.db.modes.PALADIN.RIGHTEOUS_FURY)
			assert.is_true(M.db.partyBuffs.PRIEST.FORTITUDE)
			assert.is_false(M.db.partyBuffs.PRIEST.SHADOW_PROTECTION)
			assert.is_nil(M.db.partyBuffs.MAGE.ARMOR)
			assert.equal(MIGHT, M.db.blessings.WARRIOR)
			assert.same({}, M.db.last.ITEMS)
		end)
	end)

	describe("on a mage", function()
		before_each(function()
			Start("MAGE")
			known[ARCANE_INTELLECT], known[FROST_ARMOR] = true, true
		end)

		it("wants each mode in and out of combat", function()
			local MODE = M.MODE
			M.inCombat = false
			assert.same({ false, true, false, true },
				{ M:IsWanted(MODE.OFF), M:IsWanted(MODE.OUT_OF_COMBAT), M:IsWanted(MODE.IN_COMBAT), M:IsWanted(MODE.ALWAYS) })
			M.inCombat = true
			assert.same({ false, false, true, true },
				{ M:IsWanted(MODE.OFF), M:IsWanted(MODE.OUT_OF_COMBAT), M:IsWanted(MODE.IN_COMBAT), M:IsWanted(MODE.ALWAYS) })
		end)

		it("lists a known, watched, missing buff with its spell, and skips off and unknown ones", function()
			auras["Arcane Intellect"] = { auraInstanceID = 1, duration = 1800 }

			M:Check()

			assert.equal("ARMOR:168", missingKeys())
		end)

		it("warns once when a buff falls off", function()
			auras["Frost Armor"] = { auraInstanceID = 2, duration = 1800 }
			auras["Arcane Intellect"] = { auraInstanceID = 1, duration = 1800 }
			M:Check()
			auras["Frost Armor"] = nil

			M:Check()
			M:Check()

			assert.same({ "Frost Armor expired" }, warnings)
			assert.equal(1, sounds)
		end)

		it("warns about nothing while dead", function()
			auras["Frost Armor"] = { auraInstanceID = 2 }
			M:Check()
			auras["Frost Armor"] = nil
			_G.UnitIsDeadOrGhost = function() return true end

			M:Check()

			assert.same({}, warnings)
		end)

		it("follows a seen aura by its instance while the game hides auras", function()
			local armor = M.BUFFS.MAGE[2]
			auras["Frost Armor"] = { auraInstanceID = 5 }
			instances[5] = {}
			assert.equal("Frost Armor", M:FindAura(armor))

			M.inCombat = true
			auras["Frost Armor"] = nil
			assert.equal("Frost Armor", M:FindAura(armor))

			instances[5] = nil
			assert.is_false(M:FindAura(armor))
		end)

		it("can't say while hidden when the instance is secret", function()
			local armor = M.BUFFS.MAGE[2]
			auras["Frost Armor"] = { auraInstanceID = 5 }
			M:FindAura(armor)
			M.inCombat = true
			auras["Frost Armor"] = nil
			_G.C_Secrets = { ShouldUnitAuraInstanceBeSecret = function() return true end }

			assert.is_nil(M:FindAura(armor))
		end)

		it("counts a buff cast while hidden as on, until auras show again", function()
			local armor = M.BUFFS.MAGE[2]
			M.enabled = true
			M:EnableWatch()
			M.inCombat = true

			wow.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", FROST_ARMOR)
			assert.equal("Frost Armor", M:FindAura(armor))
			assert.equal(FROST_ARMOR, M.db.last.MAGE.ARMOR)

			M.inCombat = false
			assert.is_false(M:FindAura(armor))
		end)

		it("casts the spell last used for a group, else the first known", function()
			local armor = M.BUFFS.MAGE[2]
			assert.equal(FROST_ARMOR, M:CastSpell(armor))

			known[MAGE_ARMOR] = true
			M.db.last.MAGE.ARMOR = MAGE_ARMOR
			assert.equal(MAGE_ARMOR, M:CastSpell(armor))

			M.db.last.MAGE.ARMOR = ICE_ARMOR
			assert.equal(FROST_ARMOR, M:CastSpell(armor))
		end)

		it("fills the combat row with the known buffs that warn in combat", function()
			local buffs, casts = {}, {}
			M:FillCombatBuffs(buffs, casts)
			assert.equal(2, #buffs)

			M.db.modes.MAGE.ARMOR = M.MODE.OUT_OF_COMBAT
			M:FillCombatBuffs(buffs, casts)
			assert.equal(1, #buffs)
			assert.equal(ARCANE_INTELLECT, casts[1])
		end)

		it("turns the preview off at once in combat, so expiries warn again", function()
			auras["Frost Armor"] = { auraInstanceID = 2 }
			M:Check()
			M:SetPreview(true)
			M.inCombat, wow.inCombat = true, true

			M:SetPreview(false)
			assert.is_false(M.preview)

			auras["Frost Armor"] = nil
			M:Check()
			assert.same({ "Frost Armor expired" }, warnings)
		end)

		it("previews every buff, known or not", function()
			M.preview = true

			M:Check()

			assert.equal(#M:PlayerBuffs(), #M.missing)
		end)
	end)

	describe("weapons", function()
		local stone

		before_each(function()
			Start("WARRIOR")
			stone = M.BUFFS.ITEMS[1]
		end)

		it("count no weapon and a fishing pole as nothing missing", function()
			assert.is_true(M.HasWeaponBuff(stone))
			inventory[MAINHAND] = POLE
			assert.is_true(M.HasWeaponBuff(stone))
		end)

		it("want the enchant on the main hand, and on the off hand for both-hands buffs", function()
			inventory[MAINHAND], inventory[OFFHAND] = SWORD, SWORD
			assert.same({ false, MAINHAND }, { M.HasWeaponBuff(stone) })

			enchants[1] = { { hasEnchant = true, enchantType = 1 } }
			assert.same({ false, OFFHAND }, { M.HasWeaponBuff(stone) })

			enchants[2] = { { hasEnchant = true, enchantType = 1 } }
			assert.is_true(M.HasWeaponBuff(stone))
		end)

		it("apply the stone used last while it's in the bags", function()
			items[2862], items[12404] = 1, 1
			assert.equal(12404, M:UseItem(stone))

			M.db.last.ITEMS.WEAPON_STONE = 2862
			assert.equal(2862, M:UseItem(stone))
		end)
	end)

	describe("party", function()
		before_each(function()
			Start("PALADIN")
			known[MIGHT], known[19742] = true, true
			classes.party1, classes.party2 = "WARRIOR", "MAGE"
		end)

		it("gives each class its chosen blessing, or none", function()
			local blessing = M.BUFFS.PALADIN[1]
			assert.same({ MIGHT, { "Blessing of Might", "Greater Blessing of Might" } }, { M:SpellFor(blessing, "party1") })

			M.db.blessings.WARRIOR = 0
			assert.is_nil(M:SpellFor(blessing, "party1"))
		end)

		it("skips mana-only buffs on classes without mana", function()
			classes.player = "MAGE"
			known[ARCANE_INTELLECT] = true
			local intellect = M.BUFFS.MAGE[1]

			assert.is_nil(M:SpellFor(intellect, "party1"))
			assert.equal(ARCANE_INTELLECT, M:SpellFor(intellect, "party2"))
		end)

		it("previews the chosen blessing on every member, unknown or off ones aside", function()
			local blessing = M.BUFFS.PALADIN[1]
			known[MIGHT] = nil
			local list = M:PreviewList("party1", { blessing }, {})
			assert.equal(MIGHT, list[1].castID)

			M.db.blessings.WARRIOR = 0
			assert.same({}, M:PreviewList("party1", { blessing }, {}))
		end)
	end)
end)
