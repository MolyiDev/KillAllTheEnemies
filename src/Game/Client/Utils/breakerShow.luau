-- Rescue Bravo's crystals and the breaker as this client draws them (MissionsController/Kinds/Bravo hands it the server's
-- word, and Assets/effects/breaker films it through this module): Bravo's four giant crystals from the landing on; the
-- breaker's fall on fire with its legs folded, its landing in the meteor's blast, its legs driving in; the pieces of its
-- key flying in off their carriers and locking in its fork; and an opening (breakerTune's beats): it heaves over onto the
-- crystal, its hammer is wound back and strikes once a piece, that piece bursts, the prongs shiver and the ray jumps wider
-- (breakerRay), the sand kicked up under it and the crystal cracking a third further, until it goes white and flies apart.
--
-- What the world round it does comes through Context, which its controller fills and a film fakes. The troopers are the
-- controller's (Utils/bravoAllies).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local breakerAnswer = require(script.Parent.breakerAnswer)
local breakerBlast = require(script.Parent.breakerBlast)
local breakerCharge = require(script.Parent.breakerCharge)
local breakerFrames = require(script.Parent.breakerFrames)
local breakerPieces = require(script.Parent.breakerPieces)
local breakerRay = require(script.Parent.breakerRay)
local crystalWhite = require(script.Parent.crystalWhite)
local drillFx = require(script.Parent.drillFx)
local fallLean = require(script.Parent.fallLean)
local loopCue = require(script.Parent.loopCue)
local meteorFx = require(script.Parent.meteorFx)
local meteorPieces = require(script.Parent.meteorPieces)
local mummyFx = require(script.Parent.mummyFx)
local raiseShard = require(script.Parent.raiseShard)
local siegeFx = require(script.Parent.siegeFx)
local upgradePodFx = require(script.Parent.upgradePodFx)
local blasts = require(script.Parent.Parent.Parent.GlobalClient.Utils.blasts)
local fxLater = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxLater)
local trexFx = require(script.Parent.Parent.Parent.GlobalClient.Utils.trexFx)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local breakerTune = require(ReplicatedStorage.Shared.Utils.breakerTune)

local UP = Vector3.yAxis
local ICE, PALE = breakerRay.ICE, breakerRay.PALE
local VIOLET = TutorialCore.VIOLET
local PIECES = breakerTune.PIECES
local STRIKES = breakerTune.STRIKES
local CHARGES = breakerTune.CHARGES
local OPENS_AT = breakerTune.OPENS_AT
local EVENTS = "Events"

-- What it still borrows of the other machines' cues, up to its key locking in: the name and its speed. An opening's are its
-- own (`voice`; Assets/sounds/Review/Breaker), baked on breakerTune's beats and Tune's HUSH, CLICKS and WOUND_BY: move one of
-- those and they are baked again.
local CUES = table.freeze({
	Fall = { Name = "DrillFall", Speed = 0.85 },
	Land = { Name = "MegaLand", Speed = 1 },
	Leg = { Name = "DrillLeg", Speed = 0.85 },
	PowerOn = { Name = "PodPowerOn", Speed = 0.8 },
	Piece = { Name = "SiegeSoul", Speed = 0.7 },
	Lock = { Name = "DropPodLever", Speed = 0.9 },
	Raise = { Name = "CrystalTick", Speed = 0.9 },
}) :: { [string]: { Name: string, Speed: number } }

local Tune = table.freeze({
	-- The crystals: beating as a mission's do; this white by the end of an opening.
	FOREVER = 1e9,
	COLLIDER = 3.8,
	COLLIDER_HEIGHT = 7,
	WHITE_GROW = 1.05,
	WHITE_STEPS = 12,
	STRIKE_WHITE = 0.7,
	WHITE_RATE = 5,
	-- What is left of one opened, its rock, sinks after this.
	SINK_AFTER = 1.6,

	-- Its fall: seen for its last FALL_SHOWN seconds down FALL_LENGTH studs of sky at ELEVATION degrees, turning SPIN of
	-- a turn, on four fires FIRE_OUT from its middle, a shock ring every SHOCK_EVERY.
	FALL_SHOWN = 2.4,
	FALL_LENGTH = 420,
	ELEVATION = 64,
	SPIN = 0.3,
	FIRE_OUT = 3.4,
	SHOCK_EVERY = 0.12,
	ZONE_RADIUS = 9,
	FOLDED = math.rad(38),
	-- Its landing: the meteor's blast, its crater kept while it stands; it drives SINK studs in and springs back, its legs
	-- slam down from LEGS_FROM over LEG_SWING, their claws LEG_EVERY apart; its eyes come on at POWER_AT.
	LAND_RADIUS = 18,
	CRATER_HOLD = 1800,
	SINK = 2.6,
	SETTLE_RATE = 4.4,
	SETTLE_FREQUENCY = 9,
	SETTLE_SECONDS = 1.6,
	LEGS_FROM = 0.4,
	LEG_EVERY = 0.045,
	LEG_SWING = 0.3,
	LEG_OUT = 7.4,
	POWER_AT = 1.45,
	BODY_HALF = 7,

	-- A piece's flight: up off its carrier by RISE_BY of it, over to APPROACH studs past the fork's mouth by OVER_BY, down
	-- into its place. TURNS on the way. In, its light flashes over LOCK_FLASH.
	PIECE_UP = 7,
	RISE_BY = 0.26,
	OVER_BY = 0.8,
	APPROACH = 7,
	TURNS = 1.25,
	TRAIL_EVERY = 0.03,
	LOCK_FLASH = 0.6,

	-- A piece while it is carried: this much of its size, this far over its carrier's head, bobbing and turning.
	CARRIED = 0.5,
	CARRIED_UP = 2.6,
	CARRIED_BOB = 0.3,
	CARRIED_TURN = 1.7,
	CARRIED_GLINT = 0.22,
	-- One whose carrier fell this near where it flies from is the one that flies.
	CARRIED_NEAR = 18,

	-- The dead raised: a shard of the crystal to each, this long in the air, the first SHARD_GAP before the next.
	SHARD_SECONDS = 0.42,
	SHARD_GAP = 0.05,
	SHARD_KICK = 3.5,
	-- Its anger, by which of the four openings it is: light climbs it over the last SURGE_LEAD before each raise, and letting
	-- go it jolts, loses this many chips and shakes the ground this hard, times that.
	SURGE_LEAD = 0.5,
	RAISE_CHIPS = 4,
	RAISE_SHAKE = 0.35,
	-- Its answer to a strike: the hole's shake and punch, and its crown's.
	ANSWER_SHAKE = 2.6,
	ANSWER_PUNCH = 4,
	CROWN_SHAKE = 1.2,

	-- Tipping onto the crystal: past it by OVERSHOOT of the way and back.
	OVERSHOOT = 0.045,
	-- The hammer: DRAWN studs back in CLICKS jerks through a charge (the last lands WOUND_BY of it in), then through in SNAP
	-- seconds. Each click opens a ring of the charge.
	DRAWN = 1.7,
	CLICKS = table.freeze({ 2, 3, 5 }),
	WOUND_BY = 0.86,
	SNAP = 0.055,
	-- The breath before each strike: all of it dark and still.
	HUSH = table.freeze({ 0.13, 0.13, 0.26 }),
	-- A strike: it stands rooted in the ground and never gives (the user's, 2026-12-24), so the blow is its hammer's and its
	-- prongs': they ring, SHIVER rad, SHIVER_HZ times a second, down to SHIVER_HELD while the ray runs, and SHIVER_CHARGE by
	-- a charge's end.
	SHIVER = math.rad(1.9),
	SHIVER_HZ = 21,
	SHIVER_RATE = 2.2,
	SHIVER_HELD = 0.28,
	SHIVER_CHARGE = 0.4,
	-- The ray's width after each strike (studs), JUMP more of it as it is struck, dying at JUMP_RATE; drawn down to THREAD
	-- of it as the next charge begins; and up to FULL from SWELL_AFTER the last strike until the crystal opens. Then it is
	-- gone over COLLAPSE.
	POWER = table.freeze({ 1.5, 2.8, 4.8 }),
	JUMP = 0.8,
	JUMP_RATE = 5,
	THREAD = 0.1,
	THREAD_BY = 0.4,
	FULL = 7,
	SWELL_AFTER = 0.8,
	COLLAPSE = 0.45,
	-- The ray's two loops, at its mouth and on the crystal: their Volume follows its width (whole at FULL) by this power, their
	-- speed from and by so much a stud of it; and how fast they come, and go in a breath.
	RAY_LOUD = 0.55,
	RAY_SPEED = 0.86,
	RAY_CLIMB = 0.04,
	BURN_LOUD = 0.4,
	BURN_SPEED = 0.9,
	BURN_CLIMB = 0.03,
	LOOP_RATE = 14,
	LOOP_HUSH_RATE = 40,
	-- A cue this late (seconds) starts part of the way through: whoever came in on it.
	CUE_LATE = 0.1,
	-- The view dims under a charge by which it is for, and stays so far down while the last ray runs; and the white of
	-- each strike and of the burst.
	DIM = table.freeze({ 0.25, 0.45, 1 }),
	DIM_HELD = 0.6,
	WHITE = table.freeze({ 0.3, 0.5, 1 }),
	-- Its shake through a charge.
	CHARGE_SHAKE = table.freeze({ 0.25, 0.4, 1.1 }),
	-- A hairline to where it will land from AIM_FROM, cut by the first breath.
	AIM_FROM = 1.7,
	-- How much of a full ball's light is left burning at its mouth while the ray runs.
	MOUTH_HELD = 0.6,
	-- The first ray crosses to the crystal in this.
	CROSS_SECONDS = 0.1,
	-- Chunks torn off the crystal by each strike, and by its end.
	SHARDS = table.freeze({ 7, 12, 20 }),
	END_SHARDS = 34,
	-- The sand kicked up under it, a place every SAND_STUDS run along at SAND_SPEED.
	SAND_STUDS = 6.5,
	SAND_SPEED = 130,
	-- Its cracks: a third of their way a strike, CREEP of that over the wait after it.
	CRACK_SECONDS = 0.3,
	CREEP = 0.3,
	-- Done: the fork held on the crystal, then stood up again (breakerTune.RISE_SECONDS).
	REST_SECONDS = 1.1,

	BURST_WAVES = 3,
	BURST_GAP = 0.14,
	PILLAR = 1.4,
	LAST_PILLAR = 2.2,
	BURST_REACH = 220,

	-- The view's answer, whole within SHAKE_NEAR studs and gone at SHAKE_REACH.
	LAND_SHAKE = 3.4,
	LEG_SHAKE = 0.7,
	STRIKE_SHAKE = table.freeze({ 1.5, 2.3, 4 }),
	STRIKE_PUNCH = table.freeze({ 3, 5, 9 }),
	SWELL_SHAKE = 1.5,
	SWELL_SHAKE_EVERY = 0.1,
	BURST_SHAKE = 4,
	LAST_SHAKE = 4.5,
	BURST_PUNCH = 10,
	SHAKE_NEAR = 45,
	SHAKE_REACH = 220,
	SHAKE_ROUGHNESS = 0.4,
})

type TPlace = {
	Who: number,
	Feet: Vector3,
	Crystal: meteorPieces.TCrystal,
	Collider: Part,
	Whites: { BasePart }?,
	White: number,
	WhiteShown: number,
	OpenedAt: number?,
}

-- A piece of the key: flying in from `From` since `At`, or locked in its place at `LockedAt`.
type TPiece = { From: Vector3, At: number, TrailAt: number, LockedAt: number? }

-- A piece still carried, over body `Id`.
type TCarried = { Id: number, Part: BasePart, At: Vector3, GlintAt: number, Turn: number }

type TOpening = {
	Who: number,
	-- Its seconds, on the match's clock; the strikes already struck.
	At: number,
	Struck: number,
	IsAimed: boolean,
	-- Its hammer's clicks so far, over all its charges, and the last charge whose pebbles are gathered.
	Clicked: number,
	Gathered: boolean,
	-- The charges heard so far; one more is the swell before the burst.
	Voiced: number,
	-- How far up it the light before a raise is (0 to 1).
	Surge: number,
	Cracks: breakerRay.TCracks?,
	Target: Vector3,
	ShakenAt: number,
}

type TState = "Waiting" | "Falling" | "Standing"

type TShown = {
	Folder: Folder,
	Places: { TPlace },
	At: Vector3,
	Turn: CFrame,
	State: TState,
	Breaker: breakerPieces.TBreaker?,
	Pose: breakerPieces.TPose,
	-- What was last drawn, so that a still one is not written again.
	Drawn: string,
	Ray: breakerRay.TRay,
	Charge: breakerCharge.TCharge,
	-- The charge now (0 to 1), which strike it is for and how far into the breath before it.
	Charged: number,
	Level: number,
	Hush: number,
	-- The ray let go: from this width since then, to where it was landing.
	LetGoAt: number,
	LetGoPower: number,
	LetGoTo: Vector3,
	-- The fall.
	LandsAt: number,
	Way: Vector3,
	Lean: CFrame,
	Warning: upgradePodFx.TWarning?,
	Fires: { upgradePodFx.TRunner },
	Carriers: { meteorFx.TCarrier },
	CarriersOffAt: number?,
	IsFallHeard: boolean,
	ShockAt: number,
	LandedAt: number,
	Crater: meteorFx.TCrater?,
	Stomped: number,
	IsPowered: boolean,
	-- The key and the opening.
	Pieces: { TPiece },
	Carried: { TCarried },
	Opening: TOpening?,
	-- Where its fork points, and where it was when it was last sent somewhere else.
	Pitch: number,
	Yaw: number,
	FromPitch: number,
	FromYaw: number,
	RestAt: number,
	StruckAt: number,
	Power: number,
	Freed: number,
	-- The ray's loops, and the charge or the swell playing now.
	RayLoop: loopCue.TLoop,
	BurnLoop: loopCue.TLoop,
	Building: Sound?,
}

local breakerShow = {}

-- What the world round it does, filled by its owner: the camera's shake and lens punch, this player's root, and the
-- top of a body's head (nil while it is not drawn).
breakerShow.Context = {
	Shake = function(_magnitude: number, _roughness: number, _seconds: number) end,
	Punch = function(_degrees: number, _seconds: number) end,
	RootOf = function(): BasePart?
		return nil
	end,
	TopOf = function(_instanceId: number): Vector3?
		return nil
	end,
}
local Context = breakerShow.Context

local kit = drillFx.New({
	Name = "Breaker",
	Scale = 1.5,
	Ore = {
		Pale = PALE,
		Hue = ICE,
		Deep = Color3.fromRGB(28, 104, 230),
		Dark = Color3.fromRGB(18, 38, 96),
	},
	Bricks = 1,
	Blast = 7,
	Weld = ICE,
})

local shown: TShown? = nil
-- A story scene plays: none of it is on the map.
local isHidden = false
local later: fxLater.TCalls = {}
local clock = 0
local random = Random.new()
local reusableParts: { BasePart } = {}
local reusableFrames: { CFrame } = {}

-- ============================== Small things

local function play(cue: string, at: Vector3, speed: number?)
	local spec = CUES[cue]
	local _, sound = SoundsCore.PlayWorldNamed(EVENTS, spec.Name, at)
	if sound then
		sound.PlaybackSpeed *= spec.Speed * (speed or 1)
	end
end

-- One of its own cues, `late` seconds into it.
local function voice(cue: string, at: Vector3, late: number?): Sound?
	local _, sound = SoundsCore.PlayWorldNamed(EVENTS, `Breaker{cue}`, at)
	if sound and late and late > Tune.CUE_LATE then sound.TimePosition = late end
	return sound
end

-- What builds into a blow stops at it: a slow frame or slowed time leaves some of it over.
local function endBuilding(current: TShown)
	local sound = current.Building
	current.Building = nil
	local host = if sound then sound.Parent else nil
	if host then host:Destroy() end
end

local function feel(at: Vector3, magnitude: number, seconds: number, punch: number?)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local distance = (camera.CFrame.Position - at).Magnitude
	local share = 1 - math.clamp((distance - Tune.SHAKE_NEAR) / (Tune.SHAKE_REACH - Tune.SHAKE_NEAR), 0, 1)
	if share <= 0 then return end
	Context.Shake(magnitude * share, Tune.SHAKE_ROUGHNESS, seconds)
	if punch then Context.Punch(punch * share, seconds * 0.6) end
end

local function smooth(t: number): number
	local u = math.clamp(t, 0, 1)
	return u * u * (3 - 2 * u)
end

-- Heavy: gathers, runs, goes a little past and comes back.
local function heave(t: number): number
	local u = math.clamp(t, 0, 1)
	local past = Tune.OVERSHOOT * math.sin(u * math.pi) * u * u * 4
	return u * u * u * (u * (6 * u - 15) + 10) + past
end

local function placeOf(current: TShown, who: number): TPlace?
	for _, place in current.Places do
		if place.Who == who then return place end
	end
	return nil
end

-- The next to be freed after `freed` of them, nil with none left.
local function nextOf(freed: number): number?
	return breakerTune.ORDER[freed + 1]
end

-- Where on crystal `who` the ray is held: up its spire, over its trooper's head.
local function aimOn(place: TPlace): Vector3
	local crystal = place.Crystal
	local foot = (CFrame.new(crystal.Feet) * crystal.Turn * crystal.Prisms[1].Foot).Position
	return Vector3.new(foot.X, place.Feet.Y + breakerTune.AIM_UP, foot.Z)
end

-- The turn and tip that point its fork at `target`.
local function aimAt(current: TShown, target: Vector3): (number, number)
	local from = CFrame.new(current.At + UP * breakerTune.PIVOT) * current.Turn
	local way = from:PointToObjectSpace(target)
	return math.atan2(way.X, way.Z), math.atan2(math.sqrt(way.X * way.X + way.Z * way.Z), way.Y)
end

-- ============================== The crystals

local function addCrystal(current: TShown, who: number, feet: Vector3, yaw: number)
	local size = TutorialCore.BRAVO_SIZE
	local look, keeps, stumps = TutorialCore.BravoCluster(who)
	local crystal = meteorPieces.NewCrystal(9100 + who, look, feet, CFrame.Angles(0, yaw, 0), Tune.FOREVER, size)
	meteorPieces.Trim(crystal, keeps, stumps)
	meteorPieces.Show(crystal)
	for _, item in crystal.Model:GetDescendants() do
		if item:IsA("BasePart") and item.Transparency < 1 then item.Color = VIOLET end
	end
	local collider = Instance.new("Part")
	collider.Name = "Collider"
	collider.Shape = Enum.PartType.Cylinder
	collider.Size = Vector3.new(Tune.COLLIDER_HEIGHT, Tune.COLLIDER * 2, Tune.COLLIDER * 2) * size
	collider.CFrame = CFrame.new(feet + UP * Tune.COLLIDER_HEIGHT * size / 2) * CFrame.Angles(0, 0, math.pi / 2)
	collider.Transparency = 1
	collider.Anchored = true
	collider.CanCollide, collider.CanQuery, collider.CanTouch = true, false, false
	collider.Parent = current.Folder
	crystal.Model.Parent = current.Folder
	table.insert(current.Places, {
		Who = who,
		Feet = feet,
		Crystal = crystal,
		Collider = collider,
		Whites = nil,
		White = 0,
		WhiteShown = 0,
		OpenedAt = nil,
	})
end

local function dropCrystal(current: TShown, place: TPlace)
	local index = table.find(current.Places, place)
	if index then table.remove(current.Places, index) end
	place.Collider:Destroy()
	meteorPieces.FreeCrystal(place.Crystal)
end

-- The parts its prisms are, for what is torn off it.
local function prismsOf(place: TPlace): { BasePart }
	local parts = {}
	for _, item in place.Crystal.Prisms do
		table.insert(parts, item.Part)
	end
	return parts
end

local function whiten(place: TPlace, level: number)
	if not place.Whites then place.Whites = crystalWhite.Make(place.Crystal, Tune.WHITE_GROW) end
	place.White = math.max(place.White, level)
end

local function stepCrystals(current: TShown, dt: number)
	local parts, frames = reusableParts, reusableFrames
	table.clear(parts)
	table.clear(frames)
	local count = 0
	local opening = current.Opening
	local since = if opening then TimeCore.GameClock - opening.At else 0
	for index = #current.Places, 1, -1 do
		local place = current.Places[index]
		local crystal = place.Crystal
		local left, fuse = Tune.FOREVER, Tune.FOREVER
		local isOpening = opening ~= nil and opening.Who == place.Who and since >= STRIKES[1]
		if isOpening then
			left, fuse = math.max(OPENS_AT - since, 0.05), OPENS_AT
		end
		local isGone = false
		count, isGone = meteorPieces.Step(crystal, clock, dt, left, fuse, parts, frames, count)
		local openedAt = place.OpenedAt
		if openedAt and clock - openedAt >= Tune.SINK_AFTER then meteorPieces.Sink(crystal, clock) end
		if isGone then
			dropCrystal(current, place)
			continue
		end

		local whites = place.Whites
		if not whites or (place.White == 0 and place.WhiteShown == 0) then continue end
		place.White *= math.exp(-Tune.WHITE_RATE * dt)
		if place.White < 0.02 then place.White = 0 end
		local level = math.round(place.White * Tune.WHITE_STEPS) / Tune.WHITE_STEPS
		if level == place.WhiteShown then continue end
		place.WhiteShown = level
		crystalWhite.Show(whites, level)
	end
	if count > 0 then Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
end

-- ============================== Its life

local function freeCarriers(current: TShown)
	current.CarriersOffAt = nil
	for _, carrier in current.Carriers do
		meteorFx.FreeCarrier(carrier)
	end
	table.clear(current.Carriers)
end

local function freeFires(current: TShown)
	for _, fire in current.Fires do
		upgradePodFx.Run(fire, fire.Frame, false, 0)
		fire.Part:Destroy()
	end
	table.clear(current.Fires)
end

local function forget()
	local current = shown
	if not current then return end
	shown = nil
	table.clear(later)
	raiseShard.Clear()
	breakerAnswer.Clear()
	loopCue.Drop(current.RayLoop)
	loopCue.Drop(current.BurnLoop)
	endBuilding(current)
	local warning = current.Warning
	if warning then upgradePodFx.FreeWarning(warning) end
	freeCarriers(current)
	freeFires(current)
	local crater = current.Crater
	if crater then meteorFx.EndCrater(crater, 0) end
	local opening = current.Opening
	if opening and opening.Cracks then breakerRay.FreeCracks(opening.Cracks) end
	breakerRay.Free(current.Ray)
	breakerCharge.Free(current.Charge)
	breakerBlast.Clear()
	breakerFrames.Clear()
	for _, place in table.clone(current.Places) do
		dropCrystal(current, place)
	end
	local breaker = current.Breaker
	if breaker then breakerPieces.Free(breaker) end
	current.Folder:Destroy()
end

local function begin(at: Vector3, yaw: number): TShown
	forget()
	local folder = Instance.new("Folder")
	folder.Name = "RescueBravo"
	folder.Parent = if isHidden then nil else Workspace
	local bearing = Random.new(math.floor(at.X * 7 + at.Z * 13)):NextNumber(0, 2 * math.pi)
	local elevation = math.rad(Tune.ELEVATION)
	local way = Vector3.new(
		math.sin(bearing) * math.cos(elevation),
		math.sin(elevation),
		math.cos(bearing) * math.cos(elevation)
	)
	local current: TShown = {
		Folder = folder,
		Places = {},
		At = at,
		Turn = CFrame.Angles(0, yaw, 0),
		State = "Waiting",
		Breaker = nil,
		Pose = breakerPieces.NewPose(),
		Drawn = "",
		Ray = breakerRay.New(folder),
		Charge = breakerCharge.New(folder),
		Charged = 0,
		Level = 1,
		Hush = 0,
		LetGoAt = -math.huge,
		LetGoPower = 0,
		LetGoTo = at,
		LandsAt = math.huge,
		Way = way,
		Lean = fallLean(way),
		Warning = nil,
		Fires = {},
		Carriers = {},
		CarriersOffAt = nil,
		IsFallHeard = false,
		ShockAt = -math.huge,
		LandedAt = -math.huge,
		Crater = nil,
		Stomped = 0,
		IsPowered = false,
		Pieces = {},
		Carried = {},
		Opening = nil,
		Pitch = 0,
		Yaw = 0,
		FromPitch = 0,
		FromYaw = 0,
		RestAt = -math.huge,
		StruckAt = -math.huge,
		Power = 0,
		Freed = 0,
		RayLoop = loopCue.New(),
		BurnLoop = loopCue.New(),
		Building = nil,
	}
	shown = current
	return current
end

-- This player, standing where its body came down, put out past its nearest side.
local function clearOut(at: Vector3)
	local root = Context.RootOf()
	if not root then return end
	local offset = root.Position - at
	local half = Tune.BODY_HALF
	if math.abs(offset.X) >= half or math.abs(offset.Z) >= half or math.abs(offset.Y) > 16 then return end
	if math.abs(offset.X) > math.abs(offset.Z) then
		root.CFrame += Vector3.new(math.sign(offset.X) * half - offset.X, 0, 0)
	else
		root.CFrame += Vector3.new(0, 0, (if offset.Z < 0 then -half else half) - offset.Z)
	end
end

-- The foot of leg `index`, on the floor.
local function footAt(current: TShown, index: number): Vector3
	local angle = (index - 0.5) * math.pi / 2
	return current.At
		+ current.Turn:VectorToWorldSpace(Vector3.new(math.sin(angle), 0, math.cos(angle)) * Tune.LEG_OUT * 1.35)
end

-- ============================== Its fall

local function stepFires(current: TShown, frame: CFrame, isOn: boolean)
	for index, fire in current.Fires do
		local x = if index % 2 == 0 then Tune.FIRE_OUT else -Tune.FIRE_OUT
		local z = if index > 2 then Tune.FIRE_OUT else -Tune.FIRE_OUT
		upgradePodFx.Run(fire, frame * CFrame.new(x, 0, z), isOn, 0)
	end
end

local function land(current: TShown)
	current.State = "Standing"
	current.LandedAt = clock
	local at = current.At
	local warning = current.Warning
	if warning then upgradePodFx.WarningLanded(warning) end
	for _, carrier in current.Carriers do
		meteorFx.Light(carrier, false, at + UP * 2)
	end
	current.CarriersOffAt = clock
	stepFires(current, CFrame.new(at), false)
	current.Crater = meteorFx.Land(at, Tune.LAND_RADIUS, false, Tune.CRATER_HOLD, true)
	upgradePodFx.Land(at)
	kit.BreakGround(at)
	breakerFrames.Floor(at, current.Turn.LookVector, 30, 0.6, breakerFrames.ICE)
	breakerFrames.Floor(at, current.Turn.LookVector, 40, 0.75, breakerFrames.BLUE, { After = 0.08 })
	play("Land", at)
	feel(at, Tune.LAND_SHAKE, 1, 7)
	local breaker = current.Breaker
	if breaker then
		breakerPieces.Place(breaker, CFrame.new(at) * current.Turn, current.Pose)
		breakerPieces.Solid(breaker, true)
	end
	clearOut(at)
end

local function stepFall(current: TShown, breaker: breakerPieces.TBreaker, now: number, dt: number)
	local left = current.LandsAt - now
	local warning = current.Warning
	if warning then
		local share = 1 - math.clamp(left / breakerTune.FALL_SECONDS, 0, 1)
		upgradePodFx.DrawWarning(warning, current.At, Tune.ZONE_RADIUS, share, left, dt)
	end
	current.Pose.Legs = Tune.FOLDED
	if left <= 0 then
		land(current)
		return
	end
	if left > Tune.FALL_SHOWN then return end

	local share = left / Tune.FALL_SHOWN
	local way = current.Way
	local at = current.At + way * Tune.FALL_LENGTH * share
	local frame = CFrame.new(at) * current.Lean
	breakerPieces.Place(
		breaker,
		frame * CFrame.Angles(0, Tune.SPIN * 2 * math.pi * share, 0) * current.Turn,
		current.Pose
	)
	local tip = at - way * 3
	stepFires(current, CFrame.new(tip) * current.Lean, true)
	if #current.Carriers == 0 then
		for index = 1, 3 do
			local carrier = meteorFx.NewCarrier(nil)
			meteorFx.Light(carrier, true, tip)
			current.Carriers[index] = carrier
		end
	end
	for index, carrier in current.Carriers do
		local angle = index * 2 * math.pi / 3
		carrier.Part.CFrame = CFrame.new(tip + Vector3.new(math.sin(angle), 0, math.cos(angle)) * Tune.FIRE_OUT)
	end
	if not current.IsFallHeard then
		current.IsFallHeard = true
		play("Fall", current.At + way * Tune.FALL_LENGTH * 0.25)
	end
	if clock - current.ShockAt >= Tune.SHOCK_EVERY then
		current.ShockAt = clock
		upgradePodFx.Shock(tip - way * 3, way)
	end
end

-- ============================== Standing up out of its landing

local function powerOn(current: TShown, breaker: breakerPieces.TBreaker, isQuiet: boolean)
	current.IsPowered = true
	breakerPieces.Light(breaker, "Eyes", 1, 1.6)
	if isQuiet then return end
	local eyes = breakerPieces.PointOf(breaker, "Head", Vector3.new(0, 14, 2))
	upgradePodFx.Segment(eyes)
	siegeFx.Glints(eyes, 10, PALE)
	breakerFrames.Floor(current.At, current.Turn.LookVector, 13, 0.4, breakerFrames.ICE)
	play("PowerOn", eyes)
end

-- Its legs at `since` seconds after it landed: swung down together, their claws landing one hard after another.
local function stepLegs(current: TShown, since: number)
	if current.Stomped >= 4 then return end
	local swing = math.clamp((since - Tune.LEGS_FROM) / Tune.LEG_SWING, 0, 1)
	current.Pose.Legs = Tune.FOLDED * (1 - swing * swing * swing)
	while current.Stomped < 4 and since >= Tune.LEGS_FROM + Tune.LEG_SWING + current.Stomped * Tune.LEG_EVERY do
		current.Stomped += 1
		local foot = footAt(current, current.Stomped)
		kit.Stomp(foot)
		siegeFx.Chips(foot + UP, 4, ICE)
		play("Leg", foot, 0.92 + 0.05 * current.Stomped)
		feel(foot, Tune.LEG_SHAKE, 0.25)
	end
	if current.Stomped >= 4 then
		current.Pose.Legs = 0
		breakerFrames.Floor(current.At, current.Turn.LookVector, 17, 0.4, breakerFrames.ICE)
	end
end

-- ============================== Its key

-- Where piece `k`'s own place is in the world, as the fork stands.
local function seatOf(breaker: breakerPieces.TBreaker, k: number): CFrame
	return (breaker.Bones.Head or breaker.At) * (breaker.Joints[`Key{k}`] or CFrame.identity)
end

local function lock(current: TShown, breaker: breakerPieces.TBreaker, k: number, piece: TPiece)
	piece.LockedAt = clock
	local seat = seatOf(breaker, k)
	local way = seat.UpVector
	siegeFx.Chips(seat.Position, 8, ICE)
	siegeFx.Glints(seat.Position, 14, PALE)
	upgradePodFx.Shock(seat.Position + way * 2, way)
	breakerFrames.Floor(current.At, current.Turn.LookVector, 11 + 3 * k, 0.4, breakerFrames.ICE)
	SoundsCore.PlayWorldClimb(EVENTS, CUES.Lock.Name, seat.Position, CUES.Lock.Speed * 1.12 ^ (k - 1))
	feel(seat.Position, 0.7 + 0.3 * k, 0.3, 1.5 * k)
end

-- The pieces still carried, each floating over its carrier.
local function stepCarried(current: TShown, dt: number)
	for index = #current.Carried, 1, -1 do
		local one = current.Carried[index]
		local top = Context.TopOf(one.Id)
		if not top then
			-- Not drawn: far off or just gone. It waits out of sight.
			if one.At ~= Vector3.zero then one.Part.CFrame = CFrame.new(0, -900, 0) end
			one.At = Vector3.zero
			continue
		end
		one.Turn = (one.Turn + Tune.CARRIED_TURN * dt) % (2 * math.pi)
		local at = top + UP * (Tune.CARRIED_UP + Tune.CARRIED_BOB * math.sin(clock * 2.6 + index))
		one.At = at
		one.Part.CFrame = CFrame.new(at) * CFrame.Angles(0.25, one.Turn, 0)
		if clock < one.GlintAt then continue end
		one.GlintAt = clock + Tune.CARRIED_GLINT
		siegeFx.Glints(at, 1, if random:NextNumber() < 0.5 then PALE else ICE)
	end
end

-- Its pieces: those in the air on their way, the rest in their places, each strike's gone.
local function stepKey(current: TShown, breaker: breakerPieces.TBreaker)
	local keys = current.Pose.Keys
	local opening = current.Opening
	for k = 1, PIECES do
		local piece = current.Pieces[k]
		if not piece or (opening and opening.Struck >= k) then
			keys[k] = nil
			continue
		end
		if piece.LockedAt then
			keys[k] = CFrame.identity
			continue
		end
		local t = (clock - piece.At) / breakerTune.FLY_SECONDS
		if t >= 1 then
			keys[k] = CFrame.identity
			lock(current, breaker, k, piece)
			continue
		end
		local seat = seatOf(breaker, k)
		local over = seat.Position + seat.UpVector * (Tune.APPROACH + 2.6 * (PIECES - k))
		local top = piece.From + UP * Tune.PIECE_UP
		local at
		if t < Tune.RISE_BY then
			local u = t / Tune.RISE_BY
			at = piece.From:Lerp(top, 1 - (1 - u) * (1 - u))
		elseif t < Tune.OVER_BY then
			local u = smooth((t - Tune.RISE_BY) / (Tune.OVER_BY - Tune.RISE_BY))
			local bend = (top + over) / 2 + UP * (over - top).Magnitude * 0.22
			at = top:Lerp(bend, u):Lerp(bend:Lerp(over, u), u)
		else
			local u = (t - Tune.OVER_BY) / (1 - Tune.OVER_BY)
			at = over:Lerp(seat.Position, u * u)
		end
		local turn = 1 - smooth(t / Tune.OVER_BY)
		local spin = CFrame.Angles(turn * 1.1, turn * Tune.TURNS * 2 * math.pi, turn * 0.7)
		keys[k] = seat:ToObjectSpace(CFrame.new(at) * seat.Rotation * spin)
		if clock >= piece.TrailAt then
			piece.TrailAt = clock + Tune.TRAIL_EVERY
			siegeFx.Glints(at, 1, if random:NextNumber() < 0.4 then PALE else ICE)
		end
	end
end

-- Its lights: a pip and a stretch of each prong a piece in, flashing as it locks, beating while it is whole and burning
-- while the ray runs; a sample a trooper freed.
local function stepLights(current: TShown, breaker: breakerPieces.TBreaker)
	if not current.IsPowered then return end
	local opening = current.Opening
	-- Out in the breath, white-hot at the strike.
	local isHushed = current.Hush > 0
	local burning = if isHushed
		then 0
		else math.min(current.Power / 3, 1.3) + current.Charged * (0.5 + 0.35 * current.Level)
	local isWhole = true
	for k = 1, PIECES do
		local piece = current.Pieces[k]
		local lockedAt = if piece then piece.LockedAt else nil
		if not lockedAt then
			isWhole = false
			breakerPieces.Light(breaker, `Pip{k}`, 0, 0)
			breakerPieces.Light(breaker, `L{k}`, 0, 0)
			breakerPieces.Light(breaker, `R{k}`, 0, 0)
			continue
		end
		local flash = math.max(1 - (clock - lockedAt) / Tune.LOCK_FLASH, 0)
		local isSpent = opening ~= nil and opening.Struck >= k
		breakerPieces.Light(breaker, `Pip{k}`, if isSpent then 0.25 else 1, if isSpent then 0.3 else 1.4 + 2 * flash)
		-- The light runs up the prongs to their tips.
		local run = 0.5 + 0.5 * math.sin(clock * (5 + 16 * burning) - k * 1.5)
		local glow = 1.1 + 2.4 * flash + (if isWhole then 0.6 * run else 0) + burning * (1 + run)
		if isHushed then glow = 0.1 end
		breakerPieces.Light(breaker, `L{k}`, if isHushed then 0.3 else 1, glow)
		breakerPieces.Light(breaker, `R{k}`, if isHushed then 0.3 else 1, glow)
	end
	breakerPieces.Light(breaker, "Eyes", 1, 1.6 + burning * 1.4)
	for index, who in breakerTune.ORDER do
		local isIn = index <= current.Freed
		breakerPieces.Light(breaker, `Sample{who}`, if isIn then 1 else 0, if isIn then 1.8 else 0)
	end
end

-- Where a shard goes into the floor: it is kicked up as a body's climb kicks it, a pulse of the crystal's light runs out.
local function shardIn(at: Vector3)
	mummyFx.Rise(at, Tune.SHARD_KICK)
	siegeFx.Chips(at + UP * 0.5, 3, VIOLET)
end

-- ============================== An opening

-- The middle of the prongs' tips, the way across them and how far each is out.
local function mouthOf(breaker: breakerPieces.TBreaker): (Vector3, Vector3, number)
	local rest = Vector3.new(0, breakerTune.PIVOT + breakerTune.REACH - 0.5, 0)
	return breakerPieces.PointOf(breaker, "Head", rest), breakerPieces.WayOf(breaker, "Head", Vector3.xAxis), 3.2
end

-- Where a ray at `target` meets its crystal, and its cracks from there, `struck` strikes on.
local function crackAt(current: TShown, opening: TOpening, place: TPlace, eye: Vector3)
	local spire = place.Crystal.Prisms[1]
	local part = spire.Part
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { part }
	-- Its parts take no query (a shot goes by them), but for this.
	part.CanQuery = true
	local way = opening.Target - eye
	local hit = Workspace:Raycast(eye, way.Unit * (way.Magnitude + 6), params)
	if hit then opening.Target = hit.Position end
	local foot = (CFrame.new(place.Feet) * place.Crystal.Turn * spire.Foot).Position
	local up = (CFrame.new(place.Feet) * place.Crystal.Turn * spire.Foot).UpVector
	opening.Cracks = breakerRay.NewCracks(current.Folder, part, eye, opening.Target, foot, foot + up * spire.Height)
	part.CanQuery = false
end

-- The sand kicked up under the ray, running from the breaker to the crystal.
local function kickSand(current: TShown, opening: TOpening, strength: number)
	local from, to = current.At, Vector3.new(opening.Target.X, current.At.Y, opening.Target.Z)
	local length = (to - from).Magnitude
	local way = (to - from).Unit
	for out = breakerTune.REACH, length - 8, Tune.SAND_STUDS / strength do
		fxLater.Add(later, clock + (out - breakerTune.REACH) / Tune.SAND_SPEED, function()
			kit.Stomp(from + way * out)
		end)
	end
end

local function strike(current: TShown, breaker: breakerPieces.TBreaker, opening: TOpening, k: number)
	opening.Struck = k
	current.StruckAt = clock
	local seat = seatOf(breaker, k).Position
	local mouth, _, _ = mouthOf(breaker)
	local place = placeOf(current, opening.Who)
	if place then
		if not opening.Cracks then crackAt(current, opening, place, mouth) end
		whiten(place, Tune.STRIKE_WHITE)
		meteorPieces.Strike(place.Crystal, 0, opening.Target, mouth)
		meteorPieces.Surge(place.Crystal, 0, k / PIECES)
		breakerFrames.Floor(place.Feet, opening.Target - current.At, 13 + 6 * k, 0.5, breakerFrames.VIOLET)
		meteorFx.Hit(place.Feet, opening.Target)
	end
	-- The struck piece of the key goes up in chips.
	siegeFx.Chips(seat, 12 + 4 * k, ICE)
	siegeFx.Glints(seat, 16, PALE)
	siegeFx.Chips(opening.Target, 10 + 5 * k, VIOLET)
	-- Both ends of it blow: out of its mouth along the ray, and back off the crystal, which loses chunks and prisms.
	local way = (opening.Target - mouth).Unit
	local floorY = current.At.Y
	breakerCharge.Fire(current.Charge, floorY)
	breakerBlast.White(Tune.WHITE[k])
	breakerBlast.Throw(mouth, way, breakerBlast.MOUTH, 0.6 + 0.3 * k)
	breakerBlast.Throw(opening.Target, -way, breakerBlast.LANDING, 0.5 + 0.35 * k)
	if place then breakerBlast.Shards(prismsOf(place), opening.Target, -way, Tune.SHARDS[k], 26 + 8 * k, floorY) end
	if place then
		meteorPieces.MineTo(place.Crystal, k, function(at: Vector3, color: Color3)
			siegeFx.Chips(at, 8, color)
		end, clock)
	end
	local flat = Vector3.new(opening.Target.X, floorY, opening.Target.Z)
	local along = (flat - current.At).Unit
	breakerBlast.Trench(current.At + along * breakerTune.REACH, flat - along * 9, ({ 0.35, 0.65, 1 })[k])
	siegeFx.Glints(opening.Target, 10 + 4 * k, PALE)
	-- Its heel, where the hammer landed.
	local heel = breakerPieces.PointOf(breaker, "Head", Vector3.new(0, 8.95, 0))
	siegeFx.Glints(heel, 10, Color3.fromRGB(255, 214, 120))
	for index = 1, 4 do
		kit.Stomp(footAt(current, index))
	end
	breakerFrames.Floor(current.At, opening.Target - current.At, 12 + 6 * k, 0.45, breakerFrames.ICE)
	kickSand(current, opening, 0.8 + 0.2 * k)
	breakerRay.Strike(current.Ray)
	-- The ball blown open: a thin frame thrown wide across it.
	local across = CFrame.lookAt(mouth, opening.Target) * CFrame.Angles(math.pi / 2, 0, 0)
	breakerFrames.Throw(across, 2, 7 + 3 * k, 0.36, breakerFrames.ICE, { IsThin = true, Spin = -1 })
	endBuilding(current)
	voice(`Strike{k}`, mouth)
	voice(`Hit{k}`, opening.Target)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	-- Felt from whichever end of it is nearer.
	local eye = camera.CFrame.Position
	local near = if (eye - current.At).Magnitude < (eye - opening.Target).Magnitude then current.At else opening.Target
	feel(near, Tune.STRIKE_SHAKE[k], 0.45, Tune.STRIKE_PUNCH[k])
end

-- The charge at `since` its opening: how far it is (0 to 1), which strike it is for, how far into the breath before it.
local function chargeAt(since: number): (number, number, number)
	for k, at in STRIKES do
		if since >= at then continue end
		local share = math.clamp((since - at + CHARGES[k]) / CHARGES[k], 0, 1)
		return share, k, math.clamp(1 - (at - since) / Tune.HUSH[k], 0, 1)
	end
	return 0, PIECES, 0
end

-- The hammer there: wound back a click at a time through a charge, held, through it. Its clicks so far in this charge.
local function hammerAt(since: number, share: number, k: number): (number, number)
	local last = if k > 1 and share <= 0 then STRIKES[k - 1] else nil
	if since >= STRIKES[PIECES] then last = STRIKES[PIECES] end
	if last then
		-- Through, and a bounce.
		local after = (since - last) / 0.25
		return if after < 1 then -0.2 * math.sin(after * math.pi) else 0, 0
	end
	if share <= 0 then return 0, 0 end
	local left = STRIKES[k] - since
	local clicks = Tune.CLICKS[k]
	if left < Tune.SNAP then return Tune.DRAWN * (left / Tune.SNAP) ^ 0.6, clicks end
	-- Slow, then quicker: the last clicks come close together.
	local t = math.clamp(share / Tune.WOUND_BY, 0, 1) ^ 1.35 * clicks
	local click = math.min(math.floor(t), clicks - 1)
	local u = math.clamp((t - click) * 3 - 2, 0, 1)
	return Tune.DRAWN * (click + u * u * (3 - 2 * u)) / clicks, math.min(math.floor(t), clicks)
end

-- The ray's width at `since`, none before the first strike nor in a breath.
local function powerAt(since: number, share: number, hush: number): number
	local struck = 0
	for k, at in STRIKES do
		if since >= at then struck = k end
	end
	if struck == 0 or hush > 0 then return 0 end
	local after = since - STRIKES[struck]
	local power = Tune.POWER[struck] * (1 + Tune.JUMP * math.exp(-Tune.JUMP_RATE * after))
	if struck < PIECES then
		-- Its strength goes into the ball.
		return power * (1 - (1 - Tune.THREAD) * smooth(share / Tune.THREAD_BY))
	end
	local swell = math.clamp((after - Tune.SWELL_AFTER) / (OPENS_AT - STRIKES[PIECES] - Tune.SWELL_AFTER), 0, 1)
	return power + (Tune.FULL - Tune.POWER[PIECES]) * swell * swell
end

-- How far its cracks have crept at `since`.
local function cracksAt(since: number): number
	local share = 0
	for k, at in STRIKES do
		if since < at then break end
		local after = since - at
		local wait = (STRIKES[k + 1] or OPENS_AT) - at
		local jump = 1 - (1 - math.clamp(after / Tune.CRACK_SECONDS, 0, 1)) ^ 3
		share = ((k - 1) + jump * (1 - Tune.CREEP) + Tune.CREEP * math.clamp(after / wait, 0, 1)) / PIECES
	end
	return share
end

-- A click of the hammer wound back: the ball jumps, a ring opens across the aim.
local function click(current: TShown, breaker: breakerPieces.TBreaker, index: number, level: number)
	breakerCharge.Click(current.Charge, index)
	local at = breakerPieces.PointOf(breaker, "Head", Vector3.new(0, 7, 0))
	siegeFx.Glints(at, 4 + 2 * level, PALE)
	local mouth = mouthOf(breaker)
	local opening = current.Opening
	local target = if opening then opening.Target else mouth + UP
	breakerFrames.Throw(
		CFrame.lookAt(mouth, target) * CFrame.Angles(math.pi / 2, 0, 0),
		1.5,
		5 + 1.6 * level,
		0.28,
		breakerFrames.ICE,
		{ Spin = 2 }
	)
	feel(at, 0.3 + 0.15 * level, 0.15)
end

local function stepOpening(current: TShown, breaker: breakerPieces.TBreaker, opening: TOpening)
	local since = TimeCore.GameClock - opening.At
	local yaw, pitch = aimAt(current, opening.Target)
	local t = (since - breakerTune.AIM_AT) / breakerTune.AIM_SECONDS
	if t > 0 and not opening.IsAimed then
		opening.IsAimed = true
		voice("Turn", breakerPieces.PointOf(breaker, "Yaw", Vector3.new(0, 9, 0)), since - breakerTune.AIM_AT)
	end
	local u = heave(t)
	current.Pitch = current.FromPitch + (pitch - current.FromPitch) * u
	current.Yaw = current.FromYaw + (yaw - current.FromYaw) * smooth(t * 1.25)

	local share, level, hush = chargeAt(since)
	current.Charged, current.Level, current.Hush = share, level, hush
	-- What builds into each blow, heard from its start (or from here, for who came in on it).
	if share > 0 and hush <= 0 and opening.Voiced < level then
		opening.Voiced = level
		endBuilding(current)
		current.Building = voice(`Charge{level}`, (mouthOf(breaker)), since - STRIKES[level] + CHARGES[level])
	end
	local swelling = since - STRIKES[PIECES] - Tune.SWELL_AFTER
	if swelling >= 0 and since < OPENS_AT and opening.Voiced <= PIECES then
		opening.Voiced = PIECES + 1
		current.Building = voice("Swell", opening.Target, swelling)
	end
	local drawn, clicks = hammerAt(since, share, level)
	current.Pose.Hammer = drawn
	local clicked = level * 10 + clicks
	if clicks > 0 and clicked > opening.Clicked then
		opening.Clicked = clicked
		click(current, breaker, clicks, level)
	end
	if level == PIECES and share > 0 and not opening.Gathered then
		opening.Gathered = true
		local _, _, color = trexFx.FloorUnder(current.At + (opening.Target - current.At).Unit * 16)
		breakerCharge.Gather(
			current.Charge,
			current.At,
			Vector3.new(opening.Target.X, current.At.Y, opening.Target.Z),
			color
		)
	end
	current.Power = powerAt(since, share, hush)
	-- Where it will land, from the fork's coming down until the first breath.
	local aimed = (since - Tune.AIM_FROM) / (STRIKES[1] - Tune.HUSH[1] - Tune.AIM_FROM)
	breakerRay.Aim(current.Ray, if aimed > 0 and aimed < 1 then math.ceil(aimed * 6) / 6 else 0)
	breakerBlast.Dim(if since >= STRIKES[PIECES] then Tune.DIM_HELD else Tune.DIM[level] * smooth(share * 1.2))
	if share > 0 and hush <= 0 and clock - opening.ShakenAt >= Tune.SWELL_SHAKE_EVERY then
		opening.ShakenAt = clock
		feel(current.At, Tune.CHARGE_SHAKE[level] * share * share, Tune.SWELL_SHAKE_EVERY * 2)
	end
	-- Its strikes, each as its beat comes: read off the pose as it is this frame.
	for k = opening.Struck + 1, PIECES do
		if since < STRIKES[k] then break end
		strike(current, breaker, opening, k)
	end

	local cracks = opening.Cracks
	if cracks then
		breakerRay.Crack(cracks, cracksAt(since))
		breakerRay.Shine(cracks, if hush > 0 then 0.15 else math.clamp((opening.Struck - 0.4) / 2.6, 0, 1), clock)
	end
	local place = placeOf(current, opening.Who)
	if place then
		-- The light gathers in it before each raise.
		local first, every = breakerTune.FIRST_RAISE, breakerTune.RAISE_EVERY
		local left = if since < first then first - since else every - (since - first) % every
		local climbed = math.clamp(1 - left / Tune.SURGE_LEAD, 0, 1)
		if climbed > opening.Surge then meteorPieces.Surge(place.Crystal, opening.Surge, climbed) end
		opening.Surge = climbed
	end
	local swell = math.clamp((since - STRIKES[PIECES]) / (OPENS_AT - STRIKES[PIECES]), 0, 1)
	if swell <= 0 or not place then return end
	whiten(place, swell ^ 4)
	if clock - opening.ShakenAt >= Tune.SWELL_SHAKE_EVERY then
		opening.ShakenAt = clock
		feel(opening.Target, Tune.SWELL_SHAKE * swell, Tune.SWELL_SHAKE_EVERY * 2)
		siegeFx.Glints(opening.Target + random:NextUnitVector() * 5, 2, if swell > 0.5 then PALE else VIOLET)
	end
end

-- With nothing to open: it stands up again, then turns to the next.
local function stepRest(current: TShown)
	current.Pose.Hammer = 0
	current.Charged, current.Hush = 0, 0
	-- Its ray goes out thin, not at once.
	local gone = math.clamp((clock - current.LetGoAt) / Tune.COLLAPSE, 0, 1)
	current.Power = current.LetGoPower * (1 - gone) ^ 1.4
	breakerRay.LetGo(current.Ray, gone)
	breakerBlast.Dim(0)
	local rise = (clock - current.RestAt) / breakerTune.RISE_SECONDS
	if rise < 0 then return end
	local upcoming = nextOf(current.Freed)
	local place = if upcoming then placeOf(current, upcoming) else nil
	local yaw = current.FromYaw
	if place then yaw = aimAt(current, aimOn(place)) end
	current.Pitch = current.FromPitch * (1 - heave(rise))
	current.Yaw = current.FromYaw + (yaw - current.FromYaw) * smooth(rise)
end

-- ============================== The frame

local function drawBreaker(current: TShown, breaker: breakerPieces.TBreaker)
	local pose = current.Pose
	pose.Pitch = current.Pitch
	pose.Yaw = current.Yaw
	local shiver = math.exp(-Tune.SHIVER_RATE * (clock - current.StruckAt))
	if shiver < 0.02 then shiver = 0 end
	if current.Power > 0.05 then shiver = math.max(shiver, Tune.SHIVER_HELD) end
	if current.Hush > 0 then
		shiver = 0
	elseif current.Charged > 0 then
		shiver = math.max(shiver, Tune.SHIVER_CHARGE * current.Charged ^ 2)
	end
	pose.Splay = if shiver > 0 then Tune.SHIVER * shiver * math.sin(clock * Tune.SHIVER_HZ * 2 * math.pi) else 0

	local since = clock - current.LandedAt
	local decay = if since < Tune.SETTLE_SECONDS then math.exp(-Tune.SETTLE_RATE * since) else 0
	local sink = -Tune.SINK * decay * math.cos(Tune.SETTLE_FREQUENCY * since)
	local rock = 0.03 * decay * math.sin(Tune.SETTLE_FREQUENCY * 1.2 * since)
	local isFlying = false
	for _, piece in current.Pieces do
		if not piece.LockedAt then isFlying = true end
	end
	local spent = if current.Opening then current.Opening.Struck else 0
	local drawn = string.format(
		"%.4f %.4f %.3f %.4f %.3f %.3f %.3f %d %d",
		pose.Pitch,
		pose.Yaw,
		pose.Hammer,
		pose.Splay,
		pose.Legs,
		sink,
		rock,
		#current.Pieces,
		spent
	)
	if drawn == current.Drawn and not isFlying then return end
	current.Drawn = drawn
	breakerPieces.Place(
		breaker,
		CFrame.new(current.At + UP * sink) * current.Turn * CFrame.Angles(rock, 0, rock * 0.5),
		pose
	)
end

local function stepStanding(current: TShown, breaker: breakerPieces.TBreaker, dt: number)
	local since = clock - current.LandedAt
	stepLegs(current, since)
	if not current.IsPowered and since >= Tune.POWER_AT then powerOn(current, breaker, false) end
	local opening = current.Opening
	if opening then
		stepOpening(current, breaker, opening)
	else
		stepRest(current)
	end
	stepKey(current, breaker)
	drawBreaker(current, breaker)
	stepLights(current, breaker)

	local ray = current.Ray
	local mouth, across, spread = mouthOf(breaker)
	local target = if opening then opening.Target else current.LetGoTo
	local landing = target
	if opening and opening.Struck == 1 then
		target = mouth:Lerp(target, math.clamp((clock - current.StruckAt) / Tune.CROSS_SECONDS, 0.1, 1))
	end
	breakerRay.Step(ray, mouth, across, spread, target, current.At.Y, current.Power, dt)
	breakerBlast.Line(mouth, target - mouth, (target - mouth).Magnitude, current.Power, current.Power > 0.9)
	-- Just off the crystal's face: on it, half of it would be thrown inside.
	breakerBlast.Burn(
		landing + (mouth - landing).Unit * 1.5,
		mouth - landing,
		if opening and current.Power > 0.3 then current.Power / Tune.POWER[PIECES] else 0
	)
	if opening or current.Charge.Size > 0 then
		breakerCharge.Step(current.Charge, {
			Aim = CFrame.lookAt(mouth, landing),
			Fork = function(point: Vector3): Vector3
				return breakerPieces.PointOf(breaker, "Head", point)
			end,
			FloorY = current.At.Y,
			Share = current.Charged,
			Level = current.Level,
			Hush = current.Hush,
		}, dt)
	end
	-- Struck, what is left of the ball burns on at its mouth.
	if current.Charged <= 0 then
		local isOn = opening ~= nil and current.Power > 0.9
		breakerBlast.Ball(mouth, if isOn then Tune.MOUTH_HELD else 0, breakerBlast.HELD)
	end
	-- The ray's own sound is as wide as it is, and gone in the breath.
	local power = if current.Hush > 0 then 0 else current.Power
	local wide = math.min(power / Tune.FULL, 1)
	local rate = if current.Hush > 0 then Tune.LOOP_HUSH_RATE else Tune.LOOP_RATE
	local rayLoud = if power > 0.02 then wide ^ Tune.RAY_LOUD else 0
	local burnLoud = if power > 0.3 then wide ^ Tune.BURN_LOUD else 0
	local raySpeed, burnSpeed = Tune.RAY_SPEED + Tune.RAY_CLIMB * power, Tune.BURN_SPEED + Tune.BURN_CLIMB * power
	loopCue.Ease(current.RayLoop, EVENTS, "BreakerRay", mouth, rayLoud, raySpeed, rate, dt)
	loopCue.Ease(current.BurnLoop, EVENTS, "BreakerBurn", landing, burnLoud, burnSpeed, rate, dt)
end

-- Once a frame, with the real seconds since the last. siegeFx is stepped by the siege's own show.
function breakerShow.Step(realDt: number)
	local current = shown
	if not current then return end
	local dt = math.min(realDt, 1 / 15) * TimeCore.TimeScale
	clock += dt
	kit.Step(TimeCore.TimeScale)
	fxLater.Step(later, clock)
	upgradePodFx.Step(TimeCore.TimeScale)
	meteorFx.Step(TimeCore.TimeScale)
	breakerBlast.Step(dt, TimeCore.TimeScale)
	breakerFrames.Step(dt)
	stepCrystals(current, dt)
	stepCarried(current, dt)
	raiseShard.Step(dt)
	breakerAnswer.Step(dt, TimeCore.TimeScale)
	local breaker = current.Breaker
	if not breaker then return end
	if current.State == "Falling" then
		stepFall(current, breaker, TimeCore.GameClock, dt)
	elseif current.State == "Standing" then
		local offAt = current.CarriersOffAt
		if offAt and clock - offAt >= 2 then
			freeCarriers(current)
			freeFires(current)
		end
		local warning = current.Warning
		if warning and not upgradePodFx.DrawWarning(warning, current.At, Tune.ZONE_RADIUS, 1, 0, dt) then
			upgradePodFx.FreeWarning(warning)
			current.Warning = nil
		end
		stepStanding(current, breaker, dt)
	end
end

-- ============================== The server's word

-- Where they stand (Missions.BravoSet): the four's crystals by number, `left` seconds until the breaker lands (0: it
-- stands, under 0: it is not on its way), who is out already, by bits, and the pieces in its key.
function breakerShow.Set(
	crystals: { Vector3 },
	yaws: { number },
	at: Vector3,
	yaw: number,
	left: number,
	freedMask: number,
	pieces: number
)
	local known = shown
	local isKnown = known ~= nil and (known.At - at).Magnitude <= 0.5
	local current: TShown = if known and isKnown then known else begin(at, yaw)
	if not isKnown then
		for who, feet in crystals do
			if bit32.btest(freedMask, bit32.lshift(1, who - 1)) then
				current.Freed += 1
			else
				addCrystal(current, who, feet, yaws[who])
			end
		end
	end
	if left < 0 or current.State ~= "Waiting" then return end

	local breaker = breakerPieces.New(current.Folder)
	if not breaker then return end
	current.Breaker = breaker
	if left > 0 then
		current.State = "Falling"
		current.LandsAt = TimeCore.GameClock + left
		current.Warning = upgradePodFx.NewWarning(Tune.ZONE_RADIUS)
		for index = 1, 4 do
			current.Fires[index] = upgradePodFx.NewRunner()
		end
		return
	end
	-- Somebody who came in on it: it stands there already.
	current.State = "Standing"
	current.LandedAt = clock - 60
	current.Stomped = 4
	current.RestAt = clock - 60
	for k = 1, pieces do
		current.Pieces[k] = { From = at, At = -math.huge, TrailAt = math.huge, LockedAt = -math.huge }
	end
	breakerPieces.Place(breaker, CFrame.new(at) * current.Turn, current.Pose)
	breakerPieces.Solid(breaker, true)
	powerOn(current, breaker, true)
end

-- The bodies that carry a piece now, all of them (Missions.BravoCarriers).
function breakerShow.Carriers(ids: { number })
	local current = shown
	if not current then return end
	for index = #current.Carried, 1, -1 do
		local one = current.Carried[index]
		if table.find(ids, one.Id) then continue end
		one.Part:Destroy()
		table.remove(current.Carried, index)
	end
	for _, id in ids do
		local isKnown = false
		for _, one in current.Carried do
			if one.Id == id then isKnown = true end
		end
		if isKnown then continue end
		local part = breakerPieces.NewPiece(current.Folder, id % PIECES + 1, Tune.CARRIED)
		if not part then return end
		table.insert(current.Carried, { Id = id, Part = part, At = Vector3.zero, GlintAt = 0, Turn = id % 7 })
	end
end

-- What a crystal's answer does to the ground, the ear and the view.
breakerAnswer.OnGround = kit.Stomp
breakerAnswer.OnOpen = function(at: Vector3)
	kit.BreakGround(at)
	SoundsCore.PlayWorldNamed(EVENTS, "RootBurst", at)
	feel(at, Tune.ANSWER_SHAKE, 0.6, Tune.ANSWER_PUNCH)
end
breakerAnswer.OnBurst = function(at: Vector3)
	-- One that goes with its crystal's burst is heard in that.
	if shown and shown.Opening then voice("Hit1", at + UP * 3) end
	feel(at, Tune.CROWN_SHAKE, 0.3)
end

-- A crystal answers the strike: the floor torn open from its foot to each of `spots`, where one of the big ones climbs out.
local function answer(place: TPlace, middle: Vector3, spots: { Vector3 })
	for _, spot in spots do
		breakerAnswer.Run(prismsOf(place), place.Feet, spot, breakerTune.ANSWER_SECONDS)
		-- Its rumble ends on the hole's blow.
		local _, sound = SoundsCore.PlayWorldNamed(EVENTS, "RootRumble", place.Feet:Lerp(spot, 0.6))
		if sound and sound.TimeLength > breakerTune.ANSWER_SECONDS then
			sound.TimePosition = sound.TimeLength - breakerTune.ANSWER_SECONDS
		end
	end
	siegeFx.Glints(middle, 12, VIOLET)
end

-- Trooper `who`'s crystal, being opened, raises the dead at `spots` (Missions.BravoRaised): a shard of it into the floor
-- where each climbs out; or, `isBig`, answers the strike.
function breakerShow.Raised(who: number, spots: { Vector3 }, isBig: boolean)
	local current = shown
	local place = if current then placeOf(current, who) else nil
	if not current or not place then return end
	local middle = meteorPieces.MiddleOf(place.Crystal)
	if isBig then
		answer(place, middle, spots)
		return
	end
	local anger = current.Freed + 1
	meteorPieces.Strike(place.Crystal, 0, middle, middle + random:NextUnitVector() * 6)
	siegeFx.Chips(middle, Tune.RAISE_CHIPS * anger, VIOLET)
	feel(place.Feet, Tune.RAISE_SHAKE * anger, 0.3)
	meteorFx.Breath(middle, place.Crystal.Tint)
	breakerFrames.Floor(place.Feet, current.At - place.Feet, 19, 0.45, breakerFrames.VIOLET)
	play("Raise", middle)
	for index, spot in spots do
		fxLater.Add(later, clock + Tune.SHARD_GAP * (index - 1), function()
			raiseShard.Fly(middle, spot, Tune.SHARD_SECONDS, shardIn)
		end)
	end
end

-- The `count`-th piece flies in from its carrier's body at `from` (Missions.BravoPiece).
function breakerShow.Piece(count: number, from: Vector3)
	local current = shown
	if not current or current.State ~= "Standing" then return end
	local start = from + UP * 2.5
	-- The one that was over its carrier's head.
	local nearest: TCarried?, near = nil, Tune.CARRIED_NEAR
	for _, one in current.Carried do
		local away = (one.At - start).Magnitude
		if away < near then
			nearest, near = one, away
		end
	end
	if nearest then
		start = nearest.At
		nearest.Part:Destroy()
		table.remove(current.Carried, table.find(current.Carried, nearest))
	end
	current.Pieces[count] = { From = start, At = clock, TrailAt = 0, LockedAt = nil }
	siegeFx.Chips(start, 8, ICE)
	siegeFx.Glints(start, 14, PALE)
	play("Piece", start, 0.94 + 0.08 * count)
end

-- Trooper `who`'s crystal is being opened, `since` seconds on (Missions.BravoOpening).
function breakerShow.Opening(who: number, since: number)
	local current = shown
	local place = if current then placeOf(current, who) else nil
	if not current or not place or current.State ~= "Standing" then return end
	for k = 1, PIECES do
		local piece = current.Pieces[k]
		if piece and piece.LockedAt then continue end
		-- Late in, or a piece's flight still to end: it is in.
		current.Pieces[k] = { From = current.At, At = clock, TrailAt = math.huge, LockedAt = clock - 1 }
	end
	current.FromPitch, current.FromYaw = current.Pitch, current.Yaw
	current.Opening = {
		Who = who,
		At = TimeCore.GameClock - since,
		Struck = 0,
		IsAimed = since > breakerTune.AIM_AT + 1,
		Clicked = 0,
		Gathered = false,
		Voiced = 0,
		Surge = 0,
		Cracks = nil,
		Target = aimOn(place),
		ShakenAt = -math.huge,
	}
	-- Strikes gone by before this player was here are only counted.
	local opening = current.Opening :: TOpening
	for k, at in STRIKES do
		if since > at + 0.5 then
			opening.Struck, opening.Clicked = k, k * 10 + 9
		end
	end
	local breaker = current.Breaker
	if opening.Struck > 0 and breaker then crackAt(current, opening, place, (mouthOf(breaker))) end
end

-- Trooper `who` is out (Missions.BravoFreed): their crystal flies apart, its burst running `speed` studs a second; the
-- `isLast`'s over the whole map. `speed` 0: the console's end of it, with no show. Returns where it burst.
function breakerShow.Freed(who: number, isLast: boolean, speed: number): Vector3?
	local current = shown
	if not current then return nil end
	local opening = current.Opening
	if opening then
		if opening.Cracks then breakerRay.FreeCracks(opening.Cracks) end
		current.LetGoAt, current.LetGoPower, current.LetGoTo = clock, current.Power, opening.Target
	end
	current.Opening = nil
	endBuilding(current)
	breakerAnswer.End()
	breakerRay.Aim(current.Ray, 0)
	breakerCharge.Fire(current.Charge, current.At.Y)
	table.clear(current.Pieces)
	current.Freed += 1
	current.FromPitch, current.FromYaw = current.Pitch, current.Yaw
	current.RestAt = clock + Tune.REST_SECONDS
	local place = placeOf(current, who)
	if not place then return nil end
	local crystal = place.Crystal
	local middle = meteorPieces.MiddleOf(crystal)
	place.OpenedAt = clock
	place.Collider.CanCollide = false
	local whites = place.Whites
	if whites then
		-- Its prisms fly off in their own colour.
		place.White, place.WhiteShown = 0, 0
		crystalWhite.Show(whites, 0)
	end
	meteorPieces.Shatter(crystal, clock)
	if speed <= 0 then return middle end

	local feet = place.Feet
	meteorFx.Mined(feet, middle)
	meteorFx.Burst(feet, middle, 16)
	kit.BreakGround(feet)
	siegeFx.Pillar(feet, PALE, if isLast then Tune.LAST_PILLAR else Tune.PILLAR)
	breakerBlast.White(1)
	breakerBlast.Throw(middle, UP, breakerBlast.END, 1.3)
	local prisms = prismsOf(place)
	breakerBlast.Shards(prisms, middle, UP * 0.4, Tune.END_SHARDS, 48, feet.Y)
	fxLater.Add(later, clock + 0.12, function()
		breakerBlast.Throw(middle + UP * 6, UP, breakerBlast.LANDING, 1.2)
		breakerBlast.Shards(prisms, middle + UP * 4, UP, 10, 34, feet.Y)
	end)
	siegeFx.Chips(middle, 34, VIOLET)
	siegeFx.Chips(middle + UP * 5, 20, ICE)
	siegeFx.Glints(middle, 40, PALE)
	local reach = if isLast then Tune.BURST_REACH else 60
	-- What it takes is thrown out of it as its edge gets there.
	blasts.Roll(feet + UP * 2, speed, reach)
	-- Steady: the server takes each body as it comes to it.
	for index = 1, Tune.BURST_WAVES do
		breakerFrames.Floor(
			feet,
			current.At - feet,
			reach,
			reach / speed,
			if index == 2 then breakerFrames.VIOLET else breakerFrames.ICE,
			{ After = Tune.BURST_GAP * (index - 1), IsSteady = true }
		)
	end
	-- And one up across the ray's way, off the crystal as it goes.
	local across = CFrame.lookAt(middle, middle + (current.At - feet) * Vector3.new(1, 0, 1))
		* CFrame.Angles(math.pi / 2, 0, 0)
	breakerFrames.Throw(across, 4, 22, 0.4, breakerFrames.VIOLET, { Spin = 0.8, IsThin = true })
	voice("Burst", middle)
	if opening then voice("Rest", current.At + UP * breakerTune.PIVOT) end
	if isLast then
		Context.Shake(Tune.LAST_SHAKE, Tune.SHAKE_ROUGHNESS, 1.4)
		Context.Punch(Tune.BURST_PUNCH, 0.7)
	else
		feel(feet, Tune.BURST_SHAKE, 0.9, Tune.BURST_PUNCH)
	end
	return middle
end

-- Whether its pieces are on the map: taken off it while a story scene plays on its ground.
function breakerShow.SetHidden(isOn: boolean)
	isHidden = isOn
	if shown then shown.Folder.Parent = if isOn then nil else Workspace end
end

-- Crystal `who`'s frame (its feet, turned as it stands) and its spire's foot, for whoever stands their trooper in it.
function breakerShow.SpireOf(who: number): (Vector3?, CFrame?)
	local current = shown
	local place = if current then placeOf(current, who) else nil
	if not place or place.OpenedAt then return nil, nil end
	local crystal = place.Crystal
	local foot = (CFrame.new(crystal.Feet) * crystal.Turn * crystal.Prisms[1].Foot).Position
	return Vector3.new(foot.X, place.Feet.Y, foot.Z), CFrame.new(place.Feet) * crystal.Turn
end

-- Where the breaker stands once it is down, nil without one.
function breakerShow.BreakerAt(): Vector3?
	local current = shown
	return if current and current.State == "Standing" then current.At else nil
end

function breakerShow.Clear()
	forget()
end

return breakerShow
