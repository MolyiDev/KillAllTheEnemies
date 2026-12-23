-- The station's scene (PlanTutorial.md section 2, shots 3 to 5 up to the fall): the commander at the desk hears Bravo's
-- four lines go dark, puts a fist through it, tears the headset off and spikes it down; the light runs to the last pod and
-- they walk to it past the empty hatches, sit, look up into the lens under their name, and drop through the hatch. One
-- clock from its first frame, the camera worked out from it, so the game and the offline films play it the same.
-- A plain module: whoever plays it (StationController, the films' shots) gives it a stage, the hooks it calls for what
-- is drawn or heard outside the room (TStage), and steps it.
local StarterPlayer = game:GetService("StarterPlayer")
local Commander = require(script.Parent.Commander)
local Headset = require(script.Parent.Headset)
local Room = require(script.Parent.Room)
local Shots = require(script.Parent.Shots)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

local Scene = {}

export type TStage = {
	-- The room's frame (Room's space), the room, its last pod (dropPodRig), the commander and the headset.
	At: CFrame,
	Room: any,
	Pod: any,
	Body: Commander.TBody,
	Headset: Headset.TRig,
	-- dropPodRig and dropPodLaunch, as the player of the scene requires them.
	Rig: any,
	Launch: any,
	Name: string,
	-- How the commander walks (Commander.STYLES); Stalk (the user's pick) when not given.
	Walk: string?,
	Cue: (name: string, volume: number?) -> (),
	Stop: (name: string, fade: number?) -> (),
	-- GOOBER says it, its face in `mood` (GooberFace.TMood's words).
	Say: (text: string, hold: number?, mood: string?) -> (),
	-- Trooper `who` (Room.SQUAD) on the radio, their face in `mood` (bravoFace's moods).
	Radio: (text: string, hold: number, who: number, mood: string) -> (),
	Hush: () -> (),
	-- The name card: a name shows it, nil takes it away.
	Card: (name: string?) -> (),
	Flash: (strength: number, rate: number?, color: Color3?) -> (),
	Black: (target: number, rate: number?) -> (),
	-- The impact frame's grade: on for the frames it lasts.
	Impact: (isOn: boolean) -> (),
}

-- Each trooper's end: who (Room.SQUAD), the line and when it is said, when the heart runs, flattens, and the line dies.
local LOSSES = table.freeze({
	{
		Who = 2,
		Say = 0.25,
		Text = Translate.Mark("It's out of the pit! Fall back! Fall ba--"),
		Mood = "Shout",
		Race = 0.2,
		Flat = 1.35,
		Dark = 1.9,
	},
	{
		Who = 4,
		Say = 2.0,
		Text = Translate.Mark("Kane's down! I can't reach hi--"),
		Mood = "Effort",
		Race = 1.6,
		Flat = 2.8,
		Dark = 3.3,
	},
	{
		Who = 3,
		Say = 3.4,
		Text = Translate.Mark("No. No, no, NO--"),
		Mood = "Scared",
		Race = 2.8,
		Flat = 4.15,
		Dark = 4.6,
	},
	{
		Who = 1,
		Say = 4.8,
		Text = Translate.Mark("Commander... anyone..."),
		Mood = "Worried",
		Race = 4.2,
		Flat = 5.85,
		Dark = 6.35,
	},
})
-- The beats, in seconds from the scene's first frame. The desk:
local T = table.freeze({
	CUT_FRONT = 6.6,
	WIND = 7.1,
	PUNCH = 7.72,
	-- The headset: the hand to its band, it is gripped and torn off, wound across the body, hurled out onto the floor.
	REACH = 8.75,
	GRIP = 9.22,
	WIND_UP = 9.6,
	SWING = 10.02,
	LET_GO = 10.12,
	LANDS = 10.38,
	AFTER = 10.3,
	-- The lens and the eyes come back off the thrown headset (their own beat: GOOBER's waits longer).
	LOOK_BACK = 11.55,
	-- GOOBER readies the pod (its line, then the way to it lit down the room) after both breaths over the desk, so the
	-- throw has its silence first; they straighten and turn to it.
	READY = 11.7,
	RUN = 12.05,
	RESOLVE = 12.3,
	TURN = 12.85,
	DESK_END = 13.9,
})
-- The lane (the cut opens on them coming down it), then the pod: the last strides up to its ramp's foot, the game's
-- getting in from a step in (already walking: never a still frame between the two), a little quicker than a player's.
local DESK_END = T.DESK_END
local CUT_POD = DESK_END + 2.6
local APPROACH = 0.9
local IN_FROM = 0.35
local IN_RATE = 1.15
local GET_IN = CUT_POD + APPROACH
-- GetIn is 3.26 s: the body is sat at its end.
local SAT = GET_IN + (3.26 - IN_FROM) / IN_RATE
local LOOK = SAT - 0.25
local CARD = SAT + 1.55
local LAUNCH = CARD + 2.85
T = table.freeze({
	CUT_FRONT = T.CUT_FRONT,
	WIND = T.WIND,
	PUNCH = T.PUNCH,
	REACH = T.REACH,
	GRIP = T.GRIP,
	WIND_UP = T.WIND_UP,
	SWING = T.SWING,
	LET_GO = T.LET_GO,
	LANDS = T.LANDS,
	AFTER = T.AFTER,
	LOOK_BACK = T.LOOK_BACK,
	READY = T.READY,
	RUN = T.RUN,
	RESOLVE = T.RESOLVE,
	TURN = T.TURN,
	DESK_END = DESK_END,
	CUT_POD = CUT_POD,
	GET_IN = GET_IN,
	CARD = CARD,
	LAUNCH = LAUNCH,
	-- The pod is through the hatch and the planet is next (the films' space; the game's run).
	LENGTH = LAUNCH + 3.2,
})
Scene.T = T
Scene.LENGTH = T.LENGTH
-- The walk: where on the lane the cut opens (studs down it). Its pace is the walk's own (Commander.STYLES).
local WALK_FROM = 10.5
-- The meteors past the far window: when, and where across it.
local PASSES = { { 3.95, -0.7 }, { 4.9, -0.45 }, { 5.6, -0.8 }, { 8.8, -0.75 } }
-- The launch (the lobby's: DropBayController's Tune): the door, the charge, the leaves let go, the drop, its pull.
local SHUT = 0.35
local CHARGE = 0.75
local HATCH = 1.85
local FALL = 1.97
local PULL = 85
-- Its hull heats from HEAT_FROM to HEAT_TO seconds after it drops, as the lobby's pods do (DropBayController).
local HEAT_FROM, HEAT_TO = 0.4, 1.4
-- How long it has been falling as the scene ends (the fall goes on from there: Fall).
Scene.DROPPED = (T.LENGTH :: number) - LAUNCH - FALL

-- The headset: where the right hand closes on its band (the headset's own space), where it strikes the deck's floor out
-- past the desk's end and where it skids to (Room's space, the floor's height).
local GRIP_AT = Vector3.new(0.52, 0.8, 0.02)
local STRIKE = Vector3.new(9.2, 0, -3)
local SKID = Vector3.new(10.6, 0, 1.6)
local HEADSET_FALL = 64

local RED = Color3.fromRGB(255, 70, 60)
local CYAN = Color3.fromRGB(70, 226, 255)
local UP = Vector3.yAxis

export type TScene = {
	Stage: TStage,
	Clock: number,
	Done: { [string]: boolean },
	Shake: number,
	Quake: number,
	ImpactFor: number,
	Held: CFrame?,
	Hold: CFrame?,
	HandWas: Vector3?,
	Speed: Vector3,
	Swing: Vector3,
	SwingSpeed: Vector3,
	Thrown: CFrame?,
	-- Where the headset lies once it is down.
	Lying: CFrame?,
	PodAt: number?,
	Launch: any,
	Random: Random,
}

local function ease(share: number): number
	share = math.clamp(share, 0, 1)
	return share * share * (3 - 2 * share)
end

local function span(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

-- A smooth wander for a camera shake: three sines an axis, off each other's beat.
local function shake(clock: number, magnitude: number): CFrame
	if magnitude <= 0 then return CFrame.identity end
	local x = math.sin(clock * 31.7) * 0.5 + math.sin(clock * 53.3 + 1.3) * 0.3 + math.sin(clock * 17.1 + 4) * 0.2
	local y = math.sin(clock * 37.9 + 2) * 0.5 + math.sin(clock * 47.1 + 0.4) * 0.3 + math.sin(clock * 21.3 + 5) * 0.2
	local z = math.sin(clock * 29.3 + 3) * 0.5 + math.sin(clock * 59.9 + 2.2) * 0.3
	return CFrame.new(x * 0.5 * magnitude, y * 0.5 * magnitude, 0)
		* CFrame.Angles(y * 0.02 * magnitude, x * 0.02 * magnitude, z * 0.015 * magnitude)
end

-- The room as a corridor: X down the lane toward the last pod, Z to its right, on the drop floor.
local function aisle(stage: TStage): CFrame
	return stage.At * CFrame.fromMatrix(Vector3.new(0, Room.FLOOR, 0), Vector3.zAxis, UP, -Vector3.xAxis)
end

-- Where a body playing one of the pod's clips has its root (podClips.SEAT_ROOT).
local SEAT_ROOT = CFrame.new(0, 3.5, -0.4)
local function seat(stage: TStage): CFrame
	return stage.Pod.Frame * SEAT_ROOT
end

-- The pod's lights at `level` of 4, `slit` the strips' colour (nil: off).
local function power(stage: TStage, level: number, slit: Color3?)
	local rig, pod = stage.Rig, stage.Pod
	rig.Lights(pod, math.ceil(level / 4 * rig.LIGHTS))
	rig.Slit(pod, slit)
	rig.Cabin(pod, level / 4)
	rig.Lamp(pod, level / 4)
	rig.Beacon(pod, level / 4, 0)
end

-- Its hull's heat `fallen` seconds after it dropped (0 before).
function Scene.Heat(fallen: number): number
	return math.clamp((fallen - HEAT_FROM) / (HEAT_TO - HEAT_FROM), 0, 1)
end

-- The commander's walking pace: their walk's own.
local function pace(stage: TStage): number
	return Commander.STYLES[stage.Body.Style].Speed
end

-- A body put at the height of the floor under it.
local function ground(stage: TStage, body: Commander.TBody)
	local frame = body.Frame
	local place = stage.At:PointToObjectSpace(frame.Position)
	body.Frame = frame + Vector3.new(0, stage.At.Y + Room.WalkAt(place.Z) + 3 - frame.Position.Y, 0)
end

function Scene.New(stage: TStage): TScene
	local scene: TScene = {
		Stage = stage,
		Clock = 0,
		Done = {},
		Shake = 0,
		Quake = 0,
		ImpactFor = 0,
		Held = nil,
		Hold = nil,
		HandWas = nil,
		Speed = Vector3.zero,
		Swing = Vector3.zero,
		SwingSpeed = Vector3.zero,
		Thrown = nil,
		Lying = nil,
		PodAt = nil,
		Launch = nil,
		Random = Random.new(9),
	}
	local body = stage.Body
	body.Style = stage.Walk or "Stalk"
	local at = stage.At * Room.STAND
	Commander.Snap(body, Commander.POSES.Console)
	Commander.Place(body, CFrame.lookAt(at, at - stage.At.ZVector))
	body.OnStep = function(_foot: string, scale: number)
		stage.Cue("Footsteps/Heavy", scale)
	end
	Headset.Lamps(stage.Headset, CYAN)
	stage.Rig.Place(stage.Pod, stage.At * CFrame.new(Room.LAST))
	stage.Rig.Legs(stage.Pod, 0)
	stage.Rig.Visor(stage.Pod, 1)
	stage.Rig.Ramp(stage.Pod, 1)
	power(stage, 0, nil)
	-- The roar is cut dead: black for a breath, then the room.
	stage.Black(1)
	stage.Black(0, 5)
	stage.Cue("Cut/All")
	stage.Cue("Deck/Room")
	stage.Cue("Deck/Bed")
	return scene
end

local function once(scene: TScene, name: string, at: number, t: number): boolean
	if t < at or scene.Done[name] then return false end
	scene.Done[name] = true
	return true
end

----------------------------------------------------------------------------------------------------------------------
-- Scene 3: THE COMMAND DECK (the desk, 0 to T.DESK_END)
----------------------------------------------------------------------------------------------------------------------
-- The headset as the hand has it: by its band where it closed on it, swinging under the hand as the hand moves.
local function inHand(scene: TScene, dt: number): CFrame
	local body = scene.Stage.Body
	local hand = Commander.HandNow(body)
	local hold = scene.Hold :: CFrame
	-- It lags the hand, a pendulum on the grip: pushed by how the hand moves, sprung back to hanging as it was taken.
	local was = scene.HandWas or hand.Position
	scene.HandWas = hand.Position
	if dt > 0 then
		local moved = (hand.Position - was) / dt
		local push = moved:Cross(UP) * 0.012
		scene.SwingSpeed += (push * 60 - scene.Swing * 160 - scene.SwingSpeed * 13) * dt
		scene.Swing += scene.SwingSpeed * dt
		if scene.Swing.Magnitude > 0.9 then scene.Swing = scene.Swing.Unit * 0.9 end
	end
	local turn = if scene.Swing.Magnitude > 1e-4
		then CFrame.fromAxisAngle(scene.Swing.Unit, scene.Swing.Magnitude)
		else CFrame.identity
	return CFrame.new(hand.Position) * turn * hand.Rotation * hold
end

-- The headset worn: on the head.
local function onHead(scene: TScene): CFrame
	return Commander.HeadNow(scene.Stage.Body)
end

local function desk(scene: TScene, t: number, dt: number)
	local stage = scene.Stage
	local body, room = stage.Body, stage.Room
	local C = Commander.CHANNELS
	local P = Commander.POSES

	for i, loss in LOSSES do
		if once(scene, "race" .. i, loss.Race, t) then Room.Mode(room, loss.Who, "Race") end
		if once(scene, "say" .. i, loss.Say, t) then
			-- Its voice comes with the line (DialogueController.Bravo).
			stage.Radio(loss.Text, 9, loss.Who, loss.Mood)
			-- The last one: the head comes up to it.
			if i == 4 then Commander.Pose(body, P.Console, 3, 1) end
		end
		if once(scene, "flat" .. i, loss.Flat, t) then
			Room.Mode(room, loss.Who, "Flat")
			stage.Hush()
			stage.Cue("Deck/Flat" .. loss.Who)
			-- The shoulders take it.
			Commander.Kick(body, C.TORSO + 3, -1.5)
			Commander.Kick(body, C.HEAD, -2.2)
			scene.Shake = 0.25
		end
		if once(scene, "dark" .. i, loss.Dark, t) then
			Room.Mode(room, loss.Who, "Dark")
			stage.Cue("Deck/Lost" .. loss.Who)
			scene.Shake = 0.5
			if i >= 2 then Commander.Pose(body, P.ConsoleLow, if i == 4 then 1.7 else 2.6, 1) end
			-- Nobody left on the line.
			if i == 4 then
				Headset.Lamps(stage.Headset, RED)
				Room.Mood(room, "Stars", 1, 5)
			end
		end
	end

	-- The fist.
	if once(scene, "wind", T.WIND, t) then Commander.Pose(body, P.PunchUp, 7, 0.95) end
	if once(scene, "swing", T.PUNCH - 0.12, t) then Commander.Pose(body, P.PunchDown, 21, 0.8) end
	if once(scene, "punch", T.PUNCH, t) then
		Room.Blow(room)
		Room.Alarm(room, true)
		stage.Cue("Deck/Punch")
		stage.Cue("Deck/Alarm")
		scene.Shake = 2.6
		scene.ImpactFor = 0.075
		stage.Flash(0.4, 7, Color3.fromRGB(255, 226, 190))
		-- The blow goes back up the arm.
		Commander.Kick(body, C.TORSO + 3, -5)
		Commander.Kick(body, C.HEAD, -6)
	end
	if once(scene, "breathe", T.PUNCH + 0.55, t) then Commander.Pose(body, P.Spent, 3.2, 1) end

	-- The headset: the right hand to its band (the head turned down and away to give it), closed on it.
	if once(scene, "reach", T.REACH, t) then
		stage.Hush()
		Commander.Pose(body, P.HeadsetGrab, 5.5, 1)
		Commander.Reach(body, function()
			return onHead(scene) * GRIP_AT
		end, 0)
	end
	if body.Reach then
		local on = ease(span(t, T.REACH + 0.05, T.GRIP))
		local off = ease(span(t, T.GRIP + 0.04, T.GRIP + 0.3))
		body.Reach.Weight = on * (1 - off)
		if off >= 1 then Commander.Reach(body, nil) end
	end
	if once(scene, "grip", T.GRIP, t) then
		-- Held where the hand is on it, from this frame: it never leaves the hand.
		scene.Hold = Commander.HandNow(body):Inverse() * onHead(scene)
		scene.HandWas = nil
		Headset.Lamps(stage.Headset, nil)
		Commander.Pose(body, P.HeadsetLift, 7.5, 0.9)
		-- All of it in one, to its last rock on the floor: a beat of it moved (GRIP to LANDS, its skid) asks for a new bake.
		stage.Cue("Deck/Headset")
	end
	if once(scene, "windup", T.WIND_UP, t) then Commander.Pose(body, P.HeadsetWind, 6, 0.85) end
	if once(scene, "hurl", T.SWING, t) then Commander.Pose(body, P.HeadsetToss, 14, 0.72) end
	if once(scene, "after", T.AFTER, t) then Commander.Pose(body, P.HeadsetAfter, 4, 0.8) end
	-- Spent: two hard breaths over the desk, then up straight and round.
	if once(scene, "heave1", T.AFTER + 0.5, t) then Commander.Kick(body, C.TORSO + 3, 0.9) end
	if once(scene, "heave2", T.AFTER + 0.95, t) then Commander.Kick(body, C.TORSO + 3, 0.8) end
	if once(scene, "resolve", T.RESOLVE, t) then Commander.Pose(body, P.Resolve, 3.2, 1) end
	if once(scene, "lookBack", T.LOOK_BACK, t) then body.LookPoint = nil end
	-- GOOBER, unasked: the last pod readied, and the way to it lit down the room behind them.
	if once(scene, "ready", T.READY, t) then stage.Say(Translate.Mark("Your pod is ready."), 1.4, "Neutral") end
	if once(scene, "run", T.RUN, t) then
		-- The light's run and the pod waking at its end in one.
		stage.Cue("Deck/PathLit")
		scene.PodAt = t + Room.Run(room)
	end
	if once(scene, "turn", T.TURN, t) then
		local stand = stage.At * Room.STAND
		Commander.Go(body, {
			stand + stage.At:VectorToWorldSpace(Vector3.new(1.2, 0, 2.4)),
			stand + stage.At:VectorToWorldSpace(Vector3.new(1.4, 0, 30)),
		}, pace(stage))
		Commander.Pose(body, P.Cool, 5, 1)
	end
	ground(stage, body)
	Commander.Step(body, dt)

	-- The headset, after the body is where it is this frame.
	local strike = stage.At * STRIKE
	local skid = stage.At * SKID
	local floor = stage.At.Y
	if t < T.GRIP then
		Headset.Place(stage.Headset, onHead(scene))
	elseif t < T.LET_GO then
		local place = inHand(scene, dt)
		if scene.Held and dt > 0 then
			scene.Speed = scene.Speed:Lerp((place.Position - scene.Held.Position) / dt, 0.6)
		end
		scene.Held = place
		Headset.Place(stage.Headset, place)
		local whip = math.sin((t - T.GRIP) * 15) * math.exp(-(t - T.GRIP) * 4)
		Headset.Move(stage.Headset, "Aerial", CFrame.Angles(whip * 0.3, 0, whip * 0.2))
	elseif t < T.LANDS then
		-- Flung: off the hand at the hand's own speed, bent down onto the floor out past the desk's end, spinning flat.
		if not scene.Thrown then scene.Thrown = scene.Held or inHand(scene, 0) end
		local thrown = scene.Thrown :: CFrame
		local flight = T.LANDS - T.LET_GO
		local age = t - T.LET_GO
		local u = age / flight
		local way = (strike - thrown.Position) / flight + Vector3.new(0, HEADSET_FALL * flight / 2, 0)
		local place = thrown.Position
			+ way * age
			- Vector3.new(0, HEADSET_FALL / 2 * age * age, 0)
			+ (scene.Speed - way) * age * (1 - u) ^ 2 * 0.5
		local spun = thrown.Rotation * CFrame.Angles(0, -u * 5.5, u * 0.9)
		Headset.Place(stage.Headset, spun + place)
		body.LookPoint = place
	else
		local since = t - T.LANDS
		local way = Vector3.new(skid.X - strike.X, 0, skid.Z - strike.Z).Unit
		if once(scene, "land", T.LANDS, t) then
			-- It hits the deck hard: sparks off the floor, its aerial snapped off, and it goes skidding on.
			scene.Shake = 1.3
			scene.ImpactFor = 0.04
			Room.Smash(room, strike)
			Headset.Break(stage.Headset, { "Aerial" }, way * 6 + Vector3.new(0, 10, 0), scene.Random)
		end
		-- Up off it end over end, down and a short hop, skidding on, spinning, rocking to a stop on its cups.
		local lift, flip = 0, 0
		if since < 0.34 then
			lift = 5.2 * since - 15.3 * since * since
			flip = ease(since / 0.34) * math.pi
		elseif since < 0.5 then
			local s = since - 0.34
			lift = 1.6 * s - 10 * s * s
			flip = math.pi
		else
			flip = math.pi
		end
		if once(scene, "land2", T.LANDS + 0.34, t) then scene.Shake = math.max(scene.Shake, 0.35) end
		local slide = math.exp(-since * 3.2)
		local rock = math.exp(-math.max(since - 0.5, 0) * 4.6) * (if since > 0.5 then 1 else 0)
		local spin = (1 - slide) * 4.2
		local over = CFrame.Angles(0, spin, 0)
			* CFrame.fromAxisAngle(Vector3.xAxis, flip + 0.45 * rock * math.cos(since * 13))
			* CFrame.Angles(0, 0, 0.3 * rock * math.cos(since * 16))
		-- Turned over by its middle, not its band. Its lowest point is on the floor, or as high over it as the bounce
		-- has it: it lies on whatever it has turned onto, never over it or in it.
		local heart = CFrame.new(0, 0.35, 0)
		local heading = CFrame.lookAt(Vector3.zero, way)
		local turned = (heading + strike:Lerp(skid, 1 - slide)) * heart * over * heart:Inverse()
		local frame = turned + UP * (floor + math.max(lift, 0) - Headset.Lowest(stage.Headset, turned))
		scene.Lying = frame
		Headset.Place(stage.Headset, frame, dt, function(point: Vector3): number
			local local_ = stage.At:PointToObjectSpace(point)
			local onDesk = math.abs(local_.X) < 7.6 and local_.Z < -4.6 and local_.Z > -9.8
			return stage.At.Y + (if onDesk then Room.DESK_TOP else Room.WalkAt(local_.Z))
		end)
		local whip = math.sin(since * 26) * math.exp(-since * 5)
		Headset.Move(stage.Headset, "Boom", CFrame.Angles(whip * 0.3, 0, 0))
		if t < T.LOOK_BACK then body.LookPoint = frame.Position end
	end
	if scene.PodAt and once(scene, "pod", scene.PodAt, t) then power(stage, 2, stage.Rig.Colors.Ready) end
end

-- The desk's camera: the long move up the room, then across the desk from the screen's side.
local function deskCamera(scene: TScene, t: number): (CFrame, number)
	local stage = scene.Stage
	local eye, look, fov
	local wobble = scene.Shake
	if t < T.CUT_FRONT then
		local share
		eye, look, fov, share = Shots.Opening(t)
		stage.Room.Rim = 1 + 1.6 * share
		wobble = 0.03 + wobble * 0.5
	else
		eye, look, fov = Shots.Desk((t - T.CUT_FRONT) / (T.DESK_END - T.CUT_FRONT))
		stage.Room.Rim = 2
		wobble = 0.02 + wobble * 0.5
		-- Up with the headset while it is over the head; then round after it as it is flung, out to the floor past the
		-- desk's end, and back to them as they get their breath.
		local up = ease(span(t, T.GRIP - 0.1, T.WIND_UP + 0.15)) * (1 - ease(span(t, T.SWING - 0.05, T.LET_GO + 0.1)))
		look += Vector3.new(0, 1.1 * up, 0)
		local follow = ease(span(t, T.LET_GO - 0.04, T.LANDS + 0.15))
			* (1 - ease(span(t, T.LOOK_BACK, T.LOOK_BACK + 1.1)))
		local lying = scene.Lying
		local at = if lying then stage.At:PointToObjectSpace(lying.Position) else STRIKE
		-- As far as they stay whole in the frame's side: it is their anger, the headset only where it goes.
		look = look:Lerp(at + Vector3.new(-1.5, 0.9, 0), 0.4 * follow)
		eye += Vector3.new(1.3, 1.1, -0.4) * follow
		fov += 5 * follow
		-- In on them as they get their breath, the way to the pod lighting up behind them.
		local close = ease(span(t, T.LOOK_BACK - 0.3, T.TURN + 0.1))
		eye = eye:Lerp(Vector3.new(4.3, 3.7, -10.3), close)
		look = look:Lerp(Vector3.new(1.1, 4.1, -3), close)
		fov -= 3 * close
		if t >= T.PUNCH then
			-- In on the blow, whole on its first frame, and slowly out.
			local after = t - T.PUNCH
			fov -= 7 * math.exp(-after * 5)
			eye += Vector3.new(-0.2, -0.12, 0.5) * math.exp(-after * 6)
		end
		if t >= T.LANDS then
			local after = t - T.LANDS
			fov -= 4 * math.exp(-after * 7)
			look += Vector3.new(0, -0.35, 0) * math.exp(-after * 4)
		end
	end
	return CFrame.lookAt(stage.At * eye, stage.At * look) * shake(scene.Clock, wobble), fov
end

----------------------------------------------------------------------------------------------------------------------
-- Scene 4: TO THE POD (the lane and the pod, T.DESK_END to T.LAUNCH)
----------------------------------------------------------------------------------------------------------------------
local function lane(scene: TScene, t: number, dt: number): (CFrame, number)
	local stage = scene.Stage
	local body, room = stage.Body, stage.Room
	local bay = aisle(stage)
	local u = t - T.DESK_END
	if once(scene, "lane", T.DESK_END, t) then
		Room.Alarm(room, true)
		power(stage, 2, stage.Rig.Colors.Ready)
		Commander.Snap(body, Commander.POSES.Cool)
		local from = bay * Vector3.new(WALK_FROM, 3, 0)
		Commander.Place(body, CFrame.lookAt(from, from + bay.XVector))
		Commander.Go(body, { bay * Vector3.new(90, 3, 0) }, pace(stage))
		body.Speed = pace(stage)
		body.Gait = 1
		stage.Cue("Deck/Rumble")
		Room.Mood(room, "Stars", 0, 60)
		Room.Mood(room, "Pod", 1, 60)
	end
	scene.Quake = math.max(0, scene.Quake - dt * 2.2)
	local quake = 0.35 + scene.Quake
	for i, pass in PASSES do
		if once(scene, "pass" .. i, T.DESK_END + pass[1], t) then Room.Pass(room, pass[2]) end
		-- The station takes it as it goes by.
		if once(scene, "hit" .. i, T.DESK_END + pass[1] + 0.3, t) then
			Room.Quake(room, 0.8)
			scene.Quake = 1
			stage.Cue("Deck/Pass")
		end
	end
	if once(scene, "first", T.DESK_END + 1.9, t) then
		Room.Quake(room, 1)
		scene.Quake = 1
		stage.Cue("Deck/Pass", 0.8)
	end

	if t < CUT_POD then
		-- Down the lane, the lens backing away low on its other side, so the wall goes by behind them: Reyes's name, then
		-- Mira's, both dark.
		ground(stage, body)
		Commander.Step(body, dt)
		local x = (bay:Inverse() * body.Frame.Position).X
		local feet = body.Frame.Position.Y - 3 - bay.Position.Y
		-- Low and near: they stand in it and the room goes by.
		local eye = bay * Vector3.new(x + 8.8 - u * 0.3, 1.2, -3.8 + u * 0.3)
		return CFrame.lookAt(eye, bay * Vector3.new(x - 1.5, feet + 3.9, 1.9)) * shake(scene.Clock, 0.22 * quake + 0.06),
			50
	end

	-- The pod: the game's own getting in, from the last step up; then sat forward on the grips, and the eyes come up.
	if once(scene, "approach", CUT_POD, t) then
		-- A few strides short of the ramp's foot, where the game's getting in stands a body, walking at it: there by GET_IN.
		local start = Commander.ClipStart(body, "GetIn", IN_FROM, seat(stage))
		local way = Vector3.new(start.LookVector.X, 0, start.LookVector.Z).Unit
		local foot = Vector3.new(start.X, stage.At.Y + Room.FLOOR + 3, start.Z)
		local from = foot - way * pace(stage) * APPROACH
		Commander.Snap(body, Commander.POSES.Cool)
		Commander.Anchor(body, seat(stage))
		Commander.Place(body, CFrame.lookAt(from, from + way))
		Commander.Go(body, { foot + way * 6 }, pace(stage))
		body.Speed, body.Gait = pace(stage), 1
	end
	if once(scene, "stand", GET_IN, t) then
		-- The root is already on the seat (Anchor): nothing jumps.
		Commander.Place(body, seat(stage))
		Commander.Anchor(body, nil)
		Commander.Clip(body, "GetIn", IN_RATE, IN_FROM, 0.3)
	end
	if t < GET_IN then ground(stage, body) end
	if once(scene, "sit", SAT - 0.35, t) then stage.Cue("Intro/Sit") end
	if once(scene, "boss", SAT, t) then Commander.Clip(body, "PoseCommand", 1, 0, 0.7) end
	Commander.Step(body, dt)
	for level = 1, 4 do
		if once(scene, "power" .. level, LOOK - 0.1 + level * 0.28, t) then
			power(stage, level, if level >= 2 then stage.Rig.Colors.Ready else nil)
			stage.Cue("Intro/PowerTick" .. level)
		end
	end
	if once(scene, "key", LOOK + 1.1, t) then
		Room.Ready(room)
		stage.Cue("Events/PodPowerOn")
	end
	if once(scene, "card", T.CARD, t) then
		stage.Card(stage.Name)
		stage.Flash(0.55, 3.5)
		stage.Cue("Intro/CardHit")
		scene.Shake = 0.8
	end

	-- One move: from down the corridor in to a low place under their eyes, the pod tall behind them.
	local head = seat(stage).Position + Vector3.new(0, 1.9, 0)
	local come = ease(span(t, CUT_POD, T.CARD + 0.2))
	local settle = 1 - (1 - span(t, T.CARD, T.LAUNCH)) ^ 2
	local eye = head
		+ bay:VectorToWorldSpace(
			Vector3.new(-25 + come * 15 + settle * 1.2, -1.6 + come * 0.9, 5 - come * 6.6 + settle * 0.4)
		)
	local look = head + Vector3.new(0, 0.8 - come * 2.1, 0)
	return CFrame.lookAt(eye, look) * shake(scene.Clock, (0.3 - come * 0.2) * quake + 0.05 + scene.Shake),
		46 + come * 2 - settle * 8
end

----------------------------------------------------------------------------------------------------------------------
-- Scene 5: THE DROP (the hatch, T.LAUNCH to the end; it goes on in Fall)
----------------------------------------------------------------------------------------------------------------------
local function drop(scene: TScene, t: number, dt: number): (CFrame, number)
	local stage = scene.Stage
	local body, room, rig, pod = stage.Body, stage.Room, stage.Rig, stage.Pod
	local u = t - T.LAUNCH
	local home = stage.At * CFrame.new(Room.LAST)
	if once(scene, "drop", T.LAUNCH, t) then
		stage.Card(nil)
		scene.Launch = stage.Launch.New(pod, room.Puff, stage.Room.Model)
	end
	-- The door comes up over them, gathering speed, and slams.
	local shut = span(u, 0.1, SHUT + 0.2)
	rig.Visor(pod, 1 - span(u, 0.22, SHUT + 0.2) ^ 2)
	rig.Ramp(pod, 1 - shut * shut)
	if shut >= 1 and once(scene, "shut", T.LAUNCH + SHUT + 0.2, t) then
		-- The door, the charge and the trap door let go (HATCH) in one: a beat moved asks for a new bake.
		stage.Cue("Deck/DoorAndCharge")
		scene.Shake = 1.2
	end
	-- It charges: its walls beat amber over their blue, faster and faster, and it shakes on its leaves. Its lights stay
	-- all the way up, as they came on while the commander sat.
	local charge = span(u, CHARGE, FALL)
	local isBeat = u >= CHARGE and u < FALL and math.floor(u * (6 + 10 * charge)) % 2 == 0
	power(stage, 4, if isBeat then rig.Colors.Leaving else rig.Colors.Ready)
	if once(scene, "hatch", T.LAUNCH + HATCH, t) then
		stage.Launch.Hatch(scene.Launch)
		scene.Shake = 1
	end
	Room.Hatch(room, u - HATCH)
	local fall = u - FALL
	if fall > 0 and once(scene, "go", T.LAUNCH + FALL, t) then
		stage.Cue("Intro/Launch")
		-- The room goes quiet behind it as it falls away.
		stage.Stop("Deck/Bed", 0.8)
		stage.Stop("Deck/Alarm", 0.6)
		stage.Stop("Deck/Rumble", 0.8)
		-- The game's own drop in the stomach: off the seat, then slammed back in it.
		Commander.Clip(body, "Launch", 1, 0, 0.12)
	end
	local fallen = if fall > 0 then 0.5 * PULL * fall * fall else 0
	local tremble = if fall > 0 then Vector3.zero else shake(scene.Clock * 2, 0.16 * charge * charge).Position
	rig.Place(pod, home + tremble - Vector3.new(0, fallen, 0))
	if fall >= stage.Launch.Tune.BURN_AFTER then
		rig.Thrust(pod, 1)
	elseif fall <= 0 then
		rig.Thrust(pod, 0.5 * charge)
	end
	rig.Heat(pod, Scene.Heat(fall))
	stage.Launch.Step(scene.Launch, charge, fall, PULL * math.max(fall, 0))
	Commander.Place(body, seat(stage))
	Commander.Step(body, dt)

	-- Round it and up as it charges, then over the hole as it goes: the planet, and it falling at it.
	local bay = aisle(stage) * CFrame.new(Room.LAST.Z, 0, 0)
	local rise = ease(span(u, 0.2, HATCH))
	local over = ease(span(u, HATCH - 0.15, FALL + 0.75))
	local eye = Vector3.new(-15 + rise * 2.5, 4.2 + rise * 6.5, 8.5 - rise * 2):Lerp(Vector3.new(-5.5, 16.5, 1.4), over)
	local look = Vector3.new(0, 5 - rise * 0.6, 0):Lerp(Vector3.new(1.5, -24, 0), over)
	return CFrame.lookAt(bay * eye, bay * look) * shake(scene.Clock, 0.06 + charge * 0.2 + scene.Shake), 52 + over * 20
end

-- A frame of the scene `t` seconds in: steps the room, the body and what is outside the room, and gives back the camera.
function Scene.Step(scene: TScene, t: number, dt: number): (CFrame, number)
	local stage = scene.Stage
	scene.Clock += dt
	Room.Step(stage.Room, scene.Clock, dt, function(index: number, isRacing: boolean)
		stage.Cue("Deck/Beep" .. index, if isRacing then 1 else 0.7)
	end)

	local frame, fov
	if t < T.DESK_END then
		desk(scene, t, dt)
		frame, fov = deskCamera(scene, t)
	elseif t < T.LAUNCH then
		frame, fov = lane(scene, t, dt)
	else
		frame, fov = drop(scene, t, dt)
	end
	if t >= T.DESK_END and scene.Lying then Headset.Place(stage.Headset, scene.Lying) end

	stage.Impact(scene.ImpactFor > 0)
	scene.ImpactFor = math.max(0, scene.ImpactFor - dt)
	scene.Shake = math.max(0, scene.Shake - dt * 3)
	return frame, fov
end

return Scene
