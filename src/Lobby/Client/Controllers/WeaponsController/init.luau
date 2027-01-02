-- The weapons screen (UIMatt.md, Weapons Shop): the four tiers, each tier's guns owned and not, the gun on the stage
-- and its numbers, and buying, raising, equipping and wearing one on the back (LoadoutService decides each; this asks
-- and shows). A gun Gems do not buy opens its shop bundle's card, or Roblox Plus's for one members claim free
-- (ShopController's popup). The lobby's WEAPONS slab opens it. While it is up the camera stands in the armoury (a room
-- only this client has, Utils/armoury) with the gun on show, and the world is heard under water; a place without the
-- room blurs the world behind instead.
--
-- A purchase is shown in the order it is paid: the Gems leave the HUD's pill and fly into the gun (Flight), and only
-- as they land does the gun become owned on the screen. So a Sync that answers a purchase is held until then. A level
-- is taken at once and its star lights as its own Gems land (LevelStars), so UPGRADE can be pressed as fast as the hand
-- goes.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local ProfileController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ProfileController)
local BlurController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BlurController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local MutationController = require(script.Parent.MutationController)
local RangeController = require(script.Parent.RangeController)
local ShopController = require(script.Parent.ShopController)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local DailyRewardsCore = require(ReplicatedStorage.Shared.Core.DailyRewardsCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local LevelStars = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LevelStars)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local cannotAfford = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.cannotAfford)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local Paint = require(script.Paint)
local Parts = require(script.Parts)
local Screen = require(script.Screen)
local Specials = require(script.Specials)
local Stage = require(script.Stage)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Types)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local lobbyGuide = require(script.Parent.Parent.Utils.lobbyGuide)

local ServerNetworkLoadout = NetworkMeta.Server.Loadout
local ClientNetworkLoadout = NetworkMeta.Client.Loadout
local LocalPlayer = Players.LocalPlayer
local source = vide.source
local create = vide.create

local Tune = table.freeze({
	-- The screen is his 1920 x 1080, fitted inside the viewport whole.
	DESIGN = Vector2.new(1920, 1080),
	-- Above the lobby's HUD, under the settings screen.
	DISPLAY_ORDER = 5,
	-- It is drawn this long after it is shut, for its way out.
	LEAVE_SECONDS = ScreenMotion.LEAVE_SECONDS,
	-- How long the clock keeps ticking after a stamp: the longest gesture is shorter.
	MOTION_SECONDS = 2.2,
	-- Where a purchase's Gems set off before the HUD's Gems glyph has been handed over: where it docks on a 1080 screen.
	GEMS_FROM = Vector2.new(1627, 44),
})

-- What a Loadout.Sync says, by gun Id.
type TLoadout = {
	Levels: { [number]: number },
	Equipped: { number },
	Shown: number,
	Looks: { [number]: number },
	OwnedLooks: { [number]: number },
}

local WeaponsController = {}

-- A daily reward's gun asked for (its slab, DAY n): the day that gives it and the gun. The lobby opens the daily screen
-- there, and this screen again on the gun once it is shut.
WeaponsController.DayAsked = Signal.new()
-- The free rewards' gun asked for (its slab, FREE REWARD): the gun. The lobby opens the free rewards screen, and this
-- screen again on the gun once it is shut.
WeaponsController.FreeRewardsAsked = Signal.new()

-- A gun sold only at the black market asked for (its slab, BLACK MARKET): the gun. The lobby shuts the screens: the
-- way to it is the cave mouth's stairs.
WeaponsController.MarketAsked = Signal.new()

-- A gun an achievement gives asked for (its slab, ACHIEVEMENT): the achievement's Name and the gun. The lobby opens the
-- ACHIEVEMENTS tab on it, and this screen again on the gun once it is shut.
WeaponsController.AchievementAsked = Signal.new()

-- The gold skin's slab pressed by a player who has not given enough for it: LeaderboardController opens the donate screen
-- in this one's place.
WeaponsController.DonateAsked = Signal.new()

-- A press refused for want of Gems, told to the analytics. Here for the lobby's class presses too: LobbyController's main
-- chunk has no local left to require it.
WeaponsController.CannotAfford = cannotAfford

-- Where the lobby's Gems counter docks on this page (LobbyController), in the page's 1920 x 1080.
WeaponsController.GEMS_DOCK = Screen.GEMS_DOCK

local state: Types.TWeaponsState = {
	Scale = source(1),
	Now = source(UiClock.Now()),
	StageClock = source(UiClock.Now()),
	IsOpen = source(false),
	ToggledAt = source(-math.huge),
	Tier = source(1),
	TierAt = source(-math.huge),
	Selected = source(LoadoutCore.Starters[1].Id),
	SelectedAt = source(-math.huge),
	Look = source(0),
	LookAt = source(-math.huge),
	Levels = source({} :: { [number]: number }),
	Equipped = source({} :: { number }),
	Looks = source({} :: { [number]: number }),
	OwnedLooks = source({} :: { [number]: number }),
	Shown = source(0),
	ShownAt = source(-math.huge),
	ShownFor = source(0),
	Gems = source(0),
	Energy = MutationController.Energy,
	IsPlusMember = ShopController.IsPlusMember,
	Pending = source(nil :: Types.TRequest?),
	BoughtGun = source(0),
	BoughtAt = source(-math.huge),
	UpgradeAsks = source({} :: { Types.TUpgradeAsk }),
	UpgradeFlights = source({} :: { [number]: { [number]: number } }),
	UpgradedGun = source(0),
	UpgradedAt = source(-math.huge),
	PaidAt = source(-math.huge),
	PaidFor = source("Buy" :: Types.TRequest),
	GemsFrom = source(Tune.GEMS_FROM),
	EquippedAt = source(-math.huge),
	RefusedAt = source(-math.huge),
	LockedAt = source(-math.huge),
	IsHelpOpen = source(false),
	CanPaint = function(): boolean
		return false
	end,
	IsPainting = function(): boolean
		return false
	end,
	PaintingAt = function(): number
		return -math.huge
	end,
	IsSellingPass = function(): boolean
		return false
	end,
}

local stir = UiClock.Motion(state.Now)
-- COLORS. In a root of its own: what it works out is kept for as long as the client runs.
local _, paint = vide.root(function()
	return Paint.New(state, function(): boolean
		return ShopController.Owns(ColorsCore.PASS) or ShopController.IsTrying(ColorsCore.PASS)
	end, function(seconds: number)
		stir(UiClock.Now() + seconds)
	end)
end)
state.CanPaint, state.IsPainting = paint.CanPaint, paint.IsUp
state.PaintingAt, state.IsSellingPass = paint.UpAt, paint.IsSelling
-- Whether the screen has left for the offer card over it (ShopController's), and comes back as the card goes: it still
-- counts as up (IsOpen), keeping its blur, its sound under water and its selection.
local isCovered = source(false)
-- A Sync held until its purchase's Gems have landed, and the moment they land.
local heldSync: TLoadout? = nil
local heldUntil = math.huge
-- The gun Ids the last Sync said each tier was picked with: one switched off live is not what the tier holds.
local picked: { number } = {}
-- The gun the pending press was made on: the hand may pick another before the answer comes.
local pendingGun = 0
-- What each press waiting on the server asked, oldest first: every press is answered with one Sync, in order.
local asked: { Types.TRequest } = {}
-- The HUD's Gems glyph, where a purchase's Gems set off, and the screen's 1920 x 1080 they fly in.
local gemsTarget: GuiObject? = nil
local root: Frame? = nil

-- Whether the screen is up, or only covered by the offer card. Reads vide sources, so a view that calls it follows it.
function WeaponsController.IsOpen(): boolean
	return state.IsOpen() or isCovered()
end

-- Each gun held, by data Id, with its level (the black market marks what is owned). Reads a vide source.
function WeaponsController.Levels(): { [number]: number }
	return state.Levels()
end

-- The guns picked for a tier that are switched off live, whose tiers hold their starters meanwhile.
function WeaponsController.PickedOff(): { TData.TGun }
	local guns = {}
	for _, gunId in picked do
		local gun = DataCore.Weapons.ById[gunId]
		if gun and LoadoutCore.HeldOf(gun) ~= gun then table.insert(guns, gun) end
	end

	return guns
end

-- The UiClock time it last opened or shut at. Reads a vide source.
function WeaponsController.ToggledAt(): number
	return state.ToggledAt()
end

-- Whether the Gems held buy a gun not owned yet or raise one that is: the WEAPONS slab wears the up arrow. Reads vide
-- sources.
function WeaponsController.CanUpgrade(): boolean
	return Parts.HasOffer(state, DataCore.Weapons.All)
end

-- Where a purchase's Gems set off: the glyph on the HUD's Gems counter.
function WeaponsController.SetGemsTarget(glyph: GuiObject)
	gemsTarget = glyph
end

-- Stamps a gesture's start and keeps Now ticking for it. `at` may be a moment still to come.
local function stamp(at: Types.Source<number>, moment: number)
	at(moment)
	stir(moment + Tune.MOTION_SECONDS)
end

local function selectGun(gunId: number)
	if state.Selected() == gunId then return end
	vide.batch(function()
		state.Selected(gunId)
		state.Look(Parts.HeldLook(state, gunId))
		stamp(state.SelectedAt, UiClock.Now())
	end)
end

-- Puts look number `look` of the gun on show. False when it has no such look or it is the one on show.
local function pickLook(look: number): boolean
	local gun = DataCore.Weapons.ById[state.Selected()]
	if not gun or state.Look() == look or look < 0 or look > #(gun.Skins or {}) then return false end
	vide.batch(function()
		state.Look(look)
		stamp(state.LookAt, UiClock.Now())
	end)

	return true
end

-- The pad's L2 / R2: the look `by` on from the one on show, with a swatch's own click.
local function stepLook(by: number)
	if lobbyGuide.IsOn() then return end
	if pickLook(state.Look() + by) then SoundsCore.PlayClick() end
end

local function pickTier(tier: number)
	if state.Tier() == tier and state.TierAt() > -math.huge then return end
	vide.batch(function()
		state.Tier(tier)
		stamp(state.TierAt, UiClock.Now())
		selectGun(state.Equipped()[tier] or LoadoutCore.Starters[tier].Id)
	end)
end

-- The tier `step` tabs on from the one up, round past the end (the pad's shoulders).
function WeaponsController.TurnTab(step: number)
	if not state.IsOpen() or lobbyGuide.IsOn() then return end
	pickTier((state.Tier() - 1 + step) % LoadoutCore.TIERS + 1)
end

-- Opens where it was left, on the gun that tier holds now, or on gun `gunId` in its own tier (back from the screen its
-- slab opened).
function WeaponsController.Open(gunId: number?)
	if state.IsOpen() or isCovered() then return end
	paint.Settle()
	local gun = if gunId then DataCore.Weapons.ById[gunId] else nil
	vide.batch(function()
		state.IsOpen(true)
		stamp(state.ToggledAt, UiClock.Now())
		if gun then state.Tier(gun.Tier) end
		local tier = state.Tier()
		local shown = if gun then gun.Id else state.Equipped()[tier] or LoadoutCore.Starters[tier].Id
		state.Selected(shown)
		state.Look(Parts.HeldLook(state, shown))
	end)
	-- After the pick, so the room's first gun is the one shown.
	local isInRoom = Stage.SetInRoom(true)
	SoundsCore.SetMuffled("Weapons", true)
	BlurController.SetBlurred("Weapons", not isInRoom)
end

function WeaponsController.Close()
	if not state.IsOpen() and not isCovered() then return end
	-- Covered, it has already left: only its blur and sound go.
	if isCovered() then
		isCovered(false)
	else
		state.IsOpen(false)
		stamp(state.ToggledAt, UiClock.Now())
	end
	Stage.SetInRoom(false)
	SoundsCore.SetMuffled("Weapons", false)
	BlurController.SetBlurred("Weapons", false)
end

-- `at` is what shakes: the cost block (RefusedAt) unless given another, LockedAt for the bottom slab (an EQUIP, a
-- purchase, a gun's way in).
local function refuse(at: Types.Source<number>?)
	stamp(at or state.RefusedAt, UiClock.Now())
	uiSounds.Play("Back")
end

local function selectedGun()
	return DataCore.Weapons.ById[state.Selected()]
end

-- Whether the gun on show has a look besides its own.
local function hasLooks(): boolean
	local gun = selectedGun()
	return gun ~= nil and gun.Skins ~= nil and #gun.Skins > 0
end

-- Whether a purchase or a claim may be asked now. Not under levels still asked (the purchase's Sync is held while its
-- Gems fly, and theirs is not), nor while a purchase's Gems fly: the gun is not owned on the screen yet, and a second
-- ask's answer would throw them again.
local function canAsk(gunId: number): boolean
	return not state.Pending() and not heldSync and #state.UpgradeAsks() == 0 and not state.Levels()[gunId]
end

local function buy(gunId: number)
	local gun = DataCore.Weapons.ById[gunId]
	if not gun or not canAsk(gunId) then return end
	-- The tutorial's gift is GOOBER's to pay (the server knows it too).
	if state.Gems() < gun.Price and not lobbyGuide.IsGift("Gun") then
		refuse(state.LockedAt)
		cannotAfford("Weapon", gun.Id)
		return
	end
	state.Pending("Buy")
	pendingGun = gun.Id
	table.insert(asked, "Buy")
	ClientNetworkLoadout.Buy.Fire(gun.Id)
end

-- A gun Plus members get free, claimed by one (the server checks the membership again).
local function claim(gunId: number)
	if not canAsk(gunId) then return end
	state.Pending("Claim")
	pendingGun = gunId
	table.insert(asked, "Claim")
	ClientNetworkLoadout.Claim.Fire(gunId)
end

local actions: Types.TWeaponsActions = {
	-- EXIT leaves the screen, its colours up or not: they are the panel's, and DONE puts them away.
	Close = function()
		WeaponsController.Close()
	end,
	PickTier = pickTier,
	Select = selectGun,
	PickLook = function(look: number)
		pickLook(look)
	end,
	-- Each press is checked here first only to answer at once: the server checks it again.
	Get = function()
		local gun = selectedGun()
		if not gun or state.Levels()[gun.Id] then return end
		if Parts.IsOff(gun) then
			refuse(state.LockedAt)
			return
		end
		local way = Parts.WayOf(gun)
		if way == "Daily" then
			-- A daily reward's prize is never sold: its slab says the day that gives it, and shows it there.
			local day = DailyRewardsCore.DayOf(gun.Name)
			if day then
				WeaponsController.DayAsked:Fire(day, gun.Id)
			else
				refuse(state.LockedAt)
			end
		elseif way == "Bundle" then
			local offer = ShopCore.BundleOf(gun.Name)
			if offer then
				ShopController.ShowOffer(offer.Name)
			else
				refuse(state.LockedAt)
			end
		elseif way == "Free" then
			WeaponsController.FreeRewardsAsked:Fire(gun.Id)
		elseif way == "Market" then
			WeaponsController.MarketAsked:Fire(gun.Id)
		elseif way == "Achievement" then
			WeaponsController.AchievementAsked:Fire(gun.Achievement, gun.Id)
		elseif way == "Plus" and state.IsPlusMember() then
			claim(gun.Id)
		elseif way == "Plus" then
			ShopController.ShowPlus(gun.Id, function()
				claim(gun.Id)
			end)
		else
			buy(gun.Id)
		end
	end,
	-- Never held for the last level's answer or Gems: asked at once, priced at the level the presses before it reach,
	-- against the Gems they still owe.
	Upgrade = function()
		local gun = selectedGun()
		local level = if gun then state.Levels()[gun.Id] else nil
		if state.Pending() == "Buy" or state.Pending() == "Claim" or heldSync or not gun then return end
		-- A gun not owned has no level to raise: the slab under it, which gets it, shakes. So does one switched off, whose
		-- slab says so.
		if not level or Parts.IsOff(gun) then
			refuse(state.LockedAt)
			return
		end
		local pressed = state.UpgradeAsks()
		local owed = 0
		for _, ask in pressed do
			owed += ask.Cost
			if ask.Gun == gun.Id then
				level += 1
			end
		end
		local cost = LoadoutCore.UpgradeCost(gun, level)
		if not cost then return end
		local shards = LoadoutCore.UpgradeShards(gun, level)
		if state.Gems() - owed < cost or not ShardsCore.Covers(state.Energy(), shards, pressed) then
			refuse()
			cannotAfford("WeaponLevel", gun.Id)
			return
		end
		local asks = table.clone(pressed)
		table.insert(asks, { Gun = gun.Id, Cost = cost, Shards = shards })
		state.UpgradeAsks(asks)
		table.insert(asked, "Upgrade")
		ClientNetworkLoadout.Upgrade.Fire(gun.Id)
	end,
	Equip = function()
		local gun = selectedGun()
		local look = state.Look()
		if state.Pending() or not gun then return end
		local isOwned = Parts.OwnsLook(state, gun.Id, look)
		if state.Levels()[gun.Id] and not isOwned and Parts.IsGold(gun, look) then
			WeaponsController.DonateAsked:Fire()
			return
		end
		if Parts.IsOff(gun) or not state.Levels()[gun.Id] or not isOwned then
			refuse(state.LockedAt)
			return
		end
		if state.Equipped()[gun.Tier] == gun.Id and Parts.HeldLook(state, gun.Id) == look then return end
		state.Pending("Equip")
		pendingGun = gun.Id
		table.insert(asked, "Equip")
		ClientNetworkLoadout.Equip.Fire(gun.Id, look)
	end,
	Show = function()
		local gun = selectedGun()
		if state.Pending() or not gun then return end
		if Parts.IsOff(gun) or not state.Levels()[gun.Id] then
			refuse()
			return
		end
		state.Pending("Show")
		pendingGun = gun.Id
		table.insert(asked, "Show")
		ClientNetworkLoadout.Show.Fire(if state.Shown() == gun.Id then 0 else gun.Id)
	end,
	Paint = function()
		if state.Pending() then return end
		SoundsCore.PlayClick()
		state.IsHelpOpen(false)
		paint.Toggle()
	end,
	RandomColors = paint.Random,
	ResetColors = paint.Reset,
	BuyPass = function()
		ShopController.ShowOffer(ColorsCore.PASS)
	end,
	ToggleHelp = function()
		state.IsHelpOpen(not state.IsHelpOpen())
	end,
	Try = function()
		local gun = selectedGun()
		if not gun then return end
		if Parts.IsOff(gun) then
			refuse(state.LockedAt)
			return
		end
		WeaponsController.Close()
		RangeController.Try(gun.Id, state.Look())
	end,
	Stir = function(seconds: number)
		stir(UiClock.Now() + seconds)
	end,
}

lobbyGuide.Guard(actions :: any, { "Stir" })

local function apply(loadout: TLoadout)
	state.Levels(loadout.Levels)
	state.Equipped(loadout.Equipped)
	state.Shown(loadout.Shown)
	state.Looks(loadout.Looks)
	state.OwnedLooks(loadout.OwnedLooks)
end

-- Where Gems set off, from where the HUD's glyph stands now: both are measured from under the top bar, so the
-- difference is the glyph's place in the screen's 1920 x 1080 however the two guis are scaled.
local function measureGemsFrom()
	local glyph, page = lobbyGuide.Payer() or gemsTarget, root
	if glyph and glyph.Parent and page then
		state.GemsFrom((glyph.AbsolutePosition + glyph.AbsoluteSize / 2 - page.AbsolutePosition) / state.Scale())
	end
end

-- A purchase's Gems set off now.
local function pay(kind: Types.TRequest, now: number)
	measureGemsFrom()
	state.PaidFor(kind)
	stamp(state.PaidAt, now)
end

-- A level's answer, taken at once: each level that rose flies its Gems into its star on its own stamp, and the star
-- lights as they land (LevelStars). The stage cheers as the last lands.
local function answerUpgrade(loadout: TLoadout)
	local asks = table.clone(state.UpgradeAsks())
	local ask = table.remove(asks, 1)
	local before = state.Levels()
	local now = UiClock.Now()
	local flights = state.UpgradeFlights()
	local rose, raised = 0, 0
	for gunId, level in loadout.Levels do
		local from = before[gunId]
		if not from or level <= from then continue end
		if rose == 0 then flights = table.clone(flights) end
		local count
		flights[gunId], count = LevelStars.SetOff(flights[gunId], from, level, now, rose)
		rose += count
		raised = gunId
	end

	local isGranted = ask ~= nil and (loadout.Levels[ask.Gun] or 0) > (before[ask.Gun] or 0)
	vide.batch(function()
		apply(loadout)
		state.UpgradeAsks(asks)
		if rose == 0 then return end
		measureGemsFrom()
		state.UpgradeFlights(flights)
		state.UpgradedGun(raised)
		stamp(state.UpgradedAt, now + LevelStars.STAGGER_SECONDS * (rose - 1) + Screen.FLIGHT_SECONDS)
	end)
	if not isGranted then refuse() end
end

-- The answer to the oldest press, as a gesture: what changed for the selected gun.
local function answer(loadout: TLoadout)
	if table.remove(asked, 1) == "Upgrade" then
		answerUpgrade(loadout)
		return
	end

	local levels, equipped, shown = loadout.Levels, loadout.Equipped, loadout.Shown
	local pending = state.Pending()
	state.Pending(nil)
	local gun = DataCore.Weapons.ById[pendingGun]
	if not pending or not gun then
		apply(loadout)
		return
	end

	local now = UiClock.Now()
	local before = state.Levels()[gun.Id]
	local after = levels[gun.Id]
	if pending == "Buy" and not before and after then
		pay("Buy", now)
		state.BoughtGun(gun.Id)
		heldUntil = now + Screen.FLIGHT_SECONDS
		stamp(state.BoughtAt, heldUntil)
		stamp(state.EquippedAt, heldUntil)
		heldSync = loadout
	elseif pending == "Claim" and not before and after then
		-- Nothing to pay, so it is owned at once: the purchase's landing, with the purchase's reveal.
		apply(loadout)
		state.BoughtGun(gun.Id)
		stamp(state.BoughtAt, now)
		stamp(state.EquippedAt, now)
		uiSounds.Play("Bought")
	elseif pending == "Equip" and equipped[gun.Tier] == gun.Id then
		apply(loadout)
		stamp(state.EquippedAt, now)
		SoundsCore.PlayClick()
	elseif pending == "Show" and shown ~= state.Shown() then
		apply(loadout)
		state.ShownFor(gun.Id)
		stamp(state.ShownAt, now)
		SoundsCore.PlayClick()
	else
		apply(loadout)
		refuse(if pending == "Equip" or pending == "Buy" or pending == "Claim" then state.LockedAt else nil)
	end
end

-- The offer card came up over the screen or went: the screen leaves as it does when shut and comes back as it opens,
-- on the gun it was left on.
local function cover(isOn: boolean)
	if isOn == isCovered() or (isOn and not state.IsOpen()) then return end
	-- The room stays behind the card, blurred as the world behind any card is.
	if Stage.HasRoom() then BlurController.SetBlurred("Weapons", isOn) end
	vide.batch(function()
		isCovered(isOn)
		state.IsOpen(not isOn)
		stamp(state.ToggledAt, UiClock.Now())
	end)
end

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	state.Scale(math.max(math.min(viewport.Y / Tune.DESIGN.Y, viewport.X / Tune.DESIGN.X), 0.01))
end

WeaponsController.OnStart = function()
	-- On a pad: the selection on the picked gun's card as it opens, B shuts it, LB / RB turn its tiers. The pad walks
	-- the gun cards alone (walking onto one picks it); the info panel's buttons are keys, from anywhere on the page: A
	-- gets the gun (the bottom slab: buys, claims, opens its bundle's or Plus card) or equips it, X levels it, Y tries
	-- it in the range, Select wears it on the back or not, L3 opens its ?
	-- (on a gun that has one: Y is TRY's here). L2 / R2 step through its looks (while it has more than one); the right
	-- stick turns the gun (Turntable).
	local function isOnStats(): boolean
		return not paint.IsUp()
	end
	local firstCard = GamepadController.FirstIn("Weapons", { "Cards>", "Exit" })
	GamepadController.Screen({
		IsOpen = WeaponsController.IsOpen,
		-- B puts the colours away before it leaves.
		Close = function()
			if paint.IsUp() then
				paint.Shut()
			else
				WeaponsController.Close()
			end
		end,
		Bench = {
			Open = WeaponsController.Open,
			Presses = {
				-- Only opened: a colour picked by an owner of the pass is on the gun for good.
				{ Name = "colors", Press = paint.Toggle },
			},
			-- Not Close: with the colours up that only puts them away.
			Shut = WeaponsController.Close,
		},
		-- COLORS up, its first row; put away, the gun again.
		Refocus = paint.IsUp,
		First = function(): GuiObject?
			if paint.IsUp() then return GamepadController.FirstIn("Weapons", { "ColorRows>", "QuickColors>" })() end
			local gun = selectedGun()
			return (if gun then GamepadController.FirstIn("Weapons", { gun.Name })() else nil) or firstCard()
		end,
		Prev = function()
			WeaponsController.TurnTab(-1)
		end,
		Next = function()
			WeaponsController.TurnTab(1)
		end,
		Root = GamepadController.RootOf("Weapons"),
		Gui = "Weapons",
		Tabs = { First = "Tier1", Last = `Tier{LoadoutCore.TIERS}` },
		List = { "Cards", "ColorRows", "GradientRows", "QuickColors" },
		OwnsStick = true,
		Keys = {
			{
				Key = Enum.KeyCode.ButtonA,
				Button = { "Equip" },
				-- On a colour A is that colour's own press.
				When = function(): boolean
					local selected = GuiService.SelectedObject
					return not selected or not selected:FindFirstAncestor("Painting")
				end,
				Press = function()
					local gun = selectedGun()
					if state.IsSellingPass() then
						actions.BuyPass()
					elseif gun and state.Levels()[gun.Id] then
						actions.Equip()
					else
						actions.Get()
					end
				end,
			},
			{ Key = Enum.KeyCode.ButtonX, Button = { "Action" }, When = isOnStats, Press = actions.Upgrade },
			{ Key = Enum.KeyCode.ButtonY, Button = { "TRY" }, When = isOnStats, Press = actions.Try },
			{ Key = Enum.KeyCode.ButtonY, Button = { "RANDOM" }, When = paint.IsUp, Press = actions.RandomColors },
			{ Key = Enum.KeyCode.ButtonSelect, Button = { "Show" }, When = isOnStats, Press = actions.Show },
			{ Key = Enum.KeyCode.ButtonSelect, Button = { "RESET" }, When = paint.IsUp, Press = actions.ResetColors },
			{ Key = Enum.KeyCode.ButtonR3, Button = { "Colors" }, When = paint.CanPaint, Press = actions.Paint },
			{
				Key = Enum.KeyCode.ButtonL3,
				Button = { "Help" },
				When = function(): boolean
					return Specials.ByGunId[state.Selected()] ~= nil
				end,
				Press = function()
					SoundsCore.PlayClick()
					actions.ToggleHelp()
				end,
			},
			{
				Key = Enum.KeyCode.ButtonL2,
				Button = { "PadSlotLookPrev" },
				Place = "Slot",
				When = hasLooks,
				Press = function()
					stepLook(-1)
				end,
			},
			{
				Key = Enum.KeyCode.ButtonR2,
				Button = { "PadSlotLookNext" },
				Place = "Slot",
				When = hasLooks,
				Press = function()
					stepLook(1)
				end,
			},
		},
	})
	state.Gems(ProfileController.Gems)
	ProfileController.OnChanged:Connect(function()
		state.Gems(ProfileController.Gems)
	end)

	Kept.Mount(function()
		vide.effect(function()
			local isUp = ShopController.IsPopupUp()
			vide.untrack(function()
				cover(isUp)
			end)
		end)
		-- Drawn only while it is up or still leaving: shut, the screen costs nothing.
		local isDrawn = vide.derive(function(): boolean
			return state.IsOpen() or state.Now() - state.ToggledAt() < Tune.LEAVE_SECONDS
		end)
		-- His 1920 x 1080, scaled whole into the middle of the screen.
		root = create("Frame")({
			Name = "Root",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(Tune.DESIGN.X, Tune.DESIGN.Y),
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = state.Scale }),
			Screen.Build(state, actions, paint),
		})

		return create("ScreenGui")({
			Name = "Weapons",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = Tune.DISPLAY_ORDER,
			Enabled = isDrawn,
			root,
		})
	end, LocalPlayer:WaitForChild("PlayerGui"), state.IsOpen)

	RunService.PreRender:Connect(frameLabel("WeaponsController", function()
		local now = UiClock.Now()
		if heldSync and now >= heldUntil then
			local held = heldSync
			heldSync = nil
			apply(held)
		end
		if state.IsOpen() or now - state.ToggledAt() < Tune.LEAVE_SECONDS then
			state.StageClock(now)
		elseif not isCovered() then
			-- Gone: the next open is on the stats, and a paint only tried on comes off unseen.
			paint.Settle()
		end
	end))

	local camera = Workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	updateScale()
end

-- What each tier picked with `gunIds` holds: the pick, or the tier's starter while it is switched off live.
local function heldOf(gunIds: { number }): { number }
	local ids = table.create(#gunIds)
	for tier, gunId in gunIds do
		local gun = DataCore.Weapons.ById[gunId]
		ids[tier] = if gun then LoadoutCore.HeldOf(gun).Id else gunId
	end

	return ids
end

SwitchesCore.ObserveHeld(function()
	state.Equipped(heldOf(picked))
end)

ServerNetworkLoadout.Sync.On(
	function(
		owned: { number },
		levels: { number },
		equipped: { number },
		shown: number,
		looks: { number },
		ownedLooks: { number }
	)
		picked = equipped
		equipped = heldOf(equipped)
		-- The guns the range hands over, fetched before the first is drawn.
		for _, gunId in equipped do
			warmAssets.Gun(gunId)
		end

		local byId, lookById, ownedLooksById = {}, {}, {}
		for index, gunId in owned do
			byId[gunId] = levels[index]
			lookById[gunId] = looks[index]
			ownedLooksById[gunId] = ownedLooks[index]
		end

		-- A Sync while an earlier one is still held replaces it: the newer one is the truth.
		if heldSync then
			heldSync = nil
			heldUntil = math.huge
		end
		vide.batch(function()
			answer({
				Levels = byId,
				Equipped = equipped,
				Shown = shown,
				Looks = lookById,
				OwnedLooks = ownedLooksById,
			})
		end)
	end
)

return Ignis.Register(WeaponsController)
