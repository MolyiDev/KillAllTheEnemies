-- The toast a title just won comes in on (Toast), in the surprise gift's place on the right: the best of what waits
-- (TitlesController.TakeWaiting) with how many more came with it, once the loading screen has lifted and nothing
-- covers the lobby, no party's invite or gift's toast stands there, and a moment has passed since; pushed aside by one
-- of them before it has landed, it comes back after. Landed, its titles are never toasted again
-- (TitlesController.MarkToasted): the locker's NEW does the reminding.
-- WEAR wears it through TitlesController.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local LobbyController = require(script.Parent.LobbyController)
local LobbyEnteringController = require(script.Parent.LobbyEnteringController)
local TitlesController = require(script.Parent.TitlesController)
local Toast = require(script.Toast)
local Types = require(script.Types)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local LocalPlayer = Players.LocalPlayer
local source = vide.source

local Tune = table.freeze({
	DESIGN = Vector2.new(1920, 1080),
	-- It waits this long after the lobby is clear, so it never lands on a screen just shut.
	CLEAR_DELAY = 0.8,
})

local TitleToastController = {}

local state: Types.TToastState = {
	Scale = source(1),
	Now = source(UiClock.Now()),
	Title = source(0),
	More = source(0),
	ShownAt = source(-math.huge),
	GoneAt = source(-math.huge),
	Answer = source(""),
	RightMargin = source(nil :: number?),
}

local stir = UiClock.Motion(state.Now)

-- The titles the toast on show holds, put back if it is pushed aside before it has landed.
local shown: { number } = {}
local clearSince = math.huge
local stampAt = math.huge
local releasePadKey: (() -> ())? = nil

local function isUp(): boolean
	return state.GoneAt() < state.ShownAt()
end

local function show(now: number)
	local taken = TitlesController.TakeWaiting()
	if #taken == 0 then return end
	shown = taken
	vide.batch(function()
		state.Title(taken[1])
		state.More(#taken - 1)
		state.Answer("")
		state.ShownAt(now)
	end)
	stampAt = now + Toast.STAMP_SECONDS
	stir(now + math.max(Toast.ARRIVE_SECONDS, Toast.LAPSE_SECONDS))
	uiSounds.Play("Deal")
end

local function hide(now: number, answer: string)
	vide.batch(function()
		state.Answer(answer)
		state.GoneAt(now)
	end)
	stampAt = math.huge
	stir(now + Toast.LEAVE_SECONDS)
end

-- The toast is done with its titles: answered, run out, or pushed aside once seen.
local function finish(now: number, answer: string)
	hide(now, answer)
	TitlesController.MarkToasted(shown)
end

local actions: Types.TToastActions = {
	Wear = function()
		if not isUp() then return end
		finish(UiClock.Now(), "Wear")
		TitlesController.Wear(state.Title())
	end,
	Close = function()
		if not isUp() then return end
		finish(UiClock.Now(), "Close")
	end,
}

-- The lobby is busy: still loading or not yet opened, a screen over it, or a card already on the right (a party's
-- invite, the gift).
local function isBlocked(): boolean
	if not LoadingGate.IsLifted or LobbyController.EnteredAt() == math.huge then return true end
	-- The last run's results come up as the lobby opens, a moment before they count as covering it.
	if LobbyEnteringController.IsOpen() then return true end
	return LobbyController.IsCovered() or LobbyController.RightCardTop() ~= nil
end

local function step(now: number)
	if isUp() and now >= state.ShownAt() + Toast.LAPSE_SECONDS then finish(now, "Aside") end
	if isBlocked() then
		clearSince = math.huge
		if isUp() then
			-- Pushed aside: only one that had not landed comes back, or it came again at every menu shut.
			if stampAt < math.huge then
				hide(now, "Aside")
				TitlesController.PutBack(shown)
			else
				finish(now, "Aside")
			end
		end
	elseif clearSince == math.huge then
		clearSince = now
	end
	if not isUp() and TitlesController.HasWaiting() and now >= clearSince + Tune.CLEAR_DELAY then show(now) end

	if isUp() ~= (releasePadKey ~= nil) then
		local release = releasePadKey
		if release then
			release()
			releasePadKey = nil
		else
			releasePadKey = GamepadController.PushButton(Toast.PAD_KEY, function()
				SoundsCore.PlayClick()
				actions.Wear()
			end)
		end
	end

	if now >= stampAt then
		stampAt = math.huge
		local entry = TitlesCore.ById[state.Title()]
		if entry then uiSounds.Reward(entry.Rarity) end
	end
	local margin = LobbyController.RightMargin()
	if state.RightMargin() ~= margin then state.RightMargin(margin) end
end

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	state.Scale(math.max(math.min(viewport.Y / Tune.DESIGN.Y, viewport.X / Tune.DESIGN.X), 0.01))
end

-- Whether the toast is up, and the highest it reaches on the 1080 page: for what shares the right of the screen.
function TitleToastController.IsShowing(): boolean
	return isUp()
end
TitleToastController.TOP = Toast.TOP

TitleToastController.OnStart = function()
	Kept.Mount(
		function()
			return Toast.Build(state, actions)
		end,
		LocalPlayer:WaitForChild("PlayerGui"),
		function(): boolean
			return state.ShownAt() > -math.huge
		end
	)

	RunService.PreRender:Connect(frameLabel("TitleToastController", function()
		local now = UiClock.Now()
		vide.batch(function()
			step(now)
		end)
	end))

	local camera = Workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	updateScale()
end

return Ignis.Register(TitleToastController)
