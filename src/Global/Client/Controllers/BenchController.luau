-- The benchmark's switch on the client: the console's `bench` (BenchService) runs every case this place has, or the ones
-- asked for, and measures each (GlobalClient/Bench; tools/bench reads the results). Nothing of it is loaded until then.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local AdminController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AdminController)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)

local BenchController = {}

NetworkMeta.Server.Console.Bench.On(function(order)
	local PlayerScripts = Players.LocalPlayer.PlayerScripts
	local Runner = (require :: any)(PlayerScripts.GlobalClient.Bench.Runner)
	if not order.IsOn then
		Runner.Stop()
		return
	end

	-- Started from the admin panel (a phone has no console key), it would stand over every case.
	AdminController.Close()
	local Kit = (require :: any)(PlayerScripts.GlobalClient.Bench.Kit)
	local Cases = (require :: any)(PlayerScripts.Client.Bench.Cases)
	-- Started as its player arrives (`@map`): what the cases are is read off the map, and a loading screen measures nothing.
	while not LoadingGate.IsLifted do
		task.wait(0.5)
	end
	Runner.Run(Cases.Build(), order.Filter, Kit.TakeOffAll, if Cases.MapName then Cases.MapName() else nil)
end)

return Ignis.Register(BenchController)
