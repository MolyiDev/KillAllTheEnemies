-- Coins popping out of a kill and homing into the player (GDD 17), a bought Gold pack's coins showering out of the
-- buyer and back into him, and a treasure body's loot (Throw): its Gold or Gems spilled at whoever hurt it and
-- fountained at everyone as it falls. The Gold was credited on the server before these were sent; the HUD holds back
-- `PendingGold` and counts each of the player's own coins in as it lands, so the number climbs WITH them. A
-- teammate's loot flies into them, a picture only. With the settings' REWARD FLIGHTS off nothing is thrown, so
-- nothing is held back and the HUD takes the Gold at once.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ObjectPooler = require(ReplicatedStorage.GlobalShared.Utils.ObjectPooler)
local MatchController = require(script.Parent.MatchController)
local CoinFlight = require(script.Parent.Parent.Utils.coinFlight)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local frameLabel = require(script.Parent.Parent.Parent.GlobalClient.Utils.frameLabel)
-- By the StarterPlayer path: the copy SettingsController writes.
local rewardFlights = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.rewardFlights)

local LocalPlayer = Players.LocalPlayer
local TemporalFolder = Workspace:WaitForChild("Temporal")
-- The Wooden Chest's coin and Gem (Assets/models/Events/WoodenChest/pickups.py), saved with the place
-- (put_pickups.py): Studio-owned, so a place without them yet flies plain stand-ins.
local Models = ReplicatedStorage:WaitForChild("Models")
local CoinModel = Models:FindFirstChild("Coin") :: BasePart?
local GemModel = Models:FindFirstChild("Gem") :: BasePart?

-- At most this many coins a kill, and this many in the air at once, whatever the amount.
local COINS_PER_KILL = 4
local MAX_COINS = 90
local COIN_DIAMETER = 1.4
-- A Gem this many studs across its girdle.
local GEM_WIDTH = 1.2
-- Pooled voices per take. The bell rings for half a second on three takes, so a burst (about 30 landings a second)
-- restarted bells still ringing at 2; the thump and clink are short and have many takes.
local BELL_VOICES_EACH = 5
local COIN_VOICES_EACH = 2
-- A gem's landing rings about 0.4 s, and a jackpot lands about ten in a second.
local GEM_VOICES_EACH = 3
local TAU = 2 * math.pi
-- The mesh is a disc in its own XZ plane; this stands it on its rim so a turn about Y shows it edge-on and back.
local STAND = CFrame.Angles(math.pi / 2, 0, 0)
-- Aimed at the chest rather than the root, so it lands in the body instead of at the hips.
local BODY_TARGET_UP = Vector3.new(0, 1, 0)
-- In first person the chest is a stud under the eye, and coins homing on it fly through the view and land in the
-- face: each goes to a point this far off the body's side it started on and this far behind the eye, so it curves
-- out past the edge of the screen.
local FIRST_PERSON_SIDE = 2.2
local FIRST_PERSON_BACK = 0.6
local FIRST_PERSON_DISTANCE = 1.5

-- The anime sprites (Assets/effects/anime, VFX.md 15).
local Sprites = table.freeze({
	FLARE = "rbxassetid://99044399113698",
	STREAK = "rbxassetid://123614970877563",
})

-- Measured against the map's floors (Assets/effects/anime/measure_contrast.py): amber at a quarter additive scores
-- 39 on sand and at least that everywhere, where the old gold at full additive scored 17 and vanished.
local Colors = table.freeze({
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

local Pop = table.freeze({
	LIFT = Vector3.new(0, 2, 0),
	UP_SPEED = 18,
	SIDE_SPEED = 11,
	-- Thrown over this arc AWAY from the taker: a pull needs somewhere to come home from.
	THROW_ARC = 3.5,
	-- The hangs end on gaps that close (first at HANG_FIRST, last HANG_SPREAD later), so a kill pays out as a
	-- rattle speeding up rather than one clack.
	HANG_FIRST = 0.3,
	HANG_SPREAD = 0.22,
	HANG_JITTER = 0.03,
	SPIN = 14,
	TILT = 0.25,
})

local Pull = table.freeze({
	-- Tumbles faster the faster it flies, so the speed-up reads on the coin itself as well as its trail.
	TUMBLE = 6,
	TUMBLE_PER_STUD = 0.25,
	-- A bought pack's coin flips as a popped one does while it hangs, and this many times as fast coming in.
	SHOWER_SPIN = 3,
})

-- A jackpot kill (RoundCore.JACKPOT_*): this many coins at most, thrown all round this much higher and wider, their
-- hangs spread over longer, under a gold flash and fountain of pixels (EnemyFx's Overkill layers in gold).
local Jackpot = table.freeze({
	COINS = 22,
	UP = 1.7,
	SIDE = 1.3,
	HANG_SPREAD = 0.7,
	GOLD = Color3.fromRGB(255, 196, 40),
	SCALE = 1.1,
	LAYERS = table.freeze({ Bloom = 1, Core = 1, Frame = 1, Pixels = 30, Flecks = 14 }),
})

-- A treasure body's loot (Throw). A spill is a handful thrown off the body away from its taker; the kill's fountain
-- goes up all round, higher and wider than a jackpot's, and rains in over longer.
local Treasure = table.freeze({
	SPILL_COINS = 6,
	SPILL_UP = 1.25,
	SPILL_SIDE = 1.15,
	SPILL_HANG_SPREAD = 0.3,
	FOUNTAIN_COINS = 36,
	FOUNTAIN_UP = 2.6,
	FOUNTAIN_SIDE = 4.2,
	FOUNTAIN_HANG_SPREAD = 1,
	-- A gem tumbles on every axis as it flies, this fast.
	GEM_SPIN = 9,
})

local Effects = table.freeze({
	POP_STREAKS = 7,
	POP_FLASHES = 1,
	-- A run of landings this close together climbs in pitch, step by step up to the cap.
	CHAIN_GAP_SECONDS = 0.45,
	CHAIN_STEP = 0.01,
	CHAIN_MAX_STEPS = 14,
	-- A run of the player's own Gems climbs on a chain of its own, three times the coins' (Review/Treasure, d): a
	-- jackpot's Gems ring up a scale.
	GEM_CHAIN_STEP = 0.03,
	-- Coins (and Gems) landing sooner than this after the last one heard are silent: a kill's coins land on
	-- neighbouring frames, and three layers a frame were the loudest stream of a fight (Sounds.md section 8, "What is
	-- heard first"). Ten a second still reads as a pour.
	LAND_SOUND_GAP_SECONDS = 0.1,
	-- A landed coin is hidden and kept this long, so its trail fades where it was instead of being cut off.
	RETIRE_SECONDS = 0.25,
})

type TCoin = {
	Part: BasePart,
	Wake: ParticleEmitter,
	Trails: { Trail },
	-- A kill's coin has a Flight; a bought pack's has a Shower, flown from Born (showerClock).
	Flight: CoinFlight.TFlight?,
	Shower: CoinFlight.TShower?,
	Born: number,
	-- Gold held back from the HUD until it lands: 0 for a gem or a teammate's coin.
	Value: number,
	IsGem: boolean,
	-- A teammate's root it flies into instead of the player's own (Throw), nil for the player's.
	Target: BasePart?,
	-- Which side of the view it was born on (1 right, -1 left): the side it comes home by in first person.
	Side: number,
	Turn: number,
	Rotation: CFrame,
}

type TRetired = {
	Part: BasePart,
	IsGem: boolean,
	ReturnAt: number,
}

export type TThrow = "Spill" | "Fountain"

-- A run of landings climbing in pitch: how many steps up it is, and when the last landed (os.clock).
type TChain = { Steps: number, LastAt: number }

local CoinsController = {}

-- Gold already credited that is still in the air; the HUD shows Gold minus this.
CoinsController.PendingGold = 0

local coins: { TCoin } = {}
local retired: { TRetired } = {}
local selfRoot: BasePart? = nil
local random = Random.new()
-- The coins' and the Gems' landing chains (climb).
local coinChain: TChain = { Steps = 0, LastAt = -math.huge }
local gemChain: TChain = { Steps = 0, LastAt = -math.huge }
-- Three layers that are one sound, each rolling its own take.
local coinPoolsBell = SoundsCore.CreateVariantPools("Coin", "Bell", BELL_VOICES_EACH)
local coinPoolsThump = SoundsCore.CreateVariantPools("Coin", "Thump", COIN_VOICES_EACH)
local coinPoolsClink = SoundsCore.CreateVariantPools("Coin", "Clink", COIN_VOICES_EACH)
-- Empty, so silent, until the bank has `Gem/Land` (Assets/sounds/Review/Treasure).
local gemPools = SoundsCore.CreateVariantPools("Gem", "Land", GEM_VOICES_EACH)
-- Reused every frame for one BulkMoveTo of every coin.
local moveParts: { BasePart } = table.create(MAX_COINS)
local moveCFrames: { CFrame } = table.create(MAX_COINS)
-- Reused per kill: who lands when, shuffled apart from where it was thrown.
local hangOrder: { number } = table.create(COINS_PER_KILL)
-- The jackpot's burst (jackpotBurst), built on the first.
local jackpotAnchor: Attachment? = nil
local jackpotEmitters: { ParticleEmitter } = {}
-- The bursts, run at the match's scale; the flying coins' wakes follow its steps (update).
local bursts = scaledEmitters.New()
-- The match's clock as the packs' showers fly on it, so each lands on the beat of the burst on its buyer (goldFx,
-- on the same clock).
local showerClock = 0

-- Kill coins in the air now (the debug readout's).
function CoinsController.InAir(): number
	return #coins
end

local function newEmitter(texture: string): ParticleEmitter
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

-- FaceCamera keeps the ribbon flat to the view however the coin tumbles; its width is the attachments' distance.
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

-- The template is scaled once here, never a live coin: a MeshPart.Size write rebuilds its geometry.
local function buildTemplate(): BasePart
	local template: BasePart
	if CoinModel then
		template = CoinModel:Clone()
	else
		warn("[CoinsController] no ReplicatedStorage.Models.Coin; coins are plain discs")
		local disc = Instance.new("Part")
		disc.Shape = Enum.PartType.Cylinder
		disc.Size = Vector3.new(0.2, COIN_DIAMETER, COIN_DIAMETER)
		disc.Color = Color3.fromRGB(255, 200, 60)
		disc.Material = Enum.Material.Neon
		template = disc
	end

	template.Size = template.Size * (COIN_DIAMETER / math.max(template.Size.X, template.Size.Z))
	template.Anchored = true
	template.CanCollide = false
	template.CanQuery = false
	template.CanTouch = false
	template.CastShadow = false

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

	-- Glints shed in world space, left hanging behind it as it goes.
	local wake = newEmitter(Sprites.FLARE)
	wake.Name = "Wake"
	wake.Rate = 18
	wake.Lifetime = NumberRange.new(0.25, 0.45)
	wake.Speed = NumberRange.new(0.3, 1)
	wake.Drag = 4
	wake.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 0),
	})
	wake.Transparency = NumberSequence.new(0, 1)
	wake.Parent = template
	return template
end

local coinPool = ObjectPooler.new(buildTemplate(), 16, 8, ObjectPooler.ReturnCF, TemporalFolder)

-- A Gem, its trails the coin's in blue. Scaled once here, as the coin is.
local function buildGemTemplate(): BasePart
	local gem: BasePart
	if GemModel then
		gem = GemModel:Clone()
	else
		warn("[CoinsController] no ReplicatedStorage.Models.Gem; Gems are plain blocks")
		gem = Instance.new("Part")
		gem.Name = "Gem"
		gem.Size = Vector3.new(GEM_WIDTH, GEM_WIDTH, GEM_WIDTH)
		gem.Color = Colors.GEM
		gem.Material = Enum.Material.Neon
	end

	gem.Size = gem.Size * (GEM_WIDTH / math.max(gem.Size.X, gem.Size.Z))
	gem.Anchored = true
	gem.CanCollide = false
	gem.CanQuery = false
	gem.CanTouch = false
	gem.CastShadow = false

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

	local wake = newEmitter(Sprites.FLARE)
	wake.Name = "Wake"
	wake.Color = ColorSequence.new(Colors.GEM_LIGHT, Colors.GEM_GLOW)
	wake.LightEmission = 0.5
	wake.Rate = 18
	wake.Lifetime = NumberRange.new(0.25, 0.45)
	wake.Speed = NumberRange.new(0.3, 1)
	wake.Drag = 4
	wake.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 0),
	})
	wake.Transparency = NumberSequence.new(0, 1)
	wake.Parent = gem
	return gem
end

local gemPool = ObjectPooler.new(buildGemTemplate(), 8, 8, ObjectPooler.ReturnCF, TemporalFolder)

-- One world-space anchor for the kill bursts: moved to the spot, emitted, moved on. Emitted particles stay where
-- they were born, so a frame can fire it at many places.
local burstAnchor = Instance.new("Attachment")
burstAnchor.Name = "CoinBursts"
burstAnchor.Parent = Workspace.Terrain

local streaks = newEmitter(Sprites.STREAK)
streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
streaks.Rotation = NumberRange.new(0)
streaks.Lifetime = NumberRange.new(0.18, 0.3)
streaks.Speed = NumberRange.new(16, 28)
streaks.Drag = 6
streaks.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1.6),
	NumberSequenceKeypoint.new(1, 0),
})
streaks.Parent = burstAnchor

local flash = newEmitter(Sprites.FLARE)
flash.Lifetime = NumberRange.new(0.16)
flash.Speed = NumberRange.new(0)
flash.LightEmission = 0.6
flash.Color = ColorSequence.new(Colors.WHITE, Colors.AMBER)
flash.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1.5),
	NumberSequenceKeypoint.new(0.25, 3.2),
	NumberSequenceKeypoint.new(1, 0),
})
flash.Transparency = NumberSequence.new(0, 1)
flash.Parent = burstAnchor
scaledEmitters.Add(bursts, streaks)
scaledEmitters.Add(bursts, flash)

local function setTrails(coin: TCoin, isEnabled: boolean)
	for _, trail in coin.Trails do
		trail.Enabled = isEnabled
	end
end

-- A coin at `at` carrying `value` Gold, for its caller to give a Flight or a Shower; nil at the cap, when its Gold
-- is never held back and the counter takes it at once.
local function newCoin(at: Vector3, value: number, isGem: boolean?, target: BasePart?): TCoin?
	if #coins >= MAX_COINS then return nil end

	local part = if isGem then gemPool:Get() else coinPool:Get()
	part.CFrame = CFrame.new(at) * STAND
	local across = Workspace.CurrentCamera.CFrame:PointToObjectSpace(at).X
	local coin: TCoin = {
		Part = part,
		Wake = part:FindFirstChild("Wake") :: ParticleEmitter,
		Trails = { part:FindFirstChild("Glow") :: Trail, part:FindFirstChild("Core") :: Trail },
		Flight = nil,
		Shower = nil,
		Born = 0,
		Value = value,
		IsGem = isGem == true,
		Target = target,
		Side = if math.abs(across) > 0.5 then math.sign(across) elseif random:NextNumber() < 0.5 then 1 else -1,
		Turn = random:NextNumber(0, TAU),
		Rotation = CFrame.identity,
	}
	-- Switched on only once placed: on at the parking spot, the trails would draw a ribbon from there.
	for _, trail in coin.Trails do
		trail:Clear()
	end
	setTrails(coin, true)
	coin.Wake.TimeScale = bursts.Scale
	coin.Wake.Enabled = true
	coins[#coins + 1] = coin
	CoinsController.PendingGold += value
	return coin
end

-- Hidden where it landed and kept a trail's lifetime before it goes back to the pool.
local function retireCoin(index: number, now: number)
	local coin = coins[index]
	setTrails(coin, false)
	coin.Wake.Enabled = false
	coin.Part.Transparency = 1
	retired[#retired + 1] = { Part = coin.Part, IsGem = coin.IsGem, ReturnAt = now + Effects.RETIRE_SECONDS }
	CoinsController.PendingGold -= coin.Value

	local last = #coins
	coins[index] = coins[last]
	coins[last] = nil
end

local function returnRetired(now: number)
	for i = #retired, 1, -1 do
		local entry = retired[i]
		if now < entry.ReturnAt then continue end
		entry.Part.Transparency = 0
		if entry.IsGem then
			gemPool:Return(entry.Part)
		else
			coinPool:Return(entry.Part)
		end
		retired[i] = retired[#retired]
		retired[#retired] = nil
	end
end

-- With nobody to fly to, every coin is in at once: the Gold is his either way.
local function landAll(now: number)
	for i = #coins, 1, -1 do
		retireCoin(i, now)
	end

	CoinsController.PendingGold = 0
end

-- The pitch of a landing at `now` on `chain`: `step` higher than the last one if it came within the gap, up to the cap.
local function climb(chain: TChain, now: number, step: number): number
	chain.Steps = if now - chain.LastAt < Effects.CHAIN_GAP_SECONDS
		then math.min(chain.Steps + 1, Effects.CHAIN_MAX_STEPS)
		else 0
	chain.LastAt = now
	return 1 + chain.Steps * step
end

-- One sound however many landed since the last one heard (LAND_SOUND_GAP_SECONDS), and one pitch step a sound.
local function onLanded(target: Vector3, now: number)
	if now - coinChain.LastAt < Effects.LAND_SOUND_GAP_SECONDS then return end
	local pitch = climb(coinChain, now, Effects.CHAIN_STEP)
	SoundsCore.PlayPooledRandom(coinPoolsBell, target, pitch)
	SoundsCore.PlayPooledRandom(coinPoolsThump, target, pitch)
	SoundsCore.PlayPooledRandom(coinPoolsClink, target, pitch)
end

-- The player's own Gems, the same way on a chain of their own.
local function onGemsLanded(target: Vector3, now: number)
	if now - gemChain.LastAt < Effects.LAND_SOUND_GAP_SECONDS then return end
	SoundsCore.PlayPooledRandom(gemPools, target, climb(gemChain, now, Effects.GEM_CHAIN_STEP))
end

-- Every coin flies on the match's clock and holds where it is while it is stopped, a bought pack's shower too.
local function update(frameDt: number)
	local now = os.clock()
	local scale = TimeCore.TimeScale
	local dt = frameDt * scale
	showerClock += dt
	if scaledEmitters.Set(bursts, scale) then
		for _, coin in coins do
			coin.Wake.TimeScale = bursts.Scale
		end
	end
	if #retired > 0 then returnRetired(now) end
	if #coins == 0 then return end
	local root = selfRoot
	-- Switched off with coins in the air: they are in at once, unheard.
	if not root or not rewardFlights.IsShown then
		landAll(now)
		return
	end

	local camera = Workspace.CurrentCamera
	local isFirstPerson = (camera.CFrame.Position - camera.Focus.Position).Magnitude < FIRST_PERSON_DISTANCE
	local target = root.Position + BODY_TARGET_UP
	local look = camera.CFrame
	local aside = look.RightVector * FIRST_PERSON_SIDE
	local behind = look.LookVector * -FIRST_PERSON_BACK
	local step = CoinFlight.Step
	local showerAt = CoinFlight.ShowerAt
	local arrived = 0
	local gemsArrived = 0
	local moved = 0

	table.clear(moveParts)
	table.clear(moveCFrames)
	for i = #coins, 1, -1 do
		local coin = coins[i]
		local shower = coin.Shower
		if shower then
			local age = showerClock - coin.Born
			if age >= shower.LandAt then
				arrived += 1
				retireCoin(i, now)
				continue
			end

			coin.Turn += Pop.SPIN * (if age < shower.HangAt then 1 else Pull.SHOWER_SPIN) * dt
			moved += 1
			moveParts[moved] = coin.Part
			moveCFrames[moved] = CFrame.new(target + showerAt(shower, age))
				* CFrame.Angles(0, coin.Turn, Pop.TILT)
				* STAND
			continue
		end

		local flight = coin.Flight :: CoinFlight.TFlight
		local wasPulling = flight.IsPulling
		-- A teammate's loot flies into them; gone, it is in.
		local into = coin.Target
		if into and not into.Parent then
			retireCoin(i, now)
			continue
		end
		local aim = if into
			then into.Position + BODY_TARGET_UP
			elseif isFirstPerson then target + aside * coin.Side + behind
			else target
		if step(flight, aim, dt) then
			-- The ring is for the player's own loot coming in: Gold (counted) or Gems (no Target, none counted).
			if coin.Value > 0 then
				arrived += 1
			elseif coin.IsGem and not into then
				gemsArrived += 1
			end
			retireCoin(i, now)
			continue
		end

		local cframe: CFrame
		if coin.IsGem then
			-- A gem tumbles on every axis the whole way, faster as it is pulled.
			coin.Turn += (Treasure.GEM_SPIN + flight.Velocity.Magnitude * Pull.TUMBLE_PER_STUD) * dt
			local turn = coin.Turn
			cframe = CFrame.new(flight.Position) * CFrame.Angles(turn, turn * 0.7, turn * 0.4)
		elseif not flight.IsPulling then
			-- The pop: flipped edge-on and back like a tossed coin.
			coin.Turn += Pop.SPIN * dt
			cframe = CFrame.new(flight.Position) * CFrame.Angles(0, coin.Turn, Pop.TILT) * STAND
		else
			-- The pull starts turned as the pop left it, so the hand-over has no jump.
			if not wasPulling then
				coin.Rotation = CFrame.Angles(0, coin.Turn, Pop.TILT) * STAND
				coin.Turn = 0
			end
			coin.Turn += (Pull.TUMBLE + flight.Velocity.Magnitude * Pull.TUMBLE_PER_STUD) * dt
			local turn = coin.Turn
			cframe = CFrame.new(flight.Position) * CFrame.Angles(turn, turn * 0.7, 0) * coin.Rotation
		end

		moved += 1
		moveParts[moved] = coin.Part
		moveCFrames[moved] = cframe
	end

	if moved > 0 then Workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged) end

	if gemsArrived > 0 then onGemsLanded(target, now) end
	if arrived == 0 then return end
	onLanded(target, now)
end

-- The jackpot's flash and fountain: EnemyFx's Overkill layers (Jackpot.LAYERS) copied once, in gold. Nothing when
-- the templates are not in the place.
local function jackpotBurst(at: Vector3)
	local anchor = jackpotAnchor
	if not anchor then
		local effects = ReplicatedStorage:FindFirstChild("Effects")
		local kit = if effects then effects:FindFirstChild("EnemyFx") else nil
		local template = if kit then kit:FindFirstChild("Overkill") else nil
		if not template then return end
		anchor = Instance.new("Attachment")
		anchor.Name = "JackpotBurst"
		for _, child in template:GetChildren() do
			if not child:IsA("ParticleEmitter") or not Jackpot.LAYERS[child.Name] then continue end
			local emitter = child:Clone()
			local keys = emitter.Size.Keypoints
			local scaled = table.create(#keys)
			for i, key in keys do
				scaled[i] =
					NumberSequenceKeypoint.new(key.Time, key.Value * Jackpot.SCALE, key.Envelope * Jackpot.SCALE)
			end
			emitter.Size = NumberSequence.new(scaled)
			emitter.Color = ColorSequence.new(Jackpot.GOLD)
			scaledEmitters.Add(bursts, emitter)
			emitter.Parent = anchor
			jackpotEmitters[#jackpotEmitters + 1] = emitter
		end
		anchor.Parent = Workspace.Terrain
		jackpotAnchor = anchor
	end

	anchor.WorldPosition = at
	for _, emitter in jackpotEmitters do
		fxBudget.Emit(emitter, Jackpot.LAYERS[emitter.Name], at)
	end
end

-- How one throw of coins goes (throwBurst): at most MaxCount coins, thrown Up and Wide times a kill's, landing over
-- HangSpread, all round or fanned away from the taker, as gems or coins, into Target (a teammate) or the player.
type TBurst = {
	MaxCount: number,
	Up: number,
	Wide: number,
	HangSpread: number,
	IsAllRound: boolean,
	IsGem: boolean,
	Target: BasePart?,
}

local KILL_BURST: TBurst = table.freeze({
	MaxCount = COINS_PER_KILL,
	Up = 1,
	Wide = 1,
	HangSpread = Pop.HANG_SPREAD,
	IsAllRound = false,
	IsGem = false,
	Target = nil,
})

local JACKPOT_BURST: TBurst = table.freeze({
	MaxCount = Jackpot.COINS,
	Up = Jackpot.UP,
	Wide = Jackpot.SIDE,
	HangSpread = Jackpot.HANG_SPREAD,
	IsAllRound = true,
	IsGem = false,
	Target = nil,
})

-- `amount` thrown out of `position` as `burst` says. The player's own Gold is held back from the HUD until each coin
-- lands; gems and a teammate's coins carry none.
local function throwBurst(position: Vector3, amount: number, burst: TBurst)
	local at = position + Pop.LIFT
	local count = math.clamp(amount, 1, burst.MaxCount)
	local isCounted = not burst.IsGem and burst.Target == nil
	local share = if isCounted then amount // count else 0
	local remainder = if isCounted then amount - share * count else 0
	local taker = burst.Target or selfRoot
	local toward = if taker then taker.Position - position else Vector3.zero
	toward = Vector3.new(toward.X, 0, toward.Z)
	-- Fanned over the side away from the taker; round the whole circle when they stand on it, or when asked.
	local arc = if toward.Magnitude > 1 and not burst.IsAllRound then Pop.THROW_ARC else TAU
	local center = if toward.Magnitude > 1 then math.atan2(-toward.Z, -toward.X) else random:NextNumber(0, TAU)

	table.clear(hangOrder)
	for i = 1, count do
		hangOrder[i] = i
	end
	for i = count, 2, -1 do
		local j = random:NextInteger(1, i)
		hangOrder[i], hangOrder[j] = hangOrder[j], hangOrder[i]
	end

	for i = 1, count do
		local value = share + (if i <= remainder then 1 else 0)
		local angle = center + ((i - 0.5) / count - 0.5 + random:NextNumber(-0.12, 0.12) / count) * arc
		local side = random:NextNumber(0.7, 1) * Pop.SIDE_SPEED * burst.Wide
		local up = random:NextNumber(0.9, 1.1) * Pop.UP_SPEED * burst.Up
		local velocity = Vector3.new(math.cos(angle) * side, up, math.sin(angle) * side)
		local order = if count > 1 then (hangOrder[i] - 1) / (count - 1) else 0
		local hang = Pop.HANG_FIRST + burst.HangSpread * order ^ 0.8 + random:NextNumber(-1, 1) * Pop.HANG_JITTER
		local coin = newCoin(at, value, burst.IsGem, burst.Target)
		if coin then coin.Flight = CoinFlight.New(at, velocity, hang) end
	end
end

-- A treasure body's loot (EventsService) thrown out of `position`: `amount` Gold or Gems (`isGem`) for `taker` (nil
-- for the player, whose Gold is held back from the HUD until it lands; a teammate's flies into them, a picture
-- only). A Spill is a handful off the body away from the taker; the kill's Fountain goes up all round. `count` sets
-- how many are thrown (at most one a unit of `amount`); none: the throw's own number.
function CoinsController.Throw(
	position: Vector3,
	amount: number,
	isGem: boolean,
	throw: TThrow,
	taker: Player?,
	count: number?
)
	if not rewardFlights.IsShown then return end
	local target: BasePart? = nil
	if taker and taker ~= LocalPlayer then
		local entity = getCharacterEntityFromPlayer(taker)
		target = if entity then World:get(entity, Components.HumanoidRootPart) else nil
		if not target then return end
	end

	local isFountain = throw == "Fountain"
	throwBurst(position, amount, {
		MaxCount = count or (if isFountain then Treasure.FOUNTAIN_COINS else Treasure.SPILL_COINS),
		Up = if isFountain then Treasure.FOUNTAIN_UP else Treasure.SPILL_UP,
		Wide = if isFountain then Treasure.FOUNTAIN_SIDE else Treasure.SPILL_SIDE,
		HangSpread = if isFountain then Treasure.FOUNTAIN_HANG_SPREAD else Treasure.SPILL_HANG_SPREAD,
		IsAllRound = isFountain,
		IsGem = isGem,
		Target = target,
	})
	if isGem then return end
	local at = position + Pop.LIFT
	burstAnchor.Position = at
	fxBudget.Emit(streaks, Effects.POP_STREAKS, at)
	fxBudget.Emit(flash, Effects.POP_FLASHES, at)
end

MatchController.OnCoins:Connect(function(position: Vector3, amount: number, isJackpot: boolean)
	if not rewardFlights.IsShown then return end
	throwBurst(position, amount, if isJackpot then JACKPOT_BURST else KILL_BURST)
	local at = position + Pop.LIFT
	burstAnchor.Position = at
	fxBudget.Emit(streaks, Effects.POP_STREAKS, at)
	fxBudget.Emit(flash, Effects.POP_FLASHES, at)
	if isJackpot then jackpotBurst(at) end
end)

-- The buyer's own pack: its Gold thrown out of him all round and pulled back in, each coin landing on its beat. With
-- no body to throw them from, or with the flights switched off, the counter takes the Gold at once.
MatchController.OnGoldBought:Connect(function(buyer: Player, amount: number)
	local root = selfRoot
	if buyer ~= LocalPlayer or not root or not rewardFlights.IsShown then return end

	local showers = CoinFlight.ThrowShower(amount, random)
	local count = #showers
	local share = amount // count
	local remainder = amount - share * count
	local at = root.Position + BODY_TARGET_UP
	for i, shower in showers do
		local coin = newCoin(at, share + (if i <= remainder then 1 else 0))
		if not coin then break end
		coin.Shower = shower
		coin.Born = showerClock
	end
end)

CoinsController.OnStart = function()
	RunService.PreRender:Connect(frameLabel("CoinsController", update))
end

CoinsController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	selfRoot = character.HumanoidRootPart
end :: TCharacterEvents.OnCharacterAdded

CoinsController.OnSelfCharacterRemoving = function()
	selfRoot = nil
end :: TCharacterEvents.OnCharacterRemoving

return Ignis.Register(CoinsController)
