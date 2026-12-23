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
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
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
-- (0.5 is +50%), that it is the class they play, or that it is on.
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

export type TAction = {
	-- Its name on the wire.
	Id: string,
	Name: string,
	-- What a press does, in a sentence.
	About: string,
	-- The button's word.
	Verb: string,
	Icon: string,
	-- The colour its picture takes, for the white ones (a shard); nil for a picture in its own colours.
	Tint: Color3?,
	-- A rarity's name, a Theme.Palette colour's, or a colour of its own.
	Accent: string | Color3,
	-- A tag on its details (a weapon's rarity).
	Tag: string?,
	-- Whose: the players picked ("Players"), one of them ("One"), or the whole server ("Server").
	Target: "Players" | "One" | "Server",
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
	-- Its key in what a player has, and how that is said.
	Held: string?,
	HeldKind: THeldKind?,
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
	About = "Every weapon and class at the top level, all gear, cosmetics, gold skins, titles, passes and bundles, to keep.",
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

-- ============================== Kept for good ==============================

-- A thing given to keep and taken back: `gift` and `take` with its word in the console.
type TKept = {
	Id: string,
	Name: string,
	Icon: string,
	Tint: Color3?,
	Accent: string | Color3,
	Tag: string?,
	About: string,
	TakeAbout: string,
	-- `gift`'s word for the kind, and for the thing.
	Kind: string,
	Word: string,
	HeldKind: THeldKind,
	-- Given at a level picked up to this one (`level`), not `gift`'s.
	TopLevel: number?,
}

local function kept(spec: TKept): TAction
	local function arguments(who: string): { any }
		return { spec.Kind, spec.Word, who }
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
		Tint = spec.Tint,
		Accent = spec.Accent,
		Tag = spec.Tag,
		Target = "Players",
		Amount = if top
			then { Min = 1, Max = top, Start = top, Picks = { 1, math.ceil(top / 2), top }, Caption = "LEVEL" }
			else nil,
		Held = spec.Id,
		HeldKind = spec.HeldKind,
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

	return {
		{
			Name = "EQUIPMENT",
			Actions = list(DataCore.Equipment.All, EEquipmentIds, "gear", "Gear", "piece of equipment"),
		},
		{
			Name = "COSMETICS",
			Actions = list(DataCore.Cosmetics.All, ECosmeticsIds, "cosmetic", "Cosmetic", "cosmetic"),
		},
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
			Icon = EIcons.Shard,
			Tint = shard.Color,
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
			Icon = EIcons.PotionBottle,
			Tint = DataCore.Shards.ById[potion.Shards[1]].Color,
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
	LichBundle = { EIcons.ClassLich, "Legendary" },
	GargoyleBundle = { EIcons.ClassGargoyle, "Epic" },
	BogMonsterBundle = { EIcons.ClassMandrake, "Rare" },
	WitchBundle = { EIcons.ClassWitch, "Uncommon" },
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
	LevelPass = { EIcons.Ticket, "Gold" },
	Colors = { EIcons.StyleHat, "Pink" },
}) :: { [string]: { string } }

local function store(): { TSection }
	local bundles: TSection = { Name = "BUNDLES", Actions = {} }
	local passes: TSection = { Name = "PASSES AND SLOTS", Actions = {} }
	local packs: TSection = { Name = "GEM PACKS", Actions = {} }
	for _, offer in ShopCore.OFFERS do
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
			playAs(),
			orders(),
			achievements(),
			keptShards(),
			movePlayers(),
			careful(KICK, BAN, BAN_BY_NAME, UNBAN, OFF_BOARDS, ON_BOARDS, SAVE_BACKUP, DROP_BACKUP, RESET),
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

-- Every monster the Index knows (the rest are events' props, which their events bring on).
local function monsters(): TTab
	local enemyWords = wordsOf(EEnemiesIds)
	local bodies, bosses = {}, {}
	for _, enemy in DataCore.Enemies.All do
		if not enemy.IndexIcon then continue end
		local word = enemyWords[enemy.Id]
		table.insert(if enemy.IsBoss then bosses else bodies, {
			Id = `Monster:{word}`,
			Name = string.upper(enemy.Name),
			About = if enemy.IsBoss
				then "Comes on as its wave brings it: its stage, its intro, its fight."
				else "Comes out of the ground round you.",
			Verb = if enemy.IsBoss then "BRING ON" else "SPAWN",
			Icon = enemy.IndexIcon,
			Accent = if enemy.IsBoss then "Mythic" else "Green",
			Tag = if enemy.IsBoss then "BOSS" else nil,
			Target = "Server",
			Amount = if enemy.IsBoss then nil else count("HOW MANY", { 1, 5, 20 }, 50),
			Command = if enemy.IsBoss then "boss" else "enemy",
			Args = if enemy.IsBoss
				then words(word)
				else function(_: string, amount: number)
					return { "spawn", word, amount }
				end,
		})
	end

	return {
		Word = "MONSTERS",
		Icon = EIcons.Zombie,
		Sections = {
			{ Name = "BOSSES", Actions = bosses },
			{ Name = "MONSTERS", Actions = bodies },
			{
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
			},
		},
	}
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

local function match(): TTab
	local events = {}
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
						Args = function(_: string, amount: number)
							return { amount }
						end,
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
				},
			},
			{ Name = "EVENTS", Actions = events },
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
						Args = function(_: string, amount: number)
							return { amount }
						end,
					},
				},
			},
			{ Name = "BENCHMARK", Actions = { BENCH } },
			{
				Name = "CAREFUL",
				Actions = {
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
					Args = function(_: string, amount: number)
						return { amount }
					end,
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
-- of each kind of thing (Guns, Classes, Gears, Cosmetics, Potions, Achievements), and the order on each place of the
-- boards (OrderId:Daily:1, its Id; OrderProgress:Daily:1, how far it has got).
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
		if ShopCore.IsOwned(profile, offer) then held[`Offer:{string.lower(offer.Name)}`] = 1 end
	end
	for _, entry in AchievementsCore.LIST do
		if not profile.Achievements[entry.Name] then continue end
		held[`Achievement:{string.lower(entry.Name)}`] = 1
		held.Achievements += 1
	end

	return held
end

-- Whether a role holding only the moderator's permission (`isDeveloper` false) may do `action`.
function AdminCore.CanDo(action: TAction, isDeveloper: boolean): boolean
	return isDeveloper or AdminCore.MODERATOR_COMMANDS[action.Command] == true
end

return AdminCore
