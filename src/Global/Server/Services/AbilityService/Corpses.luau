-- What Corpse Lance fires from: the piles of bones lying on the field (what the Grasp of the Grave pulled under, a
-- Doomsday guard fallen apart). A leaf: the kinds lay piles and take spikes, and no kind reads another. A pile is drawn
-- by every client (Abilities.BonePilesLaid). Where a body only died is not kept: nothing is drawn there, so a spike
-- out of it came out of nothing (the user's, 2026-12-05).
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)

local ServerNetworkAbilities = Network.Server.Abilities

local Corpses = {}

-- What left a pile, on the wire.
Corpses.GRASP = 1
Corpses.GUARD = 2
Corpses.DOOM = 3
local Tune = table.freeze({
	-- A pile's spikes burst out this far round its middle.
	PILE_SPREAD = 1.6,
	-- A body the Grasp of the Grave struck counts as its kill this long after.
	GRASPED_SECONDS = 0.6,
})

-- A pile spikes can be fired from: where, until when, how many it has left and its id on the wire.
type TSpot = { At: vector, Until: number, Spikes: number, Pile: number }

local spots: { TSpot } = {}
-- The field's clock until which a body counts as struck by a Grasp (whose kills leave more bones).
local grasped: { [any]: number } = {}
local nextPile = 0
-- Scratch for Take: the spots in reach and how far each is.
local near: { TSpot } = {}
local distances: { [TSpot]: number } = {}
local gone: { number } = {}

local function prune(now: number)
	for index = #spots, 1, -1 do
		if spots[index].Until > now then continue end
		spots[index] = spots[#spots]
		spots[#spots] = nil
	end
end

-- Piles of bones left at `places` by `cause` (GRASP, GUARD), each worth `spikes` and lying `seconds`: every client
-- draws them.
function Corpses.Lay(places: { vector }, cause: number, spikes: number, seconds: number, now: number)
	if #places == 0 then return end
	local ids = table.create(#places)
	local wire = table.create(#places)

	for index, at in places do
		nextPile = nextPile % 65535 + 1
		ids[index] = nextPile
		wire[index] = at
		spots[#spots + 1] = { At = at, Until = now + seconds, Spikes = spikes, Pile = nextPile }
	end

	ServerNetworkAbilities.BonePilesLaid.FireAll(ids, wire :: any, cause, seconds)
end

-- `bodies` were struck by a Grasp of the Grave at `now`: dying soon after, they are its kills.
function Corpses.Grasped(bodies: { any }, now: number)
	for _, body in bodies do
		grasped[body] = now + Tune.GRASPED_SECONDS
	end
end

-- Whether `body` dying `now` is a Grasp's kill.
function Corpses.WasGrasped(body: any, now: number): boolean
	local untilAt = grasped[body]
	if untilAt and now >= untilAt then grasped[body] = nil end
	return untilAt ~= nil and now < untilAt
end

-- `body` has left the field: its Grasp stamp goes with it.
function Corpses.Forget(body: any)
	grasped[body] = nil
end

-- Takes up to `most` spikes from the piles within `radius` of `center`, the nearest first: where each bursts out into
-- `froms` and the pile it is fired from into `piles`, both cleared first. A pile not emptied keeps what is left.
-- Returns how many.
function Corpses.Take(
	center: Vector3,
	radius: number,
	most: number,
	now: number,
	froms: { vector },
	piles: { number }
): number
	prune(now)
	table.clear(froms)
	table.clear(piles)
	table.clear(near)
	table.clear(distances)
	for _, spot in spots do
		local dx, dz = spot.At.x - center.X, spot.At.z - center.Z
		local distance2 = dx * dx + dz * dz
		if distance2 > radius * radius then continue end
		near[#near + 1] = spot
		distances[spot] = distance2
	end
	table.sort(near, function(a: TSpot, b: TSpot): boolean
		return distances[a] < distances[b]
	end)

	local count = 0
	for _, spot in near do
		if count >= most then break end
		local taken = math.min(spot.Spikes, most - count)
		for index = 1, taken do
			count += 1
			piles[count] = spot.Pile
			-- Round the pile, a spike a place: the golden angle, so any number of them spreads.
			local turn = index * 2.39996
			froms[count] = spot.At + vector.create(math.cos(turn), 0, math.sin(turn)) * Tune.PILE_SPREAD
		end
		spot.Spikes -= taken
		if spot.Spikes <= 0 then spot.Until = 0 end
	end

	prune(now)
	return count
end

-- A new run: every spot goes, and the clients' piles with them.
function Corpses.Clear()
	table.clear(gone)
	for _, spot in spots do
		gone[#gone + 1] = spot.Pile
	end
	table.clear(spots)
	table.clear(grasped)
	if #gone > 0 then ServerNetworkAbilities.BonePilesGone.FireAll(gone) end
end

return Corpses
