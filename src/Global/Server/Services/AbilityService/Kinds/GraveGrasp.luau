-- The Grasp of the Grave: one giant skeletal hand claws out of the floor ahead of its caster, slides on upright and
-- steers its palm onto the nearest boss in reach, else the crowd it would hit most of soonest, and topples palm first
-- as it slides on (one motion, its way held): one blow on the palm's reach, the survivors thrown up. What its forearm
-- ploughs through on the way is hurt once and shoved aside. What the palm kills is pulled under and leaves a pile of
-- bones (the Corpses leaf). It turns only as it slides (LichCore.GraspSteer), so a crowd nearer than its palm lands
-- (round its caster's feet, as most are) is ploughed past and come back round onto.
-- One hand a caster; it goes with its caster. Its times and sizes are LichCore.Grasp's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local Corpses = require(script.Parent.Parent.Corpses)
local Doomed = require(script.Parent.Parent.Doomed)
local Field = require(script.Parent.Parent.Field)
local LichCore = require(ReplicatedStorage.GlobalShared.Core.LichCore)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local GraspTune = LichCore.Grasp

local Tune = table.freeze({
	SYNCS_PER_SECOND = 10,
	FLOOR_LOOK_UP = 4,
	-- The hand leaves the crowd it is headed for only for one this many times better, so it does not flick between two.
	STAY_MARGIN = 1.3,
	-- It weighs at most this many crowds a look, each at least its reach from the others, by sliding to them in steps
	-- of this many seconds.
	TRIES = 6,
	TRY_STEP = 0.05,
	-- A crowd counts at least this share of its bodies however late it could be reached.
	LATE_LEAST = 0.25,
	-- At most this many bodies are counted for crowds a look.
	COUNTED_MOST = 64,
	-- The widest body's half width: the spatial hash keeps a body by its middle.
	MAX_BODY_RADIUS = 4,
	-- With nothing in reach it slides this long, then comes down where it is.
	IDLE_SECONDS = 0.7,
})

type THand = {
	Player: Player,
	CharacterEntity: jecs.Entity<any>,
	InstanceId: number,
	Ability: TData.TAbility,
	Size: number,
	-- The elbow's hole on the floor and the flat way the palm looks.
	At: Vector3,
	Way: Vector3,
	-- The field's clock it starts to slide, and next looks for what to come down on.
	TravelAt: number,
	NextLookAt: number,
	Prey: Vector3?,
	-- How far the palm would land from its prey a step ago.
	LastOff: number,
	-- Coming down: when it started to and from where at what speed, when the palm lands and where its middle does,
	-- then when the hand is gone.
	FallAt: number,
	FallFrom: Vector3,
	FallSpeed: number,
	LandsAt: number?,
	Palm: Vector3,
	HasLanded: boolean,
	GoneAt: number,
	-- What its forearm has ploughed through.
	Ploughed: { [Types.TBody]: true },
}

local GraveGrasp = {}

local hands: { [Player]: THand } = {}
local syncAccumulator = 0

-- Scratch, reused so a look or a blow allocates nothing.
local candidates: { Types.TBody } = {}
local counted: { Types.TBody } = {}
local struck: { Types.TBody } = {}
local struckFeet: { vector } = {}
local survivors: { Types.TBody } = {}
local wasMarked: { [Types.TBody]: true } = {}
local piles: { vector } = {}
local crowdPositions: { vector } = {}
local ploughLeft: { Types.TBody } = {}
local ploughRight: { Types.TBody } = {}
local crowdSizes: { number } = {}
local order: { number } = {}
local triedAt: { vector } = {}

local function onFloor(point: Vector3): Vector3
	local floorY = Field.Get().FloorY(point.X, point.Z, point.Y + Tune.FLOOR_LOOK_UP)
	return if floorY then Vector3.new(point.X, floorY, point.Z) else point
end

local function feetOf(characterEntity: jecs.Entity<any>, root: BasePart): Vector3
	local humanoid = World:get(characterEntity, Components.Humanoid)
	local position = root.Position
	local hipsY = if humanoid then getCharacterFeet(root, humanoid, 0).y else position.Y
	return onFloor(Vector3.new(position.X, hipsY, position.Z))
end

local function flatDistance2(a: vector, b: vector): number
	local dx, dz = a.x - b.x, a.z - b.z
	return dx * dx + dz * dz
end

local function crowdAt(position: vector, radius: number): number
	return #Field.Get().Bodies(Vector3.new(position.x, position.y, position.z), radius, counted)
end

-- How far ahead of a hand's hole its palm lands if it starts to topple now (at `pace` of its speed; all of it when
-- nil), with what it slides on as it falls.
local function reachOf(hand: THand, pace: number?): number
	return LichCore.Grasp.PALM_AHEAD * hand.Size + LichCore.GraspGlide((hand.Ability.Speed or 0) * (pace or 1))
end

-- How many seconds `hand` takes to be over `prey` from where it is (nil: not before its time is up), and how much
-- that is worth for a crowd of `count`.
local function weigh(hand: THand, prey: Vector3, count: number, seconds: number): (number?, number)
	local ability = hand.Ability
	local time = LichCore.GraspReach(
		hand.At,
		hand.Way,
		prey,
		reachOf(hand),
		ability.Speed or 0,
		GraspTune.TURN_DEG,
		hand.Size,
		ability.Radius,
		seconds,
		Tune.TRY_STEP
	)
	if not time then return nil, 0 end
	return time, count * math.max(1 - GraspTune.LATE * time, Tune.LATE_LEAST)
end

-- The middle of the bodies within `radius` of `centre` among the first `count` of crowdPositions.
local function middleOf(centre: vector, radius: number, count: number): Vector3
	local sum, found = vector.zero, 0
	local radius2 = radius * radius
	for index = 1, count do
		local position = crowdPositions[index]
		if flatDistance2(position, centre) > radius2 then continue end
		sum += position
		found += 1
	end
	local middle = if found > 0 then sum / found else centre
	return Vector3.new(middle.x, middle.y, middle.z)
end

-- What the hand comes down on among the bodies within its caster's reach: the boss nearest the hand it can reach, else
-- the crowd worth most (the bodies its palm would hit, less the later it could be over them), the one it is headed
-- for unless another is clearly better. nil with nothing in reach.
local function findPrey(hand: THand, origin: Vector3, seconds: number): Vector3?
	local field = Field.Get()
	local ability = hand.Ability
	local here = vector.create(hand.At.X, hand.At.Y, hand.At.Z)
	local boss: vector? = nil
	local bossDistance2 = math.huge
	local count = 0

	local shelter = if domes.IsAny() then domes.Around(origin) else nil
	field.Bodies(origin, ability.Range, candidates)
	for _, body in candidates do
		local position = field.Feet(body)
		if not position or not field.IsLiving(body) then continue end
		if shelter and not domes.Holds(shelter, position) then continue end
		if field.IsBoss(body) then
			local distance2 = flatDistance2(position, here)
			if distance2 < bossDistance2 then
				boss, bossDistance2 = position, distance2
			end
		end
		if count >= Tune.COUNTED_MOST then continue end
		count += 1
		crowdPositions[count] = position
		crowdSizes[count] = crowdAt(position, ability.Radius)
	end

	if boss then
		local at = Vector3.new(boss.x, boss.y, boss.z)
		if weigh(hand, at, 1, seconds) then return at end
	end
	if count == 0 then return nil end

	-- The biggest crowds first, each one's middle at least a reach from those already tried.
	table.clear(order)
	for index = 1, count do
		order[index] = index
	end
	table.sort(order, function(a, b)
		return crowdSizes[a] > crowdSizes[b]
	end)

	local best: Vector3? = nil
	local bestWorth = -1
	local tried = 0
	local radius2 = ability.Radius * ability.Radius
	table.clear(triedAt)
	for _, index in order do
		if tried >= Tune.TRIES then break end
		local centre = crowdPositions[index]
		local isNear = false
		for _, other in triedAt do
			if flatDistance2(other, centre) < radius2 then
				isNear = true
				break
			end
		end
		if isNear then continue end
		tried += 1
		triedAt[tried] = centre
		local middle = middleOf(centre, ability.Radius, count)
		local _, worth = weigh(hand, middle, crowdSizes[index], seconds)
		if worth > bestWorth then
			best, bestWorth = middle, worth
		end
	end

	local prey = hand.Prey
	if prey then
		local _, worth = weigh(hand, prey, crowdAt(vector.create(prey.X, prey.Y, prey.Z), ability.Radius), seconds)
		if worth > 0 and bestWorth <= worth * Tune.STAY_MARGIN then return prey end
	end
	-- Nothing it can be over in time: the biggest crowd, to come down as near it as it gets.
	if bestWorth <= 0 then
		local first = crowdPositions[order[1]]
		return middleOf(first, ability.Radius, count)
	end
	return best
end

local function drop(hand: THand)
	hands[hand.Player] = nil
	ServerNetworkAbilities.GraspGone.FireAll(hand.InstanceId)
end

-- The hand starts down, sliding on at `pace` of its speed as it topples: its palm lands FALL from now where its
-- reach and that slide put it.
local function bringDown(hand: THand, now: number, pace: number)
	local seconds = GraspTune.FALL
	local landsAt = now + seconds
	hand.FallAt = now
	hand.FallFrom = hand.At
	hand.FallSpeed = (hand.Ability.Speed or 0) * pace
	hand.LandsAt = landsAt
	hand.Palm = onFloor(hand.At + hand.Way * reachOf(hand, pace) + Vector3.yAxis * 2)
	hand.GoneAt = landsAt + GraspTune.LIE + GraspTune.SINK
	ServerNetworkAbilities.GraspSlammed.FireAll(
		hand.InstanceId,
		hand.At,
		hand.Way,
		hand.Palm,
		hand.Ability.Radius,
		seconds
	)
end

-- What the forearm ploughs through at its hole: hurt once, and shoved off its way to the side each stood on.
local function plough(hand: THand)
	local field = Field.Get()
	local at, way = hand.At, hand.Way
	local reach = GraspTune.PLOUGH_REACH * hand.Size
	local side = Vector3.new(-way.Z, 0, way.X)

	table.clear(struck)
	table.clear(ploughLeft)
	table.clear(ploughRight)
	field.Bodies(at, reach + Tune.MAX_BODY_RADIUS, candidates, true)
	for _, body in candidates do
		if hand.Ploughed[body] then continue end
		local position = field.Feet(body)
		local aim = field.Shape(body)
		if not position or not aim or not field.IsLiving(body) then continue end
		if math.abs(position.y - at.Y) > GraspTune.HEIGHT then continue end
		local dx, dz = position.x - at.X, position.z - at.Z
		local near = reach + aim.z
		if dx * dx + dz * dz > near * near then continue end
		hand.Ploughed[body] = true
		struck[#struck + 1] = body
		if dx * side.X + dz * side.Z >= 0 then
			ploughRight[#ploughRight + 1] = body
		else
			ploughLeft[#ploughLeft + 1] = body
		end
	end
	if #struck == 0 then return end

	Corpses.Grasped(struck, field.Clock())
	field.Damage(hand.CharacterEntity, struck, (hand.Ability.Damage or 0) * GraspTune.PLOUGH)
	if #ploughRight > 0 then field.Push(ploughRight, side, GraspTune.SHOVE) end
	if #ploughLeft > 0 then field.Push(ploughLeft, -side, GraspTune.SHOVE) end
end

-- The palm lands: one blow on everything in its reach. What it kills is pulled under and leaves a pile of bones (the
-- first PILES_MOST of them; the rest are bodies like any), and what it does not is thrown up.
local function land(hand: THand, now: number)
	local field = Field.Get()
	local palm = hand.Palm
	local reach = hand.Ability.Radius + GraspTune.GRACE

	table.clear(struck)
	table.clear(struckFeet)
	field.Bodies(palm, reach + Tune.MAX_BODY_RADIUS, candidates)
	for _, body in candidates do
		local position = field.Feet(body)
		local aim = field.Shape(body)
		if not position or not aim or not field.IsLiving(body) then continue end
		if math.abs(position.y - palm.Y) > GraspTune.HEIGHT then continue end
		local dx, dz = position.x - palm.X, position.z - palm.Z
		local near = reach + aim.z
		if dx * dx + dz * dz > near * near then continue end
		struck[#struck + 1] = body
		struckFeet[#struckFeet + 1] = position
	end
	if #struck == 0 then return end

	-- A marked body's bones are its mark's to lay (two for a Grasp's kill: the Doom passive), not this blow's.
	table.clear(wasMarked)
	for _, body in struck do
		if Doomed.IsMarked(body) then wasMarked[body] = true end
	end
	Corpses.Grasped(struck, now)
	field.Damage(hand.CharacterEntity, struck, hand.Ability.Damage or 0)

	table.clear(survivors)
	table.clear(piles)
	for index, body in struck do
		if field.IsLiving(body) then
			survivors[#survivors + 1] = body
		elseif #piles < GraspTune.PILES_MOST and not wasMarked[body] then
			piles[#piles + 1] = struckFeet[index]
		end
	end

	Corpses.Lay(piles, Corpses.GRASP, LichCore.Lance.PILE_SPIKES, GraspTune.PILE_SECONDS, now)
	if #survivors > 0 then field.Toss(survivors, GraspTune.TOSS) end
end

-- Sliding: it steers as it goes onto what it is to come down on (LichCore.GraspSteer) and comes down once its palm
-- would land on it.
local function travel(hand: THand, root: BasePart, now: number, dt: number)
	local ability = hand.Ability
	local travelled = now - hand.TravelAt
	if now >= hand.NextLookAt then
		hand.NextLookAt = now + GraspTune.LOOK
		local prey = findPrey(hand, root.Position, math.max(ability.Duration - travelled, 0))
		if prey ~= hand.Prey then
			hand.LastOff = if prey then LichCore.GraspOff(hand.At, hand.Way, prey, reachOf(hand)) else math.huge
		end
		hand.Prey = prey
	end

	local prey = hand.Prey
	local pace = LichCore.GraspPace(travelled)
	local speed = (ability.Speed or 0) * pace
	local reach = reachOf(hand, pace)
	local at, way = LichCore.GraspSteer(hand.At, hand.Way, prey, reach, speed * dt, math.rad(GraspTune.TURN_DEG) * dt)
	local shelter = if domes.IsAny() then domes.Around(root.Position) else nil
	if shelter and not domes.Holds(shelter, at) then
		hand.At = onFloor(domes.ClipTo(shelter, hand.At, at, 0.5) :: any + Vector3.yAxis)
		hand.Way = way
		bringDown(hand, now, 0)
		return
	end
	hand.At = onFloor(at + Vector3.yAxis)
	hand.Way = way
	plough(hand)
	if not prey then
		if travelled >= Tune.IDLE_SECONDS then bringDown(hand, now, pace) end
		return
	end

	local off = LichCore.GraspOff(hand.At, hand.Way, prey, reach)
	local isOver = travelled >= GraspTune.TRAVEL_LEAST
		and LichCore.GraspIsOver(off, hand.LastOff, hand.Size, ability.Radius)
	hand.LastOff = off
	if isOver or travelled >= ability.Duration then bringDown(hand, now, pace) end
end

function GraveGrasp.Cast(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3)
	local now = Field.Get().Clock()
	local feet = feetOf(caster.CharacterEntity, caster.Root)
	local look = caster.Root.CFrame.LookVector
	local toAim = Vector3.new(aimPoint.X - feet.X, 0, aimPoint.Z - feet.Z)
	local flat = if toAim.Magnitude > 0.5 then toAim else Vector3.new(look.X, 0, look.Z)
	local way = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
	local size = LichCore.HandSize(ability)
	local at = onFloor(feet + way * (GraspTune.FROM * size) + Vector3.yAxis)
	hands[caster.Player] = {
		Player = caster.Player,
		CharacterEntity = caster.CharacterEntity,
		InstanceId = caster.InstanceId,
		Ability = ability,
		Size = size,
		At = at,
		Way = way,
		TravelAt = now + GraspTune.BURST,
		NextLookAt = 0,
		Prey = nil,
		LastOff = math.huge,
		FallAt = 0,
		FallFrom = at,
		FallSpeed = 0,
		LandsAt = nil,
		Palm = at,
		HasLanded = false,
		GoneAt = math.huge,
		Ploughed = {},
	}
	ServerNetworkAbilities.GraspBurst.FireAll(caster.InstanceId, at, way, size)
end

function GraveGrasp.Step(now: number, dt: number, realDt: number)
	local field = Field.Get()
	for _, hand in hands do
		local root = field.Root(hand.CharacterEntity)
		local landsAt = hand.LandsAt
		if landsAt then
			-- Already coming down, it slides on and the blow is dealt whatever becomes of its caster.
			if not hand.HasLanded then
				local share = (now - hand.FallAt) / GraspTune.FALL
				local slid = LichCore.GraspGlide(hand.FallSpeed) * LichCore.GraspFallShare(share)
				hand.At = onFloor(hand.FallFrom + hand.Way * slid + Vector3.yAxis)
				plough(hand)
			end
			if not hand.HasLanded and now >= landsAt then
				hand.HasLanded = true
				land(hand, now)
			end
			if now >= hand.GoneAt then hands[hand.Player] = nil end
		elseif not root then
			drop(hand)
		elseif now >= hand.TravelAt then
			travel(hand, root, now, dt)
		end
	end

	syncAccumulator += realDt
	if syncAccumulator < 1 / Tune.SYNCS_PER_SECOND then return end
	syncAccumulator = 0
	for _, hand in hands do
		if hand.LandsAt or now < hand.TravelAt then continue end
		ServerNetworkAbilities.GraspMoved.FireAll(hand.InstanceId, hand.At, hand.Way)
	end
end

function GraveGrasp.IsOut(player: Player): boolean
	return hands[player] ~= nil
end

function GraveGrasp.Clear()
	for _, hand in hands do
		drop(hand)
	end
end

function GraveGrasp.PlayerLeft(player: Player)
	local hand = hands[player]
	if hand then drop(hand) end
end

return GraveGrasp :: Types.TKind
