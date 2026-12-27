-- Where the drop pods' arrival is seen from, worked out from where its pods stand: the eyes of the shot from the front
-- (each the nearest that holds everybody) and the turn from it round a player onto their own view. Shared, because
-- the server lands a squad only where this whole way is clear (PodService/Spots) and the client then flies it
-- (PodController/Shots): the same numbers on both sides, whatever the player's screen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)

local podViews = {}

local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis
-- The screen the eyes are worked out for; a narrower one widens its field of view instead (FovOn).
local ASPECT = 16 / 9

local Tune = table.freeze({
	-- The share of the screen's half width and half height the shots fill (the letterbox takes 0.22 of the height).
	WIDE = 0.93,
	TALL = 0.72,
	-- A pod's and a body's box about their middles.
	POD_HALF = 3.4,
	POD_TALL = 9.5,
	BODY_HALF = 1.6,
	BODY_TALL = 5.6,
	-- What each shot looks at, over the floor, raised by LOOK_UP for each stud across the squad: a wide one is seen from
	-- far off, and the floor would fill the picture.
	POD_LOOK = 4.4,
	BODY_LOOK = 3.4,
	LOOK_UP = 0.075,
	NEAREST = 12,
	FURTHEST = 60,
	-- The distance is found by halving NEAREST to FURTHEST this many times (to 0.2 studs).
	HALVINGS = 8,
	FOV_MAX = 85,
	-- The turn's rise over the heads it passes, and how far ahead of the player's own camera it looks.
	RISE = 5,
	AHEAD = 12.5,
})

-- The shot's eyes in the order the camera passes them, and what they look at.
export type TFront = {
	-- On the floor, looking up at the pods as they fall.
	Low: Vector3,
	-- Pods and squad, as they land and as the doors open.
	Far: Vector3,
	Near: Vector3,
	-- The squad, as it walks out and as the pods leave behind it.
	Squad: Vector3,
	Last: Vector3,
	PodLook: Vector3,
	SquadLook: Vector3,
	LastLook: Vector3,
}

-- The fields of view the eyes are worked out for.
podViews.FOV_PODS = 52
podViews.FOV_SQUAD = 50

-- The frame an arrival is laid out in: on the floor in the middle of its pods, -Z the way their doors face.
function podViews.Frame(pods: { CFrame }): CFrame
	local sum, out = Vector3.zero, Vector3.zero
	for _, pod in pods do
		sum += pod.Position
		out += pod.LookVector
	end
	local middle = sum / math.max(#pods, 1)
	local flat = out * FLAT
	if flat.Magnitude < 1e-3 then flat = -Vector3.zAxis end
	return CFrame.lookAt(middle, middle + flat.Unit)
end

-- `fov` on a screen `aspect` wide for its height: one narrower than the shots' own sees as wide as they do.
function podViews.FovOn(fov: number, aspect: number): number
	if aspect >= ASPECT or aspect <= 0 then return fov end
	return math.min(math.deg(2 * math.atan(math.tan(math.rad(fov / 2)) * ASPECT / aspect)), Tune.FOV_MAX)
end

local function corners(list: { Vector3 }, half: number, tall: number, into: { Vector3 })
	for _, at in list do
		for x = -1, 1, 2 do
			for z = -1, 1, 2 do
				table.insert(into, at + Vector3.new(x * half, 0, z * half))
				table.insert(into, at + Vector3.new(x * half, tall, z * half))
			end
		end
	end
end

-- The middle of the box round `list`, at height `y`.
local function middleOf(list: { Vector3 }, y: number): Vector3
	local low, high = list[1], list[1]
	for _, at in list do
		low, high = low:Min(at), high:Max(at)
	end
	local middle = (low + high) / 2
	return Vector3.new(middle.X, y, middle.Z)
end

-- The nearest eye, `turnDeg` round from the front of `look` and at height `y`, whose view holds every point.
local function fit(frame: CFrame, points: { Vector3 }, look: Vector3, turnDeg: number, y: number, fov: number): Vector3
	local tall = math.tan(math.rad(fov / 2))
	local wide = tall * ASPECT * Tune.WIDE
	tall *= Tune.TALL
	local out = (frame * CFrame.Angles(0, math.rad(turnDeg), 0)).LookVector
	local base = Vector3.new(look.X, y, look.Z)

	local function holdsAll(reach: number): boolean
		local view = CFrame.lookAt(base + out * reach, look)
		for _, point in points do
			local at = view:PointToObjectSpace(point)
			local depth = -at.Z
			if depth < 1 or math.abs(at.X) > depth * wide or math.abs(at.Y) > depth * tall then return false end
		end
		return true
	end

	local near, far = Tune.NEAREST, Tune.FURTHEST
	if holdsAll(near) then return base + out * near end
	for _ = 1, Tune.HALVINGS do
		local middle = (near + far) / 2
		if holdsAll(middle) then
			far = middle
		else
			near = middle
		end
	end

	return base + out * far
end

-- The front shot's eyes for `pods` in their `frame` (podViews.Frame).
function podViews.Front(frame: CFrame, pods: { CFrame }): TFront
	local bases, feet = table.create(#pods), table.create(#pods)
	for i, pod in pods do
		bases[i] = pod.Position
		feet[i] = pod * PodCore.FOOT
	end
	local across = 0
	for _, a in feet do
		for _, b in feet do
			across = math.max(across, (a - b).Magnitude)
		end
	end
	local squad, both = {}, {}
	corners(feet, Tune.BODY_HALF, Tune.BODY_TALL, squad)
	corners(bases, Tune.POD_HALF, Tune.POD_TALL, both)
	table.move(squad, 1, #squad, #both + 1, both)

	local floor = frame.Y
	local podLook = middleOf(bases, floor + Tune.POD_LOOK + across * Tune.LOOK_UP)
	local squadLook = middleOf(feet, floor + Tune.BODY_LOOK + across * Tune.LOOK_UP)
	local far = fit(frame, both, podLook, -10, floor + 3.6, podViews.FOV_PODS)
	return {
		Low = Vector3.new(far.X, floor + 1.8, far.Z),
		Far = far,
		Near = fit(frame, both, podLook, -5, floor + 3.4, podViews.FOV_PODS),
		Squad = fit(frame, squad, squadLook, 5, floor + 3.4, podViews.FOV_SQUAD),
		Last = fit(frame, squad, squadLook, 10, floor + 2.8, podViews.FOV_SQUAD),
		PodLook = podLook,
		SquadLook = squadLook,
		LastLook = squadLook + UP * 1.4,
	}
end

-- The turn at `u` (0 to 1): from the front shot as it was left (`eye` looking at `look`) round the outer side of a
-- player in `frame`, over the heads, onto `pose`, their own view. (The eye, what it looks at.) `isShort`: by the nearer
-- side instead, one player alone: stood in the middle, either side is the outer one, and which it took hung on their
-- zoom.
function podViews.Turn(
	frame: CFrame,
	eye: Vector3,
	look: Vector3,
	pose: CFrame,
	u: number,
	isShort: boolean?
): (Vector3, Vector3)
	local goal = pose.Position + pose.LookVector * Tune.AHEAD
	local from, to = eye - look, pose.Position - goal
	local start = math.atan2(from.X, from.Z)
	local sweep = (math.atan2(to.X, to.Z) - start) % (2 * math.pi)
	-- A growing angle goes from the front to the back by the frame's left.
	if isShort then
		sweep = (sweep + math.pi) % (2 * math.pi) - math.pi
	elseif frame:PointToObjectSpace(goal).X > 0.1 then
		sweep -= 2 * math.pi
	end
	local angle = start + sweep * u
	local near, far = (to * FLAT).Magnitude, (from * FLAT).Magnitude
	local reach = far + (near - far) * u
	local height = from.Y + (to.Y - from.Y) * u + Tune.RISE * math.sin(u * math.pi)
	local pivot = look:Lerp(goal, u)
	return pivot + Vector3.new(math.sin(angle) * reach, height, math.cos(angle) * reach), pivot
end

return table.freeze(podViews)
