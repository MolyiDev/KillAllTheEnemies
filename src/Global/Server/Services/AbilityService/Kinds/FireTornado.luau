-- Fire Tornado: two beats of the wings spin up a tornado of fire ahead of the caster, which hunts as the Orbital
-- Cannon's beam does (the user's, 2026-12-31): straight at the thickest crowd in its caster's reach, a boss counting for
-- many, at one speed, over whatever stands between. What it passes over burns; the bodies light enough go up it, round and round,
-- and are thrown out at its top. Every burning patch it crosses it drinks (Fires.Drink) and grows by. It
-- ends by collapsing into a blast that leaves the floor burning. A boss only burns. One a caster.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local NetworkClasses = require(ServerScriptService.GlobalServer.NetworkClasses)
local Falls = require(script.Parent.Parent.Falls)
local Field = require(script.Parent.Parent.Field)
local Fires = require(script.Parent.Parent.Fires)
local Form = require(script.Parent.Parent.Form)
local Swallowed = require(script.Parent.Parent.Swallowed)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local DragonFireCore = require(ReplicatedStorage.GlobalShared.Core.DragonFireCore)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkFire = NetworkClasses.Server.DragonFire
local Twister = DragonFireCore.Tornado
local FLAT = Vector3.new(1, 0, 1)

local Tune = table.freeze({
	-- A blow on everything in it this often, and what burns on after it for the breath's share of a blow a second.
	HURT_SECONDS = 0.25,
	BURN_SECONDS = 2.5,
	BURN_SHARE = 0.7,
	-- Bodies are looked for to lift this often, no more than LIFTS_A_LOOK at once: they go up one after another.
	LIFT_SECONDS = 0.1,
	LIFTS_A_LOOK = 5,
	-- The crowd it goes after is looked for this often, among CELL stud squares and those round each; it leaves the one
	-- it is on only for one STAY times thicker. How much a stud of distance takes off a crowd's count.
	LOOK_SECONDS = 0.3,
	CELL = 8,
	STAY = 1.35,
	FAR_COST = 0.008,
	-- A boss counts for this many in a crowd: it goes before stragglers, and a thick crowd goes before it alone (the
	-- beam's boss first of all left the tornado standing on one it hardly hurts, lifting nobody).
	BOSS_BODIES = 12,
	-- Its middle keeps its radius and this much more off its caster: what crowds them is caught by its side, and it never
	-- stands in their view.
	CLEAR = 3,
	-- A floor this far over or under its own is another's.
	STEP_UP = 4,
	SIGHT_UP = 3,
	FLOOR_LOOK_UP = 4,
	-- Its reach over the floor for a body standing in it, and how near its foot takes one up.
	HEIGHT = 12,
	TAKE_SHARE = 0.95,
	-- A body carried this far from its place was never moved (a ledge, one nothing moves): let go.
	LOST = 13,
	-- A throw this much toward its caster (a dot) is turned round.
	AT_CASTER = 0.1,
	-- Thrown, a body comes down this far past its edge, HIGH studs up on its way; the fall deals LAND_SHARE of a blow, and
	-- UNDER_SHARE of that to whoever it lands on.
	THROW_LEAST = 5,
	THROW_MOST = 13,
	HIGH = 9,
	LAND_SHARE = 1.5,
	UNDER_SHARE = 0.5,
	LAND_RADIUS = 2.5,
	LIE_SECONDS = 0.8,
	LIE_WALK = 0.2,
	CALM_SECONDS = 0.6,
	-- The blast at its end: a blow this many times one of its own, all of it, shoving and tossing what lives; its reach
	-- grows by this share of what the tornado has.
	BLAST_TIMES = 4.5,
	BLAST_GROW = 0.5,
	BLAST_SHOVE = 9,
	BLAST_TOSS = 34,
	-- The floor it leaves burning: one fire in the middle and FIRES round it at FIRE_AT of the blast's reach, each this
	-- share of it wide.
	FIRES = 6,
	FIRE_AT = 0.62,
	FIRE_SHARE = 0.4,
	FIRE_SECONDS = 5,
})

-- A body going up it: the angle it was taken at and when.
type TLifted = { Angle: number, Since: number }
type TTornado = {
	Caster: Types.TCaster,
	Ability: TData.TAbility,
	At: Vector3,
	-- The flat unit way it went last, and where it is headed (the last thing it went after, once there is none).
	Way: Vector3,
	Aim: Vector3,
	-- How many times its own size it is, and the seconds the fires have added.
	Size: number,
	Added: number,
	GoesAt: number,
	EndsAt: number,
	NextHurtAt: number,
	NextLiftAt: number,
	NextLookAt: number,
	-- Over: when it blows, and how far (nil: still going).
	BlowsAt: number?,
	Reach: number,
	Lifted: { [Types.TBody]: TLifted },
	Count: number,
}

local FireTornado = {}

local tornados: { [Player]: TTornado } = {}
local syncAccumulator = 0

-- Scratch, reused.
local candidates: { Types.TBody } = {}
local struck: { Types.TBody } = {}
local one: { Types.TBody } = table.create(1)
local liftedIds: { number } = {}
local thrownIds: { number } = {}
local thrownTo: { Vector3 } = {}
local random = Random.new()
-- The crowd by squares: how many, and the sum of where they stand.
local cellCounts: { [number]: number } = {}
local cellSums: { [number]: vector } = {}

local function radiusOf(tornado: TTornado): number
	return tornado.Ability.Radius * tornado.Size
end

-- The floor under `point`, looked for from a little over it.
local function onFloor(point: Vector3): Vector3?
	local y = Field.Get().FloorY(point.X, point.Z, point.Y + Tune.FLOOR_LOOK_UP)
	return if y then Vector3.new(point.X, y, point.Z) else nil
end

local function cellOf(x: number, z: number): number
	return (x // Tune.CELL + 32768) * 65536 + (z // Tune.CELL + 32768)
end

-- The middle of the thickest crowd within the ability's Range of its caster (a square and the eight round it), nearer
-- ones first among as thick, or nil where nobody stands. One pass over the bodies and one over the squares.
local function thickest(tornado: TTornado, origin: Vector3): Vector3?
	local field = Field.Get()
	table.clear(cellCounts)
	table.clear(cellSums)
	for _, body in field.Bodies(origin, tornado.Ability.Range, candidates) do
		local feet = field.Feet(body)
		if not feet or tornado.Lifted[body] then continue end
		local count = 1
		if field.IsBoss(body) then
			-- One up a wall or down a hole is out of its fire.
			local floorY = field.FloorY(feet.x, feet.z, feet.y + Tune.FLOOR_LOOK_UP)
			if not floorY or feet.y - floorY > Tune.HEIGHT then continue end
			count = Tune.BOSS_BODIES
		end
		local cell = cellOf(feet.x, feet.z)
		cellCounts[cell] = (cellCounts[cell] or 0) + count
		cellSums[cell] = (cellSums[cell] or vector.zero) + feet * count
	end

	local best, bestWorth = nil :: vector?, 0
	for cell in cellCounts do
		local count, sum = 0, vector.zero
		for dx = -1, 1 do
			for dz = -1, 1 do
				local beside = cell + dx * 65536 + dz
				local there = cellCounts[beside]
				if not there then continue end
				count += there
				sum += cellSums[beside]
			end
		end
		local middle = sum / count
		local offset = vector.create(middle.x - tornado.At.X, 0, middle.z - tornado.At.Z)
		local distance = vector.magnitude(offset)
		local worth = count * (1 - math.min(distance * Tune.FAR_COST, 0.8))
		if distance <= tornado.Ability.Radius * 2 then
			worth *= Tune.STAY
		end
		if worth <= bestWorth then continue end
		best, bestWorth = middle, worth
	end

	return if best then Vector3.new(best.x, best.y, best.z) else nil
end

-- One step after its aim: straight, never past it, and round its caster where they are in the way.
local function travel(tornado: TTornado, origin: Vector3, dt: number)
	local at = tornado.At
	local room = radiusOf(tornado) + Tune.CLEAR
	local aim = AbilitiesCore.ClampAim(origin, tornado.Aim, tornado.Ability.Range)
	local off = (at - origin) * FLAT
	local side = if off.Magnitude > 0.1 then off.Unit else tornado.Way
	local out = (aim - origin) * FLAT
	if out.Magnitude < room then
		local edge = origin + (if out.Magnitude > 1 then out.Unit else side) * room
		aim = Vector3.new(edge.X, aim.Y, edge.Z)
	end

	local studs = Twister.SPEED * dt
	local to = AbilitiesCore.Chase(at, aim, Twister.SPEED, dt)
	local reached = (to - origin) * FLAT
	if reached.Magnitude < room - 0.01 then
		-- Round them, by the side nearer what it goes after; one it was raised too near leaves them first.
		local along = Vector3.new(-side.Z, 0, side.X)
		if along:Dot(aim - at) < 0 then along = -along end
		local way = if off.Magnitude < room - studs then side else (side * room + along * studs - off)
		to = at + (if way.Magnitude > 0.01 then way.Unit else along) * studs
		to = Vector3.new(to.X, aim.Y, to.Z)
	end
	if domes.IsAny() then to = domes.Clip(at, to, 0.5) :: any end

	local gone = (to - at) * FLAT
	if gone.Magnitude > 0.01 then tornado.Way = gone.Unit end
	-- On the floor under it, from as high as what it goes after; over none (a wall's inside, a gap) as high as that is.
	tornado.At = onFloor(Vector3.new(to.X, math.max(at.Y, aim.Y), to.Z)) or Vector3.new(to.X, aim.Y, to.Z)
end

-- Everything standing or whirling in it takes a blow and burns.
local function hurt(tornado: TTornado)
	local field = Field.Get()
	local radius = radiusOf(tornado)
	local at = tornado.At
	local count = 0
	table.clear(struck)
	field.Bodies(at, radius * 1.25 + 2, candidates, true)
	for _, body in candidates do
		local feet = field.Feet(body)
		local shape = field.Shape(body)
		if not feet or not shape or not field.IsLiving(body) then continue end
		if math.abs(feet.y - at.Y) > Tune.HEIGHT then continue end
		local dx, dz = feet.x - at.X, feet.z - at.Z
		local reach = radius + shape.z
		if not tornado.Lifted[body] and dx * dx + dz * dz > reach * reach then continue end
		count += 1
		struck[count] = body
	end
	if count == 0 then return end

	local damage = tornado.Ability.Damage or 0
	Fires.Burn(tornado.Caster, struck, Tune.BURN_SECONDS, damage * Tune.BURN_SHARE)
	field.Damage(tornado.Caster.CharacterEntity, struck, damage)
end

-- Bodies light enough near its foot go up it, but one another tornado or a slime's belly has: two that cross would both carry
-- it, throw it and hurt it.
local function lift(tornado: TTornado, now: number)
	if tornado.Count >= Twister.LIFTED_MOST then return end
	local field = Field.Get()
	local at = tornado.At
	local reach = radiusOf(tornado) * Tune.TAKE_SHARE
	table.clear(liftedIds)
	for _, body in field.Bodies(at, reach, candidates) do
		if Swallowed.Is(body) or Falls.IsUp(body) or field.IsBoss(body) or not field.IsLiving(body) then continue end
		local feet = field.Feet(body)
		local shape = field.Shape(body)
		local id = field.Id(body)
		if not feet or not shape or not id then continue end
		if math.abs(feet.y - at.Y) > Tune.STEP_UP then continue end
		if shape.y > Twister.HEAVY_TALL or shape.z > Twister.HEAVY_HALF then continue end
		tornado.Lifted[body] = { Angle = math.atan2(feet.z - at.Z, feet.x - at.X), Since = now }
		Swallowed.Set(body, true)
		tornado.Count += 1
		liftedIds[#liftedIds + 1] = id
		field.Calm(body, Twister.LIFT + Twister.THROW + Tune.CALM_SECONDS)
		if #liftedIds >= Tune.LIFTS_A_LOOK or tornado.Count >= Twister.LIFTED_MOST then break end
	end
	if #liftedIds > 0 then ServerNetworkFire.TornadoLifted.FireAll(tornado.Caster.InstanceId, liftedIds) end
end

-- `body` leaves it over its top, to come down past its edge the way it was going round.
local function throw(tornado: TTornado, body: Types.TBody, state: TLifted, now: number)
	tornado.Lifted[body] = nil
	Swallowed.Set(body, false)
	tornado.Count -= 1
	local field = Field.Get()
	local id = field.Id(body)
	if not id or not field.IsLiving(body) then
		field.Carry(body, nil)
		return
	end
	local radius = radiusOf(tornado)
	local at = tornado.At
	local up = DragonFireCore.LiftedAt(at, radius, state.Angle, now - state.Since)
	local out = ((up - at) * FLAT).Unit
	-- Round it goes from +X to +Z: on along that, and out.
	local on = Vector3.new(-out.Z, 0, out.X)
	local way = (out + on * 0.7).Unit
	-- Never at its caster, whose view is behind them: off the other way.
	local root = field.Root(tornado.Caster.CharacterEntity)
	local toCaster = if root then (root.Position - at) * FLAT else Vector3.zero
	if toCaster.Magnitude > 0.1 then
		local toward = toCaster.Unit
		local share = way:Dot(toward)
		if share > Tune.AT_CASTER then way = (way - toward * 2 * share).Unit end
	end
	local feet = field.Feet(body) or vector.create(at.X, at.Y, at.Z)
	local to = feet
	-- Where nothing carries a body off its spot (the range), it comes down on it.
	if field.Reach(feet, way, Tune.THROW_MOST) > 0 then
		local target = at + way * (radius + random:NextNumber(Tune.THROW_LEAST, Tune.THROW_MOST))
		-- From its own feet, which always have a floor: the tornado's may be in a wall it is crossing.
		to = field.Landing(feet, target)
	end
	field.Carry(body, nil)
	local isUp = Falls.Fling({
		Player = tornado.Caster.Player,
		Body = body,
		To = to,
		Height = Tune.HIGH,
		Seconds = Twister.THROW,
		Damage = (tornado.Ability.Damage or 0) * Tune.LAND_SHARE,
		UnderShare = Tune.UNDER_SHARE,
		Radius = Tune.LAND_RADIUS,
		Reach = Tune.STEP_UP,
		LieSeconds = Tune.LIE_SECONDS,
		LieWalk = Tune.LIE_WALK,
	})
	thrownIds[#thrownIds + 1] = id
	thrownTo[#thrownTo + 1] = Vector3.new(to.x, to.y, to.z)
	if isUp then return end
	-- One the field will not fly is only let go, and is drawn down where it stands.
	thrownTo[#thrownTo] = Vector3.new(feet.x, feet.y, feet.z)
end

-- Each lifted body carried round, or let fly once it is at the top (all of them with `isAll`).
local function carry(tornado: TTornado, now: number, isAll: boolean)
	local field = Field.Get()
	local radius = radiusOf(tornado)
	table.clear(thrownIds)
	table.clear(thrownTo)
	for body, state in tornado.Lifted do
		local feet = if field.IsLiving(body) then field.Feet(body) else nil
		local age = now - state.Since
		if not feet or isAll or age >= Twister.LIFT then
			throw(tornado, body, state, now)
			continue
		end
		local spot = DragonFireCore.LiftedAt(tornado.At, radius, state.Angle, age)
		local dx, dz = spot.X - feet.x, spot.Z - feet.z
		if dx * dx + dz * dz > (Tune.LOST + radius) ^ 2 then
			throw(tornado, body, state, now)
			continue
		end
		field.Carry(body, vector.create(spot.X, tornado.At.Y, spot.Z))
	end
	if #thrownIds > 0 then ServerNetworkFire.TornadoThrew.FireAll(tornado.Caster.InstanceId, thrownIds, thrownTo) end
end

-- Gone at once with nothing dealt: its caster went down or left, or the run is over.
local function abort(tornado: TTornado)
	tornados[tornado.Caster.Player] = nil
	local field = Field.Get()
	for body in tornado.Lifted do
		Swallowed.Set(body, false)
		field.Carry(body, nil)
	end
	ServerNetworkFire.TornadoEnded.FireAll(tornado.Caster.InstanceId, tornado.At, 0)
end

-- Its time is over: it falls in on itself, and blows a moment later. Every client is told now, to see it fall.
local function fold(tornado: TTornado, now: number)
	local ability = tornado.Ability
	local grown = 1 + (tornado.Size - 1) * Tune.BLAST_GROW
	tornado.Reach = (ability.BlastRadius or ability.Radius * 2) * grown
	tornado.BlowsAt = now + Twister.COLLAPSE
	ServerNetworkFire.TornadoEnded.FireAll(tornado.Caster.InstanceId, tornado.At, tornado.Reach)
end

-- It blows: whatever it held is flung, all within the blast takes it, and the floor burns.
local function blow(tornado: TTornado, now: number)
	local field = Field.Get()
	local ability = tornado.Ability
	local caster = tornado.Caster
	local at, reach = tornado.At, tornado.Reach
	local damage = (ability.Damage or 0) * Tune.BLAST_TIMES * (1 + (tornado.Size - 1) * Tune.BLAST_GROW)
	carry(tornado, now, true)

	local count = 0
	table.clear(struck)
	field.Bodies(at, reach, candidates, true)
	for _, body in candidates do
		local feet = field.Feet(body)
		if not feet or not field.IsLiving(body) or math.abs(feet.y - at.Y) > Tune.HEIGHT then continue end
		count += 1
		struck[count] = body
	end
	if count > 0 then
		Fires.Burn(caster, struck, Tune.BURN_SECONDS, (ability.Damage or 0) * Tune.BURN_SHARE)
		field.Damage(caster.CharacterEntity, struck, damage)
		for _, body in struck do
			local feet = if field.IsLiving(body) then field.Feet(body) else nil
			if not feet then continue end
			local out = Vector3.new(feet.x - at.X, 0, feet.z - at.Z)
			one[1] = body
			field.Toss(one, Tune.BLAST_TOSS)
			field.Push(one, if out.Magnitude > 0.1 then out else tornado.Way, Tune.BLAST_SHOVE)
		end
	end

	local perSecond = (ability.Damage or 0) * Tune.BURN_SHARE
	local wide = reach * Tune.FIRE_SHARE
	Fires.Lay(caster, at, wide, Tune.FIRE_SECONDS, perSecond)
	for index = 1, Tune.FIRES do
		local turn = index / Tune.FIRES * 2 * math.pi
		local spot = at + Vector3.new(math.cos(turn), 0, math.sin(turn)) * (reach * Tune.FIRE_AT)
		local offset = spot - at
		if field.Sight(at + Vector3.yAxis * Tune.SIGHT_UP, offset) then continue end
		Fires.Lay(caster, spot, wide, Tune.FIRE_SECONDS, perSecond)
	end
end

local function stepTornado(tornado: TTornado, now: number, dt: number)
	local root = Field.Get().Root(tornado.Caster.CharacterEntity)
	if not root then
		abort(tornado)
		return
	end
	if now < tornado.GoesAt then return end
	local blowsAt = tornado.BlowsAt
	if blowsAt then
		if now < blowsAt then
			carry(tornado, now, false)
			return
		end
		tornados[tornado.Caster.Player] = nil
		blow(tornado, now)
		return
	end
	if now >= tornado.EndsAt + tornado.Added then
		fold(tornado, now)
		return
	end

	if now >= tornado.NextLookAt then
		tornado.NextLookAt = now + Tune.LOOK_SECONDS
		tornado.Aim = thickest(tornado, root.Position) or tornado.Aim
	end
	travel(tornado, root.Position, dt)
	local drunk = Fires.Drink(tornado.At, radiusOf(tornado) + 1)
	if drunk > 0 then
		tornado.Size = math.min(tornado.Size + drunk * Twister.GROW, Twister.MOST)
		tornado.Added = math.min(tornado.Added + drunk * Twister.SECONDS_A_FIRE, Twister.SECONDS_MOST)
	end
	if now >= tornado.NextLiftAt then
		tornado.NextLiftAt = now + Tune.LIFT_SECONDS
		lift(tornado, now)
	end
	carry(tornado, now, false)
	if now >= tornado.NextHurtAt then
		tornado.NextHurtAt = now + Tune.HURT_SECONDS
		hurt(tornado)
	end
end

function FireTornado.Cast(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3)
	local field = Field.Get()
	local now = field.Clock()
	local origin = caster.Root.Position
	local toward = (aimPoint - origin) * FLAT
	local look = caster.Root.CFrame.LookVector * FLAT
	local way = if toward.Magnitude > 0.5 then toward.Unit elseif look.Magnitude > 0.05 then look.Unit else Vector3.zAxis
	-- Ahead of them, or as near ahead as a wall lets it be.
	local born = if Form.Is(caster.Player) then Twister.BORN_AHEAD_DRAGON else Twister.BORN_AHEAD
	local wall, open = field.Sight(origin, way * (born + 1))
	local ahead = if wall then math.max(open - 2, 0) else born
	local at = onFloor(origin + way * ahead) or onFloor(origin) or origin - Vector3.yAxis * 3
	local goesAt = now + Twister.SPIN_UP
	tornados[caster.Player] = {
		Caster = caster,
		Ability = ability,
		At = at,
		Way = way,
		Aim = at,
		Size = 1,
		Added = 0,
		GoesAt = goesAt,
		EndsAt = goesAt + ability.Duration,
		NextHurtAt = goesAt,
		NextLiftAt = goesAt,
		NextLookAt = goesAt,
		BlowsAt = nil,
		Reach = 0,
		Lifted = {},
		Count = 0,
	}
	ServerNetworkFire.TornadoBegan.FireAll(caster.InstanceId, at, way, ability.Radius, Twister.SPIN_UP)
end

function FireTornado.Step(now: number, dt: number, realDt: number)
	if next(tornados) == nil then return end
	for _, tornado in tornados do
		stepTornado(tornado, now, dt)
	end

	syncAccumulator += realDt
	if syncAccumulator < 1 / Twister.SYNCS_PER_SECOND then return end
	syncAccumulator = 0
	for _, tornado in tornados do
		if now < tornado.GoesAt or tornado.BlowsAt then continue end
		ServerNetworkFire.TornadoMoved.FireAll(tornado.Caster.InstanceId, tornado.At, radiusOf(tornado))
	end
end

function FireTornado.IsOut(player: Player): boolean
	return tornados[player] ~= nil
end

function FireTornado.Clear()
	for _, tornado in tornados do
		abort(tornado)
	end
end

function FireTornado.PlayerLeft(player: Player)
	local tornado = tornados[player]
	if tornado then abort(tornado) end
end

function FireTornado.BodyRemoving(body: Types.TBody)
	for _, tornado in tornados do
		if not tornado.Lifted[body] then continue end
		tornado.Lifted[body] = nil
		Swallowed.Set(body, false)
		tornado.Count -= 1
	end
end

return FireTornado :: Types.TKind
