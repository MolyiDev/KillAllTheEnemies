-- The AFK world on this client (AfkCore): its panel (Panel), the payouts flying into the lobby HUD's Gems counter and
-- level plate, and the watch on this player's input that asks to be moved to another server before Roblox's idle kick.
-- In the lobby and in the AFK world alike, it has the keeper's prompt drawn (PromptController). In the AFK world it
-- also holds up its floating beds (Levitation).
--
-- A payout's Gems and XP are the profile's in the same frame as Afk.Paid: they are held back from the HUD (HeldGems,
-- HeldXp) and let through a slice per piece as they land (GemPayout), as a code's are.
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
local ProfileController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ProfileController)
local PromptController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.PromptController)
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local AfkCore = require(ReplicatedStorage.Shared.Core.AfkCore)
local GemPayout = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemPayout)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local WorldPrompt = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldPrompt)
local Levitation = require(script.Levitation)
local Panel = require(script.Panel)
local Types = require(script.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local ServerNetworkAfk = NetworkMeta.Server.Afk
local ClientNetworkAfk = NetworkMeta.Client.Afk
local LocalPlayer = Players.LocalPlayer
local source = vide.source

local Tune = table.freeze({
	-- After a payout: the bar's flash and the ring, then the Gems burst off the chip, the XP a beat after.
	BURST_DELAY = 0.18,
	XP_DELAY = 0.12,
	-- How long the panel's line about a failed move stays up.
	FAIL_SECONDS = 4,
	-- A thumbstick moved past this is the player's input; resting drift is not.
	STICK_DEADZONE = 0.2,
})

local FAILS = table.freeze({
	[AfkCore.EFail.Studio] = Translate.Mark("MOVING SERVERS ONLY WORKS IN THE PUBLISHED GAME"),
	[AfkCore.EFail.Teleport] = Translate.Mark("COULDN'T MOVE YOU, TRYING AGAIN SOON"),
})

local AfkController = {}

local isAfkWorld = AfkCore.IsAfkWorld()

local state: Types.TAfkState = {
	Now = source(UiClock.Now()),
	Scale = source(1),
	IsLive = source(false),
	Clock = source(os.clock()),
	Seconds = source(0),
	SecondsAt = source(os.clock()),
	Gems = source(0),
	Xp = source(0),
	Snacks = source(0),
	SnackAt = source(-math.huge),
	NextAt = source(os.clock()),
	Interval = source(AfkCore.DEFAULTS.IntervalSeconds),
	GemsPer = source(AfkCore.DEFAULTS.Gems),
	XpPer = source(AfkCore.DEFAULTS.XpPercent),
	Fill = source(0),
	PaidAt = source(-math.huge),
	PaidGems = source(0),
	PaidXp = source(0),
	LandedAt = source(-math.huge),
	Status = source(""),
	StatusKind = source("Warn" :: "Warn" | "Bad"),
	StatusAt = source(-math.huge),
}
local stir = UiClock.Motion(state.Now)

-- What the HUD's pill and level plate are held back by, whether Gems are landing in the pill now, and where they fly.
local heldGems = source(0)
local heldXp = source(0)
local isLandingGems = source(false)
-- Whether either payout has pieces in the air: their ScreenGui is off while nothing flies.
local isPayoutFlying = source(false)
-- How far down the panel reaches, in the HUD's px from the screen's top: 0 with none up, and always in the lobby.
local panelBottom = source(0)
local gemsTarget: GuiObject? = nil
local xpTarget: GuiObject? = nil
local payout: GemPayout.TPayout? = nil
local xpPayout: GemPayout.TPayout? = nil
local gemGlyph: GuiObject? = nil
local xpGlyph: GuiObject? = nil
-- The level plate's bar as the XP flies: the head of its fill runs from barFrom to barTo (shares of the bar).
local barFrom, barTo = 0, 0
local burstAt = math.huge
local xpBurstAt = math.huge

-- The idle watch, on real time: the last input, the idle time Roblox last reported and when, and when to ask next.
local lastInputAt = os.clock()
local reportedIdle = 0
local reportedAt = -math.huge
local nextAskAt = 0
local failUntil = -math.huge
-- The AFK world's floating beds, by their Model, and the client folder their force's parts stand in.
local floaters: { [Model]: Levitation.TFloater } = {}
local liftFolder: Folder? = nil

-- The Gems a payout put in the profile that have not flown into the HUD's pill yet: the HUD shows the profile's less
-- these. Reads a vide source.
function AfkController.HeldGems(): number
	return heldGems()
end

-- Whether a payout's Gems are landing in the pill now. Reads a vide source.
function AfkController.IsLandingGems(): boolean
	return isLandingGems()
end

-- How far down the panel reaches now, for what hangs under it (the lobby's notice, the admin banner). Reads a vide source.
function AfkController.PanelBottom(): number
	return panelBottom()
end

-- Where the Gems fly to: the glyph on the lobby HUD's Gems counter.
function AfkController.SetGemsTarget(glyph: GuiObject)
	gemsTarget = glyph
end

-- The XP a payout put in the profile that has not flown into the level plate yet, in percents of a level. Reads a vide
-- source.
function AfkController.HeldXp(): number
	return heldXp()
end

-- Where the XP flies to: the level plate's bar, its fill growing from the left.
function AfkController.SetXpTarget(bar: GuiObject)
	xpTarget = bar
end

-- The panel, in the AFK world only, laid out against the lobby's HUD (the lobby calls it as its own HUD mounts).
function AfkController.Mount(host: Types.THost)
	if not isAfkWorld then return end

	local held: Types.THeld = {
		Gems = heldGems,
		Xp = heldXp,
	}
	local actions: Types.TAfkActions = {
		Leave = function()
			ClientNetworkAfk.Leave.Fire()
		end,
	}
	vide.mount(function()
		local built = GemPayout.Build(state.Scale, function(): Vector2?
			local glyph = gemsTarget
			if not glyph or not glyph.Parent then return nil end
			return glyph.AbsolutePosition + glyph.AbsoluteSize / 2
		end)
		payout = built
		local builtXp = GemPayout.Build(state.Scale, function(share: number): Vector2?
			local bar = xpTarget
			if not bar or not bar.Parent then return nil end
			local head = barFrom + (barTo - barFrom) * share
			local size = bar.AbsoluteSize
			return bar.AbsolutePosition + Vector2.new(size.X * head, size.Y / 2)
		end, EIcons.Rank, "Reel")
		xpPayout = builtXp
		local gui, gems, xp, bottom = Panel.Build(state, host, held, actions)
		vide.effect(function()
			panelBottom(bottom())
		end)
		gemGlyph = gems
		xpGlyph = xp

		return {
			gui,
			-- The pieces fly over every lobby gui but the settings, as a code's do.
			vide.create("ScreenGui")({
				Name = "AfkPayout",
				ResetOnSpawn = false,
				IgnoreGuiInset = true,
				ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
				ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
				DisplayOrder = 8,
				Enabled = isPayoutFlying,
				built.Layer,
				builtXp.Layer,
			}),
		}
	end, LocalPlayer:WaitForChild("PlayerGui"))
end

local function say(text: string, kind: "Warn" | "Bad")
	if state.Status() == text and state.StatusKind() == kind then return end
	local now = UiClock.Now()
	vide.batch(function()
		if state.Status() == "" then state.StatusAt(now) end
		state.Status(text)
		state.StatusKind(kind)
	end)
	stir(now + Panel.MOTION_SECONDS)
end

-- What `held` holds, thrown off `glyph` into the HUD, each landing letting its slice through; with nowhere to land, all
-- of it now.
local function throw(
	current: GemPayout.TPayout?,
	glyph: GuiObject?,
	target: GuiObject?,
	held: vide.Source<number>,
	now: number,
	isGems: boolean
)
	if not current or not glyph or not target or not target.Parent or glyph.AbsoluteSize.X <= 0 then
		held(0)
		return
	end
	current.Burst(glyph.AbsolutePosition + glyph.AbsoluteSize / 2, held(), now, function(owed: number)
		held(owed)
		if isGems then
			isLandingGems(owed > 0)
			state.LandedAt(UiClock.Now())
			stir(UiClock.Now() + Panel.MOTION_SECONDS)
		end
	end)
end

-- Seconds without input, by our own watch or Roblox's, whichever is longer.
local function idleSeconds(now: number): number
	local reported = if reportedAt > -math.huge then reportedIdle + (now - reportedAt) else 0
	return math.max(now - lastInputAt, reported)
end

local function touched()
	lastInputAt = os.clock()
	reportedIdle = 0
	reportedAt = -math.huge
end

-- Once a second, on real time: the panel's clock and countdown, the idle line, and the ask to move.
local function everySecond()
	local now = os.clock()
	state.Clock(now)

	local idle = idleSeconds(now)
	local left = AfkCore.REJOIN_IDLE_SECONDS - idle
	if now < failUntil then return end
	if left <= AfkCore.REJOIN_WARNING_SECONDS then
		say(
			if left > 0
				then Translate.F("IDLE: MOVING YOU TO A NEW SERVER IN {time}", { time = Panel.Clock(left) })
				else Translate.T("MOVING YOU TO A NEW SERVER..."),
			"Warn"
		)
	elseif state.Status() ~= "" then
		state.Status("")
	end
	if left > 0 or now < nextAskAt then return end
	nextAskAt = now + AfkCore.REJOIN_RETRY_SECONDS
	ClientNetworkAfk.Rejoin.Fire()
end

-- Each frame: the bar's fill and the payout's bursts.
local function step(now: number)
	local interval = math.max(state.Interval(), 1)
	local share = 1 - math.clamp((state.NextAt() - os.clock()) / interval, 0, 1)
	local fill = math.round(Panel.BAR_WIDTH * share)
	if fill ~= state.Fill() then state.Fill(fill) end

	if now >= burstAt then
		burstAt = math.huge
		throw(payout, gemGlyph, gemsTarget, heldGems, now, true)
	end
	if now >= xpBurstAt then
		xpBurstAt = math.huge
		throw(xpPayout, xpGlyph, xpTarget, heldXp, now, false)
	end
end

-- Holds up a floating bed once its parts are all in (they stream in whole: the server makes them Persistent).
local function float(model: Instance)
	if not model:IsA("Model") or floaters[model] or not liftFolder then return end
	floaters[model] = Levitation.Build(model, liftFolder, GraphicsQualityController.Scale())
end

local function watchFloating()
	local folder = Instance.new("Folder")
	folder.Name = "Levitation"
	folder.Parent = Workspace
	liftFolder = folder
	task.spawn(function()
		local lobby = Workspace:WaitForChild("Lobby", 30)
		local map = lobby and lobby:WaitForChild("Map", 30)
		local world = map and map:WaitForChild("AfkWorld", 30)
		local floating = world and world:WaitForChild("Floating", 30)
		if not floating then return end
		for _, model in floating:GetChildren() do
			float(model)
		end
		floating.ChildAdded:Connect(float)
	end)
	GraphicsQualityController.OnChanged:Connect(function()
		local scale = GraphicsQualityController.Scale()
		for _, floater in floaters do
			Levitation.SetScale(floater, scale)
		end
	end)
end

local function updateScale()
	state.Scale(Theme.HudScale(Workspace.CurrentCamera.ViewportSize.Y))
end

local function watchInput()
	UserInputService.InputBegan:Connect(touched)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		local kind = input.UserInputType
		local isPointer = kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch
		local isStick = string.sub(kind.Name, 1, 7) == "Gamepad" and input.Position.Magnitude > Tune.STICK_DEADZONE
		if isPointer or isStick then touched() end
	end)
	-- Roblox's own idle count (the one its kick reads), from two minutes in.
	LocalPlayer.Idled:Connect(function(seconds: number)
		reportedIdle = seconds
		reportedAt = os.clock()
	end)
end

AfkController.OnStart = function()
	-- The keeper's plate shows the Gems the AFK world pays.
	PromptController.Draw(AfkCore.PROMPT, EIcons.Gem)
	if not isAfkWorld then return end

	watchInput()
	watchFloating()
	local camera = Workspace.CurrentCamera
	Theme.OnScreenChanged(updateScale)
	updateScale()

	task.spawn(function()
		while true do
			everySecond()
			task.wait(1)
		end
	end)
	RunService.PreRender:Connect(frameLabel("AfkController", function()
		local now = UiClock.Now()
		vide.batch(function()
			step(now)
		end)

		local isGemsBusy = payout ~= nil and payout.Step(now)
		local isXpBusy = xpPayout ~= nil and xpPayout.Step(now)
		if not isGemsBusy and isLandingGems() then isLandingGems(false) end
		local isFlying = isGemsBusy or isXpBusy
		if isFlying ~= isPayoutFlying() then isPayoutFlying(isFlying) end
		if isFlying then stir(now + 0.1) end

		local time = Workspace:GetServerTimeNow()
		local eye = camera.CFrame.Position
		for _, floater in floaters do
			Levitation.Step(floater, time, eye)
		end
	end))
end

ServerNetworkAfk.Session.On(
	function(
		seconds: number,
		gems: number,
		xp: number,
		snacks: number,
		secondsToNext: number,
		interval: number,
		gemsPer: number,
		xpPer: number
	)
		local now = os.clock()
		vide.batch(function()
			state.Seconds(seconds)
			state.SecondsAt(now)
			state.Clock(now)
			state.Gems(gems)
			state.Xp(xp)
			state.Snacks(snacks)
			state.NextAt(now + secondsToNext)
			state.Interval(interval)
			state.GemsPer(gemsPer)
			state.XpPer(xpPer)
			if not state.IsLive() then state.IsLive(true) end
		end)
	end
)

-- Paid already: until each piece lands, the HUD must not show it. The Session that follows sets the totals.
ServerNetworkAfk.Paid.On(function(gems: number, xp: number, hasSnack: boolean)
	local now = UiClock.Now()
	vide.batch(function()
		state.PaidAt(now)
		state.PaidGems(gems)
		state.PaidXp(xp)
		if hasSnack then state.SnackAt(now) end
		if gems > 0 then heldGems(heldGems() + gems) end
		if xp > 0 then heldXp(heldXp() + xp) end
	end)
	burstAt = now + Tune.BURST_DELAY
	xpBurstAt = now + Tune.BURST_DELAY + Tune.XP_DELAY
	-- The profile has it already (its Sync came first). Over a level the pieces fill the old level's bar to its end.
	local held = heldXp()
	barFrom, barTo = PrizesCore.BarSpan(ProfileController.Level, ProfileController.Xp - held, held)
	stir(now + Panel.MOTION_SECONDS)
	if hasSnack then
		uiSounds.Reward("Legendary")
	else
		uiSounds.Play("Deal")
	end
end)

-- Said on the panel's line, which the idle watch clears once the time is up.
ServerNetworkAfk.Failed.On(function(reason: number)
	-- The lobby has no panel to say it on: the keeper's plate does.
	if not isAfkWorld then
		local prompt = AfkCore.FindPrompt()
		if prompt then WorldPrompt.Refuse(prompt, Translate.Mark("COULDN'T MOVE YOU")) end
		uiSounds.Play("Back")
		return
	end
	failUntil = os.clock() + Tune.FAIL_SECONDS
	say(Translate.T(FAILS[reason] or FAILS[AfkCore.EFail.Teleport]), "Bad")
end)

return Ignis.Register(AfkController)
