-- The shard a kill drops as shardDrops flies it: each type's own model (ReplicatedStorage.Models.Shards.<Name>,
-- Assets/models/Shards) with its trails, glints and twinkle in the type's colour, and the pop it is thrown out of a body
-- with. Templates and bursts are made once a type, on its first drop.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local lootPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.lootPieces)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)

local Sprites = lootPieces.Sprites
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)

local shardPieces = {}

-- The pops, run at the match's scale (shardDrops sets it each step).
shardPieces.Bursts = scaledEmitters.New()

local Look = table.freeze({
	-- The trails, as the Gem's (lootPieces): a white-hot core in a glow of the type's colour.
	GLOW_WIDTH = 1.15,
	GLOW_LIFE = 0.24,
	CORE_WIDTH = 0.32,
	CORE_LIFE = 0.14,
	-- The pop: a flash of the type's colour, its studded voxels thrown out and streaks. A boss's shard pops BIG times
	-- as hard: it is the prize of the fight.
	FLASH = 1,
	SPARKS = 9,
	STREAKS = 6,
	BIG = 1.8,
})

-- The colour itself and its light and deep shades, as the Gem's light and deep blues are to it.
type TShades = { Color: Color3, Light: Color3, Deep: Color3 }
type TPop = { Flash: ParticleEmitter, Sparks: ParticleEmitter, Streaks: ParticleEmitter }

local templates: { [number]: BasePart } = {}
local pops: { [number]: TPop } = {}
local anchor: Attachment? = nil

local function shadesOf(color: Color3): TShades
	return { Color = color, Light = color:Lerp(WHITE, 0.55), Deep = color:Lerp(BLACK, 0.3) }
end

local function newEmitter(texture: string, shades: TShades): ParticleEmitter
	local emitter = lootPieces.NewEmitter(texture)
	emitter.Color = ColorSequence.new(shades.Light, shades.Color)
	return emitter
end

-- FaceCamera keeps the ribbon flat to the view however the piece tumbles; its width is the attachments' distance.
local function newTrail(part: BasePart, name: string, width: number, lifetime: number): Trail
	local a0 = Instance.new("Attachment")
	a0.Name = name .. "0"
	a0.Position = Vector3.new(-width / 2, 0, 0)
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Name = name .. "1"
	a1.Position = Vector3.new(width / 2, 0, 0)
	a1.Parent = part

	local trail = Instance.new("Trail")
	trail.Name = name
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.FaceCamera = true
	trail.Lifetime = lifetime
	trail.MinLength = 0.05
	trail.LightInfluence = 0
	trail.Enabled = false
	trail.Parent = part
	return trail
end

-- The type's model (or a plain stand-in where the place has none yet), with its trails, the glints it sheds as it goes
-- and the twinkle it gives as it is let go.
local function build(shardId: number): BasePart
	local kind = DataCore.Shards.ById[shardId]
	local shades = shadesOf(if kind then kind.Color else WHITE)
	local models = ReplicatedStorage:WaitForChild("Models")
	local folder = models:FindFirstChild("Shards")
	local found = if folder and kind then folder:FindFirstChild(kind.Name) else nil
	local part: BasePart
	if found and found:IsA("BasePart") then
		part = found:Clone()
	else
		warn(`[shardPieces] no ReplicatedStorage.Models.Shards.{if kind then kind.Name else shardId}; a plain stand-in`)
		local made = Instance.new("Part")
		made.Size = Vector3.new(0.9, 2, 0.7)
		made.Color = shades.Color
		made.Material = Enum.Material.Neon
		part = made
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false

	local glow = newTrail(part, "Glow", Look.GLOW_WIDTH, Look.GLOW_LIFE)
	glow.Color = ColorSequence.new(shades.Color, shades.Deep)
	glow.Transparency = NumberSequence.new(0.15, 1)
	glow.WidthScale = NumberSequence.new(1, 0.2)
	glow.LightEmission = 0.5
	local core = newTrail(part, "Core", Look.CORE_WIDTH, Look.CORE_LIFE)
	core.Color = ColorSequence.new(WHITE, shades.Light)
	core.Transparency = NumberSequence.new(0, 1)
	core.WidthScale = NumberSequence.new(1, 0)
	core.LightEmission = 0.6

	local wake = newEmitter(Sprites.FLARE, shades)
	wake.Name = "Wake"
	wake.LightEmission = 0.5
	wake.Rate = 16
	wake.Lifetime = NumberRange.new(0.25, 0.45)
	wake.Speed = NumberRange.new(0.3, 1)
	wake.Drag = 4
	wake.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8),
		NumberSequenceKeypoint.new(1, 0),
	})
	wake.Transparency = NumberSequence.new(0, 1)
	wake.Parent = part

	-- A star on the shard itself, riding it: given once as it is let go into its pull.
	local twinkle = newEmitter(Sprites.FLARE, shades)
	twinkle.Name = "Twinkle"
	twinkle.Color = ColorSequence.new(WHITE, shades.Light)
	twinkle.LightEmission = 0.7
	twinkle.LockedToPart = true
	twinkle.Lifetime = NumberRange.new(0.28)
	twinkle.Speed = NumberRange.new(0)
	twinkle.RotSpeed = NumberRange.new(-90, 90)
	twinkle.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.3, 3.4),
		NumberSequenceKeypoint.new(1, 0),
	})
	twinkle.Transparency = NumberSequence.new(0, 1)
	twinkle.Parent = part
	return part
end

-- The type's template (unparented, its trails and glints off), built on the first ask: clone it.
function shardPieces.Template(shardId: number): BasePart
	local template = templates[shardId]
	if not template then
		template = build(shardId)
		templates[shardId] = template
	end

	return template
end

-- A clone's trails and wake on or off. Its trails are cleared as they come on: lit at the spot it was parked at, they
-- would draw a ribbon from there.
function shardPieces.Light(part: BasePart, isOn: boolean)
	for _, child in part:GetChildren() do
		if child:IsA("Trail") then
			if isOn then child:Clear() end
			child.Enabled = isOn
		elseif child:IsA("ParticleEmitter") and child.Name == "Wake" then
			child.Enabled = isOn
		end
	end
end

-- The star on `part`, as it is let go into its pull.
function shardPieces.Twinkle(part: BasePart, at: Vector3)
	local twinkle = part:FindFirstChild("Twinkle")
	if twinkle then fxBudget.Emit(twinkle :: ParticleEmitter, 1, at) end
end

local function popOf(shardId: number): TPop
	local known = pops[shardId]
	if known then return known end

	local kind = DataCore.Shards.ById[shardId]
	local shades = shadesOf(if kind then kind.Color else WHITE)
	local at = anchor
	if not at then
		local made = Instance.new("Attachment")
		made.Name = "ShardPops"
		made.Parent = Workspace.Terrain
		anchor = made
		at = made
	end

	local flash = newEmitter(Sprites.FLARE, shades)
	flash.Color = ColorSequence.new(WHITE, shades.Color)
	flash.LightEmission = 0.6
	flash.Lifetime = NumberRange.new(0.18)
	flash.Speed = NumberRange.new(0)
	flash.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.6),
		NumberSequenceKeypoint.new(0.25, 4.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	flash.Transparency = NumberSequence.new(0, 1)
	flash.Parent = at

	-- Studded voxels (VFX.md 105), thrown up and out and falling: chips of the crystal.
	local sparks = newEmitter(voxels.BLOCK, shades)
	sparks.Color = ColorSequence.new(shades.Light, shades.Color)
	sparks.LightEmission = 0.45
	sparks.Brightness = 1.6
	sparks.Lifetime = NumberRange.new(0.35, 0.65)
	sparks.Speed = NumberRange.new(10, 20)
	sparks.SpreadAngle = Vector2.new(70, 70)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.Drag = 4
	sparks.Acceleration = Vector3.new(0, -30, 0)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.32),
		NumberSequenceKeypoint.new(0.8, 0.22),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Transparency = NumberSequence.new(0)
	sparks.Parent = at
	voxels.Dress(sparks)

	local streaks = newEmitter(Sprites.STREAK, shades)
	streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	streaks.Rotation = NumberRange.new(0)
	streaks.LightEmission = 0.5
	streaks.Lifetime = NumberRange.new(0.16, 0.26)
	streaks.Speed = NumberRange.new(18, 30)
	streaks.Drag = 6
	streaks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.5),
		NumberSequenceKeypoint.new(1, 0),
	})
	streaks.Parent = at

	for _, emitter in { flash, sparks, streaks } do
		scaledEmitters.Add(shardPieces.Bursts, emitter)
	end
	local pop: TPop = { Flash = flash, Sparks = sparks, Streaks = streaks }
	pops[shardId] = pop
	return pop
end

-- Whether a shard of `shardId` is the prize of a fight (a boss's), thrown higher, held longer and popped harder.
function shardPieces.IsBig(shardId: number): boolean
	return shardId == EShardsIds.Boss
end

-- The pop a shard of `shardId` is thrown out of a body with, at `at`. Two in one frame share the anchor: the engine
-- draws one burst of an emitter moved and fired twice in a frame, which a blast's many pops hide.
function shardPieces.Pop(shardId: number, at: Vector3)
	local pop = popOf(shardId)
	local big = if shardPieces.IsBig(shardId) then Look.BIG else 1
	local placed = anchor :: Attachment
	placed.Position = at
	fxBudget.Emit(pop.Flash, Look.FLASH, at)
	fxBudget.Emit(pop.Sparks, math.round(Look.SPARKS * big), at)
	fxBudget.Emit(pop.Streaks, math.round(Look.STREAKS * big), at)
end

return shardPieces
