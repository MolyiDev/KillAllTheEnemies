-- The Mutation Lab in the lobby (PotionsCore): each player's lab told to their screen (Mutation.Sync), brewing potions
-- from two types of shards (Data/Shards), dissolving them back, putting them in and out of the slots, the slot and the
-- bag's slots sold for Gems, brews sold for Robux, the index's potion reveals marked as played, GOOBER's taught first
-- brew (PotionsCore.FIRST: its shards given once, its potion sure to be Epic), and the `potions` console command. The
-- shards are dropped and the potions drunk in the Game place (its MutationService). The rarity is rolled here and the
-- potion written in the same write that spends the shards and the brew.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local PurchasesService = require(ServerScriptService.GlobalServer.Services.PurchasesService)
local ShopService = require(ServerScriptService.GlobalServer.Services.ShopService)
local VisitsService = require(ServerScriptService.GlobalServer.Services.VisitsService)
local commandContext = require(ServerScriptService.GlobalServer.Utils.commandContext)
local commandSaves = require(ServerScriptService.GlobalServer.Utils.commandSaves)
local commandTargets = require(ServerScriptService.GlobalServer.Utils.commandTargets)
local prizes = require(ServerScriptService.GlobalServer.Utils.prizes)
local savedThings = require(ServerScriptService.GlobalServer.Utils.savedThings)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local DailyRewardsCore = require(ReplicatedStorage.Shared.Core.DailyRewardsCore)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkMutation = NetworkMeta.Server.Mutation
local ClientNetworkMutation = NetworkMeta.Client.Mutation
local args = Conch.args

local PERMISSION_DEV = "command.dev"
-- A second past midnight, so a clock a hair behind the server's still reads the new day.
local ROLLOVER_MARGIN = 1
local SLOT_KINDS = table.freeze({ Free = 1, Pass = 2, Gems = 3 })

local MutationService = {}

local random = Random.new()
local potionsByName: { [string]: TData.TPotion } = {}
for _, potion in DataCore.Potions.Every do
	potionsByName[potion.Name] = potion
end

-- Whether the lab brews and dissolves at all (SwitchesCore). Off, everything in it stays as it is.
local function isOpen(): boolean
	return SwitchesCore.IsSystemOn(ESystems.MutationLab)
end

-- The shards GOOBER's first brew takes, its types never met by whoever he gave them to.
local FIRST_RECIPE = DataCore.Potions.ById[PotionsCore.FIRST.Recipe]

local function send(player: Player, profile: TProfile.TProfile)
	local now = os.time()
	local isRestricted = ShopService.IsRandomRestricted(player)
	local perDay = PotionsCore.BrewsPerDay(profile, isRestricted)
	local mutation = profile.Mutation

	local discovered, energyIds, energyCounts = {}, {}, {}
	for _, shard in PotionsCore.SHARDS do
		-- Shards he gave stay known once they are spent.
		local isGiven = mutation ~= nil and mutation.Guide ~= nil and table.find(FIRST_RECIPE.Shards, shard.Id) ~= nil
		if isGiven or PotionsCore.IsShardMet(profile.Index, shard.Id) then table.insert(discovered, shard.Id) end
		local held = if mutation then mutation.Energy[shard.Name] or 0 else 0
		if held <= 0 then continue end
		table.insert(energyIds, shard.Id)
		table.insert(energyCounts, held)
	end

	local potionIds, recipes, rarities, matches = {}, {}, {}, {}
	local foundIds, foundCounts, foundNew = {}, {}, {}
	if mutation then
		for _, potion in mutation.Potions do
			local data = potionsByName[potion.Name]
			if not data then continue end
			table.insert(potionIds, potion.Id)
			table.insert(recipes, data.Id)
			table.insert(rarities, (ERarities :: any)[potion.Rarity] or ERarities.Common)
			table.insert(matches, potion.Matches)
		end
		-- By the data rather than the saved keys: a recipe taken out of the game is not on the wire.
		for _, data in DataCore.Potions.All do
			local found = mutation.Found[data.Name]
			if not found then continue end
			table.insert(foundIds, data.Id)
			table.insert(foundCounts, found.Brewed)
			table.insert(foundNew, found.IsNew == true)
		end
	end

	local slotKinds, slotsOpen = {}, {}
	for _, slot in PotionsCore.Slots(profile) do
		table.insert(slotKinds, SLOT_KINDS[slot.Kind])
		table.insert(slotsOpen, slot.IsOpen)
	end

	local brewsLeft = PotionsCore.BrewsLeft(mutation, DailyRewardsCore.Today(now), perDay)
	local canGuide = isOpen() and SwitchesCore.IsOn("Potions", FIRST_RECIPE.Name)

	ServerNetworkMutation.Sync.Fire(player, {
		Discovered = discovered,
		EnergyIds = energyIds,
		EnergyCounts = energyCounts,
		PotionIds = potionIds,
		PotionRecipes = recipes,
		PotionRarities = rarities,
		PotionMatches = matches,
		Equipped = if mutation then table.clone(mutation.Equipped) else {},
		BagSlots = if mutation then mutation.BagSlots or 0 else 0,
		SlotKinds = slotKinds,
		SlotsOpen = slotsOpen,
		BrewsLeft = brewsLeft,
		BrewsPerDay = perDay,
		SecondsLeft = DailyRewardsCore.SecondsLeft(now),
		Luck = ShopCore.Luck(profile, isRestricted),
		FoundIds = foundIds,
		FoundCounts = foundCounts,
		FoundNew = foundNew,
		Guide = if canGuide then PotionsCore.GuideOf(mutation, brewsLeft) else PotionsCore.EGuide.None,
	})
end

-- At every UTC midnight the brews come back, so everybody is told.
local function rollOver()
	for _, player in Players:GetPlayers() do
		local profile = DatabaseService.Get(player)
		if profile then send(player, profile) end
	end

	task.delay(DailyRewardsCore.SecondsLeft(os.time()) + ROLLOVER_MARGIN, rollOver)
end

-- Brews `recipe` into `mutation`: spends both types' shards and a brew (the day's free ones first, then a bought one),
-- rolls the rarity (GOOBER's first brew has its own, PotionsCore.FIRST), and returns the new potion's Id, or 0 when the
-- shards, the brew or the bag's room are not there.
local function brew(mutation: TProfile.TMutation, recipe: TData.TPotion, today: number, perDay: number, luck: number)
	if PotionsCore.BrewsLeft(mutation, today, perDay) <= 0 then return 0 end
	if PotionsCore.BagRoom(mutation.BagSlots or 0, #mutation.Potions) <= 0 then return 0 end
	for _, shardId in recipe.Shards do
		local shard = DataCore.Shards.ById[shardId]
		if (mutation.Energy[shard.Name] or 0) < shard.Cost then return 0 end
	end

	local isTaught = mutation.Guide ~= nil and recipe == FIRST_RECIPE and PotionsCore.HasNeverBrewed(mutation)
	local held: { [string]: number? } = mutation.Energy
	for _, shardId in recipe.Shards do
		local shard = DataCore.Shards.ById[shardId]
		local left = mutation.Energy[shard.Name] - shard.Cost
		held[shard.Name] = if left > 0 then left else nil
	end

	if PotionsCore.FreeBrewsLeft(mutation, today, perDay) > 0 then
		if mutation.BrewDay ~= today then
			mutation.BrewDay = today
			mutation.BrewsUsed = 0
		end
		mutation.BrewsUsed += 1
	else
		local bought = (mutation.BrewsBought or 0) - 1
		mutation.BrewsBought = if bought > 0 then bought else nil
	end

	local rarity = if isTaught then PotionsCore.FIRST.Rarity else PotionsCore.RollRarity(random:NextNumber(), luck)
	return savedThings.AddPotion(mutation, recipe, rarity)
end

local function holds(mutation: TProfile.TMutation, potionId: number): boolean
	for _, potion in mutation.Potions do
		if potion.Id == potionId then return true end
	end

	return false
end

-- Takes the potion `potionId` out of `mutation` (`profile`'s) and gives back its share of shards. False when it is not
-- held, or is in a slot.
local function dissolve(profile: TProfile.TProfile, mutation: TProfile.TMutation, potionId: number): boolean
	if table.find(mutation.Equipped, potionId) then return false end
	local index = 0
	for at, potion in mutation.Potions do
		if potion.Id ~= potionId then continue end
		index = at
		break
	end
	if index == 0 then return false end

	local potion = table.remove(mutation.Potions, index) :: TProfile.TPotion
	local recipe = potionsByName[potion.Name]
	local rarity = (ERarities :: any)[potion.Rarity] :: number?
	if not recipe or not rarity then return true end
	for at, amount in PotionsCore.Refund(recipe, rarity) do
		if amount <= 0 then continue end
		local shard = DataCore.Shards.ById[recipe.Shards[at]]
		ShardsCore.Give(mutation.Energy, shard, amount, ShopCore.MaxShards(profile, shard))
	end
	return true
end

-- The types of shards a command names: every one for "all" (or none named), else the one whose EShardsIds key it is
-- in lower case.
local function shardsNamed(target: string?): { TData.TShard }
	if not target or target == "all" then return PotionsCore.SHARDS end
	for key, id in EShardsIds :: { [string]: number } do
		if string.lower(key) ~= target then continue end
		local shard = DataCore.Shards.ById[id]
		return if shard then { shard } else {}
	end

	return {}
end

-- The recipes a command names: every one for "all", else the one whose EPotionsIds key it is in lower case.
local function recipesNamed(target: string): { TData.TPotion }
	if target == "all" then return DataCore.Potions.All end
	for key, id in EPotionsIds :: { [string]: number } do
		if string.lower(key) ~= target then continue end
		local recipe = DataCore.Potions.ById[id]
		return if recipe then { recipe } else {}
	end

	return {}
end

-- A rarity a command names (an ERarities key in lower case), or nil for "random" or none named.
local function rarityNamed(target: string?): number?
	for key, rarity in ERarities :: { [string]: number } do
		if string.lower(key) == target then return rarity end
	end

	return nil
end

-- The most of one recipe `potions give` hands over at once.
local MAX_GIVEN_POTIONS = 100

local function registerPotions()
	Conch.register("potions", {
		permissions = { PERMISSION_DEV },
		description = "Test the Mutation Lab: give shards, potions, today's brews or the Gems slot, or empty it.",
		arguments = function()
			return args.overload({
				{
					description = "Give shards of every type, or of one",
					arguments = {
						args.literal("shards"),
						CommandTypes.amount("amount", "How many of each type."),
						args.optional(CommandTypes.shardOrAll("type", "The type of shards, or all (default all).")),
						CommandTypes.whoOrYou(),
					},
				},
				{
					description = "Give potions as if brewed (each recipe counts as found)",
					arguments = {
						args.literal("give"),
						CommandTypes.potionOrAll("recipe", "The potion, or all."),
						args.optional(CommandTypes.rarityOrRandom("rarity", "Its rarity, or random (default random).")),
						args.optional(CommandTypes.count("count", "How many of each (default 1).")),
						CommandTypes.whoOrYou(),
					},
				},
				{
					description = "Give back today's brews",
					arguments = { args.literal("brews") },
				},
				{
					description = "Open the slot sold for Gems, or close it again, without paying",
					arguments = { args.literal("slot") },
				},
				{
					description = "Empty the lab: no shards, potions, found recipes or bought slot",
					arguments = { args.literal("clear") },
				},
			})
		end,
		-- The overloads' arguments after the action, by position: shards (amount, type, who), give (recipe, rarity, count,
		-- who). Only those two reach anybody else: the rest change your own lab.
		callback = function(action: string, first: any?, second: any?, third: any?, fourth: any?)
			local who = if action == "shards" then third elseif action == "give" then fourth else nil
			local summary = "the lab is empty"
			local written = commandSaves.Write(who, function(profile, player)
				if action == "clear" then
					profile.Mutation = nil
					return nil
				end
				local mutation = profile.Mutation or PotionsCore.Empty()
				profile.Mutation = mutation
				if action == "shards" then
					local amount = math.max(math.floor(first or 0), 0)
					local types = shardsNamed(second)
					local given = savedThings.AddShards(profile, types, amount)
					summary = if #types == 1
						then `{commandContext.Count(given, `{types[1].Name} shard`)} given`
						else `{commandContext.Count(given, "shard")} given in all`
					if given < amount * #types then
						summary ..= ", the rest over the cap"
					end
				elseif action == "give" then
					local recipes = recipesNamed(first or "")
					local rarity = rarityNamed(second)
					local count = math.clamp(math.floor(third or 1), 1, MAX_GIVEN_POTIONS)
					local luck = ShopCore.Luck(profile, ShopService.IsRandomRestricted(player))
					local given = 0
					for _, recipe in recipes do
						for _ = 1, count do
							local roll = rarity or PotionsCore.RollRarity(random:NextNumber(), luck)
							if savedThings.AddPotion(mutation, recipe, roll) == 0 then break end
							given += 1
						end
					end
					local what = if #recipes == 1 then `{recipes[1].Name} potion` else "potion"
					summary = `{commandContext.Count(given, what)} given`
					if given < #recipes * count then
						summary ..= ", the rest over the bag's room"
					end
				elseif action == "brews" then
					mutation.BrewsUsed = 0
					summary = "today's brews are back"
				elseif action == "slot" then
					mutation.HasGemSlot = not mutation.HasGemSlot
					-- A potion in the slot just closed comes out of it.
					local slots = PotionsCore.SlotCount(profile)
					while #mutation.Equipped > slots do
						table.remove(mutation.Equipped)
					end
					summary = if mutation.HasGemSlot then "the Gems slot is open" else "the Gems slot is closed"
				end
				return nil
			end)
			if #written == 0 then return end
			commandContext.Log("normal", `For {commandTargets.Names(written)}: {summary}.`)
		end,
	})
end

MutationService.OnStart = function()
	registerPotions()
	task.delay(DailyRewardsCore.SecondsLeft(os.time()) + ROLLOVER_MARGIN, rollOver)

	-- Each product sells its count of brews (one not created yet is 0, which Register skips).
	for count, productId in PotionsCore.BREW_PRODUCTS do
		PurchasesService.Register(productId, function(player: Player, profile: TProfile.TProfile)
			-- As Gems where paid random items are restricted, where none is offered.
			local isRestricted = ShopService.IsRandomRestricted(player)
			prizes.Grant(profile, { { Kind = "Brews", Amount = count } }, { IsRandomRestricted = isRestricted })
			AnalyticsEventsService.SetSource(profile, EEconomySources.Robux, "Brews")
			return true
		end)
	end
end

MutationService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if profile then send(player, profile) end
end :: TPlayerEvents.OnDataLoaded

-- A brew, a slot, a pass bought or a match's shards written changes what the screen shows.
DatabaseService.OnProfileChanged:Connect(send)

-- Needs no character: the lab is a menu. Every Brew is answered with a Brewed, a refused one too, so the screen
-- waiting on it always settles; it follows the Sync of the same write, in the same frame. A batch brews one at a time
-- and stops at the first the shards or the brews cannot pay for.
ClientNetworkMutation.Brew.On(function(player: Player, first: number, second: number, count: number)
	local recipe = PotionsCore.RecipeOf(first, second)
	local made: { number } = {}
	if recipe and count > 0 and isOpen() and SwitchesCore.IsOn("Potions", recipe.Name) then
		local today = DailyRewardsCore.Today(os.time())
		local isRestricted = ShopService.IsRandomRestricted(player)
		DatabaseService.Update(player, function(profile)
			local mutation = profile.Mutation
			if not mutation then return false end
			local perDay = PotionsCore.BrewsPerDay(profile, isRestricted)
			local luck = ShopCore.Luck(profile, isRestricted)
			for _ = 1, math.min(count, PotionsCore.MAX_BATCH) do
				local potionId = brew(mutation, recipe, today, perDay, luck)
				if potionId == 0 then break end
				table.insert(made, potionId)
			end
			AnalyticsEventsService.SetSource(profile, EEconomySources.Brew, recipe.Name)
			return #made > 0
		end)
	end

	if recipe and #made > 0 then VisitsService.Note(player, `Brewed {#made} {recipe.Name}`) end
	ServerNetworkMutation.Brewed.Fire(player, made)
end)

-- Answered with a Dissolved, a refused one too, after the Sync of the same write.
ClientNetworkMutation.Dissolve.On(function(player: Player, potionIds: { number })
	local gone: { number } = {}
	DatabaseService.Update(player, function(profile)
		local mutation = profile.Mutation
		if not mutation or not isOpen() then return false end
		for _, potionId in potionIds do
			if dissolve(profile, mutation, potionId) then table.insert(gone, potionId) end
		end
		AnalyticsEventsService.SetSource(profile, EEconomySources.Dissolve)
		return #gone > 0
	end)

	ServerNetworkMutation.Dissolved.Fire(player, gone)
end)

-- GOOBER's first brew: its shards on `isOver` false, once a player and only before a first potion; true ends it for good.
ClientNetworkMutation.Guide.On(function(player: Player, isOver: boolean)
	local isDone = DatabaseService.Update(player, function(profile)
		local mutation = profile.Mutation or PotionsCore.Empty()
		if isOver then
			if mutation.Guide == "Done" then return false end
			mutation.Guide = "Done"
			profile.Mutation = mutation
			return true
		end

		if not isOpen() or mutation.Guide or not PotionsCore.HasNeverBrewed(mutation) then return false end
		mutation.Guide = "Given"
		profile.Mutation = mutation
		for _, shardId in FIRST_RECIPE.Shards do
			local shard = DataCore.Shards.ById[shardId]
			savedThings.AddShards(profile, { shard }, shard.Cost)
		end
		AnalyticsEventsService.SetSource(profile, EEconomySources.BrewGuide)
		return true
	end)
	if not isDone then return end

	local profile = DatabaseService.Get(player)
	local hasBrewed = profile ~= nil and not PotionsCore.HasNeverBrewed(profile.Mutation)
	VisitsService.Note(
		player,
		if not isOver
			then "First brew: GOOBER gives the shards"
			elseif hasBrewed then "First brew: done"
			else "First brew: skipped"
	)
end)

ClientNetworkMutation.Equip.On(function(player: Player, potionId: number)
	local isDone = DatabaseService.Update(player, function(profile)
		local mutation = profile.Mutation
		if not mutation or not holds(mutation, potionId) then return false end
		if table.find(mutation.Equipped, potionId) then return false end
		if #mutation.Equipped >= PotionsCore.SlotCount(profile) then return false end
		table.insert(mutation.Equipped, potionId)
		return true
	end)

	-- A refused request is answered too, so the screen drops what it guessed.
	local profile = DatabaseService.Get(player)
	if not isDone and profile then send(player, profile) end
	if isDone then VisitsService.NoteOnce(player, "Equipped a potion") end
end)

ClientNetworkMutation.Unequip.On(function(player: Player, potionId: number)
	local isDone = DatabaseService.Update(player, function(profile)
		local mutation = profile.Mutation
		local index = if mutation then table.find(mutation.Equipped, potionId) else nil
		if not mutation or not index then return false end
		table.remove(mutation.Equipped, index)
		return true
	end)

	local profile = DatabaseService.Get(player)
	if not isDone and profile then send(player, profile) end
end)

ClientNetworkMutation.BuySlot.On(function(player: Player)
	local isBought = DatabaseService.Update(player, function(profile)
		local mutation = profile.Mutation or PotionsCore.Empty()
		if not isOpen() or mutation.HasGemSlot or profile.Gems < PotionsCore.GEM_SLOT_PRICE then return false end
		profile.Gems -= PotionsCore.GEM_SLOT_PRICE
		AnalyticsEventsService.SetSource(profile, EEconomySources.PotionSlot)
		mutation.HasGemSlot = true
		profile.Mutation = mutation
		return true
	end)

	local profile = DatabaseService.Get(player)
	if not isBought and profile then send(player, profile) end
end)

-- The bag's next slot, at its price.
ClientNetworkMutation.BuyBagSlot.On(function(player: Player)
	local isBought = DatabaseService.Update(player, function(profile)
		local mutation = profile.Mutation or PotionsCore.Empty()
		local bought = mutation.BagSlots or 0
		local price = PotionsCore.BagSlotPrice(bought)
		if not isOpen() or not price or profile.Gems < price then return false end
		profile.Gems -= price
		AnalyticsEventsService.SetSource(profile, EEconomySources.PotionBag)
		mutation.BagSlots = bought + 1
		profile.Mutation = mutation
		return true
	end)

	local profile = DatabaseService.Get(player)
	if not isBought and profile then send(player, profile) end
end)

-- Only flags the profile already holds are cleared, so a made-up id changes nothing. The screen has already shown the
-- reveal, so the Sync this sends changes nothing on it.
ClientNetworkMutation.Seen.On(function(player: Player, recipeIds: { number })
	DatabaseService.Update(player, function(profile)
		local mutation = profile.Mutation
		if not mutation then return false end
		local hasChanged = false
		for _, recipeId in recipeIds do
			local data = DataCore.Potions.ById[recipeId]
			local found = if data then mutation.Found[data.Name] else nil
			if not found or not found.IsNew then continue end
			found.IsNew = nil
			hasChanged = true
		end
		return hasChanged
	end)
end)

return Ignis.Register(MutationService)
