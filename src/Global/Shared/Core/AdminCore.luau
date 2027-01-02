--!nonstrict
-- What the admin panel can do in this place, one action a card: the console command it runs, the words and picture it
-- wears, who it is for and how much. Built the same on both sides: the panel (AdminController) draws the list, and
-- AdminService takes an action's Id back, holds what came with it to the same bounds and runs the same command. What a
-- player has (Holdings) goes by the same keys, so a card shows it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local AbuseCore = require(ReplicatedStorage.GlobalShared.Core.AbuseCore)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local IndexCore = require(ReplicatedStorage.GlobalShared.Core.IndexCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

-- How much of it: a whole number (or a multiple of Step) from Min to Max, starting at Start, with the numbers offered
-- as buttons.
export type TAmount = {
	Min: number,
	Max: number,
	Start: number,
	Picks: { number },
	Step: number?,
	-- What the number counts, over its field.
	Caption: string,
}

-- One of a few to pick from (a rarity, how long): its word, a short one for a narrow button, what the command is given,
-- its colour, and whether picking it makes the action one to press twice.
export type TOption = { Word: string, Short: string?, Value: any, Color: Color3?, IsDangerous: boolean? }
export type TChoice = { Caption: string, Start: number, Options: { TOption } }

-- Something to type: a reason, an announcement. `IsNeeded`: nothing is done without it.
export type TText = { Caption: string, Hint: string, Max: number, IsNeeded: boolean? }

-- An action's arguments: who it is for, the number, the choice's Value and what was typed.
export type TArgs = (who: string, amount: number, choice: any, text: string) -> { any }

-- The other way of an action that gives: taking the same thing back.
export type TTake = {
	About: string,
	Verb: string,
	Amount: TAmount?,
	Choice: TChoice?,
	Command: string,
	Args: TArgs,
}

-- How a card says what the player looked at has of it (Holdings): how many, a level, that they have it, how far an
-- order has got, how many of the two boards' are done, that it is done, how many achievements are, a share
-- (0.5 is +50%), that it is the class they play, that it is on, how many out of HeldMost, or the hardest difficulty
-- open (its number in MapsCore.DIFFICULTIES).
export type THeldKind =
	"Count"
	| "Level"
	| "Owned"
	| "Order"
	| "Orders"
	| "Done"
	| "Achievements"
	| "Share"
	| "Playing"
	| "On"
	| "Of"
	| "Difficulty"

export type TAction = {
	-- Its name on the wire.
	Id: string,
	Name: string,
	-- What a press does, in a sentence.
	About: string,
	-- The button's word.
	Verb: string,
	Icon: string,
	-- A rarity's name, a Theme.Palette colour's, or a colour of its own.
	Accent: string | Color3,
	-- A tag on its details (a weapon's rarity).
	Tag: string?,
	-- Whose: the players picked ("Players"), one of them ("One"), the whole server ("Server"), or whoever presses it ("You").
	Target: "Players" | "One" | "Server" | "You",
	-- It is never done to whoever presses it.
	IsNeverSelf: boolean?,
	Amount: TAmount?,
	Choice: TChoice?,
	Text: TText?,
	Take: TTake?,
	-- Pressed twice before it is done.
	IsDangerous: boolean?,
	-- It sends them out: nobody is left to throw anything to.
	IsLeaving: boolean?,
	-- What it does is there to be watched: the panel shuts as it begins.
	IsWatched: boolean?,
	-- Its key in what a player has, and how that is said.
	Held: string?,
	HeldKind: THeldKind?,
	HeldMost: number?,
	-- A place on an orders board: which order stands there is each player's own.
	Order: { Board: OrdersCore.TBoardKind, Slot: number }?,
	-- The console command run and its arguments; `who` is CommandTypes.who's word for the players picked.
	Command: string,
	Args: TArgs,
}

export type TSection = { Name: string, Actions: { TAction } }
-- `HasProfile`: the tab opens on who the player picked is and what they have.
export type TTab = { Word: string, Icon: string, Sections: { TSection }, HasProfile: boolean? }

local AdminCore = {}

-- The permissions a console role holds (GlobalCommandsService), and the commands a moderator may run: the rest need
-- the developer's. The server asks conch itself; the panel reads this to leave out what would be refused.
AdminCore.MODERATOR_COMMANDS = table.freeze({ kick = true, bring = true, ["goto"] = true }) :: { [string]: boolean }

-- The match's Core is only in the Game place's tree.
AdminCore.IsMatch = ReplicatedStorage.Shared.Core:FindFirstChild("RoundCore") ~= nil

-- Each id's word in the console: its enum key, lowercased (CommandTypes). Worked out once an enum.
local wordsByIds: { [any]: { [number]: string } } = {}
local function wordsOf(ids: any): { [number]: string }
	local words = wordsByIds[ids]
	if words then return words end

	words = {}
	for key, id in ids :: { [string]: number } do
		words[id] = string.lower(key)
	end
	wordsByIds[ids] = words
	return words
end

local rarityNames = {}
for name, rarity in ERarities :: { [string]: number } do
	rarityNames[rarity] = name
end

-- Commonest first, then by name.
local function byRarity(list: { any }): { any }
	local function rank(item: any): number
		return if type(item.Rarity) == "number" then item.Rarity else (ERarities :: any)[item.Rarity] or 0
	end
	local sorted = table.clone(list)
	table.sort(sorted, function(a, b)
		local left, right = rank(a), rank(b)
		if left ~= right then return left < right end
		return a.Name < b.Name
	end)

	return sorted
end

local function rarityOf(item: any): string
	return if type(item.Rarity) == "number" then rarityNames[item.Rarity] else item.Rarity
end

local function onlyWho(who: string): { any }
	return { who }
end

local function amountThenWho(who: string, amount: number): { any }
	return { amount, who }
end

local function onlyAmount(_: string, amount: number): { any }
	return { amount }
end

local function onlyChoice(_: string, _: number, choice: any): { any }
	return { choice }
end

-- The same bounds for taking: its last button takes everything there is.
local function taken(amount: TAmount): TAmount
	local picks = table.clone(amount.Picks)
	picks[#picks] = amount.Max
	local form = table.clone(amount)
	form.Picks = picks

	return form
end

local function nothing(): { any }
	return {}
end

local function words(...: any): () -> { any }
	local list = { ... }
	return function(): { any }
		return table.clone(list)
	end
end

local function count(caption: string, picks: { number }, max: number): TAmount
	return { Min = 1, Max = max, Start = picks[1], Picks = picks, Caption = caption }
end

-- ============================== For a player ==============================

local function movePlayers(): TSection
	return {
		Name = "MOVE",
		Actions = {
			{
				Id = "Bring",
				Name = "BRING",
				About = "Brings them to where you stand.",
				Verb = "BRING",
				Icon = EIcons.Friends,
				Accent = "Steel",
				Target = "Players",
				IsNeverSelf = true,
				Command = "bring",
				Args = onlyWho,
			},
			{
				Id = "GoTo",
				Name = "GO TO",
				About = "Takes you to where they stand.",
				Verb = "GO",
				Icon = EIcons.Footprints,
				Accent = "Steel",
				Target = "One",
				IsNeverSelf = true,
				Command = "goto",
				Args = onlyWho,
			},
		},
	}
end

local KICK: TAction = {
	Id = "Kick",
	Name = "KICK",
	About = "Removes them from this server. They can join again.",
	Verb = "KICK",
	Icon = EIcons.KickBoot,
	Accent = "Mythic",
	Target = "Players",
	Text = { Caption = "REASON", Hint = "WHY? THEY'LL SEE IT", Max = 200 },
	IsDangerous = true,
	IsLeaving = true,
	Command = "kick",
	Args = function(who: string, _: number, _: any, text: string)
		return { who, text }
	end,
}

local BAN: TAction = {
	Id = "Ban",
	Name = "BAN",
	About = "Keeps them out of the whole game, on their other accounts too.",
	Verb = "BAN",
	Icon = EIcons.BanHammer,
	Accent = "Mythic",
	Target = "Players",
	IsNeverSelf = true,
	Choice = {
		Caption = "HOW LONG",
		Start = 2,
		Options = {
			{ Word = "1 DAY", Short = "1D", Value = 1 },
			{ Word = "3 DAYS", Short = "3D", Value = 3 },
			{ Word = "7 DAYS", Short = "7D", Value = 7 },
			{ Word = "30 DAYS", Short = "30D", Value = 30 },
			{ Word = "FOREVER", Short = "EVER", Value = 0 },
		},
	},
	Text = { Caption = "REASON", Hint = "WHY? THEY'LL SEE IT", Max = 200 },
	IsDangerous = true,
	IsLeaving = true,
	Command = "ban",
	Args = function(who: string, _: number, days: any, text: string)
		return { who, days, text }
	end,
}

local UNBAN: TAction = {
	Id = "Unban",
	Name = "UNBAN",
	About = "Lets somebody who was banned play again.",
	Verb = "UNBAN",
	Icon = EIcons.Unban,
	Accent = "Green",
	Target = "Server",
	Text = { Caption = "WHO", Hint = "THEIR USERNAME", Max = 20, IsNeeded = true },
	Command = "unban",
	Args = function(_: string, _: number, _: any, text: string)
		return { text }
	end,
}

-- The console's `bench`, for a phone, which has no key to open the console with.
local BENCH: TAction = {
	Id = "Bench",
	Name = "BENCHMARK",
	About = "Measures this place on your device, one thing after another. Leave the game alone until it says it is done.",
	Verb = "START",
	Icon = EIcons.Chart,
	Accent = "Grey",
	Target = "Server",
	Text = { Caption = "ONLY", Hint = "WORDS BY COMMAS, -WORD LEAVES OUT, >WORD STARTS THERE", Max = 120 },
	Command = "bench",
	Args = function(_: string, _: number, _: any, text: string)
		return { if text == "" then nil else text }
	end,
}

local BAN_BY_NAME: TAction = {
	Id = "BanUser",
	Name = "BAN BY NAME",
	About = "Keeps somebody out of the whole game by their username, here or gone already.",
	Verb = "BAN",
	Icon = EIcons.BanHammer,
	Accent = "Mythic",
	Target = "Server",
	Choice = BAN.Choice,
	Text = { Caption = "WHO", Hint = "THEIR USERNAME", Max = 20, IsNeeded = true },
	IsDangerous = true,
	Command = "banuser",
	Args = function(_: string, _: number, days: any, text: string)
		return { text, days, "" }
	end,
}

local OFF_BOARDS: TAction = {
	Id = "Unboard",
	Name = "OFF THE BOARDS",
	About = "Keeps somebody off every leaderboard for good by their username, without a ban, until BACK ON THE BOARDS.",
	Verb = "TAKE OFF",
	Icon = EIcons.Trophy,
	Accent = "Mythic",
	Target = "Server",
	Text = { Caption = "WHO", Hint = "THEIR USERNAME", Max = 20, IsNeeded = true },
	IsDangerous = true,
	Command = "unboard",
	Args = function(_: string, _: number, _: any, text: string)
		return { text }
	end,
}

-- A save repaired as it loaded (DatabaseService): what was wrong and what its backup holds, and dropping the backup
-- once its parts are back (`savebackup <username> restore <part|all>` puts them back, at the console).
local SAVE_BACKUP: TAction = {
	Id = "SaveBackup",
	Name = "SAVE BACKUP",
	About = "Says what was wrong with a repaired save, here or gone, and which parts its backup holds that it does not.",
	Verb = "SHOW",
	Icon = EIcons.Warning,
	Accent = "Gold",
	Target = "Server",
	Text = { Caption = "WHO", Hint = "THEIR USERNAME", Max = 20, IsNeeded = true },
	Command = "savebackup",
	Args = function(_: string, _: number, _: any, text: string)
		return { text, "show" }
	end,
}

local DROP_BACKUP: TAction = {
	Id = "DropBackup",
	Name = "DROP BACKUP",
	About = "Drops a repaired save's backup, once what it held is back. Nothing can be put back after it.",
	Verb = "DROP",
	Icon = EIcons.Trash,
	Accent = "Mythic",
	Target = "Server",
	Text = { Caption = "WHO", Hint = "THEIR USERNAME", Max = 20, IsNeeded = true },
	IsDangerous = true,
	Command = "savebackup",
	Args = function(_: string, _: number, _: any, text: string)
		return { text, "clear" }
	end,
}

local ON_BOARDS: TAction = {
	Id = "Reboard",
	Name = "BACK ON THE BOARDS",
	About = "Lets somebody taken OFF THE BOARDS back onto every leaderboard, from their next join.",
	Verb = "PUT BACK",
	Icon = EIcons.Trophy,
	Accent = "Green",
	Target = "Server",
	Text = { Caption = "WHO", Hint = "THEIR USERNAME", Max = 20, IsNeeded = true },
	Command = "reboard",
	Args = function(_: string, _: number, _: any, text: string)
		return { text }
	end,
}

local RESET: TAction = {
	Id = "ResetData",
	Name = "RESET DATA",
	About = "Deletes everything they saved and kicks them. Passes they bought come back when they rejoin.",
	Verb = "DELETE ALL",
	Icon = EIcons.Trash,
	Accent = "Mythic",
	Target = "One",
	IsDangerous = true,
	IsLeaving = true,
	Command = "resetdata",
	Args = onlyWho,
}

local GEMS: TAction = {
	Id = "Gems",
	Name = "GEMS",
	About = "Gems to keep, saved to their account.",
	Verb = "GIVE",
	Icon = EIcons.GemPile,
	Accent = Color3.fromRGB(80, 205, 255),
	Target = "Players",
	Amount = count("HOW MANY", { 100, 1000, 10000 }, 1000000),
	Held = "Gems",
	HeldKind = "Count",
	Command = "gems",
	Args = amountThenWho,
	Take = {
		About = "Takes Gems out of their account.",
		Verb = "TAKE",
		Amount = taken(count("HOW MANY", { 100, 1000, 10000 }, 2 ^ 32 - 1)),
		Command = "take",
		Args = function(who: string, amount: number)
			return { "gems", amount, who }
		end,
	},
}

local LEVELS: TAction = {
	Id = "Levels",
	Name = "LEVELS",
	About = "Enough XP to go up this many levels, saved to their account.",
	Verb = "GIVE",
	Icon = EIcons.Rank,
	Accent = "Violet",
	Target = "Players",
	Amount = count("LEVELS", { 1, 5, 10 }, 100),
	Held = "Level",
	HeldKind = "Level",
	Command = "xp",
	Args = function(who: string, amount: number)
		return { amount * PrizesCore.XP_PER_LEVEL, who }
	end,
	Take = {
		About = "Takes them down this many levels, never under 1.",
		Verb = "TAKE",
		Amount = taken(count("LEVELS", { 1, 5, 10 }, 65535)),
		Command = "take",
		Args = function(who: string, amount: number)
			return { "levels", amount, who }
		end,
	},
}

-- After the numbers: the panel opens on a tab's first card, and this one is not to be pressed by a slip.
local EVERYTHING: TAction = {
	Id = "Everything",
	Name = "EVERYTHING",
	About = "Every mission open to Hell, every weapon and class at the top level, and all gear, looks, emotes, titles, passes and bundles.",
	Verb = "GIVE",
	Icon = EIcons.TreasureChest,
	Accent = "Gold",
	Target = "Players",
	-- There is no taking it all back but one thing at a time.
	IsDangerous = true,
	Command = "gift",
	Args = function(who: string)
		return { "everything", who }
	end,
}

-- Each group's word for a place nobody's order is known to stand in.
local GROUP_WORDS = table.freeze({
	Slay = "SLAY",
	Hunt = "HUNT",
	Survive = "SURVIVE",
	Boss = "BOSS",
	Skill = "SKILL",
}) :: { [string]: string }

-- Every order at once, then each place on both boards: which order stands in one is each player's own.
local function orders(): TSection
	local actions: { TAction } = {
		{
			Id = "Orders",
			Name = "ALL ORDERS",
			About = "Finishes today's and this week's orders and pays them.",
			Verb = "FINISH",
			Icon = EIcons.Scroll,
			Accent = "Gold",
			Target = "Players",
			Held = "Orders",
			HeldKind = "Orders",
			Command = "gift",
			Args = function(who: string)
				return { "order", "all", 0, who }
			end,
			Take = {
				About = "Starts every order over. What they paid is kept.",
				Verb = "START OVER",
				Command = "take",
				Args = function(who: string)
					return { "order", "all", 0, who }
				end,
			},
		},
	}
	for _, board in OrdersCore.BOARDS do
		for slot, group in OrdersCore.GROUPS do
			local word = string.lower(board)
			table.insert(actions, {
				Id = `Order:{board}:{slot}`,
				Name = `{string.upper(board)} {GROUP_WORDS[group]}`,
				About = `Finishes their {word} order of this kind and pays it.`,
				Verb = "FINISH",
				Icon = EIcons.Scroll,
				Accent = if board == "Daily" then "Gold" else "Violet",
				Target = "Players",
				Held = `OrderProgress:{board}:{slot}`,
				HeldKind = "Order",
				Order = { Board = board, Slot = slot },
				Command = "gift",
				Args = function(who: string)
					return { "order", word, slot, who }
				end,
				Take = {
					About = "Starts it over, to be done and paid again. What it paid is kept.",
					Verb = "START OVER",
					Command = "take",
					Args = function(who: string)
						return { "order", word, slot, who }
					end,
				},
			})
		end
	end

	return { Name = "ORDERS", Actions = actions }
end

-- Every achievement at once, then each one: finished as if earned, its Roblox badge with it, or taken off the save.
local function achievements(): TSection
	local function arguments(word: string): TArgs
		return function(who: string): { any }
			return { "achievement", word, who }
		end
	end
	local TAKE_ABOUT =
		"Takes it off their save. What it paid stays, and so does its Roblox badge: Roblox lets no game take one back."
	local actions: { TAction } = {
		{
			Id = "Achievements",
			Name = "ALL ACHIEVEMENTS",
			About = "Finishes every achievement and pays it, with its Roblox badge.",
			Verb = "GIVE",
			Icon = EIcons.Trophy,
			Accent = "Gold",
			Target = "Players",
			Held = "Achievements",
			HeldKind = "Achievements",
			Command = "gift",
			Args = arguments("all"),
			Take = { About = TAKE_ABOUT, Verb = "TAKE ALL", Command = "take", Args = arguments("all") },
		},
	}
	for _, entry in AchievementsCore.LIST do
		local word = string.lower(entry.Name)
		table.insert(actions, {
			Id = `Achievement:{word}`,
			Name = string.upper(entry.Title),
			About = `{entry.Description}. Finished and paid, with its Roblox badge.`,
			Verb = "GIVE",
			Icon = entry.Picture,
			Accent = entry.Rarity,
			Tag = string.upper(entry.Rarity),
			Target = "Players",
			Held = `Achievement:{word}`,
			HeldKind = "Done",
			Command = "gift",
			Args = arguments(word),
			Take = { About = TAKE_ABOUT, Verb = "TAKE", Command = "take", Args = arguments(word) },
		})
	end

	return { Name = "ACHIEVEMENTS", Actions = actions }
end

-- Each mission's picture, by its Name: its own is a wide scene, too big for a card.
local MISSION_ICONS = table.freeze({
	Crystals = EIcons.SiegeCrystal,
	Drill = EIcons.MegaDrill,
	Bravo = EIcons.BravoHead,
	TRex = EIcons.CrystalTRex,
}) :: { [string]: string }

-- The missions of the game, in the story's order.
local PLAYED_MISSIONS: { TData.TMission } = {}
for _, mission in MissionsCore.STORY do
	if mission.Enabled then table.insert(PLAYED_MISSIONS, mission) end
end

-- One for each difficulty, starting on number `start`.
local function difficulties(caption: string, start: number): TChoice
	local options: { TOption } = {}
	for index, name in MapsCore.DIFFICULTIES do
		local word = string.upper(name)
		options[index] = {
			Word = word,
			Short = if #word > 7 then string.sub(word, 1, 5) else nil,
			Value = string.lower(name),
		}
	end
	return { Caption = caption, Start = start, Options = options }
end

-- Every mission at once, then each: opened with no level reached and no boss killed, or started over.
local function missions(): TSection
	local open = difficulties("UP TO", #MapsCore.DIFFICULTIES)
	local function give(word: string): TArgs
		return function(who: string, _: number, difficulty: any): { any }
			return { "mission", word, difficulty, who }
		end
	end
	local function take(word: string, about: string): TTake
		return {
			About = about,
			Verb = "START OVER",
			Command = "take",
			Args = function(who: string)
				return { "mission", word, who }
			end,
		}
	end
	local actions: { TAction } = {
		{
			Id = "Missions",
			Name = "ALL MISSIONS",
			About = "Opens every mission, up to the difficulty picked, whatever their level and the bosses they beat.",
			Verb = "UNLOCK",
			Icon = EIcons.DropPod,
			Accent = "Gold",
			Target = "Players",
			Choice = open,
			Held = "Missions",
			HeldKind = "Of",
			HeldMost = #PLAYED_MISSIONS,
			Command = "gift",
			Args = give("all"),
			Take = take("all", "Starts the whole story over: nothing done, beaten or bought in any mission."),
		},
	}
	for index, mission in PLAYED_MISSIONS do
		local word = string.lower(mission.Name)
		table.insert(actions, {
			Id = `Mission:{word}`,
			Name = MissionsCore.NameOf(mission),
			About = if index == 1
				then "Opens it up to the difficulty picked, with no boss to beat first."
				else "Opens it up to the difficulty picked, whatever their level. The missions before it are finished for them.",
			Verb = "UNLOCK",
			Icon = MISSION_ICONS[mission.Name] or EIcons.DropPod,
			Accent = mission.Accent,
			Target = "Players",
			Choice = open,
			Held = `Mission:{word}`,
			HeldKind = "Difficulty",
			Command = "gift",
			Args = give(word),
			Take = take(
				word,
				if index == #PLAYED_MISSIONS
					then "Starts it over: nothing done, beaten or bought in it."
					else "Starts it and every mission after it over: nothing done, beaten or bought in them."
			),
		})
	end

	return { Name = "MISSIONS", Actions = actions }
end

-- The index's pages, by their word in the `index` command, and what counts for each (IndexCore).
local INDEX_PAGES = table.freeze({
	{
		Word = "enemies",
		Name = "MONSTERS",
		Icon = EIcons.MonsterHorde,
		Accent = "Green",
		Pages = { "Monsters", "Bosses" },
	},
	{ Word = "events", Name = "EVENTS", Icon = EIcons.MeteorShower, Accent = "Gold", Pages = { "Events" } },
	{ Word = "potions", Name = "POTIONS", Icon = EIcons.Flask, Accent = "Violet", Pages = { "Potions" } },
	{ Word = "relics", Name = "RELICS", Icon = EIcons.RelicBloodMoonIdol, Accent = "Mythic", Pages = { "Relics" } },
	{ Word = "passives", Name = "PASSIVES", Icon = EIcons.UpgradeDamage, Accent = "Pink", Pages = { "Passives" } },
}) :: { { Word: string, Name: string, Icon: string, Accent: string, Pages: { string } } }

-- The index is the lobby's screen, and so is its command.
local function indexPages(): TSection
	local function page(word: string, name: string, icon: string, accent: string, most: number): TAction
		local what = if word == "all" then "the whole index" else "this page of the index"
		local function arguments(verb: string): TArgs
			return function(who: string)
				return { verb, word, who }
			end
		end
		return {
			Id = `Index:{word}`,
			Name = name,
			About = `Discovers {what}: each new one is revealed there, its prize to claim.`,
			Verb = "DISCOVER",
			Icon = icon,
			Accent = accent,
			Target = "Players",
			Held = `Index:{word}`,
			HeldKind = "Of",
			HeldMost = most,
			Command = "index",
			Args = arguments("discover"),
			Take = {
				About = `Forgets {what}, as if they never met any of it. Prizes claimed stay claimed.`,
				Verb = "FORGET",
				Command = "index",
				Args = arguments("forget"),
			},
		}
	end

	local actions = { page("all", "WHOLE INDEX", EIcons.MonsterBook, "Gold", IndexCore.TOTAL) }
	for _, spec in INDEX_PAGES do
		local most = 0
		for _, name in spec.Pages do
			most += #IndexCore.ByName[name].Entries
		end
		table.insert(actions, page(spec.Word, spec.Name, spec.Icon, spec.Accent, most))
	end
	table.insert(actions, {
		Id = "IndexReplay",
		Name = "REPLAY REVEALS",
		About = "Everything found is new again: each reveal plays as they open the index.",
		Verb = "REPLAY",
		Icon = EIcons.Replay,
		Accent = "Steel",
		Target = "Players",
		Command = "index",
		Args = function(who: string)
			return { "replay", who }
		end,
	})
	table.insert(actions, {
		Id = "IndexUnclaim",
		Name = "PRIZES BACK",
		About = "Every prize of the index waits to be claimed, and pays, again.",
		Verb = "PUT BACK",
		Icon = EIcons.GiftBox,
		Accent = "Steel",
		Target = "Players",
		Command = "index",
		Args = function(who: string)
			return { "unclaim", who }
		end,
	})

	return { Name = "INDEX", Actions = actions }
end

-- ============================== For whoever presses it ==============================

-- Runs stay on the boards whatever is pressed: to try a record, a trophy or an achievement.
local KEEP_SCORE: TAction = {
	Id = "KeepScore",
	Name = "KEEP SCORE",
	About = "Your runs count for leaderboards, records and achievements whatever you use here. Press it again to stop.",
	Verb = "SWITCH",
	Icon = EIcons.Trophy,
	Accent = "Gold",
	Target = "You",
	Command = "imacheater",
	Args = nothing,
}

-- A lucky dap for sure, alone or with a player. In a match, a boss to try it on too.
local function luckyDaps(isMatch: boolean): TSection
	local actions: { TAction } = {
		-- With nobody to answer: the blast and what it does to a boss are a real dap's.
		{
			Id = "DapNow",
			Name = "DAP NOW",
			About = if isMatch
				then "A copy of you runs in and daps you. SUPER takes a quarter off a boss, MEGA throws it out of the map."
				else "A copy of you runs in and daps you. In a match its blast hits the monsters too.",
			Verb = "DAP",
			Icon = EIcons.DapMega,
			Accent = "Mythic",
			Target = "You",
			Choice = {
				Caption = "HOW LUCKY",
				Start = 1,
				Options = {
					{ Word = "SUPER", Value = "super" },
					{ Word = "MEGA", Value = "mega" },
					{ Word = "PLAIN", Value = "plain" },
				},
			},
			IsWatched = true,
			Command = "emote",
			Args = function(_: string, _: number, luck: any)
				return { "dap", luck }
			end,
		},
		{
			Id = "NextDap",
			Name = "NEXT DAP",
			About = "Your next dap with a player is a lucky one for sure, whoever of you holds the hand out. Set it again for each.",
			Verb = "SET",
			Icon = EIcons.DapSuper,
			Accent = "Mythic",
			Target = "You",
			Choice = {
				Caption = "WHICH",
				Start = 1,
				Options = { { Word = "SUPER", Value = "super" }, { Word = "MEGA", Value = "mega" } },
			},
			Command = "emote",
			Args = function(_: string, _: number, luck: any)
				return { "luck", luck }
			end,
		},
	}
	if not isMatch then return { Name = "LUCKY DAPS", Actions = actions } end

	local enemyWords = wordsOf(EEnemiesIds)
	local options: { TOption } = {}
	for _, enemy in DataCore.Enemies.All do
		if not enemy.IsBoss or enemy.VersionOf then continue end
		table.insert(options, { Word = enemy.Boss.Title, Value = enemyWords[enemy.Id] })
	end
	table.insert(actions, {
		Id = "DapBoss",
		Name = "A BOSS TO DAP",
		About = "Brings a boss on to try them on. A mega one kills it, so bring another after.",
		Verb = "BRING ON",
		Icon = EIcons.BossSigil,
		Accent = "Mythic",
		Target = "Server",
		Choice = { Caption = "WHICH", Start = 1, Options = options },
		IsWatched = true,
		Command = "boss",
		Args = onlyChoice,
	})

	return { Name = "LUCKY DAPS", Actions = actions }
end

-- Each trick's word in the `trick` command, and what a press does.
local TRICKS = table.freeze({
	Roar = { Word = "roar", About = "Roars now." },
	BoneShield = { Word = "shield", About = "Grows its plate now." },
	Stomp = { Word = "stomp", About = "Stomps now." },
	Impale = { Word = "impale", About = "Its legs strike now, unfed." },
	SoulJar = { Word = "jar", About = "Opens now, unfilled." },
	Trophies = { Word = "trophy", About = "Hangs one more skull on it." },
	Service = { Word = "goober", About = "Throws you what you need now." },
	CrystalPull = { Word = "crystals", About = "Pulls its crystals home now." },
	Hatch = { Word = "hatch", About = "Fills it: the spiderlings hatch." },
	WarCall = { Word = "horn", About = "Fills it: it blows with a monster near." },
	Hoard = { Word = "hoard", About = "Fills it: it bursts and its coins rain." },
}) :: { [string]: { Word: string, About: string } }

-- The worn pieces' tricks, each set off on whoever presses: in a match, or in the lobby's shooting range.
local function equipmentTricks(isMatch: boolean): TSection
	local actions: { TAction } = {}
	for _, item in byRarity(DataCore.Equipment.All) do
		local trick = if item.Trick then TRICKS[item.Trick] else nil
		if not trick then continue end
		table.insert(actions, {
			Id = `Trick:{trick.Word}`,
			Name = string.upper(item.Name),
			About = `{trick.About} You have to be wearing it{if isMatch then "" else ", in the shooting range"}.`,
			Verb = "SET OFF",
			Icon = item.Icon,
			Accent = rarityOf(item),
			Tag = "TRICK",
			Target = "You",
			IsWatched = true,
			Command = "trick",
			Args = words(trick.Word),
		})
	end

	return { Name = "EQUIPMENT TRICKS", Actions = actions }
end

-- Stands in for what Roblox says of you: on, off, or Roblox's own word again.
local function standIn(command: string, name: string, about: string, icon: string): TAction
	return {
		Id = `StandIn:{command}`,
		Name = name,
		About = about,
		Verb = "SET",
		Icon = icon,
		Accent = "Steel",
		Target = "You",
		Choice = {
			Caption = "COUNT AS",
			Start = 1,
			Options = {
				{ Word = "ON", Value = "on" },
				{ Word = "OFF", Value = "off" },
				{ Word = "AS ROBLOX SAYS", Short = "REAL", Value = "reset" },
			},
		},
		Command = command,
		Args = onlyChoice,
	}
end

-- What a new player, a returning one or a paying one meets, tried on oneself.
local function tryOut(): TSection
	return {
		Name = "TRY ON YOURSELF",
		Actions = {
			{
				Id = "Tutorial",
				Name = "TUTORIAL",
				About = "Plays the tutorial again. Your Revolver, your Decoy's levels and your daily rewards go back to a new player's; its results alone change nothing.",
				Verb = "PLAY",
				Icon = EIcons.PlayCrest,
				Accent = "Green",
				Target = "You",
				Choice = {
					Caption = "FROM",
					Start = 1,
					Options = {
						{ Word = "THE LOBBY", Value = "on" },
						{ Word = "THE START", Value = "run" },
						{ Word = "ONLY ITS RESULTS", Short = "RESULTS", Value = "results" },
					},
				},
				IsDangerous = true,
				Command = "tutorial",
				Args = onlyChoice,
			},
			{
				Id = "TutorialEnd",
				Name = "END TUTORIAL",
				About = "Ends the lobby's part of the tutorial, its gifts not had.",
				Verb = "END",
				Icon = EIcons.Skip,
				Accent = "Grey",
				Target = "You",
				Command = "tutorial",
				Args = words("off"),
			},
			{
				Id = "ComeBack",
				Name = "DAYS AWAY",
				About = "Comes back as after this many days: 3 or more open WELCOME BACK, and the daily streak slips.",
				Verb = "AWAY FOR",
				Icon = EIcons.GiftBox,
				Accent = "Pink",
				Target = "You",
				Amount = count("DAYS", { 3, 7, 30 }, 365),
				Command = "comeback",
				Args = onlyAmount,
			},
			{
				Id = "Results",
				Name = "RUN RESULTS",
				About = "Shows the results of a made-up run. Nothing is paid.",
				Verb = "SHOW",
				Icon = EIcons.WaveTally,
				Accent = "Violet",
				Target = "You",
				Amount = { Min = 1, Max = 4, Start = 1, Picks = { 1, 2, 4 }, Caption = "SQUAD OF" },
				Command = "results",
				Args = onlyAmount,
			},
			{
				Id = "LevelRewards",
				Name = "LEVEL REWARDS",
				About = "Every level reward waits to be claimed, and pays, again.",
				Verb = "PUT BACK",
				Icon = EIcons.Rank,
				Accent = "Violet",
				Target = "You",
				Command = "levels",
				Args = words("reset"),
			},
			{
				Id = "AchievementsAgain",
				Name = "ACHIEVEMENTS AGAIN",
				About = "Plays every achievement you finished again, the next time you open their tab.",
				Verb = "REPLAY",
				Icon = EIcons.Trophy,
				Accent = "Gold",
				Target = "You",
				Command = "achievements",
				Args = words("unsee"),
			},
			{
				Id = "TitlesAgain",
				Name = "TITLES AGAIN",
				About = "Every title you own is NEW again, and told of on your next visit.",
				Verb = "REPLAY",
				Icon = EIcons.TitleBanner,
				Accent = "Gold",
				Target = "You",
				Command = "titles",
				Args = words("new"),
			},
			{
				Id = "InviteGift",
				Name = "INVITE GIFT",
				About = "Brings the surprise gift's toast in now, or forgets your invites so it can come again.",
				Verb = "DO IT",
				Icon = EIcons.InviteGift,
				Accent = "Pink",
				Target = "You",
				Choice = {
					Caption = "WHAT",
					Start = 1,
					Options = { { Word = "SHOW IT", Value = "offer" }, { Word = "FORGET IT", Value = "clear" } },
				},
				Command = "invite",
				Args = onlyChoice,
			},
			{
				Id = "Restock",
				Name = "MARKET RESTOCK",
				About = "Rolls your black market's cocoons again, for free.",
				Verb = "RESTOCK",
				Icon = EIcons.WebOfFortune,
				Accent = "Mythic",
				Target = "You",
				Command = "market",
				Args = words("restock"),
			},
			{
				Id = "StarterClock",
				Name = "STARTER PACK TIME",
				About = "Sets how long your Starter Pack is still offered. Take the pack in STORE first if you own it.",
				Verb = "LEAVE",
				Icon = EIcons.StarterCrate,
				Accent = "Gold",
				Target = "You",
				Amount = count("SECONDS", { 30, 3600, 86400 }, 432000),
				Command = "starterpack",
				Args = onlyAmount,
			},
			{
				Id = "FreeTrial",
				Name = "FREE TRIAL",
				About = "Ends your free trial of COLORS now, or forgets it so it can be tried again.",
				Verb = "DO IT",
				Icon = EIcons.StyleHat,
				Accent = "Pink",
				Target = "You",
				Choice = {
					Caption = "WHAT",
					Start = 1,
					Options = { { Word = "END IT", Value = "end" }, { Word = "FORGET IT", Value = "clear" } },
				},
				Command = "trials",
				Args = onlyChoice,
			},
			{
				Id = "Crown",
				Name = "CHAMPION CROWN",
				About = "Wears a leaderboard champion's crown and aura for a day, as its #1 does.",
				Verb = "WEAR",
				Icon = EIcons.Crown,
				Accent = "Gold",
				Target = "You",
				Choice = {
					Caption = "WHOSE",
					Start = 1,
					Options = {
						{ Word = "KILLS", Value = "kills" },
						{ Word = "WAVE", Value = "wave" },
						{ Word = "BOTH", Value = "both" },
						{ Word = "DONATIONS", Short = "MONEY", Value = "donations" },
						{ Word = "NONE", Value = "clear" },
					},
				},
				Command = "crown",
				Args = onlyChoice,
			},
			KEEP_SCORE,
			standIn("premium", "PREMIUM", "Counts you as Roblox Premium: the AFK world pays double.", EIcons.Star),
			standIn(
				"plus",
				"ROBLOX PLUS",
				"Counts you as a Roblox Plus member: the Plus weapon's offer.",
				EIcons.SpinPlus
			),
			standIn(
				"policy",
				"NO RANDOM ITEMS",
				"Counts you as somewhere paid random items aren't allowed: the shop, spins and brews.",
				EIcons.RoadBlock
			),
		},
	}
end

-- ============================== Kept for good ==============================

-- A thing given to keep and taken back: `gift` and `take` with its word in the console.
type TKept = {
	Id: string,
	Name: string,
	Icon: string,
	Accent: string | Color3,
	Tag: string?,
	About: string,
	TakeAbout: string,
	-- `gift`'s word for the kind, and for the thing (nil where the kind is one thing).
	Kind: string,
	Word: string?,
	HeldKind: THeldKind,
	HeldMost: number?,
	-- Given at a level picked up to this one (`level`), not `gift`'s.
	TopLevel: number?,
}

local function kept(spec: TKept): TAction
	local function arguments(who: string): { any }
		return if spec.Word then { spec.Kind, spec.Word, who } else { spec.Kind, who }
	end
	local top = spec.TopLevel
	local function leveled(who: string, level: number): { any }
		return { spec.Kind, spec.Word, level, who }
	end

	return {
		Id = spec.Id,
		Name = string.upper(spec.Name),
		About = spec.About,
		Verb = "GIVE",
		Icon = spec.Icon,
		Accent = spec.Accent,
		Tag = spec.Tag,
		Target = "Players",
		Amount = if top
			then { Min = 1, Max = top, Start = top, Picks = { 1, math.ceil(top / 2), top }, Caption = "LEVEL" }
			else nil,
		Held = spec.Id,
		HeldKind = spec.HeldKind,
		HeldMost = spec.HeldMost,
		Command = if top then "level" else "gift",
		Args = if top then leveled else arguments,
		Take = { About = spec.TakeAbout, Verb = "TAKE", Command = "take", Args = arguments },
	}
end

-- The weapons by tier, theirs to keep.
local function keptWeapons(): { TSection }
	local gunWords = wordsOf(EWeaponsIds)
	local sections: { TSection } = {}
	for _, gun in byRarity(DataCore.Weapons.All) do
		sections[gun.Tier] = sections[gun.Tier] or { Name = `TIER {gun.Tier} WEAPONS`, Actions = {} }
		table.insert(
			sections[gun.Tier].Actions,
			kept({
				Id = `Gun:{gunWords[gun.Id]}`,
				Name = gun.Name,
				Icon = `{gun.Icon}Even`,
				Accent = gun.Rarity,
				Tag = string.upper(gun.Rarity),
				About = "Theirs to keep, at the level picked: lower than now too.",
				TakeAbout = "Takes the weapon and its levels.",
				Kind = "weapon",
				Word = gunWords[gun.Id],
				HeldKind = "Level",
				TopLevel = LoadoutCore.MAX_LEVEL,
			})
		)
	end

	table.insert(sections, {
		Name = "WEAPON SKINS",
		Actions = {
			kept({
				Id = "GoldSkins",
				Name = "GOLD SKINS",
				Icon = EIcons.WeaponAk47GoldEven,
				Accent = "Gold",
				About = "Every weapon's gold skin, theirs to keep, as a donor of 10,000 Robux has them.",
				TakeAbout = "Takes every gold skin. Whoever donated enough for them gets them back.",
				Kind = "goldskins",
				HeldKind = "Owned",
			}),
		},
	})

	return sections
end

local function keptClasses(): TSection
	local classWords = wordsOf(EClassesIds)
	local actions = {}
	for _, class in byRarity(DataCore.Classes.All) do
		table.insert(
			actions,
			kept({
				Id = `Class:{classWords[class.Id]}`,
				Name = class.Name,
				Icon = class.Icon,
				Accent = rarityOf(class),
				Tag = string.upper(rarityOf(class)),
				About = "Theirs to keep, every ability at the level picked: lower than now too.",
				TakeAbout = "Takes the class and its abilities' levels.",
				Kind = "class",
				Word = classWords[class.Id],
				HeldKind = "Level",
				TopLevel = AbilitiesCore.MAX_LEVEL,
			})
		)
	end

	return { Name = "CLASSES", Actions = actions }
end

-- The class each plays, changed now: in a run too.
local function playAs(): TSection
	local classWords = wordsOf(EClassesIds)
	local actions = {}
	for _, class in byRarity(DataCore.Classes.All) do
		local word = classWords[class.Id]
		table.insert(actions, {
			Id = `Play:{word}`,
			Name = string.upper(class.Name),
			About = "They play it from now on, in a run too. Given first if it isn't theirs.",
			Verb = "PLAY",
			Icon = class.Icon,
			Accent = rarityOf(class),
			Tag = string.upper(rarityOf(class)),
			Target = "Players",
			Held = `Play:{word}`,
			HeldKind = "Playing",
			Command = "playas",
			Args = function(who: string)
				return { word, who }
			end,
		})
	end

	return { Name = "PLAY AS", Actions = actions }
end

-- Emotes for the wheel, and its next slot.
local function keptEmotes(): TSection
	local emoteWords = wordsOf(EEmotesIds)
	local actions = {}
	for _, emote in byRarity(DataCore.Emotes.All) do
		table.insert(
			actions,
			kept({
				Id = `Emote:{emoteWords[emote.Id]}`,
				Name = emote.Title,
				Icon = emote.Icon,
				Accent = emote.Rarity,
				Tag = string.upper(emote.Rarity),
				About = "An emote for their wheel, whatever earns it.",
				TakeAbout = "Takes an emote given here. One they earned stays.",
				Kind = "emote",
				Word = emoteWords[emote.Id],
				HeldKind = "Owned",
			})
		)
	end
	table.insert(actions, {
		Id = "EmoteSlot",
		Name = "WHEEL SLOT",
		About = "Opens the next slot of their emote wheel, for good.",
		Verb = "OPEN",
		Icon = EIcons.Emotes,
		Accent = "Gold",
		Target = "Players",
		Held = "EmoteSlots",
		HeldKind = "Of",
		HeldMost = EmotesCore.SLOTS,
		Command = "emote",
		Args = function(who: string)
			return { "slot", who }
		end,
	})

	return { Name = "EMOTES", Actions = actions }
end

local function keptTitles(): TSection
	local actions: { TAction } = {
		kept({
			Id = "Titles",
			Name = "ALL TITLES",
			Icon = EIcons.TitleBanner,
			Accent = "Gold",
			About = "Every title, whatever its goal.",
			TakeAbout = "Takes every title given here. Those they earned stay.",
			Kind = "title",
			Word = "all",
			HeldKind = "Of",
			HeldMost = #TitlesCore.TITLES,
		}),
	}
	for _, entry in TitlesCore.TITLES do
		local word = TitlesCore.WordOf(entry)
		table.insert(
			actions,
			kept({
				Id = `Title:{word}`,
				Name = entry.Name,
				Icon = EIcons.TitleBanner,
				Accent = entry.Rarity,
				Tag = string.upper(entry.Rarity),
				About = "A title to wear over their name, whatever its goal.",
				TakeAbout = "Takes a title given here. One they earned stays.",
				Kind = "title",
				Word = word,
				HeldKind = "Owned",
			})
		)
	end

	return { Name = "TITLES", Actions = actions }
end

local function keptGear(): { TSection }
	local function list(collection: { any }, ids: any, kind: string, prefix: string, what: string): { TAction }
		local itemWords = wordsOf(ids)
		local actions = {}
		for _, item in byRarity(collection) do
			local icon = item.Icon or item.Picture
			if not icon then continue end
			table.insert(
				actions,
				kept({
					Id = `{prefix}:{itemWords[item.Id]}`,
					Name = item.Name,
					Icon = icon,
					Accent = rarityOf(item),
					Tag = string.upper(rarityOf(item)),
					About = `A {what}, theirs to keep.`,
					TakeAbout = `Takes the {what}, off their body too.`,
					Kind = kind,
					Word = itemWords[item.Id],
					HeldKind = "Owned",
				})
			)
		end

		return actions
	end

	local cosmetics = list(DataCore.Cosmetics.All, ECosmeticsIds, "cosmetic", "Cosmetic", "cosmetic")
	table.insert(cosmetics, {
		Id = "OutfitSlot",
		Name = "OUTFIT SLOT",
		About = "Opens the next slot to save an outfit in, for good.",
		Verb = "OPEN",
		Icon = EIcons.Hanger,
		Accent = "Green",
		Target = "Players",
		Held = "OutfitSlots",
		HeldKind = "Of",
		HeldMost = EquipmentCore.OUTFITS,
		Command = "gear",
		Args = function(who: string)
			return { "slot", who }
		end,
	})

	return {
		{
			Name = "EQUIPMENT",
			Actions = list(DataCore.Equipment.All, EEquipmentIds, "gear", "Gear", "piece of equipment"),
		},
		{ Name = "COSMETICS", Actions = cosmetics },
		keptEmotes(),
		keptTitles(),
	}
end

local function keptShards(): TSection
	local shardWords = wordsOf(EShardsIds)
	local actions = {}
	for _, shard in DataCore.Shards.All do
		local word = shardWords[shard.Id]
		local amount = count("HOW MANY", { 10, 100, 1000 }, 100000)
		local function arguments(who: string, many: number): { any }
			return { "shards", word, many, who }
		end
		table.insert(actions, {
			Id = `Shards:{word}`,
			Name = `{string.upper(shard.Name)} SHARDS`,
			About = "Shards for the Mutation Lab and the Web of Fortune.",
			Verb = "GIVE",
			Icon = shard.Icon,
			Accent = shard.Color,
			Target = "Players",
			Amount = amount,
			Held = `Shards:{word}`,
			HeldKind = "Count",
			Command = "gift",
			Args = arguments,
			Take = {
				About = "Takes shards of this kind.",
				Verb = "TAKE",
				Amount = taken(amount),
				Command = "take",
				Args = arguments,
			},
		})
	end

	return { Name = "SHARDS", Actions = actions }
end

local function keptPotions(): TSection
	local potionWords = wordsOf(EPotionsIds)
	-- In ladder order, after `first`: a brew's roll to give, any of them to take.
	local function rarities(first: string): TChoice
		local options: { TOption } = { { Word = first, Value = "random" } }
		for name, rarity in ERarities :: { [string]: number } do
			options[rarity + 1] = { Word = string.upper(name), Value = string.lower(name) }
		end
		return { Caption = "RARITY", Start = 1, Options = options }
	end

	local actions = {}
	for _, potion in DataCore.Potions.All do
		local word = potionWords[potion.Id]
		local amount = count("HOW MANY", { 1, 3, 10 }, 50)
		local function arguments(who: string, many: number, rarity: any): { any }
			return { "potion", word, rarity, many, who }
		end
		table.insert(actions, {
			Id = `Potion:{word}`,
			Name = string.upper(potion.Name),
			About = "Potions for the Mutation Lab's slots, as if brewed.",
			Verb = "GIVE",
			Icon = potion.Icon,
			Accent = DataCore.Shards.ById[potion.Shards[1]].Color,
			Target = "Players",
			Amount = amount,
			Choice = rarities("RANDOM"),
			Held = `Potion:{word}`,
			HeldKind = "Count",
			Command = "gift",
			Args = arguments,
			Take = {
				About = "Takes these potions, the newest first.",
				Verb = "TAKE",
				Amount = taken(count("HOW MANY", { 1, 3, 10 }, 1000)),
				Choice = rarities("ANY"),
				Command = "take",
				Args = arguments,
			},
		})
	end

	return { Name = "POTIONS", Actions = actions }
end

-- The store's bundles, passes and packs, for nothing. Each passes its picture by its Name: an offer's own is drawn live
-- in the shop.
local OFFER_ICONS = table.freeze({
	SharkLauncher = { EIcons.WeaponSharkLauncherEven, "Mythic" },
	MinotaurBundle = { EIcons.ClassMinotaur, "Legendary" },
	DragonBundle = { EIcons.ClassDragon, "Mythic" },
	LichBundle = { EIcons.ClassLich, "Legendary" },
	GargoyleBundle = { EIcons.ClassGargoyle, "Epic" },
	BogMonsterBundle = { EIcons.ClassMandrake, "Rare" },
	WitchBundle = { EIcons.ClassWitch, "Uncommon" },
	SlimeBundle = { EIcons.ClassSlime, "Common" },
	StarterPack = { EIcons.StarterCrate, "Gold" },
	ArsenalBundle = { EIcons.ArsenalCase, "Steel" },
	GemsSmall = { EIcons.GemTrio, "Steel" },
	GemsMedium = { EIcons.GemPouch, "Steel" },
	GemsLarge = { EIcons.GemHeap, "Steel" },
	GemsHuge = { EIcons.GemChest, "Steel" },
	GemsMega = { EIcons.GemVault, "Steel" },
	Vip = { EIcons.Crown, "Gold" },
	DoubleGems = { EIcons.GemDouble, "Steel" },
	DoubleXp = { EIcons.XpWings, "Violet" },
	DoubleShards = { EIcons.ShardDouble, "Gold" },
	ExtraSpin = { EIcons.SpinPlus, "Pink" },
	Luck = { EIcons.Clover, "Green" },
	PotionSlot = { EIcons.PotionRack, "Violet" },
	ExtraBrew = { EIcons.Cauldron, "Green" },
	LevelPass = { EIcons.Rank, "Pink" },
	Colors = { EIcons.StyleHat, "Pink" },
}) :: { [string]: { string } }

local function store(): { TSection }
	local bundles: TSection = { Name = "BUNDLES", Actions = {} }
	local passes: TSection = { Name = "PASSES AND SLOTS", Actions = {} }
	local packs: TSection = { Name = "GEM PACKS", Actions = {} }
	for _, offer in ShopCore.OFFERS do
		-- A slot has a card of its own (OutfitSlot, EmoteSlot).
		if offer.HasOwnGrant then continue end
		local look = OFFER_ICONS[offer.Name] or { EIcons.ShoppingBag, "Pink" }
		local isPack = offer.GamePassId == 0 and offer.Section == "Gems"
		local section = if offer.Section == "Gems" then packs elseif offer.Section == "Passes" then passes else bundles
		local action = kept({
			Id = `Offer:{string.lower(offer.Name)}`,
			Name = ShopCore.FullTitle(offer),
			Icon = look[1],
			Accent = look[2],
			About = if section == passes
				then "The pass for free, theirs for good."
				elseif isPack then "The Gems of this pack, for free."
				else "The whole bundle for free, with everything in it.",
			TakeAbout = if section == passes
				then "Takes the pass. One they bought comes back when they rejoin."
				else "Takes the bundle and what came in it, not its Gems. One they bought comes back when they rejoin.",
			Kind = "offer",
			Word = string.lower(offer.Name),
			HeldKind = "Owned",
		})
		if isPack then
			-- Gems are Gems: GEMS takes them.
			action.Take = nil
			action.Held = nil
		end
		table.insert(section.Actions, action)
	end

	return { bundles, passes, packs }
end

local function careful(...: TAction): TSection
	return { Name = "CAREFUL", Actions = { ... } }
end

local function matchPlayer(): TTab
	return {
		Word = "PLAYER",
		Icon = EIcons.GiftBox,
		HasProfile = true,
		Sections = {
			{
				Name = "GIVE",
				Actions = {
					{
						Id = "Gold",
						Name = "GOLD",
						About = "Gold to spend in this run.",
						Verb = "GIVE",
						Icon = EIcons.GoldCoin,
						Accent = "Gold",
						Target = "Players",
						Amount = count("HOW MUCH", { 1000, 10000, 100000 }, 10000000),
						Held = "Gold",
						HeldKind = "Count",
						Command = "gold",
						Args = amountThenWho,
						Take = {
							About = "Takes Gold they have in this run.",
							Verb = "TAKE",
							Amount = taken(count("HOW MUCH", { 1000, 10000, 100000 }, 2 ^ 32 - 1)),
							Command = "gold",
							Args = function(who: string, amount: number)
								return { -amount, who }
							end,
						},
					},
					{
						Id = "GoldPack",
						Name = "GOLD PACK",
						About = "A Gold pack as if they had bought it, with its show.",
						Verb = "GIVE",
						Icon = EIcons.GoldSack,
						Accent = "Gold",
						Target = "Players",
						Choice = {
							Caption = "WHICH",
							Start = 1,
							Options = { { Word = "$1,000", Value = 1000 }, { Word = "$99,999", Value = 99999 } },
						},
						Command = "goldpack",
						Args = function(who: string, _: number, gold: any)
							return { gold, who }
						end,
					},
					GEMS,
					LEVELS,
					{
						Id = "Upgrades",
						Name = "UPGRADES",
						About = "Hands of upgrade cards. The upgrade pod brings them.",
						Verb = "GIVE",
						Icon = EIcons.UpgradeOvercharge,
						Accent = "Pink",
						Target = "Players",
						Amount = count("HANDS", { 1, 2, 5 }, 10),
						Command = "upgrade",
						Args = function(who: string, amount: number)
							return { who, amount }
						end,
						Take = {
							About = "Takes every upgrade they picked in this run.",
							Verb = "TAKE ALL",
							Command = "stat",
							Args = function(who: string)
								return { "clear", who }
							end,
						},
					},
					EVERYTHING,
				},
			},
			missions(),
			playAs(),
			orders(),
			achievements(),
			{
				Name = "HELP",
				Actions = {
					{
						Id = "Heal",
						Name = "HEAL",
						About = "Back to full health.",
						Verb = "HEAL",
						Icon = EIcons.HealthKit,
						Accent = "Green",
						Target = "Players",
						Command = "heal",
						Args = onlyWho,
					},
					{
						Id = "Revive",
						Name = "REVIVE",
						About = "Back on their feet where they fell.",
						Verb = "REVIVE",
						Icon = EIcons.Revive,
						Accent = "Green",
						Target = "Players",
						Command = "revive",
						Args = onlyWho,
					},
					{
						Id = "Ultimate",
						Name = "ULTIMATE",
						About = "Fills their ultimate, ready to use.",
						Verb = "FILL",
						Icon = EIcons.UltimateBurst,
						Accent = "Violet",
						Target = "Players",
						Command = "ult",
						Args = onlyWho,
					},
					{
						Id = "NoCooldowns",
						Name = "NO COOLDOWNS",
						About = "Abilities cost nothing and come back at once, and the ultimate is full again as soon as it ends.",
						Verb = "TURN ON",
						Icon = EIcons.UpgradeHaste,
						Accent = "Violet",
						Target = "Players",
						Held = "NoCooldowns",
						HeldKind = "On",
						Command = "cooldowns",
						Args = function(who: string)
							return { "off", who }
						end,
					},
					{
						Id = "CooldownsBack",
						Name = "COOLDOWNS BACK",
						About = "Abilities cost and wait as normal again.",
						Verb = "TURN ON",
						Icon = EIcons.Stopwatch,
						Accent = "Grey",
						Target = "Players",
						Command = "cooldowns",
						Args = function(who: string)
							return { "on", who }
						end,
					},
					{
						Id = "GodOn",
						Name = "GOD MODE ON",
						About = "Nothing hurts them until you turn it off.",
						Verb = "TURN ON",
						Icon = EIcons.UpgradeArmor,
						Accent = "Gold",
						Target = "Players",
						Command = "god",
						Args = function(who: string)
							return { who, "on" }
						end,
					},
					{
						Id = "GodOff",
						Name = "GOD MODE OFF",
						About = "Monsters can hurt them again.",
						Verb = "TURN OFF",
						Icon = EIcons.Skull,
						Accent = "Grey",
						Target = "Players",
						Command = "god",
						Args = function(who: string)
							return { who, "off" }
						end,
					},
				},
			},
			movePlayers(),
			careful({
				Id = "Down",
				Name = "DOWN",
				About = "Downs them as a monster would. With nobody left standing, the run ends.",
				Verb = "DOWN",
				Icon = EIcons.SkullPlain,
				Accent = "Mythic",
				Target = "Players",
				IsDangerous = true,
				Command = "kill",
				Args = onlyWho,
			}, KICK, BAN, BAN_BY_NAME, UNBAN, OFF_BOARDS, ON_BOARDS, SAVE_BACKUP, DROP_BACKUP, RESET),
		},
	}
end

local function lobbyPlayer(): TTab
	return {
		Word = "PLAYER",
		Icon = EIcons.GiftBox,
		HasProfile = true,
		Sections = {
			{ Name = "GIVE", Actions = { GEMS, LEVELS, EVERYTHING } },
			missions(),
			playAs(),
			orders(),
			achievements(),
			indexPages(),
			keptShards(),
			movePlayers(),
			careful(KICK, BAN, BAN_BY_NAME, UNBAN, OFF_BOARDS, ON_BOARDS, SAVE_BACKUP, DROP_BACKUP, RESET),
			tryOut(),
			luckyDaps(false),
			{ Name = "BENCHMARK", Actions = { BENCH } },
		},
	}
end

-- ============================== Things ==============================

-- The weapons by tier, in their hands for this run.
local function runWeapons(): { TSection }
	local gunWords = wordsOf(EWeaponsIds)
	local sections: { TSection } = {}
	for _, gun in byRarity(DataCore.Weapons.All) do
		sections[gun.Tier] = sections[gun.Tier] or { Name = `TIER {gun.Tier} WEAPONS`, Actions = {} }
		table.insert(sections[gun.Tier].Actions, {
			Id = `Hold:{gunWords[gun.Id]}`,
			Name = string.upper(gun.Name),
			About = "In their hands now, until they buy their next weapon.",
			Verb = "GIVE",
			Icon = `{gun.Icon}Even`,
			Accent = gun.Rarity,
			Tag = string.upper(gun.Rarity),
			Target = "Players",
			Held = `Hold:{gunWords[gun.Id]}`,
			HeldKind = "Owned",
			Command = "weapon",
			Args = function(who: string)
				return { "give", gunWords[gun.Id], who }
			end,
		})
	end

	return sections
end

local function relics(): { TSection }
	local relicWords = wordsOf(ERelicsIds)
	local sections: { TSection } = {
		{
			Name = "LUCKY RELICS",
			Actions = {
				{
					Id = "Relic:random",
					Name = "RANDOM RELIC",
					About = "Rolled with treasure hunt odds.",
					Verb = "GIVE",
					Icon = EIcons.Dice,
					Accent = "Pink",
					Target = "Players",
					Amount = count("HOW MANY", { 1, 3, 10 }, 50),
					Command = "relic",
					Args = function(who: string, amount: number)
						return { "give", "random", amount, who }
					end,
					Take = {
						About = "Takes every relic they have.",
						Verb = "TAKE ALL",
						Command = "relic",
						Args = function(who: string)
							return { "clear", who }
						end,
					},
				},
			},
		},
	}
	local sectionOf: { [string]: TSection } = {}
	for _, relic in byRarity(DataCore.Relics.All) do
		local rarity = rarityOf(relic)
		local section = sectionOf[rarity]
		if not section then
			section = { Name = `{string.upper(rarity)} RELICS`, Actions = {} }
			sectionOf[rarity] = section
			table.insert(sections, section)
		end
		table.insert(section.Actions, {
			Id = `Relic:{relicWords[relic.Id]}`,
			Name = string.upper(relic.Name),
			About = "A relic for this run. Copies stack.",
			Verb = "GIVE",
			Icon = relic.Icon,
			Accent = rarity,
			Tag = string.upper(rarity),
			Target = "Players",
			Amount = count("COPIES", { 1, 3, 10 }, 50),
			Held = `Relic:{relicWords[relic.Id]}`,
			HeldKind = "Count",
			Command = "relic",
			Args = function(who: string, amount: number)
				return { "give", relicWords[relic.Id], amount, who }
			end,
			Take = {
				About = "Takes every copy they have.",
				Verb = "TAKE ALL",
				Command = "relic",
				Args = function(who: string)
					return { "take", relicWords[relic.Id], who }
				end,
			},
		})
	end

	return sections
end

-- The passives' sections and their colours, then each passive's section, picture and what a press sets for a count (a
-- share is a percentage: PASSIVE_SHARE). One missing is in the last section with a plain picture: every passive is on
-- the panel by itself.
local PASSIVE_SECTIONS = table.freeze({
	{ Name = "BODY PASSIVES", Accent = "Green" },
	{ Name = "DAMAGE PASSIVES", Accent = "Mythic" },
	{ Name = "SHOT PASSIVES", Accent = "Pink" },
	{ Name = "ABILITY PASSIVES", Accent = "Violet" },
	{ Name = "LOOT PASSIVES", Accent = "Gold" },
	{ Name = "OTHER PASSIVES", Accent = "Steel" },
})
type TPassiveLook = { Section: number, Icon: string, Amount: TAmount? }
local PASSIVE_LOOKS: { [string]: TPassiveLook } = {
	MaxHealth = { Section = 1, Icon = EIcons.HealthKit, Amount = count("HP", { 50, 100, 500 }, 100000) },
	Armor = { Section = 1, Icon = EIcons.UpgradeArmor },
	Regeneration = {
		Section = 1,
		Icon = EIcons.UpgradeRegeneration,
		Amount = count("HP A SECOND", { 1, 5, 20 }, 10000),
	},
	Lifesteal = { Section = 1, Icon = EIcons.UpgradeLifesteal, Amount = count("HP A KILL", { 1, 5, 20 }, 10000) },
	WalkSpeed = { Section = 1, Icon = EIcons.UpgradeSpeed },
	DefenseHealth = { Section = 1, Icon = EIcons.DefenseHealth },
	Damage = { Section = 2, Icon = EIcons.UpgradeDamage },
	FireRate = { Section = 2, Icon = EIcons.UpgradeFireRate },
	CritChance = { Section = 2, Icon = EIcons.CritChance },
	CritDamage = { Section = 2, Icon = EIcons.CritDamage },
	BossDamage = { Section = 2, Icon = EIcons.BossDamage },
	FreshDamage = { Section = 2, Icon = EIcons.FreshDamage },
	BulletDamage = { Section = 2, Icon = EIcons.BulletDamage },
	BlastDamage = { Section = 2, Icon = EIcons.BlastDamage },
	FireDamage = { Section = 2, Icon = EIcons.FireDamage },
	PoisonDamage = { Section = 2, Icon = EIcons.PoisonDamage },
	PoisonRamp = { Section = 2, Icon = EIcons.PoisonRamp },
	LightningDamage = { Section = 2, Icon = EIcons.LightningDamage },
	SoundDamage = { Section = 2, Icon = EIcons.SoundDamage },
	MeleeDamage = { Section = 2, Icon = EIcons.MeleeDamage },
	BeamDamage = { Section = 2, Icon = EIcons.BeamDamage },
	ArcaneDamage = { Section = 2, Icon = EIcons.ArcaneDamage },
	IceDamage = { Section = 2, Icon = EIcons.IceDamage },
	Area = { Section = 3, Icon = EIcons.AreaWider },
	Pierce = { Section = 3, Icon = EIcons.Pierce, Amount = count("HOW MANY", { 1, 3, 10 }, 100) },
	Pellets = { Section = 3, Icon = EIcons.ShotgunShell, Amount = count("HOW MANY", { 1, 3, 10 }, 50) },
	Shove = { Section = 3, Icon = EIcons.Shove },
	ShotSpeed = { Section = 3, Icon = EIcons.ShotSpeed },
	Duration = { Section = 3, Icon = EIcons.Hourglass },
	Charge = { Section = 3, Icon = EIcons.BigMoveCharge, Amount = count("SHOTS", { 1, 3, 10 }, 100) },
	Haste = { Section = 4, Icon = EIcons.UpgradeHaste },
	UltimateCharge = { Section = 4, Icon = EIcons.UltimateBurst },
	Discount = { Section = 4, Icon = EIcons.UpgradeDiscount },
	KillGold = { Section = 5, Icon = EIcons.UpgradeGreed },
	Gems = { Section = 5, Icon = EIcons.GemPile },
	JackpotChance = { Section = 5, Icon = EIcons.SlotMachine },
	DropLuck = { Section = 5, Icon = EIcons.Horseshoe },
}
table.freeze(PASSIVE_LOOKS)
-- A share's percentage: 10 is +10%.
local PASSIVE_SHARE: TAmount = count("PERCENT", { 10, 50, 100 }, 1000)

-- "MaxHealth" -> "MAX HEALTH".
local function spaced(name: string): string
	return string.upper((string.gsub(name, "(%l)(%u)", "%1 %2")))
end

-- The passives set by hand for this run (`passive`), on top of their cards, equipment and relics.
local function passiveSections(): { TSection }
	local sections: { TSection } = {}
	for index, section in PASSIVE_SECTIONS do
		sections[index] = { Name = section.Name, Actions = {} }
	end
	for _, info in PassivesCore.PASSIVES do
		local look = PASSIVE_LOOKS[info.Name] or { Section = #PASSIVE_SECTIONS, Icon = EIcons.UpgradeOvercharge }
		local word = string.lower(info.Name)
		local what = string.lower(info.Words)
		table.insert(sections[look.Section].Actions, {
			Id = `Passive:{word}`,
			Name = spaced(info.Name),
			About = if info.IsLess
				then `Cuts their {what} by this much, on top of cards, equipment and relics, until they leave.`
				else `Adds this to their {what}, on top of cards, equipment and relics, until they leave.`,
			Verb = "SET",
			Icon = look.Icon,
			Accent = PASSIVE_SECTIONS[look.Section].Accent,
			Target = "Players",
			Amount = if info.IsShare then PASSIVE_SHARE else look.Amount or count("HOW MANY", { 1, 5, 10 }, 1000),
			Held = `Passive:{word}`,
			HeldKind = if info.IsShare then "Share" else "Count",
			Command = "passive",
			Args = function(who: string, amount: number)
				return { word, if info.IsShare then amount / 100 else amount, who }
			end,
			Take = {
				About = "Takes off what was set here. Cards, equipment and relics stay.",
				Verb = "CLEAR",
				Command = "passive",
				Args = function(who: string)
					return { word, 0, who }
				end,
			},
		})
	end

	local filled = {}
	for _, section in sections do
		if #section.Actions > 0 then table.insert(filled, section) end
	end

	return filled
end

-- What a player holds for this run alone.
local function loot(): TTab
	local sections = runWeapons()
	for _, section in relics() do
		table.insert(sections, section)
	end
	for _, section in passiveSections() do
		table.insert(sections, section)
	end

	return { Word = "LOOT", Icon = EIcons.Rifle, Sections = sections }
end

-- A move's clip named in words: "PounceCrouch" -> "POUNCE", "Barrage4" -> "BARRAGE 4".
local function moveName(clip: string): string
	local name = clip
	for _, part in { "Windup", "Sink", "Crouch", "Rise" } do
		name = string.gsub(name, `{part}$`, "")
	end
	return (string.gsub(spaced(name), "(%a)(%d)", "%1 %2"))
end

-- Every move of the bosses', a section a boss with its other versions' own moves after its own (they come later in All),
-- and dying to the one up.
local function bossMoves(): { TSection }
	local sections: { TSection } = {}
	local sectionOf: { [number]: TSection } = {}
	local known: { [string]: boolean } = {}
	for _, enemy in DataCore.Enemies.All do
		if not enemy.IsBoss then continue end
		local family = enemy.VersionOf or enemy.Id
		local section = sectionOf[family]
		if not section then
			section = { Name = `{enemy.Boss.Title} MOVES`, Actions = {} }
			sectionOf[family] = section
			table.insert(sections, section)
		end
		for _, attack in enemy.Attacks do
			local clip = attack.AnimationName
			if not clip or known[clip] then continue end
			known[clip] = true
			local word = string.lower(clip)
			table.insert(section.Actions, {
				Id = `Move:{word}`,
				Name = moveName(clip),
				About = if enemy.VersionOf
					then `The {enemy.Name} up makes this move next.`
					else "The boss up makes this move next, however far you are.",
				Verb = "DO IT",
				Icon = enemy.IndexIcon or enemy.Boss.Icon,
				Accent = "Mythic",
				Target = "Server",
				IsWatched = true,
				Command = "bossmove",
				Args = words(word),
			})
		end
	end

	table.insert(sections, {
		Name = "BOSS EXECUTION",
		Actions = {
			{
				Id = "Execution",
				Name = "EXECUTION",
				About = "You die to the boss up, to see its execution. Alone, the run ends.",
				Verb = "DIE",
				Icon = EIcons.SkullPlain,
				Accent = "Mythic",
				Target = "You",
				IsDangerous = true,
				IsWatched = true,
				Command = "execute",
				Args = nothing,
			},
		},
	})

	return sections
end

-- Every monster the Index knows, and a boss's other versions, each with a picture of its own (the rest are events'
-- props, which their events bring on).
local function monsters(): TTab
	local enemyWords = wordsOf(EEnemiesIds)
	local bodies, bosses = {}, {}
	for _, enemy in DataCore.Enemies.All do
		local icon = enemy.IndexIcon or (if enemy.VersionOf and enemy.Boss then enemy.Boss.Icon else nil)
		if not icon then continue end
		local word = enemyWords[enemy.Id]
		table.insert(if enemy.IsBoss then bosses else bodies, {
			Id = `Monster:{word}`,
			Name = string.upper(enemy.Name),
			About = if enemy.IsBoss
				then "Comes on as its wave brings it: its stage, its intro, its fight."
				else "Comes out of the ground round you.",
			Verb = if enemy.IsBoss then "BRING ON" else "SPAWN",
			Icon = icon,
			Accent = if enemy.IsBoss then "Mythic" else "Green",
			Tag = if enemy.IsBoss then "BOSS" else nil,
			Target = "Server",
			Amount = if enemy.IsBoss then nil else count("HOW MANY", { 1, 5, 20 }, 50),
			IsWatched = enemy.IsBoss,
			Command = if enemy.IsBoss then "boss" else "enemy",
			Args = if enemy.IsBoss
				then words(word)
				else function(_: string, amount: number)
					return { "spawn", word, amount }
				end,
		})
	end

	local sections: { TSection } = {
		{ Name = "BOSSES", Actions = bosses },
		{ Name = "MONSTERS", Actions = bodies },
	}
	for _, section in bossMoves() do
		table.insert(sections, section)
	end
	table.insert(sections, {
		Name = "CAREFUL",
		Actions = {
			{
				Id = "ClearMonsters",
				Name = "CLEAR MONSTERS",
				About = "Removes every monster alive.",
				Verb = "CLEAR",
				Icon = EIcons.Bomb,
				Accent = "Mythic",
				Target = "Server",
				IsDangerous = true,
				Command = "enemy",
				Args = words("clear"),
			},
		},
	})

	return { Word = "MONSTERS", Icon = EIcons.MonsterHorde, Sections = sections }
end

-- Each event's word in the `event` command.
local EVENT_WORDS = table.freeze({
	[EEventsIds.GoldZombie] = "gold",
	[EEventsIds.GemZombie] = "gem",
	[EEventsIds.CursedTotem] = "totem",
	[EEventsIds.TreasureHunt] = "hunt",
	[EEventsIds.MeteorShower] = "meteor",
	[EEventsIds.GemDrill] = "drill",
	[EEventsIds.HotPotato] = "potato",
	[EEventsIds.BoulderRun] = "boulder",
	[EEventsIds.CrystalSiege] = "siege",
	[EEventsIds.Crusher] = "crusher",
}) :: { [number]: string }

-- What is done to the mission a run is on, by its word in the `mission` command.
local MISSION_STEPS = table.freeze({
	{
		Word = "next",
		Name = "NEXT STAGE",
		About = "Ends the stage on as done (it pays nobody), or brings the next one now.",
		Verb = "SKIP",
		Icon = EIcons.Skip,
		Accent = "Green",
	},
	{
		Word = "fuel",
		Name = "FUEL OR KEY",
		About = "One cell for Guard the Drill's drill, or one piece of Rescue Bravo's key.",
		Verb = "ADD ONE",
		Icon = EIcons.EnergyBolt,
		Accent = "Gold",
	},
	{
		Word = "down",
		Name = "BREAK DRILL",
		About = "Guard the Drill's drill breaks down now.",
		Verb = "BREAK",
		Icon = EIcons.Warning,
		Accent = "Mythic",
	},
	{
		Word = "crack",
		Name = "CRACK ARMOR",
		About = "The Crystal T-Rex loses its next piece of armor. It has to be out.",
		Verb = "CRACK",
		Icon = EIcons.MeteorCrystal,
		Accent = "Mythic",
	},
	{
		Word = "clear",
		Name = "NO MISSION",
		About = "Takes the mission off: the run is its waves alone.",
		Verb = "CLEAR",
		Icon = EIcons.Trash,
		Accent = "Grey",
	},
}) :: { { Word: string, Name: string, About: string, Verb: string, Icon: string, Accent: string } }

-- The run given a mission, with what is done to the one it is on; and the run started over on one.
local function runMissions(): (TSection, TSection)
	local now: { TAction }, again: { TAction } = {}, {}
	for _, mission in PLAYED_MISSIONS do
		local word = string.lower(mission.Name)
		local name = MissionsCore.NameOf(mission)
		local icon = MISSION_ICONS[mission.Name] or EIcons.DropPod
		table.insert(now, {
			Id = `RunMission:{word}`,
			Name = name,
			About = "The run plays this mission from now on, its own boss with it.",
			Verb = "START",
			Icon = icon,
			Accent = mission.Accent,
			Target = "Server",
			Command = "mission",
			Args = words(word),
		})
		table.insert(again, {
			Id = `RestartMission:{word}`,
			Name = name,
			About = "Starts the run over from wave 1 on this mission, its opening scene first. The map stays.",
			Verb = "RESTART",
			Icon = icon,
			Accent = mission.Accent,
			Target = "Server",
			IsDangerous = true,
			Command = "restart",
			Args = words(word),
		})
	end

	for _, step in MISSION_STEPS do
		table.insert(now, {
			Id = `MissionStep:{step.Word}`,
			Name = step.Name,
			About = step.About,
			Verb = step.Verb,
			Icon = step.Icon,
			Accent = step.Accent,
			Target = "Server",
			Command = "mission",
			Args = words(step.Word),
		})
	end
	table.insert(now, {
		Id = "SureArmor",
		Name = "SURE ARMOR",
		About = "Your next completed mission gives a piece of Bravo's armor you lack.",
		Verb = "MAKE SURE",
		Icon = EIcons.LookBravoVest,
		Accent = "Common",
		Target = "You",
		Command = "mission",
		Args = words("armor"),
	})

	return { Name = "MISSION", Actions = now }, { Name = "RUN OVER ON A MISSION", Actions = again }
end

-- The bosses' story scenes, by the first word of each in EStoryScenes, then each one's last word.
local SCENES = table.freeze({
	{
		Word = "queen",
		Name = "SPIDER QUEEN",
		Icon = EIcons.EnemySpiderQueen,
		Ends = "ending",
		About = "Plays a scene of Break the Crystals. In the Spider Cave alone.",
	},
	{
		Word = "red",
		Name = "RED QUEEN",
		Icon = EIcons.RedQueen,
		Ends = "ending",
		About = "Plays a scene of Guard the Drill. In the Spider Cave alone.",
	},
	{
		Word = "broken",
		Name = "BROKEN T-REX",
		Icon = EIcons.BrokenTRex,
		Ends = "ending",
		About = "Plays a scene of Rescue Bravo, the run left as it is.",
	},
	{
		Word = "crystal",
		Name = "CRYSTAL T-REX",
		Icon = EIcons.CrystalTRex,
		Ends = "death",
		About = "Plays a scene of Defeat the T-Rex, the run left as it is.",
	},
}) :: { { Word: string, Name: string, Icon: string, Ends: string, About: string } }

local function storyScenes(): TSection
	local actions: { TAction } = {}
	for _, scene in SCENES do
		table.insert(actions, {
			Id = `Scene:{scene.Word}`,
			Name = scene.Name,
			About = scene.About,
			Verb = "PLAY",
			Icon = scene.Icon,
			Accent = "Mythic",
			Target = "Server",
			Choice = {
				Caption = "SCENE",
				Start = 1,
				Options = {
					{ Word = "OPENING", Value = "opening" },
					{ Word = "ENTRANCE", Value = "entrance" },
					{ Word = "ENDING", Value = scene.Ends },
				},
			},
			IsWatched = true,
			Command = "mission",
			Args = function(_: string, _: number, part: any)
				return { "scene", scene.Word .. part }
			end,
		})
	end
	table.insert(actions, {
		Id = "Scene:bravohug",
		Name = "GROUP HUG",
		About = "Plays the four's hug at the end of Rescue Bravo.",
		Verb = "PLAY",
		Icon = EIcons.BravoHead,
		Accent = "Green",
		Target = "Server",
		IsWatched = true,
		Command = "mission",
		Args = words("scene", "bravohug"),
	})

	return { Name = "STORY SCENES", Actions = actions }
end

-- What the run sells, for nothing, to whoever presses.
local function runShops(): TSection
	local function free(
		id: string,
		name: string,
		about: string,
		verb: string,
		icon: string,
		accent: string,
		command: string,
		word: string
	): TAction
		return {
			Id = id,
			Name = name,
			About = about,
			Verb = verb,
			Icon = icon,
			Accent = accent,
			Target = "You",
			Command = command,
			Args = words(word),
		}
	end

	return {
		Name = "CHESTS AND SHOPS",
		Actions = {
			{
				Id = "PlaceChest",
				Name = "CHEST",
				About = "Puts a chest for sale in front of you.",
				Verb = "PLACE",
				Icon = EIcons.TreasureChest,
				Accent = "Gold",
				Target = "You",
				Choice = {
					Caption = "KIND",
					Start = 1,
					Options = {
						{ Word = "WOODEN", Value = 1 },
						{ Word = "RARE", Value = 2 },
						{ Word = "EPIC", Value = 3 },
						{ Word = "LEGENDARY", Short = "LEGEND", Value = 4 },
					},
				},
				Command = "chest",
				Args = function(_: string, _: number, grade: any)
					return { grade, true }
				end,
			},
			free(
				"MythicChest",
				"MYTHIC CHEST",
				"The trader's Mythic Chest, as if you had paid for it.",
				"GIVE",
				EIcons.TreasureHunt,
				"Mythic",
				"shop",
				"chest"
			),
			free(
				"AbilityCharge",
				"BOUGHT ABILITY",
				"One of the abilities the trader sells, under your Gold.",
				"GIVE",
				EIcons.AbilityCast,
				"Violet",
				"shop",
				"charge"
			),
			free(
				"PadClimb",
				"BETTER OFFER",
				"Moves the weapon pads' offer to you on to the next better weapon.",
				"MOVE ON",
				EIcons.UpArrow,
				"Green",
				"pad",
				"climb"
			),
			free(
				"PadBuy",
				"BUY OFFER",
				"The weapon the pads offer you, as if you had paid for it.",
				"BUY",
				EIcons.Rifle,
				"Green",
				"pad",
				"buy"
			),
		},
	}
end

local function match(): TTab
	local events: { TAction } = {}
	for _, event in DataCore.Events.All do
		local word = EVENT_WORDS[event.Id]
		if not word then continue end
		table.insert(events, {
			Id = `Event:{word}`,
			Name = string.upper(event.Name),
			About = event.Description,
			Verb = "START",
			Icon = event.Icon,
			Accent = event.Accent,
			Tag = "EVENT",
			Target = "Server",
			Command = "event",
			Args = words(word),
		})
	end
	table.insert(events, {
		Id = "Event:clear",
		Name = "END EVENT",
		About = "Ends the event running. What it paid is kept.",
		Verb = "END",
		Icon = EIcons.Stopwatch,
		Accent = "Grey",
		Target = "Server",
		Command = "event",
		Args = words("clear"),
	})

	table.insert(events, {
		Id = "WinSiege",
		Name = "WIN THE SIEGE",
		About = "Ends the Crystal Siege as held, with the crystals for this chest. Start one first.",
		Verb = "WIN",
		Icon = EIcons.SiegeCrystal,
		Accent = "Green",
		Target = "You",
		Choice = {
			Caption = "CHEST",
			Start = 1,
			Options = {
				{ Word = "WOODEN", Value = 12 },
				{ Word = "RARE", Value = 28 },
				{ Word = "EPIC", Value = 50 },
				{ Word = "LEGENDARY", Short = "LEGEND", Value = 80 },
			},
		},
		Command = "siege",
		Args = onlyChoice,
	})

	table.insert(events, {
		Id = "ClearPod",
		Name = "CLEAR POD",
		About = "Sends the upgrade pod away, its cards picked at random. No event starts while it is out.",
		Verb = "CLEAR",
		Icon = EIcons.UpgradeOvercharge,
		Accent = "Grey",
		Target = "Server",
		Command = "pod",
		Args = words("clear"),
	})

	local missionNow, missionAgain = runMissions()

	return {
		Word = "MATCH",
		Icon = EIcons.WaveFlag,
		Sections = {
			{
				Name = "WAVES",
				Actions = {
					{
						Id = "NextWave",
						Name = "NEXT WAVE",
						About = "Opens the next wave now, with no countdown.",
						Verb = "START",
						Icon = EIcons.Skip,
						Accent = "Green",
						Target = "Server",
						Command = "nextwave",
						Args = nothing,
					},
					{
						Id = "GoToWave",
						Name = "GO TO WAVE",
						About = "Jumps to a wave's countdown. Every monster goes, and the waves skipped pay nothing.",
						Verb = "JUMP TO",
						Icon = EIcons.WaveFlag,
						Accent = "Violet",
						Target = "Server",
						Amount = count("WAVE", { 10, 20, 40 }, 1000),
						Command = "wave",
						Args = onlyAmount,
					},
					{
						Id = "Deep",
						Name = "AFTER WAVE 20",
						About = "Brings the map as staying makes it: 1 after wave 20's boss, to 5 after wave 100's.",
						Verb = "BRING STAGE",
						Icon = EIcons.WaveFlag,
						Accent = "Red",
						Target = "Server",
						Amount = count("STAGE", { 1, 2, 3, 4, 5 }, 5),
						Command = "deep",
						Args = onlyAmount,
					},
					{
						Id = "Rest",
						Name = "REST",
						About = "Opens the rest after a boss: a drop pod falls by each player.",
						Verb = "START",
						Icon = EIcons.Home,
						Accent = "Steel",
						Target = "Server",
						Command = "rest",
						Args = nothing,
					},
					{
						Id = "Bots",
						Name = "BOTS",
						About = "Squadmates nobody plays, for the run going on: your friends, or recruits. 0 sends them away.",
						Verb = "BRING",
						Icon = EIcons.Player,
						Accent = "Violet",
						Target = "Server",
						Amount = { Min = 0, Max = 3, Start = 3, Step = 1, Picks = { 0, 1, 2, 3 }, Caption = "HOW MANY" },
						Command = "bots",
						Args = onlyAmount,
					},
					{
						Id = "Tactics",
						Name = "MONSTER TACTICS",
						About = "Monsters hunt as cleverly as on that difficulty. The run's own difficulty stays.",
						Verb = "SET",
						Icon = EIcons.ZombieTarget,
						Accent = "Mythic",
						Target = "Server",
						Choice = difficulties("AS ON", 1),
						Command = "tactics",
						Args = onlyChoice,
					},
					{
						Id = "MapCrystals",
						Name = "MAP CRYSTALS",
						About = "The Spider Cave's crystals fall on the crowd, or grow back.",
						Verb = "DO IT",
						Icon = EIcons.MeteorCrystal,
						Accent = "Violet",
						Target = "Server",
						Choice = {
							Caption = "WHAT",
							Start = 1,
							Options = {
								{ Word = "BREAK THEM", Value = "break" },
								{ Word = "GROW BACK", Value = "grow" },
							},
						},
						Command = "crystals",
						Args = onlyChoice,
					},
				},
			},
			luckyDaps(true),
			missionNow,
			{ Name = "EVENTS", Actions = events },
			runShops(),
			storyScenes(),
			equipmentTricks(true),
			{
				Name = "TIME",
				Actions = {
					{
						Id = "PauseMatch",
						Name = "PAUSE MATCH",
						About = "Freezes the whole match. Press it again to go on.",
						Verb = "SWITCH",
						Icon = EIcons.Pause,
						Accent = "Gold",
						Target = "Server",
						Command = "pause",
						Args = words("all"),
					},
					{
						Id = "PauseMonsters",
						Name = "FREEZE MONSTERS",
						About = "Monsters stand still and players go on. Press it again to let them go.",
						Verb = "SWITCH",
						Icon = EIcons.ZombieTarget,
						Accent = "Gold",
						Target = "Server",
						Command = "pause",
						Args = words("enemies"),
					},
					{
						Id = "PauseSpawns",
						Name = "STOP SPAWNS",
						About = "No new monsters come. Press it again to let them in.",
						Verb = "SWITCH",
						Icon = EIcons.RoadBlock,
						Accent = "Gold",
						Target = "Server",
						Command = "pause",
						Args = words("spawns"),
					},
					{
						Id = "Speed",
						Name = "GAME SPEED",
						About = "How fast the match runs. 1 is normal.",
						Verb = "SET",
						Icon = EIcons.Stopwatch,
						Accent = "Steel",
						Target = "Server",
						Amount = {
							Min = 0.25,
							Max = 4,
							Start = 1,
							Step = 0.25,
							Picks = { 0.5, 1, 2 },
							Caption = "SPEED",
						},
						Command = "timescale",
						Args = onlyAmount,
					},
				},
			},
			{
				Name = "ON YOURSELF",
				Actions = {
					KEEP_SCORE,
					{
						Id = "GoDown",
						Name = "GO DOWN",
						About = "Downs you without ending the run, even alone. REVIVE brings you back.",
						Verb = "GO DOWN",
						Icon = EIcons.Skull,
						Accent = "Grey",
						Target = "You",
						IsWatched = true,
						Command = "killtest",
						Args = nothing,
					},
				},
			},
			{ Name = "BENCHMARK", Actions = { BENCH } },
			missionAgain,
			{
				Name = "CAREFUL",
				Actions = {
					{
						Id = "PlayTutorial",
						Name = "TUTORIAL",
						About = "Starts the run over as the tutorial, or back as an ordinary run. For everybody.",
						Verb = "RESTART",
						Icon = EIcons.PlayCrest,
						Accent = "Mythic",
						Target = "Server",
						Choice = {
							Caption = "AS",
							Start = 1,
							Options = {
								{ Word = "TUTORIAL", Value = "on" },
								{ Word = "ORDINARY RUN", Short = "ORDINARY", Value = "off" },
							},
						},
						IsDangerous = true,
						Command = "tutorial",
						Args = onlyChoice,
					},
					{
						Id = "TutorialScene",
						Name = "TUTORIAL SCENE",
						About = "Starts the run over as the tutorial from this scene. For everybody.",
						Verb = "PLAY",
						Icon = EIcons.PlayCrest,
						Accent = "Mythic",
						Target = "Server",
						-- TutorialCore.SCENES.LAST: the command says so of one past it.
						Amount = count("SCENE", { 1, 4, 8 }, 13),
						IsDangerous = true,
						IsWatched = true,
						Command = "tutorial",
						Args = function(_: string, scene: number)
							return { "scene", scene }
						end,
					},
					{
						Id = "Win",
						Name = "WIN THE RUN",
						About = "Takes the whole squad home now, paid for the bosses beaten.",
						Verb = "WIN",
						Icon = EIcons.Trophy,
						Accent = "Mythic",
						Target = "Server",
						IsDangerous = true,
						Command = "win",
						Args = nothing,
					},
					{
						Id = "Restart",
						Name = "RESTART",
						About = "Starts the run over from wave 1, for everybody.",
						Verb = "RESTART",
						Icon = EIcons.Replay,
						Accent = "Mythic",
						Target = "Server",
						IsDangerous = true,
						Command = "restart",
						Args = nothing,
					},
				},
			},
		},
	}
end

-- ============================== Admin abuse ==============================

-- Who a thing done to everybody reaches.
local SCOPE: TChoice = {
	Caption = "WHERE",
	Start = 1,
	Options = {
		{ Word = "THIS SERVER", Value = "here" },
		{ Word = "EVERY SERVER", Value = "everywhere", IsDangerous = true },
	},
}

local function abuse(isMatch: boolean): TTab
	local seconds = count("SECONDS", { 15, 30, 60 }, AbuseCore.MAX_SECONDS)
	seconds.Start = 30
	local function everybody(
		kindName: string,
		name: string,
		about: string,
		icon: string,
		accent: string | Color3,
		amount: TAmount?
	): TAction
		return {
			Id = `Abuse:{kindName}`,
			Name = name,
			About = about,
			Verb = if amount then "RAIN" else "START",
			Icon = icon,
			Accent = accent,
			Target = "Server",
			Amount = amount or seconds,
			Choice = SCOPE,
			Command = "abuse",
			Args = function(_: string, value: number, scope: any)
				return { string.lower(kindName), value, scope }
			end,
		}
	end
	local function personal(
		kindName: string,
		name: string,
		about: string,
		icon: string,
		accent: string | Color3,
		verb: string,
		isInstant: boolean?
	): TAction
		return {
			Id = `Abuse:{kindName}`,
			Name = name,
			About = about,
			Verb = verb,
			Icon = icon,
			Accent = accent,
			Target = "Players",
			Amount = if isInstant then nil else seconds,
			Command = "abuse",
			Args = function(who: string, value: number)
				return { string.lower(kindName), value, "here", who }
			end,
		}
	end

	local all: { TAction } = {
		{
			Id = "Announce",
			Name = "ANNOUNCE",
			About = "Your words across everybody's screen. One a minute.",
			Verb = "SAY IT",
			Icon = EIcons.Megaphone,
			Accent = "Pink",
			Target = "Server",
			Choice = SCOPE,
			Text = {
				Caption = "WHAT TO SAY",
				Hint = "TYPE IT HERE",
				Max = AbuseCore.MAX_LETTERS,
				IsNeeded = true,
			},
			Command = "announce",
			Args = function(_: string, _: number, scope: any, text: string)
				return { text, scope }
			end,
		},
		everybody(
			"Disco",
			"DISCO",
			if isMatch
				then "Lights, a beat, and kills pay double Gold while it plays."
				else "Lights and a beat for everybody.",
			EIcons.DiscoBall,
			"Pink"
		),
		everybody("Moon", "MOON GRAVITY", "Everybody floats and jumps sky high.", EIcons.SpaceHelmet, "Violet"),
		everybody(
			"GemRain",
			"GEM RAIN",
			"Gems fall from the sky. Every player gets this many, to keep.",
			EIcons.GemRain,
			Color3.fromRGB(80, 205, 255),
			count("GEMS EACH", { 100, 500, 2500 }, AbuseCore.MAX_RAIN.Gems)
		),
	}
	local people: { TAction } = {
		personal("Giant", "GIANT", "Makes them huge for a while.", EIcons.GiantMushroom, "Mythic", "GROW"),
		personal("Tiny", "TINY", "Makes them tiny for a while.", EIcons.TinyMushroom, "Rare", "SHRINK"),
		personal(
			"Speed",
			"SUPER SPEED",
			"Makes them run over twice as fast.",
			EIcons.UpgradeSpeed,
			"Green",
			"SPEED UP"
		),
		personal(
			"Launch",
			"LAUNCH",
			"Fires them into the sky. They land where they stood, unhurt.",
			EIcons.Rocket,
			"Gold",
			"LAUNCH",
			true
		),
	}
	local sections: { TSection } = { { Name = "EVERYBODY", Actions = all }, { Name = "PLAYERS", Actions = people } }
	if isMatch then
		table.insert(
			all,
			everybody(
				"GoldRain",
				"GOLD RAIN",
				"Gold falls from the sky. Every player gets this much for the run.",
				EIcons.GoldRain,
				"Gold",
				count("GOLD EACH", { 1000, 10000, 100000 }, AbuseCore.MAX_RAIN.Gold)
			)
		)
		table.insert(
			people,
			personal(
				"Power",
				"OVERPOWERED",
				"10 times the damage, double the fire rate and abilities back in a flash.",
				EIcons.UltimateBurst,
				"Gold",
				"POWER UP"
			)
		)
		table.insert(sections, {
			Name = "MONSTERS",
			Actions = {
				{
					Id = "Horde",
					Name = "HORDE",
					About = "Monsters of every kind climb out all over the map at once.",
					Verb = "UNLEASH",
					Icon = EIcons.MonsterHorde,
					Accent = "Green",
					Target = "Server",
					Amount = count("HOW MANY", { 50, 100, 200 }, 255),
					Command = "horde",
					Args = onlyAmount,
				},
				{
					Id = "Nuke",
					Name = "NUKE",
					About = "Blows up every monster on the map, bosses too. The kills pay.",
					Verb = "NUKE",
					Icon = EIcons.Bomb,
					Accent = "Mythic",
					Target = "Server",
					IsDangerous = true,
					Command = "nuke",
					Args = nothing,
				},
			},
		})
	end
	table.insert(sections, {
		Name = "STOP",
		Actions = {
			{
				Id = "AbuseStop",
				Name = "STOP IT ALL",
				About = "Ends everything started here, on every player, in this server.",
				Verb = "STOP",
				Icon = EIcons.Pause,
				Accent = "Grey",
				Target = "Server",
				Command = "abuse",
				Args = words("stop"),
			},
		},
	})

	return { Word = "ABUSE", Icon = EIcons.Megaphone, Sections = sections }
end

-- What a player keeps, in one tab: the lobby has a tab for each.
local function owned(): TTab
	local sections = store()
	for _, section in keptWeapons() do
		table.insert(sections, section)
	end
	table.insert(sections, keptClasses())
	for _, section in keptGear() do
		table.insert(sections, section)
	end
	table.insert(sections, keptShards())
	table.insert(sections, keptPotions())

	return { Word = "OWNED", Icon = EIcons.ShoppingBag, Sections = sections }
end

-- The tabs of a place: the match's, or the lobby's (the AFK world's too).
function AdminCore.TabsOf(isMatch: boolean): { TTab }
	-- Six are what the bar has room for.
	if isMatch then return { matchPlayer(), loot(), monsters(), match(), owned(), abuse(true) } end
	local gear = keptGear()
	table.insert(gear, 1, keptClasses())
	table.insert(gear, equipmentTricks(false))

	return {
		lobbyPlayer(),
		{ Word = "WEAPONS", Icon = EIcons.Rifle, Sections = keptWeapons() },
		{ Word = "GEAR", Icon = EIcons.Hanger, Sections = gear },
		{ Word = "POTIONS", Icon = EIcons.Flask, Sections = { keptPotions() } },
		{ Word = "STORE", Icon = EIcons.ShoppingBag, Sections = store() },
		abuse(false),
	}
end

AdminCore.Tabs = AdminCore.TabsOf(AdminCore.IsMatch)

-- Every action of this place by its Id.
AdminCore.ById = {} :: { [string]: TAction }
for _, tab in AdminCore.Tabs do
	for _, section in tab.Sections do
		for _, action in section.Actions do
			assert(AdminCore.ById[action.Id] == nil, `[AdminCore] two actions named {action.Id}`)
			AdminCore.ById[action.Id] = action
		end
	end
end

-- `value` as `amount` takes it: held to its bounds and its step; nil for what is no number (NaN included).
function AdminCore.Hold(amount: TAmount, value: any): number?
	if type(value) ~= "number" or value ~= value then return nil end
	local step = amount.Step or 1
	local held = math.clamp(value, amount.Min, amount.Max)

	return math.clamp(math.round(held / step) * step, amount.Min, amount.Max)
end

-- What `action` does as it stands: itself, or its Take. Everything the press needs is read from here on both sides.
export type TForm = {
	About: string,
	Verb: string,
	Amount: TAmount?,
	Choice: TChoice?,
	Text: TText?,
	Command: string,
	Args: TArgs,
}

function AdminCore.FormOf(action: TAction, isTaking: boolean): TForm
	local take = action.Take
	return if isTaking and take then take :: any else action :: any
end

-- A potion is saved by its recipe's Name.
local potionIds: { [string]: number } = {}
for _, potion in DataCore.Potions.Every do
	potionIds[potion.Name] = potion.Id
end

-- What a player has, by the key its card reads it with (TAction.Held), out of their saved profile; what is only in the run
-- is its place's to add. A thing they have none of is left out. Besides the cards' own keys: Level, Xp, Trophies, how many
-- of each kind of thing (Guns, Classes, Gears, Cosmetics, Potions, Achievements, Titles, and the Missions open), and the
-- order on each place of the boards (OrderId:Daily:1, its Id; OrderProgress:Daily:1, how far it has got).
function AdminCore.Holdings(profile: TProfile.TProfile, userId: number, now: number): { [string]: number }
	local held: { [string]: number } = {
		Gems = profile.Gems,
		Level = profile.Level,
		Xp = profile.Xp,
		Trophies = if profile.Stats then profile.Stats.Trophies else 0,
		Guns = 0,
		Classes = #profile.OwnedClasses,
		Gears = 0,
		Cosmetics = 0,
		Potions = 0,
		Orders = 0,
		Achievements = 0,
		Titles = 0,
		Missions = 0,
		EmoteSlots = EmotesCore.SlotsOf(profile.Emotes),
		OutfitSlots = EquipmentCore.OutfitSlotsOf(EquipmentCore.SaveOf(profile.Equipment)),
		["Index:all"] = IndexCore.TotalFound(profile),
	}

	local gunWords = wordsOf(EWeaponsIds)
	for _, gun in DataCore.Weapons.All do
		local level = LoadoutCore.LevelOf(profile.Loadout.Owned, gun)
		if not level then continue end
		held[`Gun:{gunWords[gun.Id]}`] = level
		held.Guns += 1
	end
	-- A class at the level of its lowest ability.
	local classWords = wordsOf(EClassesIds)
	for _, classId in profile.OwnedClasses do
		local class = DataCore.Classes.ById[classId]
		if not class then continue end
		held[`Class:{classWords[classId]}`] =
			math.min(table.unpack(AbilitiesCore.SlotLevels(profile.AbilityLevels, class)))
	end
	-- The class they play: the default while theirs is switched off.
	held[`Play:{classWords[AbilitiesCore.PlayedClass(profile.SelectedClass).Id]}`] = 1

	local save = EquipmentCore.SaveOf(profile.Equipment)
	local pieceWords = wordsOf(EEquipmentIds)
	for _, item in DataCore.Equipment.All do
		if not EquipmentCore.IsOwned(save, item) then continue end
		held[`Gear:{pieceWords[item.Id]}`] = 1
		held.Gears += 1
	end
	local cosmeticWords = wordsOf(ECosmeticsIds)
	for _, cosmetic in DataCore.Cosmetics.All do
		if not save.CosmeticsOwned or not save.CosmeticsOwned[cosmetic.Name] then continue end
		held[`Cosmetic:{cosmeticWords[cosmetic.Id]}`] = 1
		held.Cosmetics += 1
	end

	local mutation = profile.Mutation or PotionsCore.Empty()
	local shardWords = wordsOf(EShardsIds)
	for _, shard in DataCore.Shards.All do
		local amount = mutation.Energy[shard.Name] or 0
		if amount > 0 then held[`Shards:{shardWords[shard.Id]}`] = amount end
	end
	held.Potions = #mutation.Potions
	local potionWords = wordsOf(EPotionsIds)
	for _, potion in mutation.Potions do
		local id = potionIds[potion.Name]
		if not id then continue end
		local key = `Potion:{potionWords[id]}`
		held[key] = (held[key] or 0) + 1
	end

	for _, board in OrdersCore.BOARDS do
		local current = OrdersCore.Current(profile.Orders, board, userId, now)
		for slot, name in current.Names do
			local order = OrdersCore.ByName[name]
			if not order then continue end
			held[`OrderId:{board}:{slot}`] = order.Id
			held[`OrderProgress:{board}:{slot}`] = if current.Claimed[slot]
				then order.Goal
				else current.Progress[slot] or 0
			if current.Claimed[slot] then
				held.Orders += 1
			end
		end
	end
	for _, offer in ShopCore.OFFERS do
		if ShopCore.HasPass(profile, offer.Name) then held[`Offer:{string.lower(offer.Name)}`] = 1 end
	end
	for _, entry in AchievementsCore.LIST do
		if not profile.Achievements[entry.Name] then continue end
		held[`Achievement:{string.lower(entry.Name)}`] = 1
		held.Achievements += 1
	end

	if profile.Loadout.HasGold then held.GoldSkins = 1 end
	local emoteWords = wordsOf(EEmotesIds)
	for _, emote in DataCore.Emotes.All do
		if EmotesCore.Owns(profile, emote) then held[`Emote:{emoteWords[emote.Id]}`] = 1 end
	end
	for _, entry in TitlesCore.TITLES do
		if not TitlesCore.Owns(profile, entry) then continue end
		held[`Title:{TitlesCore.WordOf(entry)}`] = 1
		held.Titles += 1
	end
	local standing = MissionsCore.StandingOf(profile)
	for _, mission in PLAYED_MISSIONS do
		if not MissionsCore.IsOpenBy(mission, standing) then continue end
		held[`Mission:{string.lower(mission.Name)}`] = MapsCore.HardestOpen(profile, mission.Name)
		held.Missions += 1
	end
	for _, spec in INDEX_PAGES do
		local found = 0
		for _, name in spec.Pages do
			found += IndexCore.FoundCount(profile, IndexCore.ByName[name])
		end
		held[`Index:{spec.Word}`] = found
	end

	return held
end

-- Whether `action` is for players picked on the panel, rather than for the server or whoever presses.
function AdminCore.NeedsPlayers(action: TAction): boolean
	return action.Target == "Players" or action.Target == "One"
end

-- Whether a role holding only the moderator's permission (`isDeveloper` false) may do `action`.
function AdminCore.CanDo(action: TAction, isDeveloper: boolean): boolean
	return isDeveloper or AdminCore.MODERATOR_COMMANDS[action.Command] == true
end

return AdminCore
