-- The camera's shot of a party in its drop bay: from out in front (the pad's +Z, the way out), a little over head
-- height, the pods of every place framed side by side with their doors open toward it, so each member's pose reads
-- in its doorway. One pod is framed close; the row is framed as wide as it has places.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)

local Tune = table.freeze({
	FOV = 50,
	-- A pod from its floor to its aerial (studs), and the share of the screen's height it stands in.
	POD_HEIGHT = 11.7,
	POD_SHARE = 0.6,
	-- Room beside the outermost pods' middles (studs: half a pod and a little air), and the most of the screen's
	-- width the row may take.
	SIDE_ROOM = 5.6,
	WIDTH_SHARE = 0.82,
	-- The height the shot looks at over the pad's top (a seated body's chest), set this share of half the screen's
	-- height under the screen's middle: the queue's map card is over it and its clock under it.
	LOOK_HEIGHT = 4.6,
	DROP = 0.1,
	PITCH = math.rad(7),
	-- A root this near a seat (studs, flat) sits in it.
	ON_SPOT = 1.5,
})

local Shot = {}

Shot.FOV = Tune.FOV
-- The view glides onto the shot from no further than this (studs): past it there are walls on the way.
Shot.GLIDE_STUDS = 70

-- Where the pad's seats are in the world, for Taken. Pads never move, so this is worked out once per pad.
function Shot.SpotsOf(pad: BasePart): { Vector3 }
	local spots = table.create(#PadsCore.PODS)
	for index in PadsCore.PODS do
		spots[index] = PadsCore.SeatAt(pad, index).Position
	end
	return spots
end

-- Which of the seats (SpotsOf) a body sits in, as bits (place 1 is bit 0). Every frame on a pad, so each root's
-- Position, an engine read, is read once.
function Shot.Taken(spots: { Vector3 }, roots: { [Model]: BasePart }): number
	local taken = 0
	local nearSquared = Tune.ON_SPOT * Tune.ON_SPOT
	for _, root in roots do
		local position = root.Position
		for index, spot in spots do
			local offset = position - spot
			if offset.X * offset.X + offset.Z * offset.Z > nearSquared then continue end
			taken = bit32.bor(taken, bit32.lshift(1, index - 1))
			break
		end
	end

	return taken
end

-- The eye and the point it looks at for the places in `taken` (Taken's bits), on a viewport `aspect` wide for its
-- height. Nobody in a seat yet frames the first, where the host will sit. The shot stands in front of the middle of
-- what it frames.
function Shot.Frame(pad: BasePart, taken: number, aspect: number): (Vector3, Vector3)
	if taken == 0 then taken = 1 end

	local low, high, sumZ, count = math.huge, -math.huge, 0, 0
	for index, pod in PadsCore.PODS do
		if not bit32.btest(taken, bit32.lshift(1, index - 1)) then continue end
		low = math.min(low, pod.Position.X)
		high = math.max(high, pod.Position.X)
		sumZ += pod.Position.Z
		count += 1
	end

	local tanHalf = math.tan(math.rad(Tune.FOV) / 2)
	local fitHeight = Tune.POD_HEIGHT / (Tune.POD_SHARE * 2 * tanHalf)
	local fitWidth = ((high - low) / 2 + Tune.SIDE_ROOM) / (tanHalf * aspect * Tune.WIDTH_SHARE)
	local distance = math.max(fitHeight, fitWidth)

	-- In pad space, looking back at the bay from its front and down a little.
	local forward = Vector3.new(0, -math.sin(Tune.PITCH), -math.cos(Tune.PITCH))
	local up = Vector3.new(0, math.cos(Tune.PITCH), -math.sin(Tune.PITCH))
	local middle = Vector3.new((low + high) / 2, pad.Size.Y / 2 + Tune.LOOK_HEIGHT, sumZ / count)
	local eye = middle - forward * distance
	local look = middle + up * (Tune.DROP * tanHalf * distance)
	return pad.CFrame:PointToWorldSpace(eye), pad.CFrame:PointToWorldSpace(look)
end

return Shot
