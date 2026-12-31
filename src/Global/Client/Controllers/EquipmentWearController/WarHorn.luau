-- The War Horn's moving parts (EquipmentWearController's, beside CrystalHeart and EggSac; make_warhorn.py's groups): the horn, its five marks
-- and the light in its throat turn together about the sleeve at the hip, and the tassel hangs from it whatever it does.
--   At rest it rocks in its rest with the wearer's steps, a sprung thing with weight. Each mark that catches nods it. Full, it holds its
--   breath: drawn down into its rest, trembling harder the longer it waits.
--   Blown (Blow, told WINDUP before), one timeline: it squeezes down as it draws air in at the cup, rears up throwing its mouth open, holds
--   the note shuddering, is kicked down into its rest by the end of it, bounces and settles.
-- Every angle is a curve that starts from where the horn is, followed by a stiff spring; its size is written in steps. The light is the
-- trick's (EquipmentTricksController's WarCall).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)
local springStep = require(script.Parent.Parent.Parent.Utils.springStep)

local WINDUP = TricksCore.TRICKS.WarCall.WINDUP

local Tune = table.freeze({
	-- make_warhorn.py's `moves`: how far it may go down into its rest and rear off it, degrees.
	LOW = -2,
	HIGH = 26,
	-- The rock of a step: degrees a stud a second of speed, and how many steps a stud. At a stand it breathes instead.
	ROCK = 0.11,
	ROCK_MOST = 2,
	STEPS = 0.21,
	BREATH = 0.5,
	BREATH_HZ = 0.32,
	OMEGA = 15,
	DAMPING = 0.42,
	-- A mark catching kicks it up this many degrees a second; the last one harder.
	NOD = 95,
	LAST_NOD = 190,
	-- Full: how far down it is drawn, and how hard it trembles at first and after HELD seconds.
	HELD_AT = -1.2,
	TREMBLE = 0.22,
	TREMBLE_MOST = 0.75,
	HELD = 2.5,
	-- The blow: followed this stiffly.
	BLOW_OMEGA = 46,
	BLOW_DAMPING = 0.8,
	SHUDDER = 1.1,
	-- Its size is written when it is this far from what is worn.
	STEP = 0.01,
	-- The cup's hole past the horn's narrow end, and a mark's light off its flat, studs.
	CUP = 0.65,
	SPOT = 0.45,
	-- The tassel: a pendulum of this pace, thrown by the horn's end and by the wearer's own speed.
	SWING_OMEGA = 7.5,
	SWING_DAMPING = 0.2,
	SWING_MOST = 42,
	SWING_SPEED = 0.95,
	SWING_THROW = 0.09,
})

-- The blow by its seconds: when, how far reared (degrees) and how big. The blow itself is at WINDUP.
local BLOW = table.freeze({
	{ 0, 0, 1 },
	{ 0.17, -2, 0.93 },
	{ 0.27, -1.4, 0.92 },
	{ 0.42, 17, 0.97 },
	{ WINDUP, 25, 1.09 },
	{ WINDUP + 0.09, 25.5, 1.1 },
	{ WINDUP + 0.34, 22.5, 1.06 },
	{ WINDUP + 0.43, 21, 1.05 },
	{ WINDUP + 0.55, -2, 0.95 },
	{ WINDUP + 0.68, 6.5, 1.02 },
	{ WINDUP + 0.83, -0.6, 0.995 },
	{ WINDUP + 0.96, 1.2, 1 },
	{ WINDUP + 1.1, 0, 1 },
})
local BLOW_ENDS = BLOW[#BLOW][1]
-- The note is held between these.
local NOTE_ENDS = WINDUP + 0.43

export type TRig = {
	-- What turns with the horn, and each one's own point the horn turns about.
	Pieces: { { Piece: equipmentPieces.TPiece, About: Vector3 } },
	Tassel: equipmentPieces.TPiece?,
	TasselAt: Vector3,
	Bell: equipmentPieces.TPiece?,
	-- Its five marks, from the cup to the bell.
	Marks: { [number]: equipmentPieces.TPiece },
	-- The sleeve's frame in the waist's space: its X the way the horn turns about.
	Sleeve: CFrame,
	IsFull: boolean,
	FullAt: number,
	Angle: number,
	Speed: number,
	BlowAt: number,
	From: number,
	Worn: number,
	Phase: number,
	Swing: Vector3,
	SwingSpeed: Vector3,
	LastRoot: Vector3?,
	LastSpeed: Vector3,
	LastEnd: Vector3?,
}

local WarHorn = {}

-- The horn among `parts` (one piece's), or nil when they are not a War Horn's.
function WarHorn.Rig(parts: { equipmentPieces.TPiece }): TRig?
	local horn: equipmentPieces.TPiece? = nil
	for _, piece in parts do
		if piece.Accessory.Name == "Horn" and piece.Pivot then horn = piece end
	end
	if not horn then return nil end
	local sleeve = horn.Attachment.CFrame:Inverse() * (horn.Pivot :: Attachment).CFrame
	local pieces = {}
	local tassel, tasselAt, bell = nil, Vector3.zero, nil
	local marks = {}
	for _, piece in parts do
		local name = piece.Accessory.Name
		if name == "Tassel" and piece.Pivot then
			tassel = piece
			tasselAt = (piece.Attachment.CFrame:Inverse() * piece.Pivot.CFrame).Position
		elseif name ~= "Sling" then
			table.insert(pieces, { Piece = piece, About = piece.Attachment.CFrame * sleeve.Position })
			if name == "Breath" then bell = piece end
			local mark = tonumber(string.match(name, "^Mark(%d)$"))
			if mark then marks[mark] = piece end
		end
	end
	return {
		Pieces = pieces,
		Tassel = tassel,
		TasselAt = tasselAt,
		Bell = bell,
		Marks = marks,
		Sleeve = sleeve,
		IsFull = false,
		FullAt = 0,
		Angle = 0,
		Speed = 0,
		BlowAt = -math.huge,
		From = 0,
		Worn = 1,
		Phase = math.random(),
		Swing = Vector3.zero,
		SwingSpeed = Vector3.zero,
		LastRoot = nil,
		LastSpeed = Vector3.zero,
		LastEnd = nil,
	}
end

-- A mark has caught (`isLast`: the fifth): the horn nods.
function WarHorn.Nod(rig: TRig, isLast: boolean)
	rig.Speed += if isLast then Tune.LAST_NOD else Tune.NOD
end

-- Full and waiting, or not.
function WarHorn.SetFull(rig: TRig, isFull: boolean, now: number)
	if isFull and not rig.IsFull then rig.FullAt = now end
	rig.IsFull = isFull
end

-- It draws its breath now, and blows WINDUP later.
function WarHorn.Blow(rig: TRig, now: number)
	rig.BlowAt = now
	rig.From = rig.Angle
	rig.IsFull = false
end

-- The middle of its mouth in the world and the way it opens; nil off a body.
function WarHorn.Mouth(rig: TRig): CFrame?
	local bell = rig.Bell
	if not bell or not bell.Handle.Parent or not bell.Pivot then return nil end
	return bell.Handle.CFrame * (bell.Pivot :: Attachment).CFrame
end

-- The hole of its cup, where the air goes in.
function WarHorn.Cup(rig: TRig): Vector3?
	local tassel = rig.Tassel
	if not tassel or not tassel.BodyAttachment then return nil end
	return (tassel.BodyAttachment.WorldCFrame * CFrame.new(rig.TasselAt + rig.Sleeve.XVector * Tune.CUP)).Position
end

-- Where mark `index` is in the world and the way it faces (its Pivot's X: out of the horn's flat).
function WarHorn.Mark(rig: TRig, index: number): (Vector3?, Vector3?)
	local mark = rig.Marks[index]
	local pivot = if mark then mark.Pivot else nil
	if not mark or not pivot then return nil, nil end
	local at = mark.Handle.CFrame * pivot.CFrame
	return at.Position, at.XVector
end

-- The handle mark `index` is, and where its light stands in it: a little off its flat.
function WarHorn.Spot(rig: TRig, index: number): (BasePart?, CFrame?)
	local mark = rig.Marks[index]
	local pivot = if mark then mark.Pivot else nil
	if not mark or not pivot then return nil, nil end
	return mark.Handle, pivot.CFrame * CFrame.new(Tune.SPOT, 0, 0)
end

-- The curve through BLOW at `t`: its angle and size, each key passed through without a stop unless it is a turn.
local function slope(index: number, field: number): number
	local before, here, after = BLOW[index - 1], BLOW[index], BLOW[index + 1]
	if not before or not after then return 0 end
	local a = (here[field] - before[field]) / (here[1] - before[1])
	local b = (after[field] - here[field]) / (after[1] - here[1])
	if a * b <= 0 then return 0 end
	return 2 * a * b / (a + b)
end
local function curveAt(t: number, field: number): number
	for index = 1, #BLOW - 1 do
		local from, to = BLOW[index], BLOW[index + 1]
		if t > to[1] then continue end
		local long = to[1] - from[1]
		local u = math.clamp((t - from[1]) / long, 0, 1)
		local u2, u3 = u * u, u * u * u
		return (2 * u3 - 3 * u2 + 1) * from[field]
			+ (u3 - 2 * u2 + u) * long * slope(index, field)
			+ (3 * u2 - 2 * u3) * to[field]
			+ (u3 - u2) * long * slope(index + 1, field)
	end
	return BLOW[#BLOW][field]
end

-- Degrees eased into what it may not go past.
local function soft(angle: number): number
	if angle < 0 then return Tune.LOW * math.tanh(angle / Tune.LOW) end
	return math.min(angle, Tune.HIGH)
end

local function stepTassel(rig: TRig, moved: CFrame, dt: number)
	local tassel = rig.Tassel
	if not tassel or not tassel.BodyAttachment then return end
	local waist = tassel.BodyAttachment.WorldCFrame
	local hung = moved * rig.TasselAt
	local at = waist * hung
	local last = rig.LastEnd or at
	rig.LastEnd = at
	-- What throws it is the change of its cord's own speed, seen from the body.
	local speed = if dt > 0 then (at - last) / dt else rig.LastSpeed
	local thrown = waist:VectorToObjectSpace(speed - rig.LastSpeed)
	rig.LastSpeed = speed
	local along = waist:VectorToObjectSpace(speed)
	local lag = Vector3.new(
		math.clamp(along.Z * Tune.SWING_SPEED, -16, 16),
		0,
		math.clamp(-along.X * Tune.SWING_SPEED, -16, 16)
	)
	rig.SwingSpeed += Vector3.new(thrown.Z, 0, -thrown.X) * (Tune.SWING_THROW * 60)
	rig.Swing, rig.SwingSpeed = springStep(rig.Swing, rig.SwingSpeed, lag, Tune.SWING_OMEGA, Tune.SWING_DAMPING, dt)
	local most = Tune.SWING_MOST
	local x, z = most * math.tanh(rig.Swing.X / most), most * math.tanh(rig.Swing.Z / most)
	equipmentPieces.Move(
		tassel,
		CFrame.new(hung) * CFrame.Angles(math.rad(x), 0, math.rad(z)) * CFrame.new(-rig.TasselAt)
	)
end

function WarHorn.Step(rig: TRig, root: BasePart?, dt: number, now: number)
	if dt <= 0 then return end
	local t = now - rig.BlowAt
	local size = 1
	if t < BLOW_ENDS then
		-- From wherever the horn was, let go of over the breath in.
		local target = curveAt(t, 2) + rig.From * math.max(1 - t / 0.15, 0)
		if t > WINDUP - 0.04 and t < NOTE_ENDS then
			target += math.sin(now * 2 * math.pi * 19) * Tune.SHUDDER * (1 - 0.6 * (t - WINDUP) / (NOTE_ENDS - WINDUP))
		end
		rig.Angle, rig.Speed = springStep(rig.Angle, rig.Speed, target, Tune.BLOW_OMEGA, Tune.BLOW_DAMPING, dt)
		size = curveAt(t, 3)
	else
		local at = if root then root.Position else Vector3.zero
		local moved = (at - (rig.LastRoot or at)) * Vector3.new(1, 0, 1)
		local speed = math.min(moved.Magnitude / dt, 30)
		rig.LastRoot = at
		rig.Phase += math.max(speed * Tune.STEPS, Tune.BREATH_HZ) * dt
		local rock = math.max(math.min(speed * Tune.ROCK, Tune.ROCK_MOST), Tune.BREATH)
		-- A step lands it: up slowly, down sooner (the rest stops it).
		local target = rock
			* (0.5 + 0.5 * math.sin(rig.Phase * 2 * math.pi) + 0.18 * math.sin(rig.Phase * 4 * math.pi + 0.7))
		if rig.IsFull then
			local held = math.clamp((now - rig.FullAt) / Tune.HELD, 0, 1)
			local shake = Tune.TREMBLE + (Tune.TREMBLE_MOST - Tune.TREMBLE) * held
			target = Tune.HELD_AT + target * 0.25
			rig.Speed += (math.sin(now * 2 * math.pi * 13) + math.sin(now * 2 * math.pi * 17.3 + 1)) * shake * 1600 * dt
			size = 1 + 0.012 * held
		end
		rig.Angle, rig.Speed = springStep(rig.Angle, rig.Speed, target, Tune.OMEGA, Tune.DAMPING, dt)
	end
	rig.LastRoot = if root then root.Position else nil

	local moved = rig.Sleeve * CFrame.Angles(math.rad(soft(rig.Angle)), 0, 0) * rig.Sleeve:Inverse()
	local isResized = math.abs(size - rig.Worn) >= Tune.STEP or (size == 1 and rig.Worn ~= 1)
	if isResized then rig.Worn = size end
	local scale = Vector3.one * rig.Worn
	for _, each in rig.Pieces do
		if isResized then
			equipmentPieces.MoveScaled(each.Piece, moved, each.About, scale)
		else
			equipmentPieces.MoveAt(each.Piece, moved, each.About, scale)
		end
	end
	stepTassel(rig, moved, dt)
end

return WarHorn
