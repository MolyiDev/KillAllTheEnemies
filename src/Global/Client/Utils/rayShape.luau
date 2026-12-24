-- The outline of a ray that leaves what fires it thin and opens as it goes, as one Beam a layer (VFX.md 131, round 4). Built of a
-- neck and a run end to end, its joint showed as a line and a step from some sides: each Beam turns to the camera by
-- itself. The opening is the first NECK of a long picture (Assets/effects/rays/make_sprites_round2.py: change both); a Beam
-- on Stretch draws TextureLength of its picture, so Fit shows as much of it as the ray is long and the opening keeps its
-- studs at any length. Dress a layer once, then Fit it when its length changes; its two widths are its full width.
local keptPictures = require(script.Parent.keptPictures)

local rayShape = {}

-- A preview names its own files first.
rayShape.HARD = "rbxassetid://97459326136641"
rayShape.SOFT = "rbxassetid://102567249387762"

-- The opening's share of the picture, how wide it starts, and the most of the picture that may be shown (its foot is empty).
local NECK = 1 / 16
local ROOT = 0.3
local MOST = 0.95
-- A length is written in steps this fine (shares of itself).
local STEPS = 200

-- `beam` drawn with the outline, a soft glow (`isSoft`) or a hard edge.
function rayShape.Dress(beam: Beam, isSoft: boolean)
	beam.Texture = if isSoft then rayShape.SOFT else rayShape.HARD
	beam.TextureMode = Enum.TextureMode.Stretch
	-- A Beam runs its picture down itself unless it is told not to, and this one has a beginning.
	beam.TextureSpeed = 0
	beam:SetTextureOffset(0)
end

-- `beam`, `length` studs long now, opening over its first `neck` studs.
function rayShape.Fit(beam: Beam, length: number, neck: number)
	local shown = math.clamp(length * NECK / math.max(neck, 0.1), 0.01, MOST)
	if math.abs(beam.TextureLength - shown) > shown / STEPS then beam.TextureLength = shown end
end

-- How wide a ray is `along` studs down it, of its full width, opening over `neck` studs.
function rayShape.OpenAt(along: number, neck: number): number
	return 1 - (1 - ROOT) * (1 - math.clamp(along / math.max(neck, 0.1), 0, 1)) ^ 2
end

task.spawn(keptPictures.Keep, { rayShape.HARD, rayShape.SOFT })

return rayShape
