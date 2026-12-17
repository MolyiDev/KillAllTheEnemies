-- The black market on a client (BlackMarketCore, PlanBlackMarket.md section 12): the cave's show (Lair: the Spider Queen,
-- her six cocoons and the customer she holds; Mist: the mist in its door; both drawn only while this player is near the
-- cave), every player's visit to her (Visit: taken as their body walks into the mist or called in from a weapon's slab,
-- held while they choose, sent out again: the server's word, BlackMarket.Grab and Let; this player's own walk in and
-- way out are begun here at once and told the server), the WEB OF FORTUNE screen, which is up while she holds this player
-- (its ALL page alone where she cannot take them), and the buys and the restock asked of the server. The stock is never sent:
-- it is worked out here from the server's clock, and BlackMarket.Sync brings only what the clock cannot say (a restock
-- of this player's own).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local MutationController = require(script.Parent.MutationController)
local WeaponsController = require(script.Parent.WeaponsController)
local BlackMarketCore = require(ReplicatedStorage.GlobalShared.Core.BlackMarketCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local LairCore = require(ReplicatedStorage.Shared.Core.LairCore)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local cannotAfford = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.cannotAfford)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TData = require(ReplicatedStorage.Types.TData)
local Lair = require(script.Lair)
local Lens = require(script.Lens)
local Mist = require(script.Mist)
local Screen = require(script.Screen)
local Timing = require(script.Timing)
local Types = require(script.Types)
local Veil = require(script.Veil)
local Visit = require(script.Visit)

local ServerNetworkBlackMarket = NetworkMeta.Server.BlackMarket
local ClientNetworkBlackMarket = NetworkMeta.Client.BlackMarket
local LocalPlayer = Players.LocalPlayer
local create = vide.create
local source = vide.source

local BlackMarketController = {}

-- The screen asked for (she holds this player and the screen is not up): the lobby opens it unless a screen the player
-- opened is up.
BlackMarketController.Asked = Signal.new()

local Tune = table.freeze({
	DISPLAY_ORDER = 5,
	LEAVE_SECONDS = ScreenMotion.LEAVE_SECONDS,
	MOTION_SECONDS = 2.2,
	-- A Buy the server has not answered by then is let go, so the cards never stay locked.
	BUY_WAIT = 6,
	-- A walk into the mist the server has not taken by then was refused: the body is given back. A call from the
	-- weapons screen not answered by then opens the ALL page where the player stands.
	CONFIRM_WAIT = 2.5,
	SUMMON_WAIT = 2.5,
	-- A jump lets go of her only once she has had the body this long: the presses mashed on the way in are not meant.
	JUMP_AFTER = 1,
})
local state: Types.TState = {
	Scale = source(1),
	Now = source(UiClock.Now()),
	IsOpen = source(false),
	ToggledAt = source(-math.huge),
	Stock = source({} :: { TData.TGun }),
	DealtAt = source(-math.huge),
	LeftAt = source(-math.huge),
	Levels = WeaponsController.Levels,
	Energy = MutationController.Energy,
	Picked = source(0),
	Pending = source(0),
	SoldGun = source(0),
	SoldAt = source(-math.huge),
	Refused = source(0),
	RefusedAt = source(-math.huge),
	SecondsLeft = source(0),
	MythicIn = source(0),
	LegendaryIn = source(0),
	CanRestock = source(false),
	IsOwnStock = source(false),
	Tab = source(1),
	TabAt = source(-math.huge),
	IsAway = source(false),
	Focus = source(0),
	RobuxGun = source(0),
	RobuxAt = source(-math.huge),
}

local stir = UiClock.Motion(state.Now)
local lair = Lair.New()
local lens = Lens.New()
local mist = Mist.New()
local veil = Veil.New()
-- What the server last said: the half hours its stock is ahead of the clock's, and this player's own restock.
local windowOffset = 0
local ownWindow = 0
local ownStock: { TData.TGun } = {}
-- The half hour the stock on show is of, and whether a stock has been shown yet (the first is simply there; every
-- later one she spins). A spun six waits for its cards' deal (UI time) while the old cards leave.
local shownWindow = -1
local hasStock = false
local nextStock: { TData.TGun }? = nil
local nextStockAt = 0
-- The owned flags the lair was last told, as one string.
local ownedKey = ""
-- The window the countdowns were last worked out for.
local aheadWindow = -1
-- SwitchesCore.Version as they were worked out.
local aheadVersion = 0
local nextSecondAt = 0
-- When the screen may next be asked for.
local askScreenAt = 0
local pendingUntil = 0
-- Sounds still to play, each at its moment on os.clock().
local dueSounds: { { At: number, Group: string, Name: string } } = {}
local selfRoot: BasePart? = nil
-- Whether the server has said what it knows of this player's market: their profile is loaded, so she may take them.
local hasSynced = false
-- A weapon whose slab called this player in, the screen to open on it; whether the server is still to be asked (once the
-- mist covers the screen, so the body is never seen go), and until when its answer is waited for (os.clock()).
local summonGun = 0
local isSummonAsked = false
local summonUntil = 0
local padFirst = GamepadController.FirstIn("BlackMarket", { "Card1", "All1", "Exit" })
-- Every visit there is, this player's included, and which that is; whether it is on (for the lobby's HUD), whether its
-- camera has been taken, and whether this player asked to leave.
local visits: { [Player]: Visit.TVisit } = {}
local own: Visit.TVisit? = nil
local isVisiting = source(false)
local hasCamera = false
local wantsOut = false
-- What each player last bought: what they come out holding up.
local lastSold: { [Player]: TData.TGun } = {}

-- Whether the screen is up. Reads a vide source, so a view that calls it follows it.
function BlackMarketController.IsOpen(): boolean
	return state.IsOpen()
end

local function open(tab: number, isAway: boolean, focus: number)
	vide.batch(function()
		state.IsOpen(true)
		state.ToggledAt(UiClock.Now())
		state.Tab(tab)
		state.TabAt(-math.huge)
		state.IsAway(isAway)
		state.Focus(focus)
	end)
	stir(UiClock.Now() + Tune.MOTION_SECONDS)
	CameraController.SetMouseFreed("BlackMarket", true)
	SoundsCore.PlayUINamed("UI.UpgradePick", "Open")
end

-- Whether this player is on a visit to her, from being taken to standing on the plaza again. Reads a vide source.
function BlackMarketController.IsVisiting(): boolean
	return isVisiting()
end

-- Whether she has this player now and is not sending them out.
local function isHeld(): boolean
	local visit = own
	return visit ~= nil and (visit.Stage == "Held" or visit.Stage == "Inside") and not wantsOut
end

-- Opens the screen on the cocoons, or on the weapon that called this player in: its cocoon if it hangs in one, else
-- its card on the ALL page. Only in her legs: the stock is her web's.
function BlackMarketController.Open()
	if state.IsOpen() or not isHeld() then return end
	local gunId = summonGun
	summonGun = 0
	local index = 0
	for at, gun in state.Stock() do
		if gun.Id == gunId then index = at end
	end
	if gunId ~= 0 and index == 0 then
		open(2, false, gunId)
		return
	end
	open(1, false, 0)
	if index ~= 0 then
		state.Picked(index)
		Lair.Pick(lair, index)
	end
end

-- Opens the ALL page wherever the player stands, on weapon `gunId`: a weapon's slab where she cannot take them. The
-- player opened this one, so a pad's selection goes to its cards at once.
function BlackMarketController.OpenAll(gunId: number)
	if state.IsOpen() then return end
	open(2, not isHeld(), gunId)
end

function BlackMarketController.Close()
	if not state.IsOpen() then return end
	vide.batch(function()
		state.IsOpen(false)
		state.ToggledAt(UiClock.Now())
		state.Picked(0)
	end)
	Lair.Pick(lair, 0)
	stir(UiClock.Now() + Tune.MOTION_SECONDS)
	CameraController.SetMouseFreed("BlackMarket", false)
end

-- Whether she can take this player now: a cave in this place, a body standing free, their profile loaded, no visit.
local function canBeTaken(): boolean
	local root = selfRoot
	return LairCore.IS_BUILT
		and SwitchesCore.IsSystemOn(ESystems.BlackMarket)
		and hasSynced
		and own == nil
		and root ~= nil
		and not root.Anchored
end

-- A weapon's slab on the weapons screen asks for her: the mist rolls over the screen and the server takes the body to
-- her legs, the screen opening on that weapon. False where she cannot take them now: the lobby opens the ALL page.
function BlackMarketController.Summon(gunId: number): boolean
	if not canBeTaken() then return false end
	if os.clock() < summonUntil then return true end
	summonGun = gunId
	summonUntil = os.clock() + Tune.SUMMON_WAIT
	isSummonAsked = true
	Veil.Cover(veil)
	return true
end

local function playLater(at: number, group: string, name: string)
	table.insert(dueSounds, { At = at, Group = group, Name = name })
end

local function refuse(index: number)
	vide.batch(function()
		state.Refused(index)
		state.RefusedAt(UiClock.Now())
	end)
	stir(UiClock.Now() + 0.6)
	SoundsCore.PlayUINamed("UI.UpgradePick", "Denied")
end

local function indexOf(gunId: number): number
	for index, gun in state.Stock() do
		if gun.Id == gunId then return index end
	end
	return 0
end

-- What the six cocoons hold for this player now, and whether each is owned.
local function stockNow(): ({ TData.TGun }, number)
	local window = BlackMarketCore.WindowAt(Workspace:GetServerTimeNow()) + windowOffset
	if ownWindow == window and #ownStock > 0 then return ownStock, window end
	return BlackMarketCore.Stock(window), window
end

local function ownedFlags(guns: { TData.TGun }): { boolean }
	local levels = WeaponsController.Levels()
	local owned = table.create(#guns)
	for index, gun in guns do
		owned[index] = levels[gun.Id] ~= nil
	end
	return owned
end

-- The countdowns to the guaranteed Mythic and Legendary, worked out again only on a new half hour.
local function refreshAhead()
	local window = BlackMarketCore.WindowAt(Workspace:GetServerTimeNow()) + windowOffset
	if window == aheadWindow and SwitchesCore.Version == aheadVersion then return end
	aheadWindow, aheadVersion = window, SwitchesCore.Version
	state.MythicIn(BlackMarketCore.GuaranteedIn(window, ERarities.Mythic))
	state.LegendaryIn(BlackMarketCore.GuaranteedIn(window, ERarities.Legendary))
end

-- Reads the stock again: a new half hour, a restock of this player's own or one run out is a new six, spun by her if
-- this player can see it and has seen a stock before; anything less only marks what is owned.
local function refreshStock()
	local guns, window = stockNow()
	local shown = nextStock or state.Stock()
	local isSame = #shown == #guns and window == shownWindow
	for index, gun in guns do
		if shown[index] ~= gun then isSame = false end
	end
	local isOwn = guns == ownStock
	if state.IsOwnStock() ~= isOwn then state.IsOwnStock(isOwn) end
	if isSame then
		-- Only what is owned can have changed: told to the lair when it has.
		local owned = ownedFlags(guns)
		local key = ""
		for _, isOwned in owned do
			key ..= if isOwned then "1" else "0"
		end
		if key ~= ownedKey then
			ownedKey = key
			Lair.SetStock(lair, guns, owned, false, os.clock())
		end
		return
	end

	-- New cocoons wait for the show she is in the middle of.
	local isSpun = hasStock and isHeld()
	if isSpun and Lair.IsBusy(lair, os.clock()) then return end
	hasStock = true
	shownWindow = window
	local now = UiClock.Now()
	vide.batch(function()
		state.Pending(0)
		state.Picked(0)
		if isSpun then
			-- The old cards leave as their cocoons go up; the new are dealt as hers come down.
			state.LeftAt(now + Timing.REEL_AT)
		else
			state.Stock(table.clone(guns))
			state.DealtAt(now)
		end
	end)
	nextStock = if isSpun then table.clone(guns) else nil
	nextStockAt = now + Timing.DEALT
	Lair.Pick(lair, 0)
	ownedKey = ""
	Lair.SetStock(lair, guns, ownedFlags(guns), isSpun, os.clock())
	stir((if isSpun then nextStockAt else now) + Tune.MOTION_SECONDS)
end

-- A spun six's cards, dealt once the old have gone and her new cocoons are down.
local function dealNextStock()
	local guns = nextStock
	if not guns or UiClock.Now() < nextStockAt then return end
	nextStock = nil
	vide.batch(function()
		state.Stock(guns)
		state.DealtAt(nextStockAt)
	end)
end

local actions: Types.TActions = {
	-- Shut by the player. On the cocoons that is the way out: she sends them off.
	Close = function()
		if not state.IsAway() then wantsOut = own ~= nil end
		BlackMarketController.Close()
	end,
	Pick = function(index: number)
		if state.Picked() == index then return end
		state.Picked(index)
		Lair.Pick(lair, index)
	end,
	Leave = function(index: number)
		if index == 0 or state.Picked() ~= index then return end
		state.Picked(0)
		Lair.Pick(lair, 0)
	end,
	-- Checked here first only to answer at once: the server checks it again.
	Buy = function(index: number)
		local gun = state.Stock()[index]
		if not gun or nextStock or state.Pending() ~= 0 or WeaponsController.Levels()[gun.Id] then return end
		if not ShardsCore.Covers(MutationController.Energy(), BlackMarketCore.PriceOf(gun)) then
			refuse(index)
			cannotAfford("MarketWeapon", gun.Id)
			return
		end
		state.Pending(gun.Id)
		pendingUntil = os.clock() + Tune.BUY_WAIT
		ClientNetworkBlackMarket.Buy.Fire(gun.Id)
	end,
	PickTab = function(index: number)
		if state.Tab() == index then return end
		vide.batch(function()
			state.Tab(index)
			state.TabAt(UiClock.Now())
			state.Focus(0)
			state.Picked(0)
		end)
		Lair.Pick(lair, 0)
		stir(UiClock.Now() + Tune.MOTION_SECONDS)
		SoundsCore.PlayUINamed("UI.UpgradePick", "Deal")
	end,
	BuyRobux = function(gunId: number)
		local gun = DataCore.Weapons.ById[gunId]
		local robux = if gun then BlackMarketCore.ROBUX[gun.Name] else nil
		if not robux or robux.Product == 0 or WeaponsController.Levels()[gunId] then return end
		if not BlackMarketCore.IsForRobux(gun) then return end
		MarketplaceService:PromptProductPurchase(LocalPlayer, robux.Product)
	end,
	Restock = function()
		if not state.CanRestock() or BlackMarketCore.RESTOCK_PRODUCT == 0 then return end
		MarketplaceService:PromptProductPurchase(LocalPlayer, BlackMarketCore.RESTOCK_PRODUCT)
	end,
}

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	local design = Screen.DESIGN
	state.Scale(math.max(math.min(viewport.Y / design.Y, viewport.X / design.X), 0.01))
end

-- The camera while this player visits her, turning to what she does while she holds them (Lens): handed back as the
-- visit ends.
local function viewStep(dt: number): (CFrame, number)
	local visit = own
	if not visit then return Workspace.CurrentCamera.CFrame, Workspace.CurrentCamera.FieldOfView end
	local now = os.clock()
	local back, backFov = CameraController.ReturnPose()
	local view, fov, isBack = Visit.View(visit, now, back, backFov)
	view, fov = Lens.Apply(lens, lair, view, fov, visit.Stage == "Held" and not visit.IsLet, dt, now)
	if isBack and hasCamera then
		hasCamera = false
		own = nil
		isVisiting(false)
		CameraController.Script(nil)
	end
	return view, fov
end

-- Ends this player's visit at once: their body is gone, or was taken elsewhere.
local function dropOwn()
	local visit = own
	if not visit then return end
	Visit.Drop(visit, lair)
	visits[visit.Player] = nil
	own = nil
	wantsOut = false
	isVisiting(false)
	-- Stopped here for a walk the server never took: given back (one it took, it holds or frees itself).
	if not visit.IsConfirmed and selfRoot then selfRoot.Anchored = false end
	BlackMarketController.Close()
	if hasCamera then
		hasCamera = false
		CameraController.Script(nil)
	end
end

local function stepVisits(isDrawn: boolean, now: number)
	local isInside = own ~= nil
	for player, visit in visits do
		if visit.Character.Parent == nil then
			if visit == own then
				dropOwn()
			else
				Visit.Drop(visit, lair)
				visits[player] = nil
			end
			continue
		end
		Visit.Step(visit, lair, isDrawn and not isInside, now)
		if visit.HasCrossed then
			visit.HasCrossed = false
			if visit == own or not isInside then Mist.Puff(mist) end
		end
		if visit.Stage == "Done" then visits[player] = nil end
	end

	-- Asked to leave: on the way out as soon as she is done with what she is doing, and the server told.
	local visit = own
	if not visit or not wantsOut or visit.Stage ~= "Held" or not visit.IsConfirmed or Lair.IsBusy(lair, now) then
		return
	end
	wantsOut = false
	Visit.Let(visit, lair, visit.HasBought, lastSold[LocalPlayer], now)
	ClientNetworkBlackMarket.Leave.Fire()
end

-- This player's own visit from `now`, its camera taken: begun here for a walk in (`isConfirmed` false: the server is
-- told after), or on the server's word.
local function beginOwn(character: Model, way: Visit.TWay, isConfirmed: boolean, now: number)
	local visit = Visit.Take(LocalPlayer, character, way, true, lair, now)
	visit.IsConfirmed = isConfirmed
	visits[LocalPlayer] = visit
	own = visit
	wantsOut = false
	isVisiting(true)
	hasCamera = true
	Lens.Reset(lens)
	CameraController.Script(viewStep)
end

-- This player's body walks into the mist: she has it on her thread before anybody could see it go, the camera goes in
-- after it, and the server is told.
local function walkIn(now: number)
	local root, character = selfRoot, LocalPlayer.Character
	if not root or not character then return end
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
	beginOwn(character, "Walk", false, now)
	ClientNetworkBlackMarket.Enter.Fire()
end

-- The server took this player: begun here already for a walk in (now sure), or the call from the weapons screen, under
-- the mist that covers the screen.
local function taken(way: Visit.TWay, now: number)
	local visit = own
	if visit then
		visit.IsConfirmed = true
		return
	end
	local character = LocalPlayer.Character
	if not character then return end

	-- Drawn now, so she is there to catch the body on this frame.
	if not Lair.IsDrawn(lair) then Lair.SetDrawn(lair, true) end
	if not Mist.IsDrawn(mist) then Mist.SetDrawn(mist, true, true) end
	beginOwn(character, way, true, now)
	if way == "Called" then
		summonUntil = 0
		Veil.Clear(veil)
	end
end

local function update()
	local now = os.clock()

	-- The cave's show is drawn while this player's body is near it, behind the mist in its door.
	local root = selfRoot
	local isDrawn = own ~= nil or (root ~= nil and LairCore.IS_BUILT and LairCore.IsNear(root.Position))
	if isDrawn ~= Lair.IsDrawn(lair) then Lair.SetDrawn(lair, isDrawn) end
	if isDrawn ~= Mist.IsDrawn(mist) then Mist.SetDrawn(mist, isDrawn, false) end
	Mist.SetSolid(mist, not hasSynced)
	-- Checked every frame on this client's own body, so she has it the moment it is out of sight.
	if root and isDrawn and canBeTaken() and LairCore.IsPastMist(root.Position) then walkIn(now) end
	Mist.SetClear(mist, own ~= nil and Visit.IsMistOpen(own, now), now)

	-- The server never took them.
	local visit = own
	if visit and not visit.IsConfirmed and now - visit.StageAt > Tune.CONFIRM_WAIT then dropOwn() end
	if isSummonAsked and Veil.IsCovered(veil) then
		isSummonAsked = false
		summonUntil = now + Tune.SUMMON_WAIT
		ClientNetworkBlackMarket.Visit.Fire()
	end
	if summonUntil > 0 and now >= summonUntil and own == nil then
		summonUntil, isSummonAsked = 0, false
		Veil.Clear(veil)
		local gunId = summonGun
		summonGun = 0
		BlackMarketController.OpenAll(gunId)
	end

	if now >= nextSecondAt then
		nextSecondAt = now + 0.25
		local left = math.ceil(BlackMarketCore.SecondsLeft(Workspace:GetServerTimeNow()))
		if state.SecondsLeft() ~= left then state.SecondsLeft(left) end
		refreshStock()
		refreshAhead()
		if state.Pending() ~= 0 and now >= pendingUntil then state.Pending(0) end
	end
	dealNextStock()
	-- Asked again while it is not up: a screen the player opened is left alone, and hers comes once it has shut.
	if visit and isHeld() and not state.IsOpen() and now >= askScreenAt then
		if visit.Stage == "Held" or visit.SnatchFrom + now - visit.StageAt >= Timing.SCREEN_AT then
			askScreenAt = now + 0.25
			BlackMarketController.Asked:Fire()
		end
	end

	for index = #dueSounds, 1, -1 do
		local due = dueSounds[index]
		if now < due.At then continue end
		table.remove(dueSounds, index)
		SoundsCore.PlayUINamed(due.Group, due.Name)
	end

	-- She first: what she carries is where her bones are now.
	Lair.Step(lair, own ~= nil or not Mist.IsShut(mist), now)
	stepVisits(isDrawn, now)
	Mist.Step(mist, now)
end

-- The next cocoon over from the one picked, `by` places along: the body cannot walk, so its keys walk the cards.
local function walk(by: number)
	local count = #state.Stock()
	if count == 0 then return end
	local from = state.Picked()
	actions.Pick(if from == 0 then (if by > 0 then 1 else count) else (from - 1 + by) % count + 1)
end

-- LB / RB (pushed only while the screen is up): the tab over, as a press on it, only while its tabs are drawn and can be
-- pressed (not away from her, not through a sale's show).
local function turnTab(by: number)
	if state.IsAway() or Screen.IsHushed(state, UiClock.Now()) then return end
	actions.PickTab((state.Tab() - 1 + by) % 2 + 1)
end

BlackMarketController.OnStart = function()
	-- Up only while the body is held or the player asked for it, so the pad's selection goes to its cards at once.
	GamepadController.Screen({
		IsOpen = BlackMarketController.IsOpen,
		Close = actions.Close,
		Bench = { Open = BlackMarketController.Open },
		First = padFirst,
		Prev = function()
			turnTab(-1)
		end,
		Next = function()
			turnTab(1)
		end,
		Root = GamepadController.RootOf("BlackMarket"),
		Gui = "BlackMarket",
		Tabs = { First = "Tab1", Last = "Tab2" },
	})
	UserInputService.InputBegan:Connect(function(input: InputObject, isTaken: boolean)
		if isTaken or not state.IsOpen() or state.IsAway() or state.Tab() ~= 1 or not isHeld() then return end
		if Lair.IsBusy(lair, os.clock()) then return end
		if input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.Left then
			walk(-1)
		elseif input.KeyCode == Enum.KeyCode.D or input.KeyCode == Enum.KeyCode.Right then
			walk(1)
		elseif input.KeyCode == Enum.KeyCode.Space and own and os.clock() - own.StageAt > Tune.JUMP_AFTER then
			-- A jump is a try to get away (read as the key: the lobby switches the body's controls off under a screen).
			if own.Stage == "Held" then actions.Close() end
		end
	end)

	vide.mount(function()
		local isDrawn = vide.derive(function(): boolean
			return state.IsOpen() or state.Now() - state.ToggledAt() < Tune.LEAVE_SECONDS
		end)

		return create("ScreenGui")({
			Name = "BlackMarket",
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
				vide.show(isDrawn, function()
					local pieces = Screen.Build(state, actions)
					-- vide unparents what a branch returned after its cleanup: destroyed later, never in it.
					vide.cleanup(function()
						for _, piece in pieces do
							if typeof(piece) == "Instance" then task.defer(piece.Destroy, piece) end
						end
					end)
					return pieces
				end),
			}),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"))

	updateScale()
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	RunService.PreRender:Connect(frameLabel("BlackMarketController", update))
end

BlackMarketController.OnSelfCharacterAdded = function(character)
	selfRoot = character.HumanoidRootPart
end :: TCharacterEvents.OnSelfCharacterAdded

BlackMarketController.OnSelfCharacterRemoving = function()
	selfRoot = nil
	dropOwn()
end :: TCharacterEvents.OnSelfCharacterRemoving

BlackMarketController.OnPlayerDisconnected = function(player: Player)
	lastSold[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

ServerNetworkBlackMarket.Sync.On(function(offset: number, window: number, ids: { number }, isOffered: boolean)
	windowOffset = offset
	ownWindow = window
	ownStock = table.create(#ids)
	for index, gunId in ids do
		ownStock[index] = DataCore.Weapons.ById[gunId]
	end
	state.CanRestock(isOffered)
	hasSynced = true
	refreshStock()
end)

ServerNetworkBlackMarket.Bought.On(function(gunId: number)
	local asked = state.Pending()
	state.Pending(0)
	local index = indexOf(if gunId ~= 0 then gunId else asked)
	if gunId == 0 then
		if index ~= 0 then refuse(index) end
		return
	end
	-- Bought in her legs: they leave down her line with it.
	if own then own.HasBought = true end

	-- The sale: she hauls the cocoon up and cuts it open, and its weapon falls into the held body's hands; the cards
	-- stand aside for it, and OWNED falls as they come back.
	local gun = DataCore.Weapons.ById[gunId]
	local now = os.clock()
	local isBest = gun ~= nil and (gun.Rarity == "Legendary" or gun.Rarity == "Mythic")
	-- Bought for Robux on the ALL page: its card is stamped there, with no show over the cards.
	if index == 0 or state.Tab() ~= 1 or not state.IsOpen() then
		vide.batch(function()
			state.RobuxGun(gunId)
			state.RobuxAt(UiClock.Now())
		end)
		stir(UiClock.Now() + Tune.MOTION_SECONDS)
		SoundsCore.PlayUINamed("UI.UpgradePick", if isBest then "RevealLegendary" else "RevealEpic")
		return
	end

	vide.batch(function()
		state.SoldGun(gunId)
		state.SoldAt(UiClock.Now())
	end)
	stir(UiClock.Now() + Timing.SALE + 1.5)
	Lair.Sell(lair, index, now)
	local rarity = if gun then (Theme.Rarities :: any)[gun.Rarity] else nil
	playLater(now + Timing.CUT_AT, "UI.UpgradePick", if isBest then "RevealLegendary" else "RevealEpic")
	if rarity then playLater(now + Timing.CATCH, "UI.UpgradePick", rarity.Pick) end
end)

-- Somebody else's buy: if that weapon hangs in this player's lair too, she strikes and its cocoon swings.
ServerNetworkBlackMarket.Sold.On(function(player: Player, gunId: number)
	lastSold[player] = DataCore.Weapons.ById[gunId]
	if player == LocalPlayer or not Lair.IsSeen(lair) then return end
	local index = indexOf(gunId)
	if index ~= 0 then Lair.Stir(lair, index, os.clock()) end
end)

-- The server has somebody (`way`: 0 walked into the mist, 1 called in from the weapons screen; a call is only asked once
-- the mist covers the screen), and lets them go again.
ServerNetworkBlackMarket.Grab.On(function(player: Player, way: number)
	local taking: Visit.TWay = if way == 0 then "Walk" else "Called"
	if player == LocalPlayer then
		taken(taking, os.clock())
		return
	end

	local character = player.Character
	if not character then return end
	local before = visits[player]
	if before then Visit.Drop(before, lair) end
	visits[player] = Visit.Take(player, character, taking, false, lair, os.clock())
end)

ServerNetworkBlackMarket.Let.On(function(player: Player, way: number)
	local visit = visits[player]
	if way == 0 then
		-- Refused, or taken elsewhere: a call waiting under the mist is given up too.
		if player == LocalPlayer and summonUntil > 0 then summonUntil = os.clock() end
		if not visit then return end
		if visit == own then
			dropOwn()
		else
			Visit.Drop(visit, lair)
			visits[player] = nil
		end
		return
	end

	local character = player.Character
	if not visit and character and player ~= LocalPlayer then
		-- Inside since before this player joined.
		visit = Visit.Inside(player, character, os.clock())
		visits[player] = visit
	end
	-- This player's own way out was begun as they asked for it.
	if not visit or visit.IsLet then return end
	if visit == own then BlackMarketController.Close() end
	Visit.Let(visit, lair, way == 2, lastSold[player], os.clock())
end)

return Ignis.Register(BlackMarketController)
