-- The admin panel's list (AdminCore) and the gifts it presses that open missions, titles, emotes and gold skins
-- (savedThings), on the real modules: every card of both places names a command that place has, with words that command
-- takes; what is unlocked is open whatever the level and the bosses, and what is taken is shut again; and the panel's
-- numbers of a full save fit on the wire. Run after changing AdminCore, a command a card presses, or what opens a mission:
--   lune run tools/lune/admin.luau "$PWD"
local fs = require("@lune/fs")
local process = require("@lune/process")
local ROOT = process.args[1]
local H = require("./harness")(ROOT)

local checks, failed = 0, 0
local function check(isRight: any, what: string)
	checks += 1
	if isRight then return end
	failed += 1
	print(`FAILED: {what}`)
end

local CORE = "ReplicatedStorage/GlobalShared/Core/"
local AdminCore = H.require(CORE .. "AdminCore")
local MissionsCore = H.require(CORE .. "MissionsCore")
local MapsCore = H.require(CORE .. "MapsCore")
local TitlesCore = H.require(CORE .. "TitlesCore")
local EmotesCore = H.require(CORE .. "EmotesCore")
local AchievementsCore = H.require(CORE .. "AchievementsCore")
local DataCore = H.require(CORE .. "DataCore")
local EIcons = H.require("ReplicatedStorage/Types/Enums/EIcons")
H.Stub("ServerScriptService/GlobalServer/Utils/prizes", {})
for _, name in { "AnalyticsEventsService", "DatabaseService" } do
	H.Stub(`ServerScriptService/GlobalServer/Services/{name}`, {})
end
local savedThings = H.require("ServerScriptService/GlobalServer/Utils/savedThings")

-- ============================== The cards ==============================

-- Every command registered by the services under `folders`, by name, and the text of the file each is in.
local function commandsIn(folders: { string }): { [string]: string }
	local found = {}
	local function read(path: string)
		for _, name in fs.readDir(path) do
			local child = `{path}/{name}`
			if fs.isDir(child) then
				read(child)
			elseif string.sub(name, -5) == ".luau" then
				local text = fs.readFile(child)
				for command in string.gmatch(text, 'Conch%.register%(%s*"(%l+)"') do
					found[command] = text
				end
				for _, helper in { "registerStandIn", "registerChange", "registerBoards" } do
					for command in string.gmatch(text, helper .. '%(%s*"(%l+)"') do
						found[command] = text
					end
				end
			end
		end
	end
	for _, folder in folders do
		read(`{ROOT}/{folder}`)
	end
	return found
end

-- A name in EIcons with no picture in Icons throws as its card is built, and the whole panel with it.
local icons = {}
local drawn = fs.readFile(`{ROOT}/src/Global/Client/UI/Icons.luau`)
for _, icon in EIcons do
	icons[icon] = string.find(drawn, `\n\t{icon} = table.freeze({"{"} Image`, 1, true) ~= nil
end
local HELD = { "Count", "Level", "Owned", "Order", "Orders", "Done", "Achievements", "Share", "Playing", "On", "Of" }
table.insert(HELD, "Difficulty")

for _, place in { { Name = "match", IsMatch = true, Own = "Game" }, { Name = "lobby", IsMatch = false, Own = "Lobby" } } do
	local commands = commandsIn({ "src/Global/Server", `src/{place.Own}/Server` })
	-- `bench` is the client's own on a computer, and its server's half is found as any other.
	local seen, count = {}, 0
	local tabs = AdminCore.TabsOf(place.IsMatch)
	check(#tabs <= 6, `the {place.Name}'s bar has room for six tabs`)
	for _, tab in tabs do
		for _, section in tab.Sections do
			for _, action in section.Actions do
				local at = `{place.Name}, {action.Id}`
				count += 1
				check(not seen[action.Id], `{at}: named once`)
				seen[action.Id] = true
				check(#action.Id <= 64 and #(action.Held or "") <= 64, `{at}: its Id fits on the wire`)
				check(icons[action.Icon], `{at}: {action.Icon} has a picture`)
				check(action.Accent ~= nil, `{at}: has a colour`)
				check(not action.Held or table.find(HELD, action.HeldKind), `{at}: says how much they have`)
				check(action.HeldKind ~= "Of" or action.HeldMost, `{at}: out of how many`)
				for _, isTaking in { false, true } do
					if isTaking and not action.Take then continue end
					local form = AdminCore.FormOf(action, isTaking)
					check(commands[form.Command], `{at}: no command {form.Command} in this place`)
					local amount = if form.Amount then form.Amount.Start else 0
					check(not form.Amount or AdminCore.Hold(form.Amount, amount) == amount, `{at}: starts in bounds`)
					for _, option in if form.Choice then form.Choice.Options else { { Word = "", Value = nil } } do
						local arguments = form.Args("@Ann", amount, option.Value, "words")
						if not AdminCore.NeedsPlayers(action) then
							check(not table.find(arguments, "@Ann"), `{at}: is for nobody picked`)
							continue
						end
						check(table.find(arguments, "@Ann"), `{at}: names who it is for`)
					end
					-- AdminUI/Details' wordSize: under 16 px a word is too long for its button.
					local options = if form.Choice and form.Choice.Caption ~= "RARITY" then form.Choice.Options else {}
					for _, option in options do
						local room = (380 - 10 * (#options - 1)) // #options
						local word = option.Short or option.Word
						check(
							(room - 8) // (#word * 0.73) >= 16,
							`{at}: "{word}" is too long for its button ({room} px)`
						)
					end
				end
			end
		end
	end
	print(`{place.Name}: {count} cards`)
end

-- AdminCore is in every place and cannot read the match's own Core: its last tutorial scene is copied.
local TutorialCore = H.require("ReplicatedStorage/Shared/Core/TutorialCore")
for _, section in AdminCore.TabsOf(true)[4].Sections do
	for _, action in section.Actions do
		if action.Id ~= "TutorialScene" then continue end
		check(action.Amount.Max == TutorialCore.SCENES.LAST, "TUTORIAL SCENE goes to the last scene there is")
	end
end

-- ============================== Missions ==============================

local function newProfile(level: number): any
	return {
		Gems = 0,
		Level = level,
		Xp = 0,
		OwnedClasses = { 1 },
		SelectedClass = 1,
		Loadout = { Owned = {}, Equipped = {} },
		Orders = {},
		Achievements = {},
		Records = {},
		Entitlements = {},
		Receipts = {},
		Tutorial = { Step = 0 },
	}
end
local function isOpen(profile: any, mission: any): boolean
	return MissionsCore.IsOpenBy(mission, MissionsCore.StandingOf(profile))
end

local STORY = MissionsCore.STORY
for number, mission in STORY do
	for hardest, difficulty in MapsCore.DIFFICULTIES do
		local at = `{mission.Name} up to {difficulty}`
		local profile = newProfile(1)
		local isNothing = number == 1 and hardest == 1
		check(savedThings.OpenMissions(profile, { mission }, hardest) == (if isNothing then 0 else 1), `{at}: changed`)
		check(isOpen(profile, mission), `{at}: open at level 1`)
		check(MapsCore.HardestOpen(profile, mission.Name) == hardest, `{at}: that far and no further`)
		check(not MissionsCore.Has(profile, mission.Name, "IsDone"), `{at}: its own goal is left to do`)
		check(profile.Level == 1 and profile.Gems == 0, `{at}: no level nor Gems given`)
		for before = 1, number - 1 do
			check(isOpen(profile, STORY[before]), `{at}: {STORY[before].Name} before it is open too`)
		end
		if STORY[number + 1] then check(not isOpen(profile, STORY[number + 1]), `{at}: the next one stays shut`) end
		check(savedThings.OpenMissions(profile, { mission }, hardest) == 0, `{at}: nothing new the second time`)

		savedThings.ForgetMissions(profile, { mission })
		check(MapsCore.HardestOpen(profile, mission.Name) == 1, `{at}: started over`)
		check(number == 1 or not isOpen(profile, mission), `{at}: shut again, its level not reached`)
		check(number == 1 or isOpen(profile, STORY[number - 1]), `{at}: the one before it is left alone`)
	end
end

local all = newProfile(1)
check(savedThings.OpenMissions(all, STORY, #MapsCore.DIFFICULTIES) == #STORY, "every mission changed")
local held = AdminCore.Holdings(all, 1, os.time())
for _, mission in STORY do
	check(held[`Mission:{string.lower(mission.Name)}`] == #MapsCore.DIFFICULTIES, `{mission.Name} is open to Hell`)
end
check(held.Missions == #STORY, "the panel counts them all open")

-- EVERYTHING opens them all too.
local everything = newProfile(1)
check(savedThings.GiveEverything(everything) > 0, "everything gives something")
local owned = AdminCore.Holdings(everything, 1, os.time())
for _, mission in STORY do
	check(owned[`Mission:{string.lower(mission.Name)}`] == #MapsCore.DIFFICULTIES, `everything opens {mission.Name}`)
end
check(owned.Titles == #TitlesCore.TITLES and owned.GoldSkins == 1, "everything gives the titles and gold skins")
for _, emote in DataCore.Emotes.All do
	check(EmotesCore.Owns(everything, emote), `everything gives {emote.Name}`)
end
check(savedThings.GiveEverything(everything) == 0, "and nothing new the second time")

-- What was done by playing is never less.
local far = newProfile(50)
far.DifficultyBest = { [MapsCore.DifficultyKey("Crystals", "Normal")] = MapsCore.BossBest(7) }
savedThings.OpenMissions(far, STORY, 4)
check(far.DifficultyBest[MapsCore.DifficultyKey("Crystals", "Normal")] == MapsCore.BossBest(7), "a better best stays")
check(not MissionsCore.Has(far, "TRex", "IsBought"), "a level reached is not marked as bought")
check(savedThings.ForgetMissions(far, STORY) == #STORY and far.Missions == nil, "the whole story over")
check(savedThings.ForgetMissions(far, STORY) == 0, "and nothing left to forget")

-- ============================== Titles, emotes, gold ==============================

local kept = newProfile(1)
check(savedThings.GiveTitles(kept, { TitlesCore.TITLES[2] }) == 1, "a title given")
check(kept.Titles.Toasted ~= nil and not kept.Titles.Toasted[TitlesCore.TITLES[2].Name], "one alone is told")
check(savedThings.GiveTitles(kept, { TitlesCore.TITLES[2] }) == 0, "and given once")
kept.Titles.Worn = TitlesCore.TITLES[2].Name
check(savedThings.TakeTitles(kept, { TitlesCore.TITLES[2] }) == 1, "and taken")
check(TitlesCore.WornOf(kept) == nil and kept.Titles.Worn == nil, "off their name too")
local veteran = newProfile(99)
local taken, earned = savedThings.TakeTitles(veteran, { TitlesCore.TITLES[1] })
check(taken == 0 and earned == 1, "a title earned stays, and is said to be")

for _, emote in DataCore.Emotes.All do
	local owner = newProfile(1)
	local isFree = EmotesCore.Owns(owner, emote)
	check(savedThings.GiveEmotes(owner, { emote }) == (if isFree then 0 else 1), `{emote.Name}: given`)
	check(EmotesCore.Owns(owner, emote), `{emote.Name}: owned`)
	local back, stays = savedThings.TakeEmotes(owner, { emote })
	check(back == (if isFree then 0 else 1) and stays == (if isFree then 1 else 0), `{emote.Name}: taken`)
	check(EmotesCore.Owns(owner, emote) == isFree, `{emote.Name}: as it was`)
end
check(savedThings.GiveGold(kept) == 1 and savedThings.TakeGold(kept) == 1, "gold given and taken")
check(savedThings.TakeGold(kept) == 0, "gold taken once")

-- ============================== On the wire ==============================

-- Everything there is to have at once, in a match with every relic and passive set: Admin.Holdings takes 500.
local full = newProfile(99)
savedThings.GiveEverything(full)
full.Equipment = { Owned = {}, CosmeticsOwned = {} }
for _, item in DataCore.Equipment.All do
	full.Equipment.Owned[item.Name] = true
end
for _, cosmetic in DataCore.Cosmetics.All do
	full.Equipment.CosmeticsOwned[cosmetic.Name] = true
end
for _, entry in AchievementsCore.LIST do
	full.Achievements[entry.Name] = 1
end
local keys = #DataCore.Relics.All + #H.require(CORE .. "PassivesCore").PASSIVES + 3
keys += #DataCore.Shards.All + #DataCore.Potions.All + #H.require(CORE .. "ShopCore").OFFERS
for key, value in AdminCore.Holdings(full, 1, os.time()) do
	keys += 1
	check(type(value) == "number" and value == value, `{key} is a number`)
end
print(`a full save: {keys} numbers of 500`)
local started = os.clock()
for _ = 1, 200 do
	AdminCore.Holdings(full, 1, 0)
end
print(`Holdings: {math.round((os.clock() - started) * 5000) / 1000} ms each`)
check(keys <= 500, "what a full save has fits in Admin.Holdings")

print(`{checks} checks, {failed} failed`)
if failed > 0 then process.exit(1) end
