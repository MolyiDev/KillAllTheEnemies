-- The Hand Crossbow working on a shot (Models.md section 35): the limbs spring forward and ring, the string slams down
-- the rail after them, then the lever lifts, draws the string back to the latch and drops, and the next bolt rises out
-- of the magazine onto the rail. Its seven pieces (GunsCore.PIECES) are posed together from the generator's own
-- geometry (make_handcrossbow.py), not each on a travel of its own as gunAction's are: the string is one length, so
-- where the limbs are says where the knot is and how each half of the string lies. Studs and turns are read off each
-- piece's `Pivot` attachment (a limb's at its root, a half string's at its rest tip, their X the bow's up), so a scaled
-- copy is posed by its own. A picture only, written on this client for every crossbow it sees fire (gunAction calls
-- Kick and Step); the first-person copy places its own pieces from `Shift`.
local jointWrites = require(script.Parent.jointWrites)

local crossbowAction = {}

-- The generator's geometry, in its units (its x runs back from the muzzle, its z to the shooter's left): only the
-- shapes are used here, the studs come off the model.
local ROOT_X, ROOT_Z = 1.75, 1.0
local INNER, OUTER = 2.5, 2.0
local INNER_SWEEP, OUTER_SWEEP = math.rad(25), math.rad(45)
local NOCK_X = 7.5
local FLEX = math.rad(25)
-- The bolt's shaft, its point to its tail: its middle is its Pivot.
local SHAFT = 6.5
local LEVER_LIFT = math.rad(40)

local Tune = table.freeze({
	-- Seconds after the shot. The whole cycle is done by SEAT_AT + SETTLE_TIME (0.465 s), inside the gun's half second
	-- between shots.
	-- The limbs are forward and the string on the brace this soon, then they ring: RING radians past the brace, a
	-- swing's seconds, fading over RING_FADE.
	SNAP = 0.035,
	RING = math.rad(3.5),
	RING_TIME = 0.06,
	RING_FADE = 0.05,
	-- The lever lifts (over LEVER_TIME), the string comes back to the latch, the lever drops.
	LIFT_AT = 0.13,
	LEVER_TIME = 0.07,
	DRAW_AT = 0.16,
	DRAW_TIME = 0.13,
	LOWER_AT = 0.28,
	-- The next bolt, hidden from the shot (it flew) until LOAD_AT. It comes up out of the magazine point first under
	-- the string still coming back: fading in over FADE_TIME, from DEEP under its seat to LOW (the generator's units,
	-- the whole shaft and its fin still under the knot's path) and tipped up TIP about its tail, rolled ROLL about its
	-- line (its vanes and fin inside the rail's width: square, they stuck out of its sides). At HOP_AT the knot is past
	-- its tail: it springs up HOP over its seat, righting, and comes down flat on it at SEAT_AT, AHEAD of it. SEAT_AT
	-- is the cycle sound's seat beat (0.215 s into its take, played at CycleDelay).
	LOAD_AT = 0.17,
	FADE_TIME = 0.08,
	DEEP = 1.7,
	LOW = 1.05,
	TIP = math.rad(10),
	ROLL = math.rad(45),
	HOP_AT = 0.27,
	HOP = 0.55,
	SEAT_AT = 0.345,
	AHEAD = 0.35,
	-- Landed, it slides back home into the knot over SLIDE_TIME, bounces (BOUNCE units, its nose TIP_BOUNCE, each
	-- bounce BOUNCE_TIME long, fading over BOUNCE_FADE) and rocks about its line (ROCK, a swing ROCK_TIME long,
	-- fading over ROCK_FADE), all eased out to rest by SETTLE_TIME: its last frames still move.
	SLIDE_TIME = 0.07,
	BOUNCE = 0.18,
	TIP_BOUNCE = math.rad(3),
	BOUNCE_TIME = 0.045,
	BOUNCE_FADE = 0.035,
	ROCK = math.rad(12),
	ROCK_TIME = 0.075,
	ROCK_FADE = 0.05,
	SETTLE_TIME = 0.12,
})
crossbowAction.Tune = Tune

local CYCLE = Tune.SEAT_AT + Tune.SETTLE_TIME

type TPiece = { Weld: Weld, Body: BasePart, Rest: CFrame }

-- One crossbow's pieces and their places at rest in its Handle's space: the bow's up (`Up`), each limb's root
-- (`Roots`) and each half string's rest tip (`Tips`), indexed left 1, right 2; the knot's stroke down the rail, the
-- studs of one of the generator's units, and the bolt's line toward its point (`Line`), the axis it tips up about
-- (`Side`), its middle and its tail.
type TRig = {
	Limbs: { TPiece },
	Strings: { TPiece },
	Nock: TPiece,
	Quarrel: TPiece,
	Lever: TPiece,
	Up: Vector3,
	Roots: { Vector3 },
	Tips: { Vector3 },
	Stroke: Vector3,
	Unit: number,
	LeverAt: Vector3,
	LeverAxis: Vector3,
	Line: Vector3,
	Side: Vector3,
	Middle: Vector3,
	Tail: Vector3,
	-- The shot: when, and the limbs' swing it began from (a shot mid-cycle springs from where they are).
	At: number,
	From: number,
	Flex: number,
	Lift: number,
	-- The bolt: under its seat and ahead of it (the generator's units), tipped up about its tail, rolled about its
	-- line, and its Transparency as last written.
	Drop: number,
	Ahead: number,
	Pitch: number,
	Roll: number,
	Fade: number,
	IsMoving: boolean,
	-- Each piece's place off its rest in the Handle's space, as last written.
	Shifts: { [string]: CFrame },
}

-- false: a tool looked at that is no crossbow
local rigs: { [Tool]: TRig | false } = {}
local moving: { TRig } = {}

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- A limb's tip in the generator's plane, swung `flex` forward of rest; `side` 1 is the shooter's left.
local function tipOf(side: number, flex: number): (number, number)
	local inner, outer = INNER_SWEEP - flex, OUTER_SWEEP - flex
	local elbowX, elbowZ = ROOT_X + INNER * math.sin(inner), side * (ROOT_Z + INNER * math.cos(inner))
	return elbowX + OUTER * math.sin(outer), elbowZ + side * OUTER * math.cos(outer)
end

local REST_TIP_X, REST_TIP_Z = tipOf(1, 0)
local HALF_STRING = math.sqrt((NOCK_X - REST_TIP_X) ^ 2 + REST_TIP_Z ^ 2)

-- Where the knot is with the limbs swung `flex` forward: the string does not stretch.
local function nockOf(flex: number): number
	local tipX, tipZ = tipOf(1, flex)
	return tipX + math.sqrt(math.max(HALF_STRING * HALF_STRING - tipZ * tipZ, 0))
end

local STROKE = NOCK_X - nockOf(FLEX)

-- The way a direction (x, z) in the generator's plane points, as a turn about its up: a turn of `a` adds `a`.
local function heading(x: number, z: number): number
	return math.atan2(-z, x)
end

-- How far the limb on `side` and its half of the string turn about the bow's up with the limbs swung `flex` forward
-- and the knot at `nock` (nockOf).
local function turnsOf(side: number, flex: number, nock: number): (number, number)
	local tipX, tipZ = tipOf(side, flex)
	local limb = heading(tipX - ROOT_X, tipZ - side * ROOT_Z)
		- heading(REST_TIP_X - ROOT_X, side * REST_TIP_Z - side * ROOT_Z)
	local half = heading(nock - tipX, -tipZ) - heading(NOCK_X - REST_TIP_X, -side * REST_TIP_Z)
	return limb, half
end

-- A turn of `angle` about `axis` through `point`, in the Handle's space.
local function turnAbout(point: Vector3, axis: Vector3, angle: number): CFrame
	return CFrame.new(point) * CFrame.fromAxisAngle(axis, angle) * CFrame.new(-point)
end

local function pieceOf(handle: Instance, name: string): TPiece?
	local weld = handle:FindFirstChild(name)
	local body = if weld and weld:IsA("Weld") then weld.Part1 else nil
	if not body then return nil end
	return { Weld = weld :: Weld, Body = body, Rest = (weld :: Weld).C0 }
end

-- A piece's Pivot attachment in the Handle's space at rest.
local function pivotOf(piece: TPiece): CFrame?
	local pivot = piece.Body:FindFirstChild("Pivot")
	if not (pivot and pivot:IsA("Attachment")) then return nil end
	return piece.Rest * pivot.CFrame
end

local function find(tool: Tool): TRig | false
	local handle = tool:FindFirstChild("Handle")
	if not handle then return false end
	local limbLeft, limbRight = pieceOf(handle, "LimbLeft"), pieceOf(handle, "LimbRight")
	local stringLeft, stringRight = pieceOf(handle, "StringLeft"), pieceOf(handle, "StringRight")
	local nock, quarrel, lever = pieceOf(handle, "Nock"), pieceOf(handle, "Quarrel"), pieceOf(handle, "Lever")
	if not (limbLeft and limbRight and stringLeft and stringRight and nock and quarrel and lever) then return false end

	local rootLeft, rootRight = pivotOf(limbLeft), pivotOf(limbRight)
	local tipLeft, tipRight = pivotOf(stringLeft), pivotOf(stringRight)
	local leverPivot = pivotOf(lever)
	local middle = pivotOf(quarrel)
	local nockPivot = nock.Body:FindFirstChild("Pivot")
	local nockPeak = nock.Body:FindFirstChild("Peak")
	if not (rootLeft and rootRight and tipLeft and tipRight and leverPivot and middle) then return false end
	if not (nockPivot and nockPivot:IsA("Attachment") and nockPeak and nockPeak:IsA("Attachment")) then return false end

	local stroke = nock.Rest:VectorToWorldSpace(nockPeak.Position - nockPivot.Position)
	local unit = stroke.Magnitude / STROKE
	local line = stroke.Unit
	local up = rootLeft.XVector
	return {
		Limbs = { limbLeft, limbRight },
		Strings = { stringLeft, stringRight },
		Nock = nock,
		Quarrel = quarrel,
		Lever = lever,
		Up = up,
		Roots = { rootLeft.Position, rootRight.Position },
		Tips = { tipLeft.Position, tipRight.Position },
		Stroke = stroke,
		Unit = unit,
		LeverAt = leverPivot.Position,
		LeverAxis = leverPivot.XVector,
		Line = line,
		Side = line:Cross(up),
		Middle = middle.Position,
		Tail = middle.Position - line * (SHAFT / 2 * unit),
		At = 0,
		From = 0,
		Flex = 0,
		Lift = 0,
		Drop = 0,
		Ahead = 0,
		Pitch = 0,
		Roll = 0,
		Fade = 0,
		IsMoving = false,
		Shifts = {},
	}
end

local function rigOf(tool: Tool): TRig?
	local rig = rigs[tool]
	if rig == nil then
		rig = find(tool)
		rigs[tool] = rig
		tool.Destroying:Once(function()
			rigs[tool] = nil
		end)
	end
	return rig or nil
end

-- The shot `age` seconds on, from limbs swung `from` forward: their swing and the lever's lift.
local function limbsAt(age: number, from: number): (number, number)
	local flex
	if age < Tune.SNAP then
		local left = 1 - age / Tune.SNAP
		flex = from + (FLEX - from) * (1 - left * left)
	elseif age < Tune.DRAW_AT then
		local since = age - Tune.SNAP
		flex = FLEX + Tune.RING * math.exp(-since / Tune.RING_FADE) * math.sin(2 * math.pi * since / Tune.RING_TIME)
	else
		flex = FLEX * (1 - ease((age - Tune.DRAW_AT) / Tune.DRAW_TIME))
	end
	local lift = LEVER_LIFT
		* (ease((age - Tune.LIFT_AT) / Tune.LEVER_TIME) - ease((age - Tune.LOWER_AT) / Tune.LEVER_TIME))
	return flex, lift
end

-- The next bolt `age` seconds after the shot: under its seat and ahead of it (the generator's units), tipped up about
-- its tail, rolled about its line, and its Transparency.
local function boltAt(age: number): (number, number, number, number, number)
	local fade = 1 - ease((age - Tune.LOAD_AT) / Tune.FADE_TIME)
	if age < Tune.HOP_AT then
		local rise = math.clamp((age - Tune.LOAD_AT) / (Tune.HOP_AT - Tune.LOAD_AT), 0, 1)
		local out = 1 - (1 - rise) * (1 - rise)
		return Tune.DEEP + (Tune.LOW - Tune.DEEP) * out, Tune.AHEAD, Tune.TIP * out, Tune.ROLL, fade
	end
	if age < Tune.SEAT_AT then
		-- An arc from LOW to the seat, HOP over it at the most: still coming down as it lands.
		local hop = (age - Tune.HOP_AT) / (Tune.SEAT_AT - Tune.HOP_AT)
		local drop = Tune.LOW * (1 - hop) - 4 * Tune.HOP * hop * (1 - hop)
		return drop, Tune.AHEAD, Tune.TIP * (1 - hop * hop), Tune.ROLL * (1 - ease(hop)), fade
	end

	local since = age - Tune.SEAT_AT
	local rest = 1 - ease(since / Tune.SETTLE_TIME)
	local left = 1 - math.min(since / Tune.SLIDE_TIME, 1)
	local bounce = math.abs(math.sin(math.pi * since / Tune.BOUNCE_TIME)) * math.exp(-since / Tune.BOUNCE_FADE) * rest
	local rock = math.sin(2 * math.pi * since / Tune.ROCK_TIME) * math.exp(-since / Tune.ROCK_FADE) * rest
	return -Tune.BOUNCE * bounce, Tune.AHEAD * left * left * left, Tune.TIP_BOUNCE * bounce, Tune.ROCK * rock, fade
end

-- Every piece of `rig` placed for its state.
local function place(rig: TRig)
	local up, shifts = rig.Up, rig.Shifts
	local nock = nockOf(rig.Flex)
	for side = 1, 2 do
		local sign = if side == 1 then 1 else -1
		local limbTurn, halfTurn = turnsOf(sign, rig.Flex, nock)
		local root, tip = rig.Roots[side], rig.Tips[side]
		local limbShift = turnAbout(root, up, limbTurn)
		local tipNow = limbShift * tip
		local stringShift = CFrame.new(tipNow) * CFrame.fromAxisAngle(up, halfTurn) * CFrame.new(-tip)
		local limb, half = rig.Limbs[side], rig.Strings[side]
		-- Each piece is still for part of the cycle: written only when it moved.
		jointWrites.C0(limb.Weld, limbShift * limb.Rest)
		jointWrites.C0(half.Weld, stringShift * half.Rest)
		shifts[limb.Body.Name] = limbShift
		shifts[half.Body.Name] = stringShift
	end

	local nockShift = CFrame.new(rig.Stroke * ((NOCK_X - nock) / STROKE))
	jointWrites.C0(rig.Nock.Weld, nockShift * rig.Nock.Rest)
	shifts.Nock = nockShift
	local quarrelShift = CFrame.new((rig.Line * rig.Ahead - up * rig.Drop) * rig.Unit)
		* turnAbout(rig.Tail, rig.Side, rig.Pitch)
		* turnAbout(rig.Middle, rig.Line, rig.Roll)
	jointWrites.C0(rig.Quarrel.Weld, quarrelShift * rig.Quarrel.Rest)
	shifts.Quarrel = quarrelShift
	local leverShift = turnAbout(rig.LeverAt, rig.LeverAxis, rig.Lift)
	jointWrites.C0(rig.Lever.Weld, leverShift * rig.Lever.Rest)
	shifts.Lever = leverShift
end

-- Every piece of `rig` back at rest, exactly.
local function settle(rig: TRig)
	rig.Flex, rig.Lift = 0, 0
	rig.Drop, rig.Ahead, rig.Pitch, rig.Roll = 0, 0, 0, 0
	for _, piece in { rig.Limbs[1], rig.Limbs[2], rig.Strings[1], rig.Strings[2], rig.Nock, rig.Quarrel, rig.Lever } do
		jointWrites.C0(piece.Weld, piece.Rest)
	end
	table.clear(rig.Shifts)
end

-- A shot of `tool`: nothing for a tool that is no crossbow.
function crossbowAction.Kick(tool: Tool)
	local rig = rigOf(tool)
	if not rig then return end
	rig.At = os.clock()
	rig.From = rig.Flex
	if rig.IsMoving then return end
	rig.IsMoving = true
	moving[#moving + 1] = rig
end

function crossbowAction.Step(now: number)
	for index = #moving, 1, -1 do
		local rig = moving[index]
		local age = now - rig.At
		local flex, lift = limbsAt(age, rig.From)
		local drop, ahead, pitch, roll, fade = boltAt(age)
		if fade ~= rig.Fade then
			rig.Fade = fade
			-- Transparency, not LocalTransparencyModifier: first person and the scene cameras own that one.
			rig.Quarrel.Body.Transparency = fade
		end
		if age < CYCLE then
			rig.Flex, rig.Lift = flex, lift
			rig.Drop, rig.Ahead, rig.Pitch, rig.Roll = drop, ahead, pitch, roll
			place(rig)
			continue
		end

		settle(rig)
		rig.IsMoving = false
		moving[index] = moving[#moving]
		moving[#moving] = nil
	end
end

-- Whether `name` is one of the crossbow's pieces this module poses.
function crossbowAction.IsPiece(name: string): boolean
	return name == "LimbLeft"
		or name == "LimbRight"
		or name == "StringLeft"
		or name == "StringRight"
		or name == "Nock"
		or name == "Quarrel"
		or name == "Lever"
end

-- Where the piece `name` of `tool` has gone from its rest, in the Handle's space at the held tool's size, and its
-- Transparency (the bolt flown, then fading in). Identity and 0 at rest and for a tool that is no crossbow.
function crossbowAction.Shift(tool: Tool, name: string): (CFrame, number)
	local rig = rigs[tool]
	if not rig then return CFrame.identity, 0 end
	return rig.Shifts[name] or CFrame.identity, if name == "Quarrel" then rig.Fade else 0
end

-- The bolt on the rail of `tool`, for a bolt drawn flying off it (boltFx): its piece's body and where it lies at rest
-- (its Weld's C0, in the Handle's space). Nil for a tool that is no crossbow.
function crossbowAction.Quarrel(tool: Tool): (BasePart?, CFrame)
	local rig = rigOf(tool)
	if not rig then return nil, CFrame.identity end
	return rig.Quarrel.Body, rig.Quarrel.Rest
end

return crossbowAction
