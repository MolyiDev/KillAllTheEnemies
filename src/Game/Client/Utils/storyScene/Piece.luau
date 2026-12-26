-- The parts a story scene is made of, all of them made ahead: they wait far under the map until they are moved in.
local Piece = {}

Piece.PARK = CFrame.new(0, -2000, 0)
-- How far under its place a body is held for the frame its first clip is started in: the clip is on it only once that
-- frame is drawn (GlobalClient/Utils/isPosed).
Piece.UNDER = Vector3.new(0, 60, 0)

-- `part` held where it is put: nobody walks into it, shoots it or finds it.
function Piece.Loosen(part: BasePart)
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
end

function Piece.New(name: string, size: Vector3, holder: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	Piece.Loosen(part)
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.CastShadow = false
	part.Size = size
	part.CFrame = Piece.PARK
	part.Parent = holder
	return part
end

-- One never seen: what an emitter, a lamp or a beam's ends stand on.
function Piece.Unseen(name: string, size: Vector3, holder: Instance): Part
	local part = Piece.New(name, size, holder)
	part.Transparency = 1
	return part
end

return Piece
