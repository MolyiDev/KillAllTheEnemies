-- What the server says of a mission's pieces on an event two missions share (Missions.CrystalHealth, CrystalBroken: the
-- giant crystals, and the T-Rex's armor), as an event takes one listener in a place. Each kind takes what is its own: a
-- giant crystal's burst runs out at a speed, a piece of armor's is 0; a share of health is for the mission the run has
-- (init.luau writes Mission as the server says it).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Signal = require(ReplicatedStorage.Packages.Signal)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)

local ServerNetworkMissions = NetworkMeta.Server.Missions

local PieceEvents = {}

-- The run's mission, its data's Name ("" for none).
PieceEvents.Mission = ""
-- (its place, its health as a share), and (its place, where, the players paid, what each was paid, whether it is the
-- last, how fast its burst runs out).
PieceEvents.OnHealth = Signal.new()
PieceEvents.OnBroken = Signal.new()

ServerNetworkMissions.CrystalHealth.On(function(slot: number, health: number)
	PieceEvents.OnHealth:Fire(slot, health)
end)

ServerNetworkMissions.CrystalBroken.On(
	function(slot: number, at: Vector3, takers: { Player }, golds: { number }, isLast: boolean, speed: number)
		PieceEvents.OnBroken:Fire(slot, at, takers, golds, isLast, speed)
	end
)

return PieceEvents
