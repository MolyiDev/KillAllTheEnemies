-- The black market as a match hears of it (BlackMarketCore, PlanBlackMarket.md section 9): as each half hour turns,
-- every player is told the best weapon they do not own that hangs in a cocoon for it, a Legendary or a Mythic, and
-- their HUD toasts it. A run is often longer than a half hour: without this a player in one never sees a restock.
-- Nothing is sold here: the lair is the lobby's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local BlackMarketCore = require(ReplicatedStorage.GlobalShared.Core.BlackMarketCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local unsavedRun = require(ServerScriptService.Server.Utils.unsavedRun)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkBlackMarket = NetworkMeta.Server.BlackMarket

-- A second past the turn, so a clock a hair behind still reads the new half hour.
local TURN_MARGIN = 1

local BlackMarketService = {}

-- The rarest weapon of `window`'s stock `profile` does not own, if it is at least a Legendary.
local function bestFor(profile: TProfile.TProfile, window: number): TData.TGun?
	local best: TData.TGun? = nil
	for _, gun in BlackMarketCore.StockOf(profile, window) do
		local rarity = ERarities[gun.Rarity]
		if rarity < ERarities.Legendary or LoadoutCore.LevelOf(profile.Loadout.Owned, gun) then continue end
		if not best or rarity > ERarities[best.Rarity] then best = gun end
	end

	return best
end

BlackMarketService.OnStart = function()
	task.spawn(function()
		while true do
			task.wait(BlackMarketCore.SecondsLeft(Workspace:GetServerTimeNow()) + TURN_MARGIN)
			-- The tutorial tells nothing that is not its own (the user's, 2026-12-20).
			if not SwitchesCore.IsSystemOn(ESystems.BlackMarket) or unsavedRun.IsOn then continue end
			local window = BlackMarketCore.WindowAt(Workspace:GetServerTimeNow())
			for _, player in Players:GetPlayers() do
				local profile = DatabaseService.Get(player)
				local gun = if profile then bestFor(profile, window) else nil
				if gun then ServerNetworkBlackMarket.Stocked.Fire(player, gun.Id) end
			end
		end
	end)
end

return Ignis.Register(BlackMarketService)
