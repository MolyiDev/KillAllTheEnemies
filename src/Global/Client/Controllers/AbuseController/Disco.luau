-- DISCO: a mirror ball hung over the local player, its coloured lights sweeping the floor round them, confetti coming
-- down and the view changing colour on every beat of the Boombox's own music.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local houseFire = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.houseFire)
local voxels = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.voxels)
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local AbuseCore = require(ReplicatedStorage.GlobalShared.Core.AbuseCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Types = require(script.Parent.Types)

local Tune = table.freeze({
	-- Over the player, and where it comes down from and goes back up to.
	HEIGHT = 13.5,
	HIDDEN = 70,
	COME = 1.1,
	LEAVE = 1.4,
	-- It drifts after the player at this rate, as a thing hung from very high would not.
	FOLLOW = 2.5,
	RADIUS = 2.4,
	RINGS = 8,
	TILE = 0.9,
	SPIN = 0.9,
	-- The lights: how many at graphics scale 1, how far out they sweep and how fast (each half its own way).
	BEAMS = 10,
	LEAST_BEAMS = 5,
	REACH = 30,
	SWEEP = 0.7,
	-- A beam fully shown is this clear at the ball and most of the way down; it fades in this many steps, each one a
	-- write to every beam.
	BEAM_NEAR = 0.1,
	BEAM_FAR = 0.55,
	BEAM_STEPS = 20,
	-- The view's colour: how far toward it, and how much of a beat it takes to turn.
	TINT = 0.28,
	TURN = 0.35,
	SATURATION = 0.2,
	LIGHT = 0.35,
	CONFETTI = 34,
	-- The confetti's longest life: what is falling as it stops comes down before the kit goes.
	CONFETTI_SECONDS = 5,
	-- The whole bar lands on this beat of it.
	BAR = 4,
	PUNCH = 2,
	PUNCH_SECONDS = 0.35,
})

-- A column with soft sides (the chest's light's).
local SOFT = "rbxassetid://73630841936567"

local COLORS = table.freeze({
	Color3.fromRGB(255, 46, 139),
	Color3.fromRGB(80, 205, 255),
	Color3.fromRGB(255, 193, 59),
	Color3.fromRGB(140, 90, 255),
	Color3.fromRGB(51, 217, 128),
})

type TKit = {
	Model: Model,
	Ball: BasePart,
	-- Each half of the lights rides one of these on the floor.
	Floors: { BasePart },
	Beams: { Beam },
	Confetti: { ParticleEmitter },
	Light: PointLight,
	Grade: ColorCorrectionEffect,
}

local kit: TKit? = nil
local isOn = false
local startedAt = 0
local stoppedAt = 0
local beat = -1
local at: Vector3? = nil
-- How much of the beams is drawn, in Tune.BEAM_STEPS: written only when that changes.
local beamsShown = 0

local Disco = {}

local function quiet(part: BasePart)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

-- The ball: rings of mirror tiles on a dark heart, all on one part, so a frame moves one thing.
local function buildBall(model: Model): BasePart
	local heart = Instance.new("Part")
	heart.Name = "Ball"
	heart.Shape = Enum.PartType.Ball
	heart.Size = Vector3.one * (Tune.RADIUS * 2 - 0.4)
	heart.Color = Color3.fromRGB(30, 20, 60)
	heart.Anchored = true
	quiet(heart)

	local count = 0
	for ring = 1, Tune.RINGS do
		local pitch = math.pi * (ring - 0.5) / Tune.RINGS - math.pi / 2
		local around = math.max(math.floor(2 * math.pi * math.cos(pitch) * Tune.RADIUS / (Tune.TILE * 1.1)), 3)
		for index = 1, around do
			count += 1
			local yaw = 2 * math.pi * index / around
			local out = Vector3.new(math.cos(pitch) * math.cos(yaw), math.sin(pitch), math.cos(pitch) * math.sin(yaw))
			local tile = Instance.new("Part")
			tile.Name = "Tile"
			tile.Size = Vector3.new(Tune.TILE, Tune.TILE, 0.3)
			tile.Color = if count % 3 == 0 then COLORS[count % #COLORS + 1] else Color3.fromRGB(232, 236, 250)
			tile.Material = if count % 3 == 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic
			tile.Reflectance = if count % 3 == 0 then 0 else 0.35
			quiet(tile)
			tile.CFrame = CFrame.lookAlong(out * Tune.RADIUS, out)
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = heart
			weld.Part1 = tile
			weld.Parent = tile
			tile.Parent = heart
		end
	end
	heart.Parent = model

	return heart
end

local function build(): TKit
	local model = Instance.new("Model")
	model.Name = "AbuseDisco"
	local ball = buildBall(model)
	local from = Instance.new("Attachment")
	from.Parent = ball
	local light = Instance.new("PointLight")
	light.Range = 45
	light.Brightness = 0
	light.Parent = ball

	local floors, beams = {}, {}
	for index = 1, 2 do
		local floor = Instance.new("Part")
		floor.Name = "Floor"
		floor.Size = Vector3.one
		floor.Transparency = 1
		floor.Anchored = true
		quiet(floor)
		floor.Parent = model
		floors[index] = floor
	end
	local count = math.max(math.round(Tune.BEAMS * GraphicsQualityController.Scale()), Tune.LEAST_BEAMS)
	for index = 1, count do
		local angle = 2 * math.pi * index / count
		-- Near and far in turn, so the pools of light never lie on one ring.
		local reach = Tune.REACH * (if index % 3 == 0 then 0.45 elseif index % 3 == 1 then 1 else 0.72)
		local to = Instance.new("Attachment")
		to.Position = Vector3.new(math.cos(angle) * reach, 0, math.sin(angle) * reach)
		to.Parent = floors[index % 2 + 1]
		local beam = Instance.new("Beam")
		beam.Attachment0 = from
		beam.Attachment1 = to
		beam.FaceCamera = true
		beam.Texture = SOFT
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.Width0 = 0.6
		beam.Width1 = 8
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Segments = 1
		beam.Transparency = NumberSequence.new(1)
		beam.Parent = model
		beams[index] = beam
	end

	local sky = Instance.new("Part")
	sky.Name = "Confetti"
	sky.Size = Vector3.new(60, 1, 60)
	sky.Transparency = 1
	sky.Anchored = false
	sky.Massless = true
	quiet(sky)
	local weld = Instance.new("Weld")
	weld.Part0 = floors[1]
	weld.Part1 = sky
	weld.C0 = CFrame.new(0, 26, 0)
	weld.Parent = sky
	sky.Parent = model
	local confetti = {}
	for index, color in COLORS do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = houseFire.Sprites.BLOCK
		voxels.Dress(emitter)
		emitter.Color = ColorSequence.new(color)
		emitter.Size = NumberSequence.new(0.28)
		emitter.Lifetime = NumberRange.new(Tune.CONFETTI_SECONDS - 1, Tune.CONFETTI_SECONDS)
		emitter.Speed = NumberRange.new(1, 3)
		emitter.EmissionDirection = Enum.NormalId.Bottom
		emitter.Acceleration = Vector3.new(0, -3, 0)
		emitter.Drag = 0.4
		emitter.SpreadAngle = Vector2.new(30, 30)
		emitter.LightInfluence = 0.4
		emitter.Rate = Tune.CONFETTI * GraphicsQualityController.Scale() / #COLORS
		emitter.Enabled = false
		emitter.Parent = sky
		confetti[index] = emitter
	end

	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "AbuseDisco"
	grade.Enabled = false
	grade.Parent = Lighting

	return {
		Model = model,
		Ball = ball,
		Floors = floors,
		Beams = beams,
		Confetti = confetti,
		Light = light,
		Grade = grade,
	}
end

-- Where the player stands: their root, and the floor under it.
local function standing(): (Vector3?, number)
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then return nil, 0 end
	return root.Position, root.Position.Y - root.Size.Y * 1.45
end

local function colorOf(index: number): Color3
	return COLORS[index % #COLORS + 1]
end

-- The beams come and go with the ball, never all at once.
local function fadeBeams(current: TKit, shown: number)
	local stepped = math.round(shown * Tune.BEAM_STEPS) / Tune.BEAM_STEPS
	if stepped == beamsShown then return end
	beamsShown = stepped
	local sequence = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1 - (1 - Tune.BEAM_NEAR) * stepped),
		NumberSequenceKeypoint.new(0.8, 1 - (1 - Tune.BEAM_FAR) * stepped),
		NumberSequenceKeypoint.new(1, 1),
	})
	for _, beam in current.Beams do
		beam.Transparency = sequence
	end
end

local function strike(current: TKit, index: number)
	for order, beam in current.Beams do
		beam.Color = ColorSequence.new(colorOf(index + order))
	end
	current.Light.Color = colorOf(index)
	local place = current.Ball.Position
	local inBar = index % Tune.BAR
	SoundsCore.PlayWorldNamed("Guns", "BoomboxBeat", place)
	if inBar % 2 == 1 then SoundsCore.PlayWorldNamed("Guns", "BoomboxBackbeat", place) end
	if inBar ~= 0 then return end
	SoundsCore.PlayWorldNamed("Guns", "BoomboxDrop", place)
	fovPunch.Punch(Tune.PUNCH, Tune.PUNCH_SECONDS)
end

function Disco.Start(_: Types.TStart)
	if not isOn then
		startedAt = os.clock()
		beat = -1
	end
	isOn = true
	local current = kit or build()
	kit = current
	current.Grade.Enabled = true
	current.Ball.Parent = current.Model
	for _, emitter in current.Confetti do
		emitter.Enabled = true
	end
	current.Model.Parent = Workspace
end

function Disco.Stop()
	if not isOn then return end
	isOn = false
	stoppedAt = os.clock()
	if not kit then return end
	for _, emitter in kit.Confetti do
		emitter.Enabled = false
	end
end

function Disco.Step(now: number, dt: number): boolean
	local current = kit
	if not current then return false end
	local shown = math.clamp((now - startedAt) / Tune.COME, 0, 1)
	shown = 1 - (1 - shown) ^ 3
	if not isOn then
		shown *= 1 - math.clamp((now - stoppedAt) / Tune.LEAVE, 0, 1) ^ 2
	end
	fadeBeams(current, shown)
	if not isOn and shown <= 0 then
		-- The ball is away and its light out; only the confetti still falling is waited for.
		if current.Ball.Parent then
			current.Ball.Parent = nil
			current.Grade.Enabled = false
		end
		if now - stoppedAt < Tune.LEAVE + Tune.CONFETTI_SECONDS then return true end
		current.Model.Parent = nil
		at = nil
		return false
	end

	local position, floorY = standing()
	if position then
		local target = Vector3.new(position.X, floorY, position.Z)
		local from = at or target
		at = from:Lerp(target, 1 - math.exp(-Tune.FOLLOW * dt))
	end
	local ground = at or Workspace.CurrentCamera.Focus.Position
	local elapsed = now - startedAt
	current.Ball.CFrame = CFrame.new(ground + Vector3.new(0, Tune.HIDDEN + (Tune.HEIGHT - Tune.HIDDEN) * shown, 0))
		* CFrame.Angles(0, elapsed * Tune.SPIN, 0)
	for index, floor in current.Floors do
		local way = if index == 1 then 1 else -1
		floor.CFrame = CFrame.new(ground) * CFrame.Angles(0, elapsed * Tune.SWEEP * way, 0)
	end

	local exact = elapsed / AbuseCore.DISCO_BEAT
	local index = math.floor(exact)
	if index ~= beat then
		beat = index
		if isOn then strike(current, index) end
	end
	-- From the last beat's colour to this one's over the beat's first part, the light falling away after each.
	local into = exact - index
	local color = colorOf(index - 1):Lerp(colorOf(index), math.min(into / Tune.TURN, 1))
	current.Grade.TintColor = Color3.new(1, 1, 1):Lerp(color, Tune.TINT * shown)
	current.Grade.Saturation = Tune.SATURATION * shown
	current.Light.Brightness = Tune.LIGHT * shown * (1 - 0.6 * into)

	return true
end

return Disco
