-- A shooting star: one Beam, its head bright and its tail drawn out behind it. Whoever draws it keeps its clock and says
-- where it flies (SkyController over the lobby, MissionMapController/Space behind the globe).
local skyPictures = require(script.Parent.skyPictures)

local shootingStar = {}

export type TStar = { Beam: Beam, Tail: Attachment, Head: Attachment }

-- `holder`: a part standing at the world's middle.
function shootingStar.New(holder: BasePart): TStar
	local tail, head = Instance.new("Attachment"), Instance.new("Attachment")
	tail.Parent, head.Parent = holder, holder
	local beam = Instance.new("Beam")
	beam.Texture = skyPictures.Streak
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength, beam.TextureSpeed = 1, 0
	beam.Attachment0, beam.Attachment1 = tail, head
	beam.FaceCamera = true
	beam.Segments = 1
	beam.LightEmission, beam.LightInfluence = 1, 0
	beam.Enabled = false
	beam.Parent = holder
	return { Beam = beam, Tail = tail, Head = head }
end

-- `u` of its life through (shown from 0 to 1), from `from` `far` studs along `way`, `length` long and `width` wide at its
-- fullest. Off fast and slowing; its tail catches up as it burns out.
function shootingStar.Draw(
	star: TStar,
	u: number,
	from: Vector3,
	way: Vector3,
	far: number,
	length: number,
	width: number
)
	local beam = star.Beam
	local isShown = u >= 0 and u < 1
	if beam.Enabled ~= isShown then beam.Enabled = isShown end
	if not isShown then return end
	local at = from + way * far * (1 - (1 - u) ^ 2)
	star.Head.WorldPosition = at
	star.Tail.WorldPosition = at - way * length * math.min(u * 5, 1) * (1 - 0.8 * u * u)
	if beam.Width0 ~= width then
		beam.Width0, beam.Width1 = width, width
	end
	beam.Transparency = NumberSequence.new(1 - math.min(u * 8, 1) * (1 - u * u))
end

return shootingStar
