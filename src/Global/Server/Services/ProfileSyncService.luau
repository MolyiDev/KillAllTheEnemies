-- Mirrors the part of a player's profile the HUD and menus show to their client (Profile.Sync), once it loads and
-- after every change to it. One event with the whole summary rather than one per field: it changes a few times a run.
-- Also tells the client that their save was repaired (Profile.Recovered) until the lobby says it told them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(script.Parent.DatabaseService)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkProfile = NetworkMeta.Server.Profile
local ClientNetworkProfile = NetworkMeta.Client.Profile

local ProfileSyncService = {}

local function send(player: Player, profile: TProfile.TProfile)
	ServerNetworkProfile.Sync.Fire(player, profile.Gems, profile.Settings.IsAutoSkip, profile.Level, profile.Xp)
end

ProfileSyncService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	send(player, profile)
	if profile.Recovery and not profile.Recovery.IsTold then ServerNetworkProfile.Recovered.Fire(player) end
end :: TPlayerEvents.OnDataLoaded

DatabaseService.OnProfileChanged:Connect(function(player: Player, profile: TProfile.TProfile, old: TProfile.TProfile?)
	local isSame = old ~= nil
		and old.Gems == profile.Gems
		and old.Level == profile.Level
		and old.Xp == profile.Xp
		and old.Settings.IsAutoSkip == profile.Settings.IsAutoSkip
	if not isSame then send(player, profile) end
end)

-- Checks nothing: it only marks a notice as shown, and a client that lies about it only stops its own notice.
ClientNetworkProfile.RecoveryTold.On(function(player: Player)
	DatabaseService.Update(player, function(profile)
		local recovery = profile.Recovery
		if not recovery or recovery.IsTold then return false end
		recovery.IsTold = true
		return true
	end, { "Recovery" })
end)

return Ignis.Register(ProfileSyncService)
