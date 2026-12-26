-- The console's commands on what players keep, in both places: `gift` and `take` (Gems, levels, shards, potions,
-- weapons, gold skins, classes, gear, cosmetics, emotes, titles, missions, orders, achievements and the store's offers),
-- `level`, `playas`, `resetdata`, `savebackup` and `savehealth` for a save repaired as it loaded (DatabaseService), and
-- `visits` for what somebody did the last times they played.
-- What is given or taken is in the save at once; a run already going keeps the weapons it was dealt, but takes their
-- levels at once, and a class played or levelled here.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local AbilityService = require(script.Parent.AbilityService)
local AchievementsService = require(script.Parent.AchievementsService)
local AnalyticsEventsService = require(script.Parent.AnalyticsEventsService)
local DatabaseService = require(script.Parent.DatabaseService)
local EquipmentService = require(script.Parent.EquipmentService)
local GlobalCommandsService = require(script.Parent.GlobalCommandsService)
local LeaderboardService = require(script.Parent.LeaderboardService)
local ShopService = require(script.Parent.ShopService)
local commandContext = require(ServerScriptService.GlobalServer.Utils.commandContext)
local commandSaves = require(ServerScriptService.GlobalServer.Utils.commandSaves)
local commandTargets = require(ServerScriptService.GlobalServer.Utils.commandTargets)
local savedThings = require(ServerScriptService.GlobalServer.Utils.savedThings)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local VisitsCore = require(ReplicatedStorage.GlobalShared.Core.VisitsCore)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local args = Conch.args

local SaveCommandsService = {}

-- (player) after their guns or classes changed here: the lobby sends its screens again (its CommandsService), a match
-- reads its weapons' levels again.
SaveCommandsService.OnChanged = Signal.new()
-- (player) after what opens their missions changed here: the lobby sends its mission map again.
SaveCommandsService.OnMissionsChanged = Signal.new()

local PERMISSION_DEV = "command.dev"
local MAX_POTIONS = 100
-- How many arguments a thing takes before who it is for, where it is not one: given, and taken.
local GIVE_PLACES =
	table.freeze({ potion = 3, shards = 2, order = 2, mission = 2, goldskins = 0, everything = 0 }) :: { [string]: number }
local TAKE_PLACES = table.freeze({ potion = 3, shards = 2, order = 2, goldskins = 0 }) :: { [string]: number }
-- What is done with a thing that is not simply given: "Finished 3 orders for you."
local DONE_WORDS = table.freeze({ order = "Finished", mission = "Opened" }) :: { [string]: string }

-- How one thing is given to `player` or taken from them, handed what was typed after its name. Returns how much
-- changed, what it was ("every weapon", "Pistol", "3 orders") and, when nothing did for a reason of its own, the
-- reason.
type TDo = (player: Player, ...any) -> (number, string, string?)

local random = Random.new()

-- What a command's things are called: the one's name, or every `what`.
local function wordsFor(list: { any }, what: string): string
	return if #list == 1 then list[1].Name else `every {what}`
end

-- One write to `player`'s save; `mutate` answers how much changed, and for nothing there is no write.
local function write(player: Player, mutate: (profile: TProfile.TProfile) -> number): number
	local changed = 0
	commandSaves.WriteTo(player, function(profile)
		changed = mutate(profile)
		return changed > 0
	end)

	return changed
end

-- Guns or classes: those `find` has for the word changed in one write, and the lobby's screens told after it.
local function inKit<T>(
	find: (word: string) -> { T },
	what: string,
	change: (profile: TProfile.TProfile, list: { T }) -> number
): TDo
	return function(player: Player, word: string)
		local list = find(word)
		local changed = write(player, function(profile)
			return change(profile, list)
		end)
		if changed > 0 then SaveCommandsService.OnChanged:Fire(player) end

		return changed, wordsFor(list, what)
	end
end

-- Equipment or cosmetics: EquipmentService changes them one at a time. `isOne`: it is the only one given.
local function inLocker(
	ids: any,
	collection: any,
	what: string,
	change: (player: Player, item: any, isOne: boolean) -> boolean
): TDo
	return function(player: Player, word: string)
		local list = savedThings.Named(ids, collection, word)
		local changed = 0
		for _, item in list do
			if change(player, item, #list == 1) then
				changed += 1
			end
		end

		return changed, wordsFor(list, what)
	end
end

local function boardsOf(word: string): { OrdersCore.TBoardKind }
	local boards = {}
	for _, kind in OrdersCore.BOARDS do
		if word == savedThings.ALL or string.lower(kind) == word then table.insert(boards, kind) end
	end

	return boards
end

-- A rarity by its word, its key as a save holds it too; nil for any (or a brew's roll).
local function rarityOf(word: string): (number?, string?)
	for rarity, name in PotionsCore.RARITY_NAMES do
		if string.lower(name) == word then return rarity, name end
	end

	return nil, nil
end

local function offerOf(word: string): ShopCore.TOffer?
	for _, offer in ShopCore.OFFERS do
		if string.lower(offer.Name) == word then return offer end
	end

	return nil
end

-- An achievement by its word (its Name, lowercased), or every one.
local function achievementsOf(word: string): { AchievementsCore.TAchievement }
	local found = {}
	for _, entry in AchievementsCore.LIST do
		if word == savedThings.ALL or string.lower(entry.Name) == word then table.insert(found, entry) end
	end

	return found
end

local function achievementWords(entries: { AchievementsCore.TAchievement }, count: number): string
	return if #entries == 1 then `"{entries[1].Title}"` else commandContext.Count(count, "achievement")
end

-- The missions of the game a word names (their Name, lowercased), or every one, in the story's order.
local function missionsOf(word: string): { TData.TMission }
	local found = {}
	for _, mission in MissionsCore.STORY do
		if not mission.Enabled then continue end
		if word == savedThings.ALL or string.lower(mission.Name) == word then table.insert(found, mission) end
	end

	return found
end

local function missionWords(missions: { TData.TMission }): string
	return if #missions == 1 then MissionsCore.NameOf(missions[1]) else "every mission"
end

-- A title by its word (TitlesCore.WordOf), or every one.
local function titlesOf(word: string): { TitlesCore.TTitle }
	local found = {}
	for _, entry in TitlesCore.TITLES do
		if word == savedThings.ALL or TitlesCore.WordOf(entry) == word then table.insert(found, entry) end
	end

	return found
end

-- Takes back what of `list` was given by hand: `take` answers how many, and how many more are theirs by playing.
local function takeGiven<T>(
	player: Player,
	list: { T },
	what: string,
	take: (profile: TProfile.TProfile, list: { T }) -> (number, number)
): (number, string, string?)
	local earned = 0
	local taken = write(player, function(profile)
		local count, kept = take(profile, list)
		earned = kept
		return count
	end)
	local why = if earned > 0
		then `Earned by {commandTargets.Names({ player })}: only what was given can be taken.`
		else nil

	return taken, wordsFor(list, what), why
end

local function shardWords(shards: { any }, amount: number): string
	return `{wordsFor(shards, "kind of")} shards x{commandContext.Number(amount)}`
end

local GIVE: { [string]: TDo } = {
	weapon = inKit(savedThings.GunsNamed, "weapon", savedThings.GiveGuns),
	class = inKit(savedThings.ClassesNamed, "class", savedThings.GiveClasses),
	gear = inLocker(EEquipmentIds, DataCore.Equipment, "piece", EquipmentService.Grant),
	-- One alone is put on too.
	cosmetic = inLocker(ECosmeticsIds, DataCore.Cosmetics, "cosmetic", EquipmentService.GrantCosmetic),
	shards = function(player, word: string, amount: number)
		local shards = savedThings.Named(EShardsIds, DataCore.Shards, word)
		local given = write(player, function(profile)
			return savedThings.AddShards(profile, shards, amount)
		end)
		return given, shardWords(shards, given), "Those shards are already at their cap."
	end,
	potion = function(player, word: string, rarityWord: string, count: number)
		local recipes = savedThings.Named(EPotionsIds, DataCore.Potions, word)
		local rarity, rarityName = rarityOf(rarityWord)
		local each = math.min(count, MAX_POTIONS)
		local given = write(player, function(profile)
			local luck = ShopCore.Luck(profile, ShopService.IsRandomRestricted(player))
			local mutation = profile.Mutation or PotionsCore.Empty()
			profile.Mutation = mutation
			local added = 0
			for _, recipe in recipes do
				for _ = 1, each do
					local roll = rarity or PotionsCore.RollRarity(random:NextNumber(), luck)
					if savedThings.AddPotion(mutation, recipe, roll) == 0 then return added end
					added += 1
				end
			end
			return added
		end)
		local kind = if rarityName then `{rarityName} ` else ""
		return given, `{kind}{wordsFor(recipes, "potion")} x{given}`, "Their potion bag is full."
	end,
	order = function(player, board: string, slot: number)
		local finished = SaveCommandsService.FinishOrders(player, boardsOf(board), if slot > 0 then slot else nil)
		return #finished, if #finished == 1 then `"{finished[1].Title}"` else commandContext.Count(#finished, "order")
	end,
	offer = function(player, word: string)
		local offer = offerOf(word)
		local caller = commandContext.Player()
		if not offer or not caller or not ShopService.GiveOffer(player, offer, caller.DisplayName) then
			return 0, word
		end
		SaveCommandsService.OnChanged:Fire(player)
		return 1, ShopCore.FullTitle(offer)
	end,
	-- Open up to a difficulty, whatever their level and bosses.
	mission = function(player, word: string, difficulty: string)
		local missions = missionsOf(word)
		local hardest = 1
		for index, name in MapsCore.DIFFICULTIES do
			if string.lower(name) == difficulty then hardest = index end
		end
		local opened = write(player, function(profile)
			return savedThings.OpenMissions(profile, missions, hardest)
		end)
		if opened > 0 then SaveCommandsService.OnMissionsChanged:Fire(player) end
		local note = if #missions == 1 and not MissionsCore.IsInGame(missions[1])
			then " (closed to everybody while it is switched off)"
			else ""
		return opened, `{missionWords(missions)} up to {MapsCore.DIFFICULTIES[hardest]}{note}`, "Open that far already."
	end,
	title = function(player, word: string)
		local entries = titlesOf(word)
		local given = write(player, function(profile)
			return savedThings.GiveTitles(profile, entries)
		end)
		return given, wordsFor(entries, "title")
	end,
	emote = function(player, word: string)
		local emotes = savedThings.Named(EEmotesIds, DataCore.Emotes, word)
		local given = write(player, function(profile)
			return savedThings.GiveEmotes(profile, emotes)
		end)
		return given, wordsFor(emotes, "emote")
	end,
	goldskins = function(player)
		local given = write(player, savedThings.GiveGold)
		if given > 0 then SaveCommandsService.OnChanged:Fire(player) end
		return given, "every gold skin"
	end,
	-- Finished as if earned, its Roblox badge with it.
	achievement = function(player, word: string)
		local entries = achievementsOf(word)
		local given = AchievementsService.Give(player, entries)
		return given, achievementWords(entries, given)
	end,
	-- All there is to own that is out (Enabled), every mission open with it. What is counted (shards, potions, levels) and
	-- what is earned (achievements, orders) have their own gifts.
	everything = function(player)
		local given = write(player, savedThings.GiveEverything)
		given += EquipmentService.GrantAll(player)
		given += ShopService.GivePasses(player)
		if given > 0 then
			SaveCommandsService.OnChanged:Fire(player)
			SaveCommandsService.OnMissionsChanged:Fire(player)
			AbilityService.Relevel(player)
		end

		return given, `everything ({commandContext.Count(given, "new thing")})`
	end,
}

local TAKE: { [string]: TDo } = {
	gems = function(player, amount: number)
		local taken = write(player, function(profile)
			local before = profile.Gems
			profile.Gems = math.max(before - amount, 0)
			return before - profile.Gems
		end)
		return taken, commandContext.Count(taken, "Gem")
	end,
	levels = function(player, amount: number)
		local taken = write(player, function(profile)
			return savedThings.TakeLevels(profile, amount)
		end)
		return taken, commandContext.Count(taken, "level")
	end,
	weapon = inKit(savedThings.GunsNamed, "weapon", savedThings.TakeGuns),
	class = inKit(savedThings.ClassesNamed, "class", savedThings.TakeClasses),
	gear = inLocker(EEquipmentIds, DataCore.Equipment, "piece", EquipmentService.Take),
	cosmetic = inLocker(ECosmeticsIds, DataCore.Cosmetics, "cosmetic", EquipmentService.TakeCosmetic),
	shards = function(player, word: string, amount: number)
		local shards = savedThings.Named(EShardsIds, DataCore.Shards, word)
		local taken = write(player, function(profile)
			return savedThings.AddShards(profile, shards, -amount)
		end)
		return taken, shardWords(shards, taken)
	end,
	potion = function(player, word: string, rarityWord: string, count: number)
		local recipes = savedThings.Named(EPotionsIds, DataCore.Potions, word)
		local _, rarityName = rarityOf(rarityWord)
		local taken = write(player, function(profile)
			local sum = 0
			for _, recipe in recipes do
				sum += savedThings.TakePotions(profile, recipe, rarityName, count)
			end
			return sum
		end)
		return taken, `{wordsFor(recipes, "potion")} x{taken}`
	end,
	order = function(player, board: string, slot: number)
		local reset = write(player, function(profile)
			local sum = 0
			for _, kind in boardsOf(board) do
				sum += savedThings.ResetOrders(profile, player.UserId, kind, if slot > 0 then slot else nil)
			end
			return sum
		end)
		return reset, commandContext.Count(reset, "order")
	end,
	-- Started over, with every one after it.
	mission = function(player, word: string)
		local missions = missionsOf(word)
		local forgotten = write(player, function(profile)
			return savedThings.ForgetMissions(profile, missions)
		end)
		if forgotten > 0 then SaveCommandsService.OnMissionsChanged:Fire(player) end
		local isLast = missions[1] == MissionsCore.STORY[#MissionsCore.STORY]
		local what = if #missions == 1 and not isLast
			then `{missionWords(missions)} and every mission after it`
			else missionWords(missions)
		return forgotten, what, "Nothing done in it to forget."
	end,
	title = function(player, word: string)
		return takeGiven(player, titlesOf(word), "title given", savedThings.TakeTitles)
	end,
	emote = function(player, word: string)
		local emotes = savedThings.Named(EEmotesIds, DataCore.Emotes, word)
		return takeGiven(player, emotes, "emote given", savedThings.TakeEmotes)
	end,
	goldskins = function(player)
		local taken = write(player, savedThings.TakeGold)
		if taken > 0 then SaveCommandsService.OnChanged:Fire(player) end
		return taken, "every gold skin"
	end,
	-- With the class, weapon, piece and cosmetics that came in it; Gems, spins and brews may be spent already.
	offer = function(player, word: string)
		local offer = offerOf(word)
		if not offer or not ShopService.TakeOffer(player, offer) then return 0, word end
		write(player, function(profile)
			local taken = 0
			for _, content in offer.Contents do
				if content.Kind == "Gun" then
					taken += savedThings.TakeGuns(profile, { LoadoutCore.ByName[content.Name :: string] })
				elseif content.Kind == "Class" then
					taken += savedThings.TakeClasses(profile, { DataCore.Classes.ById[content.ClassId :: number] })
				end
			end
			return taken
		end)
		for _, content in offer.Contents do
			if content.Kind == "Equipment" then
				EquipmentService.Take(player, EquipmentCore.ByName[content.Name :: string])
			elseif content.Kind == "Cosmetic" then
				for _, cosmetic in DataCore.Cosmetics.Every do
					if cosmetic.Name == content.Name then EquipmentService.TakeCosmetic(player, cosmetic) end
				end
			end
		end
		SaveCommandsService.OnChanged:Fire(player)
		return 1, ShopCore.FullTitle(offer)
	end,
	-- Off the save; what it paid and its Roblox badge stay. One whose goal they meet would come straight back.
	achievement = function(player, word: string)
		local entries = achievementsOf(word)
		local taken, kept = AchievementsService.Take(player, entries)
		local why = if kept > 0
			then `Its goal is met for {commandTargets.Names({ player })}: it would come straight back, paid again.`
			else nil
		return taken, achievementWords(entries, taken), why
	end,
}

-- Each thing's arguments after its word, in order; who it is for ends every one.
local function argumentsOf(isTaking: boolean): { any }
	local function thing(word: string, description: string, ...: any): any
		local arguments = { args.literal(word), ... }
		table.insert(arguments, CommandTypes.whoOrYou())
		return { description = description, arguments = arguments }
	end
	local verb = if isTaking then "Take" else "Give"
	local list = {
		thing("weapon", `{verb} a weapon, or all`, CommandTypes.weaponOrAll("weapon", "The weapon, or all.")),
		thing("class", `{verb} a class, or all`, CommandTypes.classOrAll("class", "The class, or all.")),
		thing(
			"gear",
			`{verb} a piece of equipment, or all`,
			CommandTypes.equipmentOrAll("piece", "The piece, or all.")
		),
		thing("cosmetic", `{verb} a cosmetic, or all`, CommandTypes.cosmeticOrAll("cosmetic", "The cosmetic, or all.")),
		thing("emote", `{verb} an emote, or all`, CommandTypes.emoteOrAll("emote", "The emote, or all.")),
		thing("title", `{verb} a title, or all`, CommandTypes.titleOrAll("title", "The title, or all.")),
		thing("goldskins", `{verb} every weapon's gold skin`),
		thing(
			"shards",
			`{verb} shards of a type, or of all`,
			CommandTypes.shardOrAll("type", "The type, or all."),
			CommandTypes.amount("amount", "How many of each type.")
		),
		thing(
			"potion",
			`{verb} potions`,
			CommandTypes.potionOrAll("recipe", "The potion, or all."),
			CommandTypes.rarityOrRandom(
				"rarity",
				if isTaking then "The rarity (random: any)." else "The rarity, or random."
			),
			CommandTypes.count("count", "How many of each.")
		),
		thing(
			"order",
			if isTaking then "Start orders over" else "Finish orders and pay them",
			CommandTypes.orderBoardOrAll("board", "Daily, weekly, or all."),
			CommandTypes.orderSlot("place", "Which one on the board, 1 to 5 (0: every one).")
		),
		thing(
			"offer",
			if isTaking
				then "Take a bundle or pass back, with what came in it"
				else "Gift a bundle, pass or pack from the store",
			CommandTypes.offerName("offer", "The bundle, pass or pack.")
		),
		thing(
			"achievement",
			if isTaking
				then "Take an achievement off their save, or all (what it paid and its badge stay)"
				else "Finish an achievement, or all, and pay it, with its Roblox badge",
			CommandTypes.achievementOrAll("achievement", "The achievement, or all.")
		),
	}
	local mission = CommandTypes.missionOrAll("mission", "The mission, or all.")
	if isTaking then
		table.insert(list, thing("mission", "Start a mission and every one after it over", mission))
		table.insert(list, 1, thing("gems", "Take Gems", CommandTypes.amount("amount", "How many Gems.")))
		table.insert(list, 2, thing("levels", "Take levels", CommandTypes.count("levels", "How many levels.")))
	else
		table.insert(
			list,
			thing(
				"mission",
				"Open a mission, or all, whatever their level and bosses: those before it are finished",
				mission,
				CommandTypes.difficulty("difficulty", "The hardest one open.")
			)
		)
		table.insert(
			list,
			thing("everything", "Give all there is to own, weapons and classes at the top level, every mission open")
		)
	end

	return list
end

-- `gift` or `take`: its `things` done to each player named, and what it came to.
local function registerChange(name: string, description: string, things: { [string]: TDo }, isTaking: boolean)
	Conch.register(name, {
		permissions = { PERMISSION_DEV },
		description = description,
		arguments = function()
			return args.overload(argumentsOf(isTaking))
		end,
		callback = function(thing: string, ...: any)
			-- Who it is for comes last, after what the thing takes.
			local values = { ... }
			local places = (if isTaking then TAKE_PLACES else GIVE_PLACES)[thing] or 1
			local who: string? = values[places + 1]
			for place = 1, places do
				local value = values[place]
				if type(value) ~= "number" then continue end
				-- Whole, and never below 0 (an order's place 0 is every one): taking less than nothing would give.
				if not (value >= 0 and value < math.huge) then
					commandContext.Log("error", "That number can't be used.")
					return
				end
				values[place] = math.floor(value)
			end
			local targets = commandTargets.Of(who, true)
			if #targets == 0 then return end

			local changed = {}
			local loading = 0
			local what = ""
			local why: string? = nil
			for _, player in targets do
				if not DatabaseService.Get(player) then
					loading += 1
					continue
				end
				local amount, said, reason = things[thing](player, table.unpack(values, 1, places))
				if amount == 0 then
					why = reason or why
					continue
				end
				what = said
				table.insert(changed, player)
			end

			if #changed > 0 then
				local names = commandTargets.Names(changed)
				commandContext.Log(
					"normal",
					if DONE_WORDS[thing]
						then if isTaking
							then `Started {what} over for {names}.`
							else `{DONE_WORDS[thing]} {what} for {names}.`
						elseif isTaking then `Took {what} from {names}.`
						else `Gave {what} to {names}.`
				)
				return
			end
			if loading > 0 then
				commandContext.Log("error", "Still loading: try again in a moment.")
				return
			end
			if why then
				commandContext.Log("error", why)
				return
			end
			local names = commandTargets.Names(targets)
			commandContext.Log(
				"error",
				if thing == "order"
					then `No orders left to {if isTaking then "start over" else "finish"} for {names}.`
					elseif isTaking then `Nothing to take from {names}.`
					else `Nothing new for {names}: owned already.`
			)
		end,
	})
end

-- `resetdata <who>`: their save starts over as a new player's, they leave the boards, and they are sent out to join again.
-- Roblox keeps a save's older versions for 30 days, which is the only way back.
local function registerReset()
	Conch.register("resetdata", {
		permissions = { PERMISSION_DEV },
		description = "Delete a player's saved data: they start over as a new player, and are kicked to rejoin.",
		arguments = function()
			return CommandTypes.who("who", "A player, several (@Ann,@Bob), or all.")
		end,
		callback = function(who: string)
			local targets = commandTargets.Of(who, true)
			if #targets == 0 then return end
			local allowed = GlobalCommandsService.NotOutranking(targets)
			if #allowed == 0 then return end

			-- Read before they go: a kick may empty the list of who is here.
			local names = commandTargets.Names(allowed)
			local done = 0
			for _, player in allowed do
				if not DatabaseService.Reset(player) then continue end
				done += 1
				task.spawn(LeaderboardService.Forget, player)
				player:Kick("Your data was reset. Join again to start over.")
			end
			if done == 0 then
				commandContext.Log("error", "Still loading: try again in a moment.")
				return
			end
			commandContext.Log("normal", `Reset the data of {names}.`)
		end,
	})
end

-- `level weapon|class <name|all> <level> [who]`: owned at that level, lower than it was too. A run going takes it at
-- once: its abilities here, its weapons through OnChanged.
local function registerLevel()
	Conch.register("level", {
		permissions = { PERMISSION_DEV },
		description = "Own a weapon, or a class with every ability, at a level from 1 to 6: lower than now too.",
		arguments = function()
			local function thing(word: string, description: string, name: any): any
				local arguments: { any } = {
					args.literal(word),
					name,
					CommandTypes.itemLevel("level", "1 to 6."),
					CommandTypes.whoOrYou(),
				}
				return { description = description, arguments = arguments }
			end
			return args.overload({
				thing(
					"weapon",
					"A weapon, or all, at a level",
					CommandTypes.weaponOrAll("weapon", "The weapon, or all.")
				),
				thing(
					"class",
					"A class, or all, with every ability at a level",
					CommandTypes.classOrAll("class", "The class, or all.")
				),
			})
		end,
		callback = function(kind: string, word: string, level: number, who: string?)
			local isWeapon = kind == "weapon"
			local top = if isWeapon then LoadoutCore.MAX_LEVEL else AbilitiesCore.MAX_LEVEL
			if not (level >= 1 and level <= top and level == math.floor(level)) then
				commandContext.Log("error", `A level from 1 to {top}.`)
				return
			end
			local list: { any } = if isWeapon then savedThings.GunsNamed(word) else savedThings.ClassesNamed(word)
			local set: (TProfile.TProfile, { any }, number) -> number = if isWeapon
				then savedThings.SetGunLevels
				else savedThings.SetClassLevels
			local function mutate(profile: TProfile.TProfile): number
				return set(profile, list, level)
			end
			local targets = commandTargets.Of(who)
			if #targets == 0 then return end

			local changed = {}
			local loading = 0
			for _, player in targets do
				if not DatabaseService.Get(player) then
					loading += 1
					continue
				end
				if write(player, mutate) == 0 then continue end
				table.insert(changed, player)
				SaveCommandsService.OnChanged:Fire(player)
				if not isWeapon then AbilityService.Relevel(player) end
			end

			local what = wordsFor(list, kind)
			if #changed > 0 then
				commandContext.Log("normal", `{what} at level {level} for {commandTargets.Names(changed)}.`)
			elseif loading > 0 then
				commandContext.Log("error", "Still loading: try again in a moment.")
			else
				commandContext.Log("error", `{what} is at level {level} already.`)
			end
		end,
	})
end

-- `playas <class> [who]`: they play it from now on, owned first if it was not theirs (its abilities' levels as they
-- were), and in a run going too: what they placed breaks, and the ultimate's meter starts again.
local function registerPlayAs()
	Conch.register("playas", {
		permissions = { PERMISSION_DEV },
		description = "Play as a class from now on, in a run too: given first if it isn't theirs.",
		arguments = function()
			return CommandTypes.className("class", "The class."), CommandTypes.whoOrYou()
		end,
		callback = function(word: string, who: string?)
			local class = savedThings.ClassesNamed(word)[1]
			if not class then
				commandContext.Log("error", `No class {word}.`)
				return
			end
			local targets = commandTargets.Of(who)
			if #targets == 0 then return end

			local changed = {}
			local loading = 0
			for _, player in targets do
				if not DatabaseService.Get(player) then
					loading += 1
					continue
				end
				local before: number? = nil
				commandSaves.WriteTo(player, function(profile)
					before = savedThings.PlayClass(profile, class)
					return before ~= nil
				end)
				if not before then continue end
				table.insert(changed, player)
				EquipmentService.ChangeClass(player, DataCore.Classes.ById[before], class)
				AbilityService.Reload(player)
				SaveCommandsService.OnChanged:Fire(player)
			end

			if #changed == 0 then
				commandContext.Log(
					"error",
					if loading > 0 then "Still loading: try again in a moment." else `Already {class.Name}.`
				)
				return
			end
			local played = AbilitiesCore.PlayedClass(class.Id)
			local note = if played == class then "" else ` It is switched off, so they play {played.Name} meanwhile.`
			commandContext.Log("normal", `{commandTargets.Names(changed)}: {class.Name} now.{note}`)
		end,
	})
end

-- Finishes `player`'s orders on `boards` (the one in `slot`, or every one) and pays them. Returns them. The Game place
-- puts its own in (OrderProgressService), which shows each one's notice.
function SaveCommandsService.FinishOrders(
	player: Player,
	boards: { OrdersCore.TBoardKind },
	slot: number?
): { OrdersCore.TOrder }
	local finished = {}
	write(player, function(profile)
		for _, kind in boards do
			for _, order in savedThings.FinishOrders(profile, player.UserId, kind, slot) do
				table.insert(finished, order)
			end
		end
		return #finished
	end)

	return finished
end

-- The parts of a save a backup's restore joins to what is held now rather than replacing: what was paid for, and the
-- receipts that keep a purchase from being granted twice.
local JOINED = table.freeze({ Receipts = true, GiftsOut = true, Entitlements = true })

local function isSame(a: any, b: any): boolean
	if a == b then return true end
	if type(a) ~= "table" or type(b) ~= "table" then return false end
	for key, value in a do
		if not isSame(value, b[key]) then return false end
	end
	for key in b do
		if a[key] == nil then return false end
	end

	return true
end

-- `held` and `kept` (a part of the backup) as one: Entitlements both own; a list with what either holds once.
local function joined(key: string, held: any, kept: any): any
	if type(kept) ~= "table" then return held end
	if type(held) ~= "table" then return DatabaseService.DeepClone(kept) end
	local result = DatabaseService.DeepClone(held)
	if key == "Entitlements" then
		for name, isOwned in kept do
			if isOwned then result[name] = true end
		end
		return result
	end
	for _, entry in kept do
		local isHeld = false
		for _, mine in result do
			if isSame(mine, entry) then
				isHeld = true
				break
			end
		end
		if not isHeld then table.insert(result, 1, DatabaseService.DeepClone(entry)) end
	end

	return result
end

-- The backup's `key` over what the profile holds (JOINED's joined instead). False when there is nothing to put back,
-- with why when the backup's own value cannot be kept (the damage itself: write a mended one with `set`).
local function restore(profile: TProfile.TProfile, backup: { [string]: any }, key: string): (boolean, string?)
	local kept = backup[key]
	if kept == nil or key == "Recovery" then return false end
	local held = (profile :: any)[key]
	local value = if JOINED[key] then joined(key, held, kept) else DatabaseService.DeepClone(kept)
	if isSame(value, held) then return false end
	local why = DatabaseService.Check(key, value)
	if why then return false, `{why}: write a mended one with set` end
	(profile :: any)[key] = value
	return true
end

-- `value` at the dotted `path` in `profile` ("Loadout.Owned.Pistol"), the tables on the way already there; why not.
local function setAt(profile: TProfile.TProfile, path: string, value: any): string?
	local keys = string.split(path, ".")
	local held: any = profile
	for index, word in keys do
		-- A list's places are numbers.
		local key: any = if #held > 0 and tonumber(word) then tonumber(word) else word
		if index == #keys then
			held[key] = value
			break
		end
		if type(held[key]) ~= "table" then return `{table.concat(keys, ".", 1, index)} is not a table` end
		held = held[key]
	end

	return DatabaseService.Check(keys[1], (profile :: any)[keys[1]])
end

-- What `savebackup <username> show` prints of a repaired save.
local function describe(name: string, recovery: TProfile.TRecovery, profile: TProfile.TProfile): string
	local hours = math.floor((os.time() - recovery.At) / 360) / 10
	local lines = {
		`{name}'s save was repaired {hours} h ago; {if recovery.IsTold then "they were told" else "not told yet"}.`,
		`What was wrong: {table.concat(recovery.Reasons, "; ")}.`,
	}
	local backup = recovery.Backup
	if type(backup) ~= "table" then
		table.insert(lines, `The backup is a {type(backup)}, not a save: there is nothing to put back.`)
		return table.concat(lines, "\n")
	end
	local differ = {}
	for key, value in backup do
		if key ~= "Recovery" and not isSame(value, (profile :: any)[key]) then table.insert(differ, key) end
	end
	table.sort(differ)
	table.insert(
		lines,
		if #differ == 0
			then "The backup holds nothing the save does not."
			else `Different in the backup: {table.concat(differ, ", ")}. Restore one, or all.`
	)

	return table.concat(lines, "\n")
end

local function registerVisits()
	Conch.register("visits", {
		permissions = { PERMISSION_DEV },
		description = "What a player did the last times they played, and how they left.",
		arguments = function()
			return args.string("username", "Their username, here or gone."),
				args.optional(args.number("count", "How many visits, the newest: 3 if left out."))
		end,
		callback = function(username: string, count: number?)
			local name = string.match(username, "^%s*@?(%S+)%s*$") or username
			local isFound, userId = pcall(Players.GetUserIdFromNameAsync, Players, name)
			if not isFound then
				commandContext.Log("error", `Nobody on Roblox is called {name}.`)
				return
			end
			local profile, why = DatabaseService.ReadUser(userId)
			if not profile then
				commandContext.Log("error", why or "Their save could not be read.")
				return
			end

			local stays = profile.Visits
			if not stays or #stays == 0 then
				commandContext.Log("normal", `{name} has no visits kept yet.`)
				return
			end
			commandContext.Log("normal", `{name}\n{VisitsCore.Describe(stays, math.max(count or 3, 1), os.time())}`)
		end,
	})
end

-- `savebackup <username> show|clear`, `restore <part|all>` and `set '<part>' '<json>'`: a save repaired as it loaded,
-- here or gone already. Restore puts the backup's part back over what they hold now (what they have done since in that
-- part is lost; their purchases and receipts are joined, never lost), never a part whose backup is the damage itself;
-- set writes a mended value by hand, checked as any write is; clear drops the backup once nothing more is to be put
-- back.
local function registerBackup()
	Conch.register("savebackup", {
		permissions = { PERMISSION_DEV },
		description = "A save repaired as it loaded: see what its backup holds, put parts of it back, or drop it.",
		arguments = function()
			local function action(word: string, description: string, ...: any): any
				local arguments: { any } =
					{ args.string("username", "Their username, here or gone."), args.literal(word), ... }
				return { description = description, arguments = arguments }
			end
			return args.overload({
				action("show", "What was wrong, and what the backup holds that the save does not"),
				action(
					"restore",
					"Put a part of the backup back (or all of it) over what they hold now",
					args.string("part", "A part of the save, as `show` names it, or all.")
				),
				action(
					"set",
					"Write a value into their save by hand: a damaged part mended",
					args.string(
						"part",
						"A part of the save; a dotted path, in quotes, for deeper ('Loadout.Owned.Pistol')."
					),
					args.string("json", "The value as JSON, in single quotes: '1500', '\"Pistol\"', '{\"Step\":3}'.")
				),
				action("clear", "Drop the backup, once nothing more is to be put back"),
			})
		end,
		callback = function(username: string, act: string, part: string?, json: string?)
			local name = string.match(username, "^%s*@?(%S+)%s*$") or username
			local isFound, userId = pcall(Players.GetUserIdFromNameAsync, Players, name)
			if not isFound then
				commandContext.Log("error", `Nobody on Roblox is called {name}.`)
				return
			end

			if act == "show" then
				local profile, why = DatabaseService.ReadUser(userId)
				if not profile then
					commandContext.Log("error", why or "Their save could not be read.")
					return
				end
				if not profile.Recovery then
					commandContext.Log("normal", `{name}'s save has no backup.`)
					return
				end
				commandContext.Log("normal", describe(name, profile.Recovery, profile))
				return
			end

			local value: any = nil
			if act == "set" then
				-- Wrapped, so a bare number, string or null decodes as well as a table.
				local isDecoded, decoded = pcall(HttpService.JSONDecode, HttpService, `\{"v":{json or ""}}`)
				if not isDecoded or not part then
					commandContext.Log("error", `Not JSON: {json}. A string goes in double quotes inside the single.`)
					return
				end
				value = decoded.v
			end

			-- Why the write did nothing, said over UpdateUser's own word.
			local refused: string? = nil
			local isDone, why = DatabaseService.UpdateUser(userId, function(profile)
				-- A restore or a set can move Gems: named as every command's write is.
				AnalyticsEventsService.SetSource(profile, EEconomySources.Console)
				if act == "set" then
					refused = setAt(profile, part :: string, value)
					return refused == nil
				end
				local recovery = profile.Recovery
				if not recovery then return false end
				if act == "clear" then
					profile.Recovery = nil
					return true
				end
				local backup = recovery.Backup
				if type(backup) ~= "table" or not part then return false end
				if part ~= "all" then
					local isPut, whyNot = restore(profile, backup, part)
					refused = whyNot
					return isPut
				end
				local isChanged = false
				for key in backup do
					local isPut, whyNot = restore(profile, backup, key)
					if isPut then isChanged = true end
					if whyNot then refused = `{key}: {whyNot}` end
				end
				return isChanged
			end)
			if not isDone then
				commandContext.Log("error", refused or why or "Nothing to change.")
				return
			end
			commandContext.Log(
				"normal",
				if act == "clear"
					then `Dropped {name}'s backup.`
					elseif act == "set" then `Wrote {part} in {name}'s save.`
					else `Put back {part} from {name}'s backup.` .. (if refused then ` Not {refused}` else "")
			)
		end,
	})
end

-- `savehealth`: how this server's saves and leaderboards have gone since it started.
local function registerHealth()
	Conch.register("savehealth", {
		permissions = { PERMISSION_DEV },
		description = "How this server's saves and leaderboards have gone since it started.",
		arguments = function() end,
		callback = function()
			local saves = DatabaseService.Health()
			local boards = LeaderboardService.Health()
			commandContext.Log(
				"normal",
				`Saves: {saves.Loads} loaded, {saves.LoadFailures} failed to load, {saves.Repairs} repaired, `
					.. `{saves.Steals} taken from another server; {saves.Saves} writes, {saves.SaveFailures} failed; `
					.. `{saves.CloseFailures} closes failed; {saves.WritesMended} writes mended. `
					.. `Boards: {boards.Writes} writes, {boards.WriteFailures} failed; {boards.Reads} reads, `
					.. `{boards.ReadFailures} failed.`
					.. (if saves.LastError then `\nLast save error: {saves.LastError}` else "")
					.. (if boards.LastError then `\nLast board error: {boards.LastError}` else "")
			)
		end,
	})
end

SaveCommandsService.OnStart = function()
	registerChange("gift", "Give a player something to keep, saved to their account.", GIVE, false)
	registerChange("take", "Take something a player has saved away from them.", TAKE, true)
	registerReset()
	registerLevel()
	registerPlayAs()
	registerBackup()
	registerHealth()
	registerVisits()
end

return Ignis.Register(SaveCommandsService)
