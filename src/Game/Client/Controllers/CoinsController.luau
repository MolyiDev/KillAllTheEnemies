-- Coins popping out of a kill and homing into the player (GDD 17), a bought Gold pack's coins showering out of the
-- buyer and back into him, a treasure body's loot (Throw): its Gold or Gems spilled at whoever hurt it and fountained
-- at everyone as it falls, and a boss's Gems (Economy.BossGems): thrown out of it all round, lying on the floor a
-- moment and pulled in, the nearest first. The Gold was credited on the server before these were sent; the HUD holds
-- back `PendingGold` and counts each of the player's own coins in as it lands, so the number climbs WITH them. A
-- teammate's loot flies into them, a picture only. With the settings' REWARD FLIGHTS off nothing is thrown, so nothing
-- is held back and the HUD takes the Gold at once.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local ObjectPooler = require(ReplicatedStorage.GlobalShared.Utils.ObjectPooler)
local MatchController = require(script.Parent.MatchController)
local CoinFlight = require(script.Parent.Parent.Utils.coinFlight)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local GraphicsQualityController =
	require(script.Parent.Parent.Parent.GlobalClient.Controllers.GraphicsQualityController)
local DamageNumbersController = require(script.Parent.Parent.Parent.GlobalClient.Controllers.DamageNumbersController)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local nearView = require(script.Parent.Parent.Parent.GlobalClient.Utils.nearView)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local frameLabel = require(script.Parent.Parent.Parent.GlobalClient.Utils.frameLabel)
local animalBox = require(script.Parent.Parent.Parent.GlobalClient.Utils.animalBox)
local floorMap = require(script.Parent.Parent.Parent.GlobalClient.Utils.floorMap)
local lootPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.lootPieces)
-- By the StarterPlayer path: the copy SettingsController writes.
local rewardFlights = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.rewardFlights)

local ServerNetworkEconomy = Network.Server.Economy
local LocalPlayer = Players.LocalPlayer
local TemporalFolder = Workspace:WaitForChild("Temporal")
local Sprites = lootPieces.Sprites
local Colors = lootPieces.Colors
local STAND = lootPieces.STAND
local Spin = lootPieces.Spin

-- At most this many coins a kill, and this many in the air at once, whatever the amount, at a graphics scale of 1
-- (GraphicsQualityController.Scale moves both: the phone's coins cost 1-1.7 ms a frame). Fewer coins carry the same
-- Gold, and one past the cap is counted in at once.
local COINS_PER_KILL = 4
local MAX_COINS = 90
local TAU = 2 * math.pi
local BODY_TARGET_UP = lootPieces.CHEST_UP
-- In first person the chest is a stud under the eye, and coins homing on it fly through the view and land in the
-- face: each goes to a point this far off the body's side it started on and this far behind the eye, so it curves
-- out past the edge of the screen.
local FIRST_PERSON_SIDE = 2.2
local FIRST_PERSON_BACK = 0.6
local FIRST_PERSON_DISTANCE = 1.5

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
})

-- A bought pack's coin flips as a popped one does while it hangs, and this many times as fast coming in.
local SHOWER_SPIN = 3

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
})

-- Gold poured out of a mouth (Pour, the shredder's chute): at most POUR_COINS coins at a graphics scale of 1, one
-- after another, each thrown OUT studs a second along the mouth's way (give or take SPREAD of it sideways) and UP
-- up, hanging HANG seconds (each a little longer than the last) before it is pulled in.
local Pour = table.freeze({
	COINS = 14,
	OUT = NumberRange.new(8, 13),
	UP = NumberRange.new(3, 7),
	SPREAD = 0.35,
	HANG = 0.3,
	HANG_STEP = 0.03,
})

local Effects = table.freeze({
	POP_STREAKS = 7,
	POP_FLASHES = 1,
})

-- A boss's Gems (scatterGems; their throw and bounces are CoinFlight.Scatter).
local BossGems = table.freeze({
	-- At most this many at a graphics scale of 1 and never fewer than MIN (one a Gem of the amount at most).
	GEMS = 44,
	MIN = 12,
	-- Each this many times a flown Gem's size: a boss's prize is seen from across the arena.
	BIG = 1.6,
	-- Thrown out over this long, FIRST_SHARE of them on the blow itself: a gush rather than one pop.
	POUR_SECONDS = 0.3,
	FIRST_SHARE = 0.45,
	-- The floor each lands on is looked for from this far over the boss's chest, this far down.
	FLOOR_LOOK_UP = 4,
	FLOOR_SEARCH = 80,
	-- Thrown, it tumbles this many times a flown Gem's speed; lying, it stands up over its bounces, turning this fast
	-- and bobbing this high this fast.
	AIR_SPIN = 1.6,
	REST_SPIN = 2.4,
	BOB_STUDS = 0.14,
	BOB_RATE = 3.2,
	-- The pull: from PULL_AT after the throw, the nearest first and the last PULL_SPREAD later, the gaps closing, so
	-- the field empties toward the player in a rattle that speeds up. A player walking within NEAR_STUDS of one lying
	-- takes it at once; none goes before it has lain MIN_LYING.
	PULL_AT = 2.7,
	PULL_SPREAD = 0.9,
	PULL_GAPS = 0.7,
	NEAR_STUDS = 7,
	MIN_LYING = 0.12,
	-- Each leaves the floor on a hop this fast and hangs this long before the magnet takes it.
	HOP_UP = 17,
	HOP_SIDE = 2.5,
	HOP_HANG = 0.1,
	-- Its landings on the floor: no closer than this apart, each this share of one in the player.
	KNOCK_GAP = 0.07,
	KNOCK_VOLUME = 0.7,
	-- The burst out of the boss (the jackpot's layers in the Gem's blue, BURST_LAYERS times as many), and the sparkle
	-- on the body as the last one lands.
	BURST_LAYERS = 1.8,
	BURST_STREAKS = 16,
	BURST_FLASHES = 2,
	FINISH_SPARKLES = 20,
	FINISH_FLASHES = 1,
	-- Its loot's cue, the Gem Zombie's jackpot: a node of Sounds.Treasure.
	SOUNDS = "Treasure",
	SOUND = "GemJackpot",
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
	-- A boss's Gem, from the big ones' pool.
	IsBig: boolean,
	-- A teammate's root it flies into instead of the player's own (Throw), nil for the player's.
	Target: BasePart?,
	-- Which side of the view it was born on (1 right, -1 left): the side it comes home by in first person.
	Side: number,
	Turn: number,
	Rotation: CFrame,
	-- A boss's Gem before its pull: its throw (flown from Born), its throw's group, when the pull takes it, and
	-- whether it has touched the floor and has stopped on it.
	Scatter: CoinFlight.TScatter?,
	Group: TScatterGroup?,
	ReleaseAt: number,
	HasLanded: boolean,
	IsLying: boolean,
	-- How near the eye it starts to fade, and how see-through it was last written (nearView).
	Reach: number,
	Faded: number,
}

-- One boss's Gems: when their pull starts and whether its order is set, those thrown, and how many are still to be
-- thrown and to land in the player.
type TScatterGroup = {
	PullAt: number,
	IsRanked: boolean,
	Coins: { TCoin },
	Unborn: number,
	Left: number,
}

-- A coin of a pour still to be thrown, at `At` on the match's clock, its Gold held back (Hold) until then.
type TPourBirth = {
	At: number,
	From: Vector3,
	Velocity: Vector3,
	Hang: number,
	Value: number,
	Target: BasePart?,
}

-- A Gem of a group still to be thrown, at `At` on the match's clock.
type TScatterBirth = {
	At: number,
	Scatter: CoinFlight.TScatter,
	Group: TScatterGroup,
}

type TRetired = {
	Part: BasePart,
	IsGem: boolean,
	IsBig: boolean,
	Faded: number,
	ReturnAt: number,
}

export type TThrow = "Spill" | "Fountain"

local CoinsController = {}

-- Gold already credited that is still in the air; the HUD shows Gold minus this.
CoinsController.PendingGold = 0

local coins: { TCoin } = {}
local retired: { TRetired } = {}
local selfRoot: BasePart? = nil
local random = Random.new()
-- Reused every frame for one BulkMoveTo of every coin.
local moveParts: { BasePart } = table.create(MAX_COINS)
local moveCFrames: { CFrame } = table.create(MAX_COINS)
local moveCoins: { TCoin } = table.create(MAX_COINS)
-- Reused per kill: who lands when, shuffled apart from where it was thrown.
local hangOrder: { number } = table.create(COINS_PER_KILL)
-- The jackpot's burst (jackpotBurst) in each look it was asked for, built on the first.
type TJackpotLook = { Color: Color3, Scale: number }
type TJackpotKit = { Anchor: Attachment, Emitters: { ParticleEmitter } }
local jackpotKits: { [TJackpotLook]: TJackpotKit } = {}
-- The bursts, run at the match's scale; the flying coins' wakes follow its steps (update).
local bursts = scaledEmitters.New()
-- The match's clock as the packs' showers fly on it, so each lands on the beat of the burst on its buyer (goldFx,
-- on the same clock). A boss's Gems fly on it too.
local showerClock = 0
-- The boss Gems' groups still flying and the Gems still to be thrown, and when one last knocked on the floor.
local scatterGroups: { TScatterGroup } = {}
local scatterBirths: { TScatterBirth } = {}
local knockedAt = 0
-- The poured coins still to be thrown, and the Gold held back (Hold) for coins not thrown yet.
local pourBirths: { TPourBirth } = {}
local heldGold = 0

-- Kill coins in the air now (the debug readout's).
function CoinsController.InAir(): number
	return #coins
end

lootPieces.Warm()
-- A coin is a millisecond to make on a phone: more are stocked one a frame (stockCoins), and one short in a burst of kills
-- makes the least it can.
local COINS_AT_ONCE, COINS_SHORT = 16, 2
local coinPool =
	ObjectPooler.new(lootPieces.Template(false), COINS_AT_ONCE, COINS_SHORT, ObjectPooler.ReturnCF, TemporalFolder)
local coinsStocked = COINS_AT_ONCE
local gemPool = ObjectPooler.new(lootPieces.Template(true), 8, COINS_SHORT, ObjectPooler.ReturnCF, TemporalFolder)
-- `sequence` (an emitter's Size) `scale` times over.
local function scaledSize(sequence: NumberSequence, scale: number): NumberSequence
	local keys = sequence.Keypoints
	local scaled = table.create(#keys)
	for i, key in keys do
		scaled[i] = NumberSequenceKeypoint.new(key.Time, key.Value * scale, key.Envelope * scale)
	end

	return NumberSequence.new(scaled)
end

-- A boss's Gems are the flown Gem BIG times over, trails and glints too: scaled once on a template of their own, as
-- lootPieces scales its own (a MeshPart.Size write rebuilds its geometry), and pooled apart.
local bigGemTemplate = lootPieces.Template(true):Clone()
bigGemTemplate.Size *= BossGems.BIG
for _, child in bigGemTemplate:GetChildren() do
	if child:IsA("Attachment") then
		child.Position *= BossGems.BIG
	elseif child:IsA("ParticleEmitter") then
		child.Size = scaledSize(child.Size, BossGems.BIG)
	end
end
local bigGemPool = ObjectPooler.new(bigGemTemplate, 16, 8, ObjectPooler.ReturnCF, TemporalFolder)
-- How near the eye each starts to fade (nearView).
local COIN_REACH = nearView.Reach(lootPieces.Template(false).Size.Magnitude)
local GEM_REACH = nearView.Reach(lootPieces.Template(true).Size.Magnitude)
local BIG_GEM_REACH = nearView.Reach(bigGemTemplate.Size.Magnitude)
-- A lying boss's Gem's middle stands this far over the floor (it stands table up).
local GEM_HALF_HEIGHT = bigGemTemplate.Size.Y / 2

-- One world-space anchor for the kill bursts: moved to the spot, emitted, moved on. Emitted particles stay where
-- they were born, so a frame can fire it at many places.
local burstAnchor = burstHost.New("CoinBursts")

local streaks = lootPieces.NewEmitter(Sprites.STREAK)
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

local flash = lootPieces.NewEmitter(Sprites.FLARE)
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

-- The boss Gems' streaks and flash, the coins' in the Gem's blue, and the sparkle as the last lands in the player.
local gemStreaks = streaks:Clone()
gemStreaks.Color = ColorSequence.new(Colors.GEM_LIGHT, Colors.GEM_GLOW)
gemStreaks.LightEmission = 0.5
gemStreaks.Speed = NumberRange.new(22, 40)
gemStreaks.Parent = burstAnchor
local gemFlash = flash:Clone()
gemFlash.Color = ColorSequence.new(Colors.WHITE, Colors.GEM_GLOW)
gemFlash.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 2.5),
	NumberSequenceKeypoint.new(0.25, 6),
	NumberSequenceKeypoint.new(1, 0),
})
gemFlash.Parent = burstAnchor
local gemSparkles = lootPieces.NewEmitter(Sprites.FLARE)
gemSparkles.Color = ColorSequence.new(Colors.WHITE, Colors.GEM_GLOW)
gemSparkles.LightEmission = 0.6
gemSparkles.Lifetime = NumberRange.new(0.3, 0.6)
gemSparkles.Speed = NumberRange.new(5, 13)
gemSparkles.Drag = 5
gemSparkles.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1.1),
	NumberSequenceKeypoint.new(1, 0),
})
gemSparkles.Transparency = NumberSequence.new(0, 1)
gemSparkles.Parent = burstAnchor
scaledEmitters.Add(bursts, gemStreaks)
scaledEmitters.Add(bursts, gemFlash)
scaledEmitters.Add(bursts, gemSparkles)

local function setTrails(coin: TCoin, isEnabled: boolean)
	for _, trail in coin.Trails do
		trail.Enabled = isEnabled
	end
end

-- A coin at `at` carrying `value` Gold, for its caller to give a Flight or a Shower; nil at the cap, when its Gold
-- is never held back and the counter takes it at once.
local function newCoin(at: Vector3, value: number, isGem: boolean?, target: BasePart?, isBig: boolean?): TCoin?
	if #coins >= math.round(MAX_COINS * GraphicsQualityController.Scale()) then return nil end

	local part = if isBig then bigGemPool:Get() elseif isGem then gemPool:Get() else coinPool:Get()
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
		IsBig = isBig == true,
		Target = target,
		Side = if math.abs(across) > 0.5 then math.sign(across) elseif random:NextNumber() < 0.5 then 1 else -1,
		Turn = random:NextNumber(0, TAU),
		Rotation = CFrame.identity,
		Scatter = nil,
		Group = nil,
		ReleaseAt = math.huge,
		HasLanded = false,
		IsLying = false,
		Reach = if isBig then BIG_GEM_REACH elseif isGem then GEM_REACH else COIN_REACH,
		Faded = 0,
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
	retired[#retired + 1] = {
		Part = coin.Part,
		IsGem = coin.IsGem,
		IsBig = coin.IsBig,
		Faded = coin.Faded,
		ReturnAt = now + lootPieces.RETIRE_SECONDS,
	}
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
		if entry.Faded > 0 then nearView.Write(entry.Part, 0) end
		if entry.IsBig then
			bigGemPool:Return(entry.Part)
		elseif entry.IsGem then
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
	heldGold = 0
	table.clear(scatterGroups)
	table.clear(scatterBirths)
	table.clear(pourBirths)
end

-- The boss Gems due on the match's clock thrown; one past the cap is never thrown.
local function bearScatter()
	for i = #scatterBirths, 1, -1 do
		local birth = scatterBirths[i]
		if showerClock < birth.At then continue end
		scatterBirths[i] = scatterBirths[#scatterBirths]
		scatterBirths[#scatterBirths] = nil
		local group = birth.Group
		group.Unborn -= 1
		local coin = newCoin(birth.Scatter.From, 0, true, nil, true)
		if not coin then continue end
		coin.Scatter = birth.Scatter
		coin.Born = showerClock
		coin.Group = group
		group.Coins[#group.Coins + 1] = coin
		group.Left += 1
	end
end

-- The poured coins due on the match's clock thrown, each taking its Gold from what was held for it; one past the cap
-- is counted in at once.
local function bearPour()
	for i = #pourBirths, 1, -1 do
		local birth = pourBirths[i]
		if showerClock < birth.At then continue end
		pourBirths[i] = pourBirths[#pourBirths]
		pourBirths[#pourBirths] = nil
		CoinsController.Release(birth.Value)
		local target = birth.Target
		if target and not target.Parent then continue end
		local coin = newCoin(birth.From, birth.Value, false, target)
		if coin then coin.Flight = CoinFlight.New(birth.From, birth.Velocity, birth.Hang) end
	end
end

-- A group whose pull has come: those still lying (or still falling) taken nearest the player first, on gaps that close.
local function rankScatter(group: TScatterGroup, target: Vector3)
	group.IsRanked = true
	local waiting: { TCoin } = {}
	local distances: { [TCoin]: number } = {}
	for _, coin in group.Coins do
		local scatter = coin.Scatter
		if not scatter then continue end
		waiting[#waiting + 1] = coin
		distances[coin] = Vector3.new(scatter.Rest.X - target.X, 0, scatter.Rest.Z - target.Z).Magnitude
	end
	table.sort(waiting, function(a, b)
		return distances[a] < distances[b]
	end)

	local count = #waiting
	for rank, coin in waiting do
		local order = if count > 1 then (rank - 1) / (count - 1) else 0
		coin.ReleaseAt = group.PullAt + BossGems.PULL_SPREAD * order ^ BossGems.PULL_GAPS
	end
end

-- A lying Gem let go: a hop off the floor, then the kill coins' magnet, its tumble starting from how it stood.
local function releaseScatter(coin: TCoin, at: Vector3)
	coin.Scatter = nil
	local side = BossGems.HOP_SIDE
	coin.Flight = CoinFlight.New(
		at,
		Vector3.new(random:NextNumber(-side, side), BossGems.HOP_UP, random:NextNumber(-side, side)),
		BossGems.HOP_HANG
	)
	coin.Rotation = CFrame.Angles(0, coin.Turn, 0)
	coin.Turn = 0
	for _, trail in coin.Trails do
		trail:Clear()
	end
	setTrails(coin, true)
end

-- A boss Gem landing in the player at `at`: the last of its group sparkles on the body.
local function scatterLanded(group: TScatterGroup, at: Vector3)
	group.Left -= 1
	if group.Left > 0 or group.Unborn > 0 then return end
	burstHost.PlaceAt(burstAnchor, at)
	fxBudget.Emit(gemSparkles, BossGems.FINISH_SPARKLES, at)
	fxBudget.Emit(gemFlash, BossGems.FINISH_FLASHES, at)
end

-- Where a boss Gem is this frame, `age` into its throw, and how it is turned: tumbling while thrown, standing up over
-- its bounces, then turning upright and bobbing. Knocks on the floor as it first touches it.
local function scatterFrame(coin: TCoin, scatter: CoinFlight.TScatter, age: number, dt: number): (CFrame, Vector3)
	local at = CoinFlight.ScatterAt(scatter, age)
	if age < scatter.LandAt then
		coin.Turn += Spin.GEM * BossGems.AIR_SPIN * dt
		local turn = coin.Turn
		return CFrame.new(at) * CFrame.Angles(turn, turn * 0.7, turn * 0.4), at
	end

	if not coin.HasLanded then
		coin.HasLanded = true
		local turn = coin.Turn
		coin.Rotation = CFrame.Angles(turn, turn * 0.7, turn * 0.4)
		coin.Turn = 0
		local now = os.clock()
		if now - knockedAt >= BossGems.KNOCK_GAP then
			knockedAt = now
			lootPieces.Knock(true, at, BossGems.KNOCK_VOLUME)
		end
	end
	coin.Turn += BossGems.REST_SPIN * dt
	local upright = CFrame.Angles(0, coin.Turn, 0)
	if age < scatter.RestAt then
		local settled = (age - scatter.LandAt) / (scatter.RestAt - scatter.LandAt)
		return CFrame.new(at) * coin.Rotation:Lerp(upright, 1 - (1 - settled) * (1 - settled)), at
	end

	-- Lying still its trails would draw a ribbon round itself as it turns.
	if not coin.IsLying then
		coin.IsLying = true
		setTrails(coin, false)
	end
	local bob = math.sin((age - scatter.RestAt) * BossGems.BOB_RATE) * BossGems.BOB_STUDS

	return CFrame.new(at + Vector3.new(0, bob, 0)) * upright, at
end

-- The first `count` of the coins moved this frame faded by how close they are to the eye.
local function fadeNear(count: number)
	local eye = nearView.Eye()
	for i = 1, count do
		local coin = moveCoins[i]
		local reach = coin.Reach
		local toEye = moveCFrames[i].Position - eye
		local away = toEye:Dot(toEye)
		if away < reach * reach or coin.Faded > 0 then
			coin.Faded = nearView.Fade(coin.Part, coin.Faded, math.sqrt(away), reach)
		end
	end
end

-- Every coin flies on the match's clock and holds where it is while it is stopped, a bought pack's shower too.
-- As many as may be in the air at once, from the client's start on: made as they were first short, a wave's death was
-- 30 ms of one frame.
local function stockCoins()
	if coinsStocked >= math.round(MAX_COINS * GraphicsQualityController.Scale()) then return end
	coinsStocked += 1
	coinPool:Repoblate(1)
end

local function update(frameDt: number)
	stockCoins()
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
	if #scatterBirths > 0 then bearScatter() end
	if #pourBirths > 0 then bearPour() end
	-- Held back with the flights switched off, it is in at once.
	if heldGold > 0 and not rewardFlights.IsShown then landAll(now) end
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

	-- A group is done once nothing of it is left to throw or to land (its Gems refused by the cap included).
	for i = #scatterGroups, 1, -1 do
		local group = scatterGroups[i]
		if group.Left == 0 and group.Unborn == 0 then
			scatterGroups[i] = scatterGroups[#scatterGroups]
			scatterGroups[#scatterGroups] = nil
		elseif not group.IsRanked and showerClock >= group.PullAt then
			rankScatter(group, target)
		end
	end

	table.clear(moveParts)
	table.clear(moveCFrames)
	table.clear(moveCoins)
	for i = #coins, 1, -1 do
		local coin = coins[i]
		local scatter = coin.Scatter
		if scatter then
			local age = showerClock - coin.Born
			local cframe, at = scatterFrame(coin, scatter, age, dt)
			if age >= scatter.LandAt + BossGems.MIN_LYING then
				local isNear = Vector3.new(at.X - target.X, 0, at.Z - target.Z).Magnitude < BossGems.NEAR_STUDS
				if isNear or showerClock >= coin.ReleaseAt then releaseScatter(coin, at) end
			end
			moved += 1
			moveParts[moved] = coin.Part
			moveCoins[moved] = coin
			moveCFrames[moved] = cframe
			continue
		end

		local shower = coin.Shower
		if shower then
			local age = showerClock - coin.Born
			if age >= shower.LandAt then
				arrived += 1
				retireCoin(i, now)
				continue
			end

			coin.Turn += Spin.FLIP * (if age < shower.HangAt then 1 else SHOWER_SPIN) * dt
			moved += 1
			moveParts[moved] = coin.Part
			moveCoins[moved] = coin
			moveCFrames[moved] = CFrame.new(target + showerAt(shower, age))
				* CFrame.Angles(0, coin.Turn, Spin.TILT)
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
			local group = coin.Group
			if group then scatterLanded(group, target) end
			retireCoin(i, now)
			continue
		end

		local cframe: CFrame
		if coin.IsGem then
			-- A gem tumbles on every axis the whole way, faster as it is pulled.
			coin.Turn += (Spin.GEM + flight.Velocity.Magnitude * Spin.TUMBLE_PER_STUD) * dt
			local turn = coin.Turn
			-- From how it was turned before the throw: upright, for a boss's Gem let off the floor.
			cframe = CFrame.new(flight.Position) * CFrame.Angles(turn, turn * 0.7, turn * 0.4) * coin.Rotation
		elseif not flight.IsPulling then
			-- The pop: flipped edge-on and back like a tossed coin.
			coin.Turn += Spin.FLIP * dt
			cframe = CFrame.new(flight.Position) * CFrame.Angles(0, coin.Turn, Spin.TILT) * STAND
		else
			-- The pull starts turned as the pop left it, so the hand-over has no jump.
			if not wasPulling then
				coin.Rotation = CFrame.Angles(0, coin.Turn, Spin.TILT) * STAND
				coin.Turn = 0
			end
			coin.Turn += (Spin.TUMBLE + flight.Velocity.Magnitude * Spin.TUMBLE_PER_STUD) * dt
			local turn = coin.Turn
			cframe = CFrame.new(flight.Position) * CFrame.Angles(turn, turn * 0.7, 0) * coin.Rotation
		end

		moved += 1
		moveParts[moved] = coin.Part
		moveCoins[moved] = coin
		moveCFrames[moved] = cframe
	end

	if moved > 0 then
		Workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
		fadeNear(moved)
	end

	if gemsArrived > 0 then lootPieces.Landed(true, target) end
	if gemsArrived + arrived > 0 then animalBox.Cue(LocalPlayer.Character, "Coin") end
	if arrived == 0 then return end
	lootPieces.Landed(false, target)
end

-- The jackpot's flash and fountain: EnemyFx's Overkill layers (Jackpot.LAYERS) copied once a look, in its colour and
-- its Scale times as many. Nothing when the templates are not in the place.
local function jackpotBurst(at: Vector3, look: TJackpotLook)
	local found = jackpotKits[look]
	if not found then
		local effects = ReplicatedStorage:FindFirstChild("Effects")
		local kit = if effects then effects:FindFirstChild("EnemyFx") else nil
		local template = if kit then kit:FindFirstChild("Overkill") else nil
		if not template then return end
		local anchor = Instance.new("Attachment")
		anchor.Name = "JackpotBurst"
		local emitters = {}
		for _, child in template:GetChildren() do
			if not child:IsA("ParticleEmitter") or not Jackpot.LAYERS[child.Name] then continue end
			local emitter = child:Clone()
			emitter.Size = scaledSize(emitter.Size, Jackpot.SCALE)
			emitter.Color = ColorSequence.new(look.Color)
			scaledEmitters.Add(bursts, emitter)
			emitter.Parent = anchor
			emitters[#emitters + 1] = emitter
		end
		burstHost.Adopt(anchor)
		found = { Anchor = anchor, Emitters = emitters }
		jackpotKits[look] = found
	end

	local kit = found :: TJackpotKit
	burstHost.PlaceAt(kit.Anchor, at)
	for _, emitter in kit.Emitters do
		fxBudget.Emit(emitter, math.round(Jackpot.LAYERS[emitter.Name] * look.Scale), at)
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

local JACKPOT_LOOK: TJackpotLook = table.freeze({ Color = Jackpot.GOLD, Scale = 1 })
local BOSS_GEMS_LOOK: TJackpotLook = table.freeze({ Color = Colors.GEM_GLOW, Scale = BossGems.BURST_LAYERS })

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
	local most = if burst == KILL_BURST
		then math.max(math.round(COINS_PER_KILL * GraphicsQualityController.Scale()), 1)
		else burst.MaxCount
	local count = math.clamp(amount, 1, most)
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
	burstHost.PlaceAt(burstAnchor, at)
	fxBudget.Emit(streaks, Effects.POP_STREAKS, at)
	fxBudget.Emit(flash, Effects.POP_FLASHES, at)
end

-- `amount` Gold the server is about to credit to the player, held back from the HUD now for the coins a Pour throws
-- later: the counter never shows it before they land. Nothing with the flights off.
function CoinsController.Hold(amount: number)
	if amount <= 0 or not rewardFlights.IsShown then return end
	heldGold += amount
	CoinsController.PendingGold += amount
end

-- Held Gold no Pour will carry (what poured it went first) let go: the counter takes it at once.
function CoinsController.Release(amount: number)
	local freed = math.min(amount, heldGold)
	heldGold -= freed
	CoinsController.PendingGold -= freed
end

-- `amount` Gold poured out of `mouth` along `out` (flat), one coin after another over `seconds`, into `taker` (nil:
-- the player). The player's own was held back first (Hold): each coin takes its share of that as it is thrown and is
-- counted as it lands; a teammate's is a picture only.
function CoinsController.Pour(mouth: Vector3, out: Vector3, amount: number, seconds: number, taker: Player?)
	if not rewardFlights.IsShown then
		if not taker or taker == LocalPlayer then CoinsController.Release(amount) end
		return
	end
	local target: BasePart? = nil
	if taker and taker ~= LocalPlayer then
		local entity = getCharacterEntityFromPlayer(taker)
		target = if entity then World:get(entity, Components.HumanoidRootPart) else nil
		if not target then return end
	end
	local way = Vector3.new(out.X, 0, out.Z)
	way = if way.Magnitude > 1e-3 then way.Unit else Vector3.xAxis
	local side = way:Cross(Vector3.yAxis)
	local count = math.clamp(amount, 1, math.max(math.round(Pour.COINS * GraphicsQualityController.Scale()), 3))
	local isCounted = target == nil
	local share = if isCounted then amount // count else 0
	local remainder = if isCounted then amount - share * count else 0

	for i = 1, count do
		local value = share + (if i <= remainder then 1 else 0)
		local lean = random:NextNumber(-Pour.SPREAD, Pour.SPREAD)
		local speed = random:NextNumber(Pour.OUT.Min, Pour.OUT.Max)
		table.insert(pourBirths, {
			At = showerClock + seconds * (i - 1) / math.max(count - 1, 1),
			From = mouth + side * random:NextNumber(-0.25, 0.25),
			Velocity = (way + side * lean).Unit * speed + Vector3.yAxis * random:NextNumber(Pour.UP.Min, Pour.UP.Max),
			Hang = Pour.HANG + Pour.HANG_STEP * (i - 1) + random:NextNumber(-1, 1) * Pop.HANG_JITTER,
			Value = value,
			Target = target,
		})
	end
	burstHost.PlaceAt(burstAnchor, mouth)
	fxBudget.Emit(streaks, Effects.POP_STREAKS, mouth)
	fxBudget.Emit(flash, Effects.POP_FLASHES, mouth)
end

-- A boss's Gems (Economy.BossGems): `amount`, already credited, burst out of its `chest` all round under a blue flash,
-- each falling onto the floor where it lands (found as it is thrown), bouncing and lying there, until the pull takes
-- them nearest first or the player walks over them.
local function scatterGems(chest: Vector3, amount: number)
	if not selfRoot or not rewardFlights.IsShown then return end
	local most = math.max(math.round(BossGems.GEMS * GraphicsQualityController.Scale()), BossGems.MIN)
	local count = math.clamp(amount, 1, most)
	local look = Vector3.new(0, BossGems.FLOOR_LOOK_UP, 0)
	local search = BossGems.FLOOR_LOOK_UP + BossGems.FLOOR_SEARCH
	local under = floorMap.Under(chest + look, search)
	local feet = if under then under.Y else chest.Y - BossGems.FLOOR_LOOK_UP
	local group: TScatterGroup = {
		PullAt = showerClock + BossGems.PULL_AT,
		IsRanked = false,
		Coins = table.create(count),
		Unborn = count,
		Left = 0,
	}
	local turn = random:NextNumber(0, TAU)
	local tune = CoinFlight.Scatter

	for i = 1, count do
		-- Evenly round and then jittered, out to an even spread over the ring rather than bunched at its middle.
		local angle = turn + (i + random:NextNumber(-0.45, 0.45)) / count * TAU
		local out = tune.OUT_MIN + (tune.OUT_MAX - tune.OUT_MIN) * math.sqrt(random:NextNumber())
		local velocity =
			Vector3.new(math.cos(angle) * out, random:NextNumber(tune.UP_MIN, tune.UP_MAX), math.sin(angle) * out)
		-- Where it would come down on the boss's own floor, and the floor found there.
		local guess = CoinFlight.NewScatter(chest, velocity, feet + GEM_HALF_HEIGHT)
		local spot = Vector3.new(guess.Rest.X, chest.Y, guess.Rest.Z)
		local floor = floorMap.Under(spot + look, search)
		local scatter = if floor then CoinFlight.NewScatter(chest, velocity, floor.Y + GEM_HALF_HEIGHT) else guess
		local delay = if i <= count * BossGems.FIRST_SHARE then 0 else random:NextNumber(0, BossGems.POUR_SECONDS)
		scatterBirths[#scatterBirths + 1] = { At = showerClock + delay, Scatter = scatter, Group = group }
	end
	scatterGroups[#scatterGroups + 1] = group

	burstHost.PlaceAt(burstAnchor, chest)
	fxBudget.Emit(gemStreaks, BossGems.BURST_STREAKS, chest)
	fxBudget.Emit(gemFlash, BossGems.BURST_FLASHES, chest)
	jackpotBurst(chest, BOSS_GEMS_LOOK)
end

MatchController.OnCoins:Connect(function(position: Vector3, amount: number, isJackpot: boolean)
	if not rewardFlights.IsShown then return end
	throwBurst(position, amount, if isJackpot then JACKPOT_BURST else KILL_BURST)
	local at = position + Pop.LIFT
	burstHost.PlaceAt(burstAnchor, at)
	fxBudget.Emit(streaks, Effects.POP_STREAKS, at)
	fxBudget.Emit(flash, Effects.POP_FLASHES, at)
	if isJackpot then jackpotBurst(at, JACKPOT_LOOK) end
end)

-- A run starting over: the last one's coins and Gems are its own, and frozen by the results' hold they would hang in
-- the air through the arrival and then fly into the new body. Their Gold went with that run.
MatchController.OnMatchStarted:Connect(function()
	landAll(os.clock())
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

-- Heard and counted whatever the flights' setting: only the Gems' flight is a picture that can be switched off.
ServerNetworkEconomy.BossGems.On(function(chest: Vector3, amount: number)
	SoundsCore.PlayWorldNamed(BossGems.SOUNDS, BossGems.SOUND, chest)
	DamageNumbersController.ShowGems(chest, amount)
	scatterGems(chest, amount)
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
