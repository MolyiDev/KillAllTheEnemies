-- The benchmark's switch on the client: the console's `bench` (BenchService) runs every case this place has, or the ones
-- asked for, and measures each (GlobalClient/Bench; tools/bench reads the results). Nothing of it is loaded until then.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)

local BenchController = {}

NetworkMeta.Server.Console.Bench.On(function(order)
	local PlayerScripts = Players.LocalPlayer.PlayerScripts
	local Runner = (require :: any)(PlayerScripts.GlobalClient.Bench.Runner)
	if not order.IsOn then
		Runner.Stop()
		return
	end

	local Kit = (require :: any)(PlayerScripts.GlobalClient.Bench.Kit)
	local cases = (require :: any)(PlayerScripts.Client.Bench.Cases).Build()
	Runner.Run(cases, order.Filter, Kit.TakeOffAll)
end)

return Ignis.Register(BenchController)
