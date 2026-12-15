-- The black market on a client (BlackMarketCore, PlanBlackMarket.md): the cave's show (Lair: the Spider Queen and her
-- six cocoons; Mist: the mist in its door, blown apart as this player walks in; both drawn only while this player is
-- near the cave), the WEB OF FORTUNE screen, which opens by itself while the player's body is in the cave and shuts as
-- it leaves (its ALL page alone anywhere else, from a weapon's slab), and the buys and the restock asked of the server.
-- The stock is never sent: it is worked out here from the server's clock, and BlackMarket.Sync brings only what the
-- clock cannot say (a restock of this player's own).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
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
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local LairCore = require(ReplicatedStorage.Shared.Core.LairCore)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TData = require(ReplicatedStorage.Types.TData)
local Lair = require(script.Lair)
local Mist = require(script.Mist)
local Screen = require(script.Screen)
local Timing = require(script.Timing)
local Types = require(script.Types)

local ServerNetworkBlackMarket = NetworkMeta.Server.BlackMarket
local ClientNetworkBlackMarket = NetworkMeta.Client.BlackMarket
local LocalPlayer = Players.LocalPlayer
local create = vide.create
local source = vide.source

local BlackMarketController = {}

-- The screen asked for (the player's body is in her zone and the screen is not up): the lobby opens it unless a
-- screen the player opened is up.
BlackMarketController.Asked = Signal.new()

local Tune = table.freeze({
	DISPLAY_ORDER = 5,
	LEAVE_SECONDS = ScreenMotion.LEAVE_SECONDS,
	MOTION_SECONDS = 2.2,
	-- The cocoon the body stands by is the one picked: within this many studs of it along the floor.
	PICK_REACH = 7,
	-- A Buy the server has not answered by then is let go, so the cards never stay locked.
	BUY_WAIT = 6,
	-- The screen waits this long after the body is in: the mist parts, she is seen and looks the newcomer over first.
	GREET_SECONDS = 1.1,
})
local state: Types.TState = {
	Scale = source(1),
	Now = source(UiClock.Now()),
	IsOpen = source(false),
	ToggledAt = source(-math.huge),
	Stock = source({} :: { TData.TGun }),
	DealtAt = source(-math.huge),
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
local mist = Mist.New()
-- What the server last said: the half hours its stock is ahead of the clock's, and this player's own restock.
local windowOffset = 0
local ownWindow = 0
local ownStock: { TData.TGun } = {}
-- The half hour the stock on show is of, and whether a stock has been shown yet (the first is simply there; every
-- later one she spins).
local shownWindow = -1
local hasStock = false
-- The owned flags the lair was last told, as one string.
local ownedKey = ""
-- The window the countdowns were last worked out for.
local aheadWindow = -1
local nextSecondAt = 0
local pendingUntil = 0
-- Sounds still to play, each at its moment on os.clock().
local dueSounds: { { At: number, Group: string, Name: string } } = {}
local selfRoot: BasePart? = nil
-- The cocoon the body last stood by (cocoonBy), so walking up to one picks it once.
local walkedTo = 0
local padFirst = GamepadController.FirstIn("BlackMarket", { "Card1", "All1", "Exit" })
-- The body is in the zone before her; the player shut the screen there (EXIT, B), so it stays shut until the body
-- has left the zone and come back; the pad's player asked for the cards (X), so the selection may go to them.
local isInZone = false
local zoneAt = 0
local isMistClear = false
local isDismissed = false
local isPadTrading = false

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

-- Opens the screen on the cocoons. Only in her zone: the stock is her web's.
function BlackMarketController.Open()
	if state.IsOpen() or not isInZone then return end
	open(1, false, 0)
end

-- Opens the ALL page wherever the player stands, on weapon `gunId`: asked for by its slab on the weapons screen. The
-- player opened this one, so a pad's selection goes to its cards at once.
function BlackMarketController.OpenAll(gunId: number)
	if state.IsOpen() then return end
	isPadTrading = true
	open(2, not isInZone, gunId)
end

function BlackMarketController.Close()
	if not state.IsOpen() then return end
	vide.batch(function()
		state.IsOpen(false)
		state.ToggledAt(UiClock.Now())
		state.Picked(0)
	end)
	Lair.Pick(lair, 0)
	isPadTrading = false
	stir(UiClock.Now() + Tune.MOTION_SECONDS)
	CameraController.SetMouseFreed("BlackMarket", false)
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
	if window == aheadWindow then return end
	aheadWindow = window
	state.MythicIn(BlackMarketCore.GuaranteedIn(window, ERarities.Mythic))
	state.LegendaryIn(BlackMarketCore.GuaranteedIn(window, ERarities.Legendary))
end

-- Reads the stock again: a new half hour, a restock of this player's own or one run out is a new six, spun by her if
-- this player can see it and has seen a stock before; anything less only marks what is owned.
local function refreshStock()
	local guns, window = stockNow()
	local shown = state.Stock()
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

	local isSpun = hasStock and Lair.IsSeen(lair)
	hasStock = true
	shownWindow = window
	local dealAt = UiClock.Now() + (if isSpun then Timing.SPIN - 0.9 else 0)
	vide.batch(function()
		state.Stock(table.clone(guns))
		state.DealtAt(dealAt)
		state.Pending(0)
		state.Picked(0)
	end)
	Lair.Pick(lair, 0)
	ownedKey = ""
	Lair.SetStock(lair, guns, ownedFlags(guns), isSpun, os.clock())
	stir(dealAt + Tune.MOTION_SECONDS)
end

local actions: Types.TActions = {
	-- Shut by the player: it stays shut until the body has left her zone and come back.
	Close = function()
		isDismissed = true
		BlackMarketController.Close()
	end,
	Pick = function(index: number)
		if state.Picked() == index then return end
		state.Picked(index)
		Lair.Pick(lair, index)
	end,
	-- Back to the cocoon the body stands by, if any.
	Leave = function(index: number)
		if index == 0 or state.Picked() ~= index then return end
		local by = if state.Tab() == 1 then walkedTo else 0
		state.Picked(by)
		Lair.Pick(lair, by)
	end,
	-- Checked here first only to answer at once: the server checks it again.
	Buy = function(index: number)
		local gun = state.Stock()[index]
		if not gun or state.Pending() ~= 0 or WeaponsController.Levels()[gun.Id] then return end
		local energy = MutationController.Energy()
		for _, cost in BlackMarketCore.PriceOf(gun) or {} do
			if (energy[cost.Shard.Id] or 0) >= cost.Amount then continue end
			refuse(index)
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

-- The cocoon the body stands by, 0 for none.
local function cocoonBy(position: Vector3): number
	local best, bestAway = 0, Tune.PICK_REACH
	for index, frame in LairCore.COCOONS do
		local offset = frame.Position - position
		local away = Vector3.new(offset.X, 0, offset.Z).Magnitude
		if away < bestAway then
			best, bestAway = index, away
		end
	end
	return best
end

local function update()
	local now = os.clock()

	-- The cave's show is drawn while this player's body is near it, behind the mist in its door, which is blown apart
	-- as the body walks in and closes once it is well away.
	local root = selfRoot
	local isDrawn = root ~= nil and LairCore.IS_BUILT and LairCore.IsNear(root.Position)
	if isDrawn ~= Lair.IsDrawn(lair) then Lair.SetDrawn(lair, isDrawn) end
	isMistClear = root ~= nil and isDrawn and LairCore.IsMistClear(root.Position, isMistClear)
	if isDrawn ~= Mist.IsDrawn(mist) then Mist.SetDrawn(mist, isDrawn, isMistClear) end
	Mist.SetClear(mist, isMistClear, now)

	-- Her zone: the screen is asked for while the body is in it, and shut as it leaves. She looks each newcomer over.
	local inZone = root ~= nil and isDrawn and LairCore.IsInZone(root.Position, isInZone)
	if inZone ~= isInZone then
		isInZone = inZone
		isDismissed = false
		if inZone then
			zoneAt = now
			Lair.Greet(lair)
		else
			BlackMarketController.Close()
		end
	end

	if now >= nextSecondAt then
		nextSecondAt = now + 0.25
		local left = math.ceil(BlackMarketCore.SecondsLeft(Workspace:GetServerTimeNow()))
		if state.SecondsLeft() ~= left then state.SecondsLeft(left) end
		refreshStock()
		refreshAhead()
		if state.Pending() ~= 0 and now >= pendingUntil then state.Pending(0) end
		-- Asked again while it is not up: a screen the player opened is left alone, and hers comes once it has shut.
		if isInZone and not isDismissed and not state.IsOpen() and now - zoneAt >= Tune.GREET_SECONDS then
			BlackMarketController.Asked:Fire()
		end
		-- The cocoon the body walks up to is picked, as a card under the hand is.
		local by = if root and state.IsOpen() and state.Tab() == 1 then cocoonBy(root.Position) else 0
		if by ~= 0 and by ~= walkedTo then actions.Pick(by) end
		walkedTo = by
	end

	for index = #dueSounds, 1, -1 do
		local due = dueSounds[index]
		if now < due.At then continue end
		table.remove(dueSounds, index)
		SoundsCore.PlayUINamed(due.Group, due.Name)
	end

	Lair.Step(lair, isMistClear or not Mist.IsShut(mist), now)
	Mist.Step(mist, now)
end

BlackMarketController.OnStart = function()
	-- The screen comes up by itself, so it never takes the pad's selection by itself (the stick would stop the body
	-- and walk the cards): the run's keys keep working under it, and X hands the selection to the cards.
	GamepadController.Screen({
		IsOpen = BlackMarketController.IsOpen,
		Close = actions.Close,
		First = function(): GuiObject?
			return if isPadTrading then padFirst() else nil
		end,
		Root = GamepadController.RootOf("BlackMarket"),
		Gui = "BlackMarket",
		KeepsRunKeys = true,
		Keys = {
			{
				Key = Enum.KeyCode.ButtonX,
				Press = function()
					isPadTrading = true
				end,
			},
		},
	})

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
end :: TCharacterEvents.OnSelfCharacterRemoving

ServerNetworkBlackMarket.Sync.On(function(offset: number, window: number, ids: { number }, isOffered: boolean)
	windowOffset = offset
	ownWindow = window
	ownStock = table.create(#ids)
	for index, gunId in ids do
		ownStock[index] = DataCore.Weapons.ById[gunId]
	end
	state.CanRestock(isOffered)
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

	-- The sale: she hauls the cocoon in and cuts it open, the weapon hangs in its light and flies to its buyer; the
	-- cards stand aside for it, and OWNED falls as it lands.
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
	Lair.Sell(lair, index, now, function(): Vector3
		local root = selfRoot
		return if root then root.Position else Workspace.CurrentCamera.CFrame.Position
	end)
	local rarity = if gun then (Theme.Rarities :: any)[gun.Rarity] else nil
	playLater(now + Timing.CUT_AT, "UI.UpgradePick", if isBest then "RevealLegendary" else "RevealEpic")
	if rarity then playLater(now + Timing.SALE, "UI.UpgradePick", rarity.Pick) end
end)

-- Somebody else's buy: if that weapon hangs in this player's lair too, she strikes and its cocoon swings.
ServerNetworkBlackMarket.Sold.On(function(player: Player, gunId: number)
	if player == LocalPlayer or not Lair.IsSeen(lair) then return end
	local index = indexOf(gunId)
	if index ~= 0 then Lair.Stir(lair, index, os.clock()) end
end)

return Ignis.Register(BlackMarketController)
