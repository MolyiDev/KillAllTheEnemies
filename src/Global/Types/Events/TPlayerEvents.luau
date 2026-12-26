local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)

export type OnPlayerConnected = (player: Player, playerEntity: jecs.Entity<any>) -> ()
-- `reason`: whether the game or Roblox kicked them (the server's word; nothing more is known).
export type OnPlayerDisconnected = (
	player: Player,
	playerEntity: jecs.Entity<any>,
	reason: Enum.PlayerExitReason?
) -> ()
export type OnDataLoaded = (player: Player) -> ()

return {}
