-- The shop screen (UIMatt.md, Robux Shop): the featured gun and class bundle, the bundles, the Gem packs and the
-- passes, each bought with a Roblox prompt or given to another player here (Gift). ShopService decides and grants;
-- this shows what it is told (Shop.State) and celebrates what it grants (Shop.Granted), what a gift sent became and
-- what a friend's join by this player's invite paid (Invites.Rewarded) and a champion's crown won (Leaderboards.Crowned): a receipt (Receipt) plays over every lobby screen once Roblox's own dialog has closed, one at a time, and the Gems it
-- paid fly out of its Gems line into the HUD's pill (GemPayout), held back from the pill until they land; as it
-- leaves, the offer's card behind it cheers and its price turns OWNED. The lobby's SHOP card and the pill's + open
-- the shop; while it is up the world is blurred and muffled. Over the other lobby screens it shows one offer's card
-- (Popup): a bundle's, from a slab that names it, or the Plus card of a gun Roblox Plus members get free.
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local BlurController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BlurController)
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local LobbyEnteringController = require(script.Parent.LobbyEnteringController)
local Dialog = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Dialog)
local GemPayout = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemPayout)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local TabBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TabBar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Parts = require(script.Parts)
local Backdrop = require(script.Backdrop)
local Gift = require(script.Gift)
local GiftFriends = require(script.GiftFriends)
local Popup = require(script.Popup)
local Receipt = require(script.Receipt)
local Receipts = require(script.Receipts)
local Screen = require(script.Screen)
local Stage = require(script.Stage)
local EGiftResult = require(ReplicatedStorage.Types.Enums.EGiftResult)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local Types = require(script.Types)
local NetworkMetaTypes = require(ReplicatedStorage.Types.NetworkMetaTypes)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local ServerNetworkShop = NetworkMeta.Server.Shop
local ClientNetworkShop = NetworkMeta.Client.Shop
local ServerNetworkInvites = NetworkMeta.Server.Invites
local ServerNetworkLeaderboards = NetworkMeta.Server.Leaderboards
local ClientNetworkEquipment = NetworkMeta.Client.Equipment
local LocalPlayer = Players.LocalPlayer
local Palette = Theme.Palette
local source = vide.source
local create = vide.create

local Tune = table.freeze({
	-- How long the benchmark looks at a page of the hero.
	BENCH_PAGE = 5,
	-- The screen is his 1920 x 1080, fitted inside the viewport whole.
	DESIGN = Vector2.new(1920, 1080),
	-- Above the lobby's HUD, under the settings screen and the Gems pill's own gui.
	DISPLAY_ORDER = 5,
	-- It is drawn this long after it is shut, for its way out.
	LEAVE_SECONDS = ScreenMotion.LEAVE_SECONDS,
	-- How long the clock keeps ticking after a stamp: the longest gesture is shorter.
	MOTION_SECONDS = 2.2,
	-- A tab's glide through the scroll.
	GLIDE_SECONDS = Parts.GLIDE_SECONDS,
	-- A hero page's arrival (the slide, the chips, the strike) is over by then.
	PAGE_SETTLE = 1.4,
	-- A prompt nobody answered stops holding its price in and lifts its dim.
	PROMPT_TIMEOUT = 120,
	-- While Roblox's dialog is up the screen sinks under this much more black, so the dialog is what is looked at.
	PROMPT_DIM = 0.5,
	PROMPT_DIM_IN = 0.3,
	PROMPT_DIM_OUT = 0.25,
	-- The receipt: over every lobby screen (5) and under the level plate and the Gems pill (LobbyController's Top, 7),
	-- so the Gems it pays fly over its dim into the pill. It waits for Roblox's dialog at most MAX_DIALOG_WAIT after
	-- its grant; its clock ticks this long past CONTINUE's arrival; the light crosses its card every CALL_EVERY while
	-- it waits, ticking for CALL_SECONDS.
	RECEIPT_DISPLAY_ORDER = 6,
	MAX_DIALOG_WAIT = 10,
	RECEIPT_SETTLE = 0.5,
	CALL_EVERY = 2.6,
	-- A line's count ticks this many times as it rolls up.
	ROLL_TICKS = 8,
	CALL_SECONDS = 0.7,
	-- The offer card over another screen: over every lobby screen (5), under the receipt that a purchase made from it
	-- plays once it has gone (6 too, but the card shuts as the grant comes in) and the Gems pill (7).
	POPUP_DISPLAY_ORDER = 6,
})

-- What is said of a gift the server refused after the list was shut (the row says it while it is up: Gift.ANSWERS).
local REFUSALS = table.freeze({
	[EGiftResult.HasIt] = Translate.Mark("THEY HAVE THIS ALREADY"),
	[EGiftResult.Left] = Translate.Mark("THEY LEFT THE SERVER"),
	[EGiftResult.NotAllowed] = Translate.Mark("THEY CANNOT TAKE THIS GIFT"),
	[EGiftResult.NeverPlayed] = Translate.Mark("THEY HAVE NEVER PLAYED"),
	[EGiftResult.Failed] = Translate.Mark("THAT DID NOT WORK, TRY AGAIN"),
})

local ShopController = {}

local state: Types.TShopState = {
	Scale = source(1),
	Now = source(UiClock.Now()),
	IsOpen = source(false),
	ToggledAt = source(-math.huge),
	Owned = source({} :: { [string]: boolean }),
	StarterEndsAt = source(nil :: number?),
	IsStarterOver = source(false),
	Trying = source({} :: { [string]: boolean }),
	IsRestricted = source(true),
	Page = source(1),
	PagePrev = source(1),
	PageStep = source(1),
	PageAt = source(-math.huge),
	PageShown = source(0),
	IsHeroHeld = source(false),
	Section = source("Featured" :: ShopCore.TSection),
	SectionAt = source(-math.huge),
	PressedAt = source({} :: { [string]: number }),
	GrantedAt = source({} :: { [string]: number }),
	RefusedAt = source({} :: { [string]: number }),
	IsPrompting = source(false),
	PromptToggledAt = source(-math.huge),
	GiftOffer = source(nil :: string?),
	GiftToggledAt = source(-math.huge),
	GiftPlayers = source({} :: { Types.TGiftPlayer }),
	GiftFriends = source(nil :: { Types.TGiftPlayer }?),
	GiftPick = source(0),
	GiftAnswers = source({} :: { [number]: { Result: number, At: number } }),
	Message = source(""),
	MessageColor = source(Palette.Gold),
	MessageAt = source(-math.huge),
	Receipt = source(nil :: Types.TReceipt?),
	ReceiptPlan = source(nil :: Types.TReceiptPlan?),
	ReceiptNow = source(UiClock.Now()),
	ReceiptLeftAt = source(math.huge),
	ReceiptCalledAt = source(-math.huge),
	Popup = source(nil :: string?),
	IsPopupUp = source(false),
	PopupAt = source(-math.huge),
	PopupOpenedAt = source(-math.huge),
	PopupClock = source(UiClock.Now()),
	TitleClock = source(0),
	IsTitleMoving = source(false),
	IsPlusMember = source(false),
	Prices = source({} :: { [string]: number }),
	Trials = source({} :: { [string]: Types.TTrialView }),
	TrialsOpen = source({} :: { [string]: boolean }),
	TrialsDeclined = source({} :: { [string]: boolean }),
	TryOffer = source(nil :: string?),
	IsTryUp = source(false),
	TryToggledAt = source(-math.huge),
}

local stir = UiClock.Motion(state.Now)
local stirReceipt = UiClock.Motion(state.ReceiptNow)
-- The last frame stepped (the hero's page counts the time between).
local lastStep = UiClock.Now()
-- The scroll and each section's top in it, and a glide in progress, in design px (CanvasPosition is in screen px:
-- Scrollbar.Units).
local scroll: ScrollingFrame? = nil
local sectionTops: { [string]: number } = {}
local glide: { From: number, To: number, At: number }? = nil
-- The pill the Gems fly to, the flight, and the receipt's design root (where its lines' Gems burst from).
local gemsTarget: GuiObject? = nil
local payout: GemPayout.TPayout? = nil
local receiptRoot: GuiObject? = nil
-- The player's body, copied for the class bundles' 3D scenes (Stage.Avatar).
local selfCharacter: Model? = nil
-- Gems granted and not landed yet.
local heldGems = source(0)
local isLandingGems = source(false)
-- The offer card's beats that have played since it opened.
local popupPlayed = { Land = false, Row = false }
-- The offer whose card was opened for its TRY (ShowTrial): its question comes as the card's buttons deal in.
local tryOnDeal: string? = nil
-- What a press on the Plus card's CLAIM FREE does: the weapons screen's claim of its gun.
local plusClaim: (() -> ())? = nil
-- The receipts waiting their turn, each with when its grant came in.
-- `Undelivered`: what a card of purchases that could not be given tells of, while more may join it.
local queue: { { Receipt: Types.TReceipt, At: number, Undelivered: { Types.TUndelivered }? } } = {}
-- How dim the screen was under the dialog when that last changed, so a turn mid-fade carries on from there.
local promptDimFrom = 0
-- When the light next crosses the receipt's card.
local nextCall = math.huge
-- The beats of the receipt on show that have played: its landing and ribbon, each line's print and stamp,
-- and how many times each line's count has ticked.
local played = { Slam = false, Ribbon = false }
local printed: { boolean } = {}
local stamped: { boolean } = {}
local ticks: { number } = {}

-- Whether the screen is up. Reads a vide source, so a view that calls it follows it.
function ShopController.IsOpen(): boolean
	return state.IsOpen()
end

-- The Gems the shop paid that have not flown into the HUD's pill yet. Reads a vide source.
function ShopController.HeldGems(): number
	return heldGems()
end

-- Whether the shop's Gems are landing in the pill now. Reads a vide source.
function ShopController.IsLandingGems(): boolean
	return isLandingGems()
end

-- Whether a receipt is on show or waiting its turn, so the lobby opens nothing of its own over it.
function ShopController.HasReceipt(): boolean
	return state.Receipt() ~= nil or #queue > 0
end

-- Whether the player is a Roblox Plus member (Shop.Plus). Reads a vide source.
function ShopController.IsPlusMember(): boolean
	return state.IsPlusMember()
end

-- Whether the server says paid random items are restricted for this player (true until it has said). Reads a source.
function ShopController.IsRandomRestricted(): boolean
	return state.IsRestricted()
end

-- Whether the player holds pass `name` (ShopCore.OFFERS' Name: "Colors"), as Shop.State last said. Reads a vide source.
function ShopController.Owns(name: string): boolean
	return state.Owned()[name] == true
end

-- Whether offer `name` is on show for the player at all, theirs already or not (a pack of snacks there is no room for).
-- Reads vide sources.
function ShopController.IsShowing(name: string): boolean
	return Parts.IsOffered(state, ShopCore.ByName[name])
end

-- When the Starter Pack stops being offered to the player, os.time(), 0 while its clock has not started (their first
-- match does); nil while there is none to offer: over, held already, off sale, or the server has not said yet. Reads
-- vide sources.
function ShopController.StarterEndsAt(): number?
	return if ShopController.IsOffering(ShopCore.STARTER) then state.StarterEndsAt() else nil
end

-- Whether the player's time for the Starter Pack has run out. Reads a vide source.
function ShopController.IsStarterOver(): boolean
	return state.IsStarterOver()
end

-- Whether offer `name` may be offered to the player now: not theirs, and on sale to them. Reads vide sources.
function ShopController.IsOffering(name: string): boolean
	return not state.Owned()[name] and Parts.IsOffered(state, ShopCore.ByName[name])
end

-- The bundle the lobby's badge offers the player today, by Name: one they do not hold, a day each. nil until the Starter
-- Pack is behind them, held or over (its clock starts after their first match), and once every bundle is theirs. Reads
-- vide sources.
function ShopController.BundleOfDay(): string?
	if not state.Owned()[ShopCore.STARTER] and not state.IsStarterOver() then return nil end
	local bundle = ShopCore.BundleOn(Workspace:GetServerTimeNow(), function(offer: ShopCore.TOffer): boolean
		return ShopController.IsOffering(offer.Name)
	end)
	return if bundle then bundle.Name else nil
end

-- The Robux offer `name` costs the player (regional pricing), its listed price until Roblox has said. Reads a vide source.
function ShopController.PriceOf(name: string): number
	local prices = if state.Prices then state.Prices() else nil
	return if prices and prices[name] then prices[name] else ShopCore.ByName[name].Robux
end

-- Whether the player is trying offer `name` now: the game's own free trial of it on (Shop.Trials, TrialsCore), or
-- Roblox's session trial of its pass (ShopCore.TRIALS, Shop.State). Reads vide sources.
function ShopController.IsTrying(name: string): boolean
	local trial = state.Trials()[name]
	return state.Trying()[name] == true or (trial ~= nil and trial.State == 0)
end

-- The game's own free trial the player took of offer `name` (Shop.Trials), nil for none. Reads a vide source.
function ShopController.Trial(name: string): Types.TTrialView?
	return state.Trials()[name]
end

-- Every free trial the player took, by offer Name. Reads a vide source.
function ShopController.Trials(): { [string]: Types.TTrialView }
	return state.Trials()
end

-- Tells the server an ended free trial's question was answered (Shop.TrialAsked): it is not asked again.
function ShopController.AnswerTrial(name: string)
	local index = table.find(ShopCore.OFFERS, ShopCore.ByName[name])
	if index then ClientNetworkShop.TrialAsked.Fire(index) end
end

-- The offer whose free trial the lobby's toast should tell of (TrialsController's): one the player may start now, on
-- sale and never turned down (Shop.TrialDeclined); nil for none. Reads vide sources.
function ShopController.TrialToTell(): string?
	local declined = state.TrialsDeclined()
	for name in state.TrialsOpen() do
		local offer = ShopCore.ByName[name]
		if not offer or declined[name] or not ShopCore.IsOnSale(offer) then continue end
		if Parts.TrialMode(state, offer) == "Free" then return name end
	end

	return nil
end

-- Tells the server the toast of offer `name`'s free trial was turned down (Shop.TrialDeclined): it is not told again.
function ShopController.DeclineTrial(name: string)
	local index = table.find(ShopCore.OFFERS, ShopCore.ByName[name])
	if index then ClientNetworkShop.TrialDeclined.Fire(index) end
end

-- Asks the server to look for a free trial started in Roblox's Shop (Shop.CheckTrials), whose own event does not fire
-- for now: as the locker opens and as Roblox's menu closes. The server answers at most every few seconds.
function ShopController.CheckTrials()
	ClientNetworkShop.CheckTrials.Fire()
end

-- Offer `name`'s accent and picture (an EIcons name), as its card is drawn; nil for no offer of that name.
function ShopController.LookOf(name: string): { Accent: Color3, Picture: string }?
	return Parts.LOOKS[name]
end

-- Offer `name`'s card face (its theme's ground, light and moving pieces, as the shop's card draws it) `size` px, with
-- what is on show standing at `center`, moving while `isActive` says: layers for a frame inside a vide scope (the
-- lobby theatre's backdrop and marquee). Empty for no offer of that name.
function ShopController.Face(name: string, size: Vector2, center: Vector2, isActive: () -> boolean): { Instance }
	local offer = ShopCore.ByName[name]
	local look = Parts.LOOKS[name]
	if not offer or not look then return {} end
	return Backdrop.Build({
		Look = "Themes",
		Offer = name,
		Section = offer.Section,
		Accent = function()
			return look.Accent
		end,
		Size = size,
		Edge = 0,
		Shown = function()
			return 1
		end,
		IsActive = isActive,
		Center = center,
		IsCentered = true,
	})
end

-- Whether the offer card is up over another screen. Reads a vide source.
function ShopController.IsPopupUp(): boolean
	return state.IsPopupUp()
end

-- Where the Gems fly to: the glyph on the lobby HUD's Gems pill.
function ShopController.SetGemsTarget(glyph: GuiObject)
	gemsTarget = glyph
end

-- Stamps `name` in a per-offer stamp table and keeps Now ticking for it.
local function stampOffer(stamps: Types.Source<{ [string]: number }>, name: string, at: number?)
	local copy = table.clone(stamps())
	local now = UiClock.Now()
	copy[name] = at or now
	stamps(copy)
	stir(now + Tune.MOTION_SECONDS)
end

local function clearOffer(stamps: Types.Source<{ [string]: number }>, name: string)
	if not stamps()[name] then return end
	local copy = table.clone(stamps())
	copy[name] = nil
	stamps(copy)
end

local function say(text: string, color: Color3)
	vide.batch(function()
		state.Message(text)
		state.MessageColor(color)
		state.MessageAt(UiClock.Now())
	end)
	stir(UiClock.Now() + 4)
end

-- 0 to 1: how far the screen has sunk under Roblox's dialog. Reads vide sources.
local function promptDim(): number
	local isPrompting = state.IsPrompting()
	local seconds = if isPrompting then Tune.PROMPT_DIM_IN else Tune.PROMPT_DIM_OUT
	local t = Motion.Out(Motion.Progress(state.Now(), state.PromptToggledAt(), seconds))
	return Motion.Lerp(promptDimFrom, if isPrompting then 1 else 0, t)
end

local function setPrompting(isOn: boolean)
	if state.IsPrompting() == isOn then return end
	promptDimFrom = promptDim()
	vide.batch(function()
		state.IsPrompting(isOn)
		state.PromptToggledAt(UiClock.Now())
	end)
	stir(UiClock.Now() + math.max(Tune.PROMPT_DIM_IN, Tune.PROMPT_DIM_OUT) + 0.1)
end

local function refuse(name: string)
	stampOffer(state.RefusedAt, name)
	uiSounds.Play("Back")
end

local function glideTo(section: ShopCore.TSection)
	local frame, top = scroll, sectionTops[section]
	if not frame or not top then return end
	local most = math.max(frame.CanvasSize.Y.Offset - frame.Size.Y.Offset, 0)
	glide = { From = frame.CanvasPosition.Y / Scrollbar.Units(frame), To = math.min(top, most), At = UiClock.Now() }
	stir(UiClock.Now() + Tune.GLIDE_SECONDS + 0.1)
end

function ShopController.Open(section: ShopCore.TSection?)
	if state.IsOpen() then
		if section then glideTo(section) end
		return
	end

	Parts.FillHero()
	-- The screen opens its scroll on the section it has as it opens.
	vide.batch(function()
		state.IsOpen(true)
		state.ToggledAt(UiClock.Now())
		state.Section(section or "Featured")
		state.Page(1)
		state.PagePrev(1)
		state.PageAt(-math.huge)
		state.PageShown(0)
		state.IsHeroHeld(false)
	end)
	stir(UiClock.Now() + Tune.MOTION_SECONDS)
	SoundsCore.SetMuffled("Shop", true)
	BlurController.SetBlurred("Shop", true)
end

local function closeGift()
	if not state.GiftOffer() then return end
	vide.batch(function()
		state.GiftOffer(nil)
		state.GiftPick(0)
		state.GiftToggledAt(UiClock.Now())
	end)
	stir(UiClock.Now() + 0.5)
end

function ShopController.Close()
	if not state.IsOpen() then return end
	closeGift()
	vide.batch(function()
		state.IsOpen(false)
		state.ToggledAt(UiClock.Now())
	end)
	stir(UiClock.Now() + Tune.MOTION_SECONDS)
	SoundsCore.SetMuffled("Shop", false)
	BlurController.SetBlurred("Shop", false)
end

-- TRY's question leaves (its offer held while it does).
local function closeTry()
	if not state.IsTryUp() then return end
	vide.batch(function()
		state.IsTryUp(false)
		state.TryToggledAt(UiClock.Now())
	end)
	stir(UiClock.Now() + Dialog.Timing.SETTLED)
end

local function openPopup(key: string)
	if state.IsPopupUp() and state.Popup() == key then return end
	popupPlayed.Land, popupPlayed.Row = false, false
	vide.batch(function()
		state.Popup(key)
		state.IsPopupUp(true)
		state.PopupAt(UiClock.Now())
		state.PopupOpenedAt(UiClock.Now())
		state.PopupClock(UiClock.Now())
	end)
	stir(UiClock.Now() + Tune.MOTION_SECONDS)
	SoundsCore.SetMuffled("Offer", true)
	BlurController.SetBlurred("Offer", true)
	uiSounds.Play("Open")
end

-- Shows offer `name`'s card over the screen up (a bundle a slab names): its price and gift under it.
function ShopController.ShowOffer(name: string)
	local offer = ShopCore.ByName[name]
	if not offer or not Popup.CanShow(name) then return end
	if not Parts.IsOffered(state, offer) then
		uiSounds.Play("Back")
		return
	end
	plusClaim = nil
	openPopup(name)
end

-- Shows offer `name`'s card over the lobby with its TRY's question coming as the card's buttons deal in (the trial
-- toast's TRY): CANCEL leaves the card, with its price, up.
function ShopController.ShowTrial(name: string)
	ShopController.ShowOffer(name)
	if state.IsPopupUp() and state.Popup() == name then tryOnDeal = name end
end

-- Shows the Plus card of gun `gunId`, one Roblox Plus members get free: GET PLUS under it, or CLAIM FREE for a member,
-- which calls `claim`.
function ShopController.ShowPlus(gunId: number, claim: () -> ())
	local gun = DataCore.Weapons.ById[gunId]
	if not gun or not gun.IsPlus then return end
	plusClaim = claim
	openPopup(Popup.PlusKey(gunId))
end

-- Shuts the offer card: one step back, the gift list over it first. Its pieces leave with it (Popup.LEAVE_SECONDS).
function ShopController.ClosePopup()
	if state.IsPopupUp() then tryOnDeal = nil end
	if state.IsTryUp() then
		closeTry()
		return
	end
	-- Up with no card under it too: over the black market.
	if state.GiftOffer() and not state.IsOpen() then
		closeGift()
		return
	end
	if not state.IsPopupUp() then return end
	vide.batch(function()
		state.IsPopupUp(false)
		state.PopupAt(UiClock.Now())
	end)
	plusClaim = nil
	stir(UiClock.Now() + Popup.LEAVE_SECONDS + 0.1)
	SoundsCore.SetMuffled("Offer", false)
	BlurController.SetBlurred("Offer", false)
end

local function giftPlayers(): { Types.TGiftPlayer }
	local list = {}
	for _, player in Players:GetPlayers() do
		if player == LocalPlayer then continue end
		table.insert(
			list,
			{ UserId = player.UserId, Name = player.Name, DisplayName = player.DisplayName, Where = "Here" }
		)
	end
	table.sort(list, function(a, b)
		return string.lower(a.DisplayName) < string.lower(b.DisplayName)
	end)

	return list
end

-- Reads the friends for the list that is up, in the background, less whoever is in this server.
local function readGiftFriends()
	task.spawn(function()
		local read = GiftFriends.Read()
		local list = {}
		for _, friend in read or {} do
			if not Players:GetPlayerByUserId(friend.UserId) then table.insert(list, friend) end
		end
		state.GiftFriends(list)
	end)
end

-- Whether this player may buy `offer` for somebody else now.
local function isGiftable(offer: ShopCore.TOffer): boolean
	if offer.GiftProductId == 0 or not Parts.IsOffered(state, offer) then return false end
	if not SwitchesCore.IsSystemOn(ESystems.Gifts) or not SwitchesCore.IsProductOn(offer.GiftProductId) then
		return false
	end
	-- Nor a bundle holding spins or brews, where random items are restricted.
	return not (state.IsRestricted() and (offer.IsRandomItem or ShopCore.HasRandomContent(offer)))
end

-- Opens the gift list for offer `name` over whatever screen is up; refused, its price shakes.
function ShopController.OpenGift(name: string)
	local offer = ShopCore.ByName[name]
	if not offer or not isGiftable(offer) then
		refuse(name)
		return
	end

	vide.batch(function()
		state.GiftPlayers(giftPlayers())
		state.GiftFriends(nil)
		state.GiftPick(0)
		state.GiftAnswers({})
		state.GiftOffer(name)
		state.GiftToggledAt(UiClock.Now())
	end)
	stir(UiClock.Now() + 1)
	readGiftFriends()
end

-- The hero card turns to `page` (wrapped round its pages), sliding the way `step` says.
local function turnTo(page: number, step: number)
	if #Parts.HERO == 0 then return end
	page = (page - 1) % #Parts.HERO + 1
	if page == state.Page() then return end
	vide.batch(function()
		state.PagePrev(state.Page())
		state.Page(page)
		state.PageStep(step)
		state.PageAt(UiClock.Now())
		state.PageShown(0)
	end)
	stir(UiClock.Now() + Tune.PAGE_SETTLE)
end

local actions: Types.TShopActions = {
	Close = ShopController.Close,
	TurnPage = function(step: number)
		turnTo(state.Page() + step, step)
		SoundsCore.PlayClick()
	end,
	PickPage = function(page: number)
		if page == state.Page() then return end
		turnTo(page, if page > state.Page() then 1 else -1)
		SoundsCore.PlayClick()
	end,
	-- The section picked lights at once (the scroll does not relight a tab through the glide), and its tab's gesture
	-- runs on the clock (TabBar).
	PickSection = function(section: ShopCore.TSection)
		local now = UiClock.Now()
		vide.batch(function()
			state.SectionAt(now)
			state.Section(section)
		end)
		glideTo(section)
		stir(now + TabBar.PICK_SECONDS)
		SoundsCore.PlayClick()
	end,
	-- An offer with a product through Roblox's product prompt, a pass through its own; the price holds in until the prompt
	-- is answered.
	Buy = function(name: string)
		local offer = ShopCore.ByName[name]
		if not offer then return end
		local isPass = offer.ProductId == 0
		local id = if isPass then offer.GamePassId else offer.ProductId
		if id == 0 or not Parts.IsOffered(state, offer) then
			refuse(name)
			return
		end

		stampOffer(state.PressedAt, name)
		setPrompting(true)
		if isPass then
			MarketplaceService:PromptGamePassPurchase(LocalPlayer, id)
		else
			MarketplaceService:PromptProductPurchase(LocalPlayer, id)
		end
	end,
	OpenGift = ShopController.OpenGift,
	CloseGift = closeGift,
	-- The server checks the pick and prompts the gift product; its answer comes back as GiftResult. The list stays up, so
	-- a pick refused, or a dialog turned down, leaves the rest of it to pick from.
	SendGift = function(userId: number)
		local name = state.GiftOffer()
		if not name or state.GiftPick() ~= 0 then return end
		state.GiftPick(userId)
		stampOffer(state.PressedAt, name)
		setPrompting(true)
		ClientNetworkShop.Gift.Fire(ShopCore.IndexOf[name], userId)
	end,
	-- Held on where it opens while the panel grows in: its scale changes how many screen px that is.
	MarkScroll = function(frame: ScrollingFrame, tops: { [ShopCore.TSection]: number }, startY: number)
		scroll = frame
		sectionTops = tops
		glide = { From = startY, To = startY, At = UiClock.Now() }
		stir(UiClock.Now() + Tune.GLIDE_SECONDS + 0.1)
	end,
	Stir = function(seconds: number)
		stir(UiClock.Now() + seconds)
	end,
	ClosePopup = ShopController.ClosePopup,
	-- Roblox's Plus prompt is the server's to open (Shop.GetPlus); its answer (Shop.Plus) lifts the dim.
	GetPlus = function()
		local key = state.Popup()
		local gunId = if key then Popup.GunOf(key) else nil
		if not gunId or not state.IsPopupUp() or state.PressedAt()[Parts.PLUS] then return end
		stampOffer(state.PressedAt, Parts.PLUS)
		setPrompting(true)
		ClientNetworkShop.GetPlus.Fire(gunId)
	end,
	ClaimPlus = function()
		local claim = plusClaim
		if not claim or not state.IsPlusMember() then return end
		ShopController.ClosePopup()
		claim()
	end,
	-- TRY: its question while the trial is free to take; a shake once off sale; nothing while it is on.
	Try = function(name: string)
		local offer = ShopCore.ByName[name]
		local mode = if offer then Parts.TrialMode(state, offer) else "None"
		if not offer or not ShopCore.IsOnSale(offer) then
			refuse(Parts.TryKey(name))
			return
		end
		if mode ~= "Free" or state.IsTryUp() then return end

		vide.batch(function()
			state.TryOffer(name)
			state.IsTryUp(true)
			state.TryToggledAt(UiClock.Now())
		end)
		stir(UiClock.Now() + Dialog.Timing.SETTLED)
		uiSounds.Play("Open")
	end,
	CancelTry = closeTry,
	-- The server starts it and answers with Shop.TrialStarted (the card leaves, its receipt plays) and Shop.Trials.
	ConfirmTry = function()
		local name = state.TryOffer()
		local index = if name then table.find(ShopCore.OFFERS, ShopCore.ByName[name]) else nil
		if not state.IsTryUp() or not index then return end
		closeTry()
		ClientNetworkShop.Try.Fire(index)
	end,
}

-- Buys offer `name` through Roblox's dialog, as its price does (an ended free trial's question asks it).
function ShopController.Buy(name: string)
	actions.Buy(name)
end

-- Offer `name`'s price slab (Parts.Price: the Robux and its amount, in while Roblox's dialog is up), `size` px, placed
-- by `props`, its light crossing it on `call` (1 at rest): for a question that sells it (TrialsController's). Nil for
-- no such offer. Built inside the caller's vide scope.
function ShopController.PriceButton(
	name: string,
	size: Vector2,
	textSize: number,
	props: { [any]: any },
	call: () -> number
): TextButton?
	local offer = ShopCore.ByName[name]
	if not offer then return nil end
	return Parts.Price(state, actions, offer, size, textSize, props, call)
end

-- The section `step` on from the one in view, round past the end (the pad's shoulders).
function ShopController.TurnTab(step: number)
	if not state.IsOpen() then return end
	local sections = Parts.SectionsOn(state)
	local at = 1
	for index, section in sections do
		if section.Key == state.Section() then at = index end
	end
	actions.PickSection(sections[(at - 1 + step) % #sections + 1].Key)
end

-- ============================== The receipt ==============================

-- Queues a receipt; the Gems it will fly are held back from the pill from now, the frame the server paid them.
local function enqueue(receipt: Types.TReceipt)
	if #receipt.Rows == 0 then return end
	local gems = Receipts.GemsPaid(receipt)
	if gems > 0 then heldGems(heldGems() + gems) end
	table.insert(queue, { Receipt = receipt, At = os.clock() })
end

-- Queues the card of a purchase that could not be given, or puts it on the one still waiting its turn: after a crash they
-- all come as the player joins.
local function enqueueUndelivered(purchase: Types.TUndelivered)
	for _, entry in queue do
		local purchases = entry.Undelivered
		if not purchases or #purchases >= Receipts.MAX_UNDELIVERED then continue end
		local joined = table.clone(purchases)
		table.insert(joined, purchase)
		local receipt = Receipts.Undelivered(joined)
		if not receipt then return end
		heldGems(heldGems() + Receipts.GemsPaid(receipt) - Receipts.GemsPaid(entry.Receipt))
		entry.Receipt = receipt
		entry.Undelivered = joined
		return
	end

	local receipt = Receipts.Undelivered({ purchase })
	if not receipt then return end
	enqueue(receipt)
	queue[#queue].Undelivered = { purchase }
end

-- Thanks this player for a donation of `robux`, `total` given in all (LeaderboardController hears Leaderboards.Donated):
-- its receipt plays as a purchase's does. Here, below the queue it joins.
function ShopController.Thank(robux: number, total: number)
	enqueue(Receipts.Donation(robux, total))
end

-- The receipt for `offer`, granted to this player (`giver` "" when bought) or given by them to `receiver`.
local function receiptOf(offer: ShopCore.TOffer, giver: string, receiver: string?, refund: number): Types.TReceipt
	return Receipts.Build(offer, {
		Giver = giver,
		Receiver = receiver,
		Refund = refund,
		IsRestricted = state.IsRestricted(),
	})
end

local function showReceipt(receipt: Types.TReceipt, now: number)
	played.Slam, played.Ribbon = false, false
	table.clear(printed)
	table.clear(stamped)
	table.clear(ticks)
	local plan = Receipts.Plan(receipt, now)
	-- The plan before the receipt: the view is built as the receipt arrives and reads it at once.
	vide.batch(function()
		state.ReceiptNow(now)
		state.ReceiptPlan(plan)
		state.ReceiptLeftAt(math.huge)
		state.ReceiptCalledAt(-math.huge)
		state.Receipt(receipt)
	end)
	nextCall = plan.ButtonAt + Tune.CALL_EVERY
	stirReceipt(plan.ButtonAt + Tune.RECEIPT_SETTLE)
	SoundsCore.SetMuffled("Receipt", true)
	BlurController.SetBlurred("Receipt", true)
	uiSounds.Play("OpenReceipt")
end

-- Whether a receipt is up and still revealing (a press lands it all), or over and waiting for CONTINUE.
local function isRevealing(now: number): boolean
	local plan = state.ReceiptPlan()
	return state.Receipt() ~= nil and plan ~= nil and now < plan.ButtonAt
end

local function isWaiting(now: number): boolean
	local plan = state.ReceiptPlan()
	return state.Receipt() ~= nil and plan ~= nil and now >= plan.ButtonAt and state.ReceiptLeftAt() == math.huge
end

local function hurryReceipt(now: number)
	local plan = state.ReceiptPlan()
	if not plan or not isRevealing(now) or plan.HurriedAt < math.huge then return end
	local hurried = Receipts.Hurry(plan, now)
	state.ReceiptPlan(hurried)
	nextCall = hurried.ButtonAt + Tune.CALL_EVERY
	stirReceipt(hurried.ButtonAt + Tune.RECEIPT_SETTLE)
end

local function continueReceipt()
	local now = UiClock.Now()
	if not isWaiting(now) then return end
	state.ReceiptLeftAt(now)
	stirReceipt(now + Receipt.LEAVE_SECONDS + 0.1)
	SoundsCore.SetMuffled("Receipt", false)
	BlurController.SetBlurred("Receipt", false)
end

-- Heard as the first of what goes on; the server puts on what the player owns of it (EquipmentService).
local function equipReceipt()
	local receipt = state.Receipt()
	local wears = if receipt then receipt.Wears else nil
	if not wears or not isWaiting(UiClock.Now()) then return end
	ClientNetworkEquipment.PutOn.Fire(wears)
	uiSounds.Equip(EquipmentCore.LookById[wears[1]].Material)
	continueReceipt()
end

local receiptActions: Types.TReceiptActions = {
	Press = function()
		local now = UiClock.Now()
		if isRevealing(now) then
			hurryReceipt(now)
		else
			continueReceipt()
		end
	end,
	Continue = continueReceipt,
	Equip = equipReceipt,
}

-- A line's Gems burst out of its icon into the pill; what other flights still hold stays held. With no pill or no
-- receipt to fly from, the hold lets go and the pill rolls them up.
local function payGems(receipt: Types.TReceipt, index: number, now: number)
	local gems = receipt.Rows[index].Count or 0
	local flight, root, glyph = payout, receiptRoot, gemsTarget
	if not flight or not root or not glyph or not glyph.Parent then
		heldGems(math.max(heldGems() - gems, 0))
		return
	end

	-- Worked out rather than read off the icon: a hurried line is placed in the same frame, before it is laid out.
	local place = Receipt.Place(receipt)
	local from = root.AbsolutePosition + Receipt.IconAt(place, index) * state.Scale()
	local others = heldGems() - gems
	flight.Burst(from, gems, now, function(owed: number)
		heldGems(math.max(others, 0) + owed)
		isLandingGems(owed > 0)
	end)
end

-- The receipt's beats due this frame: its sounds, its lines' ticks and Gems, the light's calls while it waits, and its
-- end, when the offer's card behind it cheers. A hurry plays every beat at once, without the lines' sounds.
local function stepReceipt(now: number)
	local receipt, plan = state.Receipt(), state.ReceiptPlan()
	if not receipt or not plan then return end
	local isHurried = plan.HurriedAt <= now

	if not played.Slam and now >= plan.SlamAt then
		played.Slam = true
		uiSounds.Reward(receipt.Tier)
	end
	-- The lines that unlock something, down to the one looked at.
	local unlocks = 0
	for index, rowPlan in plan.Rows do
		local data = receipt.Rows[index]
		if data.Tag then
			unlocks += 1
		end
		if stamped[index] then continue end
		local count = data.Count or 0
		if not printed[index] and now >= rowPlan.PrintAt then
			printed[index] = true
			if not isHurried then uiSounds.Play("Deal") end
		end
		if now >= rowPlan.StampAt then
			stamped[index] = true
			if not isHurried then
				if data.Tag then
					uiSounds.Unlock(unlocks - 1)
				else
					uiSounds.Play("CountLand")
				end
			end
			if data.PaysGems and count > 0 then payGems(receipt, index, now) end
		elseif count > 0 and not isHurried and now >= rowPlan.LandAt then
			local tick = math.floor((now - rowPlan.LandAt) / (rowPlan.StampAt - rowPlan.LandAt) * Tune.ROLL_TICKS)
			if tick > (ticks[index] or 0) then
				ticks[index] = tick
				uiSounds.Count(tick - 1, Tune.ROLL_TICKS)
			end
		end
	end
	if receipt.Ribbon and not played.Ribbon and now >= plan.RibbonAt then
		played.Ribbon = true
		uiSounds.Play("Stamp")
	end

	local leftAt = state.ReceiptLeftAt()
	if leftAt == math.huge and now >= nextCall then
		nextCall = now + Tune.CALL_EVERY
		state.ReceiptCalledAt(now)
		stirReceipt(now + Tune.CALL_SECONDS)
	end
	if now < leftAt + Receipt.LEAVE_SECONDS then return end

	-- Gone: the plan stays, so nothing still reading it as the view is taken down finds it missing.
	state.Receipt(nil)
	stampOffer(state.GrantedAt, receipt.Offer, now)
end

-- The next receipt, once the loading screen has lifted (a purchase made outside the game is granted on joining,
-- under it), the one before has gone, Roblox's dialog has closed (or it was waited on long enough) and the lobby is
-- not showing the last run's results.
local function pump(now: number)
	if not LoadingGate.IsLifted then return end
	if state.Receipt() or #queue == 0 or LobbyEnteringController.IsOpen() then return end
	local entry = queue[1]
	if state.IsPrompting() and os.clock() - entry.At < Tune.MAX_DIALOG_WAIT then return end
	table.remove(queue, 1)
	showReceipt(entry.Receipt, now)
end

-- A key or a pad button (not a stick) lands the reveal at once; once it is over, a confirming one continues.
local function onInput(input: InputObject, isTaken: boolean)
	-- Typed into chat, or taken by a focused button (AWESOME! answers its own press).
	if isTaken then return end
	local now = UiClock.Now()
	local key = input.KeyCode
	if isRevealing(now) then
		local kind = input.UserInputType
		local isPad = string.sub(kind.Name, 1, 7) == "Gamepad"
		local isStick = key == Enum.KeyCode.Thumbstick1 or key == Enum.KeyCode.Thumbstick2
		if kind == Enum.UserInputType.Keyboard or (isPad and not isStick) then hurryReceipt(now) end
		return
	end

	if
		key == Enum.KeyCode.Return
		or key == Enum.KeyCode.KeypadEnter
		or key == Enum.KeyCode.ButtonA
		or key == Enum.KeyCode.ButtonB
	then
		continueReceipt()
	end
end

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	state.Scale(math.max(math.min(viewport.Y / Tune.DESIGN.Y, viewport.X / Tune.DESIGN.X), 0.01))
end

-- Each frame: the glide, the receipt's turn and beats, a prompt nobody answered, the countdown's second.
local function step(now: number)
	local current = glide
	local frame = scroll
	if current and frame then
		local t = Motion.Progress(now, current.At, Tune.GLIDE_SECONDS)
		local y = Motion.Lerp(current.From, current.To, Motion.Decelerate(t))
		frame.CanvasPosition = Vector2.new(0, y * Scrollbar.Units(frame))
		if t >= 1 then glide = nil end
	end

	-- The offer card's own clock while it is drawn (its particles move on as it leaves); its pieces go once it has
	-- left. Its beats: the card landing with its reveal, the buttons dealt in under it.
	local key = state.Popup()
	if key then state.PopupClock(now) end
	-- The titles move at the UI's rate, only while seen.
	local isTitleMoving = (state.IsOpen() or key ~= nil)
		and GraphicsQualityController.Tier() > GraphicsQualityController.LOW
	state.IsTitleMoving(isTitleMoving)
	if isTitleMoving and UiClock.HasStepped() then state.TitleClock(now) end
	if state.IsPopupUp() then
		local since = now - state.PopupAt()
		if not popupPlayed.Land and since >= Popup.LAND_AT then
			popupPlayed.Land = true
			local gunId = Popup.GunOf(key :: string)
			local gun = if gunId then DataCore.Weapons.ById[gunId] else nil
			-- A gun under Epic still reveals as one: the card is an offer, never a plain thing.
			local tier = if gun then ERarities[gun.Rarity] else ERarities.Legendary
			uiSounds.Reveal(math.max(tier, ERarities.Epic))
		end
		if not popupPlayed.Row and since >= Popup.ROW_AT then
			popupPlayed.Row = true
			local trying = tryOnDeal
			tryOnDeal = nil
			-- TRY's question opens with a sound of its own over the buttons' deal.
			if trying and trying == key then
				actions.Try(trying)
			else
				uiSounds.Play("Deal")
			end
		end
	elseif key and now - state.PopupAt() > Popup.LEAVE_SECONDS then
		state.Popup(nil)
	end

	-- The Starter Pack's time running out: its card goes from the shop, and leaves if it is the one up over the lobby.
	local endsAt = state.StarterEndsAt()
	if
		endsAt
		and not state.IsStarterOver()
		and ShopCore.IsOver(ShopCore.STARTER, endsAt, Workspace:GetServerTimeNow())
	then
		state.IsStarterOver(true)
		if key == ShopCore.STARTER then ShopController.ClosePopup() end
	end

	-- Before its beats: one leaving this frame lets the next in on the frame after, so the view is built again.
	pump(now)
	stepReceipt(now)

	for name, at in state.PressedAt() do
		if now - at > Tune.PROMPT_TIMEOUT then clearOffer(state.PressedAt, name) end
	end
	if state.IsPrompting() and now - state.PromptToggledAt() > Tune.PROMPT_TIMEOUT then
		setPrompting(false)
		state.GiftPick(0)
	end

	-- The hero's page counts on while it is looked at and nothing is over the shop, and turns on by itself.
	local dt = now - lastStep
	lastStep = now
	local isPaused = state.IsHeroHeld() or state.IsPrompting() or state.GiftOffer() ~= nil or state.Receipt() ~= nil
	if state.IsOpen() and not isPaused then
		local shown = state.PageShown() + dt
		if shown >= Parts.PageSeconds(Parts.HERO[state.Page()]) then
			turnTo(state.Page() + 1, 1)
		else
			state.PageShown(shown)
		end
	end
end

-- Where the pad's selection lands: the first price in the window the scroll is on, or is gliding to as a tab turns, or
-- the first gift there with every price in it owned. The top-left price of the whole canvas is the first card's, out of
-- the window.
local function padFirst(): GuiObject?
	local frame = scroll
	if not frame or not frame.Parent then return nil end
	local height = frame.Size.Y.Offset
	if height <= 0 then return nil end
	local scale = Scrollbar.Units(frame)
	local scrolled = frame.CanvasPosition.Y / scale
	local current = glide
	local top = if current then current.To else scrolled
	local origin = frame.AbsolutePosition

	local best: GuiObject? = nil
	local bestAt = Vector2.new(math.huge, math.huge)
	local isBestPrice = false
	for _, descendant in frame:GetDescendants() do
		local isPrice = descendant.Name == "Price"
		if not (isPrice or descendant.Name == "Gift") or not descendant:IsA("GuiObject") then continue end
		local at = (descendant.AbsolutePosition - origin) / scale + Vector2.new(0, scrolled)
		if at.Y < top or at.Y > top + height or not GamepadController.CanTake(descendant) then continue end
		-- A price before any gift, then the top-left one.
		local isBetter = if best and isPrice ~= isBestPrice
			then isPrice
			else at.Y < bestAt.Y - 1 or (math.abs(at.Y - bestAt.Y) <= 1 and at.X < bestAt.X)
		if isBetter then
			best, bestAt, isBestPrice = descendant, at, isPrice
		end
	end

	return best
end

-- Whether the pad's selection is on one of the hero's buttons.
local function isOnHero(): boolean
	local selected = GuiService.SelectedObject
	return selected ~= nil and selected:FindFirstAncestor("HeroCard") ~= nil
end

-- The hero turned by the pad: the selection goes with it, onto the same button (its price, its gift) on the page
-- coming in.
local function turnHero(way: number)
	local selected = GuiService.SelectedObject
	actions.TurnPage(way)
	if not selected then return end
	local name = selected.Name
	GamepadController.SetFocus(function(): GuiObject?
		local gui = LocalPlayer.PlayerGui:FindFirstChild("Shop")
		local hero = if gui then gui:FindFirstChild("HeroCard", true) else nil
		local page = if hero then hero:FindFirstChild(`Page{state.Page()}`, true) else nil
		return GamepadController.Find(page, { name })
	end)
end

-- What the benchmark presses on the shop: each page of the hero, its film playing, and who to give the first gift to.
local function benchPages(): { GamepadController.TScreenPress }
	local presses: { GamepadController.TScreenPress } = {}
	for _, key in Parts.HERO do
		table.insert(presses, {
			Name = `hero {key}`,
			Seconds = Tune.BENCH_PAGE,
			Press = function()
				actions.PickPage(table.find(Parts.HERO, key) or 1)
			end,
		})
	end
	for _, offer in ShopCore.OFFERS do
		if offer.GiftProductId == 0 then continue end
		table.insert(presses, {
			Name = "gift list",
			Press = function()
				actions.OpenGift(offer.Name)
			end,
		})
		break
	end

	return presses
end

-- Every card the offer card can show: each offer's that has one, and each Plus gun's.
local function popupKeys(): { string }
	local keys = {}
	for _, offer in ShopCore.OFFERS do
		if Popup.CanShow(offer.Name) then table.insert(keys, offer.Name) end
	end
	for _, gun in DataCore.Weapons.All do
		if gun.IsPlus then table.insert(keys, Popup.PlusKey(gun.Id)) end
	end

	return keys
end

-- The player's own body for the class bundles' scenes: a copy of their character as the lobby dresses it, less what
-- the equipment screen puts on it (EquipmentWearController's "Equipment" folder: the scene dresses it in the bundle's
-- set) and what it holds.
local function avatarCopy(): Model?
	local character = selfCharacter
	if not character then return nil end
	local wasArchivable = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = wasArchivable
	for _, child in copy:GetChildren() do
		if child:IsA("Tool") or child:IsA("BaseScript") or child.Name == "Equipment" then child:Destroy() end
	end
	return copy
end

-- Asks Roblox what this player pays for each offer: it prices them by region (and Plus), and its prompt asks that, so
-- the slab says it too. One it does not answer for keeps its listed price, as every sum in Gems does. A pass Roblox has
-- off sale is taken off every screen until a later join finds it on.
-- All are asked at once: one after another the last answer came 26 s after the join on a phone, by when the shop was
-- built, and a pass off sale had it thrown away whole and built again, a frame of 594 ms (LOOP.md, 2026-12-30).
local arePricesIn = source(false)
local function fetchPrices()
	local prices: { [string]: number } = {}
	local asked = {}
	for _, offer in ShopCore.OFFERS do
		if offer.ProductId ~= 0 or offer.GamePassId ~= 0 then table.insert(asked, offer) end
	end

	local left = #asked
	for _, offer in asked do
		task.spawn(function()
			local isPass = offer.ProductId == 0
			local id = if isPass then offer.GamePassId else offer.ProductId
			local infoType = if isPass then Enum.InfoType.GamePass else Enum.InfoType.Product
			local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, id, infoType)
			if ok and type(info) == "table" then
				if isPass and info.IsForSale == false then ShopCore.OffSale[offer.Name] = true end
				local robux = info.PriceInRobux
				if type(robux) == "number" and robux > 0 then prices[offer.Name] = robux end
			end
			left -= 1
			if left > 0 then return end
			state.Prices(prices)
			arePricesIn(true)
		end)
	end
end

ShopController.OnStart = function()
	fetchPrices()
	Stage.Avatar = avatarCopy
	-- On a pad: the selection on its first card as it opens, B shuts it, LB / RB turn its sections. Over it, the gift
	-- list (B shuts the list first) and the receipt (its own keys continue it).
	GamepadController.Screen({
		Name = "GiftList",
		IsOpen = function()
			return state.GiftOffer() ~= nil
		end,
		Close = actions.CloseGift,
		-- The shop's own list, or the one over the offer card.
		First = function(): GuiObject?
			local inShop = GamepadController.FirstIn("Shop", { "Select", "Empty" })
			local inOffer = GamepadController.FirstIn("Offer", { "Select", "Empty" })
			return if state.IsOpen() then inShop() else inOffer()
		end,
	})
	GamepadController.Screen({
		Name = "Offer",
		IsOpen = state.IsPopupUp,
		Close = ShopController.ClosePopup,
		First = GamepadController.FirstIn("Offer", { "Price", "Plus" }),
		Root = GamepadController.RootOf("Offer"),
	})
	GamepadController.Screen({
		Name = "TryTrial",
		IsOpen = state.IsTryUp,
		Close = closeTry,
		First = GamepadController.FirstIn("Offer", { "Answer" }),
		Root = GamepadController.RootOf("Offer"),
	})
	GamepadController.Screen({
		Name = "Receipt",
		IsOpen = function()
			return state.Receipt() ~= nil
		end,
		First = GamepadController.FirstIn("Receipt", { "Continue" }),
		Root = GamepadController.RootOf("Receipt"),
		KeepsRunKeys = true,
		Bench = {
			Name = "Receipt",
			-- A class bundle's: every kind of line there is, and Gems to fly. Nothing is given.
			Open = function()
				for _, offer in ShopCore.OFFERS do
					if not offer.Class then continue end
					enqueue(receiptOf(offer, "", nil, 0))
					return
				end
			end,
			Shut = receiptActions.Press,
			RestSeconds = 6,
		},
	})
	GamepadController.Screen({
		IsOpen = ShopController.IsOpen,
		Close = ShopController.Close,
		Bench = { Open = ShopController.Open, Presses = benchPages() },
		First = function(): GuiObject?
			-- Never a price out of the window: the cards in it are still being built as it first opens.
			return padFirst() or GamepadController.FirstIn("Shop", { "Exit" })()
		end,
		Prev = function()
			ShopController.TurnTab(-1)
		end,
		Next = function()
			ShopController.TurnTab(1)
		end,
		Root = GamepadController.RootOf("Shop"),
		Gui = "Shop",
		Tabs = { First = "Tab1", Last = `Tab{#Parts.SECTIONS}` },
		-- While the selection is on the hero (its price, its gift), L2 / R2 turn its pages, standing beside its arrows,
		-- which (with its pips) are no stops for the pad.
		Keys = {
			{
				Key = Enum.KeyCode.ButtonL2,
				Button = { "Back" },
				Place = "Before",
				When = isOnHero,
				Press = function()
					turnHero(-1)
				end,
			},
			{
				Key = Enum.KeyCode.ButtonR2,
				Button = { "On" },
				Place = "After",
				When = isOnHero,
				Press = function()
					turnHero(1)
				end,
			},
		},
	})
	local isPayingOut = source(false)
	vide.mount(function()
		-- Drawn only while it is up or still leaving: shut, it costs nothing.
		local isDrawn = vide.derive(function(): boolean
			return state.IsOpen() or state.Now() - state.ToggledAt() < Tune.LEAVE_SECONDS
		end)
		-- Once for both its bindings, which then sit still while Now ticks for the rest of the screen.
		local promptDimmed = vide.derive(promptDim)
		local built = GemPayout.Build(state.Scale, function(): Vector2?
			local glyph = gemsTarget
			if not glyph or not glyph.Parent then return nil end
			return glyph.AbsolutePosition + glyph.AbsoluteSize / 2
		end)
		payout = built

		local receiptFrame = create("Frame")({
			Name = "Root",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(Tune.DESIGN.X, Tune.DESIGN.Y),
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = state.Scale }),
			-- Built once per receipt: one leaves (nil) a frame before the next comes. Its pieces are destroyed after
			-- vide has unparented them: it unparents a branch's instances after its cleanup, and a destroyed
			-- instance's Parent is locked.
			vide.show(state.Receipt, function()
				local pieces = Receipt.Build(state, state.Receipt() :: Types.TReceipt, receiptActions)
				vide.cleanup(function()
					for _, piece in pieces do
						if typeof(piece) == "Instance" then task.defer(piece.Destroy, piece) end
					end
				end)
				return pieces
			end),
		})
		receiptRoot = receiptFrame

		return {
			create("ScreenGui")({
				Name = "Shop",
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
					Size = UDim2.fromOffset(Tune.DESIGN.X, Tune.DESIGN.Y),
					BackgroundTransparency = 1,
					create("UIScale")({ Scale = state.Scale }),
					-- Built again only for other offers: one put on or off sale, random items where they are restricted.
					Kept.Show(isDrawn, function(): { any }
						vide.cleanup(function()
							scroll = nil
							glide = nil
						end)
						-- As Open does: what is sold can have changed since the last time, or since the join.
						Parts.FillHero()
						return Screen.Build(state, actions)
					end, function(): string
						return Parts.OnShow(state)
					end, arePricesIn),
				}),
				-- Over every piece of the screen while Roblox's dialog is up, taking the clicks meant for them.
				create("TextButton")({
					Name = "PromptDim",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(4, 4),
					ZIndex = 2,
					BackgroundColor3 = Color3.new(),
					BorderSizePixel = 0,
					AutoButtonColor = false,
					Text = "",
					BackgroundTransparency = function()
						return 1 - Tune.PROMPT_DIM * promptDimmed()
					end,
					Visible = function()
						return promptDimmed() > 0
					end,
				}),
			}),
			-- The offer card over another screen, drawn while it is up or leaving.
			create("ScreenGui")({
				Name = "Offer",
				ResetOnSpawn = false,
				IgnoreGuiInset = true,
				ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
				ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
				DisplayOrder = Tune.POPUP_DISPLAY_ORDER,
				Enabled = function()
					return state.Popup() ~= nil or (not state.IsOpen() and Gift.IsDrawn(state))
				end,
				create("Frame")({
					Name = "Root",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(Tune.DESIGN.X, Tune.DESIGN.Y),
					BackgroundTransparency = 1,
					create("UIScale")({ Scale = state.Scale }),
					Popup.Build(state, actions, promptDimmed, popupKeys()),
				}),
			}),
			-- The receipt, and the Gems flying into the pill over its dim.
			create("ScreenGui")({
				Name = "Receipt",
				ResetOnSpawn = false,
				IgnoreGuiInset = true,
				ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
				ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
				DisplayOrder = Tune.RECEIPT_DISPLAY_ORDER,
				Enabled = function()
					return state.Receipt() ~= nil or isPayingOut()
				end,
				receiptFrame,
				built.Layer,
			}),
		}
	end, LocalPlayer:WaitForChild("PlayerGui"))

	RunService.PreRender:Connect(frameLabel("ShopController", function()
		local now = UiClock.Now()
		vide.batch(function()
			step(now)
		end)

		local current = payout
		local isBusy = current ~= nil and current.Step(now)
		if isBusy ~= isPayingOut() then isPayingOut(isBusy) end
		if not isBusy and isLandingGems() then isLandingGems(false) end
	end))

	local camera = Workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	updateScale()
end

UserInputService.InputBegan:Connect(onInput)

-- A prompt answered: Roblox's dialog is down, so a receipt may play; a no lets the price go at once; a yes waits for
-- the server's Granted.
MarketplaceService.PromptProductPurchaseFinished:Connect(
	function(userId: number, productId: number, isPurchased: boolean)
		if userId ~= LocalPlayer.UserId then return end
		setPrompting(false)
		local entry = ShopCore.ByProduct[productId]
		if entry and not isPurchased then clearOffer(state.PressedAt, entry.Offer.Name) end
		if not entry or not entry.IsGift then return end
		state.GiftPick(0)
		if isPurchased then closeGift() end
	end
)
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, isPurchased: boolean)
	if player ~= LocalPlayer then return end
	setPrompting(false)
	local offer = ShopCore.ByPass[passId]
	if offer and not isPurchased then clearOffer(state.PressedAt, offer.Name) end
end)

ServerNetworkShop.State.On(function(owned: { number }, isRestricted: boolean, trying: { number }, starterEndsAt: number)
	local byName, tryingByName = {}, {}
	for _, index in owned do
		local offer = ShopCore.OFFERS[index]
		if offer then byName[offer.Name] = true end
	end
	for _, index in trying do
		local offer = ShopCore.OFFERS[index]
		if offer then tryingByName[offer.Name] = true end
	end

	vide.batch(function()
		state.Owned(byName)
		state.Trying(tryingByName)
		state.IsRestricted(isRestricted)
		state.StarterEndsAt(starterEndsAt)
		state.IsStarterOver(ShopCore.IsOver(ShopCore.STARTER, starterEndsAt, Workspace:GetServerTimeNow()))
	end)
end)

GuiService.MenuClosed:Connect(ShopController.CheckTrials)

-- The free trials taken: TRY's state on every card, the locker's COLORS, the lobby's toast and last question.
ServerNetworkShop.Trials.On(
	function(list: { NetworkMetaTypes.Server_Shop_Trial }, open: { number }, declined: { number })
		local byName: { [string]: Types.TTrialView } = {}
		for _, entry in list do
			local offer = ShopCore.OFFERS[entry.Offer]
			if not offer then continue end
			byName[offer.Name] = { State = entry.State, EndsAt = entry.EndsAt, IsAsked = entry.IsAsked }
		end
		local openByName: { [string]: boolean } = {}
		for _, index in open do
			local offer = ShopCore.OFFERS[index]
			if offer then openByName[offer.Name] = true end
		end
		local declinedByName: { [string]: boolean } = {}
		for _, index in declined do
			local offer = ShopCore.OFFERS[index]
			if offer then declinedByName[offer.Name] = true end
		end
		vide.batch(function()
			state.Trials(byName)
			state.TrialsOpen(openByName)
			state.TrialsDeclined(declinedByName)
		end)
	end
)

-- A free trial asked for has begun: the card leaves and its receipt plays.
ServerNetworkShop.TrialStarted.On(function(index: number)
	local offer = ShopCore.OFFERS[index]
	if not offer then return end
	if state.Popup() == offer.Name then ShopController.ClosePopup() end
	enqueue(Receipts.Trial(offer, state.IsRestricted()))
end)

-- In the same frame as the profile it changed, so the hold puts the pill back before it draws the new Gems. The price
-- lets go now; the card cheers once the receipt has left.
ServerNetworkShop.Granted.On(function(index: number, giver: string, refund: number)
	local offer = ShopCore.GIFTS[index]
	if not offer then return end
	-- A slot bought in the locker opens there, in front of its buyer.
	if giver == "" and refund == 0 and offer.HasOwnGrant and not state.PressedAt()[offer.Name] then return end
	clearOffer(state.PressedAt, offer.Name)
	-- Its receipt plays once the card it was bought from has gone.
	if giver == "" and state.Popup() == offer.Name then ShopController.ClosePopup() end
	enqueue(receiptOf(offer, giver, nil, refund))
end)

ServerNetworkShop.GiftResult.On(function(index: number, receiver: string, result: number)
	local offer = ShopCore.GIFTS[index]
	if not offer then return end
	clearOffer(state.PressedAt, offer.Name)
	if result == EGiftResult.Sent then
		enqueue(receiptOf(offer, "", receiver, 0))
		return
	end

	-- Refused before Roblox's dialog came up, so nothing will answer it.
	setPrompting(false)
	local picked = state.GiftPick()
	if state.GiftOffer() ~= offer.Name or picked == 0 then
		refuse(offer.Name)
		say(Translate.T(REFUSALS[result] or REFUSALS[EGiftResult.Failed]), Palette.Pink)
		return
	end
	local answers = table.clone(state.GiftAnswers())
	answers[picked] = { Result = result, At = UiClock.Now() }
	vide.batch(function()
		state.GiftPick(0)
		state.GiftAnswers(answers)
	end)
	stir(UiClock.Now() + 0.6)
	uiSounds.Play("Back")
end)

-- In the same frame as the profile it paid, as Granted.
ServerNetworkShop.Undelivered.On(function(productId: number, gems: number)
	enqueueUndelivered({ ProductId = productId, Gems = gems })
end)

-- In the same frame as the profile it paid, as Granted.
ServerNetworkInvites.Rewarded.On(function(name: string, gems: number, friends: number, most: number, isGift: boolean)
	enqueue(Receipts.Invite(name, gems, friends, most, isGift))
end)

-- A champion's crown given (LeaderboardService): its receipt plays as a purchase's does.
ServerNetworkLeaderboards.Crowned.On(function(cosmeticId: number)
	local receipt = Receipts.Crown(cosmeticId)
	if receipt then enqueue(receipt) end
end)

-- Whether this player is a Roblox Plus member: as their profile loads, when it changes, and as the Plus prompt they
-- asked for closes. Becoming one with the Plus card up cheers it and turns GET PLUS into CLAIM FREE.
ServerNetworkShop.Plus.On(function(isMember: boolean)
	local wasMember = state.IsPlusMember()
	if state.PressedAt()[Parts.PLUS] then
		clearOffer(state.PressedAt, Parts.PLUS)
		setPrompting(false)
	end
	state.IsPlusMember(isMember)
	if not isMember or wasMember then return end
	local key = state.Popup()
	if not key or not state.IsPopupUp() or not Popup.GunOf(key) then return end
	stampOffer(state.GrantedAt, Parts.PLUS)
	uiSounds.Play("Stamp")
end)

ShopController.OnSelfCharacterAdded = function(character)
	selfCharacter = character
end

ShopController.OnSelfCharacterRemoving = function()
	selfCharacter = nil
end

return Ignis.Register(ShopController)
