-- The drop pods of a run (PodService, PodController): everybody comes down in a pod of their own as it starts, and
-- after each boss a pod falls by each player to take home whoever gets in. A pod's frame stands on the floor under its
-- middle, its door toward -Z (the model's own, dropPodRig). Both sides read this: the server stands each body where
-- its pod leaves it and holds the match as long as a scene runs, and the client's scenes run exactly that long.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local podClips = require(ReplicatedStorage.GlobalShared.Utils.podClips)

local PodCore = {}

-- Real seconds each scene holds the match for: the client's timeline runs exactly this long. The arrival's is the
-- fall, the doors and the hand-back (8.4 s) and however long a body takes to walk out of its pod.
PodCore.ARRIVAL_SECONDS = 8.4 + podClips.CLIPS.GetOut.Seconds
-- A skipped scene goes to black over SKIP_FADE_SECONDS; a skipped arrival then cuts to ARRIVAL_SKIP_TAIL_SECONDS before
-- its end (the pods down and shut just before they lift off) and plays on to it, the match held through both.
PodCore.SKIP_FADE_SECONDS = 0.3
PodCore.ARRIVAL_SKIP_TAIL_SECONDS = 2.8
PodCore.ARRIVAL_AFTER_SKIP_SECONDS = PodCore.SKIP_FADE_SECONDS + PodCore.ARRIVAL_SKIP_TAIL_SECONDS
PodCore.EXTRACTION_SECONDS = 9
-- Once a pod has taken a player home, the EXTRACTED panel waits this long for PLAY AGAIN or LOBBY before they go back
-- to the lobby (the results' wait).
PodCore.EXTRACTED_SECONDS = 20
-- A squad is at most this many.
PodCore.SLOTS = 4
-- An R6 body's root is this far over its feet.
PodCore.ROOT_HEIGHT = 3
-- A body in its seat: its root in the pod's frame (podClips.SEAT_ROOT), facing out of the door.
PodCore.SEAT = CFrame.new(0, 3.5, -0.4)
-- Where a body stands as it gets out and before it gets in: its feet in the pod's frame, at the ramp's foot.
PodCore.FOOT = Vector3.new(0, 0, -6.6)
-- A pod's foot on the floor: its legs stand this far from its middle.
PodCore.RADIUS = 5.6

-- The arrival: the pods stand on an arc, doors out, ARC_STEP apart round a point ARC_RADIUS behind them, so the squad
-- steps out fanned toward one front.
PodCore.ARC_RADIUS = 17
PodCore.ARC_STEP = math.rad(38)
-- A pod falls in from behind it, down a path leaning back this far from the floor.
PodCore.FALL_ELEVATION = math.rad(62)

-- A rest's pod: it falls this far from its player (flat studs), lands this long after the rest opens, and a player
-- gets in from no further than this from the ramp's foot.
PodCore.REST_NEAR = 12
PodCore.REST_FAR = 20
PodCore.REST_FALL_SECONDS = 2.6
PodCore.BOARD_REACH = 9
-- How far (flat) from a rest's pod's middle its prompts are pressed: the ramp's foot and BOARD_REACH past it. Nothing
-- with a prompt of its own stands within it (mapRoom).
PodCore.PROMPT_REACH = PodCore.FOOT.Magnitude + PodCore.BOARD_REACH
-- Getting out, the body gets up this long after it asks, once the ramp is down.
PodCore.GET_OUT_DELAY = 0.45
-- The pod's own timer: this many lights, going out one by one as the rest runs down.
PodCore.LIGHTS = 10

-- A rest's pod's prompts (PromptController draws them by these names).
PodCore.PROMPT_EXTRACT = "PodExtract"
PodCore.PROMPT_GET_OUT = "PodGetOut"
PodCore.PROMPT_SEND_BACK = "PodSendBack"

-- Slot `index` of `count`'s turn round the arc (radians, 0 the middle).
local function turnOf(index: number, count: number): number
	local shown = math.min(count, PodCore.SLOTS)
	local slot = (index - 1) % PodCore.SLOTS + 1
	return (slot - (shown + 1) / 2) * PodCore.ARC_STEP
end

-- The way back up a pod's fall (a unit vector) from where it stands at `frame`: over its own back, so it comes in
-- toward whoever watches its door.
function PodCore.FallWay(frame: CFrame): Vector3
	local elevation = PodCore.FALL_ELEVATION
	return (frame.ZVector * math.cos(elevation) + Vector3.yAxis * math.sin(elevation)).Unit
end

-- Slot `index` of `count`'s pod on the arrival's arc, in the landing frame `landing` (on the floor, -Z the way the
-- squad faces): flat, its height the landing's.
function PodCore.ArcFrame(landing: CFrame, index: number, count: number): CFrame
	local radius = PodCore.ARC_RADIUS
	-- A fifth and on (never in a real party) lands a row behind.
	local behind = (index - 1) // PodCore.SLOTS * (PodCore.RADIUS * 2 + 2)
	return landing
		* CFrame.new(0, 0, radius + behind)
		* CFrame.Angles(0, -turnOf(index, count), 0)
		* CFrame.new(0, 0, -radius)
end

-- A pod's frame from the place and turn the network carries: on the floor at `at`, its door toward `yaw` (radians
-- about +Y from -Z).
function PodCore.Frame(at: Vector3, yaw: number): CFrame
	return CFrame.new(at) * CFrame.Angles(0, yaw, 0)
end

-- `frame`'s turn as the network carries it.
function PodCore.YawOf(frame: CFrame): number
	local look = frame.LookVector
	return math.atan2(-look.X, -look.Z)
end

-- Where a body's root is held in its seat, in the world.
function PodCore.SeatRoot(pod: CFrame): CFrame
	return pod * PodCore.SEAT
end

-- Where a body's root stands at the ramp's foot, facing out of the door, in the world.
function PodCore.FootRoot(pod: CFrame): CFrame
	return pod * CFrame.new(PodCore.FOOT + Vector3.yAxis * PodCore.ROOT_HEIGHT)
end

-- How many of the pod's lights are lit with `secondsLeft` of a rest `seconds` long.
function PodCore.LightsLit(secondsLeft: number, seconds: number): number
	if seconds <= 0 then return 0 end
	return math.clamp(math.ceil(PodCore.LIGHTS * secondsLeft / seconds), 0, PodCore.LIGHTS)
end

return table.freeze(PodCore)
