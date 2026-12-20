-- The space outside the station's windows (ReplicatedStorage.Models.SkyPieces, the lobby's own: Assets/models/Lobby/Sky),
-- hung for where the scene's cameras look: the burning giant behind the last pod, cut by its window's frame; the broken
-- moon where the side window shows it all the way up the room; rocks near enough to cross in front of both; stars in
-- layers behind. A world far off follows the camera most of the way, so it slides as a thing at its distance does.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Room = require(script.Parent.Room)
-- Through PlayerScripts, the copy that runs.
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)

local Space = {}

local Tune = table.freeze({
	SHELL = 2000,
	BODY_AT = 800,
	-- Where the engine draws less far (GraphicsQualityController.DrawnStuds), each world is brought this share of it
	-- toward the eye, and made as much smaller: the same picture, drawn.
	FIT = 0.96,
	HEART = 5.5,
	HEART_LOW = 0.9,
	HEART_HIGH = 1.7,
	TWINKLE = 3.4,
	TWINKLE_CLEAR = 0.6,
	ROCK_SPEED = 2.4,
	ROCK_TUMBLE = 11,
	SEED = 23,
	-- The worlds' glow over its beat, the more the darker the room's light (Room's air) has gone.
	DARK_LIFT = 1.6,
})
-- How much of the camera's way each shell goes with it, how fast it turns (degrees a second) and which way it breathes.
local SHELLS = table.freeze({
	table.freeze({ Name = "Stars1", Follow = 0.94, Turn = 0.22, Breath = 0 }),
	table.freeze({ Name = "Stars2", Follow = 0.84, Turn = 0.13, Breath = 0 }),
	table.freeze({ Name = "Glints1", Follow = 0.72, Turn = 0.05, Breath = 1 }),
	table.freeze({ Name = "Glints2", Follow = 0.72, Turn = 0.05, Breath = -1 }),
})
-- The worlds: `Toward` in the room's axes (+Z down the room, through the last pod's window), `Ball` how wide the body is
-- (studs), `Share` how much of its mesh that is, and the piece of each that moves by itself.
local WORLDS = table.freeze({
	table.freeze({
		Name = "Giant",
		Toward = Vector3.new(-0.115, 0.105, 1),
		Ball = 158,
		Share = 0.8956,
		Follow = 0.9,
		Moving = "GiantRing",
		MovingShare = 0.5209,
		Tip = CFrame.Angles(0, 0, math.rad(21)) * CFrame.Angles(math.rad(17), 0, 0),
		Spin = 1.6,
		Way = Vector3.zero,
	}),
	table.freeze({
		Name = "Moon",
		Toward = Vector3.new(-0.74, 0.15, -0.67),
		Ball = 176,
		Share = 0.807,
		Follow = 0.86,
		Moving = "MoonShards",
		MovingShare = 0.564,
		Tip = CFrame.identity,
		Spin = 0,
		Way = Vector3.new(0.658, 0.399, 0.638) * 7,
	}),
})
-- Where the rocks drift, in the room's axes: past each window, the nearest far enough never to look like it is coming in.
local BELTS = table.freeze({
	-- Past the last pod's window, crossing it.
	table.freeze({
		Count = 13,
		Low = Vector3.new(-150, -34, 135),
		High = Vector3.new(150, 78, 460),
		Way = Vector3.new(-1, 0.05, 0),
		Small = 4,
		Big = 34,
	}),
	table.freeze({
		Count = 7,
		Low = Vector3.new(-330, -30, -230),
		High = Vector3.new(-105, 70, 40),
		Way = Vector3.new(0, 0.03, 1),
		Small = 4,
		Big = 26,
	}),
	-- The right window's: no world in it, so a thicker belt, and bigger.
	table.freeze({
		Count = 15,
		Low = Vector3.new(90, -40, -260),
		High = Vector3.new(360, 84, 40),
		Way = Vector3.new(0.1, 0.02, 1),
		Small = 5,
		Big = 56,
	}),
})

-- Wide: how wide it is hung (studs, as designed); Fit: the share of its distance and size it is drawn at (fit).
export type TWorld = {
	Part: BasePart,
	Glow: BasePart,
	Extra: BasePart,
	Spec: any,
	Toward: Vector3,
	Surface: SurfaceAppearance?,
	IsShown: boolean,
	Wide: number,
	Fit: number,
}
type TRock = {
	Part: BasePart,
	From: Vector3,
	Belt: any,
	Speed: number,
	Axis: Vector3,
	Tumble: number,
	Turn: CFrame,
	Size: number,
}
export type TSpace = {
	Folder: Folder,
	At: CFrame,
	Shells: { any },
	Worlds: { [string]: TWorld },
	Rocks: { TRock },
	Clock: number,
	Heart: number,
}

local function still(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

-- `pieces` is SkyPieces; `at` the room's frame.
function Space.New(pieces: Instance, at: CFrame): TSpace
	local folder = Instance.new("Folder")
	folder.Name = "Space"
	local function hang(name: string, size: Vector3): BasePart
		local part = (pieces:FindFirstChild(name) :: BasePart):Clone()
		still(part)
		part.Size = size
		part.Parent = folder
		return part
	end

	local shells = table.create(#SHELLS)
	for i, spec in SHELLS do
		shells[i] = { Part = hang(spec.Name, Vector3.one * Tune.SHELL), Spec = spec, Clear = -1 }
	end
	local worlds = {}
	for _, spec in WORLDS do
		local part = hang(spec.Name, Vector3.one * spec.Ball / spec.Share)
		worlds[spec.Name] = {
			Part = part,
			Extra = hang(spec.Moving, Vector3.one * spec.Ball / spec.MovingShare),
			Glow = hang(`{spec.Name}Glow`, Vector3.new(spec.Ball * 2, spec.Ball * 2, 0.2)),
			Spec = spec,
			Toward = at:VectorToWorldSpace(spec.Toward).Unit,
			Surface = part:FindFirstChildOfClass("SurfaceAppearance"),
			IsShown = true,
			Wide = spec.Ball,
			Fit = 1,
		}
	end

	local random = Random.new(Tune.SEED)
	local rocks: { TRock } = {}
	for _, belt in BELTS do
		for index = 1, belt.Count do
			local part = (pieces:FindFirstChild(`Rock{(index - 1) % 3 + 1}`) :: BasePart):Clone()
			still(part)
			-- A few big ones among many small.
			local size = belt.Small + (belt.Big - belt.Small) * random:NextNumber() ^ 2.6
			part.Size *= size / math.max(part.Size.X, part.Size.Z)
			part.Parent = folder
			local low, high = belt.Low, belt.High
			table.insert(rocks, {
				Part = part,
				From = Vector3.new(
					random:NextNumber(low.X, high.X),
					random:NextNumber(low.Y, high.Y),
					random:NextNumber(low.Z, high.Z)
				),
				Belt = belt,
				Speed = Tune.ROCK_SPEED * random:NextNumber(0.5, 1.2),
				Axis = random:NextUnitVector(),
				-- The smaller, the faster it tumbles.
				Tumble = math.rad(Tune.ROCK_TUMBLE) * random:NextNumber(0.4, 1) * 12 / (size + 12),
				Turn = CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), 0),
				Size = size,
			})
		end
	end
	return { Folder = folder, At = at, Shells = shells, Worlds = worlds, Rocks = rocks, Clock = 0, Heart = -1 }
end

-- A world hung elsewhere for a scene outside the room, `toward` in the world's axes and `ball` studs wide; nil puts it back.
function Space.Hang(space: TSpace, name: string, toward: Vector3?, ball: number?)
	local world = space.Worlds[name]
	local spec = world.Spec
	world.Toward = if toward then toward.Unit else space.At:VectorToWorldSpace(spec.Toward).Unit
	world.Wide = ball or spec.Ball
	-- Sized again on its next step.
	world.Fit = -1
end

-- The share of its distance and size `world` is drawn at, for its farthest piece to be inside what the engine draws;
-- sized again when that changes.
local function fit(world: TWorld, reach: number): number
	local spec = world.Spec
	local far = Tune.BODY_AT + world.Wide / math.min(spec.Share, spec.MovingShare) / 2 + spec.Way.Magnitude
	local share = math.min(reach / far, 1)
	if share == world.Fit then return share end
	world.Fit = share
	local wide = world.Wide * share
	world.Part.Size = Vector3.one * wide / spec.Share
	world.Extra.Size = Vector3.one * wide / spec.MovingShare
	world.Glow.Size = Vector3.new(wide * 2, wide * 2, 0.2)
	return share
end

-- The rocks are the room's windows': out of a scene far from it.
function Space.ShowRocks(space: TSpace, isShown: boolean)
	for _, rock in space.Rocks do
		rock.Part.Parent = if isShown then space.Folder else nil
	end
end

function Space.Step(space: TSpace, dt: number, eye: Vector3)
	space.Clock += dt
	local clock = space.Clock
	local middle = space.At.Position
	local off = eye - middle
	local breath = math.sin(clock * 2 * math.pi / Tune.TWINKLE)
	for _, shell in space.Shells do
		local spec = shell.Spec
		shell.Part.CFrame = CFrame.Angles(0, math.rad(clock * spec.Turn % 360), 0) + middle + off * spec.Follow
		if spec.Breath == 0 then continue end
		local clear = math.round((0.5 + 0.5 * breath * spec.Breath) * Tune.TWINKLE_CLEAR * 25) / 25
		if clear == shell.Clear then continue end
		shell.Clear = clear
		shell.Part.Transparency = clear
	end

	local wave = 0.5 - 0.5 * math.cos(clock * 2 * math.pi / Tune.HEART)
	local air, calm = Lighting.Ambient, Room.AIR.Calm
	local dark = math.clamp(1 - (air.R + air.G + air.B) / (calm.R + calm.G + calm.B), 0, 1)
	local heart = math.round(
		(Tune.HEART_LOW + (Tune.HEART_HIGH - Tune.HEART_LOW) * wave) * (1 + Tune.DARK_LIFT * dark) * 10
	) / 10
	local hasBeaten = heart ~= space.Heart
	space.Heart = heart
	local reach = GraphicsQualityController.DrawnStuds() * Tune.FIT
	for _, world in space.Worlds do
		local spec = world.Spec
		-- From the eye: where it hangs as designed, brought its share of the way.
		local share = fit(world, reach)
		local at = eye + (world.Toward * Tune.BODY_AT - off * (1 - spec.Follow)) * share
		-- Each is made to be seen from its +Z.
		local frame = CFrame.lookAlong(at, world.Toward)
		world.Part.CFrame = frame
		world.Glow.CFrame = frame
		world.Extra.CFrame = frame
			* CFrame.new(spec.Way * wave * share)
			* spec.Tip
			* CFrame.Angles(0, math.rad(clock * spec.Spin % 360), 0)
		if world.Surface and hasBeaten then world.Surface.EmissiveStrength = heart end
	end

	for _, rock in space.Rocks do
		rock.Turn = CFrame.fromAxisAngle(rock.Axis, rock.Tumble * dt) * rock.Turn
		rock.Part.CFrame = space.At * (rock.Turn + rock.From + rock.Belt.Way * rock.Speed * clock)
	end
end

function Space.Destroy(space: TSpace)
	space.Folder:Destroy()
	for _, rock in space.Rocks do
		rock.Part:Destroy()
	end
end

return Space
