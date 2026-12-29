-- What comes after wave 20 for who stays (PlanDeep.md): whether it is on, its stages, its bosses, what each stay does to the
-- waves, and the numbers of its lava. Pure but for the field files it reads, so the server, every client and the checks in
-- tools/lune agree. A map with no field files (Fields/<Map>_<stage>) has none of it.
--
-- RoundCore requires this for its bosses, so this never requires RoundCore.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)

local DeepCore = {}

-- A check's own answer in place of the gate (tools/lune, where every place reads as Studio); nil in the game.
DeepCore.Forced = nil :: boolean?

-- The maps that have it, by MapsCore name.
local MAPS = MapsCore.DEEP.Maps
-- A boss every this many waves, on the wave itself: its fall and a stay is a stage more.
DeepCore.STAGE_WAVES = MapsCore.BOSS_EVERY
DeepCore.STAGES = 5
-- The last stage's ground is the one before's, and what the flood left of it.
local LAST_GROUND = 4

-- The run's bosses past its first, by their number in the run.
local GIANTS = MapsCore.DEEP.Giants

-- What a wave's bodies are times more after each stay: health and damage. Never a boss's, an event's or a crystal's.
local HEALTH = table.freeze({ 2, 3, 4.05, 5.06, 5.06 })
local DAMAGE = table.freeze({ 1.25, 1.35, 1.45, 1.55, 1.55 })
-- The first waves after a stay hit hardest: this many of them, the first with SURGE_BODIES more bodies (a share of its own) and
-- SURGE_HEALTH more health on each by stage, less from one to the next. Without it wave 21 was easier than wave 17: the Minigun comes at
-- 18 (Balance.md section 9, "After wave 20").
local SURGE_WAVES = 5
local SURGE_BODIES = 0.5
local SURGE_HEALTH = table.freeze({ 0.5, 0.25, 0.25, 0.25, 0.25 })
-- Past the last boss every wave has this many times the health of the one before, on top of its own.
local ENDLESS = 1.06
-- How many difficulties over the run's own the crowd hunts after each stay (director.Raised), and how many over it the
-- fight is paced: less mercy, shorter rests, bigger surges. Nobody's health shows this: it is what makes each stay harder to
-- live through for who stands still, and no longer for who moves.
local CUNNING = table.freeze({ 1, 2, 3, 3, 3 })
local PRESSURE = table.freeze({ 0, 1, 1, 2, 2 })
-- What a cleared wave's Gems are times after each stay. The waves take longer, so at 1.5 the hour to wave 40 paid less than
-- going home at 20 (tools/lune/economy.luau with DEEP=1; Balance.md section 9, "After wave 20"). Never a boss's own (RoundCore's
-- GIANT_GEMS).
local GEMS = table.freeze({ 2, 2.4, 2.8, 3.2, 3.6 })

-- While a giant's lava lies nobody can run from the crowd: how many of it stand at once, by his number in the run and the players
-- standing, and the seconds between one that comes for who died and the next, for one player (a squad's guns bring them sooner).
-- `fight`'s, from giant.luau's players: more, or quicker, and a squad with hundreds owed never gets a shot at him.
local TIDE_ALIVE: { [number]: { number } } = table.freeze({
	[2] = table.freeze({ 12, 18, 24, 30 }),
	[3] = table.freeze({ 10, 15, 20, 24 }),
	[4] = table.freeze({ 8, 12, 16, 20 }),
	[5] = table.freeze({ 6, 9, 12, 15 }),
})
local TIDE_POUR = 2
-- Those over it as he is told of are taken off and owed until his lava has run back: his whole wave has poured in by then
-- (deepwaves.luau).
DeepCore.TIDE_TAKES_BACK = true

DeepCore.Burn = table.freeze({
	-- Of the full health, and the least seconds between two of one player's, whatever burns them.
	SHARE = 0.1,
	SECONDS = 0.5,
	-- Feet up to this far over the lava's top are in it, and this far under it: a jump over it is not.
	OVER = 0.9,
	UNDER = 4,
	-- Crust this far over the lava it lies on is ground: dark rock is safe.
	CRUST = 0.3,
	-- How long a foot is in it before it burns: the first and last of a jump touch the edge.
	GRACE = 0.12,
})

DeepCore.Burst = table.freeze({
	-- A warned burst of lava under a player: how wide, how long it is told, what it takes of a full health.
	RADIUS = 6,
	WARNING = 1.3,
	SHARE = 0.2,
	-- Up to this far over its floor.
	HEIGHT = 7,
	-- Seconds from one to the next by stage (none in the first).
	EVERY = table.freeze({ 0, 14, 9, 6, 6 }) :: { number },
	-- Nobody meets one in their first seconds of a wave's run.
	FIRST = 5,
	-- With a giant up, one comes up under whoever has stood this long off the platforms on anything his lava leaves dry, and
	-- again; the giants aim at the same first (DeepService.OutFor).
	OUT_SECONDS = 3,
})

-- The Core's flood: how many levels, and what each is told ahead. One past the last takes all the ground there is.
DeepCore.FLOODS = 5
DeepCore.FLOOD_WARNING = 6
-- How long a torn strip of floor is lava.
DeepCore.TEAR_SECONDS = 10

-- How a stage comes, seconds from its start (coreLava.Tune, whose blows and front these are).
DeepCore.Coming = table.freeze({
	-- Who stands on ground about to break is thrown clear of it: looked for at each of these, and how long each throw is.
	-- The great pool's are down before it breaks out; the later looks are for the lakes its fronts run to. The first is a
	-- later stage's alone (FIRST_THROW is the first eruption's): its lava breaks out within a second.
	THROWS = table.freeze({ 0.3, 1.25, 2.3, 3.8, 5.3, 6.8, 8.3, 9.8 }) :: { number },
	THROW_SECONDS = table.freeze({ 0.9, 0.95, 0.75, 0.9, 0.9, 0.9, 0.9, 0.9 }) :: { number },
	FIRST_THROW = 2,
	-- Bodies left under ground that has risen are stood on it.
	SETTLES = 4.6,
	-- Nothing the server lays or takes moves after this: the grid is baked.
	BAKES = 7.8,
})

-- A run goes no slower than this to each boss (game seconds of its way), whoever plays it: past it the waves come smaller,
-- each body worth as much more. And no wave is let grow past WAVE_SECONDS.
local WAY_SECONDS = table.freeze({ 500, 900, 1000, 1000, 1000 })
local WAVE_SECONDS = 75
local LEAST_SHARE = 0.3
-- What a whole wave takes the model's player alone, in straight lines between these: what a squad's own waves are set
-- against. To wave 20 tools/lune/run.luau's; past it deep.luau's, who buys relics, cards and weapon levels (DEEP=1
-- DEEP_WHOLE=1 WAVES=1 SKIP=0 PACE=1, the median of eight runs, with no class and with the Human's). Measure again after
-- changing HEALTH. The steps down are the gun steps.
local MODEL = table.freeze({
	table.freeze({ Round = 1, Seconds = 5 }),
	table.freeze({ Round = 3, Seconds = 10 }),
	table.freeze({ Round = 4, Seconds = 7 }),
	table.freeze({ Round = 9, Seconds = 19 }),
	table.freeze({ Round = 10, Seconds = 12 }),
	table.freeze({ Round = 17, Seconds = 28 }),
	table.freeze({ Round = 18, Seconds = 12 }),
	table.freeze({ Round = 20, Seconds = 12.5 }),
	table.freeze({ Round = 21, Seconds = 10 }),
	table.freeze({ Round = 30, Seconds = 17 }),
	table.freeze({ Round = 40, Seconds = 22 }),
	table.freeze({ Round = 41, Seconds = 26 }),
	table.freeze({ Round = 50, Seconds = 34 }),
	table.freeze({ Round = 60, Seconds = 42 }),
	table.freeze({ Round = 61, Seconds = 50 }),
	table.freeze({ Round = 80, Seconds = 61 }),
	table.freeze({ Round = 81, Seconds = 71 }),
	table.freeze({ Round = 100, Seconds = 90 }),
	table.freeze({ Round = 101, Seconds = 92 }),
	table.freeze({ Round = 110, Seconds = 165 }),
	table.freeze({ Round = 120, Seconds = 310 }),
	table.freeze({ Round = 130, Seconds = 460 }),
})

export type TPool = {
	-- The middle, at the height his hands rest on.
	Center: Vector3,
	Radius: number,
	-- The side he first faces (degrees: 0 +Z, 90 +X).
	Face: number,
	Rocks: { { Turn: number, Wide: number, Out: number, Over: number } },
}

local raws: { [string]: coreField.TRow | false } = {}
local reads: { [string]: coreField.TField } = {}
local pools: { [string]: TPool } = {}
type TFlood = { X0: number, X1: number, Z0: number, Z1: number, Y: number, At: number, Level: number }
local floods: { [string]: { TFlood } } = {}
-- A strip of floor the third giant may tear out: its middle on the floor, its way (radians: 0 along +Z) and its halves along and
-- across it.
export type TTear = { At: Vector3, Yaw: number, Long: number, Wide: number }
local tears: { [string]: { TTear } } = {}

-- ============================== On or off, its stages and bosses

function DeepCore.HasMap(mapName: string): boolean
	return MAPS[mapName] == true
end

-- Whether a run on `mapName` has any of it. Asked as a run starts and kept for the run (RoundService, DeepService): a switch
-- thrown in the middle of one leaves it as it is.
function DeepCore.IsOn(mapName: string): boolean
	if not MAPS[mapName] then return false end
	local forced = DeepCore.Forced
	if forced ~= nil then return forced end
	if not MapsCore.HasDeep() then return false end
	return SwitchesCore.IsSystemOn(ESystems.Deep)
end

-- The stage wave `round` is fought in: 0 up to the first boss's wave, one more past each boss's.
function DeepCore.StageOf(round: number): number
	return math.clamp((round - 1) // DeepCore.STAGE_WAVES, 0, DeepCore.STAGES)
end

-- The wave boss `bossNumber` of the run comes in.
function DeepCore.BossWave(bossNumber: number): number
	return bossNumber * DeepCore.STAGE_WAVES
end

-- The data id of boss `bossNumber` of a run: nil for the first (the mission's own) and past the last.
function DeepCore.BossOf(bossNumber: number): number?
	return GIANTS[bossNumber]
end

-- The number in a run of the giant of `dataId`: nil for any other boss.
function DeepCore.NumberOf(dataId: number): number?
	for number, giant in GIANTS do
		if giant == dataId then return number end
	end
	return nil
end

-- The wave the boss of `dataId` comes in as a run's own: the first's for any but the giants.
function DeepCore.WaveOf(dataId: number): number
	return DeepCore.BossWave(DeepCore.NumberOf(dataId) or 1)
end

-- Whether `dataId` is one of the run's bosses past its first.
function DeepCore.IsGiant(dataId: number): boolean
	return DeepCore.NumberOf(dataId) ~= nil
end

-- Whether the run has had all its bosses by `bossNumber`: only pods come at that wave.
function DeepCore.IsPastBosses(bossNumber: number): boolean
	return bossNumber > DeepCore.STAGES
end

-- ============================== The waves

-- (bodies, health) times a wave's own in the first waves after a stay: 1, 1 in every other.
function DeepCore.Surge(round: number): (number, number)
	local stage = DeepCore.StageOf(round)
	if stage == 0 then return 1, 1 end
	local left = math.max(SURGE_WAVES - (round - 1 - stage * DeepCore.STAGE_WAVES), 0) / SURGE_WAVES
	return 1 + SURGE_BODIES * left, 1 + SURGE_HEALTH[stage] * left
end

-- (health, damage) times what the wave's bodies have without it.
function DeepCore.WaveScales(round: number): (number, number)
	local stage = DeepCore.StageOf(round)
	if stage == 0 then return 1, 1 end
	local past = math.max(round - DeepCore.STAGES * DeepCore.STAGE_WAVES, 0)
	local _, surge = DeepCore.Surge(round)
	return HEALTH[stage] * surge * ENDLESS ^ past, DAMAGE[stage]
end

-- (how much cleverer the crowd hunts, how much harder the fight is paced) in wave `round`, in difficulties over the run's.
function DeepCore.Sharper(round: number): (number, number)
	local stage = DeepCore.StageOf(round)
	if stage == 0 then return 0, 0 end
	return CUNNING[stage], PRESSURE[stage]
end

-- How many of the crowd may stand in giant `number`'s fight with `players` standing, and the seconds from one that comes to the next.
function DeepCore.TideAlive(number: number, players: number): (number, number)
	local most = TIDE_ALIVE[number] or TIDE_ALIVE[2]
	local count = math.clamp(players, 1, #most)
	return most[count], TIDE_POUR / count
end

-- What wave `round`'s Gems are times what they would be.
function DeepCore.GemsScale(round: number): number
	local stage = DeepCore.StageOf(round)
	return if stage == 0 then 1 else GEMS[stage]
end

-- What wave `round` takes the model's player alone with its own number of bodies, its countdown apart.
function DeepCore.ModelSeconds(round: number): number
	local index = 2
	while index < #MODEL and round > MODEL[index].Round do
		index += 1
	end
	local from, to = MODEL[index - 1], MODEL[index]
	local along = (round - from.Round) / (to.Round - from.Round)
	local _, surge = DeepCore.Surge(round)
	return math.max(from.Seconds + (to.Seconds - from.Seconds) * along, 1) * surge
end

-- The share of wave `round`'s bodies that come: all of them (and the surge's: Surge) for who keeps the pace, less for who is
-- behind it, each then worth as much more, so that the boss is on its wave and the way to it is never long. `seconds`: game seconds of waves on the way to
-- boss `bossNumber` so far; `pace`: how many times the model's seconds this squad's waves have lately taken; `rest`: the
-- countdown before each.
function DeepCore.WaveShare(round: number, bossNumber: number, seconds: number, pace: number, rest: number): number
	local surge = DeepCore.Surge(round)
	local share = math.min(WAVE_SECONDS / (pace * DeepCore.ModelSeconds(round)), surge)
	local limit = WAY_SECONDS[bossNumber]
	local bossRound = DeepCore.BossWave(bossNumber)
	if limit and round <= bossRound then
		local fighting = 0
		for at = round, bossRound do
			local more = DeepCore.Surge(at)
			fighting += pace * DeepCore.ModelSeconds(at) * more
		end
		share = math.min(share, (limit - seconds - rest * (bossRound - round + 1)) / fighting * surge)
	end
	return math.clamp(share, LEAST_SHARE, surge)
end

-- ============================== The ground

-- The ground's file for `stage` (the last stage's is the one before's) and which stage's it is, nil where the map has none.
function DeepCore.Raw(mapName: string, stage: number): (coreField.TRow?, number)
	if not MAPS[mapName] or stage < 1 then return nil, 0 end
	-- The nearest one made: a stage whose ground is not there yet is played on the one before's.
	for at = math.min(stage, LAST_GROUND), 1, -1 do
		local key = `{mapName}_{at}`
		local known = raws[key]
		if known == nil then
			local folder = ReplicatedStorage.Shared:FindFirstChild("Fields")
			local module = if folder then folder:FindFirstChild(key) else nil
			known = if module then require(module :: any) :: any else false
			raws[key] = known
		end
		if known then return known, at end
	end
	return nil, 0
end

-- The slots of the map's own crystals (MapCrystalsCore) the living crystal has drunk dry by `stage`: they stand no more.
function DeepCore.Drained(mapName: string, stage: number): { [number]: true }
	local drained: { [number]: true } = {}
	local raw = DeepCore.Raw(mapName, stage)
	for _, row in if raw then raw.Hide else {} do
		if row.why ~= "drained" then continue end
		local slot = tonumber(string.match(row.parent, "%d+$") or "")
		if slot then drained[slot] = true end
	end
	return drained
end

-- What a stage's clock starts at: the first's from nothing, a later one's where its file's own times are read to begin.
function DeepCore.ClockFrom(stage: number): number
	return if stage > 1 then coreField.LATER else 0
end

-- The same read for use (coreField), as the server burns it: never with a client's own edge. A stage past the last ground's
-- has that ground lying there from its start.
function DeepCore.Field(mapName: string, stage: number): coreField.TField?
	local raw = DeepCore.Raw(mapName, stage)
	if not raw then return nil end
	local key = `{mapName}_{stage}`
	local read = reads[key]
	if not read then
		read = coreField.Read(raw, nil, stage)
		reads[key] = read
	end
	return read
end

-- Where the giants stand: the map's great pool. nil on a map without one, where no giant comes.
function DeepCore.PoolOf(mapName: string): TPool?
	local known = pools[mapName]
	if known then return known end
	local raw = DeepCore.Raw(mapName, 1)
	local row = if raw then raw.Pools[1] else nil
	if not row then return nil end
	local rocks = {}
	for _, rock in row.Rock or {} do
		table.insert(rocks, { Turn = rock.turn, Wide = rock.wide, Out = rock.out, Over = rock.over })
	end
	local pool: TPool = {
		Center = Vector3.new(row.x, row.Hands, row.z),
		Radius = row.r,
		Face = row.Face,
		Rocks = rocks,
	}
	pools[mapName] = pool
	return pool
end

-- The ground the flood takes (the last ground's Flood rows), each with the level it goes under at.
function DeepCore.Floods(mapName: string): { TFlood }
	local known = floods[mapName]
	if known then return known end
	local raw = DeepCore.Raw(mapName, LAST_GROUND)
	local list: { TFlood } = {}
	for _, row in if raw then raw.Flood or {} else {} do
		table.insert(list, {
			X0 = row.x - row.w / 2,
			X1 = row.x + row.w / 2,
			Z0 = row.z - row.d / 2,
			Z1 = row.z + row.d / 2,
			Y = row.y,
			At = row.at or 0,
			Level = row.level,
		})
	end
	floods[mapName] = list
	return list
end

-- The strips of the map's ground that can be torn out (the last ground with Tear rows: the same list on each that has one), by
-- their number.
function DeepCore.Tears(mapName: string): { TTear }
	local known = tears[mapName]
	if known then return known end
	local rows: { coreField.TRow } = {}
	for stage = LAST_GROUND, 1, -1 do
		local raw = DeepCore.Raw(mapName, stage)
		rows = if raw then raw.Tear or {} else {}
		if #rows > 0 then break end
	end
	local list: { TTear } = {}
	for i, row in rows do
		list[i] = {
			At = Vector3.new(row.x, row.y, row.z),
			Yaw = math.rad(row.yaw or 0),
			Long = row.long / 2,
			Wide = row.wide / 2,
		}
	end
	tears[mapName] = list
	return list
end

-- Whether (x, z) is on strip `tear`.
function DeepCore.IsOnTear(tear: TTear, x: number, z: number): boolean
	local dx, dz = x - tear.At.X, z - tear.At.Z
	local sin, cos = math.sin(tear.Yaw), math.cos(tear.Yaw)
	return math.abs(dx * sin + dz * cos) <= tear.Long and math.abs(dx * cos - dz * sin) <= tear.Wide
end

-- Whether the floor at (x, z) is under by `level` of the Core's flood.
function DeepCore.IsUnder(mapName: string, level: number, x: number, z: number): boolean
	if level > DeepCore.FLOODS then return true end
	for _, row in DeepCore.Floods(mapName) do
		if row.Level <= level and x >= row.X0 and x < row.X1 and z >= row.Z0 and z < row.Z1 then return true end
	end
	return false
end

return DeepCore
