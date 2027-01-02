-- An eye catching the light, as every scene here has it (VFX.md 132): an ember that swells in it, and a star of pixels whose arms shoot out and draw in.
local Players = game:GetService("Players")
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)

local Gleam = {}

local SOFT = "rbxassetid://131076345923453"
-- Assets/cinematics/queen_story/gleam.png: sixteen frames of the star.
local GLEAM = "rbxassetid://124051082918647"

-- Size: as wide as the star at its longest. Front: drawn so many studs before what it is on, or that cuts it. Turned: degrees, along an eye that slants.
export type TLook = {
	Size: number,
	Seconds: number,
	Front: number,
	Sparks: number,
	Tint: Color3,
	Heart: Color3,
	Turned: number?,
}
export type TStars = { { Emitter: ParticleEmitter, Count: number } }

local function newStar(
	texture: string,
	size: number,
	life: NumberRange,
	color: Color3,
	bright: number,
	front: number,
	part: Part
)
	local star = Instance.new("ParticleEmitter")
	star.Texture, star.Lifetime, star.Color = texture, life, ColorSequence.new(color)
	star.Size, star.Speed = NumberSequence.new(size), NumberRange.new(0)
	star.Rate, star.Enabled = 0, false
	star.LightEmission, star.LightInfluence, star.Brightness, star.ZOffset = 1, 0, bright, front
	star.Rotation, star.LockedToPart = NumberRange.new(0), true
	if texture == GLEAM then
		star.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		star.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		star.Transparency = NumberSequence.new(0)
	else
		star.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.75),
			NumberSequenceKeypoint.new(0.18, 0.35),
			NumberSequenceKeypoint.new(0.5, 0.7),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
	star.Parent = part
	return star
end

-- The stars of one gleam on `part`, which goes with the eye.
function Gleam.New(part: BasePart, data: TLook): TStars
	local big, long, front, tint = data.Size, data.Seconds, data.Front, data.Tint
	local life = NumberRange.new(long)
	local stars = {
		{ Emitter = newStar(SOFT, big * 0.75, life, tint, 1, front, part), Count = 1 },
		{ Emitter = newStar(GLEAM, big * 1.2, life, tint, 1.2, front + 0.1, part), Count = 1 },
		{ Emitter = newStar(GLEAM, big, NumberRange.new(long * 0.9), data.Heart, 2.2, front + 0.2, part), Count = 1 },
	}
	if data.Sparks > 0 then
		local small = newStar(GLEAM, big * 0.22, NumberRange.new(long * 0.5, long * 1.1), tint, 2, front + 0.3, part)
		small.LockedToPart = false
		small.Speed, small.Drag = NumberRange.new(big * 1.2, big * 3), 4
		small.SpreadAngle = Vector2.new(180, 180)
		table.insert(stars, { Emitter = small, Count = data.Sparks })
	end
	local turned = data.Turned
	if turned then
		for _, star in stars do
			star.Emitter.Rotation = NumberRange.new(turned)
		end
	end
	return stars
end

-- Three stars and a few sparks, and the moment itself: thrown whole (fxBudget.Throw), never thinned for its distance.
function Gleam.Light(stars: TStars)
	for _, star in stars do
		fxBudget.Throw(star.Emitter, star.Count)
	end
end

return Gleam
