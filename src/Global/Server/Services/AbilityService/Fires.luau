-- The dragons' fire on the floor and on the bodies it caught: one thing for every ability of theirs. A leaf: Fire
-- Breath, Fire Tornado and Dragon Form lay it and breathe through it, Wildfire asks who died in it, and FireBreath's kind
-- steps it. What burns is dealt in batches, every body once a beat however many fires it stands in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local NetworkClasses = require(ServerScriptService.GlobalServer.NetworkClasses)
local Field = require(script.Parent.Field)
local DragonFireCore = require(ReplicatedStorage.GlobalShared.Core.DragonFireCore)
local Types = require(script.Parent.Types)

local ServerNetworkFire = NetworkClasses.Server.DragonFire
local Breath = DragonFireCore.Breath

local Tune = table.freeze({
	-- Bodies in a fire are looked for this often, and whatever burns is hurt this often (the field's seconds).
	LOOK_SECONDS = 0.25,
	HURT_SECONDS = 0.5,
	-- A body burns on this long once it is out of the fire.
	LINGER = 1.5,
	-- A fire laid within this share of the smaller's radius of one of the same caster's is that one, burning on.
	MERGE = 0.7,
	-- Fires alight at once: a caster's and everybody's. Past it the one nearest its end gives its place.
	MOST_A_CASTER = 34,
	MOST = 72,
	-- The floor is looked for from this far over where a fire is laid; a body is in one with its feet within REACH_UP
	-- of it.
	FLOOR_LOOK_UP = 4,
	REACH_UP = 6,
	-- A fire's or a burn's end is told again only once it is this much later than the clients were told.
	TOLD_SLACK = 0.5,
	-- A wall met no further than this before a body's near side is not between it and the flame.
	SIGHT_SLACK = 1.5,
	-- The bodies told alight in one message, at most.
	VOLLEY = 120,
})

-- Whose fire it is, as it was laid: our own record (a passive's caster records are written over).
type TOwner = { Player: Player, CharacterEntity: jecs.Entity<any>, InstanceId: number }

export type TFire = {
	Id: number,
	Owner: TOwner,
	At: Vector3,
	Radius: number,
	Until: number,
	PerSecond: number,
	ToldUntil: number,
}
type TAlight = { Owner: TOwner, Until: number, PerSecond: number, ToldUntil: number }
-- A body that died burning: where its feet were, whose fire it was and what that did a second.
export type TDead = { Player: Player, At: vector, PerSecond: number }
-- Where a caster breathes from instead of their own chest and the flat unit way it goes (a dragon's jaws), and how far and wide.
export type TSource = { From: () -> (Vector3, Vector3), Reach: number, Width: number }

-- A stretch of a breath's blow: who stood in it, and when the flame gets there.
type TBand = {
	Caster: Types.TCaster,
	Owner: TOwner,
	At: number,
	Way: Vector3,
	Push: number,
	Damage: number,
	PerSecond: number,
	Bodies: { Types.TBody },
}

local Fires = {}

local fires: { TFire } = {}
local owners: { [Player]: TOwner } = {}
local alight: { [Types.TBody]: TAlight } = {}
local dead: { TDead } = {}
local sources: { [Player]: TSource } = {}
local due: { TBand } = {}
local nextId = 0
local lastNow = -math.huge
local nextLookAt = 0
local nextHurtAt = 0

-- Scratch, reused.
local candidates: { Types.TBody } = {}
local struck: { Types.TBody } = {}
local fresh: { Types.TBody } = {}
local freshIds: { number } = {}
local outIds: { number } = {}
-- What burns this beat, by owner and by what it takes a second; the lists are reused.
local groups: { [TOwner]: { [number]: { Types.TBody } } } = {}
local listPool: { { Types.TBody } } = {}

local function ownerOf(caster: Types.TCaster): TOwner
	local owner = owners[caster.Player]
	if owner and owner.CharacterEntity == caster.CharacterEntity then return owner end
	owner =
		{ Player = caster.Player, CharacterEntity = caster.CharacterEntity, InstanceId = caster.InstanceId } :: TOwner
	owners[caster.Player] = owner
	return owner
end

local function tellAlight(untilAt: number, now: number)
	local field = Field.Get()
	local count = 0
	for _, body in fresh do
		local id = field.Id(body)
		if not id then continue end
		count += 1
		freshIds[count] = id
		if count < Tune.VOLLEY then continue end
		ServerNetworkFire.Alight.FireAll(freshIds, untilAt - now)
		table.clear(freshIds)
		count = 0
	end
	if count > 0 then ServerNetworkFire.Alight.FireAll(freshIds, untilAt - now) end
	table.clear(freshIds)
	table.clear(fresh)
end

-- `body` burns until `untilAt`, taking `perSecond`: the hotter fire and the later end are kept. True when the clients are
-- to be told.
local function light(owner: TOwner, body: Types.TBody, untilAt: number, perSecond: number): boolean
	local state = alight[body]
	if not state then
		alight[body] = { Owner = owner, Until = untilAt, PerSecond = perSecond, ToldUntil = untilAt }
		return true
	end
	if perSecond >= state.PerSecond then
		state.Owner = owner
		state.PerSecond = perSecond
	end
	state.Until = math.max(state.Until, untilAt)
	if state.Until - state.ToldUntil < Tune.TOLD_SLACK then return false end
	state.ToldUntil = state.Until
	return true
end

-- Sets `bodies` alight for `seconds`, each taking `damagePerSecond` until then (a blow's scaling is the field's).
function Fires.Burn(caster: Types.TCaster, bodies: { Types.TBody }, seconds: number, damagePerSecond: number)
	local now = Field.Get().Clock()
	local owner = ownerOf(caster)
	local untilAt = now + seconds
	table.clear(fresh)
	for _, body in bodies do
		if light(owner, body, untilAt, damagePerSecond) then fresh[#fresh + 1] = body end
	end
	if #fresh > 0 then tellAlight(untilAt, now) end
end

local function removeAt(index: number)
	fires[index] = fires[#fires]
	fires[#fires] = nil
end

-- Room for one more fire of `owner`'s: the one nearest its end goes.
local function makeRoom(owner: TOwner)
	local own, ownSoonest, soonest = 0, 0, 0
	for index, fire in fires do
		if soonest == 0 or fire.Until < fires[soonest].Until then soonest = index end
		if fire.Owner.Player ~= owner.Player then continue end
		own += 1
		if ownSoonest == 0 or fire.Until < fires[ownSoonest].Until then ownSoonest = index end
	end
	local index = if own >= Tune.MOST_A_CASTER then ownSoonest elseif #fires >= Tune.MOST then soonest else 0
	if index == 0 then return end
	outIds[1] = fires[index].Id
	ServerNetworkFire.FiresOut.FireAll(outIds)
	table.clear(outIds)
	removeAt(index)
end

local function tell(fire: TFire, now: number)
	fire.ToldUntil = fire.Until
	ServerNetworkFire.FireLaid.FireAll(fire.Id, fire.At, fire.Radius, fire.Until - now)
end

-- The floor at `at` burns, `radius` round it, for `seconds`: whatever stands there takes `damagePerSecond` and burns on
-- a moment after it. Laid over one of the same caster's, it is that one burning on. Nothing over no floor.
function Fires.Lay(caster: Types.TCaster, at: Vector3, radius: number, seconds: number, damagePerSecond: number)
	local field = Field.Get()
	local now = field.Clock()
	local floorY = field.FloorY(at.X, at.Z, at.Y + Tune.FLOOR_LOOK_UP)
	if not floorY then return end
	local spot = Vector3.new(at.X, floorY, at.Z)
	local owner = ownerOf(caster)
	local untilAt = now + seconds
	for _, fire in fires do
		if fire.Owner.Player ~= caster.Player then continue end
		local offset = fire.At - spot
		local near = math.min(fire.Radius, radius) * Tune.MERGE
		if offset.X * offset.X + offset.Z * offset.Z > near * near or math.abs(offset.Y) > Tune.REACH_UP then
			continue
		end
		fire.Owner = owner
		fire.Until = math.max(fire.Until, untilAt)
		fire.PerSecond = math.max(fire.PerSecond, damagePerSecond)
		if radius > fire.Radius then
			fire.Radius = radius
			tell(fire, now)
		elseif fire.Until - fire.ToldUntil >= Tune.TOLD_SLACK then
			tell(fire, now)
		end
		return
	end

	makeRoom(owner)
	nextId = nextId % 65535 + 1
	local fire: TFire = {
		Id = nextId,
		Owner = owner,
		At = spot,
		Radius = radius,
		Until = untilAt,
		PerSecond = damagePerSecond,
		ToldUntil = untilAt,
	}
	fires[#fires + 1] = fire
	tell(fire, now)
end

local function isNear(fire: TFire, at: Vector3, radius: number): boolean
	local offset = fire.At - at
	local reach = fire.Radius + radius
	return offset.X * offset.X + offset.Z * offset.Z <= reach * reach and math.abs(offset.Y) <= Tune.REACH_UP * 2
end

-- How many fires (anybody's) burn within `radius` of `at`.
function Fires.Within(at: Vector3, radius: number): number
	local count = 0
	for _, fire in fires do
		if isNear(fire, at, radius) then
			count += 1
		end
	end
	return count
end

-- The fires with their middle within `radius` of `at` are drunk: they go out, and how many there were is returned.
function Fires.Drink(at: Vector3, radius: number): number
	local count = 0
	for index = #fires, 1, -1 do
		local fire = fires[index]
		if not isNear(fire, at, radius - fire.Radius) then continue end
		count += 1
		outIds[count] = fire.Id
		removeAt(index)
	end
	if count > 0 then ServerNetworkFire.FiresOut.FireAll(outIds) end
	table.clear(outIds)
	return count
end

-- Where `player`'s Fire Breath leaves them until it is taken back with nil: one still going as they turn into a dragon goes
-- on from its jaws, with their reach and width, as every client draws it (dragonFireFx.Mouths).
function Fires.SetSource(player: Player, source: TSource?)
	sources[player] = source
end

function Fires.SourceOf(player: Player): TSource?
	return sources[player]
end

-- The bands of the breaths whose time has come. Alight before the blow: what it kills died in the fire (Wildfire).
local function dealBands(now: number)
	local field = Field.Get()
	for index = #due, 1, -1 do
		local band = due[index]
		if now < band.At then continue end
		table.remove(due, index)
		local bodies = band.Bodies
		for which = #bodies, 1, -1 do
			if not field.IsLiving(bodies[which]) then table.remove(bodies, which) end
		end
		if #bodies == 0 then continue end
		Fires.Burn(band.Caster, bodies, Tune.LINGER + 1, band.PerSecond)
		field.Slow(bodies, Breath.SLOW_SHARE, Breath.SLOW_SECONDS)
		if band.Push > 0 then field.Push(bodies, band.Way, band.Push) end
		field.Damage(band.Owner.CharacterEntity, bodies, band.Damage)
	end
end

-- One blow of a breath from `from` along the flat unit `flat`, `reach` long and `width` wide at its end: every body it
-- reaches that no wall stands before takes about `damage` (NEAR_BLOW to FAR_BLOW) as the flame gets to it, is pushed, slowed and burns for `damagePerSecond`; the floor it passes is
-- left burning in fires of `floorRadius`. How many it reached. Called every DragonFireCore.Breath.TICK while it lasts.
function Fires.Breathe(
	caster: Types.TCaster,
	from: Vector3,
	flat: Vector3,
	reach: number,
	width: number,
	damage: number,
	floorRadius: number
): number
	local field = Field.Get()
	local perSecond = damage * Breath.FLOOR_SHARE
	local ends = from + flat * reach
	local floorY = field.FloorY(ends.X, ends.Z, from.Y + Tune.FLOOR_LOOK_UP)
	local feetY = field.FloorY(from.X, from.Z, from.Y) or from.Y - 3
	local way = DragonFireCore.WayOf(from, flat, reach, floorY, feetY)

	-- A wall ends it: nothing burns past where its middle does.
	local wall, wallAt = field.Sight(from, way * reach)
	local open = if wall then wallAt else reach
	for _, share in Breath.FLOOR_AT do
		local along = share * reach
		if along > open + 1 then break end
		Fires.Lay(caster, from + way * along, floorRadius, Breath.FLOOR_SECONDS, perSecond)
	end

	local count = 0
	table.clear(struck)
	field.Bodies(from + flat * (reach / 2), reach / 2 + width / 2, candidates, true)
	for _, body in candidates do
		local feet = field.Feet(body)
		local shape = field.Shape(body)
		if not feet or not shape or not field.IsLiving(body) then continue end
		local at = Vector3.new(feet.x, feet.y, feet.z)
		if not DragonFireCore.IsInBreath(from, way, reach, width, at, shape.y, shape.z) then continue end
		local toChest = at + Vector3.yAxis * shape.x - from
		local hit, distance = field.Sight(from, toChest)
		if hit and distance < toChest.Magnitude - shape.z - Tune.SIGHT_SLACK then continue end
		count += 1
		struck[count] = body
	end
	if count == 0 then return 0 end

	-- The nearest band is dealt now, the others as the flame gets to them (dealBands).
	local bands: { TBand } = {}
	local now = field.Clock()
	for index = 1, count do
		local body = struck[index]
		local feet = field.Feet(body) :: vector
		local along = math.clamp((feet.x - from.X) * flat.X + (feet.z - from.Z) * flat.Z, 0, reach) / reach
		local which = math.min(math.floor(along * Breath.BANDS) + 1, Breath.BANDS)
		local band = bands[which]
		if not band then
			local share = (which - 1) / (Breath.BANDS - 1)
			band = {
				Caster = caster,
				Owner = ownerOf(caster),
				At = now + Breath.FRONT_SECONDS * share,
				Way = flat,
				Push = Breath.PUSH_STUDS * math.max(1 - share / Breath.PUSH_SHARE, 0),
				Damage = damage * (Breath.NEAR_BLOW + (Breath.FAR_BLOW - Breath.NEAR_BLOW) * share),
				PerSecond = perSecond,
				Bodies = {},
			}
			bands[which] = band
			due[#due + 1] = band
		end
		band.Bodies[#band.Bodies + 1] = body
	end
	dealBands(now)
	return count
end

function Fires.IsAlight(body: Types.TBody): boolean
	return alight[body] ~= nil
end

-- The bodies that died burning since the last call, into `out` (cleared), which is returned.
function Fires.TakeDead(out: { TDead }): { TDead }
	table.clear(out)
	for index, one in dead do
		out[index] = one
	end
	table.clear(dead)
	return out
end

-- A body is leaving the field.
function Fires.BodyRemoving(body: Types.TBody)
	local state = alight[body]
	if not state then return end
	alight[body] = nil
	local field = Field.Get()
	local feet = field.Feet(body)
	if not feet or field.IsLiving(body) then return end
	dead[#dead + 1] = { Player = state.Owner.Player, At = feet, PerSecond = state.PerSecond }
end

-- Everything standing in a fire is alight.
local function look(now: number)
	local field = Field.Get()
	for index = #fires, 1, -1 do
		local fire = fires[index]
		if now >= fire.Until then
			removeAt(index)
			continue
		end
		local untilAt = now + Tune.LINGER
		table.clear(fresh)
		for _, body in field.Bodies(fire.At, fire.Radius, candidates) do
			local feet = field.Feet(body)
			if not feet or math.abs(feet.y - fire.At.Y) > Tune.REACH_UP or not field.IsLiving(body) then continue end
			if light(fire.Owner, body, untilAt, fire.PerSecond) then fresh[#fresh + 1] = body end
		end
		if #fresh > 0 then tellAlight(untilAt, now) end
	end
end

-- One beat of burning: a blow for each caster and each heat, on everything that has it.
local function hurt(now: number)
	local field = Field.Get()
	for body, state in alight do
		if now >= state.Until or not field.IsLiving(body) then
			alight[body] = nil
			continue
		end
		local byHeat = groups[state.Owner]
		if not byHeat then
			byHeat = {}
			groups[state.Owner] = byHeat
		end
		local list = byHeat[state.PerSecond]
		if not list then
			list = table.remove(listPool) or {}
			byHeat[state.PerSecond] = list
		end
		list[#list + 1] = body
	end

	for owner, byHeat in groups do
		for perSecond, list in byHeat do
			-- A burn is no blow: it staggers nothing, or a body in a fire would never land its own.
			field.Damage(owner.CharacterEntity, list, perSecond * Tune.HURT_SECONDS, true)
			table.clear(list)
			listPool[#listPool + 1] = list
		end
	end
	table.clear(groups)
end

-- Stepped by FireBreath's kind alone, for every ability's fires.
function Fires.Step(now: number, _: number)
	if now == lastNow then return end
	-- A new run starts the clock again.
	if now < lastNow then
		table.clear(due)
		nextLookAt, nextHurtAt = 0, 0
	end
	lastNow = now
	if #due > 0 then dealBands(now) end
	if #fires > 0 and now >= nextLookAt then
		nextLookAt = now + Tune.LOOK_SECONDS
		look(now)
	end
	if now >= nextHurtAt and next(alight) ~= nil then
		nextHurtAt = now + Tune.HURT_SECONDS
		hurt(now)
	end
end

-- Every fire out, harming nothing more.
function Fires.Clear()
	table.clear(fires)
	table.clear(alight)
	table.clear(dead)
	table.clear(owners)
	table.clear(sources)
	table.clear(due)
	nextLookAt, nextHurtAt = 0, 0
	ServerNetworkFire.FiresCleared.FireAll(true)
end

function Fires.PlayerLeft(player: Player)
	for index = #due, 1, -1 do
		if due[index].Owner.Player == player then table.remove(due, index) end
	end
	local count = 0
	for index = #fires, 1, -1 do
		if fires[index].Owner.Player ~= player then continue end
		count += 1
		outIds[count] = fires[index].Id
		removeAt(index)
	end
	if count > 0 then ServerNetworkFire.FiresOut.FireAll(outIds) end
	table.clear(outIds)
	for body, state in alight do
		if state.Owner.Player == player then alight[body] = nil end
	end
	owners[player] = nil
	sources[player] = nil
end

return Fires
