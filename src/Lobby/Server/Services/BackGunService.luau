-- The gun each player wears on their back (TProfile.Loadout.Shown) to everybody (Loadout.Worn), as their profile loads
-- and when it changes, and everybody else's to a player who just loaded. Only the lobby wears it; every client draws it
-- (BackGunController). The lobby's weapons screen changes it (LoadoutService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkLoadout = NetworkMeta.Server.Loadout

local BackGunService = {}

-- Each loaded player's gun Id and the look it is held in as everybody last heard them, 0 for none: packed as
-- Id * LOOKS + look, so one number says whether either changed.
local LOOKS = 256
local sent: { [Player]: number } = {}

-- The gun `profile` wears, nil for none. A gun no longer owned, no longer in the data, disabled or switched off
-- (SwitchesCore) is not worn.
function BackGunService.ShownOf(profile: TProfile.TProfile): TData.TGun?
	local name = profile.Loadout.Shown
	local gun = if name then LoadoutCore.ByName[name] else nil
	if not gun or not gun.Enabled or not LoadoutCore.LevelOf(profile.Loadout.Owned, gun) then return nil end
	return if SwitchesCore.IsHeldOn("Weapons", gun.Name) then gun else nil
end

local function broadcast(player: Player, profile: TProfile.TProfile)
	local gun = BackGunService.ShownOf(profile)
	local gunId = if gun then gun.Id else 0
	local look = if gun then LoadoutCore.LookOf(profile.Loadout, gun) else 0
	local packed = gunId * LOOKS + look
	if sent[player] == packed then return end
	sent[player] = packed
	ServerNetworkLoadout.Worn.FireAll(player, gunId, look)
end

BackGunService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	-- Told even when it is none: a client sets the first word it hears for a player straight on (BackGunController), so
	-- every client must hear it before any change.
	broadcast(player, profile)
	for other, packed in sent do
		if other == player or other.Parent ~= Players then continue end
		ServerNetworkLoadout.Worn.Fire(player, other, packed // LOOKS, packed % LOOKS)
	end
end :: TPlayerEvents.OnDataLoaded

BackGunService.OnPlayerDisconnected = function(player: Player)
	sent[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

DatabaseService.OnProfileChanged:Connect(function(player: Player, profile: TProfile.TProfile)
	-- A write before the profile is announced is told by OnDataLoaded.
	if sent[player] == nil then return end
	broadcast(player, profile)
end)

SwitchesCore.ObserveHeld(function()
	for player in sent do
		local profile = DatabaseService.Get(player)
		if profile then broadcast(player, profile) end
	end
end)

return Ignis.Register(BackGunService)
