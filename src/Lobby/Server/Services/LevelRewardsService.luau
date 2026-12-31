-- The level rewards (LevelRewardsCore): where each player's two rows stand, told to their screen (LevelRewards.State),
-- and claiming them. A claim pays every reward from the row's last claimed level up to the one asked, never past the
-- player's level; the premium row needs its pass.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local ShopService = require(ServerScriptService.GlobalServer.Services.ShopService)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local LevelRewardsCore = require(ReplicatedStorage.Shared.Core.LevelRewardsCore)
local prizes = require(ServerScriptService.GlobalServer.Utils.prizes)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkLevelRewards = NetworkMeta.Server.LevelRewards
local ClientNetworkLevelRewards = NetworkMeta.Client.LevelRewards

-- The Claim's row byte.
local ROW_BOTH = 0
local ROW_FREE = 1
local ROW_PREMIUM = 2

local LevelRewardsService = {}

-- The last State each player was sent, so a profile change that does not touch it sends nothing.
local lastState: { [Player]: string } = {}

local function send(player: Player, profile: TProfile.TProfile, isForced: boolean?)
	local free, premium = LevelRewardsCore.ClaimedOf(profile)
	local hasPremium = LevelRewardsCore.HasPremium(profile)
	local isRestricted = ShopService.IsRandomRestricted(player)
	local key = `{free}|{premium}|{hasPremium}|{isRestricted}`
	if not isForced and lastState[player] == key then return end
	lastState[player] = key
	ServerNetworkLevelRewards.State.Fire(player, free, premium, hasPremium, isRestricted)
end

-- Pays `row` from level `from` to `to` into the profile; returns the Gems it paid and whether it opened an outfit slot.
-- Its spins and brews are what the row says (the premium row already pays Gems in their place where they are restricted).
local function pay(
	profile: TProfile.TProfile,
	row: LevelRewardsCore.TRow,
	from: number,
	to: number,
	isRestricted: boolean
): (number, boolean)
	if from > to then return 0, false end
	-- What the premium row gives was paid for.
	local paid =
		prizes.Grant(profile, LevelRewardsCore.PrizesOf(row, from, to, isRestricted), { IsPaid = row == "Premium" })
	return paid.Gems, PrizesCore.AmountOf(paid.Prizes, "OutfitSlots") > 0
end

LevelRewardsService.OnDataLoaded = function(player: Player)
	if DatabaseService.Update(player, LevelRewardsCore.Settle) then EquipmentService.SyncLooks(player) end
	local profile = DatabaseService.Get(player)
	if profile then send(player, profile, true) end
end :: TPlayerEvents.OnDataLoaded

LevelRewardsService.OnPlayerDisconnected = function(player: Player)
	lastState[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

-- A level gained, a pass bought or a claim made changes what the screen shows; so does PolicyService's answer, which
-- fires this too (ShopService).
DatabaseService.OnProfileChanged:Connect(send)

-- The claim needs no character: the rewards are the player's own, claimed from the menu. What is claimable is worked
-- out again inside the write, on the profile as it is then.
ClientNetworkLevelRewards.Claim.On(function(player: Player, row: number, level: number)
	if row ~= ROW_BOTH and row ~= ROW_FREE and row ~= ROW_PREMIUM then return end
	-- A claim as they join (the premium row's levels already passed) is not paid in Gems only for beating the policy.
	ShopService.AwaitPolicy(player)
	local isRestricted = ShopService.IsRandomRestricted(player)
	local freeFrom, freeTo, premiumFrom, premiumTo, gems = 0, 0, 0, 0, 0
	local hasNewSlot = false
	local isOn = SwitchesCore.IsSystemOn(ESystems.LevelRewards)
	local hasClaimed = isOn
		and DatabaseService.Update(player, function(profile)
			local free, premium = LevelRewardsCore.ClaimedOf(profile)
			local upTo = if row == ROW_BOTH then profile.Level else math.min(level, profile.Level)
			local newFree, newPremium = free, premium
			if row ~= ROW_PREMIUM then newFree = math.max(free, upTo) end
			if row ~= ROW_FREE and LevelRewardsCore.HasPremium(profile) then newPremium = math.max(premium, upTo) end
			if newFree == free and newPremium == premium then return false end

			local freeGems, isFreeSlot = pay(profile, "Free", free + 1, newFree, isRestricted)
			local premiumGems, isPremiumSlot = pay(profile, "Premium", premium + 1, newPremium, isRestricted)
			gems = freeGems + premiumGems
			hasNewSlot = isFreeSlot or isPremiumSlot
			AnalyticsEventsService.SetSource(profile, EEconomySources.LevelReward)
			profile.LevelRewards = { Free = newFree, Premium = newPremium }
			freeFrom, freeTo, premiumFrom, premiumTo = free + 1, newFree, premium + 1, newPremium
			return true
		end)

	-- The write sent the new State (OnProfileChanged); a refused one sends the State as it stands, so the screen waiting
	-- on an answer is put right.
	if not hasClaimed then
		local profile = DatabaseService.Get(player)
		if profile then send(player, profile, true) end
	end
	if hasNewSlot then EquipmentService.SyncLooks(player) end
	ServerNetworkLevelRewards.Claimed.Fire(player, freeFrom, freeTo, premiumFrom, premiumTo, gems)
end)

return Ignis.Register(LevelRewardsService)
