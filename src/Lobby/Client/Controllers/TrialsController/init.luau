-- The shop's free trials in the lobby, past the offer card (TrialsCore, ShopController's TRY): the question once a
-- trial has ended, did they like it, with its price to keep it. The shared Dialog over the lobby, once nothing else is
-- on show.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local Dialog = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Dialog)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local LobbyController = require(script.Parent.LobbyController)
local LobbyEnteringController = require(script.Parent.LobbyEnteringController)
local ShopController = require(script.Parent.ShopController)
local Question = require(script.Question)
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

	vide.root(function()
		vide.effect(function()
			ShopController.Trials()
			vide.untrack(function()
				task.defer(ask)
			end)
		end)
	end)

	GamepadController.Screen({
		IsOpen = isUp,
		Close = back,
		First = GamepadController.FirstIn("Trials", { "Answer", "Price" }),
	})

	LoadingGate.OnLifted(function()
		task.delay(Tune.LIFT_DELAY, function()
			hasLifted = true
			ask()
		end)
	end)

	RunService.PreRender:Connect(frameLabel("TrialsController", function()
		if isUp() and UiClock.HasStepped() then now(UiClock.Now()) end
	end))
end

return Ignis.Register(TrialsController)
