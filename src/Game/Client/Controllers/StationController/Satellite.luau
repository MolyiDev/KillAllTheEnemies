-- The satellite that fires the Orbital Cannon in the tutorial's Cannon scene (the ending film's, Assets/cinematics/intro/
-- src/Satellite.luau): Models.Satellite (Models.md section 103: rigid parts, each turning about its own Joint) hung in
-- space with its gun along a level line, its wings turning, its rails opening and lighting a level at a time. What
-- gathers at its lens and leaves it is Doomsday's own charge and ray in the cannon's red (cannonRayFx, made by
-- tools/tutorial/cannon_rays.py): streaks of light whirling into a ball that swells, a square frame opening across the
-- aim at each step, a held breath, then three ribbons and pixels racing down them. The shot throws it back, and it
-- drifts home. A plain module: Cannon makes one, steps it and destroys it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local cannonRayFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.cannonRayFx)
local LichCore = require(ReplicatedStorage.GlobalShared.Core.LichCore)

local Satellite = {}

local Tune = table.freeze({
	-- The model's own moves (Models.md 103): the rails' opening (radians), the ring's and the lens's runs down the
	-- barrel (studs).
	RAILS = math.rad(17),
	RING = 1.9,
	LENS = 0.9,
	-- The shot's kick back along the aim (studs), and how fast it drifts home.
	KICK = 3.4,
	KICK_RATE = 2.2,
	-- The ray's reach and half width, as the film fires it.
	REACH = 299,
	HALF_WIDTH = 5.5,
	-- Its fill light (a soft glow: VFX.md 86).
	FILL = Color3.fromRGB(226, 238, 255),
	FILL_BRIGHTNESS = 0.35,
	FILL_RANGE = 40,
	-- The house's square frame for the ray's magic circles (Assets/effects/pistol/images.json's fatframe): no circle,
	-- seal or rune of the Lich's is drawn on the Cannon (the user's, 2026-12-20: square decals only).
	SEAL = "rbxassetid://75984748419851",
	ROUND = table.freeze({
		["rbxassetid://104304356944629"] = true,
		["rbxassetid://123893073605945"] = true,
		["rbxassetid://95964908646384"] = true,
	}),
	-- The caster id the ray is kept under: no character's.
	KEY = -7,
	-- Glows are written in eighths: a write only when one changes.
	GLOW_STEP = 8,
})
-- From the charge's start to the shot.
Satellite.CHARGE = LichCore.Doomsday.RAY_AT

type TPiece = {
	Part: BasePart,
	Rest: CFrame,
	Joint: CFrame?,
	Bone: string,
	Surface: SurfaceAppearance?,
	-- Its glow's level (1 to 5) up its rail, or nil for a piece that glows with the whole charge; the glow written.
	Level: number?,
	Glow: number,
}

export type TSatellite = {
	Model: Model,
	Pieces: { TPiece },
	Parts: { BasePart },
	Frames: { CFrame },
	-- Each rail's turning axis (model space), by its bone.
	Axes: { [string]: Vector3 },
	Fill: Part,
	Kick: number,
	Turn: number,
	HasFired: boolean,
	-- The lens's tip as last posed: where the ray's ball stands.
	Lens: Vector3,
}

-- The RayFx kit (cannonRayKit's templates): Effects.LichFx copied and recoloured as the generator recolours its code.
local function red(color: Color3): Color3
	local h, s, v = color:ToHSV()
	if s < 0.02 or h <= 0.45 or h >= 0.9 then return color end
	local t = math.clamp((h - 0.56) / (0.73 - 0.56), 0, 1)
	return Color3.fromHSV((0.085 - 0.09 * t) % 1, math.min(1, s * 1.08), v)
end

local function redSequence(sequence: ColorSequence): ColorSequence
	local keys = table.create(#sequence.Keypoints)
	for i, key in sequence.Keypoints do
		keys[i] = ColorSequenceKeypoint.new(key.Time, red(key.Value))
	end
	return ColorSequence.new(keys)
end

function Satellite.Warm()
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	if not effects or effects:FindFirstChild("RayFx") then return end
	local source = effects:FindFirstChild("LichFx")
	if not source then return end
	local kit = source:Clone()
	kit.Name = "RayFx"
	for _, item in kit:GetDescendants() do
		if item:IsA("ParticleEmitter") or item:IsA("Beam") or item:IsA("Trail") then
			item.Color = redSequence(item.Color)
			if Tune.ROUND[item.Texture] then item.Texture = Tune.SEAL end
		elseif item:IsA("Decal") or item:IsA("Texture") then
			item.Color3 = red(item.Color3)
			if Tune.ROUND[item.Texture] then item.Texture = Tune.SEAL end
		elseif item:IsA("Light") or item:IsA("BasePart") or item:IsA("SurfaceAppearance") then
			(item :: any).Color = red((item :: any).Color)
		end
	end
	kit.Parent = effects
end

local function boneOf(name: string): string
	local rail = string.match(name, "^(Rail%d)")
	if rail then return rail end
	if name == "Ring" or name == "Lens" or name == "WingR" or name == "WingL" or name == "Dish" then return name end
	return "Body"
end

-- The satellite in `parent`, or nil while the place lacks it.
function Satellite.New(parent: Instance): TSatellite?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local source = if models then models:FindFirstChild("Satellite") else nil
	if not source or not source:IsA("Model") then return nil end
	Satellite.Warm()
	cannonRayFx.SEAL = Tune.SEAL
	local model = source:Clone()
	local pivot = model:GetPivot()
	local pieces: { TPiece } = {}
	local axes: { [string]: Vector3 } = {}
	for _, item in model:GetDescendants() do
		if not item:IsA("BasePart") then continue end
		item.Anchored = true
		item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
		item.CastShadow = false
		local joint = item:FindFirstChild("Joint")
		local rest = pivot:ToObjectSpace(item.CFrame)
		local bone = boneOf(item.Name)
		if item.Name == bone and string.sub(bone, 1, 4) == "Rail" then
			-- A rail opens out from the barrel, about the line across its root.
			local out = Vector3.new(rest.X, 0, rest.Z).Unit
			axes[bone] = (-Vector3.yAxis):Cross(out)
		end
		local level = tonumber(string.match(item.Name, "Charge(%d)$"))
		local power = tonumber(string.match(item.Name, "^Power(%d)$"))
		table.insert(pieces, {
			Part = item,
			Rest = rest,
			Joint = if joint and joint:IsA("Attachment") then joint.CFrame else nil,
			Bone = bone,
			Surface = item:FindFirstChildOfClass("SurfaceAppearance"),
			-- The power rings fill with the charge too, one each fifth of it.
			Level = level or power,
			Glow = -1,
		})
	end
	local fill = Instance.new("Part")
	fill.Name = "Fill"
	fill.Anchored, fill.CanCollide, fill.CanQuery, fill.CanTouch = true, false, false, false
	fill.Transparency = 1
	fill.Size = Vector3.one
	local light = Instance.new("PointLight")
	light.Color = Tune.FILL
	light.Brightness = Tune.FILL_BRIGHTNESS
	light.Range = Tune.FILL_RANGE
	light.Shadows = false
	light.Parent = fill
	fill.Parent = model
	model.Parent = parent
	return {
		Model = model,
		Pieces = pieces,
		Parts = table.create(#pieces),
		Frames = table.create(#pieces),
		Axes = axes,
		Fill = fill,
		Kick = 0,
		Turn = 0,
		HasFired = false,
		Lens = pivot.Position,
	}
end

local function ease(share: number): number
	share = math.clamp(share, 0, 1)
	return share * share * (3 - 2 * share)
end

local function out(share: number, power: number): number
	return 1 - (1 - math.clamp(share, 0, 1)) ^ power
end

local function glow(piece: TPiece, value: number)
	local surface = piece.Surface
	if not surface then return end
	local stepped = math.round(value * Tune.GLOW_STEP) / Tune.GLOW_STEP
	if stepped == piece.Glow then return end
	piece.Glow = stepped
	surface.EmissiveStrength = stepped
end

-- It at `at` (its gun along the level unit `aim`), rolled `roll`; `charge` 0 to 1, `fired` the seconds since the shot
-- (nil: not yet), `clock` any running clock.
function Satellite.Step(
	satellite: TSatellite,
	at: Vector3,
	aim: Vector3,
	roll: number,
	charge: number,
	fired: number?,
	clock: number,
	dt: number
)
	if fired and not satellite.HasFired then
		satellite.HasFired = true
		satellite.Kick = 1
	end
	satellite.Kick *= math.exp(-Tune.KICK_RATE * dt)
	local shiver = if fired then math.exp(-fired * 3) * 0.12 else charge ^ 3 * 0.05
	local place = at
		- aim * satellite.Kick * Tune.KICK
		+ Vector3.new(0, math.sin(clock * 61), math.sin(clock * 47)) * shiver
	local up = -aim
	local frame = CFrame.fromMatrix(place, up:Cross(Vector3.yAxis).Unit, up) * CFrame.Angles(0, roll, 0)
	local open = ease(charge) * 0.6 + (if fired then 0.4 * out(fired / 0.12, 2) else 0)
	satellite.Turn += (0.4 + charge * charge * 11) * dt
	local wings = 0.5 * ease(charge) + 0.06 * math.sin(clock * 0.8)
	local moves = {
		Ring = CFrame.new(0, -Tune.RING * open, 0) * CFrame.Angles(0, satellite.Turn, 0),
		Lens = CFrame.new(0, -Tune.LENS * open, 0) * CFrame.Angles(0, -satellite.Turn * 0.8, 0),
		WingR = CFrame.Angles(wings, 0, 0),
		WingL = CFrame.Angles(wings, 0, 0),
		Dish = CFrame.Angles(0, charge * 1.2, 0),
	}
	local parts, frames = satellite.Parts, satellite.Frames
	local lens = nil
	for i, piece in satellite.Pieces do
		local bone = piece.Bone
		local axis = satellite.Axes[bone]
		local move = if axis then CFrame.fromAxisAngle(axis, Tune.RAILS * open) else moves[bone]
		local joint = piece.Joint
		local placed = frame * piece.Rest
		if move and joint then placed = placed * joint * move * joint:Inverse() end
		parts[i], frames[i] = piece.Part, placed
		if piece.Part.Name == "Lens" then lens = placed end
		-- The charge climbs its rails a level at a time, each level coming up over a breath.
		local level = piece.Level
		if level then
			glow(piece, 0.1 + 2.4 * ease(charge * 5.6 - (level - 1)))
		elseif piece.Part.Name == "Barrel" then
			glow(piece, 0.2 + 2 * charge)
		elseif piece.Part.Name == "Lens" then
			glow(piece, 0.6 + 2.4 * charge)
		elseif piece.Part.Name == "Sink" then
			glow(piece, if fired then 2.5 else 0.2)
		end
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	satellite.Fill.CFrame = frame * CFrame.new(8, 14, -9)
	satellite.Lens = if lens then (lens * CFrame.new(0, -2, 0)).Position else frame.Position
	return frame
end

-- Where the ray takes its caster's feet to be, for its ball to stand at `lens` with the aim along `aim`.
local function feetOf(lens: Vector3, aim: Vector3): Vector3
	return lens - Vector3.new(0, LichCore.Doomsday.RAY_UP, 0) - aim * LichCore.Doomsday.BALL_AHEAD
end

-- The charge begins: Satellite.CHARGE seconds to the shot.
function Satellite.Charge(satellite: TSatellite, aim: Vector3)
	cannonRayFx.Charge(Tune.KEY, feetOf(satellite.Lens, aim), aim)
end

function Satellite.Fire(satellite: TSatellite, aim: Vector3)
	cannonRayFx.Fire(Tune.KEY, feetOf(satellite.Lens, aim), aim, Tune.REACH, Tune.HALF_WIDTH)
end

function Satellite.StepRay(satellite: TSatellite, aim: Vector3, dt: number)
	cannonRayFx.Step(dt, function(): (Vector3?, Vector3?)
		return feetOf(satellite.Lens, aim), aim
	end)
end

function Satellite.Destroy(satellite: TSatellite)
	cannonRayFx.Drop(Tune.KEY)
	satellite.Model:Destroy()
end

return Satellite
