-- What both sides know of the missions (Data/Missions, PlanMissions.md): the ones on the planet, which a player may
-- host, and what one pays. The host's level opens a mission; whoever they invite comes along whatever theirs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local TData = require(ReplicatedStorage.Types.TData)

local MissionsCore = {}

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

function MissionsCore.Of(id: number): TData.TMission?
	return DataCore.Missions.ById[id]
end

function MissionsCore.MapOf(mission: TData.TMission): MapsCore.TMap
	return MapsCore.MAPS[mission.MapName] or MapsCore.MAPS[MapsCore.DEFAULT]
end

-- Whether a host of `level` may pick it: built, its map on, and their level reached.
function MissionsCore.IsOpenBy(mission: TData.TMission, level: number): boolean
	return mission.Enabled and MapsCore.IsOn(MissionsCore.MapOf(mission)) and level >= mission.Level
end

-- The one a host of `level` is shown first: the last of those open to them, the newest they reached.
function MissionsCore.FirstFor(level: number): TData.TMission
	local first = list[1]
	for _, mission in list do
		if not MissionsCore.IsOpenBy(mission, level) then continue end
		if mission.Level >= first.Level then first = mission end
	end
	return first
end

-- What it pays at difficulty `index` (MapsCore.DIFFICULTIES): Gems, and percents of a level.
function MissionsCore.PrizeOf(mission: TData.TMission, index: number): (number, number)
	local scale = MissionsCore.PRIZE_SCALES[index] or 1
	return math.floor(mission.Gems * scale + 0.5), math.floor(mission.Xp * scale + 0.5)
end

-- What one not open says of itself.
function MissionsCore.ClosedText(mission: TData.TMission): string
	return if mission.Enabled then `LEVEL {mission.Level}` else "COMING SOON"
end

return MissionsCore
