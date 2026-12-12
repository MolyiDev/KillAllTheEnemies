-- The Hot Potato (EventsService/Kinds/Potato) on this client: the server's word handed to Utils/potatoShow, which draws
-- it, and the world it needs filled in (the camera's shake and lens punch, words and figures, coins thrown to a player,
-- the players' bodies). Bar is what the HUD's potato panel and its mark over the bomb draw. Its screen mark
-- (EdgeMarkController) shows every player but its holder where the bomb is while it is out of view (in view, the mark
-- over the bomb does it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CoinsController = require(script.Parent.Parent.Parent.CoinsController)
local EdgeMarkController = require(script.Parent.Parent.Parent.EdgeMarkController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local DamageNumbersController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DamageNumbersController)
local potatoShow = require(script.Parent.Parent.Parent.Parent.Utils.potatoShow)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local ServerNetworkEvents = Network.Server.Events
local LocalPlayer = Players.LocalPlayer

local Potato = {}

-- (as it is let go, or a player comes in on it): the HUD's panel.
Potato.OnStarted = Signal.new()
-- (outcome (EOutcome)), as it ends.
Potato.OnEnded = Signal.new()
Potato.EOutcome = potatoShow.EOutcome
Potato.Bar = potatoShow.Bar

-- Its screen mark: its key, its colour (the panel's), how far over the bomb it points and about how far its holder's
-- feet are under that point.
local MARK_KEY = "HotPotato"
local MARK_COLOR = Color3.fromRGB(255, 92, 48)
local MARK_UP = Vector3.new(0, 1.5, 0)
local MARK_HEIGHT = 6.5

local lastFrameAt = os.clock()

local Context = potatoShow.Context
Context.Shake = CameraController.Shake
Context.Punch = fovPunch.Punch
Context.Word = DamageNumbersController.ShowWord
Context.Gold = DamageNumbersController.ShowGold
Context.Gems = DamageNumbersController.ShowGems
Context.Throw = function(from: Vector3, amount: number, isGem: boolean, taker: Player)
	CoinsController.Throw(from, amount, isGem, "Fountain", taker)
end
Context.IsSelf = function(player: Player): boolean
	return player == LocalPlayer
end
Context.RootOf = function(player: Player): BasePart?
	local entity = getCharacterEntityFromPlayer(player)
	return if entity then World:get(entity, Components.HumanoidRootPart) else nil
end

ServerNetworkEvents.PotatoStarted.On(
	function(holder: Player, landsIn: number, blowsIn: number, passes: number, radius: number)
		potatoShow.Started(holder, landsIn, blowsIn, passes, radius)
		local bar = potatoShow.Bar
		EdgeMarkController.Add(MARK_KEY, {
			Picture = EIcons.HotPotato,
			Accent = MARK_COLOR,
			ShowFrom = math.huge,
			Height = MARK_HEIGHT,
			Where = function(): Vector3?
				local bomb = bar.Bomb
				return if bomb then bomb.Position + MARK_UP else nil
			end,
			IsWanted = function(): boolean
				return bar.Bomb ~= nil and not bar.IsSelfHolder
			end,
		})
		Potato.OnStarted:Fire()
	end
)

ServerNetworkEvents.PotatoPassed.On(function(...)
	potatoShow.Passed(...)
	EdgeMarkController.Hit(MARK_KEY)
end)

ServerNetworkEvents.PotatoBlast.On(potatoShow.Blast)

ServerNetworkEvents.PotatoEnded.On(function(outcome: number)
	potatoShow.Ended(outcome)
	local EOutcome = potatoShow.EOutcome
	local isOff = outcome == EOutcome.Blew or outcome == EOutcome.Spared
	EdgeMarkController.End(MARK_KEY, if isOff then "Done" else "Gone")
	Potato.OnEnded:Fire(outcome)
end)

-- Once a frame from EventsController's step (PreRender).
function Potato.Step()
	local now = os.clock()
	potatoShow.Step(now - lastFrameAt)
	lastFrameAt = now
end

return Potato
