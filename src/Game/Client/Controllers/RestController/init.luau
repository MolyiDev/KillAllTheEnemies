-- The rest after a boss (RestService, RestCore) on this client: what the server says of it kept as sources for the
-- panel (Panel), its countdown run on the game clock between the server's word, and a press turned into a request. KEEP
-- GOING is the run going on; every other card is one of the rest's options (Panel's OPTIONS: today EXTRACT). Picking a
-- card again takes the pick back. The server decides: a press only asks.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local MatchController = require(script.Parent.MatchController)
local UpgradePickController = require(script.Parent.UpgradePickController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local RestCore = require(ReplicatedStorage.Shared.Core.RestCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Panel = require(script.Panel)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkRest = Network.Server.Rest
local ClientNetworkRest = Network.Client.Rest

local LocalPlayer = Players.LocalPlayer
local create = vide.create
local source = vide.source
local EChoices = RestCore.EChoices
-- The rest's last seconds each tick.
local HOT_SECONDS = 5

local RestController = {}

-- The rest is on screen, the whole seconds left on its timer, and whether the host has paused it. The HUD's wave plate
-- shows the timer (HudController): the panel is only the choices.
RestController.IsUp = source(false)
RestController.SecondsShown = source(0)
RestController.IsPaused = source(false)

local now = source(0)
local upAt = source(-math.huge)
local downAt = source(-math.huge)
local canPause = source(false)
local bosses = source(0)
local myChoice = source(EChoices.None)
local pickedAt = source(-math.huge)
local counts = source({} :: { [number]: number })
local countedAt = source({} :: { [number]: number })
local squad = source(1)

local state: Panel.TState = {
	Now = now,
	IsUp = RestController.IsUp,
	UpAt = upAt,
	DownAt = downAt,
	IsPaused = RestController.IsPaused,
	CanPause = canPause,
	Bosses = bosses,
	MyChoice = myChoice,
	PickedAt = pickedAt,
	Counts = counts,
	CountedAt = countedAt,
	Squad = squad,
}

-- Game seconds left, counted down here between the server's word.
local secondsLeft = 0
local choices: { [Player]: number } = {}

-- Each choice's count from `choices`, stamping the ones that moved so their chips pop.
local function recount()
	local tally: { [number]: number } = {}
	for player, choice in choices do
		if player.Parent then tally[choice] = (tally[choice] or 0) + 1 end
	end

	local before = state.Counts()
	local stamps = table.clone(state.CountedAt())
	local t = UiClock.Now()
	for choice, count in tally do
		if count ~= (before[choice] or 0) then stamps[choice] = t end
	end
	for choice, count in before do
		if count ~= (tally[choice] or 0) then stamps[choice] = t end
	end
	counts(tally)
	countedAt(stamps)
	squad(#Players:GetPlayers())
end

local actions: Panel.TActions = {
	-- The card pressed, or none if it was the one picked.
	Pick = function(choice: number)
		if not RestController.IsUp() then return end
		local picked = if state.MyChoice() == choice then EChoices.None else choice
		myChoice(picked)
		pickedAt(UiClock.Now())
		SoundsCore.PlayUINamed("UI.UpgradePick", if picked == EChoices.None then "Tick" else "Deal")
		ClientNetworkRest.Choose.Fire(picked)
	end,
	Pause = function(shouldPause: boolean)
		if not RestController.IsUp() then return end
		ClientNetworkRest.Pause.Fire(shouldPause)
	end,
}

local function mount()
	-- Laid out at 1080 and scaled to the screen about its middle.
	local scale = create("UIScale")({ Scale = 1 })
	local root = Panel.Build(state, actions, scale)
	local function fit()
		local s = Theme.HudScale(Workspace.CurrentCamera.ViewportSize.Y)
		scale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
	end
	fit()
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

	return create("ScreenGui")({
		Name = "Rest",
		ResetOnSpawn = false,
		-- As the HUD's, so the cards line up under its wave plate.
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		DisplayOrder = 5,
		Enabled = function()
			local isShowing = RestController.IsUp() or state.Now() - state.DownAt() < Panel.Timing.OUT
			return isShowing and UiFade.IsUp() and not UpgradePickController.IsCovering()
		end,
		UiFade.Group({ root }),
	})
end

local function close()
	if not RestController.IsUp() then return end
	RestController.IsUp(false)
	downAt(UiClock.Now())
	CameraController.SetMouseFreed("Rest", false)
end

-- The countdown on the game clock, as the server's: an upgrade hand being picked holds it. The HUD's plate shows each
-- second; the last few tick here.
local function step(dt: number)
	local t = UiClock.Now()
	now(t)
	if not RestController.IsUp() or state.IsPaused() then return end
	secondsLeft = math.max(secondsLeft - TimeCore.GetDeltaTime(dt), 0)
	local shown = math.ceil(secondsLeft)
	if shown == RestController.SecondsShown() then return end
	RestController.SecondsShown(shown)
	if shown <= HOT_SECONDS and shown > 0 then
		SoundsCore.PlayUINamed("UI.UpgradePick", "Tick", 1 + 0.06 * (HOT_SECONDS - shown))
	end
end

ServerNetworkRest.Started.On(function(seconds: number, beaten: number)
	table.clear(choices)
	secondsLeft = seconds
	RestController.SecondsShown(math.ceil(seconds))
	RestController.IsPaused(false)
	bosses(beaten)
	myChoice(EChoices.None)
	recount()
	RestController.IsUp(true)
	upAt(UiClock.Now())
	CameraController.SetMouseFreed("Rest", true)
end)

ServerNetworkRest.Timer.On(function(seconds: number, isHeld: boolean, hostUserId: number)
	secondsLeft = seconds
	if isHeld ~= state.IsPaused() and RestController.IsUp() then
		SoundsCore.PlayUINamed("UI.UpgradePick", "Tick", if isHeld then 0.8 else 1.2)
	end
	RestController.IsPaused(isHeld)
	canPause(hostUserId == LocalPlayer.UserId)
end)

ServerNetworkRest.Choice.On(function(player: Player, choice: number)
	choices[player] = if choice ~= EChoices.None then choice else nil
	if player == LocalPlayer then myChoice(choice) end
	recount()
end)

ServerNetworkRest.Ended.On(close)

-- A run started over mid-rest (PLAY AGAIN, Studio's loop) has none.
MatchController.OnMatchStarted:Connect(close)

RestController.OnPlayerDisconnected = function(player: Player)
	choices[player] = nil
	task.defer(recount)
end :: TPlayerEvents.OnPlayerDisconnected

RestController.OnStart = function()
	vide.mount(mount, LocalPlayer:WaitForChild("PlayerGui"))
	RunService.PreRender:Connect(step)
end

return Ignis.Register(RestController)
