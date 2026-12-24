-- The tutorial's Orbital Cannon as a scene (PlanTutorial.md section 3; the ending film's shot, Assets/cinematics/intro/
-- src/Shots/Cannon.luau, ported shot for shot): the T-Rex comes at the commander and the world slows to a crawl round
-- them, its colour going grey and blue (never stopped: a body moving in stopped time looks inhuman). They have the
-- caller in both hands already; the camera comes round them onto him and the Cannon's prompt is up. The scene holds
-- there until the press (Press), then: down onto the hands, the thumb lifted and brought down on the button, which is
-- when the Cannon is called (the beat "Press": the real cast's call is heard on the button, never before); the
-- satellite over the planet, its rails opening, Doomsday's gather in the cannon's red and the ray; back behind the
-- commander as he crawls in under the mark, a hand off the brow, and the beam with time coming back (the real cast's,
-- its TargetSeconds of game time after the thumb: the land waits for the game clock). The commander is turned to
-- wherever he really comes from, and every shot on the ground is laid where the dig does not stand in its way
-- (pickView: the player picks where they meet him). The shard his armor throws out flies straight to them (Shard): a
-- hand goes up and takes it out of the air, and it hands back.
-- A plain module: Moments makes one for its "Cannon" kind and steps it; the body and the overlay are the moment's.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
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
-- prompt up as the camera comes round. From the press: the hands and the thumb (PRESS: the call), space, the
-- satellite's gather and its shot (the ray's own RAY_AT after the gather), back on the ground, the hand off the brow; the
-- beam lands as the game clock reaches it (TutorialCore.CANNON_SECONDS, from the thumb, is timed to it), never before
-- LAND_FIRST nor after LAND_MOST; the shard is then held in the hand until the run to the pod takes the scene over
-- (StationController.Board), or for AFTER with no pod come.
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
	-- After the land: the burn, the shard out of his armor into the commander's hand, held up under GOOBER's two lines.
	-- The pod's fall is cut to about 5.7 in (the user's, 2026-12-23: one cinematic from here to the lift-off; the view
	-- was the player's own again for 2 s between the two): this is only for a pod that never comes.
	AFTER = 10,
	-- From the catch the lens goes on round behind them over this long.
	CATCH_DRIFT = 4.4,
	-- The hand goes up this long before the shard reaches it, and thrusts it up for all to see this long after.
	CATCH = 0.55,
	RAISE = 0.26,
})
Cannon.T = T

local Tune = table.freeze({
	-- The slow world's grade (the film's), over its light (Look.Crawl): this much colour taken out, this much contrast
	-- and this blue at the full crawl, eased in over SLOW_IN and out round the beam's landing.
	SLOW_SATURATION = -0.12,
	SLOW_CONTRAST = 0.1,
	SLOW_TINT = Color3.fromRGB(200, 220, 255),
	SLOW_IN = 0.75,
	-- The heart comes in once the world has slowed, and goes under the thumb's press.
	HEART_AT = 0.7,
	-- The beam's first frames: grey and hard.
	IMPACT_SECONDS = 0.1,
	-- The planet the satellite hangs by, its top (+Y) turned to the gun: what is on top is where he stands (enterSpace).
	-- How far off it the satellite is, its gun along +X at it.
	PLANET = CFrame.new(0, 6000 - 1582, 58) * CFrame.Angles(0, 0, math.pi / 2) * CFrame.Angles(0, 0.5, 0),
	SAT_OFF = 330,
	SPREAD = 0.85,
	-- The prompt dims the screen round its card to 0.42 (UI/Spotlight): the exposure is opened by this much under it, in
	-- and out at this rate a second, so the two of them stay seen for as long as the scene waits.
	LIFT_PROMPT = 1.5,
	LIFT_RATE = 2.5,
	-- And by this much back on the ground, so the commander's hand to the brow is seen against him.
	LIFT_BACK = 1,
	-- The scene's one light on the ground, the Cannon's red: on the caller while it is in hand. None under the mark on
	-- him: it turned him and the commander's raised arm before him one pink.
	GLOW = Color3.fromRGB(255, 70, 60),
	GLOW_RANGE = 14,
	GLOW_BRIGHTNESS = 0.35,
	GLOW_PRESS = 0.8,
	-- The caller's hold: the thumb this far off the button at rest, lifted this much more before the press.
	REACH = 0.75,
	LIFT = 0.18,
	-- Before the press the commander turns to him once he is this far off their front (radians).
	TURN = math.rad(14),
	-- Each ground shot is laid where it sees its subject wherever the T-Rex was met (pickView): its eye turned about the
	-- commander by these (radians, the shot as written first), mirrored across their front, then brought in to these
	-- shares of its reach, until the lines from what it looks at to the lens and LENS_ROOM round it (studs, across and
	-- up) are clear of the map. An eye still blocked on a frame by something near it is brought in along its line, up
	-- to PULL_MOST, never nearer its subject than EYE_NEAREST.
	VIEW_YAWS = table.freeze({ 0, 0.45, -0.45, 0.9, -0.9, 1.35, -1.35 }),
	VIEW_REACHES = table.freeze({ 1, 0.75, 0.55 }),
	LENS_ROOM = Vector2.new(1.6, 1),
	LENS_PAST = 0.6,
	EYE_NEAREST = 2.5,
	PULL_MOST = 6,
	-- Invisible walls hide nothing: a line is looked along past this many of them.
	SEE_THROUGH = 4,
})
local AIM = Vector3.xAxis
local SAT = Tune.PLANET.Position - AIM * (Planet.RADIUS + Tune.SAT_OFF)
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local WHITE = Color3.new(1, 1, 1)
-- The close on the hand that takes the shard (off's axes): the eye, and the hand up, about where it goes.
local CATCH_EYE = Vector3.new(-5.6, 0.4, 3.4)
local CATCH_LOOK = Vector3.new(0.4, 2.4, 0.9)
-- Where the lens drifts to while they hold it: right behind them, for the flip from hand to hand across it (Shard.Flip).
local CATCH_END = Vector3.new(-5.3, 1.1, 0.5)
-- What the shot down onto the hands looks at (off's axes): the caller before the chest.
local HANDS_LOOK = Vector3.new(1.75, 0.05, 0.05)
local ORBITAL = DataCore.Abilities.ById[EAbilitiesIds.OrbitalCannon]
local Bodies = EnemyWorld:query(Components.Data, Components.CFrame):with(Tags.Enemy):cached()

-- A ground shot as it is laid out on the floor it is played on (pickView): its eye turned Yaw about the commander and
-- brought in to Reach of its distance off them, both eye and what it looks at mirrored across their front (Mirror -1).
type TView = { Yaw: number, Mirror: number, Reach: number }
-- A point a shot passes through, in the commander's axes (off's): its eye and what it looks at, or a fixed world point
-- for that (the T-Rex) with IsFixed.
type TSample = { Eye: Vector3, Look: Vector3, IsFixed: boolean? }
-- Each view in the order it is tried: the shot as written first, the least changed next.
local VIEWS: { TView } = {}
for _, reach in Tune.VIEW_REACHES do
	for _, yaw in Tune.VIEW_YAWS do
		table.insert(VIEWS, table.freeze({ Yaw = yaw, Mirror = 1, Reach = reach }))
		table.insert(VIEWS, table.freeze({ Yaw = yaw, Mirror = -1, Reach = reach }))
	end
end
-- The lens's middle and corners round it, in shares of LENS_ROOM (right, up): less room under it, over the floor.
local LENS = table.freeze({
	Vector2.zero,
	Vector2.new(1, 0.6),
	Vector2.new(-1, 0.6),
	Vector2.new(1, -0.4),
	Vector2.new(-1, -0.4),
})

-- Each cue the film's mix lays, as the game's own sounds layered (group, name, seconds after the beat), played flat.
type TLayer = { Group: string, Name: string, At: number }
local function layer(group: string, name: string, at: number): TLayer
	return table.freeze({ Group = group, Name = name, At = at })
end
local CUES: { [string]: { TLayer } } = table.freeze({
	Slow = { layer("Station.Field", "TimeSlows", 0) },
	Button = { layer("Station.Cannon", "Thumb", 0) },
	SatTurn = { layer("Station.Cannon", "SatTurns", 0) },
	-- Baked to the shot: it stops for a breath just before it (Satellite.CHARGE).
	SatCharge = { layer("Station.Cannon", "SatCharges", 0) },
	SatFire = { layer("Station.Cannon", "SatFires", 0) },
	Salute = { layer("Station.Cannon", "Salute", 0) },
	Land = { layer("Station.Cannon", "BeamLands", 0) },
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
	-- How far the exposure is opened under the prompt's dim (0 to 1).
	Lift: number,
	IsSpace: boolean,
	Planet: Planet.TPlanet?,
	Satellite: Satellite.TSatellite?,
	Folder: Folder,
	-- The Cannon's red (Tune.GLOW), and the brightness last written.
	Glow: PointLight,
	GlowAt: Part,
	Glowing: number,
	Later: { { At: number, Group: string, Name: string } },
	-- The heart heard while the world waits on the press (a loop).
	Heart: Sound?,
	-- The shard his armor threw out (Shard): the scene's clock it was thrown at and how long it flies to the hand.
	ShardAt: number?,
	ShardFlight: number,
	-- What the lens is on once it is caught (the shard, eased: Moments), nil until then.
	LookAt: Vector3?,
	-- The map alone, for the cameras: the scene's own pieces and every body seen through.
	Params: RaycastParams,
	-- Each ground shot's view as picked (pickView), and the way the commander faced when it was.
	Views: { [string]: { View: TView, Ahead: Vector3 } },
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

local function stopHeart(cannon: TCannon)
	local heart = cannon.Heart
	cannon.Heart = nil
	if heart then heart:Destroy() end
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
	local glowAt = Instance.new("Part")
	glowAt.Name = "Glow"
	glowAt.Anchored, glowAt.CanCollide, glowAt.CanQuery, glowAt.CanTouch = true, false, false, false
	glowAt.Transparency = 1
	glowAt.Size = Vector3.one * 0.2
	local glow = Instance.new("PointLight")
	glow.Color = Tune.GLOW
	glow.Brightness = 0
	glow.Range = Tune.GLOW_RANGE
	glow.Shadows = false
	glow.Parent = glowAt
	glowAt.Parent = folder
	-- The planet of the shot in space, made now and drawn too small to be seen until then (Planet.Ghost): made on the
	-- cut, its pictures were still coming in, a blur the size of the screen, for the shot's first second.
	local planet = Planet.New(Tune.PLANET)
	if planet then
		Planet.Spread(planet, Tune.SPREAD)
		planet.Model.Parent = folder
		Planet.Ghost(planet, Workspace.CurrentCamera.CFrame)
	end
	-- Already in both hands, the head up to what is coming (the film's: the caller in hand before the scene).
	Commander.Snap(body, Commander.POSES.DeviceLook)
	if caller and caller.PrimaryPart then Commander.Device(body, caller.PrimaryPart, button, Tune.REACH, 1) end
	body.LookPoint = rex + UP * 9
	local params = RaycastParams.new()
	local skipped: { Instance } = { folder, body.Model }
	for _, player in Players:GetPlayers() do
		if player.Character then table.insert(skipped, player.Character) end
	end
	-- The crowd and the T-Rex are seen through (nothing may raycast an enemy, and a lens behind one still sees past).
	local enemies = Workspace:FindFirstChild("Enemies")
	if enemies then table.insert(skipped, enemies) end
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
		Lift = 0,
		IsSpace = false,
		Planet = planet,
		Satellite = nil,
		Folder = folder,
		Glow = glow,
		GlowAt = glowAt,
		Glowing = 0,
		Later = {},
		Heart = nil,
		ShardAt = nil,
		ShardFlight = 0,
		LookAt = nil,
		Params = params,
		Views = {},
	}
end

-- The shard his armor threw out flies to the commander over `flight` seconds: a hand goes up for it.
function Cannon.Shard(cannon: TCannon, flight: number)
	cannon.ShardAt = cannon.Clock
	cannon.ShardFlight = flight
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

-- `point` (off's axes) as `view` lays its shot out: an eye turned and brought in about the commander (`isEye`), what it
-- looks at only mirrored with it, so the subject stays where it was.
local function viewed(cannon: TCannon, view: TView, point: Vector3, isEye: boolean): Vector3
	local x, z = point.X, point.Z * view.Mirror
	if isEye then
		local c, s = math.cos(view.Yaw), math.sin(view.Yaw)
		x, z = (x * c - z * s) * view.Reach, (x * s + z * c) * view.Reach
	end
	return off(cannon, x, point.Y, z)
end

-- How far along from `from` toward `to` the first visible thing of the map stands, nil with none in the way.
local function blockedAt(cannon: TCannon, from: Vector3, to: Vector3): number?
	local params = cannon.Params
	for _ = 1, Tune.SEE_THROUGH do
		local hit = Workspace:Raycast(from, to - from, params)
		if not hit then return nil end
		local part = hit.Instance
		if not part:IsA("BasePart") or part.Transparency < 0.95 then return hit.Distance end
		-- An invisible wall hides nothing: seen through from now on.
		params:AddToFilter(part)
	end
	return 0
end

-- Whether `look` is seen from `eye` with room round the lens: the lines from it to the lens's middle and corners (and
-- a little past them) are clear. Cast from what is looked at, so an eye inside a crystal meets the crystal on the way.
local function isSeen(cannon: TCannon, eye: Vector3, look: Vector3): boolean
	local way = eye - look
	if way.Magnitude < 1e-3 then return true end
	local along = way.Unit
	local right = along:Cross(UP)
	right = if right.Magnitude > 1e-3 then right.Unit else cannon.Side
	local up = right:Cross(along)
	local room = Tune.LENS_ROOM
	for _, corner in LENS do
		local lens = eye + right * (corner.X * room.X) + up * (corner.Y * room.Y) + along * Tune.LENS_PAST
		if blockedAt(cannon, look, lens) then return false end
	end
	return true
end

-- The view `key`'s shot is played from: picked on its first frame as the first of VIEWS through which every one of
-- `samples` is seen (or the one seeing most), from wherever the commander met him; looked over again only once they
-- have turned to him, keeping the view it had while it still sees them all.
local function pickView(cannon: TCannon, key: string, samples: { TSample }): TView
	local picked = cannon.Views[key]
	if picked and picked.Ahead == cannon.Ahead then return picked.View end

	local function seenOf(view: TView): number
		local seen = 0
		for _, sample in samples do
			local eye = viewed(cannon, view, sample.Eye, true)
			local look = if sample.IsFixed then sample.Look else viewed(cannon, view, sample.Look, false)
			if isSeen(cannon, eye, look) then
				seen += 1
			end
		end
		return seen
	end

	local best, bestSeen = VIEWS[1], -1
	if picked and seenOf(picked.View) == #samples then
		best, bestSeen = picked.View, #samples
	else
		for _, view in VIEWS do
			local seen = seenOf(view)
			if seen > bestSeen then
				best, bestSeen = view, seen
			end
			if seen == #samples then break end
		end
	end
	cannon.Views[key] = { View = best, Ahead = cannon.Ahead }

	return best
end

-- `eye` brought in along its line to `look` to just short of the first thing in the way, when that is near the lens
-- (the lens in or against a crystal) and leaves room: the safety under a view that could not see everything. A thing
-- far down the line only hides the subject for a moment; the lens is not thrown across the dig for it.
local function keepSeen(cannon: TCannon, eye: Vector3, look: Vector3): Vector3
	local way = eye - look
	if way.Magnitude < 1e-3 then return eye end
	local hitAt = blockedAt(cannon, look, eye + way.Unit * Tune.LENS_PAST)
	if not hitAt then return eye end
	local reach = hitAt - Tune.LENS_PAST
	if reach < Tune.EYE_NEAREST or way.Magnitude - reach > Tune.PULL_MOST then return eye end
	return look + way.Unit * reach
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

-- The Cannon's red where it is now (Tune.GLOW): `p` seconds from the press (nil: not yet).
local function stepGlow(cannon: TCannon, p: number?)
	local bright = 0
	local body = if cannon.Caller then cannon.Caller.PrimaryPart else nil
	-- From the cut to space on there is light enough: the satellite's charge, the mark, the beam.
	if body and (not p or p < T.CUT_SPACE) then
		-- Between it and their face: up from under the chin.
		cannon.GlowAt.Position = body.Position + UP * 1.1 - cannon.Ahead * 0.5
		bright = Tune.GLOW_BRIGHTNESS * ease(cannon.Clock / Tune.SLOW_IN)
		if p and p >= T.PRESS then
			bright += (Tune.GLOW_PRESS - Tune.GLOW_BRIGHTNESS) * (1 - out(span(p, T.PRESS, T.PRESS + 0.6), 2))
		end
	end
	bright = math.round(bright * 20) / 20
	if bright == cannon.Glowing then return end
	cannon.Glowing = bright
	cannon.Glow.Brightness = bright
end

----------------------------------------------------------------------------------------------------------------------
-- Scene 10: THE ORBITAL CANNON, in space and back on the ground
----------------------------------------------------------------------------------------------------------------------
local function enterSpace(cannon: TCannon)
	cannon.IsSpace = true
	Look.Crawl(0)
	-- The station's light (it takes the slow grade off while it is up, and puts it back after).
	Look.On()
	Look.Shot("Orbit")
	local planet = cannon.Planet
	if planet then
		-- The ray comes down on the very place he is.
		planet.Frame = Tune.PLANET * Planet.Topped(cannon.Rex)
		Planet.Ghost(planet, nil)
	end
	cannon.Satellite = Satellite.New(cannon.Folder)
	cue(cannon, "SatTurn")
end

local function leaveSpace(cannon: TCannon)
	if not cannon.IsSpace then return end
	cannon.IsSpace = false
	Look.Off()
	-- The slow world's grade again (stepGrade).
	cannon.Graded = -1
	if cannon.Planet then Planet.Destroy(cannon.Planet) end
	cannon.Planet = nil
	if cannon.Satellite then Satellite.Destroy(cannon.Satellite) end
	cannon.Satellite = nil
end

-- Out in space (p: seconds from the press): the satellite, its gather and its shot, seen off its shoulder with the planet
-- low before it; in on the gather, then left behind by the ray, which is seen all the way to the world (the user's,
-- 2026-12-22: a shot over the planet's rim, the ray straight down the frame, was tried and sent back for this one).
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
	local u = ease(span(p, T.CUT_SPACE, T.SAT_FIRE))
	local fired = out(span(p, T.SAT_FIRE, T.SAT_FIRE + 0.8), 2)
	local eye = SAT + Vector3.new(-30 + u * 10 - fired * 6, 13 - u * 4, 34 - u * 15 + fired * 3)
	local look = SAT + Vector3.new(6 + u * 2 + fired * 22, 2 - u * 2, -3)
	local frame = CFrame.lookAt(eye, look)
		* CFrame.Angles(0, 0, 0.1 - u * 0.07)
		* shake(cannon.Clock, 0.03 + cannon.Shake * 0.8 + charge ^ 3 * 0.25)
	return frame, 58 - u * 8 + fired * 12
end

-- The shot behind them (off's axes) `u` of the way from the cut back to just past the beam (its close on the hand is
-- CATCH_EYE's).
local function backEye(u: number): Vector3
	return Vector3.new(-9.5 + u, -1.4, 4.8 - u * 0.8)
end
local function backLook(u: number): Vector3
	return Vector3.new(8, 7.2 + u, -1.4)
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
		cue(cannon, "Salute")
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
	-- Behind them, low on the floor: him over them, slow, the line from the sky on him, the hand, the beam. Laid where
	-- nothing of the dig stands in the way (Bravo's crystals were at their back): the shot's ends and the catch's eye.
	local view = pickView(cannon, "back", {
		{ Eye = backEye(0), Look = backLook(0) },
		{ Eye = backEye(1), Look = backLook(1) },
		{ Eye = CATCH_EYE, Look = CATCH_LOOK },
		{ Eye = CATCH_END, Look = CATCH_LOOK },
	})
	local u = ease(span(p, T.CUT_BACK, landP + 1))
	local eye = viewed(cannon, view, backEye(u), true)
	local look = viewed(cannon, view, backLook(u), false)
	-- Then in on the hand that takes the shard thrown out of his armor.
	local shardAt = cannon.ShardAt
	if shardAt then
		local since = cannon.Clock - shardAt
		local flight = cannon.ShardFlight
		if once(cannon, "catch", flight - T.CATCH, since) then Commander.Pose(body, poses.CatchOut, 9, 0.7) end
		if once(cannon, "caught", flight, since) then
			Overlay.Flash(cannon.Overlay, 0.4, 5, Color3.fromRGB(150, 255, 180))
			-- It lands in the fist: the arm knocked back with it.
			Commander.Kick(body, Commander.CHANNELS.TORSO + 3, -1.2)
			Commander.Kick(body, Commander.CHANNELS.ARM_R, -11)
			cannon.Shake = math.max(cannon.Shake, 0.9)
			cannon.Kick = 5
		end
		if once(cannon, "raise", flight + T.RAISE, since) then
			Commander.Pose(body, poses.CallerUp, 7, 0.55)
			Commander.Breathe(body, 0.4, 1.3)
			cannon.Shake = math.max(cannon.Shake, 0.5)
		end
		local closing = ease(span(since, flight * 0.35, flight + 0.5))
		local drift = ease(span(since, flight, flight + T.CATCH_DRIFT))
		eye = eye:Lerp(viewed(cannon, view, CATCH_EYE:Lerp(CATCH_END, drift), true), closing)
		look = look:Lerp(cannon.LookAt or Commander.HandNow(body).Position + UP * 0.7, closing)
	end
	return eye, look, 64 + math.min(cannon.Shake, 2) * 2.5, 0.03 + cannon.Shake
end

----------------------------------------------------------------------------------------------------------------------
-- Scene 9: THE T-REX'S CHARGE (up to the press)
----------------------------------------------------------------------------------------------------------------------
-- The opener's eye and the swing's eye and look (off's axes), `u` of the way through each.
local function openerEye(u: number): Vector3
	return Vector3.new(3.5 + u * 2, -1.1 - u * 0.4, -6 - u)
end
local function swingEye(u: number): Vector3
	local angle = 0.62 + u * 1.75
	local reach = 8.5 + u * 3.5
	return Vector3.new(math.cos(angle) * reach, -0.6 - u * 0.5, math.sin(angle) * reach * 0.9)
end
local function swingLook(u: number): Vector3
	return Vector3.new(1 + u * 9, 1.1 + u * 6.2, 0)
end

-- Before the press: a look at him coming at them, then the commander with the caller up, the camera coming round to
-- their side and onto him; it waits there.
local function waiting(cannon: TCannon, t: number): (Vector3, Vector3, number, number)
	if once(cannon, "slow", 0, t) then cue(cannon, "Slow") end
	if once(cannon, "heart", Tune.HEART_AT, t) then
		local source = SoundsCore.FindNamed("Station.Cannon", "HeldBreath")
		if source then
			local heart = source:Clone()
			heart.Parent = SoundService
			heart:Play()
			cannon.Heart = heart
		end
	end
	if once(cannon, "prompt", T.PROMPT, t) then cannon.OnBeat("Prompt") end
	if t < T.OPENER then
		-- Low and out beside them: the T-Rex coming through the dead, at a crawl, wherever he comes from.
		local rex = cannon.Rex + UP * 15.5
		local view = pickView(cannon, "opener", {
			{ Eye = openerEye(0), Look = rex, IsFixed = true },
			{ Eye = openerEye(1), Look = rex, IsFixed = true },
		})
		local u = ease(t / T.OPENER)
		return viewed(cannon, view, openerEye(u), true), rex, 84 - u * 14, 0.08 + cannon.Shake
	end
	-- Round to their side and onto him: its start, its middle and its end seen.
	local view = pickView(cannon, "swing", {
		{ Eye = swingEye(0), Look = swingLook(0) },
		{ Eye = swingEye(0.5), Look = swingLook(0.5) },
		{ Eye = swingEye(1), Look = swingLook(1) },
	})
	local u = ease(span(t, T.OPENER, T.OPENER + T.SWING))
	local eye = viewed(cannon, view, swingEye(u), true)
	return eye, viewed(cannon, view, swingLook(u), false), 50 + u * 15, 0.04 + cannon.Shake * 0.6
end

----------------------------------------------------------------------------------------------------------------------
-- Scene 10: THE ORBITAL CANNON (from the press; space and back are above, from enterSpace)
----------------------------------------------------------------------------------------------------------------------
-- The shot down onto the hands (off's axes), `u` of the way to the cut to space.
local function handsEye(u: number): Vector3
	return Vector3.new(0.5 + u * 0.15, 3.15 - u * 0.25, -2.5 + u * 0.3)
end

-- Down onto the hands over the left shoulder (p: seconds from the press): the thumb lifted off the button and down on it,
-- and the Cannon called on that frame (Press: the real cast's call is heard on the button, and the beam's game time
-- counts from it).
local function hands(cannon: TCannon, p: number): (Vector3, Vector3, number, number)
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
		stopHeart(cannon)
		cue(cannon, "Button")
		Commander.Kick(body, Commander.CHANNELS.TORSO + 3, -0.5)
		cannon.Shake = 0.5
		cannon.Kick = 4
		-- The button's light through the lens: the Cannon's red, gone in a blink.
		Overlay.Flash(cannon.Overlay, 0.22, 7, Color3.fromRGB(255, 96, 86))
		cannon.PressGame = TimeCore.GameClock
		cannon.OnBeat("Press")
	end
	local view = pickView(cannon, "hands", {
		{ Eye = handsEye(0), Look = HANDS_LOOK },
		{ Eye = handsEye(1), Look = HANDS_LOOK },
	})
	local u = ease(span(p, 0, T.CUT_SPACE))
	local eye = viewed(cannon, view, handsEye(u), true)
	return eye, viewed(cannon, view, HANDS_LOOK, false), 50 - u * 8, cannon.Shake * 0.4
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
	if pressAt and p >= T.CUT_SPACE and p < T.CUT_BACK then
		frame, fov = space(cannon, p, dt)
	else
		local eye, look, wide, shaken
		if pressAt and p < T.CUT_SPACE then
			eye, look, wide, shaken = hands(cannon, p)
		elseif pressAt then
			eye, look, wide, shaken = back(cannon, p)
		else
			eye, look, wide, shaken = waiting(cannon, t)
		end
		eye = keepSeen(cannon, eye, look)
		frame, fov = CFrame.lookAt(eye, look) * shake(cannon.Clock, shaken), wide
	end
	local planet = cannon.Planet
	if planet and cannon.IsSpace then
		Planet.Fit(planet, frame.Position)
	elseif planet then
		Planet.Ghost(planet, frame)
	end
	stepGrade(cannon, dt)
	local isAsked = cannon.Done.prompt and not pressAt
	cannon.Lift = math.clamp(cannon.Lift + (if isAsked then 1 else -1) * Tune.LIFT_RATE * dt, 0, 1)
	local lift = if p >= T.CUT_BACK then Tune.LIFT_BACK else Tune.LIFT_PROMPT * ease(cannon.Lift)
	Look.Crawl(if cannon.IsSpace then 0 else slowed(cannon), lift)
	stepGlow(cannon, if pressAt then p else nil)
	cannon.Shake = math.max(0, cannon.Shake - dt * 2.4)
	cannon.Kick *= math.exp(-dt * 5)
	Workspace.CurrentCamera.Focus = frame * CFrame.new(0, 0, -12)
	local landAt = cannon.LandAt
	return frame, fov + cannon.Kick, landAt ~= nil and t >= landAt + T.AFTER
end

function Cannon.Destroy(cannon: TCannon)
	leaveSpace(cannon)
	stopHeart(cannon)
	Look.Crawl(0)
	Commander.Device(cannon.Body, nil)
	cannon.Grade:Destroy()
	cannon.Folder:Destroy()
end

return Cannon
