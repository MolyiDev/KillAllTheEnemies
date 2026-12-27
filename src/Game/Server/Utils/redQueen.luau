-- The Red Queen's fight past what every boss does (PlanMissions.md, "The Queen's story"): the show at each quarter of her
-- health (her young thrown out of the eggs on her back to hold her shield, and her swings down one lane after another on a
-- thread, until it gives and she lies dazed), and the Haul (her webs ripped off the floor with whoever stands on them).
-- BossService owns her and calls this; what it lends is TTools.
--
-- Everything that hurts is warned of by EnemyAttacksService and hurts only inside its warning. Where she is on her thread is
-- BossesCore's, the same on both sides: she is out of the spatial hash there, and shielded, so a gun still finds her
-- (TEnemyBoss.BroodAimPieces). Whom the Haul drags is moved by their own client, the body being its: here it is only told
-- who and how far, and her blades land on where everybody really is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Services = script.Parent.Parent.Services
local EnemiesService = require(Services.EnemiesService)
local EnemyAttacksService = require(Services.EnemyAttacksService)
local NavService = require(Services.NavService)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local EBossMoves = require(ReplicatedStorage.Types.Enums.EBossMoves)
local TData = require(ReplicatedStorage.Types.TData)

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash

local CharactersQuery = World:query(Components.HumanoidRootPart, Components.Humanoid, Components.InstanceId)
	:with(Tags.Character, Tags.Alive)
	:cached()

local redQueen = {}

local function shape(fields: { [string]: any }): TData.TEnemyAttack
	fields.Kind = fields.Kind or "Own"
	fields.Range = 0
	fields.Delay = 0
	fields.Cooldown = 0
	return table.freeze(fields) :: any
end

local Tune = table.freeze({
	-- An egg on her back as it bursts, over and behind Root: her client draws it where it really is.
	EGG_UP = 11,
	EGG_BEHIND = 7,
	-- Her young come down this far from a player, on their level, under a circle of their own, and gather themselves this
	-- long before they go.
	EGG_FAR = table.freeze({ 9, 13 }),
	EGG_LEAST = 5,
	EGG = shape({ Radius = 3.5, DamageScale = 0.3 }),
	EGG_HOLD = 0.45,
	-- Her thread gives once her young are dead or her time is up, never before this many whole passes, on a lane with open
	-- floor to come down on past it: at these shares of how far she would go, the first there is room at. Once she has gone
	-- LATE seconds over her time with none, wherever she is. Settled this share of the way through a pass, before the next
	-- lane is.
	LEAST_PASSES = 4,
	SETTLED_AT = 0.55,
	-- A lane is laid with somewhere to fall in mind from this long before her time is up.
	OVER_AHEAD = 2,
	FALL_SHARES = table.freeze({ 1, 0.85, 0.7, 0.6 }),
	LATE = 5,
	-- No wall this near where she comes to rest, looked for this many ways round: her legs lie out that far. And what she
	-- does to whoever she comes down on.
	FALL_ROOM = 12,
	FALL_WAYS = 8,
	CRASH = shape({ Radius = 9, DamageScale = 0.4 }),
	-- A lane she could not fall off counts this many studs of a miss against it once she may.
	NO_FALL = 15,
	-- A lane: how long, end to end. The best is twice as long as whoever it is laid for is far, so they are under its lowest
	-- point.
	LANE_LENGTHS = table.freeze({ 50, 60, 70, 80, 90 }),
	LANE_WANTED = 80,
	-- Where she is this near her lowest point (a share of the lane, either side of its middle) the floor has to be clear and
	-- level; what is clear past it is raked too, as far as RAKE_FROM and RAKE_TO. Over the rest she is high in the air.
	LOW_HALF = 0.12,
	-- The part of it her blades are in the floor over (shares of its length), which is what is warned of and hurts, in one
	-- line her blow runs down with the tips of them (LaneRun, looked at in RUN_LOOKS places).
	RAKE_FROM = 0.2,
	RAKE_TO = 0.8,
	RUN_LOOKS = 6,
	-- Her blades are at a lane's near end this long after its warning shows, at the least (seconds): 0.35 to see it, a ping
	-- and the run out of it. That is FIRST_CUT of a pass's time in, so the next lane is settled that much sooner than the
	-- pass starts: with her turn onto it, or before that when the lane she is on is a short one.
	LANE_WARNED = 0.78,
	FIRST_CUT = 0.25,
	KNOCK_UP = 30,
	KNOCK_ALONG = 48,
	-- In the air clear of walls this far either side of its middle, on the floor this far; and no floor under its rake this
	-- far off the middle's.
	LANE_HALF = 7,
	FLOOR_HALF = 3.5,
	LANE_LEVEL = 1.6,
	-- One lane's floor is at most this far over or under the last one's: she goes from one to the other as she turns.
	LANE_STEP = 5,
	-- Nobody's run is read farther ahead than this (seconds).
	READ_MOST = 1.6,
	-- Whoever is this near a lane's middle as her blades get to them is on it (studs; it is 16 wide). How a lane is weighed, in
	-- studs of a miss: a stud past that, off its middle, and off its lowest point; for anybody but the next in turn; and
	-- for the way she came by, within AGAIN (radians) of it.
	ON_LANE = 5,
	MISSED = 2,
	OFF_MIDDLE = 0.3,
	OFF_LOWEST = 0.15,
	-- Its far end, where the lane after it starts, is best within REACH studs of somebody and no nearer than UNDER: a stud
	-- past either counts OUT_OF_REACH.
	REACH = 45,
	UNDER = 14,
	OUT_OF_REACH = 0.2,
	-- What stands within CLUTTER_HALF studs of its middle and is too thin to stop her (a post, an arch's foot), where she is no
	-- higher than it: so much a stud of the lane it takes.
	CLUTTER_HALF = 8,
	CLUTTER_SHARE = 0.32,
	CLUTTERED = 0.35,
	OUT_OF_TURN = 4,
	THE_SAME = 10,
	AGAIN = math.rad(12),
	-- The share of a pass's time her blades are at its lowest point.
	LOWEST_AT = 0.42,
	-- The ways round looked down from a high end, for a lane after this one, and through each player for a show's first.
	ROUND_WAYS = 60,
	FIRST_WAYS = 24,
	-- A search goes over many frames, so much of each (seconds); the first lane's is begun this long before her eggs are done.
	SEARCH_AHEAD = 0.45,
	SEARCH_SLICE = 0.002,
	-- Once every lane is found, the likeliest are looked into (their air, a place to fall) while she is still on the way, so many
	-- times over, so many looks each: she and they move on meanwhile.
	LOOK_ROUNDS = 6,
	LOOKS_A_ROUND = 8,
	-- The first one's near end is at most this far from her, best about FIRST_BACK behind her.
	FIRST_MOST = 38,
	FIRST_BACK = 20,
	FIRST_BACKS = table.freeze({ -34, -17, 0, 17, 34 }),
	-- The air a lane needs is looked through at this many steps, this high over Root, and so many lanes a time at most as
	-- she has to choose: each is a handful of rays.
	AIR_STEPS = 8,
	AIR_UP = 5,
	AIR_LOOKS = 2,
	-- For the first of a show, looked for a slice a frame.
	FIRST_LOOKS = 16,
	-- She lies at least this long, whatever is shot off her meanwhile (Wake).
	LIES_LEAST = 1,
	-- Out of reach for as long as this, and let go as she hits the floor.
	FALL_IMMUNITY = 1e9,
	CRASH_IMMUNITY = 0.05,
	-- The Haul: the webs she takes lie at most this far off, this far round from her front, at most this many, and
	-- it is made for somebody on one or this near its edge. How many times as likely it is than another move, with somebody
	-- on one and with somebody near one only.
	WEB_FAR = 56,
	WEB_ARC = math.rad(110),
	WEBS_MOST = 8,
	WEB_NEAR = 20,
	WEIGHT_ON = 9,
	WEIGHT_NEAR = 4,
	-- Its circle under each web, this share of it: from its very middle a player wades out in time. Whoever stands in one as
	-- she heaves, up to this high over it, comes in with it.
	WEB_SHARE = 0.85,
	WEB = shape({ Radius = 6, DamageScale = 0 }),
	-- More than the TelegraphController.CANCEL_MARGIN a client takes for landed.
	WEB_LINGERS = 0.3,
	CATCH_HIGH = 6,
	-- What is dragged stops this far ahead of Root, between where her two blades come down, several this far apart. One
	-- nearer than DRAG_LEAST studs to that is left where they are.
	DRAG_TO = 14.5,
	DRAG_APART = 2.5,
	DRAG_LEAST = 4,
})

-- For the headless measures (tools/lune/boss.luau).
redQueen.Tune = Tune

-- Floor points under its two high ends: the first at the height of the floor of the lane before it, the second at its own.
-- Seconds: a pass down it.
-- RakeFrom, RakeTo: the shares of it her blades are in the floor over, which is what is warned of.
export type TLane = {
	From: vector,
	To: vector,
	Way: vector,
	Yaw: number,
	Length: number,
	Seconds: number,
	RakeFrom: number,
	RakeTo: number,
	-- Studs of it with something standing in her way that she would go through.
	Clutter: number,
}
-- Every lane the floor allows from a high end; whether its air is clear and whether she could fall off it, once looked for.
type TOption = { Lane: TLane, IsClear: boolean?, CanFall: boolean? }
type TFan = { TOption }

type TShow = {
	Index: number,
	Attack: TData.TEnemyAttack,
	Quarter: number,
	StartedAt: number,
	-- Eggs: they burst. Up: hauled up her thread. Swing: down one lane after another, one pass ending as the next begins.
	-- Fall: her thread gave. Ground: there was no room for a lane, and she fights on behind her shield.
	Phase: "Eggs" | "Up" | "Swing" | "Fall" | "Ground",
	PhaseAt: number,
	PhaseLength: number,
	Lane: TLane?,
	-- The lane before it, and the one after it once it is settled.
	Last: TLane?,
	Next: TLane?,
	-- Her first lane being looked for, then every lane from the end of the one she is on; and what came of it.
	Search: thread?,
	First: { Lane: TLane? }?,
	Fan: TFan,
	-- Whether she is off the floor (out of the hash), and every egg has burst.
	IsUp: boolean,
	IsLaid: boolean,
	-- Whether it is settled if her thread gives on this pass, and where she comes to rest if it does.
	IsSettled: boolean,
	Rest: vector?,
	Passes: number,
	-- Whom the last lane was laid through, by their place among the players: the next goes through the next.
	Turn: number,
	-- Where she was as the phase began, and the yaw she turns from and how far round (Up, Fall).
	From: vector,
	FromYaw: number,
	Round: number,
	To: vector,
}

-- What this keeps of one body (TBoss.Queen).
export type TQueen = {
	Swings: TData.TEnemySwings,
	-- How many of her quarters are gone.
	Quarter: number,
	Show: TShow?,
	-- Her young in the air.
	Flights: { [any]: { From: vector, To: vector, At: number } },
	-- The enemy clock her eggs are whole again at; 0 when they are.
	GrownAt: number,
	-- The enemy clock she last came to rest on the floor at, dazed.
	LiesFrom: number,
}

type TPatch = { Center: vector, Radius: number, From: number, Until: number }

-- As much of BossService's TBoss as this reads.
export type TBody = {
	Entity: any,
	InstanceId: number,
	Data: TData.TEnemy,
	Kit: TData.TEnemyBoss,
	IsBusy: boolean,
	BusyUntil: number,
	Guards: { [any]: number },
	GuardTotal: number,
	ShieldEndsAt: number,
	IsRaising: boolean,
	HeldUntil: number,
	Patches: { TPatch },
	Queen: TQueen?,
}

-- What BossService lends: its own functions, bound once (Bind).
export type TTools = {
	FireMove: (boss: any, move: number, index: number, from: vector, to: vector, value: number, tempo: number?) -> (),
	Schedule: (boss: any, time: number, run: () -> ()) -> (),
	SetBusy: (boss: any, index: number, untilTime: number) -> (),
	Place: (boss: any, position: vector, yaw: number?) -> (),
	TraceLine: (from: vector, direction: vector, limit: number, isOverDrops: boolean?) -> (number, number),
	FloorAt: (x: number, z: number, y: number) -> number,
	-- Where a character standing at `feet` will be in `seconds`, as the crowd reads their run.
	AheadOf: (characterId: number, feet: vector, seconds: number) -> vector,
	-- One move told to one player.
	TellMove: (
		player: Player,
		boss: any,
		move: number,
		index: number,
		from: vector,
		to: vector,
		value: number,
		tempo: number
	) -> (),
	-- Its Strikes, shown and landed by its Data's times.
	StartSlam: (
		boss: any,
		index: number,
		attack: TData.TEnemyAttack,
		now: number,
		position: vector,
		yaw: number,
		tempo: number
	) -> (),
	-- The type a move brings, nil for one switched off, and the health scale it takes.
	MinionOf: (dataId: number?) -> TData.TEnemy?,
	SummonScale: (boss: any) -> number,
	-- What holds its shield told to everybody: its guards, and itself when it is up with nothing to kill.
	SendShield: (boss: any) -> (),
	SendBareShield: (boss: any) -> (),
	-- Whether a web already holds this character.
	IsHeld: (characterEntity: any) -> boolean,
}

local tools: TTools = nil :: any

function redQueen.Bind(lent: TTools)
	tools = lent
end

-- ============================== Helpers ==============================

local function wayOf(yaw: number): vector
	return vector.create(math.sin(yaw), 0, math.cos(yaw))
end

local function flatOf(offset: vector): vector
	return vector.create(offset.x, 0, offset.z)
end

local function shortWay(fromYaw: number, toYaw: number): number
	return math.atan2(math.sin(toYaw - fromYaw), math.cos(toYaw - fromYaw))
end

-- Every standing player: what they are aimed at by. Feet is on the floor under them, High how high they themselves are:
-- getCharacterFeet's point is 2 studs over the floor on an R6 body, and a way traced from there ends at once, on a ledge.
type TTarget = { Entity: any, Id: number, Feet: vector, High: number }
local function targetsNow(): { TTarget }
	local targets = {}
	for characterEntity, rootPart, humanoid, characterId in CharactersQuery do
		local feet = getCharacterFeet(rootPart, humanoid, 0)
		local floor = vector.create(feet.x, tools.FloorAt(feet.x, feet.z, feet.y), feet.z)
		table.insert(targets, { Entity = characterEntity, Id = characterId, Feet = floor, High = feet.y })
	end

	return targets
end

-- Where `target` will be in `seconds`, as far as their floor goes.
local function aimAt(target: TTarget, seconds: number): vector
	local feet = target.Feet
	local offset = flatOf(tools.AheadOf(target.Id, feet, math.min(seconds, Tune.READ_MOST)) - feet)
	local distance = vector.magnitude(offset)
	if distance < 1 then return feet end
	local length, y = tools.TraceLine(feet, offset / distance, distance)
	local flat = feet + offset * (length / distance)
	return vector.create(flat.x, y, flat.z)
end

-- ============================== Lanes ==============================

-- A long search goes over many frames (stepSearch): when the slice it is in ends (os.clock), nil outside one.
local sliceEnds: number? = nil
local function breathe()
	if sliceEnds and os.clock() > sliceEnds then coroutine.yield() end
end

-- The floor's height at `middle` on a way whose side is `side`, stepped to from height `y`; nil when it is not clear `half`
-- studs either side.
local function rowAt(nav: any, middle: vector, side: vector, y: number, half: number): number?
	local blocked = NavService.Blocked
	local cell = nav.CellSize
	-- Close enough that no cell is stepped over whichever way she goes.
	local step = cell / math.sqrt(2)
	local originX, originZ = nav.OriginX, nav.OriginZ
	local floorY = y
	for across = -half, half, step do
		local at = middle + side * across
		local cx = math.floor((at.x - originX) / cell + 0.5)
		local cz = math.floor((at.z - originZ) / cell + 0.5)
		local node = ArenaCore.StepTarget(nav, cx, cz, y)
		if node == ArenaCore.NO_NODE then return nil end
		if blocked and buffer.readu8(blocked, node) ~= 0 then return nil end
		-- By the cell next to her middle.
		if math.abs(across) <= step / 2 then floorY = ArenaCore.NodeHeight(nav, node) end
	end

	return floorY
end

-- How far the whole of her can go from `from` along `way`: over drops, but never through a wall nor anything as thin as
-- a cell of the grid, looked for right across her width.
local function roomAlong(from: vector, way: vector, limit: number): number
	breathe()
	local nav = ArenaCore.Nav
	if not nav then return limit end
	local side = vector.create(way.z, 0, -way.x)
	local step = nav.CellSize / math.sqrt(2)
	local y = from.y
	for along = 0, limit, step do
		local floorY = rowAt(nav, from + way * along, side, y, Tune.LANE_HALF)
		if not floorY then return math.max(along - step, 0) end
		y = floorY
	end

	return limit
end

-- The floor at `at`, no more than `Tune.LANE_STEP` over or under it; nil for none.
local function floorNear(at: vector): vector?
	local nav = ArenaCore.Nav
	if not nav then return at end
	local node = ArenaCore.NodeAt(nav, at.x, at.y, at.z, Tune.LANE_STEP)
	if node == ArenaCore.NO_NODE then return nil end
	local y = ArenaCore.NodeHeight(nav, node)
	return if y < at.y - Tune.LANE_STEP then nil else vector.create(at.x, y, at.z)
end

-- A stretch of a way whose floor is clear and level enough for her blades: from and to studs along it, and its height.
type TRun = { From: number, To: number, Y: number }

-- The stretches of the way `way` through `origin` she could rake, between `first` and `last` studs along it; and where along it
-- something stands beside them, every other row.
local function runsOf(origin: vector, way: vector, first: number, last: number): ({ TRun }, { number })
	breathe()
	local nav = ArenaCore.Nav
	if not nav then return { { From = first, To = last, Y = origin.y } }, {} end
	local runs: { TRun } = {}
	local clutter: { number } = {}
	local isEven = false
	local side = vector.create(way.z, 0, -way.x)
	local step = nav.CellSize / math.sqrt(2)
	local from, low, high, y = nil :: number?, 0, 0, 0
	for along = first, last, step do
		local at = origin + way * along
		if not from then
			local floor = floorNear(at)
			if not floor then continue end
			y = floor.y
		end
		local floorY = rowAt(nav, at, side, y, Tune.FLOOR_HALF)
		if floorY then
			local over = ArenaCore.NodeAt(nav, at.x, floorY + BossesCore.SWING_HIGH, at.z, 0)
			if over ~= ArenaCore.NO_NODE and ArenaCore.NodeHeight(nav, over) > floorY + 1 then floorY = nil end
		end
		local isLevel = floorY and (not from or math.max(high, floorY) - math.min(low, floorY) <= Tune.LANE_LEVEL * 2)
		if from and not isLevel then
			table.insert(runs, { From = from, To = along - step, Y = (low + high) / 2 })
			from = nil
		end
		if not floorY or not isLevel then continue end
		if not from then
			from, low, high = along, floorY, floorY
		end
		low, high, y = math.min(low, floorY), math.max(high, floorY), floorY
		isEven = not isEven
		if isEven and not rowAt(nav, at, side, y, Tune.CLUTTER_HALF) then table.insert(clutter, along) end
	end
	if from then table.insert(runs, { From = from, To = last, Y = (low + high) / 2 }) end

	return runs, clutter
end

-- The lane of `length` whose high end is over `from`, at `start` studs along a way with these `runs`; nil when the floor is not
-- clear where she is lowest.
local function laneOn(
	runs: { TRun },
	clutter: { number },
	from: vector,
	way: vector,
	start: number,
	length: number,
	quarter: number
): TLane?
	local middle, low = start + length / 2, length * Tune.LOW_HALF
	for _, run in runs do
		if run.From > middle - low or run.To < middle + low then continue end
		local flat = from + way * length
		local to = vector.create(flat.x, run.Y, flat.z)
		local beside = 0
		for _, along in clutter do
			if math.abs(along - middle) < length * Tune.CLUTTER_SHARE then
				beside += 1
			end
		end
		return {
			From = from,
			To = to,
			Way = way,
			Yaw = math.atan2(way.x, way.z),
			Length = length,
			Seconds = BossesCore.SwingSeconds(from, to, quarter),
			RakeFrom = math.max((run.From - start) / length, Tune.RAKE_FROM),
			RakeTo = math.min((run.To - start) / length, Tune.RAKE_TO),
			-- A row in two of cells laid corner to corner, 2 studs across.
			Clutter = beside * 2 * math.sqrt(2),
		}
	end

	return nil
end

-- Whether nothing stands in her way through the air from `pointAt(0)` to `pointAt(1)`, going the way `way` faces: the nav
-- grid knows floors and what stands on them, not what hangs over them nor what lies past them. `lowest`: the floor's height
-- there.
local function isAirClear(way: vector, pointAt: (share: number) -> vector, lowest: number): boolean
	breathe()
	local side = vector.create(way.z, 0, -way.x) * Tune.LANE_HALF
	local across = { vector.zero, side, -side }
	local up = vector.create(0, Tune.AIR_UP, 0)
	local last = pointAt(0) + up
	for i = 1, Tune.AIR_STEPS do
		local at = pointAt(i / Tune.AIR_STEPS) + up
		local gap = (at - last) :: any
		for _, offset in across do
			if sightCast((last + offset) :: any, gap) then return false end
		end
		-- What stands lower than that, under her where she is off the floor.
		local isHigh = math.min(at.y, last.y) - lowest >= Tune.AIR_UP * 2
		if isHigh and sightCast((last - up) :: any, gap) then return false end
		last = at
	end

	return true
end

local function isLaneClear(lane: TLane): boolean
	return isAirClear(lane.Way, function(share: number): vector
		return (BossesCore.SwingPoint(lane.From, lane.To, share))
	end, lane.To.y)
end

-- Whether she can lie at `to`: no wall within her legs' reach.
local function hasRoomToLie(to: vector): boolean
	for i = 1, Tune.FALL_WAYS do
		local way = wayOf(i / Tune.FALL_WAYS * 2 * math.pi)
		if tools.TraceLine(to, way, Tune.FALL_ROOM, true) < Tune.FALL_ROOM - 1 then return false end
	end

	return true
end

-- Where she would come to rest if her thread gave on a pass down `lane`, from where on it: open floor all
-- the way she skids, as near as there is to how far she would go. nil with none; with `isAnywhere`, the end of the floor she
-- rakes then.
local function fallOf(lane: TLane, isAnywhere: boolean): (vector?, vector)
	local gives = BossesCore.FALL_GIVES
	local from = BossesCore.SwingPoint(lane.From, lane.To, gives)
	local past = BossesCore.SwingPoint(lane.From, lane.To, gives + 0.01)
	local wanted = vector.magnitude(flatOf(past - from)) / (0.01 * lane.Seconds) * BossesCore.FALL_SLIDES
	local under = vector.create(from.x, lane.To.y, from.z)
	for _, share in Tune.FALL_SHARES do
		local to = floorNear(under + lane.Way * (wanted * share))
		if not to then continue end
		local crash = floorNear((BossesCore.SwingFallPoint(from, to, BossesCore.FALL_CRASH)))
		if not crash then continue end
		local skid = vector.magnitude(flatOf(to - crash))
		if roomAlong(crash, lane.Way, skid) < skid or not hasRoomToLie(to) then continue end
		return to, from
	end

	if not isAnywhere then return nil, from end
	local raked = lane.To - lane.Way * (lane.Length * (1 - lane.RakeTo))
	return floorNear(raked) or under, from
end

-- The share of a pass's time the tips of her blades are `along` studs down `lane` at.
local function shareAt(lane: TLane, along: number): number
	local low, high = 0, 1
	for _ = 1, 14 do
		local middle = (low + high) / 2
		local at = BossesCore.SwingPoint(lane.From, lane.To, middle)
		if vector.dot(flatOf(at - lane.From), lane.Way) + BossesCore.SwingTips(middle) < along then
			low = middle
		else
			high = middle
		end
	end

	return (low + high) / 2
end

-- Whether `yaw` is the way back down `last`.
local function isAgain(last: TLane?, yaw: number): boolean
	return last ~= nil and math.abs(shortWay(last.Yaw + math.pi, yaw)) < Tune.AGAIN
end

-- Where every player will be as her blades are at the lowest point of a lane of each length she starts down in `leavesIn`
-- seconds: by the length, each in the order of `targetsNow`.
local function aimsOf(from: vector, leavesIn: number, quarter: number): { [number]: { vector } }
	local targets = targetsNow()
	local aims = {}
	for _, length in Tune.LANE_LENGTHS do
		local seconds = BossesCore.SwingSeconds(from, from + vector.create(length, 0, 0), quarter)
		local at = table.create(#targets)
		for i, target in targets do
			at[i] = aimAt(target, leavesIn + seconds * Tune.LOWEST_AT)
		end
		aims[length] = at
	end

	return aims
end

-- How badly `lane` meets the players at `aims` (studs; the less the better), and which of them it is laid for: best the one
-- after the `turn`th, right under its lowest point. The way back down `last` counts as a miss of its own.
local function costOf(lane: TLane, aims: { vector }, turn: number, last: TLane?): (number, number)
	local best, whose = if #aims == 0 then 0 else math.huge, turn
	local nearest = math.huge
	for i, aim in aims do
		nearest = math.min(nearest, vector.magnitude(flatOf(aim - lane.To)))
		local offset = flatOf(aim - lane.From)
		local along = vector.dot(offset, lane.Way)
		local across = vector.magnitude(offset - lane.Way * along)
		local short = lane.Length * lane.RakeFrom + 1 - along
		local past = along - lane.Length * lane.RakeTo + 1
		local missed = math.max(across - Tune.ON_LANE, 0) + math.max(short, past, 0)
		local cost = missed * Tune.MISSED
			+ across * Tune.OFF_MIDDLE
			+ math.abs(along - lane.Length / 2) * Tune.OFF_LOWEST
			+ (if i == turn % #aims + 1 then 0 else Tune.OUT_OF_TURN)
		if cost < best then
			best, whose = cost, i
		end
	end

	if nearest < math.huge then
		best += math.max(nearest - Tune.REACH, Tune.UNDER - nearest, 0) * Tune.OUT_OF_REACH
	end
	best += lane.Clutter * Tune.CLUTTERED

	return best + (if isAgain(last, lane.Yaw) then Tune.THE_SAME else 0), whose
end

local function isOptionClear(option: TOption): boolean
	local isClear = option.IsClear
	if isClear == nil then
		isClear = isLaneClear(option.Lane)
		option.IsClear = isClear
	end
	return isClear :: boolean
end

local function canFallOff(option: TOption): boolean
	local canFall = option.CanFall
	if canFall == nil then
		canFall = fallOf(option.Lane, false) ~= nil
		option.CanFall = canFall
	end
	return canFall :: boolean
end

-- The lane of `fan` that meets somebody best as she starts down it in `leavesIn` seconds, its air clear: (it, whose it is);
-- with `needsFall`, one she can fall off before one that is little better. At most `looks` new ones are looked into.
local function bestOf(
	fan: TFan,
	from: vector,
	leavesIn: number,
	turn: number,
	quarter: number,
	needsFall: boolean,
	last: TLane?,
	looks: number
): (TLane?, number)
	local aims = aimsOf(from, leavesIn, quarter)
	local ranked = table.create(#fan)
	for i, option in fan do
		if option.IsClear == false then continue end
		local cost, whose = costOf(option.Lane, aims[option.Lane.Length], turn, last)
		table.insert(ranked, { Option = option, Cost = cost, Whose = whose, Place = i })
	end
	table.sort(ranked, function(a, b)
		return if a.Cost == b.Cost then a.Place < b.Place else a.Cost < b.Cost
	end)

	local best, bestCost, bestWhose = nil, math.huge, turn
	for _, one in ranked do
		if one.Cost >= bestCost then break end
		local option = one.Option
		if option.IsClear == nil then
			if looks <= 0 then continue end
			looks -= 1
		end
		if not isOptionClear(option) then continue end
		local cost = one.Cost
		if needsFall then
			local isUnlooked = option.CanFall == nil and looks <= 0
			if option.CanFall == nil then
				looks -= 1
			end
			if isUnlooked or not canFallOff(option) then
				cost += Tune.NO_FALL
			end
		end
		if cost < bestCost then
			best, bestCost, bestWhose = one.Option.Lane, cost, one.Whose
		end
	end

	return best, bestWhose
end

-- Every lane the floor allows from the high end over `from`, put in `fan` way by way, the ways nearest to somebody first: what
-- is found by the time she has to choose is what matters most.
local function fanOf(from: vector, quarter: number, fan: TFan): TFan
	local targets = targetsNow()
	local ways: { { Yaw: number, Off: number } } = {}
	for i = 1, Tune.ROUND_WAYS do
		local yaw = i / Tune.ROUND_WAYS * 2 * math.pi
		local off = math.pi
		for _, target in targets do
			local offset = target.Feet - from
			off = math.min(off, math.abs(shortWay(math.atan2(offset.x, offset.z), yaw)))
		end
		ways[i] = { Yaw = yaw, Off = off }
	end
	table.sort(ways, function(a, b)
		return a.Off < b.Off
	end)

	local lengths = Tune.LANE_LENGTHS
	for _, one in ways do
		local way = wayOf(one.Yaw)
		local runs, clutter = runsOf(from, way, lengths[1] * Tune.RAKE_FROM, lengths[#lengths] * Tune.RAKE_TO)
		for _, length in lengths do
			local lane = laneOn(runs, clutter, from, way, 0, length, quarter)
			if lane then table.insert(fan, { Lane = lane }) end
		end
	end

	return fan
end

-- Every lane from the high end over `from` found into `fan`, then the likeliest looked into, for one she starts down at `topAt`
-- (the enemy clock).
local function lookRound(show: TShow, from: vector, topAt: number, fan: TFan, needsFall: boolean, last: TLane?)
	fanOf(from, show.Quarter, fan)
	for _ = 1, Tune.LOOK_ROUNDS do
		local leavesIn = math.max(topAt - TimeCore.EnemyClock, 0)
		bestOf(fan, from, leavesIn, show.Turn, show.Quarter, needsFall, last, Tune.LOOKS_A_ROUND)
		breathe()
	end
end

-- The lane after `last`, which she is at the high end of in `leavesIn` seconds: through where somebody will be, else as near
-- by as there is, else back down the one she came by.
local function nextLane(
	last: TLane,
	fan: TFan,
	leavesIn: number,
	turn: number,
	quarter: number,
	needsFall: boolean
): (TLane, number)
	local lane, whose = bestOf(fan, last.To, leavesIn, turn, quarter, needsFall, last, Tune.AIR_LOOKS)
	if lane then return lane, whose end
	return {
		From = last.To,
		To = vector.create(last.From.x, last.To.y, last.From.z),
		Way = -last.Way,
		Yaw = math.atan2(-last.Way.x, -last.Way.z),
		Length = last.Length,
		Seconds = last.Seconds,
		RakeFrom = 1 - last.RakeTo,
		RakeTo = 1 - last.RakeFrom,
		Clutter = last.Clutter,
	},
		turn
end

-- The first lane of a show, through where somebody will be `leavesIn` seconds and part of a pass from now, its high end not far
-- from her: best behind her down the way she faces, so her thread hauls her off backwards. nil with no room for one.
local function firstLane(position: vector, yaw: number, leavesIn: number, quarter: number): TLane?
	local options: { { Lane: TLane, Score: number } } = {}
	local most = Tune.LANE_LENGTHS[#Tune.LANE_LENGTHS] / 2
	local wanted = wayOf(yaw) * -Tune.FIRST_BACK
	for _, target in targetsNow() do
		local aim = aimAt(target, leavesIn + 0.7)
		for i = 1, Tune.FIRST_WAYS do
			local laneYaw = yaw + i / Tune.FIRST_WAYS * 2 * math.pi
			local way = wayOf(laneYaw)
			local runs, clutter = nil :: { TRun }?, {} :: { number }
			for _, length in Tune.LANE_LENGTHS do
				local from = aim - way * (length / 2)
				local offset = flatOf(from - position)
				if vector.magnitude(offset) > Tune.FIRST_MOST then continue end
				if not runs then
					runs, clutter = runsOf(aim, way, -most * 0.6, most * 0.6)
				end
				local lane = laneOn(runs :: { TRun }, clutter, from, way, -length / 2, length, quarter)
				if not lane then continue end
				-- Behind her: her own way back, so many studs of it.
				local score = vector.magnitude(offset - wanted) / 15
					+ math.abs(shortWay(yaw, laneYaw)) * 1.5
					+ math.abs(Tune.LANE_WANTED - length) / 20
					+ lane.Clutter * Tune.CLUTTERED / 5
				table.insert(options, { Lane = lane, Score = score })
			end
		end
	end
	table.sort(options, function(a, b)
		return a.Score < b.Score
	end)
	for i = 1, math.min(#options, Tune.FIRST_LOOKS) do
		if isLaneClear(options[i].Lane) then return options[i].Lane end
	end

	-- Nobody can be come at from there: from by her, as near somebody as there is room.
	for _, back in Tune.FIRST_BACKS do
		local way = wayOf(yaw) * (if back < 0 then -1 else 1)
		local length, y = tools.TraceLine(position, way, math.abs(back), true)
		local flat = position + way * length
		local start = vector.create(flat.x, y, flat.z)
		local lane = bestOf(fanOf(start, quarter, {}), start, leavesIn, 0, quarter, false, nil, Tune.FIRST_LOOKS)
		if lane then return lane end
	end

	return nil
end

-- On with what she is looking for (show.Search), a slice a frame.
local function stepSearch(show: TShow)
	local thread = show.Search
	if not thread then return end
	sliceEnds = os.clock() + Tune.SEARCH_SLICE
	local isRight, why = coroutine.resume(thread)
	sliceEnds = nil
	assert(isRight, why)
	if coroutine.status(thread) == "dead" then show.Search = nil end
end

-- For the headless check of a map (tools/lune/bossfight.luau, `check lanes`).
redQueen.FirstLane = firstLane
redQueen.NextLane = nextLane
redQueen.FanOf = fanOf
redQueen.LookInto = bestOf
redQueen.FallOf = fallOf

local laneShapes: { [TData.TEnemyAttack]: TData.TEnemyAttack } = {}
-- What a lane warns of and lands, thrown up and on down it.
local function laneShapeOf(attack: TData.TEnemyAttack): TData.TEnemyAttack
	local cached = laneShapes[attack]
	if cached then return cached end
	local made = shape({
		Shape = "Line",
		Width = attack.Width or 16,
		Radius = 1,
		DamageScale = attack.DamageScale,
		KnockUp = Tune.KNOCK_UP,
		KnockAlong = Tune.KNOCK_ALONG,
	})
	laneShapes[attack] = made
	return made
end

-- Her blades down `lane`: seconds into a pass they get to where it is raked from, and how fast they run down it from there.
-- They slow a little on the way, so it is the steady run that is never further off them than it has to be (about 3 studs).
function redQueen.LaneRun(lane: TLane): (number, number)
	local start, length = lane.Length * lane.RakeFrom, lane.Length * (lane.RakeTo - lane.RakeFrom)
	local from, to = shareAt(lane, start) * lane.Seconds, shareAt(lane, start + length) * lane.Seconds
	local speed = length / math.max(to - from, 1e-3)
	local least, most = 0, 0
	for i = 1, Tune.RUN_LOOKS - 1 do
		local along = length * i / Tune.RUN_LOOKS
		local ahead = along - (shareAt(lane, start + along) * lane.Seconds - from) * speed
		least, most = math.min(least, ahead), math.max(most, ahead)
	end

	return from - (least + most) / 2 / speed, speed
end

-- `lane` warned of, for a pass that starts in `leavesIn`: one line, all of what her blades rake, and her blow runs down it
-- with them.
local function warnLane(boss: TBody, show: TShow, lane: TLane, leavesIn: number)
	local flat = lane.From + lane.Way * (lane.Length * lane.RakeFrom)
	local at = vector.create(flat.x, tools.FloorAt(flat.x, flat.z, lane.To.y), flat.z)
	local length = lane.Length * (lane.RakeTo - lane.RakeFrom)
	local reaches, speed = redQueen.LaneRun(lane)
	local laneShape = laneShapeOf(show.Attack)
	EnemyAttacksService.Telegraph(boss.Entity, laneShape, at, lane.Yaw, leavesIn + reaches, length, nil, speed)
end

-- ============================== The eggs ==============================

-- Where one of her young is thrown: beside a player, each in turn, on their floor.
local function youngSpot(position: vector, i: number): vector
	local targets = targetsNow()
	local target = targets[(i - 1) % math.max(#targets, 1) + 1]
	local feet = if target then target.Feet else position
	local far = Tune.EGG_FAR
	local best, bestFar = feet, 0
	for _ = 1, 6 do
		local way = wayOf(math.random() * 2 * math.pi)
		local wanted = far[1] + math.random() * (far[2] - far[1])
		local length, y = tools.TraceLine(feet, way, wanted)
		if length <= bestFar then continue end
		local flat = feet + way * length
		best, bestFar = vector.create(flat.x, y, flat.z), length
		if length >= Tune.EGG_LEAST then break end
	end

	return best
end

-- Egg number `egg` bursts: one of her young thrown out of it, one more to hold her shield.
local function throwYoung(boss: TBody, queen: TQueen, show: TShow, egg: number, i: number)
	local young = tools.MinionOf(show.Attack.Summons)
	local position = EnemyWorld:get(boss.Entity, Components.Position)
	if not young or not position then return end
	local yaw = EnemyWorld:get(boss.Entity, Components.Yaw) or 0
	local from = position - wayOf(yaw) * Tune.EGG_BEHIND + vector.create(0, Tune.EGG_UP, 0)
	local to = youngSpot(position, i)
	local damage = EnemyWorld:get(boss.Entity, Components.Damage) or boss.Data.BaseDamage
	local raised = show.Attack.Raised
	local healthScale = tools.SummonScale(boss) * (if raised then raised.Health else 1)
	local damageScale = damage / boss.Data.BaseDamage * (if raised then raised.Damage else 1)
	local instanceId, entity = EnemiesService.Spawn(young.Id, from, healthScale, damageScale)
	if not instanceId or not entity then return end

	-- Held as a body climbing out of the floor is: it bites nobody from the air.
	EnemyWorld:set(entity, Components.AttackWindup, BossesCore.EGG_FLIGHT + Tune.EGG_HOLD)
	EnemyWorld:set(entity, Components.AttackIndex, 0)
	EnemyWorld:set(entity, Components.Yaw, math.atan2(to.x - from.x, to.z - from.z))
	queen.Flights[entity] = { From = from, To = to, At = TimeCore.EnemyClock }
	boss.Guards[entity] = instanceId
	boss.GuardTotal += 1
	EnemiesService.ShowBodyToEveryone(instanceId)
	EnemyAttacksService.Telegraph(boss.Entity, Tune.EGG, to, 0, BossesCore.EGG_FLIGHT)
	tools.FireMove(boss, EBossMoves.EggThrown, egg, from, to, BossesCore.EGG_FLIGHT, instanceId)
	tools.SendShield(boss)
end

-- Her young's way through the air each frame, so a shot finds them there. Over the crowd's own fall, which is taken off.
local function stepFlights(queen: TQueen, now: number)
	for young, flight in queen.Flights do
		if not EnemyWorld:contains(young) then
			queen.Flights[young] = nil
			continue
		end
		local share = math.min((now - flight.At) / BossesCore.EGG_FLIGHT, 1)
		local at = BossesCore.EggPoint(flight.From, flight.To, share)
		EnemyWorld:set(young, Components.Position, at)
		EnemyWorld:set(young, Components.Velocity, vector.zero)
		EnemiesSpatialHash:Update(young, at)
		if share >= 1 then queen.Flights[young] = nil end
	end
end

local function growEggs(boss: TBody, queen: TQueen, now: number, position: vector)
	queen.GrownAt = now + queen.Swings.EggsGrow
	tools.FireMove(boss, EBossMoves.EggsGrown, 0, position, position, queen.Swings.EggsGrow)
end

-- ============================== The show ==============================

local function enter(show: TShow, phase: any, now: number, length: number)
	show.Phase = phase
	show.PhaseAt = now
	show.PhaseLength = length
end

-- Down `lane` from the high end she is at, from the moment `at` on (as the pass before it ended, not as this frame came).
local function beginSwing(boss: TBody, show: TShow, lane: TLane, at: number)
	enter(show, "Swing", at, lane.Seconds)
	show.Last, show.Lane, show.Next = show.Lane, lane, nil
	show.IsSettled, show.Rest = false, nil
	local fan: TFan = {}
	show.Fan = fan
	-- Whether she may fall on the pass after this one (stepSwing asks it again).
	local needsFall = show.Passes + 1 >= Tune.LEAST_PASSES
	show.Search = coroutine.create(function()
		lookRound(show, lane.To, at + lane.Seconds, fan, needsFall, lane)
	end)
	tools.FireMove(boss, EBossMoves.Swing, show.Index, lane.From, lane.To, lane.Seconds, TimeCore.EnemyClock - at)
end

-- Her eggs have burst: up her thread to her first lane, or on with the fight where there is no room for one.
local function beginRise(boss: TBody, queen: TQueen, show: TShow, now: number, position: vector, yaw: number)
	show.IsLaid = true
	local first = show.First
	local lane = if first then first.Lane else nil
	if not lane then
		enter(show, "Ground", now, 0)
		boss.BusyUntil = now
		return
	end

	local seconds = queen.Swings.ThreadUp[show.Quarter]
	enter(show, "Up", now, seconds)
	show.Next = lane
	show.From, show.FromYaw = position, yaw
	show.Round = shortWay(yaw, lane.Yaw)
	-- Where her thread is held is settled now; which way she comes down it, as her feet leave the floor (stepRise).
	local fan: TFan = {}
	show.Fan = fan
	show.Search = coroutine.create(function()
		lookRound(show, lane.From, now + seconds, fan, false, nil)
	end)
	tools.FireMove(boss, EBossMoves.ThreadUp, math.floor(lane.Length + 0.5), position, lane.From, seconds, lane.Yaw)
end

-- Her eggs bursting: her first lane looked for by the end of it. Not found by then, she waits for it the frame or two more.
local function stepEggs(boss: TBody, queen: TQueen, show: TShow, now: number, position: vector, yaw: number)
	local left = show.PhaseAt + show.PhaseLength - now
	if left > Tune.SEARCH_AHEAD then return end
	if not show.Search and not show.First then
		local leavesIn = left + queen.Swings.ThreadUp[show.Quarter]
		show.Search = coroutine.create(function()
			show.First = { Lane = firstLane(position, yaw, leavesIn, show.Quarter) }
		end)
	end
	stepSearch(show)
	if left <= 0 and show.First then beginRise(boss, queen, show, now, position, yaw) end
end

local function stepRise(boss: TBody, queen: TQueen, show: TShow, now: number)
	local lane = show.Next :: TLane
	local leaves = show.PhaseLength * queen.Swings.ThreadLeaves
	local elapsed = now - show.PhaseAt
	if elapsed < leaves then
		stepSearch(show)
		return
	end
	if not show.IsUp then
		show.IsUp = true
		local left = show.PhaseLength - elapsed
		local aimed, whose = bestOf(show.Fan, lane.From, left, show.Turn, show.Quarter, false, nil, Tune.AIR_LOOKS)
		if aimed then
			lane, show.Turn = aimed, whose
			show.Next = lane
			show.Round = shortWay(show.FromYaw, lane.Yaw)
			tools.FireMove(boss, EBossMoves.SwingAim, show.Index, lane.From, lane.To, left)
		end
		EnemyWorld:add(boss.Entity, Tags.Submerged)
		EnemiesSpatialHash:Remove(boss.Entity)
		warnLane(boss, show, lane, left)
	end

	local u = math.min((elapsed - leaves) / (show.PhaseLength - leaves), 1)
	local turned = show.FromYaw + show.Round * u * u * (3 - 2 * u)
	tools.Place(boss, BossesCore.ThreadPoint(show.From, lane.From, u), turned)
	if u >= 1 then beginSwing(boss, show, lane, show.PhaseAt + show.PhaseLength) end
end

-- Whether nothing holds her shield up any longer: her young are dead, or her time is up.
local function isOver(boss: TBody, show: TShow, now: number): boolean
	if not show.IsLaid then return false end
	return next(boss.Guards) == nil or now - show.StartedAt >= (show.Attack.ShieldSeconds or 20)
end

-- The shield comes down. What young are left stay in the fight.
local function dropShield(boss: TBody, queen: TQueen, now: number, position: vector)
	boss.Guards = {}
	EnemyWorld:remove(boss.Entity, Tags.Shielded)
	tools.SendShield(boss)
	growEggs(boss, queen, now, position)
end

-- Her thread gives on the way up: her shield breaks, and she flies on and comes down on her belly on `to`, warned of
-- where she hits the floor.
local function giveWay(boss: TBody, queen: TQueen, show: TShow, now: number, from: vector, to: vector)
	local crash = BossesCore.FALL_CRASH
	EnemyWorld:set(boss.Entity, Components.Immunity, Tune.FALL_IMMUNITY)
	dropShield(boss, queen, now, from)
	enter(show, "Fall", now, BossesCore.FALL_REST)
	show.From, show.To = from, to
	show.FromYaw = (show.Lane :: TLane).Yaw
	tools.FireMove(boss, EBossMoves.SwingFall, show.Index, from, to, BossesCore.FALL_REST, queen.Swings.Daze)
	EnemyAttacksService.Telegraph(boss.Entity, Tune.CRASH, (BossesCore.SwingFallPoint(from, to, crash)), 0, crash)
end

-- How long before the top her next lane has to be settled: as her turn onto it starts, or sooner for the shortest there is to
-- be warned of in time.
local function settlesIn(show: TShow): number
	local lane = show.Lane :: TLane
	local shortest = lane.To + vector.create(Tune.LANE_LENGTHS[1], 0, 0)
	local cutAt = Tune.FIRST_CUT * BossesCore.SwingSeconds(lane.To, shortest, show.Quarter)
	return math.max(BossesCore.SWING_TOP * lane.Seconds, Tune.LANE_WARNED - cutAt)
end

-- Whether her thread gives on this pass, settled before her next lane would be: never one warned of that she does not swing.
local function settleFall(boss: TBody, show: TShow, now: number)
	show.IsSettled = true
	if show.Passes < Tune.LEAST_PASSES or not isOver(boss, show, now) then return end
	local lane = show.Lane :: TLane
	local isLate = now - show.StartedAt >= (show.Attack.ShieldSeconds or 20) + Tune.LATE
	local to, from = fallOf(lane, isLate)
	if not to then return end
	local isClear = isAirClear(lane.Way, function(along: number): vector
		return (BossesCore.SwingFallPoint(from, to, along * BossesCore.FALL_CRASH))
	end, to.y)
	if isClear or isLate then show.Rest = to end
end

local function stepSwing(boss: TBody, queen: TQueen, show: TShow, now: number)
	local lane = show.Lane :: TLane
	local quarter = show.Quarter
	local elapsed = now - show.PhaseAt
	local left = lane.Seconds - elapsed
	local share = math.clamp(elapsed / lane.Seconds, 0, 1)
	if not show.IsSettled and share >= Tune.SETTLED_AT then settleFall(boss, show, now) end
	local rest = show.Rest
	if rest and share >= BossesCore.FALL_GIVES then
		local from = BossesCore.SwingPoint(lane.From, lane.To, share)
		giveWay(boss, queen, show, now, from, rest)
		return
	end

	local after: TLane? = show.Next
	if show.IsSettled and not rest and not after and left <= settlesIn(show) then
		-- On the pass after this one she may fall, if there is somewhere to.
		local needsFall = show.Passes + 1 >= Tune.LEAST_PASSES and isOver(boss, show, now + Tune.OVER_AHEAD)
		local settled, whose = nextLane(lane, show.Fan, math.max(left, 0), show.Turn, quarter, needsFall)
		after, show.Next, show.Turn = settled, settled, whose
		tools.FireMove(boss, EBossMoves.SwingAim, show.Index, lane.To, settled.To, math.max(left, 0))
		warnLane(boss, show, settled, math.max(left, 0))
	elseif not after then
		stepSearch(show)
	end

	if left <= 0 and after then
		show.Passes += 1
		beginSwing(boss, show, after, show.PhaseAt + lane.Seconds)
		return
	end
	local at = BossesCore.SwingPoint(lane.From, lane.To, share)
	local yaw = lane.Yaw
	local last = show.Last
	if after then
		yaw = select(4, BossesCore.SwingTurn(lane.From, lane.To, after.To, quarter, -left))
	elseif last and share < BossesCore.SWING_TOP then
		yaw = select(4, BossesCore.SwingTurn(last.From, last.To, lane.To, quarter, elapsed))
	end
	tools.Place(boss, at, yaw)
end

-- Back on the floor: where a gun and the crowd find her again.
local function land(boss: TBody, show: TShow, position: vector)
	local entity = boss.Entity
	show.IsUp = false
	EnemyWorld:remove(entity, Tags.Submerged)
	EnemiesSpatialHash:AddAABB(entity, position, EnemyWorld:get(entity, Components.HalfExtents) :: vector)
	EnemyWorld:set(entity, Components.Velocity, vector.zero)
end

local function stepFall(boss: TBody, queen: TQueen, show: TShow, now: number)
	local elapsed = now - show.PhaseAt
	local at, _, round = BossesCore.SwingFallPoint(show.From, show.To, elapsed)
	if show.IsUp and elapsed >= BossesCore.FALL_CRASH then
		land(boss, show, at)
		EnemyWorld:set(boss.Entity, Components.Immunity, Tune.CRASH_IMMUNITY)
	end
	tools.Place(boss, at, show.FromYaw + round)
	if elapsed < show.PhaseLength then return end
	queen.Show = nil
	queen.LiesFrom = now
	boss.BusyUntil = now + queen.Swings.Daze + queen.Swings.GetUp
	boss.HeldUntil = boss.BusyUntil
end

-- Down to her next line while she lies dazed: she is up again at once, though never before she has been seen to lie.
-- True while she lies or gets up.
function redQueen.Wake(boss: TBody, queen: TQueen, now: number, position: vector): boolean
	local swings = queen.Swings
	local wakesAt = queen.LiesFrom + swings.Daze
	if now >= wakesAt then return now < boss.HeldUntil end
	if now < queen.LiesFrom + Tune.LIES_LEAST then return true end
	tools.FireMove(boss, EBossMoves.Wake, 0, position, position, swings.GetUp)
	-- Woken once: from here on she only gets up.
	queen.LiesFrom = -math.huge
	boss.HeldUntil = now + swings.GetUp
	boss.BusyUntil = boss.HeldUntil
	return true
end

-- Her young counted, and what holds her shield told as it changes.
local function countYoung(boss: TBody, show: TShow)
	local isChanged = false
	for young in boss.Guards do
		if EnemyWorld:contains(young) then continue end
		boss.Guards[young] = nil
		isChanged = true
	end
	if not isChanged then return end
	if next(boss.Guards) ~= nil then
		tools.SendShield(boss)
	elseif show.Phase ~= "Ground" then
		tools.SendBareShield(boss)
	end
end

-- `quarter`: how many of her quarters are gone with this one.
local function startShow(
	boss: TBody,
	queen: TQueen,
	index: number,
	attack: TData.TEnemyAttack,
	now: number,
	position: vector,
	yaw: number,
	quarter: number
)
	local swings = queen.Swings
	queen.Quarter = quarter
	local show: TShow = {
		Index = index,
		Attack = attack,
		Quarter = quarter,
		StartedAt = now,
		Phase = "Eggs",
		PhaseAt = now,
		PhaseLength = swings.BurstLength * swings.BurstTempo[quarter],
		Lane = nil,
		Last = nil,
		Next = nil,
		Search = nil,
		First = nil,
		Fan = {},
		IsUp = false,
		IsLaid = false,
		IsSettled = false,
		Rest = nil,
		Passes = 0,
		Turn = 0,
		From = position,
		FromYaw = yaw,
		Round = 0,
		To = position,
	}
	queen.Show = show
	boss.Guards, boss.GuardTotal = {}, 0
	tools.SetBusy(boss, index, math.huge)
	EnemyWorld:set(boss.Entity, Components.Velocity, vector.zero)
	local tempo = swings.BurstTempo[quarter]
	tools.FireMove(boss, EBossMoves.EggBurst, quarter, position, position, yaw, tempo)
	-- Up with the first of her young thrown out: it is theirs to hold.
	tools.Schedule(boss, now + swings.Bursts[quarter][1] * tempo, function()
		boss.IsRaising = false
		if queen.Show ~= show then return end
		EnemyWorld:add(boss.Entity, Tags.Shielded)
		tools.SendBareShield(boss)
	end)
	local eggs = BossesCore.RED_EGGS[quarter]
	for i, at in swings.Bursts[quarter] do
		tools.Schedule(boss, now + at * tempo, function()
			if queen.Show == show then throwYoung(boss, queen, show, eggs[i], i) end
		end)
	end
end

-- ============================== The Haul ==============================

-- Where what she drags in stops, for the `i`th of `count`, by how she stands.
local function dragSpot(position: vector, yaw: number, i: number, count: number): vector
	local way = wayOf(yaw)
	local side = vector.create(way.z, 0, -way.x)
	return position + way * Tune.DRAG_TO + side * ((i - (count + 1) / 2) * Tune.DRAG_APART)
end

-- Her webs the Haul would take from `position` facing `yaw`, nearest first: long enough on the floor yet, near enough, and
-- none behind her.
local function websInReach(boss: TBody, position: vector, yaw: number, pullsIn: number, now: number): { TPatch }
	local webs = {}
	for _, patch in boss.Patches do
		if now < patch.From or now + pullsIn > patch.Until then continue end
		local offset = flatOf(patch.Center - position)
		if vector.magnitude(offset) > Tune.WEB_FAR then continue end
		local round = math.abs(shortWay(yaw, math.atan2(offset.x, offset.z)))
		if round > Tune.WEB_ARC then continue end
		if math.abs(patch.Center.y - position.y) > Tune.CATCH_HIGH then continue end
		table.insert(webs, patch)
	end
	table.sort(webs, function(a, b)
		return vector.magnitude(a.Center - position) < vector.magnitude(b.Center - position)
	end)

	return webs
end

-- How far `target` is off the edge of the nearest of `webs`: under 0 on it.
local function offWebs(webs: { TPatch }, target: TTarget): number
	local nearest = math.huge
	for _, web in webs do
		local rise = target.High - web.Center.y
		if rise < -1 or rise > Tune.CATCH_HIGH then continue end
		nearest = math.min(nearest, vector.magnitude(flatOf(target.Feet - web.Center)) - web.Radius * Tune.WEB_SHARE)
	end

	return nearest
end

-- The Haul made now: the yaw it is made at and how many times as likely it is, nil when no web of hers lies by anybody.
local function haulYaw(boss: TBody, position: vector, yaw: number): (number?, number?)
	if #boss.Patches == 0 then return nil, nil end
	local queen = boss.Queen :: TQueen
	local now = TimeCore.EnemyClock
	local pullsIn = queen.Swings.Pull * boss.Kit.TempoStart
	local best, bestOff = nil, Tune.WEB_NEAR
	for _, target in targetsNow() do
		local offset = flatOf(target.Feet - position)
		local aim = math.atan2(offset.x, offset.z)
		if math.abs(shortWay(yaw, aim)) > Tune.WEB_ARC then continue end
		local off = offWebs(websInReach(boss, position, aim, pullsIn, now), target)
		if off < bestOff then
			best, bestOff = aim, off
		end
	end
	if not best then return nil, nil end
	return best, if bestOff <= 0 then Tune.WEIGHT_ON else Tune.WEIGHT_NEAR
end

-- Her heave: every web she took comes off the floor, and in with it whoever stands on one.
local function heave(boss: TBody, webs: { TPatch }, position: vector, yaw: number, seconds: number)
	local patches = boss.Patches
	for _, web in webs do
		local at = table.find(patches, web)
		if at then table.remove(patches, at) end
	end

	-- Gathered first: how far apart they are set down goes by how many they are.
	local caught = {}
	for _, target in targetsNow() do
		if offWebs(webs, target) > 0 then continue end
		if tools.IsHeld(target.Entity) then continue end
		if domes.IsAny() and domes.Shelter(target.Feet + vector.create(0, 3, 0)) then continue end
		table.insert(caught, target)
	end
	for i, target in caught do
		local spot = dragSpot(position, yaw, i, #caught)
		local offset = flatOf(spot - target.Feet)
		local distance = vector.magnitude(offset)
		if distance < Tune.DRAG_LEAST then continue end
		-- As far as a body walks that way: never through a wall nor off a ledge.
		local length, y = tools.TraceLine(target.Feet, offset / distance, distance)
		if length < Tune.DRAG_LEAST then continue end
		local flat = target.Feet + offset * (length / distance)
		tools.FireMove(boss, EBossMoves.Hauled, 1, target.Feet, vector.create(flat.x, y, flat.z), seconds, target.Id)
	end
	local middle = dragSpot(position, yaw, 1, 1)
	for number, web in webs do
		tools.FireMove(boss, EBossMoves.Hauled, 0, web.Center, middle, seconds, number)
	end
end

local function startHaul(
	boss: TBody,
	queen: TQueen,
	index: number,
	attack: TData.TEnemyAttack,
	now: number,
	position: vector,
	yaw: number,
	tempo: number
)
	local swings = queen.Swings
	local pullsIn = swings.Pull * tempo
	local webs = websInReach(boss, position, yaw, pullsIn, now)
	for i = #webs, Tune.WEBS_MOST + 1, -1 do
		webs[i] = nil
	end
	-- They warn of a pull, not of a blow: taken back as she pulls, before they would land as one.
	local shown = table.create(#webs)
	for number, web in webs do
		tools.FireMove(boss, EBossMoves.HaulTaut, index, position, web.Center, pullsIn, number)
		local radius = web.Radius * Tune.WEB_SHARE
		local lands = pullsIn + Tune.WEB_LINGERS
		shown[number] = EnemyAttacksService.Telegraph(boss.Entity, Tune.WEB, web.Center, 0, lands, radius)
	end

	tools.Schedule(boss, now + pullsIn, function()
		for _, telegraphId in shown do
			EnemyAttacksService.TakeBack(telegraphId)
		end
		heave(boss, webs, position, yaw, (swings.LetGo - swings.Pull) * tempo)
	end)
	tools.StartSlam(boss, index, attack, now, position, yaw, tempo)
end

-- ============================== What BossService calls ==============================

-- What is kept of her, taken on as she comes; nil for a boss with no swings.
function redQueen.New(kit: TData.TEnemyBoss): TQueen?
	local swings = kit.Swings
	if not swings then return nil end
	return { Swings = swings, Quarter = 0, Show = nil, Flights = {}, GrownAt = 0, LiesFrom = -math.huge }
end

-- Makes her own move `attack` (Kind "Own"). BossService holds her for its Length; the show holds her itself, for the
-- quarter that is `quarter` of hers gone.
function redQueen.Start(
	boss: TBody,
	index: number,
	attack: TData.TEnemyAttack,
	now: number,
	position: vector,
	yaw: number,
	tempo: number,
	quarter: number
)
	local queen = boss.Queen
	if not queen then return end
	if attack.HealthLines then
		startShow(boss, queen, index, attack, now, position, yaw, math.clamp(quarter, 1, #BossesCore.RED_EGGS))
	else
		startHaul(boss, queen, index, attack, now, position, yaw, tempo)
	end
end

-- The yaw her move is made at from where she stands (BossService.think's far moves) and how many times as likely it is, nil
-- when there is nothing to make it on.
function redQueen.FarYaw(boss: TBody, attack: TData.TEnemyAttack, position: vector, yaw: number): (number?, number?)
	if attack.HealthLines then return nil, nil end
	return haulYaw(boss, position, yaw)
end

-- Her rests and cooldowns as shares of a boss's own, by how many of her quarters are gone.
function redQueen.Rest(queen: TQueen): number
	return queen.Swings.Rest[queen.Quarter + 1]
end

-- Whether her show holds her shield now, whatever guards are left: until her thread gives.
function redQueen.IsShowing(queen: TQueen?): boolean
	local show = if queen then queen.Show else nil
	return show ~= nil and show.Phase ~= "Fall"
end

-- She has fallen, or is handed to her ending's scene: off her thread at once, her eggs whole again.
function redQueen.LetGo(boss: TBody)
	local queen = boss.Queen
	if not queen then return end
	local show = queen.Show
	queen.Show = nil
	table.clear(queen.Flights)
	local position = EnemyWorld:get(boss.Entity, Components.Position)
	if not position then return end
	if show or TimeCore.EnemyClock < queen.GrownAt then
		queen.GrownAt = 0
		tools.FireMove(boss, EBossMoves.EggsGrown, 0, position, position, 0)
	end
	if not show or not show.IsUp then return end
	local lane = show.Lane
	local y = tools.FloorAt(position.x, position.z, if lane then lane.To.y else show.From.y)
	local floor = vector.create(position.x, y, position.z)
	land(boss, show, floor)
	tools.Place(boss, floor)
end

-- `player` has just been shown her: the pass she is on and the lane after it, as far as they have come.
function redQueen.ShowStanding(boss: TBody, queen: TQueen, player: Player)
	local show = queen.Show
	local lane = if show then show.Lane else nil
	if not show or not lane or show.Phase ~= "Swing" then return end
	local elapsed = TimeCore.EnemyClock - show.PhaseAt
	tools.TellMove(player, boss, EBossMoves.Swing, show.Index, lane.From, lane.To, lane.Seconds, elapsed)
	local after: TLane? = show.Next
	if not after then return end
	local left = math.max(lane.Seconds - elapsed, 0)
	tools.TellMove(player, boss, EBossMoves.SwingAim, show.Index, lane.To, after.To, left, 1)
end

-- A frame of her, before BossService moves her or picks her next move. True while her show carries her.
function redQueen.Step(boss: TBody, queen: TQueen, now: number, position: vector, yaw: number): boolean
	stepFlights(queen, now)
	local show = queen.Show
	if not show then return false end
	countYoung(boss, show)
	if show.Phase == "Eggs" then
		stepEggs(boss, queen, show, now, position, yaw)
	elseif show.Phase == "Up" then
		stepRise(boss, queen, show, now)
	elseif show.Phase == "Swing" then
		stepSwing(boss, queen, show, now)
	elseif show.Phase == "Fall" then
		stepFall(boss, queen, show, now)
	elseif isOver(boss, show, now) then
		queen.Show = nil
		dropShield(boss, queen, now, position)
	end

	local after = queen.Show
	return after ~= nil and after.Phase ~= "Ground"
end

return redQueen
