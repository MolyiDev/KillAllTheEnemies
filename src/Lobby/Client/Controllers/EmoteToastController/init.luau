-- An emote the player has come to own, told in the lobby on a toast (Toast) once ever (EmotesController.Untold: the "!"
-- does the reminding), the rarest first, one at a time: in the surprise gift's place on the right, once the loading screen has lifted, nothing
-- covers the lobby and no other card stands or waits there but a free trial's, which comes after; pushed aside by one of
-- them before it has landed, it comes back after. TRY IT opens the locker's EMOTES with it played
-- (LobbyController.ShowEmote), which marks it seen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
-- By the PlayerScripts path: a second copy of a controller would register twice.
local EmotesController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EmotesController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local LobbyController = require(script.Parent.LobbyController)
local LobbyEnteringController = require(script.Parent.LobbyEnteringController)
local ShopController = require(script.Parent.ShopController)
local TitlesController = require(script.Parent.TitlesController)
local TitleToastController = require(script.Parent.TitleToastController)
local Toast = require(script.Toast)
local Types = require(script.Types)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local LocalPlayer = Players.LocalPlayer
local source = vide.source

local Tune = table.freeze({
	DESIGN = Vector2.new(1920, 1080),
	-- It waits this long once the lobby is clear: after a title's (0.8), before a free trial's (1.5).
	CLEAR_DELAY = 1.1,
	CALL_EVERY = 2.6,
})

local EmoteToastController = {}

local state: Types.TToastState = {
	Scale = source(1),
	Now = source(UiClock.Now()),
	Emote = source(0),
	ShownAt = source(-math.huge),
	GoneAt = source(-math.huge),
	Answer = source(""),
	CallAt = source(-math.huge),
	RightMargin = source(nil :: number?),
}

local stir = UiClock.Motion(state.Now)
-- The emotes told this visit, for the time the server takes to hear of it.
local told: { [number]: boolean } = {}
local clearSince = math.huge
local nextCall = math.huge
local stampAt = math.huge
local releasePadKey: (() -> ())? = nil

local function isUp(): boolean
	return state.GoneAt() < state.ShownAt()
end

-- The rarest emote not told yet, nil for none.
local function waiting(): number?
	if not SwitchesCore.IsSystemOn(ESystems.Emotes) then return nil end
	local best, bestRarity = nil, 0
	for id in EmotesController.Untold() do
		local emote = DataCore.Emotes.ById[id]
		if told[id] or not emote then continue end
		local rarity = (ERarities :: { [string]: number })[emote.Rarity]
		if rarity > bestRarity then
			best, bestRarity = id, rarity
		end
	end

	return best
end

local function show(now: number, id: number)
	told[id] = true
	vide.batch(function()
		state.Emote(id)
		state.Answer("")
		state.ShownAt(now)
	end)
	nextCall = now + Tune.CALL_EVERY
	stampAt = now + Toast.STAMP_SECONDS
	-- Its bar drains the whole time it is up.
	stir(now + math.max(Toast.ARRIVE_SECONDS, Toast.LAPSE_SECONDS))
	uiSounds.Play("Deal")
end

local function hide(now: number, answer: string)
	-- Answered before it had landed: told all the same.
	if answer ~= "Aside" and stampAt < math.huge then EmotesController.MarkTold(state.Emote()) end
	vide.batch(function()
		state.Answer(answer)
		state.GoneAt(now)
	end)
	nextCall = math.huge
	stampAt = math.huge
	stir(now + Toast.LEAVE_SECONDS)
end

local actions: Types.TToastActions = {
	Try = function()
		if not isUp() then return end
		hide(UiClock.Now(), "Try")
		LobbyController.ShowEmote(state.Emote())
	end,
	Close = function()
		if not isUp() then return end
		hide(UiClock.Now(), "Close")
	end,
}

-- The lobby is busy: still loading or not yet opened, a screen or a receipt over it, or a card that goes first on the
-- right (a party's invite, the gift, a title won).
local function isBlocked(): boolean
	if not LoadingGate.IsLifted or LobbyController.EnteredAt() == math.huge then return true end
	if LobbyEnteringController.IsOpen() or LobbyController.IsCovered() then return true end
	if ShopController.HasReceipt() or ShopController.IsPopupUp() then return true end
	return LobbyController.RightCardTop() ~= nil or TitleToastController.IsShowing() or TitlesController.HasWaiting()
end

local function step(now: number)
	if isUp() and now >= state.ShownAt() + Toast.LAPSE_SECONDS then hide(now, "Aside") end
	local id = waiting()
	if (id or isUp()) and isBlocked() then
		clearSince = math.huge
		if isUp() then
			-- Pushed aside: one that had not landed comes back once the place is clear.
			if stampAt < math.huge then told[state.Emote()] = nil end
			hide(now, "Aside")
		end
	elseif isUp() then
		clearSince = math.huge
	elseif id and clearSince == math.huge then
		clearSince = now
	end
	if id and not isUp() and now >= clearSince + Tune.CLEAR_DELAY then show(now, id) end

	-- A toast never takes the pad's selection (the body would stop walking): its TRY IT has a button of its own.
	if isUp() ~= (releasePadKey ~= nil) then
		local release = releasePadKey
		if release then
			release()
			releasePadKey = nil
		else
			releasePadKey = GamepadController.PushButton(Toast.PAD_KEY, function()
				SoundsCore.PlayClick()
				actions.Try()
			end)
		end
	end

	if now >= stampAt then
		stampAt = math.huge
		EmotesController.MarkTold(state.Emote())
		local emote = DataCore.Emotes.ById[state.Emote()]
		if emote then uiSounds.Reward(emote.Rarity) end
	end
	if now >= nextCall then
		nextCall = now + Tune.CALL_EVERY
		state.CallAt(now)
	end
	local margin = LobbyController.RightMargin()
	if state.RightMargin() ~= margin then state.RightMargin(margin) end
end

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	state.Scale(math.max(math.min(viewport.Y / Tune.DESIGN.Y, viewport.X / Tune.DESIGN.X), 0.01))
end

-- Whether the toast is up, and the highest it reaches on the 1080 page: for what shares the right of the screen.
function EmoteToastController.IsShowing(): boolean
	return isUp()
end
EmoteToastController.TOP = Toast.TOP

-- Whether an emote waits to be told: what comes after it on the right stands back.
function EmoteToastController.HasWaiting(): boolean
	return waiting() ~= nil
end

EmoteToastController.OnStart = function()
	Kept.Mount(
		function()
			return Toast.Build(state, actions)
		end,
		LocalPlayer:WaitForChild("PlayerGui"),
		function(): boolean
			return state.ShownAt() > -math.huge
		end
	)

	RunService.PreRender:Connect(frameLabel("EmoteToastController", function()
		-- Nothing new, nothing up: nothing to do.
		if not isUp() and not releasePadKey and not next(EmotesController.Untold()) then return end
		local now = UiClock.Now()
		vide.batch(function()
			step(now)
		end)
	end))

	local camera = Workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	updateScale()
end

return Ignis.Register(EmoteToastController)
