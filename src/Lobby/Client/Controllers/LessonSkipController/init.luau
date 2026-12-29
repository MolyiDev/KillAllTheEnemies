-- The question a lesson of GOOBER's asks before it is skipped (the lab's first brew, the first piece from a boss): skipped, it
-- never comes again, so the way out is held, and it says where the short version stays (the screen's ?). Over everything a
-- lesson draws; B, the dim and KEEP GOING go back to it.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local HoldButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HoldButton)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Question = require(script.Question)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local source = vide.source
local GUI = "LessonSkip"
local ACTION = "LessonSkipHold"

local Tune = table.freeze({
	-- Over a lesson's own guis (50 to 55), under the save's notice.
	DISPLAY_ORDER = 60,
	DESIGN = Vector2.new(1920, 1080),
	HOLD_SECONDS = 0.9,
	DRAIN_SECONDS = 0.35,
	TICKS = 5,
	-- Held through, it stays this long for the hold's flash and ring.
	DONE_SECONDS = 0.2,
	LEAVE_SECONDS = 0.25,
})

local LessonSkipController = {}

local scale = source(1)
local now = source(UiClock.Now())
local isOpen = source(false)
local toggledAt = source(-math.huge)
local picture = source(EIcons.GooberPortrait :: string)
local body = source("")
local onSkip: (() -> ())? = nil
-- When the hold went through, nil before it.
local doneAt: number? = nil
local steppedAt = 0
local isStepping = false

local function close()
	if not isOpen() then return end
	ContextActionService:UnbindAction(ACTION)
	onSkip = nil
	vide.batch(function()
		isOpen(false)
		toggledAt(UiClock.Now())
	end)
end

local hold = HoldButton.Clock({
	Seconds = Tune.HOLD_SECONDS,
	DrainSeconds = Tune.DRAIN_SECONDS,
	Ticks = Tune.TICKS,
	CanHold = function(): boolean
		return isOpen() and doneAt == nil
	end,
	OnDone = function()
		doneAt = UiClock.Now()
		SoundsCore.PlayClick()
	end,
})

local function step(t: number): boolean
	now(t)
	hold.Step(t, t - steppedAt)
	steppedAt = t
	if isOpen() and doneAt and t >= doneAt + Tune.DONE_SECONDS then
		local run = onSkip
		close()
		if run then run() end
	end
	isStepping = isOpen() or t < toggledAt() + Tune.LEAVE_SECONDS
	return isStepping
end

local function onHoldKey(_: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	hold.Hold(inputState == Enum.UserInputState.Begin)
	return Enum.ContextActionResult.Sink
end

-- Asks it; `run` once it is held through. `drawn` is what is skipped (an EIcons name), `words` what skipping it means
-- (Translate.Mark).
function LessonSkipController.Ask(drawn: string, words: string, run: () -> ())
	if isOpen() then return end
	onSkip = run
	doneAt = nil
	steppedAt = UiClock.Now()
	hold.Reset()
	vide.batch(function()
		now(steppedAt)
		picture(drawn)
		body(Translate.T(words))
		isOpen(true)
		toggledAt(steppedAt)
	end)
	uiSounds.Play("Open")
	-- Over the menus' own keys.
	ContextActionService:BindActionAtPriority(
		ACTION,
		onHoldKey,
		false,
		Enum.ContextActionPriority.High.Value + 3,
		Question.HOLD_KEY
	)
	if isStepping then return end
	isStepping = true
	UiClock.Wake(step)
end

-- Whether it is up: the lesson under it waits. Reads a vide source.
function LessonSkipController.IsOpen(): boolean
	return isOpen()
end

-- The lesson under it went away.
LessonSkipController.Close = close

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	scale(math.max(math.min(viewport.Y / Tune.DESIGN.Y, viewport.X / Tune.DESIGN.X), 0.01))
end

LessonSkipController.OnStart = function()
	GamepadController.Screen({
		Name = "LessonSkip",
		IsOpen = isOpen,
		Close = close,
		First = GamepadController.FirstIn(GUI, { "Answer" }),
		Root = GamepadController.RootOf(GUI),
	})
	Kept.Mount(function()
		return create("ScreenGui")({
			Name = GUI,
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			-- The dark reaches a phone's notch too: the window in its middle is clear of it.
			ScreenInsets = Enum.ScreenInsets.None,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = Tune.DISPLAY_ORDER,
			Enabled = vide.derive(function(): boolean
				return isOpen() or now() - toggledAt() < Tune.LEAVE_SECONDS
			end),
			create("Frame")({
				Name = "Root",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = function()
					return UDim2.fromScale(1 / scale(), 1 / scale())
				end,
				BackgroundTransparency = 1,
				create("UIScale")({ Scale = scale }),
				Question.Build({
					IsOpen = isOpen,
					ToggledAt = toggledAt,
					Now = now,
					Picture = picture,
					Body = body,
					Hold = hold,
					OnBack = close,
				}),
			}),
		})
	end, Players.LocalPlayer:WaitForChild("PlayerGui"), isOpen, true)
	Theme.OnScreenChanged(updateScale)
	updateScale()
end

return Ignis.Register(LessonSkipController)
