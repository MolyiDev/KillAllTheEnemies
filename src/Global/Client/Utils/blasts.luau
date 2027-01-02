-- The blasts this client drew a moment ago (a rocket's, gunFx; a fireball's, fireballFx), so what they kill is thrown
-- away from them: the kill reaches this client a round trip after its own blast, so a blast is kept for HOLD_SECONDS.
-- A blast of fire also sets what it throws burning (TBurn); a blast from under the floor (a shark coming up) throws what
-- it kills higher (its lift: the throw's up times it). A leaf: the effects write it, EnemiesController reads it
-- as a body falls.
local blasts = {}

local Tune = table.freeze({
	HOLD_SECONDS = 0.8,
	-- A body this many radii out of a blast's middle or more is not its.
	REACH = 1.15,
	-- A burst's edge (Roll) throws as a blast this many times as wide as it has gone would, and this many studs more.
	EDGE_THROW = 2,
	EDGE_PAST = 16,
})

-- What a blast of fire does to a body it throws: the colour its corpse burns to in place of the ash, and its thrown
-- ragdoll (the corpse's body, Client/Utils/ragdoll's) handed over to be drawn burning. Brick: what the bricks it breaks
-- into are burnt to (nil: they keep their own colours).
export type TBurn = { AshColor: Color3, OnThrown: (body: any) -> (), Brick: Color3? }

-- A burst whose edge runs out from its middle, taking a whole crowd: where it started, how fast it goes (studs a second)
-- and how far. Its Radius follows it.
type TEdge = { Since: number, Speed: number, Reach: number }

type TBlast = { At: Vector3, Radius: number, Until: number, Burn: TBurn?, Lift: number, Edge: TEdge? }

-- A fire that kills by whom it burns, not by where (a dragon's: dragonFireFx sets it): asked of the body falling now, by its
-- id (Dying, set round its fall by whoever draws it), before any blast is. As Near, with no middle where it is not its.
blasts.OfBody = nil :: ((id: number, point: Vector3) -> (Vector3?, number, TBurn?, number))?
blasts.Dying = nil :: number?

-- The match's blasts (Add, Near); a scene apart from it keeps a List of its own.
local recent: { TBlast } = {}

local function add(list: { TBlast }, at: Vector3, radius: number, burn: TBurn?, lift: number?, edge: TEdge?)
	local now = os.clock()
	for index = #list, 1, -1 do
		if list[index].Until > now then continue end
		list[index] = list[#list]
		list[#list] = nil
	end
	list[#list + 1] = {
		At = at,
		Radius = radius,
		Until = now + Tune.HOLD_SECONDS + (if edge then edge.Reach / edge.Speed else 0),
		Burn = burn,
		Lift = lift or 1,
		Edge = edge,
	}
end

-- One rolling out throws what its edge is on at half of its middle's force, and what died just ahead of it here (the kill
-- and the burst come to this client each on its own).
local function radiusOf(blast: TBlast, now: number): number
	local edge = blast.Edge
	if not edge then return blast.Radius end
	return math.min((now - edge.Since) * edge.Speed, edge.Reach) * Tune.EDGE_THROW + Tune.EDGE_PAST
end

local function near(list: { TBlast }, point: Vector3): (Vector3?, number, TBurn?, number)
	if #list == 0 then return nil, 0, nil, 1 end

	local now = os.clock()
	local best, closeness, burn, lift = nil, 0, nil, 1
	for _, blast in list do
		if blast.Until <= now then continue end
		local share = 1 - (point - blast.At).Magnitude / (radiusOf(blast, now) * Tune.REACH)
		if share > closeness then
			best, closeness, burn, lift = blast.At, share, blast.Burn, blast.Lift
		end
	end

	return best, closeness, burn, lift
end

-- A blast of `radius` studs at `at`, now; `burn` for one of fire, `lift` for one that throws higher (nil: 1).
function blasts.Add(at: Vector3, radius: number, burn: TBurn?, lift: number?)
	add(recent, at, radius, burn, lift)
end

-- A burst from `at` whose edge runs out at `speed` to `reach`, taking the whole crowd as it gets to it: its dead are thrown
-- away from its middle, and fall even as nobody's kills (Takes).
function blasts.Roll(at: Vector3, speed: number, reach: number, lift: number?)
	add(recent, at, 0, nil, lift, { Since = os.clock(), Speed = speed, Reach = reach })
end

-- Whether a burst that takes the crowd has reached `point`.
function blasts.Takes(point: Vector3): boolean
	local now = os.clock()
	for _, blast in recent do
		if not blast.Edge or blast.Until <= now then continue end
		if (point - blast.At).Magnitude <= radiusOf(blast, now) * Tune.REACH then return true end
	end

	return false
end

-- The nearest recent blast round `point`: its middle, how near `point` is to it (1 at its middle, 0 at its edge), its
-- fire, or nil, and its lift.
function blasts.Near(point: Vector3): (Vector3?, number, TBurn?, number)
	local dying, ofBody = blasts.Dying, blasts.OfBody
	if dying and ofBody then
		local at, closeness, burn, lift = ofBody(dying, point)
		if at then return at, closeness, burn, lift end
	end
	return near(recent, point)
end

-- What the bricks of the body `id`, dying at `point`, are burnt to; nil for their own colours.
function blasts.BrickOf(id: number, point: Vector3): Color3?
	local ofBody = blasts.OfBody
	if not ofBody then return nil end
	local at, _, burn = ofBody(id, point)
	return if at and burn then burn.Brick else nil
end

-- Blasts of a scene apart from the match (the shop's: its bodies are none of the match's), with their own Add and Near.
function blasts.List(): {
	Add: (Vector3, number, TBurn?, number?) -> (),
	Near: (Vector3) -> (Vector3?, number, TBurn?, number),
}
	local list: { TBlast } = {}
	return {
		Add = function(at: Vector3, radius: number, burn: TBurn?, lift: number?)
			add(list, at, radius, burn, lift)
		end,
		Near = function(point: Vector3): (Vector3?, number, TBurn?, number)
			return near(list, point)
		end,
	}
end

return blasts
