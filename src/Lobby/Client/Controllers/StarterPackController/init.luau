-- The offer's badge on the right of the lobby (Badge), which opens the offer's card. It is the Starter Pack's while the
-- pack is offered to the player: from their first lobby, with its price, until their first match starts its clock
-- (ShopController.StarterEndsAt), then with the time it has left, until it is bought or over. Once that is behind them it
-- is a bundle they do not hold, another each day (ShopController.BundleOfDay), with its price and no clock: a bundle does
-- not run out.
--
-- One offer a visit: once it is bought or over nothing takes its place until the next.
--
-- It bursts in once a visit, when the lobby has been clear a moment. After that it comes and goes with the HUD, and
-- steps aside while a card or a toast is on the right, which stand in its place.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local Timer = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Timer)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
-- Through PlayerScripts, the copies that run: requiring the StarterPlayer ones would load them a second time.
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local EmoteToastController = require(script.Parent.EmoteToastController)
local LobbyController = require(script.Parent.LobbyController)
local LobbyEnteringController = require(script.Parent.LobbyEnteringController)
local RangeController = require(script.Parent.RangeController)
local ShopController = require(script.Parent.ShopController)
local TitleToastController = require(script.Parent.TitleToastController)
local TrialsController = require(script.Parent.TrialsController)
local Badge = require(script.Badge)
local Looks = require(script.Looks)
local Types = require(script.Types)
local lobbyGuide = require(script.Parent.Parent.Utils.lobbyGuide)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local create = vide.create
local source = vide.source
local LocalPlayer = Players.LocalPlayer

local Tune = table.freeze({
	-- Over the lobby's HUD, under the toasts (4) and the screens (5).
	DISPLAY_ORDER = 3,
	-- The lobby clear this long before it bursts in: longer than any toast waits (the free trial's 1.5), or one due would
	-- come in over its burst.
	CLEAR_DELAY = 2.2,
	-- It calls this often while it stands.
	CALL_EVERY = 7,
	-- Its slide out of a toast's way and back.
	ASIDE_PERIOD = 0.3,
	-- It comes and goes with the player list (Hud.Away's delay).
	HUD_DELAY = 0.12,
})

local StarterPackController = {}
StarterPackController.TOP = Badge.TOP

local shownAt = source(math.huge)
local endedAt = source(math.huge)
local isAside = source(false)
local state = {
	Scale = LobbyController.PageScale,
	RightMargin = LobbyController.RightMargin,
	Now = source(UiClock.Now()),
	Idle = source(UiClock.Now()),
	Away = source(0) :: () -> number,
	ShownAt = shownAt,
	CallAt = source(-math.huge),
	FlickAt = source(-math.huge),
	PressedAt = source(-math.huge),
	EndedAt = endedAt,
	Left = source(0),
	-- Set as an offer is taken up (`take`).
	Percent = 0,
	Robux = nil :: (() -> number)?,
}
-- The offer this visit's badge is for, by Name, from when it bursts in.
local offerName: string? = nil
-- Now is written only while a gesture runs.
local stir = UiClock.Motion(state.Now)
-- The way in's sounds, each played as its moment comes.
local score = uiSounds.NewScore()
-- Since when the lobby has been clear for it, when it next calls, and when its press opens the card (UiClock time).
local clearSince = math.huge
local nextCall = math.huge
local opensAt = math.huge
-- Its pad button, held while it can be pressed.
local releasePadKey: (() -> ())? = nil

-- Whether the badge is up in its place, for what stands over it on the right (the player list). Reads vide sources.
function StarterPackController.IsStanding(): boolean
	return shownAt() < math.huge and endedAt() == math.huge and not isAside()
end

local actions: Types.TBadgeActions = {
	Hover = function()
		local now = UiClock.Now()
		if now < state.FlickAt() + Badge.FLICK_SECONDS then return end
		state.FlickAt(now)
		stir(now + Badge.FLICK_SECONDS + 0.1)
		Badge.PlayFlick(Looks[offerName :: string])
	end,
	Press = function()
		local now = UiClock.Now()
		if not StarterPackController.IsStanding() or opensAt < math.huge then return end
		opensAt = now + Badge.OPEN_DELAY
		state.PressedAt(now)
		stir(now + math.max(Badge.PRESS_SECONDS, Badge.FLICK_SECONDS + 0.1))
		Badge.PlayPress(Looks[offerName :: string])
	end,
}

-- What takes its place on the right: a party's invite, the gift's toast, a title won's, an emote's and a free trial's, and in the
-- shooting range the abilities' cards.
local function isPlaceTaken(): boolean
	return LobbyController.RightCardTop() ~= nil
		or TitleToastController.IsShowing()
		or EmoteToastController.IsShowing()
		or TrialsController.IsShowing()
		or RangeController.IsInside()
end

local function isLobbyClear(now: number): boolean
	return LoadingGate.IsLifted
		and now >= LobbyController.EnteredAt()
		and not LobbyController.IsCovered()
		-- GOOBER's last line sends a new player to PLAY: nothing bursts in beside it.
		and not lobbyGuide.IsTalking()
		and not LobbyEnteringController.IsOpen()
		and not ShopController.HasReceipt()
		and not ShopController.IsPopupUp()
end

-- Whether the offer the badge stands for is still one to offer.
local function isStillOffered(starterEndsAt: number?): boolean
	if offerName == ShopCore.STARTER then return starterEndsAt ~= nil end
	return ShopController.IsOffering(offerName :: string)
end

-- Makes `name` this visit's offer, before the badge is built for it: with its time where it `hasClock`, else its price.
local function take(name: string, hasClock: boolean)
	offerName = name
	state.Percent = math.floor(ShopCore.Saving(ShopCore.ByName[name]) * 100)
	state.Robux = if hasClock
		then nil
		else function(): number
			return ShopController.PriceOf(name)
		end
end

-- Taken down: burst away in sight as its time runs out, simply gone under what covers it (bought, or out of time).
local function leave(now: number, isInSight: boolean)
	nextCall = math.huge
	clearSince = math.huge
	score.Clear()
	if isInSight then
		endedAt(now)
		stir(now + Badge.END_SECONDS)
		Badge.PlayEnd()
	else
		shownAt(math.huge)
	end
end

-- Each frame (in a vide.batch): in once there is an offer and the lobby is clear, a running clock's seconds counted and
-- its calls made while it stands, gone once it is not offered any more.
local function step()
	local now = UiClock.Now()
	-- Its ending played out: nothing of it is kept.
	if now >= endedAt() + Badge.END_SECONDS then
		vide.batch(function()
			shownAt(math.huge)
			endedAt(math.huge)
		end)
	end
	local isUp = shownAt() < math.huge and endedAt() == math.huge
	local endsAt = ShopController.StarterEndsAt()
	local hasClock = endsAt ~= nil and endsAt > 0
	-- One offer a visit: once it has gone, nothing more (but the Starter Pack, its clock set or cleared by the console).
	if not isUp and offerName and not endsAt then return end

	local isTaken = isPlaceTaken()
	if isTaken ~= isAside() then isAside(isTaken) end
	local isClear = isLobbyClear(now) and not isTaken
	if isUp and not isStillOffered(endsAt) then
		state.Left(0)
		leave(now, isClear and state.Away() == 0)
	elseif isUp and offerName == ShopCore.STARTER and hasClock == (state.Robux ~= nil) then
		-- The console set its clock or cleared it: in again, with its time or its price.
		leave(now, false)
	elseif not isUp then
		if not isClear then
			clearSince = math.huge
		elseif clearSince == math.huge then
			clearSince = now
		end
		if now < clearSince + Tune.CLEAR_DELAY then return end
		local name = if endsAt then ShopCore.STARTER else ShopController.BundleOfDay()
		if not name then
			-- None yet: asked again after as long.
			clearSince = now
			return
		end
		take(name, hasClock)
		shownAt(now)
		endedAt(math.huge)
		nextCall = now + Badge.ARRIVE_SECONDS + Tune.CALL_EVERY
		stir(now + Badge.ARRIVE_SECONDS)
		Badge.AddArrival(score, now, Looks[name], state.Percent >= Badge.LEAST_SAVING, not hasClock)
	end
	-- Covered or stepped aside on its way in, the rest of it is not seen, so not heard.
	if isClear then
		score.Step(now)
	else
		score.Clear()
	end

	if endedAt() == math.huge and state.Away() < 1 then
		if hasClock and offerName == ShopCore.STARTER then
			local left = math.max(0, math.ceil((endsAt :: number) - Workspace:GetServerTimeNow()))
			if left ~= state.Left() then
				state.Left(left)
				if left > 0 and left <= Timer.LAST_SECONDS and isClear then Badge.PlayLast(left) end
			end
		end
		if GraphicsQualityController.Tier() > GraphicsQualityController.LOW and UiClock.HasStepped() then
			state.Idle(now)
		end
	end
	if now >= nextCall then
		nextCall = now + Tune.CALL_EVERY
		if isClear then
			state.CallAt(now)
			stir(now + Badge.CALL_SECONDS)
		end
	end
	if now >= opensAt then
		opensAt = math.huge
		if offerName then ShopController.ShowOffer(offerName) end
	end

	-- It never takes the pad's selection (the body would stop walking): it has a button of its own.
	local canPress = StarterPackController.IsStanding() and isClear
	if canPress == (releasePadKey ~= nil) then return end
	local release = releasePadKey
	if release then
		release()
		releasePadKey = nil
	else
		releasePadKey = GamepadController.PushButton(Badge.PAD_KEY, function()
			SoundsCore.PlayClick()
			actions.Press()
		end)
	end
end

StarterPackController.OnStart = function()
	vide.mount(function()
		local hudAway = LobbyController.Away(Tune.HUD_DELAY)
		local aside = Hand.Spring(function(): number
			return if isAside() then 1 else 0
		end, Tune.ASIDE_PERIOD)
		state.Away = vide.derive(function(): number
			return math.max(hudAway(), aside())
		end)

		return create("ScreenGui")({
			Name = "OfferBadge",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = Tune.DISPLAY_ORDER,
			-- Out of the renderer while there is nothing of it to see: not offered, or away with the HUD.
			Enabled = vide.derive(function(): boolean
				return shownAt() < math.huge and state.Away() < 1
			end),
			-- Built only for whoever it is offered to, and let go once it is over.
			vide.show(function(): boolean
				return shownAt() < math.huge
			end, function()
				return Badge.Build(state, actions, Looks[offerName :: string])
			end),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"))

	RunService.PreRender:Connect(frameLabel("StarterPackController", function()
		vide.batch(step)
	end))
end

return Ignis.Register(StarterPackController)
