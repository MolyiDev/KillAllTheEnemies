-- The coin and the Gem as every reward flies them (CoinsController's kills and loot, AbuseController's rains): the
-- piece with its trails and glints, and the sound of a run of them landing in the player, climbing in pitch. One copy
-- for both places, required by the PlayerScripts path, so a rain and a kill's coins climb on the one chain.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local lootPieces = {}

-- The coin's width across its face and the Gem's across its girdle, in studs.
lootPieces.COIN_DIAMETER = 1.4
lootPieces.GEM_WIDTH = 1.2
-- The mesh is a disc in its own XZ plane; this stands it on its rim so a turn about Y shows it edge-on and back.
lootPieces.STAND = CFrame.Angles(math.pi / 2, 0, 0)
-- Flown into the chest rather than the root, so it lands in the body instead of at the hips.
lootPieces.CHEST_UP = Vector3.new(0, 1, 0)
-- A landed piece is hidden and kept this long, so its trail fades where it was instead of being cut off.
lootPieces.RETIRE_SECONDS = 0.25

-- How a piece turns in flight (radians a second): a coin flips edge-on and back about Y, tilted, until it is pulled
-- home, then tumbles faster the faster it flies, so the speed-up reads on the coin itself as well as its trail; a Gem
-- tumbles on every axis the whole way.
lootPieces.Spin = table.freeze({
	FLIP = 14,
	TILT = 0.25,
	TUMBLE = 6,
	TUMBLE_PER_STUD = 0.25,
	GEM = 9,
})

-- The anime sprites (Assets/effects/anime, VFX.md 15).
lootPieces.Sprites = table.freeze({
	FLARE = "rbxassetid://99044399113698",
	STREAK = "rbxassetid://123614970877563",
})

-- Measured against the map's floors (Assets/effects/anime/measure_contrast.py): amber at a quarter additive scores
-- 39 on sand and at least that everywhere, where the old gold at full additive scored 17 and vanished.
lootPieces.Colors = table.freeze({
	AMBER = Color3.fromRGB(255, 150, 0),
	AMBER_DEEP = Color3.fromRGB(255, 110, 0),
	GOLD_LIGHT = Color3.fromRGB(255, 225, 150),
	WHITE = Color3.new(1, 1, 1),
	LIGHT = 0.25,
	-- Gems are the Gem icon's blue (Theme.Palette.Gem), deeper on the body so its glow keeps the hue.
	GEM = Color3.fromRGB(40, 150, 255),
	GEM_LIGHT = Color3.fromRGB(170, 235, 255),
	GEM_GLOW = Color3.fromRGB(80, 205, 255),
	GEM_DEEP = Color3.fromRGB(30, 90, 230),
})

local Colors = lootPieces.Colors

local Landing = table.freeze({
	-- Pooled voices per take. The bell rings for half a second on three takes, so a burst (about 30 landings a
	-- second) restarted bells still ringing at 2; the thump and clink are short and have many takes.
	BELL_VOICES_EACH = 5,
	COIN_VOICES_EACH = 2,
	-- A gem's landing rings about 0.4 s, and a jackpot lands about ten in a second.
	GEM_VOICES_EACH = 3,
	-- A run of landings this close together climbs in pitch, step by step up to the cap.
	CHAIN_GAP_SECONDS = 0.45,
	CHAIN_STEP = 0.01,
	CHAIN_MAX_STEPS = 14,
	-- A run of the player's own Gems climbs on a chain of its own, three times the coins' (Review/Treasure, d): a
	-- jackpot's Gems ring up a scale.
	GEM_CHAIN_STEP = 0.03,
	-- Landings sooner than this after the last one heard are silent: a kill's coins land on neighbouring frames, and
	-- three layers a frame were the loudest stream of a fight (Sounds.md section 8, "What is heard first"). Ten a
	-- second still reads as a pour.
	SOUND_GAP_SECONDS = 0.1,
})

-- A run of landings climbing in pitch: how many steps up it is, and when the last landed (os.clock).
type TChain = { Steps: number, LastAt: number }

local coinChain: TChain = { Steps = 0, LastAt = -math.huge }
local gemChain: TChain = { Steps = 0, LastAt = -math.huge }
-- The coin's three layers are one sound, each rolling its own take; made by Warm.
local coinPoolsBell: { SoundsCore.TSoundPool } = {}
local coinPoolsThump: { SoundsCore.TSoundPool } = {}
local coinPoolsClink: { SoundsCore.TSoundPool } = {}
local gemPools: { SoundsCore.TSoundPool } = {}
local isWarm = false
local coinTemplate: BasePart? = nil
local gemTemplate: BasePart? = nil

-- A glint emitter in the coin's colours, off until it is turned on or emitted.
function lootPieces.NewEmitter(texture: string): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = texture
	emitter.LightEmission = Colors.LIGHT
	emitter.LightInfluence = 0
	emitter.Brightness = 1.2
	emitter.Color = ColorSequence.new(Colors.GOLD_LIGHT, Colors.AMBER)
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.SpreadAngle = Vector2.new(180, 180)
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

-- Glints shed in world space, left hanging behind it as it goes.
local function addWake(part: BasePart, color: ColorSequence, light: number)
	local wake = lootPieces.NewEmitter(lootPieces.Sprites.FLARE)
	wake.Name = "Wake"
	wake.Color = color
	wake.LightEmission = light
	wake.Rate = 18
	wake.Lifetime = NumberRange.new(0.25, 0.45)
	wake.Speed = NumberRange.new(0.3, 1)
	wake.Drag = 4
	wake.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 0),
	})
	wake.Transparency = NumberSequence.new(0, 1)
	wake.Parent = part
end

-- The Wooden Chest's coin and Gem (Assets/models/Events/WoodenChest/pickups.py), saved with each place
-- (put_pickups.py): Studio-owned, so a place without them yet flies plain stand-ins.
local function pickup(name: string): BasePart?
	local found = ReplicatedStorage:WaitForChild("Models"):FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

local function settle(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

-- The template is scaled once here, never a live coin: a MeshPart.Size write rebuilds its geometry.
local function buildCoin(): BasePart
	local model = pickup("Coin")
	local template: BasePart
	if model then
		template = model:Clone()
	else
		warn("[lootPieces] no ReplicatedStorage.Models.Coin; coins are plain discs")
		local disc = Instance.new("Part")
		disc.Shape = Enum.PartType.Cylinder
		disc.Size = Vector3.new(0.2, lootPieces.COIN_DIAMETER, lootPieces.COIN_DIAMETER)
		disc.Color = Color3.fromRGB(255, 200, 60)
		disc.Material = Enum.Material.Neon
		template = disc
	end
	template.Size = template.Size * (lootPieces.COIN_DIAMETER / math.max(template.Size.X, template.Size.Z))
	settle(template)

	-- A white-hot core inside an amber glow: the core alone would vanish on the concrete, the glow alone is flat.
	local glow = newTrail(template, "Glow", 1.1, 0.2)
	glow.Color = ColorSequence.new(Colors.AMBER, Colors.AMBER_DEEP)
	glow.Transparency = NumberSequence.new(0.25, 1)
	glow.WidthScale = NumberSequence.new(1, 0.2)
	glow.LightEmission = Colors.LIGHT
	local core = newTrail(template, "Core", 0.35, 0.14)
	core.Color = ColorSequence.new(Colors.WHITE, Colors.GOLD_LIGHT)
	core.Transparency = NumberSequence.new(0, 1)
	core.WidthScale = NumberSequence.new(1, 0)
	core.LightEmission = 0.6

	addWake(template, ColorSequence.new(Colors.GOLD_LIGHT, Colors.AMBER), Colors.LIGHT)
	return template
end

-- A Gem, its trails the coin's in blue. Scaled once here, as the coin is.
local function buildGem(): BasePart
	local model = pickup("Gem")
	local gem: BasePart
	if model then
		gem = model:Clone()
	else
		warn("[lootPieces] no ReplicatedStorage.Models.Gem; Gems are plain blocks")
		gem = Instance.new("Part")
		gem.Name = "Gem"
		gem.Size = Vector3.one * lootPieces.GEM_WIDTH
		gem.Color = Colors.GEM
		gem.Material = Enum.Material.Neon
	end
	gem.Size = gem.Size * (lootPieces.GEM_WIDTH / math.max(gem.Size.X, gem.Size.Z))
	settle(gem)

	local glow = newTrail(gem, "Glow", 1, 0.22)
	glow.Color = ColorSequence.new(Colors.GEM_GLOW, Colors.GEM_DEEP)
	glow.Transparency = NumberSequence.new(0.2, 1)
	glow.WidthScale = NumberSequence.new(1, 0.2)
	glow.LightEmission = 0.5
	local core = newTrail(gem, "Core", 0.3, 0.14)
	core.Color = ColorSequence.new(Colors.WHITE, Colors.GEM_LIGHT)
	core.Transparency = NumberSequence.new(0, 1)
	core.WidthScale = NumberSequence.new(1, 0)
	core.LightEmission = 0.6

	addWake(gem, ColorSequence.new(Colors.GEM_LIGHT, Colors.GEM_GLOW), 0.5)
	return gem
end

-- The coin's or the Gem's template (unparented, its trails and wake off), built on the first ask: clone it.
function lootPieces.Template(isGem: boolean): BasePart
	if isGem then
		gemTemplate = gemTemplate or buildGem()
		return gemTemplate :: BasePart
	end
	coinTemplate = coinTemplate or buildCoin()
	return coinTemplate :: BasePart
end

-- A clone's trails and glints on or off. Its trails are cleared as they come on: lit at the spot it was parked at,
-- they would draw a ribbon from there.
function lootPieces.Light(part: BasePart, isOn: boolean)
	for _, child in part:GetChildren() do
		if child:IsA("Trail") then
			if isOn then child:Clear() end
			child.Enabled = isOn
		elseif child:IsA("ParticleEmitter") then
			child.Enabled = isOn
		end
	end
end

-- Makes the landing voices, once: before the first landing, or it is silent while they load.
function lootPieces.Warm()
	if isWarm then return end
	isWarm = true
	coinPoolsBell = SoundsCore.CreateVariantPools("Coin", "Bell", Landing.BELL_VOICES_EACH)
	coinPoolsThump = SoundsCore.CreateVariantPools("Coin", "Thump", Landing.COIN_VOICES_EACH)
	coinPoolsClink = SoundsCore.CreateVariantPools("Coin", "Clink", Landing.COIN_VOICES_EACH)
	gemPools = SoundsCore.CreateVariantPools("Gem", "Land", Landing.GEM_VOICES_EACH)
end

-- The pitch of a landing at `now` on `chain`: `step` higher than the last one if it came within the gap, up to the cap.
local function climb(chain: TChain, now: number, step: number): number
	chain.Steps = if now - chain.LastAt < Landing.CHAIN_GAP_SECONDS
		then math.min(chain.Steps + 1, Landing.CHAIN_MAX_STEPS)
		else 0
	chain.LastAt = now
	return 1 + chain.Steps * step
end

-- The player's own coins (or Gems) landing in them at `at`: one sound however many landed since the last one heard,
-- and one pitch step a sound, on the coins' chain or the Gems' own.
function lootPieces.Landed(isGem: boolean, at: Vector3)
	local now = os.clock()
	if isGem then
		if now - gemChain.LastAt < Landing.SOUND_GAP_SECONDS then return end
		SoundsCore.PlayPooledRandom(gemPools, at, climb(gemChain, now, Landing.GEM_CHAIN_STEP))
		return
	end

	if now - coinChain.LastAt < Landing.SOUND_GAP_SECONDS then return end
	local pitch = climb(coinChain, now, Landing.CHAIN_STEP)
	SoundsCore.PlayPooledRandom(coinPoolsBell, at, pitch)
	SoundsCore.PlayPooledRandom(coinPoolsThump, at, pitch)
	SoundsCore.PlayPooledRandom(coinPoolsClink, at, pitch)
end

-- A coin (its thump alone) or a Gem knocking on the floor at `at`, `volumeScale` of a landing in the player and on no
-- chain.
function lootPieces.Knock(isGem: boolean, at: Vector3, volumeScale: number)
	SoundsCore.PlayPooledRandom(if isGem then gemPools else coinPoolsThump, at, 1, volumeScale)
end

return lootPieces
