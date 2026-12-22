-- The guns' paint (GunPaintCore, TProfile.Loadout.Paints): kept as its owner asks, and told to everybody (Loadout.Painted) while they
-- have the STYLE PASS or a trial of it. Kept paint stays in the save past a trial, undrawn until the pass is bought, as a worn look's
-- does (EquipmentService.CanStyle).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(script.Parent.DatabaseService)
local EquipmentService = require(script.Parent.EquipmentService)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local GunPaintCore = require(ReplicatedStorage.GlobalShared.Core.GunPaintCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkLoadout = NetworkMeta.Server.Loadout
local ClientNetworkLoadout = NetworkMeta.Client.Loadout

local GunPaintService = {}

-- What everybody last heard of each player's guns.
type TSent = { Guns: { number }, Bytes: { number }, Key: string }
local sent: { [Player]: TSent } = {}

local function broadcast(player: Player, profile: TProfile.TProfile)
	local gunIds: { number } = {}
	local bytes: { number } = {}
	local saved = profile.Loadout.Paints
	if saved and EquipmentService.CanStyle(player, profile) then
		for _, gun in DataCore.Weapons.Every do
			if not saved[gun.Name] then continue end
			local paints = GunPaintCore.Of(saved, gun)
			if ColorsCore.IsAllOwn(paints) then continue end
			table.insert(gunIds, gun.Id)
			ColorsCore.Pack(paints, bytes)
		end
	end
	local key = `{table.concat(gunIds, ",")}/{table.concat(bytes, ",")}`
	local last = sent[player]
	if last and last.Key == key then return end
	sent[player] = { Guns = gunIds, Bytes = bytes, Key = key }
	-- Nobody needs to hear that a player who never painted has not.
	if not last and #gunIds == 0 then return end
	ServerNetworkLoadout.Painted.FireAll(player, gunIds, bytes)
end

GunPaintService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	broadcast(player, profile)
	for other, last in sent do
		if other == player or other.Parent ~= Players or #last.Guns == 0 then continue end
		ServerNetworkLoadout.Painted.Fire(player, other, last.Guns, last.Bytes)
	end
end :: TPlayerEvents.OnDataLoaded

GunPaintService.OnPlayerDisconnected = function(player: Player)
	sent[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

DatabaseService.OnProfileChanged:Connect(function(player: Player, profile: TProfile.TProfile)
	if sent[player] then broadcast(player, profile) end
end)

ClientNetworkLoadout.Paint.On(function(player: Player, gunId: number, bytes: { number })
	local gun = DataCore.Weapons.ById[gunId]
	if not gun then return end
	local slots = #GunPaintCore.SlotsOf(gun)
	if slots == 0 or #bytes ~= slots * ColorsCore.PAINT_BYTES then return end
	local paints = ColorsCore.Unpack(bytes, 1, slots)
	local codes = GunPaintCore.Encode(paints)
	local held = DatabaseService.Get(player)
	if not held or (codes and not EquipmentService.CanStyle(player, held)) then return end

	DatabaseService.Update(player, function(profile)
		local loadout = profile.Loadout
		if not LoadoutCore.LevelOf(loadout.Owned, gun) then return false end
		if ColorsCore.SamePaints(GunPaintCore.Of(loadout.Paints, gun), paints) then return false end
		local saved = loadout.Paints or {}
		saved[gun.Name] = codes
		loadout.Paints = if next(saved) then saved else nil
		return true
	end)
end)

return Ignis.Register(GunPaintService)
