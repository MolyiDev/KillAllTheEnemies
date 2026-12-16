-- The head tags' and the player list's figures (HeadTagController, PlayerListController): each player's level, class,
-- kills, best wave, Gems and the title they wear to everybody (Profile.Public), as their profile loads and when one of
-- those changes, and everybody else's to a player who just loaded. Only the lobby draws head tags, so only the lobby
-- sends them: a client queues an event nothing listens to.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkProfile = NetworkMeta.Server.Profile

type TPublic = { Level: number, ClassId: number, Kills: number, BestWave: number, Gems: number, Title: number }

local HeadTagService = {}

-- Each loaded player's figures as everybody last heard them.
local sent: { [Player]: TPublic } = {}

local function fire(target: Player?, player: Player, public: TPublic)
	if target then
		ServerNetworkProfile.Public.Fire(
			target,
			player,
			public.Level,
			public.ClassId,
			public.Kills,
			public.BestWave,
			public.Gems,
			public.Title
		)
		return
	end

	ServerNetworkProfile.Public.FireAll(
		player,
		public.Level,
		public.ClassId,
		public.Kills,
		public.BestWave,
		public.Gems,
		public.Title
	)
end

local function broadcast(player: Player, profile: TProfile.TProfile)
	local worn = TitlesCore.WornOf(profile)
	local public = {
		Level = profile.Level,
		ClassId = AbilitiesCore.PlayedClass(profile.SelectedClass).Id,
		Kills = TitlesCore.TotalKills(profile),
		BestWave = math.min(TitlesCore.BestWave(profile), 65535),
		Gems = profile.Gems,
		Title = if worn then worn.Id else 0,
	}
	local last = sent[player]
	if
		last
		and last.Level == public.Level
		and last.ClassId == public.ClassId
		and last.Kills == public.Kills
		and last.BestWave == public.BestWave
		and last.Gems == public.Gems
		and last.Title == public.Title
	then
		return
	end

	sent[player] = public
	fire(nil, player, public)
end

HeadTagService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	broadcast(player, profile)
	for other, public in sent do
		if other ~= player and other.Parent == Players then fire(player, other, public) end
	end
end :: TPlayerEvents.OnDataLoaded

HeadTagService.OnPlayerDisconnected = function(player: Player)
	sent[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

DatabaseService.OnProfileChanged:Connect(broadcast)

-- A class switched off reads as the one its player plays meanwhile.
SwitchesCore.ObserveHeld(function()
	for player in sent do
		local profile = DatabaseService.Get(player)
		if profile then broadcast(player, profile) end
	end
end)

return Ignis.Register(HeadTagService)
