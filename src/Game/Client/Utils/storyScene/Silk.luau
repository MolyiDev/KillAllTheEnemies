-- The silk of the Spider Queen's scenes: strands hung between two places, struck, lit and cut at their seconds (the
-- fight's own lines, silkLine), the signal thread of mission 1's opening, her den shaken, and the map's silk out of the
-- picture while a scene draws its own.
local Workspace = game:GetService("Workspace")
local mapSilk = require(script.Parent.Parent.mapSilk)
local silkLine = require(script.Parent.Parent.silkLine)
local Piece = require(script.Parent.Piece)
local Track = require(script.Parent.Track)
local Types = require(script.Parent.Types)

local Silk = {}

local UP = Vector3.yAxis
local PARK = Piece.PARK

local Tune = table.freeze({
	-- Lengths built ahead a call.
	WARM = 4,
	-- A strand unstruck this long is not laid again until its ends (or its sway) have moved by this much.
	STILL_SECONDS = 2,
	STILL_SAG = 1e-3,
	STILL = 0.01,
	-- The den is moved by no less than this.
	DEN_STEP = 0.01,
	-- The signal thread: its lengths, how much of its length is its sag, and where on it its four short ends tie.
	PIECES = 26,
	SAG = 0.05,
	TIED = 0.055,
	TIE_THICK = 0.2,
	-- A blow runs along it at so many studs a second and dies at this rate.
	RING_SPEED = 130,
	RING_DECAY = 3,
	-- Past this a blow is not on it any more.
	RING_SECONDS = 2.5,
	-- The call: studs of it before and behind its middle, and how long after it lands the last of it is gone.
	FRONT = 1,
	TAIL = 10.5,
	GONE = 0.35,
	RED = Vector3.new(255, 52, 38),
	CORE = Vector3.new(255, 226, 216),
})
-- The strands' looks: as the fight's in the films' own white, and lit by the scene as the cave's webs are.
local GLOW: silkLine.TLook = { Name = "Glow", Color = Color3.fromRGB(186, 189, 206), Material = Enum.Material.Neon }
local SOLID: silkLine.TLook =
	{ Name = "Solid", Color = Color3.fromRGB(230, 229, 223), Material = Enum.Material.SmoothPlastic }

type TStrand = {
	Data: Types.TStrand,
	Look: silkLine.TLook,
	Way: Track.TTrack,
	Sway: Track.TTrack?,
	-- The joints of one that sways, laid by the scene's own sum.
	Points: { Vector3 },
	Cues: { Types.TSilkCue },
	Next: number,
	Line: silkLine.TLine?,
	-- Both its ends now, what a cut one's loose ends hang from.
	A: Vector3,
	B: Vector3,
	-- Where they were as it was last laid, and its sway then.
	LaidA: Vector3?,
	LaidB: Vector3,
	LaidSway: Vector3,
	PinA: () -> Vector3?,
	PinB: () -> Vector3?,
	IsCut: boolean,
	IsOver: boolean,
}
type TSignal = {
	Data: Types.TSignal,
	Knot: Track.TTrack,
	Ties: { Track.TTrack },
	-- How far along it each length begins, one more than they are; the first is where it is tied.
	Shares: { number },
	Nodes: { Vector3 },
	Lengths: { Part },
	TieParts: { Part },
	-- The call's lengths, each `From` to `To` studs from its middle.
	Call: { { Part: Part, From: number, To: number, IsShown: boolean } },
	Parts: { BasePart },
	Frames: { CFrame },
	-- Where its knot was as it was last laid, and whether it rang or was called along then.
	LaidKnot: Vector3?,
	WasLoud: boolean,
}
type THidden = { Part: BasePart, Was: number }
export type TSilk = {
	Strands: { TStrand },
	Signal: TSignal?,
	Den: Track.TTrack?,
	Hides: { string },
	Stage: CFrame,
	Hidden: { THidden },
	DenPart: BasePart?,
	DenRest: CFrame,
	DenAt: Vector3,
	-- Whether it has anything of the pool's out, or of the map's moved.
	IsOn: boolean,
}

-- ============================== Made ahead ==============================

local function lookOf(data: Types.TStrand): silkLine.TLook
	local lit = data.Lit
	if lit then return { Name = `Lit{lit:ToHex()}`, Color = lit, Material = Enum.Material.Neon } end
	return if data.IsSolid then SOLID else GLOW
end

local function newLength(thick: number, long: number, color: Color3, holder: Folder): Part
	local part = Piece.New("SignalThread", Vector3.new(thick, thick, long), holder)
	part.Material, part.Color = Enum.Material.Neon, color
	return part
end

-- How thick the call is `x` studs before its middle, and its colour: near white at its front, red round that, a tail
-- thinning into the thread's own.
local function callAt(x: number, silk: Vector3): (number, Color3)
	local k = if x > 0
		then math.sqrt(math.max(0, 1 - (x / Tune.FRONT) ^ 2))
		else 0.45 * math.exp(-((x / 1.2) ^ 2)) + 0.55 * math.max(1 + x / Tune.TAIL, 0) ^ 1.6
	local white = math.exp(-(((x - 0.25) / 0.55) ^ 2))
	local color = silk:Lerp(Tune.RED, math.min(1, 2.2 * k)):Lerp(Tune.CORE, white)
	return 0.27 + 0.27 * k, Color3.fromRGB(color.X // 1, color.Y // 1, color.Z // 1)
end

local function newSignal(data: Types.TSignal, holder: Folder, pace: () -> ()): TSignal
	local signal: TSignal = {
		Data = data,
		Knot = Track.Read(data.Knot),
		Ties = {},
		Shares = { Tune.TIED },
		Nodes = {},
		Lengths = {},
		TieParts = {},
		Call = {},
		Parts = {},
		Frames = {},
		LaidKnot = nil,
		WasLoud = false,
	}
	local color = data.Color
	for i = 1, Tune.PIECES - 1 do
		local share = (i + 1) / Tune.PIECES
		local long = (share - signal.Shares[i]) * data.Long * 1.03
		-- Thicker where it is tied to the stone.
		local edge = math.max(0.3, 2 * (i + 0.5) / Tune.PIECES - 1)
		local thick = 0.26 + 0.22 * edge ^ 4
		signal.Shares[i + 1] = share
		signal.Lengths[i] = newLength(thick, long + thick * 0.35, color, holder)
	end
	pace()
	local head = Track.VectorAt(signal.Knot, 0, 1):Lerp(data.Stone, Tune.TIED)
	for i, raw in data.Ties do
		local tie = Track.Read(raw)
		signal.Ties[i] = tie
		signal.TieParts[i] =
			newLength(Tune.TIE_THICK, math.max((Track.VectorAt(tie, 0, 1) - head).Magnitude, 0.5), color, holder)
	end

	local silk = Vector3.new(color.R, color.G, color.B) * 255
	local function add(from: number, to: number)
		local thick, tone = callAt((from + to) / 2, silk)
		local part = newLength(thick, (to - from) * 1.05 + 0.06, tone, holder)
		table.insert(signal.Call, { Part = part, From = from, To = to, IsShown = false })
	end
	for i = 0, 18 do
		add(-Tune.TAIL + (Tune.TAIL - 1.6) * i / 19, -Tune.TAIL + (Tune.TAIL - 1.6) * (i + 1) / 19)
	end
	for i = 0, 10 do
		add(-1.6 + (Tune.FRONT + 1.6) * i / 11, -1.6 + (Tune.FRONT + 1.6) * (i + 1) / 11)
	end
	pace()
	return signal
end

function Silk.New(data: Types.TScene, holder: Folder, pace: () -> ()): TSilk
	local silk: TSilk = {
		Strands = {},
		Signal = if data.Signal then newSignal(data.Signal, holder, pace) else nil,
		Den = if data.Den then Track.Read(data.Den) else nil,
		Hides = data.HidesMap or {},
		Stage = CFrame.identity,
		Hidden = {},
		DenPart = nil,
		DenRest = CFrame.identity,
		DenAt = Vector3.zero,
		IsOn = false,
	}
	-- How many lengths of each look it needs: they stand parked in the pool until it plays.
	local wanted: { [string]: number } = {}
	local looks: { [string]: silkLine.TLook } = {}
	for _, one in data.Silk or {} do
		local look = lookOf(one)
		looks[look.Name] = look
		wanted[look.Name] = (wanted[look.Name] or 0) + one.Lengths
		local cues = table.clone(one.Cues)
		table.sort(cues, function(a: Types.TSilkCue, b: Types.TSilkCue)
			return a.T < b.T
		end)
		local strand = {} :: TStrand
		strand.Data, strand.Look, strand.Cues, strand.Next = one, look, cues, 1
		strand.Way = Track.Read(one.Way)
		strand.Sway = if one.Sway then Track.Read(one.Sway) else nil
		strand.Points = {}
		strand.A, strand.B = Vector3.zero, Vector3.zero
		strand.LaidB, strand.LaidSway = Vector3.zero, Vector3.zero
		strand.IsCut, strand.IsOver = false, false
		strand.PinA = function()
			return strand.A
		end
		strand.PinB = function()
			return strand.B
		end
		table.insert(silk.Strands, strand)
		pace()
	end
	for name, count in wanted do
		while not silkLine.Warm(count, looks[name], Tune.WARM) do
			pace()
		end
	end
	return silk
end

-- ============================== Played ==============================

-- Whether the map's silk `name` is out of the picture: by its name, or a prefix ending in `*`.
local function isHidden(hides: { string }, name: string): boolean
	for _, pattern in hides do
		if pattern == name then return true end
		if string.sub(pattern, -1) == "*" and string.sub(name, 1, #pattern - 1) == string.sub(pattern, 1, -2) then
			return true
		end
	end
	return false
end

function Silk.Begin(silk: TSilk, stage: CFrame, _: number)
	silk.Stage = stage
	silk.IsOn = true
	mapSilk.Hold()
	if #silk.Hides == 0 and not silk.Den then return end
	local arena = Workspace:FindFirstChild("Arena")
	local folder = if arena then arena:FindFirstChild("Silk") else nil
	if not folder then return end
	for _, item in folder:GetDescendants() do
		if not item:IsA("BasePart") or not isHidden(silk.Hides, item.Name) then continue end
		table.insert(silk.Hidden, { Part = item, Was = item.Transparency })
		item.Transparency = 1
	end
	local den = if silk.Den then folder:FindFirstChild("Den") else nil
	if den and den:IsA("BasePart") then
		silk.DenPart, silk.DenRest, silk.DenAt = den, den.CFrame, Vector3.zero
	end
end

local function free(strand: TStrand)
	local line = strand.Line
	strand.Line = nil
	if line then silkLine.Free(line) end
end

local function stepCues(silk: TSilk, strand: TStrand, line: silkLine.TLine, t: number)
	while true do
		local cue = strand.Cues[strand.Next]
		if not cue or t < cue.T then return end
		strand.Next += 1
		if cue.Kind == "Pluck" then
			silkLine.Pluck(line, cue.Size)
		elseif cue.Kind == "Pulse" then
			silkLine.Pulse(line, cue.Size, cue.IsBack == true)
		elseif cue.Kind == "Slack" then
			silkLine.Slacken(line, cue.Size, cue.Rate or 6)
		else
			silkLine.Cut(line, cue.Size, strand.PinA, strand.PinB, silk.Stage.Position.Y)
			strand.IsCut, strand.Line = true, nil
			return
		end
	end
end

-- The line through its own sum: its sag, and its middle off its place by `sway`.
local function laySway(strand: TStrand, line: silkLine.TLine, sway: Vector3)
	local points, count = strand.Points, strand.Data.Lengths
	local way = strand.B - strand.A
	local drop = UP * (strand.Data.Sag * way.Magnitude)
	for n = 0, count do
		local along = n / count
		points[n + 1] = strand.A + way * along - drop * (4 * along * (1 - along)) + sway * math.sin(math.pi * along)
	end
	silkLine.LayThrough(line, points)
end

local function stepStrand(silk: TSilk, strand: TStrand, t: number, dt: number)
	local data, stage = strand.Data, silk.Stage
	if strand.IsOver or t < data.At then return end
	if data.Till and t >= data.Till then
		strand.IsOver = true
		free(strand)
		return
	end
	local line = strand.Line
	if not line and not strand.IsCut then
		line = silkLine.New(data.Lengths, data.Thick, strand.Look)
		if not line then
			strand.IsOver = true
			return
		end
		strand.Line = line
		-- As low as it hangs from its first frame.
		silkLine.Slacken(line, data.Sag, 1000)
		if strand.Sway then line.Sag = data.Sag end
	end
	local way = strand.Way
	local laidA = strand.LaidA
	if way.N > 1 or not laidA then
		strand.A, strand.B = stage * Track.VectorAt(way, t, 1), stage * Track.VectorAt(way, t, 4)
	end
	if not line then return end
	stepCues(silk, strand, line, t)
	if strand.IsCut then return end

	local swayTrack = strand.Sway
	local sway = if swayTrack then stage:VectorToWorldSpace(Track.VectorAt(swayTrack, t, 1)) else Vector3.zero
	local isStill = laidA
		and (laidA - strand.A).Magnitude < Tune.STILL
		and (strand.LaidB - strand.B).Magnitude < Tune.STILL
		and (strand.LaidSway - sway).Magnitude < Tune.STILL
		and line.RingAge > Tune.STILL_SECONDS
		and not line.HumpAge
		and math.abs(line.Sag - line.SagTo) < Tune.STILL_SAG
	if isStill then return end
	strand.LaidA, strand.LaidB, strand.LaidSway = strand.A, strand.B, sway
	if swayTrack then
		laySway(strand, line, sway)
	else
		silkLine.Lay(line, strand.A, strand.B, dt)
	end
end

-- The signal thread by the film's own sum (Assets/cinematics/queen_story/m1_opening.py: `thread`, `fall`, `pulse`;
-- change both).
local function stepSignal(signal: TSignal, stage: CFrame, t: number)
	local data = signal.Data
	local knot, stone, long = Track.VectorAt(signal.Knot, t, 1), data.Stone, data.Long
	local isCalling = t > data.Go and t < data.Go + data.Down + Tune.GONE
	local isLoud = isCalling
	for _, notch in data.Notches do
		local age = t - notch.T
		if age > 0 and age < Tune.RING_SECONDS then isLoud = true end
	end
	local laid = signal.LaidKnot
	-- One more once it is quiet: it is laid at rest.
	if laid and not isLoud and not signal.WasLoud and (laid - knot).Magnitude < Tune.STILL then return end
	signal.LaidKnot, signal.WasLoud = knot, isLoud

	local foot = stone - UP * 0.3
	local side = (stone - knot):Cross(UP).Unit
	local over = side:Cross((stone - knot) / long)
	local gone = (t - data.Go) / data.Down
	-- It falls faster and faster.
	local fall = 0.55 * gone + 0.45 * gone * gone

	local function at(share: number): Vector3
		local held = math.min(1, share * 9) * math.min(1, (1 - share) * 9)
		local point = knot:Lerp(foot, share) - UP * (Tune.SAG * long * 4 * share * (1 - share))
		for _, notch in data.Notches do
			local age = t - notch.T - (if notch.IsBack then 1 - share else share) * long / Tune.RING_SPEED
			if age <= 0 or age > Tune.RING_SECONDS then continue end
			point += (side * (0.6 * math.sin(age * 19)) + over * math.sin(age * 23)) * (notch.Size * held * math.exp(
				-Tune.RING_DECAY * age
			))
		end
		if not isCalling then return point end
		-- It bows a little as the call goes by.
		local x = (share - fall) * long
		local bow = 0.75 * math.exp(-((x / 3.2) ^ 2))
		if x < 0 then
			bow += 0.16 * math.exp(x / 7) * math.sin(-x * 0.7)
		end
		return point + over * (held * bow)
	end

	local parts, frames, nodes = signal.Parts, signal.Frames, signal.Nodes
	local count = 0
	for i, share in signal.Shares do
		nodes[i] = stage * at(share)
		if i == 1 then continue end
		count += 1
		parts[count] = signal.Lengths[i - 1]
		frames[count] = CFrame.lookAt((nodes[i - 1] + nodes[i]) / 2, nodes[i])
	end
	for i, tie in signal.Ties do
		local to = stage * Track.VectorAt(tie, t, 1)
		count += 1
		parts[count], frames[count] = signal.TieParts[i], CFrame.lookAt((nodes[1] + to) / 2, to)
	end
	for _, one in signal.Call do
		local from, to = fall + one.From / long, fall + one.To / long
		-- In the knot, or in the stone.
		local isShown = isCalling and from >= Tune.TIED and to <= 1
		if not isShown and not one.IsShown then continue end
		one.IsShown = isShown
		count += 1
		parts[count] = one.Part
		if isShown then
			local a, b = stage * at(from), stage * at(to)
			frames[count] = CFrame.lookAt((a + b) / 2, b)
		else
			frames[count] = PARK
		end
	end
	for i = #parts, count + 1, -1 do
		parts[i], frames[i] = nil :: any, nil :: any
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

function Silk.Step(silk: TSilk, t: number, dt: number)
	if not silk.IsOn then return end
	for _, strand in silk.Strands do
		stepStrand(silk, strand, t, dt)
	end
	if #silk.Strands > 0 then silkLine.Step(dt, t) end
	local signal = silk.Signal
	if signal then stepSignal(signal, silk.Stage, t) end

	local den, part = silk.Den, silk.DenPart
	if not den or not part then return end
	local at = Track.VectorAt(den, t, 1)
	if (at - silk.DenAt).Magnitude < Tune.DEN_STEP then return end
	silk.DenAt = at
	part.CFrame = silk.DenRest + silk.Stage:VectorToWorldSpace(at)
end

function Silk.End(silk: TSilk)
	if not silk.IsOn then return end
	silk.IsOn = false
	mapSilk.Free()
	for _, strand in silk.Strands do
		free(strand)
	end
	-- Nobody steps the loose ends once it is over.
	if #silk.Strands > 0 then silkLine.DropLoose() end
	for _, hidden in silk.Hidden do
		hidden.Part.Transparency = hidden.Was
	end
	table.clear(silk.Hidden)
	local den = silk.DenPart
	silk.DenPart = nil
	if den then den.CFrame = silk.DenRest end
end

return Silk
