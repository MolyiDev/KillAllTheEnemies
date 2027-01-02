-- The deep giants' charge before their ray: the breaker's (breakerCharge, VFX.md 131) at a giant's size and in his violet. A ball of light swells at his Heart on comets that
-- are drawn into it, faster and faster; a square frame opens across the aim at each step; lightning jumps from the ball to what he is made of round it;
-- pebbles of the floor lift along the line it will burn; and the view dims a little. A breath: all of it draws in and goes dark. Then one white frame, and the ray goes
-- through the frames, which fly open. All of it hangs on the numbers it is stepped with, and at rest nothing of it is written.
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local breakerFrames = require(script.Parent.breakerFrames)
local breakerRay = require(script.Parent.breakerRay)
local coreBlocks = require(script.Parent.coreBlocks)
local creatureFx = require(script.Parent.creatureFx)
local deepLayers = require(script.Parent.deepLayers)
local deepRay = require(script.Parent.deepRay)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local deepCharge = {}

local UP = Vector3.yAxis
local HIDDEN = CFrame.new(0, -900, 0)
local WHITE = Color3.new(1, 1, 1)
local COLORS = deepRay.COLORS
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp

local function lit(color: Color3, times: number): Color3
	return Color3.new(color.R * times, color.G * times, color.B * times)
end
local HOT, NIGHT = lit(COLORS.Pale, 1.6), COLORS.Night
-- The ball in the breath: Neon's own violets come out blue that dark.
local DARK_HEART, DARK_SHELL = Color3.fromRGB(46, 8, 54), Color3.fromRGB(104, 26, 118)

local Tune = table.freeze({
	-- The ball: as wide as this by the end, its shell so much wider, this far before his Heart; jumping POP of itself at a step and SIP as it drinks a comet.
	FULL = 5.4,
	SHELL = 1.4,
	AHEAD = 2.6,
	POP = 0.3,
	POP_RATE = 9,
	SIP = 0.03,
	SHIVER = 0.06,
	-- A comet: so long in from so far off, some of a turn on the way; one every so often from the charge's start to its end.
	COMETS = 26,
	FLIGHT = NumberRange.new(0.42, 0.7),
	OUT = NumberRange.new(15, 27),
	DEPTH = 9,
	WHIRL = 0.3,
	SQUASH = 0.5,
	EVERY = NumberRange.new(0.024, 0.085),
	COMET = 0.5,
	-- The square frames: how far past the ball, how wide, their turn a second. Each opens too big and white, and settles.
	GATES = table.freeze({
		{ Ahead = 4, Size = 7, Spin = 1.75, Color = lit(COLORS.Hue, 1.7) },
		{ Ahead = 8, Size = 9, Spin = -1.3, Color = lit(COLORS.Paint, 1.8) },
		{ Ahead = 12.5, Size = 11, Spin = 1.05, Color = lit(COLORS.Hue, 1.7) },
	}),
	SPIN_MORE = 3.2,
	GATE_POP = 0.5,
	GATE_POP_RATE = 13,
	GATE_HOT = 0.12,
	GATE_CLEAR = 0.14,
	FLARE = 0.5,
	FLARE_SECONDS = 0.26,
	FLARE_GAP = 0.035,
	-- Lightning from the ball to the stone round it.
	BOLTS = 4,
	BOLT_OUT = NumberRange.new(7, 13),
	BOLT_WIDE = 2.6,
	BOLT_HOLD = NumberRange.new(0.05, 0.1),
	BOLT_REST = NumberRange.new(0.05, 0.24),
	-- The pebbles: how many, of what size, how far off its line, how high, from what share of the charge on.
	PEBBLES = 26,
	PEBBLE = NumberRange.new(0.7, 1.5),
	PEBBLE_OUT = 6,
	PEBBLE_HIGH = NumberRange.new(2, 7.5),
	PEBBLE_FROM = 0.15,
	READS = 4,
	-- The view at most: brightness, contrast, saturation. And the white of the shot, gone at its rate.
	DIM = Vector3.new(-0.1, 0.12, -0.08),
	DIM_TINT = Color3.fromRGB(222, 206, 255),
	DIM_RATE = 9,
	WHITE = 0.24,
	WHITE_RATE = 12,
	STEPS = 40,
	-- Off the ball a second, from the charge's start to its end.
	ARCS = NumberRange.new(10, 52),
	SPAT = NumberRange.new(4, 22),
	GLOW = 14,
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
type TGate = { Frame: breakerFrames.TFrame, OpenedAt: number?, FiredAt: number?, Turn: number }
type TBolt = { A: Attachment, B: Attachment, Beam: Beam, NextAt: number, IsOn: boolean }
type TPebble = { Block: coreBlocks.TBlock, High: number, Delay: number, Spin: Vector3 }
type TKit = {
	Folder: Folder,
	Heart: Part,
	Shell: Part,
	Comets: { TComet },
	Gates: { TGate },
	Bolts: { TBolt },
	Off: { [string]: ParticleEmitter },
	Host: Attachment,
}
-- What a step is told: where the light comes out, looking down its first leg; how far the charge is (0 to 1), which of its steps it is in, and how far into the
-- breath (0 to 1).
export type TStep = { Aim: CFrame, Share: number, Level: number, Hush: number }

local kit: TKit? = nil
local pebbles: { TPebble } = {}
-- Cells of the floor still to be looked at, a few a frame.
local spots: { Vector3 } = {}
local clock, nextComet, size, pop, level = 0, 0, 0, 0, 0
local isOn, isDark = false, false
-- What it is this frame, told by whoever's ray it is before the Step (Tell), and for how long nothing was.
local told: TStep? = nil
local quiet = 0
local dimShare = 1
local shownRate = -1
local view: ColorCorrectionEffect? = nil
local dimWanted, dim, white, viewShown = 0, 0, 0, 0
local parts: { BasePart }, frames: { CFrame } = {}, {}
local random = Random.new()

local function newPart(name: string, parent: Instance, color: Color3, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape or Enum.PartType.Block
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.CFrame = HIDDEN
	part.Parent = parent
	return part
end

local function build(): TKit
	local found = kit
	if found then return found end
	local folder = Instance.new("Folder")
	folder.Name = "DeepCharge"
	local heart = newPart("Heart", folder, WHITE, Enum.PartType.Ball)
	local shell = newPart("Shell", folder, COLORS.Hue, Enum.PartType.Ball)
	shell.Transparency = 0.5
	local comets, gates, bolts = {}, {}, {}
	for index = 1, Tune.COMETS do
		local part = newPart("Comet", folder, if index % 3 == 0 then COLORS.Pale else WHITE)
		part.Size = Vector3.one * Tune.COMET
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Position, b.Position = Vector3.new(0, Tune.COMET / 2, 0), Vector3.new(0, -Tune.COMET / 2, 0)
		a.Parent, b.Parent = part, part
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a, b
		trail.FaceCamera = true
		trail.Lifetime = 0.2
		trail.MinLength = 0.05
		trail.LightInfluence = 0
		trail.LightEmission = 0.7
		trail.Brightness = 1.8
		trail.Color = ColorSequence.new(COLORS.Pale, if index % 2 == 0 then COLORS.Paint else COLORS.Hue)
		trail.Transparency = NumberSequence.new(0, 0.2)
		trail.WidthScale = NumberSequence.new(1.25, 0)
		trail.Enabled = false
		trail.Parent = part
		comets[index] =
			{ Part = part, Trail = trail, Born = 0, Seconds = 1, Angle = 0, Out = 0, Depth = 0, Hand = 1, IsOn = false }
	end
	for index = 1, #Tune.GATES do
		gates[index] = { Frame = breakerFrames.New(), OpenedAt = nil, FiredAt = nil, Turn = index * 0.5 }
	end
	local holder = newPart("Ends", folder, WHITE)
	holder.Transparency = 1
	holder.CFrame = CFrame.identity
	for index = 1, Tune.BOLTS do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent = holder, holder
		local beam = Instance.new("Beam")
		beam.Name = "Bolt"
		beam.Attachment0, beam.Attachment1 = a, b
		beam.FaceCamera = true
		beam.Segments = 6
		beam.LightInfluence, beam.LightEmission, beam.Brightness = 0, 1, 2
		beam.Color = ColorSequence.new(WHITE, COLORS.Rose)
		beam.Texture = breakerRay.BOLTS[index % #breakerRay.BOLTS + 1]
		beam.TextureMode, beam.TextureLength, beam.TextureSpeed = Enum.TextureMode.Stretch, 1, 0
		beam.Transparency = NumberSequence.new(0)
		beam.Width0, beam.Width1 = Tune.BOLT_WIDE, Tune.BOLT_WIDE
		beam.ZOffset = 1.5
		beam.Enabled = false
		beam.Parent = folder
		bolts[index] = { A = a, B = b, Beam = beam, NextAt = 0, IsOn = false }
	end
	-- What comes off it: its halo, bars of light cracking off it, voxels spat that fall.
	local host = burstHost.New("DeepChargeBall")
	local off: { [string]: ParticleEmitter } = {}
	local glow = creatureFx.NewEmitter("Glow", creatureFx.SPRITES.SOFT, host)
	glow.Lifetime = NumberRange.new(0.1, 0.14)
	glow.Speed = NumberRange.new(0)
	glow.Size = numbers({ 0, 12, 0.5, 14, 1, 11 })
	glow.Transparency = numbers({ 0, 0.6, 0.5, 0.66, 1, 1 })
	glow.Color = ramp(COLORS.Hue, COLORS.Deep)
	glow.LightEmission = 0.8
	glow.Brightness = 1.4
	glow.LockedToPart = true
	off.Glow = glow
	local arcs = creatureFx.NewEmitter("Arcs", creatureFx.SPRITES.BLOCK, host)
	arcs.SpreadAngle = Vector2.new(180, 180)
	arcs.Orientation = Enum.ParticleOrientation.VelocityParallel
	arcs.Squash = numbers({ 0, -3, 1, -3 })
	arcs.Lifetime = NumberRange.new(0.07, 0.13)
	arcs.Speed = NumberRange.new(34, 70)
	arcs.Drag = 10
	arcs.Size = numbers({ 0, 0.8, 0.3, 3.6, 1, 0.5 })
	arcs.Transparency = numbers({ 0, 0, 0.6, 0.2, 1, 1 })
	arcs.Color = ramp(WHITE, COLORS.Pale, COLORS.Hue)
	arcs.LightEmission = 1
	arcs.Brightness = 2
	arcs.ZOffset = 2
	arcs.LockedToPart = true
	off.Arcs = arcs
	local spat = creatureFx.NewEmitter("Spat", creatureFx.SPRITES.BLOCK, host)
	spat.SpreadAngle = Vector2.new(180, 180)
	spat.Lifetime = NumberRange.new(0.4, 0.7)
	spat.Speed = NumberRange.new(14, 34)
	spat.Drag = 1.5
	spat.Acceleration = Vector3.new(0, -30, 0)
	spat.Size = numbers({ 0, 0.6, 0.3, 1.1, 1, 0 })
	spat.Color = deepRay.LIGHT
	spat.LightEmission = 0.5
	spat.Brightness = 1.5
	off.Spat = spat
	folder.Parent = Workspace.Terrain
	local made = {
		Folder = folder,
		Heart = heart,
		Shell = shell,
		Comets = comets,
		Gates = gates,
		Bolts = bolts,
		Off = off,
		Host = host,
	}
	kit = made
	return made
end

-- Off the ball, a second.
local function rates(made: TKit, share: number)
	local step = math.ceil(share * 6) / 6
	if step == shownRate then return end
	shownRate = step
	local thin = math.max(fxBudget.Share(), 0.4)
	for _, emitter in made.Off do
		emitter.Enabled = step > 0
	end
	made.Off.Glow.Rate = Tune.GLOW * thin
	made.Off.Arcs.Rate = (Tune.ARCS.Min + (Tune.ARCS.Max - Tune.ARCS.Min) * step) * thin
	made.Off.Spat.Rate = (Tune.SPAT.Min + (Tune.SPAT.Max - Tune.SPAT.Min) * step) * thin
end

local function freePebbles(throws: ((pebble: TPebble) -> ())?)
	for _, pebble in pebbles do
		if throws then
			throws(pebble)
		else
			coreBlocks.Free(pebble.Block)
		end
	end
	table.clear(pebbles)
	table.clear(spots)
end

-- A charge begins; the floor's own pebbles lie along `from` to `to`, where it will burn. `dims`: how much of its dark the view takes, less where the place is dark
-- itself (1 when left out).
function deepCharge.Begin(from: Vector3, to: Vector3, dims: number?)
	deepCharge.Clear()
	build()
	dimShare = dims or 1
	isOn, level, nextComet, size, pop, quiet = true, 0, 0, 0, 0, 0
	local offset = (to - from) * Vector3.new(1, 0, 1)
	if offset.Magnitude < 4 then return end
	local side = offset.Unit:Cross(UP)
	for _ = 1, math.round(Tune.PEBBLES * math.min(fxBudget.Share(), 1)) do
		local off = random:NextNumber(-1, 1)
		table.insert(spots, from + offset * random:NextNumber(0.05, 1) + side * (off * Tune.PEBBLE_OUT))
	end
end

-- Broken off: all of it is gone at once.
function deepCharge.Clear()
	told = nil
	freePebbles(nil)
	local made = kit
	if not made or not isOn then return end
	isOn = false
	rates(made, 0)
	made.Heart.CFrame, made.Shell.CFrame = HIDDEN, HIDDEN
	for _, comet in made.Comets do
		comet.IsOn = false
		comet.Trail.Enabled = false
		comet.Part.CFrame = HIDDEN
	end
	for _, bolt in made.Bolts do
		bolt.IsOn, bolt.Beam.Enabled = false, false
	end
	for _, gate in made.Gates do
		gate.OpenedAt, gate.FiredAt = nil, nil
		breakerFrames.Draw(gate.Frame, CFrame.identity, 0, 1, NIGHT)
	end
	dimWanted = 0
end

-- The shot: the ray goes through the frames, what hung in the air is thrown off its line, and one white frame.
function deepCharge.Fire(aim: CFrame)
	local made = kit
	if not made then return end
	told = nil
	rates(made, 0)
	made.Heart.CFrame, made.Shell.CFrame = HIDDEN, HIDDEN
	for index, gate in made.Gates do
		if gate.OpenedAt and not gate.FiredAt then gate.FiredAt = clock + (index - 1) * Tune.FLARE_GAP end
	end
	for _, comet in made.Comets do
		comet.IsOn = false
		comet.Trail.Enabled = false
		comet.Part.CFrame = HIDDEN
	end
	for _, bolt in made.Bolts do
		bolt.IsOn, bolt.Beam.Enabled = false, false
	end
	local from, way = aim.Position, aim.LookVector * Vector3.new(1, 0, 1)
	freePebbles(function(pebble)
		local off = pebble.Block.Frame.Position - from
		local out = off - way * off:Dot(way)
		out = out * Vector3.new(1, 0, 1)
		out = if out.Magnitude > 0.3 then out.Unit else UP
		coreBlocks.Throw(
			pebble.Block,
			out * random:NextNumber(20, 44) + way * random:NextNumber(6, 26) + UP * random:NextNumber(12, 34),
			random:NextNumber(4, 12)
		)
	end)
	dimWanted = 0
	white = 1
end

local function stepView(dt: number)
	if dimWanted == 0 and dim == 0 and white == 0 and viewShown == 0 then return end
	dim += (dimWanted - dim) * (1 - math.exp(-Tune.DIM_RATE * dt))
	if dim < 0.01 and dimWanted == 0 then dim = 0 end
	white *= math.exp(-Tune.WHITE_RATE * dt)
	if white < 0.02 then white = 0 end
	local shown = math.round(dim * Tune.STEPS) * 1000 + math.round(white * Tune.STEPS)
	if shown == viewShown then return end
	viewShown = shown
	local made = view or Instance.new("ColorCorrectionEffect")
	if not view then
		made.Name = "DeepChargeView"
		made.Parent = Lighting
		view = made
	end
	local under = dim * (1 - math.min(white * 1.5, 1))
	made.Enabled = shown ~= 0
	made.Brightness = Tune.DIM.X * under + Tune.WHITE * white
	made.Contrast = Tune.DIM.Y * under
	made.Saturation = Tune.DIM.Z * under
	made.TintColor = WHITE:Lerp(Tune.DIM_TINT, under)
end

local function stepComets(made: TKit, step: TStep, ball: CFrame)
	if step.Hush <= 0 and clock >= nextComet then
		nextComet = clock
			+ (Tune.EVERY.Max + (Tune.EVERY.Min - Tune.EVERY.Max) * step.Share) / math.max(fxBudget.Share(), 0.4)
		for _, comet in made.Comets do
			if comet.IsOn then continue end
			comet.IsOn = true
			comet.Born = clock
			comet.Seconds = random:NextNumber(Tune.FLIGHT.Min, Tune.FLIGHT.Max) * (1.15 - 0.4 * step.Share)
			comet.Angle = random:NextNumber(0, 2 * math.pi)
			comet.Out = random:NextNumber(Tune.OUT.Min, Tune.OUT.Max) * (0.75 + 0.35 * step.Share)
			comet.Depth = random:NextNumber(-0.2, 1) * Tune.DEPTH
			comet.Hand = if random:NextNumber() < 0.8 then 1 else -1
			comet.Trail:Clear()
			break
		end
	end
	for _, comet in made.Comets do
		if not comet.IsOn then continue end
		-- The breath: what is still in the air goes in at once, and straight: whipped round so fast its trail has corners.
		local own = (clock - comet.Born) / comet.Seconds
		local t = own + step.Hush
		if t >= 1 then
			comet.IsOn = false
			comet.Trail.Enabled = false
			size += Tune.SIP * Tune.FULL
			table.insert(parts, comet.Part)
			table.insert(frames, HIDDEN)
			continue
		end
		local out = comet.Out * (1 - t * t)
		local angle = comet.Angle + comet.Hand * Tune.WHIRL * 2 * math.pi * math.min(own, 1) ^ 1.7
		local y = math.sin(angle) * out
		if y < 0 then
			y *= Tune.SQUASH
		end
		table.insert(parts, comet.Part)
		table.insert(frames, ball * CFrame.new(math.cos(angle) * out, y, -comet.Depth * (1 - t)))
		-- Lit from its second frame: from where it was parked it would draw a line across the sky.
		if t > 0.06 and not comet.Trail.Enabled then
			comet.Trail:Clear()
			comet.Trail.Enabled = true
		end
	end
end

local function stepGates(made: TKit, step: TStep, dt: number)
	for index, gate in made.Gates do
		local openedAt, firedAt = gate.OpenedAt, gate.FiredAt
		if not openedAt then continue end
		local spec = Tune.GATES[index]
		local gone = if firedAt then math.clamp((clock - firedAt) / Tune.FLARE_SECONDS, 0, 1) else 0
		if gone >= 1 then
			gate.OpenedAt, gate.FiredAt = nil, nil
			breakerFrames.Draw(gate.Frame, CFrame.identity, 0, 1, spec.Color)
			continue
		end
		local age = clock - openedAt
		local isFlaring = firedAt ~= nil and clock >= firedAt
		local flare = if isFlaring then Tune.FLARE * (1 - (1 - gone) ^ 3) else 0
		gate.Turn += spec.Spin * (1 + (Tune.SPIN_MORE - 1) * step.Share) * (1 - step.Hush) * dt
		breakerFrames.Draw(
			gate.Frame,
			step.Aim
				* CFrame.new(0, 0, -Tune.AHEAD - spec.Ahead - flare * 5)
				* CFrame.Angles(math.pi / 2, 0, 0)
				* CFrame.Angles(0, gate.Turn, 0),
			spec.Size * (1 + Tune.GATE_POP * math.exp(-Tune.GATE_POP_RATE * age) + flare) * (1 - 0.25 * step.Hush),
			if isFlaring then Tune.GATE_CLEAR + (1 - Tune.GATE_CLEAR) * gone else Tune.GATE_CLEAR,
			if age < Tune.GATE_HOT or (isFlaring and gone < 0.3) then HOT elseif step.Hush > 0 then NIGHT else spec.Color,
			breakerFrames.THIN
		)
	end
end

local function stepBolts(made: TKit, step: TStep, ball: CFrame)
	local many = if step.Hush > 0 then 0 else step.Level + 1
	for index, bolt in made.Bolts do
		if index > many then
			if bolt.IsOn then
				bolt.IsOn, bolt.Beam.Enabled = false, false
			end
			continue
		end
		if clock < bolt.NextAt then continue end
		bolt.IsOn = not bolt.IsOn
		bolt.Beam.Enabled = bolt.IsOn
		if not bolt.IsOn then
			bolt.NextAt = clock + random:NextNumber(Tune.BOLT_REST.Min, Tune.BOLT_REST.Max) * (1.3 - step.Share)
			continue
		end
		bolt.NextAt = clock + random:NextNumber(Tune.BOLT_HOLD.Min, Tune.BOLT_HOLD.Max)
		-- Out over his ribs, and a little to whoever looks: the stone would hide it.
		local angle = random:NextNumber(-0.3, math.pi + 0.3)
		local out = random:NextNumber(Tune.BOLT_OUT.Min, Tune.BOLT_OUT.Max)
		bolt.A.WorldPosition = ball.Position
		bolt.B.WorldPosition = ball * Vector3.new(math.cos(angle) * out, math.sin(angle) * out * 0.8, 1)
		bolt.Beam.Texture = breakerRay.BOLTS[random:NextInteger(1, #breakerRay.BOLTS)]
		bolt.Beam.CurveSize0, bolt.Beam.CurveSize1 = random:NextNumber(-3, 3), random:NextNumber(-3, 3)
	end
end

local function stepPebbles(step: TStep)
	for _ = 1, Tune.READS do
		local spot = table.remove(spots)
		if not spot then break end
		local cell = coreBlocks.Read(spot)
		if not cell then continue end
		local across = random:NextNumber(Tune.PEBBLE.Min, Tune.PEBBLE.Max)
		local block = coreBlocks.Take(cell, Vector3.new(across * 1.2, across * 0.8, across))
		if not block then break end
		table.insert(pebbles, {
			Block = block,
			High = random:NextNumber(Tune.PEBBLE_HIGH.Min, Tune.PEBBLE_HIGH.Max),
			Delay = random:NextNumber(0, 0.45),
			Spin = random:NextUnitVector(),
		})
	end
	local up = math.clamp((step.Share - Tune.PEBBLE_FROM) / (1 - Tune.PEBBLE_FROM), 0, 1)
	for index, pebble in pebbles do
		local own = math.clamp((up - pebble.Delay) / (1 - pebble.Delay), 0, 1)
		if own <= 0 then continue end
		local shake = 0.05 + 0.16 * step.Share
		local rest = pebble.Block.Rest
		coreBlocks.Place(
			pebble.Block,
			rest
				* CFrame.new(
					math.noise(clock * 9, index) * shake,
					pebble.High * own * (2 - own) + math.sin(clock * 2.4 + index) * 0.25 * own,
					math.noise(clock * 9, index, 7) * shake
				)
				* CFrame.fromAxisAngle(pebble.Spin, clock * (0.6 + 2.2 * own) * own)
		)
	end
end

-- Made ahead of the fight.
function deepCharge.Warm()
	build()
end

-- Told each frame of it, before the Step.
function deepCharge.Tell(step: TStep?)
	if step then told = step end
end

-- One frame of it, `dt` of the enemies' time, after it was told (what flies open goes on by itself).
function deepCharge.Step(dt: number)
	local step = told
	told = nil
	clock += dt
	stepView(dt)
	local made = kit
	if not made or not isOn then return end
	if not step then
		local isOut = true
		for _, gate in made.Gates do
			if gate.OpenedAt then isOut = false end
		end
		if isOut then
			-- A frame it is not told in is none at all: his show may step it before the ray does.
			quiet += dt
			if quiet > 0.2 then deepCharge.Clear() end
			return
		end
		stepGates(made, { Aim = made.Host.WorldCFrame, Share = 1, Level = 3, Hush = 0 }, dt)
		return
	end
	quiet = 0
	table.clear(parts)
	table.clear(frames)
	pop *= math.exp(-Tune.POP_RATE * dt)
	-- A step up: the ball jumps, and the next frame opens.
	if step.Level > level then
		level = step.Level
		pop = 1
		local gate = made.Gates[level]
		if gate then
			gate.OpenedAt, gate.FiredAt = clock, nil
		end
		deepLayers.Throw(step.Aim.Position, step.Aim.LookVector, { { "Glint", 1 }, { "Streaks", 3 * level } })
	end
	local ball = step.Aim * CFrame.new(0, 0, -Tune.AHEAD)
	burstHost.Place(made.Host, step.Aim)
	-- Grown on what it drinks as much as on the clock.
	local wanted = Tune.FULL * (0.16 + 0.84 * step.Share ^ 1.2)
	size += (wanted - size) * (1 - math.exp(-10 * dt))
	local shown = size
		* (1 + Tune.SHIVER * step.Share * math.sin(clock * 21 * 2 * math.pi) + Tune.POP * pop)
		* (1 - 0.68 * step.Hush)
	-- In steps: a Size write is a new mesh of a ball.
	local across = math.max(math.round(shown * 8) / 8, 0.25)
	if made.Heart.Size.X ~= across then
		made.Heart.Size = Vector3.one * across
		made.Shell.Size = Vector3.one * across * Tune.SHELL
	end
	table.insert(parts, made.Heart)
	table.insert(frames, ball)
	table.insert(parts, made.Shell)
	table.insert(frames, ball)
	local wasDark = isDark
	isDark = step.Hush > 0
	if wasDark ~= isDark then
		made.Heart.Color = if isDark then DARK_HEART else WHITE
		made.Shell.Color = if isDark then DARK_SHELL else COLORS.Hue
	end
	rates(made, if isDark then 0 else step.Share)
	stepComets(made, step, ball)
	stepGates(made, step, dt)
	stepBolts(made, step, ball)
	stepPebbles(step)
	dimWanted = step.Share * dimShare
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

return deepCharge
