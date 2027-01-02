-- The Shattered Giant (wave 80) and The Core (100): where are his hands? Assets/models/Bosses/ShatteredGiant/moves/FIGHT.md is
-- their fight and pick.py its rule. His body hangs over the pool and hardly acts; his two hands act each by itself, anywhere on the
-- map, and are bodies of their own (GiantHand: what hits one counts on him too), broken for a while at 0 and both at once laying
-- his core bare. The Core is the same giant with other numbers: no Locks, a flood that takes the floor a level at a time, and a
-- light that goes round a prism in one of his hands.
--
-- One player has one mark: `fits` keeps a new one clear of every other, in place or in time, and a blow of GiantCore.BLOW never
-- finds a player twice within GRACE (graceful). Whatever a hand has still to do hangs on its Turn number (later), so a broken one
-- does none of it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local CharacterService = require(ServerScriptService.Server.Services.CharacterService)
local EnemiesService = require(ServerScriptService.Server.Services.EnemiesService)
local EnemyAttacksService = require(ServerScriptService.Server.Services.EnemyAttacksService)
local EnemyMovementService = require(ServerScriptService.Server.Services.EnemyMovementService)
local arenaMap = require(ServerScriptService.Server.Utils.arenaMap)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local EBossMoves = require(ReplicatedStorage.Types.Enums.EBossMoves)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local Blows = require(script.Parent.Parent.Blows)
local Escape = require(script.Parent.Parent.Escape)
local Lava = require(script.Parent.Parent.Lava)
local Geysers = require(script.Parent.Parent.Geysers)
local LightPlaces = require(script.Parent.Parent.LightPlaces)
local Pick = require(script.Parent.Parent.Pick)
local Posts = require(script.Parent.Parent.Posts)
local RaySpots = require(script.Parent.Parent.RaySpots)
local Types = require(script.Parent.Parent.Types)
local Wall = require(script.Parent.Parent.Wall)
local Watch = require(script.Parent.Parent.Watch)

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local SHATTERED = GiantCore.Shattered
local HAND, HUNT, CLAP, CAGE = SHATTERED.Hand, SHATTERED.Hunt, SHATTERED.Clap, SHATTERED.Cage
local RIP, COLLAPSE, LOCK = SHATTERED.Rip, SHATTERED.Collapse, SHATTERED.Lock
local PULL, BARE = SHATTERED.Pull, SHATTERED.Bare
local RAY, SLAB = GiantCore.Core.Ray, GiantCore.Core.Slab

-- pick.py's numbers, by the squad's size (1 to 4) where there are four.
local Tune = table.freeze({
	-- From a blow's landing to the next mark at somebody; the share of it left while one of his hands is broken.
	REST = table.freeze({ 1, 0.9, 0.8, 0.7 }),
	CORE_REST = table.freeze({ 0.5, 0.45, 0.4, 0.35 }),
	ONE_HAND_REST = 2 / 3,
	-- On platforms nobody runs far and each blow is a hop aside, so there is more of him at once and less floor: his rest there, how
	-- many blows may be on their way at one player (a squad of so many; never two that Escape finds no way out of), and what a fist
	-- leaves: its hole wells up with lava, so wide and so long.
	PLATFORM_REST = table.freeze({ 0.9, 0.35, 0.25, 0.15 }),
	PLATFORM_CORE_REST = table.freeze({ 0.25, 0.2, 0.15, 0.1 }),
	AT_ONE = table.freeze({ 2, 2, 2, 2 }),
	HOLE = table.freeze({ Shattered = 8, Core = 8.5 }),
	HOLE_LASTS = table.freeze({ Shattered = 13, Core = 14 }),
	-- The Core on this map leaves its Cage out: on its last platforms the way out of one is over the lava.
	CAGELESS = "SpiderCave",
	-- With so many players a fist that comes up under one sends his lava up under so many of the others in the same breath, and his
	-- slabs drop so many at once.
	GEYSERS = table.freeze({ Shattered = table.freeze({ 0, 1, 2, 3 }), Core = table.freeze({ 0, 1, 2, 3 }) }),
	GEYSER_RADIUS = 7,
	SLABS_ONCE = table.freeze({ 1, 2, 2, 4 }),
	HOLE_CLEAR = 5,
	COOLS_FIRST = 0.3,
	HOLE_APART = 2,
	PLATFORM_RIP_EVERY = table.freeze({ Shattered = 10, Core = 6 }),
	-- A slab that would leave somebody no way out comes down beside them instead, the nearest of these off that leaves them one; else in the
	-- lava, so far off.
	SLAB_ASIDE = table.freeze({ 4, 7, 10, 14 }),
	SLAB_LAVA = table.freeze({ 12, 16, 20, 24, 28 }),
	PLATFORM_COLLAPSE = 26,
	-- With so many players his hands go from one to the next under the floor there, as The Core's do on the islands.
	QUICK_FROM = 1,
	-- (The fists find them there; a Cage or a Clap takes his hands for longer.)
	PLATFORM_WEIGHTS = table.freeze({ Hunt = 1.4, Cage = 0.35, Rip = 0.9, Clap = 0.7, Ray = 1.6 }),
	THINKS_EVERY = 0.1,
	-- Nothing of his before this long into the fight.
	OPENS = 1,
	-- Two blows that can find the same player are this long apart, two marks this far.
	APART = 1.6,
	GAP = 5,
	-- A blow of GiantCore.BLOW leaves whoever it struck alone for this long.
	GRACE = 1.6,
	-- What each is drawn by, and how much a move keeps for each time it is among his last FRESH.
	WEIGHTS = table.freeze({ Hunt = 1, Cage = 0.7, Rip = 0.9, Clap = 1.6, Ray = 1.6 }),
	RIP_SQUAD = 0.5,
	AGAIN = 0.45,
	FRESH = 4,
	-- A mark on the floor this long before it was broken off was still one at them.
	SEEN = 0.5,
	-- How much a blow that has not landed on somebody counts beside one that was not laid at them, and up to when.
	LANDED_SHARE = 0.25,
	LANDED_MOST = 30,
	-- Whoever keeps dry off the platforms is owed so much more.
	OUT_FIRST = 60,
	COLLAPSE_FIRST = 18,
	COLLAPSE_EVERY = 30,
	-- Collapse waits for nobody who has gone this long without a mark.
	OWED = 15,
	-- A Clap takes both hands from the others only while the next has waited less than this.
	CLAP_WAIT = 12,
	RIP_EVERY = 20,
	-- A strip is torn when one has somebody within this far of it.
	RAY_FROM = 45,
	RAY_EVERY = 22,
	-- On the islands less can be done to them, so what is left comes sooner: his rest shrinks evenly to this share of itself
	-- until LATE_FULL.
	LATE_REST = 0.4,
	LATE_FULL = 240,
	LATE_COLLAPSE = 22,
	LATE_RAY = 18,
	-- A hand left under the floor goes home when nothing is asked of it for this long.
	UNDER_WAITS = 1,
	-- Everybody has to be this near the hand (for a light that goes only half round: further), RAY_PAST beyond its reach, or in the
	-- part it leaves, this many degrees inside it (FIGHT.md, "Where he may do it"; ways.py measured each).
	RAY_NEAR = 48,
	RAY_HALF_NEAR = 62,
	RAY_LEAVES = 8,
	RAY_PAST = 4,
	SLABS_STAND_FROM = 90,
	ISLANDS_FROM = 180,
	-- On an island a fist comes up with this much clear floor each way: no nearer to its post than whoever is at it can get off.
	POST = 4.5,
	-- Shares of his health: a hand (14 s of the median player's fire alone), one in a Lock, a finger, a slab, a prism.
	HAND_HEALTH = 0.066,
	-- On platforms a hand holds against a squad's fire so many times that long: his hands are what he strikes with.
	HAND_HEADS = table.freeze({ 1, 1.4, 1.7, 2 }),
	LOCK_HEALTH = 0.0142,
	-- A hand is broken only once it has struck so many times since it came up, the second of them only once he has made so many moves
	-- since both were last down, and one in a Lock only so far into it, its ring told. Until then what hits it counts on him and it
	-- holds at this share of its health, about to go.
	HAND_STRIKES = 1,
	MOVES = 5,
	LOCK_HOLDS = 5.6,
	HELD_SHARE = 0.3,
	-- His core bare, the hand that went first is mended so far in, and strikes while it is.
	MENDS_FIRST = 1.35,
	-- With nothing of his on the floor for so long, whatever his hands or his body are at, his lava comes up under so many of them.
	BOILS_AFTER = 1,
	BOILS = table.freeze({ 1, 2, 3, 3 }),
	FINGER_HEALTH = 0.0072,
	SLAB_HEALTH = 0.012,
	PRISM_HEALTH = 0.0235,
	-- Of a hand's health: what a broken finger costs it, and one of his own blows landing on it.
	FINGER_COSTS = 0.15,
	OWN_BLOW = 0.2,
	-- How far a hand reaches round where it stands, for a blow of his own.
	HAND_WIDE = 3,
	-- Floor a mark needs dry: this long past its landing, and this far out past its edge.
	DRY_AFTER = 3,
	OUT = 1.5,
	-- Free over a fist, a Clap or a Cage.
	ROOF = 13,
	-- A finger, as a player runs into it.
	FINGER_WIDE = 0.9,
	FINGER_TALL = 9,
	-- He turns to whom a hand goes at when they are this far off where he looks.
	TURNS_PAST = 35,
	-- On platforms (Escape): how hard he pulls, the hardest first that everybody gets clear of; and how long he puts a Collapse off that
	-- nobody could be sure of.
	PULLS = table.freeze({ 8, 6, 4.5 }),
	LOCK_PULLS = table.freeze({ 6, 4 }),
	LOCK_SPARE = 0.6,
	PUT_OFF = 3,
	-- The lines his gap is looked for along, and the ways a Cage may open, in degrees; dry floor so far past its fingers.
	GAP_STEP = 5,
	CAGE_WAYS = table.freeze({ 0, 45, -45, 90, -90, 135, -135, 180 }),
	CAGE_PAST = table.freeze({ 2, 5 }),
	-- A strip that lies under platforms is left where it is: none may be nearer to it.
	STRIP_CLEAR = 12,
	-- From so long into the fight on, one place a step.
	RAY_ASKS = 40,
	RAY_AGAIN = 1.5,
})

local FLAT = vector.create(1, 0, 1)
local LEFT, RIGHT = 1, 2

type TWatched = Types.TWatched

-- A warned blow of his still to land. By: the hands it is, `BODY` his own.
type TMark = {
	Kind: "Circle" | "Box" | "Ring",
	At: vector,
	-- A circle's radius; a box's half length and half width.
	Size: number,
	Wide: number,
	Yaw: number,
	ShownAt: number,
	LandsAt: number,
	By: number,
	Whom: { [any]: boolean },
	Warning: number?,
}

type THand = {
	Side: number,
	-- Its body, nil while it is broken.
	Entity: any,
	Health: number,
	-- Its clip's own root and yaw, the clip and since when; At: where its body stands.
	Root: vector,
	Yaw: number,
	Clip: string,
	ClipAt: number,
	At: vector,
	IsHome: boolean,
	-- Under the floor where its last fist stood (on the islands), waiting for the next.
	IsUnder: boolean,
	FreeAt: number,
	-- What it has still to do is only done while this is as it was.
	Turn: number,
	BrokenAt: number?,
	-- Blows it has landed since it came up.
	Strikes: number,
	-- What stands of its Cage.
	Fingers: { [any]: Wall.TWall },
	CageMark: TMark?,
}

type TWake = { Whom: TWatched, Hand: THand, At: vector, StartAt: number, Goal: vector?, Till: number }
type TSlab = { Health: number, IsUp: boolean }
type TStanding = { Entity: any, At: vector, Wall: Wall.TWall, Until: number }
type TPull = { From: number, Till: number, Speed: number, Reach: number }
-- Stuck: who had no way to a gap as they were told (Escape); the ring leaves them alone.
type TLock = { StartedAt: number, Slams: number, Gap: number?, Kept: { [number]: number }, Stuck: { [any]: boolean } }
type TLight = {
	Hand: THand,
	At: vector,
	Prism: any,
	First: number,
	Sense: number,
	IsHalf: boolean,
	StartedAt: number,
	Struck: { [any]: boolean },
	IsShown: boolean,
	-- How far ahead of it, the way it goes, whoever it was laid at stood.
	Laid: { [any]: number },
}

type TState = {
	IsCore: boolean,
	StartedAt: number,
	Hands: { THand },
	Marks: { TMark },
	Wakes: { TWake },
	Line: { string },
	NextAt: number,
	ThinksAt: number,
	-- When each player was last struck by a blow of GiantCore.BLOW.
	Hard: { [any]: number },
	Slabs: { TSlab },
	-- What he had before this frame, while slabs take what is meant for him.
	Kept: number?,
	Standing: { TStanding },
	Pull: TPull?,
	Lock: TLock?,
	Light: TLight?,
	-- Until when his body is in a move of its own.
	BodyUntil: number,
	CollapseAt: number,
	RipAt: number,
	RayAt: number,
	-- Drops still to come of a strip's slabs, so nothing else is begun over them.
	DropsUntil: number,
	Level: number,
	-- When something of his was last on the floor.
	MarkedAt: number,
	Forced: string?,
}

local BODY = 4
-- His lava's own, neither a hand's nor his body's: a mark no hand's breaking takes back.
local LAVA = 8

local tools: Types.TTools = nil :: any
local core: Types.TCore = nil :: any
local field: Types.TField? = nil

local Shattered = {}

function Shattered.Bind(lent: Types.TTools, giants: Types.TCore)
	tools, core = lent, giants
end

function Shattered.BindField(lent: Types.TField)
	field = lent
end

-- Each of his lines is answered by a Lock.
Shattered.Lines = table.freeze({ 0.75, 0.5, 0.25 })
Shattered.Between = 4
Shattered.Heads = table.freeze({ 0.94, 1.35, 1.6, 2.35 })
-- What a fist leaves on platforms. (The strips are the field's.)
Shattered.Patches = 12

-- ============================== Small things ==============================

local function flat(offset: vector): number
	return vector.magnitude(offset * FLAT)
end

local function wayOf(degrees: number): vector
	local yaw = math.rad(degrees)
	return vector.create(math.sin(yaw), 0, math.cos(yaw))
end

local function onFloor(at: vector): vector
	return vector.create(at.x, tools.FloorAt(at.x, at.z, at.y), at.z)
end

local function shareOf(body: Types.TBody, share: number): number
	return (EnemyWorld:get(body.Entity, Components.MaxHealth) or 0) * share
end

local function since(state: TState, now: number): number
	return now - state.StartedAt
end

local function restOf(giant: Types.TGiant, state: TState): number
	local rests = if Escape.IsOn()
		then if state.IsCore then Tune.PLATFORM_CORE_REST else Tune.PLATFORM_REST
		else if state.IsCore then Tune.CORE_REST else Tune.REST
	local rest = rests[Pick.Squad(giant)]
	if state.IsCore then
		local late = (since(state, TimeCore.EnemyClock) - Tune.ISLANDS_FROM) / (Tune.LATE_FULL - Tune.ISLANDS_FROM)
		rest *= 1 - (1 - Tune.LATE_REST) * math.clamp(late, 0, 1)
	end
	for _, hand in state.Hands do
		if hand.BrokenAt then return rest * Tune.ONE_HAND_REST end
	end
	return rest
end

-- Whom a blow of GiantCore.BLOW leaves alone, as EnemyAttacksService keeps whom one has struck already; and `stuck`, by Escape.
local function graceful(state: TState, stuck: { [any]: boolean }?): { [any]: boolean }
	return setmetatable({ Stuck = stuck } :: any, {
		__index = function(_, entity: any): boolean
			if stuck and stuck[entity] then return true end
			return TimeCore.EnemyClock < (state.Hard[entity] or -math.huge) + Tune.GRACE
		end,
		__newindex = function(_, entity: any)
			state.Hard[entity] = TimeCore.EnemyClock
		end,
	}) :: any
end

local function strike(body: Types.TBody, state: TState, watched: TWatched)
	local now = TimeCore.EnemyClock
	if now < (state.Hard[watched.Entity] or -math.huge) + Tune.GRACE then return end
	state.Hard[watched.Entity] = now
	local health = World:get(watched.Entity, Components.MaxHealth) or 100
	CharacterService.Damage(watched.Entity, health * GiantCore.BLOW, body.Entity)
end

-- ============================== His hands ==============================

-- Seconds from a clip's order until the hand it takes down through the floor is drawn under it (GiantHands' dives, measured off their films).
local GOES_UNDER = table.freeze({ Clap = 0.48, Cage = 0.35, RayHold = 0.5 })

-- `hand` begins `clip` round `root` facing `degrees`, `into` seconds into it.
local function clip(body: Types.TBody, hand: THand, name: string, root: vector, degrees: number, into: number?)
	local number = table.find(GiantCore.HandClips, name) or 1
	if hand.Side == RIGHT then
		number += GiantCore.HAND_RIGHT_CLIP
	end
	tools.FireMove(body, EBossMoves.HandClip, number, hand.Root, root, math.rad(degrees), into or 0)
	hand.Clip, hand.ClipAt = name, TimeCore.EnemyClock - (into or 0)
	hand.Root, hand.Yaw, hand.IsHome, hand.IsUnder = root, degrees, false, false
end

local function standAt(hand: THand, at: vector, degrees: number)
	hand.At = at
	local entity = hand.Entity
	if not entity or not EnemyWorld:contains(entity) then return end
	EnemyWorld:set(entity, Components.Position, at)
	EnemyWorld:set(entity, Components.Yaw, math.rad(degrees))
	EnemiesSpatialHash:Update(entity, at)
end

local function setHandState(hand: THand)
	local entity = hand.Entity
	if not entity or not EnemyWorld:contains(entity) then return end
	local share = (EnemyWorld:get(entity, Components.CurrentHealth) or 0) / hand.Health
	local prism = GiantCore.Molten.Prism
	local crack = if share <= 1 / 3 then prism.Breaking elseif share <= 2 / 3 then prism.Cracked else 0
	local state = crack + if hand.Side == RIGHT then 1 else 0
	if EnemiesService.GetState(entity) ~= state then EnemiesService.SetState(entity, state) end
end

-- Its body, with `share` of its health.
local function standHand(body: Types.TBody, giant: Types.TGiant, hand: THand, share: number)
	hand.Health = shareOf(body, Tune.HAND_HEALTH) * if Escape.IsOn() then Tune.HAND_HEADS[giant.Party] else 1
	hand.BrokenAt = nil
	hand.Strikes = 0
	local entity = core.StandPart(body, EEnemiesIds.GiantHand, hand.At, hand.Health)
	hand.Entity = entity
	if not entity then return end
	EnemyWorld:set(entity, Components.CurrentHealth, hand.Health * share)
	standAt(hand, hand.At, hand.Yaw)
	setHandState(hand)
end

-- Whether it can be broken yet.
local function isHeld(giant: Types.TGiant, hand: THand, now: number): boolean
	local state: TState = giant.State
	local lock = state.Lock
	if lock then return now < lock.StartedAt + Tune.LOCK_HOLDS end
	if state.Hands[3 - hand.Side].BrokenAt and giant.Moves < Tune.MOVES then return true end
	return hand.Strikes < Tune.HAND_STRIKES
end

local function holdHand(giant: Types.TGiant, hand: THand, now: number)
	local entity = hand.Entity
	if not entity or not EnemyWorld:contains(entity) then return end
	local held = isHeld(giant, hand, now)
	if held == EnemyWorld:has(entity, Components.HealthStop) then return end
	if held then
		EnemyWorld:set(entity, Components.HealthStop, 1)
	else
		EnemyWorld:remove(entity, Components.HealthStop)
	end
end

-- `run` at `time`, unless the hand has been broken off what it was doing by then.
local function later(body: Types.TBody, hand: THand, time: number, run: () -> ())
	local turn = hand.Turn
	tools.Schedule(body, time, function()
		if hand.Turn == turn then run() end
	end)
end

-- Sent down through the floor to come up at `at`: until it is drawn under (`goes` seconds, none where it is under already) it is shot where it hangs.
local function standUnder(body: Types.TBody, hand: THand, now: number, goes: number, at: vector, degrees: number)
	if goes <= 0 then
		standAt(hand, at, degrees)
		return
	end
	later(body, hand, now + goes, function()
		standAt(hand, at, degrees)
	end)
end

local function homeOf(giant: Types.TGiant, hand: THand): vector
	return GiantCore.HandHome(giant.Root, math.rad(giant.Facing), hand.Side)
end

-- Out at his side while the slabs turn or he opens, or flung with one: shots are tested where it is drawn.
local function standOut(giant: Types.TGiant, hand: THand, spot: Vector3)
	standAt(hand, GiantCore.HandSpot(giant.Root, math.rad(giant.Facing), hand.Side, spot), giant.Facing)
end

-- It hangs beside him again, up through the floor (`isUp`) or over it.
local function goHome(body: Types.TBody, giant: Types.TGiant, hand: THand, isUp: boolean)
	local home = homeOf(giant, hand)
	clip(body, hand, if isUp then "HandUp" else "HandIdle", home, giant.Facing)
	hand.IsHome = true
	standAt(hand, home, giant.Facing)
end

local function freeAt(hand: THand, time: number)
	hand.FreeAt = time
end

local function takeFingers(hand: THand)
	for finger, wall in hand.Fingers do
		Wall.Free(wall)
		core.TakePart(finger)
	end
	table.clear(hand.Fingers)
end

-- ============================== Marks ==============================

local function isInMark(mark: TMark, point: vector): boolean
	local offset = (point - mark.At) * FLAT
	if mark.Kind ~= "Box" then return vector.magnitude(offset) < mark.Size end
	local way = wayOf(mark.Yaw)
	local along = vector.dot(offset, way)
	local aside = vector.magnitude(offset - way * along)
	return math.abs(along) < mark.Size and aside < mark.Wide
end

-- How far round its middle a mark counts for the room between two.
local function reachOf(mark: TMark): number
	if mark.Kind ~= "Box" then return mark.Size end
	return math.sqrt(mark.Size * mark.Size + mark.Wide * mark.Wide) * 0.8
end

-- Would anybody run into two marks before the one at `at` lands: whom it is for into another's, or somebody with one of their own
-- into this? By everybody's run as it is.
local function meets(giant: Types.TGiant, at: vector, size: number, lands: number, whom: TWatched, now: number): boolean
	local state: TState = giant.State
	if #state.Marks == 0 then return false end
	for step = 0, lands + 0.2, 0.2 do
		for _, watched in giant.Watch.List do
			local there = Watch.Ahead(tools, watched, now, step)
			if watched == whom then
				for _, mark in state.Marks do
					if mark.Kind == "Ring" or mark.LandsAt < now + step or mark.ShownAt > now + step then continue end
					if not mark.Whom[watched.Entity] and isInMark(mark, there) then return true end
				end
			elseif flat(there - at) < size + 1 then
				for _, mark in state.Marks do
					if mark.LandsAt >= now + step and mark.Whom[watched.Entity] then return true end
				end
			end
		end
	end

	return false
end

-- Whether a mark `size` round `at` that lands in `seconds` may be laid by `by`: over no other's nor within GAP of it, unless they
-- land APART from each other, and nobody led into two.
local function fits(
	giant: Types.TGiant,
	at: vector,
	size: number,
	seconds: number,
	by: number,
	whom: TWatched?,
	now: number
): boolean
	local state: TState = giant.State
	if whom and #giant.Watch.List > 1 and meets(giant, at, size, seconds, whom, now) then return false end
	for _, mark in state.Marks do
		if mark.By == by or math.abs(mark.LandsAt - now - seconds) >= Tune.APART then continue end
		if mark.Kind == "Ring" then
			if flat(at - giant.Root) - size <= mark.Size + Tune.GAP then return false end
		elseif flat(at - mark.At) <= reachOf(mark) + size + Tune.GAP then
			return false
		end
	end

	return true
end

-- The Core's floor is islands by now.
local onIslands = false

-- Whether somebody it is right to strike off the platforms stands in it (Watch.Outs).
local function isAtOut(giant: Types.TGiant, at: vector, size: number): boolean
	for _, watched in giant.Watch.List do
		if watched.IsOut and flat(watched.Feet - at) < size then return true end
	end
	return false
end

-- Whether a mark may be there at all: on dry floor under no low roof, with a way out of it that ends on dry floor too. `shape` is the
-- mark itself where it is no circle.
local function isOpen(
	giant: Types.TGiant,
	at: vector,
	size: number,
	seconds: number,
	needsRoof: boolean,
	shape: TMark?
): boolean
	if math.abs(tools.FloorAt(at.x, at.z, at.y) - at.y) > 1 then return false end
	local lent = field
	local needed = seconds + Tune.DRY_AFTER
	if lent and lent.DryFor(at.x, at.z, at.y) < needed and not isAtOut(giant, at, size) then return false end
	if needsRoof then
		local hit, seen = sightCast((at + vector.create(0, 1, 0)) :: any, vector.create(0, Tune.ROOF, 0) :: any)
		if hit and seen < Tune.ROOF then return false end
	end
	if Escape.IsOn() then
		-- Not right beside a hole of his: one side of whoever is there is shut already. (Whoever keeps dry off the platforms is
		-- to leave there.)
		local isAtHole = false
		for _, patch in giant.Lava.Patches do
			isAtHole = isAtHole or flat(patch.At - at) < patch.Size + Tune.HOLE_APART
		end
		if isAtHole and not isAtOut(giant, at, size) then return false end
		local now = TimeCore.EnemyClock
		local others: { TMark } = {}
		for _, mark in (giant.State :: TState).Marks do
			if mark.Kind ~= "Ring" and math.abs(mark.LandsAt - now - seconds) < Tune.APART then
				table.insert(others, mark)
			end
		end
		return Escape.IsFair(giant, now, function(point)
			if if shape then isInMark(shape, point) else flat(point - at) < size then return true end
			-- Never out of the one into the other.
			for _, mark in others do
				if isInMark(mark, point) then return true end
			end
			return false
		end, seconds)
	end
	for turn = 0, 315, 45 do
		local way = wayOf(turn)
		local far = size + Tune.OUT
		if tools.TraceLine(at, way, far + 2) < far then continue end
		-- (The islands' posts are on no grid.)
		if onIslands and Posts.IsBetween(at, at + way * far) then continue end
		local out = at + way * far
		if not lent or lent.DryFor(out.x, out.z, out.y) >= needed then return true end
	end

	return false
end

-- A blow told at `whom` that will not come, for they broke it off: it was laid at them all the same.
local function wasLaid(giant: Types.TGiant, whom: { [any]: any })
	for entity in whom do
		local watched = giant.Watch.By[entity]
		if watched then watched.LaidAt = TimeCore.EnemyClock end
	end
end

local function dropMark(giant: Types.TGiant, mark: TMark, isTakenBack: boolean)
	local state: TState = giant.State
	local index = table.find(state.Marks, mark)
	if index then table.remove(state.Marks, index) end
	if not isTakenBack then return end
	if TimeCore.EnemyClock - mark.ShownAt >= Tune.SEEN then wasLaid(giant, mark.Whom) end
	if mark.Warning then EnemyAttacksService.TakeBack(mark.Warning) end
end

-- All of them at once: he is broken off, or breaks off himself.
local function dropMarks(giant: Types.TGiant)
	local state: TState = giant.State
	for _, mark in state.Marks do
		if TimeCore.EnemyClock - mark.ShownAt >= Tune.SEEN then wasLaid(giant, mark.Whom) end
	end
	table.clear(state.Marks)
end

-- `share` of its health off a hand by his own doing.
local function hurtOwn(hand: THand, share: number)
	local entity = hand.Entity
	if not entity or not EnemyWorld:contains(entity) then return end
	EnemiesService.Wound(nil, entity, hand.Health * share)
	setHandState(hand)
end

-- Lays a mark and its warning: `lands` seconds from now, by one hand (its side), both or his body. `onLand` after it has struck.
local function lay(
	body: Types.TBody,
	giant: Types.TGiant,
	now: number,
	mark: TMark,
	hand: THand?,
	how: Blows.TBlow,
	onLand: (() -> ())?
)
	local state: TState = giant.State
	table.insert(state.Marks, mark)
	local seconds = mark.LandsAt - now
	if mark.Kind ~= "Ring" and Escape.IsOn() then
		-- Whoever turns out to have no way out of it all the same it leaves alone.
		local stuck = Escape.Stuck(giant, now, function(at)
			return isInMark(mark, at)
		end, seconds)
		if next(stuck) then
			how = table.clone(how)
			how.Shared = if how.Shared then graceful(state, stuck) else stuck
		end
	end
	if mark.Kind == "Box" then
		local from = mark.At - wayOf(mark.Yaw) * mark.Size
		mark.Warning = Blows.Line(body, from, mark.Yaw, mark.Size * 2, mark.Wide * 2, seconds, how)
	else
		mark.Warning = Blows.Circle(body, mark.At, mark.Size, seconds, how)
	end
	local function land()
		dropMark(giant, mark, false)
		Watch.Lands(giant.Watch, mark.LandsAt, function(watched)
			return isInMark(mark, watched.Feet)
		end, mark.Whom)
		state.NextAt = math.max(state.NextAt, mark.LandsAt + restOf(giant, state))
		-- His own blow on his own hand.
		if hand then
			hand.Strikes += 1
			for _, other in state.Hands do
				if bit32.band(mark.By, other.Side) ~= 0 or not other.Entity then continue end
				if flat(other.At - mark.At) < mark.Size + Tune.HAND_WIDE then hurtOwn(other, Tune.OWN_BLOW) end
			end
		end
		if onLand then onLand() end
	end
	if hand then
		later(body, hand, mark.LandsAt, land)
	else
		tools.Schedule(body, mark.LandsAt, land)
	end
end

local function circleAt(at: vector, size: number, now: number, seconds: number, by: number, whom: TWatched?): TMark
	return {
		Kind = "Circle",
		At = at,
		Size = size,
		Wide = size,
		Yaw = 0,
		ShownAt = now,
		LandsAt = now + seconds,
		By = by,
		Whom = if whom then { [whom.Entity] = true } else {},
	}
end

-- ============================== Slabs over him ==============================

local function slabsUp(state: TState): number
	local count = 0
	for _, slab in state.Slabs do
		if slab.IsUp then
			count += 1
		end
	end

	return count
end

local function loseSlab(body: Types.TBody, giant: Types.TGiant, number: number, isTold: boolean)
	local state: TState = giant.State
	local slab = state.Slabs[number]
	if not slab or not slab.IsUp then return end
	slab.IsUp = false
	if isTold then tools.FireMove(body, EBossMoves.SlabGone, number, giant.Root, giant.Root, 0) end
	if slabsUp(state) > 0 then return end
	state.Kept = nil
	-- Held at his own line again, or at none.
	giant.StopAt = -1
end

local function loseSlabs(body: Types.TBody, giant: Types.TGiant)
	for number in (giant.State :: TState).Slabs do
		loseSlab(body, giant, number, true)
	end
end

-- What was meant for him since the last frame is given back to him and taken off a slab.
local function stepSlabs(body: Types.TBody, giant: Types.TGiant)
	local state: TState = giant.State
	local kept = state.Kept
	if not kept then return end
	local health = EnemyWorld:get(body.Entity, Components.CurrentHealth) or 0
	local taken = kept - health
	if taken <= 0 then
		state.Kept = health
		return
	end
	EnemiesService.Heal(body.Entity, taken)
	for number, slab in state.Slabs do
		if not slab.IsUp then continue end
		slab.Health -= taken
		if slab.Health <= 0 then loseSlab(body, giant, number, true) end
		break
	end
end

local function raiseSlab(body: Types.TBody, giant: Types.TGiant, number: number)
	local state: TState = giant.State
	state.Slabs[number] = { Health = shareOf(body, Tune.SLAB_HEALTH), IsUp = true }
	if state.Kept then return end
	state.Kept = EnemyWorld:get(body.Entity, Components.CurrentHealth)
	-- One burst while they are up may never be his end: it is given back the next frame.
	if not EnemyWorld:get(body.Entity, Components.HealthStop) then
		EnemyWorld:set(body.Entity, Components.HealthStop, 1)
	end
end

-- ============================== Broken off ==============================

-- Off whatever `hand` is doing: its marks taken back, its Cage opened, its wake gone.
local function stopHand(body: Types.TBody, giant: Types.TGiant, hand: THand)
	local state: TState = giant.State
	hand.Turn += 1
	takeFingers(hand)
	hand.CageMark = nil
	for index = #state.Marks, 1, -1 do
		local mark = state.Marks[index]
		if mark.By ~= BODY and bit32.band(mark.By, hand.Side) ~= 0 then dropMark(giant, mark, true) end
	end
	for index = #state.Wakes, 1, -1 do
		if state.Wakes[index].Hand == hand then table.remove(state.Wakes, index) end
	end
	if hand.Clip == "Rip" or hand.Clip == "RipHold" or hand.Clip == "RipDrop" then
		loseSlabs(body, giant)
		state.DropsUntil = 0
	end
	local light = state.Light
	if light and light.Hand == hand then
		state.Light = nil
		wasLaid(giant, light.Laid)
		if light.Prism then core.TakePart(light.Prism) end
	end
end

-- Whoever the Lock's ring reaches.
local function ringed(giant: Types.TGiant): { [any]: boolean }
	local out = {}
	for _, watched in giant.Watch.List do
		local _, far = Watch.Round(giant.Root, watched.Feet)
		if far <= LOCK.Reach and Watch.IsLevel(giant.Root, watched.Feet) then out[watched.Entity] = true end
	end

	return out
end

local function endLock(giant: Types.TGiant)
	local state: TState = giant.State
	if not state.Lock then return end
	state.Lock = nil
	giant.Lines += 1
end

local function mend(body: Types.TBody, giant: Types.TGiant, hand: THand, now: number, share: number)
	clip(body, hand, "HandMend", hand.At, hand.Yaw)
	hand.BrokenAt = nil
	hand.Turn += 1
	freeAt(hand, now + HAND.MendLength)
	later(body, hand, now + HAND.MendWhole, function()
		standHand(body, giant, hand, share)
	end)
	later(body, hand, now + HAND.MendLength, function()
		goHome(body, giant, hand, false)
	end)
end

-- ============================== The Hunt ==============================

local function hunt(body: Types.TBody, giant: Types.TGiant, now: number, hand: THand, whom: TWatched)
	local state: TState = giant.State
	local degrees = Watch.Round(hand.Root, whom.Feet)
	-- One still under the floor goes on from where it is.
	local isUnder = hand.IsUnder
	hand.IsUnder = false
	if not isUnder then clip(body, hand, "HuntIn", hand.Root, degrees) end
	freeAt(hand, math.huge)
	local start = onFloor(hand.Root + wayOf(degrees) * (if isUnder then 0 else HUNT.Ahead))
	local startAt = now + if isUnder then HUNT.Late.Under else HUNT.InLength
	local wake: TWake = { Whom = whom, Hand = hand, At = start, StartAt = startAt, Goal = nil, Till = 0 }
	table.insert(state.Wakes, wake)
	later(body, hand, startAt, function()
		clip(body, hand, "Wake", wake.At, degrees)
	end)
end

local function giveUp(body: Types.TBody, giant: Types.TGiant, hand: THand, now: number)
	goHome(body, giant, hand, true)
	freeAt(hand, now + 0.5)
end

-- On platforms what comes through the floor or lands on it leaves a hole, and his lava wells up in it.
local function wellUp(body: Types.TBody, giant: Types.TGiant, mark: TMark, most: number)
	local state: TState = giant.State
	if not Escape.IsOn() or state.Light then return end
	local whose = if state.IsCore then "Core" else "Shattered"
	local wide = math.min(Tune.HOLE[whose], most)
	-- Not where it could lie in the way out of another that is still to land.
	for _, other in state.Marks do
		local reach = if other.Kind == "Ring" then math.huge else reachOf(other)
		if flat(other.At - mark.At) < reach + wide + Tune.HOLE_CLEAR then return end
	end
	Lava.Lie(tools, body, giant.Lava, mark.At, nil, wide, Tune.HOLE_LASTS[whose])
end

-- How many of the others his lava comes up under, beside a blow at one.
local function besides(giant: Types.TGiant): number
	return Tune.GEYSERS[if giant.State.IsCore then "Core" else "Shattered"][Pick.Squad(giant)]
end

-- His lava comes up under `many` of them as a fist does under one, whoever has gone longest without a mark first.
local function geysers(
	body: Types.TBody,
	giant: Types.TGiant,
	now: number,
	seconds: number,
	many: number,
	share: number?
)
	if many == 0 or not Escape.IsOn() then return end
	local state: TState = giant.State
	local list = table.clone(giant.Watch.List)
	table.sort(list, function(a, b)
		return a.LaidAt < b.LaidAt
	end)
	for _, watched in list do
		if many == 0 then return end
		local isAtThem = false
		for _, mark in state.Marks do
			isAtThem = isAtThem or mark.Whom[watched.Entity] == true
		end
		if isAtThem then continue end
		local ahead = Watch.Ahead(tools, watched, now, seconds)
		local size = Tune.GEYSER_RADIUS
		for _, aside in Geysers.Places do
			local at = ahead + aside
			if
				not isOpen(giant, at, size, seconds - Geysers.SPARES, false)
				or not fits(giant, at, size, seconds, 0, watched, now)
			then
				continue
			end
			many -= 1
			tools.FireMove(body, EBossMoves.GiantWell, 0, giant.Root, at, seconds, size)
			local mark = circleAt(at, size, now, seconds, LAVA, watched)
			lay(body, giant, now, mark, nil, { Share = share, Shared = graceful(state) })
			break
		end
	end
end

-- He never leaves them with nothing to get out of for long (BOILS_AFTER).
local function boil(body: Types.TBody, giant: Types.TGiant, now: number)
	local state: TState = giant.State
	if #state.Marks > 0 or state.Lock or state.Pull or state.Light then
		state.MarkedAt = now
		return
	end
	if now < state.MarkedAt + Tune.BOILS_AFTER then return end
	state.MarkedAt = now
	local many = Tune.BOILS[Pick.Squad(giant)]
	geysers(body, giant, now, Geysers.WARNS, many, Blows.ShareOf(body) * Geysers.LESS)
end

-- Both his hands are down: he falls onto the lava, his core bare. One hand of his is back while it is, the other as he gets it covered.
local function fall(body: Types.TBody, giant: Types.TGiant, now: number)
	local state: TState = giant.State
	local lock = state.Lock
	if lock and lock.Gap then wasLaid(giant, ringed(giant)) end
	endLock(giant)
	state.Pull = nil
	dropMarks(giant)
	table.clear(state.Wakes)
	loseSlabs(body, giant)
	core.BreakOff(body, giant)
	core.SetPhase(body, GiantCore.Phase.Open)
	core.Play(body, giant, if state.IsCore then "CoreBare" else "Bare")
	state.BodyUntil = now + BARE.Length
	giant.Moves = 0
	local first = state.Hands[LEFT]
	if (state.Hands[RIGHT].BrokenAt or 0) < (first.BrokenAt or 0) then first = state.Hands[RIGHT] end
	tools.Schedule(body, now + Tune.MENDS_FIRST, function()
		mend(body, giant, first, now + Tune.MENDS_FIRST, 1)
	end)
	tools.Schedule(body, now + BARE.Open, function()
		core.Bare(body, giant, now + BARE.Open, BARE.Shut - BARE.Open)
	end)
	tools.Schedule(body, now + BARE.Shut, function()
		for _, hand in state.Hands do
			if hand.BrokenAt then mend(body, giant, hand, now + BARE.Shut, 1) end
		end
	end)
	tools.Schedule(body, now + BARE.Length, function()
		core.SetPhase(body, GiantCore.Phase.Up)
	end)
end

local function breakHand(body: Types.TBody, giant: Types.TGiant, hand: THand, now: number)
	local state: TState = giant.State
	if hand.BrokenAt then return end
	stopHand(body, giant, hand)
	hand.Entity = nil
	hand.BrokenAt = now
	freeAt(hand, math.huge)
	-- (Where it is held up, over him or out at his side, no floor is near enough to be found.)
	local lies = onFloor(vector.create(hand.At.x, giant.Root.y, hand.At.z))
	clip(body, hand, "HandBreak", lies, hand.Yaw)
	hand.At = lies
	local other = state.Hands[3 - hand.Side]
	if other.BrokenAt then
		fall(body, giant, now)
		return
	end
	if now >= state.BodyUntil and not state.Lock then
		core.Play(body, giant, if hand.Side == LEFT then "HurtL" else "HurtR")
	end
end

local function fist(body: Types.TBody, giant: Types.TGiant, now: number, wake: TWake, size: number, isQuick: boolean)
	local hand = wake.Hand
	local name = if size == HUNT.SmallRadius then "SmallFist" else "HuntFist"
	clip(body, hand, name, wake.At, hand.Yaw)
	standAt(hand, wake.At, hand.Yaw)
	local gone = if isQuick then HUNT.Gone - (HUNT.Late.CutTo - HUNT.Late.CutAt) else HUNT.Gone
	freeAt(hand, now + gone)
	local mark = circleAt(wake.At, size, now, HUNT.Fist, hand.Side, wake.Whom)
	lay(body, giant, now, mark, hand, { Shared = graceful(giant.State) }, function()
		wellUp(body, giant, mark, size)
	end)
	geysers(body, giant, now, HUNT.Fist, besides(giant))
	if not isQuick then
		later(body, hand, now + gone, function()
			goHome(body, giant, hand, true)
		end)
		return
	end
	later(body, hand, now + HUNT.Late.CutAt, function()
		clip(body, hand, name, hand.Root, hand.Yaw, HUNT.Late.CutTo)
	end)
	later(body, hand, now + gone, function()
		hand.IsUnder = true
	end)
	later(body, hand, now + gone + Tune.UNDER_WAITS, function()
		if not hand.IsUnder then return end
		goHome(body, giant, hand, true)
		freeAt(hand, now + gone + Tune.UNDER_WAITS + 0.5)
	end)
end

local function nearestTo(giant: Types.TGiant, at: vector): TWatched?
	local best: TWatched? = nil
	local nearest = math.huge
	for _, watched in giant.Watch.List do
		local far = flat(watched.Feet - at)
		if far < nearest then
			best, nearest = watched, far
		end
	end

	return best
end

local function isFistFair(giant: Types.TGiant, wake: TWake, size: number, now: number): boolean
	return isOpen(giant, wake.At, size, HUNT.Fist, true)
		and fits(giant, wake.At, size, HUNT.Fist, wake.Hand.Side, wake.Whom, now)
end

local function stepWakes(body: Types.TBody, giant: Types.TGiant, now: number, dt: number)
	local state: TState = giant.State
	local isIslands = state.IsCore and since(state, now) >= Tune.ISLANDS_FROM
	local size = if isIslands then HUNT.SmallRadius else HUNT.Radius
	local pace = if isIslands then HUNT.Late else HUNT
	for index = #state.Wakes, 1, -1 do
		local wake = state.Wakes[index]
		if now < wake.StartAt then continue end
		if giant.Watch.By[wake.Whom.Entity] ~= wake.Whom then
			-- Whom it was after has fallen or left.
			local next = nearestTo(giant, wake.At)
			if not next then
				table.remove(state.Wakes, index)
				giveUp(body, giant, wake.Hand, now)
				continue
			end
			wake.Whom = next
		end
		local ran = now - wake.StartAt
		local to = wake.Goal or wake.Whom.Feet
		local offset = (to - wake.At) * FLAT
		local far = vector.magnitude(offset)
		if not wake.Goal and (ran > pace.Most or ran > pace.Least and far < 3) then
			-- Still running: it surges to where they will be as the fist comes up.
			local over = HUNT.Fist + math.min(HUNT.SurgeMost, far / HUNT.Surge)
			wake.Goal = Watch.Ahead(tools, wake.Whom, now, over)
			wake.Till = now + HUNT.SurgeMost
			continue
		end
		local speed = if wake.Goal then HUNT.Surge else pace.Slow
		if far > 0.01 then
			wake.At = onFloor(wake.At + offset / far * math.min(far, speed * dt))
			wake.Hand.Yaw = math.deg(math.atan2(offset.x, offset.z))
		end
		standAt(wake.Hand, wake.At, wake.Hand.Yaw)
		if not wake.Goal or far >= 2 and now < wake.Till then continue end
		local isAt = not (isIslands and Posts.IsNear(wake.At, Tune.POST))
		local isBig = isAt and isFistFair(giant, wake, size, now)
		-- On a platform too small for the big one.
		local isSmaller = isAt and not isBig and Escape.IsOn() and isFistFair(giant, wake, HUNT.SmallRadius, now)
		if isBig or isSmaller then
			table.remove(state.Wakes, index)
			local isQuick = isIslands or Escape.IsOn() and Pick.Squad(giant) >= Tune.QUICK_FROM
			fist(body, giant, now, wake, if isBig then size else HUNT.SmallRadius, isQuick)
			continue
		end
		-- No room there: it runs on beside them until there is, and gives them up in the end.
		wake.Goal = Watch.Ahead(tools, wake.Whom, now, HUNT.Fist)
		if now < wake.Till + HUNT.RunsOn then continue end
		table.remove(state.Wakes, index)
		giveUp(body, giant, wake.Hand, now)
	end
end

-- ============================== The Clap ==============================

local function clapBox(at: vector, degrees: number, now: number, seconds: number, whom: TWatched): TMark
	return {
		Kind = "Box",
		At = at,
		Size = CLAP.Long / 2,
		Wide = CLAP.Wide / 2,
		Yaw = degrees,
		ShownAt = now,
		LandsAt = now + seconds,
		By = LEFT + RIGHT,
		Whom = { [whom.Entity] = true },
	}
end

-- Between his palms `at` a place, each this far from its middle along the box.
local function palmAt(hand: THand, at: vector, degrees: number, apart: number): vector
	return at + wayOf(degrees) * (if hand.Side == LEFT then apart else -apart)
end

local function standPalms(state: TState, at: vector, degrees: number, apart: number)
	for _, hand in state.Hands do
		standAt(hand, palmAt(hand, at, degrees, apart), degrees - 90)
	end
end

local function clap(body: Types.TBody, giant: Types.TGiant, now: number, whom: TWatched)
	local state: TState = giant.State
	local first = state.Hands[LEFT]
	local at = Watch.Ahead(tools, whom, now, CLAP.Meet1)
	local degrees = Watch.Round(giant.Root, at)
	for _, hand in state.Hands do
		local goes = if hand.IsUnder then 0 else GOES_UNDER.Clap
		clip(body, hand, "Clap", at, degrees)
		freeAt(hand, now + CLAP.Meet2 + CLAP.Stays + 0.8)
		standUnder(body, hand, now, goes, palmAt(hand, at, degrees + 90, CLAP.Long / 2), degrees)
	end
	local shared = graceful(state)
	lay(body, giant, now, clapBox(at, degrees + 90, now, CLAP.Meet1, whom), first, { Shared = shared }, function()
		standPalms(state, at, degrees + 90, 3)
	end)
	later(body, first, now + CLAP.Show2, function()
		local shownAt = now + CLAP.Show2
		local seconds = CLAP.Meet2 - CLAP.Show2
		local target = if giant.Watch.By[whom.Entity] == whom then whom else nearestTo(giant, at)
		local second = if target then Watch.Ahead(tools, target, shownAt, seconds) else at
		local size = CLAP.Wide / 2
		if
			not target
			or not isOpen(giant, second, size, seconds, true, clapBox(second, degrees + 180, shownAt, seconds, target))
			or not fits(giant, second, 11, seconds, LEFT + RIGHT, target, shownAt)
		then
			-- No room for the second: the palms let go after the first.
			for _, hand in state.Hands do
				local mine = hand
				later(body, mine, now + CLAP.Meet1 + CLAP.Stays, function()
					goHome(body, giant, mine, true)
				end)
				freeAt(mine, now + CLAP.Meet1 + CLAP.Stays + 0.8)
			end
			return
		end
		for _, hand in state.Hands do
			local seconds2 = CLAP.There - CLAP.Show2
			tools.FireMove(body, EBossMoves.HandCarry, hand.Side, at, second, math.rad(degrees + 90), seconds2)
			hand.Root, hand.Yaw = second, degrees + 90
		end
		standPalms(state, second, degrees + 180, CLAP.Long / 2)
		local box = clapBox(second, degrees + 180, shownAt, seconds, target)
		lay(body, giant, shownAt, box, first, { Shared = shared }, function()
			standPalms(state, second, degrees + 180, 3)
		end)
		for _, hand in state.Hands do
			local mine = hand
			later(body, mine, now + CLAP.Gone, function()
				goHome(body, giant, mine, true)
			end)
		end
	end)
end

-- ============================== The Cage ==============================

local function openCage(body: Types.TBody, giant: Types.TGiant, hand: THand, now: number)
	local state: TState = giant.State
	stopHand(body, giant, hand)
	clip(body, hand, "CageBreak", hand.Root, hand.Yaw)
	freeAt(hand, now + CAGE.BreakLength)
	state.NextAt = math.max(state.NextAt, now + restOf(giant, state))
	later(body, hand, now + CAGE.BreakLength, function()
		goHome(body, giant, hand, true)
	end)
	hurtOwn(hand, Tune.FINGER_COSTS)
end

-- The way a Cage round `at` opens: outward, or on platforms the nearest to it with floor to come out on.
local function cageWay(giant: Types.TGiant, at: vector): number
	local outward = Watch.Round(giant.Root, at)
	if not Escape.IsOn() then return outward end
	for _, turn in Tune.CAGE_WAYS do
		local way = wayOf(outward + turn)
		for _, past in Tune.CAGE_PAST do
			if Escape.IsDry(at + way * (CAGE.Radius + past), CAGE.Shut + Tune.DRY_AFTER) then return outward + turn end
		end
	end

	return outward
end

local function cage(body: Types.TBody, giant: Types.TGiant, now: number, hand: THand, whom: TWatched)
	local at = Watch.Ahead(tools, whom, now, 0.5)
	local side = if hand.Side == LEFT then 1 else -1
	-- Its open side away from him: the way out is never his pool.
	local degrees = Watch.Off(cageWay(giant, at) - side * CAGE.Open, 0)
	local goes = if hand.IsUnder then 0 else GOES_UNDER.Cage
	clip(body, hand, "Cage", at, degrees)
	standUnder(body, hand, now, goes, at, degrees)
	freeAt(hand, now + CAGE.Gone)
	local mark = circleAt(at, CAGE.Radius, now, CAGE.Shut, hand.Side, whom)
	hand.CageMark = mark
	lay(body, giant, now, mark, hand, { Shared = graceful(giant.State) }, function()
		hand.CageMark = nil
		takeFingers(hand)
	end)
	later(body, hand, now + CAGE.Through, function()
		local health = shareOf(body, Tune.FINGER_HEALTH)
		for _, finger in CAGE.Fingers do
			local spot = onFloor(at + wayOf(degrees + side * finger.Turn) * finger.Out)
			local entity = core.StandPart(body, EEnemiesIds.GiantFinger, spot, health)
			if entity then hand.Fingers[entity] = Wall.Stand(spot, Tune.FINGER_WIDE, Tune.FINGER_TALL, true) end
		end
	end)
	later(body, hand, now + CAGE.Gone, function()
		goHome(body, giant, hand, true)
	end)
end

-- ============================== The torn floor ==============================

local function isUnderPlatform(giant: Types.TGiant, at: vector): boolean
	for _, cell in Escape.Cells(giant, TimeCore.EnemyClock) do
		if flat(cell.At - at) < Tune.STRIP_CLEAR then return true end
	end

	return false
end

-- The strip nearest to `at` that may be torn now, by its number: they lie out by the map's edges, seldom under anybody. nil with none.
local function tearFor(giant: Types.TGiant, at: vector): number?
	local mapName = arenaMap.Placed()
	if not mapName or not field then return nil end
	local best, nearest = nil, math.huge
	for number, tear in DeepCore.Tears(mapName) do
		local middle = vector.create(tear.At.X, tear.At.Y, tear.At.Z)
		local far = flat(middle - at)
		if far >= nearest then continue end
		if Escape.IsOn() then
			-- Out of the floor under his lava: what is torn is no way of anybody's.
			if isUnderPlatform(giant, middle) then continue end
		elseif not isOpen(giant, middle, tear.Wide, RIP.In, false) then
			continue
		end
		best, nearest = number, far
	end

	return best
end

-- Whoever has gone longest without a mark and has none now.
local function longestFree(giant: Types.TGiant): TWatched?
	local state: TState = giant.State
	local best: TWatched? = nil
	for _, watched in giant.Watch.List do
		local isBusy = false
		if #giant.Watch.List > 1 then
			for _, mark in state.Marks do
				isBusy = isBusy or mark.Whom[watched.Entity] == true
			end
			for _, wake in state.Wakes do
				isBusy = isBusy or wake.Whom == watched
			end
		end
		if not isBusy and (not best or watched.LaidAt < best.LaidAt) then best = watched end
	end

	return best
end

local function standSlab(body: Types.TBody, giant: Types.TGiant, at: vector, now: number)
	local state: TState = giant.State
	local entity = core.StandPart(body, EEnemiesIds.GiantSlab, at, shareOf(body, Tune.SLAB_HEALTH) * 4)
	if not entity then return end
	table.insert(state.Standing, {
		Entity = entity,
		At = at,
		Wall = Wall.Stand(at, SLAB.Radius, SLAB.Height),
		Until = now + SLAB.Seconds,
	})
end

-- Where a slab at `whom` comes down, and whether that is lava already; nil with no room for it at all. `isBusy`: they have a blow of his
-- coming, as everybody has, and it only falls in the lava by them.
local function slabSpot(giant: Types.TGiant, whom: TWatched, now: number, isBusy: boolean): (vector?, boolean)
	local at = Watch.Ahead(tools, whom, now, RIP.Lead)
	local function isGood(spot: vector): boolean
		return isOpen(giant, spot, RIP.Radius, RIP.Lead, false)
			and fits(giant, spot, RIP.Radius, RIP.Lead, 0, whom, now)
	end
	if not isBusy and isGood(at) then return at, false end
	if not Escape.IsOn() then return nil, false end
	local aside: { number } = if isBusy then {} else Tune.SLAB_ASIDE :: any
	for _, away in aside do
		for turn = 0, 315, 45 do
			local spot = at + wayOf(turn) * away
			if isGood(spot) then return spot, false end
		end
	end
	for _, away in Tune.SLAB_LAVA do
		for turn = 0, 315, 45 do
			local spot = at + wayOf(turn) * away
			local _, out = Watch.Round(giant.Root, spot)
			if out < GiantCore.POOL_RADIUS + RIP.Radius or Escape.IsDry(spot, 0.01) then continue end
			local isFair = Escape.IsFair(giant, now, function(point)
				return flat(point - spot) < RIP.Radius
			end, RIP.Lead)
			if isFair and fits(giant, spot, RIP.Radius, RIP.Lead, 0, whom, now) then return spot, true end
		end
	end

	return nil, false
end

local function dropSlab(body: Types.TBody, giant: Types.TGiant, hand: THand, number: number, now: number)
	local state: TState = giant.State
	local slab = state.Slabs[number]
	if not slab or not slab.IsUp then return end
	local free = longestFree(giant)
	local whom = free
	if not whom and Escape.IsOn() then
		for _, watched in giant.Watch.List do
			if not whom or watched.LaidAt < whom.LaidAt then whom = watched end
		end
	end
	local at, isInLava = nil :: vector?, false
	if whom then
		at, isInLava = slabSpot(giant, whom, now, free == nil)
	end
	if not whom or not at then
		-- No room for it: it comes apart over him.
		loseSlab(body, giant, number, true)
		return
	end
	local spot = at :: vector
	-- Once for all that leave him together.
	if hand.Clip ~= "RipDrop" or hand.ClipAt < TimeCore.EnemyClock then
		clip(body, hand, "RipDrop", giant.Root, giant.Facing)
		later(body, hand, now + RIP.Flings, function()
			standOut(giant, hand, RIP.Flung)
		end)
		later(body, hand, now + RIP.Holds, function()
			-- (Gone home already after the last one.)
			if hand.Clip == "RipDrop" then standOut(giant, hand, RIP.Held) end
		end)
	end
	-- (On a platform it would close the way over it.)
	local stands = state.IsCore and since(state, now) >= Tune.SLABS_STAND_FROM and not Escape.IsOn()
	local told = number + if stands then GiantCore.SLAB_STANDS else 0
	tools.FireMove(body, EBossMoves.GiantThrow, told, giant.Root, spot, RIP.Lead, RIP.Radius)
	-- It has left him, and takes nothing more for him.
	loseSlab(body, giant, number, false)
	local mark = circleAt(spot, RIP.Radius, now, RIP.Lead, hand.Side, free)
	lay(body, giant, now, mark, hand, { Share = RIP.Share }, function()
		if stands then standSlab(body, giant, spot, now + RIP.Lead) end
		if not isInLava then wellUp(body, giant, mark, RIP.Radius) end
	end)
	geysers(body, giant, now, RIP.Lead, besides(giant))
end

-- Strip `number`, wherever it lies: its slabs are what is thrown at anybody.
local function rip(body: Types.TBody, giant: Types.TGiant, now: number, hand: THand, number: number)
	local state: TState = giant.State
	local lent, mapName = field, arenaMap.Placed()
	if not lent or not mapName then return end
	local tear = DeepCore.Tears(mapName)[number]
	local middle = vector.create(tear.At.X, tear.At.Y, tear.At.Z)
	local degrees = math.deg(tear.Yaw)
	local many = if Pick.Squad(giant) > 2 or Escape.IsOn() then 4 else 3
	-- It flies there and home again no faster than RIP.Speed: the clip begins once what is left of the way fits before its claws land.
	local starts = now + math.max(flat(middle - hand.At) / RIP.Speed - RIP.Flies, 0)
	local home = starts + RIP.Length + math.max(flat(middle - giant.Root) / RIP.Speed, RIP.Least)
	local once = if Escape.IsOn() then Tune.SLABS_ONCE[Pick.Squad(giant)] else 1
	local last = home + RIP.Lead + (math.ceil(many / once) - 1) * RIP.Every
	tools.FireMove(body, EBossMoves.SlabsOver, many, giant.Root, giant.Root, 0)
	clip(body, hand, "Rip", middle, degrees, now - starts)
	state.RipAt = now
		+ if Escape.IsOn()
			then Tune.PLATFORM_RIP_EVERY[if state.IsCore then "Core" else "Shattered"]
			else Tune.RIP_EVERY
	freeAt(hand, last + RIP.Out)
	state.DropsUntil = last
	table.clear(state.Slabs)
	later(body, hand, starts, function()
		standAt(hand, middle, degrees)
		-- With the lava over it already nothing is torn under anybody.
		if Escape.IsOn() or not lent.Tear(number, RIP.In) then return end
		lay(body, giant, starts, {
			Kind = "Box",
			At = middle,
			Size = tear.Long,
			Wide = tear.Wide,
			Yaw = degrees,
			ShownAt = starts,
			LandsAt = starts + RIP.In,
			By = hand.Side,
			Whom = {},
		}, hand, { Shared = graceful(state) })
	end)
	for index = 1, many do
		later(body, hand, starts + RIP.Slabs[index], function()
			raiseSlab(body, giant, index)
		end)
		local leaves = home + (index - 1) // once * RIP.Every
		later(body, hand, leaves, function()
			dropSlab(body, giant, hand, index, leaves)
		end)
	end
	later(body, hand, starts + RIP.Length, function()
		clip(body, hand, "RipHold", giant.Root, giant.Facing)
		standOut(giant, hand, RIP.Held)
	end)
	later(body, hand, last + RIP.Out, function()
		loseSlabs(body, giant)
		goHome(body, giant, hand, false)
	end)
end

-- ============================== The pulls ==============================

local reusableCrowd: { any } = {}

local function collectCrowd(entity: any)
	reusableCrowd[#reusableCrowd + 1] = entity
end

local function crowdWithin(root: vector, reach: number): { any }
	table.clear(reusableCrowd)
	EnemiesSpatialHash:QueryRadiusAsPoints(root.x, root.z, reach, collectCrowd)
	local list = {}
	for _, entity in reusableCrowd do
		local data = EnemyWorld:get(entity, Components.Data)
		if not data or data.IsBoss or data.IsProp or data.IsFixed or data.Treasure then continue end
		if EnemyWorld:has(entity, Tags.Scenery) or EnemyWorld:has(entity, Tags.Submerged) then continue end
		table.insert(list, entity)
	end

	return list
end

local function pull(body: Types.TBody, giant: Types.TGiant, now: number, seconds: number, speed: number, reach: number)
	local state: TState = giant.State
	state.Pull = { From = now, Till = now + seconds, Speed = speed, Reach = reach }
	tools.FireMove(body, EBossMoves.PullIn, reach, giant.Root, giant.Root, seconds, speed)
end

local one: { any } = {}

local function stepPull(giant: Types.TGiant, now: number, dt: number)
	local state: TState = giant.State
	local going = state.Pull
	if not going then return end
	if now >= going.Till then
		state.Pull = nil
		return
	end
	for _, entity in crowdWithin(giant.Root, going.Reach) do
		local at = EnemyWorld:get(entity, Components.Position)
		if not at then continue end
		local offset = (giant.Root - at) * FLAT
		local left = vector.magnitude(offset) - PULL.Nearest
		if left <= 0 then continue end
		one[1] = entity
		EnemyMovementService.Push(one, Vector3.new(offset.x, 0, offset.z), math.min(going.Speed * dt, left))
	end
	table.clear(one)
end

-- Seconds flood `level` is told before it is under: the map's own (the first takes its far corners), or DeepCore.FLOOD_WARNING.
local function floodWarning(level: number): number
	local mapName = arenaMap.Placed()
	local raw = if mapName then DeepCore.Raw(mapName, math.huge) :: any else nil
	local own = if raw then raw.FloodWarn else nil
	return if own then own[level] or DeepCore.FLOOD_WARNING else DeepCore.FLOOD_WARNING
end

-- Whether the flood's next level is told before `seconds` from now: the floor counted on as a way out may be what it takes.
local function isFloodTold(state: TState, now: number, seconds: number): boolean
	local next = state.Level + 1
	if not state.IsCore or next > DeepCore.FLOODS + 1 then return false end
	return since(state, now) + seconds >= next * GiantCore.Core.FloodEvery - floodWarning(next)
end

-- How hard a Collapse may pull so that everybody still gets clear of it; nil when none of his pulls leaves them that.
local function pullFor(giant: Types.TGiant, now: number): number?
	if not Escape.IsOn() then return COLLAPSE.Speed end
	if isFloodTold(giant.State, now, COLLAPSE.Length) then return nil end
	for _, speed in Tune.PULLS do
		local going = { From = COLLAPSE.PullFrom, Till = COLLAPSE.PullTo, Speed = speed }
		if Escape.IsOutPulled(giant, now, COLLAPSE.Radius, COLLAPSE.Slam, going) then return speed end
	end

	return nil
end

-- Nothing of the floor begins to go while he pulls.
local function holdFloor(seconds: number)
	local lent = field
	if lent and lent.Hold then lent.Hold(seconds) end
end

-- Both hands go out to his sides as he opens and come in with the blow, those that hang beside him then: one broken, or at something of its own, is left where it is.
local function holdOut(body: Types.TBody, giant: Types.TGiant, now: number)
	local state: TState = giant.State
	for _, out in COLLAPSE.Out do
		tools.Schedule(body, now + out.At, function()
			for _, hand in state.Hands do
				if hand.IsHome then standOut(giant, hand, out.Spot) end
			end
		end)
	end
	tools.Schedule(body, now + COLLAPSE.Home, function()
		for _, hand in state.Hands do
			if hand.IsHome then standAt(hand, homeOf(giant, hand), giant.Facing) end
		end
	end)
end

local function collapse(body: Types.TBody, giant: Types.TGiant, now: number)
	local state: TState = giant.State
	local speed = pullFor(giant, now)
	if not speed then
		state.CollapseAt = now + Tune.PUT_OFF
		return
	end
	holdFloor(COLLAPSE.Length)
	core.Play(body, giant, if state.IsCore then "CoreCollapse" else "Collapse")
	Pick.Done(giant, "Collapse")
	state.BodyUntil = now + COLLAPSE.Length
	holdOut(body, giant, now)
	local isIslands = state.IsCore and since(state, now) >= Tune.ISLANDS_FROM
	state.CollapseAt = now
		+ if Escape.IsOn() then Tune.PLATFORM_COLLAPSE elseif isIslands then Tune.LATE_COLLAPSE else Tune.COLLAPSE_EVERY
	local whom = {}
	for _, watched in giant.Watch.List do
		local _, out = Watch.Round(giant.Root, watched.Feet)
		if out < PULL.Reach then whom[watched.Entity] = true end
	end
	local mark = circleAt(giant.Root, COLLAPSE.Radius, now, COLLAPSE.Slam, BODY, nil)
	mark.Kind, mark.Whom = "Ring", whom
	lay(body, giant, now, mark, nil, { Shared = graceful(state) }, function()
		-- What he pulled in is broken by his own ring.
		local broken = crowdWithin(giant.Root, COLLAPSE.Breaks)
		if #broken > 0 then EnemiesService.KillMultiple(nil, broken, 1e6) end
	end)
	tools.Schedule(body, now + COLLAPSE.PullFrom, function()
		pull(body, giant, now + COLLAPSE.PullFrom, COLLAPSE.PullTo - COLLAPSE.PullFrom, speed, PULL.Reach)
	end)
end

-- ============================== The Lock ==============================

-- Where the two ways out of a Lock's ring go, in degrees, and how hard he pulls meanwhile (`speed`, or on platforms the hardest that
-- leaves everybody a way to one): any on the map's own floor. With none for them all, whichever leaves the worst off the most.
local function gapFor(giant: Types.TGiant, now: number, speed: number?): (number, number)
	local chance = math.random() * 360 - 180
	if not Escape.IsOn() then return chance, speed or LOCK.Speed end
	local lands = LOCK.Slam - LOCK.Show
	local best, bestSpare, bestSpeed = chance, -math.huge, Tune.LOCK_PULLS[#Tune.LOCK_PULLS]
	local pullsAt: { number } = if speed then { speed } else Tune.LOCK_PULLS
	for _, pulls in pullsAt do
		local spares: { { number } } = Escape.Gaps(giant, now, LOCK.Gap, function()
			return lands
		end, { From = 0, Till = LOCK.PullTo - LOCK.Show, Speed = pulls }) or {}
		for step = 0, 180 - Tune.GAP_STEP, Tune.GAP_STEP do
			local gap = chance + step
			local least = math.huge
			for _, spare in spares do
				least = math.min(least, math.max(spare[Escape.TurnOf(gap)], spare[Escape.TurnOf(gap + 180)]))
			end
			-- The first with enough is any of them: `chance` is.
			if least >= Tune.LOCK_SPARE then return Watch.Off(gap, 0), pulls end
			if least > bestSpare then
				best, bestSpare, bestSpeed = gap, least, pulls
			end
		end
	end

	return Watch.Off(best, 0), bestSpeed
end

function Shattered.Answer(body: Types.TBody, giant: Types.TGiant, now: number)
	local state: TState = giant.State
	if state.Lock then return end
	for _, hand in state.Hands do
		stopHand(body, giant, hand)
	end
	dropMarks(giant)
	table.clear(state.Wakes)
	loseSlabs(body, giant)
	Lava.CoolAll(tools, body, giant.Lava)
	core.BreakOff(body, giant)
	local kept: { [number]: number } = {}
	for _, hand in state.Hands do
		local entity = hand.Entity
		local isUp = entity ~= nil and EnemyWorld:contains(entity)
		local health: number = if isUp then EnemyWorld:get(entity, Components.CurrentHealth) or 0 else 0
		kept[hand.Side] = if isUp then health / hand.Health else HAND.MendsTo
		clip(body, hand, "LockHands", giant.Root, giant.Facing)
		freeAt(hand, math.huge)
		hand.At = giant.Root + wayOf(giant.Facing + if hand.Side == LEFT then 90 else -90) * 9 + vector.create(0, 12, 0)
		if isUp then
			standAt(hand, hand.At, giant.Facing)
		else
			standHand(body, giant, hand, 1)
		end
		local locked = shareOf(body, Tune.LOCK_HEALTH)
		if hand.Entity then core.SetPartHealth(hand.Entity, locked) end
		setHandState(hand)
	end
	state.Lock = { StartedAt = now, Slams = now + LOCK.Slam, Gap = nil, Kept = kept, Stuck = {} }
	holdFloor(LOCK.Length)
	local _, lockPull = gapFor(giant, now)
	state.BodyUntil = now + LOCK.Length
	state.NextAt = now + LOCK.Length
	core.Play(body, giant, "Lock")
	core.SetPhase(body, GiantCore.Phase.Drink)
	tools.Schedule(body, now + LOCK.Grip, function()
		pull(body, giant, now + LOCK.Grip, LOCK.PullTo - LOCK.Grip, lockPull, LOCK.Reach)
	end)
	tools.Schedule(body, now + LOCK.Show, function()
		local lock = state.Lock
		if not lock then return end
		local gap = gapFor(giant, now + LOCK.Show, lockPull)
		lock.Gap = gap
		local lands = LOCK.Slam - LOCK.Show
		lock.Stuck = Escape.Stuck(giant, now + LOCK.Show, function(at)
			local off = math.abs(Watch.Off(Watch.Round(giant.Root, at), gap))
			return off >= LOCK.Gap and off <= 180 - LOCK.Gap
		end, lands)
		tools.FireMove(body, EBossMoves.GapRing, LOCK.Gap, giant.Root, giant.Root, math.rad(gap), LOCK.Slam - LOCK.Show)
	end)
	tools.Schedule(body, now + LOCK.Slam, function()
		local lock = state.Lock
		if not lock then return end
		local gap = lock.Gap or 0
		local struck, laidAt = {}, {}
		for _, watched in giant.Watch.List do
			local degrees, out = Watch.Round(giant.Root, watched.Feet)
			if out > LOCK.Reach or not Watch.IsLevel(giant.Root, watched.Feet) then continue end
			laidAt[watched.Entity] = true
			local off = math.abs(Watch.Off(degrees, gap))
			if off < LOCK.Gap or off > 180 - LOCK.Gap or lock.Stuck[watched.Entity] then continue end
			struck[watched.Entity] = true
			strike(body, state, watched)
		end
		Watch.Lands(giant.Watch, now + LOCK.Slam, function(watched)
			return struck[watched.Entity] == true
		end, laidAt)
	end)
	-- Nobody broke them off: his hands go back as they were.
	tools.Schedule(body, now + LOCK.Length, function()
		local lock = state.Lock
		if not lock then return end
		endLock(giant)
		core.SetPhase(body, GiantCore.Phase.Up)
		for _, hand in state.Hands do
			if hand.BrokenAt then continue end
			if hand.Entity and EnemyWorld:contains(hand.Entity) then
				local share = lock.Kept[hand.Side] :: number
				core.SetPartHealth(hand.Entity, hand.Health * share)
				setHandState(hand)
			end
			goHome(body, giant, hand, false)
			freeAt(hand, now + LOCK.Length + 0.5)
		end
	end)
end

-- ============================== The Core's light ==============================

local function beamOf(light: TLight, now: number): number
	return light.First + light.Sense * GiantCore.CoreLightTurn(now - light.StartedAt, light.IsHalf)
end

type TLightPlace = { At: vector, First: number, Sense: number, IsHalf: boolean }

-- Whether everybody has an answer to the light from `at`, its first line along `first`, going round by `sense`.
local function isAnswered(giant: Types.TGiant, at: vector, first: number, sense: number, isHalf: boolean): boolean
	local near = if isHalf then Tune.RAY_HALF_NEAR else Tune.RAY_NEAR
	local sweep = if isHalf then RAY.Half else RAY.Sweep
	for _, watched in giant.Watch.List do
		local degrees, far = Watch.Round(at, watched.Feet)
		if far <= near or far >= RAY.Outer + Tune.RAY_PAST then continue end
		local ahead = (sense * (degrees - first)) % 360
		if ahead < sweep + Tune.RAY_LEAVES or ahead > 360 - Tune.RAY_LEAVES then return false end
	end

	return true
end

local function offLine(point: vector, from: vector, way: vector, length: number): number
	local offset = (point - from) * FLAT
	local along = math.clamp(vector.dot(offset, way), 0, length)
	return vector.magnitude(offset - way * along)
end

-- When the light from `at`, its first line along `first`, comes to `feet`, in seconds from its start; nil where it never does.
local function lightComes(giant: Types.TGiant, place: TLightPlace, feet: vector): number?
	local toPrism = (place.At - giant.Root) * FLAT
	local far = vector.magnitude(toPrism)
	local half = RAY.Width / 2
	if offLine(feet, giant.Root, toPrism / far, far) < half then return RAY.Fire end
	local degrees, out = Watch.Round(place.At, feet)
	if out > RAY.Outer or GiantCore.IsBehind(place.At, giant.Root, GiantCore.BODY_RADIUS, feet) then return nil end
	local sweep = if place.IsHalf then RAY.Half else RAY.Sweep
	local wide = math.deg(math.asin(math.min(half / math.max(out, half), 1)))
	local ahead = (place.Sense * (degrees - place.First)) % 360
	if ahead < wide or ahead > 360 - wide then return RAY.Fire end
	if ahead > sweep + wide then return nil end
	if Posts.IsBetween(place.At, feet) then return nil end
	return RAY.Fire + (RAY.Over - RAY.Fire) * math.max(ahead - wide, 0) / sweep
end

-- Whether a light begun now is out before the flood takes platforms, or tells of any: the way out of it is over those that stood as it
-- was told.
local function isBetweenFloods(state: TState, now: number): boolean
	local at = since(state, now)
	-- (The last one told is under this long into the fight.)
	if state.Level > 0 and at < state.Level * GiantCore.Core.FloodEvery then return false end
	return not isFloodTold(state, now, RAY.Over)
end

-- On platforms every place for his hand, each way round, whole and half: which of them leave a way out from every platform, for the set
-- of platforms they were asked for. One is asked a step (askLights), so they are known before he wants one.
type TAsked = { Place: TLightPlace, IsFair: boolean? }
local asked: { TAsked } = {}
local askedOf: any = nil
local askedWith = -1

local function askLights(giant: Types.TGiant, now: number)
	local lent = field
	local platforms = if lent and lent.Platforms then lent.Platforms() else nil
	if not platforms or #platforms == 0 then return end
	if platforms ~= askedOf or askedWith ~= Posts.Version then
		asked, askedOf, askedWith = {}, platforms, Posts.Version
		for _, at in RaySpots.Of(platforms, giant.Root) do
			for _, isHalf in { false, true } do
				for _, sense in { 1, -1 } do
					local first = Watch.Round(giant.Root, at)
					table.insert(asked, { Place = { At = at, First = first, Sense = sense, IsHalf = isHalf } })
				end
			end
		end
	end
	for _, light in asked do
		if light.IsFair ~= nil then continue end
		light.IsFair = Escape.IsOutrunByAll(giant, now, function(at)
			return lightComes(giant, light.Place, at)
		end, RAY.Shown)
		return
	end
end

-- On platforms: in the lava between them, where everybody can get out of its way or into some shade before it comes to them, wherever
-- they stand.
local function lightOnPlatforms(giant: Types.TGiant, theirs: number, now: number): TLightPlace?
	if not isBetweenFloods(giant.State, now) then return nil end
	local best: TLightPlace? = nil
	local least = math.huge
	for _, light in asked do
		if not light.IsFair then continue end
		local place = light.Place
		-- Not right on them, and the light comes to them: from beside. All the way round before half.
		local off = math.abs(math.abs(Watch.Off(place.First, theirs)) - 40) + math.random() * 20
		if place.IsHalf then
			off += 90
		end
		if off < least then
			best, least = place, off
		end
	end

	return best
end

-- Where his hand may stand with the prism now, nearest to where `whom` will be; nil with nowhere. On the islands: in the lava
-- between two of them, each with its post for shade.
local function lightPlace(giant: Types.TGiant, whom: TWatched, now: number): TLightPlace?
	local state: TState = giant.State
	local theirs = Watch.Round(giant.Root, Watch.Ahead(tools, whom, now, 2))
	if Escape.IsOn() then return lightOnPlatforms(giant, theirs, now) end
	local best: TLightPlace? = nil
	local nearest = math.huge
	local isIslands = since(state, now) >= Tune.ISLANDS_FROM
	local function look(degrees: number, sense: number, isHalf: boolean)
		local at = giant.Root + wayOf(degrees) * (if isIslands then RAY.IslandOut else RAY.Out)
		-- Not right on them, and the light comes to them: from beside.
		local off = math.abs(Watch.Off(degrees, theirs))
		local far = math.abs(off - 40) + math.random() * 20
		if far >= nearest then return end
		if isIslands then
			if field and field.DryFor(at.x, at.z, at.y) > 0 then return end
		elseif not isAnswered(giant, at, degrees, sense, isHalf) then
			return
		end
		best, nearest = { At = at, First = degrees, Sense = sense, IsHalf = isHalf }, far
	end
	local mapName = arenaMap.Placed()
	local ofMap = if mapName then LightPlaces[mapName] else nil
	if isIslands then
		local between = if ofMap then ofMap.Islands else nil
		if between then
			for _, degrees in between do
				look(degrees, if math.random() < 0.5 then 1 else -1, false)
			end
			return best
		end
		for degrees = 0, 345, 15 do
			look(degrees, if math.random() < 0.5 then 1 else -1, false)
		end
		return best
	end
	if not ofMap then return nil end
	-- As told: floor that goes in a moment is no way out.
	local places = ofMap.Levels[math.min(state.Level + 1, #ofMap.Levels)]
	-- All the way round where it can be got out of, else half.
	for _, isHalf in { false, true } do
		local sides = if isHalf then places.Half else places.Whole
		for _, degrees in sides.Left do
			look(degrees, 1, isHalf)
		end
		for _, degrees in sides.Right do
			look(degrees, -1, isHalf)
		end
		if best then break end
	end

	return best
end

local function turnLight(body: Types.TBody, giant: Types.TGiant, now: number, hand: THand, place: TLightPlace)
	local state: TState = giant.State
	local at, first, sense = place.At, place.First, place.Sense
	if Escape.IsOn() then
		-- The way out of it is over dry floor: his holes go dark before it is told, and nothing sinks.
		Lava.CoolAll(tools, body, giant.Lava)
		holdFloor(RAY.Length)
	end
	core.Play(body, giant, "CoreRay")
	Pick.Done(giant, "Ray")
	state.BodyUntil = now + RAY.Length
	state.RayAt = now + if since(state, now) >= Tune.ISLANDS_FROM then Tune.LATE_RAY else Tune.RAY_EVERY
	local goes = if hand.IsUnder then 0 else GOES_UNDER.RayHold
	clip(body, hand, "RayHold", at, first)
	standUnder(body, hand, now, goes, at, first)
	freeAt(hand, now + RAY.Length)
	local light: TLight = {
		Hand = hand,
		At = at,
		Prism = nil,
		First = Watch.Off(first, 0),
		Sense = sense,
		IsHalf = place.IsHalf,
		StartedAt = now,
		Struck = {},
		IsShown = false,
		Laid = {},
	}
	state.Light = light
	later(body, hand, now + RAY.Shown, function()
		light.IsShown = true
		local sweep = if light.IsHalf then RAY.Half else RAY.Sweep
		for _, watched in giant.Watch.List do
			local degrees, out = Watch.Round(at, watched.Feet)
			local ahead = (Watch.Off(degrees, light.First) * sense) % 360
			if out < RAY.Outer and ahead <= sweep then light.Laid[watched.Entity] = ahead end
		end
		local yaw = math.rad(light.First)
		local way = (if sense > 0 then 1 else 2) + if place.IsHalf then 2 else 0
		tools.FireMove(body, EBossMoves.LightRound, way, at, giant.Root, yaw, RAY.Fire - RAY.Shown)
	end)
	later(body, hand, now + RAY.Stand, function()
		local prism = core.StandPart(body, EEnemiesIds.GiantPrism, at, shareOf(body, Tune.PRISM_HEALTH))
		light.Prism = prism
		if prism then EnemiesService.SetState(prism, GiantCore.Molten.Prism.Blazing) end
	end)
	later(body, hand, now + RAY.Length, function()
		state.Light = nil
		if light.Prism then core.TakePart(light.Prism) end
		goHome(body, giant, hand, true)
	end)
end

local function stepLight(body: Types.TBody, giant: Types.TGiant, light: TLight, now: number)
	local state: TState = giant.State
	local seconds = now - light.StartedAt
	if seconds < RAY.Fire then return end
	local degrees = beamOf(light, now)
	light.Hand.Yaw = degrees
	local turned = GiantCore.CoreLightTurn(seconds, light.IsHalf)
	for entity, ahead in light.Laid do
		if turned < ahead then continue end
		light.Laid[entity] = nil
		local watched = giant.Watch.By[entity]
		if watched then watched.LaidAt = now end
	end
	if seconds > RAY.Over then return end
	local way = wayOf(degrees)
	local half = RAY.Width / 2
	local toPrism = (light.At - giant.Root) * FLAT
	local far = vector.magnitude(toPrism)
	for _, watched in giant.Watch.List do
		if light.Struck[watched.Entity] or not Watch.IsLevel(giant.Root, watched.Feet) then continue end
		local feet = watched.Feet
		local isOnFirst = offLine(feet, giant.Root, toPrism / far, far) < half
		if not isOnFirst then
			if offLine(feet, light.At, way, RAY.Outer) >= half then continue end
			-- He stands in his own light's way as well.
			local isShaded = GiantCore.IsBehind(light.At, giant.Root, GiantCore.BODY_RADIUS, feet)
			for _, slab in state.Standing do
				isShaded = isShaded or GiantCore.IsBehind(light.At, slab.At, SLAB.Radius, feet)
			end
			if isShaded then continue end
			-- What of the map stands in its way (an island's post, a rock): shade as well.
			if Posts.IsBetween(light.At, feet) then continue end
			local eyes = feet + vector.create(0, 3, 0)
			local from = vector.create(light.At.x, eyes.y, light.At.z)
			local hit, seen = sightCast(from :: any, (eyes - from) :: any)
			if hit and seen < vector.magnitude(eyes - from) - 1 then continue end
		end
		light.Struck[watched.Entity] = true
		watched.LandedAt, watched.LaidAt = now, now
		strike(body, state, watched)
	end
end

-- ============================== What hits what ==============================

function Shattered.Hurt(
	body: Types.TBody,
	giant: Types.TGiant,
	struck: any,
	inflictor: any,
	taken: number,
	isKilled: boolean
)
	local state: TState? = giant.State
	if not state then return end
	local now = TimeCore.EnemyClock
	for _, hand in state.Hands do
		if hand.Fingers[struck] then
			if not isKilled then return end
			Wall.Free(hand.Fingers[struck])
			hand.Fingers[struck] = nil
			openCage(body, giant, hand, now)
			return
		end
		if hand.Entity ~= struck then continue end
		-- What hits a hand counts on him too: but his core is shut in while they lock.
		if not state.Lock and taken > 0 then EnemiesService.Wound(inflictor, body.Entity, taken) end
		if isKilled then
			breakHand(body, giant, hand, now)
			return
		end
		local least = hand.Health * Tune.HELD_SHARE
		if
			not state.Lock
			and EnemyWorld:has(struck, Components.HealthStop)
			and (EnemyWorld:get(struck, Components.CurrentHealth) or 0) < least
		then
			core.SetPartHealth(struck, least)
		end
		setHandState(hand)
		return
	end
	if not isKilled then return end
	local light = state.Light
	if light and light.Prism == struck then
		-- The light goes into the hand that held it.
		light.Prism = nil
		local hand = light.Hand
		local entity = hand.Entity
		breakHand(body, giant, hand, now)
		if entity then core.TakePart(entity) end
		return
	end
	for index, slab in state.Standing do
		if slab.Entity ~= struck then continue end
		table.remove(state.Standing, index)
		Wall.Free(slab.Wall)
		return
	end
end

-- ============================== Choosing ==============================

local function owedOf(watched: TWatched, now: number): number
	local owed = now - watched.LaidAt + Tune.LANDED_SHARE * math.min(now - watched.LandedAt, Tune.LANDED_MOST)
	return if watched.IsOut then owed + Tune.OUT_FIRST else owed
end

local function isBusy(state: TState, watched: TWatched): boolean
	for _, mark in state.Marks do
		if mark.Whom[watched.Entity] then return true end
	end
	for _, wake in state.Wakes do
		if wake.Whom == watched then return true end
	end

	return false
end

-- How many blows are at them or on their way.
local function countAt(state: TState, watched: TWatched): number
	local count = 0
	for _, mark in state.Marks do
		if mark.Whom[watched.Entity] then
			count += 1
		end
	end
	for _, wake in state.Wakes do
		if wake.Whom == watched then
			count += 1
		end
	end

	return count
end

local function freeHands(state: TState, now: number): { THand }
	local list = {}
	for _, hand in state.Hands do
		if hand.Entity and hand.FreeAt <= now then table.insert(list, hand) end
	end

	return list
end

-- Which of `names` he does, by its weight and how lately he did it; never the same three times.
local function draw(state: TState, names: { string }, squad: number): string
	local line = state.Line
	local weights, sum = {}, 0
	for _, name in names do
		local weight = (if Escape.IsOn() then Tune.PLATFORM_WEIGHTS else Tune.WEIGHTS)[name]
		if name == "Rip" and squad > 2 then
			weight += Tune.RIP_SQUAD
		end
		for index = math.max(#line - Tune.FRESH + 1, 1), #line do
			if line[index] == name then
				weight *= Tune.AGAIN
			end
		end
		if #names > 1 and Pick.IsThird(line, name) then weight = 0 end
		weights[name] = weight
		sum += weight
	end
	local at = math.random() * sum
	for _, name in names do
		at -= weights[name]
		if at <= 0 and weights[name] > 0 then return name end
	end

	return names[1]
end

-- He turns to whom a hand goes at, and throws that arm.
local function sendTo(body: Types.TBody, giant: Types.TGiant, now: number, hand: THand, whom: TWatched)
	local state: TState = giant.State
	if giant.Turning or now < state.BodyUntil then return end
	local off = Watch.Off(Watch.Round(giant.Root, whom.Feet), giant.Facing)
	if math.abs(off) > Tune.TURNS_PAST then
		local turn = (if math.abs(off) > 67 then 90 else 45) * math.sign(off)
		core.Turn(body, giant, now, turn, function()
			giant.BusyUntil = 0
		end)
		return
	end
	core.Play(body, giant, if hand.Side == LEFT then "SendL" else "SendR")
	state.BodyUntil = now + SHATTERED.Send.Length
end

local function think(body: Types.TBody, giant: Types.TGiant, now: number)
	local state: TState = giant.State
	local list = giant.Watch.List
	local squad = Pick.Squad(giant)
	if state.Lock or now < state.StartedAt + Tune.OPENS then return end
	local isAnyBusy = false
	local mostOwed, secondOwed = -1, -1
	for _, watched in list do
		isAnyBusy = isAnyBusy or isBusy(state, watched)
		local owed = owedOf(watched, now)
		if owed > mostOwed then
			mostOwed, secondOwed = owed, mostOwed
		elseif owed > secondOwed then
			secondOwed = owed
		end
	end
	local isCollapsing = state.Pull ~= nil or #state.Marks > 0 and state.Marks[1].Kind == "Ring"
	local isBodyFree = now >= state.BodyUntil or state.BodyUntil - now < SHATTERED.Send.Length and not state.Light
	if not isCollapsing and not state.Light and now >= state.CollapseAt and isBodyFree then
		local isAnyNear = false
		for _, watched in list do
			local _, out = Watch.Round(giant.Root, watched.Feet)
			isAnyNear = isAnyNear or out < PULL.Reach - 8
		end
		if isAnyNear then
			local isClear = not isAnyBusy and #state.Marks == 0 and now >= state.DropsUntil and not giant.Turning
			if isClear and now >= state.NextAt and Escape.IsOn() and #giant.Lava.Patches > 0 then
				-- What his fists left goes dark first: nobody is pulled into it, or shut in by it.
				Lava.CoolAll(tools, body, giant.Lava)
				state.NextAt = now + Tune.COOLS_FIRST
			elseif isClear and now >= state.NextAt then
				collapse(body, giant, now)
				isCollapsing = state.CollapseAt > now + Tune.PUT_OFF
			end
			-- No hand starts while he waits to, but at one who has gone too long.
			if mostOwed < Tune.OWED then return end
		end
	end

	local hands = freeHands(state, now)
	local atOne = if Escape.IsOn() then Tune.AT_ONE[squad] else 1
	if #hands == 0 or squad == 1 and atOne == 1 and (now < state.NextAt or isAnyBusy) then return end
	local rest = restOf(giant, state)
	local whom: TWatched? = nil
	for _, watched in list do
		if countAt(state, watched) >= atOne or now - watched.LaidAt < rest then continue end
		if isCollapsing then
			-- While he pulls, a hand goes only at whoever stands outside it.
			local _, out = Watch.Round(giant.Root, watched.Feet)
			if out <= PULL.Reach then continue end
		end
		if not whom or owedOf(watched, now) > owedOf(whom, now) then whom = watched end
	end
	if not whom then return end
	local target = whom :: TWatched
	local hand = hands[1]
	if hands[2] and flat(hands[2].At - target.Feet) < flat(hand.At - target.Feet) then hand = hands[2] end

	local seconds = since(state, now)
	local isIslands = state.IsCore and seconds >= Tune.ISLANDS_FROM
	local names = { "Hunt" }
	local strip: number? = nil
	local place: TLightPlace? = nil
	if state.Light == nil and not isIslands then
		local caged = Watch.Ahead(tools, target, now, 0.5)
		local isCageless = state.IsCore and Escape.IsOn() and arenaMap.Placed() == Tune.CAGELESS
		if
			not isCageless
			and isOpen(giant, caged, CAGE.Radius, CAGE.Shut, true)
			and fits(giant, caged, CAGE.Radius, CAGE.Shut, hand.Side, target, now)
		then
			table.insert(names, "Cage")
		end
		-- With two of them owed a blow, no hand is spent on what is laid at nobody for seconds.
		local isWaited = squad > 2 and secondOwed > Tune.CLAP_WAIT
		if now >= state.RipAt and now >= state.DropsUntil and not isCollapsing and not isWaited then
			strip = tearFor(giant, target.Feet)
			local tear = if strip then DeepCore.Tears(arenaMap.Placed() :: string)[strip] else nil
			local at = if tear then vector.create(tear.At.X, tear.At.Y, tear.At.Z) else nil
			if at and fits(giant, at, 10, RIP.In, hand.Side, nil, now) then table.insert(names, "Rip") end
		end
		if #hands == 2 and not isWaited and not isCollapsing then
			local clapped = Watch.Ahead(tools, target, now, CLAP.Meet1)
			local across = Watch.Round(giant.Root, clapped) + 90
			if
				isOpen(
					giant,
					clapped,
					CLAP.Wide / 2,
					CLAP.Meet1,
					true,
					clapBox(clapped, across, now, CLAP.Meet1, target)
				) and fits(giant, clapped, 11, CLAP.Meet1, LEFT + RIGHT, target, now)
			then
				table.insert(names, "Clap")
			end
		end
	end
	if
		state.IsCore
		and state.Light == nil
		and seconds >= Tune.RAY_FROM
		and now >= state.RayAt
		and now >= state.DropsUntil
		and not isCollapsing
		and isBodyFree
		and not giant.Turning
		and #state.Marks == 0
		and #state.Wakes == 0
	then
		place = lightPlace(giant, target, now)
		if place then
			table.insert(names, "Ray")
		elseif Escape.IsOn() then
			state.RayAt = now + Tune.RAY_AGAIN
		end
	end

	local name = draw(state, names, squad)
	if name == "Ray" and place then
		turnLight(body, giant, now, hand, place)
		return
	end
	Pick.Done(giant, name)
	sendTo(body, giant, now, hand, target)
	if name == "Hunt" then
		hunt(body, giant, now, hand, target)
	elseif name == "Cage" then
		cage(body, giant, now, hand, target)
	elseif name == "Clap" then
		clap(body, giant, now, target)
	else
		rip(body, giant, now, hand, strip :: number)
	end
end

-- His hands do the choosing (think), whatever his body is at.
function Shattered.Choose() end

-- The console's, at whoever has waited longest: a hand's move (`hunt`, `cage`, `rip`, `clap`, `ray`) or a clip of his body's.
function Shattered.Force(body: Types.TBody, giant: Types.TGiant, now: number, name: string): boolean
	local state: TState = giant.State
	if name == "lock" and not state.IsCore then
		giant.Lines -= 1
		Shattered.Answer(body, giant, now)
		return true
	end
	if name == "collapse" or name == "corecollapse" then
		collapse(body, giant, now)
		return true
	end
	if name == "bare" or name == "corebare" then
		for _, hand in state.Hands do
			local entity = hand.Entity
			breakHand(body, giant, hand, now)
			if entity then core.TakePart(entity) end
		end
		return true
	end
	state.Forced = if name == "sendl" or name == "sendr" then "hunt" elseif name == "coreray" then "ray" else name
	return true
end

-- A move of a hand the console asked for, once one is free for it.
local function force(body: Types.TBody, giant: Types.TGiant, now: number, name: string)
	local state: TState = giant.State
	local hands = freeHands(state, now)
	local whom = longestFree(giant)
	if #hands == 0 or not whom then return end
	if name == "clap" and #hands < 2 then return end
	state.Forced = nil
	if name == "cage" then
		cage(body, giant, now, hands[1], whom)
	elseif name == "clap" then
		clap(body, giant, now, whom)
	elseif name == "ray" then
		local place = lightPlace(giant, whom, now)
		-- The console's comes whoever has no answer to it.
		if not place then
			local degrees = Watch.Round(giant.Root, whom.Feet) + 40
			place = { At = giant.Root + wayOf(degrees) * RAY.Out, First = degrees, Sense = 1, IsHalf = false }
		end
		turnLight(body, giant, now, hands[1], place :: TLightPlace)
	elseif name == "rip" then
		-- The strip nearest them, whoever is on it.
		local mapName = arenaMap.Placed()
		if not mapName then return end
		local best, nearest = nil, math.huge
		for number, tear in DeepCore.Tears(mapName) do
			local far = flat(vector.create(tear.At.X, 0, tear.At.Z) - whom.Feet)
			if far < nearest then
				best, nearest = number, far
			end
		end
		if best then rip(body, giant, now, hands[1], best) end
	else
		hunt(body, giant, now, hands[1], whom)
	end
end

-- ============================== His frame ==============================

local steppedAt = 0

local function newState(body: Types.TBody, giant: Types.TGiant, now: number, isCore: boolean): TState
	local state: TState = {
		IsCore = isCore,
		StartedAt = now,
		Hands = {},
		Marks = {},
		Wakes = {},
		Line = {},
		NextAt = now + Tune.OPENS,
		ThinksAt = now,
		Hard = {},
		Slabs = {},
		Kept = nil,
		Standing = {},
		Pull = nil,
		Lock = nil,
		Light = nil,
		BodyUntil = 0,
		CollapseAt = now + Tune.COLLAPSE_FIRST,
		RipAt = 0,
		RayAt = 0,
		DropsUntil = 0,
		Level = 0,
		MarkedAt = now,
		Forced = nil,
	}
	for side = LEFT, RIGHT do
		local home = GiantCore.HandHome(giant.Root, math.rad(giant.Facing), side)
		local hand: THand = {
			Side = side,
			Entity = nil,
			Health = 1,
			Root = home,
			Yaw = giant.Facing,
			Clip = "HandIdle",
			ClipAt = now,
			At = home,
			IsHome = true,
			IsUnder = false,
			FreeAt = now + Tune.OPENS,
			Turn = 0,
			BrokenAt = nil,
			Strikes = 0,
			Fingers = {},
			CageMark = nil,
		}
		state.Hands[side] = hand
		standHand(body, giant, hand, 1)
		clip(body, hand, "HandIdle", home, giant.Facing)
		hand.IsHome = true
	end

	return state
end

function Shattered.New(body: Types.TBody, giant: Types.TGiant, now: number): TState
	steppedAt = now
	return newState(body, giant, now, body.Kit.Giant == "Core")
end

-- The Core: the clock is the floor. A level is told floodWarning before it is under, the last takes all that is left.
local function stepFlood(giant: Types.TGiant, now: number)
	local state: TState = giant.State
	local lent = field
	if not lent or state.Level > DeepCore.FLOODS then return end
	local under = (state.Level + 1) * GiantCore.Core.FloodEvery
	local warning = floodWarning(state.Level + 1)
	if since(state, now) < under - warning then return end
	state.Level += 1
	lent.Flood(state.Level, warning)
	Posts.Stand(arenaMap.Placed(), giant.Root, state.Level)
end

function Shattered.Step(body: Types.TBody, giant: Types.TGiant, now: number)
	local state: TState = giant.State
	local dt = math.clamp(now - steppedAt, 0, 0.1)
	steppedAt = now
	stepSlabs(body, giant)
	stepWakes(body, giant, now, dt)
	stepPull(giant, now, dt)
	if state.Light then stepLight(body, giant, state.Light, now) end
	if state.IsCore then
		stepFlood(giant, now)
		if since(state, now) >= Tune.RAY_ASKS then askLights(giant, now) end
	end
	onIslands = state.IsCore and since(state, now) >= Tune.ISLANDS_FROM
	for index = #state.Standing, 1, -1 do
		local slab = state.Standing[index]
		if now < slab.Until then continue end
		table.remove(state.Standing, index)
		Wall.Free(slab.Wall)
		core.TakePart(slab.Entity)
	end
	for _, hand in state.Hands do
		holdHand(giant, hand, now)
		if hand.IsHome and giant.Turning then
			-- It hangs beside him: round with him as he turns.
			hand.Root, hand.Yaw = homeOf(giant, hand), giant.Facing
			standAt(hand, hand.Root, hand.Yaw)
		elseif hand.BrokenAt and giant.BareUntil == 0 and now >= hand.BrokenAt + HAND.Broken and not state.Lock then
			if now >= state.BodyUntil or not state.Hands[3 - hand.Side].BrokenAt then
				mend(body, giant, hand, now, HAND.MendsTo)
			end
		end
	end
	if #giant.Watch.List == 0 or now < state.ThinksAt then return end
	state.ThinksAt = now + Tune.THINKS_EVERY
	if state.Forced then
		if not state.Lock and giant.BareUntil <= now then force(body, giant, now, state.Forced) end
		return
	end
	think(body, giant, now)
	boil(body, giant, now)
end

function Shattered.Tell(body: Types.TBody, giant: Types.TGiant, now: number, player: Player)
	local state: TState = giant.State
	local root = giant.Root
	-- Before the hand that holds them.
	if slabsUp(state) > 0 then tools.TellMove(player, body, EBossMoves.SlabsOver, #state.Slabs, root, root, 0, 1) end
	for _, hand in state.Hands do
		local number = table.find(GiantCore.HandClips, hand.Clip) or 1
		if hand.Side == RIGHT then
			number += GiantCore.HAND_RIGHT_CLIP
		end
		local yaw, seconds = math.rad(hand.Yaw), now - hand.ClipAt
		tools.TellMove(player, body, EBossMoves.HandClip, number, hand.Root, hand.Root, yaw, seconds)
	end
	for number, slab in state.Slabs do
		if not slab.IsUp then tools.TellMove(player, body, EBossMoves.SlabGone, number, root, root, 0, 1) end
	end
	local going = state.Pull
	if going then
		tools.TellMove(player, body, EBossMoves.PullIn, going.Reach, root, root, going.Till - now, going.Speed)
	end
	local lock = state.Lock
	if lock and lock.Gap and lock.Slams > now then
		tools.TellMove(player, body, EBossMoves.GapRing, LOCK.Gap, root, root, math.rad(lock.Gap), lock.Slams - now)
	end
	local light = state.Light
	if light and light.IsShown then
		local seconds = light.StartedAt + RAY.Fire - now
		local way = (if light.Sense > 0 then 1 else 2) + if light.IsHalf then 2 else 0
		tools.TellMove(player, body, EBossMoves.LightRound, way, light.At, root, math.rad(light.First), seconds)
	end
end

function Shattered.Clear(_: Types.TBody, giant: Types.TGiant)
	local state: TState = giant.State
	Posts.Stand(nil, giant.Root, 0)
	for _, hand in state.Hands do
		hand.Turn += 1
		takeFingers(hand)
		if hand.Entity then core.TakePart(hand.Entity) end
		hand.Entity = nil
	end
	for _, slab in state.Standing do
		Wall.Free(slab.Wall)
		core.TakePart(slab.Entity)
	end
	table.clear(state.Standing)
	table.clear(state.Marks)
	table.clear(state.Wakes)
	table.clear(state.Slabs)
	state.Kept, state.Pull, state.Lock = nil, nil, nil
	local light = state.Light
	state.Light = nil
	if light and light.Prism then core.TakePart(light.Prism) end
end

-- The Core's: the same but for what answers a line in his health: his Collapse, as soon as the floor is clear for one.
Shattered.Core = table.clone(Shattered) :: any
function Shattered.Core.Answer(_: Types.TBody, giant: Types.TGiant, now: number)
	local state: TState = giant.State
	giant.Lines += 1
	state.CollapseAt = math.min(state.CollapseAt, now)
end
Shattered.Core.Heads = table.freeze({ 0.85, 1.17, 1.33, 1.54 })

return Shattered
