-- The level rewards screen (PlanLevels.md): the road of rewards down the player's levels, a free row and a premium
-- row, and claiming them one row up to a level or all at once (LevelRewardsService decides; this asks and shows). The
-- HUD's level plate opens it and wears its "!" while anything waits (ReadyCount). While it is up the world behind is
-- blurred and heard under water.
--
-- A claim is shown in the order it is paid: the cards it takes wind up while the server is asked, then strike one
-- after another down the road on the answer, the window following them, each card's Gems bursting out of its picture
-- into the HUD's Gems pill (GemPayout), which holds what is still in the air (HeldGems) and takes each slice as it
-- lands. The premium row's pass bought while the screen is up takes its locks off one card after another.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local GemPayout = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemPayout)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local BlurController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BlurController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local ProfileController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ProfileController)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local LevelRewardsCore = require(ReplicatedStorage.Shared.Core.LevelRewardsCore)
local Card = require(script.Card)
local Parts = require(script.Parts)
local Screen = require(script.Screen)
local Types = require(script.Types)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local lobbyGuide = require(script.Parent.Parent.Utils.lobbyGuide)
local weaponReveal = require(StarterPlayer.StarterPlayerScripts.Client.Utils.weaponReveal)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkLevelRewards = NetworkMeta.Server.LevelRewards
local ClientNetworkClasses = NetworkMeta.Client.Classes
local ClientNetworkLevelRewards = NetworkMeta.Client.LevelRewards
local LocalPlayer = Players.LocalPlayer
local source = vide.source
local create = vide.create
local Layout = Parts.Layout

type TBurst = { At: number, Row: Types.TRow, Level: number, Gems: number, IsFirst: boolean, IsPremium: boolean }

local Tune = table.freeze({
	-- The screen is his 1920 x 1080, fitted inside the viewport whole.
	DESIGN = Vector2.new(1920, 1080),
	-- Above the lobby's HUD, under the settings screen.
	DISPLAY_ORDER = 5,
	-- It is drawn this long after it is shut, for its way out.
	LEAVE_SECONDS = ScreenMotion.LEAVE_SECONDS,
	-- How long the clock keeps ticking after a stamp: the longest gesture is shorter.
	MOTION_SECONDS = 2.4,
	-- A claim's cards strike one after another down the road this far apart.
	CASCADE = 0.09,
	-- At most this many cards strike one after another: the rest strike with the last of them. A claim of hundreds
	-- would otherwise fly the scroll past them faster than they can be seen.
	CASCADE_SHOWN = 14,
	-- The scroll follows the strike, the card striking this far down the window, easing onto it this fast (seconds),
	-- and holds on the last card a moment after.
	FOLLOW_AT = 0.55,
	FOLLOW_EASE = 0.08,
	FOLLOW_AFTER = 0.3,
	-- A long claim's strikes closer together than this are one sound.
	STRIKE_GAP = 0.06,
	-- How many cards' Gems can be in the air at once: a card past them takes the oldest's place, which hands over what
	-- it still carried.
	PAYOUTS = 8,
	-- How many rows over the first reward waiting the road opens on.
	LAND_ROWS = 1,
	-- The open's scroll is written again for this many frames, until the engine has the canvas laid out to take it.
	LAND_FRAMES = 3,
	-- A class claimed is revealed this long after the last card has struck: its own strike is seen first.
	REVEAL_AFTER = 0.45,
})

local LevelRewardsController = {}

local state: Types.TLevelsState = {
	Scale = source(1),
	Now = source(UiClock.Now()),
	Pulse = source(UiClock.Now()),
	IsOpen = source(false),
	ToggledAt = source(-math.huge),
	OpenedAt = source(-math.huge),
	RoadFrom = source(LevelRewardsCore.FIRST_LEVEL),
	DealFrom = source(LevelRewardsCore.FIRST_LEVEL),
	DealTo = source(LevelRewardsCore.FIRST_LEVEL + 6),
	Level = source(ProfileController.Level),
	Xp = source(ProfileController.Xp),
	WaitingXp = source(0),
	Free = source(LevelRewardsCore.FIRST_LEVEL - 1),
	Premium = source(LevelRewardsCore.FIRST_LEVEL - 1),
	HasPremium = source(false),
	IsRestricted = source(true),
	OwnedClasses = source({} :: { [number]: boolean }),
	RevealedLevel = source(0),
	ShownFrom = source(LevelRewardsCore.FIRST_LEVEL),
	ShownTo = source(LevelRewardsCore.FIRST_LEVEL + 6),
	PendingRow = source(-1),
	PendingLevel = source(0),
	PressedAt = source(-math.huge),
	Strikes = source({ Free = {}, Premium = {} } :: { Free: { [number]: number }, Premium: { [number]: number } }),
	UnlockedAt = source(-math.huge),
	RefusedRow = source(0),
	RefusedLevel = source(0),
	RefusedAt = source(-math.huge),
}

-- The Gems the profile holds that are still to land in the pill, and whether they are landing right now.
local heldGems = source(0)
local isLanding = source(false)
local isPayingOut = source(false)
-- Gems claimed whose card has not struck yet, and what each payout's burst still owes the pill.
local unburst = 0
local owed: { number } = table.create(Tune.PAYOUTS, 0)

local stir = UiClock.Motion(state.Now)
-- The newest State, applied at once unless a claim is waiting on its answer (that State is the claim's own, and is
-- applied with it).
local latest: { Free: number, Premium: number, HasPremium: boolean, IsRestricted: boolean }? = nil
-- A source, so a view that read 0 before the first State follows it once it comes.
local hasState = source(false)
-- The strikes still to come, soonest first.
local bursts: { TBurst } = {}
local payouts: { GemPayout.TPayout } = {}
local nextPayout = 0
-- The picture each card's Gems burst out of, by row then level: only the rows in view have one.
local glyphs: { [Types.TRow]: { [number]: GuiObject? } } = { Free = {}, Premium = {} }
local gemsTarget: GuiObject? = nil
local window: ScrollingFrame? = nil
-- The claim under way: when its first card strikes, the levels its cards strike on in order (one CASCADE apart), and
-- when the scroll stops following it.
local cascade: { From: number, Levels: { number }, Until: number }? = nil
-- A class claimed, to be revealed once its claim's cards have struck; what sends the one being shown back to its card;
-- and whether its buttons wait for a press.
local reveal: { At: number, Level: number, Class: TData.TClass }? = nil
local sendHome: (() -> ())? = nil
local isAsking = source(false)
-- The classes owned as last told, on the screen once no claim is under way (Parts.RewardOf reads what a claim is worth).
local ownedClasses: { [number]: boolean } = {}
-- The open's scroll in design px, written until the engine keeps it, and how many frames are left to try.
local landScroll = 0
local landFrames = 0
local lastStrikeSoundAt = -math.huge

-- Whether the screen is up. Reads a vide source, so a view that calls it follows it.
function LevelRewardsController.IsOpen(): boolean
	return state.IsOpen()
end

-- How many rewards wait to be claimed on both rows: the level plate wears its "!" while there are any. Reads vide
-- sources.
function LevelRewardsController.ReadyCount(): number
	if not hasState() then return 0 end
	return Parts.ReadyCount(state)
end

-- The XP that waits in ORDERS: the screen says where it is, as neither the level nor its rewards have it.
function LevelRewardsController.SetWaitingXp(xp: number)
	state.WaitingXp(xp)
end

-- The classes owned, by Id (Classes.Sync).
function LevelRewardsController.SetOwnedClasses(owned: { [number]: boolean })
	ownedClasses = owned
	if state.PendingRow() < 0 then state.OwnedClasses(owned) end
end

-- The Gems a claim paid that are still flying to the HUD's pill: the pill shows that many fewer. Reads a vide source.
function LevelRewardsController.HeldGems(): number
	return heldGems()
end

-- Whether a claim's Gems are landing in the pill now. Reads a vide source.
function LevelRewardsController.IsLandingGems(): boolean
	return isLanding()
end

-- Where the Gems fly to: the glyph on the HUD's Gems pill.
function LevelRewardsController.SetGemsTarget(glyph: GuiObject)
	gemsTarget = glyph
end

-- Stamps a gesture's start and keeps Now ticking for it. `moment` may be still to come.
local function stamp(at: Types.Source<number>, moment: number)
	at(moment)
	stir(moment + Tune.MOTION_SECONDS)
end

-- The road's window's height in design px.
local function windowHeight(): number
	return vide.untrack(function(): number
		return Parts.WindowHeight(state)
	end)
end

-- The rows built for a scroll whose top is `top` design px into the canvas: the ones in view and one either side.
local function updateShown(top: number)
	local first = Parts.LevelAt(state, top) - 1
	local last = Parts.LevelAt(state, top + windowHeight()) + 1
	if first == state.ShownFrom() and last == state.ShownTo() then return end
	vide.batch(function()
		state.ShownFrom(first)
		state.ShownTo(last)
	end)
end

-- The level the road opens on: the first reward waiting, or the player's own level when none does.
local function landingLevel(): number
	local level = state.Level()
	local first = level
	if state.Free() < level then first = state.Free() + 1 end
	if state.HasPremium() and state.Premium() < level then first = math.min(first, state.Premium() + 1) end
	return math.max(first, LevelRewardsCore.FIRST_LEVEL)
end

local function scrollTo(top: number)
	local frame = window
	if not frame then return end
	frame.CanvasPosition = Vector2.new(0, top * state.Scale())
end

local function wonOf(class: TData.TClass): weaponReveal.TWon
	return { Name = class.Name, Rarity = class.Rarity, Icon = class.Icon, Kind = "Class" }
end

function LevelRewardsController.Open()
	if state.IsOpen() then return end
	-- Waiting to be claimed, its reveal is fetched ahead: the white twin is drawn nowhere else.
	local goal = Parts.Goal
	if goal and goal.Level > state.Free() and goal.Level <= state.Level() then weaponReveal.Warm(wonOf(goal.Class)) end
	local now = UiClock.Now()
	-- The road starts a few rows over what waits, and stays put while the screen is up (a claim moves no row).
	state.RoadFrom(Parts.RoadStart(state.Level(), state.Free(), state.Premium(), state.HasPremium()))
	local landing = landingLevel()
	-- Opened on the first reward waiting, the row claimed before it whole over it (a row cut off under the heads read
	-- as a mess).
	local top = math.max(Parts.RowTop(state, landing - Tune.LAND_ROWS) - Layout.ROW_TOP, 0)
	-- The first row wholly in view deals first, and the road's fill runs in from it.
	local dealFrom = math.max(Parts.LevelAt(state, top), state.RoadFrom())
	vide.batch(function()
		state.IsOpen(true)
		stamp(state.ToggledAt, now)
		state.OpenedAt(now)
		state.DealFrom(dealFrom)
		state.DealTo(Parts.LevelAt(state, top + windowHeight()))
		state.UnlockedAt(-math.huge)
		state.Strikes({ Free = {}, Premium = {} })
		updateShown(top)
	end)
	landScroll = top
	landFrames = Tune.LAND_FRAMES
	scrollTo(top)
	stir(now + Screen.DEAL_SECONDS)
	SoundsCore.SetMuffled("LevelRewards", true)
	BlurController.SetBlurred("LevelRewards", true)
end

function LevelRewardsController.Close()
	if not state.IsOpen() then return end
	-- A class still to be shown is theirs all the same.
	reveal = nil
	if sendHome then sendHome() end
	state.IsOpen(false)
	stamp(state.ToggledAt, UiClock.Now())
	SoundsCore.SetMuffled("LevelRewards", false)
	BlurController.SetBlurred("LevelRewards", false)
end

-- A press turned down: the card (or UNLOCK, row 3) shakes.
local function refuse(row: number, level: number)
	vide.batch(function()
		state.RefusedRow(row)
		state.RefusedLevel(level)
		stamp(state.RefusedAt, UiClock.Now())
	end)
	uiSounds.Play("Back")
end

-- Prompts the premium row's pass (UNLOCK, CLAIM ALL PREMIUM, a locked card).
function LevelRewardsController.Unlock()
	if state.HasPremium() then return end
	local offer = ShopCore.ByName[LevelRewardsCore.PASS]
	-- A pass not made on Roblox yet cannot be prompted.
	if not offer or offer.GamePassId == 0 or not ShopCore.IsOnSale(offer) then
		refuse(3, 0)
		return
	end
	MarketplaceService:PromptGamePassPurchase(LocalPlayer, offer.GamePassId)
end

local actions: Types.TLevelsActions = {
	Close = LevelRewardsController.Close,
	-- Checked here only to answer at once: the server checks it again.
	Claim = function(row: Types.TRow, level: number)
		if state.PendingRow() >= 0 then return end
		local rowNumber = Parts.ROW_NUMBERS[row]
		local claimed = if row == "Premium" then state.Premium() else state.Free()
		local isLocked = row == "Premium" and not state.HasPremium()
		if level > state.Level() or level <= claimed or isLocked then
			refuse(rowNumber, level)
			return
		end

		vide.batch(function()
			state.PendingRow(rowNumber)
			state.PendingLevel(level)
			stamp(state.PressedAt, UiClock.Now())
		end)
		ClientNetworkLevelRewards.Claim.Fire(rowNumber, level)
	end,
	ClaimAll = function()
		if state.PendingRow() >= 0 then return end
		if Parts.ReadyCount(state) == 0 then
			-- Only premium rewards wait: CLAIM ALL PREMIUM offers the pass that opens them.
			if Parts.LockedCount(state) > 0 then
				LevelRewardsController.Unlock()
				return
			end
			uiSounds.Play("Back")
			return
		end

		vide.batch(function()
			state.PendingRow(0)
			state.PendingLevel(state.Level())
			stamp(state.PressedAt, UiClock.Now())
		end)
		ClientNetworkLevelRewards.Claim.Fire(0, state.Level())
	end,
	Unlock = LevelRewardsController.Unlock,
	MarkGlyph = function(row: Types.TRow, level: number, glyph: GuiObject?)
		glyphs[row][level] = glyph
	end,
	MarkWindow = function(frame: ScrollingFrame)
		window = frame
		frame:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			updateShown(frame.CanvasPosition.Y / math.max(state.Scale(), 0.01))
		end)
	end,
}

-- The newest State onto the screen. The premium row opening while the screen is up takes its locks off.
local function apply()
	local current = latest
	if not current then return end
	hasState(true)
	local isOpening = current.HasPremium and not state.HasPremium()
	state.Free(current.Free)
	state.Premium(current.Premium)
	state.IsRestricted(current.IsRestricted)
	state.HasPremium(current.HasPremium)
	state.OwnedClasses(ownedClasses)
	if isOpening and state.IsOpen() then
		local now = UiClock.Now()
		stamp(state.UnlockedAt, now)
		stir(now + Card.UNLOCK_SECONDS + Tune.MOTION_SECONDS)
		uiSounds.Reward("Legendary")
	end
end

-- Tells the HUD what is still to land in its pill; `isLandingNow` while some is landing.
local function hold(isLandingNow: boolean)
	local total = unburst
	for _, amount in owed do
		total += amount
	end
	heldGems(total)
	isLanding(isLandingNow and total > 0)
end

-- A card's moment: its sound, and its Gems out of its picture.
local function strike(job: TBurst, now: number)
	if job.IsFirst then
		uiSounds.Reward(if job.IsPremium then "Epic" else "Rare")
		lastStrikeSoundAt = now
	elseif now - lastStrikeSoundAt >= Tune.STRIKE_GAP then
		uiSounds.Play("Deal")
		lastStrikeSoundAt = now
	end

	if job.Gems <= 0 then return end

	unburst = math.max(unburst - job.Gems, 0)
	local glyph = glyphs[job.Row][job.Level]
	local frame = window
	if not glyph or not glyph.Parent or not frame or not state.IsOpen() then
		hold(isLanding())
		return
	end

	nextPayout = nextPayout % Tune.PAYOUTS + 1
	local slot = nextPayout
	-- Out of the picture as the window shows it: a card the scroll has not brought in yet bursts from the window's edge,
	-- never from where it stands clipped off past it.
	local low = frame.AbsolutePosition
	local high = low + frame.AbsoluteWindowSize
	local middle = glyph.AbsolutePosition + glyph.AbsoluteSize / 2
	local from = Vector2.new(math.clamp(middle.X, low.X, high.X), math.clamp(middle.Y, low.Y, high.Y))
	-- A burst still owing in this slot hands it over first (GemPayout), then the new one's Gems are in the air.
	payouts[slot].Burst(from, job.Gems, now, function(left: number)
		owed[slot] = left
		hold(true)
	end)
	owed[slot] = job.Gems
	hold(isLanding())
end

-- Shows the class of `level`'s card just claimed (weaponReveal), out of its picture and back to it, over EQUIP or
-- AWESOME!.
local function show(level: number, class: TData.TClass)
	local glyph = glyphs.Free[level]
	-- GOOBER's lesson takes every press but the one it asks for, and a class switched off live is refused: no buttons
	-- then, and it goes back by itself.
	local canAsk = not vide.untrack(lobbyGuide.IsHeld) and SwitchesCore.IsOn("Classes", class.Name)
	state.RevealedLevel(level)
	sendHome = weaponReveal.Play(wonOf(class), glyph, function()
		sendHome = nil
		isAsking(false)
		state.RevealedLevel(0)
	end, {
		Choice = if canAsk
			then {
				Equip = function()
					ClientNetworkClasses.Equip.Fire(class.Id)
					-- Fetched while the answer travels, so its first cast is drawn whole.
					warmAssets.Class(class.Id)
				end,
				OnAsking = isAsking,
			}
			else nil,
	})
end

-- The scroll riding a claim's strikes: the card striking FOLLOW_AT down the window, the scroll easing after it as the
-- strikes go down the road, so every card strikes and throws its Gems where the player sees it.
local function follow(now: number, dt: number)
	local current = cascade
	local frame = window
	if not current or not frame then return end
	local levels = current.Levels
	local count = #levels
	if now >= current.Until or count == 0 or not state.IsOpen() then
		cascade = nil
		return
	end

	-- Where the strike stands, between the card struck last and the next one.
	local position = math.clamp((now - current.From) / Tune.CASCADE, 0, count - 1)
	local index = math.floor(position)
	local from = levels[index + 1]
	local to = levels[math.min(index + 2, count)]
	local y = Parts.RowMiddle(state, from + (to - from) * (position - index))
	local height = windowHeight()
	local most = math.max(frame.CanvasSize.Y.Offset - height, 0)
	local wanted = math.clamp(y - Tune.FOLLOW_AT * height, 0, most)
	local scale = math.max(state.Scale(), 0.01)
	local at = frame.CanvasPosition.Y / scale
	local eased = at + (wanted - at) * (1 - math.exp(-dt / Tune.FOLLOW_EASE))
	frame.CanvasPosition = Vector2.new(0, eased * scale)
end

type TClaimedCard = { Row: Types.TRow, Level: number }

-- The cards a claim took, down the road (a level's free card before its premium one), then the levels the road does
-- not show (before its first row), which strike with the last. A row's first past its last is nothing on it.
local function claimedCards(freeFrom: number, freeTo: number, premiumFrom: number, premiumTo: number): { TClaimedCard }
	local hasFree = freeFrom <= freeTo
	local hasPremium = premiumFrom <= premiumTo
	local lowest = math.min(if hasFree then freeFrom else math.huge, if hasPremium then premiumFrom else math.huge)
	local highest = math.max(if hasFree then freeTo else -math.huge, if hasPremium then premiumTo else -math.huge)
	local onRoad: { TClaimedCard } = {}
	local offRoad: { TClaimedCard } = {}
	for level = lowest, highest do
		local list = if level >= state.RoadFrom() then onRoad else offRoad
		if hasFree and level >= freeFrom and level <= freeTo then
			table.insert(list, { Row = "Free", Level = level })
		end
		if hasPremium and level >= premiumFrom and level <= premiumTo then
			table.insert(list, { Row = "Premium", Level = level })
		end
	end

	for _, card in offRoad do
		table.insert(onRoad, card)
	end
	return onRoad
end

-- Stamps a claim's cards' strikes and queues their bursts, the scroll following them, `gems` paid in all; returns the
-- last strike's moment. The wind-up always shows whole, however fast the answer came (a release with no wind-up is a
-- pop). The first CASCADE_SHOWN cards strike one after another as the scroll brings them by; the rest strike with the
-- last of them, their Gems with its.
local function schedule(cards: { TClaimedCard }, gems: number, now: number): number
	local release = math.max(now, state.PressedAt() + Card.WIND_UP)
	local shown = math.min(#cards, Tune.CASCADE_SHOWN)
	local lastAt = release + Tune.CASCADE * (shown - 1)
	local strikes = { Free = table.clone(state.Strikes().Free), Premium = table.clone(state.Strikes().Premium) }
	local isRestricted = state.IsRestricted()
	local isPremium = false
	for _, card in cards do
		if card.Row == "Premium" then isPremium = true end
	end
	-- The Gems are the profile's already: the pill holds them back until they land. Each card throws its own; whatever
	-- the server paid past them goes with the last that throws any.
	local left = gems
	local lastGems: TBurst? = nil
	local followed = table.create(shown)

	-- What the server paid past the cards' own Gems is a class's worth, held already: its card throws it.
	local spare = gems
	for _, card in cards do
		spare -= PrizesCore.AmountOf(LevelRewardsCore.RewardAt(card.Level, card.Row, isRestricted), "Gems")
	end

	for order, card in cards do
		local at = if order <= shown then release + Tune.CASCADE * (order - 1) else lastAt
		strikes[card.Row][card.Level] = at
		local reward = LevelRewardsCore.RewardAt(card.Level, card.Row, isRestricted)
		local class = Parts.ClassOf(reward)
		local isPaidInGems = class ~= nil and spare >= (class.Price or 0)
		if class and not isPaidInGems then
			reveal = { At = lastAt + Tune.REVEAL_AFTER, Level = card.Level, Class = class }
		end
		if order > shown then continue end
		local own = if isPaidInGems then spare else PrizesCore.AmountOf(reward, "Gems")
		local amount = math.min(own, left)
		left -= amount
		followed[order] = card.Level
		local job: TBurst = {
			At = at,
			Row = card.Row,
			Level = card.Level,
			Gems = amount,
			IsFirst = order == 1,
			IsPremium = isPremium,
		}
		if amount > 0 then lastGems = job end
		table.insert(bursts, job)
	end

	-- With no card of Gems to carry it, what is left goes straight to the pill.
	if lastGems then
		lastGems.Gems += left
	end
	table.sort(bursts, function(a: TBurst, b: TBurst): boolean
		return a.At < b.At
	end)
	state.Strikes(strikes)
	unburst += if lastGems then gems else gems - left
	cascade = { From = release, Levels = followed, Until = lastAt + Tune.FOLLOW_AFTER }
	hold(isLanding())
	return lastAt
end

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	state.Scale(math.max(math.min(viewport.Y / Tune.DESIGN.Y, viewport.X / Tune.DESIGN.X), 0.01))
end

local function readProfile()
	vide.batch(function()
		state.Level(ProfileController.Level)
		state.Xp(ProfileController.Xp)
	end)
end

LevelRewardsController.OnStart = function()
	-- On a pad: the selection on CLAIM ALL as it opens, B shuts it, X claims everything.
	GamepadController.Screen({
		IsOpen = LevelRewardsController.IsOpen,
		Close = LevelRewardsController.Close,
		Bench = { Open = LevelRewardsController.Open },
		First = GamepadController.FirstIn("LevelRewards", { "ClaimAll", "Exit" }),
		Root = GamepadController.RootOf("LevelRewards"),
		Gui = "LevelRewards",
		Keys = {
			{ Key = Enum.KeyCode.ButtonX, Button = { "ClaimAll" }, Press = actions.ClaimAll },
		},
	})
	-- Over it, a class waiting for its answer: A on AWESOME!, EQUIP on its left, B as AWESOME!.
	local function stay() end
	GamepadController.Screen({
		Name = "LevelPrize",
		IsOpen = function(): boolean
			return isAsking()
		end,
		Close = function()
			if sendHome then sendHome() end
		end,
		First = GamepadController.FirstIn("Reveal", { "Continue" }),
		-- LB / RB turn nothing here: left to the screen under it, they took the selection back to its cards.
		Prev = stay,
		Next = stay,
		Root = GamepadController.RootOf("Reveal"),
	})
	Kept.Mount(function()
		-- Drawn only while it is up, still leaving, or its Gems are still in the air: shut, it costs nothing.
		local isDrawn = vide.derive(function(): boolean
			return state.IsOpen() or state.Now() - state.ToggledAt() < Tune.LEAVE_SECONDS or isPayingOut()
		end)
		local layers = table.create(Tune.PAYOUTS)
		for slot = 1, Tune.PAYOUTS do
			local payout = GemPayout.Build(state.Scale, function(): Vector2?
				local glyph = gemsTarget
				if not glyph or not glyph.Parent then return nil end
				return glyph.AbsolutePosition + glyph.AbsoluteSize / 2
			end)
			payouts[slot] = payout
			layers[slot] = payout.Layer
		end

		return create("ScreenGui")({
			Name = "LevelRewards",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = Tune.DISPLAY_ORDER,
			Enabled = isDrawn,
			-- His 1920 x 1080, scaled whole into the middle of the screen.
			create("Frame")({
				Name = "Root",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(Tune.DESIGN.X, Tune.DESIGN.Y),
				BackgroundTransparency = 1,
				create("UIScale")({ Scale = state.Scale }),
				Screen.Build(state, actions),
			}),
			layers,
		})
	end, LocalPlayer:WaitForChild("PlayerGui"), state.IsOpen)

	RunService.PreRender:Connect(frameLabel("LevelRewardsController", function(dt: number)
		local now = UiClock.Now()
		follow(now, dt)
		while bursts[1] and now >= bursts[1].At do
			strike(table.remove(bursts, 1) :: TBurst, now)
		end
		local won = reveal
		if won and now >= won.At then
			reveal = nil
			show(won.Level, won.Class)
		end

		-- The engine clamps a scroll written before the canvas is laid out: the open's is written again until it keeps.
		if landFrames > 0 then
			landFrames -= 1
			local frame = window
			if frame and math.abs(frame.CanvasPosition.Y - landScroll * state.Scale()) > 1 then scrollTo(landScroll) end
		end

		-- The idle light on CLAIM, CLAIM ALL and UNLOCK, while the screen is up and something is there to press.
		local isUp = state.IsOpen() or now - state.ToggledAt() < Tune.LEAVE_SECONDS
		if isUp and state.PendingRow() < 0 and (Parts.ReadyCount(state) > 0 or Parts.LockedCount(state) > 0) then
			state.Pulse(now)
		end

		local isBusy = false
		for _, payout in payouts do
			if payout.Step(now) then isBusy = true end
		end
		if isBusy ~= isPayingOut() then isPayingOut(isBusy) end
	end))

	ProfileController.OnChanged:Connect(readProfile)
	readProfile()

	local camera = Workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	updateScale()
end

ServerNetworkLevelRewards.State.On(function(free: number, premium: number, hasPremium: boolean, isRestricted: boolean)
	latest = { Free = free, Premium = premium, HasPremium = hasPremium, IsRestricted = isRestricted }
	if state.PendingRow() >= 0 then return end
	vide.batch(apply)
end)

-- Always after the State it changed (LevelRewardsService), so `latest` is the claim's own.
ServerNetworkLevelRewards.Claimed.On(
	function(freeFrom: number, freeTo: number, premiumFrom: number, premiumTo: number, gems: number)
		local now = UiClock.Now()
		local pressedRow = state.PendingRow()
		local pressedLevel = state.PendingLevel()
		vide.batch(function()
			state.PendingRow(-1)
			apply()
			if freeFrom == 0 and premiumFrom == 0 then
				if pressedRow > 0 then
					refuse(pressedRow, pressedLevel)
				else
					uiSounds.Play("Back")
				end
				return
			end

			local lastAt = schedule(claimedCards(freeFrom, freeTo, premiumFrom, premiumTo), gems, now)
			stir(lastAt + Card.STRIKE_SECONDS + Tune.MOTION_SECONDS)
		end)
	end
)

return Ignis.Register(LevelRewardsController)
