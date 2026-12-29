-- The maps. Every map is played in the one Game place (EPlaceIds.Game), which places the map its party queued for
-- from ServerStorage.Maps by name. Records are kept per map and party category.
--
-- LIST's order is the map's number on the network (append, never reorder) and the order they are played in: each
-- opens on the player's level and on beating the boss of the map before it.
--
-- A map or a difficulty switched off live (SwitchesCore) keeps its number and is closed to everybody, and locks nothing
-- behind it: what comes after asks for the nearest one before it that can still be beaten, and the first one left on is
-- open to all. SwitchesCatalog never lets the last of either go.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local TProfile = require(ReplicatedStorage.Types.TProfile)

export type TMap = {
	-- Also the map's Model under ServerStorage.Maps in the Game place.
	Name: string,
	DisplayName: string,
	-- What opens it: the player's level, and how many times they were in the run as the boss of the map before it in
	-- LIST fell (TProfile.BossKills). 0 and 0 is always open.
	UnlockLevel: number,
	UnlockBossKills: number,
	-- Its bosses (enemy data ids), taking turns as a run's bosses come: the easier first. A mission with bosses of its own
	-- (TMission.Bosses) plays those instead.
	Bosses: { number },
	-- Where it really is on the planet (MissionMapController/Turn.Place's degrees), whatever its missions' places on the
	-- mission map: nil falls back to those (Assets/models/Lobby/Planet/isle.py: change both).
	At: { Yaw: number, Pitch: number }?,
}

local MapsCore = {}

-- The difficulties a host can pick for a party, in the order the lobby offers them. The index is the difficulty's
-- number on the network (append, never reorder); the name is what travels to the match and is saved.
MapsCore.DIFFICULTIES = table.freeze({ "Normal", "Hard", "Nightmare", "Hell" })
-- A boss comes once the bodies of this many waves since the last one are killed, sooner with time
-- (RoundCore.GetWayShare).
MapsCore.BOSS_EVERY = 20
-- What comes after a run's first boss for who stays (the Game place's DeepCore, which plays it): the maps that have it, and
-- the run's bosses by their number in it. Here, for the lobby's index too.
MapsCore.DEEP = table.freeze({
	-- Whether the live game has it: the one place it is turned on. Off, it is still on in Studio and in the test places.
	IsLive = false,
	Maps = table.freeze({ SpiderCave = true, FossilDig = true }) :: { [string]: true },
	Giants = table.freeze({
		[2] = EEnemiesIds.CrystalGiant,
		[3] = EEnemiesIds.MoltenGiant,
		[4] = EEnemiesIds.ShatteredGiant,
		[5] = EEnemiesIds.TheCore,
	}) :: { [number]: number },
})
-- Which boss of a run opens each difficulty of a mission, killed in that mission on the one before it (0 is open from
-- the start): every mission has a ladder of its own.
-- Said as a boss everywhere, never as its wave: reaching wave 20 is not killing what comes in it.
MapsCore.UNLOCK_BOSSES = table.freeze({ 0, 1, 2, 2 })
local BOSS_MARKS = table.freeze({ "1ST", "2ND" })
MapsCore.LIST = table.freeze({
	-- No mission is played on it, so the lobby offers it nobody.
	table.freeze({
		Name = "Baseplate",
		DisplayName = "Baseplate",
		UnlockLevel = 0,
		UnlockBossKills = 0,
		Bosses = table.freeze({ EEnemiesIds.SpiderQueen, EEnemiesIds.TRex }),
	}),
	-- The tutorial's, Rescue Bravo's and the T-Rex's: until one of those two is built the lobby offers it nobody.
	table.freeze({
		Name = "FossilDig",
		DisplayName = "Fossil Dig",
		UnlockLevel = 0,
		UnlockBossKills = 0,
		-- As the tutorial's Cannon left him: the whole one (TRex) is the tutorial's alone.
		Bosses = table.freeze({ EEnemiesIds.BrokenTRex }),
		At = table.freeze({ Yaw = -4.2, Pitch = 0 }),
	}),
	-- Under the dig, on the same island (PlanMissions.md, "The roots"): the first two missions'.
	table.freeze({
		Name = "SpiderCave",
		DisplayName = "Spider Cave",
		UnlockLevel = 0,
		UnlockBossKills = 0,
		Bosses = table.freeze({ EEnemiesIds.SpiderQueen }),
		-- The mine's mouth, on the island's other side from the dig's pit.
		At = table.freeze({ Yaw = -6.8, Pitch = 0.2 }),
	}),
}) :: { TMap }
-- The map played when nobody came from the lobby (Studio, a party whose token could not be read), and a mission's when
-- its own is unknown.
MapsCore.DEFAULT = "SpiderCave"
-- The map the tutorial is made on: its scenes, crystals and pit are this one's.
MapsCore.TUTORIAL = "FossilDig"

local maps: { [string]: TMap } = {}
local indexes: { [string]: number } = {}
for index, map in MapsCore.LIST do
	maps[map.Name] = map
	indexes[map.Name] = index
end

MapsCore.MAPS = table.freeze(maps)
MapsCore.INDEX = table.freeze(indexes)

-- Whether this server or client has any of DEEP: the same for as long as it runs (the live switch is DeepCore.IsOn's).
function MapsCore.HasDeep(): boolean
	return MapsCore.DEEP.IsLive or EPlaceIds.IsTest or RunService:IsStudio()
end

function MapsCore.IsOn(map: TMap): boolean
	return SwitchesCore.IsOn("Maps", map.Name)
end

-- The first map left on: what a pad starts on, and what is played in place of one switched off on the way to it.
function MapsCore.FirstOn(): TMap
	for _, map in MapsCore.LIST do
		if MapsCore.IsOn(map) then return map end
	end
	return MapsCore.LIST[1]
end

-- `difficulty` if it is on, or else the nearest easier one that is, or the first one left on.
function MapsCore.DifficultyOn(difficulty: string): string
	for index = table.find(MapsCore.DIFFICULTIES, difficulty) or 1, 1, -1 do
		local easier = MapsCore.DIFFICULTIES[index]
		if SwitchesCore.IsOn("Difficulties", easier) then return easier end
	end
	for _, each in MapsCore.DIFFICULTIES do
		if SwitchesCore.IsOn("Difficulties", each) then return each end
	end
	return MapsCore.DIFFICULTIES[1]
end

-- "Solo" for one, "Squad" for more: records are compared within a category, never across.
function MapsCore.RecordKey(mapName: string, playerCount: number): string
	return `{mapName}:{if playerCount <= 1 then "Solo" else "Squad"}`
end

-- The map played before `map`, whose boss opens it; nil for the first.
function MapsCore.PreviousOf(map: TMap): TMap?
	local index = indexes[map.Name]
	return if index then MapsCore.LIST[index - 1] else nil
end

-- Whether a boss can be beaten on `map` now: on, with one of its bosses on.
local function canBeBeaten(map: TMap): boolean
	if not MapsCore.IsOn(map) then return false end
	for _, id in map.Bosses do
		local boss = DataCore.Enemies.ById[id]
		if boss and boss.Enabled and SwitchesCore.IsEnemyOn(boss) then return true end
	end
	return false
end

-- The map whose boss opens `map` as things stand: the nearest before it that can be beaten, nil when none can (its
-- level alone opens it).
function MapsCore.GateOf(map: TMap): TMap?
	for index = (indexes[map.Name] or 1) - 1, 1, -1 do
		local before = MapsCore.LIST[index]
		if canBeBeaten(before) then return before end
	end
	return nil
end

-- Whether it asks for anything: the first map is open from the start, and has no unlock to play.
function MapsCore.HasRequirement(map: TMap): boolean
	return map.UnlockLevel > 0 or map.UnlockBossKills > 0
end

-- From the player's level and their boss kills by map name: the client has these (Lobby.MapRecords and Profile.Sync),
-- not the profile.
function MapsCore.IsUnlockedBy(map: TMap, level: number, bossKills: { [string]: number }): boolean
	if not MapsCore.IsOn(map) then return false end
	if map == MapsCore.FirstOn() then return true end
	if level < map.UnlockLevel then return false end
	if map.UnlockBossKills <= 0 then return true end
	local previous = MapsCore.PreviousOf(map)
	-- What was earned on the map before it counts whatever its switch says.
	if previous == nil or (bossKills[previous.Name] or 0) >= map.UnlockBossKills then return true end
	local gate = MapsCore.GateOf(map)
	return gate == nil or (bossKills[gate.Name] or 0) >= map.UnlockBossKills
end

function MapsCore.IsUnlocked(profile: TProfile.TProfile, mapName: string): boolean
	local map = MapsCore.MAPS[mapName]
	if not map then return false end
	return MapsCore.IsUnlockedBy(map, profile.Level, profile.BossKills or {})
end

-- The key of TProfile.DifficultyBest ("Crystals:Hard"), from the mission's Name (TMission).
function MapsCore.DifficultyKey(missionName: string, difficulty: string): string
	return `{missionName}:{difficulty}`
end

-- The difficulty whose boss opens number `difficultyIndex` as things stand: the nearest easier one left on, nil with
-- none (it is open).
local function easierOn(difficultyIndex: number): number?
	for index = difficultyIndex - 1, 1, -1 do
		if SwitchesCore.IsOn("Difficulties", MapsCore.DIFFICULTIES[index]) then return index end
	end
	return nil
end

-- The name of the one whose boss opens it, for the words.
-- `template` in a client's translation (UI/Translate's T) when it passes one, its {gaps} filled from `values`.
local function filled(translate: ((string) -> string)?, template: string, values: { [string]: any }): string
	local line = if translate then translate(template) else template
	return (string.gsub(line, "{(%w+)}", values))
end

local function gateNameOf(difficultyIndex: number): string
	return MapsCore.DIFFICULTIES[easierOn(difficultyIndex) or 1]
end

-- What a kill of boss `bossNumber` of a run writes as its difficulty's best (TProfile.DifficultyBest): the wave a squad
-- killing fast meets it on, so the bests saved while a boss came every BOSS_EVERY waves (the farthest wave cleared)
-- read the same.
function MapsCore.BossBest(bossNumber: number): number
	return bossNumber * MapsCore.BOSS_EVERY
end

-- Whether those bests hold a boss killed, on any difficulty.
function MapsCore.HasKilledBoss(bests: { number }?): boolean
	for _, best in bests or {} do
		if best >= MapsCore.BossBest(1) then return true end
	end
	return false
end

-- From the mission's best at each difficulty (TProfile.DifficultyBest, BossBest), in DIFFICULTIES order
-- (Lobby.MapRecords; nil before they came): the client has these, not the profile.
function MapsCore.IsDifficultyOpenBy(difficultyIndex: number, bests: { number }?): boolean
	local difficulty = MapsCore.DIFFICULTIES[difficultyIndex]
	if difficulty and not SwitchesCore.IsOn("Difficulties", difficulty) then return false end
	local easier = easierOn(difficultyIndex)
	if not easier then return true end
	if not bests then return false end
	-- What was beaten on the one right before it counts whatever its switch says.
	local wave = MapsCore.UNLOCK_BOSSES[difficultyIndex] * MapsCore.BOSS_EVERY
	return math.max(bests[difficultyIndex - 1] or 0, bests[easier] or 0) >= wave
end

-- The difficulty whose boss opens `difficultyIndex` as things stand, nil for one open from the start.
function MapsCore.DifficultyGate(difficultyIndex: number): number?
	return easierOn(difficultyIndex)
end

-- The hardest one open by those bests (its place in DIFFICULTIES).
function MapsCore.HardestOpenBy(bests: { number }?): number
	for index = #MapsCore.DIFFICULTIES, 2, -1 do
		if MapsCore.IsDifficultyOpenBy(index, bests) then return index end
	end
	return 1
end

-- A mission's bests off the profile, in DIFFICULTIES order.
function MapsCore.DifficultyBestsOf(profile: TProfile.TProfile, missionName: string): { number }
	local saved = profile.DifficultyBest or {}
	local bests = table.create(#MapsCore.DIFFICULTIES)
	for each, name in MapsCore.DIFFICULTIES do
		bests[each] = saved[MapsCore.DifficultyKey(missionName, name)] or 0
	end
	return bests
end

function MapsCore.IsDifficultyOpen(profile: TProfile.TProfile, missionName: string, difficulty: string): boolean
	local index = table.find(MapsCore.DIFFICULTIES, difficulty)
	if not index then return false end
	return MapsCore.IsDifficultyOpenBy(index, MapsCore.DifficultyBestsOf(profile, missionName))
end

function MapsCore.HardestOpen(profile: TProfile.TProfile, missionName: string): number
	return MapsCore.HardestOpenBy(MapsCore.DifficultyBestsOf(profile, missionName))
end

-- What a locked difficulty asks for, by the mission's `bests`. One whose own gate is still locked says only which to
-- unlock first: what it asks for is told once that one is open.
function MapsCore.DifficultyRequirementText(
	difficultyIndex: number,
	bests: { number }?,
	translate: ((string) -> string)?
): string
	local function wordOf(index: number): string
		local difficulty = MapsCore.DIFFICULTIES[index] or MapsCore.DIFFICULTIES[1]
		return if translate then translate(difficulty) else difficulty
	end
	if not SwitchesCore.IsOn("Difficulties", MapsCore.DIFFICULTIES[difficultyIndex] or MapsCore.DIFFICULTIES[1]) then
		return filled(translate, "{difficulty} is closed for now", { difficulty = wordOf(difficultyIndex) })
	end

	-- The first of the ladder still locked: this one, or one before it.
	local first, gate = difficultyIndex, easierOn(difficultyIndex)
	while gate and not MapsCore.IsDifficultyOpenBy(gate, bests) do
		first, gate = gate, easierOn(gate)
	end
	if first ~= difficultyIndex then
		return filled(translate, "Unlock {difficulty} on this mission first", { difficulty = wordOf(first) })
	end

	local values = { gate = wordOf(gate or 1), difficulty = wordOf(difficultyIndex) }
	-- One sentence a boss, so a language words its own "first" and "second".
	if MapsCore.UNLOCK_BOSSES[difficultyIndex] == 2 then
		return filled(translate, "Defeat the second boss of this mission on {gate} to play {difficulty}", values)
	end
	return filled(translate, "Defeat the first boss of this mission on {gate} to play {difficulty}", values)
end

-- The same for its card, in two lines: the boss, and where.
function MapsCore.DifficultyCardText(difficultyIndex: number): (string, string)
	if not SwitchesCore.IsOn("Difficulties", MapsCore.DIFFICULTIES[difficultyIndex]) then return "CLOSED", "FOR NOW" end
	local boss = BOSS_MARKS[MapsCore.UNLOCK_BOSSES[difficultyIndex]]
	return `BEAT {boss} BOSS`, `ON {string.upper(gateNameOf(difficultyIndex))}`
end

-- What a refusal to join a locked map's party says (GDD 8: show the exact requirement), in a client's translation when
-- it passes one.
function MapsCore.RequirementText(map: TMap, translate: ((string) -> string)?): string
	local name = if translate then translate(map.DisplayName) else map.DisplayName
	if not MapsCore.IsOn(map) then return filled(translate, "{map} is closed for now", { map = name }) end
	local previous = MapsCore.GateOf(map)
	if map.UnlockBossKills <= 0 or not previous then
		return filled(translate, "Reach level {level}", { level = map.UnlockLevel })
	end
	local gate = if translate then translate(previous.DisplayName) else previous.DisplayName
	return filled(
		translate,
		"Reach level {level} and beat the boss of {map} {count} times",
		{ level = map.UnlockLevel, map = gate, count = map.UnlockBossKills }
	)
end

return MapsCore
