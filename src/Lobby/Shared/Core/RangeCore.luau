-- The lobby's shooting range, as both sides see it: the hall off the plaza (Workspace.Lobby.Map.Range), the box a
-- player is in it inside, the booths TRY takes a player to, and its dummies: one per Model under Range.Targets, which
-- holds only its Stand (the monster on it is the stand-in's rig, drawn by each client), numbered by the number in its
-- name, which is what lets the network name one with a byte. A dummy is a first-wave monster's stand-in (its health,
-- sounds and shape), a tough one the Stone Colossus's (its shape and sounds, TOUGH_HEALTH), some swaying side to side by the server's clock so both sides have it in the
-- same place, and down for a moment once killed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

export type TDummy = {
	-- The number in its name: what the server and every client name it by (GatherDummies).
	Index: number,
	-- What a sway moves, and where it rests from Home.
	Stand: BasePart,
	StandOffset: CFrame,
	-- On the stand's top, its -Z toward the firing line.
	Home: CFrame,
	SwayStuds: number,
	SwayPeriod: number,
	-- The monster it stands in for (STAND_IN, or TOUGH_STAND_IN for a tough one), and its shape: (chest height,
	-- height, half width) over the feet, off that monster's rig (standInAim).
	Enemy: TData.TEnemy,
	Aim: vector,
	-- It strikes at whoever comes up to it (BITERS).
	IsBiter: boolean,
	-- Its whole health: HEALTH, or TOUGH_HEALTH for a tough one (TOUGH).
	MaxHealth: number,
	-- A tough one stands through a shove and is poisoned as a boss is.
	IsTough: boolean,
}

local RangeCore = {}

-- The middle of the hall, on the plaza's axis: the plaza is down its -X, the targets up its +X. The box takes in the
-- corridor in from the plaza (x -5..32), which is only CORRIDOR_HALF wide either side of the axis up to
-- CORRIDOR_END: the black market's cave stands against the corridor's south wall, and a box as wide as the hall
-- there armed whoever walked along the cave's north side.
local ORIGIN = CFrame.new(97.5, 0, -13)
local BOUNDS_MIN = Vector3.new(-102.5, -4, -45)
local BOUNDS_MAX = Vector3.new(102.5, 30, 45)
local CORRIDOR_END = -65.5
local CORRIDOR_HALF = 10
-- An enemy's chest share of its height (EnemiesCore's AIM_CHEST_FRACTION).
local AIM_CHEST_FRACTION = 0.65

-- The monster a dummy stands in for: a first wave's body takes as many shots here as in a match.
RangeCore.STAND_IN = DataCore.Enemies.ById[EEnemiesIds.Basic]
RangeCore.HEALTH = RangeCore.STAND_IN.BaseMaxHealth
-- The monster a tough dummy stands in for: the waves' miniboss, the one built to take a long time to put down.
RangeCore.TOUGH_STAND_IN = DataCore.Enemies.ById[EEnemiesIds.StoneColossus]
-- A tough dummy's health: what the best gun takes about half a minute to empty, so a debuff is seen working on it.
RangeCore.TOUGH_HEALTH = 30000
-- A blow worth this many times a body's health bursts it (EnemiesService's OVERKILL_DAMAGE_RATIO).
RangeCore.OVERKILL_RATIO = 4

-- A killed dummy goes over in FALL, lies for HOLD and is back up after RISE; hits pass through it all that time.
RangeCore.FALL_SECONDS = 0.18
RangeCore.HOLD_SECONDS = 1.6
RangeCore.RISE_SECONDS = 0.45
RangeCore.DOWN_SECONDS = RangeCore.FALL_SECONDS + RangeCore.HOLD_SECONDS + RangeCore.RISE_SECONDS

-- Every class ability, the ultimate too, comes back this long after its cast is done in the range
-- (RangeAbilitiesService): the range is for trying them, so nothing waits long. Its card's shade counts it down.
RangeCore.ABILITY_QUICK_SECONDS = 2

-- Where TRY stands a player: a spot behind the counter in front of a lane of dummies, root height, facing the
-- targets. The two in the middle first: the first free one is taken.
RangeCore.BOOTHS = table.freeze({
	CFrame.lookAlong(Vector3.new(48.5, 3, -20.5), Vector3.xAxis),
	CFrame.lookAlong(Vector3.new(48.5, 3, -5.5), Vector3.xAxis),
	CFrame.lookAlong(Vector3.new(48.5, 3, -35.5), Vector3.xAxis),
	CFrame.lookAlong(Vector3.new(48.5, 3, 9.5), Vector3.xAxis),
})

-- The dummies that sway, by Model name: how far each side of home and seconds a full swing.
local SWAYS: { [string]: { Studs: number, Period: number } } = table.freeze({
	Target3 = { Studs = 5, Period = 3.2 },
	Target6 = { Studs = 5, Period = 4.4 },
	Target9 = { Studs = 4.5, Period = 2.8 },
	Target12 = { Studs = 5, Period = 5 },
})

-- The dummies that strike at whoever comes up to them, by Model name: copies of Target7 stood just past the counter
-- between the booths' lanes (tools/lobby/range_biters.py), so a player tries their pieces' tricks by walking up to one.
-- Only the tricks' range health takes their blows (RangeTricksService).
local BITERS: { [string]: true } = table.freeze({ Target34 = true, Target35 = true, Target36 = true })

-- The tough dummies, by Model name: Target37, alone at the back between the hordes, to watch a debuff work on, which
-- every other dummy dies before showing (tools/lobby/range_hordes.py).
local TOUGH: { [string]: true } = table.freeze({ Target37 = true })

-- A biter's blow, as both sides time it: it winds up once a body stands this close to its feet across the floor (a
-- player leaning on the counter in front of it, never one at a booth), its arms come down WINDUP later on a body still
-- within HIT_REACH, and it can go again COOLDOWN after that. A body this close (WATCH) it turns to and reaches for.
RangeCore.BITE = table.freeze({
	REACH = 6.5,
	HIT_REACH = 7.5,
	WINDUP = 0.55,
	COOLDOWN = 1.1,
	WATCH = 16,
	-- Over or under its feet by more than this, a body is out of its reach.
	HEIGHT = 6,
})

local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Include

local function findRange(): Instance?
	local lobby = Workspace:FindFirstChild("Lobby")
	local map = if lobby then lobby:FindFirstChild("Map") else nil
	return if map then map:FindFirstChild("Range") else nil
end

-- Whether `position` is in the range.
function RangeCore.IsInside(position: Vector3): boolean
	local at = ORIGIN:PointToObjectSpace(position)
	return at.X >= BOUNDS_MIN.X
		and at.X <= BOUNDS_MAX.X
		and at.Y >= BOUNDS_MIN.Y
		and at.Y <= BOUNDS_MAX.Y
		and at.Z >= BOUNDS_MIN.Z
		and at.Z <= BOUNDS_MAX.Z
		and (at.X >= CORRIDOR_END or math.abs(at.Z) <= CORRIDOR_HALF)
end

-- What a shot in the range stops on (sightCast): the hall and its door, never a dummy, which is shot by its aim
-- shape; and the SHOP's room, where the theatre's shows land their effects on its case's floor (the lobby's effects
-- modules are handed these params once). Nil until the hall is in the place.
function RangeCore.SightParams(): RaycastParams?
	local range = findRange()
	local hall = if range then range:FindFirstChild("Hall") else nil
	local door = if range then range:FindFirstChild("Door") else nil
	if not hall then return nil end
	local list = { hall }
	if door then table.insert(list, door) end
	local buildings = (range :: Instance).Parent:FindFirstChild("Buildings")
	local shop = if buildings then buildings:FindFirstChild("SHOP") else nil
	if shop then table.insert(list, shop) end
	sightParams.FilterDescendantsInstances = list
	return sightParams
end

local function numberOf(model: Instance): number
	return tonumber(string.match(model.Name, "%d+")) or 0
end

-- A stand-in's shape over its feet, measured off its rig as a match measures an enemy's (EnemiesCore.AimShape),
-- so a shot is scored against the body drawn; its CollisionSize while the rig is not in the place.
local function standInAim(enemy: TData.TEnemy): vector
	local models = ReplicatedStorage:FindFirstChild("Models")
	local enemies = if models then models:FindFirstChild("Enemies") else nil
	local rig = if enemies then enemies:FindFirstChild(enemy.ModelName) else nil
	local size = if rig and rig:IsA("Model") then rig:GetExtentsSize() else enemy.CollisionSize
	return vector.create(size.Y * AIM_CHEST_FRACTION, size.Y, math.max(size.X, size.Z) * 0.5)
end

-- The dummies, each at its rest pose: read before anything has moved them. Empty until the range is in the place.
-- Keyed by the number in each one's name (Target5 is 5), the id the server and every client name it by, never by a
-- place in a list: the lobby streams, so a client may not hold every dummy the server does.
function RangeCore.GatherDummies(): { [number]: TDummy }
	local range = findRange()
	local holder = if range then range:FindFirstChild("Targets") else nil
	if not holder then return {} end

	local aim, toughAim = standInAim(RangeCore.STAND_IN), standInAim(RangeCore.TOUGH_STAND_IN)
	local dummies = {}
	for _, model in holder:GetChildren() do
		local stand = if model:IsA("Model") then model:FindFirstChild("Stand") else nil
		if not stand or not stand:IsA("BasePart") then continue end
		local feet = stand.Position + Vector3.new(0, stand.Size.Y / 2, 0)
		-- A stand's -Z is the way its monster faces, down the hall at the booths.
		local facing = -stand.CFrame.LookVector * Vector3.new(1, 0, 1)
		local home = CFrame.lookAt(feet, feet + facing)
		local sway = SWAYS[model.Name]
		local index = numberOf(model)
		local isTough = TOUGH[model.Name] == true
		dummies[index] = {
			Index = index,
			Stand = stand,
			StandOffset = home:ToObjectSpace(stand.CFrame),
			Home = home,
			SwayStuds = if sway then sway.Studs else 0,
			SwayPeriod = if sway then sway.Period else 1,
			Enemy = if isTough then RangeCore.TOUGH_STAND_IN else RangeCore.STAND_IN,
			Aim = if isTough then toughAim else aim,
			IsBiter = BITERS[model.Name] == true,
			MaxHealth = if isTough then RangeCore.TOUGH_HEALTH else RangeCore.HEALTH,
			IsTough = isTough,
		}
	end

	return dummies
end

-- Where a dummy's feet are at `serverTime` (Workspace:GetServerTimeNow()), swayed along its rail.
function RangeCore.Feet(dummy: TDummy, serverTime: number): CFrame
	if dummy.SwayStuds == 0 then return dummy.Home end
	local swing = math.sin(serverTime * 2 * math.pi / dummy.SwayPeriod) * dummy.SwayStuds
	return dummy.Home * CFrame.new(swing, 0, 0)
end

return table.freeze(RangeCore)
