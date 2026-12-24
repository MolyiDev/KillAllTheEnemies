-- Where the drop pods land (PodService): the arrival's arc, and a rest's pod by each player. A pod stands on a floor
-- the nav grid knows, level under its foot, with room for its body and a floor at its ramp's foot. The arrival is also
-- watched, so its arc lands only where the sky it falls out of and the whole way its camera takes (podViews) are clear.
-- A plain module: it keeps nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local NavService = require(script.Parent.Parent.NavService)
local arenaMap = require(script.Parent.Parent.Parent.Utils.arenaMap)
local mapRoom = require(script.Parent.Parent.Parent.Utils.mapRoom)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local podViews = require(ReplicatedStorage.Shared.Utils.podViews)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local Tune = table.freeze({
	-- A floor is looked for on the nav grid from FLOOR_LOOK over the height asked and kept within FLOOR_DROP of it; a
	-- pod's foot runs level within LEVEL, and its ramp's foot meets a floor within RAMP_STEP of its own.
	FLOOR_LOOK = 3,
	FLOOR_DROP = 6,
	LEVEL = 1,
	RAMP_STEP = 1.5,
	-- Its body's room clear of the map's parts (mapRoom), BODY_LIFT over its floor.
	BODY_ROOM = Vector3.new(8.4, 9, 8.4),
	BODY_LIFT = 1.5,
	-- The arrival's arc is tried at its landing, then every ARC_STEP studs on rings as far apart round it, out to
	-- ARC_FAR, turned about its middle by each of TURNS (radians): the first with every pod on a good floor and its
	-- whole view clear is taken, else the one that came nearest to it.
	ARC_STEP = 8,
	ARC_FAR = 120,
	-- The sky a pod falls out of and leaves by, clear this far from SKY_LIFT over its floor.
	SKY_REACH = 120,
	SKY_LIFT = 10,
	-- The camera's room clear of the map's parts, the moments of the turn asked about, and the share of it from which
	-- nothing may stand between the camera and its player. Their own view is taken at the game's usual zoom.
	EYE_ROOM = Vector3.new(3, 3, 3),
	TURN_SAMPLES = 10,
	TURN_SEES_FROM = 0.4,
	ZOOM = 12.5,
	HEAD = 1.5,
	TURNS = table.freeze({
		0,
		math.pi / 4,
		-math.pi / 4,
		math.pi / 2,
		-math.pi / 2,
		math.pi * 0.75,
		-math.pi * 0.75,
		math.pi,
	}),
	-- A rest's pod: rings round its player RING_STEP apart, RING_SAMPLES a ring, clear of every other pod by
	-- POD_GAP (middle to middle) and of every body by BODY_GAP. With no room out to REST_FAR (a player standing on a
	-- weapon pad, whose floor is held, at a chest, whose prompt's reach is, or in the trader robot's stall, which holds
	-- its pieces' floor and more), the rings go on RING_PAST further.
	RING_STEP = 2,
	RING_PAST = 40,
	RING_SAMPLES = 12,
	POD_GAP = 13,
	BODY_GAP = 9,
	-- The aircraft's old pad: its Landing attachment stood this far over the floor, its ramp opening toward +Z.
	HELIPAD_HEIGHT = 5.86,
})

-- A pod's foot, where the floor must run level.
local FOOTPRINT = table.freeze({
	Vector3.new(PodCore.RADIUS - 1, 0, 0),
	Vector3.new(-PodCore.RADIUS + 1, 0, 0),
	Vector3.new(0, 0, PodCore.RADIUS - 1),
	Vector3.new(0, 0, -PodCore.RADIUS + 1),
})

local Spots = {}

-- The map's own places for `count` pods, evenly about the trader robot's stall's middle with their doors toward it; nil on a
-- map that keeps none, and for more than a squad.
function Spots.Kept(count: number): { CFrame }?
	local frames = table.create(count)
	for index = 1, count do
		local frame = arenaMap.PlaceOf(`Pod{count}_{index}`)
		if not frame then return nil end
		frames[index] = frame
	end
	return frames
end

-- One of the map's places clear of every pod in `taken`, the nearest the middle first; nil with none.
function Spots.KeptBeside(taken: { CFrame }): CFrame?
	for count = 1, PodCore.SLOTS do
		local kept = Spots.Kept(count)
		if not kept then return nil end
		for _, frame in kept do
			local isTaken = false
			for _, other in taken do
				if (other.Position - frame.Position).Magnitude < Tune.POD_GAP then isTaken = true end
			end
			if not isTaken then return frame end
		end
	end
	return nil
end

-- The nav grid's node for the floor at (`x`, `z`) near height `y`, or ArenaCore.NO_NODE.
local function nodeNear(nav: ArenaCore.TNavGrid, x: number, y: number, z: number): number
	return ArenaCore.NodeAt(nav, x, y + Tune.FLOOR_LOOK, z, 0)
end

-- The floor's height at (`x`, `z`) near height `y` on the nav grid, or nil off it or on a blocked cell. With no grid
-- (a bare test place) every point is floor at `y`.
local function floorAt(x: number, y: number, z: number): number?
	local nav = ArenaCore.Nav
	if not nav or nav.NodeCount == 0 then return y end
	local node = nodeNear(nav, x, y, z)
	if node == ArenaCore.NO_NODE or buffer.readu8(NavService.Blocked, node) ~= 0 then return nil end
	local height = ArenaCore.NodeHeight(nav, node)
	if math.abs(height - y) > Tune.FLOOR_DROP then return nil end
	return height
end

-- `frame` set on the floor under it when a pod may stand there (level under its foot, room for its body, a floor at
-- its ramp's foot), or nil.
local function settled(frame: CFrame): CFrame?
	local at = frame.Position
	local height = floorAt(at.X, at.Y, at.Z)
	if not height then return nil end
	for _, offset in FOOTPRINT do
		local point = frame * offset
		local other = floorAt(point.X, height, point.Z)
		if not other or math.abs(other - height) > Tune.LEVEL then return nil end
	end

	local foot = frame * PodCore.FOOT
	local step = floorAt(foot.X, height, foot.Z)
	if not step or math.abs(step - height) > Tune.RAMP_STEP then return nil end

	local feet = Vector3.new(at.X, height, at.Z)
	local _, yaw = frame:ToOrientation()
	if not mapRoom.IsClear(feet :: any, Tune.BODY_ROOM, Tune.BODY_LIFT, yaw, PodCore.PROMPT_REACH) then return nil end
	return frame.Rotation + feet
end

-- The nav grid's floor at `at` or the nearest one under it, at any depth, or nil.
local function groundUnder(nav: ArenaCore.TNavGrid, at: Vector3): Vector3?
	local node = nodeNear(nav, at.X, at.Y, at.Z)
	return if node == ArenaCore.NO_NODE then nil else Vector3.new(at.X, ArenaCore.NodeHeight(nav, node), at.Z)
end

-- The floor a body stands on or is falling toward, from its root: the nav grid's under it, else the top of the map's
-- SpawnLocation. Never the root's own height: the arrival looks for floors near the height it is given, so a body still
-- dropping in, or pushed into the floor, found none and had its pod stood in the air or in the ground.
function Spots.FeetOf(root: BasePart): Vector3
	local feet = root.Position - Vector3.yAxis * PodCore.ROOT_HEIGHT
	local nav = ArenaCore.Nav
	if not nav or nav.NodeCount == 0 then return feet end
	local ground = groundUnder(nav, feet)
	if ground then return ground end

	local arena = Workspace:FindFirstChild("Arena")
	local spawn = if arena then arena:FindFirstChildWhichIsA("SpawnLocation", true) else nil
	if not spawn then return feet end
	warn(`[PodService] a body over no floor as it arrives (feet at {feet}): brought down from the map's SpawnLocation`)
	local top = spawn.CFrame * Vector3.new(0, spawn.Size.Y / 2, 0)
	return groundUnder(nav, top) or top
end

-- The landing frame the arrival is laid out on: on the floor, -Z the way the squad faces. The map's old helipad when
-- it has one (a floor made for landing on), else the middle of the squad's `feet` (FeetOf, at least one), facing
-- `look`.
function Spots.Landing(feet: { Vector3 }, look: Vector3): CFrame
	local arena = Workspace:FindFirstChild("Arena")
	local helipad = if arena then arena:FindFirstChild("Helipad", true) else nil
	local landing = if helipad then helipad:FindFirstChild("Landing", true) else nil
	if landing and landing:IsA("Attachment") then
		local frame = landing.WorldCFrame
		local floor = frame * Vector3.new(0, -Tune.HELIPAD_HEIGHT, 0)
		local out = (frame.ZVector * Vector3.new(1, 0, 1)).Unit
		return CFrame.lookAt(floor, floor + out)
	end

	local sum = Vector3.zero
	for _, at in feet do
		sum += at
	end
	local middle = sum / #feet
	local flat = look * Vector3.new(1, 0, 1)
	if flat.Magnitude < 1e-3 then flat = -Vector3.zAxis end
	return CFrame.lookAt(middle, middle + flat.Unit)
end

-- Whether nothing that can be seen of the map stands between two points.
local function isSeen(from: Vector3, to: Vector3): boolean
	return sightCast(from, to - from) == nil
end

-- Whether a pod can come down to `from` along `way`: a cave's roof over it is no wall (it drills through the rock).
local function isSkyOver(from: Vector3, way: Vector3): boolean
	local hit = sightCast(from, way * Tune.SKY_REACH)
	if not hit then return true end
	local arena = Workspace:FindFirstChild("Arena")
	local ceiling = if arena then arena:FindFirstChild("Ceiling") else nil
	return ceiling ~= nil and hit.Instance:IsDescendantOf(ceiling)
end

local function isEyeClear(eye: Vector3): boolean
	return mapRoom.IsClear((eye - Vector3.yAxis * Tune.EYE_ROOM.Y / 2) :: any, Tune.EYE_ROOM, 0)
end

-- The player's own view as the arrival hands back to it, stood at their ramp's foot (CameraController.ReturnPose).
local function ownView(frame: CFrame, pod: CFrame): CFrame
	local root = PodCore.FootRoot(pod).Position
	local subject = root + Vector3.yAxis * Tune.HEAD
	local toward = root + frame.LookVector * 10 - subject
	local look = Vector3.new(toward.X, toward.Y * 0.2, toward.Z).Unit
	local behind = (Vector3.yAxis * 0.2 - look).Unit
	return CFrame.lookAt(subject + behind * Tune.ZOOM, subject)
end

-- How far through what the arrival shows `pods` come before something of the map is in the way (a count of checks), and
-- whether they came through all of it: the sky over each, the front shot's eyes, and the turn round each player.
local function viewOf(pods: { CFrame }): (number, boolean)
	local passed = 0
	local lift = Vector3.yAxis * Tune.SKY_LIFT
	for _, pod in pods do
		local top = pod.Position + lift
		if not isSkyOver(top, PodCore.FallWay(pod)) or not isSkyOver(top, Vector3.yAxis) then return passed, false end
		passed += 1
	end

	local frame = podViews.Frame(pods)
	local front = podViews.Front(frame, pods)
	for _, eye in { front.Low, front.Far, front.Near, front.Squad, front.Last } do
		if not isEyeClear(eye) then return passed, false end
		for _, pod in pods do
			local body = PodCore.FootRoot(pod).Position
			if not isSeen(eye, body) or not isSeen(eye, pod.Position + lift / 2) then return passed, false end
		end
		passed += 1
	end

	for _, pod in pods do
		local pose = ownView(frame, pod)
		local body = PodCore.FootRoot(pod).Position
		local before = front.Last
		for sample = 1, Tune.TURN_SAMPLES do
			local u = sample / Tune.TURN_SAMPLES
			local eye = podViews.Turn(frame, front.Last, front.LastLook, pose, u)
			if not isEyeClear(eye) or not isSeen(before, eye) then return passed, false end
			if u >= Tune.TURN_SEES_FROM and not isSeen(eye, body) then return passed, false end
			before = eye
		end
		passed += 1
	end

	return passed, true
end

-- Each node's cost to walk to the floor at `at`, or nil with no grid or no floor there.
local function walkTo(at: Vector3): buffer?
	local nav = ArenaCore.Nav
	if not nav or nav.NodeCount == 0 then return nil end
	local node = nodeNear(nav, at.X, at.Y, at.Z)
	return if node == ArenaCore.NO_NODE then nil else NavService.DistTo(nav, node)
end

-- Whether the floor at `at` is joined to the one `walk` leads to: never a roof or an island nothing walks to.
local function isJoined(walk: buffer?, at: Vector3): boolean
	local nav = ArenaCore.Nav
	if not walk or not nav then return true end
	local node = nodeNear(nav, at.X, at.Y, at.Z)
	return node ~= ArenaCore.NO_NODE and buffer.readu32(walk, node * 4) ~= NavService.INF
end

-- `count` pods' frames on the arc about `middle`, and how many stand on a good floor (the others at `middle`'s
-- height). Nil once fewer than `least` can.
local function arcOn(middle: CFrame, count: number, walk: buffer?, least: number): ({ CFrame }?, number)
	local frames = table.create(count)
	local good = count
	for index = 1, count do
		local frame = PodCore.ArcFrame(middle, index, count)
		local onFloor = settled(frame)
		if not onFloor or not isJoined(walk, onFloor.Position) then
			good -= 1
			if good < least then return nil, good end
		end
		frames[index] = onFloor or frame
	end

	return frames, good
end

-- Each of `count` pods' frames on an arrival's arc: at `landing`, or as near it as there is room for the pods and for
-- the camera that shows them. Whether it found that room; without it, the best seen, a pod on no good floor standing at
-- the landing's height all the same. `squadAt`: a floor players stand on now, which the landing must be joined to.
function Spots.Arc(landing: CFrame, count: number, squadAt: Vector3): ({ CFrame }, boolean)
	-- Under a roof they drill in at the map's own places, the camera's way before them clear.
	local kept = if arenaMap.IsRoofed() then Spots.Kept(count) else nil
	if kept then return kept, true end

	local walk = walkTo(squadAt)
	local best: { CFrame } = {}
	local bestGood, bestPassed = 0, -1
	for reach = 0, Tune.ARC_FAR, Tune.ARC_STEP do
		local samples = math.max(math.ceil(2 * math.pi * reach / Tune.ARC_STEP), 1)
		for sample = 1, samples do
			local angle = sample * 2 * math.pi / samples
			local middle = landing * CFrame.new(math.cos(angle) * reach, 0, math.sin(angle) * reach)
			for _, turn in Tune.TURNS do
				local frames, good = arcOn(middle * CFrame.Angles(0, turn, 0), count, walk, bestGood)
				if not frames then continue end
				local passed, isClear = 0, false
				if good == count then
					passed, isClear = viewOf(frames)
				end
				if isClear then return frames, true end
				if good > bestGood or passed > bestPassed then
					best, bestGood, bestPassed = frames, good, passed
				end
			end
		end
	end

	return best, false
end

-- A rest's pod for the body at `feet`: on a ring round it, its door toward it, clear of the pods in `taken` and of
-- every body in `bodies` (feet). With no good floor, beside it all the same.
function Spots.Rest(feet: Vector3, taken: { CFrame }, bodies: { Vector3 }, random: Random): CFrame
	local podGap, bodyGap = Tune.POD_GAP * Tune.POD_GAP, Tune.BODY_GAP * Tune.BODY_GAP
	local start = random:NextNumber(0, 2 * math.pi)
	for reach = PodCore.REST_NEAR, PodCore.REST_FAR + Tune.RING_PAST, Tune.RING_STEP do
		for k = 1, Tune.RING_SAMPLES do
			local angle = start + (k - 1) * 2 * math.pi / Tune.RING_SAMPLES
			local at = feet + Vector3.new(math.cos(angle), 0, math.sin(angle)) * reach
			local isCrowded = false
			for _, other in taken do
				local away = (other.Position - at) * Vector3.new(1, 0, 1)
				if away:Dot(away) < podGap then
					isCrowded = true
					break
				end
			end
			for _, body in bodies do
				local away = (body - at) * Vector3.new(1, 0, 1)
				if away:Dot(away) < bodyGap then
					isCrowded = true
					break
				end
			end
			if isCrowded then continue end

			local frame = settled(CFrame.lookAt(at, Vector3.new(feet.X, at.Y, feet.Z)))
			if frame then return frame end
		end
	end

	-- No room passing every check: the nearest floor nobody holds (never in the trader robot's stall or on a pad's
	-- point), level or not, clear of the other pods.
	for reach = PodCore.REST_NEAR, PodCore.REST_FAR + Tune.RING_PAST, Tune.RING_STEP do
		for k = 1, Tune.RING_SAMPLES do
			local angle = start + (k - 1) * 2 * math.pi / Tune.RING_SAMPLES
			local at = feet + Vector3.new(math.cos(angle), 0, math.sin(angle)) * reach
			local height = floorAt(at.X, at.Y, at.Z)
			if not height then continue end
			local isCrowded = false
			for _, other in taken do
				local away = (other.Position - at) * Vector3.new(1, 0, 1)
				if away:Dot(away) < podGap then
					isCrowded = true
					break
				end
			end
			if isCrowded then continue end
			local half = math.max(Tune.BODY_ROOM.X, Tune.BODY_ROOM.Z) / 2
			if not mapRoom.IsFree(vector.create(at.X, height, at.Z), half, PodCore.PROMPT_REACH) then continue end
			local floor = Vector3.new(at.X, height, at.Z)
			return CFrame.lookAt(floor, Vector3.new(feet.X, height, feet.Z))
		end
	end

	warn("[PodService] no free floor for a rest's pod: it stands beside its player")
	local at = feet + Vector3.new(math.cos(start), 0, math.sin(start)) * PodCore.REST_NEAR
	return CFrame.lookAt(at, feet)
end

return Spots
