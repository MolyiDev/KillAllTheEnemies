-- Where a drill as big as a house can come in through a map's rock roof and leave a hole behind it (the mission's drill, the
-- Gem Drill; the clients draw it with drillBore and boreHoles): floor its hull and its feet have room on, rock overhead high
-- enough to come free of, with no great step across its mouth, and for some none of the places the map keeps for what
-- drills there. The map alone is asked, never who stands on it, so where few spots fit they are worked out
-- once an arena (a scan, some of the nav grid a frame).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local mapRoom = require(script.Parent.mapRoom)

local roofSites = {}

-- Floor this much over or under the rest is a step.
local LEVEL = 0.3
-- A roof of slabs is all steps: the clients cut a hole through one this high and wall it up beside it (rockCut).
local ROOF_STEP = 8
-- A roof is looked for from this far over the floor to this far up.
local LOOK_FROM = 4
local LOOK_UP = 200
-- Half the biggest hole the map keeps (boreHoles' SHAFT).
local KEPT_HALF = 8
-- The cobwebs in the steps of the roof (tools/maps/webs.py).
local CORNERS = "Corners"

export type TSpec = {
	-- Its hull: half across and how tall, off its floor. Its four feet: how far out on each axis, half across and how tall.
	Body: number,
	BodyTall: number,
	FootOut: number,
	Foot: number,
	FootTall: number,
	-- Flat floor this far each way.
	Flat: number,
	-- The least height of the rock.
	Roof: number,
	-- Its hole: its mouth each way, and across the corners (x + z); its shaft, half across.
	Mouth: number,
	Corner: number,
	Shaft: number,
	-- Whether it keeps off every place the map keeps for what drills: the giant has too little room to, and may open its hole
	-- over one (boreHoles.Make).
	KeepsOff: boolean,
}

export type TScan = { Spec: TSpec, Arena: Instance?, Next: number, Spots: { vector }, IsDone: boolean }

local params: RaycastParams? = nil
local paramsOf: Instance? = nil

local function ceilingOf(): Instance?
	local arena = Workspace:FindFirstChild("Arena")
	return if arena then arena:FindFirstChild("Ceiling") else nil
end

-- Whether the map played has a rock roof: what falls out of the sky elsewhere comes another way, or not at all.
function roofSites.HasRoof(): boolean
	return ceilingOf() ~= nil
end

-- How far over the floor point the rock that is seen is, nil with none over it: a map may hang invisible slabs under it, and
-- the clients cut their hole in what is seen (bore.RoofOver, the same ray).
local function roofOver(ceiling: Instance, x: number, y: number, z: number): number?
	local cast = params
	if not cast or paramsOf ~= ceiling then
		cast = RaycastParams.new()
		cast.FilterType = Enum.RaycastFilterType.Include
		cast.FilterDescendantsInstances = { ceiling }
		params, paramsOf = cast, ceiling
	end
	local hit, distance = sightCast(Vector3.new(x, y + LOOK_FROM, z), Vector3.new(0, LOOK_UP, 0), cast)
	return if hit then distance + LOOK_FROM else nil
end

-- Whether what comes down over `at`, `half` studs each way, would come through a web of the map's (its `Silk`, whose
-- meshes stand square to the world; the cobwebs up in the roof's corners, one mesh over all of the map, are not asked).
local function isUnderSilk(at: vector, half: number): boolean
	local arena = Workspace:FindFirstChild("Arena")
	local silk = if arena then arena:FindFirstChild("Silk") else nil
	if not silk then return false end
	for _, web in silk:GetChildren() do
		if not web:IsA("BasePart") or string.find(web.Name, CORNERS, 1, true) then continue end
		local middle, size = web.Position, web.Size
		if math.abs(middle.X - at.x) < size.X / 2 + half and math.abs(middle.Z - at.z) < size.Z / 2 + half then
			return true
		end
	end
	return false
end

local function isKept(at: vector, half: number): boolean
	local arena = Workspace:FindFirstChild("Arena")
	local places = if arena then arena:FindFirstChild("Places") else nil
	if not places then return false end
	for _, place in places:GetChildren() do
		if not place:IsA("PVInstance") then continue end
		local away = place:GetPivot().Position
		if math.abs(away.X - at.x) < half + KEPT_HALF and math.abs(away.Z - at.z) < half + KEPT_HALF then
			return true
		end
	end
	return false
end

-- Whether the rock over `at` keeps within a step of `roof` right across `spec`'s mouth.
local function isEven(ceiling: Instance, spec: { Mouth: number, Corner: number }, at: vector, roof: number): boolean
	for _, share in { 1, 0.55 } do
		-- Eight-sided: the middle of a flat and both its corners, four ways round.
		local reach, side = spec.Mouth * share, math.min(spec.Corner - spec.Mouth, spec.Mouth) * share
		for _, across in { -side, 0, side } do
			for turn = 0, 3 do
				local x = if turn % 2 == 0 then reach else -across
				local z = if turn % 2 == 0 then across else reach
				local way = if turn >= 2 then -1 else 1
				local height = roofOver(ceiling, at.x + x * way, at.y, at.z + z * way)
				if not height or math.abs(height - roof) > ROOF_STEP then return false end
			end
		end
	end
	return true
end

-- Whether the rock over `at` is even enough right across a mouth of `spec`'s for a hole to be cut there: all that what smashes
-- down through it with no drill asks (the totem). Always under a sky.
function roofSites.IsEvenOver(at: vector, spec: { Mouth: number, Corner: number }): boolean
	local ceiling = ceilingOf()
	if not ceiling then return true end
	local roof = roofOver(ceiling, at.x, at.y, at.z)
	return roof ~= nil and not isUnderSilk(at, spec.Mouth) and isEven(ceiling, spec, at, roof)
end

-- Whether what `spec` says can come in, stand and go on the floor at `at`, for all the map has to say.
function roofSites.IsFit(spec: TSpec, at: vector): boolean
	local ceiling = ceilingOf()
	if not ceiling then return true end
	local roof = roofOver(ceiling, at.x, at.y, at.z)
	if not roof or roof < spec.Roof or spec.KeepsOff and isKept(at, spec.Shaft) then return false end
	if isUnderSilk(at, spec.Shaft) or not isEven(ceiling, spec, at, roof) then return false end

	if not mapRoom.IsBare(at, Vector3.new(spec.Body * 2, spec.BodyTall, spec.Body * 2), 1) then return false end
	for _, x in { -spec.FootOut, spec.FootOut } do
		for _, z in { -spec.FootOut, spec.FootOut } do
			local foot = vector.create(at.x + x, at.y, at.z + z)
			local floor = ArenaCore.GetFloorY(foot.x, foot.z, at.y + ArenaCore.MAX_STEP)
			if not floor or math.abs(floor - at.y) > 1 then return false end
			if not mapRoom.IsBare(foot, Vector3.new(spec.Foot * 2, spec.FootTall, spec.Foot * 2), 1) then
				return false
			end
		end
	end

	return true
end

-- Whether the floor round node (cx, cz) is flat `reach` studs each way.
local function isFlat(nav: ArenaCore.TNavGrid, cx: number, cz: number, y: number, reach: number): boolean
	local cells = math.floor(reach / nav.CellSize)
	for _, dx in { -cells, 0, cells } do
		for _, dz in { -cells, 0, cells } do
			local node = ArenaCore.StepTarget(nav, cx + dx, cz + dz, y)
			if node == ArenaCore.NO_NODE or math.abs(ArenaCore.NodeHeight(nav, node) - y) > LEVEL then return false end
		end
	end
	return true
end

function roofSites.NewScan(spec: TSpec): TScan
	return { Spec = spec, Arena = nil, Next = 0, Spots = {}, IsDone = false }
end

-- `count` more of the nav grid's nodes looked at, from the start again on another arena. What fits is in `Spots`, each a
-- node, whose even studs keep the floor's own studs whole round the hole cut there (rockCut). Returns whether the whole map
-- has been.
function roofSites.Scan(scan: TScan, count: number): boolean
	local arena = Workspace:FindFirstChild("Arena")
	if arena ~= scan.Arena then
		scan.Arena, scan.Next, scan.IsDone = arena, 0, false
		table.clear(scan.Spots)
	end
	local nav = ArenaCore.Nav
	if scan.IsDone or not nav or not arena then return scan.IsDone end

	local last = math.min(scan.Next + count, nav.NodeCount) - 1
	for node = scan.Next, last do
		local x, z = ArenaCore.NodeXZ(nav, node)
		local y = ArenaCore.NodeHeight(nav, node)
		local cx = math.round((x - nav.OriginX) / nav.CellSize)
		local cz = math.round((z - nav.OriginZ) / nav.CellSize)
		if not isFlat(nav, cx, cz, y, scan.Spec.Flat) then continue end
		local at = vector.create(x, y, z)
		if roofSites.IsFit(scan.Spec, at) then table.insert(scan.Spots, at) end
	end

	scan.Next = last + 1
	scan.IsDone = scan.Next >= nav.NodeCount
	return scan.IsDone
end

return roofSites
