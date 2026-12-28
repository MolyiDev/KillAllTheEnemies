-- The shop's free trials in the lobby, past the offer card (TrialsCore, ShopController's TRY): a toast on the right
-- telling of a trial the player may start (Toast), and the question once a trial has ended, did they like it, with its
-- price to keep it (the shared Dialog over the lobby, once nothing else is on show).
--
-- The toast stands where the surprise gift's, a title's and an emote's toasts do, yielding to all of them: it comes once a lobby visit,
-- after the lobby has been clear a moment, and is lost for the visit once anything covers the lobby or another card
-- comes on the right. TRY opens the offer's card with its question; its X turns it down for good (Shop.TrialDeclined);
-- run out or lost, it comes again next visit.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Dialog = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Dialog)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local TrialsCore = require(ReplicatedStorage.GlobalShared.Core.TrialsCore)
local EmoteToastController = require(script.Parent.EmoteToastController)
local LobbyController = require(script.Parent.LobbyController)
local LobbyEnteringController = require(script.Parent.LobbyEnteringController)
local ShopController = require(script.Parent.ShopController)
local TitlesController = require(script.Parent.TitlesController)
local TitleToastController = require(script.Parent.TitleToastController)
local Question = require(script.Question)
local Toast = require(script.Toast)
local Types = require(script.Types)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local create = vide.create
local source = vide.source
local LocalPlayer = Players.LocalPlayer

local Tune = table.freeze({
	-- After the loading screen lifts, the lobby in, before a question may come; how often a waiting one looks again.
	LIFT_DELAY = 2.5,
	RETRY_SECONDS = 1,
	-- Above the lobby's screens and the party's (Invitation's 8), under the drop's (60).
	DISPLAY_ORDER = 9,
	DESIGN = Vector2.new(1920, 1080),
	-- The toast waits this long once the lobby is clear (after the title toast's 0.8, so a title won goes first), and
	-- the light crosses its TRY this often.
	TOAST_CLEAR_DELAY = 1.5,
	CALL_EVERY = 2.6,
})

local TrialsController = {}

local now = source(UiClock.Now())
local stir = UiClock.Motion(now)
local offer = source("")
local isUp = source(false)
local toggledAt = source(-math.huge)
-- What has been asked this visit (a question left unanswered comes again next visit), and whether the lobby is in.
local asked: { [string]: boolean } = {}
local hasLifted = false
local isAsking = false

local toast: Types.TToastState = {
	Scale = source(1),
	Now = source(UiClock.Now()),
	Look = source(nil :: Types.TOfferLook?),
	ShownAt = source(-math.huge),
	GoneAt = source(-math.huge),
	Answer = source(""),
	CallAt = source(-math.huge),
	RightMargin = source(nil :: number?),
}
-- Now is written only while something moves, so the toast at rest redraws nothing.
local stirToast = UiClock.Motion(toast.Now)
-- The offer the toast tells of; whether it is done for this visit (run out, covered or answered); since when the lobby
-- has been clear for it, when the light next crosses TRY and when its length stamps down (UiClock time).
local toastOffer: string? = nil
local isToastDone = false
local clearSince = math.huge
local nextCall = math.huge
local stampAt = math.huge
-- TRY's pad button, held while it is up.
local releasePadKey: (() -> ())? = nil

local function isToastUp(): boolean
	return toast.GoneAt() < toast.ShownAt()
end

-- Whether the toast is up, and the highest it reaches on the 1080 page: for what shares the right of the screen.
function TrialsController.IsShowing(): boolean
	return isToastUp()
end
TrialsController.TOP = Toast.TOP

local function open(name: string)
	vide.batch(function()
		offer(name)
		isUp(true)
		toggledAt(UiClock.Now())
	end)
	stir(UiClock.Now() + Dialog.Timing.SETTLED)
	uiSounds.Play("Open")
end

local function close()
	if not isUp() then return end
	vide.batch(function()
		isUp(false)
		toggledAt(UiClock.Now())
	end)
	stir(UiClock.Now() + Dialog.Timing.SETTLED)
end

-- A trial over (not bought) whose question was never answered, nil when there is none.
local function unasked(): string?
	for name, trial in ShopController.Trials() do
		if trial.State == 1 and not trial.IsAsked and not asked[name] then return name end
	end

	return nil
end

-- Whether nothing is on show that a question would cover: the lobby in and bare, no receipt, no pod.
local function isClear(): boolean
	return LoadingGate.IsLifted
		and UiClock.Now() >= LobbyController.EnteredAt()
		and not LobbyController.IsCovered()
		and not LobbyEnteringController.IsOpen()
		and not ShopController.HasReceipt()
		and not ShopController.IsPopupUp()
		and LobbyController.State.CurrentPad() == 0
		and not isUp()
end

-- Asks each ended trial's question in turn, once the lobby is clear.
local function ask()
	if isAsking or not hasLifted then return end
	isAsking = true
	while true do
		local name = unasked()
		if not name then break end
		if not isClear() then
			task.wait(Tune.RETRY_SECONDS)
			continue
		end
		asked[name] = true
		open(name)
		while isUp() do
			task.wait(Tune.RETRY_SECONDS)
		end
	end
	isAsking = false
end

-- NO THANKS, a click on the dim or the controller's back: answered, not asked again.
local function back()
	local name = offer()
	close()
	ShopController.AnswerTrial(name)
end

local function lookOf(name: string): Types.TOfferLook?
	local entry = ShopCore.ByName[name]
	local look = ShopController.LookOf(name)
	if not entry or not look then return nil end
	return {
		Title = entry.Title,
		Picture = look.Picture,
		Accent = look.Accent,
		Hours = math.round((TrialsCore.SECONDS[name] or 0) / 3600),
	}
end

local function showToast(at: number, name: string)
	toastOffer = name
	vide.batch(function()
		toast.Look(lookOf(name))
		toast.Answer("")
		toast.ShownAt(at)
	end)
	nextCall = at + Tune.CALL_EVERY
	stampAt = at + Toast.STAMP_SECONDS
	-- Its bar drains the whole time it is up.
	stirToast(at + math.max(Toast.ARRIVE_SECONDS, Toast.LAPSE_SECONDS))
	uiSounds.Play("Deal")
end

-- However it goes, it is done for the visit: brought back, it came again at every menu shut.
local function hideToast(at: number, answer: string)
	isToastDone = true
	vide.batch(function()
		toast.Answer(answer)
		toast.GoneAt(at)
	end)
	nextCall = math.huge
	stampAt = math.huge
	stirToast(at + Toast.LEAVE_SECONDS)
end

local toastActions: Types.TToastActions = {
	Try = function()
		local name = toastOffer
		if not isToastUp() or not name then return end
		hideToast(UiClock.Now(), "Try")
		ShopController.ShowTrial(name)
	end,
	Close = function()
		local name = toastOffer
		if not isToastUp() or not name then return end
		hideToast(UiClock.Now(), "Close")
		ShopController.DeclineTrial(name)
	end,
}

-- The lobby is busy for the toast: still loading or not yet opened, a screen, the offer card or a receipt over it, the
-- last question up, or another card on the right (a party's invite, the gift, a title or an emote won).
local function isToastBlocked(): boolean
	if not hasLifted or LobbyController.EnteredAt() == math.huge then return true end
	if LobbyEnteringController.IsOpen() or LobbyController.IsCovered() or isUp() then return true end
	if ShopController.HasReceipt() or ShopController.IsPopupUp() then return true end
	if EmoteToastController.IsShowing() or EmoteToastController.HasWaiting() then return true end
	return LobbyController.RightCardTop() ~= nil or TitleToastController.IsShowing() or TitlesController.HasWaiting()
end

-- Each frame (in a vide.batch): in once the lobby has been clear a moment and a trial may start, done for the visit
-- once its time has run, anything covers it or it was answered; the stamp's sound and the light's calls.
local function stepToast()
	-- Done and gone, its pad button let go: nothing more this visit.
	if isToastDone and not releasePadKey and not isToastUp() then return end
	local at = UiClock.Now()

	if isToastUp() and at >= toast.ShownAt() + Toast.LAPSE_SECONDS then hideToast(at, "Aside") end
	local name = if isToastDone then nil else ShopController.TrialToTell()
	if not name or isToastBlocked() then
		clearSince = math.huge
		-- Covered, or its trial no longer free to take (started from the shop, the pass bought).
		if isToastUp() then hideToast(at, "Aside") end
	elseif clearSince == math.huge then
		clearSince = at
	end
	if name and not isToastUp() and at >= clearSince + Tune.TOAST_CLEAR_DELAY then showToast(at, name) end

	-- A toast never takes the pad's selection (the body would stop walking): its TRY has a button of its own.
	if isToastUp() ~= (releasePadKey ~= nil) then
		local release = releasePadKey
		if release then
			release()
			releasePadKey = nil
		else
			releasePadKey = GamepadController.PushButton(Toast.PAD_KEY, function()
				SoundsCore.PlayClick()
				toastActions.Try()
			end)
		end
	end

	if at >= stampAt then
		stampAt = math.huge
		uiSounds.Play("Stamp")
	end
	if at >= nextCall then
		nextCall = at + Tune.CALL_EVERY
		toast.CallAt(at)
		stirToast(at + Toast.CALL_SECONDS)
	end
	local margin = LobbyController.RightMargin()
	if toast.RightMargin() ~= margin then toast.RightMargin(margin) end
end

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	toast.Scale(math.max(math.min(viewport.Y / Tune.DESIGN.Y, viewport.X / Tune.DESIGN.X), 0.01))
end

local function build(): Frame
	return create("Frame")({
		Name = "Root",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(Tune.DESIGN.X, Tune.DESIGN.Y),
		BackgroundTransparency = 1,
		create("UIScale")({ Scale = LobbyController.PageScale }),
		Question.Build({
			Offer = offer,
			IsUp = isUp,
			ToggledAt = toggledAt,
			Now = now,
			OnBack = back,
			OnBuy = function(name: string)
				close()
				ShopController.AnswerTrial(name)
			end,
			Price = ShopController.PriceButton,
			Picture = function(name: string): string?
				local look = ShopController.LookOf(name)
				return if look then look.Picture else nil
			end,
		}),
	})
end

TrialsController.OnStart = function()
	vide.mount(function()
		return create("ScreenGui")({
			Name = "Trials",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.None,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = Tune.DISPLAY_ORDER,
			Enabled = function()
				return isUp() or now() - toggledAt() < Dialog.Timing.SETTLED
			end,
			build(),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"))
	Kept.Mount(
		function()
			return Toast.Build(toast, toastActions)
		end,
		LocalPlayer:WaitForChild("PlayerGui"),
		function(): boolean
			return toast.ShownAt() > -math.huge
		end
	)

	vide.root(function()
		vide.effect(function()
			ShopController.Trials()
			vide.untrack(function()
				task.defer(ask)
			end)
		end)
	end)

	GamepadController.Screen({
		Name = "TrialOver",
		IsOpen = isUp,
		Close = back,
		Bench = {
			Name = "TrialQuestion",
			Open = function()
				open(next(TrialsCore.SECONDS) :: string)
			end,
			-- Not `back`: that tells the server it was answered.
			Shut = close,
		},
		First = GamepadController.FirstIn("Trials", { "Answer", "Price" }),
		Root = GamepadController.RootOf("Trials"),
	})

	LoadingGate.OnLifted(function()
		task.delay(Tune.LIFT_DELAY, function()
			hasLifted = true
			ask()
		end)
	end)

	RunService.PreRender:Connect(frameLabel("TrialsController", function()
		if isUp() and UiClock.HasStepped() then now(UiClock.Now()) end
		vide.batch(stepToast)
	end))

	local camera = Workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	updateScale()
end

return Ignis.Register(TrialsController)
