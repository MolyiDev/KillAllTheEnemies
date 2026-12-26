-- Where the floor is open: the holes that stand in it now (boreHoles tells). The map's own floor over one is only out of
-- sight, so a ray still finds it: what falls or comes up out of the floor asks here first, and never lies on the air.
local floorGaps = {}

-- A piece this far outside the edge still goes over it.
local LIP = 0.6
-- A floor further than this over a hole's own is another storey, whole.
local STOREY = 5

type TGap = { At: Vector3, Reach: number }
local gaps: { [any]: TGap } = {}

-- `key`: whose it is, to close it by.
function floorGaps.Open(key: any, at: Vector3, reach: number)
	gaps[key] = { At = at, Reach = reach + LIP }
end

function floorGaps.Close(key: any)
	gaps[key] = nil
end

function floorGaps.IsOver(at: Vector3): boolean
	for _, gap in gaps do
		if at.Y > gap.At.Y + STOREY then continue end
		local x, z = at.X - gap.At.X, at.Z - gap.At.Z
		if x * x + z * z < gap.Reach * gap.Reach then return true end
	end
	return false
end

return floorGaps
