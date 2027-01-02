-- Dragon's Hoard's moving parts (make_dragon_hoard.py's groups): a small chest that FLIES beside its wearer's left shoulder. Its own
-- wing beats carry it: each downstroke pushes it up and between two it sinks, so it is never on a line. It trails its wearer on
-- loose springs as the Phylactery does, beats quicker to catch up, and while they run it beats twice and dives with its wings
-- folded, over and over. The ember hangs off its lid as a pendulum, the coins hop in it, the lid lies on what is inside: a coin
-- going in clinks it, and near full it rattles by itself. Its burst: it sinks with folded wings and holds its breath (Gather), is
-- thrown open on one great beat, kicks at each coin that leaves, and drops shut with a bounce.
-- What the trick drives (EquipmentTricksController's Hoard) is a target here, eased or sprung to, never set in one frame; every
-- turn stays inside attach.json's limits.
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)
local springStep = require(script.Parent.Parent.Parent.Utils.springStep)

local RAD = math.pi / 180
local TAU = 2 * math.pi

local Tune = table.freeze({
	-- How it trails its wearer: where they are on one spring, which way they face on another, at its own distance (Phylactery's).
	FOLLOW = 6.5,
	FOLLOW_DAMPING = 0.6,
	LAG = 1.7,
	LEAN = 0.24,
	LEAN_MOST = 20 * RAD,
	SNAP = 12,
	SWING_FOLLOW = 7,
	SWING_DAMPING = 0.68,
	SWING_MOST = 95 * RAD,
	BANK = 0.07,
	-- It weighs this (studs a second squared); its wings hold it up over a whole beat, all in the downstroke (this share of it), and a
	-- spring keeps it at its height.
	WEIGHT = 15,
	DOWNSTROKE = 0.42,
	HEIGHT_SPRING = 4.2,
	HEIGHT_DAMPING = 0.42,
	-- Beats a second: at ease, and this many more as it is left behind (studs of lag for all of it).
	BEATS = 1.5,
	BEATS_MORE = 1.7,
	BEATS_LAG = 1.1,
	-- Its wearer at a run (studs a second): after RUN_BEATS beats it dives, DIVE seconds with its wings folded, nose down, sinking.
	RUN = 9,
	RUN_BEATS = 2,
	DIVE = 0.5,
	DIVE_PITCH = 17 * RAD,
	DIVE_SINK = -0.45,
	-- The wings go where their beat says on this spring, so a beat, a dive and a gathering run into each other.
	WING_SPRING = 34,
	WING_DAMPING = 0.8,
	-- The chest rocks with its beats, and turns a little by itself.
	ROCK = 5 * RAD,
	TURN = 7 * RAD,
	TURN_HZ = 0.16,
	-- The lid: how far it stands open on the coins by the fill, wide open, and never past MOST (degrees). Opening it is thrown up on
	-- a spring; shut, it falls and bounces off its seat with this share of its speed. A coin in knocks it by CLINK (degrees a second).
	AJAR = table.freeze({ 0, 9, 17, 25 }) :: { number },
	OPEN = 110,
	-- How the model itself is built (make_dragon_hoard.py's `rest`): its lid this far open on a full chest, the ember this far off it.
	LID_REST = 25,
	LOCK_REST = 15,
	MOST = 119,
	LID_SPRING = 21,
	LID_DAMPING = 0.34,
	LID_FALL = 1500,
	LID_SEAT = 0.34,
	LID_CLINK = 150,
	-- Near full it rattles by itself: from this fill, each so many seconds (at first, and full), this hard.
	RATTLE_FROM = 0.55,
	RATTLE_SLOW = 0.5,
	RATTLE_FAST = 0.075,
	RATTLE = NumberRange.new(45, 130),
	-- The ember's cage swings off the lid: a pendulum, pushed by how the chest is carried and by the lid's own jumps.
	LOCK_SPRING = 10,
	LOCK_DAMPING = 0.16,
	LOCK_PUSH = 0.35,
	LOCK_LID = 0.12,
	-- The coins hop in it (studs), each heap a little later than the one under it; a heap grows in over a moment.
	HOP = 1.5,
	HOP_SPRING = 24,
	HOP_DAMPING = 0.3,
	HOP_MOST = 0.09,
	GROW = 13,
	-- It dips as a coin goes in; it sinks and holds its breath before the burst; the burst's own kick down; each coin's kick.
	DIP = 1.5,
	GATHER_SINK = -0.75,
	GATHER_SHIVER = 0.03,
	RECOIL = 8.5,
	RECOIL_ROCK = 3.4,
	-- Over a crowd it goes up as far as it is told, at its ease (a spring this slow).
	RISE_SPRING = 3.6,
	RISE_DAMPING = 0.9,
	THROW_KICK = 0.7,
	OPEN_RISE = 0.9,
	FILL_EASE = 7,
	COOL = 1.6,
	-- Out of play it is full, and no hotter than this.
	CALM_HEAT = 0.5,
	MAX_DT = 1 / 20,
})

-- A beat of the wings by its share: the arm down (degrees), its tip back, its turn round, the fan and the leading finger (all of
-- the left; make_dragon_hoard.py's WINGS). Open on the way down, folded in on the way up.
type TWing = { number }
local BEAT = table.freeze({
	{ 0, -12, 4, 0, 6, 10 },
	{ 0.2, 26, 0, 6, 6, 10 },
	{ 0.42, 66, -4, 10, 2, 4 },
	{ 0.56, 58, 0, 4, -14, -26 },
	{ 0.72, 30, 6, -4, -22, -40 },
	{ 0.88, 0, 6, -2, -10, -18 },
	{ 1, -12, 4, 0, 6, 10 },
}) :: { { number } }
local FOLDED = table.freeze({ -2, 8, -6, -36, -72 }) :: TWing
-- Held wide a moment as it is thrown open.
local SPREAD = table.freeze({ -14, 4, 0, 6, 10 }) :: TWing

-- How hot it burns by its fill: the strength and tint of what glows in it: gold, orange, white-hot (the maker's own).
local HEATS = table.freeze({
	{ At = 0, Strength = 0, Tint = Color3.fromRGB(255, 236, 205) },
	{ At = 0.3, Strength = 0.6, Tint = Color3.fromRGB(255, 226, 180) },
	{ At = 0.7, Strength = 1.6, Tint = Color3.fromRGB(255, 160, 80) },
	{ At = 0.9, Strength = 4, Tint = Color3.fromRGB(255, 196, 130) },
	{ At = 1, Strength = 8, Tint = Color3.fromRGB(255, 235, 215) },
}) :: { { At: number, Strength: number, Tint: Color3 } }
local HEAT_STEPS = 24
-- The share of a beat its sound starts at: loudest 0.05 s on, as the stroke is at its fastest (about 0.2 of it).
local FLAP_AT = 0.07

type TPart = { Piece: equipmentPieces.TPiece, Pivot: CFrame, Unpivot: CFrame, About: Vector3 }
type THeap = { Part: TPart, Hop: number, HopVelocity: number, Shown: number, IsHidden: boolean }

export type TRig = {
	Root: BasePart,
	Spot: CFrame,
	Parts: { [string]: TPart },
	Heaps: { THeap },
	Middle: Vector3,
	-- In the chest's own space: the gap under the lid, and the open mouth.
	Gap: Vector3,
	Mouth: Vector3,
	Frame: CFrame,
	Floated: Vector3?,
	FloatVelocity: Vector3,
	Swung: number?,
	SwingVelocity: number,
	LastCenter: Vector3?,
	Speed: number,
	LastMiddle: Vector3?,
	LastVelocity: Vector3,
	Push: Vector3,
	Phase: number,
	Height: number,
	HeightVelocity: number,
	-- How far it is raised over what stands round it, and is told to be.
	Rise: number,
	RiseVelocity: number,
	RiseTo: number,
	Beat: number,
	Beats: number,
	DiveLeft: number,
	Pitch: number,
	PitchVelocity: number,
	Wing: TWing,
	WingVelocity: TWing,
	Fill: number,
	-- Out of play (the lobby, a screen): full, no rattle, its light low.
	IsCalm: boolean,
	Shown: number,
	Heat: number,
	HeatStep: number,
	Flare: number,
	IsGathering: boolean,
	IsOpen: boolean,
	SpreadLeft: number,
	Lid: number,
	LidVelocity: number,
	RattleAt: number,
	Lock: number,
	LockVelocity: number,
	-- The beats of its wings so far (the trick plays them).
	Flaps: number,
}

local DragonHoard = {}

local function partOf(piece: equipmentPieces.TPiece, pivot: Attachment): TPart
	local at = piece.Attachment.CFrame:Inverse() * pivot.CFrame
	return { Piece = piece, Pivot = at, Unpivot = at:Inverse(), About = pivot.Position }
end

-- Its parts among `pieces` (one piece's), or nil when they are not it.
function DragonHoard.Rig(pieces: { equipmentPieces.TPiece }): TRig?
	local parts: { [string]: TPart } = {}
	for _, piece in pieces do
		local pivot = piece.Pivot
		if not pivot then continue end
		-- (a group's name with or without its spaces)
		parts[(string.gsub(piece.Accessory.Name, " ", ""))] = partOf(piece, pivot)
	end
	local body = parts.Body
	if not body or not parts.Lid or not parts.WingL or not parts.WingR then return nil end
	local weld = body.Piece.Weld
	local model = if weld and weld.Part0 then weld.Part0.Parent else nil
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	if not weld or not root or not root:IsA("BasePart") then return nil end
	for _, part in parts do
		local held = part.Piece.Weld
		if held then held.Part0 = root end
	end
	local heaps = {}
	for index = 1, 3 do
		local part = parts[`Coins{index}`]
		if part then table.insert(heaps, { Part = part, Hop = 0, HopVelocity = 0, Shown = 0, IsHidden = false }) end
	end
	local seam = body.Pivot.Position
	return {
		Root = root,
		Spot = weld.C0,
		Parts = parts,
		Heaps = heaps,
		Middle = seam,
		Gap = seam + Vector3.new(0, 0.12, -0.42),
		Mouth = seam + Vector3.new(0, 0.2, -0.06),
		Frame = CFrame.identity,
		Floated = nil,
		FloatVelocity = Vector3.zero,
		Swung = nil,
		SwingVelocity = 0,
		LastCenter = nil,
		Speed = 0,
		LastMiddle = nil,
		LastVelocity = Vector3.zero,
		Push = Vector3.zero,
		Phase = math.random() * 100,
		Height = 0,
		HeightVelocity = 0,
		Rise = 0,
		RiseVelocity = 0,
		RiseTo = 0,
		Beat = math.random(),
		Beats = 0,
		DiveLeft = 0,
		Pitch = 0,
		PitchVelocity = 0,
		Wing = { -12, 4, 0, 6, 10 },
		WingVelocity = { 0, 0, 0, 0, 0 },
		Fill = 1,
		IsCalm = true,
		Shown = 1,
		Heat = 0.3,
		HeatStep = -1,
		Flare = 0,
		IsGathering = false,
		IsOpen = false,
		SpreadLeft = 0,
		Lid = 0,
		LidVelocity = 0,
		RattleAt = 0,
		Lock = 0,
		LockVelocity = 0,
		Flaps = 0,
	}
end

-- How full it is to be drawn (0 to 1; it eases there, and its heat with it), and whether it is in play (it rattles near full only then).
function DragonHoard.SetFill(rig: TRig, fill: number, isInPlay: boolean)
	rig.Fill = math.clamp(fill, 0, 1)
	rig.IsCalm = not isInPlay
end

-- A coin went in: the lid clinks, the coins hop, the chest dips under it.
function DragonHoard.Caught(rig: TRig)
	rig.HeightVelocity -= Tune.DIP
	rig.Flare = math.max(rig.Flare, 0.25)
	if not rig.IsOpen then
		-- (never added up: a crowd's coins would hold it open)
		rig.LidVelocity = math.max(rig.LidVelocity, Tune.LID_CLINK)
	end
	for index, heap in rig.Heaps do
		heap.HopVelocity += Tune.HOP * (1 + 0.35 * index)
	end
end

-- It holds its breath: sinks with its wings folded, the lid pressed down.
function DragonHoard.Gather(rig: TRig)
	rig.IsGathering = true
	rig.DiveLeft = 0
end

-- It is thrown open on one great beat, or its lid falls shut.
function DragonHoard.SetOpen(rig: TRig, isOpen: boolean)
	if isOpen == rig.IsOpen then return end
	rig.IsOpen, rig.IsGathering = isOpen, false
	if not isOpen then return end
	rig.Flare = 1.4
	rig.HeightVelocity -= Tune.RECOIL
	rig.PitchVelocity += Tune.RECOIL_ROCK
	rig.SpreadLeft = 0.09
	rig.Beat, rig.Beats, rig.DiveLeft = 0, 0, 0
	rig.LidVelocity += 1100
end

-- How far it is to fly over its own height (studs): over the heads of a crowd.
function DragonHoard.SetRise(rig: TRig, rise: number)
	rig.RiseTo = rise
end

-- A coin left it.
function DragonHoard.Threw(rig: TRig)
	rig.HeightVelocity -= Tune.THROW_KICK
	rig.LidVelocity += 60 * (math.random() * 2 - 0.6)
	rig.Flare = math.max(rig.Flare, 0.5)
	for _, heap in rig.Heaps do
		heap.HopVelocity += Tune.HOP
	end
end

local function chestAt(rig: TRig): CFrame
	return rig.Root.CFrame * rig.Spot * rig.Frame
end

-- Where a coin goes in, and where its mouth is and points (for what flies in and out).
function DragonHoard.Points(rig: TRig): (Vector3, CFrame)
	local chest = chestAt(rig)
	return chest * rig.Gap, chest * CFrame.new(rig.Mouth)
end

local function soft(value: number, most: number): number
	return most * math.tanh(value / most)
end

local function wrap(angle: number): number
	return (angle + math.pi) % TAU - math.pi
end

local function smooth(x: number): number
	local u = math.clamp(x, 0, 1)
	return u * u * (3 - 2 * u)
end

-- The beat's wing at `share` of it, through its keys on a curve that passes them.
local beaten: TWing = { 0, 0, 0, 0, 0 }
local function beatAt(share: number): TWing
	local index = 1
	while index < #BEAT - 1 and share > BEAT[index + 1][1] do
		index += 1
	end
	local a, b = BEAT[index], BEAT[index + 1]
	-- (it is a ring: its last key is its first)
	local before = if index > 1 then BEAT[index - 1] else BEAT[#BEAT - 1]
	local after = if index + 2 <= #BEAT then BEAT[index + 2] else BEAT[2]
	local long = b[1] - a[1]
	local u = (share - a[1]) / long
	local longBefore = if index > 1 then a[1] - before[1] else 1 - before[1]
	local longAfter = if index + 2 <= #BEAT then after[1] - b[1] else after[1]
	for channel = 1, 5 do
		local y0, y1 = a[channel + 1], b[channel + 1]
		local m0 = (y1 - before[channel + 1]) / (long + longBefore) * long
		local m1 = (after[channel + 1] - y0) / (long + longAfter) * long
		local u2, u3 = u * u, u * u * u
		beaten[channel] = (2 * u3 - 3 * u2 + 1) * y0 + (u3 - 2 * u2 + u) * m0 + (3 * u2 - 2 * u3) * y1 + (u3 - u2) * m1
	end
	return beaten
end

local function stepBeat(rig: TRig, dt: number, behind: number)
	local isDiving = rig.DiveLeft > 0
	local wanted: TWing
	local lift = 0
	local rest = 0
	if rig.IsGathering then
		wanted, lift, rest = FOLDED, 0.72, Tune.GATHER_SINK
	elseif rig.SpreadLeft > 0 then
		rig.SpreadLeft -= dt
		wanted, lift = SPREAD, 0.4
	elseif isDiving then
		rig.DiveLeft -= dt
		wanted, lift, rest = FOLDED, 0.55, Tune.DIVE_SINK
		if rig.DiveLeft <= 0 then
			rig.Beat, rig.Beats = 0, 0
		end
	else
		local more = math.clamp(behind / Tune.BEATS_LAG, 0, 1)
		-- Up faster than it sinks: quicker while it is under where it belongs, and while it throws.
		local low = math.clamp(-rig.Height * 1.4, 0, 1)
		local rate = Tune.BEATS + Tune.BEATS_MORE * math.max(more, low, if rig.IsOpen then 0.55 else 0)
		local was = rig.Beat
		rig.Beat += rate * dt
		if was < FLAP_AT and rig.Beat >= FLAP_AT then
			rig.Flaps += 1
		end
		if rig.Beat >= 1 then
			rig.Beat -= 1
			rig.Beats += 1
			if rig.Speed > Tune.RUN and rig.Beats >= Tune.RUN_BEATS and not rig.IsOpen and rig.Height > -0.1 then
				rig.DiveLeft = Tune.DIVE
			end
		end
		wanted = beatAt(rig.Beat)
		local down = Tune.DOWNSTROKE
		lift = if rig.Beat < down then math.sin(math.pi * rig.Beat / down) * math.pi / (2 * down) else 0
		rest = if rig.IsOpen then Tune.OPEN_RISE else 0
	end
	rig.HeightVelocity += Tune.WEIGHT * (lift - 1) * dt
	-- (gathering and diving it is let down on purpose: its weight is told in `rest`)
	if isDiving or rig.IsGathering or rig.SpreadLeft > 0 then
		rig.HeightVelocity += Tune.WEIGHT * (1 - lift) * dt
	end
	rig.Height, rig.HeightVelocity =
		springStep(rig.Height, rig.HeightVelocity, rest, Tune.HEIGHT_SPRING, Tune.HEIGHT_DAMPING, dt)
	for channel = 1, 5 do
		rig.Wing[channel], rig.WingVelocity[channel] = springStep(
			rig.Wing[channel],
			rig.WingVelocity[channel],
			wanted[channel],
			Tune.WING_SPRING,
			Tune.WING_DAMPING,
			dt
		)
	end
	local pitch = if isDiving then -Tune.DIVE_PITCH elseif rig.IsGathering then 0.12 else 0
	rig.Pitch, rig.PitchVelocity = springStep(rig.Pitch, rig.PitchVelocity, pitch, 9, 0.7, dt)
end

-- The chest's float this frame, in its spot's space.
local function float(rig: TRig, dt: number, now: number, spot: CFrame): CFrame
	local root = rig.Root.CFrame
	local look = root.LookVector
	local heading = math.atan2(-look.X, -look.Z)
	local center = root.Position
	local moved = (center - (rig.LastCenter or center)) * Vector3.new(1, 0, 1)
	rig.LastCenter = center
	local speed = math.min(moved.Magnitude / dt, 40)
	rig.Speed += (speed - rig.Speed) * (1 - math.exp(-6 * dt))

	local was = rig.Floated
	local lagged: Vector3 = if was and (was - center).Magnitude <= Tune.SNAP then was else center
	local swung = rig.Swung
	if lagged == center or not swung then
		rig.FloatVelocity, rig.SwingVelocity = Vector3.zero, 0
		swung = heading
	end
	lagged, rig.FloatVelocity = springStep(lagged, rig.FloatVelocity, center, Tune.FOLLOW, Tune.FOLLOW_DAMPING, dt)
	rig.Floated = lagged
	local lag = lagged - center
	local far = lag.Magnitude
	if far > 1e-3 then lag = lag * (Tune.LAG * math.tanh(far / Tune.LAG) / far) end
	local nearest = heading + wrap((swung :: number) - heading)
	nearest, rig.SwingVelocity =
		springStep(nearest, rig.SwingVelocity, heading, Tune.SWING_FOLLOW, Tune.SWING_DAMPING, dt)
	rig.Swung = nearest
	local behind = soft(wrap(nearest - heading), Tune.SWING_MOST)
	stepBeat(rig, dt, lag.Magnitude + math.abs(behind))

	rig.Rise, rig.RiseVelocity =
		springStep(rig.Rise, rig.RiseVelocity, rig.RiseTo, Tune.RISE_SPRING, Tune.RISE_DAMPING, dt)
	local drift = spot:VectorToObjectSpace(lag)
	local phase = rig.Phase + now
	local shiver = if rig.IsGathering then Tune.GATHER_SHIVER * math.sin(now * 71) else 0
	local leanX = soft(drift.Z * Tune.LEAN, Tune.LEAN_MOST) + rig.Pitch
	-- It rocks back as a stroke takes it up, forward as it sinks.
	leanX += soft(rig.HeightVelocity * 0.05, Tune.ROCK)
	local leanZ = soft(-drift.X * Tune.LEAN + rig.SwingVelocity * Tune.BANK, Tune.LEAN_MOST)
	local turn = Tune.TURN * math.sin(phase * Tune.TURN_HZ * TAU)
	local axis = CFrame.new(-rig.Spot.Position)
	local around = axis * CFrame.Angles(0, behind, 0) * axis:Inverse()
	local middle = CFrame.new(rig.Middle)
	local frame = CFrame.new(drift + Vector3.new(shiver, rig.Height + rig.Rise, 0))
		* around
		* middle
		* CFrame.fromEulerAnglesYXZ(leanX, turn, leanZ)
		* middle:Inverse()

	local drawn = spot * frame * rig.Middle
	local last = rig.LastMiddle or drawn
	local velocity = (drawn - last) / dt
	local accelerated = (velocity - rig.LastVelocity) / dt
	rig.LastMiddle, rig.LastVelocity = drawn, velocity
	rig.Push += (spot:VectorToObjectSpace(accelerated) - rig.Push) * (1 - math.exp(-14 * dt))
	return frame
end

local function turned(part: TPart, turn: CFrame): CFrame
	return part.Pivot * turn * part.Unpivot
end

local function ajar(fill: number): number
	local at = math.clamp(fill, 0, 1) * 3
	local index = math.min(math.floor(at), 2)
	return Tune.AJAR[index + 1] + (Tune.AJAR[index + 2] - Tune.AJAR[index + 1]) * (at - index)
end

local function stepLid(rig: TRig, dt: number, now: number)
	local seat = ajar(rig.Shown) * (if rig.IsGathering then 0.35 else 1)
	if rig.IsOpen then
		rig.Lid, rig.LidVelocity =
			springStep(rig.Lid, rig.LidVelocity, Tune.OPEN, Tune.LID_SPRING, Tune.LID_DAMPING, dt)
		if rig.Lid > Tune.MOST then
			rig.Lid, rig.LidVelocity = Tune.MOST, -math.abs(rig.LidVelocity) * 0.3
		end
		return
	end
	-- It lies on what is in it: what lifts it lets it fall back, and it bounces there.
	rig.LidVelocity -= Tune.LID_FALL * dt
	rig.Lid += rig.LidVelocity * dt
	if rig.Lid <= seat then
		local bounce = -rig.LidVelocity * Tune.LID_SEAT
		-- (eased up as the coins under it rise, never lifted in a frame)
		rig.Lid = math.min(seat, math.max(rig.Lid, 0) + 60 * dt + math.max(seat - 4 - rig.Lid, 0))
		rig.LidVelocity = if bounce > 25 then bounce else 0
	end
	if rig.IsGathering then
		if now >= rig.RattleAt then
			rig.RattleAt = now + 0.05
			rig.LidVelocity = math.max(rig.LidVelocity, 90)
		end
		return
	end
	local full = (rig.Shown - Tune.RATTLE_FROM) / (1 - Tune.RATTLE_FROM)
	if full <= 0 or rig.IsCalm or now < rig.RattleAt then return end
	local every = Tune.RATTLE_SLOW * (Tune.RATTLE_FAST / Tune.RATTLE_SLOW) ^ full
	rig.RattleAt = now + every * (0.7 + 0.6 * math.random())
	local knock = Tune.RATTLE.Min + (Tune.RATTLE.Max - Tune.RATTLE.Min) * full * (0.5 + 0.5 * math.random())
	rig.LidVelocity = math.max(rig.LidVelocity, knock)
end

local function stepLock(rig: TRig, dt: number)
	local rest = if rig.IsOpen then 84 * smooth(rig.Lid / Tune.OPEN) else rig.Lid * 0.6
	local push = -rig.Push.Z * Tune.LOCK_PUSH + rig.LidVelocity * Tune.LOCK_LID
	rig.Lock, rig.LockVelocity =
		springStep(rig.Lock, rig.LockVelocity, soft(push, 24), Tune.LOCK_SPRING, Tune.LOCK_DAMPING, dt)
	-- Off the front of the box one way, off the lid the other.
	local swing = if rig.Lock > 0 then soft(rig.Lock, 16) else soft(rig.Lock, 7)
	return rest + swing
end

local function stepWings(rig: TRig, frame: CFrame)
	local wing = rig.Wing
	local down = math.clamp(wing[1], -14, 88)
	for side, sign in { L = 1, R = -1 } :: { [string]: number } do
		local arm, fan, lead = rig.Parts[`Wing{side}`], rig.Parts[`Fan{side}`], rig.Parts[`Lead{side}`]
		local shoulder = arm.Pivot.Position
		local moved = CFrame.new(shoulder)
			* CFrame.Angles(0, -wing[3] * RAD * sign, 0)
			* CFrame.new(-shoulder)
			* turned(arm, CFrame.Angles(down * RAD * sign, 0, 0))
		if fan then
			local hand = CFrame.new(shoulder) * fan.Pivot.Rotation
			moved *= hand * CFrame.Angles(wing[2] * RAD * sign, 0, 0) * hand:Inverse()
		end
		local carried = frame * moved
		equipmentPieces.Move(arm.Piece, carried)
		if fan then
			equipmentPieces.Move(
				fan.Piece,
				carried * turned(fan, CFrame.Angles(math.clamp(wing[4], -36, 6) * RAD * sign, 0, 0))
			)
		end
		if lead then
			equipmentPieces.Move(
				lead.Piece,
				carried * turned(lead, CFrame.Angles(math.clamp(wing[5], -72, 10) * RAD * sign, 0, 0))
			)
		end
	end
end

local function stepHeaps(rig: TRig, dt: number, frame: CFrame)
	for index, heap in rig.Heaps do
		local isIn = rig.Shown > (index - 1) / 3 + (if index == 1 then 0.02 else 0)
		heap.Shown += ((if isIn then 1 else 0) - heap.Shown) * (1 - math.exp(-Tune.GROW * dt))
		heap.Hop, heap.HopVelocity =
			springStep(heap.Hop, heap.HopVelocity, 0, Tune.HOP_SPRING - 3 * index, Tune.HOP_DAMPING, dt)
		local isHidden = heap.Shown < 0.05
		if isHidden ~= heap.IsHidden then
			heap.IsHidden = isHidden
			heap.Part.Piece.Handle.Transparency = if isHidden then 1 else 0
		end
		if isHidden then continue end
		local hop = Vector3.new(0, math.max(soft(heap.Hop, Tune.HOP_MOST), 0), 0)
		-- They lie loose: a hair behind the chest's own rock.
		local tip = soft(rig.Push.Z * 0.0009, 0.05) + heap.Hop * 0.5 * (if index == 2 then -1 else 1)
		local moved = frame * CFrame.new(hop) * turned(heap.Part, CFrame.Angles(tip, 0, 0))
		equipmentPieces.MoveScaled(
			heap.Part.Piece,
			moved,
			heap.Part.About,
			Vector3.one * (0.35 + 0.65 * math.min(heap.Shown, 1))
		)
	end
end

-- Its light: what glows in it by how hot it is, flaring as a coin goes in or leaves.
local function stepHeat(rig: TRig, dt: number)
	local wanted = if rig.IsOpen or rig.IsGathering
		then 1
		elseif rig.IsCalm then math.min(rig.Shown, Tune.CALM_HEAT)
		else rig.Shown
	local rate = if wanted < rig.Heat then Tune.COOL else 6
	rig.Heat += (wanted - rig.Heat) * (1 - math.exp(-rate * dt))
	rig.Flare *= math.exp(-7 * dt)
	local step = math.round(math.min(rig.Heat + 0.12 * rig.Flare, 1.2) * HEAT_STEPS)
	if step == rig.HeatStep then return end
	rig.HeatStep = step
	local heat = step / HEAT_STEPS
	local a, b = HEATS[#HEATS - 1], HEATS[#HEATS]
	for index = 1, #HEATS - 1 do
		if heat <= HEATS[index + 1].At then
			a, b = HEATS[index], HEATS[index + 1]
			break
		end
	end
	local share = (heat - a.At) / (b.At - a.At)
	local strength = a.Strength + (b.Strength - a.Strength) * share
	local tint = a.Tint:Lerp(b.Tint, math.min(share, 1))
	-- (looked for as it changes: a repaint puts another in its place)
	for _, part in rig.Parts do
		local surface = part.Piece.Handle:FindFirstChildOfClass("SurfaceAppearance")
		if not surface then continue end
		surface.EmissiveStrength = strength
		surface.EmissiveTint = tint
	end
end

-- One frame of `rig`.
function DragonHoard.Step(rig: TRig, dt: number, now: number)
	dt = math.min(dt, Tune.MAX_DT)
	if dt <= 0 or not rig.Root.Parent then return end
	local body = rig.Parts.Body
	local weld = body.Piece.Weld
	if weld then rig.Spot = weld.C0 end
	rig.Shown += (rig.Fill - rig.Shown) * (1 - math.exp(-Tune.FILL_EASE * dt))

	local frame = float(rig, dt, now, rig.Root.CFrame * rig.Spot)
	rig.Frame = frame
	equipmentPieces.Move(body.Piece, frame)
	stepLid(rig, dt, now)
	local lid = rig.Parts.Lid
	local open = math.clamp(rig.Lid, 0, Tune.MOST)
	equipmentPieces.Move(lid.Piece, frame * turned(lid, CFrame.Angles((Tune.LID_REST - open) * RAD, 0, 0)))
	local lock = rig.Parts.Lock
	local swung = stepLock(rig, dt)
	if lock then
		-- Its pin is told where it stands with the lid shut: out of the pose it is built in, turned, and into the lid's.
		equipmentPieces.Move(
			lock.Piece,
			frame
				* turned(lid, CFrame.Angles(-open * RAD, 0, 0))
				* turned(lock, CFrame.Angles((swung - Tune.LOCK_REST) * RAD, 0, 0))
				* turned(lid, CFrame.Angles(Tune.LID_REST * RAD, 0, 0))
		)
	end
	stepWings(rig, frame)
	stepHeaps(rig, dt, frame)
	stepHeat(rig, dt)
end

return DragonHoard
