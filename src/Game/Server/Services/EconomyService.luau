-- The two currencies (GDD 8): Gold for the run, in memory and gone when it ends; Gems in the profile.
-- A leaf on purpose: whoever decides a reward calls Add, and nothing in here knows why it was earned.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(ServerScriptService.GlobalServer.Network)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local passives = require(script.Parent.Parent.Utils.passives)
local unsavedRun = require(script.Parent.Parent.Utils.unsavedRun)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkEconomy = Network.Server.Economy
local ServerNetworkResults = NetworkMeta.Server.Results

local EconomyService = {}

local gold: { [Player]: number } = {}
-- All the Gold each player has been paid this run, spent or not.
local runGold: { [Player]: number } = {}
-- The Gems each player's play has earned this run, the 2x pass included.
local runGems: { [Player]: number } = {}
-- What the run's difficulty multiplies them by.
local difficultyScale = 1
-- The part of a Gem each player's last pay was rounded down by, added to their next: a treasure spills them one at a
-- time, and 1 Gem at x1.5 paid 1 every time.
local gemsLeftOver: { [Player]: number } = {}
-- Each player's Roblox friends in this server, both ways round: each one adds ShopCore.FRIEND_GEMS to the other's Gems.
local friendsHere: { [Player]: { [Player]: boolean } } = {}
-- The part of runGems those friends added, not rounded.
local friendGems: { [Player]: number } = {}

local function sendGold(player: Player)
	ServerNetworkEconomy.Gold.Fire(player, gold[player] or 0)
end

function EconomyService.GetGold(player: Player): number
	return gold[player] or 0
end

function EconomyService.GetRunGold(player: Player): number
	return runGold[player] or 0
end

-- `source` (EEconomySources) says where it came from and `item` which of them, for the analytics.
function EconomyService.AddGold(player: Player, amount: number, source: string, item: string?)
	if amount <= 0 or not player.Parent then return end
	local added = math.floor(amount)
	local balance = (gold[player] or 0) + added
	gold[player] = balance
	runGold[player] = (runGold[player] or 0) + added
	sendGold(player)
	if not unsavedRun.IsOn then AnalyticsEventsService.LogGold(player, added, balance, source, item) end
end

-- Takes `amount` if he has it. The one way Gold is spent, so a cost is checked and paid in a single step.
-- `source` and `item` are what it buys (AddGold's).
function EconomyService.TrySpendGold(player: Player, amount: number, source: string, item: string?): boolean
	local balance = gold[player] or 0
	if amount < 0 or balance < amount then return false end
	gold[player] = balance - amount
	sendGold(player)
	if not unsavedRun.IsOn then AnalyticsEventsService.LogGold(player, -amount, balance - amount, source, item) end
	return true
end

-- The whole Gems friends have added to `player`'s run, for the panel it ends on.
local function sendFriendGems(player: Player)
	ServerNetworkResults.FriendGems.Fire(player, math.floor((friendGems[player] or 0) + 0.5))
end

local function countFriends(player: Player): number
	local friends = friendsHere[player]
	if not friends then return 0 end
	local count = 0
	for _ in friends do
		count += 1
	end

	return count
end

-- The run's difficulty: every Gem its play pays is worth as many as its card in the lobby says (PRIZES x3), the same
-- shares a mission's own prize is paid by. An unknown one pays as Normal.
function EconomyService.SetDifficulty(difficulty: string)
	difficultyScale = MissionsCore.PRIZE_SCALES[table.find(MapsCore.DIFFICULTIES, difficulty) or 1] or 1
end

-- Gems from playing (a cleared round, a boss), and returns what was paid. The run's difficulty, the Double Gems and VIP
-- passes, the Gems passive and friends in the run scale these and only these: packs and bundles grant their advertised
-- amount (GDD 19). `source` is AddGold's.
function EconomyService.AddGameplayGems(player: Player, amount: number, source: string): number
	if amount <= 0 or unsavedRun.IsOn then return 0 end
	local friendBoost = countFriends(player) * ShopCore.FRIEND_GEMS
	local boost = 1 + passives.Get(player, "Gems") + friendBoost
	local granted, left, scale = 0, 0, 1
	local isGranted = DatabaseService.Update(player, function(profile)
		scale = difficultyScale * ShopCore.RunGemsScale(profile)
		local earned = amount * scale * boost + (gemsLeftOver[player] or 0)
		granted = math.floor(earned + 1e-6)
		left = math.max(earned - granted, 0)
		profile.Gems += granted
		AnalyticsEventsService.SetSource(profile, source)
		return true
	end, {})
	if not isGranted then return 0 end

	gemsLeftOver[player] = left
	runGems[player] = (runGems[player] or 0) + granted
	if friendBoost > 0 then
		friendGems[player] = (friendGems[player] or 0) + amount * scale * friendBoost
		sendFriendGems(player)
	end
	return granted
end

function EconomyService.GetRunGems(player: Player): number
	return runGems[player] or 0
end

-- `player`'s friends in this server, as far as Roblox has answered.
function EconomyService.FriendsHere(player: Player): { [Player]: boolean }
	return friendsHere[player] or {}
end

-- A new run: everyone back to zero Gold, and nothing earned yet.
function EconomyService.ResetRun()
	table.clear(runGems)
	table.clear(runGold)
	table.clear(gemsLeftOver)
	for player in friendGems do
		friendGems[player] = nil
		sendFriendGems(player)
	end
	for player in gold do
		gold[player] = 0
		sendGold(player)
	end
end

-- One web call a pair, made by whoever came second. An answer that comes back after either of them left is dropped.
local function findFriendship(player: Player, other: Player)
	local ok, isFriend = pcall(player.IsFriendsWithAsync, player, other.UserId)
	if not ok or not isFriend then return end
	local mine = friendsHere[player]
	local theirs = friendsHere[other]
	if not mine or not theirs then return end
	mine[other] = true
	theirs[player] = true
end

EconomyService.OnPlayerConnected = function(player: Player)
	gold[player] = 0
	sendGold(player)

	friendsHere[player] = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and friendsHere[other] then task.spawn(findFriendship, player, other) end
	end
end :: TPlayerEvents.OnPlayerConnected

EconomyService.OnPlayerDisconnected = function(player: Player)
	gold[player] = nil
	runGold[player] = nil
	runGems[player] = nil
	gemsLeftOver[player] = nil
	friendGems[player] = nil
	local friends = friendsHere[player]
	friendsHere[player] = nil
	if not friends then return end
	for other in friends do
		local theirs = friendsHere[other]
		if theirs then theirs[player] = nil end
	end
end :: TPlayerEvents.OnPlayerDisconnected

return Ignis.Register(EconomyService)
