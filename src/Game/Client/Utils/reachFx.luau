-- A blow from too far on a body only hurt from near (TEnemy.HitReach: the treasure hunt's mounds, the meteor shower's
-- crystals), in the house look (VFX.md 30, 96): a dud where it landed (a dull flash, a glance back at the shooter,
-- chips dropping and a grey puff, nothing lit), and the edge of its reach on the floor: one picture of the stretch of
-- the circle the server measures (EnemiesService's flat distance) nearest the player, drawn in the ground warnings'
-- language (a crisp rim, a dark stroke, a glow and lit tiles inside: Assets/effects/reach/reach_arc.py), laid as one
-- Texture on one flat part, landing a little big and white-hot as light skims in to it from the player, as a warning
-- lands (VFX.md 16), breathing once and fading. Each event keeps its own kit (its colours, its picture, its match-clock
-- set: huntFx, meteorFx), stepped by the event's frame (Step).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local reachFx = {}

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
local Sprites = table.freeze({
	BLOCK = "rbxassetid://89149759592651",
	PUFF = "rbxassetid://137289777881204",
})

local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis
-- A dud's flash and glance: a pale grey, never the event's light.
local DULL = Color3.fromRGB(180, 176, 170)
local DULL_DARK = Color3.fromRGB(140, 136, 130)
-- Where an arc waits unshown.
local PARKED = CFrame.new(0, -500, 0)

local Tune = table.freeze({
	-- The arc stands LIFT over the floor found under its middle (FLOOR_SEARCH down from FLOOR_FROM over the body's
	-- feet), THICKNESS thick.
	LIFT = 0.06,
	THICKNESS = 0.1,
	FLOOR_FROM = 8,
	FLOOR_SEARCH = 30,
	-- Its beats, from the call: light skims in from the player for ARRIVE; the arc lands as a warning does (VFX.md 16:
	-- 18% too big, settling in 0.14 s), POP times its size and white, settling over POP_SECONDS to its pale tone and
	-- by SETTLE_SECONDS to its hue; it breathes (GLOW_BREATH bright, its tone half pale, BREATH_GROW its size) at
	-- BREATH_AT for BREATH_SECONDS; it fades into its deep tone from FADE_AT to LIFE. Its colour is GLOW past 1 at rest
	-- (a Texture's colour glows past 1, VFX.md 33), GLOW_POP on its pop.
	ARRIVE = 0.16,
	POP = 1.18,
	POP_SECONDS = 0.14,
	SETTLE_SECONDS = 0.3,
	BREATH_AT = 0.62,
	BREATH_SECONDS = 0.28,
	BREATH_GROW = 1.03,
	FADE_AT = 1,
	LIFE = 1.35,
	GLOW = 1.3,
	GLOW_POP = 1.9,
	GLOW_BREATH = 1.7,
	-- Written only when it moves a step: its size in hundredths, its colour and see-through in STEPS.
	STEPS = 32,
	-- Two arcs a kit, taken in turn: a new edge never cuts the last one's fade.
	ARCS = 2,
	-- The skim: SKIM bars along the floor SKIM_UP over it, from the player's feet or SKIM_MAX studs short of the edge,
	-- none from nearer than SKIM_MIN.
	SKIM = 4,
	SKIM_UP = 0.4,
	SKIM_MIN = 2,
	SKIM_MAX = 12,
	-- A dud: what it throws, back toward the shooter and DUD_LIFT up.
	DUD = table.freeze({ Flash = 1, Glance = 2, Chips = 5, Puffs = 3 }),
	DUD_LIFT = 0.35,
})

-- The edge's light (pale, its hue, a deep tone it ends in), the dud's dust and its chips, light to dark (greyer and
-- lighter than the body: its own colour hid them on it).
export type TPalette = {
	Pale: Color3,
	Hue: Color3,
	Deep: Color3,
	Dust: Color3,
	Chips: { Color3 },
}

-- An edge's picture (reach_arc.py's, for one reach): its image, how far its edge is drawn from the body (the reach
-- less its inset: standing on it counts, VFX.md 30), its size in studs, and how far its middle stands inside the
-- edge's middle, toward the body.
export type TArcPicture = {
	Image: string,
	Radius: number,
	Width: number,
	Depth: number,
	Inward: number,
}

type TArc = {
	Part: Part,
	Texture: Texture,
	-- The kit clock it was called at; nil while it is unshown.
	CalledAt: number?,
	Middle: Vector3,
	Out: Vector3,
	-- What was last written.
	Scale: number,
	Color: Color3,
	Transparency: number,
}

type TParts = {
	Arcs: { TArc },
	NextArc: number,
	Skim: Attachment,
	SkimBars: ParticleEmitter,
	Dud: Attachment,
	DudLayers: { [string]: ParticleEmitter },
}

export type TKit = {
	Name: string,
	Palette: TPalette,
	Picture: TArcPicture,
	Particles: scaledEmitters.TSet,
	Parts: TParts?,
	-- Its own seconds at the match's scale (Step).
	Clock: number,
	LastStepAt: number,
}

local folder: Folder? = nil

-- A kit named `name` in `palette`, its edge drawn with `picture`, its emitters run in `particles` (its event's
-- match-clock set). Nothing is made until it is first drawn.
function reachFx.New(name: string, palette: TPalette, picture: TArcPicture, particles: scaledEmitters.TSet): TKit
	return {
		Name = name,
		Palette = palette,
		Picture = picture,
		Particles = particles,
		Parts = nil,
		Clock = 0,
		LastStepAt = -1,
	}
end

local function numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
end

local function colors(...: Color3): ColorSequence
	local list = { ... }
	local keys = table.create(#list)
	for i, color in list do
		keys[i] = ColorSequenceKeypoint.new((i - 1) / (#list - 1), color)
	end
	return ColorSequence.new(keys)
end

local function newEmitter(kit: TKit, name: string, texture: string, parent: Instance): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	if texture == Sprites.BLOCK then voxels.Dress(emitter) end
	if texture == Sprites.PUFF then houseFire.Sheet(emitter) end
	emitter.LightInfluence = 0
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Rotation = NumberRange.new(0)
	emitter.SpreadAngle = Vector2.zero
	scaledEmitters.Add(kit.Particles, emitter)
	emitter.Parent = parent
	return emitter
end

local function newPoint(name: string): Attachment
	local point = Instance.new("Attachment")
	point.Name = name
	point.Parent = Workspace.Terrain
	return point
end

-- Where its arcs live: outside Workspace.Arena (nothing aims at or lands on them).
local function folderOf(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "ReachFx"
	made.Parent = Workspace
	folder = made
	return made
end

-- An arc's flat part and its picture on its top, parked unshown.
local function newArc(kit: TKit, index: number): TArc
	local part = Instance.new("Part")
	part.Name = `{kit.Name}Arc{index}`
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(kit.Picture.Width, Tune.THICKNESS, kit.Picture.Depth)
	part.CFrame = PARKED
	local texture = Instance.new("Texture")
	texture.Face = Enum.NormalId.Top
	texture.Texture = kit.Picture.Image
	texture.StudsPerTileU = kit.Picture.Width
	texture.StudsPerTileV = kit.Picture.Depth
	texture.Transparency = 1
	texture.Parent = part
	part.Parent = folderOf()
	return {
		Part = part,
		Texture = texture,
		CalledAt = nil,
		Middle = Vector3.zero,
		Out = Vector3.zAxis,
		Scale = 1,
		Color = texture.Color3,
		Transparency = 1,
	}
end

-- The dud's layers on `point`, thrown along its front (the way back to the shooter): dull, lit by the map, gone fast.
local function newDud(kit: TKit, point: Attachment): { [string]: ParticleEmitter }
	local palette = kit.Palette

	-- The blow landing with nothing in it: a grey square, biggest on its first frame, no light.
	local flash = newEmitter(kit, "Flash", Sprites.BLOCK, point)
	flash.Speed = NumberRange.new(0)
	flash.Lifetime = NumberRange.new(0.08)
	flash.Size = numbers({ 0, 2.4, 1, 0 })
	flash.Transparency = numbers({ 0, 0.15, 1, 0.4 })
	flash.Color = colors(DULL, DULL_DARK)
	flash.LightInfluence = 0.6

	-- It glances off: two short grey bars bouncing back the way it came.
	local glance = newEmitter(kit, "Glance", Sprites.BLOCK, point)
	glance.Orientation = Enum.ParticleOrientation.VelocityParallel
	glance.EmissionDirection = Enum.NormalId.Front
	glance.SpreadAngle = Vector2.new(35, 35)
	glance.Squash = numbers({ 0, -2.4, 1, -2.4 })
	glance.Speed = NumberRange.new(26, 40)
	glance.Drag = 10
	glance.Lifetime = NumberRange.new(0.09, 0.13)
	glance.Size = numbers({ 0, 0.8, 1, 0.5 })
	glance.Color = colors(DULL, DULL_DARK)
	glance.LightEmission = 0.2
	glance.LightInfluence = 0.5

	-- Chips of it dropping out with no force behind them.
	local chips = newEmitter(kit, "Chips", Sprites.BLOCK, point)
	chips.EmissionDirection = Enum.NormalId.Front
	chips.SpreadAngle = Vector2.new(50, 50)
	chips.Speed = NumberRange.new(5, 11)
	chips.Drag = 1
	chips.Acceleration = Vector3.new(0, -60, 0)
	chips.Lifetime = NumberRange.new(0.45, 0.65)
	chips.Size = numbers({ 0, 0.5, 0.7, 0.5, 1, 0 })
	chips.Color = colors(table.unpack(palette.Chips))
	chips.LightInfluence = 1

	-- A grey puff of its dust, hardly moving.
	local puffs = newEmitter(kit, "Puffs", Sprites.PUFF, point)
	puffs.EmissionDirection = Enum.NormalId.Front
	puffs.SpreadAngle = Vector2.new(45, 45)
	puffs.Speed = NumberRange.new(2, 5)
	puffs.Drag = 3
	puffs.Acceleration = Vector3.new(0, 1.5, 0)
	puffs.Lifetime = NumberRange.new(0.5, 0.8)
	puffs.Size = numbers({ 0, 0.9, 1, 2.2 })
	puffs.Transparency = numbers({ 0, 0.1, 0.5, 0.5, 1, 1 })
	puffs.Rotation = NumberRange.new(0, 360)
	puffs.RotSpeed = NumberRange.new(-30, 30)
	puffs.Color = colors(palette.Dust, palette.Dust:Lerp(DULL_DARK, 0.5))
	puffs.LightInfluence = 1

	return { Flash = flash, Glance = glance, Chips = chips, Puffs = puffs }
end

local function partsOf(kit: TKit): TParts
	local found = kit.Parts
	if found then return found end
	local arcs = table.create(Tune.ARCS)
	for index = 1, Tune.ARCS do
		arcs[index] = newArc(kit, index)
	end

	-- The skim: bars of light stretched along their flight, dying as they reach the edge.
	local palette = kit.Palette
	local skim = newPoint(`{kit.Name}Skim`)
	local bars = newEmitter(kit, "Skim", Sprites.BLOCK, skim)
	bars.Orientation = Enum.ParticleOrientation.VelocityParallel
	bars.EmissionDirection = Enum.NormalId.Front
	bars.SpreadAngle = Vector2.new(3, 3)
	bars.Squash = numbers({ 0, -2.6, 1, -2.6 })
	bars.Lifetime = NumberRange.new(Tune.ARRIVE)
	bars.Size = numbers({ 0, 1, 1, 0.7 })
	bars.Color = colors(palette.Pale, palette.Hue)
	bars.LightEmission = 1
	bars.Brightness = 1.6

	local dud = newPoint(`{kit.Name}Dud`)
	local made = {
		Arcs = arcs,
		NextArc = 1,
		Skim = skim,
		SkimBars = bars,
		Dud = dud,
		DudLayers = newDud(kit, dud),
	}
	kit.Parts = made
	return made
end

-- A blow refused on a body standing at `feet`, `size` its aim box (TEnemy.CollisionSize), from the player at `from`:
-- where the crosshair is on it (`aimOnBody`), else on its face toward the player halfway up (an ability's blow), its
-- glance and chips thrown back toward the player.
function reachFx.Dud(kit: TKit, feet: Vector3, size: Vector3, from: Vector3, aimOnBody: Vector3?)
	local back = Vector3.new(from.X - feet.X, 0, from.Z - feet.Z)
	back = if back.Magnitude > 1e-3 then back.Unit else Vector3.zAxis
	local at = feet + back * (size.X / 2) + UP * (size.Y / 2)
	if aimOnBody then
		local off = aimOnBody - feet
		local isOnIt = Vector3.new(off.X, 0, off.Z).Magnitude <= size.X and off.Y >= -1 and off.Y <= size.Y + 3
		if isOnIt then at = aimOnBody end
	end

	local parts = partsOf(kit)
	parts.Dud.WorldCFrame = CFrame.lookAt(at, at + back + UP * Tune.DUD_LIFT)
	for name, count in Tune.DUD :: { [string]: number } do
		fxBudget.Emit(parts.DudLayers[name], count, at)
	end
end

-- `at` set down on the floor under it (the arena's, searched from FLOOR_FROM over `height`); at `height` over a drop.
local function onFloor(at: Vector3, height: number): Vector3
	local result = sightCast(Vector3.new(at.X, height + Tune.FLOOR_FROM, at.Z), Vector3.new(0, -Tune.FLOOR_SEARCH, 0))
	return Vector3.new(at.X, if result then result.Position.Y else height, at.Z)
end

-- Bars of light skimming along the floor from the player at `from` (or SKIM_MAX short of it) into the edge's middle
-- at `to`, arriving as it pops on: none from a player already about on it.
local function skimTo(parts: TParts, to: Vector3, from: Vector3)
	local back = Vector3.new(from.X - to.X, 0, from.Z - to.Z)
	local gap = back.Magnitude
	if gap < Tune.SKIM_MIN then return end
	local length = math.min(gap, Tune.SKIM_MAX)
	local start = onFloor(to + back / gap * length, to.Y) + UP * Tune.SKIM_UP
	local finish = to + UP * Tune.SKIM_UP
	local speed = (finish - start).Magnitude / Tune.ARRIVE
	parts.Skim.WorldCFrame = CFrame.lookAt(start, finish)
	parts.SkimBars.Speed = NumberRange.new(speed * 0.94, speed)
	fxBudget.Emit(parts.SkimBars, Tune.SKIM, start)
end

-- The edge of a body's reach round its `feet` (the reach its kit's picture was drawn for), on the stretch nearest the
-- player at `from`, its middle there.
function reachFx.Edge(kit: TKit, feet: Vector3, from: Vector3)
	local parts = partsOf(kit)
	local out = Vector3.new(from.X - feet.X, 0, from.Z - feet.Z)
	out = if out.Magnitude > 1e-3 then out.Unit else Vector3.zAxis
	local arc = parts.Arcs[parts.NextArc]
	parts.NextArc = parts.NextArc % #parts.Arcs + 1
	local middle = onFloor(feet + out * kit.Picture.Radius, feet.Y)
	arc.CalledAt = kit.Clock
	arc.Middle = middle
	arc.Out = out
	-- No size it can take: its first step places it.
	arc.Scale = -1

	skimTo(parts, middle, from)
end

local function stepped(value: number): number
	return math.round(value * Tune.STEPS) / Tune.STEPS
end

local function glowing(color: Color3, glow: number): Color3
	return Color3.new(color.R * glow, color.G * glow, color.B * glow)
end

-- `arc` `age` seconds after its call: placed and sized only when its size moves a step, coloured and faded only when
-- they move a step, parked once it is over.
local function stepArc(kit: TKit, arc: TArc, age: number)
	local palette = kit.Palette
	local picture = kit.Picture
	local shown = age - Tune.ARRIVE
	local scale, color, glow, transparency = 1, palette.Hue, Tune.GLOW, 0
	if shown < 0 or age >= Tune.LIFE then
		transparency = 1
	elseif shown < Tune.POP_SECONDS then
		local t = shown / Tune.POP_SECONDS
		local eased = stepped(1 - (1 - t) * (1 - t))
		scale = Tune.POP + (1 - Tune.POP) * eased
		color = WHITE:Lerp(palette.Pale, eased)
		glow = Tune.GLOW_POP + (Tune.GLOW - Tune.GLOW_POP) * eased
	elseif shown < Tune.SETTLE_SECONDS then
		color = palette.Pale:Lerp(
			palette.Hue,
			stepped((shown - Tune.POP_SECONDS) / (Tune.SETTLE_SECONDS - Tune.POP_SECONDS))
		)
	elseif age >= Tune.FADE_AT then
		local t = stepped((age - Tune.FADE_AT) / (Tune.LIFE - Tune.FADE_AT))
		color = palette.Hue:Lerp(palette.Deep, t)
		transparency = t * t
	else
		local t = (age - Tune.BREATH_AT) / Tune.BREATH_SECONDS
		if t > 0 and t < 1 then
			local swell = stepped(math.sin(t * math.pi))
			scale = 1 + (Tune.BREATH_GROW - 1) * swell
			color = palette.Hue:Lerp(palette.Hue:Lerp(palette.Pale, 0.5), swell)
			glow = Tune.GLOW + (Tune.GLOW_BREATH - Tune.GLOW) * swell
		end
	end

	scale = math.round(scale * 100) / 100
	if scale ~= arc.Scale then
		arc.Scale = scale
		local width, depth = picture.Width * scale, picture.Depth * scale
		local centre = arc.Middle - arc.Out * (picture.Inward * scale) + UP * (Tune.LIFT - Tune.THICKNESS / 2)
		arc.Part.Size = Vector3.new(width, Tune.THICKNESS, depth)
		-- Its +Z toward the player: a Top-face Texture's top row lies at the part's +Z (VFX.md 16), the picture's player
		-- side.
		arc.Part.CFrame = CFrame.fromMatrix(centre, UP:Cross(arc.Out), UP, arc.Out)
		arc.Texture.StudsPerTileU = width
		arc.Texture.StudsPerTileV = depth
	end
	local tinted = glowing(color, glow)
	if tinted ~= arc.Color then
		arc.Color = tinted
		arc.Texture.Color3 = tinted
	end
	if transparency ~= arc.Transparency then
		arc.Transparency = transparency
		arc.Texture.Transparency = transparency
	end
	if age < Tune.LIFE then return end

	arc.CalledAt = nil
	arc.Part.CFrame = PARKED
end

-- Once a frame from its event's frame, at `scale` (the match's clock): its own clock and its arcs.
function reachFx.Step(kit: TKit, scale: number)
	local now = os.clock()
	if kit.LastStepAt < 0 then kit.LastStepAt = now end
	kit.Clock += math.min(now - kit.LastStepAt, 1 / 20) * scale
	kit.LastStepAt = now
	local parts = kit.Parts
	if not parts then return end
	for _, arc in parts.Arcs do
		local calledAt = arc.CalledAt
		if calledAt then stepArc(kit, arc, kit.Clock - calledAt) end
	end
end

return reachFx
