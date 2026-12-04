-- Data: what is being rolled on right now, and the saved history.
--
-- Three sources, merged per item:
--   * your own roll IDs (START_LOOT_ROLL / CANCEL_LOOT_ROLL): what you can
--     still click Need/Greed/Pass on;
--   * C_LootHistory: Blizzard's per-drop record of every player's pick, roll
--     number and the winner. Main source, never hidden by secret values;
--   * chat lines (Chat.lua): only for drops C_LootHistory doesn't list.
-- Every entry carries a `drop` table shaped like EncounterLootDropInfo, so
-- Blizzard's LootHistoryElementMixin can display it unchanged.
local _, ns = ...

local M = ns.Modules:Get("rolls")
local State = Enum.EncounterLootDropRollState
local Plain = ns.Plain

M.Data = {}
local Data = M.Data

-- A finished drop stays on the Rolling tab this long, to see who won.
Data.FINISHED_LINGER = 10
-- The saved history keeps the newest this many drops.
Data.HISTORY_MAX = 100

local rolls = {}      -- rollID -> { rollID, duration, link, itemID }
local myPicks = {}    -- rollID -> state, set the moment you click
local chatDrops = {}  -- itemID -> drop built from chat lines
local seenInHistory = {} -- itemID -> GetTime() when C_LootHistory last listed it
local shownPending = {}  -- key -> true once a drop was on the Rolling tab unfinished
local finishedAt = {}    -- key -> GetTime() when a shown drop finished
local finishedChat = {}  -- key -> entry for a finished chat drop, while it lingers

local CHAT_DROP_TIMEOUT = 300  -- seconds before an unresolved chat drop is dropped
local HISTORY_OVERLAP = 120    -- seconds a C_LootHistory item shadows chat lines

local ROLL_TYPE_STATE = {
	[0] = State.Pass,
	[1] = State.NeedMainSpec,
	[2] = State.Greed,
	[4] = State.Transmog,
}

-- Only real item links: a bare number would be read as an item ID.
local function ItemID(link)
	return link and link:find("|Hitem:") and C_Item.GetItemInfoInstant(link)
end

local function IsResolved(drop)
	return drop.winner ~= nil or drop.allPassed
end

-- ---------------------------------------------------------------- change notification
local Changed = ns.Debounce(0, function()
	Data:Sync()
	M:Refresh()
end)

function Data:Changed()
	Changed()
end

-- Called when a drop the Rolling tab showed gets its winner. One refresh
-- after the linger takes it off the tab.
local function MarkFinished(key)
	if not finishedAt[key] then
		finishedAt[key] = GetTime()
		C_Timer.After(Data.FINISHED_LINGER, Changed)
	end
end

local function IsLingering(key)
	return finishedAt[key] and GetTime() - finishedAt[key] < Data.FINISHED_LINGER
end

-- ---------------------------------------------------------------- history (saved)
-- A trimmed drop's key stays archived: C_LootHistory may still list it.
function Data:Archive(key, drop, encounterName)
	local db = M.db
	if db.archived[key] then
		return
	end
	db.archived[key] = true
	local record = CopyTable(drop)
	record.time = time()
	record.key = key
	record.encounterName = encounterName
	table.insert(db.history, 1, record)
	for i = #db.history, self.HISTORY_MAX + 1, -1 do
		db.history[i] = nil
	end
	if drop.winner then
		M:Log("archived: %s, won by %s", drop.itemHyperlink, drop.winner.playerName)
	else
		M:Log("archived: %s, all passed", drop.itemHyperlink)
	end
end

function Data:GetHistory()
	if M.Preview:IsActive() then
		return M.Preview:GetHistory()
	end
	return M.db.history
end

function Data:ClearHistory()
	if M.Preview:IsActive() then
		wipe(M.Preview:GetHistory())
		self:Changed()
		return
	end
	-- Drops the loot history still lists stay archived, or the next sync would save them again.
	wipe(M.db.history)
	self:PruneArchived()
	self:Changed()
end

-- ---------------------------------------------------------------- C_LootHistory
local function HistoryKey(encounterID, drop)
	return ("h:%d:%d:%s"):format(encounterID, drop.lootListKey, tostring(drop.startTime))
end

-- A drop past its roll time but without a result is finished all the same.
function Data.HasExpired(drop)
	if not (drop.startTime and drop.duration and drop.duration > 0) then
		return false
	end
	return C_LootHistory.GetLootHistoryTime() > drop.startTime + drop.duration + 5
end

-- C_LootHistory also lists drops below the loot threshold (common items),
-- which nobody rolls on: they never get a winner. A drop counts once its
-- quality reaches the threshold, or anyone picks on it. Quality is unknown
-- until the item is cached; such drops are kept.
function Data.IsRolledOn(drop)
	local quality = C_Item.GetItemQualityByID(drop.itemHyperlink)
	if not quality or quality >= GetLootThreshold() then
		return true
	end
	for _, info in ipairs(drop.rollInfos) do
		if info.state ~= State.NoRoll then
			return true
		end
	end
	return false
end

local function ForEachLootHistoryDrop(fn)
	if not C_LootHistory then
		return
	end
	for _, encounter in ipairs(C_LootHistory.GetAllEncounterInfos() or {}) do
		for _, drop in ipairs(C_LootHistory.GetSortedDropsForEncounter(encounter.encounterID) or {}) do
			fn(encounter, drop)
		end
	end
end

-- Pending drops (for the Rolling tab); resolved ones are archived on the way,
-- and stay listed a few seconds when the tab showed them rolling.
local function ScanLootHistory()
	local pending = {}
	local now = GetTime()
	ForEachLootHistoryDrop(function(encounter, drop)
		local itemID = ItemID(drop.itemHyperlink)
		if itemID then
			seenInHistory[itemID] = now
		end
		local key = HistoryKey(encounter.encounterID, drop)
		local resolved = IsResolved(drop)
		local finished = resolved or Data.HasExpired(drop)
		-- Commons nobody rolled on aren't worth a place in the capped history.
		if finished then
			if Data.IsRolledOn(drop) then
				Data:Archive(key, drop, encounter.encounterName)
			end
			if resolved and shownPending[key] then
				MarkFinished(key)
			end
		elseif Data.IsRolledOn(drop) then
			shownPending[key] = true
		end
		if (not finished and shownPending[key]) or (resolved and IsLingering(key)) then
			table.insert(pending, {
				key = key,
				drop = drop,
				itemID = itemID,
				encounterID = encounter.encounterID,
				lootListKey = drop.lootListKey,
			})
		end
	end)
	return pending
end

-- Saves finished drops whether or not the window is open.
function Data:Sync()
	ScanLootHistory()
end

-- Keys of drops no longer in the history nor listed by C_LootHistory can go.
function Data:PruneArchived()
	local keep = {}
	for _, record in ipairs(M.db.history) do
		keep[record.key] = true
	end
	ForEachLootHistoryDrop(function(encounter, drop)
		keep[HistoryKey(encounter.encounterID, drop)] = true
	end)
	for key in pairs(M.db.archived) do
		if not keep[key] then
			M.db.archived[key] = nil
		end
	end
end

-- ---------------------------------------------------------------- chat fallback
local function GroupRoster()
	local roster = {}
	local function Add(unit)
		local name = Plain(UnitName(unit))
		if name then
			local _, class = UnitClass(unit)
			roster[name] = { playerName = name, playerClass = Plain(class) or "PRIEST", isSelf = UnitIsUnit(unit, "player") }
		end
	end
	Add("player")
	if IsInRaid() then
		for i = 1, GetNumGroupMembers() do
			Add("raid" .. i)
		end
	else
		for i = 1, GetNumSubgroupMembers() do
			Add("party" .. i)
		end
	end
	return roster
end

local function ShortName(name)
	return name and (name:match("^([^%-]+)") or name)
end

-- Chat drops keep players by name; roster members without a line are
-- added as NoRoll, the state Blizzard uses for "waiting on".
local function ChatDropAsDrop(chat)
	local infos = {}
	local roster = GroupRoster()
	for name, info in pairs(chat.players) do
		local member = roster[ShortName(name)] or roster[name]
		table.insert(infos, {
			playerName = name,
			playerClass = member and member.playerClass or info.playerClass or "PRIEST",
			isSelf = member and member.isSelf or false,
			state = info.state,
			roll = info.roll,
			isWinner = chat.winnerName == name,
		})
		if member then
			roster[member.playerName] = nil
		end
	end
	for _, member in pairs(roster) do
		table.insert(infos, { playerName = member.playerName, playerClass = member.playerClass, isSelf = member.isSelf, state = State.NoRoll })
	end
	table.sort(infos, function(a, b)
		if a.state ~= b.state then
			return a.state < b.state
		end
		if (a.roll or 0) ~= (b.roll or 0) then
			return (a.roll or 0) > (b.roll or 0)
		end
		return a.playerName < b.playerName
	end)

	local drop = {
		itemHyperlink = chat.link,
		playerRollState = State.NoRoll,
		allPassed = chat.allPassed or false,
		isTied = false,
		rollInfos = infos,
	}
	for _, info in ipairs(infos) do
		if info.isSelf then
			drop.playerRollState = info.state
		end
		if info.isWinner then
			drop.winner = info
		end
		if info.roll and (not drop.currentLeader or info.roll > drop.currentLeader.roll) and info.state == infos[1].state then
			drop.currentLeader = info
		end
	end
	return drop
end

local function ShadowedByHistory(itemID)
	local seen = seenInHistory[itemID]
	return seen and GetTime() - seen < HISTORY_OVERLAP
end

M.Chat:Listen(function(kind, player, link, state, roll)
	local itemID = ItemID(link)
	if not itemID or ShadowedByHistory(itemID) then
		return
	end
	local chat = chatDrops[itemID]
	if not chat then
		chat = { link = link, itemID = itemID, players = {}, started = GetTime(), key = ("c:%d:%d"):format(itemID, time()) }
		chatDrops[itemID] = chat
		M:Log("chat: tracking %s, which the loot history doesn't list", link)
	end
	if kind == "pick" or kind == "roll" then
		local info = chat.players[player] or {}
		info.state = state
		info.roll = roll or info.roll
		chat.players[player] = info
	elseif kind == "won" or kind == "allPassed" then
		chat.winnerName = player
		chat.allPassed = kind == "allPassed"
		chatDrops[itemID] = nil
		local drop = ChatDropAsDrop(chat)
		Data:Archive(chat.key, drop)
		MarkFinished(chat.key)
		finishedChat[chat.key] = { key = chat.key, drop = drop, itemID = itemID }
	end
	Changed()
end)

-- ---------------------------------------------------------------- your rolls
local function OpenRoll(rollID, duration)
	local link = GetLootRollItemLink(rollID)
	rolls[rollID] = { rollID = rollID, duration = duration, link = link, itemID = ItemID(link) }
end

local function OnStartLootRoll(rollID, rollTime)
	OpenRoll(rollID, rollTime)
	M:Log("roll started: %s", tostring(rolls[rollID].link))
	Changed()
	if M.db.autoOpen then
		M:ShowWindow(1)
	end
end

local function OnCancelLootRoll(rollID)
	rolls[rollID] = nil
	Changed()
end

local function OnCancelAllLootRolls()
	wipe(rolls)
	Changed()
end

local function OnRollOnLoot(rollID, rollType)
	myPicks[rollID] = ROLL_TYPE_STATE[rollType]
	M:Log("your pick: roll %s, type %s", tostring(rollID), tostring(rollType))
	Changed()
end

-- After a /reload C_LootHistory still lists the session's drops, so their
-- keys must stay archived: only a fresh login, which starts it empty, prunes.
local function OnEnteringWorld(isInitialLogin)
	ns:Off("PLAYER_ENTERING_WORLD", OnEnteringWorld)
	if isInitialLogin then
		Data:PruneArchived()
	end
end

-- Picks up the rolls already open (after a /reload mid-roll).
function Data:Enable()
	M:On("START_LOOT_ROLL", OnStartLootRoll)
	M:On("CANCEL_LOOT_ROLL", OnCancelLootRoll)
	M:On("CANCEL_ALL_LOOT_ROLLS", OnCancelAllLootRolls)
	for _, event in ipairs({ "LOOT_HISTORY_UPDATE_DROP", "LOOT_HISTORY_UPDATE_ENCOUNTER", "LOOT_HISTORY_CLEAR_HISTORY", "GROUP_ROSTER_UPDATE" }) do
		M:On(event, Changed)
	end
	hooksecurefunc("RollOnLoot", OnRollOnLoot)
	for _, rollID in ipairs(GetActiveLootRollIDs and GetActiveLootRollIDs() or {}) do
		OpenRoll(rollID, C_Loot.GetLootRollDuration(rollID))
	end
	M:On("PLAYER_ENTERING_WORLD", OnEnteringWorld)
end

-- ---------------------------------------------------------------- the Rolling list
-- Entries: { key, drop, rollID?, encounterID?, lootListKey? }, oldest first.
function Data:GetActive()
	if M.Preview:IsActive() then
		return M.Preview:GetActive()
	end
	local entries = ScanLootHistory()

	local now = GetTime()
	for itemID, chat in pairs(chatDrops) do
		if now - chat.started > CHAT_DROP_TIMEOUT or ShadowedByHistory(itemID) then
			chatDrops[itemID] = nil
		else
			table.insert(entries, { key = chat.key, drop = ChatDropAsDrop(chat), itemID = itemID })
		end
	end
	for key, entry in pairs(finishedChat) do
		if IsLingering(key) then
			table.insert(entries, entry)
		else
			finishedChat[key] = nil
		end
	end
	for _, entry in ipairs(entries) do
		entry.finishedAt = finishedAt[entry.key]
	end

	-- Each of your roll IDs joins the first entry for the same item that has none.
	local rollIDs = {}
	for rollID in pairs(rolls) do
		table.insert(rollIDs, rollID)
	end
	table.sort(rollIDs)
	for _, rollID in ipairs(rollIDs) do
		local roll = rolls[rollID]
		local joined = false
		for _, entry in ipairs(entries) do
			if not entry.rollID and entry.itemID and entry.itemID == roll.itemID then
				entry.rollID = rollID
				joined = true
				break
			end
		end
		if not joined and roll.link then
			table.insert(entries, {
				key = "r:" .. rollID,
				rollID = rollID,
				itemID = roll.itemID,
				drop = { itemHyperlink = roll.link, playerRollState = State.NoRoll, rollInfos = {}, allPassed = false, isTied = false },
			})
		end
	end

	-- Your click shows at once, before the server confirms it.
	for _, entry in ipairs(entries) do
		local pick = entry.rollID and myPicks[entry.rollID]
		if pick and entry.drop.playerRollState == State.NoRoll then
			entry.drop.playerRollState = pick
		end
		if entry.rollID then
			local roll = rolls[entry.rollID]
			entry.duration = roll.duration
		end
	end
	return entries
end

-- 0..1 of the roll time left, or nil when unknown.
function Data:GetTimeLeft(entry)
	if entry.timeLeft then
		return entry.timeLeft
	end
	-- A finished drop: the time left before it leaves the tab.
	if entry.finishedAt then
		return Clamp(1 - (GetTime() - entry.finishedAt) / self.FINISHED_LINGER, 0, 1)
	end
	if entry.rollID and rolls[entry.rollID] and entry.duration and entry.duration > 0 then
		return Clamp(GetLootRollTimeLeft(entry.rollID) / entry.duration, 0, 1)
	end
	local drop = entry.drop
	if drop.startTime and drop.duration and drop.duration > 0 then
		local elapsed = C_LootHistory.GetLootHistoryTime() - drop.startTime
		return Clamp(1 - elapsed / drop.duration, 0, 1)
	end
	return nil
end

-- Need/Greed/Pass from the window: the preview keeps clicks to itself.
function M:Roll(entry, rollType)
	if entry.preview then
		self.Preview:Pick(entry, rollType)
	elseif entry.rollID then
		RollOnLoot(entry.rollID, rollType)
	end
end

-- ---------------------------------------------------------------- /bui debug
function Data:Snapshot(add)
	add("C_LootHistory: %s", C_LootHistory and "yes" or "MISSING")
	local encounters = C_LootHistory and C_LootHistory.GetAllEncounterInfos() or {}
	add("%d encounter(s) in loot history", #encounters)
	for _, encounter in ipairs(encounters) do
		local drops = C_LootHistory.GetSortedDropsForEncounter(encounter.encounterID) or {}
		add("  %s (id %d): %d drop(s)", tostring(encounter.encounterName), encounter.encounterID, #drops)
		for _, drop in ipairs(drops) do
			add("    %s  winner=%s  allPassed=%s  players=%d", tostring(drop.itemHyperlink),
				drop.winner and tostring(drop.winner.playerName) or "-", tostring(drop.allPassed), #drop.rollInfos)
		end
	end
	local open, chats = 0, 0
	for _ in pairs(rolls) do
		open = open + 1
	end
	for _ in pairs(chatDrops) do
		chats = chats + 1
	end
	add("open roll IDs: %d, chat-tracked drops: %d, hidden chat lines: %d, saved history: %d of %d",
		open, chats, M.Chat.secretLines, #M.db.history, self.HISTORY_MAX)
end
