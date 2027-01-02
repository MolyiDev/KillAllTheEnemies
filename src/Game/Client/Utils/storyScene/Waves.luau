-- A thin wave of air out of a mouth (VFX.md 132): it grows fast, is spent, and is gone before it frames the picture.
local Piece = require(script.Parent.Piece)
local Types = require(script.Parent.Types)

local Waves = {}

local Tune = table.freeze({
	SEGMENTS = 12,
	-- The wider line behind its own: this many times as wide, this much of its light.
	BACK_WIDE = 3.2,
	BACK_CLEAR = 0.6,
	-- A light this near what was written last is not written again.
	LIGHT_STEP = 1 / 128,
})

-- A wave is four curves, a quarter each, so eight Beams with its two colours; laid by lengths it was ninety-six. Where
-- each begins, from the wave's middle.
local QUARTERS = table.freeze({ Vector3.xAxis, Vector3.yAxis, -Vector3.xAxis, -Vector3.yAxis })

export type TWave = { Anchor: Part, Ends: { Attachment }, Lines: { Beam }, Backs: { Beam }, Clear: number }
-- `Bend`: how far a quarter's curve is pulled out, a share of its reach (0.55 a circle, more a rounded square).
export type TRing = {
	Data: Types.TRing,
	Wave: TWave,
	Bend: number,
	Frame: CFrame,
	Way: Vector3,
	IsOn: boolean,
	IsOver: boolean,
}

-- At the world's middle: an attachment on it stands where its Position says.
function Waves.Anchor(holder: Instance): Part
	local part = Piece.Unseen("Air", Vector3.one * 0.2, holder)
	part.CFrame = CFrame.identity
	return part
end

function Waves.End(anchor: Part): Attachment
	local made = Instance.new("Attachment")
	made.Parent = anchor
	return made
end

function Waves.Beam(from: Attachment, to: Attachment, segments: number, emission: number, anchor: Part): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = from, to
	beam.FaceCamera, beam.Segments = true, segments
	beam.LightInfluence, beam.LightEmission, beam.Brightness = 0, emission, 1
	beam.Enabled = false
	beam.Parent = anchor
	return beam
end

function Waves.New(holder: Instance): TWave
	local anchor = Waves.Anchor(holder)
	local wave: TWave = { Anchor = anchor, Ends = {}, Lines = {}, Backs = {}, Clear = -1 }
	for i in QUARTERS do
		wave.Ends[i] = Waves.End(anchor)
	end
	for i, from in wave.Ends do
		local to = wave.Ends[i % #QUARTERS + 1]
		wave.Lines[i] = Waves.Beam(from, to, Tune.SEGMENTS, 0.8, anchor)
		wave.Backs[i] = Waves.Beam(from, to, Tune.SEGMENTS, 0.8, anchor)
	end
	return wave
end

-- One wave as `data` has it, on beams that are free for as long.
function Waves.Ring(data: Types.TRing, wave: TWave): TRing
	return {
		Data = data,
		Wave = wave,
		Bend = (8 * 2 ^ (-1 / data.Square) - 4) / 3,
		Frame = CFrame.identity,
		Way = Vector3.zAxis,
		IsOn = false,
		IsOver = false,
	}
end

-- Out of `at` along `way`.
function Waves.Place(ring: TRing, at: Vector3, way: Vector3)
	ring.Way, ring.Frame = way, CFrame.lookAlong(at, way)
end

function Waves.Light(wave: TWave, isOn: boolean)
	for i, line in wave.Lines do
		line.Enabled, wave.Backs[i].Enabled = isOn, isOn
	end
end

local function start(ring: TRing)
	local data, wave = ring.Data, ring.Wave
	local colors = data.Colors
	for i, line in wave.Lines do
		local back = wave.Backs[i]
		line.Color, back.Color = ColorSequence.new(colors[1]), ColorSequence.new(colors[2] or colors[1])
		line.Width0, line.Width1 = data.Thick, data.Thick
		back.Width0, back.Width1 = data.Thick * Tune.BACK_WIDE, data.Thick * Tune.BACK_WIDE
	end
	-- Each end's X the way round the ring goes there: what its curves leave and arrive along.
	for i, one in wave.Ends do
		one.CFrame = ring.Frame.Rotation * CFrame.Angles(0, 0, i / #QUARTERS * 2 * math.pi)
	end
	wave.Clear = -1
	Waves.Light(wave, true)
end

-- At `t`, in the seconds its data is in.
function Waves.Step(ring: TRing, t: number)
	local data = ring.Data
	local u = (t - data.T) / data.Seconds
	if u < 0 then return end
	if u >= 1 then
		ring.IsOver = true
		if ring.IsOn then Waves.Light(ring.Wave, false) end
		return
	end
	if not ring.IsOn then
		ring.IsOn = true
		start(ring)
	end

	local wave = ring.Wave
	-- Fast at first, then spent.
	local far = 1 - (1 - u) ^ 1.8
	local wide = data.From + (data.To - data.From) * far
	local frame = ring.Frame + ring.Way * (data.Drift * far)
	for i, one in wave.Ends do
		one.Position = frame * (QUARTERS[i] * wide)
	end
	local bend = ring.Bend * wide
	for i, line in wave.Lines do
		local back = wave.Backs[i]
		line.CurveSize0, line.CurveSize1 = bend, bend
		back.CurveSize0, back.CurveSize1 = bend, bend
	end

	local clear = data.Bright * (1 - u) ^ (if data.Square < 4 then 2 else 1)
	if math.abs(clear - wave.Clear) < Tune.LIGHT_STEP then return end
	wave.Clear = clear
	local lineClear, backClear = NumberSequence.new(1 - clear), NumberSequence.new(1 - clear * Tune.BACK_CLEAR)
	for i, line in wave.Lines do
		line.Transparency, wave.Backs[i].Transparency = lineClear, backClear
	end
end

return Waves
