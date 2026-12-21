-- How a thing flying off into the sky (a drop pod, the upgrade pod, the drill) leaves the screen once its climb's time
-- is up: dropped at once where nobody sees it (off the screen or a speck), else it shrinks away to a twinkle, never taken
-- away while it still stands tens of pixels tall.
-- It shrinks by distance, not by size: pushed along the camera's line through its middle, a thing k times as far is
-- drawn 1/k the size on the same spot, for the move its climb makes anyway; `Model:ScaleTo` drew the same at 7-12x the
-- cost (performance/17).
local Workspace = game:GetService("Workspace")
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local skyExit = {}

local Tune = table.freeze({
	-- The shrink, fast at first and slow into a speck as a thing pulling away is, down to MIN_SCALE of its size.
	SHRINK_SECONDS = 0.45,
	MIN_SCALE = 0.04,
	-- Never pushed past this far from the camera, whatever the scale asks: kept well inside what the camera draws.
	MAX_STUDS = 6000,
	-- Under this many pixels across it is a speck, gone without a twinkle.
	SPECK_PIXELS = 2,
	-- The twinkle's peak, in pixels of a 1080-high screen, whatever its distance.
	TWINKLE_PIXELS = 18,
	TWINKLE_SECONDS = 0.3,
})

local BLOCK = "rbxassetid://89149759592651"
local WHITE = Color3.new(1, 1, 1)
-- The bells' fire it rode up on.
local PALE = Color3.fromRGB(255, 226, 150)
local HOT = Color3.fromRGB(255, 146, 36)
-- The twinkle's size over its life, in its peak's units: biggest on its first frame, then shrinking away.
local TWINKLE_SIZE = table.freeze({ { 0, 1 }, { 0.12, 0.68 }, { 0.5, 0.42 }, { 1, 0 } })

export type TExit = {
	-- Its middle from its pivot, and the radius of a ball holding it.
	Middle: Vector3,
	Radius: number,
	StartedAt: number,
}

type TTwinkle = {
	Anchor: Attachment,
	Emitter: ParticleEmitter,
	BusyUntil: number,
}

local host: Part? = nil
local twinkles: { TTwinkle } = {}

-- A thing whose climb is over at `clock` (the caller's), placed where it stands now.
function skyExit.New(model: Model, clock: number): TExit
	local box, size = model:GetBoundingBox()
	return skyExit.NewAround(model:GetPivot():PointToObjectSpace(box.Position), size.Magnitude / 2, clock)
end

-- The same for a thing whose model's box is not what is seen (a rig's clip holds it far over its Heart): a ball of
-- `radius` round `middle`, in the frame Step is handed.
function skyExit.NewAround(middle: Vector3, radius: number, clock: number): TExit
	return { Middle = middle, Radius = radius, StartedAt = clock }
end

-- The pixels a stud covers `depth` studs from the camera, on a screen `screenHeight` pixels high.
local function pixelsPerStud(camera: Camera, depth: number, screenHeight: number): number
	return screenHeight / (2 * depth * math.tan(math.rad(camera.FieldOfView) / 2))
end

-- How many pixels across a ball of `radius` at `center` is drawn, 0 off the screen.
local function pixelsAcross(camera: Camera, center: Vector3, radius: number): number
	local point = camera:WorldToViewportPoint(center)
	if point.Z <= 0 then return 0 end
	local view = camera.ViewportSize
	local across = 2 * radius * pixelsPerStud(camera, point.Z, view.Y)
	local half = across / 2
	if point.X < -half or point.X > view.X + half or point.Y < -half or point.Y > view.Y + half then return 0 end
	return across
end

local function hostOf(): Part
	local found = host
	if found and found.Parent then return found end
	local part = Instance.new("Part")
	part.Name = "SkyExit"
	part.Size = Vector3.one
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = Workspace
	host = part
	return part
end

-- A free twinkle: each holds one emitter of its own, as its Size is set for its distance and that repaints what an
-- emitter already threw.
local function takeTwinkle(now: number): TTwinkle
	for _, twinkle in twinkles do
		if now >= twinkle.BusyUntil then return twinkle end
	end
	local anchor = Instance.new("Attachment")
	anchor.Name = "Twinkle"
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = BLOCK
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.Speed = NumberRange.new(0)
	emitter.Lifetime = NumberRange.new(Tune.TWINKLE_SECONDS * 0.8, Tune.TWINKLE_SECONDS)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.6, 0.05),
		NumberSequenceKeypoint.new(1, 0.4),
	})
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.4, PALE),
		ColorSequenceKeypoint.new(1, HOT),
	})
	emitter.LightEmission = 1
	emitter.Brightness = 2
	emitter.Parent = anchor
	anchor.Parent = hostOf()
	local made = { Anchor = anchor, Emitter = emitter, BusyUntil = 0 }
	table.insert(twinkles, made)
	return made
end

-- A twinkle where it went out, its size kept on the screen at any distance.
local function twinkleAt(camera: Camera, at: Vector3)
	local now = os.clock()
	local twinkle = takeTwinkle(now)
	twinkle.BusyUntil = now + Tune.TWINKLE_SECONDS + 0.05
	local depth = (at - camera.CFrame.Position).Magnitude
	local peak = Tune.TWINKLE_PIXELS / pixelsPerStud(camera, depth, 1080)
	local keys = table.create(#TWINKLE_SIZE)
	for index, key in TWINKLE_SIZE do
		keys[index] = NumberSequenceKeypoint.new(key[1], key[2] * peak)
	end
	twinkle.Emitter.Size = NumberSequence.new(keys)
	twinkle.Anchor.WorldPosition = at
	-- Far over the play: fed to the budget at the camera's focus, so its distance does not cull it (VFX.md 67).
	fxBudget.Emit(twinkle.Emitter, 1, camera.Focus.Position)
end

-- One frame of it leaving, its pivot climbing to `frame` at `clock` (the caller's). Where to stand its pivot, pushed
-- away from the camera; nil once it is gone (out of sight from its first frame on, or shrunk away), when the caller
-- drops it.
function skyExit.Step(exit: TExit, frame: CFrame, clock: number): CFrame?
	local camera = Workspace.CurrentCamera
	if not camera then return nil end

	local u = math.clamp((clock - exit.StartedAt) / Tune.SHRINK_SECONDS, 0, 1)
	local scale = Tune.MIN_SCALE + (1 - Tune.MIN_SCALE) * (1 - u) ^ 2
	local eye = camera.CFrame.Position
	local center = frame * exit.Middle
	local reach = center - eye
	local depth = reach.Magnitude
	if depth < 1e-3 then return nil end
	local far = math.min(depth / scale, math.max(Tune.MAX_STUDS, depth))
	local pushed = eye + reach * (far / depth)
	if pixelsAcross(camera, pushed, exit.Radius) < Tune.SPECK_PIXELS then return nil end
	if u >= 1 then
		twinkleAt(camera, pushed)
		return nil
	end

	return frame + (pushed - center)
end

return skyExit
