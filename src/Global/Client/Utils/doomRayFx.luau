-- Doomsday's ray as it is seen (lichFx's kit): the charge, then the ray. From the cast a magic circle turns on the
-- floor under the Lich and a ball of soul light fills before them, streaks of light flying into it from a ring round
-- it, faster and faster, and at each step the charge takes another magic circle opens across the aim ahead of the
-- ball; all of it timed to the frame the ray is fired (LichCore.Doomsday.RAY_AT). The ray is the Laser Cannon's
-- recipe in violet: three ribbons (a faint band of light, a body of paint, a white-violet core) and two rows of
-- pixels racing down it, square rings and magic circles flung down it, the floor under it thrown up as its front
-- passes and wherever it sweeps, and where it stops on a wall it burns. Its Lich steers it as it burns: it leaves them
-- along their aim and its far part bends after its near part (LichCore.RayPoint), at once on its own Lich's screen and
-- on the server's word on everybody else's.
-- Only the streaks and the circles step: what glows (the ball, its light) rises smoothly on the charge's own clock.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local lichFx = require(script.Parent.lichFx)
local LichCore = require(ReplicatedStorage.GlobalShared.Core.LichCore)

local doomRayFx = {}

-- The magic circle's picture: the Eye Book's seal (Assets/effects/eyebook/images.json), white, tinted here. A preview
-- names its own file before the first charge.
doomRayFx.SEAL = "rbxassetid://104304356944629"
-- Called at each step the charge takes (the ball's middle, the step: 1 to 3), as the ray is fired (the ball's middle,
-- its flat way, how long it is drawn, half its dealt width, where it stops, whether that is a wall) and as its last
-- light goes out.
doomRayFx.OnNotch = nil :: ((casterId: number, at: Vector3, level: number) -> ())?
doomRayFx.OnFired = nil :: ((
	casterId: number,
	from: Vector3,
	way: Vector3,
	length: number,
	halfWidth: number,
	far: Vector3,
	isWall: boolean
) -> ())?
doomRayFx.OnOut = nil :: ((casterId: number, at: Vector3) -> ())?
-- Called a few times a second while a ray burns, at points down it (what it kills there is thrown off it).
doomRayFx.OnBurning = nil :: ((casterId: number, at: Vector3, halfWidth: number) -> ())?
-- The local player's character (their own ray is steered here at once, by their aim: Step's `standOf`).
doomRayFx.OwnId = 0

local UP = Vector3.yAxis
local DoomTune = LichCore.Doomsday
local GOLDEN = 0.618034
-- A Beam leaves its first end along that end's X axis and arrives at its second along that one's: an end looking
-- along the path is turned a quarter round its Y.
local X_ALONG_LOOK = CFrame.Angles(0, math.pi / 2, 0)

-- A Texture's Color3 above 1 brightens it, the way a Decal's does: the circles glow under the place's bloom.
-- selene: allow(roblox_incorrect_color3_new_bounds)
local SEAL_VIOLET = Color3.new(1.05, 0.55, 2.1)
-- selene: allow(roblox_incorrect_color3_new_bounds)
local SEAL_SOUL = Color3.new(0.6, 1.05, 2.1)
-- selene: allow(roblox_incorrect_color3_new_bounds)
local SEAL_HOT = Color3.new(1.5, 1.1, 2.3)

local Tune = table.freeze({
	NOTCH = {
		Core = NumberRange.new(1, 1),
		Ring = NumberRange.new(1, 1),
		Seal = NumberRange.new(1, 1),
		Pixels = NumberRange.new(8, 12),
		Runes = NumberRange.new(4, 6),
	},
	MUZZLE = {
		Core = NumberRange.new(1, 1),
		Ring = NumberRange.new(1, 1),
		Seal = NumberRange.new(1, 1),
		Bars = NumberRange.new(9, 12),
		Pixels = NumberRange.new(10, 14),
		Sparks = NumberRange.new(10, 14),
		Back = NumberRange.new(10, 14),
	},
	ERUPT = {
		Flames = NumberRange.new(3, 5),
		Pixels = NumberRange.new(3, 5),
		Chips = NumberRange.new(2, 4),
		Heat = NumberRange.new(1, 1),
	},
	OUT = { Wisps = NumberRange.new(6, 9), Motes = NumberRange.new(10, 14), Pixels = NumberRange.new(8, 12) },
	-- The ball: a seed SEED_AT seconds in, swelling smoothly from SEED to FULL studs across by the frame the ray is
	-- fired, a shell SHELL times its heart, jumping POP of its size at each step and shivering more as it fills.
	SEED_AT = 0.25,
	SEED = 0.35,
	FULL = 3.2,
	SHELL = 1.45,
	POP = 0.16,
	POP_SECONDS = 0.22,
	SHIVER = 0.05,
	SHIVER_HZ = 21,
	-- Fired, it settles to MOUTH of its full size.
	MOUTH = 0.65,
	-- Over the HUSH seconds before it fires it holds its breath (VFX.md 68: anticipation, then a gap): it draws in
	-- HUSH_SHRINK of its size, its heart and shell go dark (HUSH_HEART, HUSH_SHELL) and its light falls HUSH_DIM; the
	-- frame it fires its heart is white-hot for SHOT_WHITE seconds, then its own.
	HUSH = 0.12,
	HUSH_SHRINK = 0.35,
	HUSH_DIM = 0.8,
	HUSH_HEART = Color3.fromRGB(52, 22, 120),
	HUSH_SHELL = Color3.fromRGB(30, 12, 70),
	SHOT_WHITE = 0.06,
	-- Its light: up to LIGHT bright and LIGHT_RANGE studs by the end of the charge, LIGHT_FIRED the frame it fires.
	LIGHT = 3.5,
	LIGHT_RANGE = 26,
	LIGHT_FIRED = 9,
	-- The charge steps at these seconds: each opens the next circle across the aim.
	NOTCHES = { 0.75, 1.3, 1.85 },
	-- The circle under the Lich: FLOOR studs across from FLOOR_AT, a smaller one turning against it inside from
	-- INNER_AT; each lands POP_SCALE too big and settles over SEAL_POP seconds, white-hot for SEAL_HOT_SECONDS. They
	-- turn FLOOR_SPIN degrees a second, SPIN_MORE times that by the end of the charge.
	FLOOR = 17,
	FLOOR_AT = 0.05,
	INNER = 9.5,
	INNER_AT = 0.4,
	FLOOR_LIFT = 0.14,
	FLOOR_SPIN = 34,
	SPIN_MORE = 5,
	SEAL_POP = 0.2,
	POP_SCALE = 1.5,
	SEAL_HOT_SECONDS = 0.14,
	SEAL_CLEAR = 0.15,
	-- The circles across the aim: how far past the ball each stands, how wide, and its turn in degrees a second.
	AIM_AHEAD = { 2.4, 4.7, 7.4 },
	AIM_ACROSS = { 5, 6.6, 8.4 },
	AIM_SPIN = { 100, -75, 60 },
	-- As the ray goes through them the circles flare white-hot, swell FLARE_SWELL of their size and are gone in
	-- FLARE seconds, the next along FLARE_STAGGER after the last.
	FLARE = 0.4,
	FLARE_SWELL = 0.7,
	FLARE_STAGGER = 0.035,
	-- The streaks into the ball: each STREAK_FLIGHT seconds in the air from a ring square to the aim, STREAK_OUT studs
	-- out (STREAK_GROW times that by the end) and STREAK_DEPTH either side of it along the aim, closing in on the ball
	-- (STREAK_POWER: slow at the outside) as it whirls STREAK_TURN radians round it, faster the closer it gets
	-- (STREAK_WHIRL), so it orbits in and ends inside the ball. The ring's lower half is squashed to STREAK_SQUASH of
	-- its height (smoothly: no kink where it crosses the ball's level), so none goes under the floor. Its tail is
	-- STREAK_TAIL of its flight behind its head, drawn as STREAK_PIECES Beams along the path, each bent by its ends'
	-- own speeds (a Hermite span a piece), so it curls as far as the path does; STREAK_WIDTH across at its head (the
	-- first to the last), STREAK_TAIL_WIDTH at its tail. One every STREAK_EVERY seconds (first to last), none launched
	-- that could not land by the frame the ray is fired. Each one the ball drinks swells it SIP (at most SIP_MOST),
	-- gone over SIP_SECONDS.
	STREAK_FLIGHT = 0.7,
	STREAK_OUT = Vector2.new(8, 12),
	STREAK_GROW = 1.3,
	STREAK_DEPTH = 2.5,
	STREAK_POWER = 2,
	STREAK_TURN = 3.4,
	STREAK_WHIRL = 1.6,
	STREAK_SQUASH = 0.2,
	STREAK_TAIL = 0.42,
	STREAK_PIECES = 4,
	STREAK_WIDTH = Vector2.new(0.45, 0.85),
	STREAK_TAIL_WIDTH = 0.05,
	STREAK_EVERY = Vector2.new(0.09, 0.022),
	SIP = 0.035,
	SIP_MOST = 0.16,
	SIP_SECONDS = 0.12,
	-- What the ball and the circle under the Lich throw a second, from the charge's start to its end.
	GLOW = 16,
	ARCS = Vector2.new(5, 34),
	SPAT = Vector2.new(3, 14),
	RUNES = Vector2.new(3, 10),
	MOTES = Vector2.new(6, 18),
	RISE = Vector2.new(1, 9),
	-- Given up before it is fired, it shrinks away over this.
	CANCEL = 0.25,

	-- The ray's ribbons, studs wide at a half width of WIDTH_AT (the dealt width is shown by the floor it tears up:
	-- a ribbon that wide was a wall of light across the screen), and how clear each is. It leaves the ball NECK of
	-- its width and opens to all of it over NECK_REACH studs: a ribbon at full width beside its own Lich's camera
	-- was a pane of light over half the screen.
	WIDTH_AT = 5,
	-- RayEdge is its dark edge (VFX.md 68): an unlit band of its night a little wider than the body, so the violet
	-- reads over a pale floor or the sky as paint with a rim, not a bar of light.
	WIDTHS = table.freeze(
		{ RayGlow = 6, RayEdge = 5.3, RayBody = 4.4, RayCore = 1.5, RayStream = 5, RayMotes = 2.6 } :: {
			[string]: number,
		}
	),
	CLEARS = table.freeze(
		{ RayGlow = 0.8, RayEdge = 0.12, RayBody = 0.03, RayCore = 0, RayStream = 0.2, RayMotes = 0.35 } :: {
			[string]: number,
		}
	),
	NECK = 0.3,
	NECK_REACH = 16,
	-- How late in its collapse each goes: the band of light first, the core a hairline to the end.
	GOES = table.freeze(
		{ RayGlow = 2.2, RayEdge = 1.5, RayBody = 1.3, RayCore = 0.6, RayStream = 2, RayMotes = 1.2 } :: {
			[string]: number,
		}
	),
	-- Two ribbons on the same ends draw in no reliable order (VFX.md 55): the core and the pixel rows have their own
	-- ends, this far toward the eye.
	-- The edge stands a little behind the body, away from the eye.
	LIFTS = table.freeze(
		{ RayGlow = 0, RayEdge = -0.35, RayBody = 0, RayCore = 0.7, RayStream = 0.9, RayMotes = 1.1 } :: {
			[string]: number,
		}
	),
	-- It shoots out of the ball over SHOOT seconds, OVERSHOOT of its width too fat and settling, throbs at two rates,
	-- and collapses over the last COLLAPSE of its time. Its pixel rows race at these studs a second.
	SHOOT = 0.07,
	OVERSHOOT = 0.6,
	SETTLE = 14,
	THROB_HZ = Vector2.new(13, 29),
	THROB = Vector2.new(0.07, 0.04),
	COLLAPSE = 0.32,
	STREAM_SPEED = 150,
	MOTES_SPEED = 230,
	-- Down it: RINGS square rings a second at RING_SPEED studs a second, each living RING_REACH studs or to where the
	-- ray stops, SEALS magic circles a second that live SEAL_REACH studs (none thrown that would outlive the ray);
	-- SHED pixels a second off its first SHED_REACH studs.
	RINGS = 13,
	RING_SPEED = 210,
	RING_REACH = 95,
	SEALS = 3,
	SEAL_SPEED = 70,
	SEAL_REACH = 36,
	SHED = 46,
	SHED_REACH = 110,
	-- The floor under it, out to DRESS_REACH studs as its front passes at FRONT_SPEED: thrown up every ERUPT_EVERY
	-- studs, a chunk stood up and a glowing square EDGE_PRINT across on each edge every WAKE_EVERY, and a row of
	-- squares SCORCH across down its middle.
	DRESS_REACH = 130,
	FRONT_SPEED = 650,
	ERUPT_EVERY = 6,
	WAKE_EVERY = 8,
	EDGE_PRINT = 2.4,
	SCORCH = 4,
	-- Steered, it marks the floor it sweeps: a second, SWEEP_PRINTS squares down its middle and SWEEP_ERUPTS throws
	-- of it, and SWEEP_SLABS chunks stood up at its edges, at random points down its first SWEEP_REACH studs; it tells
	-- where it burns (OnBurning) every BURN_EVERY seconds at BURN_POINTS points down it.
	SWEEP_PRINTS = 22,
	SWEEP_ERUPTS = 14,
	SWEEP_SLABS = 6,
	SWEEP_REACH = 120,
	BURN_EVERY = 0.1,
	BURN_POINTS = 12,
	-- Another Lich's ray turns onto the server's word at FOLLOW a second.
	FOLLOW = 12,
	-- Where it burns into a wall (the Laser Cannon's burn at the ray's size), found within HIT_PROBE of where it stops
	-- (the wall's own face, for what lies on it): its layers a second (RayHit), a ring pulsed out every PULSE_EVERY,
	-- BRICKS torn out of the wall every BRICK_EVERY and the floor at its foot thrown up every FOOT_EVERY, and its light
	-- HIT_LIGHT bright, HIT_LIGHT_RANGE studs, flickering FLICKER of it; all of it thrown however far it is from the
	-- camera (the ray's end is its point, 300 studs off at most). Its first touch on a wall lands as a blast
	-- (RayLand, HIT_BRICKS thrown), and again on each wall it is swept onto (its end jumping LAND_JUMP studs in a
	-- frame), at most every LAND_SECONDS. It writes a scorch on the wall every SCORCH_STEP studs its end moves, at
	-- least SCORCH_RATE a second and at most SCORCH_FRAME a frame.
	HIT = table.freeze({
		Shade = 6,
		Pool = 18,
		Heart = 16,
		Spray = 52,
		Shade2 = 22,
		Sparks = 50,
		Jet = 26,
		DarkJet = 10,
		Rise = 30,
		Flames = 18,
		Embers = 22,
		Smoke = 9,
	} :: { [string]: number }),
	PULSE_EVERY = 0.16,
	BRICK_EVERY = 0.12,
	BRICKS = 4,
	FOOT_EVERY = 0.14,
	HIT_PROBE = 6,
	HIT_LIGHT = 5,
	HIT_LIGHT_RANGE = 30,
	FLICKER = 0.25,
	LAND = {
		Core = NumberRange.new(1, 1),
		Slit = NumberRange.new(5, 6),
		DarkSlit = NumberRange.new(2, 3),
		Shell = NumberRange.new(14, 18),
		ShellShade = NumberRange.new(6, 8),
		Shock = NumberRange.new(1, 1),
		Bars = NumberRange.new(9, 12),
		Pixels = NumberRange.new(18, 26),
		Chips = NumberRange.new(10, 14),
		Afterglow = NumberRange.new(1, 1),
		Rays = NumberRange.new(8, 10),
		Streaks = NumberRange.new(10, 14),
		Pops = NumberRange.new(3, 4),
		Glints = NumberRange.new(8, 10),
	},
	HIT_BRICKS = 16,
	LAND_JUMP = 8,
	LAND_SECONDS = 0.3,
	MARK = {
		Scorch = NumberRange.new(1, 1),
		Melt = NumberRange.new(1, 1),
		Embers = NumberRange.new(1, 2),
		Smoke = NumberRange.new(0, 1),
	},
	SCORCH_STEP = 2.8,
	SCORCH_RATE = 6,
	SCORCH_FRAME = 5,
})

-- A magic circle: a flat unseen part with the picture on both its faces, and what it was last given (a property
-- write is an engine call).
type TSeal = {
	Part: Part,
	Top: Texture,
	Bottom: Texture,
	IsShown: boolean,
	Across: number,
	Clear: number,
	Color: Color3,
	-- How far it has turned (radians), which way and how fast it turns (degrees a second), its size at rest, the
	-- charge's age it opened at (nil: not yet) and its own colour.
	Turn: number,
	Spin: number,
	Rest: number,
	OpenedAt: number?,
	Own: Color3,
}

type TStreak = { Row: lichFx.TRow, Born: number, Bearing: number, Out: number, Depth: number, HasArrived: boolean }

type TCharge = {
	CasterId: number,
	Age: number,
	-- The Lich's feet on the floor, the flat way they aim and the ball's middle, as drawn.
	Feet: Vector3,
	Way: Vector3,
	At: Vector3,
	Heart: Part,
	Shell: Part,
	Light: PointLight,
	Across: number,
	Rider: lichFx.TRider?,
	FloorRider: lichFx.TRider?,
	Floor: TSeal,
	Inner: TSeal,
	Aim: { TSeal },
	Streaks: { TStreak },
	Launched: number,
	NextStreakAt: number,
	-- How much the streaks it has drunk swell the ball now (SIP each, decaying).
	Sip: number,
	Level: number,
	NotchedAt: number,
	CancelledAt: number?,
	-- Fired: the charge's age then, the flat way it was fired along, where it stops, half its dealt width and whether
	-- it stops on a wall; its ribbons, what rides it, and how far its front has dressed the floor.
	FiredAt: number?,
	FiredWay: Vector3,
	FiredFrom: Vector3,
	Far: Vector3,
	Length: number,
	HalfWidth: number,
	IsWall: boolean,
	-- Steered: how fast its near part turns (its own Lich's: LichCore.RaySteer), the flat way its far part runs, how
	-- far its near part (from the Lich's feet) and its far part run, and the server's last word (where it starts and
	-- its two ways).
	Spin: number,
	FarWay: Vector3,
	Near: number,
	FarLength: number,
	ToldFrom: Vector3?,
	ToldWay: Vector3,
	ToldFar: Vector3,
	Swept: { [string]: number },
	BurnedAt: number,
	Rows: { [string]: lichFx.TRow },
	Line: lichFx.TRider?,
	Shed: lichFx.TRider?,
	Hit: lichFx.TRider?,
	-- Burning a wall: its light, where it burned last frame (nil: in the air), when it last landed on one, the
	-- scorches owed, and when it next tears bricks and throws the floor at the wall's foot.
	HitLight: PointLight?,
	HitAt: Vector3?,
	LandedAt: number,
	ScorchOwed: number,
	FootAt: number,
	Erupted: number,
	Waked: number,
	Pulsed: number,
	Bricked: number,
	HasEnded: boolean,
}

local charges: { [number]: TCharge } = {}
-- What the ray marks the floor with as it sweeps, a second (Tune's SWEEP_*).
local SWEEPS = table.freeze(
	{ Prints = Tune.SWEEP_PRINTS, Erupts = Tune.SWEEP_ERUPTS, Slabs = Tune.SWEEP_SLABS } :: { [string]: number }
)
local RIBBONS = { "RayGlow", "RayEdge", "RayBody", "RayCore", "RayStream", "RayMotes" }

local function smooth(share: number): number
	local t = math.clamp(share, 0, 1)
	return t * t * (3 - 2 * t)
end

-- From a range's X to its Y (a pace may shorten as well as grow, which a NumberRange cannot say).
local function between(range: Vector2, share: number): number
	return range.X + (range.Y - range.X) * math.clamp(share, 0, 1)
end

-- A frame at `at` whose +Y is the flat unit `normal`.
local function across(at: Vector3, normal: Vector3): CFrame
	return CFrame.lookAt(at, at + normal) * CFrame.Angles(-math.pi / 2, 0, 0)
end

local function newPart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function newSeal(rest: number, spin: number, own: Color3): TSeal
	local part = newPart("DoomSeal")
	part.Transparency = 1
	part.Size = Vector3.new(rest, 0.05, rest)
	local function face(normal: Enum.NormalId): Texture
		local texture = Instance.new("Texture")
		texture.Face = normal
		texture.Texture = doomRayFx.SEAL
		texture.StudsPerTileU = rest
		texture.StudsPerTileV = rest
		texture.Color3 = own
		texture.Transparency = 1
		texture.Parent = part
		return texture
	end
	return {
		Part = part,
		Top = face(Enum.NormalId.Top),
		Bottom = face(Enum.NormalId.Bottom),
		IsShown = false,
		Across = rest,
		Clear = 1,
		Color = own,
		Turn = 0,
		Spin = spin,
		Rest = rest,
		OpenedAt = nil,
		Own = own,
	}
end

-- The circle at `frame` (+Y through it), `size` studs across, `clear` see-through in `color`. A circle all clear is
-- taken out of the world.
local function drawSeal(seal: TSeal, frame: CFrame, size: number, clear: number, color: Color3)
	local isShown = clear < 0.99
	if isShown ~= seal.IsShown then
		seal.IsShown = isShown
		seal.Part.Parent = if isShown then lichFx.Folder() else nil
	end
	if not isShown then return end

	-- One tile a face whatever its size: the picture never slides or repeats.
	if math.abs(size - seal.Across) > 0.02 then
		seal.Across = size
		seal.Part.Size = Vector3.new(size, 0.05, size)
		seal.Top.StudsPerTileU, seal.Top.StudsPerTileV = size, size
		seal.Bottom.StudsPerTileU, seal.Bottom.StudsPerTileV = size, size
	end
	if math.abs(clear - seal.Clear) > 0.01 then
		seal.Clear = clear
		seal.Top.Transparency, seal.Bottom.Transparency = clear, clear
	end
	if color ~= seal.Color then
		seal.Color = color
		seal.Top.Color3, seal.Bottom.Color3 = color, color
	end
	seal.Part.CFrame = frame * CFrame.Angles(0, seal.Turn, 0)
end

-- A circle through the charge: unopened it is clear; it lands too big and white-hot and settles; fired, it flares
-- (`flare`: 0 to 1 of its flare) and is gone. `speed`: how many times its own turn it turns now.
local function stepSeal(seal: TSeal, frame: CFrame, age: number, speed: number, dt: number, flare: number?)
	local openedAt = seal.OpenedAt
	if not openedAt or (flare and flare >= 1) then
		drawSeal(seal, frame, seal.Rest, 1, seal.Own)
		return
	end

	seal.Turn += math.rad(seal.Spin) * speed * dt
	local since = age - openedAt
	local landed = smooth(since / Tune.SEAL_POP)
	local size = seal.Rest * (Tune.POP_SCALE + (1 - Tune.POP_SCALE) * landed)
	local clear = 1 + (Tune.SEAL_CLEAR - 1) * math.clamp(since / (Tune.SEAL_POP * 0.5), 0, 1)
	local color = SEAL_HOT:Lerp(seal.Own, math.clamp(since / Tune.SEAL_HOT_SECONDS, 0, 1))
	if flare and flare > 0 then
		local out = 1 - (1 - flare) * (1 - flare)
		size *= 1 + Tune.FLARE_SWELL * out
		clear += (1 - clear) * flare
		color = SEAL_HOT:Lerp(seal.Own, flare)
	end
	drawSeal(seal, frame, size, clear, color)
end

local function dropSeal(seal: TSeal)
	seal.Part:Destroy()
end

local function giveStreaks(charge: TCharge)
	for _, streak in charge.Streaks do
		lichFx.GiveRow("Streak", streak.Row)
	end
	table.clear(charge.Streaks)
end

local function release(charge: TCharge)
	giveStreaks(charge)
	for name, row in charge.Rows do
		lichFx.GiveRow(name, row)
	end
	table.clear(charge.Rows)
	charge.Heart:Destroy()
	charge.Shell:Destroy()
	dropSeal(charge.Floor)
	dropSeal(charge.Inner)
	for _, seal in charge.Aim do
		dropSeal(seal)
	end
	if charge.Rider then lichFx.Unride(charge.Rider, 0.6) end
	if charge.FloorRider then lichFx.Unride(charge.FloorRider, 1.6) end
	if charge.Line then lichFx.Unride(charge.Line, 1) end
	if charge.Shed then lichFx.Unride(charge.Shed, 1) end
	if charge.Hit then lichFx.Unride(charge.Hit, 1.4) end
end

-- How clear a ribbon's run is along it: `clear` to a wall it ends hard on, fading into the air at its far end.
local function runClear(clear: number, isWall: boolean): NumberSequence
	if isWall then return NumberSequence.new(clear) end
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, clear),
		NumberSequenceKeypoint.new(0.85, clear),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- Gone at once.
function doomRayFx.Drop(casterId: number)
	local charge = charges[casterId]
	if not charge then return end
	charges[casterId] = nil
	release(charge)
end

-- The charge begins for Lich `casterId`, who stands at `feet` aiming along the flat unit `way`.
function doomRayFx.Charge(casterId: number, feet: Vector3, way: Vector3)
	doomRayFx.Drop(casterId)
	local floor = lichFx.Floor(feet)
	local at = floor + UP * DoomTune.RAY_UP + way * DoomTune.BALL_AHEAD

	local heart = newPart("DoomBall")
	heart.Shape = Enum.PartType.Ball
	heart.Material = Enum.Material.Neon
	heart.Color = lichFx.PALE
	heart.Size = Vector3.one * Tune.SEED
	heart.Transparency = 1
	heart.CFrame = CFrame.new(at)
	local shell = newPart("DoomBallShell")
	shell.Shape = Enum.PartType.Ball
	shell.Material = Enum.Material.Neon
	shell.Color = lichFx.DEEP
	shell.Size = Vector3.one * Tune.SEED * Tune.SHELL
	shell.Transparency = 1
	shell.CFrame = CFrame.new(at)
	local light = Instance.new("PointLight")
	light.Color = lichFx.VIOLET
	light.Shadows = false
	light.Brightness = 0
	light.Range = 8
	light.Parent = heart
	heart.Parent = lichFx.Folder()
	shell.Parent = lichFx.Folder()

	local aim = table.create(#Tune.AIM_ACROSS)
	for index, size in Tune.AIM_ACROSS do
		aim[index] = newSeal(size, Tune.AIM_SPIN[index], if index % 2 == 0 then SEAL_SOUL else SEAL_VIOLET)
	end
	local charge: TCharge = {
		CasterId = casterId,
		Age = 0,
		Feet = floor,
		Way = way,
		At = at,
		Heart = heart,
		Shell = shell,
		Light = light,
		Across = 0,
		Rider = lichFx.Stand("Charge", Vector3.one * 2, CFrame.new(at)),
		FloorRider = lichFx.Stand(
			"ChargeFloor",
			Vector3.new(Tune.FLOOR * 0.7, 0.4, Tune.FLOOR * 0.7),
			CFrame.new(floor)
		),
		Floor = newSeal(Tune.FLOOR, Tune.FLOOR_SPIN, SEAL_VIOLET),
		Inner = newSeal(Tune.INNER, -Tune.FLOOR_SPIN * 1.7, SEAL_SOUL),
		Aim = aim,
		Streaks = {},
		Launched = 0,
		NextStreakAt = Tune.SEED_AT,
		Sip = 0,
		Level = 0,
		NotchedAt = -1,
		CancelledAt = nil,
		FiredAt = nil,
		FiredWay = way,
		FiredFrom = at,
		Far = at,
		Length = 0,
		HalfWidth = 0,
		IsWall = false,
		Spin = 0,
		FarWay = way,
		Near = 0,
		FarLength = 0,
		ToldFrom = nil,
		ToldWay = way,
		ToldFar = way,
		Swept = {},
		BurnedAt = 0,
		Rows = {},
		Line = nil,
		Shed = nil,
		Hit = nil,
		HitLight = nil,
		HitAt = nil,
		LandedAt = -math.huge,
		ScorchOwed = 0,
		FootAt = 0,
		Erupted = 0,
		Waked = 0,
		Pulsed = 0,
		Bricked = 0,
		HasEnded = false,
	}
	charges[casterId] = charge
end

-- `casterId`'s charge is given up before it is fired (their Doomsday ended): it shrinks away. A ray already fired
-- burns out as it would.
function doomRayFx.Cancel(casterId: number)
	local charge = charges[casterId]
	if not charge or charge.FiredAt or charge.CancelledAt then return end
	charge.CancelledAt = charge.Age
	giveStreaks(charge)
end

-- `casterId`'s ray is fired: level along the flat unit `way` from the Lich's `feet`, stopping `reach` studs from them
-- (short of LichCore.Doomsday.RAY_LENGTH: on a wall), `halfWidth` either side as it is dealt.
function doomRayFx.Fire(casterId: number, feet: Vector3, way: Vector3, reach: number, halfWidth: number)
	if not charges[casterId] then
		-- Its charge was never shown here (this client came by late): the ray is, from a ball already full.
		doomRayFx.Charge(casterId, feet, way)
		local late = charges[casterId] :: TCharge
		late.Age = DoomTune.RAY_AT
		late.Floor.OpenedAt, late.Inner.OpenedAt = 0, 0
		for _, seal in late.Aim do
			seal.OpenedAt = 0
		end
	end
	local charge = charges[casterId] :: TCharge
	if charge.FiredAt then return end
	local floor = lichFx.Floor(feet)
	local from = floor + UP * DoomTune.RAY_UP + way * DoomTune.BALL_AHEAD
	local length = math.max(reach - DoomTune.BALL_AHEAD, 2)
	local far = from + way * length
	local isWall = reach < DoomTune.RAY_LENGTH - 0.5
	charge.FiredAt = charge.Age
	charge.CancelledAt = nil
	charge.Feet, charge.Way, charge.At = floor, way, from
	charge.Far, charge.Length, charge.HalfWidth, charge.IsWall = far, length, halfWidth, isWall
	charge.FiredWay, charge.FiredFrom = way, from
	charge.FarWay, charge.ToldWay, charge.ToldFar = way, way, way
	local nearMost = DoomTune.RAY_LENGTH * DoomTune.RAY_SPLIT
	charge.Near = math.min(reach, nearMost)
	charge.FarLength = math.max(reach - nearMost, 0)
	charge.Level = #Tune.NOTCHES
	giveStreaks(charge)

	-- A ray that stops on a wall ends hard on it; one that runs out of reach fades into the air.
	-- Each ribbon is two Beams end to end: its neck out of the ball, then its run.
	for _, name in RIBBONS do
		local row = lichFx.TakeRow(name, 2)
		if not row then continue end
		local neck, run = row.Beams[1], row.Beams[2]
		local clear = Tune.CLEARS[name]
		-- (ror draws nothing of a Beam whose Transparency starts at 1, and a hair short of clear costs nothing.)
		neck.Transparency = NumberSequence.new(0.02 + clear, clear)
		run.Transparency = runClear(clear, isWall)
		local speed = if name == "RayStream"
			then Tune.STREAM_SPEED
			elseif name == "RayMotes" then Tune.MOTES_SPEED
			else nil
		if speed then
			neck.TextureSpeed = speed / neck.TextureLength
			run.TextureSpeed = speed / run.TextureLength
		end
		charge.Rows[name] = row
	end

	local frame = across(from, way)
	local line = lichFx.Stand("RayLine", Vector3.one, frame)
	if line then
		-- Each ring dies where the ray stops; a circle lives a short way down it.
		local rings, seals = line.Emitters.Rings, line.Emitters.Seals
		if rings then
			rings.Lifetime = NumberRange.new(math.max(math.min(length, Tune.RING_REACH) / Tune.RING_SPEED, 0.05))
		end
		if seals then seals.Lifetime = NumberRange.new(math.min(Tune.SEAL_REACH, length) / Tune.SEAL_SPEED) end
	end
	charge.Line = line
	local shed = math.min(length, Tune.SHED_REACH)
	charge.Shed = lichFx.Stand(
		"RayShed",
		Vector3.new(halfWidth * 0.6, 2.4, shed),
		CFrame.lookAt(from + way * (shed / 2), from + way * shed)
	)

	lichFx.Burst("RayMuzzle", Tune.MUZZLE, from, way, lichFx.Sized(halfWidth / Tune.WIDTH_AT))
	lichFx.Flash(from, 1.6, lichFx.VIOLET, 0.6)
	-- The furrow down its middle, laid as its front passes.
	local dressed = math.min(length, Tune.DRESS_REACH)
	lichFx.Prints(
		lichFx.Floor(from + way * 3),
		lichFx.Floor(from + way * dressed),
		Tune.SCORCH,
		0,
		dressed / Tune.FRONT_SPEED
	)

	local onFired = doomRayFx.OnFired
	if onFired then onFired(casterId, from, way, length, halfWidth, far, isWall) end
end

-- Where `casterId`'s ray runs now, as the server says: from `from` (their feet raised to it) along the flat unit
-- `way`, then bending onto the flat unit `farWay`. How far each part runs is this client's own cast along the ways it
-- draws (`measure`), not the server's.
function doomRayFx.Steer(casterId: number, from: Vector3, way: Vector3, farWay: Vector3, _: number, _: number)
	local charge = charges[casterId]
	if not charge or not charge.FiredAt then return end
	charge.ToldFrom = from
	charge.ToldWay, charge.ToldFar = way, farWay
end

-- Whether `casterId`'s charge is still to fire.
function doomRayFx.IsCharging(casterId: number): boolean
	local charge = charges[casterId]
	return charge ~= nil and charge.FiredAt == nil and charge.CancelledAt == nil
end

-- How a streak shades from its head (`along` 0) to its tail (1): its colour, how clear it is, its width.
local function streakShade(along: number): Color3
	if along < 0.3 then return lichFx.HOT:Lerp(lichFx.SOUL, along / 0.3) end
	return lichFx.SOUL:Lerp(lichFx.VIOLET, (along - 0.3) / 0.7)
end

local function streakClear(along: number): number
	if along < 0.6 then return 0.25 * along / 0.6 end
	return 0.25 + 0.75 * (along - 0.6) / 0.4
end

-- A streak's pieces painted head to tail, `width` across at its head: the same share of it for every flight, so
-- once a launch.
local function paintStreak(row: lichFx.TRow, width: number)
	local pieces = #row.Beams
	for index, beam in row.Beams do
		local a, b = (index - 1) / pieces, index / pieces
		beam.Color = ColorSequence.new(streakShade(a), streakShade(b))
		beam.Transparency = NumberSequence.new(streakClear(a), math.min(streakClear(b), 0.98))
		beam.Width0 = width + (Tune.STREAK_TAIL_WIDTH - width) * a ^ 0.8
		beam.Width1 = width + (Tune.STREAK_TAIL_WIDTH - width) * b ^ 0.8
	end
end

-- Where a streak is `t` (0 to 1) of the way through its flight and how fast it goes there (studs per whole flight):
-- in from its ring, whirling round the aim, into the ball's middle. `right` is the aim's flat right.
local function streakAt(charge: TCharge, streak: TStreak, right: Vector3, t: number): (Vector3, Vector3)
	local squash = Tune.STREAK_SQUASH
	local out = streak.Out * (1 - t ^ Tune.STREAK_POWER)
	local outRate = -streak.Out * Tune.STREAK_POWER * t ^ (Tune.STREAK_POWER - 1)
	local bearing = streak.Bearing + Tune.STREAK_TURN * t ^ Tune.STREAK_WHIRL
	local turnRate = Tune.STREAK_TURN * Tune.STREAK_WHIRL * t ^ (Tune.STREAK_WHIRL - 1)
	local cos, sin = math.cos(bearing), math.sin(bearing)
	-- The lower half squashed by a curve that is smooth through the ball's level.
	local up = sin * (1 + squash + (1 - squash) * sin) / 2
	local upRate = (1 + squash + 2 * (1 - squash) * sin) / 2 * cos
	local way = charge.Way
	local round = right * cos + UP * up
	local at = charge.At + round * out + way * (streak.Depth * (1 - t))
	local speed = (UP * upRate - right * sin) * (turnRate * out) + round * outRate - way * streak.Depth
	return at, speed
end

local function stepStreaks(charge: TCharge, progress: number)
	local age = charge.Age
	-- Paced to the shot: one that could not land by then is never launched, so the ring closes as it fires.
	while age >= charge.NextStreakAt and charge.NextStreakAt + Tune.STREAK_FLIGHT <= DoomTune.RAY_AT do
		local born = charge.NextStreakAt
		charge.NextStreakAt += between(Tune.STREAK_EVERY, progress)
		local row = lichFx.TakeRow("Streak", Tune.STREAK_PIECES)
		if not row then break end
		charge.Launched += 1
		paintStreak(row, between(Tune.STREAK_WIDTH, progress))
		for _, beam in row.Beams do
			beam.Enabled = true
		end
		charge.Streaks[#charge.Streaks + 1] = {
			Row = row,
			Born = born,
			Bearing = (charge.Launched * GOLDEN) % 1 * 2 * math.pi,
			Out = between(Tune.STREAK_OUT, (charge.Launched * 0.37) % 1) * (1 + (Tune.STREAK_GROW - 1) * progress),
			Depth = ((charge.Launched * 0.71) % 1 - 0.5) * 2 * Tune.STREAK_DEPTH,
			HasArrived = false,
		}
	end

	local streaks = charge.Streaks
	local pieces = Tune.STREAK_PIECES
	local right = Vector3.new(-charge.Way.Z, 0, charge.Way.X)
	for index = #streaks, 1, -1 do
		local streak = streaks[index]
		local share = (age - streak.Born) / Tune.STREAK_FLIGHT
		if share >= 1 + Tune.STREAK_TAIL then
			lichFx.GiveRow("Streak", streak.Row)
			streaks[index] = streaks[#streaks]
			streaks[#streaks] = nil
			continue
		end
		if share >= 1 and not streak.HasArrived then
			streak.HasArrived = true
			charge.Sip = math.min(charge.Sip + Tune.SIP, Tune.SIP_MOST)
		end
		-- Its ends head to tail along its path, each looking back along it (a Beam leaves its first end along that
		-- one's X axis and arrives at its second along that one's), each piece's bend at an end its speed there times
		-- a third of the flight the piece spans: the curve is the path's own however far it turns.
		local ends, beams = streak.Row.Ends, streak.Row.Beams
		local lastT, lastPace = 0, 0
		for point = 0, pieces do
			local t = math.clamp(share - Tune.STREAK_TAIL * point / pieces, 0, 1)
			local at, speed = streakAt(charge, streak, right, t)
			local pace = speed.Magnitude
			if pace > 1e-4 then
				ends[point + 1].WorldCFrame = CFrame.lookAt(at, at - speed) * X_ALONG_LOOK
			else
				-- At rest (a tail at its birth): its piece has no bend at this end, so its way does not matter.
				ends[point + 1].WorldPosition = at
			end
			if point > 0 then
				local span = (lastT - t) / 3
				local beam = beams[point]
				beam.CurveSize0 = lastPace * span
				beam.CurveSize1 = pace * span
			end
			lastT, lastPace = t, pace
		end
	end
end

-- The ball `size` studs across at the charge's place, its light `brightness` bright and reaching `range` studs.
local function drawBall(charge: TCharge, size: number, brightness: number, range: number)
	local heart, shell = charge.Heart, charge.Shell
	local isShown = size > 0.05
	local clear = if isShown then 0 else 1
	if heart.Transparency ~= clear then
		heart.Transparency = clear
		shell.Transparency = if isShown then 0.4 else 1
	end
	if isShown and math.abs(size - charge.Across) > 0.01 then
		charge.Across = size
		heart.Size = Vector3.one * size
		shell.Size = Vector3.one * size * Tune.SHELL
	end
	local frame = CFrame.new(charge.At)
	heart.CFrame = frame
	shell.CFrame = frame
	charge.Light.Brightness = brightness
	charge.Light.Range = range
end

-- The ball's heart and shell in these colours, written only when they change.
local function tintBall(charge: TCharge, heart: Color3, shell: Color3)
	if charge.Heart.Color ~= heart then charge.Heart.Color = heart end
	if charge.Shell.Color ~= shell then charge.Shell.Color = shell end
end

-- Where the circles stand now: under the Lich, and across the aim ahead of the ball.
local function stepSeals(charge: TCharge, speed: number, dt: number, since: number?)
	local age = charge.Age
	local floor = CFrame.new(charge.Feet + UP * Tune.FLOOR_LIFT)
	local floorFlare = if since then since / (Tune.FLARE * 1.4) else nil
	stepSeal(charge.Floor, floor, age, speed, dt, floorFlare)
	stepSeal(charge.Inner, floor + UP * 0.04, age, speed, dt, floorFlare)
	for index, seal in charge.Aim do
		local frame = across(charge.At + charge.Way * Tune.AIM_AHEAD[index], charge.Way)
		local flare = if since then (since - index * Tune.FLARE_STAGGER) / Tune.FLARE else nil
		stepSeal(seal, frame, age, speed, dt, flare)
	end
end

-- The charge's frame: the circles, the ball filling, the streaks into it, its steps.
local function stepCharge(charge: TCharge, dt: number): boolean
	local age = charge.Age
	local cancelledAt = charge.CancelledAt
	local gone = if cancelledAt then (age - cancelledAt) / Tune.CANCEL else 0
	if gone >= 1 then return false end

	local progress = math.clamp((age - Tune.SEED_AT) / (DoomTune.RAY_AT - Tune.SEED_AT), 0, 1)
	if not cancelledAt then
		if not charge.Floor.OpenedAt and age >= Tune.FLOOR_AT then charge.Floor.OpenedAt = age end
		if not charge.Inner.OpenedAt and age >= Tune.INNER_AT then charge.Inner.OpenedAt = age end
		local nextAt = Tune.NOTCHES[charge.Level + 1]
		if nextAt and age >= nextAt then
			charge.Level += 1
			charge.NotchedAt = age
			charge.Aim[charge.Level].OpenedAt = age
			lichFx.Burst("ChargeNotch", Tune.NOTCH, charge.At, charge.Way)
			local onNotch = doomRayFx.OnNotch
			if onNotch then onNotch(charge.CasterId, charge.At, charge.Level) end
		end
		stepStreaks(charge, progress)
	end

	-- What glows rises smoothly; a step only jolts it.
	local left = 1 - gone
	local pop = Tune.POP * math.exp(-math.max(age - charge.NotchedAt, 0) / Tune.POP_SECONDS * 3)
	local shiver = Tune.SHIVER * progress * math.sin(age * Tune.SHIVER_HZ * 2 * math.pi)
	charge.Sip *= math.exp(-dt / Tune.SIP_SECONDS)
	-- Holding its breath before it fires.
	local hush = if cancelledAt then 0 else smooth((age - (DoomTune.RAY_AT - Tune.HUSH)) / Tune.HUSH)
	local size = if age < Tune.SEED_AT
		then 0
		else (Tune.SEED + (Tune.FULL - Tune.SEED) * smooth(progress))
			* (1 + pop + shiver + charge.Sip)
			* left
			* (1 - Tune.HUSH_SHRINK * hush)
	tintBall(charge, lichFx.PALE:Lerp(Tune.HUSH_HEART, hush), lichFx.DEEP:Lerp(Tune.HUSH_SHELL, hush))
	drawBall(
		charge,
		size,
		Tune.LIGHT * smooth(progress) * left * (1 - Tune.HUSH_DIM * hush),
		8 + (Tune.LIGHT_RANGE - 8) * progress
	)
	stepSeals(
		charge,
		1 + (Tune.SPIN_MORE - 1) * progress * progress,
		dt,
		if cancelledAt then gone * Tune.FLARE else nil
	)

	local rider, floorRider = charge.Rider, charge.FloorRider
	if rider and size > 0 and not cancelledAt then
		rider.Box.CFrame = CFrame.new(charge.At)
		lichFx.Feed(rider, `Glow{math.clamp(charge.Level, 1, 3)}`, Tune.GLOW, dt)
		lichFx.Feed(rider, "Arcs", between(Tune.ARCS, progress), dt)
		lichFx.Feed(rider, "Pixels", between(Tune.SPAT, progress), dt)
	end
	if floorRider and charge.Floor.OpenedAt and not cancelledAt then
		floorRider.Box.CFrame = CFrame.new(charge.Feet + UP * 0.3)
		lichFx.Feed(floorRider, "Runes", between(Tune.RUNES, progress), dt)
		lichFx.Feed(floorRider, "Motes", between(Tune.MOTES, progress), dt)
		lichFx.Feed(floorRider, "Rise", between(Tune.RISE, progress), dt)
	end
	return true
end

-- The floor under the ray as its front reaches `front` studs down it.
local function dress(charge: TCharge, front: number)
	local from, way, half = charge.FiredFrom, charge.FiredWay, charge.HalfWidth
	local side = Vector3.new(-way.Z, 0, way.X)

	while charge.Erupted + Tune.ERUPT_EVERY <= front do
		charge.Erupted += Tune.ERUPT_EVERY
		-- Either side of its middle line in turn, so the floor is thrown up across its whole width.
		local off = (((charge.Erupted / Tune.ERUPT_EVERY) % 3) - 1) * half * 0.6
		lichFx.Burst("RayErupt", Tune.ERUPT, lichFx.Floor(from + way * charge.Erupted + side * off), UP)
	end
	while charge.Waked + Tune.WAKE_EVERY <= front do
		charge.Waked += Tune.WAKE_EVERY
		for sign = -1, 1, 2 do
			local out = side * (sign * half)
			local edge = lichFx.Floor(from + way * charge.Waked + out)
			lichFx.PushSlab(edge, -out, 0.4, 0, 1.2)
			lichFx.Print(edge - out * 0.25, Tune.EDGE_PRINT)
		end
	end
end

-- How much of `angle` (radians) the flat unit `way` lies off the flat unit `want`.
local function angleOff(way: Vector3, want: Vector3): number
	return math.abs(math.atan2(way.Z * want.X - way.X * want.Z, way.X * want.X + way.Z * want.Z))
end

-- The ray follows its Lich: their own steered here by their aim at once, another's onto the server's word.
local function steer(charge: TCharge, dt: number, feet: Vector3?, aim: Vector3?)
	if charge.CasterId == doomRayFx.OwnId and feet and aim then
		charge.Feet = lichFx.Floor(feet)
		charge.Way, charge.Spin = LichCore.RaySteer(charge.Way, charge.Spin, aim, dt)
		local bend = angleOff(charge.FarWay, charge.Way) * (1 - math.exp(-DoomTune.RAY_BEND * dt))
		charge.FarWay = LichCore.TurnFlat(charge.FarWay, charge.Way, bend)
	else
		local follow = 1 - math.exp(-Tune.FOLLOW * dt)
		local told = charge.ToldFrom
		if told then charge.Feet = charge.Feet:Lerp(told - UP * DoomTune.RAY_UP, follow) end
		charge.Way = LichCore.TurnFlat(charge.Way, charge.ToldWay, angleOff(charge.Way, charge.ToldWay) * follow)
		charge.FarWay =
			LichCore.TurnFlat(charge.FarWay, charge.ToldFar, angleOff(charge.FarWay, charge.ToldFar) * follow)
	end
	charge.At = charge.Feet + UP * DoomTune.RAY_UP + charge.Way * DoomTune.BALL_AHEAD
end

-- An end of a ribbon at `at` looking along the flat unit `way` (a Beam bends along its ends' X axes).
local function endAlong(attachment: Attachment, at: Vector3, way: Vector3)
	attachment.WorldCFrame = CFrame.lookAt(at, at + way) * X_ALONG_LOOK
end

-- The floor it sweeps, at random points down it now: squares down its middle, the floor thrown up, chunks at its edges.
local function sweep(charge: TCharge, near: number, far: number, dt: number)
	local from, way, farWay, half = charge.At, charge.Way, charge.FarWay, charge.HalfWidth
	local reach = math.min(near + far, Tune.SWEEP_REACH)
	if reach <= 4 then return end
	local swept = charge.Swept
	for name, rate in SWEEPS do
		local owed = (swept[name] or 0) + rate * dt
		while owed >= 1 do
			owed -= 1
			local t = math.random() * reach / (near + far)
			local point = LichCore.RayPoint(from, way, farWay, near, far, t)
			local ahead = LichCore.RayPoint(from, way, farWay, near, far, math.min(t + 0.01, 1)) - point
			local side = Vector3.new(-ahead.Z, 0, ahead.X)
			side = if side.Magnitude > 1e-3 then side.Unit else Vector3.new(-way.Z, 0, way.X)
			if name == "Prints" then
				lichFx.Print(lichFx.Floor(point), Tune.SCORCH)
			elseif name == "Erupts" then
				lichFx.Burst("RayErupt", Tune.ERUPT, lichFx.Floor(point + side * (math.random() - 0.5) * half), UP)
			else
				local out = side * (if math.random() < 0.5 then -half else half)
				lichFx.PushSlab(lichFx.Floor(point + out), -out, 0.4, 0, 1.2)
			end
		end
		swept[name] = owed
	end
end

-- Where the ray stops as this client draws it: cast along the ways it is drawn on (the server's own cast is along its
-- ways, a beat behind its Lich's aim, and a sweep along a wall put the end studs inside it or short of it), as the
-- server measures (from the feet, its near part RAY_SPLIT of its length). A ray that newly stops on a wall ends hard on
-- it, one that runs out of reach fades into the air.
local function measure(charge: TCharge)
	local start = charge.Feet + UP * DoomTune.RAY_UP
	local nearMost = DoomTune.RAY_LENGTH * DoomTune.RAY_SPLIT
	local wall, near = lichFx.Sight(start, charge.Way * nearMost)
	local farWall, far = nil, 0
	if not wall then
		farWall, far = lichFx.Sight(start + charge.Way * near, charge.FarWay * (DoomTune.RAY_LENGTH - near))
	end
	charge.Near, charge.FarLength = near, far
	local isWall = wall ~= nil or farWall ~= nil
	if isWall == charge.IsWall then return end
	charge.IsWall = isWall
	for name, row in charge.Rows do
		row.Beams[2].Transparency = runClear(Tune.CLEARS[name], isWall)
	end
end

-- A frame at `at` whose +Y is the unit `up`, its turn about it any.
local function upAlong(at: Vector3, up: Vector3): CFrame
	local side = up:Cross(if math.abs(up.Y) < 0.95 then UP else Vector3.xAxis).Unit
	return CFrame.fromMatrix(at, side, up)
end

-- Off a wall (or out of light): its light out, and the next wall it touches lands again.
local function quench(charge: TCharge)
	charge.HitAt = nil
	local light = charge.HitLight
	if light and light.Enabled then light.Enabled = false end
end

-- The ray burning into the wall it stops on at `finish` (arriving along the flat unit `endWay`): it lands on it, burns
-- it, writes its scorch along the way its end is swept, tears it up and lights it.
local function burnWall(charge: TCharge, finish: Vector3, endWay: Vector3, since: number, dt: number)
	local found = lichFx.Sight(finish - endWay * Tune.HIT_PROBE, endWay * (Tune.HIT_PROBE * 2))
	local at = if found then found.Position else finish
	local normal = if found then found.Normal else -endWay
	local flatOut = Vector3.new(normal.X, 0, normal.Z)
	flatOut = if flatOut.Magnitude > 0.2 then flatOut.Unit else -endWay
	local frame = upAlong(at + normal * 0.3, normal)

	local hit = charge.Hit
	if not hit then
		hit = lichFx.Stand("RayHit", Vector3.one, frame)
		charge.Hit = hit
		if hit then
			local light = Instance.new("PointLight")
			light.Color = lichFx.VIOLET
			light.Shadows = false
			light.Range = Tune.HIT_LIGHT_RANGE
			light.Brightness = Tune.HIT_LIGHT
			light.Parent = hit.Box
			charge.HitLight = light
		end
	end

	-- Its first touch on a wall, or a sweep onto another, lands as a blast.
	local last = charge.HitAt
	local jumped = last == nil or (at - last).Magnitude > Tune.LAND_JUMP
	if jumped and since - charge.LandedAt >= Tune.LAND_SECONDS then
		charge.LandedAt = since
		lichFx.Burst("RayLand", Tune.LAND, at + normal * 0.4, normal, nil, true)
		lichFx.Bricks(lichFx.Floor(at + flatOut * 2), Tune.HIT_BRICKS, flatOut, 70)
		lichFx.Flash(at + normal * 3, 1.5, lichFx.VIOLET, 0.5)
	end

	-- The scorch along the way its end moved (a jump is marked once, where it lands).
	local isBridged = last ~= nil and not jumped
	local moved = if last and isBridged then (at - last).Magnitude else 0
	charge.ScorchOwed += math.max(moved / Tune.SCORCH_STEP, Tune.SCORCH_RATE * dt)
	local owed = math.floor(charge.ScorchOwed)
	charge.ScorchOwed -= owed
	local count = if isBridged then math.min(owed, Tune.SCORCH_FRAME) else math.min(owed, 1)
	for index = 1, count do
		local point = if last and isBridged then last:Lerp(at, index / count) else at
		lichFx.Burst("RayMark", Tune.MARK, point + normal * 0.15, normal, nil, true)
	end
	charge.HitAt = at

	if hit then
		hit.Box.CFrame = frame
		for layer, rate in Tune.HIT do
			lichFx.Feed(hit, layer, rate, dt, true)
		end
		if since >= charge.Pulsed then
			charge.Pulsed = since + Tune.PULSE_EVERY
			-- One, whatever the frame's length (a hair over, or a rounding leaves it owed).
			lichFx.Feed(hit, "Pulse", 1.01 / dt, dt, true)
		end
	end
	local light = charge.HitLight
	if light then
		if not light.Enabled then light.Enabled = true end
		light.Brightness = Tune.HIT_LIGHT * (1 + Tune.FLICKER * (math.random() * 2 - 1))
	end

	-- The wall torn up: its bricks thrown off it, and the floor at its foot thrown up.
	if since >= charge.Bricked then
		charge.Bricked = since + Tune.BRICK_EVERY
		lichFx.Bricks(lichFx.Floor(at + flatOut * 1.5), Tune.BRICKS, flatOut, 80)
	end
	if since >= charge.FootAt then
		charge.FootAt = since + Tune.FOOT_EVERY
		local aside = Vector3.new(-flatOut.Z, 0, flatOut.X) * ((math.random() - 0.5) * charge.HalfWidth)
		lichFx.Burst("RayErupt", Tune.ERUPT, lichFx.Floor(at + flatOut * 2.5 + aside), UP, nil, true)
	end
end

-- The ray's frame, `since` seconds after it was fired. False once it is gone.
local function stepRay(charge: TCharge, since: number, dt: number, eye: Vector3, feet: Vector3?, aim: Vector3?): boolean
	if since >= DoomTune.RAY_SECONDS then
		if not charge.HasEnded then
			charge.HasEnded = true
			lichFx.Burst("RayEnd", Tune.OUT, charge.At, UP)
			local onOut = doomRayFx.OnOut
			if onOut then onOut(charge.CasterId, charge.At) end
		end
		return false
	end

	steer(charge, dt, feet, aim)
	local from, way, farWay = charge.At, charge.Way, charge.FarWay
	-- Its two parts, from the ball (measured from the feet, as the server does), shot out over SHOOT.
	measure(charge)
	local nearAll = math.max(charge.Near - DoomTune.BALL_AHEAD, 1)
	local farAll = charge.FarLength
	local shown = (nearAll + farAll) * math.clamp(since / Tune.SHOOT, 0.05, 1)
	local near = math.min(shown, nearAll)
	local far = math.max(shown - nearAll, 0)
	local finish = from + way * near + farWay * far
	local endWay = if far > 0.5 then farWay else way
	charge.Far = finish

	local scale = charge.HalfWidth / Tune.WIDTH_AT
	local left = math.clamp((DoomTune.RAY_SECONDS - since) / Tune.COLLAPSE, 0, 1)
	local overshoot = 1 + Tune.OVERSHOOT * math.exp(-since * Tune.SETTLE)
	local throb = 1
		+ Tune.THROB.X * math.sin(2 * math.pi * Tune.THROB_HZ.X * since)
		+ Tune.THROB.Y * math.sin(2 * math.pi * Tune.THROB_HZ.Y * since + 1.7)

	-- Toward the eye from the ray, for the layers that must stand in front of the body.
	local along = math.clamp((eye - from):Dot(way), 0, near)
	local toEye = eye - (from + way * along)
	local lift = if toEye.Magnitude > 1e-3 then toEye.Unit else UP
	local neckLength = math.min(Tune.NECK_REACH, near * 0.5)
	local neckEnd = from + way * neckLength
	-- The run from the neck's end bends from the near way onto the far one: a third of each leg at each end makes the
	-- Beam that curve (LichCore.RayPoint's).
	local curve0 = (near - neckLength) * 2 / 3
	local curve1 = far * 2 / 3
	for name, row in charge.Rows do
		local neck, run = row.Beams[1], row.Beams[2]
		local width = Tune.WIDTHS[name] * scale * overshoot * throb * left ^ Tune.GOES[name]
		local isShown = width > 0.02
		if neck.Enabled ~= isShown then
			neck.Enabled = isShown
			run.Enabled = isShown
		end
		if not isShown then continue end
		local raised = lift * (Tune.LIFTS[name] * scale)
		endAlong(row.Ends[1], from + raised, way)
		endAlong(row.Ends[2], neckEnd + raised, way)
		endAlong(row.Ends[3], finish + raised, endWay)
		run.CurveSize0 = curve0
		run.CurveSize1 = curve1
		neck.Width0 = width * Tune.NECK
		neck.Width1 = width
		run.Width0 = width
		run.Width1 = width
	end

	dress(charge, math.min(since * Tune.FRONT_SPEED, charge.Length, Tune.DRESS_REACH))
	if since >= Tune.SHOOT and left >= 1 then sweep(charge, near, far, dt) end
	stepSeals(charge, Tune.SPIN_MORE, dt, since)
	-- The ball is the ray's mouth: blown fat and white-hot the frame it fires, then smaller than it was (it stands
	-- between its Lich's eye and where the ray lands), burning down with it.
	tintBall(charge, lichFx.HOT:Lerp(lichFx.PALE, math.clamp(since / Tune.SHOT_WHITE, 0, 1)), lichFx.DEEP)
	drawBall(
		charge,
		Tune.FULL * (Tune.MOUTH + (1.5 - Tune.MOUTH) * math.exp(-since * Tune.SETTLE)) * left,
		Tune.LIGHT + (Tune.LIGHT_FIRED - Tune.LIGHT) * math.exp(-since * 5) * left,
		Tune.LIGHT_RANGE
	)

	local onBurning = doomRayFx.OnBurning
	if onBurning and since - charge.BurnedAt >= Tune.BURN_EVERY and left >= 1 then
		charge.BurnedAt = since
		for index = 1, Tune.BURN_POINTS do
			onBurning(
				charge.CasterId,
				LichCore.RayPoint(from, way, farWay, near, far, index / Tune.BURN_POINTS) - UP * DoomTune.RAY_UP,
				charge.HalfWidth
			)
		end
	end

	if left < 1 then
		quench(charge)
		return true
	end
	local line, shed = charge.Line, charge.Shed
	if line then line.Box.CFrame = across(from, way) end
	if shed then
		local reach = math.min(near, Tune.SHED_REACH)
		shed.Box.CFrame = CFrame.lookAt(from + way * (reach / 2), from + way * reach)
	end
	local untilOut = DoomTune.RAY_SECONDS - Tune.COLLAPSE - since
	if line and untilOut > Tune.RING_REACH / Tune.RING_SPEED * 0.7 then
		lichFx.Feed(line, "Rings", Tune.RINGS, dt)
		lichFx.Feed(line, "Seals", Tune.SEALS, dt)
	end
	if shed then lichFx.Feed(shed, "Shed", Tune.SHED, dt, true) end
	local rider = charge.Rider
	if rider then
		rider.Box.CFrame = CFrame.new(from)
		lichFx.Feed(rider, "Glow3", Tune.GLOW, dt)
		lichFx.Feed(rider, "Arcs", Tune.ARCS.Y, dt)
	end
	if charge.IsWall and since >= Tune.SHOOT then
		burnWall(charge, finish, endWay, since, dt)
	else
		quench(charge)
	end
	return true
end

-- `dt`: the match's seconds since the last frame. `standOf`: where a Lich's feet are now and the flat way they aim,
-- nil for one this client does not draw (their charge stays where it was).
function doomRayFx.Step(dt: number, standOf: (casterId: number) -> (Vector3?, Vector3?))
	local eye = Workspace.CurrentCamera.CFrame.Position
	for casterId, charge in charges do
		charge.Age += dt
		local firedAt = charge.FiredAt
		local isAlive: boolean
		if firedAt then
			local feet, way = standOf(casterId)
			isAlive = stepRay(charge, charge.Age - firedAt, dt, eye, feet, way)
		else
			-- The ball rides before its Lich, on their aim, until it is fired.
			local feet, way = standOf(casterId)
			if feet and way then
				charge.Feet = lichFx.Floor(feet)
				charge.Way = way
				charge.At = charge.Feet + UP * DoomTune.RAY_UP + way * DoomTune.BALL_AHEAD
			end
			isAlive = stepCharge(charge, dt)
		end
		if isAlive then continue end
		charges[casterId] = nil
		release(charge)
	end
end

return doomRayFx
