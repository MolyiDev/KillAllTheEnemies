-- A flat strip of a sign on the floor that takes none of the place's light: the same colour by day, under the late stages' red and in the cave, where a
-- Texture on a part (floorWarning's) goes the light's own way: yellow green came out mustard there. A Beam laid flat, so one strip is a Beam and its two
-- ends on whatever carries it: the rim's (dark outside, its line, a glow that runs in) lies across its own length, the fill's is plain.
local floorSign = {}

-- Ground that is safe: the pods' gold and the pads' green, between them. None of the violet that strikes nor the orange that burns.
floorSign.SAFE = Color3.fromRGB(170, 255, 60)

local DARK = Color3.fromRGB(12, 16, 8)
local HOT = Color3.fromRGB(255, 250, 225)
-- Along a rim's strip from its outer side, a sixth of it a step (a Beam reads its colours at its segments alone): how see-through; dark for the first two.
local RIM = { 0.5, 0.1, 0, 0, 0, 0.55, 1 }
local SEGMENTS = #RIM - 1
local DARK_TO, LINE_FROM = 1 / SEGMENTS, 2 / SEGMENTS

export type TStrip = {
	Beam: Beam,
	From: Attachment,
	To: Attachment,
	IsRim: boolean,
	-- A fill that runs out: its front (its far end) is bright.
	IsSweep: boolean,
	Color: Color3?,
	Clear: number,
	Bright: number,
	IsOn: boolean,
}

-- `host` carries it: it goes where that goes.
function floorSign.New(host: BasePart, isRim: boolean, name: string, isSweep: boolean?): TStrip
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Parent, to.Parent = host, host
	local beam = Instance.new("Beam")
	beam.Name = name
	beam.Attachment0, beam.Attachment1 = from, to
	beam.FaceCamera = false
	beam.Segments = if isRim or isSweep then SEGMENTS else 1
	beam.LightInfluence, beam.LightEmission = 0, 0
	beam.Transparency = NumberSequence.new(1)
	beam.Enabled = false
	beam.Parent = host
	return {
		Beam = beam,
		From = from,
		To = to,
		IsRim = isRim,
		IsSweep = isSweep == true,
		Color = nil,
		Clear = 1,
		Bright = 1,
		IsOn = false,
	}
end

-- From the middle of one side to the middle of the other, in the host's own space, `wide` across that way.
function floorSign.Lay(strip: TStrip, from: Vector3, to: Vector3, up: Vector3, wide: number)
	local along = (to - from).Unit
	local across = up:Cross(along).Unit
	strip.From.CFrame = CFrame.fromMatrix(from, along, across)
	strip.To.CFrame = CFrame.fromMatrix(to, along, across)
	strip.Beam.Width0, strip.Beam.Width1 = wide, wide
end

function floorSign.Show(strip: TStrip, isOn: boolean)
	if strip.IsOn == isOn then return end
	strip.IsOn = isOn
	strip.Beam.Enabled = isOn
end

-- All of them alike, `clear` see-through, `heat` (0 to 1) of the way to white. What has it already is not written.
function floorSign.Paint(strips: { TStrip }, color: Color3, clear: number, bright: number, heat: number)
	local tint = color:Lerp(HOT, math.min(heat, 1))
	local colors: ColorSequence?, clears: NumberSequence? = nil, nil
	for _, strip in strips do
		if strip.Color ~= tint then
			strip.Color = tint
			if not colors then
				colors = if strip.IsRim
					then ColorSequence.new({
						ColorSequenceKeypoint.new(0, DARK),
						ColorSequenceKeypoint.new(DARK_TO, DARK),
						ColorSequenceKeypoint.new(LINE_FROM, tint),
						ColorSequenceKeypoint.new(1, tint),
					})
					elseif strip.IsSweep then ColorSequence.new({
						ColorSequenceKeypoint.new(0, tint),
						ColorSequenceKeypoint.new(1 - 1 / SEGMENTS, tint),
						ColorSequenceKeypoint.new(1, tint:Lerp(HOT, 0.65)),
					})
					else ColorSequence.new(tint)
			end
			strip.Beam.Color = colors :: ColorSequence
		end
		if strip.Clear ~= clear then
			strip.Clear = clear
			if not clears then
				if strip.IsRim then
					local points = {}
					for index, seen in RIM do
						points[index] = NumberSequenceKeypoint.new((index - 1) / SEGMENTS, 1 - (1 - seen) * (1 - clear))
					end
					clears = NumberSequence.new(points)
				else
					clears = NumberSequence.new(clear)
				end
			end
			strip.Beam.Transparency = clears :: NumberSequence
		end
		if strip.Bright ~= bright then
			strip.Bright = bright
			strip.Beam.Brightness = bright
		end
	end
end

function floorSign.Drop(strip: TStrip)
	strip.Beam:Destroy()
	strip.From:Destroy()
	strip.To:Destroy()
end

return floorSign
