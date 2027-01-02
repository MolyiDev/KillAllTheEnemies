-- What BotsService's pieces hand one another.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local EmotesService = require(ServerScriptService.GlobalServer.Services.EmotesService)
local gunners = require(ServerScriptService.Server.Utils.gunners)
local BotsCore = require(ReplicatedStorage.GlobalShared.Core.BotsCore)

export type TMember = {
	Index: number,
	Bot: BotsCore.TBot,
	-- What it is where a player is asked for (emotes, an ability's caster): its root never stands in the world.
	Actor: EmotesService.TBotActor,
	Gunner: gunners.TGunner,
	-- The step of its ladder it holds, and the game clock its next gun comes at (nil: none is due).
	Step: number,
	BuyAt: number?,
	-- The game clock it has stood behind its player's back since, in their view (nil: it is not).
	BehindAt: number?,
	-- The places it has been sent to since, still behind.
	Tries: number,
	CastAt: number,
	-- Where its pod comes down.
	Pod: CFrame,
}

return nil
