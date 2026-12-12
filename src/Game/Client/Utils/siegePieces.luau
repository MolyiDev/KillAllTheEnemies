-- The Crystal Siege's pieces as drawn (siegeShow): copies of the uploaded models at
-- ReplicatedStorage.Models.Events.CrystalSiege (Models.md 88: pixel-painted colour and glow maps, a MeshPart a bone and
-- one for every light), about twice an avatar's size (the user's: "I want the player to feel tiny at the side of
-- them"). The crystal: a stone plinth, a collar that turns, four claws on pins round a hovering gem, the arrows up each
-- claw lit level by level as souls come in, six shards orbiting. A turret: a pedestal, a yoke turned with the gun's yaw
-- carrying the handlebar its gunner holds, a twin gun whose barrels kick by turns and whose drums turn as it feeds.
-- Every piece rides one anchored Heart, so only the Heart is placed (VFX.md, "a thing of many parts rides one part");
-- every joint moves by its Motor6D's Transform (never C0 or C1, performance/18). The gun's forward is -Z
-- (CFrame.lookAt's), its right +X. Lights are the meshes' appearances (loose parts: a write rebuilds nothing), each
-- written only when its stepped value changes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local siegePieces = {}

local WHITE = Color3.new(1, 1, 1)

local Palette = table.freeze({
	StoneDark = Color3.fromRGB(38, 40, 54),
	SteelLight = Color3.fromRGB(150, 160, 182),
	Amber = Color3.fromRGB(255, 176, 40),
	Hurt = Color3.fromRGB(255, 70, 70),
	-- The prize's gold (the Gold colourway's tone 3).
	Gold = Color3.fromRGB(255, 205, 60),
	-- A light not lit (its appearance's Color over grey glass), the power's lights dark, and a broken crystal's every
	-- piece (a Color can only darken its map).
	Off = Color3.new(0.2, 0.3, 0.34),
	PowerOff = Color3.new(0.55, 0.6, 0.62),
	Dead = Color3.fromRGB(105, 110, 122),
})
siegePieces.Palette = Palette

-- The crystal's colourways: its own maps' (Teal), the Ways folder's (Hurt, Gold), and Dead (Teal darkened, unlit).
export type TWay = "Teal" | "Hurt" | "Gold" | "Dead"
local WAY_COLORS: { [string]: Color3 } = {
	Teal = Color3.fromRGB(60, 255, 205),
	Hurt = Palette.Hurt,
	Gold = Palette.Gold,
	Dead = Palette.StoneDark,
}

-- Its numbers, off the models (Assets/models/Events/CrystalSiege/rig_*.json, turned half round: x right, -z front).
local Size = table.freeze({
	-- The gem's middle as it falls held in its shut claws, how far it lifts to hover (where the file has it), how tall.
	GEM_AT = 10.7,
	HOVER = 1.2,
	GEM_TALL = 12.8,
	-- A claw shut on the gem and thrown wide, from where it stands while the gem hovers (about its pin, point out).
	CLAW_SHUT = math.rad(-12),
	CLAW_WIDE = math.rad(22),
	-- A shard's middle at least this far out of the gem's line clears the open claws.
	SHARD_CLEAR = 6.9,
	-- The plinth and the step, as the collider a player bumps into.
	PLINTH = Vector2.new(14.4, 2.5),
	STEP = Vector2.new(10.4, 1.6),
	-- A turret: its gun's pivot, its muzzles and the ports its casings fly from (right, left), its grips, its lamps.
	PIVOT_Y = 4.8,
	MUZZLE = Vector3.new(1.55, 5, -9.15),
	PORT = Vector3.new(2.3, 5.1, -1.2),
	GRIP = Vector3.new(0.95, 3.25, 2.76),
	LAMP = Vector3.new(1.55, 6.1, 0.75),
	-- How far a barrel slides back in its jacket.
	KICK = 0.5,
	-- How far the gun looks down and up (from 30 down its muzzles are in the floor): its fold is the first.
	PITCH_DOWN = math.rad(-26),
	PITCH_UP = math.rad(34),
})
siegePieces.GEM_AT = Size.GEM_AT
siegePieces.HOVER = Size.HOVER
siegePieces.GEM_TALL = Size.GEM_TALL
siegePieces.SHARD_CLEAR = Size.SHARD_CLEAR
siegePieces.SHARDS = 6
siegePieces.CLAWS = 4
siegePieces.LEVELS = 4
siegePieces.PITCH_DOWN = Size.PITCH_DOWN
siegePieces.PITCH_UP = Size.PITCH_UP
siegePieces.CLAW_SHUT = Size.CLAW_SHUT
siegePieces.CLAW_WIDE = Size.CLAW_WIDE

-- Its glows' EmissiveStrength (the glow maps are the colour maps' twins), as siege_views.py's STATES judged them: the
-- power at full (the conduits, the collar's dashes, the well; a turret's stripes, rim and sight), a lit level of the
-- claws' arrows and its flash, the lamp, a brake's vents white hot.
local Glow = table.freeze({
	POWER = 1,
	WELL = 1.6,
	FILL = 1,
	FILL_FLASH = 2.4,
	LAMP = 0.7,
	HEAT = 9,
})
-- The gem's PointLight from its glow, never past a glow that stays' 0.35 (VFX.md 86): brighter, it washed the
-- crystal's and the turrets' paint flat.
local LightGlow = table.freeze({
	BASE = 0.08,
	PER_GLOW = 0.1,
	PEAK = 0.35,
})
-- How many steps each is written in.
local Steps = table.freeze({
	POWER = 20,
	GEM = 24,
	FILL = 12,
	HEAT = 24,
	LIGHT = 16,
})

-- A lit piece: its part and the appearance it wears now (a colourway swaps it), with the others made as asked.
type TSurface = { Part: BasePart, Current: SurfaceAppearance, Ways: { [string]: SurfaceAppearance } }

export type TCrystal = {
	Model: Model,
	Heart: Part,
	-- Where its heart and collar were last put.
	Feet: CFrame,
	CollarAngle: number,
	Body: BasePart?,
	Gem: BasePart?,
	-- The gem's middle in its own part's space (its joint).
	GemPivot: CFrame,
	GemJoint: Motor6D?,
	Collar: Motor6D?,
	Claws: { Motor6D },
	ClawAngles: { number },
	-- Level k of claw c is Fills[c][k].
	FillParts: { { BasePart } },
	Shards: { Motor6D },
	Light: PointLight,
	-- Every piece's appearance, and by what each lights.
	Surfaces: { TSurface },
	Power: { TSurface },
	Wells: { TSurface },
	Gems: { TSurface },
	Fills: { { TSurface } },
	Way: TWay,
	Ways: Folder?,
	-- What was last written: the power, the gem's glow, each level's (lit, its flash or filling), the light.
	PowerShown: number,
	GemShown: number,
	LevelLit: { boolean },
	LevelShown: { number },
	LightShown: number,
	-- Whether its gem is drawn (gone once it bursts).
	IsGemShown: boolean,
}

export type TTurret = {
	Model: Model,
	Heart: Part,
	Yoke: BasePart,
	Gun: BasePart,
	Lamp: BasePart,
	YokeJoint: Motor6D?,
	GunJoint: Motor6D?,
	Barrels: { Motor6D },
	Drums: { Motor6D },
	-- Its muzzles (right, left: each on its barrel, beside its casings' Port), its grips (on the yoke) and its prompt's
	-- place (on the Heart).
	Muzzles: { Attachment },
	RightGrip: Attachment,
	LeftGrip: Attachment,
	PromptAt: Attachment,
	Bodies: { SurfaceAppearance },
	BarrelGlows: { SurfaceAppearance },
	LampGlow: SurfaceAppearance?,
	-- What was last written.
	Base: CFrame,
	Yaw: number,
	Pitch: number,
	Kicks: { number },
	DrumAngle: number,
	PowerShown: number,
	Heat: number,
	LampColor: Color3,
	LampOn: boolean,
}

local missingTemplate = false

local function templateOf(name: string): Model?
	if missingTemplate then return nil end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local folder = if events then events:FindFirstChild("CrystalSiege") else nil
	-- An offline film mounts the file under its own name: one level deeper.
	local found = if folder then folder:FindFirstChild(name, true) else nil
	if found and found:IsA("Model") then return found end
	missingTemplate = true
	warn("siegePieces: no ReplicatedStorage.Models.Events.CrystalSiege, the siege is drawn as nothing")
	return nil
end

local function newPart(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = WHITE
	part.Transparency = 1
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	return part
end

-- A copy of one of the model's MeshParts, loose and out of every query.
local function copyOf(source: BasePart): BasePart
	local part = source:Clone()
	for _, child in part:GetChildren() do
		if not child:IsA("SurfaceAppearance") then child:Destroy() end
	end
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	return part
end

-- `part` welded to `to` where it stands now.
local function weld(part: BasePart, to: BasePart, model: Model)
	local joint = Instance.new("Weld")
	joint.Part0 = to
	joint.Part1 = part
	joint.C0 = to.CFrame:ToObjectSpace(part.CFrame)
	joint.Parent = part
	part.Parent = model
end

-- `part` on a Motor6D off `to` about `pivot` (in the part's space; both where they stand now): its Transform turns it
-- there, in the pivot's frame.
local function hinge(part: BasePart, pivot: CFrame, to: BasePart, model: Model): Motor6D
	local motor = Instance.new("Motor6D")
	motor.Part0 = to
	motor.Part1 = part
	motor.C0 = to.CFrame:ToObjectSpace(part.CFrame * pivot)
	motor.C1 = pivot
	motor.Parent = part
	part.Parent = model
	return motor
end

local function jointOf(source: BasePart): CFrame
	local at = source:FindFirstChild("Joint") :: Attachment?
	return if at then at.CFrame else CFrame.identity
end

-- The template's parts copied onto a heart at the origin (the model's foot), by name, with their sources.
local function copyParts(template: Model, heart: Part): ({ [string]: BasePart }, { [string]: BasePart })
	local pivot = template:GetPivot():Inverse()
	local parts: { [string]: BasePart } = {}
	local sources: { [string]: BasePart } = {}
	for _, source in template:GetChildren() do
		if not source:IsA("BasePart") then continue end
		local part = copyOf(source)
		part.CFrame = heart.CFrame * pivot * source.CFrame
		parts[source.Name] = part
		sources[source.Name] = source
	end
	return parts, sources
end

local function surfaceOf(part: BasePart): TSurface?
	local current = part:FindFirstChildOfClass("SurfaceAppearance")
	if not current then return nil end
	return { Part = part, Current = current, Ways = { Teal = current } }
end

local function stepped(value: number, steps: number): number
	return math.round(math.max(value, 0) * steps) / steps
end

-- ============================== The crystal

-- The model's pieces on the crystal's Heart, each jointed or welded to its bone's part.
local function buildCrystal(crystal: TCrystal, template: Model)
	local heart, model = crystal.Heart, crystal.Model
	local parts, sources = copyParts(template, heart)
	local body = parts.Body
	if not body then return end
	weld(body, heart, model)
	crystal.Body = body
	local byPart: { [BasePart]: TSurface } = {}
	local function lit(part: BasePart): TSurface
		local surface = byPart[part] or surfaceOf(part)
		if surface and not byPart[part] then
			byPart[part] = surface
			table.insert(crystal.Surfaces, surface)
		end
		return surface :: TSurface
	end
	for _, part in parts do
		lit(part)
	end

	local well = parts.Well
	if well then
		weld(well, body, model)
		table.insert(crystal.Wells, lit(well))
	end
	local collar = parts.Collar
	if collar then
		crystal.Collar = hinge(collar, jointOf(sources.Collar), body, model)
		table.insert(crystal.Power, lit(collar))
	end
	table.insert(crystal.Power, lit(body))

	for c = 1, siegePieces.CLAWS do
		local claw = parts[`Claw{c}`]
		if not claw then continue end
		crystal.Claws[c] = hinge(claw, jointOf(sources[`Claw{c}`]), body, model)
		crystal.ClawAngles[c] = math.huge
		crystal.FillParts[c] = {}
		for k = 1, siegePieces.LEVELS do
			local fill = parts[`Claw{c}Fill{k}`]
			if not fill then continue end
			weld(fill, claw, model)
			crystal.FillParts[c][k] = fill
			crystal.Fills[k] = crystal.Fills[k] or {}
			table.insert(crystal.Fills[k], lit(fill))
		end
	end

	local gem = parts.Gem
	if gem then
		crystal.GemPivot = jointOf(sources.Gem)
		crystal.GemJoint = hinge(gem, crystal.GemPivot, body, model)
		crystal.Gem = gem
		crystal.Light.Parent = gem
		table.insert(crystal.Gems, lit(gem))
		for n = 1, 8 do
			local spur = parts[`Spur{n}`]
			if not spur then continue end
			weld(spur, gem, model)
			table.insert(crystal.Gems, lit(spur))
		end
	end

	-- Six copies of the one shard, each on a joint at the gem's middle where it hovers: siegeShow orbits each.
	local shard = parts.Shard
	if shard and gem then
		local middle = gem.CFrame * crystal.GemPivot
		for index = 1, siegePieces.SHARDS do
			local copy = if index == 1 then shard else copyOf(shard)
			copy.CFrame = middle
			local motor = Instance.new("Motor6D")
			motor.Part0 = body
			motor.Part1 = copy
			motor.C0 = body.CFrame:ToObjectSpace(middle)
			motor.C1 = CFrame.identity
			motor.Parent = copy
			copy.Parent = model
			crystal.Shards[index] = motor
			table.insert(crystal.Gems, lit(copy))
		end
	end
	crystal.Ways = template:FindFirstChild("Ways") :: Folder?
end

-- A new crystal: claws shut on its gem, unlit, as it falls; parented to nothing (the caller parents its Model).
function siegePieces.NewCrystal(): TCrystal
	local model = Instance.new("Model")
	model.Name = "SiegeCrystal"
	local heart = newPart("Heart", Vector3.one)
	heart.Anchored = true
	heart.Parent = model
	model.PrimaryPart = heart

	-- Players bump into its plinth and step, never into its claws; shots and the camera pass it (CanQuery off).
	for _, size in { Size.PLINTH, Size.STEP } do
		local foot = if size == Size.STEP then Size.PLINTH.Y else 0
		local collider = newPart("Collider", Vector3.new(size.Y, size.X, size.X))
		collider.Shape = Enum.PartType.Cylinder
		collider.CanCollide = true
		collider.CFrame = CFrame.new(0, foot + size.Y / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
		weld(collider, heart, model)
	end

	local light = Instance.new("PointLight")
	light.Name = "Glow"
	light.Range = 24
	light.Brightness = 0
	light.Color = WAY_COLORS.Teal
	light.Shadows = false
	light.Parent = heart

	local crystal: TCrystal = {
		Model = model,
		Heart = heart,
		Feet = CFrame.identity,
		CollarAngle = math.huge,
		Body = nil,
		Gem = nil,
		GemPivot = CFrame.identity,
		GemJoint = nil,
		Collar = nil,
		Claws = {},
		ClawAngles = {},
		FillParts = {},
		Shards = {},
		Light = light,
		Surfaces = {},
		Power = {},
		Wells = {},
		Gems = {},
		Fills = {},
		Way = "Teal",
		Ways = nil,
		PowerShown = -1,
		GemShown = -1,
		LevelLit = {},
		LevelShown = {},
		LightShown = -1,
		IsGemShown = true,
	}
	local template = templateOf("SiegeCrystal")
	if template then buildCrystal(crystal, template) end
	for c = 1, #crystal.Claws do
		siegePieces.Claw(crystal, c, Size.CLAW_SHUT)
	end
	siegePieces.Gem(crystal, Vector3.zero, 0)

	return crystal
end

-- Its foot at `feet` (on the floor under its middle, turned its way).
function siegePieces.PlaceCrystal(crystal: TCrystal, feet: CFrame)
	if feet ~= crystal.Feet then
		crystal.Feet = feet
		crystal.Heart.CFrame = feet
	end
end

-- Its gem `offset` (in its foot's frame) from where it is held as it falls, turned `spin` rad about its line.
function siegePieces.Gem(crystal: TCrystal, offset: Vector3, spin: number)
	local joint = crystal.GemJoint
	if not joint then return end
	joint.Transform = CFrame.new(offset.X, offset.Y - Size.HOVER, offset.Z) * CFrame.Angles(0, spin, 0)
end

-- Where its gem's middle is now, in the world.
function siegePieces.GemMiddle(crystal: TCrystal): Vector3
	local gem = crystal.Gem
	if not gem then return crystal.Heart.Position + Vector3.new(0, Size.GEM_AT, 0) end
	return (gem.CFrame * crystal.GemPivot).Position
end

-- Claw `index` turned `angle` rad about its pin from where it stands while the gem hovers (CLAW_SHUT shut on the gem,
-- CLAW_WIDE thrown wide), its point swinging out.
function siegePieces.Claw(crystal: TCrystal, index: number, angle: number)
	local joint = crystal.Claws[index]
	if not joint or math.abs(angle - crystal.ClawAngles[index]) < 1e-4 then return end
	crystal.ClawAngles[index] = angle
	joint.Transform = CFrame.Angles(angle, 0, 0)
end

-- Its collar turned `angle` rad about the plinth's line.
function siegePieces.Collar(crystal: TCrystal, angle: number)
	local joint = crystal.Collar
	if not joint or math.abs(angle - crystal.CollarAngle) < 1e-4 then return end
	crystal.CollarAngle = angle
	joint.Transform = CFrame.Angles(0, angle, 0)
end

-- Shard `index` at `frame`, in its foot's frame off the gem's middle where it hovers.
function siegePieces.Shard(crystal: TCrystal, index: number, frame: CFrame)
	local joint = crystal.Shards[index]
	if joint then joint.Transform = frame end
end

-- Where level `level` of claw `claw`'s arrows is now, in the world.
function siegePieces.FillAt(crystal: TCrystal, claw: number, level: number): Vector3?
	local fills = crystal.FillParts[claw]
	local part = if fills then fills[level] else nil
	return if part then part.Position else nil
end

-- Every piece in colourway `way`: its appearances swapped to the Ways folder's (a script cannot set a map), what each
-- was written as kept; Dead is its own darkened. Only on a change.
function siegePieces.Way(crystal: TCrystal, way: TWay)
	if way == crystal.Way then return end
	crystal.Way = way
	local mapWay = if way == "Dead" then "Teal" else way
	local source = if crystal.Ways then crystal.Ways:FindFirstChild(mapWay) else nil
	for _, surface in crystal.Surfaces do
		local wanted = surface.Ways[mapWay]
		if not wanted and source and source:IsA("SurfaceAppearance") then
			wanted = source:Clone()
			surface.Ways[mapWay] = wanted
		end
		local current = surface.Current
		if wanted and wanted ~= current then
			wanted.Color = current.Color
			wanted.EmissiveStrength = current.EmissiveStrength
			wanted.EmissiveTint = current.EmissiveTint
			current.Parent = nil
			wanted.Parent = surface.Part
			surface.Current = wanted
		end
		surface.Current.Color = if way == "Dead" then Palette.Dead else WHITE
	end
	-- What was written is written again in its new appearances.
	crystal.PowerShown, crystal.GemShown, crystal.LightShown = -1, -1, -1
	table.clear(crystal.LevelLit)
	table.clear(crystal.LevelShown)
	crystal.Light.Color = WAY_COLORS[way]
end

-- Its power `power` (0 off to 1 on; more is a surge): the conduits, the collar's dashes and the well.
function siegePieces.Power(crystal: TCrystal, power: number)
	local value = stepped(power, Steps.POWER)
	if value == crystal.PowerShown then return end
	crystal.PowerShown = value
	local isDead = crystal.Way == "Dead"
	local strength = if isDead then 0 else value * Glow.POWER
	-- The well and the collar's dashes are dark glass until it is on; the body's conduits are only its glow.
	local lights = if isDead then Palette.Dead else Palette.PowerOff:Lerp(WHITE, math.min(value, 1))
	for _, surface in crystal.Power do
		surface.Current.EmissiveStrength = strength
		if surface.Part ~= crystal.Body then surface.Current.Color = lights end
	end
	for _, surface in crystal.Wells do
		surface.Current.EmissiveStrength = if isDead then 0 else value * Glow.WELL
		surface.Current.Color = lights
	end
end

-- Its gem's glow `glow` (its EmissiveStrength: the gem, its spurs and the shards) and its light.
function siegePieces.GemGlow(crystal: TCrystal, glow: number)
	local value = stepped(glow, Steps.GEM)
	if value ~= crystal.GemShown then
		crystal.GemShown = value
		local strength = if crystal.Way == "Dead" then 0 else value
		for _, surface in crystal.Gems do
			surface.Current.EmissiveStrength = strength
		end
	end
	local light = stepped(if crystal.Way == "Dead" then 0 else glow, Steps.LIGHT)
	if light == crystal.LightShown then return end
	crystal.LightShown = light
	crystal.Light.Brightness = math.min(LightGlow.BASE + LightGlow.PER_GLOW * light, LightGlow.PEAK)
	crystal.Light.Range = 20 + 20 * math.min(light, 1.5)
end

-- `levels` of the claws' arrows alight on every claw (0 to LEVELS; a share past a whole one is the next filling), the
-- newest flashed by `flash` (0 to 1).
function siegePieces.Fill(crystal: TCrystal, levels: number, flash: number)
	local whole = math.floor(levels)
	local isDead = crystal.Way == "Dead"
	for k, surfaces in crystal.Fills do
		local isLit = k <= whole and not isDead
		local glow = if isLit then (if k == whole then flash else 0) elseif k == whole + 1 then levels - whole else 0
		local value = stepped(math.min(glow, 1), Steps.FILL)
		if isLit == crystal.LevelLit[k] and value == crystal.LevelShown[k] then continue end
		crystal.LevelLit[k] = isLit
		crystal.LevelShown[k] = value
		for _, surface in surfaces do
			if isLit then
				surface.Current.Color = WHITE
				surface.Current.EmissiveStrength = Glow.FILL + value * Glow.FILL_FLASH
			elseif isDead then
				surface.Current.Color = Palette.Dead
				surface.Current.EmissiveStrength = 0
			else
				surface.Current.Color = Palette.Off:Lerp(WHITE, value * 0.6)
				surface.Current.EmissiveStrength = value * 0.4
			end
		end
	end
end

-- Loose copies of its gem's pieces (the great prism, its spurs, the shards) for its burst to throw, each where it
-- stands now; the gem itself hidden.
function siegePieces.BurstGem(crystal: TCrystal): { BasePart }
	local out: { BasePart } = {}
	if not crystal.IsGemShown then return out end
	crystal.IsGemShown = false
	for _, surface in crystal.Gems do
		local part = surface.Part
		local copy = copyOf(part)
		copy.CFrame = part.CFrame
		table.insert(out, copy)
		part.Transparency = 1
	end
	crystal.Light.Enabled = false
	return out
end

-- ============================== A turret

-- A turret's pieces on its Heart: the pedestal welded, the yoke jointed to it, the gun to the yoke, each barrel and
-- drum to the gun, the lamp welded to the gun. Its model's fork (for the turret that rode round the crystal solo, gone
-- 2026-12-12) is left out.
local function buildTurret(turret: TTurret, template: Model)
	local heart, model = turret.Heart, turret.Model
	local parts, sources = copyParts(template, heart)
	local base, yoke, gun = parts.Base, parts.Yoke, parts.Gun
	if not base or not yoke or not gun then return end
	weld(base, heart, model)
	local fork = parts.Fork
	if fork then fork:Destroy() end
	turret.YokeJoint = hinge(yoke, jointOf(sources.Yoke), base, model)
	turret.GunJoint = hinge(gun, jointOf(sources.Gun), yoke, model)
	turret.Yoke, turret.Gun = yoke, gun
	for index, side in { "R", "L" } do
		local barrel = parts[`Barrel{side}`]
		if barrel then turret.Barrels[index] = hinge(barrel, jointOf(sources[`Barrel{side}`]), gun, model) end
		local drum = parts[`Drum{side}`]
		if drum then turret.Drums[index] = hinge(drum, jointOf(sources[`Drum{side}`]), gun, model) end
	end
	local lamp = parts.Lamp
	if lamp then
		weld(lamp, gun, model)
		turret.Lamp = lamp
		turret.LampGlow = lamp:FindFirstChildOfClass("SurfaceAppearance")
	end

	for name, part in parts do
		local surface = part:FindFirstChildOfClass("SurfaceAppearance")
		if not surface or name == "Lamp" or name == "Fork" then continue end
		if string.sub(name, 1, 6) == "Barrel" then
			table.insert(turret.BarrelGlows, surface)
		else
			table.insert(turret.Bodies, surface)
		end
	end

	-- The grips, muzzles and ports, each on the part that carries it (the heart at the origin, every part at rest).
	local function attach(name: string, on: BasePart, at: CFrame): Attachment
		local attachment = Instance.new("Attachment")
		attachment.Name = name
		attachment.CFrame = on.CFrame:ToObjectSpace(heart.CFrame * at)
		attachment.Parent = on
		return attachment
	end
	turret.RightGrip = attach("RightGrip", yoke, CFrame.new(Size.GRIP))
	turret.LeftGrip = attach("LeftGrip", yoke, CFrame.new(-Size.GRIP.X, Size.GRIP.Y, Size.GRIP.Z))
	for index, side in { 1, -1 } do
		local barrel = parts[if side > 0 then "BarrelR" else "BarrelL"] or gun
		-- The left is rolled over so its casings fly out of its own side (gunFx throws them to a muzzle's right).
		local roll = if side > 0 then CFrame.identity else CFrame.Angles(0, 0, math.pi)
		turret.Muzzles[index] =
			attach("Muzzle", barrel, CFrame.new(Size.MUZZLE.X * side, Size.MUZZLE.Y, Size.MUZZLE.Z) * roll)
		attach("Port", barrel, CFrame.new(Size.PORT.X * side, Size.PORT.Y, Size.PORT.Z))
	end
end

-- A new turret, folded as it falls, unlit; parented to nothing (the caller parents its Model).
function siegePieces.NewTurret(): TTurret
	local model = Instance.new("Model")
	model.Name = "SiegeTurret"
	local heart = newPart("Heart", Vector3.one)
	heart.Anchored = true
	heart.Parent = model
	model.PrimaryPart = heart
	local promptAt = Instance.new("Attachment")
	promptAt.Name = "PromptAt"
	promptAt.Parent = heart

	local turret: TTurret = {
		Model = model,
		Heart = heart,
		Yoke = heart,
		Gun = heart,
		Lamp = heart,
		YokeJoint = nil,
		GunJoint = nil,
		Barrels = {},
		Drums = {},
		Muzzles = {},
		RightGrip = promptAt,
		LeftGrip = promptAt,
		PromptAt = promptAt,
		Bodies = {},
		BarrelGlows = {},
		LampGlow = nil,
		Base = CFrame.identity,
		Yaw = math.huge,
		Pitch = math.huge,
		Kicks = { -1, -1 },
		DrumAngle = math.huge,
		PowerShown = -1,
		Heat = -1,
		LampColor = Palette.Off,
		LampOn = true,
	}
	local template = templateOf("SiegeTurret")
	if template then buildTurret(turret, template) end
	if #turret.Muzzles == 0 then
		for index = 1, 2 do
			local muzzle = Instance.new("Attachment")
			muzzle.Name = "Muzzle"
			muzzle.Parent = heart
			turret.Muzzles[index] = muzzle
		end
	end
	siegePieces.Lamp(turret, Palette.Off, false)

	return turret
end

-- Its foot at `base` (the floor under its pivot, facing out), its yoke turned `yaw` rad from it (about +Y) and its gun
-- `pitch` rad up (negative folds it down, no further than PITCH_DOWN).
function siegePieces.PlaceTurret(turret: TTurret, base: CFrame, yaw: number, pitch: number)
	if base ~= turret.Base then
		turret.Base = base
		turret.Heart.CFrame = base
	end
	local yoke, gun = turret.YokeJoint, turret.GunJoint
	if yoke and yaw ~= turret.Yaw then
		turret.Yaw = yaw
		yoke.Transform = CFrame.Angles(0, yaw, 0)
	end
	local held = math.clamp(pitch, Size.PITCH_DOWN, Size.PITCH_UP)
	if gun and held ~= turret.Pitch then
		turret.Pitch = held
		gun.Transform = CFrame.Angles(held, 0, 0)
	end
end

local function kickBarrel(turret: TTurret, index: number, share: number)
	local joint = turret.Barrels[index]
	local value = math.round(share * 50) / 50
	if not joint or value == turret.Kicks[index] then return end
	turret.Kicks[index] = value
	joint.Transform = CFrame.new(0, 0, value * Size.KICK)
end

-- Its barrels slid back `right` and `left` (0 home to 1 its whole kick), its drums turned `drum` rad as it feeds.
function siegePieces.Kick(turret: TTurret, right: number, left: number, drum: number)
	kickBarrel(turret, 1, right)
	kickBarrel(turret, 2, left)
	if drum == turret.DrumAngle then return end
	turret.DrumAngle = drum
	for _, joint in turret.Drums do
		joint.Transform = CFrame.Angles(-drum, 0, 0)
	end
end

-- Its power `power` (0 folded and dark to 1 on; more as it fires): the stripes, the turntable's rim, the sight.
function siegePieces.TurretPower(turret: TTurret, power: number)
	local value = stepped(power, Steps.POWER)
	if value == turret.PowerShown then return end
	turret.PowerShown = value
	for _, surface in turret.Bodies do
		surface.EmissiveStrength = value * Glow.POWER
	end
end

-- Its brakes' vents heated `heat` (0 cool to 1 white hot after a long burst).
function siegePieces.Heat(turret: TTurret, heat: number)
	local value = stepped(math.clamp(heat, 0, 1), Steps.HEAT)
	if value == turret.Heat then return end
	turret.Heat = value
	for _, surface in turret.BarrelGlows do
		surface.EmissiveStrength = Glow.HEAT * value * value
	end
end

-- Its lamps lit in `color`, or dark.
function siegePieces.Lamp(turret: TTurret, color: Color3, isOn: boolean)
	if color == turret.LampColor and isOn == turret.LampOn then return end
	turret.LampColor = color
	turret.LampOn = isOn
	local glow = turret.LampGlow
	if not glow then return end
	glow.Color = if isOn then color else Palette.Off
	glow.EmissiveStrength = if isOn then Glow.LAMP else 0
end

-- Every piece of the turret, for its fading.
function siegePieces.TurretParts(turret: TTurret): { BasePart }
	local parts: { BasePart } = {}
	for _, piece in turret.Model:GetChildren() do
		if piece:IsA("BasePart") and piece.Transparency < 1 then parts[#parts + 1] = piece end
	end
	return parts
end

return siegePieces
