-- Doomsday: storm clouds, then two giant skeletons claw out of the floor either side of their Lich and, once up, hunt
-- on their own: each floats to the thickest crowd near its Lich that no other guard has and strikes it, a swing left,
-- a swing right, a slam, for the ability's time, never floating into another guard. The Lich fires a wide ray out to
-- the first wall and steers it while it burns (its client says where they aim): its far part bends after its near
-- part, and it hurts and Dooms everything it crosses (the Doomed leaf). At the end the guards fall into piles of bones
-- one after another, the others hunting and striking on until their turn (the Corpses leaf). Corpse Lance is free
-- and all but without a cooldown meanwhile (the Empower leaf, for that kind alone). Its times, the blows' reaches and
-- the guards' size are LichCore's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local Corpses = require(script.Parent.Parent.Corpses)
local Doomed = require(script.Parent.Parent.Doomed)
local Empower = require(script.Parent.Parent.Empower)
local Field = require(script.Parent.Parent.Field)
local LichCore = require(ReplicatedStorage.GlobalShared.Core.LichCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local DoomTune = LichCore.Doomsday
local BLOWS = LichCore.BLOWS

local Tune = table.freeze({
	FLOOR_LOOK_UP = 4,
	-- The widest body's half width: the spatial hash keeps a body by its middle.
	MAX_BODY_RADIUS = 4,
	-- A guard glides at most this far off its spot to put a blow on a crowd (at the size drawn), and weighs up at
	-- most this many bodies, each by the others within CLUMP of it.
	LEASH = 6,
	WEIGHED = 48,
	CLUMP = 6,
	-- Hunting: every LOOK seconds a guard picks the thickest crowd within HUNT of its Lich (a stud further off counts
	-- FAR_COST of a body less; one within SHARED_REACH of what another guard hunts or of where it floats counts SHARED
	-- of itself, and one nearer another guard than NEARER of its own way to it counts NEARER_SHARE: two guards go for
	-- one crowd only when there is no other; the one it hunts already counts STAY times, so it does not swap back and
	-- forth). It floats there gathering speed at ACCEL to SPEED studs a second and braking at BRAKE onto it, turning
	-- at most TURN_DEG a second, and strikes once the crowd is within STRIKE of it. With nothing to hunt it goes back
	-- beside its Lich (POST studs off), and never goes further from them than HOME. No guard comes within APART of
	-- another (any Lich's): it is eased off at SEPARATE studs a second, and a blow is never placed nearer.
	LOOK = 0.25,
	HUNT = 60,
	FAR_COST = 0.04,
	SHARED = 0.2,
	SHARED_REACH = 20,
	NEARER = 0.7,
	NEARER_SHARE = 0.6,
	STAY = 1.25,
	SPEED = 20,
	ACCEL = 26,
	BRAKE = 34,
	TURN_DEG = 160,
	STRIKE = 14,
	HOME = 75,
	APART = 17,
	SEPARATE = 24,
	-- While its Lich's ray burns a guard keeps RAY_CLEAR studs off its sides (eased off as from a guard: it never
	-- stands in the spell, between its Lich and what the ray burns) and leaves what the ray burns to it (SHARED).
	RAY_CLEAR = 8,
	-- Where the guards are is told this often.
	MOVES_PER_SECOND = 10,
	-- Corpse Lance comes back this soon meanwhile, when the ability's data names no time.
	LANCE_SECONDS = 0.6,
	-- The curse the ray lays on its line (DebuffsCore's stacks).
	RAY_STACKS = 6,
	-- The ray is dealt this often while it burns, tested against this many pieces of its bent line; where it runs is
	-- told this often.
	RAY_DEAL_EVERY = 0.05,
	RAY_PIECES = 10,
	RAY_SENDS_PER_SECOND = 15,
	-- The Lich is unhurt from the cast through the charge and this far into the ray (Field.Shield): dying with the
	-- ultimate in hand, or as its ray comes out, throws away all it was saved up for.
	RAY_SHIELD = 1,
})

type TGuard = {
	Index: number,
	-- The flat way it rose to from its Lich; where it floats on the floor now and the way it faces.
	Post: Vector3,
	At: Vector3,
	Way: Vector3,
	-- What it is floating to (nil: nothing yet), when it looks again, how fast it floats now, and the field's clock it
	-- is up and free to hunt.
	Hunt: Vector3?,
	NextLookAt: number,
	Speed: number,
	GoesAt: number,
	-- The field's clock it may next start a blow.
	ReadyAt: number,
	-- The blows it has started: which one comes next (a swing left, a swing right, a slam, each guard from its own).
	Turn: number,
	-- The blow in hand: when it lands, when the next may start, where the guard floats for it and whether it is dealt.
	Blow: LichCore.TBlow?,
	LandsAt: number,
	ChainAt: number,
	Spot: Vector3,
	IsDealt: boolean,
	-- The field's clock it starts to die once free of its blow (the end for the first, unknown for the others until
	-- the one before has started), when it did (nil: alive), and whether its pile is laid.
	DiesAt: number,
	DiedAt: number?,
	IsLaid: boolean,
}

type TDoom = {
	Player: Player,
	CharacterEntity: jecs.Entity<any>,
	InstanceId: number,
	Ability: TData.TAbility,
	CastAt: number,
	Guards: { TGuard },
	-- The ray: when it was fired (nil until then), where it starts (the Lich's feet raised to it), the flat ways of its
	-- near and far parts and of its Lich's aim, how fast its near part turns (LichCore.RaySteer), how far each part
	-- runs, the bodies it has been dealt to, and when it was last dealt and told.
	RayAt: number?,
	RayFrom: Vector3,
	RayWay: Vector3,
	RaySpin: number,
	RayFar: Vector3,
	RayAim: Vector3,
	RayNear: number,
	RayFarLength: number,
	RayStruck: { [Types.TBody]: true },
	RayDealtAt: number,
	RaySentAt: number,
	-- The guards strike until this, then die one after another (TGuard.DiesAt), `Laid` of their piles so far.
	EndsAt: number,
	IsEnding: boolean,
	Laid: number,
	Feet: Vector3,
	MovedAt: number,
}

local Doomsday = {}

local dooms: { [Player]: TDoom } = {}

-- Scratch, reused so a look or a blow allocates nothing.
local candidates: { Types.TBody } = {}
local weighed: { Types.TBody } = {}
local weighedFeet: { vector } = {}
local weights: { number } = {}
local struck: { Types.TBody } = {}
local places: { vector } = {}
-- Every guard standing this step, any Lich's: none floats into another.
local everyGuard: { TGuard } = {}
local rayPoints: { Vector3 } = table.create(Tune.RAY_PIECES + 1)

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

local function flat(vector: Vector3, fallback: Vector3): Vector3
	local flatVector = Vector3.new(vector.X, 0, vector.Z)
	return if flatVector.Magnitude > 1e-3 then flatVector.Unit else fallback
end

-- How many guards stand in the place now.
local function standing(): number
	local count = 0
	for _, doom in dooms do
		count += #doom.Guards
	end
	return count
end

-- Its time is over: the guards die one after another (TGuard.DiesAt), the others striking on meanwhile, and it is
-- gone once every pile is laid (layPiles).
local function finish(doom: TDoom)
	doom.IsEnding = true
	Empower.Set(doom.Player, nil)
	ServerNetworkAbilities.DoomsdayEnded.FireAll(doom.InstanceId, true)
end

-- Gone at once, the guards with no piles: their Lich down, or a new run.
local function drop(doom: TDoom)
	Empower.Set(doom.Player, nil)
	ServerNetworkAbilities.DoomsdayEnded.FireAll(doom.InstanceId, false)
	dooms[doom.Player] = nil
end

-- ================================================================ The ray

-- How far the ray's near and far parts run before a wall, from its start along its ways now.
local function measureRay(doom: TDoom)
	local field = Field.Get()
	local nearMost = DoomTune.RAY_LENGTH * DoomTune.RAY_SPLIT
	local _, near = field.Sight(doom.RayFrom, doom.RayWay * nearMost)
	doom.RayNear = near
	if near < nearMost - 0.5 then
		doom.RayFarLength = 0
		return
	end
	local _, far = field.Sight(doom.RayFrom + doom.RayWay * near, doom.RayFar * (DoomTune.RAY_LENGTH - near))
	doom.RayFarLength = far
end

-- The ray on everything standing in it that it has not been dealt to yet: one blow, and all of it Doomed until the
-- guards fall. It is tested against its bent line in pieces, from RAY_FROM out.
local function dealRay(doom: TDoom, now: number)
	local field = Field.Get()
	local ability = doom.Ability
	local from, way, farWay = doom.RayFrom, doom.RayWay, doom.RayFar
	local near, far = doom.RayNear, doom.RayFarLength
	local length = near + far
	if length <= DoomTune.RAY_FROM then return end
	for index = 0, Tune.RAY_PIECES do
		rayPoints[index + 1] = LichCore.RayPoint(from, way, farWay, near, far, index / Tune.RAY_PIECES)
	end
	local middle = rayPoints[math.floor(Tune.RAY_PIECES / 2) + 1]
	local bound = length / 2 + ability.Radius + DoomTune.RAY_GRACE + Tune.MAX_BODY_RADIUS

	table.clear(struck)
	field.Bodies(middle, bound, candidates, true)
	for _, body in candidates do
		if doom.RayStruck[body] then continue end
		local position = field.Feet(body)
		local aim = field.Shape(body)
		if not position or not aim or not field.IsLiving(body) then continue end
		if math.abs(position.y - from.Y + DoomTune.RAY_UP) > DoomTune.RAY_HEIGHT then continue end
		local reach = ability.Radius + DoomTune.RAY_GRACE + aim.z
		local isIn = false
		local along = 0
		for index = 1, Tune.RAY_PIECES do
			local a, b = rayPoints[index], rayPoints[index + 1]
			local piece = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
			local pieceLength = piece.Magnitude
			if pieceLength < 1e-3 then continue end
			local dx, dz = position.x - a.X, position.z - a.Z
			local t = math.clamp((dx * piece.X + dz * piece.Z) / (pieceLength * pieceLength), 0, 1)
			local ox, oz = dx - piece.X * t, dz - piece.Z * t
			if ox * ox + oz * oz <= reach * reach and along + pieceLength * t >= DoomTune.RAY_FROM - reach then
				isIn = true
				break
			end
			along += pieceLength
		end
		if not isIn then continue end
		doom.RayStruck[body] = true
		struck[#struck + 1] = body
	end
	if #struck == 0 then return end

	field.Damage(doom.CharacterEntity, struck, ability.Damage or 0)

	local ids = table.create(#struck)
	local seconds = math.max(doom.EndsAt - now, 1)
	for index = #struck, 1, -1 do
		local body = struck[index]
		if not field.IsLiving(body) then
			struck[index] = struck[#struck]
			struck[#struck] = nil
			continue
		end
		ids[#ids + 1] = field.Id(body) or 0
	end
	if #struck == 0 then return end

	Doomed.Add(struck, now + seconds)
	field.Curse(struck, Tune.RAY_STACKS, seconds)
	ServerNetworkAbilities.DoomedLine.FireAll(doom.InstanceId, ids, seconds)
end

local function sendRay(doom: TDoom, now: number)
	doom.RaySentAt = now
	ServerNetworkAbilities.DoomsdayRaySteered.FireAll(
		doom.InstanceId,
		doom.RayFrom,
		doom.RayWay,
		doom.RayFar,
		doom.RayNear,
		doom.RayFarLength
	)
end

-- The ray is fired from `root` toward `toward` (a point; nil for the way the body faces): level, out to the first
-- wall in its way.
local function fireRay(doom: TDoom, root: BasePart, toward: Vector3?, now: number)
	local feet = feetOf(doom.CharacterEntity, root)
	local way = flat(root.CFrame.LookVector, Vector3.zAxis)
	if toward then way = flat(toward - feet, way) end

	doom.RayAt = now
	doom.RayFrom = feet + Vector3.yAxis * DoomTune.RAY_UP
	doom.RayWay, doom.RayFar, doom.RayAim = way, way, way
	measureRay(doom)
	ServerNetworkAbilities.DoomsdayRay.FireAll(
		doom.InstanceId,
		feet,
		way,
		doom.RayNear + doom.RayFarLength,
		doom.Ability.Radius
	)
	sendRay(doom, now)
	doom.RayDealtAt = now
	dealRay(doom, now)

	Field.Get().Shield(doom.CharacterEntity, Tune.RAY_SHIELD)
end

-- The ray burning: it follows its Lich's feet, its near part turns onto their aim, its far part after the near one.
local function stepRay(doom: TDoom, root: BasePart, now: number, dt: number)
	doom.RayFrom = feetOf(doom.CharacterEntity, root) + Vector3.yAxis * DoomTune.RAY_UP
	doom.RayWay, doom.RaySpin = LichCore.RaySteer(doom.RayWay, doom.RaySpin, doom.RayAim, dt)
	local way, far = doom.RayWay, doom.RayFar
	local behind = math.abs(math.atan2(far.Z * way.X - far.X * way.Z, far.X * way.X + far.Z * way.Z))
	doom.RayFar = LichCore.TurnFlat(far, way, behind * (1 - math.exp(-DoomTune.RAY_BEND * dt)))
	measureRay(doom)

	local rayAt = doom.RayAt :: number
	if now - doom.RayDealtAt >= Tune.RAY_DEAL_EVERY and now < rayAt + DoomTune.RAY_SECONDS - DoomTune.RAY_COLLAPSE then
		doom.RayDealtAt = now
		dealRay(doom, now)
	end
	if now - doom.RaySentAt >= 1 / Tune.RAY_SENDS_PER_SECOND then sendRay(doom, now) end
end

-- ================================================================ The guards

-- The nearest point to `at` across the floor on the piece from `a` to `b`.
local function nearestOn(at: Vector3 | vector, a: Vector3, b: Vector3): Vector3
	local piece = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local length2 = piece:Dot(piece)
	if length2 < 1e-6 then return a end
	local t = math.clamp(((at.X - a.X) * piece.X + (at.Z - a.Z) * piece.Z) / length2, 0, 1)
	return a + piece * t
end

-- How far `at` is across the floor from `doom`'s ray while it burns (its near part and its far part as two straight
-- pieces), and the nearest point of it; math.huge when it is not burning.
local function offRay(doom: TDoom, at: Vector3 | vector, now: number): (number, Vector3)
	local rayAt = doom.RayAt
	if not rayAt or now > rayAt + DoomTune.RAY_SECONDS then return math.huge, doom.RayFrom end
	local from = doom.RayFrom
	local corner = from + doom.RayWay * doom.RayNear
	local stop = corner + doom.RayFar * doom.RayFarLength
	local near = nearestOn(at, from, corner)
	local far = nearestOn(at, corner, stop)
	local nearOff = Vector3.new(at.X - near.X, 0, at.Z - near.Z).Magnitude
	local farOff = Vector3.new(at.X - far.X, 0, at.Z - far.Z).Magnitude
	if nearOff <= farOff then return nearOff, near end
	return farOff, far
end

-- Whether `a` and `b` are within `reach` of each other across the floor.
local function isNear(a: Vector3 | vector, b: Vector3, reach: number): boolean
	local dx, dz = a.X - b.X, a.Z - b.Z
	return dx * dx + dz * dz <= reach * reach
end

-- The body with the most others round it among those within `reach` of `centre` (a Doomed one counting for more), for
-- `guard` to hunt: worth that less FAR_COST a stud from it, and less where another guard hunts, floats or is nearer,
-- or where its Lich's ray burns (Tune's SHARED, NEARER). nil with none.
local function thickest(doom: TDoom, centre: Vector3, reach: number, guard: TGuard, now: number): vector?
	local field = Field.Get()
	local from = guard.At
	local count = 0

	table.clear(weighed)
	field.Bodies(centre, reach + Tune.MAX_BODY_RADIUS, candidates)
	for _, body in candidates do
		if count >= Tune.WEIGHED then break end
		local position = field.Feet(body)
		if not position or not field.IsLiving(body) then continue end
		if math.abs(position.y - centre.Y) > DoomTune.HEIGHT * 2 then continue end
		count += 1
		weighed[count] = body
		weighedFeet[count] = position
		weights[count] = if Doomed.Is(body, now) then DoomTune.DOOMED_WEIGHT else 1
	end
	if count == 0 then return nil end

	local best: vector? = nil
	local bestWorth = -math.huge
	local clump2 = Tune.CLUMP * Tune.CLUMP
	local hunting = guard.Hunt
	for index = 1, count do
		local here = weighedFeet[index]
		local weight = 0
		for other = 1, count do
			local there = weighedFeet[other]
			local dx, dz = there.x - here.x, there.z - here.z
			if dx * dx + dz * dz <= clump2 then
				weight += weights[other]
			end
		end
		local dx, dz = here.x - from.X, here.z - from.Z
		local distance = math.sqrt(dx * dx + dz * dz)
		for _, other in everyGuard do
			-- A dying guard shares no crowd: what stands round its fall is the living one's.
			if other == guard or other.DiedAt then continue end
			local otherHunt = other.Hunt
			if
				(otherHunt and isNear(here, otherHunt, Tune.SHARED_REACH)) or isNear(here, other.At, Tune.SHARED_REACH)
			then
				weight *= Tune.SHARED
			elseif isNear(here, other.At, distance * Tune.NEARER) then
				weight *= Tune.NEARER_SHARE
			end
		end
		if offRay(doom, here, now) <= doom.Ability.Radius then
			weight *= Tune.SHARED
		end
		if hunting and isNear(here, hunting, Tune.CLUMP) then
			weight *= Tune.STAY
		end
		local worth = weight - distance * Tune.FAR_COST
		if worth > bestWorth then
			best, bestWorth = here, worth
		end
	end
	return best
end

-- `at` eased out from every guard but `guard` it is within APART of, and out of its Lich's ray while it burns (to the
-- side `guard` stands), by at most `most` studs each.
local function keptApart(doom: TDoom, guard: TGuard, at: Vector3, most: number, now: number): Vector3
	local kept = at
	local keep = doom.Ability.Radius + Tune.RAY_CLEAR
	local off, nearest = offRay(doom, kept, now)
	if off < keep then
		local out = Vector3.new(kept.X - nearest.X, 0, kept.Z - nearest.Z)
		if out.Magnitude < 1e-3 then
			local side = Vector3.new(-doom.RayWay.Z, 0, doom.RayWay.X)
			out = if side:Dot(guard.At - doom.RayFrom) >= 0 then side else -side
		end
		kept += out.Unit * math.min(keep - off, most)
	end
	for _, other in everyGuard do
		if other == guard then continue end
		local away = Vector3.new(kept.X - other.At.X, 0, kept.Z - other.At.Z)
		local distance = away.Magnitude
		if distance >= Tune.APART then continue end
		local out = if distance > 1e-3 then away / distance else Vector3.new(-guard.Way.Z, 0, guard.Way.X)
		kept += out * math.min(Tune.APART - distance, most)
	end
	return kept
end

-- Where guard `guard` floats and the way it faces for `blow` on the crowd round `target`: glided as far as it may.
local function placeBlow(
	doom: TDoom,
	guard: TGuard,
	target: vector,
	blow: LichCore.TBlow,
	now: number
): (Vector3, Vector3)
	local size = DoomTune.SIZE
	local at = guard.At
	local way = flat(Vector3.new(target.x - at.X, 0, target.z - at.Z), guard.Way)
	local wanted = Vector3.new(target.x, at.Y, target.z) - way * (blow.Ahead * size)
	local off = Vector3.new(wanted.X - at.X, 0, wanted.Z - at.Z)
	local leash = Tune.LEASH * size
	if off.Magnitude > leash then off = off.Unit * leash end
	-- Never into another guard: from where it is kept apart, it faces the crowd again.
	local spot = keptApart(doom, guard, at + off, Tune.APART, now)
	way = flat(Vector3.new(target.x - spot.X, 0, target.z - spot.Z), way)
	return onFloor(spot + Vector3.yAxis * 2), way
end

local function startBlow(doom: TDoom, guard: TGuard, target: vector, now: number)
	local blowId = guard.Turn % #BLOWS + 1
	local blow = BLOWS[blowId]
	local spot, way = placeBlow(doom, guard, target, blow, now)
	guard.Turn += 1
	guard.Blow = blow
	guard.Way = way
	guard.Spot = spot
	guard.At = spot
	guard.Speed = 0
	guard.LandsAt = now + blow.Impact
	guard.ChainAt = now + blow.Chain
	guard.IsDealt = false
	ServerNetworkAbilities.DoomsdayStruck.FireAll(doom.InstanceId, guard.Index, blowId, spot, way)
end

-- A guard's blow lands: one blow on everything under it, the survivors raked along a swing or thrown up by a slam.
local function dealBlow(doom: TDoom, guard: TGuard, blow: LichCore.TBlow)
	local field = Field.Get()
	local size = DoomTune.SIZE
	local spot, way = guard.Spot, guard.Way
	local reach = (blow.Ahead + (blow.HalfWide or blow.Side or 0) + (blow.Radius or blow.HalfDeep or 0)) * size

	table.clear(struck)
	field.Bodies(spot, reach + DoomTune.GRACE + Tune.MAX_BODY_RADIUS, candidates, true)
	for _, body in candidates do
		local position = field.Feet(body)
		local aim = field.Shape(body)
		if not position or not aim or not field.IsLiving(body) then continue end
		if math.abs(position.y - spot.Y) > DoomTune.HEIGHT then continue end
		local dx, dz = position.x - spot.X, position.z - spot.Z
		if not LichCore.IsUnderBlow(blow, size, dx, dz, aim.z, way.X, way.Z, DoomTune.GRACE) then continue end
		struck[#struck + 1] = body
	end
	if #struck == 0 then return end

	field.Damage(doom.CharacterEntity, struck, (doom.Ability.GuardDamage or 0) * blow.Share)
	if blow.Shove ~= 0 then
		local left = Vector3.new(way.Z, 0, -way.X)
		field.Push(struck, left * (if blow.Shove > 0 then 1 else -1), math.abs(blow.Shove) * size)
	end
	if blow.Toss > 0 then field.Toss(struck, blow.Toss) end
end

-- A guard free of a blow: it picks what to hunt now and then, strikes it once near, else floats on toward it.
local function hunt(doom: TDoom, guard: TGuard, now: number, dt: number)
	if now >= guard.NextLookAt then
		guard.NextLookAt = now + Tune.LOOK
		local prey = thickest(doom, doom.Feet, Tune.HUNT, guard, now)
		guard.Hunt = if prey then Vector3.new(prey.x, prey.y, prey.z) else nil
	end

	local prey = guard.Hunt
	local home = onFloor(doom.Feet + guard.Post * DoomTune.POST + Vector3.yAxis * 2)
	local toward = prey or home
	local offset = Vector3.new(toward.X - guard.At.X, 0, toward.Z - guard.At.Z)
	local distance = offset.Magnitude
	if prey and distance <= Tune.STRIKE * DoomTune.SIZE and now >= guard.ReadyAt then
		startBlow(doom, guard, vector.create(prey.X, prey.Y, prey.Z), now)
		return
	end

	-- It floats on, gathering speed and braking onto what it hunts (short of it: its blows reach), never further from
	-- its Lich than HOME and never into another guard.
	local stop = if prey then Tune.STRIKE * DoomTune.SIZE * 0.8 else 1
	local left = math.max(distance - stop, 0)
	local wanted = math.min(Tune.SPEED, math.sqrt(2 * Tune.BRAKE * left))
	guard.Speed = math.min(wanted, guard.Speed + Tune.ACCEL * dt)
	if distance > 1e-3 then
		guard.Way = LichCore.TurnFlat(guard.Way, offset / distance, math.rad(Tune.TURN_DEG) * dt)
	end
	local nextAt = keptApart(doom, guard, guard.At + guard.Way * (guard.Speed * dt), Tune.SEPARATE * dt, now)
	local fromLich = Vector3.new(nextAt.X - doom.Feet.X, 0, nextAt.Z - doom.Feet.Z)
	if fromLich.Magnitude > Tune.HOME then nextAt = doom.Feet + fromLich.Unit * Tune.HOME end
	guard.At = onFloor(nextAt + Vector3.yAxis * 2)
end

-- `guard` starts to die where it floats: where its bones will lie is settled now, and the next guard's turn comes
-- END_STAGGER after it.
local function die(doom: TDoom, guard: TGuard, now: number)
	guard.DiedAt = now
	guard.Hunt = nil
	guard.Spot = onFloor(LichCore.GuardPile(guard.Index, guard.At, guard.Way) + Vector3.yAxis * 2)
	local after = doom.Guards[guard.Index + 1]
	if after then after.DiesAt = now + DoomTune.END_STAGGER end
	ServerNetworkAbilities.DoomsdayGuardDied.FireAll(doom.InstanceId, guard.Index, guard.At, guard.Way)
end

-- Each living guard from the moment its body is up (LichCore.GuardGoes): its blow in hand, or its death once that
-- blow is done and its turn has come, or the hunt. In order, so a death sets the next guard's turn the same step.
local function stepGuards(doom: TDoom, now: number, dt: number)
	for _, guard in doom.Guards do
		if guard.DiedAt then continue end
		local blow = guard.Blow
		if blow then
			if not guard.IsDealt and now >= guard.LandsAt then
				guard.IsDealt = true
				dealBlow(doom, guard, blow)
			end
			if now < guard.ChainAt then continue end
			guard.Blow = nil
			guard.ReadyAt = now + DoomTune.REST
		end
		if now >= guard.DiesAt then
			die(doom, guard, now)
			continue
		end
		if now < guard.GoesAt then continue end
		hunt(doom, guard, now, dt)
	end
end

-- Each dead guard's pile of bones, as its own fall's bones come down; the Doomsday gone with the last.
local function layPiles(doom: TDoom, now: number)
	local down = LichCore.GuardEnd().Down
	for _, guard in doom.Guards do
		local diedAt = guard.DiedAt
		if guard.IsLaid or not diedAt or now < diedAt + down then continue end
		guard.IsLaid = true
		doom.Laid += 1
		local spot = guard.Spot
		table.clear(places)
		places[1] = vector.create(spot.X, spot.Y, spot.Z)
		Corpses.Lay(places, Corpses.GUARD, LichCore.Lance.GUARD_PILE_SPIKES, DoomTune.PILE_SECONDS, now)
	end
	if doom.Laid >= #doom.Guards then dooms[doom.Player] = nil end
end

local function sendGuards(doom: TDoom, now: number)
	doom.MovedAt = now
	local ats = table.create(#doom.Guards)
	local ways = table.create(#doom.Guards)
	for index, guard in doom.Guards do
		ats[index] = guard.At
		ways[index] = guard.Way
	end
	ServerNetworkAbilities.DoomsdayGuardsMoved.FireAll(doom.InstanceId, ats, ways)
end

-- ================================================================ The kind

function Doomsday.Cast(caster: Types.TCaster, ability: TData.TAbility, _: Vector3)
	local field = Field.Get()
	local now = field.Clock()
	local feet = feetOf(caster.CharacterEntity, caster.Root)
	local way = flat(caster.Root.CFrame.LookVector, Vector3.zAxis)
	local count = math.clamp(DoomTune.GUARDS_MOST - standing(), 0, DoomTune.GUARDS)
	local endsAt = now + DoomTune.GUARD_AT + ability.Duration
	local guards = table.create(count)
	for index = 1, count do
		local post = LichCore.PostWay(index, way)
		local goesAt = now + LichCore.GuardGoes(index)
		guards[index] = {
			Index = index,
			Post = post,
			At = onFloor(feet + post * DoomTune.POST + Vector3.yAxis * 2),
			Way = post,
			Hunt = nil,
			NextLookAt = 0,
			Speed = 0,
			GoesAt = goesAt,
			ReadyAt = goesAt,
			Turn = index - 1,
			Blow = nil,
			LandsAt = 0,
			ChainAt = 0,
			Spot = feet,
			IsDealt = false,
			DiesAt = if index == 1 then endsAt else math.huge,
			DiedAt = nil,
			IsLaid = false,
		}
	end

	dooms[caster.Player] = {
		Player = caster.Player,
		CharacterEntity = caster.CharacterEntity,
		InstanceId = caster.InstanceId,
		Ability = ability,
		CastAt = now,
		Guards = guards,
		RayAt = nil,
		RayFrom = feet,
		RayWay = way,
		RaySpin = 0,
		RayFar = way,
		RayAim = way,
		RayNear = 0,
		RayFarLength = 0,
		RayStruck = {},
		RayDealtAt = 0,
		RaySentAt = 0,
		EndsAt = endsAt,
		IsEnding = false,
		Laid = 0,
		Feet = feet,
		MovedAt = 0,
	}
	-- Through the charge to the latest the ray goes out; its firing shields on from there.
	field.Shield(caster.CharacterEntity, DoomTune.RAY_AT + DoomTune.RAY_LATE)
	Empower.Set(caster.Player, {
		Since = now,
		Until = endsAt,
		Size = 1,
		Cooldown = ability.EmpoweredCooldown or Tune.LANCE_SECONDS,
		Kinds = { CorpseLance = true } :: { [TData.TAbilityKind]: true },
	})
	ServerNetworkAbilities.DoomsdayCalled.FireAll(caster.InstanceId, feet, way, count, ability.Duration)
end

-- The caster's client says where they aim: on the ray's beat it is fired there, and while it burns it is steered
-- toward it.
function Doomsday.Recast(caster: Types.TCaster, _: TData.TAbility, aimPoint: Vector3)
	local doom = dooms[caster.Player]
	if not doom or doom.IsEnding then return end
	local now = Field.Get().Clock()
	local rayAt = doom.RayAt
	if rayAt then
		if now > rayAt + DoomTune.RAY_SECONDS then return end
		doom.RayAim = flat(aimPoint - doom.Feet, doom.RayAim)
		return
	end
	-- A step early is the client's clock: no earlier.
	if now < doom.CastAt + DoomTune.RAY_AT - 0.1 then return end
	fireRay(doom, caster.Root, aimPoint, now)
end

function Doomsday.Step(now: number, dt: number, _: number)
	local field = Field.Get()
	table.clear(everyGuard)
	-- A dying guard too: the one striking on never floats into its fall.
	for _, doom in dooms do
		for _, guard in doom.Guards do
			everyGuard[#everyGuard + 1] = guard
		end
	end

	for _, doom in dooms do
		-- Its Lich down while the guards still strike: they only go. Once it is over they die out their turns, Lich or
		-- not.
		if not doom.IsEnding then
			local root = field.Root(doom.CharacterEntity)
			if not root then
				drop(doom)
				continue
			end

			doom.Feet = feetOf(doom.CharacterEntity, root)
			local rayAt = doom.RayAt
			if not rayAt and now >= doom.CastAt + DoomTune.RAY_AT + DoomTune.RAY_LATE then
				fireRay(doom, root, nil, now)
			elseif rayAt and now <= rayAt + DoomTune.RAY_SECONDS then
				stepRay(doom, root, now, dt)
			end
			if now >= doom.EndsAt then finish(doom) end
		end

		stepGuards(doom, now, dt)
		if doom.IsEnding then layPiles(doom, now) end
		if now - doom.MovedAt >= 1 / Tune.MOVES_PER_SECOND then sendGuards(doom, now) end
	end
end

function Doomsday.IsOut(player: Player): boolean
	return dooms[player] ~= nil
end

function Doomsday.Clear()
	for _, doom in dooms do
		drop(doom)
	end
end

function Doomsday.PlayerLeft(player: Player)
	local doom = dooms[player]
	if doom then drop(doom) end
end

return Doomsday :: Types.TKind
