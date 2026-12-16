-- Whether something may be set down on a node of the map (a chest for sale, a weapon pad): some player's field reaches
-- it, so it is never a roof or a ledge nothing climbs to, and its floor runs level round it. Its room overhead and its
-- walls are asked apart (mapRoom: queries of the map).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NavService = require(script.Parent.Parent.Services.NavService)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)

local levelFloor = {}

-- Eight points `reach` studs round a middle, for At.
function levelFloor.Footprint(reach: number): { vector }
	local around = table.create(8)
	for i = 0, 7 do
		local angle = i * math.pi / 4
		around[i + 1] = vector.create(math.cos(angle) * reach, 0, math.sin(angle) * reach)
	end
	return around
end

-- The floor of `node`, level within `level` studs at every point of `footprint` round it; nil when it is not.
function levelFloor.At(nav: ArenaCore.TNavGrid, node: number, footprint: { vector }, level: number): vector?
	local isReached = false
	for _, field in NavService.CharacterFields do
		if field.IsReady and buffer.readu32(field.Dist, node * 4) ~= NavService.INF then
			isReached = true
			break
		end
	end
	if not isReached then return nil end

	local x, z = ArenaCore.NodeXZ(nav, node)
	local y = ArenaCore.NodeHeight(nav, node)
	for _, offset in footprint do
		local other = ArenaCore.NodeAt(nav, x + offset.x, y + level, z + offset.z, 0)
		if other == ArenaCore.NO_NODE or math.abs(ArenaCore.NodeHeight(nav, other) - y) > level then return nil end
	end

	return vector.create(x, y, z)
end

return levelFloor
