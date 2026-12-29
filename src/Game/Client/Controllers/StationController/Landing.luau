-- The tutorial's landing (PlanTutorial.md section 2, shot 6), on from the fall's end: seen from the floor among the
-- dead, the pod comes down on fire as every pod does (dropPodShow) and hits where they close in; its blast throws the
-- ring of them (the server kills them for real, so the coins fly), and the game's title slams across the smoke. The rest
-- walk in on it from every side; inside, in the dark, the commander sits and listens to the fists on the hull. Then the
-- door opens on the Decoy, thrown far out over their heads: every one of them turns and goes for it, and through the
-- door left open the commander strides out behind their backs, the camera coming round behind them onto the player's
-- own view, the doll and the crowd on it in the middle of it (it pops a few seconds later: TutorialCore.DECOY_LIFE).
-- A plain module: StationController gives it the fall's stage (Fall.TDrop) and steps it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Commander = require(script.Parent.Commander)
local Fall = require(script.Parent.Fall)
local Riders = require(script.Parent.Parent.PodController.Riders)
local dropPodShow = require(script.Parent.Parent.Parent.Utils.dropPodShow)
local meteorFx = require(script.Parent.Parent.Parent.Utils.meteorFx)
local upgradePodFx = require(script.Parent.Parent.Parent.Utils.upgradePodFx)
local GameTitle = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GameTitle)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local FootstepsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.FootstepsController)
local dropPodRig = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dropPodRig)
local podClips = require(ReplicatedStorage.GlobalShared.Utils.podClips)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local podViews = require(ReplicatedStorage.Shared.Utils.podViews)

local Landing = {}

-- The beats, in seconds from the landing's first frame (the fall's end). The pod hits at HIT, its fall drawn over the
-- seconds before (dropPodShow's FALL_SHOWN), so it is in the sky as the shot opens.
local HIT: number = dropPodShow.Tune.FALL_SHOWN
-- The title holds a moment past its shine, then the crowd closes from every side with the camera coming down onto the
-- hull, and the cut inside comes as their fists land: no stretch of the pod alone (the user's, 2026-12-20: "too much
-- time focusing at the pod without doing nothing").
local CUT_INSIDE = HIT + 5.6
-- Shut in, in the dark, the scene waits at WAIT for the Decoy (the landing's clock held while it does: Held), then the
-- door opens and the doll is thrown out far over them (THROW); the shot outside watches them turn and go for it, and
-- at OPEN the commander gets up and walks out of the door it opened.
local WAIT = CUT_INSIDE + 1.2
local THROW = WAIT + 0.1 + dropPodShow.Tune.RAMP_AFTER + 0.12
local OPEN = THROW + 1.5
-- The commander gets up as the ramp comes down, and is out on its foot once the game's getting out has played (FOOT);
-- they watch the crowd on the doll while the pod shuts and lifts off behind them, and the camera comes round onto the
-- player's own view with it gone (handed back with it still standing, the pod's hull filled half of that view).
local OUT = OPEN + 0.55
local FOOT = OUT + podClips.CLIPS.GetOut.Seconds
local HAND = FOOT + 1.6
local T = table.freeze({
	CUT_LAND = HIT - 0.6,
	HIT = HIT,
	SEAT = HIT + 0.65,
	-- The title's first hit; it starts falling GameTitle.FALL before, and its second hit comes GameTitle.GAP after.
	TITLE = HIT + 0.85,
	TITLE_GAP = GameTitle.GAP,
	TITLE_OUT = HIT + 2.5,
	CUT_PUSH = HIT + 2.75,
	-- WAVE 1 on the HUD's plate as the title lets go of the screen: what the rule counts.
	WAVE = HIT + 2.8,
	-- The first fists on the hull, heard from outside just before the cut inside.
	KNOCK = CUT_INSIDE - 0.55,
	CUT_INSIDE = CUT_INSIDE,
	WAIT = WAIT,
	-- After the press (from WAIT): the door opens, the shot outside, the doll out of the doorway as the ramp comes down
	-- (dropPodShow's RAMP_AFTER and RAMP_FALL), its pop, and at OPEN the cut to the door the commander comes out of.
	CRACK = WAIT + 0.1,
	CUT_DOOR = WAIT + 0.2,
	THROW = THROW,
	OPEN = OPEN,
	-- The ramp has been down since the throw: the server stands the body at its foot.
	DOWN = OPEN + 0.1,
	OUT = OUT,
	-- The camera comes round behind them onto the player's own view, which it hands back on, the short way. It sets off
	-- as they come down the ramp: in 1.3 s, the long way round, it turned at 300 degrees a second (a snap: the user's,
	-- 2026-12-26).
	TURN = HAND - 2.5,
	HAND = HAND,
	-- Their gun drawn from their hands over the clip's last two steps, as every pod's rider draws theirs (Riders), so it
	-- is up and held as the game holds it when the body takes over.
	DRAW = FOOT - Riders.DRAW_BEFORE_END,
	-- Off its ramp: the pod shuts behind them and lifts off.
	FOOT = FOOT,
	SHUT = FOOT + 0.05,
	LIFT = FOOT + 0.25,
})
Landing.T = T
Landing.LENGTH = T.HAND :: number

local Tune = table.freeze({
	-- The hit's own blast, over the pod's: its crater and dust ring as wide as the ring it kills (TutorialService's
	-- BLAST), standing this long.
	BLAST = 16,
	CRATER_HOLD = 12,
	-- The lens kicked back by the hit this far, and how fast it comes in again.
	KICK = 5,
	KICK_RATE = 3,
	-- The walk out: the eye this far in front of the door, to its side and up, at this field of view.
	EXIT_OUT = 17,
	EXIT_SIDE = -8,
	EXIT_UP = 6.2,
	EXIT_FOV = 52,
	-- The fists on the hull, inside: a blow every so often, each jolting the cabin.
	THUD_MIN = 0.22,
	THUD_MAX = 0.6,
})
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

export type TLanding = {
	Stage: Fall.TDrop,
	Done: { [string]: boolean },
	Clock: number,
	Shake: number,
	Jolt: number,
	ThudAt: number,
	Pod: dropPodShow.TPod?,
	Front: podViews.TFront,
	Frame: CFrame,
	Cabin: any,
	CabinLight: PointLight,
	-- Where the turn round them starts (the open shot's eye and look as it began), and the view it ends on.
	TurnFrom: { Eye: Vector3, Look: Vector3 }?,
	Random: Random,
	-- The player's own view as the camera is handed back to it, and its field of view (CameraController.ReturnPose).
	ReturnPose: () -> (CFrame?, number),
	-- The player's own body (hidden under the commander's copy): the gun the copy draws is a copy of the one it holds.
	Own: Model?,
	-- Seconds the clock has been held at WAIT for the Decoy, and whether it was pressed (or fired for them).
	Held: number,
	IsPressed: boolean,
	-- How fast what moves in the shot runs: down to TutorialCore.PROMPT_SLOW while the Decoy is waited for (the match's
	-- clock slowed with it: TutorialService), back to 1 on the press.
	Pace: number,
}

local function ease(share: number): number
	share = math.clamp(share, 0, 1)
	return share * share * (3 - 2 * share)
end

local function span(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

local function shake(clock: number, magnitude: number): CFrame
	if magnitude <= 0 then return CFrame.identity end
	local x = math.sin(clock * 31.7) * 0.5 + math.sin(clock * 53.3 + 1.3) * 0.3 + math.sin(clock * 17.1 + 4) * 0.2
	local y = math.sin(clock * 37.9 + 2) * 0.5 + math.sin(clock * 47.1 + 0.4) * 0.3 + math.sin(clock * 21.3 + 5) * 0.2
	local z = math.sin(clock * 29.3 + 3) * 0.5 + math.sin(clock * 59.9 + 2.2) * 0.3
	return CFrame.new(x * 0.5 * magnitude, y * 0.5 * magnitude, 0)
		* CFrame.Angles(y * 0.02 * magnitude, x * 0.02 * magnitude, z * 0.015 * magnitude)
end

local function once(landing: TLanding, name: string, at: number, t: number): boolean
	if t < at or landing.Done[name] then return false end
	landing.Done[name] = true
	return true
end

-- `cabin` and its light: the fall's pod stood apart to look inside (Fall.Cabin's), handed on; `own`: the player's own
-- body, hidden under the copy.
function Landing.New(
	stage: Fall.TDrop,
	cabin: any,
	cabinLight: PointLight,
	returnPose: () -> (CFrame?, number),
	own: Model?
): TLanding
	-- Out of the fall's light (Fall's Fire), into the place's own.
	stage.Look(nil)
	local frame = podViews.Frame({ stage.Landing })
	local landing: TLanding = {
		Stage = stage,
		Done = {},
		Clock = 0,
		Shake = 0,
		Jolt = 0,
		ThudAt = 0,
		Pod = dropPodShow.New(stage.Landing, T.HIT, stage.Name),
		Front = podViews.Front(frame, { stage.Landing }),
		Frame = frame,
		Cabin = cabin,
		CabinLight = cabinLight,
		TurnFrom = nil,
		Random = Random.new(31),
		ReturnPose = returnPose,
		Own = own,
		Held = 0,
		IsPressed = false,
		Pace = 1,
	}
	local pod = landing.Pod
	if pod then
		-- Lit and blue as it was through scenes 4 and 5 (the real arrival's colour), with no sweep on landing.
		dropPodShow.Timer(pod, dropPodRig.LIGHTS, dropPodRig.Colors.Ready)
		dropPodShow.Powered(pod)
		pod.Feel = function(_at: Vector3, strength: number)
			landing.Shake = math.max(landing.Shake, strength * 1.5)
		end
	end
	return landing
end

-- Where the commander's seat is: in the pod as it falls and settles, then where it stood. They are out on the floor by
-- the time it lifts off, their walk out still played from that seat: on the pod's own frame they went up with it.
local function seat(landing: TLanding): CFrame
	local pod = landing.Pod
	return PodCore.SeatRoot(if pod and not pod.IsLifting then pod.Frame else landing.Stage.Landing)
end

-- The hit: the blast over the pod's own, the flash and the impact frame, the ring thrown (the server's kills).
local function hit(landing: TLanding)
	local stage = landing.Stage
	local at = stage.Landing.Position
	meteorFx.Land(at, Tune.BLAST, false, Tune.CRATER_HOLD)
	upgradePodFx.Land(at)
	stage.Cue("Intro/Boom")
	stage.Flash(1, 2.2)
	stage.Impact(true)
	landing.Shake = 3.4
	Commander.Clip(stage.Body, "Impact", 1, 0, 0.05)
	stage.Beat(2)
end

-- A fist on the hull from outside, `strength` of a full blow.
local function knock(landing: TLanding, strength: number)
	landing.Stage.Cue("Intro/Thud", strength)
	landing.Shake = math.max(landing.Shake, 0.6 * strength)
end

-- The commander's gun drawn from their hands as they come off the ramp: a copy of the one their own body holds, drawn
-- and held by the game's own hold (BodyPoseController), as a pod's rider draws theirs (Riders), so the body takes over
-- with nothing jumping. Their walk out stays the clip's: the copy turns about where it puts them.
local function draw(landing: TLanding)
	local own = landing.Own
	if not own then return end
	local model = landing.Stage.Body.Model
	BodyPoseController.Adopt(model, true)
	BodyPoseController.Ahead(model, true)
	Riders.DrawGun(model, own)
end

----------------------------------------------------------------------------------------------------------------------
-- Scene 6: THE LANDING (0 to T.CUT_INSIDE) and the end of scene 7 (outside again from T.OPEN)
----------------------------------------------------------------------------------------------------------------------
-- How far the camera has come round onto the player's own view (0 to 1).
local function homeShare(t: number): number
	return ease(span(t, T.TURN, T.HAND))
end

-- The camera while it is outside: (eye, look, field of view).
local function outside(landing: TLanding, t: number): (Vector3, Vector3, number)
	local stage = landing.Stage
	local front = landing.Front
	local pod = landing.Pod
	if t < T.CUT_LAND then
		-- Low among them, looking up where it comes down from: up only part of the way, so they stand in the frame
		-- under it, the fire coming down at them.
		local falling = if pod then pod.Frame.Position else stage.Landing.Position
		local u = ease(t / T.CUT_LAND)
		local away = falling - front.Low
		local flat = away * FLAT
		local pitch = math.atan2(away.Y, flat.Magnitude) * 0.62
		local look = front.Low + flat.Unit * math.cos(pitch) * 10 + UP * math.sin(pitch) * 10
		return front.Low, look, 72 - u * 6
	elseif t < T.CUT_PUSH then
		-- Wide on the floor: the hit comes at the lens, then it creeps in through the smoke under the title.
		local kick = if t >= T.HIT then math.exp(-(t - T.HIT) * Tune.KICK_RATE) * Tune.KICK else 0
		local creep = ease(span(t, T.HIT + 0.5, T.CUT_PUSH))
		local base = front.Far:Lerp(front.Near, creep * 0.7) + UP * 2.5
		local back = ((base - front.PodLook) * FLAT).Unit
		local falling = if pod and t < T.HIT then pod.Frame.Position + UP * 4 else front.PodLook
		local look = falling:Lerp(front.PodLook, ease(span(t, T.HIT - 0.15, T.HIT + 0.2)))
		return base + back * kick + UP * (creep * 1.2), look, 56 + landing.Shake * 3
	elseif t < T.CUT_INSIDE then
		-- Up over their heads, swinging round the front of the pod and coming down onto its hull as they close on it
		-- from every side, so the cut inside comes as they reach it.
		local u = ease(span(t, T.CUT_PUSH - 0.3, T.CUT_INSIDE + 0.3))
		local out = front.Near - front.PodLook
		local turn = CFrame.Angles(0, math.rad(28 - u * 46), 0)
		local reach = (out * FLAT).Magnitude * (1.35 - u * 0.5)
		local eye = front.PodLook + turn:VectorToWorldSpace((out * FLAT).Unit) * reach + UP * (16 - u * 9.5)
		return eye, front.PodLook + UP * (u * 1.4 - 1), 58 - u * 8 + landing.Shake * 2
	end
	-- Out in front of the open door and over the heads of the dead, on the side away from the doll they are leaving
	-- for (the field keeps that ground clear: TutorialService/Field's FRONT): the commander comes down the ramp behind
	-- their backs; then the camera turns round behind them as the pod lifts off.
	local frame = landing.Frame
	local u = ease(span(t, T.OPEN, T.TURN))
	local eye = (frame * CFrame.new(Tune.EXIT_SIDE + u * 1.5, Tune.EXIT_UP - u * 0.4, -(Tune.EXIT_OUT - u * 3))).Position
	local look = (frame * CFrame.new(0, 4.4 - u * 0.8, -3 - u * 4)).Position
	if t < T.TURN then return eye, look, Tune.EXIT_FOV end
	local from = landing.TurnFrom or { Eye = eye, Look = look }
	landing.TurnFrom = from
	local pose, fov = landing.ReturnPose()
	if not pose then return eye, look, Tune.EXIT_FOV end
	-- Onto their own field of view too: handed back at another, the view jumped by it in one frame.
	local home = homeShare(t)
	local turned, pivot = podViews.Turn(landing.Frame, from.Eye, from.Look, pose, home, true)
	return turned, pivot, Tune.EXIT_FOV + (fov - Tune.EXIT_FOV) * home
end

----------------------------------------------------------------------------------------------------------------------
-- Scene 7: THE DECOY (T.CUT_INSIDE to the hand back)
----------------------------------------------------------------------------------------------------------------------
-- Inside, in the dark: the hull drummed on, the cabin jumping with each blow.
local function inside(landing: TLanding, t: number, dt: number): CFrame
	local stage = landing.Stage
	local rig = landing.Cabin
	if once(landing, "inside", T.CUT_INSIDE, t) then
		stage.Look("Dark")
		stage.Cue("Cut/All")
		stage.Cue("Intro/Muffle")
		rig.Model.Parent = stage.Folder
		Commander.Clip(stage.Body, "PoseCommand", 1, 0, 0.01)
		-- Shut in the dark: its own lights down to a glow.
		dropPodRig.Cabin(rig, 0.12)
		dropPodRig.Lamp(rig, 0)
		dropPodRig.Lights(rig, 2)
		dropPodRig.Slit(rig, nil)
		-- A blow on the cut: the fists heard outside go on inside at once.
		landing.ThudAt = landing.Clock + 0.12
	end
	-- On the scene's own clock: the landing's holds still while it waits for the Decoy, and the fists go on.
	if landing.Clock >= landing.ThudAt then
		landing.ThudAt = landing.Clock + landing.Random:NextNumber(Tune.THUD_MIN, Tune.THUD_MAX)
		landing.Jolt = 1
		landing.Shake = math.max(landing.Shake, 0.5)
		stage.Cue("Intro/ThudIn", landing.Random:NextNumber(0.7, 1))
	end
	landing.Jolt = math.max(0, landing.Jolt - dt * 7)
	local cabinAt = Fall.CABIN
	local offset = shake(landing.Clock * 2 + 3, 0.05 + landing.Jolt * 0.5)
	dropPodRig.Place(rig, cabinAt * CFrame.new(offset.Position * 0.6))
	local crawl = 0.5 + 0.5 * math.sin(landing.Clock * 5.1) * math.sin(landing.Clock * 3.3 + 1)
	-- What light there is comes through the slits, cut by what crawls over them.
	landing.CabinLight.Brightness = 0.04 + 0.2 * crawl
	Commander.Place(stage.Body, PodCore.SeatRoot(rig.Frame))
	local head = (cabinAt * PodCore.SEAT).Position + UP * 0.9
	local u = ease(span(t, T.CUT_INSIDE, T.OPEN))
	local eye = head + cabinAt:VectorToWorldSpace(Vector3.new(1.5 - u * 0.5, 1.5 - u * 0.2, -5 + u * 0.5))
	return CFrame.lookAt(eye, head - UP * 0.3) * shake(landing.Clock, landing.Shake * 0.4)
end

-- The Decoy's shot: out in front of the pod and to its side, over the heads at its door: the open doorway at one edge
-- of the frame, the doll thrown out of it far over them to where it lands, and every one of them turning after it.
local function decoyShot(landing: TLanding, t: number): CFrame
	local frame = landing.Frame
	local u = ease(span(t, T.CUT_DOOR, T.OPEN))
	local door = (frame * CFrame.new(0, 3, -3.6)).Position
	local doll = (frame * CFrame.new(TutorialCore.DECOY_AT)).Position + UP * 2
	local eye = (frame * CFrame.new(-14 + u * 2, 8 - u, -15 + u * 2)).Position
	local look = door:Lerp(doll, 0.4 + u * 0.35)
	return CFrame.lookAt(eye, look) * shake(landing.Clock, 0.08 + landing.Shake)
end

-- Where the doll leaves the pod: its doorway, at a hand's height.
function Landing.DoorAt(landing: TLanding): Vector3
	return (landing.Frame * CFrame.new(0, 3, -3.6)).Position
end

-- Seconds the landing's clock has been held for the Decoy: the scene's end is that much later.
function Landing.Held(landing: TLanding): number
	return landing.Held
end

-- The Decoy pressed (or fired for them): the scene goes on from its wait.
function Landing.Press(landing: TLanding)
	landing.IsPressed = true
end

-- Whether the scene waits, shut in, for the Decoy now (`t` the landing's clock as StationController keeps it).
function Landing.IsWaiting(landing: TLanding, t: number): boolean
	return not landing.IsPressed and t - landing.Held >= T.WAIT
end

-- A frame of the landing `t` seconds in; gives back the camera.
function Landing.Step(landing: TLanding, t: number, dt: number): (CFrame, number)
	local stage = landing.Stage
	local body = stage.Body
	local pod = landing.Pod
	-- Under the Decoy's prompt nothing moves enough to look at but the card (the user's, 2026-12-21): the fists, the
	-- cabin's jumps, what crawls over the slits and the commander all run slow, and are let go at once by the press.
	if Landing.IsWaiting(landing, t) then
		landing.Pace = math.max(landing.Pace - dt / TutorialCore.PROMPT_IN, TutorialCore.PROMPT_SLOW)
	elseif landing.Pace < 1 then
		landing.Pace = math.min(landing.Pace + dt / TutorialCore.PROMPT_OUT, 1)
	end
	dt *= landing.Pace
	landing.Clock += dt
	-- Held at the wait until the Decoy is pressed: what moves meanwhile runs on the scene's own clock (Clock).
	t -= landing.Held
	if t >= T.WAIT and not landing.IsPressed then
		landing.Held += t - T.WAIT
		t = T.WAIT
	end
	-- Scene 6.
	if once(landing, "start", 0, t) then
		stage.Cue("Intro/Incoming")
		stage.Pod.Model.Parent = nil
	end
	if pod then dropPodShow.Step(pod, t, dt) end
	if once(landing, "hit", T.HIT, t) then hit(landing) end
	if once(landing, "impactOff", T.HIT + 0.09, t) then stage.Impact(false) end
	if once(landing, "seat", T.SEAT, t) then Commander.Clip(body, "Seat", 1, 0, 0.4) end
	if once(landing, "titleIn", T.TITLE - GameTitle.FALL, t) then
		stage.Title(true)
		-- Both its hits in one, baked on GameTitle's FALL and GAP.
		stage.Cue("Intro/Title")
	end
	if once(landing, "title", T.TITLE, t) then
		stage.Flash(0.6, 4)
		landing.Shake = math.max(landing.Shake, 1.8)
	end
	if once(landing, "title2", T.TITLE + T.TITLE_GAP, t) then landing.Shake = math.max(landing.Shake, 1.5) end
	if once(landing, "titleOut", T.TITLE_OUT, t) then stage.Title(false) end
	if once(landing, "wave", T.WAVE, t) then stage.Wave() end
	-- The first of them at the hull: their fists on it, heard from outside, each jolting the shot.
	if once(landing, "knock", T.KNOCK, t) then knock(landing, 0.9) end
	if once(landing, "knock2", T.KNOCK + 0.28, t) then knock(landing, 0.75) end

	-- Scene 7 (from T.CUT_INSIDE: the cut inside is the camera's, below).
	if once(landing, "press", T.WAIT + 0.001, t) then
		landing.Jolt = 1
		Commander.Kick(body, 1, 2)
	end
	if once(landing, "crack", T.CRACK, t) and pod then dropPodShow.Open(pod, T.CRACK) end
	-- The inside's light and cabin go only as the camera leaves them: gone at the crack, the inside shot's last tenth
	-- of a second drew the commander sat in the open sky (the cabin stands far over the map).
	if once(landing, "lit", T.CUT_DOOR, t) then
		stage.Look(nil)
		-- The dead heard through the hull stay behind with it.
		stage.Stop("Intro/Muffle", 0.15)
		landing.Cabin.Model.Parent = nil
	end
	-- The server throws it (TutorialService's Decoy beat) as the shot outside looks at the doorway.
	if once(landing, "throw", T.THROW, t) then stage.Beat(4) end
	if once(landing, "go", T.THROW + 0.9, t) then stage.Say(Translate.Mark("They can't resist it. Go!"), 2, "Glad") end

	local frame, fov
	if t >= T.CUT_DOOR and t < T.OPEN then
		frame, fov = decoyShot(landing, t), 64
	elseif t >= T.CUT_INSIDE and t < T.OPEN then
		frame, fov = inside(landing, t, dt), 56
	else
		if once(landing, "open", T.OPEN, t) then Commander.Clip(body, "Seat", 1, 0, 0.01) end
		if once(landing, "down", T.DOWN, t) then stage.Beat(3) end
		if once(landing, "out", T.OUT, t) then
			-- On the map from here: their steps are the game's own, no longer the station's tread.
			body.OnStep = function(foot: string, _scale: number, isOnPod: boolean?)
				FootstepsController.StepOn(body.Model, foot, if isOnPod then Enum.Material.Metal else nil)
			end
			Commander.Clip(body, "GetOut", 1, 0, 0.2)
			-- In the world for good now: the player's own view is found round it from here.
			Commander.Quiet(body.Model)
		end
		if once(landing, "draw", T.DRAW, t) then draw(landing) end
		-- Off the ramp: their eyes on the crowd on the doll, the pod shut and gone up behind them.
		if once(landing, "watch", T.FOOT - 0.5, t) then
			body.LookPoint = (landing.Frame * CFrame.new(TutorialCore.DECOY_AT)).Position + UP * 2
		end
		if once(landing, "shut", T.SHUT, t) and pod then
			dropPodShow.Shut(pod, T.SHUT)
			dropPodShow.Lift(pod, T.LIFT)
		end
		Commander.Place(body, seat(landing))
		local eye, look, wide = outside(landing, t)
		-- The hand's shake is let go of on the way home, or its last jolt ends in a jump.
		local held = (0.06 + landing.Shake) * (1 - homeShare(t))
		frame, fov = CFrame.lookAt(eye, look) * shake(landing.Clock, held), wide
	end
	Commander.Step(body, dt)
	upgradePodFx.Step(1)
	meteorFx.Step(1)
	landing.Shake = math.max(0, landing.Shake - dt * 2.4)
	return frame, fov
end

-- After the hand back: the pod (shut and lifting off since FOOT) climbs away; true once it is gone.
function Landing.Leave(landing: TLanding, t: number, dt: number): boolean
	local pod = landing.Pod
	if not pod then return true end
	dropPodShow.Step(pod, t, dt)
	upgradePodFx.Step(1)
	meteorFx.Step(1)
	return pod.IsGone
end

function Landing.Destroy(landing: TLanding)
	if landing.Pod then dropPodShow.Destroy(landing.Pod) end
	landing.Pod = nil
	dropPodRig.Destroy(landing.Cabin)
end

return Landing
