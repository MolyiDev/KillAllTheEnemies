-- DISCO: a mirror ball on a cable, its coloured lights sweeping the floor round the local player, confetti coming down and
-- the view changing colour on every beat of the Boombox's own music. It falls in for its first two beats, lands on the
-- first drop and opens on every bar's. Where the place has the ball's model (Models.Events.DiscoBall, DiscoBall.luau) it
-- hangs ahead in the view, its lamps throw the beams and the floor wears their light; elsewhere a ball built of Parts
-- hangs over the player.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local boomboxFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.boomboxFx)
local floorWarning = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.floorWarning)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local houseFire = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.houseFire)
local voxels = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.voxels)
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local AbuseCore = require(ReplicatedStorage.GlobalShared.Core.AbuseCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local DiscoBall = require(script.Parent.DiscoBall)
local Types = require(script.Parent.Types)

local Tune = table.freeze({
	-- Over the player, and where it comes down from and goes back up to.
	HEIGHT = 13.5,
	HIDDEN = 70,
	-- It comes down over its first beats, this fast as it starts and as the cable takes it (studs a second), and bounces
	-- on the cable: how fast (radians a second) and how soon it settles.
	LAND_BEATS = 2,
	FALL_SPEED = 95,
	LAND_SPEED = 26,
	BOUNCE = 9,
	SETTLE = 3.4,
	LEAVE = 1.4,
	-- It drifts after the player at this rate, as a thing hung from very high would not.
	FOLLOW = 2.5,
	RADIUS = 2.4,
	RINGS = 8,
	TILE = 0.9,
	-- A half's turn a beat and through the drop (degrees), this share of it on the beat and the rest steadily; the belt's,
	-- a lamp on a beat.
	TURN_BEAT = 30,
	TURN_DROP = 140,
	TURN_SNAP = 0.7,
	BELT_BEAT = 18,
	-- It dips on each beat, this far, twice on the drop.
	PUMP = 0.45,
	-- The drop: open this soon, held, and shut by then (seconds).
	OPEN = 0.08,
	HOLD = 0.34,
	SHUT = 0.72,
	-- The model's own: how high it hangs and how far ahead of the player in the view, kept this clear of a wall; how far
	-- it leans as it is carried along (radians a stud a second, at most) and how it swings back.
	MODEL_HEIGHT = 14.5,
	AHEAD = 19,
	CLEAR = 6,
	LEAN = 0.02,
	MOST_LEAN = 0.3,
	SWING = 3.2,
	SWING_DAMP = 0.9,
	-- What its lamps' beams do: how far each swings round and in and out, and the pool each lands as.
	SWAY = 0.5,
	POOL = 7.5,
	POOL_CLEAR = 0.2,
	-- The mirrors' light on the floor: the sheet's width, how fast it turns, how clear it is.
	MIRRORS = 64,
	MIRROR_SPIN = 0.28,
	MIRROR_CLEAR = 0.35,
	FLOOR_LIFT = 0.08,
	-- The drop's ring over the floor from the player's feet.
	RING = 22,
	FLASH = 0.8,
	FLASH_SECONDS = 0.18,
	-- The view under it: a little darker, so its lights are the light.
	MODEL_TINT = 0.16,
	DIM = -0.05,
	CONTRAST = 0.08,
	-- The lights: how many at graphics scale 1, how far out they sweep and how fast (each half its own way).
	BEAMS = 10,
	LEAST_BEAMS = 5,
	REACH = 30,
	SWEEP = 0.7,
	-- A lamp's beam is clearer than the built ball's: it starts as wide as the lamp, in the view.
	LAMP_NEAR = 0.3,
	LAMP_FAR = 0.72,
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

-- The light on the floor (Assets/effects/disco).
local MIRRORS = "rbxassetid://127457092900204"
local POOL = "rbxassetid://135702971076420"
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
	-- The place's own ball (its Ball is its heart), each beam's lamp, and the light on the floor.
	Mirrored: DiscoBall.TBall?,
	LampOf: { number },
	Pools: { floorWarning.TPiece },
	PoolHeights: { number },
	Mirrors: { floorWarning.TPiece },
	Feet: { Attachment },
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

local function template(): Model?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local found = if events then events:FindFirstChild("DiscoBall") else nil
	return if found and found:IsA("Model") then found else nil
end

local function build(): TKit
	local model = Instance.new("Model")
	model.Name = "AbuseDisco"
	local source = template()
	local mirrored = if source then DiscoBall.Build(source, COLORS, model) else nil
	local ball = if mirrored then mirrored.Heart else buildBall(model)
	local from = Instance.new("Attachment")
	from.Parent = ball
	local light = Instance.new("PointLight")
	light.Range = 45
	light.Brightness = 0
	light.Parent = ball

	local floors: { BasePart }, beams: { Beam } = {}, {}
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
	-- The model's lamps are ten: all of them, or every other one.
	if mirrored then count = if count < Tune.BEAMS then Tune.LEAST_BEAMS else Tune.BEAMS end
	local feet, lampOf, pools, heights = {}, {}, {}, {}
	for index = 1, count do
		local angle = 2 * math.pi * index / count
		-- Near and far in turn, so the pools of light never lie on one ring.
		local reach = Tune.REACH * (if index % 3 == 0 then 0.45 elseif index % 3 == 1 then 1 else 0.72)
		local to = Instance.new("Attachment")
		to.Position = Vector3.new(math.cos(angle) * reach, 0, math.sin(angle) * reach)
		to.Parent = if mirrored then floors[1] else floors[index % 2 + 1]
		feet[index] = to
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
		beam.Enabled = false
		beam.Parent = model
		beams[index] = beam
		if not mirrored then continue end
		local lamp = (index - 1) * Tune.BEAMS // count
		lampOf[index] = lamp
		beam.Attachment0 = mirrored.Mouths[lamp + 1]
		beam.Width1 = Tune.POOL * 0.8
		local pool = floorWarning.NewPiece(POOL, "Pool")
		floorWarning.MapTexture(
			pool.Texture,
			Tune.POOL / 2,
			Tune.POOL / 2,
			-Tune.POOL / 2,
			Tune.POOL / 2,
			-Tune.POOL / 2,
			Tune.POOL / 2
		)
		floorWarning.ShowPiece(pool, true, model)
		pools[index] = pool
		heights[index] = 0
	end

	-- Two sheets of the mirrors' light, turning against each other as the ball's halves do.
	local mirrors = {}
	if mirrored then
		for index = 1, 2 do
			local half = Tune.MIRRORS / 2 * (if index == 1 then 1 else 0.78)
			local sheet = floorWarning.NewPiece(MIRRORS, "Mirrors")
			floorWarning.MapTexture(sheet.Texture, half, half, -half, half, -half, half)
			floorWarning.ShowPiece(sheet, true, model)
			mirrors[index] = sheet
		end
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
		Mirrored = mirrored,
		LampOf = lampOf,
		Pools = pools,
		PoolHeights = heights,
		Mirrors = mirrors,
		Feet = feet,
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
	local near = if current.Mirrored then Tune.LAMP_NEAR else Tune.BEAM_NEAR
	local far = if current.Mirrored then Tune.LAMP_FAR else Tune.BEAM_FAR
	local sequence = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1 - (1 - near) * stepped),
		NumberSequenceKeypoint.new(0.8, 1 - (1 - far) * stepped),
		NumberSequenceKeypoint.new(1, 1),
	})
	for _, beam in current.Beams do
		beam.Transparency = sequence
		beam.Enabled = stepped > 0
	end
end

-- What the player stands in the middle of: the first person's view hides rings under the eye.
local function isFirstPerson(): boolean
	local camera = Workspace.CurrentCamera
	return (camera.CFrame.Position - camera.Focus.Position).Magnitude < 1.2
end

-- Past 1, as the ground warnings are tinted, so it is light and not paint.
local function lit(color: Color3): Color3
	return Color3.new(color.R * 1.5, color.G * 1.5, color.B * 1.5)
end

-- Beat `index` (0 the first drop): its colours, its sound and, on the drop, all that comes with the ball opening.
local function strike(current: TKit, index: number)
	local color = colorOf(index)
	local mirrored = current.Mirrored
	for order, beam in current.Beams do
		beam.Color = ColorSequence.new(colorOf(index + (if mirrored then current.LampOf[order] + 1 else order)))
	end
	current.Light.Color = color
	local place = current.Ball.Position
	local inBar = index % Tune.BAR
	SoundsCore.PlayWorldNamed("Guns", "BoomboxBeat", place)
	if inBar % 2 == 1 then SoundsCore.PlayWorldNamed("Guns", "BoomboxBackbeat", place) end
	if mirrored then
		local lampColors = table.create(#COLORS)
		for lamp = 1, #COLORS do
			lampColors[lamp] = colorOf(index + lamp)
		end
		DiscoBall.Tint(mirrored, lampColors, color)
		for order, sheet in current.Mirrors do
			floorWarning.PaintPiece(sheet, lit(colorOf(index + order - 1)), sheet.Transparency)
		end
	end
	if inBar ~= 0 then return end
	SoundsCore.PlayWorldNamed("Guns", "BoomboxDrop", place)
	fovPunch.Punch(Tune.PUNCH, Tune.PUNCH_SECONDS)
	if not mirrored then return end
	DiscoBall.Throw(mirrored, color)
	local position, floorY = standing()
	if position then boomboxFx.DropRings(Vector3.new(position.X, floorY, position.Z), Tune.RING, isFirstPerson()) end
end

-- How far over its place it is `since` the cable took it (under 0: still falling): a fall that slows into the cable, and
-- the bounce on it.
local function fallen(since: number): number
	if since >= 0 then
		return -Tune.LAND_SPEED / Tune.BOUNCE * math.sin(Tune.BOUNCE * since) * math.exp(-Tune.SETTLE * since)
	end
	local seconds = Tune.LAND_BEATS * AbuseCore.DISCO_BEAT
	local t = math.max(1 + since / seconds, 0)
	local far = Tune.HIDDEN - Tune.HEIGHT
	return (2 * t ^ 3 - 3 * t ^ 2 + 1) * far
		- (t ^ 3 - 2 * t ^ 2 + t) * Tune.FALL_SPEED * seconds
		- (t ^ 3 - t ^ 2) * Tune.LAND_SPEED * seconds
end

-- How far open the ball is `since` the drop.
local function opened(since: number): number
	if since < Tune.OPEN then return math.sin(since / Tune.OPEN * math.pi / 2) end
	if since < Tune.HOLD then return 1 end
	local t = math.clamp((since - Tune.HOLD) / (Tune.SHUT - Tune.HOLD), 0, 1)
	return 1 - t * t * (3 - 2 * t)
end

-- A half's turn at `exact` beats, in degrees: most of each beat's on the beat, never standing still.
local function turned(exact: number): number
	local index = math.floor(exact)
	local into = exact - index
	local inBar = index % Tune.BAR
	local bars = index // Tune.BAR
	local whole = bars * (Tune.TURN_DROP + Tune.TURN_BEAT * (Tune.BAR - 1))
	if inBar > 0 then
		whole += Tune.TURN_DROP + Tune.TURN_BEAT * (inBar - 1)
	end
	local step = if inBar == 0 then Tune.TURN_DROP else Tune.TURN_BEAT
	local snapped = 1 - (1 - into) ^ 3
	return whole + step * (into + (snapped - into) * Tune.TURN_SNAP)
end

local floorParams: RaycastParams? = nil
local function getFloorParams(): RaycastParams
	if floorParams then return floorParams end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local solid = {}
	for _, name in { "Lobby", "Arena" } do
		table.insert(solid, Workspace:FindFirstChild(name))
	end
	params.FilterDescendantsInstances = solid
	floorParams = params
	return params
end

-- Where the model's ball hangs over: ahead of the player in the view, nearer where a wall or a roof is in the way.
local function aheadOf(position: Vector3): Vector3
	local look = Workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 1e-3 then return Vector3.zero end
	local way = look.Unit
	local toBall = way * Tune.AHEAD + Vector3.yAxis * (Tune.MODEL_HEIGHT - 3)
	local _, clear = sightCast(position, toBall, getFloorParams())
	local share = math.clamp((clear - Tune.CLEAR) / (toBall.Magnitude - Tune.CLEAR), 0, 1)
	return way * Tune.AHEAD * share
end

-- The lamps' beams and what they light: each foot swings round its own lamp's way, and finds its floor in turn.
local turnToFind = 0
local function layLight(current: TKit, ground: Vector3, elapsed: number, belt: number, pulse: number, shown: number)
	local count = #current.Beams
	turnToFind = turnToFind % count + 1
	local clear = 1 - (1 - Tune.POOL_CLEAR) * shown * (0.55 + 0.45 * pulse)
	clear = math.round(clear * Tune.BEAM_STEPS) / Tune.BEAM_STEPS
	for index, foot in current.Feet do
		local angle = current.LampOf[index] * 2 * math.pi / Tune.BEAMS
			+ belt
			+ Tune.SWAY * math.sin(elapsed * 1.3 + index * 2.1)
		local reach = Tune.REACH * (if index % 3 == 0 then 0.45 elseif index % 3 == 1 then 1 else 0.72)
		reach *= 0.85 + 0.15 * math.sin(elapsed * 1.7 + index)
		local out = Vector3.new(math.sin(angle), 0, math.cos(angle)) * reach
		if index == turnToFind then
			local above = ground + out + Vector3.yAxis * 7
			local hit = sightCast(above, Vector3.yAxis * -18, getFloorParams())
			current.PoolHeights[index] = if hit and hit.Normal.Y > 0.95 then hit.Position.Y - ground.Y else -math.huge
		end
		local height = current.PoolHeights[index]
		local hasFloor = height > -math.huge
		foot.Position = out + Vector3.yAxis * (if hasFloor then height else 0)
		local pool = current.Pools[index]
		floorWarning.PaintPiece(pool, lit(colorOf(beat + current.LampOf[index] + 1)), if hasFloor then clear else 1)
		if not hasFloor then continue end
		local half = Tune.POOL / 2
		local frame = CFrame.new(ground + foot.Position) * CFrame.Angles(0, angle, 0)
		floorWarning.PlacePiece(pool, frame, -half, half, -half, half, Tune.FLOOR_LIFT + index * 0.004)
	end

	local mirrorClear = 1 - (1 - Tune.MIRROR_CLEAR) * shown * (0.7 + 0.3 * pulse)
	mirrorClear = math.round(mirrorClear * Tune.BEAM_STEPS) / Tune.BEAM_STEPS
	for index, sheet in current.Mirrors do
		local half = Tune.MIRRORS / 2 * (if index == 1 then 1 else 0.78)
		local way = if index == 1 then 1 else -1
		local frame = CFrame.new(ground) * CFrame.Angles(0, elapsed * Tune.MIRROR_SPIN * way, 0)
		floorWarning.PlacePiece(sheet, frame, -half, half, -half, half, Tune.FLOOR_LIFT - index * 0.02)
		floorWarning.PaintPiece(sheet, sheet.Color, mirrorClear)
	end
end

-- The ball swings under its cable as it is carried along: its lean (x and z, radians) and how fast that changes.
local lean, leaning = Vector3.zero, Vector3.zero
local function swing(moved: Vector3, dt: number): CFrame
	if dt > 0 then
		local pull = moved / dt * -Tune.LEAN
		if pull.Magnitude > Tune.MOST_LEAN then pull = pull.Unit * Tune.MOST_LEAN end
		local step = math.min(dt, 1 / 30)
		leaning += ((pull - lean) * Tune.SWING ^ 2 - leaning * 2 * Tune.SWING_DAMP) * step
		lean += leaning * step
	end
	return CFrame.Angles(lean.Z, 0, -lean.X)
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
	if not current.Ball.Parent then current.Ball.Parent = current.Model end
	for _, emitter in current.Confetti do
		emitter.Enabled = true
	end
	-- Over the sky until its first step, never drawn where it was built.
	if not current.Model.Parent then current.Ball.CFrame = CFrame.new(0, 1000, 0) end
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
	local mirrored = current.Mirrored
	local elapsed = now - startedAt
	local landSeconds = Tune.LAND_BEATS * AbuseCore.DISCO_BEAT
	local since = elapsed - landSeconds
	local leaving = if isOn then 0 else math.clamp((now - stoppedAt) / Tune.LEAVE, 0, 1)
	-- Its lights come on as the cable takes it, and are out well before it is up.
	local shown = math.clamp(since / 0.12, 0, 1) * (1 - math.clamp(leaving * 2.5, 0, 1))
	fadeBeams(current, shown)
	if leaving >= 1 then
		-- The ball is away and its light out; only the confetti still falling is waited for.
		if current.Ball.Parent then
			current.Ball.Parent = nil
			current.Grade.Enabled = false
		end
		if now - stoppedAt < Tune.LEAVE + Tune.CONFETTI_SECONDS then return true end
		current.Model.Parent = nil
		at = nil
		lean, leaning = Vector3.zero, Vector3.zero
		return false
	end

	local moved = Vector3.zero
	local position, floorY = standing()
	if position then
		local target = Vector3.new(position.X, floorY, position.Z)
		if mirrored then
			target += aheadOf(position)
		end
		local from = at or target
		local reached = from:Lerp(target, 1 - math.exp(-Tune.FOLLOW * dt))
		moved = (reached - from) * Vector3.new(1, 0, 1)
		at = reached
	end
	local ground = at or Workspace.CurrentCamera.Focus.Position

	local exact = since / AbuseCore.DISCO_BEAT
	local index = math.floor(exact)
	if index ~= beat and index >= 0 then
		beat = index
		if isOn then strike(current, index) end
	end
	local into = exact - index
	local sinceBeat = into * AbuseCore.DISCO_BEAT
	local inBar = index % Tune.BAR
	local isDrop = index >= 0 and inBar == 0
	local sinceDrop = if index >= 0 then (inBar + into) * AbuseCore.DISCO_BEAT else math.huge
	-- Each beat hits whole and falls away.
	local pulse = if index >= 0 then math.exp(-5 * sinceBeat) else 0

	local pump = if index >= 0
		then -Tune.PUMP * (if isDrop then 2 else 1) * math.sin(13 * sinceBeat) * math.exp(-7 * sinceBeat)
		else 0
	-- Hauled away: it sinks on its cable first, then goes.
	local away = leaving * leaving * (1.9 * leaving - 0.9) * (Tune.HIDDEN - Tune.HEIGHT)
	local height = (if mirrored then Tune.MODEL_HEIGHT else Tune.HEIGHT) + fallen(since) + pump + away
	local turn = math.rad(turned(exact))
	local belt = math.rad(Tune.BELT_BEAT) * exact
	if mirrored then
		local open = if isOn then opened(sinceDrop) else opened(sinceDrop) * (1 - math.clamp(leaving * 4, 0, 1))
		current.Ball.CFrame = CFrame.new(ground + Vector3.new(0, height, 0)) * swing(moved, dt)
		DiscoBall.Pose(mirrored, open, turn, belt)
		-- The last beat before the drop gathers: every colour climbs, the lamps burn up.
		local gather = if index >= 0 and inBar == Tune.BAR - 1 then into else 0
		local rest = 0.35 + (if isDrop then 1.3 * pulse else 0) + 0.9 * gather
		DiscoBall.Shine(
			mirrored,
			beat % #COLORS + 1,
			shown * math.max(0.35 + 1.5 * pulse, rest),
			shown * rest,
			shown * (0.8 + 0.8 * pulse + 0.6 * gather),
			shown * 1.5 * open,
			shown * (0.6 + 0.8 * pulse)
		)
		layLight(current, ground, elapsed, belt, pulse, shown)
	else
		current.Ball.CFrame = CFrame.new(ground + Vector3.new(0, height, 0)) * CFrame.Angles(0, turn, 0)
	end
	for order, floor in current.Floors do
		local way = if order == 1 then 1 else -1
		floor.CFrame = CFrame.new(ground) * CFrame.Angles(0, if mirrored then 0 else elapsed * Tune.SWEEP * way, 0)
	end

	-- From the last beat's colour to this one's over the beat's first part, the light falling away after each.
	local color = colorOf(index - 1):Lerp(colorOf(index), math.min(into / Tune.TURN, 1))
	local grade, tintShare = current.Grade, if mirrored then Tune.MODEL_TINT else Tune.TINT
	grade.TintColor = Color3.new(1, 1, 1):Lerp(color, tintShare * shown)
	grade.Saturation = Tune.SATURATION * shown
	if mirrored then
		grade.Brightness = Tune.DIM * shown
		grade.Contrast = Tune.CONTRAST * shown
	end
	local flash = if mirrored and isDrop then math.max(1 - sinceBeat / Tune.FLASH_SECONDS, 0) else 0
	current.Light.Brightness = shown * math.max(Tune.LIGHT * (1 - 0.6 * into), Tune.FLASH * flash)

	return true
end

return Disco
