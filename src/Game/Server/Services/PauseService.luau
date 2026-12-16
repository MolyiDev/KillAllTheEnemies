-- The match held while its host has Roblox's menu open (Escape, or the Roblox button): the clock stops for everybody
-- (TimeService.SetMenuPause) until they close it or leave. Only the host holds it, the one who pauses the rests
-- (RestService.GetHost): anybody else's menu holds nothing, so one player cannot stop a squad's run on their own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(ServerScriptService.GlobalServer.Network)
local MatchService = require(script.Parent.MatchService)
local RestService = require(script.Parent.RestService)
local TimeService = require(script.Parent.TimeService)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkGame = Network.Server.Game
local ClientNetworkGame = Network.Client.Game

local PauseService = {}

-- The host holding the match from their menu, nil for nobody.
local holder: Player? = nil

local function hold(player: Player?)
	if holder == player then return end
	holder = player
	TimeService.SetMenuPause(player ~= nil)
	ServerNetworkGame.MenuPaused.FireAll(if player then player.UserId else 0)
end

PauseService.OnPlayerConnected = function(player: Player)
	ServerNetworkGame.MenuPaused.Fire(player, if holder then holder.UserId else 0)
end :: TPlayerEvents.OnPlayerConnected

PauseService.OnPlayerDisconnected = function(player: Player)
	if holder == player then hold(nil) end
end :: TPlayerEvents.OnPlayerDisconnected

-- Needs no character: a downed host holds it too. Only while the run is played: not before it starts, nor on the
-- results, whose countdown is real time.
ClientNetworkGame.MenuPause.On(function(player: Player, isOpen: boolean)
	if not isOpen then
		if holder == player then hold(nil) end
		return
	end
	if holder or not SwitchesCore.IsSystemOn(ESystems.HostPause) then return end
	if MatchService.State ~= MatchService.EMatchState.Running then return end
	if RestService.GetHost() ~= player then return end
	hold(player)
end)

-- Switched off while the host holds it: the match goes on.
SwitchesCore.Observe(function()
	if not SwitchesCore.IsSystemOn(ESystems.HostPause) then hold(nil) end
end)

return Ignis.Register(PauseService)
