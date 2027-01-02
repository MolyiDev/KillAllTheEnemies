-- Light in the air of the Spider Queen's scenes, all of it Beams laid between a few attachments: the thin waves of her
-- voice running out of her jaws, soft fields of light in the haze for something dark to stand before, and soft rays (a
-- ray's halo alone).
local Players = game:GetService("Players")
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local Track = require(script.Parent.Track)
local Types = require(script.Parent.Types)
local Waves = require(script.Parent.Waves)

local Air = {}

-- The halo of a chest's column (Utils/chestBeam).
local HALO = "rbxassetid://73630841936567"

local Tune = table.freeze({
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

type THeld = { Wave: Waves.TWave, FreeAt: number }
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
export type TAir = { Rings: { Waves.TRing }, Fields: { TField }, Softs: { TSoft }, Stage: CFrame, IsOn: boolean }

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
			local made: THeld = { Wave = Waves.New(holder), FreeAt = 0 }
			table.insert(waves, made)
			free = made
			pace()
		end
		local held = free :: THeld
		-- A frame clear of the one before it, whose end puts the beams out.
		held.FreeAt = one.T + one.Seconds + 0.05
		table.insert(air.Rings, Waves.Ring(one, held.Wave))
	end

	for _, one in data.Glows or {} do
		local anchor = Waves.Anchor(holder)
		local low, top = Waves.End(anchor), Waves.End(anchor)
		local beam = Waves.Beam(low, top, 12, one.Emission, anchor)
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
		local anchor = Waves.Anchor(holder)
		local low, top = Waves.End(anchor), Waves.End(anchor)
		local beam = Waves.Beam(low, top, 1, 0.6, anchor)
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
		Waves.Place(ring, stage * ring.Data.At, stage:VectorToWorldSpace(ring.Data.Way).Unit)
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
		if not ring.IsOver then Waves.Step(ring, t) end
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
		if ring.IsOn and not ring.IsOver then Waves.Light(ring.Wave, false) end
	end
	for _, field in air.Fields do
		field.Beam.Enabled = false
	end
	for _, soft in air.Softs do
		soft.Beam.Enabled = false
	end
end

return Air
