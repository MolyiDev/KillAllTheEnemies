-- The Molten Giant (wave 60): where does the light go? Assets/models/Bosses/MoltenGiant/moves/FIGHT.md is his fight and pick.py
-- its rule. What he throws stands in the floor (GiantPrism: a body a player can break, solid, gone round by the crowd) and bends
-- his light: the Ray goes from prism to prism and ends at somebody, the Lighthouse goes round behind them, an Overload is ended by
-- breaking the weak one. His light and the Meltdown's rings are struck here, by the same functions the clients draw them by
-- (GiantCore); the rest are warnings (EnemyAttacksService). Beats and reaches are GiantCore.Molten's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local CharacterService = require(ServerScriptService.Server.Services.CharacterService)
local EnemiesService = require(ServerScriptService.Server.Services.EnemiesService)
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local EBossMoves = require(ReplicatedStorage.Types.Enums.EBossMoves)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local Blows = require(script.Parent.Parent.Blows)
local Escape = require(script.Parent.Parent.Escape)
local Gaps = require(script.Parent.Parent.Gaps)
local Geysers = require(script.Parent.Parent.Geysers)
local Lava = require(script.Parent.Parent.Lava)
local Pick = require(script.Parent.Parent.Pick)
local Types = require(script.Parent.Parent.Types)
local Wall = require(script.Parent.Parent.Wall)
local Watch = require(script.Parent.Parent.Watch)

local MOLTEN = GiantCore.Molten
local PRISMS, PRISM, LIGHT, RAY = MOLTEN.Prisms, MOLTEN.Prism, MOLTEN.Light, MOLTEN.Ray
local LIGHTHOUSE, RINGS, HAMMER = MOLTEN.Lighthouse, MOLTEN.Rings, MOLTEN.Hammer
local OVERLOAD, STAGGER = MOLTEN.Overload, MOLTEN.Stagger

local Molten = {}

-- pick.py's TUNE, by the squad's size (1 to 4) where there are four.
local Tune = table.freeze({
	REST = table.freeze({ 0.8, 0.6, 0.45, 0.3 }),
	-- On platforms his lava cools in this share of its time: it lies across the ways from one to the next.
	PLATFORM_LAVA = 0.65,
	-- And what finds the whole squad at once comes less often there, so that more of him is what is aimed at one of them.
	PLATFORM_REST = table.freeze({ 0.3, 0.3, 0.3, 0.4 }),
	PLATFORM_RINGS = 26,
	PLATFORM_LIGHT = 42,
	THROWS = table.freeze({ 4, 4, 5, 5 }),
	-- Legs of his light at most, and how many ends it has.
	LEGS = table.freeze({ 4, 5, 6, 6 }),
	ENDS = table.freeze({ 2, 2, 2, 2 }),
	LINES = table.freeze({ 2, 2, 3, 3 }),
	DRIPS = table.freeze({ 2, 2, 3, 4 }),
	-- On platforms, his lava up under so many others beside his Ray (Geysers).
	GEYSERS = table.freeze({ 0, 1, 2, 3 }),
	-- And once his hammer, his light or his blades have struck: under so many of them.
	AFTERS = table.freeze({ 1, 2, 3, 3 }),
	-- Seconds from a move's start to its blow, as it is weighed; and all of it.
	LANDS = table.freeze({ Prisms = 2.6, Ray = 2.95, Hammer = 1.75, Meltdown = 2.1, Lighthouse = 2.8 }),
	LONG = table.freeze({ Prisms = 3.4, Ray = 5.2, Hammer = 3.6, Meltdown = 7.2, Lighthouse = 12 }),
	SPARE = 3.5,
	LEFT_SHARE = 0.001,
	-- He throws his light and his hammer this far either side of where he faces, in degrees.
	WIDE = 62,
	-- Again no sooner than this after the last.
	RINGS_EVERY = 15,
	LIGHT_EVERY = 32,
	RINGS_FIRST = 9,
	LIGHT_FIRST = 20,
	-- After two moves that reach few, in a squad, those count this much; and a throw with none standing this much more.
	FEW_SHARE = 0.3,
	NONE_STANDING = 6,
	-- A Meltdown sooner than RINGS_EVERY, for whoever is due and nothing else reaches.
	EARLY_SHARE = 0.001,
	-- One prism to the next at most, a leg on past whom it ends at, and how near its way somebody counts as reached.
	LEG_FAR = 70,
	LEG_PAST = 20,
	LEG_NEAR = 3.5,
	LINK_NEAR = 8,
	END_FAR = 80,
	-- Prisms: apart from each other, near and far from him, and beside whom the ones past one each go.
	APART = 22,
	NEAREST = 26,
	FARTHEST = 105,
	BESIDE = 30,
	-- Dry floor a prism wants each way, and one way at least; how far off its place it is looked for; and dry for this long.
	CLEAR = 5,
	CLEAR_ONE = 9,
	LOOK = 24,
	DRY = 12,
	-- A prism's health: seconds of the median player's fire (3 alone) as a share of his own solo health, by the squad.
	HEALTH = table.freeze({ 0.0193, 0.0286, 0.0364, 0.0424 }),
	-- His first line is this far off everybody, in degrees, where they leave him room.
	LINE_OFF = 45,
	-- The light spends a prism this many degrees past it.
	SPENT_AFTER = 20,
	-- Whoever is this far over or under his hands' height the light passes.
	LIGHT_LOW = 8,
	LIGHT_HIGH = 18,
	-- Clear floor between two circles.
	GAP = 5,
	-- The Lighthouse's first line shows later with this much of his health left at most and this many prisms standing at least.
	LATE_SHARE = 0.5,
	LATE_COVER = 3,
	-- What stands higher than this over his hands is not run into; and how far out it matters.
	ROCK_HIGH = 8,
	ROCK_OUT = 38,
	-- A prism's landing stands whoever is on it this far out.
	THROWN_OUT = 5,
	-- On platforms (Escape): one prism a platform, so far apart, no farther out, with this much dry floor behind it: its shade.
	PLATFORM_APART = 15,
	PLATFORM_FARTHEST = 46,
	SHADE = table.freeze({ 4, 6, 8 }),
	-- With nothing that leaves them all a way out he looks again after this long; and the Lighthouse's lines tried at once.
	WAIT = 0.3,
	LINES_TRIED = 2,
	LIGHT_AGAIN = 1,
	LINE_STEPS = table.freeze({ 0, 45, -45, 90, -90, 135, -135, 180 }),
})

-- Facings no clip may be begun from, in degrees past the way something stands in his hammer's way (FIGHT.md, "the cave's stair
-- post"); Idle: nor may he come to rest there.
local SHUT: { [string]: { { number } } } = table.freeze({
	Idle = { { 45, 53 } },
	Hammer = { { -5, 73 } },
	HammerL = { { 41, 73 }, { -49, 17 } },
	HammerR = { { 31, 73 } },
	Meltdown = { { 37, 73 }, { -53, -33 } },
	Prisms = { { -45, 27 } },
}) :: any

-- His turns, by their clips; and those he looks round by before a move.
local TURNS = table.freeze({ 0, 45, -45, 90, -90, 120, -120 })
local CLIPS = table.freeze({ 0, 30, -30, 45, -45, 60, -60, 90, -90, 120, -120 })
local RAYS = table.freeze({ "Ray", "RayL", "RayR" })
local HAMMERS = table.freeze({ "Hammer", "HammerL", "HammerR" })

type TWatched = Types.TWatched
type TPrism = { Entity: any, At: vector, Wall: Wall.TWall, Health: number, State: number, IsPassed: boolean }
type TLeg = { From: vector, To: vector }
-- A light between fixed places: a Ray's, or an Overload's once he lets it go.
type TBeam = {
	Legs: { TLeg },
	FireAt: number,
	EndAt: number,
	Struck: { [any]: boolean },
	First: TPrism?,
	Hit: { [any]: boolean },
}
type TTurnLight = {
	StartedAt: number,
	Facing: number,
	Way: number,
	Struck: { [any]: boolean },
	-- How far ahead of it, the way it goes, whoever it was laid at stood.
	Laid: { [any]: number },
}
-- Its two gaps' middles, in degrees (Gaps).
type TRing = { Number: number, Gap: number, Other: number, LeavesAt: number, Struck: { [any]: boolean } }
type TOverload = { Weak: TPrism, IsReleased: boolean }

type TLine = { Turns: { number }, Way: number, IsLate: boolean }

type TState = {
	Line: { string },
	Prisms: { TPrism },
	Beam: TBeam?,
	Turns: TTurnLight?,
	Rings: { TRing },
	Gaps: Gaps.TGaps,
	Overload: TOverload?,
	-- The prisms an Overload asks for are thrown already.
	IsFilled: boolean,
	RingsAt: number,
	LightAt: number,
	-- On platforms: the last of Tune.LINE_STEPS looked at, and the line found as he weighed a Lighthouse just now.
	LineNext: number,
	Found: { Line: TLine, At: number }?,
}

type TWay = { Points: { vector }, First: TPrism?, Fork: TLeg?, Hit: { [any]: boolean } }
type TOption = { Name: string, Hit: { [any]: boolean }, Turn: number, Seconds: number, Clip: string, IsEarly: boolean? }

local tools: Types.TTools = nil :: any
local core: Types.TCore = nil :: any
local field: Types.TField? = nil

function Molten.Bind(lent: Types.TTools, giants: Types.TCore)
	tools, core = lent, giants
end

function Molten.BindField(lent: Types.TField)
	field = lent
end

-- Each of his lines is answered by an Overload.
Molten.Lines = table.freeze({ 0.75, 0.5, 0.25 })
Molten.Between = 2
Molten.Heads = table.freeze({ 1, 1.15, 1.2, 1.25 })
-- Between the first giant's and the last two's: two in a row leave somebody up, for he strikes with much else.
Molten.Blow = 0.48

-- A Ray's legs all lie at once, and his hammer's well beside them.
Molten.Patches = 8

function Molten.New(_: Types.TBody, _: Types.TGiant, now: number): TState
	local prisms: { TPrism } = {}
	Escape.Solids(prisms :: any, PRISM.Radius)
	return {
		Line = {},
		Prisms = prisms,
		Beam = nil,
		Turns = nil,
		Rings = {},
		Gaps = Gaps.New(),
		Overload = nil,
		IsFilled = false,
		RingsAt = now + Tune.RINGS_FIRST,
		LightAt = now + Tune.LIGHT_FIRST,
		LineNext = 0,
		Found = nil,
	}
end

-- ============================== Shapes ==============================

local FLAT = vector.create(1, 0, 1)

local function flat(offset: vector): number
	return vector.magnitude(offset * FLAT)
end

local function offLeg(point: vector, from: vector, to: vector): number
	local along = (to - from) * FLAT
	local lengthSq = vector.dot(along, along)
	local offset = (point - from) * FLAT
	local u = if lengthSq > 0 then math.clamp(vector.dot(offset, along) / lengthSq, 0, 1) else 0
	return vector.magnitude(offset - along * u)
end

-- Whether his light at its height finds somebody at `feet`, wherever round him.
local function isInLight(giant: Types.TGiant, feet: vector): boolean
	local up = feet.y - giant.Root.y
	return up > -Tune.LIGHT_LOW and up < Tune.LIGHT_HIGH
end

local function strike(body: Types.TBody, watched: TWatched, share: number)
	local health = World:get(watched.Entity, Components.MaxHealth) or 100
	CharacterService.Damage(watched.Entity, health * share, body.Entity)
end

-- Whoever has gone longest without a blow laid at them first.
local function longest(giant: Types.TGiant, now: number): { TWatched }
	local list = table.clone(giant.Watch.List)
	table.sort(list, function(a, b)
		return Watch.Owed(a, now) > Watch.Owed(b, now)
	end)
	return list
end

local function restOf(giant: Types.TGiant): number
	return (if Escape.IsOn() then Tune.PLATFORM_REST else Tune.REST)[Pick.Squad(giant)]
end

local function lavaShare(): number
	return if Escape.IsOn() then Tune.PLATFORM_LAVA else 1
end

local function rest(giant: Types.TGiant, now: number, length: number)
	giant.BusyUntil = now + length + restOf(giant)
end

local function turnSeconds(degrees: number): number
	return if degrees == 0 then 0 else GiantCore.TurnLength(degrees) * GiantCore.TURN_TEMPO
end

-- Whether `clip` may not be begun facing `facing`: his hammer would pass through something that stands.
local function isShut(giant: Types.TGiant, clip: string, facing: number): boolean
	local ranges = SHUT[clip]
	if not ranges then return false end
	for _, rock in giant.Rocks do
		if rock.Over > Tune.ROCK_HIGH or rock.Out > Tune.ROCK_OUT then continue end
		local off = Watch.Off(facing, rock.Turn)
		for _, range in ranges do
			if off >= range[1] and off <= range[2] then return true end
		end
	end

	return false
end

-- The least turn from which `clip` may be begun; nil from none.
local function turnFor(giant: Types.TGiant, clip: string): number?
	for _, turn in TURNS do
		local facing = giant.Facing + turn
		if not isShut(giant, "Idle", facing) and not isShut(giant, clip, facing) then return turn end
	end

	return nil
end

-- ============================== Prisms ==============================

-- Whether a prism may stand at `at`: dry level floor all round, and room past it on one side at least, so it closes no way.
local function isFree(at: vector): boolean
	if math.abs(tools.FloorAt(at.x, at.z, at.y) - at.y) > 0.5 then return false end
	local lent = field
	if lent and lent.DryFor(at.x, at.z, at.y) < Tune.DRY then return false end
	local isRoomy = false
	for turn = 0, 315, 45 do
		local yaw = math.rad(turn)
		local way = vector.create(math.sin(yaw), 0, math.cos(yaw))
		local open = tools.TraceLine(at, way, Tune.CLEAR_ONE + 1)
		if open < Tune.CLEAR then return false end
		if open >= Tune.CLEAR_ONE then isRoomy = true end
		if not lent then continue end
		local edge = at + way * Tune.CLEAR
		if lent.DryFor(edge.x, edge.z, edge.y) < Tune.DRY then return false end
	end

	return isRoomy
end

-- The free place nearest `aim`, clear of what stands and of `taken`; nil with none within LOOK.
local function placeNear(giant: Types.TGiant, aim: vector, taken: { vector }): vector?
	for away = 0, Tune.LOOK, 4 do
		local steps = if away == 0 then 1 else math.floor(away * 2 * math.pi / 5)
		local from = math.random() * 360
		for step = 1, steps do
			local yaw = math.rad(from + step / steps * 360)
			local x, z = aim.x + math.sin(yaw) * away, aim.z + math.cos(yaw) * away
			local at = vector.create(x, tools.FloorAt(x, z, aim.y), z)
			local _, out = Watch.Round(giant.Root, at)
			if out < Tune.NEAREST or out > Tune.FARTHEST then continue end
			local isClear = true
			for _, other in taken do
				if flat(other - at) < Tune.APART then
					isClear = false
					break
				end
			end
			if isClear and isFree(at) then return at end
		end
	end

	return nil
end

-- The same on platforms: in from a platform's edge, dry floor behind it for whoever hides there, one to a platform.
local function placeOnPlatform(giant: Types.TGiant, now: number, aim: vector, taken: { vector }): vector?
	local cells = Escape.Cells(giant, now)
	local isTaken: { [number]: boolean } = {}
	for _, cell in cells do
		for _, other in taken do
			if flat(cell.At - other) < 1.5 then isTaken[cell.Number] = true end
		end
	end
	local best: vector?, nearest = nil, math.huge
	for _, cell in cells do
		if isTaken[cell.Number] or cell.IsEdge then continue end
		local far = flat(cell.At - aim)
		if far >= nearest then continue end
		local _, out = Watch.Round(giant.Root, cell.At)
		if out < Tune.NEAREST - 3 or out > Tune.PLATFORM_FARTHEST or not Escape.IsDry(cell.At, Tune.DRY) then
			continue
		end
		local isClear = true
		for _, other in taken do
			isClear = isClear and flat(cell.At - other) >= Tune.PLATFORM_APART
		end
		local behind = (cell.At - giant.Root) * FLAT / out
		for _, past in Tune.SHADE do
			isClear = isClear and Escape.IsDry(cell.At + behind * past, Tune.DRY)
		end
		if isClear then
			best, nearest = cell.At, far
		end
	end

	return best
end

-- Where `many` blades would go: one near each, whoever has waited longest first, the rest beside them.
local function places(giant: Types.TGiant, now: number, ahead: { [any]: vector }, many: number): { vector }
	local state: TState = giant.State
	local order = longest(giant, now)
	local taken = {}
	for _, prism in state.Prisms do
		table.insert(taken, prism.At)
	end
	local out = {}
	for index = 1, many do
		local aim = ahead[order[(index - 1) % #order + 1].Entity]
		if index > #order then
			local yaw = 2.4 * index + now
			aim += vector.create(math.sin(yaw), 0, math.cos(yaw)) * Tune.BESIDE
		end
		local at = if Escape.IsOn() then placeOnPlatform(giant, now, aim, taken) else placeNear(giant, aim, taken)
		if not at then continue end
		table.insert(taken, at)
		table.insert(out, at)
	end

	return out
end

local function setPrism(prism: TPrism)
	if EnemyWorld:contains(prism.Entity) then EnemiesService.SetState(prism.Entity, prism.State) end
end

-- How it is lit: 0, PRISM.Blazing or PRISM.Violet; lit, all that hits it does twice as much.
local function light(prism: TPrism, lit: number)
	prism.State = bit32.replace(prism.State, lit, 0, 2)
	if not EnemyWorld:contains(prism.Entity) then return end
	if lit == 0 then
		EnemyWorld:remove(prism.Entity, Components.HitShare)
	else
		EnemyWorld:set(prism.Entity, Components.HitShare, GiantCore.HEART_SCALE)
	end
	setPrism(prism)
end

local function crack(prism: TPrism)
	local health = EnemyWorld:get(prism.Entity, Components.CurrentHealth) or 0
	local share = health / prism.Health
	local crackState = if share <= 1 / 3 then PRISM.Breaking elseif share <= 2 / 3 then PRISM.Cracked else 0
	local state = bit32.bor(bit32.band(prism.State, 3), crackState)
	if state == prism.State then return end
	prism.State = state
	setPrism(prism)
end

local function healthOfPrism(body: Types.TBody, giant: Types.TGiant): number
	local max = EnemyWorld:get(body.Entity, Components.MaxHealth) or 0
	local squad = Pick.Squad(giant)
	return max / RoundCore.GetBossPartyScale(squad) * Tune.HEALTH[squad]
end

-- Stands whoever is where it lands beside it.
local function standOff(at: vector)
	for _, rootPart in World:query(Components.HumanoidRootPart):with(Tags.Character) do
		local position = rootPart.Position
		local offset = vector.create(position.X - at.x, 0, position.Z - at.z)
		local far = vector.magnitude(offset)
		if far >= Tune.THROWN_OUT or math.abs(position.Y - at.y) > PRISM.Height then continue end
		local way = if far > 0.1 then offset / far else vector.create(1, 0, 0)
		local to = at + way * Tune.THROWN_OUT
		rootPart.CFrame = rootPart.CFrame.Rotation + Vector3.new(to.x, position.Y, to.z)
	end
end

local function land(body: Types.TBody, giant: Types.TGiant, at: vector)
	local state: TState = giant.State
	if #state.Prisms >= PRISM.Most then return end
	local health = healthOfPrism(body, giant)
	local entity = core.StandPart(body, EEnemiesIds.GiantPrism, at, health)
	if not entity then return end
	standOff(at)
	table.insert(state.Prisms, {
		Entity = entity,
		At = at,
		Wall = Wall.Stand(at, PRISM.Radius, PRISM.Height),
		Health = health,
		State = 0,
		IsPassed = false,
	})
end

-- It is gone, broken or taken away.
local function lose(state: TState, prism: TPrism)
	local index = table.find(state.Prisms, prism)
	if not index then return end
	table.remove(state.Prisms, index)
	Wall.Free(prism.Wall)
end

-- Those of `spots` that leave whoever a blade comes down at a way out of it.
local function fairSpots(giant: Types.TGiant, now: number, spots: { vector }): { vector }
	if not Escape.IsOn() then return spots end
	local fair = {}
	for _, spot in spots do
		local function isStruck(at: vector): boolean
			return flat(at - spot) < PRISMS.Radius
		end
		-- (The soonest any of them lands.)
		if Escape.IsFair(giant, now, isStruck, PRISMS.Offs[1] + PRISMS.Flight - PRISMS.Snap) then
			table.insert(fair, spot)
		end
	end

	return fair
end

-- A blow of his has struck and its lava lies: more comes up where they went, over before his next is told.
local function after(body: Types.TBody, giant: Types.TGiant, now: number)
	Geysers.After(tools, body, giant, now, Tune.AFTERS[Pick.Squad(giant)], 1)
end

-- It comes up at them through `seconds` in which he lays no blow of his own.
local function boil(body: Types.TBody, giant: Types.TGiant, now: number, seconds: number)
	Geysers.Through(tools, body, giant, now, Tune.AFTERS[Pick.Squad(giant)], seconds)
end

local function throw(body: Types.TBody, giant: Types.TGiant, now: number, most: number)
	local state: TState = giant.State
	local count = math.min(most, PRISM.Most - #state.Prisms)
	core.Play(body, giant, if count > 4 then "Prisms5" elseif count > 3 then "Prisms4" else "Prisms")
	Pick.Done(giant, "Prisms")
	rest(giant, now, PRISMS.Length)
	tools.Schedule(body, now + PRISMS.Snap, function()
		local shownAt = now + PRISMS.Snap
		if #giant.Watch.List == 0 then return end
		local seconds = PRISMS.Offs[1] + PRISMS.Flight - PRISMS.Snap
		local many = math.min(count, #PRISMS.Offs)
		local ahead = Pick.Ahead(tools, giant, shownAt, seconds)
		local spots = fairSpots(giant, shownAt, places(giant, shownAt, ahead, many))
		local leaves = GiantCore.Spot(giant.Root, math.rad(giant.Facing), PRISMS.Leaves)
		local shared = {}
		local laidAt = {}
		for index, spot in spots do
			local lands = PRISMS.Offs[index] + PRISMS.Flight - PRISMS.Snap
			Blows.Circle(body, spot, PRISMS.Radius, lands, { Share = PRISMS.Share, Shared = shared })
			tools.FireMove(body, EBossMoves.GiantThrow, index, leaves, spot, lands, PRISMS.Radius)
			for _, watched in giant.Watch.List do
				if flat(ahead[watched.Entity] - spot) < PRISMS.Radius + 1 then laidAt[watched.Entity] = true end
			end
			tools.Schedule(body, shownAt + lands, function()
				land(body, giant, spot)
			end)
		end
		tools.Schedule(body, shownAt + seconds, function()
			Watch.Lands(giant.Watch, shownAt + seconds, function(watched)
				for _, spot in spots do
					if flat(watched.Feet - spot) < PRISMS.Radius then return true end
				end
				return false
			end, laidAt)
		end)
		-- (The last of them comes down a little after the first.)
		local allAt = now + math.max(table.unpack(PRISMS.Offs)) + PRISMS.Flight + 0.05
		tools.Schedule(body, allAt, function()
			after(body, giant, allAt)
		end)
	end)
end

-- ============================== The Ray ==============================

-- One leg's start and end in one key (bestWay): more than there are prisms and players together.
local KEYS = 64

local function worthAt(watched: TWatched, now: number): number
	return math.max(Watch.Owed(watched, now), 0.1) ^ 3
end

-- The way his light is worth most by, from him through each prism once at most and on past somebody. `isFirst`: whether he can
-- throw it at what comes first, by the way there in degrees on the map.
local function bestWay(
	giant: Types.TGiant,
	ahead: { [any]: vector },
	now: number,
	isFirst: (degrees: number) -> boolean
): TWay?
	local state: TState = giant.State
	local prisms, list = state.Prisms, giant.Watch.List
	local squad = Pick.Squad(giant)
	local legs = math.min(Tune.LEGS[squad] - 1, if #prisms > 4 then 3 else 4)
	local order = longest(giant, now)
	-- Whom each leg passes is worked out once, as bits (the place in `list` from 0): the ways are many and share their legs.
	local many = #list
	local outOf: { boolean }, worths: { number }, indexOf: { [TWatched]: number } = {}, {}, {}
	for index, watched in list do
		local _, out = Watch.Round(giant.Root, ahead[watched.Entity])
		outOf[index], worths[index], indexOf[watched] = out > LIGHT.Inner, worthAt(watched, now), index
	end
	local function passedBy(from: vector, to: vector): number
		local bits = 0
		for index, watched in list do
			if outOf[index] and offLeg(ahead[watched.Entity], from, to) < Tune.LEG_NEAR then
				bits = bit32.bor(bits, bit32.lshift(1, index - 1))
			end
		end

		return bits
	end
	-- By the leg's start (0 him, else a prism) times KEYS and its end: a prism, or past the prisms somebody. -1: too near or far.
	local between: { [number]: number } = {}
	local function spotOf(from: number): vector
		return if from == 0 then giant.Root else prisms[from].At
	end
	local function toPrism(from: number, to: number): number
		local key = from * KEYS + to
		local bits = between[key]
		if not bits then
			bits = passedBy(spotOf(from), prisms[to].At)
			between[key] = bits
		end

		return bits
	end
	local function lastOf(from: number, at: number): vector
		local start, to = spotOf(from), ahead[list[at].Entity]
		return to + (to - start) * FLAT / flat(to - start) * Tune.LEG_PAST
	end
	local function toEnd(from: number, at: number): number
		local key = from * KEYS + #prisms + at
		local bits = between[key]
		if not bits then
			local start = spotOf(from)
			local far = flat(ahead[list[at].Entity] - start)
			bits = if far < 6 or far > Tune.END_FAR then -1 else passedBy(start, lastOf(from, at))
			between[key] = bits
		end

		return bits
	end

	local bestWorth = 0
	local through: { number } = {}
	local bestThrough: { number }, bestEnd: number, bestFork: number?, bestBits = {}, 0, nil, 0
	-- As it goes `through` the prisms, whom it passes on the way there in `bits`, ending at `at`.
	local function weigh(at: number, bits: number)
		local from = through[#through] or 0
		local last = toEnd(from, at)
		if last < 0 then return end
		bits = bit32.bor(bits, last)
		-- The last prism splits it: a second end, at somebody else.
		local fork: number? = nil
		if Tune.ENDS[squad] > 1 and #through > 0 then
			for _, other in order do
				local index = indexOf[other]
				if not outOf[index] or bit32.btest(bits, bit32.lshift(1, index - 1)) then continue end
				local more = toEnd(from, index)
				if more < 0 then continue end
				fork = index
				bits = bit32.bor(bits, more)
				break
			end
		end
		local worth = 0
		for index = 1, many do
			if bit32.btest(bits, bit32.lshift(1, index - 1)) then
				worth += worths[index]
			end
		end
		if worth <= bestWorth then return end
		bestWorth = worth
		bestThrough, bestEnd, bestFork, bestBits = table.clone(through), at, fork, bits
	end
	local used: { [number]: boolean } = {}
	local function on(bits: number, left: number)
		local from = through[#through] or 0
		for index, watched in list do
			if not outOf[index] then continue end
			if from == 0 and not isFirst((Watch.Round(giant.Root, ahead[watched.Entity]))) then continue end
			weigh(index, bits)
		end
		if left <= 0 then return end
		for index, prism in prisms do
			if used[index] then continue end
			if from ~= 0 then
				if flat(prism.At - prisms[from].At) > Tune.LEG_FAR then continue end
			elseif not isFirst((Watch.Round(giant.Root, prism.At))) then
				continue
			end
			used[index] = true
			local so = bit32.bor(bits, toPrism(from, index))
			table.insert(through, index)
			on(so, left - 1)
			table.remove(through)
			used[index] = nil
		end
	end
	on(0, legs)
	if bestEnd == 0 then return nil end

	local points = { giant.Root }
	for _, index in bestThrough do
		table.insert(points, prisms[index].At)
	end
	local from = bestThrough[#bestThrough] or 0
	table.insert(points, lastOf(from, bestEnd))
	local hit: { [any]: boolean } = {}
	for index, watched in list do
		if bit32.btest(bestBits, bit32.lshift(1, index - 1)) then hit[watched.Entity] = true end
	end

	return {
		Points = points,
		First = if bestThrough[1] then prisms[bestThrough[1]] else nil,
		Fork = if bestFork then { From = spotOf(from), To = lastOf(from, bestFork) } else nil,
		Hit = hit,
	}
end

local function legsOf(way: TWay): { TLeg }
	local legs: { TLeg } = {}
	for index = 2, #way.Points do
		table.insert(legs, { From = way.Points[index - 1], To = way.Points[index] })
	end
	if way.Fork then table.insert(legs, way.Fork) end
	return legs
end

-- Whether everybody gets off the legs of `way` before they are lit, `seconds` after they show.
local function isWayFair(
	giant: Types.TGiant,
	now: number,
	way: TWay,
	seconds: number,
	ahead: { [any]: vector }?
): boolean
	if not Escape.IsOn() then return true end
	local legs = legsOf(way)
	return Escape.IsFair(giant, now, function(at)
		for _, leg in legs do
			if offLeg(at, leg.From, leg.To) < LIGHT.Width / 2 then return true end
		end
		return false
	end, seconds, ahead)
end

local function tellLegs(body: Types.TBody, beam: TBeam, now: number, player: Player?)
	for index, leg in beam.Legs do
		local seconds, lasts = beam.FireAt - now, beam.EndAt - beam.FireAt
		if player then
			tools.TellMove(player, body, EBossMoves.LightLeg, index, leg.From, leg.To, seconds, lasts)
		else
			tools.FireMove(body, EBossMoves.LightLeg, index, leg.From, leg.To, seconds, lasts)
		end
	end
end

-- Where a leg's floor is molten once the light has gone: out of the pool, on as far as the floor goes.
local function scorch(body: Types.TBody, giant: Types.TGiant, leg: TLeg)
	local way = (leg.To - leg.From) * FLAT
	local length = vector.magnitude(way)
	if length < 1 then return end
	way /= length
	local skip = 0
	while skip < length do
		local _, out = Watch.Round(giant.Root, leg.From + way * skip)
		if out >= LIGHT.Inner then break end
		skip += 1
	end
	local start = leg.From + way * skip
	start = vector.create(start.x, tools.FloorAt(start.x, start.z, giant.Root.y), start.z)
	local open = math.min(tools.TraceLine(start, way, length - skip), length - skip)
	if open < 4 then return end
	Lava.Lie(tools, body, giant.Lava, start, start + way * open, LIGHT.Width, RAY.LavaSeconds * lavaShare())
end

-- The clip of `clips` that throws nearest to `off` degrees off `facing`, of those that may be begun there; nil with none in reach.
local function clipFor(
	giant: Types.TGiant,
	clips: { string },
	turns: { [string]: number },
	facing: number,
	off: number
): string?
	local best: string?, bestOff = nil, Tune.WIDE - 36 + 0.1
	for _, clip in clips do
		if isShut(giant, clip, facing) then continue end
		local far = math.abs(Watch.Off(off, turns[clip]))
		if far < bestOff then
			best, bestOff = clip, far
		end
	end

	return best
end

local function endBeam(giant: Types.TGiant)
	local state: TState = giant.State
	local beam = state.Beam
	state.Beam = nil
	if beam and beam.First then light(beam.First, 0) end
end

local function ray(body: Types.TBody, giant: Types.TGiant, now: number, clip: string)
	local state: TState = giant.State
	core.Play(body, giant, clip)
	Pick.Done(giant, "Ray")
	rest(giant, now, RAY.Length)
	local aim = giant.Facing + RAY.Turn[clip]
	tools.Schedule(body, now + RAY.Shown, function()
		local shownAt = now + RAY.Shown
		local ahead = Pick.Ahead(tools, giant, shownAt, RAY.Fire - RAY.Shown)
		local way = bestWay(giant, ahead, shownAt, function(degrees)
			return math.abs(Watch.Off(degrees, aim)) <= Tune.WIDE - 36
		end) or bestWay(giant, ahead, shownAt, function(degrees)
			return math.abs(Watch.Off(degrees, giant.Facing)) <= Tune.WIDE
		end)
		if way and way.Fork and not isWayFair(giant, shownAt, way, RAY.Fire - RAY.Shown) then way.Fork = nil end
		if not way or not isWayFair(giant, shownAt, way, RAY.Fire - RAY.Shown) then
			-- Nobody is where his light could go any more, or somebody would have no way off it: straight ahead.
			local yaw = math.rad(aim)
			local to = giant.Root + vector.create(math.sin(yaw), 0, math.cos(yaw)) * Tune.LEG_FAR
			way = { Points = { giant.Root, to }, Hit = {} }
		end
		local chosen = way :: TWay
		local beam: TBeam = {
			Legs = legsOf(chosen),
			FireAt = now + RAY.Fire,
			EndAt = now + RAY.End,
			Struck = {},
			First = chosen.First,
			Hit = chosen.Hit,
		}
		state.Beam = beam
		if chosen.First then light(chosen.First, PRISM.Blazing) end
		tellLegs(body, beam, shownAt)
		Geysers.Lay(
			tools,
			body,
			giant,
			shownAt,
			Tune.GEYSERS[Pick.Squad(giant)],
			RAY.Fire - RAY.Shown,
			chosen.Hit,
			function(at)
				for _, leg in beam.Legs do
					if offLeg(at, leg.From, leg.To) < LIGHT.Width / 2 then return true end
				end
				return false
			end
		)
		tools.Schedule(body, now + RAY.End, function()
			Watch.Lands(giant.Watch, now + RAY.End, function(watched)
				return beam.Struck[watched.Entity] == true
			end, chosen.Hit)
			endBeam(giant)
			for _, leg in beam.Legs do
				scorch(body, giant, leg)
			end
			after(body, giant, now + RAY.End)
		end)
	end)
end

-- Whoever a leg passes over while it is lit, once.
local function stepBeam(body: Types.TBody, giant: Types.TGiant, beam: TBeam, now: number)
	if now < beam.FireAt or now > beam.EndAt then return end
	for _, watched in giant.Watch.List do
		if beam.Struck[watched.Entity] or not isInLight(giant, watched.Feet) then continue end
		local _, out = Watch.Round(giant.Root, watched.Feet)
		if out < LIGHT.Inner then continue end
		for _, leg in beam.Legs do
			if offLeg(watched.Feet, leg.From, leg.To) >= LIGHT.Width / 2 then continue end
			beam.Struck[watched.Entity] = true
			strike(body, watched, Blows.ShareOf(body))
			break
		end
	end
end

-- ============================== The Lighthouse ==============================

local function isShaded(state: TState, root: vector, degrees: number, out: number): boolean
	for _, prism in state.Prisms do
		local turn, prismOut = Watch.Round(root, prism.At)
		if GiantCore.IsShaded(prismOut, out, Watch.Off(degrees, turn)) then return true end
	end

	return false
end

-- The turns, one or two of his clips, that bring him nearest to `degrees` off where he looks.
local function turnsTo(giant: Types.TGiant, degrees: number): { number }
	local best, bestOff = { 0, 0 }, math.huge
	for _, one in CLIPS do
		for _, two in CLIPS do
			if one == 0 and two ~= 0 or isShut(giant, "Idle", giant.Facing + one) then continue end
			if isShut(giant, "Idle", giant.Facing + one + two) then continue end
			-- A turn more has to bring him a good deal nearer.
			local off = math.abs(Watch.Off(degrees, one + two)) + 6 * (turnSeconds(one) + turnSeconds(two))
			if off < bestOff then
				best, bestOff = { one, two }, off
			end
		end
	end
	local out = {}
	for _, turn in best do
		if turn ~= 0 then table.insert(out, turn) end
	end

	return out
end

-- Round by each of `turns` in turn, then `run` with the enemy clock then.
local function turnBy(body: Types.TBody, giant: Types.TGiant, now: number, turns: { number }, run: (at: number) -> ())
	local turn = table.remove(turns, 1)
	if turn == 0 then turn = table.remove(turns, 1) end
	if not turn then
		run(now)
		return
	end
	boil(body, giant, now, turnSeconds(turn))
	core.Turn(body, giant, now, turn, function()
		turnBy(body, giant, now + turnSeconds(turn), turns, run)
	end)
end

-- The middle of the widest way between two of them.
local function widestGap(giant: Types.TGiant): number
	local turns = {}
	for _, watched in giant.Watch.List do
		table.insert(turns, (Watch.Round(giant.Root, watched.Feet)))
	end
	if #turns == 0 then return giant.Facing end
	table.sort(turns)
	local best, widest = giant.Facing, -1
	for index, turn in turns do
		local to = turns[index + 1] or turns[1] + 360
		if to - turn > widest then
			best, widest = (turn + to) / 2, to - turn
		end
	end

	return best
end

-- With cover standing, once he is under half: the line shows later (FIGHT.md, "What was changed").
local function isLateLight(body: Types.TBody, state: TState): boolean
	local health = EnemyWorld:get(body.Entity, Components.CurrentHealth) or 0
	local share = health / (EnemyWorld:get(body.Entity, Components.MaxHealth) or 1)
	return share < Tune.LATE_SHARE and #state.Prisms >= Tune.LATE_COVER
end

-- Whether everybody can be in a prism's shade before his light, its first line along `facing` `lead` seconds from now, comes by them
-- the way `side`: true with the line shown late (asked for with `isLate`), false with it shown as ever, nil not at all.
local function isLineFair(
	giant: Types.TGiant,
	now: number,
	facing: number,
	lead: number,
	side: number,
	isLate: boolean
): boolean?
	local state: TState = giant.State
	local speed = 360 / (LIGHTHOUSE.Round - LIGHTHOUSE.Go)
	local function strikesAt(at: vector): number?
		local degrees, out = Watch.Round(giant.Root, at)
		if out < LIGHT.Inner or out > LIGHT.Outer or isShaded(state, giant.Root, degrees, out) then return nil end
		local half = math.deg(math.asin(math.min(LIGHT.Width / 2 / out, 1)))
		local ahead = (Watch.Off(degrees, facing) * side) % 360
		if ahead < half or ahead > 360 - half then return lead + LIGHTHOUSE.Light end
		return lead + LIGHTHOUSE.Go + (ahead - half) / speed
	end
	if isLate and Escape.IsOutrun(giant, now, strikesAt, lead + LIGHTHOUSE.ShownLate) then return true end
	return if Escape.IsOutrun(giant, now, strikesAt, lead + LIGHTHOUSE.Shown) then false else nil
end

-- How he turns for a Lighthouse and the way round it goes. On platforms only so that everybody can be in a prism's shade before it
-- comes by; nil when no line of those looked at leaves them that.
local function lineFor(body: Types.TBody, giant: Types.TGiant, now: number, way: number): TLine?
	local state: TState = giant.State
	local gap = widestGap(giant)
	local isLate = isLateLight(body, state)
	if not Escape.IsOn() then
		return { Turns = turnsTo(giant, Watch.Off(gap, giant.Facing)), Way = way, IsLate = isLate }
	end
	-- A few lines each time he asks, going on from the last: a way each through all of it is dear.
	for _ = 1, Tune.LINES_TRIED do
		state.LineNext = state.LineNext % #Tune.LINE_STEPS + 1
		local step = Tune.LINE_STEPS[state.LineNext]
		local turns = turnsTo(giant, Watch.Off(gap + step, giant.Facing))
		local facing, lead = giant.Facing, 0
		for _, turn in turns do
			facing += turn
			lead += turnSeconds(turn)
		end
		for _, side in { way, -way } do
			local isFairLate = isLineFair(giant, now, facing, lead, side, isLate)
			if isFairLate == nil then continue end
			state.LineNext = 0
			return { Turns = turns, Way = side, IsLate = isFairLate }
		end
	end

	return nil
end

local function lighthouse(body: Types.TBody, giant: Types.TGiant, now: number, wants: number)
	local state: TState = giant.State
	local found = state.Found
	local line = if found and found.At == now then found.Line else lineFor(body, giant, now, wants)
	if not line then
		state.LightAt = math.max(state.LightAt, now + Tune.LIGHT_AGAIN)
		giant.BusyUntil = now + Tune.WAIT
		return
	end
	local way = line.Way
	state.LightAt = now + LIGHTHOUSE.Round - 3.5 + if Escape.IsOn() then Tune.PLATFORM_LIGHT else Tune.LIGHT_EVERY
	giant.BusyUntil = math.huge
	turnBy(body, giant, now, line.Turns, function(at)
		if Escape.IsOn() and #line.Turns > 0 then
			-- Looked at again: they have run on while he turned.
			local isLate = isLineFair(giant, at, giant.Facing, 0, way, line.IsLate)
			if isLate == nil then
				way = -way
				isLate = isLineFair(giant, at, giant.Facing, 0, way, line.IsLate)
			end
			if isLate == nil then
				state.LightAt = at + Tune.LIGHT_AGAIN
				giant.BusyUntil = at + Tune.WAIT
				return
			end
			line.IsLate = isLate
		end
		core.Play(body, giant, if way > 0 then "LighthouseL" else "LighthouseR")
		Pick.Done(giant, "Lighthouse")
		rest(giant, at, LIGHTHOUSE.Length)
		-- As he is by now, on the map's own floor.
		local isLate = if Escape.IsOn() then line.IsLate else isLateLight(body, state)
		local shownAt = if isLate then LIGHTHOUSE.ShownLate else LIGHTHOUSE.Shown
		tools.Schedule(body, at + shownAt, function()
			for _, prism in state.Prisms do
				prism.IsPassed = false
			end
			-- It is laid at whoever stands in its reach now, behind a prism or under it by the time it comes round or not.
			local laid = {}
			for _, watched in giant.Watch.List do
				local degrees, out = Watch.Round(giant.Root, watched.Feet)
				if out <= LIGHT.Inner or out >= LIGHT.Outer then continue end
				laid[watched.Entity] = (Watch.Off(degrees, giant.Facing) * way) % 360
			end
			state.Turns = { StartedAt = at, Facing = giant.Facing, Way = way, Struck = {}, Laid = laid }
			local yaw = math.rad(giant.Facing)
			local seconds = LIGHTHOUSE.Light - shownAt
			local side = if way > 0 then 1 else 2
			tools.FireMove(body, EBossMoves.LightTurns, side, giant.Root, giant.Root, yaw, seconds)
		end)
	end)
end

local function stepTurns(body: Types.TBody, giant: Types.TGiant, turns: TTurnLight, now: number)
	local state: TState = giant.State
	local seconds = now - turns.StartedAt
	if seconds < LIGHTHOUSE.Light then return end
	local turned = GiantCore.LightTurn(seconds)
	local facing = turns.Facing + turns.Way * turned
	core.Face(body, giant, facing)
	local isOver = seconds > LIGHTHOUSE.Round
	for entity, ahead in turns.Laid do
		if turned < ahead and not isOver then continue end
		turns.Laid[entity] = nil
		local watched = giant.Watch.By[entity]
		if watched then watched.LaidAt = now end
	end
	-- What it went over since the last frame counts as under it: at 80 out it goes 70 studs a second.
	local swept = math.min(360 / (LIGHTHOUSE.Round - LIGHTHOUSE.Go) / 30, turned)
	local burns = math.min(360 / (LIGHTHOUSE.Round - LIGHTHOUSE.Go) * LIGHT.Burns, turned)
	for _, watched in giant.Watch.List do
		if isOver or not isInLight(giant, watched.Feet) then continue end
		local degrees, out = Watch.Round(giant.Root, watched.Feet)
		if out < LIGHT.Inner or out > LIGHT.Outer then continue end
		local isBehind = isShaded(state, giant.Root, degrees, out)
		-- How far behind the light they are, the way it goes.
		local behind = Watch.Off(facing, degrees) * turns.Way
		local half = math.deg(math.asin(math.min(LIGHT.Width / 2 / out, 1)))
		if behind > -half and behind < swept + half then
			if isBehind or turns.Struck[watched.Entity] then continue end
			turns.Struck[watched.Entity] = true
			strike(body, watched, LIGHTHOUSE.Share)
		elseif not isBehind and behind > 0 and behind < burns and watched.High - watched.Feet.y < 3.5 then
			Lava.Burn(watched.Entity)
		end
	end

	-- It spends a prism it goes over, once it is well past it: whoever stands behind keeps their shade till then.
	for _, prism in table.clone(state.Prisms) do
		if prism.IsPassed then continue end
		local degrees = Watch.Round(giant.Root, prism.At)
		local ahead = (Watch.Off(degrees, turns.Facing) * turns.Way) % 360
		if turned < 360 and ahead + Tune.SPENT_AFTER > turned then continue end
		prism.IsPassed = true
		if not EnemyWorld:contains(prism.Entity) then continue end
		EnemiesService.Wound(nil, prism.Entity, prism.Health / 3 + 0.01)
		if EnemyWorld:contains(prism.Entity) then crack(prism) end
	end
	if isOver then state.Turns = nil end
end

-- ============================== The Meltdown ==============================

local function tellRing(body: Types.TBody, giant: Types.TGiant, ring: TRing, now: number, player: Player?)
	local yaw, seconds, other = math.rad(ring.Gap), ring.LeavesAt - now, math.rad(ring.Other)
	local to = giant.Root + vector.create(math.sin(other), 0, math.cos(other)) * RINGS.Far
	if player then
		tools.TellMove(player, body, EBossMoves.LavaRing, ring.Number, giant.Root, to, yaw, seconds)
	else
		tools.FireMove(body, EBossMoves.LavaRing, ring.Number, giant.Root, to, yaw, seconds)
	end
end

local function meltdown(body: Types.TBody, giant: Types.TGiant, toldAt: number)
	local state: TState = giant.State
	-- The first ring's gaps are told a little before he moves.
	local now = toldAt + RINGS.Early
	state.RingsAt = now + RINGS.Hits[1] + if Escape.IsOn() then Tune.PLATFORM_RINGS else Tune.RINGS_EVERY
	tools.Schedule(body, now, function()
		core.Play(body, giant, "Meltdown")
	end)
	Pick.Done(giant, "Meltdown")
	rest(giant, now, RINGS.Length)
	local wants = math.random() * 360
	local way = if math.random() < 0.5 then 1 else -1
	local sent: { [number]: boolean } = {}
	for number, hit in RINGS.Hits do
		-- The next one's gaps show as the one before it leaves.
		local shownAt = if number == 1 then toldAt else now + RINGS.Hits[number - 1]
		tools.Schedule(body, shownAt, function()
			local gap, other
			if Escape.IsOn() then
				gap, other = Gaps.PickOnPlatforms(giant, shownAt, wants, now + hit - shownAt, sent[number - 1] == true)
			else
				gap, other = Gaps.Pick(state.Gaps, giant, field, wants, now + hit - shownAt)
			end
			-- No two that are dry and that all of them can get to: this one does not come.
			if not gap or not other then return end
			sent[number] = true
			wants = gap + way * RINGS.Turn
			local ring: TRing = {
				Number = number,
				Gap = Watch.Off(gap, 0),
				Other = Watch.Off(other, 0),
				LeavesAt = now + hit,
				-- It leaves alone who could not get into a gap: nobody else goes without one for them.
				Struck = Escape.Lost(giant, shownAt),
			}
			table.insert(state.Rings, ring)
			tellRing(body, giant, ring, shownAt)
		end)
		tools.Schedule(body, now + hit, function()
			if not sent[number] then return end
			local laidAt = {}
			for _, watched in giant.Watch.List do
				local _, out = Watch.Round(giant.Root, watched.Feet)
				if out < RINGS.Far then laidAt[watched.Entity] = true end
			end
			Watch.Lands(giant.Watch, now + hit, function()
				return false
			end, laidAt)
		end)
	end
end

local function stepRings(body: Types.TBody, giant: Types.TGiant, now: number)
	local rings = (giant.State :: TState).Rings
	for index = #rings, 1, -1 do
		local ring = rings[index]
		local front = GiantCore.POOL_RADIUS + RINGS.Speed * (now - ring.LeavesAt)
		if front < GiantCore.POOL_RADIUS then continue end
		if front > RINGS.Far + RINGS.Deep then
			table.remove(rings, index)
			continue
		end
		for _, watched in giant.Watch.List do
			if ring.Struck[watched.Entity] or not Watch.IsLevel(giant.Root, watched.Feet) then continue end
			if watched.High - watched.Feet.y > RINGS.High then continue end
			local degrees, out = Watch.Round(giant.Root, watched.Feet)
			if out > front or out < front - RINGS.Deep or out > RINGS.Far then continue end
			if math.abs(Watch.Off(degrees, ring.Gap)) < RINGS.Gap then continue end
			if math.abs(Watch.Off(degrees, ring.Other)) < RINGS.Gap then continue end
			ring.Struck[watched.Entity] = true
			watched.LandedAt = now
			strike(body, watched, RINGS.Share)
		end
	end
end

-- ============================== The Hammer ==============================

type TBlowLines = { Cross: vector, Lines: { TLeg }, Hit: { [any]: boolean }, Drips: { vector } }

-- Two cracks from the pool's edge that cross under `cross` and run on.
local function cracksTo(root: vector, cross: vector): { TLeg }
	local degrees = Watch.Round(root, cross)
	local lines: { TLeg } = {}
	for _, side in { -HAMMER.Off, HAMMER.Off } do
		local from = Watch.Edge(root, degrees + side)
		local way = (cross - from) * FLAT
		local far = math.max(vector.magnitude(way), 0.1)
		table.insert(lines, { From = from, To = from + way / far * (far + HAMMER.Past) })
	end

	return lines
end

-- The cracks under one of them, a third at another, and where the drips come down.
local function hammerAt(
	giant: Types.TGiant,
	ahead: { [any]: vector },
	drips: { [any]: vector },
	now: number,
	isOpen: (degrees: number) -> boolean
): TBlowLines?
	local root, list = giant.Root, giant.Watch.List
	local squad = Pick.Squad(giant)
	local order = longest(giant, now)
	local best: TBlowLines? = nil
	local bestWorth = 0
	for _, at in list do
		local cross = ahead[at.Entity]
		local degrees, out = Watch.Round(root, cross)
		if out >= HAMMER.Far or out < GiantCore.POOL_RADIUS or not isOpen(degrees) then continue end
		local lines = cracksTo(root, cross)
		if Tune.LINES[squad] > 2 then
			for _, other in order do
				local theirs, theirOut = Watch.Round(root, ahead[other.Entity])
				if other == at or theirOut >= HAMMER.Far or math.abs(Watch.Off(theirs, giant.Facing)) > 75 then
					continue
				end
				local yaw = math.rad(theirs)
				local way = vector.create(math.sin(yaw), 0, math.cos(yaw))
				table.insert(lines, { From = Watch.Edge(root, theirs), To = root + way * (theirOut + HAMMER.Past) })
				break
			end
		end
		local hit = {}
		local worth = 0
		for _, watched in list do
			for _, line in lines do
				if offLeg(ahead[watched.Entity], line.From, line.To) >= 5 then continue end
				hit[watched.Entity] = true
				worth += worthAt(watched, now)
				break
			end
		end
		if worth > bestWorth then
			bestWorth = worth
			best = { Cross = cross, Lines = lines, Hit = hit, Drips = {} }
		end
	end
	if not best then return nil end

	local chosen = best :: TBlowLines
	local many = Tune.DRIPS[squad]
	local function drip(at: vector)
		if #chosen.Drips >= many then return end
		if math.abs(tools.FloorAt(at.x, at.z, at.y) - at.y) > 0.5 then return end
		if flat(at - chosen.Cross) < HAMMER.Width / 2 + HAMMER.DripRadius + Tune.GAP then return end
		for _, other in chosen.Drips do
			if flat(at - other) < 2 * HAMMER.DripRadius + Tune.GAP then return end
		end
		table.insert(chosen.Drips, at)
	end
	-- At whoever has waited longest of those the lines leave; and, for one or two, where the one on them is if they turn back.
	for _, watched in order do
		if not chosen.Hit[watched.Entity] then drip(drips[watched.Entity]) end
	end
	if squad < 3 then
		for _, watched in order do
			if not chosen.Hit[watched.Entity] then continue end
			drip(Watch.Ahead(tools, watched, now, 2, true))
			break
		end
	end
	for _, at in chosen.Drips do
		for _, watched in list do
			if flat(drips[watched.Entity] - at) < HAMMER.DripRadius - 1 then chosen.Hit[watched.Entity] = true end
		end
	end

	return chosen
end

-- Where the hammer's head comes down by `clip`, begun facing `facing` degrees.
local function headAt(giant: Types.TGiant, clip: string, facing: number): vector
	return GiantCore.Spot(giant.Root, math.rad(facing), HAMMER.Heads[clip])
end

-- What of `blow` may be struck, the hammer coming down at `head`: with somebody left no way off it and its cracks nil, and only the
-- drips that leave them all one.
local function fairBlow(
	giant: Types.TGiant,
	now: number,
	blow: TBlowLines?,
	head: vector,
	ahead: { [any]: vector }?
): TBlowLines?
	if not blow then return nil end
	for index = #blow.Drips, 1, -1 do
		if flat(blow.Drips[index] - head) < HAMMER.HeadRadius + HAMMER.DripRadius + Tune.GAP then
			table.remove(blow.Drips, index)
		end
	end
	if not Escape.IsOn() then return blow end
	local lands = HAMMER.Hit - HAMMER.Shown
	local drips: { vector } = {}
	local function isStruck(at: vector): boolean
		if flat(at - head) < HAMMER.HeadRadius then return true end
		for _, line in blow.Lines do
			if offLeg(at, line.From, line.To) < HAMMER.Width / 2 then return true end
		end
		for _, drip in drips do
			if flat(at - drip) < HAMMER.DripRadius then return true end
		end
		return false
	end
	if not Escape.IsFair(giant, now, isStruck, lands, ahead) then return nil end
	for _, drip in table.clone(blow.Drips) do
		table.insert(drips, drip)
		if not Escape.IsFair(giant, now, isStruck, lands, ahead) then table.remove(drips) end
	end
	blow.Drips = drips
	return blow
end

local function hammer(body: Types.TBody, giant: Types.TGiant, now: number, clip: string)
	local state: TState = giant.State
	core.Play(body, giant, clip)
	Pick.Done(giant, "Hammer")
	rest(giant, now, HAMMER.Length)
	local aim = giant.Facing + HAMMER.Turn[clip]
	tools.Schedule(body, now + HAMMER.Shown, function()
		local shownAt = now + HAMMER.Shown
		local lands = HAMMER.Hit - HAMMER.Shown
		local ahead = Pick.Ahead(tools, giant, shownAt, lands)
		local later = Pick.Ahead(tools, giant, shownAt, lands + HAMMER.DripAfter)
		local blow = hammerAt(giant, ahead, later, shownAt, function(degrees)
			return math.abs(Watch.Off(degrees, aim)) <= Tune.WIDE - 36
		end) or hammerAt(giant, ahead, later, shownAt, function(degrees)
			return math.abs(Watch.Off(degrees, giant.Facing)) <= Tune.WIDE
		end)
		local found: TBlowLines
		local head = headAt(giant, clip, giant.Facing)
		local fair = fairBlow(giant, shownAt, blow, head)
		if fair then
			found = fair
		else
			-- Nobody is where it could strike any more: the ring before him.
			local yaw = math.rad(aim)
			local cross = giant.Root + vector.create(math.sin(yaw), 0, math.cos(yaw)) * Tune.NEAREST
			found = { Cross = cross, Lines = cracksTo(giant.Root, cross), Hit = {}, Drips = {} }
		end
		local shared: { [any]: boolean } = {}
		for index, line in found.Lines do
			local degrees = Watch.Round(line.From, line.To)
			local length = flat(line.To - line.From)
			local how = { Shared = shared, Speed = HAMMER.Speed }
			Blows.Line(body, line.From, degrees, length, HAMMER.Width, lands, how)
			tools.FireMove(body, EBossMoves.HammerLine, index, line.From, line.To, lands, HAMMER.Width)
		end
		Blows.Circle(body, head, HAMMER.HeadRadius, lands, { Shared = shared })
		tools.FireMove(body, EBossMoves.HammerLine, 0, head, head, lands, HAMMER.HeadRadius)
		local from = head + vector.create(0, HAMMER.DripsFrom, 0)
		for index, at in found.Drips do
			local seconds = lands + HAMMER.DripAfter
			Blows.Circle(body, at, HAMMER.DripRadius, seconds, { Share = HAMMER.DripShare })
			tools.FireMove(body, EBossMoves.GiantThrow, index, from, at, seconds, HAMMER.DripRadius)
		end
		tools.Schedule(body, now + HAMMER.Hit, function()
			Lava.Lie(tools, body, giant.Lava, head, nil, HAMMER.HeadRadius, HAMMER.LavaSeconds * lavaShare())
		end)
		tools.Schedule(body, now + HAMMER.Hit + HAMMER.DripAfter, function()
			local at = now + HAMMER.Hit + HAMMER.DripAfter
			Watch.Lands(giant.Watch, at, function(watched)
				if shared[watched.Entity] then return true end
				for _, spot in found.Drips do
					if flat(watched.Feet - spot) < HAMMER.DripRadius then return true end
				end
				return false
			end, found.Hit)
			after(body, giant, at)
		end)
	end)
end

-- ============================== The Overload ==============================

-- The light goes back into him: he falls, his Heart bare.
local function fall(body: Types.TBody, giant: Types.TGiant, now: number)
	local state: TState = giant.State
	-- His light was on the floor at them, put out or not.
	local beam = state.Beam
	if beam then
		for entity in beam.Hit do
			local watched = giant.Watch.By[entity]
			if watched then watched.LaidAt = now end
		end
	end
	endBeam(giant)
	state.Turns = nil
	if state.Overload then
		state.Overload = nil
		state.IsFilled = false
		giant.Lines += 1
	end
	core.BreakOff(body, giant)
	core.SetPhase(body, GiantCore.Phase.Open)
	core.Play(body, giant, "Stagger")
	rest(giant, now, STAGGER.Length)
	boil(body, giant, now, STAGGER.Length)
	tools.Schedule(body, now + STAGGER.Open, function()
		core.Bare(body, giant, now + STAGGER.Open, STAGGER.Shut - STAGGER.Open)
	end)
	tools.Schedule(body, now + STAGGER.Length, function()
		core.SetPhase(body, GiantCore.Phase.Up)
	end)
end

-- From him to the nearest, and round from each to the next: every prism is on it, and none twice over.
local function links(giant: Types.TGiant): { TLeg }
	local state: TState = giant.State
	local root = giant.Root
	local prisms = table.clone(state.Prisms)
	table.sort(prisms, function(a, b)
		return (Watch.Round(root, a.At)) < (Watch.Round(root, b.At))
	end)
	local nearest = prisms[1]
	for _, prism in prisms do
		if flat(prism.At - root) < flat(nearest.At - root) then nearest = prism end
	end
	local legs: { TLeg } = { { From = root, To = nearest.At } }
	for index = 1, if #prisms > 2 then #prisms else #prisms - 1 do
		table.insert(legs, { From = prisms[index].At, To = prisms[index % #prisms + 1].At })
	end

	return legs
end

local function release(body: Types.TBody, giant: Types.TGiant, now: number, beam: TBeam)
	local state: TState = giant.State
	local overload = state.Overload
	if overload then
		overload.IsReleased = true
		light(overload.Weak, 0)
	end
	core.Play(body, giant, "Release")
	core.SetPhase(body, GiantCore.Phase.Up)
	-- Laid at whoever stands by a link as it fires, in it or just out of it.
	local laidAt = {}
	for _, watched in giant.Watch.List do
		for _, leg in beam.Legs do
			if offLeg(watched.Feet, leg.From, leg.To) < Tune.LINK_NEAR then laidAt[watched.Entity] = true end
		end
	end
	tools.Schedule(body, now + OVERLOAD.End, function()
		Watch.Lands(giant.Watch, now + OVERLOAD.End, function(watched)
			return beam.Struck[watched.Entity] == true
		end, laidAt)
		endBeam(giant)
		for _, leg in beam.Legs do
			scorch(body, giant, leg)
		end
	end)
	tools.Schedule(body, now + OVERLOAD.Length, function()
		state.Overload = nil
		state.IsFilled = false
		giant.Lines += 1
		lighthouse(body, giant, now + OVERLOAD.Length, if math.random() < 0.5 then 1 else -1)
	end)
end

function Molten.Answer(body: Types.TBody, giant: Types.TGiant, now: number)
	local state: TState = giant.State
	-- What is missing of six is thrown first.
	if not state.IsFilled and #state.Prisms < PRISM.Most then
		state.IsFilled = true
		turnBy(body, giant, now, { turnFor(giant, "Prisms") or 0 }, function(at)
			throw(body, giant, at, PRISM.Most - #state.Prisms)
		end)
		return
	end
	-- Not one place on this floor for a prism: nothing to give his light to.
	if #state.Prisms == 0 then
		state.IsFilled = false
		giant.Lines += 1
		meltdown(body, giant, now)
		return
	end

	giant.BusyUntil = math.huge
	core.Play(body, giant, "OverloadIn")
	core.SetPhase(body, GiantCore.Phase.Drink)
	tools.Schedule(body, now + OVERLOAD.InLength, function()
		local from = now + OVERLOAD.InLength
		core.Play(body, giant, "Overload")
		if #state.Prisms == 0 then
			-- The last of them was broken as he took hold of the edge.
			state.Overload = { Weak = nil :: any, IsReleased = false }
			fall(body, giant, from)
			return
		end
		local weak = state.Prisms[math.random(#state.Prisms)]
		EnemyWorld:set(weak.Entity, Components.CurrentHealth, weak.Health)
		crack(weak)
		light(weak, PRISM.Violet)
		state.Overload = { Weak = weak, IsReleased = false }
		local beam: TBeam = {
			Legs = links(giant),
			FireAt = from + OVERLOAD.Seconds + OVERLOAD.Fire,
			EndAt = from + OVERLOAD.Seconds + OVERLOAD.End,
			Struck = {},
			First = nil,
			Hit = {},
		}
		state.Beam = beam
		tellLegs(body, beam, from)
		tools.Schedule(body, from + OVERLOAD.Seconds, function()
			release(body, giant, from + OVERLOAD.Seconds, beam)
		end)
	end)
end

function Molten.Hurt(body: Types.TBody, giant: Types.TGiant, struck: any, _: any, _: number, isKilled: boolean)
	local state: TState? = giant.State
	if not state then return end
	local prism: TPrism? = nil
	for _, standing in state.Prisms do
		if standing.Entity == struck then prism = standing end
	end
	if not prism then return end
	if not isKilled then
		crack(prism)
		return
	end
	lose(state, prism)
	local now = TimeCore.EnemyClock
	local beam, overload = state.Beam, state.Overload
	local isTurnedBack = beam ~= nil and beam.First == prism and now < beam.FireAt
	if isTurnedBack or overload and overload.Weak == prism and not overload.IsReleased then fall(body, giant, now) end
end

-- ============================== Choosing ==============================

-- Whether a ring of his could leave gaps they can all get to.
local function hasGaps(giant: Types.TGiant, now: number): boolean
	if not Escape.IsOn() then return (giant.State :: TState).Gaps.HasPair end
	return Gaps.PickOnPlatforms(giant, now, 0, RINGS.Early + RINGS.Hits[1], false) ~= nil
end

-- `isTurned`: he has just turned for one, so only what he may do from where he looks.
local function options(body: Types.TBody, giant: Types.TGiant, now: number, isTurned: boolean): { TOption }
	local state: TState = giant.State
	local out: { TOption } = {}
	-- A turn either way takes as long: where they will be is asked once for both.
	local known: { [number]: { [any]: vector } } = {}
	local function aheadIn(seconds: number): { [any]: vector }
		local ahead = known[seconds] or Pick.Ahead(tools, giant, now, seconds)
		known[seconds] = ahead
		return ahead
	end
	local squad = Pick.Squad(giant)
	local lands, long = Tune.LANDS, Tune.LONG
	local thrownFrom = turnFor(giant, "Prisms")
	if thrownFrom and #state.Prisms <= PRISM.Most - 2 and (thrownFrom == 0 or not isTurned) then
		local ahead = aheadIn(lands.Prisms)
		local many = math.min(Tune.THROWS[squad], PRISM.Most - #state.Prisms)
		local spots = places(giant, now, ahead, many)
		if #spots > 0 then
			local hit = {}
			for _, watched in giant.Watch.List do
				for _, spot in spots do
					if flat(ahead[watched.Entity] - spot) < PRISMS.Radius + 1 then hit[watched.Entity] = true end
				end
			end
			table.insert(out, {
				Name = "Prisms",
				Hit = hit,
				Turn = thrownFrom,
				Seconds = turnSeconds(thrownFrom) + long.Prisms,
				Clip = "Prisms",
			})
		end
	end
	for _, turn in TURNS do
		if isTurned and turn ~= 0 then break end
		local lead = turnSeconds(turn)
		local facing = giant.Facing + turn
		if isShut(giant, "Idle", facing) then continue end
		local function isOpen(degrees: number): boolean
			return math.abs(Watch.Off(degrees, facing)) <= Tune.WIDE
		end
		if #state.Prisms > 0 or squad < 3 then
			local way = bestWay(giant, aheadIn(lead + lands.Ray), now + lead, isOpen)
			if way and isWayFair(giant, now, way, RAY.Fire - RAY.Shown) then
				local first = if way.First then way.First.At else way.Points[2]
				local clip = clipFor(giant, RAYS, RAY.Turn, facing, Watch.Off(Watch.Round(giant.Root, first), facing))
				if clip then
					local seconds = lead + long.Ray
					table.insert(out, { Name = "Ray", Hit = way.Hit, Turn = turn, Seconds = seconds, Clip = clip })
				end
			end
		end
		local ahead = aheadIn(lead + lands.Hammer)
		local later = aheadIn(lead + lands.Hammer + HAMMER.DripAfter)
		local lines = hammerAt(giant, ahead, later, now + lead, isOpen)
		if not lines then continue end
		local off = Watch.Off(Watch.Round(giant.Root, lines.Cross), facing)
		local clip = clipFor(giant, HAMMERS, HAMMER.Turn, facing, off)
		if not clip then continue end
		local blow = fairBlow(giant, now, lines, headAt(giant, clip, facing), ahead)
		if not blow then continue end
		table.insert(out, { Name = "Hammer", Hit = blow.Hit, Turn = turn, Seconds = lead + long.Hammer, Clip = clip })
	end
	local ringed, lit = {}, {}
	for _, watched in giant.Watch.List do
		local _, far = Watch.Round(giant.Root, watched.Feet)
		if far < RINGS.Far then ringed[watched.Entity] = true end
		if far < LIGHT.Outer and far > LIGHT.Inner then lit[watched.Entity] = true end
	end
	local rungFrom = if hasGaps(giant, now) then turnFor(giant, "Meltdown") else nil
	if rungFrom and (rungFrom == 0 or not isTurned) then
		local seconds = turnSeconds(rungFrom) + long.Meltdown
		table.insert(out, {
			Name = "Meltdown",
			Hit = ringed,
			Turn = rungFrom,
			Seconds = seconds,
			Clip = "Meltdown",
			-- Sooner than it is due: only for whoever nothing else reaches.
			IsEarly = now < state.RingsAt,
		})
	end
	local hasLight = now >= state.LightAt and #state.Prisms >= 2
	if hasLight and Escape.IsOn() then
		local line = lineFor(body, giant, now, if math.random() < 0.5 then 1 else -1)
		state.Found = if line then { Line = line, At = now } else nil
		if not line then
			state.LightAt = now + Tune.LIGHT_AGAIN
			hasLight = false
		end
	end
	if hasLight then
		local seconds = 1.3 + long.Lighthouse
		table.insert(out, { Name = "Lighthouse", Hit = lit, Turn = 0, Seconds = seconds, Clip = "Lighthouse" })
	end

	return out
end

local function begin(body: Types.TBody, giant: Types.TGiant, now: number, name: string, clip: string)
	if name == "Prisms" then
		throw(body, giant, now, Tune.THROWS[Pick.Squad(giant)])
	elseif name == "Ray" then
		ray(body, giant, now, clip)
	elseif name == "Hammer" then
		hammer(body, giant, now, clip)
	elseif name == "Meltdown" then
		meltdown(body, giant, now)
	else
		lighthouse(body, giant, now, if math.random() < 0.5 then 1 else -1)
	end
end

local function reachesFew(name: string?): boolean
	return name == "Hammer" or name == "Ray" or name == "Prisms"
end

-- What is best of `list`; nil with nothing.
local function bestOf(giant: Types.TGiant, list: { TOption }, now: number): TOption?
	local state: TState = giant.State
	local line = state.Line
	local pause = restOf(giant)
	local isFew = Pick.Squad(giant) > 1 and reachesFew(line[#line]) and reachesFew(line[#line - 1])
	local best: TOption? = nil
	local bestWorth = -1
	for _, option in list do
		local name = option.Name
		local long = option.Seconds + pause
		local lead = option.Seconds - Tune.LONG[name]
		local worth = Pick.Worth(giant, option.Hit, now + lead + Tune.LANDS[name], long) * Pick.Fresh(line, name)
		-- Nobody in reach of anything: the soonest.
		worth += 1e-6 / (1 + lead)
		if Pick.IsLeaving(giant, option.Hit, now, long + Tune.SPARE) then
			worth *= Tune.LEFT_SHARE
		end
		if isFew and reachesFew(name) then
			worth *= Tune.FEW_SHARE
		end
		if name == "Prisms" and #state.Prisms == 0 then
			worth *= Tune.NONE_STANDING
		end
		if option.IsEarly then
			worth *= Tune.EARLY_SHARE
		end
		if worth > bestWorth then
			best, bestWorth = option, worth
		end
	end

	return best
end

local NOBODY: { [any]: boolean } = table.freeze({}) :: any

-- Whom `option` is soon enough for, once they are due: the Lighthouse comes round to some of them ten seconds on.
local function soonHit(option: TOption): { [any]: boolean }
	return if option.Name == "Lighthouse" then NOBODY else option.Hit
end

-- `isTurned`: he has turned for one already, and looks again at whom he can reach from here: they have run on meanwhile.
local function choose(body: Types.TBody, giant: Types.TGiant, now: number, isTurned: boolean)
	-- Everybody fell or left while he turned: he waits for somebody to stand.
	if #giant.Watch.List == 0 then
		giant.BusyUntil = now + Tune.WAIT
		return
	end
	local state: TState = giant.State
	local line = state.Line
	local list = {}
	for _, option in options(body, giant, now, isTurned) do
		if not Pick.IsThird(line, option.Name) then table.insert(list, option) end
	end
	local due = Pick.Due(giant, list, now, soonHit)
	-- A Meltdown too soon is for nobody but whoever is due.
	if due == list then
		for index = #list, 1, -1 do
			if list[index].IsEarly then table.remove(list, index) end
		end
	end
	local chosen = bestOf(giant, due, now)
	-- Nobody where anything of his could go: the hammer and the rings in turn.
	if not chosen then
		if Escape.IsOn() then
			-- Nothing of his that leaves them all a way out just now.
			giant.BusyUntil = now + Tune.WAIT
			return
		end
		local name = if line[#line] == "Meltdown" or not state.Gaps.HasPair then "Hammer" else "Meltdown"
		turnBy(body, giant, now, { turnFor(giant, name) or 0 }, function(at)
			begin(body, giant, at, name, name)
		end)
		return
	end
	if chosen.Turn == 0 then
		begin(body, giant, now, chosen.Name, chosen.Clip)
		return
	end
	core.Turn(body, giant, now, chosen.Turn, function()
		choose(body, giant, now + turnSeconds(chosen.Turn), true)
	end)
end

function Molten.Choose(body: Types.TBody, giant: Types.TGiant, now: number)
	-- The console's Overload, its prisms thrown: no line of his calls for it.
	if (giant.State :: TState).IsFilled then
		Molten.Answer(body, giant, now)
		return
	end
	choose(body, giant, now, false)
end

-- The console's: a clip of his by its name (`release` is an Overload nobody ends).
function Molten.Force(body: Types.TBody, giant: Types.TGiant, now: number, name: string): boolean
	if name == "prisms" or name == "prisms4" or name == "prisms5" then
		throw(body, giant, now, if name == "prisms" then 3 elseif name == "prisms4" then 4 else 5)
		return true
	end
	if name == "meltdown" then
		meltdown(body, giant, now)
		return true
	end
	if name == "lighthousel" or name == "lighthouser" then
		lighthouse(body, giant, now, if name == "lighthousel" then 1 else -1)
		return true
	end
	if name == "stagger" then
		fall(body, giant, now)
		return true
	end
	if name == "overloadin" or name == "overload" or name == "release" then
		-- One more than his lines: his next is still his own.
		giant.Lines -= 1
		Molten.Answer(body, giant, now)
		return true
	end
	for _, clip in RAYS do
		if string.lower(clip) ~= name then continue end
		ray(body, giant, now, clip)
		return true
	end
	for _, clip in HAMMERS do
		if string.lower(clip) ~= name then continue end
		hammer(body, giant, now, clip)
		return true
	end

	return false
end

-- ============================== His frame ==============================

function Molten.Step(body: Types.TBody, giant: Types.TGiant, now: number)
	local state: TState = giant.State
	Gaps.Step(state.Gaps, giant, field)
	if state.Beam then stepBeam(body, giant, state.Beam, now) end
	if state.Turns then stepTurns(body, giant, state.Turns, now) end
	if #state.Rings > 0 then stepRings(body, giant, now) end
end

function Molten.Tell(body: Types.TBody, giant: Types.TGiant, now: number, player: Player)
	local state: TState = giant.State
	if state.Beam then tellLegs(body, state.Beam, now, player) end
	local turns = state.Turns
	if turns then
		local yaw, side = math.rad(turns.Facing), if turns.Way > 0 then 1 else 2
		local seconds = turns.StartedAt + LIGHTHOUSE.Light - now
		tools.TellMove(player, body, EBossMoves.LightTurns, side, giant.Root, giant.Root, yaw, seconds)
	end
	for _, ring in state.Rings do
		tellRing(body, giant, ring, now, player)
	end
end

function Molten.Clear(_: Types.TBody, giant: Types.TGiant)
	local state: TState = giant.State
	Escape.Solids({}, 0)
	state.Beam, state.Turns, state.Overload = nil, nil, nil
	table.clear(state.Rings)
	for _, prism in state.Prisms do
		Wall.Free(prism.Wall)
		core.TakePart(prism.Entity)
	end
	table.clear(state.Prisms)
end

return Molten
