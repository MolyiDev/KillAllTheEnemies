-- A purchase meant for a run that never got it (its server crashed before saving, the run was over by then, it was bought
-- on the game's own page) pays its worth in Gems here, in the lobby and the AFK world. Roblox never refunds a receipt no
-- server grants: it sends it again wherever its buyer joins next, and a match gives only what was asked for in its own
-- run (PurchasesService.RegisterForRun).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local PurchasesService = require(ServerScriptService.GlobalServer.Services.PurchasesService)
local RunProductsCore = require(ReplicatedStorage.GlobalShared.Core.RunProductsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkShop = NetworkMeta.Server.Shop

local UndeliveredService = {}

-- Paid by its listed price (a doubling by what it would have doubled, when that is more), at the rate everything else is
-- paid back at (ShopCore.RobuxToGems), not by the receipt's CurrencySpent: a regional price would pay less than the
-- screen asked for, and Studio and an ad spend nothing.
UndeliveredService.OnStart = function()
	for productId, product in RunProductsCore.ById do
		PurchasesService.Register(
			productId,
			function(player: Player, profile: TProfile.TProfile, _receiptId: string, isAd: boolean)
				local gems = ShopCore.RobuxToGems(product.Robux)
				local last = profile.LastMatch
				-- What the run's doubling would have paid, once a run: the product can be bought again from here.
				local owed = if last and not last.IsDoubled then last.Gems else 0
				-- A doubling pays what it would have doubled, up to where the next tier starts (the dearest however
				-- much a run made), when that is more than its price is worth.
				local doubleCap = RunProductsCore.DoubleCapOf(product.Name)
				if doubleCap then gems = math.max(gems, math.min(owed, doubleCap)) end
				-- WATCH AD's doubling cost nobody anything: no more than it would have doubled, or leaving as the ad
				-- ends would pay better than staying.
				if isAd then gems = math.min(gems, owed) end
				if last and string.match(product.Name, "^DoubleGems") then last.IsDoubled = true end
				profile.Gems += gems
				AnalyticsEventsService.SetSource(profile, EEconomySources.Undelivered, product.Name)

				return true,
					function()
						if gems > 0 then ServerNetworkShop.Undelivered.Fire(player, productId, gems) end
					end
			end
		)
	end
end

return Ignis.Register(UndeliveredService)
