-- The AFK world's floating beds (Workspace.Lobby.Map.AfkWorld.Floating: Maps.md section 10), held up by a force under
-- them (VFX.md section 71). Each bobs with a slight sway on the server's clock, so every player sees it at one height,
-- over a field of light with a shaft below it and pixels pushed down out of it; at the bottom of each bob the field
-- catches it, flashing as a square wave and a puff of pixels drop away. Moved on the client only: the server's copy
-- stands still, a fraction of a stud from what is drawn.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local voxels = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.voxels)

local Levitation = {}

local Tune = table.freeze({
	-- The bob: studs up and down from where it was built, seconds a bob (each bed its own, from where it stands), and
	-- the sway's degrees.
	BOB_STUDS = 0.6,
	PERIOD_MIN = 4.6,
	PERIOD_MAX = 6.4,
	SWAY_RAD = math.rad(1.1),
	-- The field under it, as a share of its footprint, how far under its bottom, and its brightness at the top of a bob
	-- and when caught at the bottom.
	FIELD_SHARE = 0.7,
	FIELD_DROP = 0.25,
	FIELD_TOP = 0.7,
	FIELD_CAUGHT = 2.4,
	-- How long the catch's flash takes to fade.
	CATCH_SECONDS = 0.9,
	-- The shaft of light under it.
	SHAFT_STUDS = 5,
	-- Pixels a second pushed down out of the field, and how many the catch throws.
	PIXEL_RATE = 6,
	CATCH_PIXELS = 6,
	-- Past this from the camera it is not moved (too small to see move).
	MOVE_STUDS = 700,
})

-- The house look's sprites (Assets/effects/pistol/images.json, uploaded by 34796361).
local SPRITE = table.freeze({
	Soft = "rbxassetid://131076345923453",
	Frame = "rbxassetid://95964908646384",
	Block = "rbxassetid://89149759592651",
})
-- The plaza's neon blue, lifted to a light core and deepened for the ends of a ramp.
local LIGHT = Color3.fromRGB(170, 205, 255)
local BLUE = Color3.fromRGB(89, 120, 206)
local DEEP = Color3.fromRGB(40, 70, 190)

export type TFloater = {
	Parts: { BasePart },
	-- Each part's CFrame as built, and the list BulkMoveTo is handed each frame.
	Rest: { CFrame },
	Moved: { CFrame },
	-- Where the bob and sway turn about, and its inverse.
	Pivot: CFrame,
	Unpivot: CFrame,
	Period: number,
	Offset: number,
	-- The field's layers: their brightness is the bob's light.
	Field: { ParticleEmitter },
	Wave: ParticleEmitter,
	Pixels: ParticleEmitter,
	-- The bob the last catch was on (nil before the first frame), and when it was (os.clock).
	Bob: number?,
	CaughtAt: number,
	-- The field's light last written.
	Shown: number,
}

local function sequence(points: { { number } }): NumberSequence
	local keys = table.create(#points)
	for index, point in points do
		keys[index] = NumberSequenceKeypoint.new(point[1], point[2])
	end
	return NumberSequence.new(keys)
end

-- A number from where a thing stands, the same on every client, to tell beds' bobs apart.
local function spread(at: Vector3, salt: number): number
	local value = math.sin(at.X * 12.9898 + at.Z * 78.233 + salt * 37.719) * 43758.5453
	return value - math.floor(value)
end

-- A flat layer of light lying under the bed (its particles face up and down), `side` studs across, its brightness
-- written as the bed bobs: a ParticleEmitter's Brightness lights the particles already out, so the field breathes.
local function layer(
	under: Attachment,
	sprite: string,
	side: number,
	transparency: number,
	color: Color3
): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = sprite
	emitter.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	emitter.Speed = NumberRange.new(0.05)
	emitter.SpreadAngle = Vector2.zero
	emitter.Lifetime = NumberRange.new(1.6)
	emitter.Rate = 2.5
	emitter.Size = NumberSequence.new(side)
	emitter.Transparency = sequence({ { 0, 1 }, { 0.3, transparency }, { 0.7, transparency }, { 1, 1 } })
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Brightness = 1
	emitter.LockedToPart = true
	emitter.Parent = under
	return emitter
end

-- The force's parts under a bed `side` studs across: a thin part its size (the pixels are born across it), the
-- attachment the flat layers come off, and the field's layers.
local function lift(
	model: Model,
	bottom: CFrame,
	side: number,
	parent: Instance
): (BasePart, Attachment, { ParticleEmitter })
	local holder = Instance.new("Part")
	holder.Name = model.Name .. "Lift"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CastShadow = false
	holder.Transparency = 1
	holder.Size = Vector3.new(side, 0.05, side)
	holder.CFrame = bottom * CFrame.new(0, -Tune.FIELD_DROP, 0)

	-- The flat layers come off this, its +Y down: a flat sprite lies across its emitter's +Y and takes its X and Z for
	-- its turn (off a Part's face it was turned anyhow, every square a diamond), so they lie square to the bed.
	local under = Instance.new("Attachment")
	under.Name = "Under"
	under.CFrame = CFrame.Angles(math.pi, 0, 0)
	under.Parent = holder

	-- The field: soft light the bed's size, and a square edge round it a little wider.
	local field = {
		layer(under, SPRITE.Soft, side * 1.15, 0.35, BLUE),
		layer(under, SPRITE.Frame, side * 0.95, 0.45, LIGHT),
	}

	-- The shaft: soft light from the field down, wider as it goes, fading out.
	local top = Instance.new("Attachment")
	top.Parent = holder
	local foot = Instance.new("Attachment")
	foot.Position = Vector3.new(0, -Tune.SHAFT_STUDS, 0)
	foot.Parent = holder
	local shaft = Instance.new("Beam")
	shaft.Attachment0 = top
	shaft.Attachment1 = foot
	shaft.Texture = SPRITE.Soft
	shaft.TextureMode = Enum.TextureMode.Stretch
	shaft.Color = ColorSequence.new(BLUE)
	shaft.LightEmission = 1
	shaft.LightInfluence = 0
	shaft.FaceCamera = true
	shaft.Width0 = side * 0.6
	shaft.Width1 = side * 0.85
	shaft.Transparency = sequence({ { 0, 0.6 }, { 0.6, 0.88 }, { 1, 1 } })
	shaft.Parent = holder

	holder.Parent = parent
	return holder, under, field
end

local function emitters(
	holder: BasePart,
	under: Attachment,
	side: number,
	scale: number
): (ParticleEmitter, ParticleEmitter)
	-- The square wave the catch drops: flat, the field's edge growing a little as it falls away and goes out.
	local wave = Instance.new("ParticleEmitter")
	wave.Texture = SPRITE.Frame
	wave.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	wave.Speed = NumberRange.new(4.5)
	wave.Drag = 1.5
	wave.Lifetime = NumberRange.new(0.9)
	wave.Size = sequence({ { 0, side * 0.9 }, { 0.3, side * 1.08 }, { 1, side * 1.2 } })
	wave.Transparency = sequence({ { 0, 0.05 }, { 0.4, 0.45 }, { 1, 1 } })
	wave.Color = ColorSequence.new(LIGHT, BLUE)
	wave.LightEmission = 1
	wave.LightInfluence = 0
	wave.Rate = 0
	wave.SpreadAngle = Vector2.zero
	wave.Parent = under

	-- Pixels pushed down out of the field, hanging as they slow and go out: a steady trickle, a puff on each catch.
	local pixels = Instance.new("ParticleEmitter")
	pixels.Texture = SPRITE.Block
	voxels.Dress(pixels)
	pixels.EmissionDirection = Enum.NormalId.Bottom
	pixels.Shape = Enum.ParticleEmitterShape.Box
	pixels.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	pixels.Speed = NumberRange.new(3, 6)
	pixels.Drag = 2.5
	pixels.Acceleration = Vector3.new(0, 1.2, 0)
	pixels.Lifetime = NumberRange.new(0.9, 1.4)
	pixels.Size = sequence({ { 0, 0.6 }, { 0.25, 1.1 }, { 0.7, 0.85 }, { 1, 0 } })
	pixels.Transparency = sequence({ { 0, 0.05 }, { 0.6, 0.3 }, { 1, 1 } })
	pixels.Color = ColorSequence.new(LIGHT, DEEP)
	pixels.LightEmission = 1
	pixels.LightInfluence = 0
	pixels.SpreadAngle = Vector2.new(25, 25)
	pixels.Rate = Tune.PIXEL_RATE * scale
	pixels.Parent = holder

	return wave, pixels
end

-- Lifts `model` where it stands: its force's parts go in `parent` (a client folder). `scale` is the graphics
-- tier's (GraphicsQualityController.Scale).
function Levitation.Build(model: Model, parent: Instance, scale: number): TFloater
	local pivot, size = model:GetBoundingBox()
	local side = math.min(size.X, size.Z) * Tune.FIELD_SHARE
	local bottom = CFrame.new(pivot.Position - Vector3.new(0, size.Y / 2, 0))
	local holder, under, field = lift(model, bottom, side, parent)
	local wave, pixels = emitters(holder, under, side, scale)

	local parts = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then table.insert(parts, descendant) end
	end
	table.insert(parts, holder)
	local rest = table.create(#parts)
	for index, part in parts do
		rest[index] = part.CFrame
	end

	local at = pivot.Position
	return {
		Parts = parts,
		Rest = rest,
		Moved = table.clone(rest),
		Pivot = CFrame.new(at),
		Unpivot = CFrame.new(-at),
		Period = Tune.PERIOD_MIN + (Tune.PERIOD_MAX - Tune.PERIOD_MIN) * spread(at, 1),
		Offset = spread(at, 2) * 100,
		Field = field,
		Wave = wave,
		Pixels = pixels,
		Bob = nil,
		CaughtAt = -math.huge,
		Shown = Tune.FIELD_TOP,
	}
end

-- The graphics tier's scale changed: the steady trickle of pixels follows it.
function Levitation.SetScale(floater: TFloater, scale: number)
	floater.Pixels.Rate = Tune.PIXEL_RATE * scale
end

-- Moves `floater` to `time` (the server's clock) and lights its field; the catch at the bottom of a bob is thrown here.
function Levitation.Step(floater: TFloater, time: number, eye: Vector3)
	local pivot = floater.Pivot
	if (pivot.Position - eye).Magnitude > Tune.MOVE_STUDS then return end
	local phase = (time + floater.Offset) / floater.Period
	local turn = 2 * math.pi * phase
	local height = Tune.BOB_STUDS * math.sin(turn)
	local sway = Tune.SWAY_RAD
	local tilt = CFrame.Angles(sway * math.sin(turn * 0.71 + 1.3), 0, sway * math.cos(turn * 0.53))
	local offset = pivot * CFrame.new(0, height, 0) * tilt * floater.Unpivot

	local rest, moved = floater.Rest, floater.Moved
	for index, cframe in rest do
		moved[index] = offset * cframe
	end
	-- The field (the last part) rises and falls with the bed but never sways: a flat particle moving off true down turns
	-- toward the slant, so a swaying field drew every square turned.
	local last = #rest
	moved[last] = rest[last] + Vector3.new(0, height, 0)
	Workspace:BulkMoveTo(floater.Parts, moved, Enum.BulkMoveMode.FireCFrameChanged)

	-- The bottom of a bob is three quarters of the way round: the field catches it there.
	local bob = math.floor(phase - 0.75)
	local now = os.clock()
	if bob ~= floater.Bob then
		if floater.Bob ~= nil then
			floater.CaughtAt = now
			fxBudget.Emit(floater.Wave, 1)
			fxBudget.Emit(floater.Pixels, Tune.CATCH_PIXELS)
		end
		floater.Bob = bob
	end

	-- Brighter the lower it sits, and a flash fading off the catch.
	local low = (1 - math.sin(turn)) / 2
	local flash = math.max(1 - (now - floater.CaughtAt) / Tune.CATCH_SECONDS, 0)
	local shown = Tune.FIELD_TOP + (Tune.FIELD_CAUGHT - Tune.FIELD_TOP) * math.max(low * 0.5, flash * flash)
	if math.abs(shown - floater.Shown) > 0.02 then
		floater.Shown = shown
		for _, emitter in floater.Field do
			emitter.Brightness = shown
		end
	end
end

return Levitation
