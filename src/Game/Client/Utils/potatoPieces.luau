-- The Hot Potato's bomb as drawn (potatoShow, and `Assets/effects/hotpotato` films it through this module): a copy
-- of the uploaded bomb at ReplicatedStorage.Models.Events.HotPotato (Models.md 89: 6 MeshParts on 3 bones,
-- pixel-painted colour and glow maps), its origin its foot. Every piece rides one Heart (the ball's middle) on a
-- Motor6D, so only the Heart is moved: riding a head, the Heart is on a Motor6D off its holder's root and its pose is
-- that joint's Transform (the root's own space: never placed in the world from a root read at PreRender, which
-- jitters); flying (its fall, a pass), the Heart is anchored and placed. Its fuse turns in the cap's neck and its spark
-- about the rope's line on Motor6D.Transform (never C0 or C1, performance/18). Its squash and swell are the ball's
-- parts' Size (stepped; the fuse rides the cap's top, unscaled) and their joints' Transform. Its lights are its
-- meshes' appearances (a loose model outside every character: a write rebuilds nothing), each written only when its
-- stepped value changes: the two belts of lamps, the shell's heat through its vents and seams, the spark and the
-- rope's ember.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local potatoPieces = {}

local WHITE = Color3.new(1, 1, 1)

-- Its numbers, off the model (Assets/models/Events/HotPotato/rig.json).
local Rig = table.freeze({
	-- The ball's middle over its foot: where the Heart is.
	HEART = 1.0909,
	BALL = 2.1818,
	-- How far its fuse may lean any way in the cap's neck before what the neck hides shows.
	LEAN_MOST = math.rad(22),
	-- The spark's middle along the rope's line past its joint.
	SPARK_OUT = 0.036,
})
potatoPieces.RADIUS = Rig.BALL / 2
potatoPieces.LEAN_MOST = Rig.LEAN_MOST

-- Its look as potato_views.py's STATES judged it: a belt's appearance Color between beeps (its DARK: the dark red of
-- the bomb of Parts over its lit one), the shell's Color and EmissiveTint red-hot and white-hot (a Color only darkens,
-- so it takes the blue out of the iron); its lights.
local Palette = table.freeze({
	BeltOff = Color3.new(96 / 255, 10 / 52, 14 / 40),
	ShellHot = Color3.new(1, 0.42, 0.36),
	ShellWhite = Color3.new(1, 0.82, 0.7),
	TintRed = Color3.new(1, 0.3, 0.12),
	TintWhite = Color3.new(1, 0.86, 0.7),
	Light = Color3.fromRGB(255, 70, 40),
	WhiteHot = Color3.fromRGB(255, 226, 190),
	Spark = Color3.fromRGB(255, 206, 90),
})
-- The ball's parts: what the squash grows.
local BALL_PARTS = table.freeze({ "Shell", "Body", "BeltA", "BeltB" })

-- Its glows' EmissiveStrength as potato_views.py's STATES judged them: a belt lit, the shell red-hot (and how much
-- more white-hot), the spark and the ember lit; a beep's red breath through the shell's vents while it is still cold.
local Glow = table.freeze({
	BELT = 1.2,
	SHELL_RED = 5,
	SHELL_WHITE = 7,
	SHELL_BEEP = 0.45,
	SPARK = 1,
	EMBER = 1,
})

-- Its writes are stepped: this many steps from dark to lit (and per unit of heat), FLICKER_STEPS a unit of the spark's
-- crackle (it changes most frames: fewer steps, fewer writes); its squash and swell in steps of SCALE_STEP (about
-- half a pixel of the ball); its fuse's lean in steps of LEAN_STEP rad.
local STEPS = 16
local FLICKER_STEPS = 8
local SCALE_STEP = 0.03
local LEAN_STEP = 0.01
-- Its lights: the belt's red at a beep's peak and its heat's glow (white-hot is 2), how far they reach; the spark's
-- (a beep's crackle reaches 2.9 at the noise's top). Each peaks at 0.35 with every flare added in (VFX.md 86).
local LIGHT_PEAK = 0.15
local HEAT_LIGHT = 0.1
local LIGHT_RANGE = 21
local SPARK_LIGHT = 0.12
local SPARK_RANGE = 12

-- A part of the ball: its joint off the Heart, its size at rest and its middle off the Heart.
type TBallPart = {
	Part: BasePart,
	Joint: Motor6D,
	Base: Vector3,
	Offset: Vector3,
}

export type TBomb = {
	Model: Model,
	Heart: BasePart,
	-- The joint it rides a head on (Part0 its holder's root while it does).
	Ride: Motor6D,
	Ball: { TBallPart },
	Shell: SurfaceAppearance?,
	BeltA: SurfaceAppearance?,
	BeltB: SurfaceAppearance?,
	Ember: SurfaceAppearance?,
	SparkLook: SurfaceAppearance?,
	-- The fuse's joint off the Heart (its pivot's place off the Heart, which the squash moves) and the spark's off the
	-- fuse (its y the rope's line).
	FuseJoint: Motor6D?,
	FuseAt: Vector3,
	SparkJoint: Motor6D?,
	-- The spark's part (its cue plays on it; the Heart while the model is missing) and its attachment: what flies off
	-- the fuse (potatoFx's runner) is emitted there, along its y.
	SparkPart: BasePart,
	Tip: Attachment,
	Light: PointLight,
	SparkLight: PointLight,
	-- What was last written: the squash (out, up), each belt's glow, the shell's heat and breath, the fuse's lean, the
	-- spark's flicker, whether it is lit, the root it rides (nil: flying).
	Out: number,
	Up: number,
	GlowA: number,
	GlowB: number,
	Heat: number,
	Breath: number,
	Lean: Vector3,
	Flicker: number,
	IsLit: boolean,
	Rider: BasePart?,
}

local missingTemplate = false

local function templateOf(): Model?
	if missingTemplate then return nil end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local found = if events then events:FindFirstChild("HotPotato") else nil
	if found and found:IsA("Model") and found:FindFirstChild("Shell") then return found end
	missingTemplate = true
	warn("potatoPieces: no ReplicatedStorage.Models.Events.HotPotato, the bomb is drawn as nothing")
	return nil
end

-- A copy of one of the model's MeshParts, loose and out of every query.
local function copyOf(source: BasePart): (BasePart, SurfaceAppearance?)
	local part = source:Clone()
	for _, child in part:GetChildren() do
		if not child:IsA("SurfaceAppearance") then child:Destroy() end
	end
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	return part, part:FindFirstChildOfClass("SurfaceAppearance")
end

-- `part` on a Motor6D off `to` about `pivot` (in the part's own space), both where they stand now.
local function jointOf(part: BasePart, pivot: CFrame, to: BasePart, model: Model): Motor6D
	local motor = Instance.new("Motor6D")
	motor.Part0 = to
	motor.Part1 = part
	motor.C0 = to.CFrame:ToObjectSpace(part.CFrame * pivot)
	motor.C1 = pivot
	motor.Parent = part
	part.Parent = model
	return motor
end

local function pivotOf(source: BasePart): CFrame
	local joint = source:FindFirstChild("Joint") :: Attachment?
	return if joint then joint.CFrame else CFrame.identity
end

local function newLight(name: string, color: Color3, range: number, parent: Instance): PointLight
	local light = Instance.new("PointLight")
	light.Name = name
	light.Color = color
	light.Range = range
	light.Brightness = 0
	light.Shadows = false
	light.Parent = parent
	return light
end

-- The model's pieces on the Heart, each where the model has it: the ball's parts and the fuse on joints off the
-- Heart, the spark on one off the fuse.
local function buildFromTemplate(bomb: TBomb, template: Model)
	local heart, model = bomb.Heart, bomb.Model
	local origin = heart.CFrame * CFrame.new(0, -Rig.HEART, 0) * template:GetPivot():Inverse()
	local parts: { [string]: BasePart } = {}
	local sources: { [string]: BasePart } = {}
	local surfaces: { [string]: SurfaceAppearance } = {}
	for _, source in template:GetChildren() do
		if not source:IsA("BasePart") then continue end
		local part, surface = copyOf(source)
		part.CFrame = origin * source.CFrame
		parts[source.Name] = part
		sources[source.Name] = source
		if surface then surfaces[source.Name] = surface end
	end

	for _, name in BALL_PARTS do
		local part = parts[name]
		if not part then continue end
		local joint = jointOf(part, CFrame.identity, heart, model)
		table.insert(bomb.Ball, { Part = part, Joint = joint, Base = part.Size, Offset = joint.C0.Position })
	end
	bomb.Shell, bomb.BeltA, bomb.BeltB = surfaces.Shell, surfaces.BeltA, surfaces.BeltB
	if parts.Shell then bomb.Light.Parent = parts.Shell end

	local fuse = parts.Fuse
	if not fuse then return end
	local fuseJoint = jointOf(fuse, pivotOf(sources.Fuse), heart, model)
	bomb.FuseJoint, bomb.FuseAt, bomb.Ember = fuseJoint, fuseJoint.C0.Position, surfaces.Fuse
	local spark = parts.Spark
	if not spark then return end
	local sparkPivot = pivotOf(sources.Spark)
	bomb.SparkJoint = jointOf(spark, sparkPivot, fuse, model)
	bomb.SparkLook = surfaces.Spark
	bomb.Tip.CFrame = sparkPivot * CFrame.new(0, Rig.SPARK_OUT, 0)
	bomb.Tip.Parent = spark
	bomb.SparkLight.Parent = spark
	bomb.SparkPart = spark
end

-- A new bomb, flying (anchored) and out of sight until placed; parent its Model. Its belts dark, cold, its spark lit.
function potatoPieces.New(): TBomb
	local model = Instance.new("Model")
	model.Name = "HotPotato"
	local heart = Instance.new("Part")
	heart.Name = "Heart"
	heart.Size = Vector3.new(0.2, 0.2, 0.2)
	heart.Transparency = 1
	heart.Anchored = true
	heart.CanCollide = false
	heart.CanQuery = false
	heart.CanTouch = false
	heart.CastShadow = false
	heart.Massless = true
	heart.Parent = model
	model.PrimaryPart = heart
	local ride = Instance.new("Motor6D")
	ride.Name = "Ride"
	ride.Part1 = heart
	ride.Parent = heart

	-- On the Heart where the spark would be until the model's spark takes it, so with no model its pixels still
	-- have a place.
	local tip = Instance.new("Attachment")
	tip.Name = "Tip"
	tip.CFrame = CFrame.new(0.67, 2.4, 0)
	tip.Parent = heart

	local bomb: TBomb = {
		Model = model,
		Heart = heart,
		Ride = ride,
		Ball = table.create(#BALL_PARTS),
		Shell = nil,
		BeltA = nil,
		BeltB = nil,
		Ember = nil,
		SparkLook = nil,
		FuseJoint = nil,
		FuseAt = Vector3.zero,
		SparkJoint = nil,
		SparkPart = heart,
		Tip = tip,
		Light = newLight("BeltLight", Palette.Light, LIGHT_RANGE, heart),
		SparkLight = newLight("SparkLight", Palette.Spark, SPARK_RANGE, tip),
		Out = 1,
		Up = 1,
		GlowA = -1,
		GlowB = -1,
		Heat = -1,
		Breath = -1,
		Lean = Vector3.zero,
		Flicker = -1,
		IsLit = true,
		Rider = nil,
	}
	local template = templateOf()
	if template then buildFromTemplate(bomb, template) end
	potatoPieces.Glow(bomb, 0, 0, 0, 0)
	potatoPieces.Twirl(bomb, 0, 1)

	return bomb
end

function potatoPieces.Free(bomb: TBomb)
	bomb.Ride.Part0 = nil
	bomb.Model:Destroy()
end

-- Rides `root` (posed by Pose), or flies (nil: anchored, placed by Place). Written only when it changes.
function potatoPieces.Ride(bomb: TBomb, root: BasePart?)
	if bomb.Rider == root then return end
	bomb.Rider = root
	if root then
		bomb.Heart.Anchored = false
		bomb.Ride.Part0 = root
		return
	end
	bomb.Ride.Part0 = nil
	bomb.Heart.Anchored = true
end

-- Riding a root: its Heart at `frame` in the root's space.
function potatoPieces.Pose(bomb: TBomb, frame: CFrame)
	bomb.Ride.Transform = frame
end

-- Flying: its Heart at `frame` in the world.
function potatoPieces.Place(bomb: TBomb, frame: CFrame)
	bomb.Heart.CFrame = frame
end

-- The fuse's joint: moved with the cap's top by the squash, leaned by `lean`.
local function writeFuse(bomb: TBomb)
	local joint = bomb.FuseJoint
	if not joint then return end
	local shift = bomb.FuseAt * Vector3.new(bomb.Out - 1, bomb.Up - 1, bomb.Out - 1)
	local lean = bomb.Lean
	local angle = lean.Magnitude
	local turn = if angle > 1e-4 then CFrame.fromAxisAngle(Vector3.yAxis:Cross(lean).Unit, angle) else CFrame.identity
	joint.Transform = CFrame.new(shift) * turn
end

-- Squashed `out` times its size across and `up` times its height (1, 1 at rest), stepped: each part of the ball
-- grown about the Heart, the fuse carried on the cap's top.
function potatoPieces.Squash(bomb: TBomb, out: number, up: number)
	out = math.max(math.round(out / SCALE_STEP) * SCALE_STEP, SCALE_STEP)
	up = math.max(math.round(up / SCALE_STEP) * SCALE_STEP, SCALE_STEP)
	if out == bomb.Out and up == bomb.Up then return end
	bomb.Out, bomb.Up = out, up
	local grow = Vector3.new(out, up, out)
	for _, each in bomb.Ball do
		each.Part.Size = each.Base * grow
		each.Joint.Transform = CFrame.new(each.Offset * (grow - Vector3.one))
	end
	writeFuse(bomb)
end

-- Its fuse leaned in the cap's neck: `lean` a level way in the Heart's space, its length the angle (rad, held to
-- LEAN_MOST), stepped.
function potatoPieces.Lean(bomb: TBomb, lean: Vector3)
	local flat = Vector3.new(lean.X, 0, lean.Z)
	local angle = flat.Magnitude
	if angle > Rig.LEAN_MOST then
		flat *= Rig.LEAN_MOST / angle
	end
	flat = Vector3.new(math.round(flat.X / LEAN_STEP) * LEAN_STEP, 0, math.round(flat.Z / LEAN_STEP) * LEAN_STEP)
	if flat == bomb.Lean then return end
	bomb.Lean = flat
	writeFuse(bomb)
end

-- Its spark turned `turn` rad about the rope's line and burning `flicker` bright (1 as painted; it and the ember with
-- it, and its light), stepped.
function potatoPieces.Twirl(bomb: TBomb, turn: number, flicker: number)
	local joint = bomb.SparkJoint
	if joint then joint.Transform = CFrame.Angles(0, turn, 0) end
	flicker = math.round(math.clamp(flicker, 0, 3) * FLICKER_STEPS) / FLICKER_STEPS
	if flicker == bomb.Flicker or not bomb.IsLit then return end
	bomb.Flicker = flicker
	local spark, ember = bomb.SparkLook, bomb.Ember
	if spark then spark.EmissiveStrength = Glow.SPARK * flicker end
	if ember then ember.EmissiveStrength = Glow.EMBER * (0.6 + 0.4 * flicker) end
	bomb.SparkLight.Brightness = SPARK_LIGHT * flicker
end

-- A belt's look `glow` of the way lit.
local function writeBelt(surface: SurfaceAppearance?, glow: number)
	if not surface then return end
	surface.Color = Palette.BeltOff:Lerp(WHITE, glow)
	surface.EmissiveStrength = Glow.BELT * glow
end

-- Its belts lit `glowA` (the lamps on its axes) and `glowB` (on its diagonals) of the way (0 dark, 1 a beep's peak),
-- its shell heated `heat` of the way to red (past 1, on to white-hot by heat - 1) and breathing `breath` (a beep's red
-- through its vents while it is still cold, 0 to 1), stepped.
function potatoPieces.Glow(bomb: TBomb, glowA: number, glowB: number, heat: number, breath: number)
	glowA = math.round(math.clamp(glowA, 0, 1) * STEPS) / STEPS
	glowB = math.round(math.clamp(glowB, 0, 1) * STEPS) / STEPS
	heat = math.round(math.clamp(heat, 0, 2) * STEPS) / STEPS
	breath = math.round(math.clamp(breath, 0, 1) * STEPS) / STEPS
	local cool, hot = math.min(heat, 1), math.max(heat - 1, 0)
	-- Its breath shows only while it is cold: once red-hot a change of it is no change.
	breath *= 1 - cool
	local isBeltChanged = glowA ~= bomb.GlowA or glowB ~= bomb.GlowB
	local isHeated = heat ~= bomb.Heat
	local isBreathed = breath ~= bomb.Breath
	if glowA ~= bomb.GlowA then writeBelt(bomb.BeltA, glowA) end
	if glowB ~= bomb.GlowB then writeBelt(bomb.BeltB, glowB) end
	if isBeltChanged or isHeated then
		bomb.Light.Brightness = LIGHT_PEAK * math.max(glowA, glowB) + HEAT_LIGHT * heat
		bomb.Light.Color = Palette.Light:Lerp(Palette.WhiteHot, hot)
	end
	bomb.GlowA, bomb.GlowB, bomb.Heat, bomb.Breath = glowA, glowB, heat, breath

	local shell = bomb.Shell
	if not shell then return end
	if isHeated then
		shell.Color = if heat <= 1
			then WHITE:Lerp(Palette.ShellHot, cool)
			else Palette.ShellHot:Lerp(Palette.ShellWhite, hot)
		shell.EmissiveTint = Palette.TintRed:Lerp(Palette.TintWhite, hot)
	end
	if isHeated or isBreathed then
		shell.EmissiveStrength = Glow.SHELL_RED * cool + Glow.SHELL_WHITE * hot + Glow.SHELL_BEEP * breath
	end
end

-- Its spark out (a defused bomb, its ember dying with it) or lit.
function potatoPieces.Spark(bomb: TBomb, isLit: boolean)
	if bomb.IsLit == isLit then return end
	bomb.IsLit = isLit
	if bomb.SparkLook then bomb.SparkPart.Transparency = if isLit then 0 else 1 end
	bomb.SparkLight.Enabled = isLit
	local ember = bomb.Ember
	if ember then ember.EmissiveStrength = if isLit then Glow.EMBER else 0 end
	bomb.Flicker = -1
end

return potatoPieces
