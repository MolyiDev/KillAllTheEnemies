-- Whether lava about to lie would shut a player in (FIGHT.md: never across the only way round him). Past wave 60 the floor gets
-- narrow, and whoever has a strip of lava on each side of them dies without a mistake. The floor they could still walk to is
-- counted over the nav grid, dry cells only (his lava, his pool's ring, the field's); a jump over lava does not count.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local NavService = require(ServerScriptService.Server.Services.NavService)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local Types = require(script.Parent.Types)
local Watch = require(script.Parent.Watch)

local Ways = {}

local Tune = table.freeze({
	-- Cells of dry floor (2 studs each way) that are room enough to get out of whatever comes next: a third of the ring round him.
	ROOM = 400,
	-- With less than that, a patch is let lie as long as it leaves this share of what they had.
	KEEPS = 0.7,
	-- Only whoever stands this near the patch is asked for.
	NEAR = 70,
	-- Floor the field takes within this many seconds is no way out.
	DRY = 4,
})

local STEPS = table.freeze({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } })

local field: Types.TField? = nil

function Ways.Bind(lent: Types.TField)
	field = lent
end

-- Whether `point` is in a patch of lava.
function Ways.IsIn(patch: Types.TPatch, point: vector): boolean
	local offset = (point - patch.At) * vector.create(1, 0, 1)
	local to = patch.To
	if not to then return vector.magnitude(offset) < patch.Size end
	local along = (to - patch.At) * vector.create(1, 0, 1)
	local lengthSq = vector.dot(along, along)
	local u = if lengthSq > 0 then math.clamp(vector.dot(offset, along) / lengthSq, 0, 1) else 0
	return vector.magnitude(offset - along * u) < patch.Size / 2
end

-- Cells somebody at `feet` can walk to over dry floor, ROOM at most, with `new` lying too. In lava as they start, they get out
-- of it any way they like first.
local function roomOf(feet: vector, lava: Types.TLava, root: vector, new: Types.TPatch?): number
	local nav = ArenaCore.Nav
	if not nav then return Tune.ROOM end
	local cell = nav.CellSize
	local patches, ring = lava.Patches, lava.Ring
	local function isDry(at: vector): boolean
		if new and Ways.IsIn(new, at) then return false end
		for _, patch in patches do
			if Ways.IsIn(patch, at) then return false end
		end
		if ring then
			local _, out = Watch.Round(root, at)
			if out < ring.Reach then return false end
		end
		return not field or field.DryFor(at.x, at.z, at.y) > Tune.DRY
	end

	local startX = math.floor((feet.x - nav.OriginX) / cell + 0.5)
	local startZ = math.floor((feet.z - nav.OriginZ) / cell + 0.5)
	local start = ArenaCore.StepTarget(nav, startX, startZ, feet.y)
	-- On nothing the grid knows (in the air, on a thing): not this rule's to say.
	if start == ArenaCore.NO_NODE then return Tune.ROOM end
	local seen: { [number]: boolean } = { [start] = true }
	local queue = { { X = startX, Z = startZ, Y = ArenaCore.NodeHeight(nav, start), IsDry = false } }
	queue[1].IsDry = isDry(vector.create(nav.OriginX + startX * cell, queue[1].Y, nav.OriginZ + startZ * cell))
	local room = if queue[1].IsDry then 1 else 0
	local at = 1
	while at <= #queue and room < Tune.ROOM do
		local from = queue[at]
		at += 1
		for _, step in STEPS do
			local x, z = from.X + step[1], from.Z + step[2]
			local node = ArenaCore.StepTarget(nav, x, z, from.Y)
			if node == ArenaCore.NO_NODE or seen[node] then continue end
			seen[node] = true
			if buffer.readu8(NavService.Blocked, node) ~= 0 then continue end
			local y = ArenaCore.NodeHeight(nav, node)
			local isCellDry = isDry(vector.create(nav.OriginX + x * cell, y, nav.OriginZ + z * cell))
			if from.IsDry and not isCellDry then
				-- It may yet be come to out of the lava they stand in.
				seen[node] = nil
				continue
			end
			if isCellDry then
				room += 1
			end
			table.insert(queue, { X = x, Z = z, Y = y, IsDry = isCellDry })
		end
	end

	return room
end

-- Whether `new`, with what of his lies already, would shut somebody in.
function Ways.IsShutting(lava: Types.TLava, watch: Types.TWatch, root: vector, new: Types.TPatch): boolean
	local middle = if new.To then (new.At + new.To) / 2 else new.At
	for _, watched in watch.List do
		if vector.magnitude(watched.Feet - middle) > Tune.NEAR then continue end
		local room = roomOf(watched.Feet, lava, root, new)
		if room >= Tune.ROOM then continue end
		if room < Tune.KEEPS * roomOf(watched.Feet, lava, root) then return true end
	end

	return false
end

return Ways
