-- Light in the air of the Spider Queen's scenes, all of it Beams laid between a few attachments: the thin waves of her
-- voice running out of her jaws, soft fields of light in the haze for something dark to stand before, and soft rays (a
-- ray's halo alone).
local Players = game:GetService("Players")
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local Piece = require(script.Parent.Piece)
local Track = require(script.Parent.Track)
local Types = require(script.Parent.Types)

local Air = {}

-- The halo of a chest's column (Utils/chestBeam).
local HALO = "rbxassetid://73630841936567"

local Tune = table.freeze({
	SEGMENTS = 12,
	-- The wider line behind its own: this many times as wide, this much of its light.
	BACK_WIDE = 3.2,
	BACK_CLEAR = 0.6,
	-- A light this near what was written last is not written again.
	LIGHT_STEP = 1 / 128,
	-- A field's light across it: nothing at its ends, all of it in its middle.
	FIELD = table.freeze({ 0, 0.18, 0.55, 0.88, 1, 0.88, 0.55, 0.18, 0 }),
	FIELD_LEAST = 0.004,
	-- A soft ray: this many times its width as given, a half wider at its far end.
	SOFT_WIDE = 4.2,
	SOFT_OPEN = 1.5,
	SOFT_LEAST = 0.01,
})

-- A wave is four curves, a quarter each, so eight Beams with its two colours; laid by lengths it was ninety-six. Where
-- each begins, from the wave's middle.
local QUARTERS = table.freeze({ Vector3.xAxis, Vector3.yAxis, -Vector3.xAxis, -Vector3.yAxis })

type TWave = { Anchor: Part, Ends: { Attachment }, Lines: { Beam }, Backs: { Beam }, Clear: number }
type THeld = { Wave: TWave, FreeAt: number }
-- `Bend`: how far a quarter's curve is pulled out, a share of its reach (0.55 a circle, more a rounded square).
type TRing =
	{ Data: Types.TRing, Wave: TWave, Bend: number, Frame: CFrame, Way: Vector3, IsOn: boolean, IsOver: boolean }
type TField = { Beam: Beam, Low: Attachment, Top: Attachment, Data: Types.TGlow, Bright: Track.TTrack, Written: number }
type TSoft = {
	Beam: Beam,
	Low: Attachment,
	Top: Attachment,
	Data: Types.TSoft,
	Way: Track.TTrack,
	Wide: number,
	IsOn: boolean,
}
export type TAir = { Rings: { TRing }, Fields: { TField }, Softs: { TSoft }, Stage: CFrame, IsOn: boolean }

-- At the world's middle: an attachment on it stands where its Position says.
local function newAnchor(holder: Folder): Part
	local part = Piece.Unseen("Air", Vector3.one * 0.2, holder)
	part.CFrame = CFrame.identity
	return part
end

local function newEnd(anchor: Part): Attachment
	local made = Instance.new("Attachment")
	made.Parent = anchor
	return made
end

local function newBeam(from: Attachment, to: Attachment, segments: number, emission: number, anchor: Part): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = from, to
	beam.FaceCamera, beam.Segments = true, segments
	beam.LightInfluence, beam.LightEmission, beam.Brightness = 0, emission, 1
	beam.Enabled = false
	beam.Parent = anchor
	return beam
end

local function newWave(holder: Folder): TWave
	local anchor = newAnchor(holder)
	local wave: TWave = { Anchor = anchor, Ends = {}, Lines = {}, Backs = {}, Clear = -1 }
	for i in QUARTERS do
		wave.Ends[i] = newEnd(anchor)
	end
	for i, from in wave.Ends do
		local to = wave.Ends[i % #QUARTERS + 1]
		wave.Lines[i] = newBeam(from, to, Tune.SEGMENTS, 0.8, anchor)
		wave.Backs[i] = newBeam(from, to, Tune.SEGMENTS, 0.8, anchor)
	end
	return wave
end

function Air.New(data: Types.TScene, holder: Folder, pace: () -> ()): TAir
	local air: TAir = { Rings = {}, Fields = {}, Softs = {}, Stage = CFrame.identity, IsOn = false }

	local isFew = GraphicsQualityController.Tier() ~= GraphicsQualityController.HIGH
	local list = table.clone(data.Rings or {})
	table.sort(list, function(a: Types.TRing, b: Types.TRing)
		return a.T < b.T
	end)
	-- As many waves made as are ever out together.
	local waves: { THeld } = {}
	for i, one in list do
		if isFew and i % 2 == 0 then continue end
		local free: THeld? = nil
		for _, held in waves do
			if held.FreeAt <= one.T then
				free = held
				break
			end
		end
		if not free then
			local made: THeld = { Wave = newWave(holder), FreeAt = 0 }
			table.insert(waves, made)
			free = made
			pace()
		end
		local held = free :: THeld
		-- A frame clear of the one before it, whose end puts the beams out.
		held.FreeAt = one.T + one.Seconds + 0.05
		table.insert(air.Rings, {
			Data = one,
			Wave = held.Wave,
			Bend = (8 * 2 ^ (-1 / one.Square) - 4) / 3,
			Frame = CFrame.identity,
			Way = Vector3.zAxis,
			IsOn = false,
			IsOver = false,
		})
	end

	for _, one in data.Glows or {} do
		local anchor = newAnchor(holder)
		local low, top = newEnd(anchor), newEnd(anchor)
		local beam = newBeam(low, top, 12, one.Emission, anchor)
		beam.Texture, beam.TextureMode = HALO, Enum.TextureMode.Stretch
		beam.Color = ColorSequence.new(one.Color)
		beam.Width0, beam.Width1 = one.Wide, one.Wide
		table.insert(
			air.Fields,
			{ Beam = beam, Low = low, Top = top, Data = one, Bright = Track.Read(one.Bright), Written = 0 }
		)
		pace()
	end

	for _, one in data.Softs or {} do
		local anchor = newAnchor(holder)
		local low, top = newEnd(anchor), newEnd(anchor)
		local beam = newBeam(low, top, 1, 0.6, anchor)
		beam.Brightness = 1.6
		beam.Texture, beam.TextureMode = HALO, Enum.TextureMode.Stretch
		beam.Color = ColorSequence.new(one.Color)
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.55, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.ZOffset = 0.05
		table.insert(
			air.Softs,
			{ Beam = beam, Low = low, Top = top, Data = one, Way = Track.Read(one.Way), Wide = 0, IsOn = false }
		)
		pace()
	end
	return air
end

function Air.Begin(air: TAir, stage: CFrame, _: number)
	air.Stage = stage
	air.IsOn = true
	for _, field in air.Fields do
		local at = stage * field.Data.At
		local half = stage:VectorToWorldSpace(field.Data.Up).Unit * (field.Data.Long / 2)
		field.Low.Position, field.Top.Position = at - half, at + half
	end
	for _, ring in air.Rings do
		local way = stage:VectorToWorldSpace(ring.Data.Way).Unit
		ring.Way, ring.Frame = way, CFrame.lookAlong(stage * ring.Data.At, way)
	end
end

local function light(wave: TWave, isOn: boolean)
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
	light(wave, true)
end

local function stepRing(ring: TRing, t: number)
	local data = ring.Data
	local u = (t - data.T) / data.Seconds
	if u < 0 then return end
	if u >= 1 then
		ring.IsOver = true
		if ring.IsOn then light(ring.Wave, false) end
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

local function stepField(field: TField, t: number)
	local bright = Track.At(field.Bright, t)
	if bright <= Tune.FIELD_LEAST then bright = 0 end
	local was = field.Written
	if bright == was or (bright > 0 and was > 0 and math.abs(bright - was) < Tune.LIGHT_STEP) then return end
	field.Written = bright
	if (bright > 0) ~= (was > 0) then field.Beam.Enabled = bright > 0 end
	if bright <= 0 then return end
	local keys = table.create(#Tune.FIELD)
	for i, share in Tune.FIELD do
		keys[i] = NumberSequenceKeypoint.new((i - 1) / (#Tune.FIELD - 1), 1 - share * bright)
	end
	field.Beam.Transparency = NumberSequence.new(keys)
end

local function stepSoft(soft: TSoft, stage: CFrame, t: number)
	local data = soft.Data
	local wide = if t >= data.At and t < data.Till then Track.At(soft.Way, t, 8) else 0
	local isOn = wide > Tune.SOFT_LEAST
	if isOn ~= soft.IsOn then
		soft.IsOn = isOn
		soft.Beam.Enabled = isOn
	elseif isOn and soft.Way.N == 1 then
		return
	end
	if not isOn then return end
	local from = stage * Track.VectorAt(soft.Way, t, 1)
	soft.Low.Position = from
	soft.Top.Position = from + stage:VectorToWorldSpace(Track.VectorAt(soft.Way, t, 4)) * Track.At(soft.Way, t, 7)
	if math.abs(wide - soft.Wide) < Tune.SOFT_LEAST then return end
	soft.Wide = wide
	soft.Beam.Width0 = Tune.SOFT_WIDE * wide * data.Taper
	soft.Beam.Width1 = Tune.SOFT_WIDE * wide * Tune.SOFT_OPEN
end

function Air.Step(air: TAir, t: number, _: number)
	if not air.IsOn then return end
	for _, ring in air.Rings do
		if not ring.IsOver then stepRing(ring, t) end
	end
	for _, field in air.Fields do
		stepField(field, t)
	end
	for _, soft in air.Softs do
		stepSoft(soft, air.Stage, t)
	end
end

function Air.End(air: TAir)
	if not air.IsOn then return end
	air.IsOn = false
	for _, ring in air.Rings do
		if ring.IsOn and not ring.IsOver then light(ring.Wave, false) end
	end
	for _, field in air.Fields do
		field.Beam.Enabled = false
	end
	for _, soft in air.Softs do
		soft.Beam.Enabled = false
	end
end

return Air
