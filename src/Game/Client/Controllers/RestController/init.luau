-- The rest after a boss (RestService, RestCore) on this client: what the server says of it kept as sources for the
-- panel (Panel) and its countdown run on the game clock between the server's word. The choice itself is made in the
-- world, at the player's own drop pod (PodController), whose prompts' tips say what each choice pays and who chose it
-- (ChoiceTip); the panel is the host's PAUSE.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local vide = require(ReplicatedStorage.Packages.vide)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local MatchController = require(script.Parent.MatchController)
local MissionsController = require(script.Parent.MissionsController)
local HudScreen = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HudScreen)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local RestCore = require(ReplicatedStorage.Shared.Core.RestCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local goalGuide = require(script.Parent.Parent.Utils.goalGuide)
local nearTip = require(script.Parent.Parent.Utils.nearTip)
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
-- shows the timer (HudController): the panel is only the host's PAUSE.
RestController.IsUp = source(false)
RestController.SecondsShown = source(0)
RestController.IsPaused = source(false)
-- The whole rest's seconds as it opened (longer while the trader robot's stall stands in it).
RestController.TotalSeconds = RestCore.SECONDS
-- The server has opened the rest, and it waits to be shown until the boss's bar has gone (AFTER_FALL_SECONDS).
RestController.IsWaiting = false
-- A giant (DeepCore) has just fallen and the server holds his rest until his death is over (RestService): nothing of the
-- rest, the way to the next boss or a mission is shown over it.
RestController.IsFalling = false
-- The bosses the run has beaten (what extracting pays by).
RestController.Bosses = source(0)
-- (player, choice): somebody chose. Blink's Choice and Ended take one listener each, this one's: everybody else
-- listens here.
RestController.OnChoice = Signal.new()
-- The rest is over.
RestController.OnEnded = Signal.new()

-- A choice moves the timer too (RestService: a paused one runs while anybody sits in a pod), heard as the choice alone
-- for this long after it.
local CHOICE_HEARD_SECONDS = 0.5

local now = source(0)
local upAt = source(-math.huge)
local downAt = source(-math.huge)
local canPause = source(false)
-- Whether PAUSE is up: the whole rest, but for while anybody sits in a pod, when nothing holds the timer.
local isPauseUp = source(false)
local bosses = RestController.Bosses

local state: Panel.TState = {
	Now = now,
	IsUp = isPauseUp,
	UpAt = upAt,
	DownAt = downAt,
	IsPaused = RestController.IsPaused,
	CanPause = canPause,
}

-- Game seconds left, counted down here between the server's word.
local secondsLeft = 0
local choices: { [Player]: number } = {}
local choseAt = -math.huge
-- How many chose each choice, and the squad's size, for the pod's tips (ChoiceTip).
local counts: { [number]: number } = {}
local squadSize = 1

local function recount()
	table.clear(counts)
	for player, choice in choices do
		if player.Parent then counts[choice] = (counts[choice] or 0) + 1 end
	end
	squadSize = #Players:GetPlayers()
end

local actions: Panel.TActions = {
	Pause = function(shouldPause: boolean)
		if not RestController.IsUp() then return end
		ClientNetworkRest.Pause.Fire(shouldPause)
	end,
}

local function mount()
	-- Laid out at 1080 and scaled to the screen about its middle.
	local scale = create("UIScale")({ Scale = HudScreen.Scale })
	local root = Panel.Build(state, actions, scale)
	vide.effect(function()
		root.Size = HudScreen.Fill()
	end)

	return create("ScreenGui")({
		Name = "Rest",
		ResetOnSpawn = false,
		-- As the HUD's, so the cards line up under its wave plate.
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		DisplayOrder = 5,
		Enabled = function()
			local isShowing = isPauseUp() or state.Now() - state.DownAt() < Panel.Timing.OUT
			return isShowing and UiFade.IsUp()
		end,
		UiFade.Group({ root }),
	})
end

-- The Gems the boss that ends stage `stage` (DeepCore) pays in this run, by its difficulty as a mission's prize is: this client
-- is told the prize's own (MissionsController), never the difficulty.
local function bossGemsAfter(stage: number): number
	local mission = MissionsController.DataOf()
	local normal = if mission then MissionsCore.PrizeOf(mission, 1) else 0
	local scale = if normal > 0 and MissionsController.State.Gems > 0 then MissionsController.State.Gems / normal else 1
	return math.floor(RoundCore.GetBossKillGems(DeepCore.BossOf(stage + 1)) * scale + 0.5)
end

-- What choosing `choice` (an EChoices) says on the tip at the player's pod: its name, its accent, what it pays and how
-- many of the squad chose it. EXTRACT with the run's mission not done warns that its prize stays behind (a rest comes
-- after every boss, the mission done or not); KEEP GOING with it done says that dying loses it, as only a pod home pays
-- it. After wave 20 KEEP GOING says what staying brings and pays (DeepCore). Nil for a choice with no words.
function RestController.ChoiceTip(choice: number): nearTip.TInfo?
	local isEarly = choice == EChoices.Extract and MissionsController.IsUndone()
	local mission = MissionsController.State
	local isAtRisk = isEarly or (choice == EChoices.Continue and mission.IsDone)
	local stage = if DeepCore.IsOn(MatchController.MapName) then DeepCore.StageOf(MatchController.Round + 1) else 0
	local title, accent, line, danger =
		Panel.Option(choice, bosses(), if isAtRisk then mission.Gems else 0, stage, bossGemsAfter(stage))
	if not title or not accent or not line then return nil end
	local count = counts[choice] or 0
	return {
		Title = title,
		Tag = if choice == EChoices.Extract then "HOME" elseif stage >= DeepCore.STAGES then "NEXT POD" else "NEXT BOSS",
		Accent = accent,
		IsInk = false,
		Line = line,
		Warning = if isEarly then Translate.Mark("MISSION NOT DONE") else danger,
		Foot = if squadSize > 1
			then Translate.F("{count} OF {total} CHOSE THIS", { count = count, total = squadSize })
			else "",
	}
end

-- PAUSE in or out, when that changes.
local function showPause()
	local isUp = RestController.IsUp() and (counts[EChoices.Extract] or 0) == 0
	if isUp == isPauseUp() then return end
	if isUp then
		upAt(UiClock.Now())
	else
		downAt(UiClock.Now())
	end
	isPauseUp(isUp)
end

local function close()
	RestController.IsWaiting = false
	if not RestController.IsUp() then return end
	RestController.IsUp(false)
	showPause()
end

-- The giant up, by data Id, 0 for none.
local giantUp = 0
local function watchFall()
	local id = MatchController.BossDataId
	if id ~= 0 then
		giantUp = if DeepCore.IsGiant(id) and DeepCore.IsOn(MatchController.MapName) then id else 0
		RestController.IsFalling = false
	elseif giantUp ~= 0 then
		giantUp = 0
		RestController.IsFalling = not RestController.IsUp() and not RestController.IsWaiting
	end
	if MatchController.IsPreparing or MatchController.IsEnded or not MatchController.IsRunning then
		RestController.IsFalling = false
	end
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
	watchFall()
	if RestController.IsWaiting and isBossBarGone(t) then
		RestController.IsWaiting = false
		RestController.IsUp(true)
	end
	showPause()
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
	RestController.TotalSeconds = seconds
	RestController.SecondsShown(math.ceil(seconds))
	RestController.IsPaused(false)
	bosses(beaten)
	recount()
	RestController.IsWaiting = true
	RestController.IsFalling = false
end)

ServerNetworkRest.Timer.On(function(seconds: number, isHeld: boolean, hostUserId: number)
	secondsLeft = seconds
	-- Held, the frame step leaves the number alone: the time a pod got out of gives back is written here.
	if isHeld then RestController.SecondsShown(math.ceil(seconds)) end
	local isByChoice = UiClock.Now() - choseAt < CHOICE_HEARD_SECONDS
	if isHeld ~= state.IsPaused() and RestController.IsUp() and not isByChoice then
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
	choseAt = UiClock.Now()
	if player == LocalPlayer then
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
-- A rest's floor is its pods' and its stall's: no mission's arrows on it.
goalGuide.Context.IsResting = function(): boolean
	return RestController.IsUp() or RestController.IsWaiting or RestController.IsFalling
end

RestController.OnPlayerDisconnected = function(player: Player)
	choices[player] = nil
	task.defer(recount)
end :: TPlayerEvents.OnPlayerDisconnected

RestController.OnStart = function()
	vide.mount(mount, LocalPlayer:WaitForChild("PlayerGui"))
	RunService.PreRender:Connect(frameLabel("RestController", step))
end

return Ignis.Register(RestController)
