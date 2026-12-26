-- The lobby's space, drawn in front of its painted sky (Lighting.DeepSpace, Assets/models/Lobby/Sky) so it has depth: a
-- skybox stands at no distance and cannot slide as the player walks. From far to near: the painted sky turning slowly;
-- two shells of small stars and two of glints, each following the camera only part of the way (its Follow), so it slides
-- as a thing far off does; a burning giant in a ring of stones and a moon broken open, the same way; asteroids really out there, drifting round the
-- station; and a shooting star now and then. This client's own; nothing here is touched, cast on or casts.
--
-- A shell is one mesh (ReplicatedStorage.Models.SkyPieces), so its hundreds of stars are one draw call and never culled
-- one by one. What hangs in front of the shells is solid: it hides their stars, and shows through the halls' windows, which
-- are Glass (Roblox draws nothing see-through behind that).
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local MissionMapController = require(script.Parent.MissionMapController)
-- Through PlayerScripts, the copy that runs.
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local shootingStar = require(script.Parent.Parent.Utils.shootingStar)

local Tune = table.freeze({
	-- The station's middle from the planet's (Workspace.Planet): where everything here stands round.
	MIDDLE = Vector3.new(178, 1695, 0),
	-- Degrees a second the painted sky turns about the world's up.
	SKY_TURN = 0.3,
	-- And the steps it is written in, under a pixel of a 1080 screen (0.065 degrees): each write has the engine work the
	-- sky and its reflections out again, 1 ms of a phone's every frame.
	SKY_STEP = 0.04,
	-- The shells' size (studs across; a part's limit is 2048) and how far in front of them the giant and the moon hang.
	SHELL = 2000,
	BODY_AT = 800,
	-- Where the engine draws less far (GraphicsQualityController.DrawnStuds), each world is brought this share of it
	-- toward the eye, and made as much smaller: the same picture, drawn. The station's walls toward them are nearer still.
	FIT = 0.96,
	-- The light in the giant's and the moon's hearts breathes: seconds a breath, how bright, and the steps it is written in.
	HEART = 5.5,
	HEART_LOW = 0.9,
	HEART_HIGH = 1.7,
	HEART_STEP = 0.1,
	-- The glints breathe, one shell against the other: seconds a breath, and how clear they go.
	TWINKLE = 3.4,
	TWINKLE_CLEAR = 0.6,
	-- Asteroids: how many at the norm and at most, the ring they drift in (the station's own reach, and how far out past it), how
	-- high and low, their size, studs a second along it and degrees a second of their tumble.
	ROCKS = 24,
	ROCKS_MOST = 30,
	RING = Vector3.new(430, 0, 250),
	RING_DEEP = 430,
	LOW = -110,
	HIGH = 230,
	ROCK_SMALL = 9,
	ROCK_BIG = 62,
	ROCK_SPEED = 2.6,
	ROCK_TUMBLE = 7,
	-- They are moved this often (a second): they drift too slowly for anybody to tell.
	ROCK_RATE = 30,
	-- A shooting star: how long between two, how long it lasts, its way and its length (studs) and its width.
	SHOT_MIN = 3,
	SHOT_MAX = 8,
	SHOT_SECONDS = 0.8,
	SHOT_WAY = 330,
	SHOT_LENGTH = 170,
	SHOT_WIDTH = 20,
	SHOT_AT = 900,
	SEED = 11,
})

-- Follow: how much of the camera's way each goes with it (1 is the painted sky's, 0 the station's). Turn: degrees a
-- second, less the nearer it is, so the layers slide over each other even for a player standing still.
local SHELLS = table.freeze({
	table.freeze({ Name = "Stars1", Follow = 0.94, Turn = 0.22, Breath = 0 }),
	table.freeze({ Name = "Stars2", Follow = 0.84, Turn = 0.13, Breath = 0 }),
	table.freeze({ Name = "Glints1", Follow = 0.72, Turn = 0.05, Breath = 1 }),
	table.freeze({ Name = "Glints2", Follow = 0.72, Turn = 0.05, Breath = -1 }),
})
-- The giant stands in the window behind the first pads' pods; the moon up the avenue, left of the range's towers. Ball is
-- how wide the body itself is (studs), Share how much of its mesh that is (the manifest's `ball`, deep.py). Each has one
-- piece that moves by itself, a mesh of its own about the same middle: the giant's ring, turning in its plane (Tip, Spin
-- degrees a second), and what was blown out of the moon, drifting out along Way (studs) and back every Breath seconds.
-- The meshes have no face a camera here can never see: hung elsewhere or turned, they are made again (bodies.py's HUNG).
local BODIES = table.freeze({
	table.freeze({
		Name = "Giant",
		Toward = Vector3.new(0.42, 0.27, -1),
		Ball = 190,
		Share = 0.8956,
		Follow = 0.90,
		Moving = table.freeze({
			Name = "GiantRing",
			Share = 0.5209,
			Tip = CFrame.Angles(0, 0, math.rad(21)) * CFrame.Angles(math.rad(17), 0, 0),
			Spin = 1.6,
			Way = Vector3.zero,
			Breath = 1,
		}),
	}),
	table.freeze({
		Name = "Moon",
		Toward = Vector3.new(1, 0.68, -0.46),
		Ball = 152,
		Share = 0.8070,
		Follow = 0.80,
		Moving = table.freeze({
			Name = "MoonShards",
			Share = 0.5640,
			Tip = CFrame.identity,
			Spin = 0,
			Way = Vector3.new(0.658, 0.399, 0.638) * 7,
			Breath = 11,
		}),
	}),
})

-- Clear: how see-through it was last made. A property keeps fewer digits than a Luau number, so it is never the one compared.
type TShell = { Part: BasePart, Follow: number, Turn: number, Breath: number, Clear: number }
type TMoving = { Name: string, Share: number, Tip: CFrame, Spin: number, Way: Vector3, Breath: number }
-- Ball: the world's width as designed; Far: how far its farthest piece hangs from the eye; Fit: the share of both it is
-- drawn at (fitBodies).
type TBody = {
	Part: BasePart,
	Glow: BasePart,
	Extra: BasePart,
	Moving: TMoving,
	Toward: Vector3,
	Follow: number,
	Surface: SurfaceAppearance?,
	Ball: number,
	Share: number,
	Far: number,
	Fit: number,
}
type TRock = {
	Part: BasePart,
	Angle: number,
	Out: number,
	Height: number,
	Speed: number,
	Axis: Vector3,
	Tumble: number,
	Turn: CFrame,
}
type TShot = { Star: shootingStar.TStar, From: Vector3, Way: Vector3, At: number }

local SkyController = {}

local folder = Instance.new("Folder")
folder.Name = "DeepSpace"
local sky: Sky? = nil
local middle = Vector3.zero
local shells: { TShell } = {}
local bodies: { TBody } = {}
-- Every asteroid made, and the parts and places of those out now (dealRocks).
local rocks: { TRock } = {}
local rockParts: { BasePart } = {}
local rockFrames: { CFrame } = {}
local shot: TShot? = nil
local nextShotAt = 0
local rocksAt = 0
local heartShown = 0
local skyShown = -1
-- What moves with the eye, moved in one call a frame.
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}
local clock = 0
local random = Random.new(Tune.SEED)

local function still(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

-- A copy of the kit's piece `name` in the sky, `size` studs; nil where the place has none.
local function hang(pieces: Instance, name: string, size: Vector3): BasePart?
	local piece = pieces:FindFirstChild(name)
	if not piece or not piece:IsA("BasePart") then return nil end
	local part = piece:Clone()
	still(part)
	part.Size = size
	part.Parent = folder

	return part
end

-- 0 to 1 and back, once every `seconds`.
local function breathOf(seconds: number): number
	return 0.5 - 0.5 * math.cos(clock * 2 * math.pi / seconds)
end

local function buildShells(pieces: Instance)
	for _, spec in SHELLS do
		local part = hang(pieces, spec.Name, Vector3.one * Tune.SHELL)
		if not part then continue end
		table.insert(
			shells,
			{ Part = part, Follow = spec.Follow, Turn = spec.Turn, Breath = spec.Breath, Clear = part.Transparency }
		)
	end
end

local function buildBodies(pieces: Instance)
	for _, spec in BODIES do
		local moving = spec.Moving
		local part = hang(pieces, spec.Name, Vector3.one * spec.Ball / spec.Share)
		local extra = hang(pieces, moving.Name, Vector3.one * spec.Ball / moving.Share)
		local glow = hang(pieces, `{spec.Name}Glow`, Vector3.new(spec.Ball * 2, spec.Ball * 2, 0.2))
		if not part or not extra or not glow then continue end
		table.insert(bodies, {
			Part = part,
			Glow = glow,
			Extra = extra,
			Moving = moving,
			Toward = spec.Toward.Unit,
			Follow = spec.Follow,
			Surface = part:FindFirstChildOfClass("SurfaceAppearance"),
			Ball = spec.Ball,
			Share = spec.Share,
			Far = Tune.BODY_AT + spec.Ball / math.min(spec.Share, moving.Share) / 2 + moving.Way.Magnitude,
			Fit = 1,
		})
	end
end

-- Each world as near and as small as the graphics level needs to draw it whole.
local function fitBodies()
	local reach = GraphicsQualityController.DrawnStuds() * Tune.FIT
	for _, body in bodies do
		local fit = math.min(reach / body.Far, 1)
		body.Fit = fit
		local ball = body.Ball * fit
		body.Part.Size = Vector3.one * ball / body.Share
		body.Extra.Size = Vector3.one * ball / body.Moving.Share
		body.Glow.Size = Vector3.new(ball * 2, ball * 2, 0.2)
	end
end

local function buildRocks(pieces: Instance)
	local kinds: { BasePart } = {}
	for _, piece in pieces:GetChildren() do
		if piece:IsA("BasePart") and string.match(piece.Name, "^Rock%d$") then table.insert(kinds, piece) end
	end
	if #kinds == 0 then return end
	for index = 1, Tune.ROCKS_MOST do
		local part = kinds[(index - 1) % #kinds + 1]:Clone()
		-- A few big ones among many small.
		local size = Tune.ROCK_SMALL + (Tune.ROCK_BIG - Tune.ROCK_SMALL) * random:NextNumber() ^ 3
		part.Size *= size / math.max(part.Size.X, part.Size.Z)
		still(part)
		-- A big one never near enough to look like it is coming in; the smaller, the faster it tumbles.
		local out = math.max(Tune.RING_DEEP * random:NextNumber(), size * 2.5)
		local tumble = math.rad(Tune.ROCK_TUMBLE) * random:NextNumber(0.3, 1)
		rocks[index] = {
			Part = part,
			-- A golden turn on from the last: however many are out, they are spread round the ring.
			Angle = index * math.pi * (3 - math.sqrt(5)),
			Out = out,
			Height = random:NextNumber(Tune.LOW, Tune.HIGH),
			Speed = Tune.ROCK_SPEED * random:NextNumber(0.5, 1) / (Tune.RING.Z + out),
			Axis = random:NextUnitVector(),
			Tumble = tumble * 2 * Tune.ROCK_SMALL / (size + Tune.ROCK_SMALL),
			Turn = CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), 0),
		}
	end
end

-- As many asteroids out as the graphics level has room for.
local function dealRocks()
	local count = math.min(math.round(Tune.ROCKS * GraphicsQualityController.Scale()), #rocks)
	table.clear(rockParts)
	table.clear(rockFrames)
	for index, rock in rocks do
		local isOut = index <= count
		rock.Part.Parent = if isOut then folder else nil
		if isOut then rockParts[index] = rock.Part end
	end
end

local function buildShot()
	local holder = Instance.new("Part")
	holder.Name = "Shot"
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.CFrame = CFrame.identity
	still(holder)
	holder.Parent = folder
	shot = { Star = shootingStar.New(holder), From = Vector3.zero, Way = Vector3.zero, At = -math.huge }
	nextShotAt = random:NextNumber(Tune.SHOT_MIN, Tune.SHOT_MAX)
end

local function stepRocks(dt: number)
	for index in rockParts do
		local rock = rocks[index]
		rock.Angle += rock.Speed * dt
		rock.Turn = CFrame.fromAxisAngle(rock.Axis, rock.Tumble * dt) * rock.Turn
		local at = Vector3.new(
			math.cos(rock.Angle) * (Tune.RING.X + rock.Out),
			rock.Height,
			math.sin(rock.Angle) * (Tune.RING.Z + rock.Out)
		)
		rockFrames[index] = rock.Turn + middle + at
	end
	Workspace:BulkMoveTo(rockParts, rockFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- One now and then, across the part of the sky the player is looking at.
local function stepShot(eye: CFrame)
	local made = shot
	if not made then return end
	if clock >= nextShotAt then
		nextShotAt = clock + random:NextNumber(Tune.SHOT_MIN, Tune.SHOT_MAX)
		local look = eye.LookVector
		local yaw = math.atan2(-look.X, -look.Z) + math.rad(random:NextNumber(-32, 32))
		local from = CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(random:NextNumber(16, 44)), 0, 0)
		local side = if random:NextNumber() < 0.5 then -1 else 1
		made.From = eye.Position + from.LookVector * Tune.SHOT_AT
		made.Way = (from.RightVector * side - from.UpVector * random:NextNumber(0.25, 0.6)).Unit
		made.At = clock
	end

	local u = (clock - made.At) / Tune.SHOT_SECONDS
	shootingStar.Draw(made.Star, u, made.From, made.Way, Tune.SHOT_WAY, Tune.SHOT_LENGTH, Tune.SHOT_WIDTH)
end

local function step(dt: number)
	clock += dt
	-- The mission map has the view, straight down: none of this is in it.
	if MissionMapController.IsOpen() then return end
	local eye = Workspace.CurrentCamera.CFrame
	local off = eye.Position - middle
	local turned = math.floor(clock * Tune.SKY_TURN / Tune.SKY_STEP)
	if sky and turned ~= skyShown then
		skyShown = turned
		sky.SkyboxOrientation = Vector3.new(0, turned * Tune.SKY_STEP % 360, 0)
	end

	local breath = math.sin(clock * 2 * math.pi / Tune.TWINKLE)
	local count = 0
	for _, shell in shells do
		count += 1
		moveParts[count] = shell.Part
		moveFrames[count] = CFrame.Angles(0, math.rad(clock * shell.Turn % 360), 0) + middle + off * shell.Follow
		if shell.Breath == 0 then continue end
		local clear = math.round((0.5 + 0.5 * breath * shell.Breath) * Tune.TWINKLE_CLEAR * 25) / 25
		if clear == shell.Clear then continue end
		shell.Clear = clear
		shell.Part.Transparency = clear
	end

	local heart = Tune.HEART_LOW + (Tune.HEART_HIGH - Tune.HEART_LOW) * breathOf(Tune.HEART)
	heart = math.round(heart / Tune.HEART_STEP) * Tune.HEART_STEP
	local hasBeaten = heart ~= heartShown
	heartShown = heart
	for _, body in bodies do
		-- From the eye: where it hangs as designed, brought its Fit of the way.
		local fit = body.Fit
		local at = eye.Position + (body.Toward * Tune.BODY_AT - off * (1 - body.Follow)) * fit
		-- Each is seen from its +Z.
		local frame = CFrame.lookAlong(at, body.Toward)
		local moving = body.Moving
		moveParts[count + 1], moveFrames[count + 1] = body.Part, frame
		moveParts[count + 2], moveFrames[count + 2] = body.Glow, frame
		moveParts[count + 3] = body.Extra
		moveFrames[count + 3] = frame
			* CFrame.new(moving.Way * breathOf(moving.Breath) * fit)
			* moving.Tip
			* CFrame.Angles(0, math.rad(clock * moving.Spin % 360), 0)
		count += 3
		local surface = body.Surface
		if surface and hasBeaten then surface.EmissiveStrength = heart end
	end
	Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)

	rocksAt += dt
	if rocksAt >= 1 / Tune.ROCK_RATE then
		stepRocks(rocksAt)
		rocksAt = 0
	end
	stepShot(eye)
end

SkyController.OnStart = function()
	local planet = Workspace:WaitForChild("Planet", 30)
	local models = ReplicatedStorage:WaitForChild("Models", 30)
	local pieces = if models then models:WaitForChild("SkyPieces", 30) else nil
	local globe = if planet then planet:WaitForChild("Globe", 30) else nil
	if not pieces or not globe or not globe:IsA("BasePart") then return end
	middle = globe.Position + Tune.MIDDLE

	sky = Lighting:FindFirstChildOfClass("Sky")

	buildShells(pieces)
	buildBodies(pieces)
	fitBodies()
	buildRocks(pieces)
	dealRocks()
	buildShot()
	folder.Parent = Workspace
	GraphicsQualityController.OnChanged:Connect(dealRocks)
	GraphicsQualityController.OnChanged:Connect(fitBodies)
	-- After the camera, so a layer stands where the frame is drawn from.
	RunService:BindToRenderStep(
		"SkyController",
		Enum.RenderPriority.Camera.Value + 2,
		frameLabel("SkyController", step)
	)
end

return Ignis.Register(SkyController)
