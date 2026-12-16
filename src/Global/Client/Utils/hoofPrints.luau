-- The prints a bull's hooves leave (the Stampede movement): a cloven hoof stamped into the floor and the floor cracked
-- round it, one picture laid on a part each (Assets/effects/stampede/hoof_print.py), taken in turn from one pool over
-- every body, pressed in as the foot lands, kept a while and let go in a few steps.
local Workspace = game:GetService("Workspace")

local hoofPrints = {}

-- The uploaded picture (Assets/effects/stampede/hoof_print_ids.json).
local IMAGE = "rbxassetid://101136276173661"
-- The picture's size (studs), at an avatar's own size: 18 x 20 of the world's pixels.
local WIDTH, DEPTH = 2.25, 2.5

local Tune = table.freeze({
	-- Prints on the floor at once, over every body: the oldest is taken for a new one.
	MOST = 26,
	-- None is laid further than this from the camera.
	RANGE = 90,
	-- Kept this long, then faded in STEPS steps over FADE seconds: a step a write, not one a frame.
	HOLD = 1.5,
	FADE = 1,
	STEPS = 5,
	-- Over the floor, so it never fights it for depth, each a hair over the last so two never fight each other.
	LIFT = 0.02,
	LIFT_STEP = 0.0015,
	THICKNESS = 0.05,
})

local PARKED = CFrame.new(0, -2000, 0)

type TMark = { Part: BasePart, Texture: Texture, At: number, Step: number, Size: number }

local prints: { TMark } = {}
local nextPrint = 1
local lying = 0
local folder: Folder? = nil

local function newPrint(): TMark
	local holder = folder
	if not holder then
		holder = Instance.new("Folder")
		holder.Name = "HoofPrints"
		holder.Parent = Workspace
		folder = holder
	end

	local part = Instance.new("Part")
	part.Name = "HoofPrint"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.CFrame = PARKED
	local texture = Instance.new("Texture")
	texture.Face = Enum.NormalId.Top
	texture.Texture = IMAGE
	texture.Transparency = 1
	texture.Parent = part
	part.Parent = holder
	return { Part = part, Texture = texture, At = 0, Step = Tune.STEPS, Size = 0 }
end

-- A hoof stamped into the floor `at` (its `normal`), its toes toward `ahead`, on a body `size` times an avatar's.
function hoofPrints.Lay(at: Vector3, normal: Vector3, ahead: Vector3, size: number)
	if (at - Workspace.CurrentCamera.CFrame.Position).Magnitude > Tune.RANGE then return end
	local along = ahead - normal * ahead:Dot(normal)
	if along.Magnitude < 0.01 then return end

	local index = nextPrint
	nextPrint = index % Tune.MOST + 1
	local mark = prints[index]
	if not mark then
		mark = newPrint()
		prints[index] = mark
	end
	if mark.Step >= Tune.STEPS then
		lying += 1
	end
	if math.abs(mark.Size - size) > 0.01 then
		mark.Size = size
		mark.Part.Size = Vector3.new(WIDTH * size, Tune.THICKNESS, DEPTH * size)
		mark.Texture.StudsPerTileU = WIDTH * size
		mark.Texture.StudsPerTileV = DEPTH * size
	end

	-- A Top face's picture has its top row at the part's +Z, so the toes are turned ahead by facing that way.
	local lift = Tune.LIFT + index * Tune.LIFT_STEP - Tune.THICKNESS / 2
	mark.Part.CFrame = CFrame.fromMatrix(at + normal * lift, normal:Cross(along.Unit), normal)
	mark.Texture.Transparency = 0
	mark.At = os.clock()
	mark.Step = 0
end

-- Fades what has lain long enough. Costs nothing while the floor is bare.
function hoofPrints.Step()
	if lying == 0 then return end

	local now = os.clock()
	for _, mark in prints do
		if mark.Step >= Tune.STEPS then continue end
		local since = now - mark.At - Tune.HOLD
		if since <= 0 then continue end
		local step = math.min(math.floor(since / Tune.FADE * Tune.STEPS) + 1, Tune.STEPS)
		if step == mark.Step then continue end
		mark.Step = step
		mark.Texture.Transparency = step / Tune.STEPS
		if step < Tune.STEPS then continue end
		lying -= 1
		mark.Part.CFrame = PARKED
	end
end

return hoofPrints
