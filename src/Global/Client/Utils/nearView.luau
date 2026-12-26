-- What comes between the player's eye and the fight is drawn see-through: a piece by the lens (a coin, a shell, a brick
-- off a body, a slab of broken floor) by how much of the view it fills, and what stands nearer than the player's own body (a
-- crystal: meteorPieces). Only LocalTransparencyModifier is written, so whoever owns a piece's Transparency is untouched.
-- A scene's camera (Scriptable) frames what it means to: nothing fades in one. Never for a skinned mesh: every write
-- there rebuilds its cluster (performance/17).
local Workspace = game:GetService("Workspace")

local nearView = {}

-- A piece is solid from this many times its own extent away (it is about a seventh of the view's height there), but
-- never see-through further than FAR_STUDS, and gone at GONE_EXTENTS (half the view).
local SOLID_EXTENTS = 3.5
local GONE_EXTENTS = 1
local FAR_STUDS = 10
-- Written in this many steps, so a piece passing by costs a handful of writes.
local STEPS = 10
-- The view nearer its body than this is first person: nothing stands between them.
local FIRST_PERSON_STUDS = 1.5

-- An eye far from everything: what is drawn for no player's view (a pool in another world) is solid.
nearView.NOWHERE = Vector3.new(0, 1e9, 0)

-- The player's eye; NOWHERE while a scene has the camera.
function nearView.Eye(): Vector3
	local camera = Workspace.CurrentCamera
	if not camera or camera.CameraType == Enum.CameraType.Scriptable then return nearView.NOWHERE end
	return camera.CFrame.Position
end

-- How far from the eye the body the view is on stands; nil in first person and while a scene has the camera.
function nearView.BodyAway(): number?
	local camera = Workspace.CurrentCamera
	if not camera or camera.CameraType == Enum.CameraType.Scriptable then return nil end
	local away = (camera.CFrame.Position - camera.Focus.Position).Magnitude
	return if away > FIRST_PERSON_STUDS then away else nil
end

-- How near the eye a piece of `extent` (its Size's length) starts to fade: past it its owner asks nothing.
function nearView.Reach(extent: number): number
	return math.min(extent * SOLID_EXTENTS, FAR_STUDS)
end

-- `part` and what it draws with (its pictures, trails and glints) `amount` see-through: 0 solid, 1 gone.
function nearView.Write(part: BasePart, amount: number)
	part.LocalTransparencyModifier = amount
	for _, child in part:GetChildren() do
		if child:IsA("Decal") or child:IsA("Trail") or child:IsA("ParticleEmitter") then
			(child :: any).LocalTransparencyModifier = amount
		end
	end
end

-- `part`, last written `faded`, faded for being `distance` from the eye with a `reach` of its own (Reach). Returns what
-- it is written now, for its owner to keep.
function nearView.Fade(part: BasePart, faded: number, distance: number, reach: number): number
	local gone = reach * GONE_EXTENTS / SOLID_EXTENTS
	local share = math.clamp((reach - distance) / (reach - gone), 0, 1)
	local amount = math.round(share * STEPS) / STEPS
	if amount ~= faded then nearView.Write(part, amount) end

	return amount
end

return nearView
