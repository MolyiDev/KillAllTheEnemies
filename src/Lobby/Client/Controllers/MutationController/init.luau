-- The Mutation Lab (UIMatt.md, Monster Mutation): brew potions out of the shards kills drop (Data/Shards),
-- dissolve them back into shards, and pick which are drunk in the next match. MutationService decides everything (a
-- brew's rarity, a slot, the Gems, a refund); this draws what it is told and sends requests. Selling a brew for Robux
-- is selling a random item, so it is offered only where PolicyService allows paid random items. The lobby's LAB card
-- opens it; while it is up the world behind is blurred and heard under water. The index's POTIONS page reads what is
-- found here (Found, MarkSeen). Whoever has never brewed is taught their first potion as they open it (Visit, Guide).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local BlurController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BlurController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local ProfileController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ProfileController)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local HowTo = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HowTo)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local TypedLine = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TypedLine)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local LessonSkipController = require(script.Parent.LessonSkipController)
local Brew = require(script.Brew)
local Flight = require(script.Flight)
local Guide = require(script.Guide)
local Mutate = require(script.Mutate)
local Parts = require(script.Parts)
local Picks = require(script.Picks)
local Potions = require(script.Potions)
local Screen = require(script.Screen)
local Tray = require(script.Tray)
local Types = require(script.Types)
local cannotAfford = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.cannotAfford)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local ServerNetworkMutation = NetworkMeta.Server.Mutation
local ClientNetworkMutation = NetworkMeta.Client.Mutation
local LocalPlayer = Players.LocalPlayer
local source = vide.source
local create = vide.create

local Tune = table.freeze({
	-- Above the lobby's HUD, under the settings screen.
	DISPLAY_ORDER = 5,
	-- It is drawn this long after it is shut, for its way out.
	LEAVE_SECONDS = ScreenMotion.LEAVE_SECONDS,
	-- How long the clock keeps ticking after a stamp: the longest gesture is shorter.
	MOTION_SECONDS = 2.2,
	-- A soul landing after a dissolve is this much higher than the one before it.
	LANDING_STEP = 0.03,
	LANDING_STEPS = 12,
	-- While BREW can go, the light crosses it this often.
	CALL_PERIOD = 3.2,
	-- A potion thrown out of the flask, and a shard out of a dissolved card: their size, and how far apart they leave.
	POTION_SIZE = 64,
	SOUL_SIZE = 34,
	SOUL_STAGGER = 0.02,
	-- A dissolved potion throws up to this many shards of each kind it gives back, this far into its crunch, from its
	-- card (or the grid's middle, scrolled out of sight).
	SOULS_PER_KIND = 2,
	SOULS_LEAVE = 0.6,
	GRID_MIDDLE = Vector2.new(960, 740),
	-- A flight is let go this long after it lands, and a dissolved card waits this long for the server to take it.
	LANDED_KEEP = 0.5,
	LEAVING_TIMEOUT = 5,
	-- Brews bought are brewed once Roblox's dialog is closed, or this long after they arrived if it never says so (the
	-- shop's receipt waits as long).
	MAX_DIALOG_WAIT = 10,
	-- EQUIP slams onto the potion's card this long after it lands.
	EQUIP_DELAY = 0.45,
	EQUIP_LANDS = 0.15,
})

local MutationController = {}

local SLOT_KINDS = table.freeze({ Free = 1, Pass = 2, Gems = 3 })

local state: Types.TLabState = {
	Scale = source(1),
	Now = source(UiClock.Now()),
	IsOpen = source(false),
	ToggledAt = source(-math.huge),
	Tab = source(1),
	TabAt = source(-math.huge),
	Discovered = source({} :: { [number]: boolean }),
	Energy = source({} :: { [number]: number }),
	Potions = source({} :: { Types.TPotion }),
	Equipped = source({} :: { number }),
	BagSlots = source(0),
	BagOpenedAt = source({} :: { [number]: number }),
	Slots = source({ { Kind = SLOT_KINDS.Free, IsOpen = true } } :: { Types.TSlot }),
	BrewsLeft = source(0),
	BrewsPerDay = source(PotionsCore.BREWS_PER_DAY),
	BrewsBackAt = source(0),
	Luck = source(1),
	Found = source({} :: { [number]: Types.TFound }),
	Gems = source(0),
	CanBuyBrew = source(false),
	Picks = source({} :: { number }),
	PickedAt = source({} :: { [number]: number }),
	PickFlights = source({} :: { Types.TPickFlight }),
	BrewCount = source(1),
	IsMenuOpen = source(false),
	MenuAt = source(-math.huge),
	CalledAt = source(-math.huge),
	BrewAt = source(-math.huge),
	Asked = source(1),
	AnsweredAt = source(math.huge),
	BrewedId = source(0),
	Shown = source(nil :: Types.TPotion?),
	IsShownNew = source(false),
	EquipAt = source(math.huge),
	Batch = source({} :: { Types.TPotion }),
	Flights = source({} :: { Types.TFlight }),
	LandedAt = source({ -math.huge, -math.huge }),
	Unseen = source(0),
	IsDissolving = source(false),
	DissolveAt = source(-math.huge),
	DissolvePicks = source({} :: { [number]: boolean }),
	Leaving = source({} :: { [number]: { Potion: Types.TPotion, At: number } }),
	Gained = source(""),
	GainedAt = source(-math.huge),
	Locate = {},
	Clock = source(os.time()),
	Refused = source(""),
	RefusedAt = source(-math.huge),
	RefusedText = source(""),
	SlottedSlot = source(0),
	SlottedAt = source(-math.huge),
	IsHowToOpen = source(false),
	HowToAt = source(-math.huge),
	GuideStage = source(PotionsCore.EGuide.None),
	Stock = source({} :: { [number]: Types.TStock }),
	IsOut = source(false),
	ExitAway = source(0),
	HelpAt = source(-math.huge),
	Jolt = source(Vector2.zero),
}

local stir = UiClock.Motion(state.Now)
-- Sounds still to play and beats still due, each at its moment (dropped while the screen is shut).
local dueSounds: { { At: number, Play: () -> () } } = {}
-- What the next Brewed answers: the picks it was asked with.
local isAsking = false
-- Brews bought from BREW, brewed once they have arrived and Roblox's dialog is down: whether one is awaited, whether
-- the dialog is still up (its confirmation not yet pressed), and when the brews arrived.
local isAwaitingPurchase = false
local isPrompting = false
local grantedAt = math.huge
-- Every product that sells brews (PotionsCore.BREW_PRODUCTS), to know their prompts when they close.
local brewProducts: { [number]: boolean } = {}
for _, productId in PotionsCore.BREW_PRODUCTS do
	if productId ~= 0 then brewProducts[productId] = true end
end
local nextClockAt = 0
local nextCallAt = 0
-- The flights already landed, so each ticks once, and how many have in this stream of them.
local landed: { [Types.TFlight]: boolean } = {}
local landedCount = 0
local random = Random.new()
-- The bag slots bought as of the last Sync, nil before the first: more in the next were just bought.
local knownBagSlots: number? = nil
-- GOOBER's first brew while he teaches it.
local guide: Guide.TGuide? = nil

-- Whether the screen is up. Reads a vide source, so a view that calls it follows it.
function MutationController.IsOpen(): boolean
	return state.IsOpen()
end

-- The shards held of each type, by EShardsIds (the black market's prices are in them). Reads a vide source.
function MutationController.Energy(): { [number]: number }
	return state.Energy()
end

-- What the LAB card wears: a brew could go now (a brew left, and two types with enough shards), or GOOBER waits there with
-- the first one. Reads vide sources.
function MutationController.CanBrew(): boolean
	return Parts.CanBrew(state) or state.GuideStage() ~= PotionsCore.EGuide.None
end

-- The recipes found (potion data Id -> { Brewed, IsNew }), for the index's POTIONS page. Reads a vide source.
function MutationController.Found(): { [number]: Types.TFound }
	return state.Found()
end

-- The index has shown these recipes found: they are not new any more.
function MutationController.MarkSeen(recipeIds: { number })
	if #recipeIds == 0 then return end
	local found = table.clone(state.Found())
	for _, recipeId in recipeIds do
		local entry = found[recipeId]
		if entry then found[recipeId] = { Brewed = entry.Brewed, IsNew = false } end
	end
	state.Found(found)
	ClientNetworkMutation.Seen.Fire(recipeIds)
end

local function refuse(who: string, text: string)
	local now = UiClock.Now()
	vide.batch(function()
		state.Refused(who)
		state.RefusedAt(now)
		state.RefusedText(text)
	end)
	stir(now + 3)
	uiSounds.Play("Back")
end

local function schedule(at: number, play: () -> ())
	table.insert(dueSounds, { At = at, Play = play })
end

-- The bag slots bought `was` -> `slots`: each breaks open in turn while the screen is up (Potions.Open), its sounds on
-- its padlock's click and its pop, and is forgotten once over, so its cell reads no clock. Called inside a batch.
local function openBagSlots(was: number, slots: number)
	if not state.IsOpen() then return end
	local now = UiClock.Now()
	local open = Potions.Open
	local opened = table.clone(state.BagOpenedAt())
	for bought = was + 1, slots do
		local order = bought - was - 1
		local at = now + open.LEAD + open.STAGGER * order
		local place = PotionsCore.BagSize(bought)
		opened[place] = at
		schedule(at + open.CLICK, function()
			uiSounds.Play("Stamp")
		end)
		schedule(at + open.POP, function()
			uiSounds.Unlock(order)
		end)
		schedule(at + open.SECONDS, function()
			local current = state.BagOpenedAt()
			if current[place] ~= at then return end
			local kept = table.clone(current)
			kept[place] = nil
			state.BagOpenedAt(kept)
		end)
	end
	state.BagOpenedAt(opened)
	stir(now + open.LEAD + open.STAGGER * (slots - was - 1) + open.SECONDS)
end

-- A brew done or let go: the card goes back to showing what the picks make.
local function settleBrew()
	vide.batch(function()
		state.BrewAt(-math.huge)
		state.AnsweredAt(math.huge)
		state.Shown(nil)
		state.IsShownNew(false)
		state.EquipAt(math.huge)
		state.Batch({})
	end)
end

-- The flask goes to work on `count` brews, until the server's answer (Brewed) says what they are.
local function startBrew(count: number)
	local now = UiClock.Now()
	vide.batch(function()
		state.Shown(nil)
		state.IsShownNew(false)
		state.EquipAt(math.huge)
		state.BrewedId(0)
		state.AnsweredAt(math.huge)
		state.Asked(count)
		state.BrewAt(now)
	end)
	stir(now + Brew.WINDUP + 4)
	uiSounds.Play("Brew")
end

local function setMenu(isOpen: boolean)
	if state.IsMenuOpen() == isOpen then return end
	vide.batch(function()
		state.IsMenuOpen(isOpen)
		state.MenuAt(UiClock.Now())
	end)
	stir(UiClock.Now() + 0.6)
end

local function setDissolving(isDissolving: boolean)
	if state.IsDissolving() == isDissolving then return end
	vide.batch(function()
		state.IsDissolving(isDissolving)
		state.DissolveAt(UiClock.Now())
		state.DissolvePicks({})
	end)
	stir(UiClock.Now() + 0.6)
end

local function setHowTo(isOpen: boolean)
	if state.IsHowToOpen() == isOpen then return end
	vide.batch(function()
		state.IsHowToOpen(isOpen)
		state.HowToAt(UiClock.Now())
	end)
	stir(UiClock.Now() + (if isOpen then HowTo.OPEN_SECONDS else HowTo.CLOSE_SECONDS + 0.1))
	if isOpen then uiSounds.Play("Open") end
end

local function dropGuide()
	local current = guide
	guide = nil
	if not current then return end
	LessonSkipController.Close()
	current.Destroy()
end

function MutationController.Open()
	if state.IsOpen() then return end
	vide.batch(function()
		state.ExitAway(0)
		state.HelpAt(-math.huge)
		state.IsHowToOpen(false)
		state.HowToAt(-math.huge)
		state.IsOpen(true)
		state.ToggledAt(UiClock.Now())
		state.Clock(os.time())
		state.BagOpenedAt({})
	end)
	stir(UiClock.Now() + Tune.MOTION_SECONDS)
	SoundsCore.SetMuffled("Mutation", true)
	BlurController.SetBlurred("Mutation", true)
end

function MutationController.Close()
	if not state.IsOpen() then return end
	isAwaitingPurchase = false
	setMenu(false)
	setHowTo(false)
	-- Left half way, he starts again from where they were the next time they come.
	dropGuide()
	vide.batch(function()
		state.IsOpen(false)
		state.ToggledAt(UiClock.Now())
	end)
	stir(UiClock.Now() + Tune.MOTION_SECONDS)
	SoundsCore.SetMuffled("Mutation", false)
	BlurController.SetBlurred("Mutation", false)
end

local function pickTab(tab: number)
	if state.Tab() == tab then return end
	setMenu(false)
	setDissolving(false)
	vide.batch(function()
		state.Tab(tab)
		state.TabAt(UiClock.Now())
		if tab == 2 then state.Unseen(0) end
	end)
	stir(UiClock.Now() + Tune.MOTION_SECONDS)
	SoundsCore.PlayClick()
end

-- Whether nothing but what GOOBER asks for, or HOW TO BREW's own button, may be pressed now.
local function isHeld(): boolean
	return guide ~= nil or state.IsHowToOpen()
end

-- For the benchmark: `count` brews begun with no shards taken and nobody asked (BenchService's Brewed answers).
MutationController.BenchBrew = startBrew

-- The tab `step` on from the one up, round past the end (the pad's shoulders): BREW and POTIONS.
function MutationController.TurnTab(step: number)
	if not state.IsOpen() or isHeld() then return end
	pickTab((state.Tab() - 1 + step) % 2 + 1)
end

local function setPicks(picks: { number }, pickedId: number?)
	if not Brew.IsBusy(state) and state.Shown() then settleBrew() end
	local now = UiClock.Now()
	vide.batch(function()
		state.Picks(picks)
		if pickedId then
			local pickedAt = table.clone(state.PickedAt())
			pickedAt[pickedId] = now + Picks.FLIGHT
			state.PickedAt(pickedAt)
			-- After the last one, which may still be in the air.
			local flights = table.clone(state.PickFlights())
			if #flights >= Picks.POOL then table.remove(flights, 1) end
			table.insert(flights, { ShardId = pickedId, Slot = #picks, At = now })
			state.PickFlights(flights)
			schedule(now + Picks.FLIGHT, function()
				uiSounds.Play("Stamp", -3)
			end)
		end
	end)
	stir(now + Tune.MOTION_SECONDS)
end

local function potionById(potionId: number): Types.TPotion?
	for _, potion in state.Potions() do
		if potion.Id == potionId then return potion end
	end
	return nil
end

-- Puts `planned` in the air after what is already flying (as many as the pool draws), and returns when the last of
-- them lands, `since` if none does.
local function launch(planned: { Types.TFlight }, since: number): number
	local flights = table.clone(state.Flights())
	local lastLanding = since
	for _, flight in planned do
		if #flights >= Flight.POOL then break end
		table.insert(flights, flight)
		lastLanding = math.max(lastLanding, flight.LandAt)
	end
	state.Flights(flights)
	return lastLanding
end

-- The picked potions crunch where they stand and throw their shards into the BREW tab. Drawn at once on the guess;
-- the server's Dissolved confirms it, or a refusal says so and the cards come back.
local function dissolvePicked()
	local picks = state.DissolvePicks()
	local equipped = state.Equipped()
	local now = UiClock.Now()
	local throwAt = now + Potions.CRUNCH * Tune.SOULS_LEAVE
	local leaving = table.clone(state.Leaving())
	local ids = {}
	local total = 0
	local lastLanding = now
	for _, potion in state.Potions() do
		if not picks[potion.Id] or table.find(equipped, potion.Id) then continue end
		table.insert(ids, potion.Id)
		leaving[potion.Id] = { Potion = potion, At = now }
		local recipe = DataCore.Potions.ById[potion.Recipe]
		local looks: { Types.TFlightLook } = {}
		for index, amount in PotionsCore.Refund(recipe, potion.Rarity) do
			total += amount
			local kind = Parts.Shard(recipe.Shards[index])
			for _ = 1, math.min(amount, Tune.SOULS_PER_KIND) do
				table.insert(looks, {
					Picture = kind.Icon,
					Color = Color3.new(1, 1, 1),
					Size = Tune.SOUL_SIZE,
					Tab = 1,
					PotionId = 0,
				})
			end
		end
		local locate = state.Locate[potion.Id]
		local from = (if locate then locate() else nil) or Tune.GRID_MIDDLE
		local planned = Flight.Plan(looks, from, Screen.TabGlyphAt(1), throwAt, Tune.SOUL_STAGGER, random)
		lastLanding = math.max(lastLanding, launch(planned, now))
	end

	if #ids == 0 then
		refuse("Dissolve", Translate.T("PICK POTIONS THAT ARE NOT IN A SLOT"))
		return
	end
	vide.batch(function()
		state.Leaving(leaving)
		state.IsDissolving(false)
		state.DissolveAt(now)
		state.DissolvePicks({})
		state.Gained(Translate.F("+{total} SHARDS", { total = total }))
		state.GainedAt(lastLanding)
	end)
	stir(lastLanding + 2)
	uiSounds.Play("Dissolve")
	ClientNetworkMutation.Dissolve.Fire(ids)
end

-- Into the first free slot, or out of its slot; while potions are picked to dissolve, picked or let go.
local function togglePotion(potionId: number)
	local potion = potionById(potionId)
	if not potion then return end
	local now = UiClock.Now()
	if state.IsDissolving() then
		if table.find(state.Equipped(), potionId) then
			refuse(`Potion{potionId}`, Translate.T("TAKE IT OUT OF ITS SLOT TO DISSOLVE IT"))
			return
		end
		local picks = table.clone(state.DissolvePicks())
		picks[potionId] = if picks[potionId] then nil else true
		state.DissolvePicks(picks)
		stir(now + 1)
		if picks[potionId] then
			uiSounds.Play("Deal")
		else
			SoundsCore.PlayClick()
		end
		return
	end
	local slotIndex = table.find(state.Equipped(), potionId)
	if not slotIndex and not Parts.HasFreeSlot(state) then
		refuse(`Potion{potionId}`, Translate.T("YOUR SLOTS ARE FULL: TAKE ONE OUT FIRST"))
		return
	end
	-- Drawn at once; the server's Sync confirms it, or puts it back.
	local equipped = table.clone(state.Equipped())
	if slotIndex then
		table.remove(equipped, slotIndex)
		ClientNetworkMutation.Unequip.Fire(potionId)
		uiSounds.Play("Back")
	else
		table.insert(equipped, potionId)
		ClientNetworkMutation.Equip.Fire(potionId)
		uiSounds.Play("PotionIn")
	end
	vide.batch(function()
		state.Equipped(equipped)
		state.SlottedSlot(slotIndex or #equipped)
		state.SlottedAt(now)
	end)
	stir(now + 1)
end

local actions: Types.TLabActions = {
	Close = MutationController.Close,
	PickTab = pickTab,
	PickEnergy = function(shardId: number)
		if Brew.IsBusy(state) then return end
		local isKnown = state.Discovered()[shardId] or (state.Energy()[shardId] or 0) > 0
		if not isKnown then
			refuse(`Energy{shardId}`, Translate.T("KILL MONSTERS IN A MATCH TO FIND THESE SHARDS"))
			return
		end
		local picks = table.clone(state.Picks())
		local at = table.find(picks, shardId)
		if at then
			table.remove(picks, at)
			setPicks(picks)
			SoundsCore.PlayClick()
			return
		end
		-- A third pick takes the place of the oldest.
		if #picks >= 2 then table.remove(picks, 1) end
		table.insert(picks, shardId)
		setPicks(picks, shardId)
		SoundsCore.PlayUINamed("UI.Mutation", "Soul")
	end,
	DropPick = function(index: number)
		if Brew.IsBusy(state) then return end
		local picks = table.clone(state.Picks())
		if not picks[index] then return end
		table.remove(picks, index)
		setPicks(picks)
		SoundsCore.PlayClick()
	end,
	Brew = function()
		setMenu(false)
		local mode = Mutate.Mode(state)
		if mode == "Buy" then
			isAwaitingPurchase = true
			isPrompting = true
			grantedAt = math.huge
			MarketplaceService:PromptProductPurchase(LocalPlayer, PotionsCore.BREW_PRODUCTS[Mutate.BuyCount(state)])
			return
		end
		local blocker = Mutate.Blocker(state)
		if blocker or isAsking then
			if blocker and not Brew.IsBusy(state) then refuse("Brew", blocker) end
			return
		end
		local picks = state.Picks()
		local count = Mutate.Count(state)
		isAsking = true
		startBrew(count)
		ClientNetworkMutation.Brew.Fire(picks[1], picks[2], count)
	end,
	SetMenu = setMenu,
	PickCount = function(count: number)
		state.BrewCount(count)
		setMenu(false)
		stir(UiClock.Now() + 0.6)
	end,
	EquipShown = function()
		local shown = state.Shown()
		if not shown then return end
		-- GOOBER's is drawn in its slot once it has flown there (Guide).
		if guide then
			ClientNetworkMutation.Equip.Fire(shown.Id)
			return
		end
		if not table.find(state.Equipped(), shown.Id) then togglePotion(shown.Id) end
	end,
	SetHowTo = setHowTo,
	Dissolve = function()
		if not state.IsDissolving() then
			setDissolving(true)
			SoundsCore.PlayClick()
			return
		end
		dissolvePicked()
	end,
	CancelDissolve = function()
		setDissolving(false)
		SoundsCore.PlayClick()
	end,
	TogglePotion = togglePotion,
	BuySlot = function(kind: number)
		local index = 0
		for at, slot in state.Slots() do
			if slot.Kind == kind then index = at end
		end
		if kind == SLOT_KINDS.Gems then
			if state.Gems() < PotionsCore.GEM_SLOT_PRICE then
				refuse(
					`Slot{index}`,
					Translate.F(
						"NOT ENOUGH GEMS: THIS SLOT COSTS {price}",
						{ price = Components.Commas(PotionsCore.GEM_SLOT_PRICE) }
					)
				)
				cannotAfford("PotionSlot")
				return
			end
			ClientNetworkMutation.BuySlot.Fire()
			uiSounds.Unlock()
			return
		end
		local passId = ShopCore.ByName.PotionSlot.GamePassId
		if passId == 0 or not ShopCore.IsOnSale(ShopCore.ByName.PotionSlot) then
			refuse(`Slot{index}`, Translate.T("THE 3RD SLOT IS NOT ON SALE YET"))
			return
		end
		MarketplaceService:PromptGamePassPurchase(LocalPlayer, passId)
	end,
	BuyBagSlot = function()
		local price = PotionsCore.BagSlotPrice(state.BagSlots())
		if not price then return end
		if state.Gems() < price then
			refuse(
				"BagSlot",
				Translate.F("NOT ENOUGH GEMS: THIS SLOT COSTS {price}", { price = Components.Commas(price) })
			)
			return
		end
		-- Heard as the slot breaks open (openBagSlots).
		ClientNetworkMutation.BuyBagSlot.Fire()
	end,
	Stir = function(seconds: number)
		stir(UiClock.Now() + seconds)
	end,
}

-- The actions the screen's pieces call: while GOOBER teaches only the press he asks for goes through, and he is told of it.
local pressed: Types.TLabActions = table.clone(actions)
for name, act in actions :: { [string]: (any, any) -> () } do
	if name == "Stir" or name == "SetHowTo" then continue end
	(pressed :: any)[name] = function(first: any, second: any)
		local current = guide
		if not current then
			if not state.IsHowToOpen() then act(first, second) end
			return
		end
		if not current.Allows(name, first) then return end
		act(first, second)
		current.Pressed(name, first)
	end
end

-- GOOBER comes to teach the first brew over the lab just opened. `isBench`: the server is asked for nothing.
local function startGuide(hasGift: boolean, isBench: boolean?)
	local gui = LocalPlayer.PlayerGui:FindFirstChild("Mutation")
	if not gui then return end
	pickTab(1)
	setDissolving(false)
	guide = Guide.New({
		State = state,
		Gui = gui,
		Select = function(button: GuiObject)
			GamepadController.SetFocus(button)
		end,
		Stir = actions.Stir,
		Take = function()
			if isBench then return end
			ClientNetworkMutation.Guide.Fire(false)
		end,
		Done = function()
			if isBench then return end
			state.GuideStage(PotionsCore.EGuide.None)
			ClientNetworkMutation.Guide.Fire(true)
		end,
		AskSkip = function(run: () -> ())
			LessonSkipController.Ask(
				EIcons.LookMiniGoober,
				Translate.Mark("You will never see it again.\nA short version stays in the ? on this screen."),
				run
			)
		end,
		IsAsking = LessonSkipController.IsOpen,
		TurnTab = function(tab: number)
			state.Tab(tab)
			state.TabAt(UiClock.Now())
			state.Unseen(0)
		end,
		Slot = function(potionId: number)
			state.Equipped({ potionId })
			state.SlottedSlot(1)
			state.SlottedAt(UiClock.Now())
		end,
	}, hasGift)
end

-- The LAB card pressed: the lab, and GOOBER in it for whoever has never brewed. The benchmark opens it with Open.
function MutationController.Visit()
	if state.IsOpen() then return end
	MutationController.Open()
	local stage = state.GuideStage()
	if stage ~= PotionsCore.EGuide.None then startGuide(stage == PotionsCore.EGuide.Owed) end
end

-- For the benchmark: HOW TO BREW opened and shut over the lab, as its button does.
MutationController.BenchHowTo = setHowTo

-- For the benchmark: the lab with GOOBER coming in and giving his shards, up to the first card he lights. Nothing is asked
-- of the server or saved, whoever runs it, and the shards drawn are taken back as it shuts.
function MutationController.BenchGuide()
	if state.IsOpen() then return end
	MutationController.Open()
	local energy, discovered = state.Energy(), state.Discovered()
	startGuide(true, true)
	local current = guide
	if not current then return end
	local destroy = current.Destroy
	current.Destroy = function()
		destroy()
		state.Energy(energy)
		state.Discovered(discovered)
	end
end

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	local design = Screen.DESIGN
	state.Scale(math.max(math.min(viewport.Y / design.Y, viewport.X / design.X), 0.01))
end

local function playDueSounds(now: number)
	for index = #dueSounds, 1, -1 do
		local due = dueSounds[index]
		if now < due.At then continue end
		table.remove(dueSounds, index)
		if state.IsOpen() then due.Play() end
	end
end

local function scheduleStep(at: number, rarity: number)
	schedule(at, function()
		uiSounds.RarityStep(rarity)
	end)
end

-- The prize at `at`, and the potions thrown out at `flyAt`.
local function scheduleLanding(at: number, rarity: number, flyAt: number)
	schedule(at, function()
		uiSounds.Reward(rarity)
	end)
	schedule(flyAt, function()
		uiSounds.Play("Throw")
	end)
end

-- EQUIP slams onto the potion's card once it has landed at `landAt`, unless it is brewed over by then, or every slot is
-- full.
local function scheduleEquip(landAt: number)
	local at = landAt + Tune.EQUIP_DELAY
	state.EquipAt(at)
	schedule(at + Tune.EQUIP_LANDS, function()
		if state.EquipAt() == at and Parts.HasFreeSlot(state) then uiSounds.Play("Stamp") end
	end)
end

-- A batch's beats: each card opening and climbing a step a rarity, the last one landing as the brew's prize (a landing
-- a card would pile up); then each potion thrown out of its own card into the POTIONS tab, one after another.
local function scheduleBatch(times: Brew.TTimes, cards: { Brew.TCard })
	local count = #cards
	for _, card in cards do
		for step = ERarities.Common, card.Rarity do
			scheduleStep(card.StartAt + card.Step * (step - ERarities.Common), step)
		end
	end
	scheduleLanding(times.LandAt, times.Rarity, times.FlyAt)
	scheduleEquip(times.LandAt)

	local lastLanding = times.FlyAt
	for index, potion in state.Batch() do
		local look: Types.TFlightLook = {
			Picture = PotionsCore.Picture(potion.Recipe),
			Color = Color3.new(1, 1, 1),
			Size = Tune.POTION_SIZE,
			Tab = 2,
			PotionId = potion.Id,
		}
		local at = times.FlyAt + Brew.FLY_STAGGER * (index - 1)
		local planned = Flight.Plan({ look }, Tray.CardAt(index, count), Screen.TabGlyphAt(2), at, 0, random)
		lastLanding = math.max(lastLanding, launch(planned, at))
	end
	stir(lastLanding + 0.8)
end

-- The brew's beats from its answer: a step for each rarity the climb passes, the prize as it lands, and its potions
-- thrown out of the flask into the POTIONS tab (Flight), rarest last off the card.
local function scheduleReveal()
	local times = Brew.Times(state)
	if not times then return end
	local cards = times.Cards
	if cards then
		scheduleBatch(times, cards)
		return
	end
	for step = ERarities.Common, times.Rarity do
		scheduleStep(Brew.StepMoment(times, step), step)
	end
	-- GOOBER's has a landing of its own.
	if guide and guide.IsTeaching() then
		stir(times.LandAt + 1)
		return
	end
	scheduleLanding(times.LandAt, times.Rarity, times.FlyAt)
	scheduleEquip(times.LandAt)

	local looks: { Types.TFlightLook } = {}
	for index, potion in state.Batch() do
		looks[index] = {
			Picture = PotionsCore.Picture(potion.Recipe),
			Color = Color3.new(1, 1, 1),
			Size = Tune.POTION_SIZE,
			Tab = 2,
			PotionId = potion.Id,
		}
	end
	local planned = Flight.Plan(looks, Mutate.FlaskAt(), Screen.TabGlyphAt(2), times.FlyAt, Brew.FLY_STAGGER, random)
	stir(launch(planned, times.FlyAt) + 0.8)
end

-- Every flight that lands is heard once, a potion or a soul, a step higher for each before it in the stream, and punches
-- its tab; a potion counts on the POTIONS badge. Flights long landed are let go, and the stream ends with the last of
-- them.
local function landFlights(now: number)
	local flights = state.Flights()
	if #flights == 0 then return end

	local landedAt = state.LandedAt()
	local hasLanded = false
	local potions = 0
	local isStale = false
	for _, flight in flights do
		if now >= flight.LandAt + Tune.LANDED_KEEP then isStale = true end
		if landed[flight] or now < flight.LandAt then continue end
		landed[flight] = true
		landedCount += 1
		if not hasLanded then
			hasLanded = true
			landedAt = table.clone(landedAt)
		end
		landedAt[flight.Tab] = now
		if flight.PotionId ~= 0 then
			potions += 1
		end
	end
	if hasLanded then
		vide.batch(function()
			state.LandedAt(landedAt)
			if potions > 0 and state.Tab() ~= 2 then state.Unseen(state.Unseen() + potions) end
		end)
		if potions > 0 then
			uiSounds.Land("PotionIn", landedCount - 1, -2)
		else
			local step = math.min(landedCount, Tune.LANDING_STEPS)
			SoundsCore.PlayUIClimb("UI.Mutation", "Soul", 1 + Tune.LANDING_STEP * step)
		end
	end
	if not isStale then return end

	local kept = table.create(#flights)
	for _, flight in flights do
		if now < flight.LandAt + Tune.LANDED_KEEP then
			table.insert(kept, flight)
		else
			landed[flight] = nil
		end
	end
	if #kept == 0 then landedCount = 0 end
	state.Flights(kept)
end

-- Whether a dissolved card is done: crunched and its potion taken by the server, or never taken and put back.
local function isLeft(potionId: number, at: number, now: number): boolean
	local age = now - at
	if age < Potions.CRUNCH then return false end
	return age > Tune.LEAVING_TIMEOUT or potionById(potionId) == nil
end

-- Lets go of the dissolved cards that are done; the rest stay drawn.
local function releaseLeaving(now: number)
	local leaving = state.Leaving()
	local isAnyLeft = false
	for potionId, entry in leaving do
		if not isLeft(potionId, entry.At, now) then continue end
		isAnyLeft = true
		break
	end
	if not isAnyLeft then return end

	local kept = {}
	for potionId, entry in leaving do
		if not isLeft(potionId, entry.At, now) then kept[potionId] = entry end
	end
	state.Leaving(kept)
end

-- Brews just bought are brewed once they have arrived and Roblox's dialog is down, as the shop's receipt waits for it:
-- the brew never starts under the dialog's confirmation.
local function brewBought(now: number)
	if grantedAt == math.huge then return end
	if isPrompting and now - grantedAt < Tune.MAX_DIALOG_WAIT then return end
	if not state.IsOpen() or Mutate.Mode(state) ~= "Brew" then return end
	isAwaitingPurchase = false
	isPrompting = false
	actions.Brew()
end

MutationController.OnStart = function()
	-- On a pad: the selection on its first card as it opens, B shuts it, LB / RB turn its tabs.
	GamepadController.Screen({
		IsOpen = MutationController.IsOpen,
		-- B: HOW TO BREW first, or GOOBER's SKIP.
		Close = function()
			local current = guide
			if state.IsHowToOpen() then
				setHowTo(false)
			elseif current then
				current.Skip()
			else
				MutationController.Close()
			end
		end,
		Bench = { Open = MutationController.Open },
		First = GamepadController.FirstIn("Mutation", { "Energy*", "Slot*", "Exit" }),
		Prev = function()
			MutationController.TurnTab(-1)
		end,
		Next = function()
			MutationController.TurnTab(1)
		end,
		Root = GamepadController.RootOf("Mutation"),
		Gui = "Mutation",
		Tabs = { First = "Tab1", Last = "Tab2" },
		Keys = {
			{
				Key = Enum.KeyCode.ButtonX,
				Button = { "Brew" },
				Press = function()
					if state.Tab() == 1 then pressed.Brew() end
				end,
			},
		},
	})
	vide.mount(function()
		local isDrawn = vide.derive(function(): boolean
			return state.IsOpen() or state.Now() - state.ToggledAt() < Tune.LEAVE_SECONDS
		end)

		return create("ScreenGui")({
			Name = "Mutation",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = Tune.DISPLAY_ORDER,
			Enabled = isDrawn,
			create("Frame")({
				Name = "Root",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(Screen.DESIGN.X, Screen.DESIGN.Y),
				BackgroundTransparency = 1,
				create("UIScale")({ Scale = state.Scale }),
				Kept.Show(isDrawn, function(): { any }
					return Screen.Build(state, pressed)
				end),
			}),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"))

	RunService.PreRender:Connect(frameLabel("MutationController", function()
		local now = UiClock.Now()
		local realNow = os.clock()
		-- While BREW can go, the light crosses it now and then: its clock wakes for the crossing.
		if state.IsOpen() and state.Tab() == 1 and now >= nextCallAt then
			nextCallAt = now + Tune.CALL_PERIOD
			if Mutate.Mode(state) == "Brew" then
				state.CalledAt(now)
				stir(now + 1)
			end
		end
		local current = guide
		if current and not current.Step() then dropGuide() end
		landFlights(now)
		releaseLeaving(now)
		if #dueSounds > 0 then playDueSounds(now) end
		if isAwaitingPurchase then brewBought(realNow) end
		if state.IsOpen() and realNow >= nextClockAt then
			nextClockAt = realNow + 1
			state.Clock(os.time())
		end
	end))

	-- On a pad the selection goes to GOT IT with the card, and back with it.
	vide.root(function()
		vide.effect(function()
			if not state.IsHowToOpen() then return end
			vide.cleanup(vide.untrack(function()
				return GamepadController.PushFocus(GamepadController.FirstIn("Mutation", { "GotIt" }))
			end))
		end)
	end)

	local camera = Workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	updateScale()

	state.Gems(ProfileController.Gems)
	ProfileController.OnChanged:Connect(function()
		state.Gems(ProfileController.Gems)
	end)

	task.spawn(function()
		local ok, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, LocalPlayer)
		if not ok or policy.ArePaidRandomItemsRestricted then return end
		state.CanBuyBrew(true)
	end)
end

-- What GOOBER's first brew sounds and is drawn with, fetched only for whoever it waits for.
local hasWarmed = false
local function warmGuide()
	if hasWarmed then return end
	hasWarmed = true
	TypedLine.Warm(Theme.Font.Display)
	Guide.Warm()
	local sounds = ReplicatedStorage.Sounds
	local lines = sounds.Voices.Goober
	warmAssets.Set("BrewGuide", {}, {}, {}, nil, {
		sounds.UI.Welcome,
		lines.Ready,
		lines.OnMe,
		lines.TryIt,
		lines.ThatWeapon,
		lines.BiggerPop,
		lines.OnMeAgain,
		lines.YourCall,
	})
end

ServerNetworkMutation.Sync.On(function(lab)
	local discovered, energy = {}, {}
	for _, shardId in lab.Discovered do
		discovered[shardId] = true
	end
	for index, shardId in lab.EnergyIds do
		energy[shardId] = lab.EnergyCounts[index]
	end
	local potions = table.create(#lab.PotionIds)
	for index, potionId in lab.PotionIds do
		potions[index] = {
			Id = potionId,
			Recipe = lab.PotionRecipes[index],
			Rarity = lab.PotionRarities[index],
			Matches = lab.PotionMatches[index],
		}
	end
	local slots = table.create(#lab.SlotKinds)
	for index, kind in lab.SlotKinds do
		slots[index] = { Kind = kind, IsOpen = lab.SlotsOpen[index] }
	end
	local found = {}
	for index, recipeId in lab.FoundIds do
		found[recipeId] = { Brewed = lab.FoundCounts[index], IsNew = lab.FoundNew[index] }
	end

	local equipped = lab.Equipped
	if guide then
		-- Gifts still in the air, and a potion still on its way to its slot, are not there yet.
		guide.Hold(energy, discovered, lab.Guide ~= PotionsCore.EGuide.Owed)
		if guide.IsHoldingSlot() then equipped = {} end
	end
	if lab.Guide ~= PotionsCore.EGuide.None then warmGuide() end

	vide.batch(function()
		state.GuideStage(lab.Guide)
		state.Discovered(discovered)
		state.Energy(energy)
		state.Potions(potions)
		state.Equipped(equipped)
		state.BagSlots(lab.BagSlots)
		if knownBagSlots and lab.BagSlots > knownBagSlots then openBagSlots(knownBagSlots, lab.BagSlots) end
		knownBagSlots = lab.BagSlots
		state.Slots(slots)
		state.BrewsLeft(lab.BrewsLeft)
		state.BrewsPerDay(lab.BrewsPerDay)
		state.BrewsBackAt(os.time() + lab.SecondsLeft)
		state.Luck(lab.Luck)
		-- A recipe the index has shown found this session stays shown, whatever an older Sync says.
		local seen = state.Found()
		for recipeId, entry in found do
			local was = seen[recipeId]
			if was and not was.IsNew then entry.IsNew = false end
		end
		state.Found(found)
	end)

	if isAwaitingPurchase and grantedAt == math.huge and lab.BrewsLeft > 0 then
		grantedAt = os.clock()
		brewBought(grantedAt)
	end
end)

-- Every Brew is answered: the potions made (the Sync before it carried them), or none refused. The card shows the
-- rarest; it is new when this batch was the recipe's first.
ServerNetworkMutation.Brewed.On(function(potionIds: { number })
	isAsking = false
	local batch = {}
	for _, potionId in potionIds do
		local potion = potionById(potionId)
		if potion then table.insert(batch, potion) end
	end
	if #batch == 0 then
		settleBrew()
		if guide then guide.Answered(nil, nil) end
		if #potionIds == 0 then refuse("Brew", Translate.T("THE BREW FIZZLED: CHECK YOUR SHARDS AND BREWS")) end
		return
	end

	table.sort(batch, function(a, b)
		if a.Rarity ~= b.Rarity then return a.Rarity < b.Rarity end
		return a.Id < b.Id
	end)
	local best = batch[#batch]
	local found = state.Found()[best.Recipe]
	vide.batch(function()
		state.BrewedId(best.Id)
		state.Shown(best)
		state.Batch(batch)
		state.IsShownNew(found ~= nil and found.Brewed == #batch)
		state.AnsweredAt(UiClock.Now())
	end)
	scheduleReveal()
	if guide then guide.Answered(best, Brew.Times(state)) end
end)

-- Every Dissolve is answered: what went (the cards already crunched on the guess), or none when it was refused.
ServerNetworkMutation.Dissolved.On(function(potionIds: { number })
	if #potionIds > 0 then return end
	state.Leaving({})
	state.GainedAt(-math.huge)
	refuse("Dissolve", Translate.T("THOSE POTIONS COULD NOT BE DISSOLVED"))
end)

MarketplaceService.PromptProductPurchaseFinished:Connect(
	function(userId: number, productId: number, isPurchased: boolean)
		if userId ~= LocalPlayer.UserId or not brewProducts[productId] then return end
		isPrompting = false
		if not isPurchased then
			isAwaitingPurchase = false
			return
		end
		brewBought(os.clock())
	end
)

return Ignis.Register(MutationController)
