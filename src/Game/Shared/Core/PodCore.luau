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
-- Rescue Bravo's four out and everybody extracting: they go home with the squad, in the lift-off's place (bravoHome's
-- Home). Its own seconds, and the black before them in which each client builds it.
PodCore.HOME_LEAD_SECONDS = 0.5
PodCore.HOME_SECONDS = 17
-- Some extracting with the four out: the four see them off (bravoHome's SeeOff), running to the first pod's door over
-- the first of these, in the lift-off's own EXTRACTION_SECONDS.
PodCore.SEE_OFF_LEAD_SECONDS = 1.6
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
-- Getting in, the body walks to RAMP (its feet in the pod's frame) on its own legs, and the clip has it from there,
-- from GET_IN_FROM seconds in: already walking (podClips' GetIn stands still at the foot before that). The server holds
-- it once it is there: WALK_LEAST after it asked at the soonest, so it has turned to the pod, WALK_MOST at the latest.
PodCore.GET_IN_FROM = 0.3
PodCore.RAMP = Vector3.new(0, 0, -6.17)
PodCore.WALK_LEAST = 0.5
PodCore.WALK_MOST = 2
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

-- The going home is told on the one ground it was made for, seen toward the pit: its middle there, each pod by whose it
-- is (the squad's by their places, Bravo's by number: across, deep) and what all their doors look at.
local HOME = table.freeze({
	Map = "FossilDig",
	At = Vector3.new(-114, 22, 0),
	Door = Vector2.new(-1, -26),
	Squad = table.freeze({
		Vector2.new(-21.5, -3),
		Vector2.new(-27.5, 10),
		Vector2.new(14.5, 21.5),
		Vector2.new(27, 11.5),
	}),
	Bravo = table.freeze({ Vector2.new(-14, 8), Vector2.new(4, 13), Vector2.new(24.5, -1.5), Vector2.new(15.5, 8.5) }),
})
PodCore.HOME_MAP = HOME.Map
PodCore.HOME_AT = HOME.At

-- Where Bravo's four stand to see a pod off, by number, worked out from the pod alone: a line across its door that
-- whoever is in the seat has in the window, each apart (across to its right, out of its door). Then how far round from
-- it each turns and how far they step as they go back to the squad.
type TSeer = { Across: number, Out: number, Turn: number, Step: number }
local SEERS: { TSeer } = table.freeze({
	table.freeze({ Across = 3.2, Out = 13.6, Turn = 0.2, Step = 1.6 }),
	table.freeze({ Across = -9.8, Out = 12.2, Turn = -0.95, Step = 2.6 }),
	table.freeze({ Across = 9.9, Out = 12.4, Turn = 0.8, Step = 1.8 }),
	table.freeze({ Across = -2.7, Out = 12.8, Turn = -0.35, Step = 1 }),
})

-- Whether a root at `position` has come to the ramp of the pod at `frame`, within `near` flat studs of where the clip
-- takes it from.
function PodCore.IsAtRamp(frame: CFrame, position: Vector3, near: number): boolean
	local off = frame:PointToObjectSpace(position) - PodCore.RAMP
	return Vector2.new(off.X, off.Z).Magnitude <= near
end

-- Slot `index` of `count`'s turn round the arc (radians, 0 the middle).
local function turnOf(index: number, count: number): number
	local shown = math.min(count, PodCore.SLOTS)
	local slot = (index - 1) % PodCore.SLOTS + 1
	return (slot - (shown + 1) / 2) * PodCore.ARC_STEP
end

-- A place of the going home's, `across` studs to the right of whoever looks toward the pit and `deep` toward it.
local function homeFrame(spot: Vector2): CFrame
	local at = HOME.At + Vector3.new(spot.Y, 0, spot.X)
	return CFrame.lookAt(at, HOME.At + Vector3.new(HOME.Door.Y, 0, HOME.Door.X))
end

-- The pods of the going home on the map `mapName` for a squad of `count`: the squad's, and Bravo's by number. Nil where
-- it is not told.
function PodCore.HomePods(mapName: string?, count: number): ({ CFrame }?, { CFrame }?)
	if mapName ~= HOME.Map or count < 1 or count > #HOME.Squad then return nil, nil end
	local squad, bravo = table.create(count), table.create(#HOME.Bravo)
	for i = 1, count do
		squad[i] = homeFrame(HOME.Squad[i])
	end
	for who, spot in HOME.Bravo do
		bravo[who] = homeFrame(spot)
	end

	return squad, bravo
end

-- Where Bravo's `who` stands to see a pod off, and as they are given back to the squad after it, looking the way they
-- go: both in the pod's frame, on its floor.
function PodCore.SeeOffSpots(who: number): (Vector3, CFrame)
	local seer = SEERS[who]
	local at = Vector3.new(seer.Across, 0, -seer.Out)
	local away = math.atan2(-at.X, -at.Z) - seer.Turn
	return at, CFrame.new(at) * CFrame.Angles(0, away, 0) * CFrame.new(0, 0, -seer.Step)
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
