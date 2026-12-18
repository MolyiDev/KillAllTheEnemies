-- DISCO: a mirror ball on a cable, its coloured lights sweeping the floor round the local player, confetti coming down and
-- the view changing colour, all of it on the beat. It falls in for two beats, lands on the first drop and opens on every
-- bar's. Where the place has the ball's model (Models.Events.DiscoBall: Ball) it hangs ahead in the view, its lamps
-- throw the beams, the floor wears their light (FloorLight) and the disco's own grooves play (Music); elsewhere a ball of
-- Parts (PartBall) hangs over the player, on the Boombox's beats.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local boomboxFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.boomboxFx)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local voxels = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.voxels)
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local AbuseCore = require(ReplicatedStorage.GlobalShared.Core.AbuseCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Types = require(script.Parent.Types)
local Ball = require(script.Ball)
local FloorLight = require(script.FloorLight)
local Motion = require(script.Motion)
local Music = require(script.Music)
local PartBall = require(script.PartBall)

local Tune = table.freeze({
	-- It drifts after the player at this rate, as a thing hung from very high would not.
	FOLLOW = 2.5,
	LEAVE = 1.4,
	-- How far down the floor is looked for: past the highest a LAUNCH throws a body.
	FLOOR_REACH = 400,
	-- The model hangs this far ahead of the player in the view, kept this clear of a wall.
	AHEAD = 24,
	CLEAR = 6,
	-- The lights: how many at graphics scale 1, and, the Parts ball's, how far out they sweep and how fast (each half its
	-- own way).
	BEAMS = 10,
	LEAST_BEAMS = 5,
	REACH = 30,
	SWEEP = 0.7,
	-- The lights come and go in this many steps, each one a write to every beam.
	FADE_STEPS = 20,
	LIGHT = 0.35,
	FLASH = 0.8,
	FLASH_SECONDS = 0.18,
	-- How much of a beat the view's colour takes to turn.
	TURN = 0.35,
	CONFETTI = 34,
	-- The confetti's longest life: what is falling as it stops comes down before the kit goes.
	CONFETTI_SECONDS = 5,
	-- The drop's ring over the floor from the player's feet.
	RING = 22,
	PUNCH = 2,
	PUNCH_SECONDS = 0.35,
})

-- What differs between the model's ball and the one of Parts: how high it hangs over the floor, how clear a beam fully
-- shown is at the ball and most of the way down and how wide it ends, how far the view goes toward the beat's colour,
-- and how much darker and harder it is (the model's, so its lights are the light).
type TLook = {
	Height: number,
	BeamNear: number,
	BeamFar: number,
	BeamEnd: number,
	Tint: number,
	Dim: number,
	Contrast: number,
}
local MODEL_LOOK: TLook = table.freeze({
	-- Under the top bar's panels, the AFK world's the lowest.
	Height = 12.5,
	BeamNear = 0.3,
	BeamFar = 0.72,
	BeamEnd = 6,
	Tint = 0.16,
	Dim = -0.05,
	Contrast = 0.08,
})
local PARTS_LOOK: TLook =
	table.freeze({ Height = 13.5, BeamNear = 0.1, BeamFar = 0.55, BeamEnd = 8, Tint = 0.28, Dim = 0, Contrast = 0 })
local SATURATION = 0.2

-- A column with soft sides (the chest's light's).
local SOFT = "rbxassetid://73630841936567"
local WHITE = Color3.new(1, 1, 1)

local COLORS = table.freeze({
	Color3.fromRGB(255, 46, 139),
	Color3.fromRGB(80, 205, 255),
	Color3.fromRGB(255, 193, 59),
	Color3.fromRGB(140, 90, 255),
	Color3.fromRGB(51, 217, 128),
})

type TKit = {
	Model: Model,
	-- The one part of the ball a frame moves.
	Heart: BasePart,
	Look: TLook,
	-- The place's own ball and its light on the floor, where it has one.
	Ball: Ball.TBall?,
	FloorLight: FloorLight.TFloorLight?,
	-- What the beams end on and the confetti rides, level on the floor. The Parts ball's beams are halved between two,
	-- turning against each other.
	Floors: { BasePart },
	Beams: { Beam },
	Confetti: { ParticleEmitter },
	Light: PointLight,
	Grade: ColorCorrectionEffect,
}

local Disco = {}

local kit: TKit? = nil
local music: Music.TMusic? = nil
local isOn = false
local startedAt = 0
local stoppedAt = 0
local beat = -1
-- Whether the ball is open and has yet to be heard shutting.
local isShutDue = false
-- The local body, and the floor last found under it.
local selfRoot: BasePart? = nil
local floorUnder: number? = nil
-- Where the ball hangs over, and its lean under its cable.
local hungOver: Vector3? = nil
local swing = Motion.NewSwing()
-- How much of the lights is drawn and the view's tint: each written only as it changes.
local fadeShown = 0
local tintShown = WHITE

-- ============================== The kit ==============================

local function getTemplate(): Model?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local found = if events then events:FindFirstChild("DiscoBall") else nil
	return if found and found:IsA("Model") then found else nil
end

local function newUnseen(name: string, size: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function newBeam(from: Attachment, to: Attachment, look: TLook, parent: Instance): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.FaceCamera = true
	beam.Texture = SOFT
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.Width0 = 0.6
	beam.Width1 = look.BeamEnd
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Segments = 1
	beam.Enabled = false
	beam.Parent = parent
	return beam
end

-- The Parts ball's beams, out of its middle to fixed places on its two turning floors.
local function addPartBeams(count: number, heart: BasePart, floors: { BasePart }, model: Model): { Beam }
	local from = Instance.new("Attachment")
	from.Parent = heart
	local beams = table.create(count)
	for index = 1, count do
		local angle = 2 * math.pi * index / count
		-- Near and far in turn, so the pools of light never lie on one ring.
		local reach = Tune.REACH * (if index % 3 == 0 then 0.45 elseif index % 3 == 1 then 1 else 0.72)
		local to = Instance.new("Attachment")
		to.Position = Vector3.new(math.cos(angle) * reach, 0, math.sin(angle) * reach)
		to.Parent = floors[index % 2 + 1]
		beams[index] = newBeam(from, to, PARTS_LOOK, model)
	end

	return beams
end

-- The model's beams, out of all its lamps or every other one, and the light they end in.
local function addLampBeams(
	count: number,
	ball: Ball.TBall,
	floor: BasePart,
	model: Model
): ({ Beam }, FloorLight.TFloorLight)
	local step = if count < #ball.Mouths then 2 else 1
	local mouths, angles = {}, {}
	for lamp = 1, #ball.Mouths, step do
		table.insert(mouths, ball.Mouths[lamp])
		table.insert(angles, ball.Angles[lamp])
	end

	local light = FloorLight.Build(angles, floor, model)
	local beams = table.create(#mouths)
	for index, mouth in mouths do
		beams[index] = newBeam(mouth, light.Spots[index].Foot, MODEL_LOOK, model)
	end

	return beams, light
end

local function addConfetti(floor: BasePart, model: Model): { ParticleEmitter }
	local sky = newUnseen("Confetti", Vector3.new(60, 1, 60), model)
	sky.Anchored = false
	sky.Massless = true
	local weld = Instance.new("Weld")
	weld.Part0 = floor
	weld.Part1 = sky
	weld.C0 = CFrame.new(0, 26, 0)
	weld.Parent = sky

	local confetti = table.create(#COLORS)
	for index, color in COLORS do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = voxels.BLOCK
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

	return confetti
end

local function build(): TKit
	local model = Instance.new("Model")
	model.Name = "AbuseDisco"
	local template = getTemplate()
	local ball = if template then Ball.Build(template, COLORS, model) else nil
	local heart = if ball then ball.Heart else PartBall.Build(COLORS, model)
	local light = Instance.new("PointLight")
	light.Range = 45
	light.Brightness = 0
	light.Parent = heart

	local floors: { BasePart } = { newUnseen("Floor", Vector3.one, model) }
	local count = math.max(math.round(Tune.BEAMS * GraphicsQualityController.Scale()), Tune.LEAST_BEAMS)
	local beams: { Beam }, floorLight: FloorLight.TFloorLight? = {}, nil
	if ball then
		beams, floorLight = addLampBeams(count, ball, floors[1], model)
	else
		floors[2] = newUnseen("Floor", Vector3.one, model)
		beams = addPartBeams(count, heart, floors, model)
	end

	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "AbuseDisco"
	grade.Enabled = false
	grade.Parent = Lighting

	return {
		Model = model,
		Heart = heart,
		Look = if ball then MODEL_LOOK else PARTS_LOOK,
		Ball = ball,
		FloorLight = floorLight,
		Floors = floors,
		Beams = beams,
		Confetti = addConfetti(floors[1], model),
		Light = light,
		Grade = grade,
	}
end

-- ============================== The beat ==============================

local function colorOf(index: number): Color3
	return COLORS[index % #COLORS + 1]
end

-- Beat `index` (0 the first drop) on the model's ball, in `colors`, each beam's: the player's feet on the floor at `feet`.
local function strikeBall(current: TKit, ball: Ball.TBall, index: number, colors: { Color3 }, feet: Vector3?)
	local color = colorOf(index)
	local lampColors = table.create(#COLORS)
	for lamp = 1, #COLORS do
		lampColors[lamp] = colorOf(index + lamp)
	end
	Ball.Tint(ball, lampColors, color)
	local floorLight = current.FloorLight
	if floorLight then FloorLight.Paint(floorLight, colors, { color, colorOf(index + 1) }) end

	local inBar = index % Motion.BAR
	local place = current.Heart.Position
	if inBar == Motion.BAR - 1 then SoundsCore.PlayWorldNamed("Events", "DiscoGather", place) end
	if inBar ~= 0 then return end
	-- The landing is its first opening: one sound for both.
	SoundsCore.PlayWorldNamed("Events", if index == 0 then "DiscoLand" else "DiscoDrop", place)
	isShutDue = true
	Ball.Throw(ball, color)
	if not feet then return end
	local camera = Workspace.CurrentCamera
	local isFirstPerson = (camera.CFrame.Position - camera.Focus.Position).Magnitude < 1.2
	boomboxFx.DropRings(feet, Tune.RING, isFirstPerson)
end

local function strike(current: TKit, index: number, feet: Vector3?)
	local ball = current.Ball
	-- A beam is its lamp's colour, and the lamps go by COLORS round the belt: with half of them lit, every other one.
	local step = if ball then #ball.Mouths // #current.Beams else 1
	local colors = table.create(#current.Beams)
	for order, beam in current.Beams do
		local color = colorOf(index + (order - 1) * step + 1)
		colors[order] = color
		beam.Color = ColorSequence.new(color)
	end
	current.Light.Color = colorOf(index)

	local inBar = index % Motion.BAR
	if inBar == 0 then fovPunch.Punch(Tune.PUNCH, Tune.PUNCH_SECONDS) end
	if ball then
		strikeBall(current, ball, index, colors, feet)
		return
	end
	local place = current.Heart.Position
	SoundsCore.PlayWorldNamed("Guns", "BoomboxBeat", place)
	if inBar % 2 == 1 then SoundsCore.PlayWorldNamed("Guns", "BoomboxBackbeat", place) end
	if inBar == 0 then SoundsCore.PlayWorldNamed("Guns", "BoomboxDrop", place) end
end

-- ============================== The frame ==============================

-- The player's place on the floor under them, which stays where it is as they jump; nil with no body.
local function findFeet(): Vector3?
	local root = selfRoot
	if not root then return nil end
	local position = root.Position
	local hit = FloorLight.Cast(position, Vector3.yAxis * -Tune.FLOOR_REACH)
	local floorY = if hit then hit.Position.Y else floorUnder or position.Y - root.Size.Y * 1.45
	floorUnder = floorY
	return Vector3.new(position.X, floorY, position.Z)
end

-- How far ahead of the player, whose feet are at `feet`, the model hangs: nearer where a wall or a roof is in the way.
local function aheadOf(root: BasePart, feet: Vector3): Vector3
	local look = Workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 1e-3 then return Vector3.zero end
	local ahead = look.Unit * Tune.AHEAD
	local toBall = feet + ahead + Vector3.yAxis * MODEL_LOOK.Height - root.Position
	local _, clear = FloorLight.Cast(root.Position, toBall)
	return ahead * math.clamp((clear - Tune.CLEAR) / (toBall.Magnitude - Tune.CLEAR), 0, 1)
end

-- The beams and the view come and go with the ball, never all at once.
local function fade(current: TKit, shown: number)
	local stepped = math.round(shown * Tune.FADE_STEPS) / Tune.FADE_STEPS
	if stepped == fadeShown then return end
	fadeShown = stepped

	local look = current.Look
	local sequence = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1 - (1 - look.BeamNear) * stepped),
		NumberSequenceKeypoint.new(0.8, 1 - (1 - look.BeamFar) * stepped),
		NumberSequenceKeypoint.new(1, 1),
	})
	for _, beam in current.Beams do
		beam.Transparency = sequence
		beam.Enabled = stepped > 0
	end
	local grade = current.Grade
	grade.Saturation = SATURATION * stepped
	grade.Brightness = look.Dim * stepped
	grade.Contrast = look.Contrast * stepped
end

-- The model's ball `beats` after the first drop: its pieces' turns and what each glows, the last beat before the drop
-- gathering (every colour climbs, the lamps burn up).
local function drawBall(ball: Ball.TBall, beats: number, shown: number, pulse: number, leaving: number)
	local inBar = beats % Motion.BAR
	local open = 0
	if beats >= 0 then open = Motion.Open(inBar * AbuseCore.DISCO_BEAT) * (1 - math.min(leaving * 4, 1)) end
	Ball.Pose(ball, open, Motion.Turn(beats), Motion.BeltTurn(beats))

	local gather = math.max(inBar - (Motion.BAR - 1), 0)
	local gems = 0.35 + (if inBar < 1 then 1.3 * pulse else 0) + 0.9 * gather
	Ball.Shine(ball, {
		Lead = beat % #COLORS + 1,
		LeadGems = shown * math.max(0.35 + 1.5 * pulse, gems),
		Gems = shown * gems,
		Lamps = shown * (0.8 + 0.8 * pulse + 0.6 * gather),
		Core = shown * 1.5 * open,
		Lens = shown * (0.6 + 0.8 * pulse),
	})
end

-- The view and the ball's light: from the last beat's colour to this one's over the beat's first part, the light falling
-- away after each.
local function drawView(current: TKit, beats: number, shown: number)
	local index = math.floor(beats)
	local into = beats - index
	local color = colorOf(index - 1):Lerp(colorOf(index), math.min(into / Tune.TURN, 1))
	local tint = WHITE:Lerp(color, current.Look.Tint * shown)
	if tint ~= tintShown then
		tintShown = tint
		current.Grade.TintColor = tint
	end

	local light = Tune.LIGHT * (1 - 0.6 * into)
	if current.Ball and index % Motion.BAR == 0 then
		light = math.max(light, Tune.FLASH * (1 - into * AbuseCore.DISCO_BEAT / Tune.FLASH_SECONDS))
	end
	current.Light.Brightness = shown * light
end

-- Its way out is over: the ball goes at once, the kit once the last confetti is down. Whether there is more to wait for.
local function finish(current: TKit, now: number): boolean
	if current.Heart.Parent then
		current.Heart.Parent = nil
		current.Grade.Enabled = false
	end
	if now - stoppedAt < Tune.LEAVE + Tune.CONFETTI_SECONDS then return true end

	current.Model.Parent = nil
	hungOver = nil
	floorUnder = nil
	swing = Motion.NewSwing()
	return false
end

-- ============================== What AbuseController calls ==============================

-- The local body came (its root) or went (nil).
function Disco.SetRoot(root: BasePart?)
	selfRoot = root
end

function Disco.Start(_: Types.TStart)
	local current = kit or build()
	kit = current
	if not isOn then
		isOn = true
		startedAt = os.clock()
		beat = -1
		if current.Ball then music = Music.Start(Workspace.CurrentCamera.Focus.Position) end
	end

	current.Grade.Enabled = true
	if not current.Heart.Parent then current.Heart.Parent = current.Model end
	for _, emitter in current.Confetti do
		emitter.Enabled = true
	end
	-- Over the sky until its first step, never drawn where it was built.
	if not current.Model.Parent then current.Heart.CFrame = CFrame.new(0, 1000, 0) end
	current.Model.Parent = Workspace
end

function Disco.Stop()
	if not isOn then return end
	isOn = false
	stoppedAt = os.clock()
	isShutDue = false
	local current = kit
	if not current then return end

	for _, emitter in current.Confetti do
		emitter.Enabled = false
	end
	if not music then return end
	Music.Stop(music)
	music = nil
	SoundsCore.PlayWorldNamed("Events", "DiscoLeave", current.Heart.Position)
end

function Disco.Step(now: number, dt: number): boolean
	local current = kit
	if not current then return false end
	local elapsed = now - startedAt
	local since = elapsed - Motion.LAND_SECONDS
	local leaving = if isOn then 0 else math.clamp((now - stoppedAt) / Tune.LEAVE, 0, 1)
	-- Its lights come on as the cable takes it, and are out well before it is up.
	local shown = math.clamp(since / 0.12, 0, 1) * (1 - math.min(leaving * 2.5, 1))
	fade(current, shown)
	if leaving >= 1 then return finish(current, now) end

	local ball, root, feet = current.Ball, selfRoot, findFeet()
	local moved = Vector3.zero
	if root and feet then
		local target = if ball then feet + aheadOf(root, feet) else feet
		local from = hungOver or target
		local reached = from:Lerp(target, 1 - math.exp(-Tune.FOLLOW * dt))
		moved = (reached - from) * Vector3.new(1, 0, 1)
		hungOver = reached
	end
	local over = hungOver or Workspace.CurrentCamera.Focus.Position
	-- What lies on the floor is on it at once; only the ball eases from one floor's height to another's.
	local ground = if feet then Vector3.new(over.X, feet.Y, over.Z) else over

	local beats = since / AbuseCore.DISCO_BEAT
	local index = math.floor(beats)
	if isOn and index ~= beat and index >= 0 then
		beat = index
		strike(current, index, feet)
		if music then Music.KeepGroove(music, since) end
	end
	if music then Music.KeepFall(music, elapsed) end
	if ball and since < 0 then boomboxFx.WarmDrop() end
	if isShutDue and beats % Motion.BAR * AbuseCore.DISCO_BEAT >= Motion.SHUT_SECONDS then
		isShutDue = false
		SoundsCore.PlayWorldNamed("Events", "DiscoShut", current.Heart.Position)
	end

	-- Each beat hits whole and falls away.
	local sinceBeat = (beats - index) * AbuseCore.DISCO_BEAT
	local pulse = if index >= 0 then math.exp(-5 * sinceBeat) else 0
	local pump = if index >= 0 then Motion.Pump(sinceBeat, index % Motion.BAR == 0) else 0
	local height = current.Look.Height + Motion.Fallen(since) + pump + Motion.Hauled(leaving)
	local hung = CFrame.new(over + Vector3.yAxis * height)
	if ball then
		current.Heart.CFrame = hung * Motion.Swing(swing, moved, dt)
		drawBall(ball, beats, shown, pulse, leaving)
	else
		current.Heart.CFrame = hung * CFrame.Angles(0, Motion.Turn(beats), 0)
	end

	for order, floor in current.Floors do
		local sweep = if ball then 0 else elapsed * Tune.SWEEP * (if order == 1 then 1 else -1)
		floor.CFrame = CFrame.new(ground) * CFrame.Angles(0, sweep, 0)
	end
	local floorLight = current.FloorLight
	if floorLight then FloorLight.Lay(floorLight, ground, elapsed, Motion.BeltTurn(beats), shown, pulse) end
	drawView(current, beats, shown)

	return true
end

return Disco
