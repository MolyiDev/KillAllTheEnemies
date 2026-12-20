-- The match held from Roblox's menu (PauseService) on this client: the menu opening or closing is told to the server,
-- which holds the match only for the host's, and while it is held the world goes grey and the PAUSED card (Card) says
-- who holds it. The server decides: the menu only asks.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local Card = require(script.Card)

local ServerNetworkGame = Network.Server.Game
local ClientNetworkGame = Network.Client.Game

local LocalPlayer = Players.LocalPlayer
local create = vide.create
local derive = vide.derive
local source = vide.source
local Progress = Motion.Progress

-- Seconds the world's colour takes to drain away, and to come back.
local GREY_SECONDS = 0.35

local PauseController = {}

-- The UserId of the host holding the match from their menu, 0 for nobody.
local heldBy = source(0)
local now = source(0)
local heldAt = source(-math.huge)
local releasedAt = source(-math.huge)
local textWidth = source(Card.USUAL_TEXT_WIDTH)

local function isHeld(): boolean
	return heldBy() ~= 0
end

-- What the card says while `holderId` holds the match.
local function lineFor(holderId: number): string
	if holderId == LocalPlayer.UserId then return Translate.T("Close the menu to play on") end
	local holder = Players:GetPlayerByUserId(holderId)
	if not holder then return Translate.T("The host has the menu open") end
	return Translate.F("{name} has the menu open", { name = holder.DisplayName })
end

local state: Card.TState = {
	Now = now,
	IsHeld = isHeld,
	HeldAt = heldAt,
	ReleasedAt = releasedAt,
	Line = function(): string
		return lineFor(heldBy())
	end,
	TextWidth = textWidth,
}

-- The server's first word is how things stand (a joiner's), so it sounds nothing.
local hasHeard = false
-- Bumped by every word from the server, so a measure that finishes after a newer word is dropped.
local wordCount = 0
-- Made on the first hold, in Lighting: it greys the world and leaves the HUD as it is.
local grey: ColorCorrectionEffect? = nil

local function mount()
	-- Laid out at 1080 and scaled to the screen about its middle, as the HUD is.
	local scale = create("UIScale")({ Scale = 1 })
	local root = Card.Build(state, scale)
	local function fit()
		local s = Theme.HudScale(Workspace.CurrentCamera.ViewportSize.Y)
		scale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
	end
	fit()
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

	local isShowing = derive(function(): boolean
		return isHeld() or now() - releasedAt() < Card.Timing.OUT
	end)
	return create("ScreenGui")({
		Name = "Paused",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		-- Over the rest's cards (5): the run stands still under it.
		DisplayOrder = 6,
		Enabled = function()
			return isShowing() and UiFade.IsUp()
		end,
		UiFade.Group({ root }),
	})
end

-- The world's colour, drained while held: written only while it moves.
local function stepGrey(t: number)
	local share = if isHeld()
		then Motion.Out(Progress(t, heldAt(), GREY_SECONDS))
		else 1 - Motion.Out(Progress(t, releasedAt(), GREY_SECONDS))
	local effect = grey
	if not effect then
		if share <= 0 then return end
		effect = Instance.new("ColorCorrectionEffect")
		effect.Name = "MenuPausedGrey"
		effect.Parent = Lighting
		grey = effect
	end

	local isOn = share > 0
	if effect.Enabled ~= isOn then effect.Enabled = isOn end
	if isOn then effect.Saturation = -share end
end

local stir = UiClock.Motion(function(t: number)
	now(t)
	stepGrey(t)
end)

-- The server's word, once the card's words are measured, so it comes up at its width.
local function hear(holderId: number)
	wordCount += 1
	local word = wordCount
	local held = holderId ~= 0
	if held then
		local isMeasured, measured = pcall(Card.Measure, lineFor(holderId))
		if word ~= wordCount then return end
		textWidth(if isMeasured then measured else Card.USUAL_TEXT_WIDTH)
	end

	local wasHeld = isHeld()
	local isFirst = not hasHeard
	hasHeard = true
	heldBy(holderId)
	if held == wasHeld then return end

	local t = UiClock.Now()
	if held then
		heldAt(t)
	else
		releasedAt(t)
	end
	stir(t + math.max(Card.MOTION_SECONDS, GREY_SECONDS))
	if isFirst then return end
	if held then
		uiSounds.Play("Back")
	else
		SoundsCore.PlayClick()
	end
end

ServerNetworkGame.MenuPaused.On(function(holderId: number)
	task.spawn(hear, holderId)
end)

-- Every client asks: only the server knows who hosts, and it ignores the rest.
GuiService.MenuOpened:Connect(function()
	ClientNetworkGame.MenuPause.Fire(true)
end)

GuiService.MenuClosed:Connect(function()
	ClientNetworkGame.MenuPause.Fire(false)
end)

PauseController.OnStart = function()
	vide.mount(mount, LocalPlayer:WaitForChild("PlayerGui"))
end

return Ignis.Register(PauseController)
