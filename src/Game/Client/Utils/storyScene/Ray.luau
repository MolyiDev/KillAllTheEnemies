-- A ray of light out of a thing that bursts, as every scene here has it: a soft halo of its colour, its paint, a white core. Few, thin, each on its own beat.
local Workspace = game:GetService("Workspace")
local Piece = require(script.Parent.Piece)

local Ray = {}

-- A chest's column is made so too (chestBeam).
local HALO = "rbxassetid://73630841936567"
local LOOKS = table.freeze({
	table.freeze({ Wide = 4.2, Texture = HALO, Emission = 0.6, Bright = 1.6, Fade = { 0.35, 0.55, 1 } }),
	table.freeze({ Wide = 1, Texture = "", Emission = 0.2, Bright = 1.2, Fade = { 0.1, 0.35, 1 } }),
	table.freeze({ Wide = 0.3, Texture = "", Emission = 1, Bright = 2.2, Fade = { 0, 0.3, 1 } }),
})
-- Under it nothing but a hair of a ray is left.
local LEAST = 0.06

export type TRay = { Low: Attachment, Top: Attachment, Beams: { Beam }, IsOn: boolean }

-- `colors`: the core's first, the halo's last.
function Ray.New(colors: { Color3 }, holder: Instance?): TRay
	local anchor = Piece.Unseen("Ray", Vector3.one * 0.2, holder or Workspace.Terrain)
	anchor.CFrame = CFrame.identity
	local low, top = Instance.new("Attachment"), Instance.new("Attachment")
	low.Parent, top.Parent = anchor, anchor
	local beams = table.create(#LOOKS)
	for i, look in LOOKS do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = low, top
		beam.FaceCamera, beam.Segments = true, 1
		beam.LightInfluence, beam.LightEmission, beam.Brightness = 0, look.Emission, look.Bright
		beam.Texture, beam.TextureMode = look.Texture, Enum.TextureMode.Stretch
		beam.Color = ColorSequence.new(colors[#LOOKS + 1 - i])
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, look.Fade[1]),
			NumberSequenceKeypoint.new(0.55, look.Fade[2]),
			NumberSequenceKeypoint.new(1, look.Fade[3]),
		})
		beam.ZOffset = 0.05 * i
		beam.Enabled = false
		beam.Parent = anchor
		beams[i] = beam
	end
	return { Low = low, Top = top, Beams = beams, IsOn = false }
end

-- From `from` to `to`, `wide` studs of paint, `taper` of that at its root. False where nothing of it is left to see.
function Ray.Show(ray: TRay, from: Vector3, to: Vector3, wide: number, taper: number): boolean
	local isOn = wide > LEAST
	if isOn ~= ray.IsOn then
		ray.IsOn = isOn
		for _, beam in ray.Beams do
			beam.Enabled = isOn
		end
	end
	if not isOn then return false end
	-- Its anchor stands at the world's middle.
	ray.Low.Position, ray.Top.Position = from, to
	for i, beam in ray.Beams do
		beam.Width0, beam.Width1 = LOOKS[i].Wide * wide * taper, LOOKS[i].Wide * wide * 1.5
	end
	return true
end

return Ray
