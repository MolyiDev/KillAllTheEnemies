-- Who has donated in this server and the tier each reached (LeaderboardService sends it, Leaderboards.Donors), for the
-- bill a donor wears: their tier's on the lobby's head tag (HeadTagController) and one before their name in chat
-- (VipController, which owns the chat's one callback).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)

local ServerNetworkLeaderboards = NetworkMeta.Server.Leaderboards

local DonorsController = {}

local tiers = vide.source({} :: { [number]: number })

-- The donation tier (DonationsCore.TIERS' index) the player with `userId` has reached, 0 for none. Reads a vide
-- source, so a view that calls it follows it.
function DonorsController.TierOf(userId: number): number
	return tiers()[userId] or 0
end

ServerNetworkLeaderboards.Donors.On(function(userIds: { number }, reached: { number })
	local byId = {}
	for index, userId in userIds do
		byId[userId] = reached[index]
	end

	tiers(byId)
end)

return Ignis.Register(DonorsController)
