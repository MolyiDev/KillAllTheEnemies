-- What both sides know of the missions (Data/Missions, PlanMissions.md): the ones on the planet, which a player may
-- host, and what one pays. THE STORY IS A LADDER, for everybody: a mission asks for the one before it finished, and then
-- for its level or its Robux. Robux skip the level, never the story. The host's own opens it; whoever they invite comes
-- along to anything.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

-- What opens missions for one player: their level, and by mission Name the ones whose goal they did, the ones whose boss
-- they killed and the ones they bought. FINISHED IS BOTH, the goal and the boss: a mission's story ends as its boss falls,
-- and the next one begins from there.
export type TStanding = {
	Level: number,
	Done: { [string]: boolean },
	Beaten: { [string]: boolean },
	Bought: { [string]: boolean },
}
-- Why a mission is shut: not in the game yet (or off), the one before it not finished, or its level not reached.
export type TLock = "Soon" | "Story" | "Level"
-- What a save keeps of a mission: its goal done, opened with Robux, its unlock seen, its BOX SNACK paid.
export type TMark = "IsDone" | "IsBought" | "IsShown" | "HasSnack"
-- What is left of a mission to finish it.
export type TLeft = "Goal" | "Boss"

local MissionsCore = {}

-- What opening a mission before its level costs in Robux, and its product (0: not on sale yet), by the mission's Name.
-- The price is the product's own: change both (tools/shop/create_missions.py --reprice).
MissionsCore.ROBUX = table.freeze({
	Drill = table.freeze({ Price = 49, Product = EProducts.MissionDrill }),
	Bravo = table.freeze({ Price = 49, Product = EProducts.MissionBravo }),
	TRex = table.freeze({ Price = 99, Product = EProducts.MissionTRex }),
}) :: { [string]: { Price: number, Product: number } }

-- The BOX SNACKS a mission's prize is taken home with the first time, whatever its difficulty.
MissionsCore.FIRST_SNACKS = 1

-- Each difficulty's share of a mission's prize, in MapsCore.DIFFICULTIES order.
MissionsCore.PRIZE_SCALES = table.freeze({ 1, 1.5, 2, 3 })

-- Every mission, the ones still to come too, in Id order: where each stands on the planet never changes.
local list: { TData.TMission } = {}
for _, mission in DataCore.Missions.Every do
	table.insert(list, mission)
end
table.sort(list, function(a, b)
	return a.Id < b.Id
end)
MissionsCore.LIST = table.freeze(list)

-- The same in the story's order, which is the order of their levels.
local story = table.clone(list)
table.sort(story, function(a, b)
	return a.Level < b.Level
end)
MissionsCore.STORY = table.freeze(story)

function MissionsCore.Of(id: number): TData.TMission?
	return DataCore.Missions.ById[id]
end

function MissionsCore.MapOf(mission: TData.TMission): MapsCore.TMap
	return MapsCore.MAPS[mission.MapName] or MapsCore.MAPS[MapsCore.DEFAULT]
end

-- Whether it can be played now: built, and neither it nor its map switched off live.
function MissionsCore.IsInGame(mission: TData.TMission): boolean
	return mission.Enabled
		and SwitchesCore.IsOn("Missions", mission.Name)
		and MapsCore.IsOn(MissionsCore.MapOf(mission))
end

-- The missions whose run goes on to the last boss there is (MapsCore.DEEP's last giant, wave 100's), in the story's order:
-- FINAL BOSS asks for him in each, on every difficulty. One added later is asked for by itself once its map has him.
local finals: { TData.TMission } = {}
for _, mission in story do
	if mission.Enabled and MapsCore.DEEP.Maps[mission.MapName] then table.insert(finals, mission) end
end
MissionsCore.FINALS = table.freeze(finals)
MissionsCore.FINAL_COUNT = #finals * #MapsCore.DIFFICULTIES

-- The feat (TProfile.Feats, a count) of beating him in mission `name` on `difficulty`.
function MissionsCore.FinalFeat(name: string, difficulty: string): string
	return `Final:{MapsCore.DifficultyKey(name, difficulty)}`
end

-- Whether `profile` has beaten him, by FINALS' order then DIFFICULTIES'.
function MissionsCore.FinalsOf(profile: TProfile.TProfile): { boolean }
	local feats = profile.Feats
	local beaten = table.create(MissionsCore.FINAL_COUNT, false)
	for row, mission in finals do
		for column, difficulty in MapsCore.DIFFICULTIES do
			local times = if feats then feats[MissionsCore.FinalFeat(mission.Name, difficulty)] else nil
			beaten[(row - 1) * #MapsCore.DIFFICULTIES + column] = (times or 0) > 0
		end
	end
	return beaten
end

-- The mission to finish before `mission`: the nearest one before it in the story that is in the game, so one switched
-- off live never shuts the rest of the story. nil: none.
function MissionsCore.GateOf(mission: TData.TMission): TData.TMission?
	local gate: TData.TMission? = nil
	for _, each in story do
		if each == mission then break end
		if MissionsCore.IsInGame(each) then gate = each end
	end
	return gate
end

function MissionsCore.StandingOf(profile: TProfile.TProfile): TStanding
	local done, beaten, bought = {}, {}, {}
	for _, mission in list do
		local name = mission.Name
		done[name] = MissionsCore.Has(profile, name, "IsDone")
		beaten[name] = MapsCore.HasKilledBoss(MapsCore.DifficultyBestsOf(profile, name))
		bought[name] = MissionsCore.Has(profile, name, "IsBought")
	end
	return { Level = profile.Level, Done = done, Beaten = beaten, Bought = bought }
end

-- What a player of `standing` has left to finish it, in whichever run: nil once it is finished.
function MissionsCore.LeftOf(mission: TData.TMission, standing: TStanding): TLeft?
	if not standing.Done[mission.Name] then return "Goal" end
	return if standing.Beaten[mission.Name] then nil else "Boss"
end

-- The name of the boss its story ends on, nil for one with none of its own.
function MissionsCore.BossOf(mission: TData.TMission): string?
	local boss = if mission.Bosses then DataCore.Enemies.ById[mission.Bosses[1]] else nil
	return if boss then boss.Name else nil
end

-- One mark of mission `name` in a profile (TProfile.Missions).
function MissionsCore.Has(profile: TProfile.TProfile, name: string, mark: TMark): boolean
	local record: any = if profile.Missions then profile.Missions[name] else nil
	return record ~= nil and record[mark] == true
end

-- Sets it in a profile being written: a write of nothing else clones only MARKS_ROOTS (DatabaseService.Update).
MissionsCore.MARKS_ROOTS = table.freeze({ "Missions" })
function MissionsCore.Mark(profile: TProfile.TProfile, name: string, mark: TMark)
	local all = profile.Missions or {}
	local record: any = all[name] or {}
	record[mark] = true
	all[name] = record
	profile.Missions = all
end

-- The missions in the game, and how many of them `profile` has finished, goal and boss.
local played = 0
for _, mission in list do
	if mission.Enabled then
		played += 1
	end
end
MissionsCore.PLAYED_COUNT = played
function MissionsCore.FinishedCount(profile: TProfile.TProfile): number
	local standing = MissionsCore.StandingOf(profile)
	local finished = 0
	for _, mission in list do
		if mission.Enabled and not MissionsCore.LeftOf(mission, standing) then
			finished += 1
		end
	end
	return finished
end

-- What keeps a host of `standing` from picking it, nil when it is open to them.
function MissionsCore.LockOf(mission: TData.TMission, standing: TStanding): TLock?
	if not MissionsCore.IsInGame(mission) then return "Soon" end
	local gate = MissionsCore.GateOf(mission)
	if gate and MissionsCore.LeftOf(gate, standing) then return "Story" end
	if standing.Level < mission.Level and not standing.Bought[mission.Name] then return "Level" end
	return nil
end

function MissionsCore.IsOpenBy(mission: TData.TMission, standing: TStanding): boolean
	return MissionsCore.LockOf(mission, standing) == nil
end

-- What it costs a host of `standing` to open it now, nil when it is not for sale to them: only the next of the story is,
-- with nothing but its level in the way.
function MissionsCore.PriceFor(mission: TData.TMission, standing: TStanding): { Price: number, Product: number }?
	local robux = MissionsCore.ROBUX[mission.Name]
	if not robux or robux.Product == 0 or not SwitchesCore.IsProductOn(robux.Product) then return nil end
	return if MissionsCore.LockOf(mission, standing) == "Level" then robux else nil
end

-- The one a host of `standing` is shown first: the furthest into the story of those open to them.
function MissionsCore.FirstFor(standing: TStanding?): TData.TMission
	local first = story[1]
	if not standing then return first end
	for _, mission in story do
		if MissionsCore.IsOpenBy(mission, standing) then first = mission end
	end
	return first
end

-- What it pays at difficulty `index` (MapsCore.DIFFICULTIES): Gems, and percents of a level.
function MissionsCore.PrizeOf(mission: TData.TMission, index: number): (number, number)
	local scale = MissionsCore.PRIZE_SCALES[index] or 1
	return math.floor(mission.Gems * scale + 0.5), math.floor(mission.Xp * scale + 0.5)
end

-- Its whole name, in capitals: "GUARD THE DRILL".
function MissionsCore.NameOf(mission: TData.TMission): string
	return table.concat(mission.Title, " ")
end

return MissionsCore
