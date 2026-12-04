local wow = require("spec.stubs.wow")

local FILES = {
	"Shared/Timer.lua",
	"Modules/Rolls/Rolls.lua", "Modules/Rolls/Chat.lua", "Modules/Rolls/Usability.lua",
	"Modules/Rolls/Data.lua", "Modules/Rolls/Preview.lua",
}

local State = { NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4, Pass = 5 }
local Armor = { Cloth = 1, Leather = 2, Mail = 3, Plate = 4, Shield = 6, Libram = 7, Idol = 8, Totem = 9 }
local Weapon = { Axe1H = 0, Axe2H = 1, Bows = 2, Guns = 3, Mace1H = 4, Mace2H = 5, Polearm = 6, Sword1H = 7,
	Sword2H = 8, Staff = 10, Unarmed = 13, Dagger = 15, Thrown = 16, Crossbow = 18, Wand = 19, Fishingpole = 20 }
local ARMOR, WEAPON = 4, 2

local function Link(id, name)
	return ("|cff1eff00|Hitem:%d::::|h[%s]|h|r"):format(id, name)
end

local SWORD, CHEST, SHIELD, LIBRAM, POLE, ROBE = Link(1, "Sword"), Link(2, "Chest"), Link(3, "Shield"),
	Link(4, "Libram"), Link(5, "Pole"), Link(6, "Robe")

describe("rolls", function()
	local ns, M, items, tooltips, encounters, drops, rollLinks, rolledOnLoot, hooks, heard

	before_each(function()
		wow.reset()
		items = {
			[SWORD] = { 1, "Two-Handed Swords", WEAPON, Weapon.Sword2H },
			[CHEST] = { 2, "Plate", ARMOR, Armor.Plate },
			[SHIELD] = { 3, "Shields", ARMOR, Armor.Shield },
			[LIBRAM] = { 4, "Librams", ARMOR, Armor.Libram },
			[POLE] = { 5, "Fishing Poles", WEAPON, Weapon.Fishingpole },
			[ROBE] = { 6, "Cloth", ARMOR, Armor.Cloth },
		}
		tooltips, encounters, drops, rollLinks, hooks, heard = {}, {}, {}, {}, {}, {}
		rolledOnLoot = 0
		_G.Enum.EncounterLootDropRollState = State
		_G.Enum.ItemArmorSubclass = Armor
		_G.Enum.ItemWeaponSubclass = Weapon
		_G.Enum.ItemClass = { Weapon = WEAPON, Armor = ARMOR }
		_G.time = os.time
		_G.Clamp = function(v, lo, hi) return math.max(lo, math.min(hi, v)) end
		_G.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
		_G.ITEM_CLASSES_ALLOWED = "Classes: %s"
		_G.LocalizedClassList = function()
			return { WARRIOR = "Warrior", PALADIN = "Paladin", ROGUE = "Rogue", MAGE = "Mage", PRIEST = "Priest" }
		end
		_G.C_Item = {
			GetItemInfoInstant = function(link)
				local item = items[link]
				if item then return item[1], nil, item[2], nil, nil, item[3], item[4] end
			end,
			GetItemInfo = function() return "name", nil end,
			GetItemQualityByID = function() return nil end,
		}
		_G.C_TooltipInfo = { GetHyperlink = function(link) return tooltips[link] end }
		_G.C_LootHistory = {
			GetAllEncounterInfos = function() return encounters end,
			GetSortedDropsForEncounter = function(id) return drops[id] end,
			GetLootHistoryTime = function() return wow.time end,
		}
		_G.GetLootThreshold = function() return 2 end
		_G.GetLootRollItemLink = function(id) return rollLinks[id] end
		_G.GetLootRollTimeLeft = function() return 15000 end
		_G.RollOnLoot = function() rolledOnLoot = rolledOnLoot + 1 end
		_G.hooksecurefunc = function(name, fn) hooks[name] = fn end
		_G.C_Timer.After = function() end
		_G.IsInRaid = function() return false end
		_G.GetNumSubgroupMembers = function() return 0 end
		_G.UnitIsUnit = function() return true end
		_G.UnitClass = function() return "Paladin", "PALADIN" end

		local files = { unpack(wow.CORE) }
		for _, file in ipairs(FILES) do
			table.insert(files, file)
		end
		ns = wow.run(files)
		M = ns.Modules:Get("rolls")
		ns.DB:Load()
		ns.Modules:Initialize(ns.db)
		M.db.autoOpen = false
		M.enabled = true
		M.Chat:Listen(function(kind, player, link, state, roll)
			table.insert(heard, { kind, player, link, state, roll })
		end)
	end)

	local function Drop(itemLink, overrides)
		local drop = { itemHyperlink = itemLink, lootListKey = 1, startTime = 100, duration = 60,
			rollInfos = {}, allPassed = false, playerRollState = State.NoRoll }
		for k, v in pairs(overrides or {}) do
			drop[k] = v
		end
		return drop
	end

	describe("chat patterns", function()
		it("match plain arguments, numbers and magic characters", function()
			local p = M.MakePattern("Need Roll - %d for %s by %s (main spec).")
			assert.same({ "87", "[Sword]", "Bob" }, M.Match(p, "Need Roll - 87 for [Sword] by Bob (main spec)."))
			assert.is_nil(M.Match(p, "Need Roll - 87 for [Sword] by Bob (main spec)!"))
		end)

		it("put positional arguments back in order", function()
			local p = M.MakePattern("%2$s gewinnt: %1$s")
			assert.same({ "[Sword]", "Bob" }, M.Match(p, "Bob gewinnt: [Sword]"))
		end)

		it("cut Forever's loot history link from the format and the line", function()
			_G.LOOT_ROLL_WON = "|HlootHistory:%d|h[Loot]|h: %s won: %s"
			M.Chat:Enable()

			wow.fire("CHAT_MSG_LOOT", "|HlootHistory:12|h[Loot]|h: Bob won: [Sword]")

			assert.same({ "won", "Bob", "[Sword]" }, heard[1])
		end)

		it("read an automatic pass as such before a plain pass", function()
			_G.LOOT_ROLL_PASSED = "%s passed on: %s"
			_G.LOOT_ROLL_PASSED_AUTO = "%s automatically passed on: %s because he cannot loot that item."
			M.Chat:Enable()

			wow.fire("CHAT_MSG_LOOT", "Bob automatically passed on: [Sword] because he cannot loot that item.")

			assert.same({ "pick", "Bob", "[Sword]", State.Pass }, heard[1])
		end)

		it("give your own lines your name", function()
			_G.LOOT_ROLL_NEED_SELF = "You have selected Need for: %s"
			M.Chat:Enable()

			wow.fire("CHAT_MSG_LOOT", "You have selected Need for: [Sword]")

			assert.same({ "pick", "Brex", "[Sword]", State.NeedMainSpec }, heard[1])
		end)

		it("count a hidden line and skip it", function()
			M.Chat:Enable()

			wow.fire("CHAT_MSG_LOOT", wow.SECRET)

			assert.equal(1, M.Chat.secretLines)
			assert.same({}, heard)
		end)
	end)

	describe("usability", function()
		local function CanUse(link, class)
			return (M.Usability:CanUse(link, class))
		end

		it("judges armor, shields, relics and weapons by class", function()
			assert.is_false(CanUse(CHEST, "MAGE"))
			assert.is_true(CanUse(CHEST, "WARRIOR"))
			assert.is_false(CanUse(SHIELD, "ROGUE"))
			assert.is_false(CanUse(LIBRAM, "WARRIOR"))
			assert.is_true(CanUse(LIBRAM, "PALADIN"))
			assert.is_false(CanUse(SWORD, "ROGUE"))
			assert.is_true(CanUse(POLE, "MAGE"))
		end)

		it("follows the item's own Classes line", function()
			tooltips[ROBE] = { lines = { { leftText = "Classes: Priest" } } }

			assert.is_false(CanUse(ROBE, "MAGE"))
			assert.is_true(CanUse(ROBE, "PRIEST"))
		end)

		it("flags Need only, never Greed", function()
			assert.is_true((M.Usability:IsBadNeed(CHEST, { state = State.NeedMainSpec, playerClass = "MAGE" })))
			assert.is_false((M.Usability:IsBadNeed(CHEST, { state = State.Greed, playerClass = "MAGE" })))
		end)
	end)

	describe("data", function()
		it("archives a drop once", function()
			M.Data:Archive("k", Drop(SWORD))
			M.Data:Archive("k", Drop(SWORD))

			assert.equal(1, #M.db.history)
			assert.equal("k", M.db.history[1].key)
		end)

		it("keeps the newest 100 drops", function()
			for i = 1, 102 do
				M.Data:Archive("k" .. i, Drop(SWORD))
			end

			assert.equal(100, #M.db.history)
			assert.equal("k102", M.db.history[1].key)
			assert.equal("k3", M.db.history[100].key)
			assert.is_true(M.db.archived.k1)
		end)

		it("prunes archived keys neither in the history nor in the loot history", function()
			M.db.history = { { key = "kept" } }
			M.db.archived = { kept = true, ["h:1:1:100"] = true, gone = true }
			encounters[1] = { encounterID = 1, encounterName = "Boss" }
			drops[1] = { Drop(SWORD) }

			M.Data:PruneArchived()

			assert.same({ kept = true, ["h:1:1:100"] = true }, M.db.archived)
		end)

		it("keeps a cleared history empty while the loot history still lists its drops", function()
			encounters[1] = { encounterID = 1, encounterName = "Boss" }
			drops[1] = { Drop(SWORD, { allPassed = true }) }
			M.Data:Sync()
			assert.equal(1, #M.db.history)

			M.Data:ClearHistory()
			M.Data:Sync()

			assert.equal(0, #M.db.history)
		end)

		it("saves expired drops rolled on, never commons nobody rolled on", function()
			_G.C_Item.GetItemQualityByID = function(link) return link == SWORD and 1 or 3 end
			wow.time = 1000
			encounters[1] = { encounterID = 1, encounterName = "Boss" }
			drops[1] = {
				Drop(SWORD, { rollInfos = { { state = State.NoRoll } } }),
				Drop(CHEST, { lootListKey = 2, allPassed = true, rollInfos = { { state = State.Pass } } }),
			}

			M.Data:Sync()

			assert.equal(1, #M.db.history)
			assert.equal(CHEST, M.db.history[1].itemHyperlink)
		end)

		it("prunes archived keys on a fresh login, not on a reload", function()
			M.db.archived = { trimmed = true }
			M.Data:Enable()
			wow.fire("PLAYER_ENTERING_WORLD", false, true)
			assert.is_true(M.db.archived.trimmed)

			M.Data:Enable()
			wow.fire("PLAYER_ENTERING_WORLD", true, false)
			assert.is_nil(M.db.archived.trimmed)
		end)

		it("leaves chat lines alone for items the loot history lists", function()
			encounters[1] = { encounterID = 1, encounterName = "Boss" }
			drops[1] = { Drop(SWORD) }
			M.Data:Sync()
			_G.LOOT_ROLL_WON = "%s won: %s"
			M.Chat:Enable()

			wow.fire("CHAT_MSG_LOOT", "Bob won: " .. SWORD)

			assert.equal(0, #M.db.history)
		end)

		it("archives a chat drop the loot history doesn't list", function()
			_G.LOOT_ROLL_WON = "%s won: %s"
			_G.LOOT_ROLL_NEED = "%s has selected Need for: %s"
			M.Chat:Enable()

			wow.fire("CHAT_MSG_LOOT", "Bob has selected Need for: " .. CHEST)
			wow.fire("CHAT_MSG_LOOT", "Bob won: " .. CHEST)

			assert.equal(1, #M.db.history)
			assert.equal("Bob", M.db.history[1].winner.playerName)
		end)

		it("joins a roll to the first entry of its item, and your pick shows at once", function()
			encounters[1] = { encounterID = 1, encounterName = "Boss" }
			drops[1] = { Drop(SWORD) }
			rollLinks[7], rollLinks[8] = SWORD, SWORD
			M.Data:Enable()
			wow.fire("START_LOOT_ROLL", 7, 60000)
			wow.fire("START_LOOT_ROLL", 8, 60000)

			hooks.RollOnLoot(7, 1)
			local entries = M.Data:GetActive()

			assert.equal(2, #entries)
			assert.equal(7, entries[1].rollID)
			assert.equal(State.NeedMainSpec, entries[1].drop.playerRollState)
			assert.equal("r:8", entries[2].key)
		end)

		it("counts a drop below the threshold as rolled on only once someone picks", function()
			_G.C_Item.GetItemQualityByID = function() return 1 end
			local drop = Drop(SWORD, { rollInfos = { { state = State.NoRoll } } })
			assert.is_false(M.Data.IsRolledOn(drop))

			drop.rollInfos[1].state = State.Greed
			assert.is_true(M.Data.IsRolledOn(drop))
		end)

		it("gives the time left for each source", function()
			assert.equal(0.3, M.Data:GetTimeLeft({ timeLeft = 0.3 }))
			assert.equal(0.5, M.Data:GetTimeLeft({ finishedAt = wow.time - 5, drop = {} }))
			assert.equal(0.5, M.Data:GetTimeLeft({ drop = { startTime = wow.time - 30, duration = 60 } }))
			assert.is_nil(M.Data:GetTimeLeft({ drop = {} }))
		end)
	end)

	describe("preview", function()
		local function Sample(script, rolls)
			return { itemID = 1, script = script, rolls = rolls }
		end

		it("gives the drop to the best tier, then the highest roll", function()
			_G.C_Item.GetItemInfo = function() return "Sword", SWORD end
			local sample = Sample({
				{ State.Greed, 1 }, { State.NeedMainSpec, 1 }, { State.NeedMainSpec, 1 }, { State.Pass, 1 },
			}, { 99, 40, 70, 10, 5 })
			sample.myPick = State.Greed

			local drop, finished = M.Preview.BuildDrop(sample, 5)

			assert.is_true(finished)
			assert.equal("Tovan", drop.winner.playerName)
			assert.equal(70, drop.winner.roll)
		end)

		it("counts all passes as all passed", function()
			local passes = { { State.Pass, 1 }, { State.Pass, 1 }, { State.Pass, 1 }, { State.Pass, 1 } }
			local sample = Sample(passes, { 1, 2, 3, 4, 5 })
			sample.myPick = State.Pass

			local drop = M.Preview.BuildDrop(sample, 5)

			assert.is_true(drop.allPassed)
			assert.is_nil(drop.winner)
		end)

		it("keeps your clicks to itself", function()
			local sample = Sample({}, {})

			M:Roll({ preview = sample }, 1)

			assert.equal(State.NeedMainSpec, sample.myPick)
			assert.equal(0, rolledOnLoot)
		end)
	end)
end)
