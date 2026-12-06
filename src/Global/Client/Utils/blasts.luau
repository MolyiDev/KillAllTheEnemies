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

-- The match's blasts (Add, Near); a scene apart from it keeps a List of its own.
local recent: { TBlast } = {}

local function add(list: { TBlast }, at: Vector3, radius: number, burn: TBurn?)
	local now = os.clock()
	for index = #list, 1, -1 do
		if list[index].Until > now then continue end
		list[index] = list[#list]
		list[#list] = nil
	end
	list[#list + 1] = { At = at, Radius = radius, Until = now + Tune.HOLD_SECONDS, Burn = burn }
end

local function near(list: { TBlast }, point: Vector3): (Vector3?, number, TBurn?)
	if #list == 0 then return nil, 0, nil end

	local now = os.clock()
	local best, closeness, burn = nil, 0, nil
	for _, blast in list do
		if blast.Until <= now then continue end
		local share = 1 - (point - blast.At).Magnitude / (blast.Radius * Tune.REACH)
		if share > closeness then
			best, closeness, burn = blast.At, share, blast.Burn
		end
	end

	return best, closeness, burn
end

-- A blast of `radius` studs at `at`, now; `burn` for one of fire.
function blasts.Add(at: Vector3, radius: number, burn: TBurn?)
	add(recent, at, radius, burn)
end

-- The nearest recent blast round `point`: its middle, how near `point` is to it (1 at its middle, 0 at its edge) and
-- its fire, or nil.
function blasts.Near(point: Vector3): (Vector3?, number, TBurn?)
	return near(recent, point)
end

-- Blasts of a scene apart from the match (the shop's: its bodies are none of the match's), with their own Add and Near.
function blasts.List(): { Add: (Vector3, number, TBurn?) -> (), Near: (Vector3) -> (Vector3?, number, TBurn?) }
	local list: { TBlast } = {}
	return {
		Add = function(at: Vector3, radius: number, burn: TBurn?)
			add(list, at, radius, burn)
		end,
		Near = function(point: Vector3): (Vector3?, number, TBurn?)
			return near(list, point)
		end,
	}
end

return blasts
