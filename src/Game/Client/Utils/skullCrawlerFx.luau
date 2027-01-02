-- The Cave Scorpion's effects (CreaturesController's SkullCrawler times them): its eyes catching light as it crouches, the
-- two streaks off them through its leap, the floor it leaves and the one it lands on, what bursts out of it when it is
-- shot out of the air, and the grit its points throw as it turns. There can be hundreds: what runs is pooled and capped
-- (the nearest leaps wear streaks), and everything else is a burst through fxBudget. What it shares is creatureFx's.
local Workspace = game:GetService("Workspace")
-- Up through PlayerScripts (this module runs there), the copies that run (see HudController).
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local creatureFx = require(script.Parent.creatureFx)

local skullCrawlerFx = {}

local C = creatureFx.COLORS
local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local UP = Vector3.yAxis
local LIGHT = creatureFx.LIGHTS.Shell

local Tune = table.freeze({
	MAX_EYES = 8,
	-- Each streak: a ribbon this wide off each eye, this long behind it in seconds.
	STREAK_WIDTH = 0.5,
	STREAK_SECONDS = 0.24,
	-- Over one small eye: any wider and the two whiten its whole front.
	EYE_GLOW = 1,
	-- Streaks linger this long after the leap before the pair is anybody else's.
	FADE_SECONDS = 0.3,
	SLABS_NEAR = 55,
	LIGHT_SECONDS = 0.09,
	LIGHT_NEAR = 80,
})

type TEye = {
	At: Attachment,
	Top: Attachment,
	Bottom: Attachment,
	Trail: Trail,
	Glow: ParticleEmitter,
	Shed: ParticleEmitter,
}
export type TEyes = { Left: TEye, Right: TEye, FreeAt: number, GlowSize: number }

local spare: { TEyes } = {}
local fading: { TEyes } = {}
local made = 0
local clock = 0
local random = Random.new()
-- Several can land or skid in one frame, and an emitter moved twice in one draws once: copies taken in turn.
type TKick = { At: Attachment, Dust: ParticleEmitter, Grit: ParticleEmitter }
local kicks: { TKick } = {}
local kickNext = 1
local KICKS = 4
type TShot = {
	At: Attachment,
	Bars: ParticleEmitter,
	Shell: ParticleEmitter,
	Pixels: ParticleEmitter,
	Heart: ParticleEmitter,
	Light: PointLight,
	LightLeft: number,
}
local shots: { TShot } = {}
local shotNext = 1
local SHOTS = 3

local function attachment(name: string): Attachment
	local at = Instance.new("Attachment")
	at.Name = name
	at.Parent = Workspace.Terrain
	return at
end

local function newEye(): TEye
	local at, top, bottom = burstHost.New("CrawlerEye"), attachment("CrawlerEyeTop"), attachment("CrawlerEyeBottom")
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.FaceCamera = true
	trail.LightInfluence = 0
	trail.LightEmission = 0.7
	trail.Brightness = 1.8
	trail.Lifetime = Tune.STREAK_SECONDS
	trail.MinLength = 0.05
	trail.Color = ramp(LIGHT.Hot, LIGHT.Full, LIGHT.Deep, LIGHT.Dark)
	trail.WidthScale = numbers({ 0, 1, 0.5, 0.6, 1, 0 })
	trail.Transparency = numbers({ 0, 0, 0.6, 0.15, 1, 1 })
	trail.Enabled = false
	trail.Parent = Workspace.Terrain

	local glow = creatureFx.NewEmitter("EyeGlow", SPRITES.SOFT, at)
	glow.LockedToPart = true
	glow.Rate = 20
	glow.Lifetime = NumberRange.new(0.11, 0.13)
	glow.Speed = NumberRange.new(0)
	glow.Transparency = numbers({ 0, 0.1, 1, 0.7 })
	glow.Color = ramp(C.RED_HOT, C.RED)
	glow.LightEmission = 1
	glow.ZOffset = 0.4

	-- Bits of shell its streak sheds, left hanging where it flew.
	local shed = creatureFx.NewEmitter("EyeShed", SPRITES.BLOCK, at)
	shed.Rate = 26
	shed.Lifetime = NumberRange.new(0.3, 0.5)
	shed.Speed = NumberRange.new(1, 4)
	shed.Drag = 3
	shed.Size = numbers({ 0, 0.4, 0.6, 0.35, 1, 0 })
	shed.Color = ramp(LIGHT.Hot, LIGHT.Full, LIGHT.Dark)
	shed.LightEmission = 0.6
	return { At = at, Top = top, Bottom = bottom, Trail = trail, Glow = glow, Shed = shed }
end

local function kick(at: Vector3, way: Vector3, dust: number, grit: number)
	local found = kicks[kickNext]
	if not found then
		local spot = burstHost.New("CrawlerKick")
		-- Low and out of the way its points push: thrown back off the floor, not up out of it.
		local puffs = creatureFx.NewEmitter("KickDust", SPRITES.PUFF, spot)
		puffs.EmissionDirection = Enum.NormalId.Front
		puffs.SpreadAngle = Vector2.new(38, 24)
		puffs.Lifetime = NumberRange.new(0.35, 0.6)
		puffs.Speed = NumberRange.new(7, 15)
		puffs.Drag = 5
		puffs.Acceleration = Vector3.new(0, 3, 0)
		puffs.Size = numbers({ 0, 0.6, 0.3, 1.4, 1, 2 })
		puffs.Transparency = numbers({ 0, 0.3, 0.6, 0.55, 1, 1 })
		puffs.Color = ramp(C.ROCK_PALE, C.ROCK)
		puffs.LightEmission = 0
		local chips = creatureFx.NewEmitter("KickGrit", SPRITES.BLOCK, spot)
		chips.EmissionDirection = Enum.NormalId.Front
		chips.SpreadAngle = Vector2.new(34, 26)
		chips.Lifetime = NumberRange.new(0.3, 0.55)
		chips.Speed = NumberRange.new(12, 22)
		chips.Acceleration = Vector3.new(0, -60, 0)
		chips.Size = numbers({ 0, 0.5, 1, 0.3 })
		chips.Color = ramp(C.ROCK_PALE, C.ROCK, C.ROCK_DEEP)
		chips.LightEmission = 0
		found = { At = spot, Dust = puffs, Grit = chips }
		kicks[kickNext] = found
	end
	kickNext = kickNext % KICKS + 1
	burstHost.Place(found.At, CFrame.lookAt(at, at + way + UP * 0.45))
	fxBudget.Emit(found.Dust, dust, at)
	if grit > 0 then fxBudget.Emit(found.Grit, grit, at) end
end

-- ============================== Its eyes

-- A pair of eyes for one leap, nil with none to spare: that one leaps without.
function skullCrawlerFx.TakeEyes(): TEyes?
	local eyes = table.remove(spare)
	if not eyes then
		if made >= Tune.MAX_EYES then return nil end
		made += 1
		eyes = { Left = newEye(), Right = newEye(), FreeAt = 0, GlowSize = 0 }
	end
	local held = eyes :: TEyes
	held.GlowSize = 0
	return held
end

local function placeEye(eye: TEye, at: Vector3)
	burstHost.PlaceAt(eye.At, at)
	eye.Top.WorldPosition = at + UP * (Tune.STREAK_WIDTH / 2)
	eye.Bottom.WorldPosition = at - UP * (Tune.STREAK_WIDTH / 2)
end

-- Its eyes are at `left` and `right` this frame, `fill` (0 to 1) lit.
function skullCrawlerFx.PlaceEyes(eyes: TEyes, left: Vector3, right: Vector3, fill: number)
	placeEye(eyes.Left, left)
	placeEye(eyes.Right, right)
	-- In steps: each size is a new sequence.
	local size = math.round(Tune.EYE_GLOW * fill * 5) / 5
	if size == eyes.GlowSize then return end
	eyes.GlowSize = size
	for _, eye in { eyes.Left, eyes.Right } do
		eye.Glow.Enabled = size > 0
		if size > 0 then eye.Glow.Size = NumberSequence.new(size) end
	end
end

-- The streaks off them, from where they are now.
function skullCrawlerFx.Streak(eyes: TEyes, isOn: boolean)
	local sheds = isOn and fxBudget.Share() > 0.5
	for _, eye in { eyes.Left, eyes.Right } do
		if isOn then eye.Trail:Clear() end
		eye.Trail.Enabled = isOn
		eye.Shed.Enabled = sheds
	end
end

-- Done with: the streaks die out where they were drawn.
function skullCrawlerFx.FreeEyes(eyes: TEyes)
	skullCrawlerFx.Streak(eyes, false)
	eyes.Left.Glow.Enabled = false
	eyes.Right.Glow.Enabled = false
	eyes.GlowSize = 0
	eyes.FreeAt = clock + Tune.FADE_SECONDS
	table.insert(fading, eyes)
end

-- ============================== Its feet

-- Its points skid as it turns: grit thrown out along `way`.
function skullCrawlerFx.Skid(at: Vector3, way: Vector3)
	kick(at, way, 4, 7)
end

-- Crouched, digging in: dust shaken out behind it.
function skullCrawlerFx.Crouch(at: Vector3, way: Vector3)
	kick(at - way * 1.6, -way, 2, 2)
end

-- Off the floor along `way`.
function skullCrawlerFx.Leap(at: Vector3, way: Vector3)
	kick(at - way * 0.8, -way, 6, 9)
	if creatureFx.IsNear(at, Tune.SLABS_NEAR) then creatureFx.Ring("RingRock", 1, at, 0.3) end
end

local function slabs(at: Vector3, way: Vector3, count: number)
	if not creatureFx.IsNear(at, Tune.SLABS_NEAR) then return end
	local color, floor = creatureFx.FloorAt(at)
	if not floor then return end
	local templates = creatureFx.Rubble()
	local turn = random:NextNumber(0, math.pi)
	for i = 1, math.ceil(count * fxBudget.Share()) do
		local out = CFrame.fromAxisAngle(UP, turn + i / count * 2 * math.pi) * way
		local spot = floor + out * random:NextNumber(1.7, 2.3)
		brokenFloor.Push(
			creatureFx.Slabs(),
			templates[1],
			color,
			spot,
			floor + UP * 1.3,
			0,
			random:NextNumber(0.35, 0.7)
		)
	end
end

-- Down on its points on its mark.
function skullCrawlerFx.Land(at: Vector3, way: Vector3)
	kick(at + way, way, 7, 8)
	kick(at - way, -way, 4, 5)
	slabs(at, way, 5)
	creatureFx.Shake(at, 0.7, 20)
end

-- ============================== Shot in the air

local function takeShot(): TShot
	local shot = shots[shotNext]
	if not shot then
		local at = burstHost.New("CrawlerShot")
		-- The whole of it on the first frame: a white-hot heart, long bars, then its shell and its light.
		local heart = creatureFx.NewEmitter("Core", SPRITES.BLOCK, at)
		heart.Lifetime = NumberRange.new(0.08, 0.11)
		heart.Speed = NumberRange.new(0)
		heart.Size = numbers({ 0, 4.2, 1, 0.5 })
		heart.Color = ramp(LIGHT.Hot, LIGHT.Full)
		heart.LightEmission = 1
		heart.Brightness = 1.7
		heart.ZOffset = 1.5
		local bars = creatureFx.NewEmitter("ShotBars", SPRITES.BLOCK, at)
		bars.Orientation = Enum.ParticleOrientation.VelocityParallel
		bars.Squash = numbers({ 0, -3.4, 1, -1.6 })
		bars.Lifetime = NumberRange.new(0.12, 0.2)
		bars.Speed = NumberRange.new(55, 95)
		bars.Drag = 5
		bars.Size = numbers({ 0, 0.95, 1, 0.3 })
		bars.Color = ramp(LIGHT.Hot, LIGHT.Full, LIGHT.Deep)
		bars.LightEmission = 1
		bars.Brightness = 2
		local shell = creatureFx.NewEmitter("ShotShell", SPRITES.BLOCK, at)
		shell.EmissionDirection = Enum.NormalId.Front
		shell.SpreadAngle = Vector2.new(75, 75)
		shell.Lifetime = NumberRange.new(0.55, 0.95)
		shell.Speed = NumberRange.new(16, 36)
		shell.Drag = 1
		shell.Acceleration = Vector3.new(0, -52, 0)
		shell.Size = numbers({ 0, 0.75, 1, 0.42 })
		shell.Color = ramp(C.SHELL_PALE, C.SHELL, C.SHELL_DEEP)
		shell.LightEmission = 0
		local pixels = creatureFx.NewEmitter("ShotPixels", SPRITES.BLOCK, at)
		pixels.Lifetime = NumberRange.new(0.35, 0.65)
		pixels.Speed = NumberRange.new(16, 40)
		pixels.Drag = 5.5
		pixels.Size = numbers({ 0, 0.6, 0.25, 1.25, 0.7, 0.9, 1, 0 })
		pixels.Color = ramp(LIGHT.Hot, LIGHT.Full, LIGHT.Deep, LIGHT.Dark)
		pixels.LightEmission = 0.5
		pixels.Brightness = 1.5
		local host = Instance.new("Part")
		host.Name = "CrawlerFlash"
		host.Anchored = true
		host.CanCollide = false
		host.CanQuery = false
		host.CanTouch = false
		host.Transparency = 1
		host.Size = Vector3.one * 0.2
		local light = Instance.new("PointLight")
		light.Color = LIGHT.Full
		light.Range = 22
		light.Brightness = 0.8
		light.Enabled = false
		light.Parent = host
		host.Parent = Workspace.Terrain
		shot = { At = at, Bars = bars, Shell = shell, Pixels = pixels, Heart = heart, Light = light, LightLeft = 0 }
		shots[shotNext] = shot
	end
	shotNext = shotNext % SHOTS + 1
	return shot
end

-- Shot down out of its leap at `at`, flying on along `way` (away from whoever did it).
function skullCrawlerFx.ShotDown(at: Vector3, way: Vector3)
	local shot = takeShot()
	burstHost.Place(shot.At, CFrame.lookAt(at, at + way + UP * 0.5))
	fxBudget.Emit(shot.Heart, 2, at)
	fxBudget.Emit(shot.Bars, 12, at)
	fxBudget.Emit(shot.Pixels, 24, at)
	fxBudget.Emit(shot.Shell, 16, at)
	creatureFx.Burst("Glow", 2, at, nil, "Shell")
	creatureFx.Shake(at, 0.8, 34)
	if creatureFx.IsNear(at, Tune.LIGHT_NEAR) then
		(shot.Light.Parent :: Part).Position = at
		shot.Light.Enabled = true
		shot.LightLeft = Tune.LIGHT_SECONDS
	end
	creatureFx.Later(0.1, function()
		creatureFx.Burst("Embers", 12, at + way * 1.5, nil, "Shell")
	end)
end

-- Hit in the air and still coming.
function skullCrawlerFx.HitInAir(at: Vector3, way: Vector3)
	local shot = takeShot()
	burstHost.Place(shot.At, CFrame.lookAt(at, at + way + UP * 0.5))
	fxBudget.Emit(shot.Heart, 1, at)
	fxBudget.Emit(shot.Bars, 4, at)
	fxBudget.Emit(shot.Shell, 5, at)
	fxBudget.Emit(shot.Pixels, 6, at)
end

function skullCrawlerFx.Step(dt: number)
	clock += dt
	for i = #fading, 1, -1 do
		local eyes = fading[i]
		if clock < eyes.FreeAt then continue end
		table.insert(spare, eyes)
		fading[i] = fading[#fading]
		fading[#fading] = nil
	end
	for _, shot in shots do
		if shot.LightLeft <= 0 then continue end
		shot.LightLeft -= dt
		if shot.LightLeft <= 0 then shot.Light.Enabled = false end
	end
end

return skullCrawlerFx
