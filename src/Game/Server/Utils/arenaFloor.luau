-- A floor anywhere in the arena, for what comes out of it all over the map (the console's random spawns, a horde).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local NavService = require(ServerScriptService.Server.Services.NavService)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)

local arenaFloor = {}

-- Tries at a floor the field reaches before one is taken anyway.
local TRIES = 40
local anyRandom = Random.new()

-- A floor anywhere, one `field` (the first standing player's, when nil) reaches when it can find one; nil before the
-- arena is baked. `random`: whose draws, for the same floors every time (anybody's, when nil).
function arenaFloor.Random(field: NavService.TNavField?, random: Random?): vector?
	local nav = ArenaCore.Nav
	if not nav then return nil end
	local reached = field
	if not reached then
		local _, first = next(NavService.CharacterFields)
		reached = first
	end

	local draws = random or anyRandom
	local fallback: vector? = nil
	for _ = 1, TRIES do
		local cell = draws:NextInteger(0, nav.Width * nav.Depth - 1)
		local layers = buffer.readu8(nav.CellLayerCount, cell)
		if layers == 0 then continue end
		local node = buffer.readu32(nav.CellFirstNode, cell * 4) + draws:NextInteger(0, layers - 1)
		local x, z = ArenaCore.NodeXZ(nav, node)
		local at = vector.create(x, ArenaCore.NodeHeight(nav, node), z)
		if not reached or not reached.IsReady or buffer.readu32(reached.Dist, node * 4) ~= NavService.INF then
			return at
		end
		fallback = fallback or at
	end

	return fallback
end

return arenaFloor
