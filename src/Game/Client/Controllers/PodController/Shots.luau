-- The drop pods' scenes' shots (PodController): the camera's way through the arrival as keys it passes through
-- (cameraPath: one move, then one cut to behind the squad), and the lift-off's shots worked out from where the pods
-- are. Everything is laid out in the scene's own frame: on the floor in the middle of the pods, -Z the way their doors
-- face.
local StarterPlayer = game:GetService("StarterPlayer")
local Timeline = require(script.Parent.Timeline)
local cameraPath = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.cameraPath)

local ARRIVAL = Timeline.ARRIVAL
local EXTRACTION = Timeline.EXTRACTION
local ease = Timeline.Ease
local span = Timeline.Span

local Shots = {}

-- How wide the shots stand for `count` pods: one is framed closer than four.
local function spread(count: number): number
	return 0.62 + 0.38 * math.clamp((count - 1) / 3, 0, 1)
end

-- The frame a scene's shots are laid out in, from its pods' frames.
function Shots.Frame(pods: { CFrame }): CFrame
	local sum, out = Vector3.zero, Vector3.zero
	for _, pod in pods do
		sum += pod.Position
		out += pod.LookVector
	end
	local middle = sum / math.max(#pods, 1)
	local flat = out * Vector3.new(1, 0, 1)
	if flat.Magnitude < 1e-3 then flat = -Vector3.zAxis end
	return CFrame.lookAt(middle, middle + flat.Unit)
end

-- The arrival's path in `frame` for `count` pods: up at the sky as they come, down with them as they hit, in across
-- their doors as they open and the squad steps out; then behind the squad, the pods at its shoulder as they leave.
function Shots.Arrival(frame: CFrame, count: number): cameraPath.TPath
	local wide = spread(count)
	local function key(t: number, eye: Vector3, look: Vector3, fov: number): cameraPath.TKey
		local scaled = Vector3.new(eye.X * wide, eye.Y, eye.Z * wide)
		return { Time = t, Eye = frame * scaled, Look = frame * look, Fov = fov, Roll = 0 }
	end
	local last = ARRIVAL.LAST_LAND

	return cameraPath.new({
		{
			key(0, Vector3.new(7, 1.4, -31), Vector3.new(0, 36, 16), 62),
			key(last - 1, Vector3.new(6, 1.6, -29), Vector3.new(0, 17, 7), 58),
			key(last + 0.35, Vector3.new(4, 2.2, -25), Vector3.new(0, 4.6, 0), 52),
			key(last + 1.6, Vector3.new(-3, 2.6, -20), Vector3.new(0, 4.2, -2), 50),
			key(ARRIVAL.SHOT_BEHIND, Vector3.new(-7, 2.3, -17), Vector3.new(0, 3.6, -5), 50),
		},
		{
			key(ARRIVAL.SHOT_BEHIND, Vector3.new(15, 8, 7), Vector3.new(0, 3, -12), 58),
			key(ARRIVAL.HAND_BACK, Vector3.new(13, 7, 8.5), Vector3.new(0, 3.5, -14), 60),
		},
	})
end

-- The lift-off's shot at `clock`: (eye, look, field of view). `frame` is the scene's, `middle` the pods' middle as they
-- are drawn now, `star` the frame of the pod whose window the close shot rides.
function Shots.Extraction(
	frame: CFrame,
	count: number,
	middle: Vector3,
	star: CFrame,
	clock: number
): (Vector3, Vector3, number)
	local wide = spread(count)
	if clock < EXTRACTION.SHOT_WINDOW then
		-- Low and wide on the floor, tipping up after them as they leave it.
		local u = ease(clock / EXTRACTION.SHOT_WINDOW)
		local eye = Vector3.new(10 * wide, 2, -27 * wide):Lerp(Vector3.new(7 * wide, 1.3, -22 * wide), u)
		return frame * eye, middle + Vector3.yAxis * 5, 56 - 4 * u
	elseif clock < EXTRACTION.SHOT_AWAY then
		-- Riding beside the window: the body in its seat, the world falling away behind it.
		local u = ease(span(clock, EXTRACTION.SHOT_WINDOW, EXTRACTION.SHOT_AWAY - EXTRACTION.SHOT_WINDOW))
		local eye = Vector3.new(3.4, 6.2, -11):Lerp(Vector3.new(1.6, 5.7, -8.5), u)
		return star * eye, star * Vector3.new(0, 5.3, -1.5), 42
	end
	-- From the floor they left: the pods small on their fire, climbing out of sight.
	local u = ease(span(clock, EXTRACTION.SHOT_AWAY, 9 - EXTRACTION.SHOT_AWAY))
	return frame * Vector3.new(-16 * wide, 2.5, -34 * wide), middle + Vector3.yAxis * 4, 58 - 20 * u
end

return Shots
