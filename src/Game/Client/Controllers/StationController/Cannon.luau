-- The tutorial's Orbital Cannon as a scene (PlanTutorial.md section 3; the ending film's shot, Assets/cinematics/intro/
-- src/Shots/Cannon.luau, ported shot for shot): the T-Rex bursts out of the floor before the commander and the world
-- slows to a crawl round them, its colour going grey and blue (never stopped: a body moving in stopped time looks
-- inhuman). They have the caller in both hands already; the camera comes round them onto him and the Cannon's prompt is
-- up. The scene holds there until the press (Press), then: down onto the hands, the thumb lifted and brought down on
-- the button; the satellite over the planet, its rails opening, Doomsday's gather in the cannon's red and the ray; back
-- behind the commander as he crawls in under the mark, a hand off the brow, and the beam with time coming back (the
-- real cast's, its TargetSeconds of game time after the press: the land waits for the game clock). He is right on them
-- the whole time (TutorialService has him come up REX_STOP off, his snout over them), the commander turned to wherever
-- he really comes from. The shard his armor throws out flies straight to them (Shard): a hand goes up and takes it out
-- of the air, and it hands back.
-- A plain module: Moments makes one for its "Cannon" kind and steps it; the body and the overlay are the moment's.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Commander = require(script.Parent.Commander)
local Look = require(script.Parent.Look)
local Overlay = require(script.Parent.Overlay)
local Planet = require(script.Parent.Planet)
local Satellite = require(script.Parent.Satellite)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)

local Cannon = {}

-- The beats (real seconds). Before the press, from the scene's start: a look at him coming, then the commander, the
-- prompt up as the camera comes round. From the press: the hands and the thumb, space, the satellite's gather and its
-- shot (the ray's own RAY_AT after the gather), back on the ground, the hand off the brow; the beam lands as the game
-- clock reaches it (at about LAND: TutorialCore.CANNON_SECONDS is timed to it), never before LAND_FIRST nor after
-- LAND_MOST; the scene ends AFTER after it.
local T = table.freeze({
	OPENER = 1.1,
	PROMPT = 2.5,
	SWING = 3.8,
	LIFT_FROM = 0.55,
	LIFT_TO = 0.85,
	PRESS = 1.05,
	CUT_SPACE = 2,
	GATHER = 3.3,
	SAT_FIRE = 3.3 + Satellite.CHARGE,
	CUT_BACK = 3.3 + Satellite.CHARGE + 1.35,
	BROW = 3.3 + Satellite.CHARGE + 1.8,
	BROW_OFF = 3.3 + Satellite.CHARGE + 2.55,
	LAND_FIRST = 3.3 + Satellite.CHARGE + 2.85,
	LAND_MOST = 3.3 + Satellite.CHARGE + 4.1,
	-- After the land: the burn, the shard out of his armor into the commander's hand, a moment holding it.
	AFTER = 3.3,
	-- The hand goes up this long before the shard reaches it.
	CATCH = 0.55,
})
Cannon.T = T

local Tune = table.freeze({
	-- The slow world's grade (the film's): this much colour taken out, this much contrast and this blue at the full
	-- crawl, eased in over SLOW_IN and out round the beam's landing.
	SLOW_SATURATION = -0.42,
	SLOW_CONTRAST = 0.06,
	SLOW_TINT = Color3.fromRGB(200, 220, 255),
	SLOW_IN = 0.75,
	-- The beam's first frames: grey and hard.
	IMPACT_SECONDS = 0.1,
	-- The planet the satellite hangs by (the station's: +Y toward it), turned so the dig faces the gun, and how far
	-- off its side the satellite is; its gun along +X at it.
	PLANET = CFrame.new(0, 6000 - 1582, 58) * CFrame.Angles(0, 0, math.pi / 2) * CFrame.Angles(0, 0.5, 0),
	SAT_OFF = 330,
	SPREAD = 0.85,
	-- The caller's hold: the thumb this far off the button at rest, lifted this much more before the press.
	REACH = 0.75,
	LIFT = 0.18,
	-- Before the press the commander turns to him once he is this far off their front (radians).
	TURN = math.rad(14),
	-- A camera's eye is lifted in steps of this, up to this many, until nothing of the map stands close before it.
	EYE_LIFT = 2,
	EYE_TRIES = 4,
	EYE_CLEAR = 10,
})
local AIM = Vector3.xAxis
local SAT = Tune.PLANET.Position - AIM * (Planet.RADIUS + Tune.SAT_OFF)
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local WHITE = Color3.new(1, 1, 1)
local ORBITAL = DataCore.Abilities.ById[EAbilitiesIds.OrbitalCannon]
local Bodies = EnemyWorld:query(Components.Data, Components.CFrame):with(Tags.Enemy):cached()

-- Each cue the film's mix lays, as the game's own sounds layered (group, name, seconds after the beat), played flat.
type TLayer = { Group: string, Name: string, At: number }
local function layer(group: string, name: string, at: number): TLayer
	return table.freeze({ Group = group, Name = name, At = at })
end
local CUES: { [string]: { TLayer } } = table.freeze({
	Slow = { layer("Events", "PodCool", 0), layer("Bosses.SpiderQueen", "Whoosh", 0) },
	Button = { layer("Events", "CrusherButtonPress", 0), layer("Events", "CrusherBeep", 0.12) },
	SatTurn = { layer("Events", "PodHum", 0), layer("Events", "CrusherRise", 0), layer("Events", "SiegeDeploy", 0.5) },
	SatCharge = {
		layer("Events", "SiegeCharge", 0),
		layer("Events", "PodCharge", 0.2),
		layer("Events", "PodCharge", 0.6),
		layer("Events", "PodCharge", 0.95),
		layer("Events", "PodCharge", 1.2),
	},
	SatFire = { layer("Abilities", "OrbitalFire", 0), layer("Events", "TotemLand", 0), layer("Items", "Nuke", 0) },
	Whoosh = { layer("Bosses.SpiderQueen", "Whoosh", 0) },
	Land = { layer("Items", "Nuke", 0) },
})

export type TCannon = {
	Body: Commander.TBody,
	Overlay: Overlay.TOverlay,
	Frame: CFrame,
	Rex: Vector3,
	-- Toward him on the floor, and the commander's right.
	Ahead: Vector3,
	Side: Vector3,
	Caller: Model?,
	Button: Weld?,
	OnBeat: (name: string) -> (),
	Clock: number,
	Done: { [string]: boolean },
	-- The press (the scene's clock and the game clock then), and the beam's landing (the scene's clock).
	PressAt: number?,
	PressGame: number,
	LandAt: number?,
	Shake: number,
	Kick: number,
	Grade: ColorCorrectionEffect,
	Impact: number,
	-- The grade last written (in steps).
	Graded: number,
	IsSpace: boolean,
	Planet: Planet.TPlanet?,
	Satellite: Satellite.TSatellite?,
	Folder: Folder,
	Later: { { At: number, Group: string, Name: string } },
	-- The shard his armor threw out (Shard): the scene's clock it was thrown at and how long it flies to the hand.
	ShardAt: number?,
	ShardFlight: number,
	-- The map alone, for the cameras: the scene's own pieces and every body seen through.
	Params: RaycastParams,
}

local function ease(share: number): number
	share = math.clamp(share, 0, 1)
	return share * share * (3 - 2 * share)
end

local function out(share: number, power: number): number
	return 1 - (1 - math.clamp(share, 0, 1)) ^ power
end

local function span(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

local function shake(clock: number, magnitude: number): CFrame
	if magnitude <= 0 then return CFrame.identity end
	local x = math.sin(clock * 31.7) * 0.5 + math.sin(clock * 53.3 + 1.3) * 0.3 + math.sin(clock * 17.1 + 4) * 0.2
	local y = math.sin(clock * 37.9 + 2) * 0.5 + math.sin(clock * 47.1 + 0.4) * 0.3 + math.sin(clock * 21.3 + 5) * 0.2
	return CFrame.new(x * 0.4 * magnitude, y * 0.4 * magnitude, 0)
		* CFrame.Angles(y * 0.015 * magnitude, x * 0.015 * magnitude, 0)
end

local function cue(cannon: TCannon, name: string)
	for _, each in CUES[name] do
		if each.At <= 0 then
			SoundsCore.PlayFlatNamed(each.Group, each.Name)
		else
			table.insert(cannon.Later, { At = cannon.Clock + each.At, Group = each.Group, Name = each.Name })
		end
	end
end

local function once(cannon: TCannon, name: string, at: number, t: number): boolean
	if t < at or cannon.Done[name] then return false end
	cannon.Done[name] = true
	return true
end

-- The scene round the commander `body` standing at `frame`, the T-Rex at `rex`, the caller `caller` (its Button's weld
-- `button`) in their hands; `onBeat` hears Prompt (the Cannon's prompt is due), Press (the thumb on the button) and
-- Land (the beam on him).
function Cannon.New(
	body: Commander.TBody,
	overlay: Overlay.TOverlay,
	frame: CFrame,
	rex: Vector3,
	caller: Model?,
	button: Weld?,
	onBeat: (name: string) -> ()
): TCannon
	local ahead = (rex - frame.Position) * FLAT
	ahead = if ahead.Magnitude > 1e-3 then ahead.Unit else frame.LookVector * FLAT
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "TutorialSlow"
	grade.Parent = Lighting
	local folder = Instance.new("Folder")
	folder.Name = "TutorialCannon"
	folder.Parent = Workspace
	-- Already in both hands, the head up to what is coming (the film's: the caller in hand before the scene).
	Commander.Snap(body, Commander.POSES.DeviceLook)
	if caller and caller.PrimaryPart then Commander.Device(body, caller.PrimaryPart, button, Tune.REACH, 1) end
	body.LookPoint = rex + UP * 9
	local params = RaycastParams.new()
	local skipped: { Instance } = { folder, body.Model }
	for _, player in Players:GetPlayers() do
		if player.Character then table.insert(skipped, player.Character) end
	end
	params.FilterDescendantsInstances = skipped
	params.FilterType = Enum.RaycastFilterType.Exclude
	return {
		Body = body,
		Overlay = overlay,
		Frame = frame,
		Rex = rex,
		Ahead = ahead,
		Side = ahead:Cross(UP).Unit,
		Caller = caller,
		Button = button,
		OnBeat = onBeat,
		Clock = 0,
		Done = {},
		PressAt = nil,
		PressGame = 0,
		LandAt = nil,
		Shake = 0,
		Kick = 0,
		Grade = grade,
		Impact = 0,
		Graded = -1,
		IsSpace = false,
		Planet = nil,
		Satellite = nil,
		Folder = folder,
		Later = {},
		ShardAt = nil,
		ShardFlight = 0,
		Params = params,
	}
end

-- The shard his armor threw out flies to the commander over `flight` seconds: a hand goes up for it.
function Cannon.Shard(cannon: TCannon, flight: number)
	cannon.ShardAt = cannon.Clock
	cannon.ShardFlight = flight
end

-- Where the commander's right hand closes now (the shard flies to it).
function Cannon.Hand(cannon: TCannon): Vector3
	return Commander.HandNow(cannon.Body).Position
end

-- Where the T-Rex is on this client now (his feet), kept as the scene's mark of him while he is up. Until the press
-- the commander turns to him as he comes round (every shot is laid out along the way they face); from it they stand.
local function followRex(cannon: TCannon)
	for _, data, frame in Bodies do
		if data.Id ~= EEnemiesIds.TRex or frame.Position.X > 1e5 then continue end
		cannon.Rex = frame.Position
		if cannon.PressAt then return end
		local ahead = (frame.Position - cannon.Frame.Position) * FLAT
		if ahead.Magnitude < 1e-3 then return end
		ahead = ahead.Unit
		if math.acos(math.clamp(ahead:Dot(cannon.Ahead), -1, 1)) < Tune.TURN then return end
		cannon.Ahead = ahead
		cannon.Side = ahead:Cross(UP).Unit
		Commander.Face(cannon.Body, ahead)
		return
	end
end

-- The Cannon is called (the player's press, or for them): the scene goes on from where it waits.
function Cannon.Press(cannon: TCannon)
	if cannon.PressAt then return end
	cannon.PressAt = cannon.Clock
	cannon.PressGame = TimeCore.GameClock
end

-- A point off the commander: `x` toward him, `y` up, `z` to their right (the film's axes).
local function off(cannon: TCannon, x: number, y: number, z: number): Vector3
	return cannon.Frame.Position + cannon.Ahead * x + UP * y + cannon.Side * z
end

-- How slow the world looks (0 to 1): in with the crawl, out round the beam.
local function slowed(cannon: TCannon): number
	local landAt = cannon.LandAt
	local inShare = ease(cannon.Clock / Tune.SLOW_IN)
	if not landAt then return inShare end
	return inShare * (1 - ease(span(cannon.Clock, landAt - 0.12, landAt + 0.3)))
end

local function stepGrade(cannon: TCannon, dt: number)
	local grade = cannon.Grade
	if cannon.Impact > 0 then
		cannon.Impact -= dt
		if cannon.Graded ~= -2 then
			cannon.Graded = -2
			grade.Saturation, grade.Contrast, grade.TintColor = -1, 0.9, WHITE
		end
		return
	end
	local share = math.round(slowed(cannon) * 40) / 40
	if share == cannon.Graded then return end
	cannon.Graded = share
	grade.Saturation = Tune.SLOW_SATURATION * share
	grade.Contrast = Tune.SLOW_CONTRAST * share
	grade.TintColor = WHITE:Lerp(Tune.SLOW_TINT, share)
end

----------------------------------------------------------------------------------------------------------------------
-- Scene 10: THE ORBITAL CANNON, in space and back on the ground
----------------------------------------------------------------------------------------------------------------------
local function enterSpace(cannon: TCannon)
	cannon.IsSpace = true
	-- The station's light (it takes the slow grade off while it is up, and puts it back after).
	Look.On()
	Look.Shot("Space")
	local planet = Planet.New(Tune.PLANET)
	if planet then
		Planet.Spread(planet, Tune.SPREAD)
		planet.Model.Parent = cannon.Folder
	end
	cannon.Planet = planet
	cannon.Satellite = Satellite.New(cannon.Folder)
	cue(cannon, "SatTurn")
end

local function leaveSpace(cannon: TCannon)
	if not cannon.IsSpace then return end
	cannon.IsSpace = false
	Look.Off()
	if cannon.Planet then Planet.Destroy(cannon.Planet) end
	cannon.Planet = nil
	if cannon.Satellite then Satellite.Destroy(cannon.Satellite) end
	cannon.Satellite = nil
end

-- Out in space (p: seconds from the press): the satellite turning onto the dig, its gather and its shot, seen off its
-- shoulder with the planet low before it; in on the gather, then left behind by the ray.
local function space(cannon: TCannon, p: number, dt: number): (CFrame, number)
	if not cannon.IsSpace then enterSpace(cannon) end
	local charge = span(p, T.GATHER - 0.4, T.SAT_FIRE)
	local satellite = cannon.Satellite
	if satellite then
		local fired = if p >= T.SAT_FIRE then p - T.SAT_FIRE else nil
		Satellite.Step(satellite, SAT, AIM, 0.5 + (p - T.CUT_SPACE) * 0.1, charge, fired, cannon.Clock, dt)
		if once(cannon, "gather", T.GATHER, p) then
			Satellite.Charge(satellite, AIM)
			cue(cannon, "SatCharge")
		end
		if once(cannon, "satFire", T.SAT_FIRE, p) then
			Satellite.Fire(satellite, AIM)
			cue(cannon, "SatFire")
			Overlay.Flash(cannon.Overlay, 0.55, 5, Color3.fromRGB(255, 220, 206))
			cannon.Shake = 1.6
		end
		Satellite.StepRay(satellite, AIM, dt)
	end
	for i = 1, 4 do
		if charge > i * 0.2 - 0.1 and not cannon.Done[`tick{i}`] then
			cannon.Done[`tick{i}`] = true
			SoundsCore.PlayFlatNamed("Station.Intro", `PowerTick{i}`)
		end
	end
	local u = ease(span(p, T.CUT_SPACE, T.SAT_FIRE))
	local fired = out(span(p, T.SAT_FIRE, T.SAT_FIRE + 0.8), 2)
	local eye = SAT + Vector3.new(-30 + u * 10 - fired * 6, 13 - u * 4, 34 - u * 15 + fired * 3)
	local look = SAT + Vector3.new(6 + u * 2 + fired * 22, 2 - u * 2, -3)
	local frame = CFrame.lookAt(eye, look)
		* CFrame.Angles(0, 0, 0.1 - u * 0.07)
		* shake(cannon.Clock, 0.03 + cannon.Shake * 0.8 + charge ^ 3 * 0.25)
	return frame, 58 - u * 8 + fired * 12
end

-- Back on the ground behind the commander (p: seconds from the press): the mark on him, the goodbye, then the beam, and
-- time with it.
local function back(cannon: TCannon, p: number): (Vector3, Vector3, number, number)
	local body = cannon.Body
	local poses = Commander.POSES
	if once(cannon, "back", T.CUT_BACK, p) then
		leaveSpace(cannon)
		Commander.Device(body, nil)
		if cannon.Caller then cannon.Caller.Parent = nil end
		body.LookPoint = nil
		Commander.Snap(body, poses.Cool)
	end
	if once(cannon, "brow", T.BROW, p) then Commander.Pose(body, poses.Brow, 7, 0.95) end
	if once(cannon, "browOff", T.BROW_OFF, p) then
		Commander.Pose(body, poses.BrowOff, 10, 0.8)
		cue(cannon, "Whoosh")
	end
	-- The beam lands on the game clock (the real cast's): the scene's flash on its frame.
	local isDue = TimeCore.GameClock >= cannon.PressGame + (ORBITAL.TargetSeconds or 1)
	if not cannon.LandAt and p >= T.LAND_FIRST and (isDue or p >= T.LAND_MOST) then
		cannon.LandAt = cannon.Clock
		Overlay.Flash(cannon.Overlay, 1, 2.4)
		cannon.Impact = Tune.IMPACT_SECONDS
		cannon.Shake = 3.4
		cannon.Kick = 10
		Commander.Pose(body, poses.Cool, 3, 1)
		cue(cannon, "Land")
		cannon.OnBeat("Land")
	end
	local landed = cannon.LandAt
	local landP = if landed then landed - (cannon.PressAt :: number) else T.LAND_MOST
	-- Behind them, low on the floor: him over them, slow, the line from the sky on him, the hand, the beam.
	local u = ease(span(p, T.CUT_BACK, landP + 1))
	local eye = off(cannon, -9.5 + u, -1.4, 4.8 - u * 0.8)
	local look = off(cannon, 8, 7.2 + u, -1.4)
	-- Then in on the hand that takes the shard thrown out of his armor.
	local shardAt = cannon.ShardAt
	if shardAt then
		local since = cannon.Clock - shardAt
		local flight = cannon.ShardFlight
		if once(cannon, "catch", flight - T.CATCH, since) then Commander.Pose(body, poses.CallerUp, 9, 0.7) end
		if once(cannon, "caught", flight, since) then
			Overlay.Flash(cannon.Overlay, 0.4, 5, Color3.fromRGB(150, 255, 180))
			Commander.Kick(body, Commander.CHANNELS.TORSO + 3, -1.2)
			cannon.Shake = math.max(cannon.Shake, 0.9)
			cannon.Kick = 5
		end
		local closing = ease(span(since, flight * 0.35, flight + 0.5))
		eye = eye:Lerp(off(cannon, -5.6, 0.4, 3.4), closing)
		look = look:Lerp(Commander.HandNow(body).Position + UP * 0.4, closing)
	end
	return eye, look, 64 + math.min(cannon.Shake, 2) * 2.5, 0.03 + cannon.Shake
end

----------------------------------------------------------------------------------------------------------------------
-- Scene 9: THE T-REX'S CHARGE (up to the press)
----------------------------------------------------------------------------------------------------------------------
-- Before the press: a look at him coming at them, then the commander with the caller up, the camera coming round to
-- their side and onto him; it waits there.
local function waiting(cannon: TCannon, t: number): (Vector3, Vector3, number, number)
	if once(cannon, "slow", 0, t) then cue(cannon, "Slow") end
	if once(cannon, "prompt", T.PROMPT, t) then cannon.OnBeat("Prompt") end
	if t < T.OPENER then
		-- Low and out beside them: the T-Rex coming through the dead, at a crawl.
		local u = ease(t / T.OPENER)
		local eye = off(cannon, 6 + u * 1.5, -1.2 + u * 0.4, -9)
		return eye, cannon.Rex + UP * (9 + u), 54 + u * 4, 0.08 + cannon.Shake
	end
	local u = ease(span(t, T.OPENER, T.OPENER + T.SWING))
	local angle = 0.62 + u * 1.75
	local reach = 10.5 + u * 1.5
	local eye = off(cannon, math.cos(angle) * reach, -0.6 - u * 0.5, math.sin(angle) * reach * 0.9)
	local look = off(cannon, 1 + u * 9, 1.1 + u * 4.2, 0)
	return eye, look, 50 + u * 10, 0.04 + cannon.Shake * 0.6
end

----------------------------------------------------------------------------------------------------------------------
-- Scene 10: THE ORBITAL CANNON (from the press; space and back are above, from enterSpace)
----------------------------------------------------------------------------------------------------------------------
-- Down onto the hands over the left shoulder (p: seconds from the press): the thumb lifted off the button and down on it.
local function hands(cannon: TCannon, p: number): (CFrame, number)
	local body = cannon.Body
	if once(cannon, "hands", 0, p) then
		Commander.Pose(body, Commander.POSES.DeviceUp, 4, 1)
		body.LookPoint = nil
	end
	local lift = Tune.REACH + Tune.LIFT * ease(span(p, T.LIFT_FROM, T.LIFT_TO))
	local reach = lift * (1 - span(p, T.PRESS - 0.2, T.PRESS) ^ 2)
	if cannon.Caller and cannon.Caller.PrimaryPart then
		Commander.Device(body, cannon.Caller.PrimaryPart, cannon.Button, reach, 1)
	end
	if once(cannon, "press", T.PRESS, p) then
		cue(cannon, "Button")
		Commander.Kick(body, Commander.CHANNELS.TORSO + 3, -0.5)
		cannon.Shake = 0.18
		cannon.OnBeat("Press")
	end
	local u = ease(span(p, 0, T.CUT_SPACE))
	local eye = off(cannon, 0.5 + u * 0.15, 3.15 - u * 0.25, -2.5 + u * 0.3)
	local frame = CFrame.lookAt(eye, off(cannon, 1.75, 0.05, 0.05)) * shake(cannon.Clock, cannon.Shake * 0.4)
	return frame, 50 - u * 8
end

-- `eye` lifted until nothing of the map stands close before it on its way to `look` (Bravo's crystals at the
-- commander's back, the map's rocks), the scene's own pieces and the bodies seen through. Never pulled in along its
-- line: a cast from past the look point came back off the floor's own plates and put the lens inside the commander.
local function clearEye(cannon: TCannon, eye: Vector3, look: Vector3): Vector3
	local params = cannon.Params
	for lift = 0, Tune.EYE_TRIES do
		local from = eye + UP * (lift * Tune.EYE_LIFT)
		local way = look - from
		local reach = math.min(way.Magnitude, Tune.EYE_CLEAR)
		-- Both ways: a ray that starts inside a part does not hit it.
		local isBlocked = Workspace:Raycast(from, way.Unit * reach, params) ~= nil
			or Workspace:Raycast(from + way.Unit * reach, -way.Unit * reach, params) ~= nil
		if not isBlocked then return from end
	end
	return eye
end

-- A frame of the scene; gives back the camera, its field of view, and whether it is over.
function Cannon.Step(cannon: TCannon, dt: number): (CFrame, number, boolean)
	cannon.Clock += dt
	local t = cannon.Clock
	if not cannon.LandAt then followRex(cannon) end
	if not cannon.PressAt then cannon.Body.LookPoint = cannon.Rex + UP * 9 end
	local later = cannon.Later
	for i = #later, 1, -1 do
		local item = later[i]
		if t >= item.At then
			table.remove(later, i)
			SoundsCore.PlayFlatNamed(item.Group, item.Name)
		end
	end
	local frame, fov
	local pressAt = cannon.PressAt
	local p = if pressAt then t - pressAt else 0
	if pressAt and p < T.CUT_SPACE then
		frame, fov = hands(cannon, p)
	elseif pressAt and p < T.CUT_BACK then
		frame, fov = space(cannon, p, dt)
	else
		local eye, look, wide, shaken
		if pressAt then
			eye, look, wide, shaken = back(cannon, p)
		else
			eye, look, wide, shaken = waiting(cannon, t)
		end
		eye = clearEye(cannon, eye, look)
		frame, fov = CFrame.lookAt(eye, look) * shake(cannon.Clock, shaken), wide
	end
	if cannon.Planet then Planet.Fit(cannon.Planet, frame.Position) end
	stepGrade(cannon, dt)
	cannon.Shake = math.max(0, cannon.Shake - dt * 2.4)
	cannon.Kick *= math.exp(-dt * 5)
	Workspace.CurrentCamera.Focus = frame * CFrame.new(0, 0, -12)
	local landAt = cannon.LandAt
	return frame, fov + cannon.Kick, landAt ~= nil and t >= landAt + T.AFTER
end

function Cannon.Destroy(cannon: TCannon)
	leaveSpace(cannon)
	Commander.Device(cannon.Body, nil)
	cannon.Grade:Destroy()
	cannon.Folder:Destroy()
end

return Cannon
