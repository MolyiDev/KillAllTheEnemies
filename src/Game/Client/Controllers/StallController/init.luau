-- The trader robot's stall at the rest after a boss (StallService, StallCore; PlanMonetization.md section 8), as this
-- player sees it, on the robot's and the chest's own clips (Robot, ChestShow, Animations.md 65 and 66), set up once
-- what it draws is in (warmStall). GOOBER comes down out of the sky on its thruster, bows, conducts its stands up out
-- of the floor one by one, then draws every good out of its jacket and sets it on its pad (the dice flicked up off its
-- thumb, the cards and abilities thrown to the side stands), its plate standing up with its name and its price over it;
-- (four potions tossed off its palms onto the round table between them, free, one a player a stall: DRINK), then the
-- Mythic Chest bursts up out of its hole behind it (where paid random items are allowed). One BUY prompt
-- glides to the good under the crosshair, the good's price on its plate and its tip over it: held, it buys, refused
-- here on its plate, with a word, a shake and GOOBER's shrug (and the HUD's Gold packs beckoning) when the Gold is
-- short; one its player holds the most of stands grey, MAX for its price (Goods.SetDimmed), refused the same way;
-- bought, a vase opens
-- and what is in it flies to its buyer (a relic's copy as it is), and GOOBER snaps a fresh one in while stock is left, or
-- tips its cap. The dice: GOOBER
-- sweeps the counter clear and deals a new one. Stepping into the shredder's ring with relics opens the squad screen,
-- its DROP reading SELL; a relic sold is thrown into its hopper as GOOBER flinches, chewed down into the rollers
-- (Shred), then its Gold pours out of the chute as the machine kicks. A trail on the floor leads a player to the stall
-- until they get there. What is bought is the server's: this only asks.
local ContentProvider = game:GetService("ContentProvider")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local AbilityController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController)
local DamageNumbersController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DamageNumbersController)
local PromptController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.PromptController)
local CoinsController = require(script.Parent.CoinsController)
local HudController = require(script.Parent.HudController)
local MatchController = require(script.Parent.MatchController)
local MutationController = require(script.Parent.MutationController)
local RelicsController = require(script.Parent.RelicsController)
local ChestShow = require(script.ChestShow)
local Clips = require(script.Clips)
local Cave = require(script.Cave)
local Cues = require(script.Cues)
local Drink = require(script.Drink)
local Goods = require(script.Goods)
local Pieces = require(script.Pieces)
local Rig = require(script.Rig)
local Robot = require(script.Robot)
local Shred = require(script.Shred)
local Vases = require(script.Vases)
local bore = require(script.Parent.Parent.Utils.bore)
local chestHoleFx = require(script.Parent.Parent.Utils.chestHoleFx)
local clearWords = require(script.Parent.Parent.Utils.clearWords)
local meteorFx = require(script.Parent.Parent.Utils.meteorFx)
local nearTip = require(script.Parent.Parent.Utils.nearTip)
local podGuide = require(script.Parent.Parent.Utils.podGuide)
local relicShow = require(script.Parent.Parent.Utils.relicShow)
local upgradeFx = require(script.Parent.Parent.Utils.upgradeFx)
local upgradePodFx = require(script.Parent.Parent.Utils.upgradePodFx)
local cannotAfford = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.cannotAfford)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local fxLater = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxLater)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local GooberFace = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GooberFace)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiComponents = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local WorldPrompt = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldPrompt)
local WorldWords = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldWords)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local RunProductsCore = require(ReplicatedStorage.GlobalShared.Core.RunProductsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local UpgradesCore = require(ReplicatedStorage.GlobalShared.Core.UpgradesCore)
local StallCore = require(ReplicatedStorage.Shared.Core.StallCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TData = require(ReplicatedStorage.Types.TData)

local LocalPlayer = Players.LocalPlayer
local ServerNetworkStall = NetworkMeta.Server.Stall
local ClientNetworkStall = NetworkMeta.Client.Stall
local EStands = StallCore.EStands
local EPieces = StallCore.EPieces
local StallTune = StallCore.Tune
local Layout = StallCore.Layout
local Palette = Theme.Palette
local UP = Vector3.yAxis
local EVENTS = "Events"
local ROBOT_CLIPS = Clips.Robot

local Tune = table.freeze({
	-- A good bought with stock left while GOOBER is busy: a fresh one dropped onto its pad this long after.
	RESTOCK = 0.9,
	-- The die's tumble as GOOBER sweeps the counter: TUMBLE seconds, HOP studs up, TURNS whole turns.
	TUMBLE = 0.6,
	HOP = 1.6,
	TURNS = 2,
	-- The side stands' goods thrown from the hand: each THROW + THROW_STEP a place along the fan, THROW_GAP after the
	-- one before, along an arc THROW_ARC high, turning over once; the die flicked up THROW_DIE high, three turns.
	THROW = 0.5,
	THROW_STEP = 0.07,
	THROW_GAP = 0.04,
	THROW_ARC = 3.5,
	DIE_ARC = 4.5,
	-- The counter swept: each relic knocked off SWEEP_SPEED + SWEEP_STEP a pad from the middle studs a second to its
	-- side, SWEEP_UP up and SWEEP_OUT toward the shoppers, SWEEP_GAP a pad later than the one nearer the middle.
	SWEEP_SPEED = 16,
	SWEEP_STEP = 2,
	SWEEP_UP = 9,
	SWEEP_OUT = 4,
	SWEEP_GAP = 0.06,
	-- Seconds between two new relics made after it.
	MAKE_GAP = 0.05,
	-- A copy flying to its buyer: FLY seconds along an arc ARC studs high.
	FLY = 0.55,
	ARC = 4,
	-- A new Mythic Chest comes up out of the hole AGAIN seconds after a bought one dived home, the first once the stall
	-- is stocked; each after its hole has rumbled CHEST_AFTER seconds.
	AGAIN = 4,
	CHEST_AFTER = 0.9,
	-- The face's "thinking" while a buy is asked is let go after this long if no answer moves it.
	MOOD_SECONDS = 1.6,
	-- Its price over the chest: letters CHEST_TEXT px (a map chest's are 34) in a CHEST_TAG_SIZE box their slams draw
	-- out of, its foot CHEST_TAG_UP plus CHEST_TAG_OVER over the chest's pivot (it hovers about 10 tall with its wings;
	-- over GOOBER's head, who stands before it, seen from the shop), both along the camera's up so it stays over the
	-- chest off the middle of the screen, shown within CHEST_TAG_NEAR studs.
	CHEST_TEXT = 50,
	CHEST_TAG_SIZE = Vector2.new(300, 90),
	CHEST_TAG_UP = 11,
	CHEST_TAG_OVER = 2.5,
	CHEST_TAG_NEAR = 70,
	-- The chest's prompt stands at its hole's middle this high over the floor (a body's root height, as its reach is
	-- flat: StallCore's CHEST_REACH), and its plate just under the box: the box's middle CHEST_MIDDLE over its pivot,
	-- its foot CHEST_FOOT (its clips fly it 2.7 over its place; its wings hang far under it, and a plate under them
	-- stood on the floor).
	CHEST_PROMPT_UP = 3,
	CHEST_MIDDLE = 4.4,
	CHEST_FOOT = 2.6,
	-- The BUY prompt goes to the good the crosshair is nearest (its angle off the camera's look, degrees), of those within
	-- StallCore's REACH of the body, or its LOOK_REACH for one within LOOK degrees of the crosshair; each stud from the body
	-- counts BODY_WEIGHT degrees. The good it is on is let go only for one STICK degrees better, and keeps it STICK degrees
	-- and STICK_STUDS past those edges, so it never flickers there. Its anchor glides at GLIDE (a share of the way a second,
	-- as 1 - exp(-GLIDE dt)), and its reach is GLIDE_ROOM more, as the anchor may still be on its way.
	BODY_WEIGHT = 1,
	LOOK = 12,
	STICK = 4,
	STICK_STUDS = 0.6,
	GLIDE = 16,
	GLIDE_ROOM = 3,
	-- The prices stand a size in the world, as Survive a Million Monkeys' do (nearer, bigger): letters PRICE_STUDS tall,
	-- drawn at least PRICE_LEAST and at most PRICE_MOST of their px size, in PRICE_STEP steps. A price whose box would
	-- cover a nearer one's on the screen or go under the HUD (CROWD_ROOM px of it, its letters' height LINE of their
	-- size) is put away, and comes back only clear of both by CROWD_CLEAR px and CROWD_HOLD seconds after it went.
	PRICE_STUDS = 0.8,
	PRICE_LEAST = 0.45,
	PRICE_MOST = 1.3,
	PRICE_STEP = 0.05,
	CROWD_ROOM = 4,
	CROWD_CLEAR = 10,
	CROWD_HOLD = 0.35,
	LINE = 1.2,
	-- A price this player cannot pay, and a good sold out, are drawn this grey.
	SHORT = Color3.fromRGB(150, 150, 160),
	-- A purchase whose close is never heard (the server turned the ask down) is taken to be over after this long.
	ASK_SECONDS = 20,
	-- GOOBER welcomes a player the first time they come within WELCOME_NEAR studs of the counter's front once it is
	-- stocked; a fidget welcomes them again while they stand within it.
	WELCOME_NEAR = 16,
	-- The trail on the floor to the stall: to COUNTER_OUT in front of the counter, poured in once the player is within
	-- REACHED of that point; gold, its light PALE.
	COUNTER_OUT = 3,
	REACHED = 12,
	PALE = Color3.fromRGB(255, 236, 170),
	-- The view punched as GOOBER stops over the floor, for a camera within NEAR studs of it.
	NEAR = 40,
	-- GOOBER comes once the stall's models, clips and face are in (warmStall), or WARM_WAIT seconds after the rest
	-- opened whatever is still coming.
	WARM_WAIT = 8,
	-- Building it all in one frame (3,600 instances, most of them the lettered names and prices) froze a phone for
	-- 655 ms: a good a frame, or as many as fit in BUILD_SLICE seconds.
	BUILD_SLICE = 0.004,
	-- The Mythic Chest's pop throws its Gold and its Gems up out of its mouth in fountains of CHEST_COINS and
	-- CHEST_GEMS pieces, their numbers over it NUMBERS_UP studs.
	CHEST_COINS = 30,
	-- What an opened bottle wears is kept drawn this far under the potion table's foot, below the floor.
	KEPT_UNDER = 3,
	-- The shredder comes up this long after the potion table, both on GOOBER's two-handed push.
	SHREDDER_AFTER = 0.16,
	CHEST_GEMS = 24,
	NUMBERS_UP = 3,
})

-- Each open palm's middle on its Hand part: its up out of the skin (the palms face the body at rest), its look down the
-- fingers.
local PALMS: { [string]: CFrame } = table.freeze({
	L = CFrame.fromMatrix(Vector3.new(0.55, -0.3845, 0.23), Vector3.zAxis, Vector3.xAxis, Vector3.yAxis),
	R = CFrame.fromMatrix(Vector3.new(-0.55, -0.3845, 0.23), -Vector3.zAxis, -Vector3.xAxis, Vector3.yAxis),
})

local StallController = {}

-- A copy of a good flying to its buyer: an orb in its colour, or a relic sold flying into the hopper.
type TFlight = {
	Orb: upgradePodFx.TOrb?,
	Body: BasePart?,
	From: Vector3,
	To: () -> Vector3?,
	Start: number,
	Seconds: number,
	Color: Color3,
	Rarity: number,
	Land: (() -> ())?,
	-- Its Body is handed on as it lands (Land takes it), never destroyed then.
	KeepsBody: boolean?,
}

-- A relic being chewed, and the Gold it pours once it is gone (held back from this player's counter when theirs).
type TSale = { Shred: Shred.TShred, Seller: Player, Gold: number }

-- The stall standing for this player now (nil while packed): its pieces, its goods by stand and pad, when it came and
-- began to leave, what the server said of it.
local pieces: Pieces.TPieces? = nil
local robotShow: Robot.TShow? = nil
local chestShow: ChestShow.TShow? = nil
local goods: { [number]: Goods.TGood } = {}
-- Goods gone from their pads but still dropping out, and goods the dice made stale (no longer this player's to buy)
-- still standing until GOOBER sweeps them off.
local leaving: { Goods.TGood } = {}
local stale: { [Goods.TGood]: true } = {}
local flights: { TFlight } = {}
local sales: { TSale } = {}
local shredKit: Shred.TKit? = nil
local calls: fxLater.TCalls = {}
local leftAt: number? = nil
local round = 1
local relics: { TData.TRelic } = {}
local cards: { { Id: number, Rarity: number } } = {}
local abilities: { TData.TAbility } = {}
local potions: { TData.TPotion } = {}
local bought: { number } = {}
local rolls = 0
local isDiceOffered = false
local isChestOffered = false
local isStocked = false
local hasWelcomed = false
local face: GooberFace.TFace? = nil
local moodUntil = 0
local tumbleAt = -math.huge
local chestAgainAt: number? = nil
local chestTag: { Anchor: BasePart, Gui: BillboardGui, Words: WorldWords.TWords, IsShown: boolean }? = nil
local chestPrompt: ProximityPrompt? = nil
local chestSpot: BasePart? = nil
local guide: podGuide.TGuide? = nil
local hasReached = false
local isInRing = false
-- Each pad's light as last written (keyOf), lit while a good stands on it.
local litPads: { [number]: boolean } = {}
-- The chest's purchase is open (since, os.clock): its prompt is off until it closes.
local isAsking = false
local askedAt = 0
local selfRoot: BasePart? = nil
-- The stall's one BUY prompt (ROLL on the dice), on an anchor gliding to the good it is on (`buyGood`); whether Roblox
-- shows it, and the chest's.
local buyPrompt: ProximityPrompt? = nil
local buySpot: BasePart? = nil
local buyGood: Goods.TGood? = nil
local isBuyShown = false
-- What the BUY prompt and its anchor were last written: whether it is on, where the anchor stands, the price on its
-- plate and whether this player could pay it (nothing is written again until one changes).
local buyShown = { IsOn = false, At = Vector3.zero, Price = -1, CanPay = false }
local isChestNear = false
-- What the tip shows, as last written to nearTip (written only on a change): the good or the chest (nil: none), the
-- good's stock left, the copies this player holds and their rolls.
local nearShown = { Of = nil :: any, Left = -1, Owned = -1, Rolls = -1 }
local clock = 0
-- Whether the stall's own assets are in (warmStall) and this rest's goods' models (warmDealt, counted by the rest it
-- was asked for), and the stall's setting up waiting for them (since, the clock).
local isWarm = false
local dealtWarmFor = 0
local opened = 0
local waiting: (() -> ())? = nil
local waitingSince = 0
-- What is left to build of a stall being set up, in order (buildSlice); GOOBER comes with the last of it.
local building: { () -> () } = {}
local lastFrameAt = os.clock()
local signFrom = Pieces.SignFrom()
-- Each buyer's look while their chest is with them (StallService's ChestFacing), laid flat.
local chestLooks: { [Player]: Vector3 } = {}
-- This player's chest abilities (ChestAbility), oldest first: each is handed its hotbar copy's landing
-- (AbilityController.Arrival) as the copy comes, called as it reaches the body.
type TChestGood = { Id: number, Land: ((at: Vector3?) -> ())?, HasLanded: boolean }
local chestGoods: { TChestGood } = {}
-- The vases this player has bought out of.
local vases = Vases.New()

local function keyOf(stand: number, pad: number): number
	return stand * 16 + pad
end

local function rootOf(player: Player): BasePart?
	if player == LocalPlayer then return selfRoot end
	local characterEntity = getCharacterEntityFromPlayer(player)
	return if characterEntity then World:get(characterEntity, Components.HumanoidRootPart) else nil
end

local function camPosition(): Vector3
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end

-- The flat way `player` looks, which their chest hangs out along: this player's camera, anybody else's as the server
-- relays it (nil until it does).
local function chestWayOf(player: Player): Vector3?
	if player ~= LocalPlayer then return chestLooks[player] end
	local camera = Workspace.CurrentCamera
	if not camera then return nil end
	-- Straight down, the top of the view points the way.
	return StallCore.FlatWay(camera.CFrame.LookVector, camera.CFrame.UpVector)
end

-- `gold` of `buyer`'s chest thrown up out of `mouth` all round (this player's own held back from the counter since
-- ChestPaid, counted in as each coin lands).
local function pourChest(buyer: Player, gold: number, mouth: Vector3)
	local isOwn = buyer == LocalPlayer
	if isOwn then CoinsController.Release(gold) end
	CoinsController.Throw(mouth, gold, false, "Fountain", if isOwn then nil else buyer, Tune.CHEST_COINS)
	if isOwn then DamageNumbersController.ShowGold(mouth + UP * Tune.NUMBERS_UP, gold) end
end

-- A chest popped over its buyer: its Gems fountain out (granted with the receipt: a picture), and its Gold if it is
-- in.
local function payChest(show: ChestShow.TShow, mouth: Vector3)
	local buyer = show.Buyer
	if not buyer then return end
	local isOwn = buyer == LocalPlayer
	local gems = StallCore.Chest.GEMS
	CoinsController.Throw(mouth, gems, true, "Fountain", if isOwn then nil else buyer, Tune.CHEST_GEMS)
	if isOwn then DamageNumbersController.ShowGems(mouth + UP * (Tune.NUMBERS_UP + 1.5), gems) end
	local owed = show.Owed
	if owed <= 0 then return end
	show.Owed = 0
	pourChest(buyer, owed, mouth)
end

-- What the chest's show reads of the world (only while the stall stands).
local function chestContext(placed: Pieces.TPieces): ChestShow.TContext
	return {
		Pieces = placed,
		RootOf = rootOf,
		WayOf = chestWayOf,
		Camera = camPosition(),
		LocalPlayer = LocalPlayer,
		Pay = payChest,
	}
end

-- The chest's hole rumbles, and CHEST_AFTER later `show`'s chest bursts up out of it.
local function chestUp(placed: Pieces.TPieces, show: ChestShow.TShow)
	Pieces.RumbleHole(placed, Tune.CHEST_AFTER, clock)
	fxLater.Add(calls, clock + Tune.CHEST_AFTER, function()
		local current = pieces
		if current and chestShow == show then ChestShow.Rise(show, chestContext(current), clock) end
	end)
end

-- A good's place in the bought list the server keeps (StallService's slotOf).
local function slotOf(stand: number, pad: number): number?
	if stand == EStands.Relics then return StallCore.RelicIndex(pad) end
	if stand == EStands.Cards then return StallCore.RELICS + pad end
	if stand == EStands.Potions then return StallCore.POTION_SLOTS + pad end
	return StallCore.RELICS + StallCore.CARDS + pad
end

local function priceOf(good: Goods.TGood): number?
	if good.Kind == "Relic" then
		local relic = DataCore.Relics.ById[good.Id]
		return if relic then StallCore.RelicPrice(round, relic) else nil
	elseif good.Kind == "Card" then
		return StallCore.CardPrice(round, good.Rarity)
	elseif good.Kind == "Ability" then
		return StallCore.AbilityPrice(round)
	elseif good.Kind == "Potion" then
		return 0
	end
	return StallCore.DicePrice(round, rolls)
end

local function isSoldOut(good: Goods.TGood): boolean
	if good.IsSpent then return true end
	if good.Kind == "Dice" then return StallCore.DicePrice(round, rolls) == nil end
	if good.Kind == "Potion" then return StallCore.HasDrunk(bought) end
	local slot = slotOf(good.Stand, good.Pad)
	return slot ~= nil and (bought[slot] or 0) >= StallTune.STOCK
end

-- What a good's tip says (over it while its prompt is up, as Survive a Million Monkeys' shop; its price is on the
-- BUY plate): its name, its rarity (an ability: ONE USE in its class's colour; the dice: REROLL), what it does with
-- the copy bought counted, its stock `left` and the copies `owned` this player has. The title as source words, the
-- line and the foot in the player's language (the tip draws them as they are).
local function tipOf(good: Goods.TGood, left: number, owned: number): nearTip.TInfo?
	local stock = Translate.F("{left} IN STOCK", { left = left })
	if good.Kind == "Relic" then
		local relic = DataCore.Relics.ById[good.Id] :: TData.TRelic?
		if not relic then return nil end
		local look = Theme.RaritiesByNumber[relic.Rarity] or Theme.Rarities.Common
		return {
			Title = string.upper(relic.Name),
			Tag = look.Text,
			Accent = look.Accent,
			IsInk = look.IsInk,
			Line = RelicsCore.Describe(relic, owned + 1, Translate.T),
			Warning = if Vases.IsFull(good) then Vases.REFUSALS.Full else nil,
			Foot = if owned > 0
				then Translate.F("{left} IN STOCK, YOU HAVE {owned}", { left = left, owned = owned })
				else stock,
		}
	elseif good.Kind == "Card" then
		local upgrade = DataCore.Upgrades.ById[good.Id] :: TData.TUpgrade?
		if not upgrade then return nil end
		local look = Theme.RaritiesByNumber[good.Rarity] or Theme.Rarities.Common
		return {
			Title = string.upper(upgrade.Name),
			Tag = look.Text,
			Accent = look.Accent,
			IsInk = look.IsInk,
			Line = UpgradesCore.Describe(upgrade, good.Rarity, Translate.T),
			Warning = if Vases.IsFull(good) then Vases.REFUSALS.Full else nil,
			Foot = if Vases.IsFull(good)
				then Translate.F("LEVEL {level} OF {most}", { level = upgrade.MaxLevel, most = upgrade.MaxLevel })
				else stock,
		}
	elseif good.Kind == "Ability" then
		local ability = DataCore.Abilities.ById[good.Id] :: TData.TAbility?
		if not ability then return nil end
		local owner = AbilitiesCore.OwnerOf(ability)
		-- A class's rarity is its name.
		local look = if owner then Theme.Rarities[owner.Rarity] else nil
		local accent = if look then look.Accent else Palette.Violet
		return {
			Title = string.upper(ability.Name),
			Tag = "ONE USE",
			Accent = accent,
			IsInk = if look then look.IsInk else false,
			Line = if ability.Description
				then Translate.T(ability.Description)
				else Translate.T("Cast it once from the slot beside your gun."),
			Foot = stock,
		}
	end
	if good.Kind == "Potion" then
		local potion = DataCore.Potions.ById[good.Id] :: TData.TPotion?
		if not potion then return nil end
		local look = Theme.RaritiesByNumber[good.Rarity] or Theme.Rarities.Common
		local lines = {}
		for index, effect in StallCore.PotionEffects(potion) do
			lines[index] = PotionsCore.Describe(effect, Translate.T)
		end
		return {
			Title = string.upper(potion.Name),
			Tag = "ONE EACH",
			Accent = look.Accent,
			IsInk = look.IsInk,
			Line = table.concat(lines, "\n"),
			Foot = Translate.T("LASTS UNTIL GOOBER COMES BACK"),
		}
	end
	local epic = Theme.RaritiesByNumber[ERarities.Epic]
	local rollsLeft = math.max(StallTune.DICE_ROLLS - rolls, 0)
	return {
		Title = Translate.Mark("DICE"),
		Tag = "REROLL",
		Accent = epic.Accent,
		IsInk = epic.IsInk,
		Line = Translate.T("Deals you a new counter of relics, yours alone to buy from."),
		Foot = if rollsLeft == 1
			then Translate.T("1 ROLL LEFT")
			else Translate.F("{rolls} ROLLS LEFT", { rolls = rollsLeft }),
	}
end

-- The Mythic Chest's tip: what it holds and its odds, which a paid random item says before it is bought.
local function chestTip(): nearTip.TInfo
	local odds = {}
	for _, entry in StallCore.ChestOdds() do
		table.insert(odds, `{Translate.T(entry.Name)} {entry.Percent}%`)
	end
	local mythic = Theme.Rarities.Mythic
	return {
		Title = Translate.Mark("MYTHIC CHEST"),
		Tag = mythic.Text,
		Accent = mythic.Accent,
		IsInk = mythic.IsInk,
		Line = Translate.F(
			"3 items, one Epic or better, and Gold and {gems} Gems. Each item: {odds}.",
			{ gems = StallCore.Chest.GEMS, odds = table.concat(odds, ", ") }
		),
		Foot = "",
	}
end

-- The tip over the good (or the chest) whose prompt is up, its words worked out only when what they tell of changes.
local function stepNearGood()
	local placed = pieces
	local chest = if placed then placed.Chest else nil
	if isChestNear and chest then
		if nearShown.Of == chest then return end
		nearShown.Of = chest
		nearTip.Set("Stall", {
			Info = chestTip(),
			At = chest.Frame.Position + UP * Tune.CHEST_MIDDLE,
			Around = Tune.CHEST_MIDDLE + 1,
		})
		return
	end
	local good = if isBuyShown then buyGood else nil
	if not good or good.LeftAt then
		if nearShown.Of == nil then return end
		nearShown.Of = nil
		nearTip.Set("Stall", nil)
		return
	end
	local slot = slotOf(good.Stand, good.Pad)
	local left = StallTune.STOCK - (if slot then bought[slot] or 0 else 0)
	local owned = 0
	if good.Kind == "Relic" then
		owned = RelicsController.Copies(LocalPlayer, good.Id)
	elseif good.Kind == "Card" then
		owned = HudController.UpgradeLevel(good.Id)
	end
	local shown = nearShown
	local isSame = good == shown.Of and left == shown.Left and owned == shown.Owned and rolls == shown.Rolls
	if isSame then return end
	nearShown = { Of = good, Left = left, Owned = owned, Rolls = rolls }
	local info = tipOf(good, left, owned)
	-- Over the good, where its price stood (the price is on the plate meanwhile).
	nearTip.Set("Stall", if info then { Info = info, At = good.PriceAt, Around = 0 } else nil)
end

-- A mood held for a while (the face's own clip moods take over after).
local function setMood(mood: GooberFace.TMood)
	local current = face
	if not current then return end
	current.SetMood(mood)
	moodUntil = clock + Tune.MOOD_SECONDS
end

-- ============================== The robot's hands and acts

-- GOOBER's pinch on its `side` ("L" or "R") as it is now, nil without a rig.
local function pinchOf(side: string): () -> CFrame?
	return function(): CFrame?
		local show = robotShow
		local rig = if show then show.Rig else nil
		return if rig then Rig.Point(rig, `IndexTip{side}`, `Pinch{side}`) else nil
	end
end

local function robotPoint(part: string, attachment: string?): Vector3?
	local show = robotShow
	local rig = if show then show.Rig else nil
	if not rig then return nil end
	if attachment then
		local found = Rig.Point(rig, part, attachment)
		return if found then found.Position else nil
	end
	local found = rig.Parts[part]
	return if found then found.Position else nil
end

local function sparkleAt(at: Vector3?, count: number)
	if at then meteorFx.Sparkle(at, count) end
end

-- The middle of GOOBER's open palm on its `side`: its up out of the skin, its look down the fingers.
local function palmOf(side: string): () -> CFrame?
	local offset = PALMS[side]
	return function(): CFrame?
		local show = robotShow
		local rig = if show then show.Rig else nil
		local hand = if rig then rig.Parts[`Hand{side}`] else nil
		return if hand then hand.CFrame * offset else nil
	end
end

-- The floor under GOOBER.
local function robotFeet(): Vector3
	local placed = pieces
	return if placed then placed.Robot.Frame.Position - UP * Layout.ROBOT.Y else Vector3.zero
end

-- `act` for GOOBER now (or after the busy act playing); false when it was let go.
local function act(robotAct: Robot.TAct): boolean
	local show = robotShow
	if not show then
		if robotAct.OnCancel then robotAct.OnCancel() end
		return false
	end
	return Robot.Start(show, robotAct, clock)
end

local function standNamed(placed: Pieces.TPieces, which: string): Pieces.TStand
	if which == "Counter" then return placed.Counter end
	if which == "Cards" then return placed.Cards end
	if which == "Abilities" then return placed.Abilities end
	if which == "Potions" then return placed.Potions end
	return placed.Shredder
end

-- ============================== The goods

-- What stands on `stand`'s `pad` for this player: its kind and data, nil for nothing.
local function dataOf(stand: number, pad: number): (Goods.TKind?, any)
	if stand == EStands.Relics then
		if pad == StallCore.DICE_PAD then return if isDiceOffered then "Dice" else nil, nil end
		local index = StallCore.RelicIndex(pad)
		local relic = if index then relics[index] else nil
		return if relic then "Relic" else nil, relic
	elseif stand == EStands.Cards then
		local card = cards[pad]
		return if card then "Card" else nil, card
	elseif stand == EStands.Potions then
		local potion = potions[pad]
		return if potion then "Potion" else nil, potion
	end
	local ability = abilities[pad]
	return if ability then "Ability" else nil, ability
end

-- Why, on the BUY plate itself, with GOOBER's shrug.
local function refuse(good: Goods.TGood, word: string)
	local prompt = buyPrompt
	if prompt then WorldPrompt.Refuse(prompt, word) end
	Cues.Play("Refused", good.Rest.Position)
	act({ Clip = "Shrug", IsBusy = false })
end

-- A good's prompt held: asked of the server, or refused here with why.
local function onPress(good: Goods.TGood)
	if good.LeftAt or stale[good] or isSoldOut(good) or Goods.IsOpening(good) then return end
	local price = priceOf(good)
	if not price then return end
	if Vases.IsFull(good) then
		refuse(good, Vases.REFUSALS.Full)
		return
	end
	if MatchController.Gold < price then
		refuse(good, Vases.REFUSALS.Gold)
		cannotAfford(if good.Kind == "Dice" then "StallDice" else "Stall")
		HudController.DenyGold()
		return
	end
	local charges = AbilityController.Charges
	if good.Kind == "Ability" and not AbilitiesCore.HasRoomFor(charges.Abilities, charges.Counts, good.Id) then
		refuse(good, Vases.REFUSALS.Abilities)
		return
	end
	setMood("Thinking")
	if good.Kind == "Dice" then
		ClientNetworkStall.Roll.Fire()
	else
		ClientNetworkStall.Buy.Fire(good.Stand, good.Pad)
	end
end

-- A good for `stand`'s `pad` (what stands there for this player now), hidden until it is brought; the one there goes.
-- Nothing for an empty pad.
local function newGood(stand: number, pad: number): Goods.TGood?
	local placed = pieces
	if not placed then return nil end
	local kind, data = dataOf(stand, pad)
	if not kind then return nil end
	local standFrame = StallCore.StandFrame(placed.Frames, stand)
	local good = Goods.New({
		Kind = kind :: Goods.TKind,
		Stand = stand,
		Pad = pad,
		Data = data,
		Rest = standFrame * StallCore.PadFrame(stand, pad),
		Board = Pieces.BoardOf(placed, stand, pad),
		Folder = placed.Folder,
		Gui = LocalPlayer:WaitForChild("PlayerGui"),
	})
	local key = keyOf(stand, pad)
	local old = goods[key]
	if old then
		Goods.Leave(old, clock)
		table.insert(leaving, old)
		stale[old] = nil
	end
	goods[key] = good
	return good
end

local function goodOn(stand: number, pad: number): Goods.TGood?
	return goods[keyOf(stand, pad)]
end

-- The robot's facing and its right (a held fan spreads along it).
local function robotAxes(): (CFrame, Vector3)
	local placed = pieces
	local frame = if placed then placed.Robot.Frame else CFrame.identity
	return frame.Rotation, frame.RightVector
end

-- A counter good drawn out of the jacket into the hand on its side (pads 1 to 3 the left, 5 to 7 the right).
local function take(pad: number)
	local good = goodOn(EStands.Relics, pad)
	if not good then return end
	local facing, side = robotAxes()
	Goods.Hold(good, clock, pinchOf(if pad < StallCore.DICE_PAD then "L" else "R"), 0, side, facing)
end

-- A side stand's four drawn out as a fan into one hand.
local function takeFan(stand: number, hand: string)
	local facing, side = robotAxes()
	for pad = 1, StallCore.PADS[stand] do
		local good = goodOn(stand, pad)
		if good then Goods.Hold(good, clock, pinchOf(hand), pad - 2.5, side, facing) end
	end
end

-- A side stand's fan thrown to its pads, the nearest first.
local function throwFan(stand: number)
	for pad = 1, StallCore.PADS[stand] do
		local good = goodOn(stand, pad)
		if not good then continue end
		local order = if stand == EStands.Cards then pad else 5 - pad
		fxLater.Add(calls, clock + Tune.THROW_GAP * (order - 1), function()
			if good.Mode == "Held" then
				Goods.Fly(good, clock, Tune.THROW + Tune.THROW_STEP * order, Tune.THROW_ARC, 1)
			end
		end)
	end
end

-- A potion drawn out onto the palm on its side of the table, and tossed off it.
local function takePotion(pad: number)
	local good = goodOn(EStands.Potions, pad)
	if not good then return end
	local facing = robotAxes()
	Goods.Stand(good, clock, palmOf(if pad <= 2 then "L" else "R"), facing)
end

local function tossPotion(pad: number)
	local good = goodOn(EStands.Potions, pad)
	if good and good.Mode == "Palm" then Goods.Toss(good, clock) end
end

-- Whatever a cut act left hidden or in hand, dropped onto its pad now.
local function dropTheRest()
	for _, good in goods do
		if good.Mode == "Hidden" or good.Mode == "Held" or good.Mode == "Palm" then Goods.Drop(good, clock) end
	end
end

-- The counter's dealing beats (Stock's and Reroll's): a Take puts a good in the pinch, its Set leaves it on its pad.
local function dealEvent(event: string)
	local taken = string.match(event, "^Take(%d)$")
	if taken then
		take(tonumber(taken) :: number)
		return
	end
	local set = string.match(event, "^Set(%d)$")
	if set and tonumber(set) ~= StallCore.DICE_PAD then
		local good = goodOn(EStands.Relics, tonumber(set) :: number)
		if good and good.Mode == "Held" then Goods.Place(good, clock) end
	end
end

-- The counter's pads whose new relic is still to be made (sweep), the last first, and the next one made. One table for the
-- 200 locals.
local unmade = { Pads = {} :: { number } }

function unmade.Make()
	local pad = table.remove(unmade.Pads)
	if pad then newGood(EStands.Relics, pad) end
end

-- Its counter sweep: this player's old relics knocked off to the sides, the new ones made, hidden till dealt: one at a
-- time (all six in one frame held a phone 0.1 s), done well before the first is taken out (Clips' Take7).
local function sweep()
	local placed = pieces
	if not placed then return end
	local counter = placed.Frames[EPieces.Counter]
	tumbleAt = clock
	for pad = 1, StallCore.PADS[EStands.Relics] do
		if pad == StallCore.DICE_PAD then continue end
		local old = goodOn(EStands.Relics, pad)
		local far = math.abs(pad - StallCore.DICE_PAD)
		local way = if pad < StallCore.DICE_PAD then -1 else 1
		if old then
			goods[keyOf(EStands.Relics, pad)] = nil
			stale[old] = nil
			local knock = counter:VectorToWorldSpace(
				Vector3.new(way * (Tune.SWEEP_SPEED + Tune.SWEEP_STEP * pad), Tune.SWEEP_UP, -Tune.SWEEP_OUT)
			)
			fxLater.Add(calls, clock + Tune.SWEEP_GAP * far, function()
				Goods.Leave(old, clock, knock)
			end)
			table.insert(leaving, old)
		end
		table.insert(unmade.Pads, pad)
		fxLater.Add(calls, clock + Tune.MAKE_GAP * #unmade.Pads, unmade.Make)
	end
end

local function stockAct(): Robot.TAct
	return {
		Clip = "Stock",
		IsBusy = true,
		OnEvent = function(event: string)
			if event == "TakeDice" then
				local die = goodOn(EStands.Relics, StallCore.DICE_PAD)
				local facing, side = robotAxes()
				if die then Goods.Hold(die, clock, pinchOf("R"), 0, side, facing) end
			elseif event == "Dice" then
				local die = goodOn(EStands.Relics, StallCore.DICE_PAD)
				local events = ROBOT_CLIPS.Stock.Events
				if die then Goods.Fly(die, clock, events.Set4 - events.Dice, Tune.DIE_ARC, 3) end
				sparkleAt(robotPoint("IndexTipR", "PinchR"), 5)
			elseif event == "TakeCards" then
				takeFan(EStands.Cards, "R")
			elseif event == "Cards" then
				throwFan(EStands.Cards)
			elseif event == "TakeAbilities" then
				takeFan(EStands.Abilities, "L")
			elseif event == "Abilities" then
				throwFan(EStands.Abilities)
			elseif string.match(event, "^TakePotion%d$") then
				takePotion(tonumber(string.sub(event, -1)) :: number)
			elseif string.match(event, "^Potion%d$") then
				tossPotion(tonumber(string.sub(event, -1)) :: number)
			else
				dealEvent(event)
			end
		end,
		OnEnd = function()
			isStocked = true
			dropTheRest()
			-- The stall presented, and the chest up out of its hole behind.
			act({ Clip = "Welcome", IsBusy = false })
			local show, placed = chestShow, pieces
			if show and placed then chestUp(placed, show) end
		end,
		OnCancel = function()
			isStocked = true
			dropTheRest()
		end,
	}
end

local function rerollAct(): Robot.TAct
	local isSwept = false
	-- Over or cut: the new relics on their pads, dealt or not.
	local function finish()
		if not isSwept then sweep() end
		while unmade.Pads[1] do
			unmade.Make()
		end
		dropTheRest()
	end
	return {
		Clip = "Reroll",
		IsBusy = true,
		OnEvent = function(event: string)
			if event == "Sweep" then
				isSwept = true
				sweep()
			elseif event == "Voila" then
				local placed = pieces
				if placed then sparkleAt(Pieces.TopOf(placed.Counter), 14) end
			else
				dealEvent(event)
			end
		end,
		OnEnd = finish,
		OnCancel = finish,
	}
end

-- GOOBER snaps its fingers and points to `pad` of `stand`: `onSnap` on the snap, `onCancel` if he cannot.
local function snapAt(stand: number, pad: number, onSnap: (() -> ())?, onCancel: (() -> ())?)
	local isLeft = if stand == EStands.Relics then pad < StallCore.DICE_PAD else stand == EStands.Abilities
	local side = if isLeft then "L" else "R"
	local hasSnapped = false
	act({
		Clip = if isLeft then "SnapLeft" else "SnapRight",
		IsBusy = false,
		OnEvent = function(event: string)
			if event ~= "Snap" or hasSnapped then return end
			hasSnapped = true
			if onSnap then onSnap() end
			sparkleAt(robotPoint(`IndexTip{side}`, `Pinch{side}`), 6)
		end,
		OnCancel = function()
			if hasSnapped then return end
			hasSnapped = true
			if onCancel then onCancel() end
		end,
	})
end

-- ============================== The BUY prompt

-- The stall's one BUY prompt: on an anchor of its own that glides from good to good (stepBuy), so its plate and the
-- tip over the good move across rather than one going out as the next comes in.
local function newBuyPrompt(placed: Pieces.TPieces)
	local spot: BasePart = Instance.new("Part")
	spot.Name = "BuySpot"
	spot.Size = Vector3.one * 0.2
	spot.Transparency = 1
	spot.Anchored = true
	spot.CanCollide = false
	spot.CanQuery = false
	spot.CanTouch = false
	spot.CFrame = placed.Frames[EPieces.Counter]
	spot.Parent = placed.Folder
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = StallCore.PROMPT
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ActionText = Translate.Mark("BUY")
	prompt.ObjectText = ""
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	-- X and the face buttons are abilities and the jump; the stick's press is free (the pod's, the pad's).
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonL3
	prompt.HoldDuration = StallTune.HOLD
	prompt.MaxActivationDistance = StallTune.LOOK_REACH + Tune.GLIDE_ROOM
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	prompt.Enabled = false
	prompt.Parent = spot
	prompt.Triggered:Connect(function()
		local good = buyGood
		if good then onPress(good) end
	end)
	prompt.PromptShown:Connect(function()
		isBuyShown = true
	end)
	prompt.PromptHidden:Connect(function()
		isBuyShown = false
	end)
	buyPrompt, buySpot, buyGood, isBuyShown = prompt, spot, nil, false
	buyShown = { IsOn = false, At = spot.Position, Price = -1, CanPay = false }
end

-- The plate wide enough for every good's name, so it keeps its size as it glides from one to the next.
local function fitBuyPrompt()
	-- The relics' too: a roll deals new ones a while after it is answered.
	local names: { string } = {}
	for _, good in goods do
		table.insert(names, good.Name)
	end
	for _, relic in relics do
		table.insert(names, string.upper(relic.Name))
	end
	-- Room on its far end for the dearest price's digits.
	local digits = 1
	for _, good in goods do
		local price = priceOf(good)
		if price then digits = math.max(digits, #UiComponents.Commas(price)) end
	end
	local priceRoom = WorldPrompt.PriceRoom(digits)
	task.spawn(function()
		local widest = 0
		for _, name in names do
			widest = math.max(widest, WorldPrompt.Measure("DRINK", name))
		end
		for _, word in Vases.REFUSALS :: { [string]: string } do
			widest = math.max(widest, WorldPrompt.Measure("BUY", word))
		end
		PromptController.Draw(
			StallCore.PROMPT,
			nil,
			{ Around = 1, MinWords = widest, PriceRoom = priceRoom, PriceLead = EIcons.GoldCoin }
		)
	end)
end

-- Which good the BUY prompt is on for a body at `root` (nil: none in reach), its anchor gliding there, its words its.
local function stepBuy(root: BasePart?, dt: number)
	local prompt, spot = buyPrompt, buySpot
	if not prompt or not spot then return end
	local best: Goods.TGood? = nil
	local bestScore = math.huge
	local current = buyGood
	if root and not leftAt then
		local view = Workspace.CurrentCamera.CFrame
		local eye, look = view.Position, view.LookVector
		for _, good in goods do
			-- Judged by the good itself, never by whether its price shows: the picked one's price leaves for the plate,
			-- and testing that flipped the prompt between two goods every frame.
			local isOpening = Goods.IsOpening(good)
			if not good.HasLanded or good.LeftAt or stale[good] or (isSoldOut(good) and not isOpening) then continue end
			local distance = ((good.Rest.Position - root.Position) * Vector3.new(1, 0, 1)).Magnitude
			local stick, room = 0, 0
			if good == current then
				stick, room = Tune.STICK, Tune.STICK_STUDS
			end
			if distance > StallTune.LOOK_REACH + room then continue end
			-- From a counter's front only: behind it is GOOBER's side, and the chest's. The table is walked all round.
			if good.Stand ~= EStands.Potions and good.Rest:PointToObjectSpace(root.Position).Z > 0 then continue end
			local toward = good.Rest.Position + UP * good.Middle - eye
			local off = math.deg(math.acos(math.clamp(look:Dot(toward.Unit), -1, 1)))
			if distance > StallTune.REACH and off > Tune.LOOK + stick then continue end
			local score = off + Tune.BODY_WEIGHT * distance - stick
			if score < bestScore then
				best, bestScore = good, score
			end
		end
	end
	-- The one looked at is opening: no prompt until it can be bought again, never the next one's under the same press.
	if best and Goods.IsOpening(best) then best = nil end
	local isOn = best ~= nil
	if buyShown.IsOn ~= isOn then
		buyShown.IsOn = isOn
		prompt.Enabled = isOn
	end
	for _, good in goods do
		good.IsPicked = good == best and isBuyShown
	end
	if not best then
		buyGood = nil
		return
	end
	local isMost = Vases.IsFull(best)
	local price = if isMost then Vases.FULL_PRICE else priceOf(best) or 0
	local canPay = not isMost and MatchController.Gold >= price
	if price ~= buyShown.Price or canPay ~= buyShown.CanPay then
		buyShown.Price, buyShown.CanPay = price, canPay
		WorldPrompt.SetPrice(prompt, {
			Text = if isMost
				then Translate.T("MAX")
				elseif price == 0 then Translate.T("FREE")
				else UiComponents.Commas(price),
			Accent = if price == 0 then Palette.Green elseif canPay then Palette.Gold else Tune.SHORT,
			IsBare = isMost or price == 0,
		})
	end

	local target = Goods.PromptAt(best)
	if best ~= current then
		prompt.ActionText = if best.Kind == "Dice"
			then Translate.Mark("ROLL")
			elseif best.Kind == "Potion" then Translate.Mark("DRINK")
			else Translate.Mark("BUY")
		prompt.ObjectText = best.Name
		buyGood = best
		-- From nothing it stands there at once; from another good it glides across.
		if not current or not isBuyShown then
			buyShown.At = target
			spot.CFrame = CFrame.new(target)
			return
		end
	end
	if buyShown.At == target then return end
	local next = buyShown.At:Lerp(target, 1 - math.exp(-Tune.GLIDE * dt))
	buyShown.At = if (next - target).Magnitude < 0.02 then target else next
	spot.CFrame = CFrame.new(buyShown.At)
end

-- ============================== The Mythic Chest

-- Its price over it in the world's lettering, as a chest's on the map (ChestsController): a BillboardGui drawn the same
-- size on the screen however far, over the chest's top along the camera's up, shown while it is for sale and this
-- player stands within CHEST_TAG_NEAR of it. Its odds are its prompt's card (paid random items say them before a buy).
local function newChestTag(placed: Pieces.TPieces)
	local chest = placed.Chest
	if not chest then return end
	local anchor: BasePart = Instance.new("Part")
	anchor.Name = "ChestTag"
	anchor.Size = Vector3.one * 0.2
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CFrame = CFrame.new(chest.Frame.Position)
	anchor.Parent = placed.Folder
	local gui = Instance.new("BillboardGui")
	gui.Name = "StallChestTag"
	gui.Adornee = anchor
	gui.ResetOnSpawn = false
	-- In the world, never over it: drawn on top, it showed through GOOBER standing before the chest.
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.ClipsDescendants = false
	gui.Size = UDim2.fromOffset(Tune.CHEST_TAG_SIZE.X, Tune.CHEST_TAG_SIZE.Y)
	gui.StudsOffset = Vector3.new(0, Tune.CHEST_TAG_UP + Tune.CHEST_TAG_OVER, 0)
	gui.SizeOffset = Vector2.new(0, 0.5)
	gui.Enabled = false
	gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
	local words = WorldWords.new({ Name = "Price", Size = Tune.CHEST_TEXT, Lead = "Robux" })
	words.Root.AnchorPoint = Vector2.new(0.5, 1)
	words.Root.Position = UDim2.fromScale(0.5, 1)
	words.Root.Parent = gui
	words.Accent(Palette.Green)
	words.Set(UiComponents.Commas(RunProductsCore.ROBUX.MythicChest))
	chestTag = { Anchor = anchor, Gui = gui, Words = words, IsShown = false }
end

-- Its prompt at its hole's middle, a body's height over the floor (its reach is flat: pressed from round the hole, not
-- only from over it), its plate drawn under the chest.
local function newChestPrompt(placed: Pieces.TPieces, chest: Pieces.TChest)
	local spotAt = placed.Frames[EPieces.ChestHole].Position + UP * Tune.CHEST_PROMPT_UP
	local spot: BasePart = Instance.new("Part")
	spot.Name = "ChestPromptSpot"
	spot.Size = Vector3.one * 0.2
	spot.Transparency = 1
	spot.Anchored = true
	spot.CanCollide = false
	spot.CanQuery = false
	spot.CanTouch = false
	spot.CFrame = CFrame.new(spotAt)
	spot.Parent = placed.Folder
	local robux = UiComponents.Commas(RunProductsCore.ROBUX.MythicChest)
	PromptController.Draw(StallCore.CHEST_PROMPT, nil, {
		Around = Tune.CHEST_MIDDLE - Tune.CHEST_FOOT,
		Centre = chest.Frame.Position + UP * Tune.CHEST_MIDDLE - spotAt,
		PriceRoom = WorldPrompt.PriceRoom(#robux),
		PriceLead = "Robux",
	})
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = StallCore.CHEST_PROMPT
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ActionText = Translate.Mark("OPEN")
	prompt.ObjectText = Translate.Mark("MYTHIC CHEST")
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonL3
	prompt.HoldDuration = StallTune.CHEST_HOLD
	prompt.MaxActivationDistance = StallTune.CHEST_REACH
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	prompt.Enabled = false
	prompt.Parent = spot
	prompt.Triggered:Connect(function()
		if isAsking then return end
		isAsking, askedAt = true, os.clock()
		SoundsCore.PlayWorldNamed(EVENTS, "PodUnlatch", chest.Frame.Position)
		setMood("Wink")
		ClientNetworkStall.AskChest.Fire()
	end)
	WorldPrompt.SetPrice(prompt, { Text = robux, Accent = Palette.Green })
	prompt.PromptShown:Connect(function()
		isChestNear = true
	end)
	prompt.PromptHidden:Connect(function()
		isChestNear = false
	end)
	chestPrompt = prompt
	chestSpot = spot
end

local function freeChestPrompt()
	local spot = chestSpot
	if spot then spot:Destroy() end
	chestSpot, chestPrompt = nil, nil
	isChestNear = false
end

-- A Mythic Chest down its hole, its show and prompt made.
local function newChest(placed: Pieces.TPieces)
	local chest = Pieces.NewChest(placed)
	placed.Chest = chest
	chestShow = ChestShow.New(chest, clock)
	newChestPrompt(placed, chest)
end

local function stepChest(placed: Pieces.TPieces, dt: number)
	local show = chestShow
	if show then
		ChestShow.Step(show, chestContext(placed), clock, dt)
		-- Done: a bought one that dived home goes, and another comes up after a while.
		if ChestShow.IsGone(show) then
			chestShow = nil
			table.clear(chestLooks)
			-- Gold it was paid and never poured (it went before it popped) goes on the counter at once.
			if show.Owed > 0 and show.Buyer == LocalPlayer then CoinsController.Release(show.Owed) end
			local chest = placed.Chest
			if chest then
				if chest.Rig then
					Rig.Destroy(chest.Rig)
				else
					chest.Model:Destroy()
				end
				placed.Chest = nil
			end
			freeChestPrompt()
			if not leftAt and isChestOffered then chestAgainAt = clock + Tune.AGAIN end
		end
	end
	local again = chestAgainAt
	if again and clock >= again then
		chestAgainAt = nil
		if not leftAt and isChestOffered then
			newChest(placed)
			local made = chestShow
			if made then chestUp(placed, made) end
		end
	end

	local current = chestShow
	local isForSale = current ~= nil and ChestShow.IsForSale(current) and not leftAt
	if isAsking and os.clock() - askedAt > Tune.ASK_SECONDS then isAsking = false end
	local prompt = chestPrompt
	if prompt then
		local canAsk = isForSale and not isAsking
		if prompt.Enabled ~= canAsk then prompt.Enabled = canAsk end
	end
	local tag = chestTag
	local root = selfRoot
	if tag then
		local away = if root then (root.Position - tag.Anchor.Position) * Vector3.new(1, 0, 1) else nil
		-- Its price is on its prompt's plate while that is up.
		local isShown = isForSale and not isChestNear and away ~= nil and away.Magnitude <= Tune.CHEST_TAG_NEAR
		if tag.IsShown ~= isShown then
			tag.IsShown = isShown
			if isShown then
				tag.Words.Show()
			else
				tag.Words.Hide()
			end
		end
		-- Its billboard on only while anything of it is drawn.
		local isDrawn = tag.Words.IsDrawn()
		if tag.Gui.Enabled ~= isDrawn then tag.Gui.Enabled = isDrawn end
	end
end

-- ============================== The frame

local function stepFlights()
	for index = #flights, 1, -1 do
		local flight = flights[index]
		local t = (clock - flight.Start) / flight.Seconds
		local to = flight.To()
		if t >= 1 or not to then
			table.remove(flights, index)
			if flight.Orb then upgradePodFx.FreeOrb(flight.Orb, flight.Color, flight.Rarity) end
			local body = flight.Body
			if body and not (flight.KeepsBody and to) then body:Destroy() end
			if to and flight.Land then flight.Land() end
			continue
		end
		local u = t * t * (3 - 2 * t)
		local at = flight.From:Lerp(to, u) + UP * (4 * Tune.ARC * t * (1 - t))
		if flight.Orb then upgradePodFx.PlaceOrb(flight.Orb, at, u * 9) end
		if flight.Body then flight.Body.CFrame = CFrame.new(at) * CFrame.Angles(t * 7, t * 5, 0) end
	end
end

-- The relics being chewed; one gone, its Gold poured out of the chute as the machine kicks.
local function stepSales(placed: Pieces.TPieces, dt: number)
	local kit = shredKit
	if kit then Shred.StepKit(kit, TimeCore.TimeScale) end
	if not kit or #sales == 0 then return end
	for index = #sales, 1, -1 do
		local sale = sales[index]
		if Shred.Step(kit, sale.Shred, clock, dt) then continue end
		table.remove(sales, index)
		local shredder = placed.Frames[EPieces.Shredder]
		local chute = shredder:PointToWorldSpace(Layout.COINS_OUT)
		placed.Shredder.KickAt = clock
		CoinsController.Pour(chute, shredder.LookVector, sale.Gold, StallTune.SELL_POUR, sale.Seller)
		sparkleAt(chute, 8)
		if sale.Seller == LocalPlayer then DamageNumbersController.ShowGold(chute, sale.Gold) end
	end
end

-- The die tumbling as the counter is swept.
local function stepDie(die: Goods.TGood)
	local t = (clock - tumbleAt) / Tune.TUMBLE
	if t < 0 or t >= 1 or die.LeftAt or die.Mode ~= "Pad" then return end
	local hop = Tune.HOP * 4 * t * (1 - t)
	local turn = Tune.TURNS * 2 * math.pi * t
	local placedAt = die.Rest * CFrame.new(0, die.Middle + hop, 0) * CFrame.Angles(turn, turn * 0.6, turn * 0.3)
	die.Root.CFrame = placedAt * die.Seat
	die.Written = placedAt
end

-- A stand's pad light (the model's PadLight<pad>, its glow map's strength) on or off; nothing on a stand-in.
local function lightPad(placed: Pieces.TPieces, stand: number, pad: number, isLit: boolean)
	local key = keyOf(stand, pad)
	if (litPads[key] or false) == isLit then return end
	litPads[key] = isLit
	local holder = Pieces.StandOf(placed, stand)
	local light = holder.Model:FindFirstChild(`PadLight{pad}`)
	local look = if light then light:FindFirstChildWhichIsA("SurfaceAppearance") else nil
	if look then look.EmissiveStrength = if isLit then 1 else 0 end
end

-- The goods whose prices are on the screen this frame, nearest first (stepPrices' list, refilled each frame).
local shownPrices: { Goods.TGood } = {}

local function byDistance(a: Goods.TGood, b: Goods.TGood): boolean
	return a.ScreenDistance < b.ScreenDistance
end

-- Each price's size in the world, and which ones a nearer one covers on the screen (the side stands' seen from aside):
-- those are put away, the nearest kept.
local function stepPrices()
	local view = Workspace.CurrentCamera
	if not view then return end
	local from = view.CFrame.Position
	local perStud = view.ViewportSize.Y / (2 * math.tan(math.rad(view.FieldOfView) / 2))
	table.clear(shownPrices)
	local count = 0
	for _, good in goods do
		if not good.IsOffered then continue end
		local distance = (good.PriceAt - from).Magnitude
		local wanted = Tune.PRICE_STUDS * perStud / math.max(distance, 1) / Goods.PRICE_TEXT
		local scale = math.clamp(wanted, Tune.PRICE_LEAST, Tune.PRICE_MOST)
		Goods.SetPriceScale(good, math.round(scale / Tune.PRICE_STEP) * Tune.PRICE_STEP)
		local shown = view:WorldToViewportPoint(good.PriceAt)
		-- The picked one's price is on the BUY plate: it covers nothing over the goods.
		if shown.Z <= 0 or good.IsPicked then continue end
		-- Its box on the screen: its middle's x, its foot's y, its half width (its height is its letters').
		good.ScreenBox = Vector3.new(shown.X, shown.Y, Goods.PriceWidth(good) * good.PriceScaleWritten / 2)
		good.ScreenDistance = distance
		count += 1
		shownPrices[count] = good
	end
	table.sort(shownPrices, byDistance)

	for index, good in shownPrices do
		local box = good.ScreenBox
		local tall = Goods.PRICE_TEXT * good.PriceScaleWritten * Tune.LINE
		local room = if good.IsCrowded then -Tune.CROWD_CLEAR else Tune.CROWD_ROOM
		local isCovered = clearWords.IsUnderHud(box.X, box.Z, box.Y - tall, box.Y, room)
		for other = 1, index - 1 do
			local near = shownPrices[other]
			if near.IsCrowded then continue end
			local nearBox = near.ScreenBox
			local nearTall = Goods.PRICE_TEXT * near.PriceScaleWritten * Tune.LINE
			local overlapX = (box.Z + nearBox.Z) - math.abs(box.X - nearBox.X)
			local overlapY = math.min(box.Y, nearBox.Y) - math.max(box.Y - tall, nearBox.Y - nearTall)
			if overlapX > room and overlapY > room then
				isCovered = true
				break
			end
		end
		if isCovered ~= good.IsCrowded and clock - good.CrowdedAt >= Tune.CROWD_HOLD then
			good.IsCrowded, good.CrowdedAt = isCovered, clock
		end
	end
end

-- `good`'s price on its tag for a player with `gold`, or that it is out. Whether it is out.
local function writePrice(good: Goods.TGood, gold: number): boolean
	local isOut = isSoldOut(good)
	if Vases.IsFull(good) then
		Goods.SetDimmed(good, clock)
		Goods.SetTag(good, Translate.Mark("MAX"), Tune.SHORT, true)
		return isOut
	end
	if isOut then
		Goods.SetTag(
			good,
			if good.Kind == "Dice"
				then Translate.Mark("NO ROLLS")
				elseif good.Kind == "Potion" then Translate.Mark("ONE EACH")
				else Translate.Mark("SOLD OUT"),
			Tune.SHORT
		)
		return true
	end
	local price = priceOf(good)
	if price == 0 then
		Goods.SetTag(good, Translate.Mark("FREE"), Palette.Green)
	elseif price then
		Goods.SetTag(good, UiComponents.Commas(price), if gold >= price then Palette.Gold else Tune.SHORT)
	end
	return false
end

local function stepGoods(placed: Pieces.TPieces, camera: Vector3)
	local gold = MatchController.Gold
	for _, good in goods do
		local wasDown = good.HasLanded
		Goods.Step(good, clock, camera)
		-- A tossed bottle is set on its pad by its own fall, not by a beat of the clip.
		if good.Kind == "Potion" and good.HasLanded and not wasDown then Cues.Play("Set", good.Rest.Position) end
		if good.Kind == "Dice" then stepDie(good) end
		local isOut = writePrice(good, gold)
		local isOn = good.IsOffered and not stale[good]
		-- Its plate stands up as its price comes on, and lies down when it sells out or goes.
		Pieces.SetTag(placed, good.Stand, good.Pad, isOn and not isOut, clock)
		-- A potion's comes on as it catches it.
		local isLit = if good.Kind == "Potion" then Goods.IsCaught(good, clock) else good.HasLanded
		local isOffered = not isOut and not good.DimmedAt
		lightPad(placed, good.Stand, good.Pad, isLit and (isOffered or Goods.IsOpening(good)) and not good.LeftAt)
	end
	stepNearGood()
	-- One destroyed a frame: swept off a few hundredths apart, a phone's frame held several, 0.1 s of it.
	local hasDestroyed = false
	for index = #leaving, 1, -1 do
		local good = leaving[index]
		Goods.Step(good, clock, camera)
		if not hasDestroyed and Goods.IsGone(good, clock) then
			hasDestroyed = true
			Goods.Destroy(good)
			table.remove(leaving, index)
		end
	end
end

-- The sell corner: standing in its ring, the squad screen's relic tips read SELL, and its prompt opens that screen.
-- Only once GOOBER has set the shredder down: the ring is there before it, unlit.
local function stepRing(placed: Pieces.TPieces, root: BasePart?)
	local ring = placed.Frames[EPieces.SellRing].Position
	local isIn = false
	if root and not leftAt and Pieces.IsShredderUp(placed, clock) then
		local flat = Vector3.new(root.Position.X - ring.X, 0, root.Position.Z - ring.Z)
		isIn = flat.Magnitude <= StallTune.SELL_RING
	end
	if isIn == isInRing then return end
	isInRing = isIn
	-- Stepping in with relics to sell opens the squad screen by itself (no prompt); stepping out shuts it again.
	local hasRelics = #RelicsController.Order(LocalPlayer) > 0
	HudController.SetSellCorner(if isIn then round else nil, nil, isIn and hasRelics)
end

-- Where the counter's front is (a player there is at the stall).
local function counterFront(placed: Pieces.TPieces): Vector3
	local counter = placed.Frames[EPieces.Counter]
	return counter.Position + counter.LookVector * (Layout.COUNTER_SIZE.Z / 2 + Tune.COUNTER_OUT)
end

-- The trail to the stall, until this player first gets there; GOOBER's welcome when they do.
local function stepArrival(placed: Pieces.TPieces, root: BasePart?)
	local front = counterFront(placed)
	local distance = if root
		then Vector3.new(root.Position.X - front.X, 0, root.Position.Z - front.Z).Magnitude
		else math.huge
	local trail = guide
	if trail and not hasReached and distance <= Tune.REACHED then
		hasReached = true
		podGuide.Pour(trail)
	end
	-- The boss's chest stands by the stall: its arrows first, then the stall's.
	local isFree = podGuide.Row[1] == nil
	if trail and not hasReached then podGuide.SetShown(trail, root ~= nil and not leftAt and isFree) end
	if isStocked and not hasWelcomed and distance <= Tune.WELCOME_NEAR then
		local show = robotShow
		if show and Robot.IsIdle(show) then
			hasWelcomed = true
			act({ Clip = "Welcome", IsBusy = false })
		end
	end
end

-- GOOBER's idle fidget: a welcome for whoever stands at its counter, or now and then its little dance.
local function fidget(): Robot.TAct?
	if leftAt or not isStocked then return nil end
	if Robot.IsDanceTurn() then return { Clip = "SixSeven", IsBusy = false } end
	local placed = pieces
	local root = selfRoot
	if not placed or not root then return nil end
	local front = counterFront(placed)
	if (root.Position - front).Magnitude > Tune.WELCOME_NEAR then return nil end
	return { Clip = "Welcome", IsBusy = false }
end

local function clear()
	waiting = nil
	table.clear(building)
	table.clear(unmade.Pads)
	local show = robotShow
	if show then
		Cues.Clear(show.Cues)
		if show.Cave then Cave.Destroy(show.Cave) end
	end
	-- Before the calls are cleared: whatever was in the air is its buyer's now.
	Vases.Clear(vases)
	for _, good in goods do
		Goods.Destroy(good)
	end
	table.clear(goods)
	for _, good in leaving do
		Goods.Destroy(good)
	end
	table.clear(leaving)
	table.clear(stale)
	for _, flight in flights do
		if flight.Orb then upgradePodFx.FreeOrb(flight.Orb, flight.Color, flight.Rarity) end
		if flight.Body then flight.Body:Destroy() end
	end
	table.clear(flights)
	for _, sale in sales do
		Shred.Destroy(sale.Shred)
		if sale.Seller == LocalPlayer then CoinsController.Release(sale.Gold) end
	end
	table.clear(sales)
	table.clear(calls)
	local tag = chestTag
	if tag then
		tag.Words.Destroy()
		tag.Gui:Destroy()
		tag.Anchor:Destroy()
		chestTag = nil
	end
	local trail = guide
	if trail then podGuide.Destroy(trail) end
	guide = nil
	freeChestPrompt()
	buyPrompt, buySpot, buyGood, isBuyShown = nil, nil, nil, false
	stepNearGood()
	chestShow, chestAgainAt = nil, nil
	robotShow = nil
	table.clear(litPads)
	face = nil
	local placed = pieces
	if placed then
		Pieces.DrawSign(placed, nil)
		Pieces.Destroy(placed)
	end
	pieces = nil
	leftAt = nil
	isStocked, hasWelcomed, hasReached = false, false, false
	if isInRing then
		isInRing = false
		HudController.SetSellCorner(nil)
	end
end

local function step(dt: number)
	local placed = pieces
	local show = robotShow
	if not placed or not show then return end
	Pieces.Step(placed, clock, dt)
	Robot.Step(show, clock, dt, fidget)
	-- Its fire goes out as it shrinks into the sky. Far over the play it is scenery: fed to the budget at the camera's
	-- focus, so its height does not cull it (VFX.md 67).
	local isFading = show.Exit ~= nil or show.IsGone
	local view = if not show.Cave and Robot.IsAway(show, clock) then Workspace.CurrentCamera else nil
	local budgetAt = if view then view.Focus.Position else nil
	Pieces.Thrust(placed, show.Power, dt, isFading, budgetAt)

	local current = face
	if current then
		if moodUntil > 0 and clock >= moodUntil then
			moodUntil = 0
			current.SetMood("Content")
		end
		current.Step(clock)
		Pieces.DrawSign(placed, if isFading then nil else current.SignPose(signFrom))
	end
	fxLater.Step(calls, clock)

	local root = selfRoot
	local camera = camPosition()
	stepBuy(root, dt)
	stepPrices()
	stepGoods(placed, camera)
	Vases.Step(vases, dt, camera)
	stepFlights()
	stepSales(placed, dt)
	stepRing(placed, root)
	stepChest(placed, dt)
	stepArrival(placed, root)

	-- Gone once GOOBER has flown, its goods have dropped out and the chest is home.
	local chest = chestShow
	local isQuiet = #leaving == 0 and #flights == 0 and #sales == 0 and not Vases.IsBusy(vases)
	if show.IsGone and isQuiet and not (chest and ChestShow.IsBusy(chest)) then clear() end
end

-- The relics of `ids` by their place on the counter (an id this client does not know leaves its pad empty).
local function relicsOf(ids: { number }): { TData.TRelic }
	local list = table.create(#ids)
	for index, id in ids do
		list[index] = DataCore.Relics.ById[id]
	end
	return list
end

-- Fetches what the stall draws every rest, once for the run (warmAssets): its models (ReplicatedStorage.Models.Stall,
-- the vase and passives of StallGoods), GOOBER's and the chest's clips, the face's pictures and its sounds
-- (Sounds.Stall). Nothing of it is shown before it is in: a mesh, a texture or a clip asked for as GOOBER comes down
-- came down late.
local function warmStall()
	local models = ReplicatedStorage:FindFirstChild("Models")
	local drawn: { Instance } = {}
	for _, name in { "Stall", "StallGoods" } do
		local folder = if models then models:FindFirstChild(name) else nil
		if not folder then continue end
		for _, child in folder:GetChildren() do
			table.insert(drawn, child)
		end
	end
	-- the chest's hole's shapes, or its first burst draws none
	for _, shape in chestHoleFx.Shapes() do
		table.insert(drawn, shape)
	end

	local clipIds: { string } = {}
	for _, one in Clips.Robot :: { [string]: Clips.TClip } do
		table.insert(clipIds, `rbxassetid://{one.Id}`)
	end
	if bore.HasRoof() then
		for _, one in Clips.RobotCave :: { [string]: Clips.TClip } do
			table.insert(clipIds, `rbxassetid://{one.Id}`)
		end
	end
	for _, one in Clips.Chest :: { [string]: Clips.TClip } do
		table.insert(clipIds, `rbxassetid://{one.Id}`)
	end
	local sounds = ReplicatedStorage:FindFirstChild("Sounds")
	local stallSounds = if sounds then sounds:FindFirstChild("Stall") else nil
	warmAssets.Set("Stall", drawn, clipIds, GooberFace.Pictures(), function()
		isWarm = true
	end, if stallSounds then { stallSounds } else nil)
end

-- Fetches the models of this rest's relics, abilities and potions (Models.Relics, Models.AbilityGoods, Models.Potions)
-- before they are shown.
local function warmDealt(relicList: { TData.TRelic }, abilityList: { TData.TAbility }, potionList: { TData.TPotion })
	local models = ReplicatedStorage:FindFirstChild("Models")
	local relicModels = if models then models:FindFirstChild("Relics") else nil
	local abilityModels = if models then models:FindFirstChild("AbilityGoods") else nil
	local asked: { Instance } = {}
	for _, relic in relicList do
		local found = if relicModels then relicModels:FindFirstChild(relic.ModelName) else nil
		if found then table.insert(asked, found) end
	end
	for _, ability in abilityList do
		local found = if abilityModels then abilityModels:FindFirstChild(ability.Kind) else nil
		if found then table.insert(asked, found) end
	end
	for _, potion in potionList do
		local found = Goods.BottleOf(potion)
		if found then table.insert(asked, found) end
		local open = Drink.OpenedOf(Goods.BottleName(potion))
		if open then table.insert(asked, open) end
	end
	local rest = opened
	task.spawn(function()
		if #asked > 0 then pcall(ContentProvider.PreloadAsync, ContentProvider, asked) end
		dealtWarmFor = rest
	end)
end

-- GOOBER's arrival: down out of the sky, its stands conducted up, every good brought out.
local function arrive(placed: Pieces.TPieces)
	local robot = placed.Robot
	local show = Robot.New(robot.Rig, robot.Frame, function(mood: string)
		local current = face
		if not current then return end
		moodUntil = 0
		current.SetMood(mood :: GooberFace.TMood)
	end, clock)
	robotShow = show
	act({
		Clip = "Arrive",
		IsBusy = true,
		OnEvent = function(event: string)
			local at = robot.Frame.Position
			if event == "Brake" then
				-- The cave's brakes on the light of its windows (Cave).
				if not show.Cave then upgradePodFx.Shock(robotPoint("Thruster") or at, -UP) end
			elseif event == "Stop" then
				-- Its screen boots as it comes to a stop over the floor.
				local current = face
				if current then current.PowerOn() end
				upgradePodFx.Lift(robotFeet())
				if (camPosition() - at).Magnitude < Tune.NEAR then fovPunch.Punch(2, 0.3) end
			elseif event == "Cap" then
				sparkleAt(robotPoint("Cap", "CapLight"), 8)
			end
		end,
	})
	act({
		Clip = "Setup",
		IsBusy = true,
		OnEvent = function(event: string)
			if event ~= "Counter" and event ~= "Cards" and event ~= "Abilities" and event ~= "Shredder" then return end
			local function rise(which: string)
				local one = standNamed(placed, which)
				Pieces.Rise(one, clock)
				upgradePodFx.Lift(one.Frame.Position)
				fxLater.Add(calls, clock + Pieces.Tune.STAND, function()
					upgradePodFx.PowerOn(Pieces.TopOf(one), one.Frame.Position)
				end)
			end
			if event ~= "Shredder" then
				rise(event)
				return
			end
			-- Its two-handed push brings the potion table up before it, and the shredder past it.
			rise("Potions")
			fxLater.Add(calls, clock + Tune.SHREDDER_AFTER, function()
				rise("Shredder")
			end)
		end,
		OnCancel = function()
			for _, which in { "Counter", "Cards", "Abilities", "Potions", "Shredder" } do
				Pieces.Rise(standNamed(placed, which), clock)
			end
		end,
	})
	act(stockAct())
end

local function newFace(placed: Pieces.TPieces)
	local made = GooberFace.New(placed.Robot.Screen, {
		Clock = function(): number
			return clock
		end,
	})
	face = made
	made.SetMood("Content")
end

-- The last of a set-up: the chest, the prompts and GOOBER's arrival, all posed by the step of the same frame.
local function finishSetUp(placed: Pieces.TPieces, hasChest: boolean)
	if hasChest then
		newChest(placed)
		newChestTag(placed)
	end
	newBuyPrompt(placed)
	fitBuyPrompt()
	local counter = placed.Frames[EPieces.Counter]
	guide = podGuide.New(
		counter * CFrame.new(0, 0, -1),
		counterFront(placed) + UP * 2,
		Palette.Gold,
		Tune.PALE,
		function(): Vector3?
			local root = selfRoot
			return if root then root.Position else nil
		end
	)
	arrive(placed)
end

-- The stall stood up once what it draws is in, over a few frames (buildSlice): its pieces at `frames`, its goods, then
-- GOOBER coming down to bring them. Nothing of it shows until he does: the stands are under the floor, the goods clear,
-- GOOBER parked.
local function setUp(frames: { CFrame }, hasChest: boolean)
	local placed = Pieces.New(frames, false)
	pieces = placed
	Drink.Keep(StallCore.StandFrame(placed.Frames, EStands.Potions) * CFrame.new(0, -Tune.KEPT_UNDER, 0), placed.Folder)
	leftAt = nil
	table.insert(building, function()
		newFace(placed)
	end)
	for stand, count in StallCore.PADS do
		for pad = 1, count do
			table.insert(building, function()
				local good = newGood(stand, pad)
				if good then writePrice(good, MatchController.Gold) end
			end)
			table.insert(building, function()
				local good = goodOn(stand, pad)
				if good then Vases.Warm(good) end
			end)
		end
	end
	table.insert(building, function()
		finishSetUp(placed, hasChest)
	end)
end

local function buildSlice()
	local startedAt = os.clock()
	while building[1] and os.clock() - startedAt < Tune.BUILD_SLICE do
		local job = table.remove(building, 1) :: () -> ()
		job()
	end
end

-- Where the good on `stand`'s `pad` stands, nil with no stall up: the benchmark's way to it.
function StallController.PadAt(stand: number, pad: number): Vector3?
	local placed = pieces
	return if placed then StallCore.GoodAt(placed.Frames, stand, pad) else nil
end

-- ============================== Wiring

StallController.OnSelfCharacterAdded = function(character)
	selfRoot = character.HumanoidRootPart
end :: TCharacterEvents.OnCharacterAdded

StallController.OnSelfCharacterRemoving = function()
	selfRoot = nil
end :: TCharacterEvents.OnCharacterRemoving

StallController.OnStart = function()
	PromptController.Draw(StallCore.PROMPT, nil, { Around = 1 })
	-- The Mythic Chest's relics ride it, each at a place of its own round it, until they are taken.
	RelicsController.Ride = function(player: Player, _relic: TData.TRelic, from: Vector3)
		local show = chestShow
		return if show then ChestShow.Ride(show, player, from) else nil
	end
	-- Its abilities too (ChestAbility): their hotbar copies wait for them to reach the body. One bought at its stand waits
	-- for its vase to let it go (Bought comes right after its copy's word).
	AbilityController.Arrival = function(ability: TData.TAbility, from: Vector3, land: Vases.TLand): boolean
		local placed = pieces
		if placed and Vases.Await(vases, placed.Frames, ability.Id, from, land) then return true end
		for index, good in chestGoods do
			if good.Id ~= ability.Id or good.Land then continue end
			if good.HasLanded then
				table.remove(chestGoods, index)
				return false
			end
			good.Land = land
			return true
		end
		return false
	end
	Drink.Pose()
	Drink.OnBeat = Cues.Drink
	-- Fetched with the run, so the first rest's stall is ready when it comes.
	task.defer(warmStall)
	HudController.SetSellCorner(nil, function(relicId: number)
		ClientNetworkStall.Sell.Fire(relicId)
	end)
	RunService.PreRender:Connect(frameLabel("StallController", function()
		-- On the game clock, as the server times the chest: a paused match holds the stall too.
		local now = os.clock()
		local dt = TimeCore.GetDeltaTime(math.min(now - lastFrameAt, 0.1))
		lastFrameAt = now
		clock += dt
		local held = waiting
		if held and ((isWarm and dealtWarmFor == opened) or clock - waitingSince >= Tune.WARM_WAIT) then
			waiting = nil
			held()
		elseif building[1] then
			buildSlice()
		end
		step(dt)
		Drink.Step(dt)
	end))
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, productId: number)
		if userId == LocalPlayer.UserId and productId == StallCore.PRODUCT then isAsking = false end
	end)
end

-- The stall set up: its pieces where the server says, its goods as this player sees them, brought out by GOOBER.
ServerNetworkStall.Opened.On(
	function(
		frames: { CFrame },
		wave: number,
		relicIds: { number },
		dealt: { { Id: number, Rarity: number } },
		abilityIds: { number },
		potionIds: { number },
		boughtList: { number },
		rolled: number,
		hasDice: boolean,
		hasChest: boolean
	)
		clear()
		if #frames < #StallCore.PIECES then return end
		opened += 1
		round = wave
		relics = relicsOf(relicIds)
		cards = dealt
		abilities = {}
		for _, id in abilityIds do
			local ability = DataCore.Abilities.ById[id]
			if not ability then continue end
			table.insert(abilities, ability)
			local owner = AbilitiesCore.OwnerOf(ability)
			if owner then warmAssets.Class(owner.Id) end
		end
		potions = {}
		for _, id in potionIds do
			local potion = DataCore.Potions.ById[id]
			if potion then table.insert(potions, potion) end
		end
		bought = boughtList
		rolls = rolled
		isDiceOffered, isChestOffered = hasDice, hasChest
		isAsking = false
		warmStall()
		warmDealt(relics, abilities, potions)
		waitingSince = clock
		waiting = function()
			setUp(frames, hasChest)
		end
	end
)

-- This player's own counter after a roll: GOOBER sweeps the old relics off and deals the new ones.
ServerNetworkStall.Rolled.On(function(relicIds: { number }, rolled: number)
	relics = relicsOf(relicIds)
	rolls = rolled
	for index = 1, StallCore.RELICS do
		bought[index] = 0
	end
	-- What stands there now is no longer theirs to buy.
	for pad = 1, StallCore.PADS[EStands.Relics] do
		local old = if pad ~= StallCore.DICE_PAD then goodOn(EStands.Relics, pad) else nil
		if old then stale[old] = true end
	end
	setMood("Determined")
	act(rerollAct())
	fitBuyPrompt()
end)

-- The dice are no longer this player's (they bought Gold with Robux where paid random items are restricted for them):
-- the die hops off the counter.
ServerNetworkStall.DiceGone.On(function()
	isDiceOffered = false
	local die = goodOn(EStands.Relics, StallCore.DICE_PAD)
	if not die then return end
	goods[keyOf(EStands.Relics, StallCore.DICE_PAD)] = nil
	Goods.Leave(die, clock)
	table.insert(leaving, die)
	local placed = pieces
	if placed then Pieces.SetTag(placed, EStands.Relics, StallCore.DICE_PAD, false, clock) end
end)

-- GOOBER's thanks for a good of `rarity`: a tip of its cap, a bow for a rare one.
local function thankFor(rarity: number)
	act({
		Clip = if rarity >= ERarities.Epic then "Thanks" else "Sold",
		IsBusy = false,
		OnEvent = function(event: string)
			if event == "Tip" then sparkleAt(robotPoint("Cap", "CapLight"), 8) end
		end,
	})
end

-- `buyer` took the potion of `pad`: its bottle leaves the pad for their hand and is drunk (Drink); for this player it is the one
-- that stood there (`good`), and what it gives is told as it takes hold.
local function drinkPotion(buyer: Player, pad: number, count: number, good: Goods.TGood?)
	local placed, potion = pieces, potions[pad]
	if not placed or not potion then return end
	local isMine = buyer == LocalPlayer
	local rest = StallCore.StandFrame(placed.Frames, EStands.Potions) * StallCore.PadFrame(EStands.Potions, pad)
	local onPower: (() -> ())? = nil
	if isMine then
		local slot = slotOf(EStands.Potions, pad)
		if slot then bought[slot] = count end
		moodUntil = 0
		if good then
			Goods.Destroy(good)
			goods[keyOf(EStands.Potions, pad)] = nil
		end
		onPower = function()
			MutationController.ShowDrunk(potion.Id, StallCore.POTION_RARITY, Translate.Mark("UNTIL GOOBER COMES BACK"))
		end
		thankFor(StallCore.POTION_RARITY)
	end
	local bottle, scale = Goods.BottleAt(potion, rest, placed.Folder)
	local color = DataCore.Shards.ById[potion.Shards[1]].Color
	local isDrunk = Drink.Start(buyer, bottle, Goods.BottleName(potion), scale, isMine, color, onPower)
	if not isDrunk and onPower then onPower() end
end

-- Somebody bought a good. For this player its vase opens (Vases); a relic rises out of its pad in its own light
-- (relicShow, the server's Grant) and its pad's stock goes down, GOOBER setting a fresh one down while there is stock
-- left, or tipping its cap. What another buys flies to them as the pod's orb: their vase is theirs alone.
ServerNetworkStall.Bought.On(function(buyer: Player, stand: number, pad: number, count: number)
	local good = goodOn(stand, pad)
	local isMine = buyer == LocalPlayer
	if stand == EStands.Potions then
		drinkPotion(buyer, pad, count, good)
		return
	end
	local ability = if isMine and stand == EStands.Abilities then abilities[pad] else nil
	local land = if ability then Vases.Landing(vases, ability.Id) else nil
	if not good then
		if land then land(nil) end
		return
	end
	local from = Goods.At(good)
	if isMine then
		local slot = slotOf(stand, pad)
		if slot then bought[slot] = count end
		moodUntil = 0
		-- Their most of it is its last too: nothing more is set down for them.
		local isLast = count >= StallTune.STOCK or Vases.IsFull(good)
		good.IsSpent = isLast
		local info = if good.Kind == "Relic" then nil else tipOf(good, 0, 0)
		-- The toast tells of what they just got: that it was their last is no warning there.
		if info then info.Warning = nil end
		local isOpened = Vases.Open(vases, {
			Good = good,
			Info = info,
			IsLast = isLast,
			Land = land,
			RootOf = function(): BasePart?
				return selfRoot
			end,
			Clock = function(): number
				return clock
			end,
			Calls = calls,
			OnOpen = function()
				if isLast then
					thankFor(good.Rarity)
				else
					snapAt(stand, pad)
				end
			end,
		})
		if isOpened then return end

		Cues.Play("Bought", from)
		Goods.Leave(good, clock)
		goods[keyOf(stand, pad)] = nil
		table.insert(leaving, good)
		sparkleAt(from, 6 + 2 * good.Rarity)
		if good.Kind ~= "Relic" then Vases.Toast(good, info, Tune.FLY) end
		if land then land(from) end
		if isLast then
			thankFor(good.Rarity)
		else
			-- A fresh one set down on GOOBER's snap; dropped on if he cannot.
			local again = newGood(stand, pad)
			snapAt(stand, pad, function()
				if again then Goods.Drop(again, clock) end
			end, function()
				if again then Goods.Drop(again, clock + Tune.RESTOCK) end
			end)
		end
	end
	if good.Kind == "Relic" or (good.Kind == "Ability" and isMine) then return end
	local rarity, color = good.Rarity, good.Color
	table.insert(flights, {
		Orb = upgradePodFx.NewOrb(color),
		Body = nil,
		From = from,
		To = function(): Vector3?
			local root = rootOf(buyer)
			return if root then root.Position else nil
		end,
		Start = clock,
		Seconds = Tune.FLY,
		Color = color,
		Rarity = rarity,
		Land = function()
			local root = rootOf(buyer)
			if root and good.Kind == "Card" then upgradeFx.Cast(root, rarity) end
		end,
	})
end)

-- Somebody sold a relic: it is thrown into the hopper (GOOBER flinching as it bites, for its seller), chewed down into
-- the rollers, and once it is gone its Gold pours out of the chute (held back from this player's counter until it
-- lands: the Gold itself comes right after this).
ServerNetworkStall.Sold.On(function(seller: Player, relicId: number, gold: number)
	local placed = pieces
	local relic = DataCore.Relics.ById[relicId]
	if not placed or not relic then return end
	local shredder = placed.Frames[EPieces.Shredder]
	local top = Shred.TopOf(shredder)
	local root = rootOf(seller)
	local from = if root then root.Position + UP else top
	local color = Goods.ColorOf(relic.Rarity)
	local body = relicShow.Body(relic, color, placed.Folder)
	local isHeld = seller == LocalPlayer
	if isHeld then CoinsController.Hold(gold) end
	table.insert(flights, {
		Orb = nil,
		Body = body,
		From = from,
		To = function(): Vector3?
			return top
		end,
		Start = clock,
		Seconds = StallTune.SELL_THROW,
		Color = color,
		Rarity = relic.Rarity,
		KeepsBody = true,
		Land = function()
			local current = pieces
			if not current then
				body:Destroy()
				if isHeld then CoinsController.Release(gold) end
				return
			end
			local kit = shredKit or Shred.NewKit()
			shredKit = kit
			-- The rollers turn from the bite until the last coin is out.
			current.Shredder.GrindUntil = clock + StallTune.SELL_SHRED + StallTune.SELL_POUR
			table.insert(sales, { Shred = Shred.New(body, shredder, color, clock), Seller = seller, Gold = gold })
			sparkleAt(top, 8)
			-- Heard by everyone at the hopper, started at its bite (CueTimes.Leads).
			Cues.Play("Shredder", top)
		end,
	})
	if seller == LocalPlayer then act({ Clip = "Sad", IsBusy = false }) end
end)

-- Somebody bought the Mythic Chest: it flies to them and opens, and GOOBER throws its arms up.
ServerNetworkStall.ChestBought.On(function(buyer: Player)
	if buyer == LocalPlayer then isAsking = false end
	local show = chestShow
	local placed = pieces
	if not show or not placed then return end
	ChestShow.Buy(show, buyer, clock, chestContext(placed))
	act({
		Clip = "Wow",
		IsBusy = false,
		OnEvent = function(event: string)
			if event ~= "Clap1" and event ~= "Clap2" then return end
			local left, right = robotPoint("IndexTipL", "PinchL"), robotPoint("IndexTipR", "PinchR")
			if left and right then sparkleAt(left:Lerp(right, 0.5), 10) end
		end,
	})
end)

-- Somebody's chest spits out a one-use ability: it rides the chest in its light (its class's colour) as a relic does,
-- then flies into them. This player's own copy waits off the hotbar
-- until it lands (its Charges come right after this, AbilityController.Arrival).
ServerNetworkStall.ChestAbility.On(function(buyer: Player, abilityId: number)
	local show = chestShow
	local placed = pieces
	local ability = DataCore.Abilities.ById[abilityId]
	if not show or not placed or not ability then return end
	local ride = ChestShow.Ride(show, buyer, nil)
	if not ride then return end
	local body, tint, rarity = Goods.Bare(ability, placed.Folder)
	local good: TChestGood? = if buyer == LocalPlayer then { Id = abilityId, Land = nil, HasLanded = false } else nil
	if good then table.insert(chestGoods, good) end
	relicShow.PlayBody(rarity, body, tint, ChestShow.MouthOf(show), function(): BasePart?
		return rootOf(buyer)
	end, function()
		if not good then return end
		good.HasLanded = true
		local land = good.Land
		if not land then return end
		local index = table.find(chestGoods, good)
		if index then table.remove(chestGoods, index) end
		local root = rootOf(buyer)
		land(if root then root.Position else nil)
	end, false, ride, "Ability")
end)

-- Somebody's chest pays its Gold (credited right after this: held back from this player's counter until the coins
-- land): poured as it pops, at once if it has.
ServerNetworkStall.ChestPaid.On(function(buyer: Player, gold: number)
	if buyer == LocalPlayer then CoinsController.Hold(gold) end
	local show = chestShow
	if show and show.Buyer == buyer and ChestShow.IsBusy(show) and not show.IsPopped then
		show.Owed += gold
		return
	end
	local root = rootOf(buyer)
	local mouth = if show and show.Buyer == buyer
		then ChestShow.MouthOf(show)
		elseif root then root.Position + UP * 4
		else nil
	if mouth then
		pourChest(buyer, gold, mouth)
	elseif buyer == LocalPlayer then
		CoinsController.Release(gold)
	end
end)

-- While somebody's chest is with them: the way they look, which it hangs out along.
ServerNetworkStall.ChestFacing.On(function(player: Player, yaw: number)
	local angle = yaw / 65535 * 2 * math.pi
	chestLooks[player] = Vector3.new(-math.sin(angle), 0, -math.cos(angle))
end)

-- The rest is over: the goods are swept off, GOOBER waves, its stands sink and it takes off; the chest dives home.
ServerNetworkStall.Closed.On(function()
	-- A stall still waiting for its models never comes: it would stand through the waves after.
	waiting = nil
	-- Nor does one still being built.
	if building[1] then
		clear()
		return
	end
	local placed = pieces
	if not placed or leftAt then return end
	leftAt = clock
	moodUntil = 0
	-- Swept off pad by pad (a key's low bits are its pad).
	for key, good in goods do
		Goods.Leave(good, clock + 0.02 * (key % 16))
		table.insert(leaving, good)
	end
	table.clear(goods)
	table.clear(stale)
	local trail = guide
	if trail then podGuide.SetShown(trail, false) end
	if isInRing then
		isInRing = false
		HudController.SetSellCorner(nil)
	end
	local chest = chestShow
	if chest then ChestShow.Leave(chest, clock) end
	chestAgainAt = nil
	act({
		Clip = "Leave",
		IsBusy = true,
		IsLeave = true,
		OnEvent = function(event: string)
			if event == "Crouch" then
				Pieces.Sink(placed, clock)
			elseif event == "Launch" then
				local show = robotShow
				if show and show.Cave then return end
				upgradePodFx.Lift(robotFeet())
				upgradePodFx.Shock(robotPoint("Thruster") or placed.Robot.Frame.Position, UP)
			end
		end,
	})
end)

return Ignis.Register(StallController)
