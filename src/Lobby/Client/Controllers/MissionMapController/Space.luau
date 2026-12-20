-- The space behind the mission map's globe: two clouds and two fields of stars, each a tiling picture on a part behind
-- the globe, and a handful of glints nearest of all. Each slides by its own share of the globe's turn and of the pointer,
-- drifts by itself, and swells toward the lens on one loose spring (Draw), the nearest the most: that
-- difference is all the depth there is, as the lens never moves. The clouds take the difficulty's colour; a shooting star
-- crosses now and then. A plain module: init.luau steps it, in the page's 1080 px as Turn does.
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Turn = require(script.Parent.Turn)
local shootingStar = require(script.Parent.Parent.Parent.Utils.shootingStar)
local skyPictures = require(script.Parent.Parent.Parent.Utils.skyPictures)

-- Every depth is made times Turn's DRAWN (LAYERS' At where it is read); what is in page px follows its depth.
local DRAWN = Turn.Tune.DRAWN

local Tune = table.freeze({
	-- A picture's tile at rest (page px), and how fast a drift runs (radians a second, two ways off a clean ratio).
	TILE = 1024,
	-- The widest window drawn for (page px: a phone's, and room to lean).
	WIDEST = 2700,
	DRIFT_X = 0.05,
	DRIFT_Y = 0.037,
	-- The pointer's pull, eased (a share of the way a second).
	LEAN_RATE = 1.8,
	-- How fast the layers go after the globe's turn (a share of the way a second): they glide on as it settles, so each is
	-- seen to fall behind by its own share. Rigid on it, they crossed the screen with it in half a second and read as one.
	FOLLOW_RATE = 1.7,
	-- The spring everything swells on: its period and damping, how much bigger the nearest layer is drawn at 1.
	PERIOD = 0.9,
	DAMP = 0.5,
	SWELL = 0.6,
	-- No layer comes nearer than this (studs): the globe is in front of it, always.
	NEAREST = 960 * DRAWN,
	-- Glints: how many at once on the page they wrap round, their depth and share, sizes (page px) and breath.
	GLINTS = 26,
	GLINT_PAGE = Vector2.new(2760, 1500),
	GLINT_AT = 1200 * DRAWN,
	GLINT_SHARE = 0.15,
	GLINT_DRIFT = 22,
	GLINT_LEAN = 24,
	GLINT_SMALL = 26,
	GLINT_BIG = 78,
	GLINT_BORN = 0.7,
	-- The fields of stars twinkle this much (of their transparency), one half against the other.
	TWINKLE = 0.28,
	-- A shooting star: between two, how long one lasts, its way, length and width (page px), and how many at most.
	SHOT_MIN = 2.5,
	SHOT_MAX = 6.5,
	SHOT_SECONDS = 0.7,
	SHOT_WAY = 805,
	SHOT_LENGTH = 340,
	SHOT_WIDTH = 40,
	SHOTS = 5,
})
-- Far to near. At: studs behind the lens. Share: of the globe's turn. Drift and Lean: page px. Breath: which half of a
-- twinkle it is on. Each step nearer moves 2.5 to 3 times as far as the one behind it: closer than that, two layers read
-- as one.
local LAYERS = table.freeze({
	{ Picture = "Cloud", At = 1400, Tile = 1.5, Share = 0.006, Drift = 14, Lean = 1, Clear = 0.80, Breath = 0 },
	{ Picture = "Cloud", At = 1370, Tile = 1.15, Share = 0.012, Drift = -20, Lean = 2, Clear = 0.86, Breath = 0 },
	{ Picture = "FarA", At = 1330, Tile = 1, Share = 0.02, Drift = 5, Lean = 2.5, Clear = 0.25, Breath = 1 },
	{ Picture = "FarB", At = 1325, Tile = 1, Share = 0.02, Drift = 5, Lean = 2.5, Clear = 0.25, Breath = -1 },
	{ Picture = "MidA", At = 1250, Tile = 1, Share = 0.055, Drift = 12, Lean = 8, Clear = 0, Breath = -1 },
	{ Picture = "MidB", At = 1245, Tile = 1, Share = 0.055, Drift = 12, Lean = 8, Clear = 0, Breath = 1 },
})
-- The two clouds by difficulty.
local CLOUDS = table.freeze({
	table.freeze({ Color3.fromRGB(70, 110, 255), Color3.fromRGB(150, 80, 255) }),
	table.freeze({ Color3.fromRGB(255, 150, 60), Color3.fromRGB(170, 70, 160) }),
	table.freeze({ Color3.fromRGB(150, 70, 255), Color3.fromRGB(255, 70, 190) }),
	table.freeze({ Color3.fromRGB(255, 40, 60), Color3.fromRGB(255, 96, 30) }),
})
local TINTS = table.freeze({
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(180, 214, 255),
	Color3.fromRGB(255, 200, 236),
	Color3.fromRGB(255, 230, 180),
})
local TAN = math.tan(math.rad(Turn.Tune.FOV / 2))

-- Shown and Faded: its size and its decal's Transparency as last written, asked instead of the properties (a fraction
-- comes back off a property as its float32 and never equals the number written).
type TGlint = { Part: Part, Decal: Decal, Home: Vector2, Size: number, Phase: number, Shown: number, Faded: number }
type TShot = { Star: shootingStar.TStar, From: Vector2, Way: Vector2, At: number }
export type TSpace = {
	Folder: Folder,
	-- Clear: how see-through it was last made (a property read back is never quite the number it was given).
	Layers: { { Part: Part, Texture: Texture, Clear: number } },
	Glints: { TGlint },
	GlintParts: { BasePart },
	GlintFrames: { CFrame },
	Shots: { TShot },
	NextShot: number,
	Clock: number,
	Tall: number,
	Lean: Vector2,
	-- The globe's turn as the layers have caught up with it (page px of its ground); nil as it opens.
	Turned: Vector2?,
	-- The spring: where it is, its speed and where it is drawn to.
	Swell: number,
	Speed: number,
	Goal: number,
	-- The difficulty the clouds have come to the colours of; 0 while on their way.
	Level: number,
	Random: Random,
}

local Space = {}

local function part(parent: Instance, name: string): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	made.Transparency = 1
	made.Parent = parent
	return made
end

function Space.New(): TSpace
	local random = Random.new()
	local folder = Instance.new("Folder")
	folder.Name = "MissionSpace"
	local layers = table.create(#LAYERS)
	for index, spec in LAYERS do
		local board = part(folder, spec.Picture)
		local texture = Instance.new("Texture")
		texture.Texture = (skyPictures :: any)[spec.Picture]
		-- A part laid as the lens is shows it its back.
		texture.Face = Enum.NormalId.Back
		texture.Transparency = spec.Clear
		texture.Parent = board
		layers[index] = { Part = board, Texture = texture, Clear = spec.Clear }
	end

	local glints: { TGlint } = table.create(Tune.GLINTS)
	local glintParts = table.create(Tune.GLINTS)
	for index = 1, Tune.GLINTS do
		local board = part(folder, "Glint")
		local decal = Instance.new("Decal")
		decal.Texture = skyPictures.Glint
		decal.Face = Enum.NormalId.Back
		decal.Color3 = TINTS[random:NextInteger(1, #TINTS)]
		decal.Parent = board
		glints[index] = {
			Part = board,
			Decal = decal,
			Home = Vector2.new(random:NextNumber(), random:NextNumber()) * Tune.GLINT_PAGE,
			Size = Tune.GLINT_SMALL + (Tune.GLINT_BIG - Tune.GLINT_SMALL) * random:NextNumber() ^ 2.2,
			Phase = random:NextNumber(0, 2 * math.pi),
			Shown = 0,
			Faded = decal.Transparency,
		}
		glintParts[index] = board
	end

	local holder = part(folder, "Shots")
	holder.Size = Vector3.one
	holder.CFrame = CFrame.identity
	local shots: { TShot } = table.create(Tune.SHOTS)
	for index = 1, Tune.SHOTS do
		shots[index] = { Star = shootingStar.New(holder), From = Vector2.zero, Way = Vector2.xAxis, At = -math.huge }
	end

	return {
		Folder = folder,
		Layers = layers,
		Glints = glints,
		GlintParts = glintParts,
		GlintFrames = table.create(Tune.GLINTS, CFrame.identity),
		Shots = shots,
		NextShot = 0,
		Clock = 0,
		Tall = 0,
		Lean = Vector2.zero,
		Turned = nil,
		Swell = 0,
		Speed = 0,
		Goal = 0,
		Level = 0,
		Random = random,
	}
end

-- It comes out of the dark still rushing back from the lens.
function Space.Open(space: TSpace, level: number)
	space.Swell, space.Speed, space.Goal = 1, 0, 0
	space.Clock = 0
	space.Turned = nil
	space.NextShot = space.Random:NextNumber(1.2, 2)
	Space.Heat(space, level, 1)
	space.Folder.Parent = Workspace
end

function Space.Shut(space: TSpace)
	for _, shot in space.Shots do
		shot.At = -math.huge
		shot.Star.Beam.Enabled = false
	end
	space.Folder.Parent = nil
end

-- Everything is drawn to `goal` (0 at rest, 1 at the lens) and stays.
function Space.Draw(space: TSpace, goal: number)
	space.Goal = goal
end

-- The clouds go `share` of the way to difficulty `level`'s colours, and stay once there.
function Space.Heat(space: TSpace, level: number, share: number)
	local colors = CLOUDS[level]
	if not colors or space.Level == level then return end
	local isThere = true
	for index, color in colors do
		local texture = space.Layers[index].Texture
		local now = texture.Color3:Lerp(color, share)
		local off = math.max(math.abs(now.R - color.R), math.abs(now.G - color.G), math.abs(now.B - color.B))
		local isClose = off < 1 / 255
		isThere = isThere and isClose
		texture.Color3 = if isClose then color else now
	end
	space.Level = if isThere then level else 0
end

local function shoot(space: TSpace)
	local random = space.Random
	for _, shot in space.Shots do
		if shot.Star.Beam.Enabled then continue end
		local side = if random:NextNumber() < 0.5 then -1 else 1
		local angle = math.rad(random:NextNumber(16, 38))
		shot.Way = Vector2.new(math.cos(angle) * side, math.sin(angle))
		shot.From = Vector2.new(random:NextNumber(-700, 700), random:NextNumber(-500, -40))
		shot.At = space.Clock
		return
	end
end

-- `count` shooting stars at once.
function Space.Shower(space: TSpace, count: number)
	for _ = 1, count do
		shoot(space)
	end
end

-- How much bigger the swell draws a layer: what is nearest feels it most.
local function growthOf(space: TSpace, share: number): number
	return math.max(1 + space.Swell * Tune.SWELL * share / Tune.GLINT_SHARE, 0.4)
end

-- How far a layer has slid from where it was made (page px).
local function shiftOf(space: TSpace, turned: Vector2, share: number, drift: number, lean: number): Vector2
	local swim = Vector2.new(math.sin(space.Clock * Tune.DRIFT_X), math.cos(space.Clock * Tune.DRIFT_Y))
	return turned * share + swim * drift - space.Lean * lean
end

-- Everything that eases: the swell's spring, the pointer's pull, and the layers after the globe. Returns how far the
-- globe's ground has moved, as the layers have caught up with it.
local function ease(space: TSpace, yaw: number, pitch: number, dt: number): Vector2
	local left = math.min(dt, 0.1)
	local w = 2 * math.pi / Tune.PERIOD
	while left > 0 do
		local slice = math.min(left, 1 / 120)
		left -= slice
		space.Speed += ((space.Goal - space.Swell) * w * w - space.Speed * 2 * w * Tune.DAMP) * slice
		space.Swell += space.Speed * slice
	end

	local look = Vector2.zero
	if UserInputService.MouseEnabled then
		local half = Workspace.CurrentCamera.ViewportSize / 2
		look = (UserInputService:GetMouseLocation() - half) / half
	end
	space.Lean += (look - space.Lean) * (1 - math.exp(-Tune.LEAN_RATE * dt))

	local goal = Vector2.new(yaw, pitch) * Turn.Tune.DISC
	local turned = space.Turned or goal
	turned += (goal - turned) * (1 - math.exp(-Tune.FOLLOW_RATE * dt))
	space.Turned = turned
	return turned
end

local function stepLayers(space: TSpace, lens: CFrame, turned: Vector2, tall: number, perPx: number)
	local isResized = space.Tall ~= tall
	space.Tall = tall
	local breath = math.sin(space.Clock * 1.9)
	for index, spec in LAYERS do
		local layer = space.Layers[index]
		local at = spec.At * DRAWN
		local scale = perPx * at
		local tile = Tune.TILE * spec.Tile * scale
		if isResized then
			layer.Texture.StudsPerTileU, layer.Texture.StudsPerTileV = tile, tile
			-- The window and a tile each way round it, whole tiles so its middle is a tile's corner.
			local across = math.ceil(Tune.WIDEST * scale / tile / 2 + 1) * 2 * tile
			local down = math.ceil(tall * scale / tile / 2 + 1) * 2 * tile
			layer.Part.Size = Vector3.new(math.min(across, 2048), math.min(down, 2048), 1)
		end

		local shift = shiftOf(space, turned, spec.Share, spec.Drift, spec.Lean) * scale
		local x, y = shift.X % tile - tile / 2, shift.Y % tile - tile / 2
		layer.Part.CFrame = lens * CFrame.new(x, -y, -math.max(at / growthOf(space, spec.Share), Tune.NEAREST))
		if spec.Breath == 0 then continue end
		local clear = math.round((spec.Clear + Tune.TWINKLE * (0.5 + 0.5 * breath * spec.Breath)) * 25) / 25
		if clear == layer.Clear then continue end
		layer.Clear = clear
		layer.Texture.Transparency = clear
	end
end

local function stepGlints(space: TSpace, lens: CFrame, turned: Vector2, scale: number)
	local clock = space.Clock
	local shift = shiftOf(space, turned, Tune.GLINT_SHARE, Tune.GLINT_DRIFT, Tune.GLINT_LEAN)
	local page = Tune.GLINT_PAGE
	-- Spread and swollen where they stand: brought nearer, they would come out in front of the globe.
	local growth = growthOf(space, Tune.GLINT_SHARE)
	for index, glint in space.Glints do
		local at = glint.Home + shift
		local x, y = at.X % page.X - page.X / 2, at.Y % page.Y - page.Y / 2
		space.GlintFrames[index] = lens * CFrame.new(x * growth * scale, -y * growth * scale, -Tune.GLINT_AT)

		-- One by one out of the dark, then each on a breath of its own.
		local born = math.clamp((clock - 0.15 - Tune.GLINT_BORN * index / Tune.GLINTS) / 0.25, 0, 1)
		local size = glint.Size * (1 + 0.28 * math.sin(clock * 2.6 + glint.Phase)) * (1.6 - 0.6 * born)
		size = math.max(math.round(size * growth / 2) * 2, 2) * scale
		if size ~= glint.Shown then
			glint.Shown = size
			glint.Part.Size = Vector3.new(size, size, 0.2)
		end
		local faded = 1 - born
		if faded ~= glint.Faded then
			glint.Faded = faded
			glint.Decal.Transparency = faded
		end
	end
	Workspace:BulkMoveTo(space.GlintParts, space.GlintFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

local function stepShots(space: TSpace, lens: CFrame, scale: number)
	if space.Clock >= space.NextShot then
		space.NextShot = space.Clock + space.Random:NextNumber(Tune.SHOT_MIN, Tune.SHOT_MAX)
		shoot(space)
	end
	for _, shot in space.Shots do
		local from = lens * Vector3.new(shot.From.X * scale, -shot.From.Y * scale, -Tune.GLINT_AT)
		local way = lens:VectorToWorldSpace(Vector3.new(shot.Way.X, -shot.Way.Y, 0))
		local u = (space.Clock - shot.At) / Tune.SHOT_SECONDS
		local far, length, width = Tune.SHOT_WAY * scale, Tune.SHOT_LENGTH * scale, Tune.SHOT_WIDTH * scale
		shootingStar.Draw(shot.Star, u, from, way, far, length, width)
	end
end

-- Once a frame behind the globe turned to (`yaw`, `pitch`), for a lens whose window stands `tall` page px.
function Space.Step(space: TSpace, lens: CFrame, yaw: number, pitch: number, tall: number, dt: number)
	space.Clock += dt
	-- Studs a page px, at a stud from the lens.
	local perPx = TAN / (tall / 2)
	local turned = ease(space, yaw, pitch, dt)
	stepLayers(space, lens, turned, tall, perPx)
	stepGlints(space, lens, turned, perPx * Tune.GLINT_AT)
	stepShots(space, lens, perPx * Tune.GLINT_AT)
end

return Space
