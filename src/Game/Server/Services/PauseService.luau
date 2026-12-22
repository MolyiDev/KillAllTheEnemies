-- The match held while its host has Roblox's menu open (Escape, or the Roblox button): the clock stops for everybody
-- (TimeService.SetMenuPause) until they close it or leave. Only the host holds it, the one who pauses the rests
-- (RestService.GetHost): anybody else's menu holds nothing. An open menu is their client's word, so with anybody else in
-- the run it holds MOST_SECONDS a wave in all, and again only GAP_SECONDS after it last began to; alone, as long as they like.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(ServerScriptService.GlobalServer.Network)
local MatchService = require(script.Parent.MatchService)
local RestService = require(script.Parent.RestService)
local RoundService = require(script.Parent.RoundService)
local TimeService = require(script.Parent.TimeService)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkGame = Network.Server.Game
local ClientNetworkGame = Network.Client.Game

local MOST_SECONDS = 60
local GAP_SECONDS = 5

local PauseService = {}

-- The host holding the match from their menu, nil for nobody.
local holder: Player? = nil
-- The host whose menu is open and not holding yet: reopened too soon, it holds once it may.
local waiting: Player? = nil
-- Real seconds held this wave with others in the run, and when the match was last held (os.clock).
local spent = 0
local heldAt = -math.huge

local function hold(player: Player?)
	if holder == player then return end
	holder = player
	TimeService.SetMenuPause(player ~= nil)
	ServerNetworkGame.MenuPaused.FireAll(if player then player.UserId else 0)
end

local function isShared(): boolean
	return #Players:GetPlayers() > 1
end

-- Holds the match for the host whose menu is open, once it may. Only while the run is played: not before it starts, nor
-- on the results, whose countdown is real time.
local function tryHold()
	local player = waiting
	if holder or not player then return end
	local isAllowed = SwitchesCore.IsSystemOn(ESystems.HostPause)
		and MatchService.State == MatchService.EMatchState.Running
		and RestService.GetHost() == player
		and not (isShared() and spent >= MOST_SECONDS)
	if not isAllowed then
		waiting = nil
		return
	end
	local now = os.clock()
	if isShared() and now - heldAt < GAP_SECONDS then return end

	waiting = nil
	heldAt = now
	hold(player)
end

PauseService.OnPlayerConnected = function(player: Player)
	ServerNetworkGame.MenuPaused.Fire(player, if holder then holder.UserId else 0)
end :: TPlayerEvents.OnPlayerConnected

PauseService.OnPlayerDisconnected = function(player: Player)
	if waiting == player then waiting = nil end
	if holder == player then hold(nil) end
end :: TPlayerEvents.OnPlayerDisconnected

-- Needs no character: a downed host holds it too.
ClientNetworkGame.MenuPause.On(function(player: Player, isOpen: boolean)
	if not isOpen then
		if waiting == player then waiting = nil end
		if holder == player then hold(nil) end
		return
	end
	if holder or RestService.GetHost() ~= player then return end
	waiting = player
	tryHold()
end)

RoundService.OnRoundStarted:Connect(function()
	spent = 0
end)

RunService.Heartbeat:Connect(function(dt: number)
	if not holder then
		tryHold()
		return
	end
	if not isShared() then return end
	spent += dt
	if spent >= MOST_SECONDS then hold(nil) end
end)

-- Switched off while the host holds it: the match goes on.
SwitchesCore.Observe(function()
	if not SwitchesCore.IsSystemOn(ESystems.HostPause) then hold(nil) end
end)

return Ignis.Register(PauseService)
