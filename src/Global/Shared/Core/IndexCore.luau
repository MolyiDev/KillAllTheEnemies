-- The lobby's index, the same on both sides: its pages and what is on each, what a profile has discovered, and what a
-- discovery pays. Each pays once, as its page is looked at or with CLAIM ALL (the lobby's IndexService). A whole page's
-- prize is its achievement's (`Achievements`, paid by AchievementsService), so one deed is never paid twice.
--
-- **A page asks only for what can be met today**: a boss is on it once an enabled mission has it, among its own bosses
-- (TMission.Bosses) or its map's (MapsCore), as the very body met there (a version, TEnemy.VersionOf, has a card and
-- kills of its own; the boss it is a version of has none unless a mission or the tutorial brings that one too), and what
-- comes only in a boss's fight (TEnemy.ComesWith) with it. The giants past wave 20 (MapsCore.DEEP) are on it only where
-- the game has them, whatever their data's Enabled says: elsewhere nothing here lets on that there are any. A page that grows keeps what was already given: the
-- achievement and its title stay (TGoal.KeptBy), and the new entry is one more to claim.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

-- Saved in every claim's key: renaming one gives its prizes out again.
export type TPageName = "Monsters" | "Bosses" | "Events" | "Potions" | "Relics" | "Passives"

export type TEntry = {
	-- Its page's place in PAGES, and its data Id.
	Page: number,
	Id: number,
	Name: string,
	-- In TProfile.IndexClaimed: "Monsters:Mummy".
	Key: string,
	Prizes: { PrizesCore.TPrize },
	Data: any,
}

export type TPage = {
	Name: TPageName,
	Entries: { TEntry },
	ById: { [number]: TEntry },
	-- What the whole page gives: the Names of its achievements (AchievementsCore). BOSSES has one a boss, where it has any.
	Achievements: { string },
}

local IndexCore = {}

-- What a discovery pays (Balance.md section 17, "The index's prizes", where a change is argued).
local PRIZES = table.freeze({
	Monsters = table.freeze({ Gems = 25, Xp = 5 }),
	Bosses = table.freeze({ Gems = 250, Xp = 50 }),
	Events = table.freeze({ Gems = 50, Xp = 10 }),
	Potions = table.freeze({ Gems = 50, Xp = 10 }),
	Passives = table.freeze({ Gems = 25, Xp = 5 }),
})
local RELIC_PRIZES: { [number]: { Gems: number, Xp: number } } = table.freeze({
	[ERarities.Common] = table.freeze({ Gems = 25, Xp = 5 }),
	[ERarities.Rare] = table.freeze({ Gems = 50, Xp = 10 }),
	[ERarities.Epic] = table.freeze({ Gems = 100, Xp = 15 }),
	[ERarities.Legendary] = table.freeze({ Gems = 200, Xp = 25 }),
})

-- The achievement of the whole index: what everything found gives is its prizes.
IndexCore.WHOLE = "Curator"
-- Whether the whole index asks for the giants past wave 20 too, the last of them wave 100's: false leaves them out of its
-- count, found or not, and nothing else.
IndexCore.DOES_WHOLE_ASK_GIANTS = true

-- The bosses only the tutorial brings, played once and never again: whoever missed it finds one by beating another
-- version of it (TutorialBossOf), or the whole index would be out of their reach for good.
local TUTORIAL_BOSSES: { [number]: boolean } = table.freeze({ [EEnemiesIds.TRex] = true })

-- The missions played, in the story's order.
local PLAYED: { TData.TMission } = {}
for _, mission in MissionsCore.STORY do
	if mission.Enabled then table.insert(PLAYED, mission) end
end

-- The giants past a run's first boss, by data Id: none where the game does not have them.
local GIANTS: { [number]: true } = {}
if MapsCore.HasDeep() then
	for _, giant in MapsCore.DEEP.Giants do
		GIANTS[giant] = true
	end
end

-- Whether `enemyId` is one of the giants of the game as it is here.
function IndexCore.IsGiant(enemyId: number): boolean
	return GIANTS[enemyId] == true
end

local function bossesOf(mission: TData.TMission): { number }
	local map = MapsCore.MAPS[mission.MapName]
	return mission.Bosses or (if map then map.Bosses else {})
end

-- The bosses (enemy Ids) of every mission played: each as it is met there, and those with the type each counts as.
local MET_BOSSES, PLAYED_BOSSES = (function()
	local met: { [number]: true }, played: { [number]: true } = {}, {}
	for _, mission in PLAYED do
		for _, bossId in bossesOf(mission) do
			met[bossId] = true
			played[bossId] = true
			played[DataCore.KindOf(bossId)] = true
		end
		if MapsCore.DEEP.Maps[mission.MapName] then
			for giant in GIANTS do
				met[giant] = true
				played[giant] = true
			end
		end
	end
	return table.freeze(met), table.freeze(played)
end)()

-- Whether a boss (its data Id) can be met: some mission has it, in whatever version. Asked of one version (the Crystal
-- T-Rex), that one alone.
function IndexCore.IsBossPlayed(bossId: number): boolean
	return PLAYED_BOSSES[bossId] == true
end

-- Whether the tutorial is the one place `enemy` is met.
function IndexCore.IsTutorialOnly(enemy: TData.TEnemy): boolean
	return TUTORIAL_BOSSES[enemy.Id] == true and not MET_BOSSES[enemy.Id]
end

-- The boss of the tutorial's alone that `enemy` is another version of, nil for none.
function IndexCore.TutorialBossOf(enemy: TData.TEnemy): TData.TEnemy?
	local boss = if enemy.VersionOf then DataCore.Enemies.ById[enemy.VersionOf] else nil
	return if boss and IndexCore.IsTutorialOnly(boss) then boss else nil
end

-- Whether `enemy` comes in `mission`: a boss where it is the boss, what comes with one where that boss is in any version,
-- and the rest on their maps.
local function comesIn(enemy: TData.TEnemy, mission: TData.TMission): boolean
	if GIANTS[enemy.Id] then return MapsCore.DEEP.Maps[mission.MapName] == true end
	if enemy.IsBoss then return table.find(bossesOf(mission), enemy.Id) ~= nil end
	if enemy.ComesWith then
		local kind = DataCore.KindOf(enemy.ComesWith)
		for _, bossId in bossesOf(mission) do
			if DataCore.KindOf(bossId) == kind then return true end
		end
		return false
	end
	return enemy.Maps == nil or table.find(enemy.Maps, mission.MapName) ~= nil
end

-- The maps (MapsCore's names) `enemy` is met on, in the story's order: only those a mission is played on, so none for
-- one of the tutorial's alone.
function IndexCore.MapsOf(enemy: TData.TEnemy): { string }
	local maps = {}
	for _, mission in PLAYED do
		if comesIn(enemy, mission) and not table.find(maps, mission.MapName) then
			table.insert(maps, mission.MapName)
		end
	end
	return maps
end

-- The place in the story of the first mission `enemy` comes in: 0, before them all, for the tutorial's, and past them all
-- for one in none and for the giants, who come once a mission's own boss is down.
local function firstMission(enemy: TData.TEnemy): number
	if IndexCore.IsTutorialOnly(enemy) then return 0 end
	if GIANTS[enemy.Id] then return #PLAYED + 1 end
	for index, mission in PLAYED do
		if comesIn(enemy, mission) then return index end
	end
	return #PLAYED + 1
end

-- An event's prop and a treasure body are the index's events, never its monsters.
local function isListed(enemy: TData.TEnemy): boolean
	if enemy.IsProp or enemy.Treasure then return false end
	if enemy.IsBoss then return MET_BOSSES[enemy.Id] == true or TUTORIAL_BOSSES[enemy.Id] == true end
	return enemy.ComesWith == nil or IndexCore.IsBossPlayed(enemy.ComesWith)
end

local function byId(a: { Id: number }, b: { Id: number }): boolean
	return a.Id < b.Id
end

-- In the order the game brings them: the story's first mission each comes in, then the wave it first comes on there.
local function byArrival(a: TData.TEnemy, b: TData.TEnemy): boolean
	local first, second = firstMission(a), firstMission(b)
	if first ~= second then return first < second end
	if a.IntroRound ~= b.IntroRound then return a.IntroRound < b.IntroRound end
	return a.Id < b.Id
end

-- Every enemy the index may speak of, by Id: those in the game, and its giants where it has them.
IndexCore.ENEMIES = (function(): { TData.TEnemy }
	local list = {}
	for _, enemy in DataCore.Enemies.Every do
		if enemy.Enabled or GIANTS[enemy.Id] then table.insert(list, enemy) end
	end
	return table.freeze(list)
end)()

local function enemies(isBoss: boolean): { TData.TEnemy }
	local list = {}
	for _, enemy in IndexCore.ENEMIES do
		if (enemy.IsBoss == true) == isBoss and isListed(enemy) then table.insert(list, enemy) end
	end
	table.sort(list, byArrival)
	return list
end

local function sorted<T>(all: { T }): { T }
	local list = table.clone(all)
	table.sort(list, byId :: any)
	return list
end

local function newPage(order: number, name: TPageName, records: { any }, achievements: { string }): TPage
	local entries = table.create(#records)
	local entryById: { [number]: TEntry } = {}
	for index, data in records do
		local pays = if name == "Relics"
			then RELIC_PRIZES[data.Rarity] or RELIC_PRIZES[ERarities.Common]
			else PRIZES[name]
		local entry: TEntry = table.freeze({
			Page = order,
			Id = data.Id,
			Name = data.Name,
			Key = `{name}:{data.Name}`,
			Prizes = table.freeze({ PrizesCore.Gems(pays.Gems), PrizesCore.Xp(pays.Xp) }),
			Data = data,
		})
		entries[index] = entry
		entryById[data.Id] = entry
	end

	return table.freeze({
		Name = name,
		Entries = table.freeze(entries),
		ById = table.freeze(entryById),
		Achievements = table.freeze(achievements),
	}) :: any
end

local BOSSES = enemies(true)
-- The achievement each boss's fall gives, by its Id: the page asks for one once that boss can be met. The Red Queen's
-- fall counts as the Spider Queen's (DataCore.KindOf) and has none of its own.
local BOSS_ACHIEVEMENTS: { [number]: string } = table.freeze({
	[EEnemiesIds.BrokenTRex] = "BoneToPick",
	[EEnemiesIds.CrystalTRex] = "Extinct",
	[EEnemiesIds.SpiderQueen] = "BugSpray",
})
local bossAchievements = {}
for _, boss in BOSSES do
	local own = BOSS_ACHIEVEMENTS[boss.Id]
	if own then table.insert(bossAchievements, own) end
end

-- The index's tabs, in order. A page's place is its number on the network: append, never reorder.
IndexCore.PAGES = table.freeze({
	newPage(1, "Monsters", enemies(false), { "MonsterExpert" }),
	newPage(2, "Bosses", BOSSES, bossAchievements),
	newPage(3, "Events", DataCore.Events.All, { "SeenItAll" }),
	newPage(4, "Potions", DataCore.Potions.All, { "PotionMaster" }),
	newPage(5, "Relics", sorted(DataCore.Relics.All), { "RelicHunter" }),
	newPage(6, "Passives", sorted(DataCore.Upgrades.All), { "PoweredUp" }),
}) :: { TPage }

IndexCore.ByName = {} :: { [string]: TPage }
IndexCore.TOTAL = 0
for _, each in IndexCore.PAGES do
	IndexCore.ByName[each.Name] = each
	IndexCore.TOTAL += #each.Entries
end
if not IndexCore.DOES_WHOLE_ASK_GIANTS then
	for _ in GIANTS do
		IndexCore.TOTAL -= 1
	end
end
table.freeze(IndexCore.ByName)

-- What `profile` keeps of `page`'s things, by data Name: one in it is discovered.
local function foundIn(profile: TProfile.TProfile, page: TPage): { [string]: any }?
	local name = page.Name
	if name == "Monsters" or name == "Bosses" then return profile.Index end
	if name == "Events" then return profile.Events end
	if name == "Relics" then return profile.Relics end
	if name == "Passives" then return profile.Passives end
	return if profile.Mutation then profile.Mutation.Found else nil
end

-- How many of `page`'s things `profile` has discovered.
function IndexCore.FoundCount(profile: TProfile.TProfile, page: TPage): number
	local found = foundIn(profile, page)
	if not found then return 0 end
	local count = 0
	for _, entry in page.Entries do
		if found[entry.Name] then
			count += 1
		end
	end

	return count
end

function IndexCore.TotalFound(profile: TProfile.TProfile): number
	local count = 0
	for _, each in IndexCore.PAGES do
		count += IndexCore.FoundCount(profile, each)
	end
	if not IndexCore.DOES_WHOLE_ASK_GIANTS and profile.Index then
		for giant in GIANTS do
			if profile.Index[DataCore.Enemies.ById[giant].Name] then
				count -= 1
			end
		end
	end

	return count
end

-- What `profile` has discovered and was never paid for: of page `order`, or of the whole index for 0. A number that
-- names no page gives nothing.
function IndexCore.ReadyOf(profile: TProfile.TProfile, order: number): { TEntry }
	local claimed = profile.IndexClaimed or {}
	local ready = {}
	for index, each in IndexCore.PAGES do
		if order ~= 0 and order ~= index then continue end
		local found = foundIn(profile, each)
		if not found then continue end
		for _, entry in each.Entries do
			if found[entry.Name] and not claimed[entry.Key] then table.insert(ready, entry) end
		end
	end

	return ready
end

return table.freeze(IndexCore)
