-- The console's commands on what players keep, in both places: `gift` and `take` (Gems, levels, shards, potions, weapons,
-- classes, gear, cosmetics, missions and the store's offers) and `resetdata`. What is given or taken is in the save at
-- once; a run already going keeps what it was dealt.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local DatabaseService = require(script.Parent.DatabaseService)
local EquipmentService = require(script.Parent.EquipmentService)
local GlobalCommandsService = require(script.Parent.GlobalCommandsService)
local LeaderboardService = require(script.Parent.LeaderboardService)
local ShopService = require(script.Parent.ShopService)
local commandContext = require(ServerScriptService.GlobalServer.Utils.commandContext)
local commandSaves = require(ServerScriptService.GlobalServer.Utils.commandSaves)
local commandTargets = require(ServerScriptService.GlobalServer.Utils.commandTargets)
local savedThings = require(ServerScriptService.GlobalServer.Utils.savedThings)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local QuestsCore = require(ReplicatedStorage.GlobalShared.Core.QuestsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local args = Conch.args

local SaveCommandsService = {}

-- (player) after their guns or classes changed here: the lobby sends its screens again (its CommandsService).
SaveCommandsService.OnChanged = Signal.new()

local PERMISSION_DEV = "command.dev"
local MAX_POTIONS = 100

-- How one thing is given or taken: done to `player`, `words` being what came after its name. Returns how much changed and
-- what it was ("3 potions", "the Pistol").
type TDo = (player: Player, ...any) -> (number, string)

local random = Random.new()

-- What a command's things are called: the one's name, or every `what`.
local function wordsFor(list: { any }, what: string): string
	return if #list == 1 then list[1].Name else `every {what}`
end

-- One write to `player`'s save; `mutate` answers how much changed.
local function write(player: Player, mutate: (profile: TProfile.TProfile) -> number): number
	local changed = 0
	commandSaves.WriteTo(player, function(profile)
		changed = mutate(profile)
		return changed > 0
	end)

	return changed
end

-- A write that changes guns or classes, the lobby's screens told after it.
local function writeKit(player: Player, mutate: (profile: TProfile.TProfile) -> number): number
	local changed = write(player, mutate)
	if changed > 0 then SaveCommandsService.OnChanged:Fire(player) end

	return changed
end

local function boardsOf(word: string): { QuestsCore.TBoardKind }
	local boards = {}
	for _, kind in QuestsCore.BOARDS do
		if word == savedThings.ALL or string.lower(kind) == word then table.insert(boards, kind) end
	end

	return boards
end

-- A mission's place, nil for every one (0, or none typed).
local function slotOf(value: number?): number?
	return if value and value >= 1 then math.floor(value) else nil
end

local function rarityOf(word: string?): number?
	for rarity, name in PotionsCore.RARITY_NAMES do
		if string.lower(name) == word then return rarity end
	end

	return nil
end

local function offerOf(word: string): ShopCore.TOffer?
	for _, offer in ShopCore.OFFERS do
		if string.lower(offer.Name) == word then return offer end
	end

	return nil
end

local GIVE: { [string]: TDo } = {
	weapon = function(player, word: string)
		local guns = savedThings.Named(EWeaponsIds, DataCore.Weapons, word)
		return writeKit(player, function(profile)
			return savedThings.GiveGuns(profile, word)
		end),
			wordsFor(guns, "weapon")
	end,
	class = function(player, word: string)
		local classes = savedThings.Named(EClassesIds, DataCore.Classes, word)
		return writeKit(player, function(profile)
			return savedThings.GiveClasses(profile, word)
		end),
			wordsFor(classes, "class")
	end,
	gear = function(player, word: string)
		local items = savedThings.Named(EEquipmentIds, DataCore.Equipment, word)
		local given = 0
		for _, item: TData.TEquipment in items do
			if EquipmentService.Grant(player, item) then
				given += 1
			end
		end
		return given, wordsFor(items, "piece")
	end,
	cosmetic = function(player, word: string)
		local cosmetics = savedThings.Named(ECosmeticsIds, DataCore.Cosmetics, word)
		local given = 0
		for _, cosmetic: TData.TCosmetic in cosmetics do
			if EquipmentService.GrantCosmetic(player, cosmetic, #cosmetics == 1) then
				given += 1
			end
		end
		return given, wordsFor(cosmetics, "cosmetic")
	end,
	shards = function(player, word: string, amount: number)
		local shards = savedThings.Named(EShardsIds, DataCore.Shards, word)
		local given = write(player, function(profile)
			return savedThings.AddShards(profile, shards, amount)
		end)
		return given, `{wordsFor(shards, "kind of")} shards x{commandContext.Number(amount)}`
	end,
	potion = function(player, word: string, rarityWord: string, count: number)
		local recipes = savedThings.Named(EPotionsIds, DataCore.Potions, word)
		local rarity = rarityOf(rarityWord)
		count = math.clamp(math.floor(count), 1, MAX_POTIONS)
		local luck = 1
		local profileNow = DatabaseService.Get(player)
		if profileNow then luck = ShopCore.Luck(profileNow, ShopService.IsRandomRestricted(player)) end
		local given = write(player, function(profile)
			local mutation = profile.Mutation or PotionsCore.Empty()
			profile.Mutation = mutation
			for _, recipe in recipes do
				for _ = 1, count do
					savedThings.AddPotion(mutation, recipe, rarity or PotionsCore.RollRarity(random:NextNumber(), luck))
				end
			end
			return #recipes * count
		end)
		local kind = if rarity then `{PotionsCore.RARITY_NAMES[rarity]} ` else ""
		return given, `{kind}{wordsFor(recipes, "potion")} x{count}`
	end,
	mission = function(player, board: string, slotWord: number?)
		local slot = slotOf(slotWord)
		local finished = SaveCommandsService.FinishMissions(player, boardsOf(board), slot)
		return #finished, if #finished == 1 then `"{finished[1].Title}"` else commandContext.Count(#finished, "mission")
	end,
	offer = function(player, word: string)
		local offer = offerOf(word)
		local caller = commandContext.Player()
		if not offer then return 0, word end
		local isGiven = ShopService.GiveOffer(player, offer, if caller then caller.DisplayName else "")
		if isGiven then SaveCommandsService.OnChanged:Fire(player) end
		return if isGiven then 1 else 0, ShopCore.FullTitle(offer)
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
	weapon = function(player, word: string)
		local guns = savedThings.Named(EWeaponsIds, DataCore.Weapons, word)
		return writeKit(player, function(profile)
			return savedThings.TakeGuns(profile, word)
		end),
			wordsFor(guns, "weapon")
	end,
	class = function(player, word: string)
		local classes = savedThings.Named(EClassesIds, DataCore.Classes, word)
		return writeKit(player, function(profile)
			return savedThings.TakeClasses(profile, word)
		end),
			wordsFor(classes, "class")
	end,
	gear = function(player, word: string)
		local items = savedThings.Named(EEquipmentIds, DataCore.Equipment, word)
		local taken = 0
		for _, item: TData.TEquipment in items do
			if EquipmentService.Take(player, item) then
				taken += 1
			end
		end
		return taken, wordsFor(items, "piece")
	end,
	cosmetic = function(player, word: string)
		local cosmetics = savedThings.Named(ECosmeticsIds, DataCore.Cosmetics, word)
		local taken = 0
		for _, cosmetic: TData.TCosmetic in cosmetics do
			if EquipmentService.TakeCosmetic(player, cosmetic) then
				taken += 1
			end
		end
		return taken, wordsFor(cosmetics, "cosmetic")
	end,
	shards = function(player, word: string, amount: number)
		local shards = savedThings.Named(EShardsIds, DataCore.Shards, word)
		local taken = write(player, function(profile)
			return savedThings.AddShards(profile, shards, -amount)
		end)
		return taken, `{wordsFor(shards, "kind of")} shards x{commandContext.Number(taken)}`
	end,
	potion = function(player, word: string, rarityWord: string, count: number)
		local recipes = savedThings.Named(EPotionsIds, DataCore.Potions, word)
		local rarity = rarityOf(rarityWord)
		local taken = write(player, function(profile)
			local sum = 0
			for _, recipe in recipes do
				local name = if rarity then PotionsCore.RARITY_NAMES[rarity] else nil
				sum += savedThings.TakePotions(profile, recipe, name, count)
			end
			return sum
		end)
		return taken, `{wordsFor(recipes, "potion")} x{taken}`
	end,
	mission = function(player, board: string, slotWord: number?)
		local reset = write(player, function(profile)
			local sum = 0
			for _, kind in boardsOf(board) do
				sum += savedThings.ResetQuests(profile, player.UserId, kind, slotOf(slotWord))
			end
			return sum
		end)
		return reset, commandContext.Count(reset, "mission")
	end,
	-- With the class, weapon, piece and cosmetics that came in it; Gems, spins and brews may be spent already.
	offer = function(player, word: string)
		local offer = offerOf(word)
		if not offer or not ShopService.TakeOffer(player, offer) then return 0, word end
		write(player, function(profile)
			local taken = 1
			for _, content in offer.Contents do
				if content.Kind == "Gun" then
					for key, id in EWeaponsIds :: { [string]: number } do
						local gun = DataCore.Weapons.ById[id]
						if gun and gun.Name == content.Name then
							taken += savedThings.TakeGuns(profile, string.lower(key))
						end
					end
				elseif content.Kind == "Class" then
					for key, id in EClassesIds :: { [string]: number } do
						if id == content.ClassId then
							taken += savedThings.TakeClasses(profile, string.lower(key))
						end
					end
				end
			end
			return taken
		end)
		for _, content in offer.Contents do
			for _, item in DataCore.Equipment.Every do
				if content.Kind == "Equipment" and item.Name == content.Name then
					EquipmentService.Take(player, item)
				end
			end
			for _, cosmetic in DataCore.Cosmetics.Every do
				if content.Kind == "Cosmetic" and cosmetic.Name == content.Name then
					EquipmentService.TakeCosmetic(player, cosmetic)
				end
			end
		end
		SaveCommandsService.OnChanged:Fire(player)
		return 1, ShopCore.FullTitle(offer)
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
			"mission",
			if isTaking then "Start missions over" else "Finish missions and pay them",
			CommandTypes.questBoardOrAll("board", "Daily, weekly, or all."),
			CommandTypes.questSlot("place", "Which one on the board, 1 to 5 (0: every one).")
		),
		thing(
			"offer",
			if isTaking
				then "Take a bundle or pass back, with what came in it"
				else "Gift a bundle, pass or pack from the store",
			CommandTypes.offerName("offer", "The bundle, pass or pack.")
		),
	}
	if isTaking then
		table.insert(list, 1, thing("gems", "Take Gems", CommandTypes.amount("amount", "How many Gems.")))
		table.insert(list, 2, thing("levels", "Take levels", CommandTypes.count("levels", "How many levels.")))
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
			local count = select("#", ...)
			local places = if thing == "potion" then 3 elseif thing == "shards" or thing == "mission" then 2 else 1
			local who: string? = if count > places then values[places + 1] else nil
			local targets = commandTargets.Of(who, true)
			if #targets == 0 then return end

			local changed = {}
			local loading = 0
			local what = ""
			for _, player in targets do
				if not DatabaseService.Get(player) then
					loading += 1
					continue
				end
				local amount, said = things[thing](player, table.unpack(values, 1, places))
				if amount == 0 then continue end
				what = said
				table.insert(changed, player)
			end

			if #changed > 0 then
				local names = commandTargets.Names(changed)
				commandContext.Log(
					"normal",
					if thing == "mission"
						then if isTaking then `Started {what} over for {names}.` else `Finished {what} for {names}.`
						elseif isTaking then `Took {what} from {names}.`
						else `Gave {what} to {names}.`
				)
				return
			end
			if loading > 0 then
				commandContext.Log("error", "Still loading: try again in a moment.")
				return
			end
			local names = commandTargets.Names(targets)
			commandContext.Log(
				"error",
				if thing == "mission"
					then `No missions left to {if isTaking then "start over" else "finish"} for {names}.`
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

-- Finishes `player`'s missions on `boards` (the one in `slot`, or every one) and pays them. Returns them. The Game place
-- puts its own in (QuestProgressService), which shows each one's notice.
function SaveCommandsService.FinishMissions(
	player: Player,
	boards: { QuestsCore.TBoardKind },
	slot: number?
): { QuestsCore.TQuest }
	local finished = {}
	write(player, function(profile)
		for _, kind in boards do
			table.move(
				savedThings.FinishQuests(profile, player.UserId, kind, slot),
				1,
				QuestsCore.BOARD_SIZE,
				#finished + 1,
				finished
			)
		end
		return #finished
	end)

	return finished
end

SaveCommandsService.OnStart = function()
	registerChange("gift", "Give a player something to keep, saved to their account.", GIVE, false)
	registerChange("take", "Take something a player has saved away from them.", TAKE, true)
	registerReset()
end

return Ignis.Register(SaveCommandsService)
