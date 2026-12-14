-- Where the drop pods land (PodService): the arrival's arc, and a rest's pod by each player. A pod stands on a floor
-- the nav grid knows, level under its foot, with room for its body and a floor at its ramp's foot. A plain module: it
-- keeps nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local NavService = require(script.Parent.Parent.NavService)
local mapRoom = require(script.Parent.Parent.Parent.Utils.mapRoom)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)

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
	-- The arrival's arc is tried turned by each of these about its middle (radians), the first with every pod on a
	-- good floor taken, else the one with the most.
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
	-- POD_GAP (middle to middle) and of every body by BODY_GAP.
	RING_STEP = 2,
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

-- The floor's height at (`x`, `z`) near height `y` on the nav grid, or nil off it or on a blocked cell. With no grid
-- (a bare test place) every point is floor at `y`.
local function floorAt(x: number, y: number, z: number): number?
	local nav = ArenaCore.Nav
	if not nav or nav.NodeCount == 0 then return y end
	local node = ArenaCore.NodeAt(nav, x, y + Tune.FLOOR_LOOK, z, 0)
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
	if not mapRoom.IsClear(feet :: any, Tune.BODY_ROOM, Tune.BODY_LIFT, yaw) then return nil end
	return frame.Rotation + feet
end

-- The landing frame the arrival is laid out on: on the floor, -Z the way the squad faces. The map's old helipad when
-- it has one (a floor made for landing on), else where the squad stands, facing as its first body does.
function Spots.Landing(roots: { BasePart }): CFrame?
	local arena = Workspace:FindFirstChild("Arena")
	local helipad = if arena then arena:FindFirstChild("Helipad", true) else nil
	local landing = if helipad then helipad:FindFirstChild("Landing", true) else nil
	if landing and landing:IsA("Attachment") then
		local frame = landing.WorldCFrame
		local floor = frame * Vector3.new(0, -Tune.HELIPAD_HEIGHT, 0)
		local out = (frame.ZVector * Vector3.new(1, 0, 1)).Unit
		return CFrame.lookAt(floor, floor + out)
	end
	if #roots == 0 then return nil end

	local sum = Vector3.zero
	for _, root in roots do
		sum += root.Position - Vector3.yAxis * PodCore.ROOT_HEIGHT
	end
	local middle = sum / #roots
	local look = roots[1].CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 1e-3 then look = -Vector3.zAxis end
	return CFrame.lookAt(middle, middle + look.Unit)
end

-- Each of `count` pods' frames on the arrival's arc about `landing`, turned about its middle to where the most of
-- them find a good floor; one that finds none stands at the landing's height all the same.
function Spots.Arc(landing: CFrame, count: number): { CFrame }
	local best: { CFrame } = {}
	local bestGood = -1
	for _, turn in Tune.TURNS do
		local turned = landing * CFrame.Angles(0, turn, 0)
		local frames = table.create(count)
		local good = 0
		for index = 1, count do
			local frame = PodCore.ArcFrame(turned, index, count)
			local onFloor = settled(frame)
			if onFloor then
				good += 1
			end
			frames[index] = onFloor or frame
		end
		if good > bestGood then
			best, bestGood = frames, good
		end
		if good == count then break end
	end

	return best
end

-- A rest's pod for the body at `feet`: on a ring round it, its door toward it, clear of the pods in `taken` and of
-- every body in `bodies` (feet). With no good floor, beside it all the same.
function Spots.Rest(feet: Vector3, taken: { CFrame }, bodies: { Vector3 }, random: Random): CFrame
	local podGap, bodyGap = Tune.POD_GAP * Tune.POD_GAP, Tune.BODY_GAP * Tune.BODY_GAP
	local start = random:NextNumber(0, 2 * math.pi)
	for reach = PodCore.REST_NEAR, PodCore.REST_FAR, Tune.RING_STEP do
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

	local at = feet + Vector3.new(math.cos(start), 0, math.sin(start)) * PodCore.REST_NEAR
	return CFrame.lookAt(at, feet)
end

return Spots
