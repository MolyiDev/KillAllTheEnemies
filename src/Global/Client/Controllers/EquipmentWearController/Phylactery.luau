-- The Phylactery's moving parts (make_phylactery.py's groups): the whole lantern floats beside the head, following the
-- body's root (never the Torso, which every clip and lean moves: 3 studs out each of its turns was a shake) on a loose
-- spring, bobbing and leaning into its own drift, kicked back by each ray it throws; inside, the soul fire grows from
-- embers to its full height as the jar fills, the skull riding up on it; near full (in play) the lid clinks now and
-- then, it is thrown up and tipped as the jar opens (the skull rising under it, the fire blazing out of the top) and
-- slammed shut after, bouncing on its seat; the skull turns to look at what its rays strike; the chain under it swings
-- link by link.
-- What the tricks drive (EquipmentTricksController's SoulJar, through EquipmentWearController) is a target here, eased
-- or sprung to, never set in one frame. Every turn stays inside what make_phylactery.py's checks posed it at.
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)

local RAD = math.pi / 180
-- The model's pixel (make_phylactery.py's units) in studs.
local UNIT = 0.125

local Tune = table.freeze({
	-- The float: the lantern's middle follows where its weld puts it on the root on a spring (radians a second, damping
	-- ratio) this loose, its lag drawn eased toward LAG studs at most (clamped hard, a run held it on the clamp and it
	-- stuttered); it leans into its drift (radians a stud, at most LEAN) and is put straight back where it belongs when
	-- it is further than SNAP (a teleport). Each ray kicks it RECOIL studs a second away from its mark.
	FOLLOW = 7,
	FOLLOW_DAMPING = 0.55,
	LAG = 1.4,
	LEAN = 0.3,
	LEAN_MOST = 22 * RAD,
	SNAP = 12,
	RECOIL = 3.5,
	-- As the body turns, the lantern trails round it at its own distance on a spring of SWING_FOLLOW and SWING_DAMPING,
	-- at most SWING_MOST behind (eased into), banking BANK radians a radian a second of its swing round.
	SWING_FOLLOW = 8,
	SWING_DAMPING = 0.65,
	SWING_MOST = 100 * RAD,
	BANK = 0.06,
	-- Its push on the chain is eased this fast (a share a second): a frame's own difference is jagged.
	PUSH_EASE = 12,
	-- Throwing rays, the whole lantern swivels to face each mark (its skull turns the rest) on a spring of AIM_SPRING
	-- and AIM_DAMPING, and back to the front once it stops.
	AIM_SPRING = 14,
	AIM_DAMPING = 0.7,
	-- It bobs BOB studs at BOB_HZ, drifts DRIFT studs side to side at DRIFT_HZ and turns TURN either way at TURN_HZ.
	BOB = 0.12,
	BOB_HZ = 0.42,
	DRIFT = 0.05,
	DRIFT_HZ = 0.23,
	TURN = 9 * RAD,
	TURN_HZ = 0.15,
	-- Open, it rises this far. Nothing trembles: a tremble on a full jar out of play (drawn full) was the lantern
	-- shaking all the time in the lobby (2026-12-04).
	OPEN_RISE = 0.35,
	-- The fill shown eases toward the fill told this fast (a share a second).
	FILL_EASE = 6,
	-- The soul fire (make_phylactery.py's posed): its across and its height by the fill, its height grown by BLAZE
	-- open; it flickers FLICKER of its height at FLICKER_HZ (FLICKER_OPEN open); a soul caught kicks it up (a share a
	-- second, on a spring of SURGE_SPRING and SURGE_DAMPING).
	ACROSS_EMPTY = 0.8,
	HEIGHT_EMPTY = 0.22,
	BLAZE = 0.22,
	FLICKER = 0.06,
	FLICKER_OPEN = 0.12,
	FLICKER_HZ = 6.5,
	SURGE_KICK = 2.6,
	SURGE_SPRING = 16,
	SURGE_DAMPING = 0.35,
	-- The skull: down this far empty (on the cage's floor), up this far open, bobbing SKULL_BOB; it turns to look at
	-- a ray's mark at most LOOK_YAW and LOOK_PITCH (its cranium's corners clear the ring's bore risen under it), on a
	-- spring of LOOK_SPRING, and back to the front LOOK_HOLD seconds after the last; a soul caught nods it NOD
	-- (radians a second).
	SKULL_DOWN = 1.15 * UNIT,
	SKULL_UP = 1.5 * UNIT,
	SKULL_BOB = 0.03,
	SKULL_BOB_HZ = 0.7,
	LOOK_YAW = 20 * RAD,
	LOOK_PITCH = 12 * RAD,
	LOOK_SPRING = 20,
	LOOK_HOLD = 0.45,
	NOD = 2.2,
	-- The lid (make_phylactery.py's posed at 1 open): lifted and tipped this far, its opening sprung (radians a second
	-- and damping: under 1, so it is thrown up past open and slammed shut onto its seat with a bounce of SEAT_BOUNCE of
	-- its speed); a ray kicks it up RAY_KICK, a soul caught hops it HOP. In play past CLINK_FROM full it clinks: hopped
	-- CLINK and tipped CLINK_TIP (radians a second) to a side, every CLINK_EVERY seconds (the longest at CLINK_FROM, the
	-- shortest full), its tip a spring of TIP_SPRING and TIP_DAMPING held softly inside TIP_MOST.
	LID_LIFT = Vector3.new(0, 2.4, -0.6) * UNIT,
	LID_TURN = Vector3.new(-14, 20, 6) * RAD,
	LID_SPRING = 24,
	LID_DAMPING = 0.42,
	SEAT_BOUNCE = 0.35,
	RAY_KICK = 3,
	HOP = 1.2,
	CLINK_FROM = 0.75,
	CLINK = 1,
	CLINK_TIP = 2.5,
	CLINK_EVERY = NumberRange.new(0.3, 1.1),
	TIP_SPRING = 28,
	TIP_DAMPING = 0.3,
	TIP_MOST = 5 * RAD,
	-- The chain: each link a pendulum (radians a second, damping) in the one before, pushed by the lantern's drift
	-- (radians a stud a second squared), held softly inside CHAIN_MOST (make_phylactery.py's sway was 14 degrees).
	CHAIN_SPRING = 8,
	CHAIN_SPRING_STEP = 1.5,
	CHAIN_DAMPING = 0.22,
	CHAIN_PUSH = 0.025,
	CHAIN_MOST = 16 * RAD,
	-- Longer than this between two frames is taken as this.
	MAX_DT = 1 / 20,
})

type TLink = {
	Piece: equipmentPieces.TPiece,
	-- Where it turns in its spot's space (the neck's), and that undone; where in its handle (MoveScaled's about).
	Pivot: CFrame,
	Unpivot: CFrame,
	About: Vector3,
	Pitch: number,
	PitchVelocity: number,
	Roll: number,
	RollVelocity: number,
}

export type TRig = {
	Lantern: equipmentPieces.TPiece,
	-- What it floats from: the body's root, and its pieces' spot on it (the neck's, the Torso's at rest).
	Root: BasePart,
	Spot: CFrame,
	Lid: TLink?,
	Skull: TLink?,
	Soul: TLink?,
	Chain: { TLink },
	-- The lantern's middle in its spot's space, and in the world as it floats (with its speed).
	Middle: Vector3,
	Floated: Vector3?,
	FloatVelocity: Vector3,
	-- The heading it trails round the body at (nil: put straight where it belongs), and its speed; its middle and
	-- speed as last drawn, and its push eased.
	Swung: number?,
	SwingVelocity: number,
	LastMiddle: Vector3?,
	LastVelocity: Vector3,
	Push: Vector3,
	-- The float last drawn, in the spot's space.
	Frame: CFrame,
	Phase: number,
	-- What the tricks drive: the fill told (0 to 1) and shown, whether it is open, where the skull looks (world) and
	-- until when.
	Fill: number,
	Shown: number,
	IsInPlay: boolean,
	IsOpen: boolean,
	LookAt: Vector3?,
	LookUntil: number,
	-- The springs: the lid's opening (0 shut, 1 open), the fire's surge, the skull's look.
	Open: number,
	OpenVelocity: number,
	Surge: number,
	SurgeVelocity: number,
	Yaw: number,
	YawVelocity: number,
	Nod: number,
	NodVelocity: number,
	Aim: number,
	AimVelocity: number,
	-- The lid's clink: when the next one goes, and its tip either way.
	ClinkAt: number,
	TipX: number,
	TipXVelocity: number,
	TipZ: number,
	TipZVelocity: number,
}

local Phylactery = {}

-- The skull's eyes in its handle: on its face (-Z), a little over the middle.
local EYES = CFrame.new(0, 0.06, -0.33)

local NAMES = table.freeze({ Lantern = "Phylactery", Lid = "Lid", Skull = "Skull", Soul = "Soul", Chain = "Chain" })

local function linkOf(piece: equipmentPieces.TPiece, pivot: Attachment): TLink
	local at = piece.Attachment.CFrame:Inverse() * pivot.CFrame
	local spot = CFrame.new(at.Position)
	return {
		Piece = piece,
		Pivot = spot,
		Unpivot = spot:Inverse(),
		About = pivot.Position,
		Pitch = 0,
		PitchVelocity = 0,
		Roll = 0,
		RollVelocity = 0,
	}
end

-- The Phylactery's parts among `parts` (one piece's), or nil when they are not it.
function Phylactery.Rig(parts: { equipmentPieces.TPiece }): TRig?
	local lantern, lid, skull, soul = nil, nil, nil, nil
	local chain: { [number]: TLink } = {}
	for _, piece in parts do
		local name = piece.Accessory.Name
		local pivot = piece.Pivot
		if name == NAMES.Lantern then
			lantern = piece
		elseif not pivot then
			continue
		elseif name == NAMES.Lid then
			lid = linkOf(piece, pivot)
		elseif name == NAMES.Skull then
			skull = linkOf(piece, pivot)
		elseif name == NAMES.Soul then
			soul = linkOf(piece, pivot)
		elseif string.sub(name, 1, #NAMES.Chain) == NAMES.Chain then
			local index = tonumber(string.sub(name, #NAMES.Chain + 1))
			if index then chain[index] = linkOf(piece, pivot) end
		end
	end
	if not lantern or not soul then return nil end
	local weld = lantern.Weld
	local body = if weld and weld.Part0 then weld.Part0.Parent else nil
	local root = if body then body:FindFirstChild("HumanoidRootPart") else nil
	if not weld or not root or not root:IsA("BasePart") then return nil end
	-- Every piece rides the root, at the spot it was welded to on the Torso: an R6 Torso is the root at rest.
	for _, piece in parts do
		local held = piece.Weld
		if held then held.Part0 = root end
	end

	local links = {}
	for index = 1, #chain do
		table.insert(links, chain[index])
	end
	local soulPivot = soul.Pivot.Position
	return {
		Lantern = lantern,
		Root = root,
		Spot = weld.C0,
		Lid = lid,
		Skull = skull,
		Soul = soul,
		Chain = links,
		-- The cage's middle: the soul fire's floor and half the way up to the ring.
		Middle = soulPivot + Vector3.yAxis * 3.6 * UNIT,
		Floated = nil,
		FloatVelocity = Vector3.zero,
		Swung = nil,
		SwingVelocity = 0,
		LastMiddle = nil,
		LastVelocity = Vector3.zero,
		Push = Vector3.zero,
		Frame = CFrame.identity,
		Phase = math.random() * 100,
		Fill = 1,
		Shown = 1,
		IsInPlay = false,
		IsOpen = false,
		LookAt = nil,
		LookUntil = 0,
		Open = 0,
		OpenVelocity = 0,
		Surge = 0,
		SurgeVelocity = 0,
		Yaw = 0,
		YawVelocity = 0,
		Nod = 0,
		NodVelocity = 0,
		Aim = 0,
		AimVelocity = 0,
		ClinkAt = 0,
		TipX = 0,
		TipXVelocity = 0,
		TipZ = 0,
		TipZVelocity = 0,
	}
end

-- How full the jar is to be drawn (0 to 1; it eases there), and whether it is in play (out of play it is drawn full
-- and calm: no clink).
function Phylactery.SetFill(rig: TRig, fill: number, isInPlay: boolean)
	rig.Fill = math.clamp(fill, 0, 1)
	rig.IsInPlay = isInPlay
end

-- A soul went in: the fire surges, the skull nods and the lid hops.
function Phylactery.Caught(rig: TRig)
	rig.SurgeVelocity += Tune.SURGE_KICK
	rig.NodVelocity += Tune.NOD
	if not rig.IsOpen then
		rig.OpenVelocity += Tune.HOP
	end
end

-- The jar opens (thrown up, the fire blazing out of it) or shuts (slammed onto its seat).
function Phylactery.SetOpen(rig: TRig, isOpen: boolean)
	rig.IsOpen = isOpen
end

-- A ray flew at `target` (world): the skull turns to it, the lid is kicked up and the lantern back.
function Phylactery.Ray(rig: TRig, target: Vector3, now: number)
	rig.LookAt = target
	rig.LookUntil = now + Tune.LOOK_HOLD
	rig.OpenVelocity += Tune.RAY_KICK
	rig.SurgeVelocity += Tune.SURGE_KICK * 0.5
	local floated = rig.Floated
	if not floated then return end
	local away = floated - target
	if away.Magnitude > 1e-3 then
		rig.FloatVelocity += away.Unit * Tune.RECOIL
	end
end

-- Where the lantern's middle is in the world now, and where its skull's eyes are and look (for what flies in and out).
function Phylactery.Points(rig: TRig): (Vector3, CFrame?)
	local middle = rig.Root.CFrame * rig.Spot * rig.Frame * rig.Middle
	local skull = rig.Skull
	return middle, if skull then skull.Piece.Handle.CFrame * EYES else nil
end

local function soft(angle: number, most: number): number
	return most * math.tanh(angle / most)
end

local function spring(value: number, velocity: number, target: number, omega: number, damping: number, dt: number)
	velocity += (omega * omega * (target - value) - 2 * damping * omega * velocity) * dt
	return value + velocity * dt, velocity
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

-- The lantern's float this frame, in its spot's space: carried round the body as far as its turn has left it behind
-- (always its own distance out, so a quick turn never sweeps it through the head), lagging the body's run, bobbing,
-- drifting, leaning into its lag and banking into its swing round, facing a ray's mark, all about its middle. Also
-- how it is pushed (its acceleration in the spot's space, for the chain).
local function float(rig: TRig, dt: number, now: number, spot: CFrame): (CFrame, Vector3)
	local root = rig.Root.CFrame
	local look = root.LookVector
	local heading = math.atan2(-look.X, -look.Z)
	local center = root.Position
	local was = rig.Floated
	local lagged: Vector3 = if was and (was - center).Magnitude <= Tune.SNAP then was else center
	local swung = rig.Swung
	if lagged == center or not swung then
		rig.FloatVelocity = Vector3.zero
		rig.SwingVelocity = 0
		swung = heading
	end
	-- Where the body is, on one spring.
	local omega = Tune.FOLLOW
	local pull = (center - lagged) * omega * omega - rig.FloatVelocity * (2 * Tune.FOLLOW_DAMPING * omega)
	rig.FloatVelocity += pull * dt
	lagged += rig.FloatVelocity * dt
	rig.Floated = lagged
	-- Drawn eased toward LAG at most; the spring itself runs on untouched.
	local lag = lagged - center
	local far = lag.Magnitude
	if far > 1e-3 then lag = lag * (Tune.LAG * math.tanh(far / Tune.LAG) / far) end
	-- Which way it faces, on another: the lantern trails round the body as it turns.
	local yawOmega = Tune.SWING_FOLLOW
	local yawPull = wrap(heading - swung) * yawOmega * yawOmega
		- rig.SwingVelocity * (2 * Tune.SWING_DAMPING * yawOmega)
	rig.SwingVelocity += yawPull * dt
	swung = heading + wrap(swung + rig.SwingVelocity * dt - heading)
	rig.Swung = swung
	local behind = soft(wrap(swung - heading), Tune.SWING_MOST)

	local phase = rig.Phase + now
	local open = rig.Open
	local drift = spot:VectorToObjectSpace(lag)
	local bob = Vector3.new(
		Tune.DRIFT * math.sin(phase * Tune.DRIFT_HZ * 2 * math.pi),
		Tune.BOB * math.sin(phase * Tune.BOB_HZ * 2 * math.pi) + Tune.OPEN_RISE * math.clamp(open, 0, 1),
		0
	)
	local leanX = soft(drift.Z * Tune.LEAN, Tune.LEAN_MOST)
	local leanZ = soft(-drift.X * Tune.LEAN + rig.SwingVelocity * Tune.BANK, Tune.LEAN_MOST)
	-- Facing the ray's mark: the shorter way round from where it faces now.
	local aimTarget = 0
	local lookAt = rig.LookAt
	if lookAt and now < rig.LookUntil then
		local toward = spot:PointToObjectSpace(lookAt) - rig.Middle
		local wanted = math.atan2(-toward.X, -toward.Z) - behind
		aimTarget = rig.Aim + wrap(wanted - rig.Aim)
	end
	rig.Aim, rig.AimVelocity = spring(rig.Aim, rig.AimVelocity, aimTarget, Tune.AIM_SPRING, Tune.AIM_DAMPING, dt)
	local turn = Tune.TURN * math.sin(phase * Tune.TURN_HZ * 2 * math.pi) + rig.Aim
	-- Round the root's upright line, which stands where the spot's space has the root.
	local axis = CFrame.new(-rig.Spot.Position)
	local around = axis * CFrame.Angles(0, behind, 0) * axis:Inverse()
	local middle = CFrame.new(rig.Middle)
	local frame = CFrame.new(drift + bob)
		* around
		* middle
		* CFrame.fromEulerAnglesYXZ(leanX, turn, leanZ)
		* middle:Inverse()

	-- Its push: the middle's acceleration as drawn, eased (the chain swings against it).
	local drawn = spot * frame * rig.Middle
	local last = rig.LastMiddle or drawn
	local velocity = (drawn - last) / dt
	local accelerated = (velocity - rig.LastVelocity) / dt
	rig.LastMiddle = drawn
	rig.LastVelocity = velocity
	rig.Push += (accelerated - rig.Push) * (1 - math.exp(-Tune.PUSH_EASE * dt))
	return frame, spot:VectorToObjectSpace(rig.Push)
end

local function stepLid(rig: TRig, lid: TLink, dt: number, now: number, frame: CFrame)
	local wasOpen = rig.Open > 0
	rig.Open, rig.OpenVelocity =
		spring(rig.Open, rig.OpenVelocity, if rig.IsOpen then 1 else 0, Tune.LID_SPRING, Tune.LID_DAMPING, dt)
	-- Down on its seat: it stops there, and some of its speed bounces it up again (the clank).
	if rig.Open < 0 then
		rig.Open = 0
		if wasOpen and rig.OpenVelocity < 0 then rig.OpenVelocity = -rig.OpenVelocity * Tune.SEAT_BOUNCE end
	end
	-- Near full in play, the souls lift the lid now and then and it clinks down, tipped a little to a side.
	if rig.IsInPlay and not rig.IsOpen and rig.Shown > Tune.CLINK_FROM and now >= rig.ClinkAt then
		local full = (rig.Shown - Tune.CLINK_FROM) / (1 - Tune.CLINK_FROM)
		local every = Tune.CLINK_EVERY.Max + (Tune.CLINK_EVERY.Min - Tune.CLINK_EVERY.Max) * full
		rig.ClinkAt = now + every * (0.7 + 0.6 * math.random())
		rig.OpenVelocity += Tune.CLINK * (0.6 + 0.4 * full)
		rig.TipXVelocity += Tune.CLINK_TIP * (math.random() * 2 - 1)
		rig.TipZVelocity += Tune.CLINK_TIP * (math.random() * 2 - 1)
	end
	rig.TipX, rig.TipXVelocity = spring(rig.TipX, rig.TipXVelocity, 0, Tune.TIP_SPRING, Tune.TIP_DAMPING, dt)
	rig.TipZ, rig.TipZVelocity = spring(rig.TipZ, rig.TipZVelocity, 0, Tune.TIP_SPRING, Tune.TIP_DAMPING, dt)
	local open = math.min(rig.Open, 1.25)
	local turn = Tune.LID_TURN * open
	local moved = CFrame.new(Tune.LID_LIFT * open)
		* lid.Pivot
		* CFrame.fromEulerAnglesXYZ(
			turn.X + soft(rig.TipX, Tune.TIP_MOST),
			turn.Y,
			turn.Z + soft(rig.TipZ, Tune.TIP_MOST)
		)
		* lid.Unpivot
	equipmentPieces.Move(lid.Piece, frame * moved)
end

local function stepSkull(rig: TRig, skull: TLink, dt: number, now: number, frame: CFrame, spot: CFrame)
	local yawTarget, pitchTarget = 0, 0
	local lookAt = rig.LookAt
	if lookAt and now < rig.LookUntil then
		-- The mark in the lantern's own space: its front is -Z.
		local toward = (spot * frame):PointToObjectSpace(lookAt) - skull.Pivot.Position
		yawTarget = math.atan2(-toward.X, -toward.Z)
		pitchTarget = math.atan2(toward.Y, Vector3.new(toward.X, 0, toward.Z).Magnitude)
	end
	rig.Yaw, rig.YawVelocity = spring(rig.Yaw, rig.YawVelocity, yawTarget, Tune.LOOK_SPRING, 0.8, dt)
	rig.Nod, rig.NodVelocity = spring(rig.Nod, rig.NodVelocity, pitchTarget, Tune.LOOK_SPRING, 0.6, dt)
	local rise = -Tune.SKULL_DOWN * (1 - rig.Shown)
		+ Tune.SKULL_UP * math.clamp(rig.Open, 0, 1)
		+ Tune.SKULL_BOB * math.sin((rig.Phase + now) * Tune.SKULL_BOB_HZ * 2 * math.pi)
	local yaw = soft(rig.Yaw, Tune.LOOK_YAW)
	local pitch = soft(rig.Nod, Tune.LOOK_PITCH)
	local moved = CFrame.new(0, rise, 0) * skull.Pivot * CFrame.fromEulerAnglesYXZ(-pitch, yaw, 0) * skull.Unpivot
	equipmentPieces.Move(skull.Piece, frame * moved)
end

local function stepSoul(rig: TRig, soul: TLink, dt: number, now: number, frame: CFrame)
	rig.Surge, rig.SurgeVelocity = spring(rig.Surge, rig.SurgeVelocity, 0, Tune.SURGE_SPRING, Tune.SURGE_DAMPING, dt)
	local open = math.clamp(rig.Open, 0, 1.2)
	local phase = (rig.Phase + now) * Tune.FLICKER_HZ * 2 * math.pi
	-- Two sines out of step: a flicker that never repeats on the eye.
	local flicker = (math.sin(phase) * 0.6 + math.sin(phase * 1.73 + 1.1) * 0.4)
		* (Tune.FLICKER + (Tune.FLICKER_OPEN - Tune.FLICKER) * math.clamp(open, 0, 1))
	local shown = rig.Shown
	local across = Tune.ACROSS_EMPTY + (1 - Tune.ACROSS_EMPTY) * shown
	local height = (Tune.HEIGHT_EMPTY + (1 - Tune.HEIGHT_EMPTY) * shown + Tune.BLAZE * open) * (1 + flicker)
		+ math.max(rig.Surge, -0.3)
	local scale = Vector3.new(across * (1 - flicker * 0.4), math.max(height, 0.05), across * (1 - flicker * 0.4))
	equipmentPieces.MoveScaled(soul.Piece, frame, soul.About, scale)
end

local function stepChain(rig: TRig, dt: number, frame: CFrame, push: Vector3)
	-- Pushed by the lantern's drift (the weld's pull on it): the bob is left behind, so each link swings against it.
	local carried = frame
	for index, link in rig.Chain do
		local omega = Tune.CHAIN_SPRING + Tune.CHAIN_SPRING_STEP * (index - 1)
		local pitchTarget = push.Z * Tune.CHAIN_PUSH
		local rollTarget = -push.X * Tune.CHAIN_PUSH
		link.Pitch, link.PitchVelocity =
			spring(link.Pitch, link.PitchVelocity, pitchTarget, omega, Tune.CHAIN_DAMPING, dt)
		link.Roll, link.RollVelocity = spring(link.Roll, link.RollVelocity, rollTarget, omega, Tune.CHAIN_DAMPING, dt)
		local pitch = soft(link.Pitch, Tune.CHAIN_MOST)
		local roll = soft(link.Roll, Tune.CHAIN_MOST)
		carried = carried * link.Pivot * CFrame.fromEulerAnglesXYZ(pitch, 0, roll) * link.Unpivot
		equipmentPieces.Move(link.Piece, carried)
	end
end

-- One frame of `rig`.
function Phylactery.Step(rig: TRig, dt: number, now: number)
	dt = math.min(dt, Tune.MAX_DT)
	if dt <= 0 then return end
	if not rig.Root.Parent then return end
	-- Read off its weld each frame: ADJUST moves it there in place (equipmentPieces.Readjust).
	local weld = rig.Lantern.Weld
	if weld then rig.Spot = weld.C0 end
	local spot = rig.Root.CFrame * rig.Spot
	rig.Shown += (rig.Fill - rig.Shown) * (1 - math.exp(-Tune.FILL_EASE * dt))

	local frame, push = float(rig, dt, now, spot)
	rig.Frame = frame
	equipmentPieces.Move(rig.Lantern, frame)
	local lid = rig.Lid
	if lid then stepLid(rig, lid, dt, now, frame) end
	local skull = rig.Skull
	if skull then stepSkull(rig, skull, dt, now, frame, spot) end
	local soul = rig.Soul
	if soul then stepSoul(rig, soul, dt, now, frame) end
	stepChain(rig, dt, frame, push)
end

return Phylactery
