-- The shop's free trials (TrialsCore) in every place: begun from the lobby's offer card (Shop.Try), told to their
-- player (Shop.Trials) with the lobby's toast for each turned down (Shop.TrialDeclined), and their player drawn again as
-- one ends (STYLE PASS' paint), in a match too.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(script.Parent.AnalyticsEventsService)
local DatabaseService = require(script.Parent.DatabaseService)
local EquipmentService = require(script.Parent.EquipmentService)
local freeTrials = require(script.Parent.Parent.Utils.freeTrials)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local TrialsCore = require(ReplicatedStorage.GlobalShared.Core.TrialsCore)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkShop = NetworkMeta.Server.Shop
local ClientNetworkShop = NetworkMeta.Client.Shop

local IS_MATCH = game.PlaceId == EPlaceIds.Game
local STATE_ON, STATE_OVER, STATE_BOUGHT = 0, 1, 2

local TrialsService = {}

local offerIndex: { [string]: number } = {}
for index, offer in ShopCore.OFFERS do
	offerIndex[offer.Name] = index
end
-- The last Shop.Trials each player was sent, as one string, so a profile change that leaves them alone sends nothing.
local lastSent: { [Player]: string } = {}
-- A timed trial's end waited for, a player.
local endThreads: { [Player]: thread } = {}

-- Tells `player` their trials and which they may start, when either changed since the last time (or always,
-- `isForced`).
function TrialsService.Send(player: Player, isForced: boolean?)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	local now = os.time()
	local list, keys = {}, {}
	for name, trial in profile.Trials or {} do
		local index = offerIndex[name]
		if not index or not TrialsCore.SECONDS[name] then continue end
		local state = if trial.IsBought
			then STATE_BOUGHT
			elseif TrialsCore.IsOn(trial, now) then STATE_ON
			else STATE_OVER
		local entry = { Offer = index, State = state, EndsAt = trial.EndsAt, IsAsked = trial.IsAsked == true }
		table.insert(list, entry)
		table.insert(keys, `{index}:{state}:{entry.EndsAt}:{entry.IsAsked}`)
	end
	table.sort(keys)
	local open = {}
	for name in TrialsCore.SECONDS do
		local index = offerIndex[name]
		if index and TrialsCore.CanStart(profile, name) then table.insert(open, index) end
	end
	table.sort(open)
	local declined = {}
	for name in profile.TrialsDeclined or {} do
		local index = offerIndex[name]
		if index then table.insert(declined, index) end
	end
	table.sort(declined)

	local key = `{table.concat(keys, ",")}|{table.concat(open, ",")}|{table.concat(declined, ",")}`
	if not isForced and lastSent[player] == key then return end
	lastSent[player] = key
	ServerNetworkShop.Trials.Fire(player, list, open, declined)
end

-- The console's `trials end`: every trial of `player`'s that is on ends now, as its day would end it (its question then
-- comes in the lobby). Returns how many ended.
function TrialsService.EndAll(player: Player): number
	local count = 0
	local isEnded = DatabaseService.Update(player, function(draft)
		count = 0
		local trials = draft.Trials
		if not trials then return false end
		for name, trial in trials do
			if not TrialsCore.IsOn(trial, os.time()) then continue end
			freeTrials.End(draft, name, false)
			count += 1
		end
		return count > 0
	end)
	if isEnded then
		EquipmentService.Redraw(player)
		TrialsService.Send(player)
	end

	return count
end

-- The console's `trials clear`: what is on ends (TrialsService.EndAll), then every trial and every toast turned down is
-- forgotten, so each offer can be told of and tried again.
function TrialsService.Forget(player: Player)
	TrialsService.EndAll(player)
	DatabaseService.Update(player, function(draft)
		if not draft.Trials and not draft.TrialsDeclined then return false end
		draft.Trials = nil
		draft.TrialsDeclined = nil
		return true
	end)
	TrialsService.Send(player)
end

-- Waits for `player`'s timed trial to run out, then tells them and draws them without it (COLORS' paint).
local function awaitEnd(player: Player, profile: TProfile.TProfile)
	local thread = endThreads[player]
	if thread then task.cancel(thread) end
	endThreads[player] = nil

	local soonest = math.huge
	local now = os.time()
	for _, trial in profile.Trials or {} do
		if TrialsCore.IsOn(trial, now) then soonest = math.min(soonest, trial.EndsAt) end
	end
	if soonest == math.huge then return end
	endThreads[player] = task.delay(soonest - now + 1, function()
		endThreads[player] = nil
		if not player.Parent then return end
		EquipmentService.Redraw(player)
		TrialsService.Send(player)
		local current = DatabaseService.Get(player)
		if current then awaitEnd(player, current) end
	end)
end

TrialsService.OnDataLoaded = function(player: Player)
	TrialsService.Send(player, true)
	local profile = DatabaseService.Get(player)
	if profile then awaitEnd(player, profile) end
end :: TPlayerEvents.OnDataLoaded

TrialsService.OnPlayerDisconnected = function(player: Player)
	lastSent[player] = nil
	local thread = endThreads[player]
	if thread then task.cancel(thread) end
	endThreads[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

-- A trial begun, bought or ended in the save, or a first look to paint owned: told, and a trial's end waited for again.
DatabaseService.OnProfileChanged:Connect(function(player: Player, profile: TProfile.TProfile, old: TProfile.TProfile?)
	if lastSent[player] == nil then return end
	TrialsService.Send(player)
	if old and profile.Trials ~= old.Trials then awaitEnd(player, profile) end
end)

-- The offer card's TRY, confirmed: only in a lobby (a match's place has no shop), for an offer on sale that may start
-- (TrialsCore.CanStart: not owned, never tried, something of theirs to paint).
ClientNetworkShop.Try.On(function(player: Player, index: number)
	local offer = ShopCore.OFFERS[index]
	if IS_MATCH or not offer or not TrialsCore.SECONDS[offer.Name] or not ShopCore.IsOnSale(offer) then
		TrialsService.Send(player, true)
		return
	end
	local profile = DatabaseService.Get(player)
	if not profile or not TrialsCore.CanStart(profile, offer.Name) then
		TrialsService.Send(player, true)
		return
	end

	local isStarted = DatabaseService.Update(player, function(draft)
		return freeTrials.Begin(draft, offer.Name, os.time())
	end)
	if not isStarted then
		TrialsService.Send(player, true)
		return
	end
	AnalyticsEventsService.LogOffer(player, offer.Name, "Tried")
	ServerNetworkShop.TrialStarted.Fire(player, index)
	EquipmentService.Redraw(player)
	TrialsService.Send(player)
end)

-- An ended trial's question answered: only one that has ended and was not answered.
ClientNetworkShop.TrialAsked.On(function(player: Player, index: number)
	local offer = ShopCore.OFFERS[index]
	if not offer then return end
	DatabaseService.Update(player, function(draft)
		return freeTrials.Answer(draft, offer.Name)
	end)
	TrialsService.Send(player)
end)

-- The lobby's toast of a trial that may start, shut with its X: only an offer that has a trial.
ClientNetworkShop.TrialDeclined.On(function(player: Player, index: number)
	local offer = ShopCore.OFFERS[index]
	if not offer or not TrialsCore.SECONDS[offer.Name] then return end
	DatabaseService.Update(player, function(draft)
		return freeTrials.Decline(draft, offer.Name)
	end)
	TrialsService.Send(player)
end)

return Ignis.Register(TrialsService)
