-- The rest after a boss (RestService, RestCore) on this client: what the server says of it kept as sources for the
-- panel (Panel) and its countdown run on the game clock between the server's word. The choice itself is made in the
-- world, at the player's own drop pod (PodController): the panel only says what each choice pays and who chose it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local vide = require(ReplicatedStorage.Packages.vide)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local MatchController = require(script.Parent.MatchController)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local RestCore = require(ReplicatedStorage.Shared.Core.RestCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Panel = require(script.Panel)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local ServerNetworkRest = Network.Server.Rest
local ClientNetworkRest = Network.Client.Rest

local LocalPlayer = Players.LocalPlayer
local create = vide.create
local source = vide.source
local EChoices = RestCore.EChoices
-- The rest's last seconds each tick.
local HOT_SECONDS = 5
-- The server opens the rest as the boss falls; it is shown once the bar has held DEFEATED, as it tucks up behind the
-- plate (HudController's BossBar: TUCK_AFTER 1.5, with margin for the HUD stamping the fall a step late).
local AFTER_FALL_SECONDS = 1.6

local RestController = {}

-- The rest is on screen, the whole seconds left on its timer, and whether the host has paused it. The HUD's wave plate
-- shows the timer (HudController): the panel is only the choices.
RestController.IsUp = source(false)
RestController.SecondsShown = source(0)
RestController.IsPaused = source(false)
-- The server has opened the rest, and it waits to be shown until the boss's bar has gone (AFTER_FALL_SECONDS).
RestController.IsWaiting = false
-- The bosses the run has beaten (what extracting pays by).
RestController.Bosses = source(0)
-- (player, choice): somebody chose. Blink's Choice and Ended take one listener each, this one's: everybody else
-- listens here.
RestController.OnChoice = Signal.new()
-- The rest is over.
RestController.OnEnded = Signal.new()

local now = source(0)
local upAt = source(-math.huge)
local downAt = source(-math.huge)
local canPause = source(false)
local bosses = RestController.Bosses
local myChoice = source(EChoices.None)
local pickedAt = source(-math.huge)
local counts = source({} :: { [number]: number })
local countedAt = source({} :: { [number]: number })
local squad = source(1)

-- The cards leave with the rest, or as soon as this player has sent their pod back: their choice is made for good.
local function isPanelUp(): boolean
	return RestController.IsUp() and myChoice() ~= EChoices.Continue
end

local state: Panel.TState = {
	Now = now,
	IsUp = isPanelUp,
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
			local isShowing = isPanelUp() or state.Now() - state.DownAt() < Panel.Timing.OUT
			return isShowing and UiFade.IsUp()
		end,
		UiFade.Group({ root }),
	})
end

local function close()
	RestController.IsWaiting = false
	if not RestController.IsUp() then return end
	-- Cards already gone with the pod sent back are not lifted out again.
	if isPanelUp() then downAt(UiClock.Now()) end
	RestController.IsUp(false)
end

-- The boss's health reaches the client a tick after the rest opens (EnemiesService's BOSS_BAR_SECONDS), so a rest
-- waits while a boss is still up here too.
local function isBossBarGone(t: number): boolean
	if MatchController.BossDataId ~= 0 then return false end
	return t >= UiClock.FromOs(MatchController.BossFellAt) + AFTER_FALL_SECONDS
end

-- The countdown on the game clock, as the server's, running while the rest waits to be shown: an upgrade hand being
-- picked holds it. The HUD's plate shows each second; the last few tick here.
local function step(dt: number)
	local t = UiClock.Now()
	now(t)
	if RestController.IsWaiting and isBossBarGone(t) then
		RestController.IsWaiting = false
		RestController.IsUp(true)
		upAt(t)
	end
	if not RestController.IsUp() and not RestController.IsWaiting then return end
	if state.IsPaused() then return end
	secondsLeft = math.max(secondsLeft - TimeCore.GetDeltaTime(dt), 0)
	local shown = math.ceil(secondsLeft)
	if shown == RestController.SecondsShown() then return end
	RestController.SecondsShown(shown)
	if shown <= HOT_SECONDS and shown > 0 then
		SoundsCore.PlayUIClimb("UI", "CountdownTick", 1 + 0.06 * (HOT_SECONDS - shown))
	end
end

ServerNetworkRest.Started.On(function(seconds: number, beaten: number)
	MatchController.RestStarted()
	table.clear(choices)
	secondsLeft = seconds
	RestController.SecondsShown(math.ceil(seconds))
	RestController.IsPaused(false)
	bosses(beaten)
	myChoice(EChoices.None)
	recount()
	RestController.IsWaiting = true
end)

ServerNetworkRest.Timer.On(function(seconds: number, isHeld: boolean, hostUserId: number)
	secondsLeft = seconds
	if isHeld ~= state.IsPaused() and RestController.IsUp() then
		if isHeld then
			uiSounds.Play("Back")
		else
			SoundsCore.PlayClick()
		end
	end
	RestController.IsPaused(isHeld)
	canPause(hostUserId == LocalPlayer.UserId)
end)

ServerNetworkRest.Choice.On(function(player: Player, choice: number)
	choices[player] = if choice ~= EChoices.None then choice else nil
	if player == LocalPlayer then
		if choice == EChoices.Continue and isPanelUp() then downAt(UiClock.Now()) end
		myChoice(choice)
		pickedAt(UiClock.Now())
		if choice == EChoices.None then
			uiSounds.Play("Back")
		else
			SoundsCore.PlayClick()
		end
	end
	recount()
	RestController.OnChoice:Fire(player, choice)
end)

ServerNetworkRest.Ended.On(function()
	close()
	RestController.OnEnded:Fire()
end)

-- A run started over mid-rest (PLAY AGAIN, Studio's loop) has none.
MatchController.OnMatchStarted:Connect(close)

RestController.OnPlayerDisconnected = function(player: Player)
	choices[player] = nil
	task.defer(recount)
end :: TPlayerEvents.OnPlayerDisconnected

RestController.OnStart = function()
	vide.mount(mount, LocalPlayer:WaitForChild("PlayerGui"))
	RunService.PreRender:Connect(frameLabel("RestController", step))
end

return Ignis.Register(RestController)
