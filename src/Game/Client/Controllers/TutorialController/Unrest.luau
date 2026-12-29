-- The ground giving way as the commander leaves (PlanTutorial.md section 3a, TutorialCore.COUNTS_WAVES): the floor splits from the
-- crystals round the pod toward it, and after the commander as they run to it. A split is the map's own floor in loose
-- bricks (coreBlocks) lifted and tipped by what is under it, each its own way, and violet light come up between them
-- from down in the gap, wide here and thin there, with a little orange deep in it by the crystals from the pod's landing on.
-- A hint of what staying after wave 20 is and no more: no lava, nothing to stand clear of. It goes out as they are
-- gone (Calm) and the bricks settle. Each length is made as it opens, one a frame: the way to the pod is where a phone
-- has the least to spare.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Field = require(script.Parent.Field)
local coreBlocks = require(script.Parent.Parent.Parent.Utils.coreBlocks)
local siegeFx = require(script.Parent.Parent.Parent.Utils.siegeFx)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)

local Unrest = {}

local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis
-- A brick is of the split's own floor within this of its height.
local LEVEL = 0.4
-- Soft at its sides, uneven across: light, not a stroke (coreLava's veil); and a soft round of it.
local SOFT = "rbxassetid://92187267922965"
local GLOW = "rbxassetid://131076345923453"

local Tune = table.freeze({
	-- The splits of each breath (one a crystal, the nearest first): few and big. Below High as many, with fewer bricks.
	BREATHS = table.freeze({ 2, 2, 1 }),
	-- Cut in lengths of about this, each turned off its way by BEND, one side then the other, WIDE at the crystal and END of it at its end; every
	-- joint its own share of that, so it swells and thins.
	LONG = 4.6,
	BEND = NumberRange.new(math.rad(8), math.rad(34)),
	WIDE = 7.5,
	END = 0.5,
	SWELL = NumberRange.new(0.6, 1.3),
	MOST = 34,
	-- It heads for the commander's way to the door, this far to its own side of it and somewhere along it, on past it round
	-- the dome, and forks once, this many lengths along.
	BESIDE = NumberRange.new(8, 12),
	ALONG = NumberRange.new(0.1, 0.6),
	FORK_AT = 3,
	FORK_TURN = math.rad(44),
	FORK_SHARE = 0.5,
	-- Round the pod's dome, and clear of Bravo's crystals and of the T-Rex's remains by this much; no brick this near the
	-- commander's way to the door.
	DOME = TutorialCore.POD_DOME_RADIUS + 5,
	WALL = TutorialCore.POD_DOME_RADIUS + 1.5,
	BRAVO = 11,
	REMAINS = 24,
	LANE = 3,
	-- The two that come after the commander as the pod lands: from this far behind them and to either side.
	AFTER = table.freeze({ Behind = 4, Side = NumberRange.new(8.5, 11), Long = 40, Wide = 1 }),
	-- How fast one opens and how long a length takes to; a step in the floor taller than this ends it.
	SPEED = 30,
	OPEN = 0.4,
	STEP = 1.6,
	-- Each layer of its light: this share of its width, how much of it is seen, and its order over the others. SHADE is
	-- the depth it comes out of, CORE the heat down in it.
	HALO = table.freeze({ Wide = 2.1, Seen = 0.24, Over = 0 }),
	SHADE = table.freeze({ Wide = 1.3, Seen = 0.96, Over = 0.04 }),
	LIGHT = table.freeze({ Wide = 0.55, Seen = 1, Over = 0.08 }),
	CORE = table.freeze({ Wide = 0.36, Seen = 1, Over = 0.12 }),
	LIFT = 0.07,
	-- The heat: this far down a split at most, all of it HEAT seconds after the pod's landing.
	HOT_DOWN = 0.45,
	HEAT = 5,
	-- How much of the light over it, and of what is on the bricks' sides there, turns with it.
	HOT_LIGHT = 0.85,
	-- Light in the air over where it is broken open, every so many lengths, so tall: what is seen of it from the floor.
	AIR_EVERY = 1,
	AIR = NumberRange.new(5, 9),
	AIR_SEEN = 0.4,
	-- A lamp every so many lengths, at most so many of them, none on the lowest tier.
	LAMP_EVERY = 3,
	LAMPS = 6,
	LAMP = 0.35,
	LAMP_RANGE = 13,
	-- The light surges with a breath to this over its rest, and falls back over FALL.
	SURGE = 0.22,
	FALL = 0.9,
	COOL = 1.4,
	-- The light is written in this many steps.
	STEPS = 12,
	-- Bricks: on the map's own CELL, tried on either side of every length as often as its stretch has it. With none of them
	-- the floor is only cracked there, this share as wide: it is broken open in clumps, never one line of light.
	SHUT = 0.16,
	CELL = 2,
	STRETCH = table.freeze({ 0, 7, 9, 9, 12 }),
	DEEP = NumberRange.new(2.4, 3.4),
	-- Built ahead on the highest tier, and made at most in a frame.
	WARM = 80,
	A_FRAME = 3,
	-- The side toward the split comes up, turning on the other, by TIP; one in SINKS goes down into it instead. SKEW is
	-- how far off the split's own line it turns, LIFT how far the whole of it is up.
	TIP = NumberRange.new(math.rad(6), math.rad(38)),
	SINKS = 0.18,
	SKEW = math.rad(60),
	UP = NumberRange.new(0, 1.1),
	RISE = 0.32,
	OVERSHOOT = 1.9,
	-- The light on the side of it that faces the split, brightest at the floor.
	SIDE_SEEN = 0.95,
	-- A cut moves the lens this far in a frame. Those within NEAR of the new shot's lens, or this near its line to the pod,
	-- are down in the floor in it: the take-off is seen from low beside the pod, past them.
	CUT = 5,
	NEAR = 11,
	BETWEEN = 4,
	-- What every brick jumps by as the ground breathes again, and how long that rings.
	JOLT = math.rad(5),
	JOLT_SECONDS = 0.55,
	-- How much of it is left when it has gone quiet.
	SETTLED = 0.4,
	-- One in so many is thrown out of the floor and lies loose.
	LOOSE = 0.14,
	CHIPS = 5,
	-- How long the crystals of a breath quicken before they let go.
	RILE = 1.1,
})
local SIZES = table.freeze({
	table.freeze({ 1, 1 }),
	table.freeze({ 1, 1 }),
	table.freeze({ 2, 1 }),
	table.freeze({ 1, 2 }),
	table.freeze({ 2, 1 }),
	table.freeze({ 1, 2 }),
	table.freeze({ 2, 2 }),
})
-- Deeper than the crystals' own: light laid over light washes that to white.
local VIOLET = Color3.fromRGB(150, 62, 255)
local SHADE = Color3.fromRGB(20, 8, 32)
-- Past white: a picture on a face is only lit as its brick is.
local SIDE = Color3.new(VIOLET.R * 1.8, VIOLET.G * 1.8, VIOLET.B * 1.8)
local HOT = Color3.fromRGB(255, 96, 18)
local SIDE_HOT = Color3.new(HOT.R * 1.8, HOT.G * 1.8, HOT.B * 1.8)

type TJoint = { At: Vector3, Wide: number, Attachment: Attachment? }
type TSplit = { Joints: { TJoint }, HasEnded: boolean }
type TLength = {
	Split: TSplit,
	Index: number,
	-- Seconds of the unrest it opens at, how far down its split it is (0 to 1), and the bricks tried on each side.
	OpensAt: number,
	Down: number,
	Bricks: number,
	Halo: Beam?,
	Shade: Beam?,
	Light: Beam?,
	Core: Beam?,
	Air: Beam?,
	Lamp: PointLight?,
	-- What was last written of it.
	Open: number,
	Lit: number,
	Heat: number,
}
-- A brick still to come loose: where, and which way its light is.
type TDue = { At: Vector3, Toward: Vector3, OpensAt: number, Down: number }
type TBrick = {
	Block: coreBlocks.TBlock,
	-- The top edge it turns on, the way it turns about, how far, and how far up it stands.
	Hinge: Vector3,
	Axis: Vector3,
	Tip: number,
	Up: number,
	RisesAt: number,
	IsStill: boolean,
	Side: Texture,
	SideLit: number,
	Down: number,
	Heat: number,
}
export type TUnrest = {
	Field: Field.TField,
	Folder: Folder,
	Host: Part,
	Params: RaycastParams,
	Pod: Vector3,
	Feet: Vector3?,
	Clock: number,
	-- The crystals to split from, the nearest the commander's way first, and the next of them.
	Crystals: { Vector3 },
	Next: number,
	Keep: { { At: Vector3, Radius: number } },
	-- Lengths still to open, in their order, and those open.
	Waiting: { TLength },
	Opened: { TLength },
	Due: { TDue },
	Bricks: { TBrick },
	-- The floor's cells already loose.
	Taken: { [number]: boolean },
	Lamps: number,
	BreathAt: number,
	Eye: Vector3,
	HotAt: number?,
	CalmAt: number?,
	IsOut: boolean,
	Random: Random,
}

local function keyOf(x: number, z: number): number
	return math.floor(x / Tune.CELL) * 8192 + math.floor(z / Tune.CELL)
end

-- One length on from `at`, `heading`: where it ends and the way on from there, round the dome where that is before it.
local function stepOn(unrest: TUnrest, at: Vector3, heading: Vector3, bend: number, long: number): (Vector3, Vector3)
	local spot = at + CFrame.Angles(0, bend, 0):VectorToWorldSpace(heading) * long
	local pod = Vector3.new(unrest.Pod.X, at.Y, unrest.Pod.Z)
	if (spot - pod).Magnitude >= Tune.DOME then return spot, heading end
	local out = at - pod
	local round = if out.Magnitude > 1 then out.Unit:Cross(UP) else heading
	if round:Dot(heading) < 0 then round = -round end
	return pod + (at + round * long - pod).Unit * Tune.DOME, round
end

-- Whether `at` is clear of what stands there.
local function isClear(unrest: TUnrest, at: Vector3): boolean
	for _, keep in unrest.Keep do
		if ((at - keep.At) * FLAT).Magnitude < keep.Radius then return false end
	end
	return true
end

-- Whether `at` is this far off the commander's way to the door.
local function isOffLane(unrest: TUnrest, at: Vector3, room: number): boolean
	local feet = unrest.Feet
	if not feet then return true end
	local way = (unrest.Pod - feet) * FLAT
	local off = (at - feet) * FLAT
	local share = math.clamp(off:Dot(way) / math.max(way:Dot(way), 1), 0, 1)
	return (off - way * share).Magnitude > room
end

-- The lengths of a split from `from`, `along`, `long` studs at most, opening from `at` on. It forks once.
local function plan(
	unrest: TUnrest,
	from: Vector3,
	along: Vector3,
	long: number,
	wide: number,
	at: number,
	isFork: boolean
)
	local random = unrest.Random
	local count = math.max(math.round(long / Tune.LONG), 1)
	local split: TSplit = { Joints = { { At = from, Wide = wide, Attachment = nil } }, HasEnded = false }
	local stretch = Tune.STRETCH
	local spot, heading = from, along
	for index = 1, count do
		-- Broken open at the crystal, whatever comes after.
		local bricks = if index == 1 then 8 else stretch[random:NextInteger(1, #stretch)]
		local side = if index % 2 == 0 then 1 else -1
		local bend = side * random:NextNumber(Tune.BEND.Min, Tune.BEND.Max)
		spot, heading = stepOn(unrest, spot, heading, bend, Tune.LONG * random:NextNumber(0.8, 1.2))
		-- Nothing is broken open across the way to the door.
		if not isOffLane(unrest, spot, Tune.LANE + 2 * Tune.CELL) then bricks = 0 end
		if not isClear(unrest, spot) then break end
		local down = index / count
		local swell = if bricks == 0 then Tune.SHUT else random:NextNumber(Tune.SWELL.Min, Tune.SWELL.Max)
		split.Joints[index + 1] = { At = spot, Wide = wide * (1 + (Tune.END - 1) * down) * swell, Attachment = nil }
		table.insert(unrest.Waiting, {
			Split = split,
			Index = index,
			OpensAt = at + (index - 1) * Tune.LONG / Tune.SPEED,
			Down = (index - 1) / count + (if isFork then Tune.HOT_DOWN else 0),
			Bricks = bricks,
			Halo = nil,
			Shade = nil,
			Light = nil,
			Core = nil,
			Air = nil,
			Lamp = nil,
			Open = -1,
			Lit = -1,
			Heat = -1,
		})
		if index == Tune.FORK_AT and not isFork and count > Tune.FORK_AT + 1 then
			local turn = CFrame.Angles(0, Tune.FORK_TURN * (if side > 0 then -1 else 1), 0)
			local opensAt = at + index * Tune.LONG / Tune.SPEED
			plan(unrest, spot, turn:VectorToWorldSpace(heading), long * Tune.FORK_SHARE, wide * 0.6, opensAt, true)
		end
	end
	-- It thins to nothing wherever it ends.
	local last = split.Joints[#split.Joints]
	if #split.Joints > 1 then last.Wide = 0 end
end

-- Round the pod coming down at `pod`; the T-Rex's remains at `remains`, if any. Nil with no floor to split.
function Unrest.New(field: Field.TField, pod: Vector3, remains: Vector3?): TUnrest?
	local params = Field.FloorParams(field)
	if not params then return nil end
	local folder = Instance.new("Folder")
	folder.Name = "TutorialUnrest"
	folder.Parent = Workspace
	local host = Instance.new("Part")
	host.Name = "Light"
	host.Anchored = true
	host.CanCollide, host.CanQuery, host.CanTouch, host.CastShadow = false, false, false, false
	host.Transparency = 1
	host.Size = Vector3.one
	host.CFrame = CFrame.new(pod)
	host.Parent = folder
	local crystals, keep = {}, {}
	for _, entry in field.Crystals do
		if entry.IsBravo then
			table.insert(keep, { At = entry.Spec.At, Radius = Tune.BRAVO })
		else
			table.insert(crystals, entry.Spec.At)
		end
	end
	if remains then table.insert(keep, { At = remains, Radius = Tune.REMAINS }) end
	return {
		Field = field,
		Folder = folder,
		Host = host,
		Params = params,
		Pod = pod,
		Feet = nil,
		Clock = 0,
		Crystals = crystals,
		Next = 1,
		Keep = keep,
		Waiting = {},
		Opened = {},
		Due = {},
		Bricks = {},
		Taken = {},
		Lamps = if fxBudget.Share() < 0.5 then Tune.LAMPS else 0,
		BreathAt = -math.huge,
		Eye = Workspace.CurrentCamera.CFrame.Position,
		HotAt = nil,
		CalmAt = nil,
		IsOut = false,
		Random = Random.new(),
	}
end

-- Breath `number` of it (1 to 3), the commander's body at `feet`: the next crystals quicken and split the floor toward the pod.
-- The second, on its landing, comes after the commander too, and what is under the floor starts to show.
function Unrest.Breathe(unrest: TUnrest, number: number, feet: Vector3?)
	if unrest.CalmAt then return end
	local random = unrest.Random
	unrest.BreathAt = unrest.Clock
	if number == 1 then
		unrest.Feet = feet
		local middle = if feet then (feet + unrest.Pod) / 2 else unrest.Pod
		table.sort(unrest.Crystals, function(a: Vector3, b: Vector3): boolean
			return ((a - middle) * FLAT).Magnitude < ((b - middle) * FLAT).Magnitude
		end)
	end
	for _, brick in unrest.Bricks do
		brick.IsStill = false
	end
	for index = 1, Tune.BREATHS[number] do
		local at = unrest.Crystals[unrest.Next]
		if not at then break end
		unrest.Next += 1
		Field.Raise(unrest.Field, at, 1, Tune.RILE)
		local start = unrest.Feet or unrest.Pod
		local by = start:Lerp(unrest.Pod, random:NextNumber(Tune.ALONG.Min, Tune.ALONG.Max))
		local off = (at - by) * FLAT
		local along = (by + off.Unit * random:NextNumber(Tune.BESIDE.Min, Tune.BESIDE.Max) - at) * FLAT
		if off.Magnitude < 2 * Tune.BESIDE.Max then along = (unrest.Pod - start) * FLAT end
		along = if along.Magnitude > 1 then along.Unit else Vector3.xAxis
		local from = at + along * TutorialCore.CRYSTAL_FOOT
		plan(unrest, from, along, Tune.MOST, Tune.WIDE, unrest.Clock + (index - 1) * 0.12, false)
	end
	if number == 2 then
		unrest.HotAt = unrest.Clock
		local way = if feet then (unrest.Pod - feet) * FLAT else Vector3.zero
		local under = if feet then Workspace:Raycast(feet + UP, UP * -12, unrest.Params) else nil
		if feet and under and way.Magnitude > Tune.LONG then
			local floor = under.Position
			local ahead, after = way.Unit, Tune.AFTER
			for side = -1, 1, 2 do
				local out = ahead:Cross(UP) * (side * random:NextNumber(after.Side.Min, after.Side.Max))
				local from = floor - ahead * (after.Behind * random:NextNumber(0.5, 1.2)) + out
				local along = (ahead + out.Unit * 0.12).Unit
				plan(unrest, from, along, after.Long, Tune.WIDE * after.Wide, unrest.Clock + 0.1, false)
			end
		end
	end
	table.sort(unrest.Waiting, function(a: TLength, b: TLength): boolean
		return a.OpensAt < b.OpensAt
	end)
end

-- They are gone: its light goes out, the bricks settle and nothing more opens.
function Unrest.Calm(unrest: TUnrest)
	if unrest.CalmAt then return end
	unrest.CalmAt = unrest.Clock
	table.clear(unrest.Waiting)
	table.clear(unrest.Due)
	for _, brick in unrest.Bricks do
		brick.IsStill = false
	end
end

-- Whether a brick of the floor at `at` could come loose there.
local function isLoose(at: Vector3): boolean
	local floor = coreBlocks.Read(at)
	return floor ~= nil and math.abs(floor.At.Y - at.Y) <= LEVEL
end

-- The joint laid on the floor under it, its light's width across `along`. False where the floor steps up or down.
local function lay(unrest: TUnrest, joint: TJoint, along: Vector3): boolean
	if joint.Attachment then return true end
	local hit = Workspace:Raycast(joint.At + UP * 4, UP * -9, unrest.Params)
	if not hit or math.abs(hit.Position.Y - joint.At.Y) > Tune.STEP or hit.Normal.Y < 0.8 then return false end
	local ahead = (along - hit.Normal * along:Dot(hit.Normal)).Unit
	local attachment = Instance.new("Attachment")
	-- A Beam that does not face the eye runs along its Attachment's X and is as wide as its Y.
	attachment.CFrame = unrest.Host.CFrame:ToObjectSpace(
		CFrame.fromMatrix(hit.Position + hit.Normal * Tune.LIFT, ahead, ahead:Cross(hit.Normal))
	)
	attachment.Parent = unrest.Host
	joint.At = hit.Position
	joint.Attachment = attachment
	-- With no floor of its own beside it to break (a prop stands there) it stays shut: light with no bricks is a line.
	local beside = along:Cross(UP) * (1.5 * Tune.CELL)
	if not isLoose(joint.At + beside) and not isLoose(joint.At - beside) then
		joint.Wide = math.min(joint.Wide, Tune.WIDE * Tune.SHUT)
	end
	return true
end

type TLayer = { Wide: number, Seen: number, Over: number }

local function newBeam(unrest: TUnrest, a: TJoint, b: TJoint, layer: TLayer, color: Color3, emits: number): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a.Attachment, b.Attachment
	beam.FaceCamera = false
	-- Broken, not flowing: it turns at its joints.
	beam.Segments = 3
	beam.CurveSize0, beam.CurveSize1 = 0, 0
	beam.Texture = SOFT
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureSpeed = 0
	beam.LightInfluence = 0
	beam.LightEmission = emits
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new(1)
	beam.ZOffset = layer.Over
	beam.Width0, beam.Width1 = 0, 0
	beam.Parent = unrest.Host
	return beam
end

-- The light standing up out of a split at `at`.
local function newAir(unrest: TUnrest, at: Vector3): Beam
	local random = unrest.Random
	local foot, top = Instance.new("Attachment"), Instance.new("Attachment")
	foot.WorldPosition = at
	top.WorldPosition = at + UP * random:NextNumber(Tune.AIR.Min, Tune.AIR.Max)
	foot.Parent, top.Parent = unrest.Host, unrest.Host
	foot.WorldPosition = at
	top.WorldPosition = at + UP * random:NextNumber(Tune.AIR.Min, Tune.AIR.Max)
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = foot, top
	beam.FaceCamera = true
	beam.Segments = 6
	beam.Texture = SOFT
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureSpeed = 0
	beam.LightInfluence, beam.LightEmission = 0, 1
	beam.Color = ColorSequence.new(VIOLET)
	beam.Width0, beam.Width1 = Tune.LONG * 0.9, Tune.LONG * 1.5
	beam.Transparency = NumberSequence.new(1)
	beam.Parent = unrest.Host
	return beam
end

-- A brick of the floor by the split at `at`, whose light is `toward` it, loose from now on. None where one is already, over a drop
-- or in the commander's way. Returns whether one came.
local function loosen(unrest: TUnrest, due: TDue): boolean
	local at, toward = due.At, due.Toward
	local random, cell = unrest.Random, Tune.CELL
	local size = SIZES[random:NextInteger(1, #SIZES)]
	local x0, z0 = math.floor(at.X / cell) * cell, math.floor(at.Z / cell) * cell
	local wideX, wideZ = size[1] * cell, size[2] * cell
	local middle = Vector3.new(x0 + wideX / 2, at.Y, z0 + wideZ / 2)
	local fromPod = ((middle - unrest.Pod) * FLAT).Magnitude
	if fromPod < Tune.WALL or not isOffLane(unrest, middle, Tune.LANE + cell) then return false end
	if not isClear(unrest, middle) then return false end
	for x = 1, size[1] do
		for z = 1, size[2] do
			if unrest.Taken[keyOf(x0 + (x - 0.5) * cell, z0 + (z - 0.5) * cell)] then return false end
		end
	end
	local floor = coreBlocks.Read(middle)
	if not floor or math.abs(floor.At.Y - at.Y) > LEVEL then return false end
	floor.Color = coreBlocks.Toned(floor.Color, 0.1)
	local block = coreBlocks.Take(floor, Vector3.new(wideX, random:NextNumber(Tune.DEEP.Min, Tune.DEEP.Max), wideZ))
	if not block then return true end
	for x = 1, size[1] do
		for z = 1, size[2] do
			unrest.Taken[keyOf(x0 + (x - 0.5) * cell, z0 + (z - 0.5) * cell)] = true
		end
	end
	if random:NextNumber() < Tune.LOOSE and wideX * wideZ < 9 then
		local out = (Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)) - toward) * 7
		coreBlocks.Place(block, block.Rest + UP)
		coreBlocks.Throw(block, out + UP * random:NextNumber(20, 32), random:NextNumber(3, 7))
		return true
	end
	-- Turned on the edge away from the light, a good way off square to it.
	local skewed = CFrame.Angles(0, random:NextNumber(-Tune.SKEW, Tune.SKEW), 0):VectorToWorldSpace(toward)
	local reach = math.abs(skewed.X) * wideX / 2 + math.abs(skewed.Z) * wideZ / 2
	local isSunk = random:NextNumber() < Tune.SINKS
	local tip = random:NextNumber(Tune.TIP.Min, Tune.TIP.Max)
	local isAcross = math.abs(toward.X) > math.abs(toward.Z)
	local long, tall = if isAcross then wideZ else wideX, block.Size.Y
	-- Spread wide over that side, its heart where the side comes up out of the floor.
	local side = Instance.new("Texture")
	side.Texture = GLOW
	side.Color3 = SIDE
	side.Transparency = 1
	side.StudsPerTileU, side.StudsPerTileV = long * 1.9, tall * 1.7
	side.OffsetStudsU, side.OffsetStudsV = long * 0.45, tall * 0.15
	side.Face = if isAcross
		then (if toward.X > 0 then Enum.NormalId.Right else Enum.NormalId.Left)
		else (if toward.Z > 0 then Enum.NormalId.Back else Enum.NormalId.Front)
	side.Parent = block.Part
	table.insert(unrest.Bricks, {
		Block = block,
		Side = side,
		SideLit = 0,
		Down = due.Down,
		Heat = 0,
		Hinge = floor.At - skewed * reach,
		Axis = skewed:Cross(UP),
		Tip = if isSunk then -tip * 0.5 else tip,
		Up = if isSunk then 0 else random:NextNumber(Tune.UP.Min, Tune.UP.Max),
		RisesAt = math.max(unrest.Clock, due.OpensAt),
		IsStill = false,
	})
	return true
end

-- The next length of a split opened: its light, still nothing, and the bricks along it.
local function open(unrest: TUnrest, length: TLength)
	local split = length.Split
	if split.HasEnded then return end
	local joints, index = split.Joints, length.Index
	local a, b = joints[index], joints[index + 1]
	local after = joints[index + 2]
	local along = ((b.At - a.At) * FLAT).Unit
	local on = if after then ((after.At - a.At) * FLAT).Unit else along
	local isLaid = lay(unrest, a, along)
	-- Each is looked for at the height of the one before it.
	b.At = Vector3.new(b.At.X, a.At.Y, b.At.Z)
	if not isLaid or not lay(unrest, b, on) then
		split.HasEnded = true
		return
	end
	-- On the highest tier alone: a beam a length, for the faintest of it.
	if fxBudget.Share() >= 1 then length.Halo = newBeam(unrest, a, b, Tune.HALO, VIOLET, 1) end
	length.Shade = newBeam(unrest, a, b, Tune.SHADE, SHADE, 0)
	length.Light = newBeam(unrest, a, b, Tune.LIGHT, VIOLET, 1)
	if length.Down < Tune.HOT_DOWN then length.Core = newBeam(unrest, a, b, Tune.CORE, HOT, 1) end
	local middle = (a.At + b.At) / 2
	if length.Bricks > 0 and index % Tune.AIR_EVERY == 0 then length.Air = newAir(unrest, middle) end
	if index % Tune.LAMP_EVERY == 1 and unrest.Lamps < Tune.LAMPS then
		unrest.Lamps += 1
		local spot = Instance.new("Attachment")
		spot.Position = unrest.Host.CFrame:PointToObjectSpace(middle + UP)
		spot.Parent = unrest.Host
		local lamp = Instance.new("PointLight")
		lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = VIOLET, Tune.LAMP_RANGE, 0, false
		lamp.Parent = spot
		length.Lamp = lamp
	end
	table.insert(unrest.Opened, length)

	local random = unrest.Random
	local across = along:Cross(UP)
	local tries = length.Bricks * fxBudget.Share()
	for side = -1, 1, 2 do
		local count = math.floor(tries + random:NextNumber())
		for _ = 1, count do
			local share = random:NextNumber()
			local half = (a.Wide + (b.Wide - a.Wide) * share) / 2
			local out = across * side
			local off = half * random:NextNumber(0.1, 1) + random:NextNumber(0, 1)
			table.insert(unrest.Due, {
				At = a.At:Lerp(b.At, share) + out * off,
				Toward = -out,
				Down = length.Down,
				OpensAt = unrest.Clock + random:NextNumber(0, 0.16),
			})
		end
	end
	if index == 1 then siegeFx.Chips(a.At, Tune.CHIPS, TutorialCore.VIOLET) end
end

-- `beam` drawn `layer`'s share of its joints' width, `share` of the way open, `seen` of it seen.
local function draw(beam: Beam, layer: TLayer, a: TJoint, b: TJoint, share: number, seen: number)
	beam.Width0, beam.Width1 = a.Wide * layer.Wide * share, b.Wide * layer.Wide * share
	beam.Transparency = NumberSequence.new(1 - layer.Seen * seen)
end

-- How hot it is `down` a split when the heat is `heat` of the way up, in steps.
local function heatAt(down: number, heat: number): number
	return math.round(heat * math.max(1 - down / Tune.HOT_DOWN, 0) * Tune.STEPS) / Tune.STEPS
end

local function stepLength(unrest: TUnrest, length: TLength, lit: number, heat: number)
	local steps = Tune.STEPS
	local share = math.clamp((unrest.Clock - length.OpensAt) / Tune.OPEN, 0, 1)
	share = math.round((1 - (1 - share) ^ 2) * steps) / steps
	local hot = heatAt(length.Down, heat)
	if share == length.Open and lit == length.Lit and hot == length.Heat then return end
	length.Open, length.Lit, length.Heat = share, lit, hot
	local joints = length.Split.Joints
	local a, b = joints[length.Index], joints[length.Index + 1]
	local color = ColorSequence.new(VIOLET:Lerp(HOT, hot * Tune.HOT_LIGHT))
	if length.Halo then
		draw(length.Halo, Tune.HALO, a, b, share, lit)
		length.Halo.Color = color
	end
	-- The depth stays when the light has gone, fainter.
	if length.Shade then draw(length.Shade, Tune.SHADE, a, b, share, 0.6 + 0.4 * math.min(lit, 1)) end
	if length.Light then
		-- Only cracked there, not open: next to no light comes out.
		local room = math.clamp((a.Wide + b.Wide) / Tune.WIDE - 0.2, 0.1, 1)
		draw(length.Light, Tune.LIGHT, a, b, share, lit * room)
		length.Light.Color = color
	end
	if length.Core then draw(length.Core, Tune.CORE, a, b, share, hot * math.min(lit, 1)) end
	local air = length.Air
	if air then
		local clear = 1 - Tune.AIR_SEEN * share * lit
		air.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, clear),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
	local lamp = length.Lamp
	if lamp then
		lamp.Brightness = Tune.LAMP * share * math.min(lit, 1)
		lamp.Color = VIOLET:Lerp(HOT, hot * 0.5)
	end
end

local function overshoot(u: number): number
	local t = u - 1
	return 1 + (Tune.OVERSHOOT + 1) * t * t * t + Tune.OVERSHOOT * t * t
end

-- One brick up out of the floor, shaken by a breath, and settling once it is calm.
local function stepBrick(unrest: TUnrest, brick: TBrick)
	local clock = unrest.Clock
	local age = clock - brick.RisesAt
	if age < 0 then return end
	local share = if age < Tune.RISE then overshoot(age / Tune.RISE) else 1
	local tip = brick.Tip
	local since = clock - unrest.BreathAt
	local isShaken = since < Tune.JOLT_SECONDS and age > since
	if isShaken then
		local left = 1 - since / Tune.JOLT_SECONDS
		tip += Tune.JOLT * left * left * math.sin(since * 30 + brick.RisesAt * 9)
	end
	local calmAt = unrest.CalmAt
	local calm = if calmAt then math.clamp((clock - calmAt) / Tune.COOL, 0, 1) else 0
	if calmAt then
		share *= 1 + (Tune.SETTLED - 1) * calm * calm * (3 - 2 * calm)
	end
	local block, hinge = brick.Block, brick.Hinge
	coreBlocks.Place(
		block,
		CFrame.new(hinge + UP * (brick.Up * share))
			* CFrame.fromAxisAngle(brick.Axis, tip * share)
			* CFrame.new(-hinge)
			* block.Rest
	)
	brick.IsStill = age >= Tune.RISE and not isShaken and (not calmAt or calm == 1)
end

-- What stands between `eye` and the pod goes down again, and no light stands in the air by it (a new shot's first frame).
local function clearView(unrest: TUnrest, eye: Vector3)
	local way = (unrest.Pod - eye) * FLAT
	for _, length in unrest.Opened do
		local air = length.Air
		if air and ((length.Split.Joints[length.Index].At - eye) * FLAT).Magnitude < Tune.NEAR * 2 then
			air.Enabled = false
		end
	end
	local bricks = unrest.Bricks
	for index = #bricks, 1, -1 do
		local brick = bricks[index]
		local off = (brick.Hinge - eye) * FLAT
		local share = math.clamp(off:Dot(way) / math.max(way:Dot(way), 1), 0, 1)
		if off.Magnitude > Tune.NEAR and (off - way * share).Magnitude > Tune.BETWEEN then continue end
		coreBlocks.Free(brick.Block)
		bricks[index] = bricks[#bricks]
		bricks[#bricks] = nil
	end
end

function Unrest.Step(unrest: TUnrest, dt: number)
	unrest.Clock += dt
	local clock = unrest.Clock
	local waiting = unrest.Waiting
	local first = waiting[1]
	if first and first.OpensAt <= clock then
		table.remove(waiting, 1)
		-- One a frame: late on a slow device, its opening starts then.
		first.OpensAt = clock
		open(unrest, first)
	end
	local due = unrest.Due
	local made = 0
	for index = #due, 1, -1 do
		if made >= Tune.A_FRAME then break end
		if due[index].OpensAt > clock then continue end
		if loosen(unrest, table.remove(due, index) :: TDue) then
			made += 1
		end
	end

	if not unrest.IsOut then
		local calmAt, hotAt = unrest.CalmAt, unrest.HotAt
		local left = if calmAt then 1 - math.clamp((clock - calmAt) / Tune.COOL, 0, 1) else 1
		local surge = 1 - math.clamp((clock - unrest.BreathAt) / Tune.FALL, 0, 1)
		local lit = left * (1 - Tune.SURGE * (1 - surge * surge))
		lit = math.round(lit * Tune.STEPS) / Tune.STEPS
		local heat = if hotAt then math.clamp((clock - hotAt) / Tune.HEAT, 0, 1) else 0
		for _, length in unrest.Opened do
			stepLength(unrest, length, lit, heat)
		end
		for _, brick in unrest.Bricks do
			if clock < brick.RisesAt then continue end
			local hot = heatAt(brick.Down, heat)
			if lit == brick.SideLit and hot == brick.Heat then continue end
			brick.SideLit, brick.Heat = lit, hot
			brick.Side.Transparency = 1 - Tune.SIDE_SEEN * lit
			brick.Side.Color3 = SIDE:Lerp(SIDE_HOT, hot * Tune.HOT_LIGHT)
		end
		unrest.IsOut = calmAt ~= nil and left == 0
	end
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else unrest.Eye
	if (eye - unrest.Eye).Magnitude > Tune.CUT then clearView(unrest, eye) end
	unrest.Eye = eye
	for _, brick in unrest.Bricks do
		if not brick.IsStill then stepBrick(unrest, brick) end
	end
	coreBlocks.Step(dt)
end

-- The bricks it takes built ahead, a few a call: true once they are.
function Unrest.Warm(): boolean
	return coreBlocks.Warm(math.floor(Tune.WARM * fxBudget.Share()))
end

-- What it has standing now: its lengths, its bricks and its lamps (its film's and the bench's count).
function Unrest.Count(unrest: TUnrest): (number, number, number)
	return #unrest.Opened, #unrest.Bricks, unrest.Lamps
end

function Unrest.Destroy(unrest: TUnrest)
	for _, brick in unrest.Bricks do
		coreBlocks.Free(brick.Block)
	end
	table.clear(unrest.Bricks)
	coreBlocks.Clear()
	coreBlocks.Step(0)
	unrest.Folder:Destroy()
	table.clear(unrest.Waiting)
	table.clear(unrest.Opened)
end

return Unrest
