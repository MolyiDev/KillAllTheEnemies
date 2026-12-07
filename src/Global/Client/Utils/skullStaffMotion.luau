-- The Skull Staff's motion in code, sampled each frame (Animations.md 15: every path blends, nothing snaps): carried in
-- the right hand on its grip, standing beside the body with its foot just over the floor, its skull looking ahead over
-- the crowd. A cast rears the skull back a beat and lunges it at the crowd as the jaw snaps open and the skulls burst out
-- (SkullStaffCore RELEASE), then eases home. The Death's Head raises the staff high, the jaw gaping while the giant skull
-- grows in it (HEAD_RELEASE), then thrusts it down the aim and lets it go. A motion is keys the palm is sent along, and
-- the palm rides a stiff spring after them, so a cast caught by the next turns into it instead of jumping. Pure: it owns
-- no instance, so the game's body, the viewmodel and a preview pose the same numbers.
--
-- Spaces: torso space is the torso's CFrame on the aim's yaw (-Z ahead, +X right, +Y up), its middle the origin. The
-- held frame sits on the palm: -Z along the shaft to the skull, +X out of the skull's back (its holder's side), so the
-- skull's face looks along -X.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SkullStaffCore = require(ReplicatedStorage.GlobalShared.Core.SkullStaffCore)

local skullStaffMotion = {}

local SkullTune = SkullStaffCore.Tune

local Tune = table.freeze({
	-- At rest (GunSources/SkullStaff/hold/pose.py's REST): the palm out at the hip so the staff stands beside the body,
	-- its foot just over the floor, nearly upright, the skull's back turned at its holder; swaying this many studs at
	-- this rate.
	REST_HAND = Vector3.new(1.4, -0.55, -0.8),
	REST_HEAD = Vector3.new(0.04, 1, -0.12),
	REST_FACE = Vector3.new(-0.05, 0.12, 0.99),
	SWAY = 0.04,
	SWAY_RATE = 0.4,
	-- The palm's spring (rate, radians a second; damping ratio) and how fast the staff turns after its keys (a share a
	-- second, exponential): a nine stud staff swung on a softer spring than the Lightning Staff's, so it has weight.
	HAND_RATE = 28,
	HAND_DAMPING = 0.78,
	TURN_RATE = 22,
	-- A cast's keys are laid out for a cast every CAST_SECONDS; a faster staff (a Fire Rate card) plays them faster.
	CAST_SECONDS = 0.5,
	-- First person: the staff stands up from under the bottom right of the view, the skull out at the right a third of
	-- the way to the edge at the crosshair's height (nearer the middle it stood over the crowd), its back to the eye
	-- (the charge on its spine in view), 6 studs out (the hold's Reach: a posed copy is
	-- drawn at full size, so it is kept small by distance). Third person's motion is laid on it as moves off the rest:
	-- FIRST_PERSON_MOVE of each stud the palm goes (less up, or the raise takes the skull out of the top of the view).
	FIRST_PERSON_HAND = Vector3.new(2.7, -4.3, -5.4),
	FIRST_PERSON_HEAD = Vector3.new(0.02, 1, -0.28),
	FIRST_PERSON_FACE = Vector3.new(0.12, 0.2, 1),
	FIRST_PERSON_MOVE = Vector3.new(1, 0.55, 1),
})

export type TMotionKind = "Cast" | "Head"

-- One key of a motion: when (seconds from its start, a cast's at CAST_SECONDS a cast), where the palm is sent, where
-- the skull points and where its back looks (torso space, not unit).
type TKey = { At: number, Hand: Vector3, Head: Vector3, Face: Vector3 }
-- One key of the jaw: when, and how far open (0 shut, 1 its whole 30 degrees).
type TJawKey = { At: number, Open: number }

local MOTIONS: { [TMotionKind]: { TKey } } = table.freeze({
	-- Reared back a beat, then lunged at the crowd as the jaw opens, held, and home.
	Cast = {
		{
			At = 0.07,
			Hand = Vector3.new(1.42, -0.45, -0.6),
			Head = Vector3.new(0.03, 1, 0.2),
			Face = Vector3.new(-0.04, -0.2, 0.98),
		},
		{
			At = 0.15,
			Hand = Vector3.new(1.45, -0.32, -1.55),
			Head = Vector3.new(0.02, 1, -0.3),
			Face = Vector3.new(-0.04, 0.3, 0.95),
		},
		{
			At = 0.24,
			Hand = Vector3.new(1.45, -0.36, -1.45),
			Head = Vector3.new(0.02, 1, -0.24),
			Face = Vector3.new(-0.04, 0.24, 0.97),
		},
		{ At = 0.5, Hand = Tune.REST_HAND, Head = Tune.REST_HEAD, Face = Tune.REST_FACE },
	},
	-- Raised high, the skull reared back while the giant one grows in its jaws, a tremble as it fills, then thrust down
	-- the aim as it is let go (HEAD_RELEASE), held, and home.
	Head = {
		{
			At = 0.2,
			Hand = Vector3.new(1.25, 0.55, -0.75),
			Head = Vector3.new(0.04, 1, 0.3),
			Face = Vector3.new(-0.04, -0.3, 0.95),
		},
		{
			At = 0.42,
			Hand = Vector3.new(1.22, 0.68, -0.7),
			Head = Vector3.new(0.03, 1, 0.36),
			Face = Vector3.new(-0.04, -0.36, 0.93),
		},
		{
			At = SkullTune.HEAD_RELEASE - 0.02,
			Hand = Vector3.new(1.3, 0.25, -1.2),
			Head = Vector3.new(0.03, 1, 0.05),
			Face = Vector3.new(-0.04, -0.05, 1),
		},
		{
			At = SkullTune.HEAD_RELEASE + 0.08,
			Hand = Vector3.new(1.48, -0.3, -1.95),
			Head = Vector3.new(0.02, 1, -0.42),
			Face = Vector3.new(-0.04, 0.42, 0.91),
		},
		{
			At = 0.9,
			Hand = Vector3.new(1.46, -0.38, -1.75),
			Head = Vector3.new(0.02, 1, -0.3),
			Face = Vector3.new(-0.04, 0.3, 0.95),
		},
		{ At = 1.4, Hand = Tune.REST_HAND, Head = Tune.REST_HEAD, Face = Tune.REST_FACE },
	},
})

local JAWS: { [TMotionKind]: { TJawKey } } = table.freeze({
	-- Wide by the release, held a breath, snapped shut, a bounce and shut.
	Cast = {
		{ At = 0.03, Open = 0 },
		{ At = SkullTune.RELEASE - 0.02, Open = 1 },
		{ At = SkullTune.RELEASE + 0.05, Open = 1 },
		{ At = SkullTune.RELEASE + 0.1, Open = 0 },
		{ At = SkullTune.RELEASE + 0.15, Open = 0.3 },
		{ At = SkullTune.RELEASE + 0.21, Open = 0 },
	},
	-- Gaping as the giant skull grows in it, wider as it fills, let go and snapped shut on it.
	Head = {
		{ At = 0.06, Open = 0 },
		{ At = 0.22, Open = 0.85 },
		{ At = SkullTune.HEAD_RELEASE - 0.04, Open = 1 },
		{ At = SkullTune.HEAD_RELEASE + 0.06, Open = 1 },
		{ At = SkullTune.HEAD_RELEASE + 0.13, Open = 0 },
		{ At = SkullTune.HEAD_RELEASE + 0.2, Open = 0.35 },
		{ At = SkullTune.HEAD_RELEASE + 0.28, Open = 0 },
	},
})

export type TState = {
	Clock: number,
	-- The motion playing (nil at rest), when it began, how fast its keys play, and the keys it started from.
	Kind: TMotionKind?,
	StartAt: number,
	Pace: number,
	FromHand: Vector3,
	FromHead: Vector3,
	FromFace: Vector3,
	-- The palm where its spring has it, its speed, and the staff's directions (unit).
	Hand: Vector3,
	HandSpeed: Vector3,
	Head: Vector3,
	Face: Vector3,
	-- How far the jaw is open (0 to 1).
	Jaw: number,
}

function skullStaffMotion.New(): TState
	return {
		Clock = 0,
		Kind = nil,
		StartAt = -math.huge,
		Pace = 1,
		FromHand = Tune.REST_HAND,
		FromHead = Tune.REST_HEAD.Unit,
		FromFace = Tune.REST_FACE.Unit,
		Hand = Tune.REST_HAND,
		HandSpeed = Vector3.zero,
		Head = Tune.REST_HEAD.Unit,
		Face = Tune.REST_FACE.Unit,
		Jaw = 0,
	}
end

local function start(state: TState, kind: TMotionKind, pace: number)
	state.Kind = kind
	state.StartAt = state.Clock
	state.Pace = pace
	state.FromHand = state.Hand
	state.FromHead = state.Head
	state.FromFace = state.Face
end

-- A cast begins. `interval` is the seconds until the next may come (the gun's FireInterval over its rate), so a faster
-- staff plays its keys faster; the jaw and the release keep their beat (the skulls leave on SkullStaffCore's clock).
function skullStaffMotion.Cast(state: TState, interval: number)
	start(state, "Cast", math.max(Tune.CAST_SECONDS / math.max(interval, 0.05), 1))
end

-- The Death's Head begins: raised, gaping, and thrust on its release.
function skullStaffMotion.Head(state: TState)
	start(state, "Head", 1)
end

local function smooth(x: number): number
	return x * x * (3 - 2 * x)
end

-- Where the motion sends the palm and the staff now: (palm, head, face), torso space.
local function target(state: TState): (Vector3, Vector3, Vector3)
	local kind = state.Kind
	local sway = Vector3.new(
		math.sin(state.Clock * Tune.SWAY_RATE * 2 * math.pi) * Tune.SWAY,
		math.sin(state.Clock * Tune.SWAY_RATE * 1.3 * 2 * math.pi) * Tune.SWAY * 0.5,
		0
	)
	if not kind then return Tune.REST_HAND + sway, Tune.REST_HEAD, Tune.REST_FACE end

	local keys = MOTIONS[kind :: TMotionKind]
	local at = (state.Clock - state.StartAt) * state.Pace
	local fromAt, hand, head, face = 0, state.FromHand, state.FromHead, state.FromFace
	for _, key in keys do
		if at < key.At then
			local share = smooth((at - fromAt) / (key.At - fromAt))
			local trembling = Vector3.zero
			-- The Death's Head's skull fills the jaws: the staff trembles with it.
			if kind == "Head" and at > 0.2 and at < SkullTune.HEAD_RELEASE then
				local shiver = math.sin(state.Clock * 71) * 0.025 + math.sin(state.Clock * 43) * 0.02
				trembling = Vector3.new(shiver, shiver * 0.5, -shiver)
			end
			return hand:Lerp(key.Hand, share) + trembling, head:Lerp(key.Head, share), face:Lerp(key.Face, share)
		end
		fromAt, hand, head, face = key.At, key.Hand, key.Head, key.Face
	end

	state.Kind = nil
	return Tune.REST_HAND + sway, Tune.REST_HEAD, Tune.REST_FACE
end

-- How far the jaw is open for the motion playing, on its own seconds (never sped up: the skulls leave on SkullStaffCore's
-- clock).
local function jawOf(state: TState): number
	local kind = state.Kind
	if not kind then return 0 end
	local at = state.Clock - state.StartAt
	local fromAt, open = 0, 0
	for _, key in JAWS[kind :: TMotionKind] do
		if at < key.At then return open + (key.Open - open) * smooth((at - fromAt) / (key.At - fromAt)) end
		fromAt, open = key.At, key.Open
	end
	return open
end

-- `from` turned toward `to` (both unit) by `share`, through their plane.
local function turnToward(from: Vector3, to: Vector3, share: number): Vector3
	local mixed = from:Lerp(to, share)
	return if mixed.Magnitude > 1e-4 then mixed.Unit else to
end

function skullStaffMotion.Step(state: TState, dt: number)
	state.Clock += dt
	state.Jaw = jawOf(state)
	local hand, head, face = target(state)

	-- The palm's spring, stepped finely so a long frame never flies off.
	local steps = math.max(math.ceil(dt / (1 / 240)), 1)
	local h = dt / steps
	local rate = Tune.HAND_RATE
	for _ = 1, steps do
		state.HandSpeed += ((hand - state.Hand) * rate * rate - state.HandSpeed * 2 * Tune.HAND_DAMPING * rate) * h
		state.Hand += state.HandSpeed * h
	end

	local share = 1 - math.exp(-Tune.TURN_RATE * dt)
	state.Head = turnToward(state.Head, head.Unit, share)
	state.Face = turnToward(state.Face, face.Unit, share)
end

-- A held frame on `hand`: -Z along `head`, +X out of `face` square to it.
local function frameOf(hand: Vector3, head: Vector3, face: Vector3): CFrame
	local z = -head.Unit
	local side = face - z * face:Dot(z)
	local x = if side.Magnitude > 1e-3 then side.Unit else z:Cross(Vector3.yAxis).Unit
	return CFrame.fromMatrix(hand, x, z:Cross(x), z)
end

local REST_FRAME = frameOf(Tune.REST_HAND, Tune.REST_HEAD, Tune.REST_FACE)
local FIRST_PERSON_REST = frameOf(Tune.FIRST_PERSON_HAND, Tune.FIRST_PERSON_HEAD, Tune.FIRST_PERSON_FACE)

-- The held frame (torso space): on the palm, -Z to the skull, +X out of its back.
function skullStaffMotion.Held(state: TState): CFrame
	return frameOf(state.Hand, state.Head, state.Face)
end

-- The held frame as first person draws it (view space): its rest's, moved and turned as third person's is off its own.
function skullStaffMotion.HeldFirstPerson(state: TState): CFrame
	local held = skullStaffMotion.Held(state)
	-- Torso space and the view's share their axes (-Z ahead, +Y up), so a move off the rest is the same move in both.
	local moved = Tune.FIRST_PERSON_HAND + (held.Position - Tune.REST_HAND) * Tune.FIRST_PERSON_MOVE
	return CFrame.new(moved) * FIRST_PERSON_REST.Rotation * REST_FRAME.Rotation:Inverse() * held.Rotation
end

return skullStaffMotion
