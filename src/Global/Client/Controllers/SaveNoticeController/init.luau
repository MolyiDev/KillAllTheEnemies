-- Tells a player their save was found damaged and repaired (Profile.Recovered, DatabaseService), in either place: once
-- the loading screen has lifted, a notice over everything that only a hold closes (SaveNoticeUI), so it is never missed.
-- Held through, the server is told (Profile.RecoveryTold) and it is not shown again until the next repair.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local HoldButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HoldButton)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local SaveNoticeUI = require(script.SaveNoticeUI)
local Types = require(script.Types)

local ServerNetworkProfile = NetworkMeta.Server.Profile
local ClientNetworkProfile = NetworkMeta.Client.Profile

local LocalPlayer = Players.LocalPlayer
local source = vide.source

local ACTION = "SaveNoticeHold"
-- Over every screen of ours (the console's 100,000 and the teleport's cover, 50,000, excepted).
local DISPLAY_ORDER = 40_000

local Tune = table.freeze({
	DESIGN = Vector2.new(1920, 1080),
	-- After the loading screen lifts: whatever it uncovers has come in by then.
	LIFT_DELAY = 1.5,
	HOLD_SECONDS = 1.2,
	DRAIN_SECONDS = 0.35,
	TICKS = 6,
	RUMBLE = 0.35,
	RUMBLE_SECONDS = 0.12,
	-- Held through, it stays this long for the hold's flash and ring before it goes.
	DONE_SECONDS = 0.3,
	-- The benchmark's open shuts itself after this, there being no B to shut it.
	BENCH_SECONDS = 3,
})

local SaveNoticeController = {}

local isOwed = false
local hasLifted = false
-- Opened by the benchmark: it closes by itself and tells the server nothing.
local isBench = false
local isDone = false

local state: Types.TState
local stir: (untilAt: number) -> ()

local function close()
	if not state.IsOpen() then return end
	ContextActionService:UnbindAction(ACTION)
	local now = UiClock.Now()
	state.IsOpen(false)
	state.ToggledAt(now)
	stir(now + SaveNoticeUI.LEAVE_SECONDS)
end

local function onHoldKey(_, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState == Enum.UserInputState.Begin then
		state.Hold.Hold(true)
	elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
		state.Hold.Hold(false)
	end
	return Enum.ContextActionResult.Sink
end

local function open(isForBench: boolean)
	if state.IsOpen() then return end
	isBench = isForBench
	isDone = false
	state.Hold.Reset()
	local now = UiClock.Now()
	state.IsOpen(true)
	state.ToggledAt(now)
	stir(now + 1.5)
	-- Above the default bindings and KeybindsController: while it is up, Space and A hold it and do nothing else.
	ContextActionService:BindActionAtPriority(
		ACTION,
		onHoldKey,
		false,
		Enum.ContextActionPriority.High.Value + 1,
		Enum.KeyCode.Space,
		Enum.KeyCode.Return,
		Enum.KeyCode.ButtonA
	)
	if isForBench then task.delay(Tune.BENCH_SECONDS, close) end
end

local function tryOpen()
	if not isOwed or not hasLifted then return end
	isOwed = false
	open(false)
end

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	state.Scale(math.max(math.min(viewport.Y / Tune.DESIGN.Y, viewport.X / Tune.DESIGN.X), 0.01))
end

SaveNoticeController.OnStart = function()
	state = {
		Scale = source(1),
		Now = source(UiClock.Now()),
		IsOpen = source(false),
		ToggledAt = source(-math.huge),
		Hold = HoldButton.Clock({
			Seconds = Tune.HOLD_SECONDS,
			DrainSeconds = Tune.DRAIN_SECONDS,
			Ticks = Tune.TICKS,
			CanHold = function(): boolean
				return state.IsOpen() and not isDone
			end,
			OnDone = function()
				isDone = true
				SoundsCore.PlayClick()
				GamepadController.Rumble(Tune.RUMBLE, Tune.RUMBLE_SECONDS)
				if not isBench then ClientNetworkProfile.RecoveryTold.Fire() end
				task.delay(Tune.DONE_SECONDS, close)
			end,
		}),
	}
	stir = UiClock.Motion(state.Now)

	-- No Close: B does not shut it, only the hold. No First: the selection stays where it was, A holds instead.
	GamepadController.Screen({
		IsOpen = state.IsOpen,
		First = function()
			return nil
		end,
		Gui = "SaveNotice",
		Bench = {
			Open = function()
				open(true)
			end,
		},
	})

	vide.mount(function()
		local isDrawn = vide.derive(function(): boolean
			return state.IsOpen() or state.Now() - state.ToggledAt() < SaveNoticeUI.LEAVE_SECONDS
		end)
		return vide.create("ScreenGui")({
			Name = "SaveNotice",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.None,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = DISPLAY_ORDER,
			Enabled = isDrawn,
			SaveNoticeUI.Build(state),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"))

	RunService.PreRender:Connect(frameLabel("SaveNoticeController", function(dt: number)
		if not state.IsOpen() then return end
		local now = UiClock.Now()
		-- The hold's fill and flash are read off Now: kept ticking while it is up.
		stir(now + 0.1)
		state.Hold.Step(now, dt)
	end))

	local camera = Workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	updateScale()

	LoadingGate.OnLifted(function()
		task.delay(Tune.LIFT_DELAY, function()
			hasLifted = true
			tryOpen()
		end)
	end)
end

ServerNetworkProfile.Recovered.On(function()
	isOwed = true
	if state then tryOpen() end
end)

return Ignis.Register(SaveNoticeController)
