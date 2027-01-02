-- The tide of a giant's fight (PlanDeep.md section 8): as he comes the lava leaves his pool and takes every floor of the map but
-- a ring of platforms round him (the field files' `Course`), and as he dies it falls back from him outward. Pure answers for
-- both sides: the platforms, where the lava's edge is at any second of it, and the crowd's floor lifted to a platform's top
-- without a bake (none is more than a step over the floor it stands on, so every link of the grid holds).
--
-- DeepService runs it and burns by it, DeepController runs this client's, coreLava draws it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local giantScenes = require(ReplicatedStorage.Shared.Utils.giantScenes)

local coreTide = {}

-- Gone: there is none. Told: the platforms come up and he is on his way. Rise: from the start of his entrance. Up: it lies.
-- Fall: from his last hit. The numbers go on the wire (Deep.Told).
coreTide.EPhases = table.freeze({ Gone = 0, Told = 1, Rise = 2, Up = 3, Fall = 4 })
local EPhases = coreTide.EPhases

coreTide.Tune = table.freeze({
	-- Told this long before he comes.
	TOLD = 5,
	-- A platform comes up from DEPTH under its rest, each in COMES seconds and the last of them there by STANDS: the server's
	-- solid parts stand from then on.
	STANDS = 2.5,
	COMES = 1.3,
	DEPTH = 3,
	-- From the pool's edge to the farthest floor, and back.
	RISES = 2.3,
	FALLS = 6,
	-- The rise's share of the way by its time, to this power: slow over the ring, where it is watched.
	RISES_POWER = 1.4,
	-- A platform goes this long after the front of the fall has passed its middle, down in GOES seconds; the stones that stay are up
	-- this long after it has passed them.
	GOES_AFTER = 2.5,
	GOES = 1.3,
	STONES_AFTER = 0.9,
	-- And none before this, by his number: The Core's ending plays on them (TheEnd, over at 23.6), and who is on one over lava
	-- that stays is sent off it after.
	GOES_FROM = table.freeze({ [5] = 24.7 }) :: { [number]: number },
	-- When the front leaves the pool, seconds of his entrance: as both his hands come down, or as he breaks free (his Rise clip's
	-- blow), by his number in the run.
	RISES_AT = table.freeze({
		[2] = giantScenes.RealAt(giantScenes.Rise.CrystalA, 9.35),
		[3] = giantScenes.RealAt(giantScenes.Rise.Molten, 10.6),
		[4] = giantScenes.RealAt(giantScenes.Rise.Shattered, 11.4),
		[5] = giantScenes.RealAt(giantScenes.Rise.Core, 13.2),
	}) :: { [number]: number },
	-- When it begins to fall back, seconds from his last hit: his fall's blow, on his clip's own clock (his data's DeathDown); The
	-- Core's with his ending's ebb (TheEnd). In a scene (StoryScenesCore.GiantFall) its seconds start so that it is this as he comes down.
	FALLS_AT = table.freeze({
		[2] = giantScenes.Fall.Crystal.Falls,
		[3] = giantScenes.Fall.Molten.Falls,
		[4] = giantScenes.Fall.Shattered.Falls,
		[5] = giantScenes.Fall.Core.Falls,
	}) :: { [number]: number },
	-- A platform that sinks: stood on this long, it shakes for WARNS, is under for UNDER, and takes MOVES each way.
	SINKS_AFTER = 5,
	SINKS_WARNS = 1.5,
	SINKS_UNDER = 6,
	SINKS_MOVES = 0.4,
	-- Once the last of The Core's flood is under, his lava goes on rising by this much over where it lay, by map, in so long: the cave's
	-- over the rock pillar by his ring (top 9.9), which looked like a refuge.
	FLOOD_CLIMBS = table.freeze({ SpiderCave = 7.2, FossilDig = 3.4 }) :: { [string]: number },
	FLOOD_CLIMB_SECONDS = 5,
})
local Tune = coreTide.Tune

-- One solid of a platform: several may share a `Number` and are one platform.
export type TSlab = {
	MapName: string,
	Number: number,
	Frame: CFrame,
	Size: Vector3,
	-- From the slab's middle to its corners.
	Reach: number,
	-- Its middle, its half sizes and its ways as TopAt reads them.
	X: number,
	Y: number,
	Z: number,
	HalfX: number,
	HalfY: number,
	HalfZ: number,
	Right: vector,
	Up: vector,
	Look: vector,
	Near: { number },
	Sinks: boolean,
	-- Goes under with this level of The Core's flood.
	Level: number?,
	-- No platform of the fight but a stone over lava that stays: it stands once his has fallen back, until the next ground
	-- comes. IsWaves: from when its own ground lies still, and under while a tide is up.
	IsAfter: boolean,
	IsWaves: boolean,
}

local courses: { [coreField.TRow]: { TSlab } } = {}
local reaches: { [string]: number } = {}
local NONE: { TSlab } = table.freeze({}) :: any

-- The platforms of the giant fought on the ground of `stage`, none where its file has no Course: no tide then.
function coreTide.Course(mapName: string, stage: number): { TSlab }
	local raw = DeepCore.Raw(mapName, stage)
	if not raw or not raw.Course then return NONE end
	local known = courses[raw]
	if known then return known end
	local list: { TSlab } = {}
	for i, row in raw.Course do
		local size = Vector3.new(row.size[1], row.size[2], row.size[3])
		local frame = CFrame.new(table.unpack(row.rest, 1, 12))
		local right, up, look = frame.RightVector, frame.UpVector, frame.LookVector
		list[i] = {
			MapName = mapName,
			Number = row.n,
			Frame = frame,
			X = frame.X,
			Y = frame.Y,
			Z = frame.Z,
			HalfX = size.X / 2,
			HalfY = size.Y / 2,
			HalfZ = size.Z / 2,
			Right = vector.create(right.X, right.Y, right.Z),
			Up = vector.create(up.X, up.Y, up.Z),
			Look = vector.create(look.X, look.Y, look.Z),
			Size = size,
			Reach = size.Magnitude / 2,
			Near = row.near or {},
			Sinks = row.sinks == true,
			Level = row.level,
			IsAfter = row.after == true or row.waves == true,
			IsWaves = row.waves == true,
		}
	end
	courses[raw] = list
	return list
end

-- How high the slab's top is at (x, z), nil off it by more than `past`. In plain numbers: asked for every node under every one.
function coreTide.TopAt(slab: TSlab, x: number, z: number, past: number?): number?
	local over = past or 0
	local dx, dz = x - slab.X, z - slab.Z
	local reach = slab.Reach + over
	if dx * dx + dz * dz > reach * reach then return nil end
	local right, up, look = slab.Right, slab.Up, slab.Look
	-- From the slab's middle up to its top's plane over (x, z).
	local dy = (slab.HalfY - dx * up.x - dz * up.z) / up.y
	if math.abs(dx * right.x + dy * right.y + dz * right.z) > slab.HalfX + over then return nil end
	if math.abs(dx * look.x + dy * look.y + dz * look.z) > slab.HalfZ + over then return nil end
	return slab.Y + dy
end

-- The slab of `course` (x, z) is over, the highest where two are, and its top there.
function coreTide.SlabAt(course: { TSlab }, x: number, z: number, past: number?): (TSlab?, number)
	local best: TSlab?, bestTop = nil, -math.huge
	for _, slab in course do
		local top = coreTide.TopAt(slab, x, z, past)
		if top and top > bestTop then
			best, bestTop = slab, top
		end
	end
	return best, bestTop
end

local function eased(share: number): number
	local u = math.clamp(share, 0, 1)
	return 1 - (1 - u) * (1 - u)
end

-- How far under its rest a platform still is, `seconds` into Told: they come one a little after the other.
function coreTide.Under(slab: TSlab, seconds: number): number
	-- Any order but their own, the same on every side.
	local late = slab.Number * 0.618 % 1 * (Tune.STANDS - Tune.COMES)
	return Tune.DEPTH * (1 - eased((seconds - late) / Tune.COMES))
end

-- The same of one that sinks, `seconds` since that was told.
function coreTide.SinkUnder(seconds: number): number
	local down = eased((seconds - Tune.SINKS_WARNS) / Tune.SINKS_MOVES)
	local up = eased((seconds - Tune.SINKS_WARNS - Tune.SINKS_UNDER + Tune.SINKS_MOVES) / Tune.SINKS_MOVES)
	return Tune.DEPTH * (down - up)
end

-- The farthest floor from the pool's middle on the map being played.
function coreTide.Reach(mapName: string): number
	local known = reaches[mapName]
	if known then return known end
	local nav, pool = ArenaCore.Nav, DeepCore.PoolOf(mapName)
	if not nav or not pool then return 0 end
	local far = 0
	for node = 0, nav.NodeCount - 1 do
		local x, z = ArenaCore.NodeXZ(nav, node)
		local dx, dz = x - pool.Center.X, z - pool.Center.Z
		far = math.max(far, dx * dx + dz * dz)
	end
	local reach = math.sqrt(far) + nav.CellSize
	reaches[mapName] = reach
	return reach
end

-- How far the front has run at `seconds` of `phase`, 0 to 1 of the way from the pool's edge to the farthest floor: of the rise it
-- is lava behind it, of the fall it is floor behind it.
function coreTide.Share(phase: number, seconds: number, boss: number): number
	if phase == EPhases.Rise then
		return math.clamp((seconds - (Tune.RISES_AT[boss] or 0)) / Tune.RISES, 0, 1) ^ Tune.RISES_POWER
	elseif phase == EPhases.Fall then
		return math.clamp((seconds - (Tune.FALLS_AT[boss] or 0)) / Tune.FALLS, 0, 1)
	end
	return if phase == EPhases.Up then 1 else 0
end

-- The same in studs from the pool's middle.
function coreTide.Front(mapName: string, phase: number, seconds: number, boss: number): number
	local pool = DeepCore.PoolOf(mapName)
	local from = if pool then pool.Radius else 0
	return from + math.max(coreTide.Reach(mapName) - from, 0) * coreTide.Share(phase, seconds, boss)
end

-- How long `phase` lasts, math.huge for one that something else ends.
function coreTide.Length(phase: number, boss: number): number
	if phase == EPhases.Rise then return (Tune.RISES_AT[boss] or 0) + Tune.RISES end
	if phase == EPhases.Fall then
		return math.max((Tune.FALLS_AT[boss] or 0) + Tune.FALLS, (Tune.GOES_FROM[boss] or 0) + Tune.GOES)
	end
	return math.huge
end

-- When the front of the fall passes the middle of `slab`, seconds of it.
function coreTide.PassedAt(slab: TSlab, boss: number): number
	local from = Tune.FALLS_AT[boss] or 0
	local pool = DeepCore.PoolOf(slab.MapName)
	if not pool then return from end
	local off = (slab.Frame.Position - pool.Center) * Vector3.new(1, 0, 1)
	local way = math.max(coreTide.Reach(slab.MapName) - pool.Radius, 1)
	return from + math.clamp((off.Magnitude - pool.Radius) / way, 0, 1) * Tune.FALLS
end

-- When a platform goes down into the floor again, seconds of the fall: its solid part is gone from then on.
function coreTide.GoesAt(slab: TSlab, boss: number): number
	return math.max(coreTide.PassedAt(slab, boss) + Tune.GOES_AFTER, Tune.GOES_FROM[boss] or 0)
end

-- The second of the fall the stones that stay stand from.
function coreTide.StonesAt(course: { TSlab }, boss: number): number
	local last = 0
	for _, slab in course do
		if slab.IsAfter then last = math.max(last, coreTide.PassedAt(slab, boss) + Tune.STONES_AFTER) end
	end
	return last
end

-- How far under its rest it is at `seconds` of the fall.
function coreTide.FallUnder(slab: TSlab, seconds: number, boss: number): number
	local u = math.clamp((seconds - coreTide.GoesAt(slab, boss)) / Tune.GOES, 0, 1)
	return Tune.DEPTH * u * u
end

-- Whether the tide's lava lies over the floor at (x, z), the platforms apart.
function coreTide.IsWet(mapName: string, phase: number, seconds: number, boss: number, x: number, z: number): boolean
	if phase == EPhases.Up then return true end
	if phase ~= EPhases.Rise and phase ~= EPhases.Fall then return false end
	local pool = DeepCore.PoolOf(mapName)
	if not pool then return false end
	local dx, dz = x - pool.Center.X, z - pool.Center.Z
	local front = coreTide.Front(mapName, phase, seconds, boss)
	local isBehind = dx * dx + dz * dz <= front * front
	return isBehind == (phase == EPhases.Rise)
end

-- How far his lava stands over where it lay, `seconds` after the last of The Core's flood went under.
function coreTide.FloodClimb(mapName: string, seconds: number): number
	local u = math.clamp(seconds / Tune.FLOOD_CLIMB_SECONDS, 0, 1)
	return (Tune.FLOOD_CLIMBS[mapName] or 0) * u * u * (3 - 2 * u)
end

-- ============================== The crowd's floor

-- The heights the lifted nodes had, by node: what gives them back (Lower) and what the lava lies on.
export type TLifted = { [number]: number }

-- The cells of `nav` a slab may be over: from (x0, z0) to (x1, z1).
local function cellsUnder(nav: ArenaCore.TNavGrid, slab: TSlab): (number, number, number, number)
	local frame, half = slab.Frame, slab.Size / 2
	local right, up, look = frame.RightVector, frame.UpVector, frame.LookVector
	local reachX = math.abs(right.X) * half.X + math.abs(up.X) * half.Y + math.abs(look.X) * half.Z
	local reachZ = math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(look.Z) * half.Z
	local middle = frame.Position
	local x0, z0 = ArenaCore.CellOf(nav, middle.X - reachX, middle.Z - reachZ)
	local x1, z1 = ArenaCore.CellOf(nav, middle.X + reachX, middle.Z + reachZ)
	return math.max(x0, 0), math.max(z0, 0), math.min(x1, nav.Width - 1), math.min(z1, nav.Depth - 1)
end

-- Every node of `nav` whose cell's middle is under `slab` stands at its top.
function coreTide.Lift(nav: ArenaCore.TNavGrid, slab: TSlab, lifted: TLifted)
	local x0, z0, x1, z1 = cellsUnder(nav, slab)
	for cz = z0, z1 do
		for cx = x0, x1 do
			local top = coreTide.TopAt(slab, nav.OriginX + cx * nav.CellSize, nav.OriginZ + cz * nav.CellSize)
			if not top then continue end
			local cell = cz * nav.Width + cx
			local first = buffer.readu32(nav.CellFirstNode, cell * 4)
			for node = first, first + buffer.readu8(nav.CellLayerCount, cell) - 1 do
				local height = buffer.readf32(nav.NodeHeight, node * 4)
				-- The floor it stands on, never one over it or far under; of two slabs over one cell, the higher.
				local floor = lifted[node] or height
				if floor > top or top - floor > ArenaCore.MAX_STEP then continue end
				if height < top then
					lifted[node] = floor
					buffer.writef32(nav.NodeHeight, node * 4, top)
				end
				break
			end
		end
	end
end

-- The nodes of `nav` that stand at the top of `slab`.
function coreTide.NodesAt(nav: ArenaCore.TNavGrid, slab: TSlab): { number }
	local list: { number } = {}
	local x0, z0, x1, z1 = cellsUnder(nav, slab)
	for cz = z0, z1 do
		for cx = x0, x1 do
			local top = coreTide.TopAt(slab, nav.OriginX + cx * nav.CellSize, nav.OriginZ + cz * nav.CellSize)
			if not top then continue end
			local cell = cz * nav.Width + cx
			local first = buffer.readu32(nav.CellFirstNode, cell * 4)
			for node = first, first + buffer.readu8(nav.CellLayerCount, cell) - 1 do
				if math.abs(buffer.readf32(nav.NodeHeight, node * 4) - top) < 0.1 then table.insert(list, node) end
			end
		end
	end
	return list
end

-- Those of `lifted` under `slab` (all of them with none) at their own height again.
function coreTide.Lower(nav: ArenaCore.TNavGrid, lifted: TLifted, slab: TSlab?)
	if not slab then
		for node, height in lifted do
			buffer.writef32(nav.NodeHeight, node * 4, height)
		end
		table.clear(lifted)
		return
	end
	local x0, z0, x1, z1 = cellsUnder(nav, slab)
	for cz = z0, z1 do
		for cx = x0, x1 do
			if not coreTide.TopAt(slab, nav.OriginX + cx * nav.CellSize, nav.OriginZ + cz * nav.CellSize) then
				continue
			end
			local cell = cz * nav.Width + cx
			local first = buffer.readu32(nav.CellFirstNode, cell * 4)
			for node = first, first + buffer.readu8(nav.CellLayerCount, cell) - 1 do
				local height = lifted[node]
				if not height then continue end
				lifted[node] = nil
				buffer.writef32(nav.NodeHeight, node * 4, height)
			end
		end
	end
end

-- From `was` standing to `now`, on the nodes of the ones that changed alone. Both keep their course's order.
function coreTide.Restand(nav: ArenaCore.TNavGrid, was: { TSlab }, now: { TSlab }, lifted: TLifted)
	local stands: { [TSlab]: true }, stood: { [TSlab]: true } = {}, {}
	for _, slab in now do
		stands[slab] = true
	end
	local left: { TSlab } = {}
	for _, slab in was do
		stood[slab] = true
		if stands[slab] then continue end
		table.insert(left, slab)
		coreTide.Lower(nav, lifted, slab)
	end
	for _, slab in now do
		local isOwed = not stood[slab]
		-- One that stays may share a cell with one that went.
		for _, gone in left do
			if (gone.Frame.Position - slab.Frame.Position).Magnitude < gone.Reach + slab.Reach then isOwed = true end
		end
		if isOwed then coreTide.Lift(nav, slab, lifted) end
	end
end

return table.freeze(coreTide)
