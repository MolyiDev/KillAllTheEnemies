-- The breaker's charge before a strike (breakerShow), after Doomsday's and the Orbital Cannon's (doomRayFx, VFX.md 67): a
-- ball of light swelling between the fork's tips with comets of light spiralling into it, faster and faster; lightning
-- climbing between the prongs as up a lab's two rods; a square frame opening across the aim at each click of the hammer; and in
-- the last and longest of them the pebbles round it lifting off the floor and lightning jumping from the ball to the sand.
-- A breath before the strike all of it draws in and goes dark; the strike goes through the frames. All of it hangs on the
-- numbers it is stepped with.
local Workspace = game:GetService("Workspace")
local breakerBlast = require(script.Parent.breakerBlast)
local breakerFrames = require(script.Parent.breakerFrames)
local breakerRay = require(script.Parent.breakerRay)
local siegeFx = require(script.Parent.siegeFx)

local breakerCharge = {}

local WHITE = Color3.new(1, 1, 1)
local PALE = Color3.fromRGB(176, 228, 255)
local ICE = Color3.fromRGB(70, 176, 255)
local PAINT = Color3.fromRGB(34, 132, 255)
local DEEP = Color3.fromRGB(24, 92, 236)
local NIGHT = Color3.fromRGB(12, 26, 92)
local UP = Vector3.yAxis
local HIDDEN = CFrame.new(0, -900, 0)
local Tune = table.freeze({
	-- The ball: its size at the end of a charge by which strike it is for, a shell SHELL times its heart, jumping POP of it
	-- at a click and SIP as it drinks a comet, shivering SHIVER of itself.
	FULL = table.freeze({ 1.6, 2.4, 3.3 }),
	SHELL = 1.45,
	AHEAD = 1.2,
	POP = 0.3,
	POP_RATE = 9,
	SIP = 0.05,
	SHIVER = 0.07,
	-- A comet: FLIGHT seconds in from OUT studs round the aim (most of the ring over the ball: under it is the floor),
	-- WHIRL turns on the way, one every EVERY seconds from a charge's start to its end.
	COMETS = 30,
	FLIGHT = NumberRange.new(0.5, 0.78),
	OUT = NumberRange.new(9, 17),
	OUT_BY = table.freeze({ 0.75, 0.9, 1.25 }),
	DEPTH = 5,
	WHIRL = 0.3,
	SQUASH = 0.45,
	EVERY = NumberRange.new(0.026, 0.1),
	COMET = 0.36,
	-- The square frames across the aim: how far past the ball, how wide, and their turn a second (SPIN_MORE times it by the
	-- end). Each opens GATE_POP too big and settles, white-hot for GATE_HOT.
	GATES = table.freeze({
		{ Ahead = 3.6, Size = 6.2, Spin = 1.75, Color = breakerFrames.ICE },
		{ Ahead = 7.2, Size = 8.4, Spin = -1.3, Color = breakerFrames.BLUE },
		{ Ahead = 11.4, Size = 10.8, Spin = 1.05, Color = breakerFrames.ICE },
	}),
	SPIN_MORE = 3.2,
	GATE_POP = 0.5,
	GATE_POP_RATE = 13,
	GATE_HOT = 0.14,
	GATE_CLEAR = 0.12,
	-- Struck, they flare white, swell FLARE of their size and are gone in FLARE_SECONDS, one after the next.
	FLARE = 0.4,
	FLARE_SECONDS = 0.3,
	FLARE_GAP = 0.035,
	-- The lightning between the prongs: ARCS of them climbing from ARC_LOW to ARC_HIGH (the fork's own height, at rest) in
	-- ARC_SECONDS (its start's and its end's), drawn again every ARC_HOLD; the ends ARC_OUT off its middle.
	ARCS = 4,
	ARC_LOW = 19.5,
	ARC_HIGH = 28.4,
	ARC_SECONDS = NumberRange.new(0.32, 0.8),
	ARC_HOLD = 0.045,
	ARC_OUT = 2.5,
	ARC_WIDE = 1.9,
	ARC_BOW = NumberRange.new(2, 5),
	-- From the ball to the floor round it, in the last charge past this share of it.
	FORKS = 3,
	FORKS_FROM = 0.3,
	FORK_REACH = NumberRange.new(4, 15),
	FORK_HOLD = NumberRange.new(0.05, 0.1),
	FORK_REST = NumberRange.new(0.04, 0.22),
	FORK_WIDE = 2.4,
	-- The pebbles: how many, how far off the ray's line, how high they hang, from which share of the last charge.
	PEBBLES = 26,
	PEBBLE_OUT = 11,
	PEBBLE_HIGH = NumberRange.new(2.5, 9),
	PEBBLE_FROM = 0.12,
	-- A light over all of it.
	LIGHT = 0.35,
	LIGHT_RANGE = 34,
})

type TComet = {
	Part: Part,
	Trail: Trail,
	Born: number,
	Seconds: number,
	Angle: number,
	Out: number,
	Depth: number,
	Hand: number,
	IsOn: boolean,
}
type TBolt = { A: Attachment, B: Attachment, Beam: Beam, NextAt: number, IsOn: boolean, Phase: number }
type TGate = { Frame: breakerFrames.TFrame, OpenedAt: number?, FiredAt: number?, Turn: number }
type TPebble = { Part: Part, At: Vector3, High: number, Delay: number, Spin: Vector3 }

export type TCharge = {
	Folder: Folder,
	Heart: Part,
	Shell: Part,
	Light: PointLight,
	Comets: { TComet },
	NextCometAt: number,
	Arcs: { TBolt },
	Forks: { TBolt },
	Gates: { TGate },
	Pebbles: { TPebble },
	PebblesUp: boolean,
	Clock: number,
	Pop: number,
	Size: number,
	IsDark: boolean,
	Aim: CFrame,
	Parts: { BasePart },
	Frames: { CFrame },
}

-- What a step is told: the ball's place and the aim (looking down it), a point of the fork's own rest frame in the
-- world, the floor's height, the way across to the crystal along the floor, how far the charge is (0: none, to 1), which
-- strike it is for, and how far into the breath before it (0 to 1).
export type TStep = {
	Aim: CFrame,
	Fork: (Vector3) -> Vector3,
	FloorY: number,
	Share: number,
	Level: number,
	Hush: number,
}

local random = Random.new()

local function newPart(name: string, parent: Instance, color: Color3, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape or Enum.PartType.Block
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.CFrame = HIDDEN
	part.Parent = parent
	return part
end

local function newBolt(folder: Instance, holder: Instance, index: number): TBolt
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = holder, holder
	local beam = Instance.new("Beam")
	beam.Name = "Bolt"
	beam.Attachment0, beam.Attachment1 = a, b
	beam.FaceCamera = true
	beam.Segments = 6
	beam.LightInfluence = 0
	beam.LightEmission = 1
	beam.Brightness = 2.4
	beam.Color = ColorSequence.new(PALE, WHITE)
	beam.Texture = breakerRay.BOLTS[index % #breakerRay.BOLTS + 1]
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.TextureSpeed = 0
	beam.Transparency = NumberSequence.new(0)
	beam.ZOffset = 0.8
	beam.Enabled = false
	beam.Parent = folder
	return { A = a, B = b, Beam = beam, NextAt = 0, IsOn = false, Phase = index / 7 }
end

-- A charge, unlit.
function breakerCharge.New(parent: Instance): TCharge
	local folder = Instance.new("Folder")
	folder.Name = "BreakerCharge"
	folder.Parent = parent
	local holder = newPart("Ends", folder, WHITE)
	holder.Transparency = 1
	holder.CFrame = CFrame.identity
	local heart = newPart("Heart", folder, WHITE, Enum.PartType.Ball)
	local shell = newPart("Shell", folder, ICE, Enum.PartType.Ball)
	shell.Transparency = 0.55
	local light = Instance.new("PointLight")
	light.Color = ICE
	light.Range = Tune.LIGHT_RANGE
	light.Brightness = 0
	light.Shadows = false
	light.Parent = heart

	local charge: TCharge = {
		Folder = folder,
		Heart = heart,
		Shell = shell,
		Light = light,
		Comets = {},
		NextCometAt = 0,
		Arcs = {},
		Forks = {},
		Gates = {},
		Pebbles = {},
		PebblesUp = false,
		Clock = 0,
		Pop = 0,
		Size = 0,
		IsDark = false,
		Aim = CFrame.identity,
		Parts = {},
		Frames = {},
	}
	for index = 1, Tune.COMETS do
		local part = newPart("Comet", folder, if index % 3 == 0 then PALE else WHITE)
		part.Size = Vector3.one * Tune.COMET
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Position, b.Position = Vector3.new(0, Tune.COMET / 2, 0), Vector3.new(0, -Tune.COMET / 2, 0)
		a.Parent, b.Parent = part, part
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a, b
		trail.FaceCamera = true
		trail.Lifetime = 0.24
		trail.MinLength = 0.05
		trail.LightInfluence = 0
		trail.LightEmission = 0.7
		trail.Brightness = 2
		trail.Color = ColorSequence.new(WHITE, if index % 2 == 0 then PAINT else ICE)
		trail.Transparency = NumberSequence.new(0, 0.2)
		trail.WidthScale = NumberSequence.new(1.25, 0)
		trail.Enabled = false
		trail.Parent = part
		charge.Comets[index] = {
			Part = part,
			Trail = trail,
			Born = 0,
			Seconds = 1,
			Angle = 0,
			Out = 0,
			Depth = 0,
			Hand = 1,
			IsOn = false,
		}
	end
	for index = 1, Tune.ARCS do
		charge.Arcs[index] = newBolt(folder, holder, index)
	end
	for index = 1, Tune.FORKS do
		charge.Forks[index] = newBolt(folder, holder, index)
	end
	for index = 1, #Tune.GATES do
		charge.Gates[index] = { Frame = breakerFrames.New(), OpenedAt = nil, FiredAt = nil, Turn = index * 0.5 }
	end
	for index = 1, Tune.PEBBLES do
		local part = newPart("Pebble", folder, WHITE)
		part.Material = Enum.Material.Plastic
		part.TopSurface = Enum.SurfaceType.Studs
		local size = random:NextNumber(0.5, 1.5)
		part.Size = Vector3.new(size * 1.2, size * 0.8, size)
		charge.Pebbles[index] = { Part = part, At = Vector3.zero, High = 0, Delay = 0, Spin = random:NextUnitVector() }
	end
	return charge
end

-- The hammer clicked back: the ball jumps, and frame `gate` opens (past the last: every one kicks).
function breakerCharge.Click(charge: TCharge, gate: number)
	charge.Pop = 1
	local one = charge.Gates[gate]
	if one then
		one.OpenedAt, one.FiredAt = charge.Clock, nil
		return
	end
	for _, open in charge.Gates do
		if open.OpenedAt then open.OpenedAt = charge.Clock - 0.06 end
	end
end

-- The floor's own pebbles along the line `from` to `to` in `color`, ready to lift.
function breakerCharge.Gather(charge: TCharge, from: Vector3, to: Vector3, color: Color3)
	local offset = to - from
	local side = offset.Unit:Cross(UP)
	for _, pebble in charge.Pebbles do
		local off = random:NextNumber(-1, 1)
		pebble.At = from + offset * random:NextNumber(-0.12, 0.8) + side * (off * Tune.PEBBLE_OUT + math.sign(off) * 2)
		pebble.High = random:NextNumber(Tune.PEBBLE_HIGH.Min, Tune.PEBBLE_HIGH.Max)
		pebble.Delay = random:NextNumber(0, 0.45)
		pebble.Part.Color = color:Lerp(Color3.new(0, 0, 0), random:NextNumber(0, 0.3))
	end
	charge.PebblesUp = true
end

-- Struck: the ray goes through the frames, and what hung in the air is thrown off its line.
function breakerCharge.Fire(charge: TCharge, floorY: number)
	for index, gate in charge.Gates do
		if gate.OpenedAt and not gate.FiredAt then gate.FiredAt = charge.Clock + (index - 1) * Tune.FLARE_GAP end
	end
	for _, comet in charge.Comets do
		comet.IsOn = false
		comet.Trail.Enabled = false
		comet.Part.CFrame = HIDDEN
	end
	if not charge.PebblesUp then return end
	charge.PebblesUp = false
	local from = charge.Aim.Position
	local way = charge.Aim.LookVector
	for _, pebble in charge.Pebbles do
		local at = pebble.Part.Position
		pebble.Part.CFrame = HIDDEN
		if at.Y < floorY + 0.6 then continue end
		local offset = at - from
		local out = offset - way * offset:Dot(way)
		out = if out.Magnitude > 0.5 then out.Unit else UP
		breakerBlast.Rubble(
			at,
			out * random:NextNumber(26, 52) + way * random:NextNumber(10, 40) + UP * random:NextNumber(4, 20),
			pebble.Part.Color,
			floorY
		)
	end
end

local function stepComets(charge: TCharge, step: TStep, count: number): number
	local parts, frames = charge.Parts, charge.Frames
	local level = step.Level
	local clock = charge.Clock
	if step.Share > 0 and step.Hush <= 0 and clock >= charge.NextCometAt then
		local every = Tune.EVERY.Max + (Tune.EVERY.Min - Tune.EVERY.Max) * step.Share
		charge.NextCometAt = clock + every * (if level == #Tune.FULL then 0.8 else 1.15)
		for _, comet in charge.Comets do
			if comet.IsOn then continue end
			comet.IsOn = true
			comet.Born = clock
			comet.Seconds = random:NextNumber(Tune.FLIGHT.Min, Tune.FLIGHT.Max) * (1.15 - 0.4 * step.Share)
			comet.Angle = random:NextNumber(0, 2 * math.pi)
			comet.Out = random:NextNumber(Tune.OUT.Min, Tune.OUT.Max) * Tune.OUT_BY[level]
			comet.Depth = random:NextNumber(-0.4, 1) * Tune.DEPTH
			comet.Hand = if random:NextNumber() < 0.8 then 1 else -1
			comet.Trail:Clear()
			break
		end
	end
	for _, comet in charge.Comets do
		if not comet.IsOn then continue end
		-- The breath: what is still in the air goes in at once.
		local t = (clock - comet.Born) / comet.Seconds + step.Hush
		if t >= 1 then
			comet.IsOn = false
			comet.Trail.Enabled = false
			charge.Size += Tune.SIP * Tune.FULL[level]
			count += 1
			parts[count], frames[count] = comet.Part, HIDDEN
			continue
		end
		local out = comet.Out * (1 - t * t)
		local angle = comet.Angle + comet.Hand * Tune.WHIRL * 2 * math.pi * t ^ 1.7
		local y = math.sin(angle) * out
		if y < 0 then
			y *= Tune.SQUASH
		end
		count += 1
		parts[count] = comet.Part
		frames[count] = step.Aim * CFrame.new(math.cos(angle) * out, y, -comet.Depth * (1 - t))
		-- Lit from its second frame: from where it was parked it would draw a line across the sky.
		if t > 0.06 and not comet.Trail.Enabled then
			comet.Trail:Clear()
			comet.Trail.Enabled = true
		end
	end
	return count
end

local function stepBolt(bolt: TBolt, isOn: boolean, wide: number)
	if bolt.IsOn ~= isOn then
		bolt.IsOn = isOn
		bolt.Beam.Enabled = isOn
	end
	if not isOn then return end
	bolt.Beam.Width0, bolt.Beam.Width1 = wide, wide
end

local function stepArcs(charge: TCharge, step: TStep, dt: number)
	local share = step.Share
	local isOn = share > 0.04 and step.Hush <= 0
	local clock = charge.Clock
	local seconds = Tune.ARC_SECONDS.Max + (Tune.ARC_SECONDS.Min - Tune.ARC_SECONDS.Max) * share
	for index, bolt in charge.Arcs do
		stepBolt(bolt, isOn and index <= 1 + step.Level, Tune.ARC_WIDE * (0.6 + 0.6 * share))
		if not bolt.IsOn then continue end
		bolt.Phase = (bolt.Phase + dt / seconds) % 1
		local high = Tune.ARC_LOW + (Tune.ARC_HIGH - Tune.ARC_LOW) * bolt.Phase
		if clock >= bolt.NextAt then
			bolt.NextAt = clock + Tune.ARC_HOLD
			bolt.Beam.Texture = breakerRay.BOLTS[random:NextInteger(1, #breakerRay.BOLTS)]
			-- Bowed out over the prongs (its ends look that way), or from the side one prong hides it.
			local bow = random:NextNumber(Tune.ARC_BOW.Min, Tune.ARC_BOW.Max) * (0.6 + 0.7 * share)
			bolt.Beam.CurveSize0, bolt.Beam.CurveSize1 = bow, -bow * random:NextNumber(0.6, 1.2)
		end
		local front = if index % 2 == 0 then 1 else -1
		local a = step.Fork(Vector3.new(Tune.ARC_OUT, high, front))
		local b = step.Fork(Vector3.new(-Tune.ARC_OUT, high + 0.4, front))
		local out = (step.Fork(Vector3.new(0, high, front * 2)) - step.Fork(Vector3.new(0, high, front))).Unit
		local across = (b - a).Unit
		bolt.A.WorldCFrame = CFrame.fromMatrix(a, out, across)
		bolt.B.WorldCFrame = CFrame.fromMatrix(b, out, across)
	end

	local isLast = step.Level == #Tune.FULL
	local isForking = isOn and isLast and share > Tune.FORKS_FROM
	for index, bolt in charge.Forks do
		if not isForking then
			stepBolt(bolt, false, 0)
			bolt.NextAt = clock + 0.06 * index
			continue
		end
		if clock < bolt.NextAt then continue end
		if bolt.IsOn then
			-- Two dark frames or more between two strokes.
			stepBolt(bolt, false, 0)
			bolt.NextAt = clock + random:NextNumber(Tune.FORK_REST.Min, Tune.FORK_REST.Max) * (1.3 - share)
			continue
		end
		local angle = random:NextNumber(0, 2 * math.pi)
		local out = random:NextNumber(Tune.FORK_REACH.Min, Tune.FORK_REACH.Max)
		local at = charge.Heart.Position
		local foot = Vector3.new(at.X + math.cos(angle) * out, step.FloorY + 0.1, at.Z + math.sin(angle) * out)
		bolt.A.WorldPosition, bolt.B.WorldPosition = at, foot
		bolt.Beam.Texture = breakerRay.BOLTS[random:NextInteger(1, #breakerRay.BOLTS)]
		bolt.Beam.CurveSize0, bolt.Beam.CurveSize1 = random:NextNumber(-3, 3), random:NextNumber(-3, 3)
		stepBolt(bolt, true, Tune.FORK_WIDE * (0.7 + 0.5 * share))
		bolt.NextAt = clock + random:NextNumber(Tune.FORK_HOLD.Min, Tune.FORK_HOLD.Max)
		siegeFx.Glints(foot + UP * 0.4, 3, PALE)
		siegeFx.Chips(foot + UP * 0.4, 1, ICE)
	end
end

local function stepGates(charge: TCharge, step: TStep, dt: number)
	local clock = charge.Clock
	for index, gate in charge.Gates do
		local spec = Tune.GATES[index]
		local openedAt, firedAt = gate.OpenedAt, gate.FiredAt
		local gone = if firedAt then math.clamp((clock - firedAt) / Tune.FLARE_SECONDS, 0, 1) else 0
		if not openedAt or gone >= 1 then
			gate.OpenedAt, gate.FiredAt = nil, nil
			breakerFrames.Draw(gate.Frame, CFrame.identity, 0, 1, spec.Color)
			continue
		end
		-- Too big as it opens and settling, drawn in and dark in the breath, thrown open by the ray.
		local age = clock - openedAt
		local pop = Tune.GATE_POP * math.exp(-Tune.GATE_POP_RATE * age)
		local isFlaring = firedAt ~= nil and clock >= firedAt
		local flare = if isFlaring then Tune.FLARE * (1 - (1 - gone) ^ 3) else 0
		gate.Turn += spec.Spin * (1 + (Tune.SPIN_MORE - 1) * step.Share) * (1 - step.Hush) * dt
		breakerFrames.Draw(
			gate.Frame,
			step.Aim
				* CFrame.new(0, 0, -spec.Ahead - flare * 3)
				* CFrame.Angles(math.pi / 2, 0, 0)
				* CFrame.Angles(0, gate.Turn, 0),
			spec.Size * (0.66 + 0.17 * step.Level) * (1 + pop + flare) * (1 - 0.25 * step.Hush),
			if isFlaring then Tune.GATE_CLEAR + (1 - Tune.GATE_CLEAR) * gone else Tune.GATE_CLEAR,
			if age < Tune.GATE_HOT or (isFlaring and gone < 0.3)
				then breakerFrames.HOT
				elseif step.Hush > 0 then breakerFrames.NIGHT
				else spec.Color
		)
	end
end

local function stepPebbles(charge: TCharge, step: TStep, count: number): number
	if not charge.PebblesUp then return count end
	local parts, frames = charge.Parts, charge.Frames
	local clock = charge.Clock
	local up = math.clamp((step.Share - Tune.PEBBLE_FROM) / (1 - Tune.PEBBLE_FROM), 0, 1)
	for index, pebble in charge.Pebbles do
		local own = math.clamp((up - pebble.Delay) / (1 - pebble.Delay), 0, 1)
		local high = pebble.High * own * (2 - own) - 0.7 * (1 - math.min(own * 8, 1))
		local shake = 0.05 + 0.16 * step.Share
		local spin = clock * (0.6 + 2.2 * own)
		count += 1
		parts[count] = pebble.Part
		frames[count] = CFrame.new(
			pebble.At.X + math.noise(clock * 9, index) * shake,
			step.FloorY + high + math.sin(clock * 2.4 + index) * 0.25 * own,
			pebble.At.Z + math.noise(clock * 9, index, 7) * shake
		) * CFrame.fromAxisAngle(pebble.Spin, spin * own)
	end
	return count
end

-- One frame of it, `dt` seconds of the match on.
function breakerCharge.Step(charge: TCharge, step: TStep, dt: number)
	charge.Clock += dt
	charge.Aim = step.Aim
	local parts, frames = charge.Parts, charge.Frames
	table.clear(parts)
	table.clear(frames)
	local share, hush = step.Share, step.Hush
	charge.Pop *= math.exp(-Tune.POP_RATE * dt)

	-- Grown on the comets it drinks as much as on the clock: eased to its size, jumped past it by each.
	local wanted = if share > 0 then Tune.FULL[step.Level] * (0.12 + 0.88 * share ^ 1.3) else 0
	charge.Size += (wanted - charge.Size) * (1 - math.exp(-10 * dt))
	local shiver = 1 + Tune.SHIVER * share * math.sin(charge.Clock * 21 * 2 * math.pi) + Tune.POP * charge.Pop
	local size = charge.Size * shiver * (1 - 0.68 * hush)
	local count = 2
	if share <= 0 then
		charge.Size = 0
		parts[1], frames[1] = charge.Heart, HIDDEN
		parts[2], frames[2] = charge.Shell, HIDDEN
	else
		-- In steps: a Size write is a new mesh of a ball.
		local across = math.max(math.round(size * 10) / 10, 0.2)
		if charge.Heart.Size.X ~= across then
			charge.Heart.Size = Vector3.one * across
			charge.Shell.Size = Vector3.one * across * Tune.SHELL
		end
		local at = step.Aim * CFrame.new(0, 0, -Tune.AHEAD)
		parts[1], frames[1] = charge.Heart, at
		parts[2], frames[2] = charge.Shell, at
	end
	local isDark = hush > 0
	if isDark ~= charge.IsDark then
		charge.IsDark = isDark
		charge.Heart.Color = if isDark then DEEP else WHITE
		charge.Shell.Color = if isDark then NIGHT else ICE
	end
	local bright = math.round(Tune.LIGHT * share * (1 - hush) * 40) / 40
	if charge.Light.Brightness ~= bright then charge.Light.Brightness = bright end

	count = stepComets(charge, step, count)
	stepGates(charge, step, dt)
	count = stepPebbles(charge, step, count)
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	stepArcs(charge, step, dt)
	-- With no charge the ball's light is its owner's: what is left of it burns at the ray's mouth.
	if share > 0 then breakerBlast.Ball(parts[1].Position, if hush > 0 then 0 else share, step.Level) end
end

function breakerCharge.Free(charge: TCharge)
	for _, gate in charge.Gates do
		breakerFrames.Free(gate.Frame)
	end
	charge.Folder:Destroy()
end

return breakerCharge
