-- The blasts this client drew a moment ago (a rocket's, gunFx; a fireball's, fireballFx), so what they kill is thrown
-- away from them: the kill reaches this client a round trip after its own blast, so a blast is kept for HOLD_SECONDS.
-- A blast of fire also sets what it throws burning (TBurn). A leaf: the effects write it, EnemiesController reads it
-- as a body falls.
local blasts = {}

local Tune = table.freeze({
	HOLD_SECONDS = 0.8,
	-- A body this many radii out of a blast's middle or more is not its.
	REACH = 1.15,
})

-- What a blast of fire does to a body it throws: the colour its corpse burns to in place of the ash, and its thrown
-- ragdoll (the corpse's body, Client/Utils/ragdoll's) handed over to be drawn burning.
export type TBurn = { AshColor: Color3, OnThrown: (body: any) -> () }

type TBlast = { At: Vector3, Radius: number, Until: number, Burn: TBurn? }

local recent: { TBlast } = {}

-- A blast of `radius` studs at `at`, now; `burn` for one of fire.
function blasts.Add(at: Vector3, radius: number, burn: TBurn?)
	local now = os.clock()
	for index = #recent, 1, -1 do
		if recent[index].Until > now then continue end
		recent[index] = recent[#recent]
		recent[#recent] = nil
	end
	recent[#recent + 1] = { At = at, Radius = radius, Until = now + Tune.HOLD_SECONDS, Burn = burn }
end

-- The nearest recent blast round `point`: its middle, how near `point` is to it (1 at its middle, 0 at its edge) and
-- its fire, or nil.
function blasts.Near(point: Vector3): (Vector3?, number, TBurn?)
	if #recent == 0 then return nil, 0, nil end

	local now = os.clock()
	local best, closeness, burn = nil, 0, nil
	for _, blast in recent do
		if blast.Until <= now then continue end
		local share = 1 - (point - blast.At).Magnitude / (blast.Radius * Tune.REACH)
		if share > closeness then
			best, closeness, burn = blast.At, share, blast.Burn
		end
	end

	return best, closeness, burn
end

return blasts
