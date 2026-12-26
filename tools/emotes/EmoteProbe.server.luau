-- Throwaway, with EmoteProbe.client: shows a dance to everybody without asking who owns it, so no save is touched.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.NetworkMeta)
local ask = Instance.new("RemoteEvent")
ask.Name, ask.Parent = "EmoteProbeAsk", ReplicatedStorage
ask.OnServerEvent:Connect(function(player, id)
	Network.Server.Emotes.Started.FireAll(player, id)
end)
