-- Conch argument types for the server's console commands. Required on both sides: a type only the server registers
-- leaves the replicated command unresolvable on the client. Conch 0.3.1 takes an argument's suggestions from the type
-- registered on the client (a function does not cross the network), so every argument that has anything to suggest has a
-- type here, numbers included; suggestions are only offered, and a number's takes any number.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Conch = require(ReplicatedStorage.Packages.conch)
local AbuseCore = require(ReplicatedStorage.GlobalShared.Core.AbuseCore)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCatalog = require(ReplicatedStorage.GlobalShared.Core.SwitchesCatalog)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local EStoryScenes = require(ReplicatedStorage.Types.Enums.EStoryScenes)

-- One word an argument takes, how the list shows it (the word itself when nil), and the data id it stands for, if any.
type TOption = { Word: string, Shown: string?, Id: number? }
type TSuggestion = { text: string, display: string }
-- Makes one argument of a type: its name and what it is for.
type TMake<T> = (name: string?, description: string?) -> T

local ALL: TOption = { Word = "all" }

-- What is typed before the cursor (CommandTypes.SetTyped), for an argument whose choices hang on an earlier one: conch
-- hands a type only its own argument's text.
local typed = ""

-- Word `index` of the command being typed, the command's own name first.
local function typedWord(index: number): string?
	local count = 0
	for word in string.gmatch(string.match(typed, "[^;\n]*$") or "", "%S+") do
		count += 1
		if count == index then return word end
	end

	return nil
end

-- Made fresh every time: conch writes the quotes a word needs into the list it is given.
local function suggestionsOf(options: { TOption }): { TSuggestion }
	local list = table.create(#options)
	for index, option in options do
		list[index] = { text = option.Word, display = option.Shown or option.Word }
	end
	return list
end

local function register<T>(id: string, shownType: string, convert: (any) -> T, suggest: () -> { TOption }): TMake<T>
	return Conch.register_type(
		id,
		{
			convert = convert,
			analysis = {
				kind = "argument",
				optional = false,
				vararg = false,
				name = id,
				type = shownType,
				unique_identifier = id,
				suggestions = function()
					return suggestionsOf(suggest())
				end,
			},
		} :: any
	) :: any
end

-- One of `options`, written in any capitals; the command gets it as the option spells it. `accepted`: words taken too
-- and not suggested.
local function choice(id: string, options: { TOption }, accepted: { TOption }?): TMake<string>
	local words: { [string]: string } = {}
	for _, list in { options, accepted or {} } do
		for _, option in list do
			words[string.lower(option.Word)] = option.Word
		end
	end

	return register(id, id, function(value: any): string
		local word = words[string.lower(tostring(value))]
		if not word then error(`"{value}" is not a {string.gsub(id, "_", " ")}`, 0) end
		return word
	end, function()
		return options
	end)
end

local function toNumber(value: any): number
	local number = tonumber(value)
	if not number then error(`"{value}" is not a number`, 0) end
	return number
end

-- Any number, these ones suggested: a plain one, or { number, what it is }.
local function number(id: string, values: { any }): TMake<number>
	local options: { TOption } = {}
	for index, value in values do
		if type(value) == "table" then
			options[index] = { Word = tostring(value[1]), Shown = `{value[1]} ({value[2]})` }
		else
			options[index] = { Word = tostring(value) }
		end
	end

	return register(id, "number", toNumber, function()
		return options
	end)
end

-- `word`, shown with the `name` players know it by.
local function shownAs(word: string, name: string): string
	return `{word} ({name})`
end

local function wordsOf(words: { string }): { TOption }
	local options = table.create(#words)
	for index, word in words do
		options[index] = { Word = word }
	end
	return options
end

-- Every key of an ids enum, lowercased and sorted, shown with the name the game gives it where that is another word.
local function namesOf(ids: any, collection: any): { TOption }
	local options = {}
	for key, id in ids :: { [string]: number } do
		local word = string.lower(key)
		local data = collection.ById[id]
		local isSame = data == nil or string.gsub(string.lower(data.Name), "[%s%p]", "") == word
		table.insert(options, { Word = word, Shown = if isSame then nil else shownAs(word, data.Name), Id = id })
	end
	table.sort(options, function(a, b)
		return a.Word < b.Word
	end)

	return options
end

-- `first`, then every option of each list that is not in already (an event named as an enemy is one target).
local function joined(first: { TOption }, ...: { TOption }): { TOption }
	local options = table.clone(first)
	local has: { [string]: boolean } = {}
	for _, option in first do
		has[option.Word] = true
	end
	for _, list in { ... } do
		for _, option in list do
			if has[option.Word] then continue end
			has[option.Word] = true
			table.insert(options, option)
		end
	end

	return options
end

local enemies = namesOf(EEnemiesIds, DataCore.Enemies)
local weapons = namesOf(EWeaponsIds, DataCore.Weapons)
local classes = namesOf(EClassesIds, DataCore.Classes)
local equipment = namesOf(EEquipmentIds, DataCore.Equipment)
local emotes = namesOf(EEmotesIds, DataCore.Emotes)
local cosmetics = namesOf(ECosmeticsIds, DataCore.Cosmetics)
local potions = namesOf(EPotionsIds, DataCore.Potions)
local shards = namesOf(EShardsIds, DataCore.Shards)
local upgrades = namesOf(EUpgradesIds, DataCore.Upgrades)
local events = namesOf(EEventsIds, DataCore.Events)
local relics = namesOf(ERelicsIds, DataCore.Relics)

-- The bosses, and every move of theirs by its clip (or, accepted only, its kind).
local bosses: { TOption } = {}
local bossMoves: { TOption } = {}
local bossMoveKinds: { TOption } = {}
for _, option in enemies do
	local enemy = DataCore.Enemies.ById[option.Id :: number]
	if not enemy or not enemy.IsBoss then continue end
	table.insert(bosses, option)

	for _, attack in enemy.Attacks do
		table.insert(bossMoveKinds, { Word = string.lower(attack.Kind) })
		if not attack.AnimationName then continue end
		local move = string.lower(attack.AnimationName)
		table.insert(bossMoves, { Word = move, Shown = shownAs(move, enemy.Name) })
	end
end

local maps: { TOption } = {}
for index, map in MapsCore.LIST do
	maps[index] = { Word = string.lower(map.Name) }
end

local storyScenes: { TOption } = {}
for name in EStoryScenes :: { [string]: number } do
	table.insert(storyScenes, { Word = string.lower(name) })
end
-- No boss's scene: Rescue Bravo's group hug (RestService.ShowHug).
table.insert(storyScenes, { Word = "bravohug" })
table.sort(storyScenes, function(a, b)
	return a.Word < b.Word
end)

local difficulties: { TOption } = {}
for index, name in MapsCore.DIFFICULTIES do
	difficulties[index] = { Word = string.lower(name) }
end

-- The ones not in the game yet too.
local everyMission: { TOption } = {}
for index, mission in DataCore.Missions.Every do
	everyMission[index] = { Word = string.lower(mission.Name) }
end
local boxNames: { string } = {}
for index, box in DataCore.Boxes.Every do
	boxNames[index] = box.Name
end
local missions: { TOption } = {}
for index, mission in MissionsCore.LIST do
	missions[index] = { Word = string.lower(mission.Name) }
end

-- The rarities in ladder order, "random" (a brew's roll) first.
local rarities: { TOption } = { { Word = "random" } }
for name, rarity in ERarities :: { [string]: number } do
	rarities[rarity + 1] = { Word = string.lower(name) }
end

local passives: { TOption } = {}
-- Whether each passive is a share (0.1 is +10%) or a count.
local isShare: { [string]: boolean } = {}
for index, info in PassivesCore.PASSIVES do
	local word = string.lower(info.Name)
	passives[index] = { Word = word, Shown = shownAs(word, string.lower(info.Words)) }
	isShare[word] = info.IsShare
end
local CLEAR: TOption = { Word = "0", Shown = "0 (clear)" }
local CLEAR_VALUES: { TOption } = { CLEAR }
local SHARE_VALUES: { TOption } = {
	{ Word = "0.1", Shown = "0.1 (+10%)" },
	{ Word = "0.5", Shown = "0.5 (+50%)" },
	{ Word = "1", Shown = "1 (+100%)" },
	{ Word = "10", Shown = "10 (+1000%)" },
	CLEAR,
}
local COUNT_VALUES: { TOption } = {
	{ Word = "1" },
	{ Word = "2" },
	{ Word = "5" },
	{ Word = "10" },
	{ Word = "100" },
	CLEAR,
}

local achievements: { TOption } = { ALL }
for _, entry in AchievementsCore.LIST do
	table.insert(achievements, { Word = string.lower(entry.Name) })
end

local orderBoards: { TOption } = { ALL }
for _, kind in OrdersCore.BOARDS do
	table.insert(orderBoards, { Word = string.lower(kind) })
end

-- The store's offers, by their saved Name.
local offers: { TOption } = {}
for index, offer in ShopCore.OFFERS do
	local word = string.lower(offer.Name)
	offers[index] = { Word = word, Shown = shownAs(word, ShopCore.FullTitle(offer)) }
end

local abuses: { TOption } = { { Word = "stop" } }
for _, kind in AbuseCore.KINDS do
	table.insert(abuses, { Word = string.lower(kind.Name), Shown = shownAs(string.lower(kind.Name), kind.Title) })
end

-- A title's word is its Name without spaces, as the lobby's `titles` looks it up.
local titles: { TOption } = { ALL }
for _, entry in TitlesCore.TITLES do
	local word = TitlesCore.WordOf(entry)
	local isSame = word == string.lower(entry.Name)
	table.insert(titles, { Word = word, Shown = if isSame then nil else shownAs(word, entry.Name) })
end

-- Everybody in the server but `without`, as @Name: an exact name, and never one that needs quotes.
local function playersHere(without: Player?): { TOption }
	local options = {}
	for _, player in Players:GetPlayers() do
		if player == without then continue end
		local word = `@{player.Name}`
		local isSame = player.DisplayName == player.Name
		table.insert(options, { Word = word, Shown = if isSame then nil else shownAs(word, player.DisplayName) })
	end
	table.sort(options, function(a, b)
		return string.lower(a.Word) < string.lower(b.Word)
	end)

	return options
end

-- The names of the kind written before it (`switch off Weapons ...`).
local function switchNames(): { TOption }
	local wanted = string.lower(typedWord(3) or "")
	for _, kind in SwitchesCore.KINDS do
		if string.lower(kind) == wanted then return joined({ ALL }, wordsOf(SwitchesCatalog.Names(kind))) end
	end

	return {}
end

-- The skins of the weapon written before it (`weapon skin ak47 ...`).
local function weaponLooks(): { TOption }
	local wanted = string.lower(typedWord(3) or "")
	local options = {}
	for _, weapon in weapons do
		if weapon.Word ~= wanted then continue end
		local gun = DataCore.Weapons.ById[weapon.Id :: number]
		local skins = if gun then gun.Skins else nil
		for _, skin in skins or {} do
			table.insert(options, { Word = skin.Name })
		end
	end

	return options
end

local who = register("who", "Player", tostring, function()
	return joined({ ALL }, playersHere())
end)

return {
	-- The console's window says what is typed before the cursor, ahead of asking conch for suggestions.
	SetTyped = function(text: string)
		typed = text
	end,

	-- A player, or all: GlobalServer/Utils/commandTargets finds who it names.
	who = who,
	-- The same, left out for oneself: what every command that can be aimed at somebody else takes.
	whoOrYou = function(): any
		return Conch.args.optional(who("who", "A player, several (@Ann,@Bob), or all. Default: you."))
	end,
	-- A player other than the one typing.
	otherPlayer = register("other_player", "Player", tostring, function()
		return playersHere(Players.LocalPlayer)
	end),
	-- An account's id: typed, or a player here by @Name.
	userId = register("user_id", "number", function(value: any): number
		local name = string.match(tostring(value), "^@(.+)$")
		local player = if name then Players:FindFirstChild(name) else nil
		if player and player:IsA("Player") then return player.UserId end
		return toNumber(value)
	end, function()
		return playersHere(Players.LocalPlayer)
	end),

	enemyName = choice("enemy_name", enemies),
	-- Any enemy can be staged as a boss: only the bosses are suggested.
	bossName = choice("boss_name", joined(wordsOf({ "broken", "crystal", "due", "fall" }), bosses), enemies),
	bossMove = choice("boss_move", bossMoves, bossMoveKinds),
	indexTarget = choice(
		"index_target",
		joined(
			wordsOf({ "all", "enemies", "potions", "events", "relics", "passives" }),
			enemies,
			potions,
			events,
			relics,
			upgrades
		)
	),
	shardOrAll = choice("shard_or_all", joined({ ALL }, shards)),
	potionOrAll = choice("potion_or_all", joined({ ALL }, potions)),
	mapName = choice("map_name", maps),
	mapOrAll = choice("map_or_all", joined({ ALL }, maps)),
	missionOrAll = choice("mission_or_all", joined({ ALL }, missions)),
	missionOrNone = choice("mission_or_none", joined(wordsOf({ "none" }), everyMission)),
	rarityOrRandom = choice("rarity_or_random", rarities),
	upgradeName = choice("upgrade_name", upgrades),
	relicName = choice("relic_name", relics),
	relicOrRandom = choice("relic_or_random", joined({ { Word = "random" } }, relics)),
	weaponName = choice("weapon_name", weapons),
	weaponOrAll = choice("weapon_or_all", joined({ ALL }, weapons)),
	weaponLook = register("weapon_look", "skin", tostring, weaponLooks),
	className = choice("class_name", classes),
	classOrAll = choice("class_or_all", joined({ ALL }, classes)),
	equipmentOrAll = choice("equipment_or_all", joined({ ALL }, equipment)),
	cosmeticOrAll = choice("cosmetic_or_all", joined({ ALL }, cosmetics)),
	emoteOrAll = choice("emote_or_all", joined({ ALL }, emotes)),
	titleOrAll = choice("title_or_all", titles),
	offerName = choice("offer_name", offers),
	abuseKind = choice("abuse_kind", abuses),
	serverScope = choice("server_scope", wordsOf({ "here", "everywhere" })),
	passiveOrAll = choice("passive_or_all", joined({ ALL }, passives)),
	debuffName = choice("debuff_name", wordsOf({ "burn", "poison", "chill", "shock", "curse", "execute" })),
	orderBoardOrAll = choice("order_board_or_all", orderBoards),
	-- An order's place on its board, 0 for every one of them.
	orderSlot = number("order_slot", { { 0, "every one" }, 1, 2, 3, 4, 5 }),
	achievementOrAll = choice("achievement_or_all", achievements),
	difficulty = choice("difficulty", difficulties),
	pauseTarget = choice("pause_target", wordsOf({ "enemies", "spawns", "all", "reset" })),
	boxAction = choice("box_action", wordsOf({ "open", "snacks", "show", "clear" })),
	boxName = choice("box_name", wordsOf(boxNames)),
	storyAction = choice("story_action", wordsOf({ "done", "buy", "clear" })),
	marketAction = choice("market_action", wordsOf({ "show", "restock", "window", "clear" })),
	switchAction = choice("switch_action", wordsOf({ "show", "names", "off", "on", "clear" })),
	switchKind = choice("switch_kind", wordsOf(SwitchesCore.KINDS :: any)),
	switchName = register("switch_name", "name", tostring, switchNames),
	crownBoard = choice("crown_board", wordsOf({ "kills", "wave", "both", "donations", "clear" })),
	trickName = choice(
		"trick_name",
		wordsOf({ "roar", "shield", "stomp", "impale", "jar", "trophy", "goober", "crystals", "hatch", "horn", "hoard" })
	),
	dapLuck = choice("dap_luck", wordsOf({ "super", "mega" })),
	dapKind = choice("dap_kind", wordsOf({ "super", "mega", "plain" })),
	onOff = choice("on_off", wordsOf({ "on", "off" })),
	-- What the `results` squad moves in: everybody one movement, a different one each (mix), or none.
	stageMovement = choice(
		"stage_movement",
		wordsOf({ "mix", "none", "glide", "wingflight", "broomride", "stampede", "toadride" })
	),
	padAction = choice("pad_action", wordsOf({ "climb", "buy" })),
	crystalAction = choice("crystal_action", wordsOf({ "break", "grow" })),
	shopAction = choice("shop_action", wordsOf({ "chest", "charge" })),
	storyScene = choice("story_scene", storyScenes),
	missionWord = choice(
		"mission_word",
		wordsOf({ "crystals", "drill", "bravo", "trex", "next", "crack", "scene", "clear", "fuel", "down", "armor" })
	),
	eventKind = choice(
		"event_kind",
		wordsOf({
			"gold",
			"gem",
			"totem",
			"hunt",
			"meteor",
			"drill",
			"potato",
			"crusher",
			"boulder",
			"siege",
			"clear",
		})
	),

	-- How many of something: copies, bodies, potions.
	count = number("count", { 1, 2, 3, 5, 10, 25, 50, 100 }),
	-- One of the tutorial's numbered scenes (PlanTutorial.md, "The scenes, numbered").
	tutorialScene = number("tutorial_scene", { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13 }),
	-- A sum of something: Gold, Gems, shards, kills.
	amount = number("amount", { 100, 1000, 10000, 100000, 1000000 }),
	xp = number("xp", { { 100, "a level" }, { 500, "5 levels" }, { 1000, "10 levels" } }),
	goldPack = number("gold_pack", { { 1000, "sold" }, { 99999, "sold" } }),
	timeScale = number("time_scale", { 0.1, 0.25, 0.5, { 1, "normal" }, 2, 4 }),
	crystals = number("crystals", { { 12, "Wooden" }, { 28, "Rare" }, { 50, "Epic" }, { 80, "Legendary" } }),
	chestGrade = number("chest_grade", { { 1, "Wooden" }, { 2, "Rare" }, { 3, "Epic" }, { 4, "Legendary" } }),
	upgradeSum = number(
		"upgrade_sum",
		{ { 0.5, "+50%" }, { 1, "+100%" }, { 2, "+200%" }, { 5, "+500%" }, { 0, "none" } }
	),
	passiveValue = register("passive_value", "number", toNumber, function()
		local name = string.lower(typedWord(2) or "")
		if name == ALL.Word then return CLEAR_VALUES end
		return if isShare[name] then SHARE_VALUES else COUNT_VALUES
	end),
	debuffStrength = number("debuff_strength", { 0.02, 0.3, 0.5, 1, 2 }),
	studs = number("studs", { 10, 20, 40, 60 }),
	wave = number("wave", { 1, 5, 10, { 19, "before a boss" }, { 20, "a boss" }, { 40, "a boss" }, { 60, "a boss" } }),
	squadSize = number("squad_size", { 1, 2, 3, 4 }),
	level = number("level", { 1, 5, 10, 25, 50, 100 }),
	-- A weapon's or a class ability's level (LoadoutCore and AbilitiesCore: both top out at 6).
	itemLevel = number("item_level", { 1, 2, 3, 4, 5, { 6, "the top" } }),
	seconds = number("seconds", { 15, 30, 60, 120 }),
	-- How long a ban lasts, in days.
	banDays = number("ban_days", { 1, 3, 7, 30, { 0, "for ever" } }),
	halfHours = number("half_hours", { { 0, "now" }, 1, 2, 4, { 48, "a day" } }),
}
