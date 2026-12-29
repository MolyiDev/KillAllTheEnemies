-- What the shattered giants' blows throw out (coreGiantLayers'), by how near the player's eye they land: one at the lens keeps its light and its small bricks,
-- and none of its big pixels and puffs, which would lie over half the view while there is a blow to read; one a little further off throws its big ones away
-- from the eye. In a scene all of it is thrown: its camera frames it.
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local nearView = require(script.Parent.Parent.Parent.GlobalClient.Utils.nearView)

local shatteredBurst = {}

local Tune = table.freeze({
	-- Nearer than this none of the big ones; nearer than that they go the other way (the widest is 4 studs, and flies about 10).
	NEAR = 8,
	BEYOND = 18,
	-- How far up they are thrown as they go away from the eye.
	RISES = 0.45,
})

-- What fills the view from near: over a stud wide, and slow.
local BIG: { [string]: boolean } = table.freeze({
	Chunks = true,
	Violet = true,
	VioletShade = true,
	Dust = true,
	Press = true,
	Soot = true,
})

-- As coreGiantLayers.Throw: `layers` ({ name, count } each) out of `at`, round `way`.
function shatteredBurst.Throw(at: Vector3, way: Vector3?, layers: { { any } })
	local off = at - nearView.Eye()
	local away = off.Magnitude
	if away >= Tune.BEYOND then
		coreGiantLayers.Throw(at, way, layers)
		return
	end
	local small, chunks = {}, nil
	for _, layer in layers do
		if away < Tune.NEAR and BIG[layer[1]] then continue end
		if layer[1] == "Chunks" then
			chunks = layer
		else
			table.insert(small, layer)
		end
	end
	if #small > 0 then coreGiantLayers.Throw(at, way, small) end
	if not chunks then return end
	local level = off * Vector3.new(1, 0, 1)
	coreGiantLayers.Throw(
		at,
		(if level.Magnitude > 0.1 then level.Unit else Vector3.zero) + Vector3.yAxis * Tune.RISES,
		{ chunks }
	)
end

return shatteredBurst
