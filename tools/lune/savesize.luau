-- How big one player's save can ever get, against what a DataStore key holds: every part of it (TProfile) filled to its
-- limit with the game's own data, every number as long as a number is written, so no playtime makes it longer. Then the
-- same with the game grown by years of updates, and how many times today's content fills a key. Fails when the worst of
-- them passes SAFE_SHARE of a key, or on a part of the save this file does not fill: a new key of TProfile gets its
-- fullest here.
-- Run from the repo root, after adding a key to the save:
--   lune run tools/lune/savesize.luau "$PWD" [years of updates, 10] [parts to list, 14]
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local ROOT = process.args[1]
local YEARS = tonumber(process.args[2]) or 10
local LISTED = tonumber(process.args[3]) or 14
local H = require("./harness")(ROOT)
-- What a DataStore key holds (create.roblox.com, data store limits, read 2026-12-25).
local KEY_CHARS = 4_194_304
-- The worst there can be, a developer's save damaged with its backup in it, stays under half.
local SAFE_SHARE = 0.5
-- Each year of updates is taken to add all of today's content again, with this many codes.
local CODES_A_YEAR = 104
-- Seventeen digits, the most a number is written with: a count of anything after any playtime is shorter.
local LONG = 12345678.901234567
local ID = 99_999_999_999
local AT = 9_999_999_999

local function core(name: string): any
	return H.require(`ReplicatedStorage/GlobalShared/Core/{name}`)
end
local function sourceOf(path: string): string
	return fs.readFile(`{ROOT}/src/{path}`)
end
local function numberIn(path: string, pattern: string): number
	return assert(tonumber((string.match(sourceOf(path), pattern))), `{path}: no {pattern}`)
end
local function lengthOf(value: any): number
	return #serde.encode("json", value)
end
-- As many friends as are counted, each by an id as long as one is written.
local playedWith: { [string]: number } = {}
for index = 1, core("BotsCore").MOST_PLAYED_WITH do
	playedWith[tostring(ID - index)] = LONG
end
local function fill(count: number, value: any): { any }
	return table.create(count, value)
end

local DataCore, AchievementsCore, TitlesCore = core("DataCore"), core("AchievementsCore"), core("TitlesCore")
local EquipmentCore, GunPaintCore, IndexCore = core("EquipmentCore"), core("GunPaintCore"), core("IndexCore")
local MapsCore, MissionsCore = core("MapsCore"), core("MissionsCore")
local OrdersCore, PotionsCore, ShopCore = core("OrdersCore"), core("PotionsCore"), core("ShopCore")
local EmotesCore, BlackMarketCore, VisitsCore = core("EmotesCore"), core("BlackMarketCore"), core("VisitsCore")
local EFeats = H.require("ReplicatedStorage/Types/Enums/EFeats")
local EKeybinds = H.require("ReplicatedStorage/Types/Enums/EKeybinds")
local MAX_RECEIPTS = numberIn("Global/Server/Services/DatabaseService.luau", "MAX_RECEIPTS = (%d+)")
local MAX_FRIENDS = numberIn("Lobby/Server/Services/InvitesService.luau", "MAX_FRIENDS = (%d+)")
local CODE_LENGTH = numberIn("Global/Shared/Core/CodesCore.luau", "MAX_LENGTH = (%d+)")
local STEPS: { string } = {}
for name in
	string.gmatch(
		string.match(
			sourceOf("Global/Server/Services/AnalyticsEventsService.luau"),
			"local ONBOARDING_STEPS = table%.freeze%({(.-)\n}%)"
		) :: string,
		'\n%s*"(%w+)"'
	)
do
	table.insert(STEPS, name)
end

-- `list`'s names, each with `value`, `times` over (the copies' names two characters longer): content not made yet.
local function named(list: { any }, times: number, value: (any) -> any): { [string]: any }
	local out = {}
	for round = 1, times do
		for _, thing in list do
			local name = if type(thing) == "string" then thing else thing.Name
			out[if round == 1 then name else `{name}{string.format("%02d", round)}`] = value(thing)
		end
	end
	return out
end
local function always(value: any): (any) -> any
	return function()
		return value
	end
end
local yes = always(true)

-- A paint with everything set: two colours, where they meet and how softly.
local PAINT = "FFFFFF>FFFFFF/0.12345678901/0.12345678901"

-- The fullest save, with `times` today's content and `codes` codes redeemed.
local function fullest(times: number, codes: number): { [string]: any }
	local guns, enemies = DataCore.Weapons.Every, DataCore.Enemies.Every
	local looks = {}
	for _, look in EquipmentCore.Looks do
		table.insert(
			looks,
			{ Name = if look.Piece then look.Piece.Name else look.Name, Slots = #EquipmentCore.ColorSlotsOf(look) }
		)
	end
	local function paintOf(look: any): { string }
		return fill(math.max(look.Slots, 1), PAINT)
	end
	local longest = ""
	for _, look in looks do
		if #look.Name > #longest then longest = look.Name end
	end
	-- An outfit: every slot with the longest name there is, painted and moved.
	local function outfit(): any
		local wornLooks, colors, adjust = {}, {}, {}
		for index, slot in EquipmentCore.LOOK_SLOTS do
			local name = `{longest}{index}`
			wornLooks[slot] = name
			colors[name] = fill(6, PAINT)
			adjust[name] = fill(#EquipmentCore.ADJUSTS, -100)
		end
		return { Looks = wornLooks, Colors = colors, Adjust = adjust }
	end
	local outfits = {}
	for index = 1, EquipmentCore.OUTFITS do
		outfits[tostring(index)] = outfit()
	end

	local records, difficulties, feats = {}, {}, named(EFeats, times, always(LONG))
	for name in named(MapsCore.LIST, times, yes) do
		for _, party in { "Solo", "Squad" } do
			records[`{name}:{party}`] = {
				HighestReached = LONG,
				HighestCompleted = LONG,
				BestSeconds = LONG,
				BestKills = LONG,
				BestGems = LONG,
				BoardKills = LONG,
				BoardWave = LONG,
			}
		end
	end
	for name in named(DataCore.Missions.Every, times, yes) do
		for _, difficulty in MapsCore.DIFFICULTIES do
			difficulties[MapsCore.DifficultyKey(name, difficulty)] = LONG
			feats[MissionsCore.FinalFeat(name, difficulty)] = LONG
		end
	end
	local abilities = {}
	for _, class in DataCore.Classes.Every do
		for _, ability in DataCore.Abilities.Every do
			table.insert(abilities, `{class.Name}.{ability.Name}`)
		end
	end
	local claimed = {}
	for _, page in IndexCore.PAGES do
		for _, entry in page.Entries do
			table.insert(claimed, entry.Key)
		end
	end
	local longestOrder = ""
	local orders = {}
	for name in OrdersCore.ByName do
		table.insert(orders, name)
		if #name > #longestOrder then longestOrder = name end
	end
	local function board(): any
		local size = OrdersCore.BOARD_SIZE
		return {
			Period = AT,
			Names = fill(size, longestOrder),
			Progress = fill(size, LONG),
			Claimed = fill(size, false),
			Seen = fill(size, LONG),
		}
	end
	local member = { UserId = ID, Name = string.rep("N", 20), ClassId = 99, Kills = LONG, Dress = fill(80, 255) }
	local bindings = named(EKeybinds, 1, always({ Primary = 4097, Alt = 4097 }))
	local redeemed = {}
	for index = 1, codes do
		redeemed[string.format("%0" .. CODE_LENGTH .. "d", index)] = true
	end
	local stay =
		{ At = AT, Place = "Tutorial", Seconds = 99999, Log = {}, Skipped = 999, Device = "Computer 65535x65535" }
	stay.Fps = string.rep("9", VisitsCore.Limits.FPS_CHARS)
	for line = 1, VisitsCore.Limits.MAX_LINES do
		VisitsCore.Add(stay, line * 60, string.rep("W", 200))
	end
	-- Every order there is and every achievement finished with none got yet.
	local function waitingFor(prizes: { any }?): (any) -> any
		return function(thing: any): any
			return {
				Name = if type(thing) == "string" then thing else thing.Name,
				Prizes = prizes,
				Period = 99999,
				Times = LONG,
				IsGiven = true,
			}
		end
	end
	local waitingOrders, waitingAchievements = {}, {}
	local counted = { { Kind = "Gems", Amount = LONG }, { Kind = "Xp", Amount = LONG } }
	for _, waiting in named(orders, times, waitingFor(counted)) do
		table.insert(waitingOrders, waiting)
	end
	-- An achievement pays what its data says, whatever is played.
	for _, waiting in named(AchievementsCore.LIST, times, waitingFor()) do
		table.insert(waitingAchievements, waiting)
	end
	local offers = named(ShopCore.OFFERS, times, yes)
	local gift = { Id = string.rep("9", 40), Offer = string.rep("O", 24), UserId = ID, Name = string.rep("W", 20) }

	return {
		Version = 1,
		Gems = LONG,
		Xp = LONG,
		Level = LONG,
		OwnedClasses = fill(#DataCore.Classes.Every * times, 999),
		SelectedClass = 999,
		Loadout = {
			Owned = named(guns, times, always(6)),
			Equipped = { ["1"] = longest, ["2"] = longest, ["3"] = longest, ["4"] = longest },
			Shown = longest,
			Skins = named(guns, times, always(longest)),
			SkinsOwned = named(guns, times, always({ Gold = true, [longest] = true })),
			HasGold = true,
			Paints = named(guns, times, function(gun)
				return fill(math.max(#GunPaintCore.SlotsOf(gun), 1), PAINT)
			end),
		},
		AbilityLevels = named(abilities, times, always(6)),
		Equipment = {
			Owned = named(DataCore.Equipment.Every, times, yes),
			Equipped = { Head = longest, Torso = longest, Legs = longest, Accessory = longest },
			Looks = outfit().Looks,
			CosmeticsOwned = named(DataCore.Cosmetics.Every, times, yes),
			CosmeticsHeldUntil = named(DataCore.Cosmetics.Every, times, always(AT)),
			New = named(looks, times, yes),
			-- Only what is worn keeps its paint; counted for all of it.
			Colors = named(looks, times, paintOf),
			Adjust = named(looks, times, always(fill(#EquipmentCore.ADJUSTS, -100))),
			Outfits = outfits,
			OutfitSlots = EquipmentCore.OUTFITS,
			OutfitRewards = EquipmentCore.OUTFITS,
			Guide = "Done",
		},
		Emotes = {
			Layout = named(fill(1, "1"), EmotesCore.SLOTS, always(longest)),
			Bought = named(fill(1, "1"), EmotesCore.SLOTS, yes),
			Seen = named(DataCore.Emotes.Every, times, yes),
			Told = named(DataCore.Emotes.Every, times, yes),
			Granted = named(DataCore.Emotes.Every, times, yes),
		},
		Orders = { Daily = board(), Weekly = board() },
		Daily = { Day = 28, LastDay = AT },
		Comeback = { LastSeen = AT, LastGift = AT, IsOwed = true },
		Spins = { Day = AT, Used = LONG, Bought = LONG },
		Boxes = named(DataCore.Boxes.Every, times, always({ Openings = LONG, Fill = LONG, Stars = LONG })),
		Snacks = { Free = LONG, Bought = LONG },
		LevelRewards = { Free = LONG, Premium = LONG },
		LastMatch = {
			MapName = longest,
			Wave = LONG,
			BestWaveBefore = LONG,
			Seconds = LONG,
			BestSecondsBefore = LONG,
			Gems = LONG,
			BestGemsBefore = LONG,
			IsDoubled = true,
			Kills = LONG,
			BestKillsBefore = LONG,
			SquadKills = LONG,
			LevelBefore = LONG,
			XpBefore = LONG,
			XpWaves = LONG,
			XpBosses = LONG,
			Squad = fill(4, member),
			WasBought = true,
			TutorialGold = LONG,
		},
		Stats = { Deaths = LONG, Trophies = LONG },
		Index = named(enemies, times, always({ Kills = LONG, IsNew = true })),
		Events = named(DataCore.Events.Every, times, always({ Met = LONG, Completed = LONG, IsNew = true })),
		Relics = named(DataCore.Relics.Every, times, always({ Found = LONG, IsNew = true })),
		Passives = named(DataCore.Upgrades.Every, times, always({ Found = LONG, IsNew = true })),
		IndexClaimed = named(claimed, times, yes),
		Mutation = {
			Energy = named(DataCore.Shards.Every, times, always(LONG)),
			Potions = fill(PotionsCore.BAG_MAX + 10, { Id = LONG, Name = longest, Rarity = "Legendary", Matches = 99 }),
			Equipped = fill(10, LONG),
			NextId = LONG,
			BrewDay = AT,
			BrewsUsed = LONG,
			Found = named(DataCore.Potions.Every, times, always({ Brewed = LONG, IsNew = true })),
			HasGemSlot = true,
			BrewsBought = LONG,
			BagSlots = PotionsCore.BAG_MAX,
		},
		BlackMarket = { Window = AT, Stock = fill(#BlackMarketCore.Pool, longest) },
		HasMetQueen = true,
		RedeemedCodes = redeemed,
		InvitedBy = ID,
		InvitedFriends = fill(MAX_FRIENDS, ID),
		PlayedWith = playedWith,
		InviteGift = { IsPaid = true, Declines = LONG },
		Titles = {
			Worn = longest,
			Seen = named(TitlesCore.TITLES, times, yes),
			Toasted = named(TitlesCore.TITLES, times, yes),
			Granted = named(TitlesCore.TITLES, times, yes),
		},
		FreeRewards = named(fill(1, "FreeRewardStep"), 20, yes),
		Achievements = named(AchievementsCore.LIST, times, always(AT)),
		Waiting = {
			Daily = waitingOrders,
			Weekly = waitingOrders,
			Achievements = waitingAchievements,
		},
		AchievementsSeen = named(AchievementsCore.LIST, times, always(LONG)),
		Feats = feats,
		Records = records,
		EarlyRuns = LONG,
		BossKills = named(MapsCore.LIST, times, always(LONG)),
		BossFights = named(enemies, times, always(LONG)),
		BossDry = named(enemies, times, always(LONG)),
		DifficultyBest = difficulties,
		DifficultyShown = named(DataCore.Missions.Every, times, always(4)),
		Missions = named(DataCore.Missions.Every, times, always({ IsDone = true, IsBought = true, IsShown = true })),
		Entitlements = offers,
		StarterEndsAt = AT,
		Trials = named(
			ShopCore.OFFERS,
			times,
			always({ StartedAt = AT, EndsAt = AT, IsOver = true, IsBought = true, IsAsked = true })
		),
		TrialsDeclined = offers,
		PendingGift = gift,
		IsRandomRestricted = true,
		-- Each is paid for in Robux and goes as its receiver's inbox takes it; a hundred at once is past anybody.
		GiftsOut = fill(100, gift),
		Receipts = fill(MAX_RECEIPTS, string.rep("9", 40)),
		Tutorial = { Step = 99, Arrivals = LONG, HasLanded = true },
		Onboarding = { Version = 99, Done = named(STEPS, 1, yes) },
		Settings = {
			IsAutoSkip = false,
			CameraMode = 9,
			MusicVolume = 100,
			SoundEffectsVolume = 100,
			MenuSoundsVolume = 100,
			FieldOfView = 100,
			IsCameraShakeReduced = false,
			IsDragFireToAim = false,
			ShouldShowDamageNumbers = false,
			ShouldShowDebugInfo = false,
			ShouldShowHeadTags = false,
			ShouldShowRewardFlights = false,
			Keybinds = { PC = bindings, Gamepad = bindings },
		},
		-- As full as its own limit lets it be.
		Visits = VisitsCore.Trim(fill(200, stay), lengthOf),
		IsOffBoards = true,
		Donations = { Robux = LONG, Week = AT, WeekRobux = LONG, Day = AT, DayRobux = LONG },
	}
end

-- What a save can hold on top: a developer's own commands, by every count they moved, twice for a record's; and a
-- damaged save's backup, the whole of it as it was, kept once.
local function cheatedOf(profile: any): any
	local cheated = {}
	for key in AchievementsCore.CountsOf(profile) do
		cheated[key] = LONG
		if string.sub(key, 1, #AchievementsCore.RECORD) == AchievementsCore.RECORD then
			cheated[AchievementsCore.TRUE_RECORD .. key] = LONG
		end
	end
	return cheated
end

local failures = 0
-- Prints how big `profile` is and its longest parts. Returns its length, and that of the worst it can become.
local function report(title: string, profile: any): (number, number)
	local sizes = {}
	for key, value in profile do
		table.insert(sizes, { Key = key, Length = lengthOf(value) })
	end
	table.sort(sizes, function(a, b)
		return a.Length > b.Length
	end)
	local length = lengthOf(profile)
	print(string.format("\n%s\n  %d characters, %.1f%% of a key", title, length, length / KEY_CHARS * 100))
	for index = 1, math.min(LISTED, #sizes) do
		print(string.format("    %7d  %s", sizes[index].Length, sizes[index].Key))
	end
	profile.Cheated = cheatedOf(profile)
	local staff = lengthOf(profile)
	-- The backup is the save as it was, its reasons 20 short lines.
	local worst = staff * 2 + 20 * 400
	print(string.format("  a developer's, with what every command moved: %d, %.1f%%", staff, staff / KEY_CHARS * 100))
	print(string.format("  and that one damaged, its backup kept in it: %d, %.1f%%", worst, worst / KEY_CHARS * 100))
	if worst > KEY_CHARS * SAFE_SHARE then
		failures += 1
		print(string.format("  WRONG  past %d%% of a key", SAFE_SHARE * 100))
	end

	return length, worst
end

local today = fullest(1, 100)
-- Every key of the save is filled above: DEFAULT's and OPTIONAL_TYPES' (DatabaseService).
local database = sourceOf("Global/Server/Services/DatabaseService.luau")
for _, list in { "local DEFAULT: [%w%.]+ = {(.-)\n}", "local OPTIONAL_TYPES[^\n]+{(.-)\n}%)" } do
	for key in string.gmatch(assert(string.match(database, list)), "\n\t(%w+) = ") do
		if today[key] ~= nil or key == "Cheated" or key == "Recovery" then continue end
		failures += 1
		print(`  WRONG  nothing here fills {key}`)
	end
end
local length, worst = report("Everything in the game today, after any playtime", today)
local lengthLater, worstLater = report(
	`The same after {YEARS} years of updates as big as all of today's game, and {CODES_A_YEAR} codes a year`,
	fullest(1 + YEARS, CODES_A_YEAR * YEARS)
)
-- A save grows in a straight line with the content, so the two above say where it ends.
local function timesToFill(now: number, later: number): number
	return 1 + math.floor((KEY_CHARS - now) / (later - now) * YEARS)
end
print(
	string.format(
		"\nA key is full at %d times today's content; for a developer's damaged save, at %d times.",
		timesToFill(length, lengthLater),
		timesToFill(worst, worstLater)
	)
)

print(if failures == 0 then "\nAll right." else `\n{failures} WRONG.`)
process.exit(if failures == 0 then 0 else 1)
