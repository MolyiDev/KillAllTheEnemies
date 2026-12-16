-- The achievements (the MISSIONS screen's ACHIEVEMENTS), the same on both sides: each one's words, picture, goal and
-- prizes, how far a profile has got, and which are done. Finished once and for good, paid the moment it happens
-- wherever that is (AchievementsService), each with a Roblox badge (EBadges, BadgesService).
--
-- The goals are the titles' (TitlesCore.TGoal), worked out from what the profile already keeps, so an achievement added
-- later is finished at once by whoever already met it. One that is also a title's goal names the title (`Title`): the
-- goal and its target are read from there, its card shows the title it gives, and the two can never differ.
-- Everything else here is a first or a feat no title asks for.
--
-- Saved by Name (TProfile.Achievements, AchievementsSeen; EBadges and tools/badges/catalog.json use it too): changing
-- a Name renames it in every save. Id is the wire's, never reused.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local EFeats = require(ReplicatedStorage.Types.Enums.EFeats)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

export type TAchievement = {
	Id: number,
	Name: string,
	-- Its words on screen, and its badge's name on Roblox.
	Title: string,
	-- What to do, in sentence case, and a line under it. A secret one shows its Hint in place of both until done.
	Description: string,
	Note: string,
	Picture: string,
	-- How rare it is: its medal's metal, and how big its moment is.
	Rarity: TData.TRarity,
	Goal: TitlesCore.TGoal,
	Prizes: { PrizesCore.TPrize },
	-- The title (TitlesCore Name) the same goal gives, shown with the prizes.
	GivesTitle: string?,
	Hint: string?,
}

local AchievementsCore = {}

-- What each rarity pays. The whole list comes to 68,050 Gems (Balance.md section 17, which is where a change is argued).
local XP: { [TData.TRarity]: number } = table.freeze({
	Common = 10,
	Uncommon = 20,
	Rare = 40,
	Epic = 75,
	Legendary = 100,
	Mythic = 100,
})

type TSpec = {
	Id: number,
	Name: string,
	Title: string,
	Description: string?,
	Note: string,
	Picture: string,
	Rarity: TData.TRarity,
	Gems: number,
	Goal: TitlesCore.TGoal?,
	GivesTitle: string?,
	Hint: string?,
}

local function achievement(spec: TSpec): TAchievement
	local title = if spec.GivesTitle then TitlesCore.ByName[spec.GivesTitle] else nil
	assert(title or spec.Goal, `AchievementsCore: {spec.Name} has no goal`)
	assert(title or spec.Description, `AchievementsCore: {spec.Name} says nothing to do`)
	return table.freeze({
		Id = spec.Id,
		Name = spec.Name,
		Title = spec.Title,
		Description = spec.Description or TitlesCore.DescriptionOf(title :: TitlesCore.TTitle),
		Note = spec.Note,
		Picture = spec.Picture,
		Rarity = spec.Rarity,
		Goal = if title then title.Goal else table.freeze(spec.Goal :: TitlesCore.TGoal),
		Prizes = table.freeze({ PrizesCore.Gems(spec.Gems), PrizesCore.Xp(XP[spec.Rarity]) }),
		GivesTitle = spec.GivesTitle,
		Hint = spec.Hint,
	})
end

-- In the order the wall shows them: the easiest first, by rarity. Ids are the wire's: append, never reuse.
AchievementsCore.LIST = table.freeze({
	-- COMMON: a first evening.
	achievement({
		Id = 1,
		Name = "PestControl",
		Title = "PEST CONTROL",
		Description = "Kill 100 monsters",
		Note = "The first hundred. There are more.",
		Picture = EIcons.EnemyBasic,
		Rarity = "Common",
		Gems = 100,
		Goal = { Kind = "Kills", Target = 100 },
	}),
	achievement({
		Id = 2,
		Name = "BabySteps",
		Title = "BABY STEPS",
		Description = "Reach wave 5",
		Note = "It only gets louder from here.",
		Picture = EIcons.WaveFlag,
		Rarity = "Common",
		Gems = 50,
		Goal = { Kind = "Wave", Target = 5 },
	}),
	achievement({
		Id = 3,
		Name = "FindersKeepers",
		Title = "FINDERS KEEPERS",
		Description = "Find a relic",
		Note = "Chests hide them. So does the dirt.",
		Picture = EIcons.TreasureChest,
		Rarity = "Common",
		Gems = 100,
		Goal = { Kind = "Relics", Target = 1 },
	}),
	achievement({
		Id = 4,
		Name = "PartyCrasher",
		Title = "PARTY CRASHER",
		Description = "Complete a run event",
		Note = "They drop in mid run. Join in.",
		Picture = EIcons.MeteorShower,
		Rarity = "Common",
		Gems = 100,
		Goal = { Kind = "Events", Target = 1 },
	}),
	achievement({
		Id = 5,
		Name = "SpidersGuest",
		Title = "SPIDER'S GUEST",
		Description = "Visit the Web of Fortune",
		Note = "She sells. Do not touch the web.",
		Picture = EIcons.WebOfFortune,
		Rarity = "Common",
		Gems = 50,
		Goal = { Kind = "Market", Target = 1 },
		Hint = "There is a cave in the lobby. Walk in.",
	}),
	-- UNCOMMON: the first days.
	achievement({
		Id = 6,
		Name = "Extinct",
		Title = "EXTINCT",
		Description = "Defeat the Skeleton T-Rex",
		Note = "Again.",
		Picture = EIcons.SkeletonTRex,
		Rarity = "Uncommon",
		Gems = 200,
		Goal = { Kind = "Boss", Of = "Skeleton T-Rex", Target = 1 },
	}),
	achievement({
		Id = 7,
		Name = "NewMe",
		Title = "NEW ME",
		Description = "Own a second class",
		Note = "Being Human was fine.",
		Picture = EIcons.ClassWitch,
		Rarity = "Uncommon",
		Gems = 150,
		Goal = { Kind = "Classes", Target = 2 },
	}),
	achievement({
		Id = 8,
		Name = "GunShow",
		Title = "GUN SHOW",
		Description = "Own 5 weapons",
		Note = "The free ones do not count.",
		Picture = EIcons.ArsenalCase,
		Rarity = "Uncommon",
		Gems = 250,
		Goal = { Kind = "Guns", Target = 5 },
	}),
	achievement({
		Id = 9,
		Name = "Diehard",
		Title = "DIEHARD",
		Note = "Past the boss and still standing.",
		Picture = EIcons.WaveTally,
		Rarity = "Uncommon",
		Gems = 250,
		GivesTitle = "Diehard",
	}),
	achievement({
		Id = 10,
		Name = "HordeBreaker",
		Title = "HORDE BREAKER",
		Description = "Kill 10,000 monsters",
		Note = "Guns that pierce get there faster.",
		Picture = EIcons.HordeBlast,
		Rarity = "Uncommon",
		Gems = 300,
		GivesTitle = "Horde Breaker",
	}),
	achievement({
		Id = 11,
		Name = "SnackTime",
		Title = "SNACK TIME",
		Description = "Go down to a boss",
		Note = "You were delicious.",
		Picture = EIcons.Skull,
		Rarity = "Uncommon",
		Gems = 100,
		Goal = { Kind = "Feat", Of = EFeats.BossDowns, Target = 1 },
		Hint = "Something big is hungry.",
	}),
	achievement({
		Id = 12,
		Name = "HotHands",
		Title = "HOT HANDS",
		Description = "Be holding the Hot Potato when it blows",
		Note = "You had one job.",
		Picture = EIcons.HotPotato,
		Rarity = "Uncommon",
		Gems = 150,
		Goal = { Kind = "Feat", Of = EFeats.HotPotatoes, Target = 1 },
		Hint = "Somebody has to be holding it.",
	}),
	-- RARE: the first weeks.
	achievement({
		Id = 13,
		Name = "BugSpray",
		Title = "BUG SPRAY",
		Description = "Defeat the Spider Queen",
		Note = "Wave 40. Shoot the egg sacs first.",
		Picture = EIcons.SpiderQueen,
		Rarity = "Rare",
		Gems = 400,
		Goal = { Kind = "Boss", Of = "Spider Queen", Target = 1 },
	}),
	achievement({
		Id = 14,
		Name = "SquadGoals",
		Title = "SQUAD GOALS",
		Description = "Beat a boss with a squad of 4",
		Note = "Bring friends. Or make some.",
		Picture = EIcons.Squad,
		Rarity = "Rare",
		Gems = 300,
		Goal = { Kind = "Feat", Of = EFeats.SquadBosses, Target = 1 },
	}),
	achievement({
		Id = 15,
		Name = "NobodyLeftBehind",
		Title = "NOBODY LEFT BEHIND",
		Description = "Clear a wave as the last one standing",
		Note = "Clear it and your squad gets back up.",
		Picture = EIcons.Revive,
		Rarity = "Rare",
		Gems = 300,
		Goal = { Kind = "Feat", Of = EFeats.LastStands, Target = 1 },
	}),
	achievement({
		Id = 16,
		Name = "FullyLoaded",
		Title = "FULLY LOADED",
		Description = "Upgrade a weapon to its last level",
		Note = "Five stars. No regrets.",
		Picture = EIcons.UpgradeDamage,
		Rarity = "Rare",
		Gems = 400,
		Goal = { Kind = "GunLevel" },
	}),
	achievement({
		Id = 17,
		Name = "Pancakes",
		Title = "PANCAKES",
		Description = "Crush 25 monsters with one slam",
		Note = "Wait for them. Then shoot the button.",
		Picture = EIcons.Crusher,
		Rarity = "Rare",
		Gems = 300,
		Goal = { Kind = "Feat", Of = EFeats.Crushed, Target = 25 },
		Hint = "Big press. Big crowd. One button.",
	}),
	achievement({
		Id = 18,
		Name = "Strike",
		Title = "STRIKE!",
		Description = "Lead the Boulder over 100 monsters",
		Note = "You were the bait. Good bait.",
		Picture = EIcons.Boulder,
		Rarity = "Rare",
		Gems = 300,
		Goal = { Kind = "Feat", Of = EFeats.Bowled, Target = 100 },
		Hint = "Run. Let it follow you.",
	}),
	achievement({
		Id = 19,
		Name = "RelicHunter",
		Title = "RELIC HUNTER",
		Note = "Every chest could be the last one.",
		Picture = EIcons.RelicBloodMoonIdol,
		Rarity = "Rare",
		Gems = 750,
		GivesTitle = "Relic Hunter",
	}),
	-- EPIC: what a good player works toward.
	achievement({
		Id = 20,
		Name = "SeenItAll",
		Title = "SEEN IT ALL",
		Description = "Complete every kind of run event",
		Note = "The Index keeps the list.",
		Picture = EIcons.Magnifier,
		Rarity = "Epic",
		Gems = 750,
		Goal = { Kind = "EventKinds" },
	}),
	achievement({
		Id = 21,
		Name = "Untouchable",
		Title = "UNTOUCHABLE",
		Description = "Kill 150 monsters in a row without getting hit",
		Note = "One scratch and the count starts over.",
		Picture = EIcons.UpgradeSpeed,
		Rarity = "Epic",
		Gems = 750,
		Goal = { Kind = "Feat", Of = EFeats.Streak, Target = 150 },
	}),
	achievement({
		Id = 22,
		Name = "DressedToKill",
		Title = "DRESSED TO KILL",
		Description = "Own a boss's whole set",
		Note = "Each boss drops its own set, piece by piece.",
		Picture = EIcons.BossSigil,
		Rarity = "Epic",
		Gems = 750,
		Goal = { Kind = "Set" },
	}),
	achievement({
		Id = 23,
		Name = "MasterClass",
		Title = "MASTER CLASS",
		Description = "Max out every ability of a class",
		Note = "Any class. Even Human.",
		Picture = EIcons.UltimateBurst,
		Rarity = "Epic",
		Gems = 1000,
		Goal = { Kind = "AnyClassMax" },
	}),
	achievement({
		Id = 24,
		Name = "ToughCookie",
		Title = "TOUGH COOKIE",
		Description = "Clear wave 20 on Hard",
		Note = "Hard opens at wave 50 on Normal.",
		Picture = EIcons.SkullHorned,
		Rarity = "Epic",
		Gems = 750,
		Goal = { Kind = "Feat", Of = EFeats.WaveHard, Target = 20 },
	}),
	achievement({
		Id = 25,
		Name = "Curator",
		Title = "CURATOR",
		Note = "Somebody had to write it all down.",
		Picture = EIcons.MonsterBook,
		Rarity = "Epic",
		Gems = 1000,
		GivesTitle = "Curator",
	}),
	-- LEGENDARY and MYTHIC: months.
	achievement({
		Id = 26,
		Name = "NightTerror",
		Title = "NIGHT TERROR",
		Description = "Clear wave 20 on Nightmare",
		Note = "They lose sleep over you now.",
		Picture = EIcons.SkullDemon,
		Rarity = "Legendary",
		Gems = 2000,
		Goal = { Kind = "Feat", Of = EFeats.WaveNightmare, Target = 20 },
	}),
	achievement({
		Id = 27,
		Name = "Unbreakable",
		Title = "UNBREAKABLE",
		Note = "A hundred waves. Drink some water.",
		Picture = EIcons.Trophy,
		Rarity = "Legendary",
		Gems = 2000,
		GivesTitle = "Unbreakable",
	}),
	achievement({
		Id = 28,
		Name = "Shapeshifter",
		Title = "SHAPESHIFTER",
		Description = "Own every class",
		Note = "Who are you today?",
		Picture = EIcons.ClassLich,
		Rarity = "Legendary",
		Gems = 4000,
		Goal = { Kind = "Classes" },
	}),
	achievement({
		Id = 31,
		Name = "NotAScratch",
		Title = "NOT A SCRATCH",
		Description = "Beat a boss alone without getting hit",
		Note = "No Robux items. Just you and it.",
		Picture = EIcons.UpgradeArmor,
		Rarity = "Legendary",
		Gems = 1500,
		Goal = { Kind = "Feat", Of = EFeats.CleanBosses, Target = 1 },
	}),
	achievement({
		Id = 32,
		Name = "LoneWolf",
		Title = "LONE WOLF",
		Description = "Clear wave 50 alone",
		Note = "No Robux items. One life. Good luck.",
		Picture = EIcons.Helmet,
		Rarity = "Legendary",
		Gems = 2500,
		Goal = { Kind = "Feat", Of = EFeats.WaveAlone, Target = 50 },
	}),
	achievement({
		Id = 29,
		Name = "HellAndBack",
		Title = "HELL AND BACK",
		Description = "Clear wave 20 on Hell",
		Note = "Nobody will believe you.",
		Picture = EIcons.SkullBurning,
		Rarity = "Mythic",
		Gems = 5000,
		Goal = { Kind = "Feat", Of = EFeats.WaveHell, Target = 20 },
	}),
	achievement({
		Id = 30,
		Name = "Apocalypse",
		Title = "APOCALYPSE",
		Description = "Kill 1,000,000 monsters",
		Note = "You are what the monsters fear.",
		Picture = EIcons.MonsterHorde,
		Rarity = "Mythic",
		Gems = 10000,
		GivesTitle = "Apocalypse",
	}),
	-- The hardest there is, for whoever collects them: each skill alone, so nothing bought in the run helps (EFeats).
	achievement({
		Id = 33,
		Name = "Flawless",
		Title = "FLAWLESS",
		Description = "Clear wave 20 alone without getting hit",
		Note = "No Robux items. One scratch ends it.",
		Picture = EIcons.PrismCore,
		Rarity = "Mythic",
		Gems = 4000,
		Goal = { Kind = "Feat", Of = EFeats.WaveUnhit, Target = 20 },
	}),
	achievement({
		Id = 34,
		Name = "KingOfHell",
		Title = "KING OF HELL",
		Description = "Clear wave 50 on Hell",
		Note = "No Robux items. Bring your best squad.",
		Picture = EIcons.Crown,
		Rarity = "Mythic",
		Gems = 7500,
		Goal = { Kind = "Feat", Of = EFeats.WaveHellUnbought, Target = 50 },
	}),
	achievement({
		Id = 35,
		Name = "Impossible",
		Title = "IMPOSSIBLE",
		Description = "Clear wave 20 on Hell alone, with no hits",
		Note = "No Robux items. Prove the name wrong.",
		Picture = EIcons.AuraGrand,
		Rarity = "Mythic",
		Gems = 10000,
		Goal = { Kind = "Feat", Of = EFeats.WaveHellUnhit, Target = 20 },
	}),
	achievement({
		Id = 36,
		Name = "HundredPercent",
		Title = "100%",
		Description = "Finish every other achievement",
		Note = "All of them. Yes, that one too.",
		Picture = EIcons.Star,
		Rarity = "Mythic",
		Gems = 10000,
		Goal = { Kind = "Achievements" },
	}),
} :: { TAchievement })
AchievementsCore.COUNT = #AchievementsCore.LIST

AchievementsCore.ById = {} :: { [number]: TAchievement }
AchievementsCore.ByName = {} :: { [string]: TAchievement }
-- An achievement's place in LIST, by Id: the wire's counts come in LIST's order.
AchievementsCore.IndexOf = {} :: { [number]: number }
for index, entry in AchievementsCore.LIST do
	assert(not AchievementsCore.ById[entry.Id], `AchievementsCore: two achievements with Id {entry.Id}`)
	assert(not AchievementsCore.ByName[entry.Name], `AchievementsCore: two achievements named {entry.Name}`)
	AchievementsCore.ById[entry.Id] = entry
	AchievementsCore.ByName[entry.Name] = entry
	AchievementsCore.IndexOf[entry.Id] = index
end
table.freeze(AchievementsCore.ById)
table.freeze(AchievementsCore.ByName)
table.freeze(AchievementsCore.IndexOf)

-- The best waves' keys among the counts, and what one stood at before a command's run (SetAside).
AchievementsCore.RECORD = "Record:"
AchievementsCore.TRUE_RECORD = "True"

-- How rare each rarity is, for sorting: the rarest of several finished together is shown last.
AchievementsCore.RARITY_ORDER =
	table.freeze({ Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6 })

-- Each count of `profile` a console command can raise, flat and by key: kills by enemy, bosses, events completed,
-- relics found, weapon and ability levels, classes and equipment, and the best waves (RECORD). The service compares two
-- of these to learn what a command added (TProfile.Cheated).
function AchievementsCore.CountsOf(profile: TProfile.TProfile): { [string]: number }
	local counts = {}
	for name, entry in profile.Index or {} do
		counts[`Kill:{name}`] = entry.Kills
	end
	for name, times in profile.BossFights or {} do
		counts[`Boss:{name}`] = times
	end
	for name, entry in profile.Events or {} do
		counts[`Event:{name}`] = entry.Completed or 0
	end
	for name, entry in profile.Relics or {} do
		counts[`Relic:{name}`] = entry.Found
	end
	for name, level in profile.Loadout.Owned do
		counts[`Gun:{name}`] = level
	end
	for key, level in profile.AbilityLevels or {} do
		counts[`Ability:{key}`] = level
	end
	for _, classId in profile.OwnedClasses do
		counts[`Class:{classId}`] = 1
	end
	for name in if profile.Equipment then profile.Equipment.Owned else {} do
		counts[`Piece:{name}`] = 1
	end
	for key, record in profile.Records do
		counts[AchievementsCore.RECORD .. key] = record.HighestReached
	end

	return counts
end

-- Keeps apart in `cheated` (TProfile.Cheated, changed in place) what a command moved each count by, from `before` to
-- `after` (CountsOf). A sum keeps the share that is not theirs. A best wave keeps the one a command's run reached and, as
-- TRUE_RECORD, the one it stood at: no wave up to the first counts until one past it is reached. Returns whether any
-- moved.
function AchievementsCore.SetAside(
	cheated: { [string]: number },
	before: { [string]: number },
	after: { [string]: number }
): boolean
	local hasMoved = false
	local function move(key: string, from: number, to: number)
		if from == to then return end
		hasMoved = true
		if string.sub(key, 1, #AchievementsCore.RECORD) == AchievementsCore.RECORD then
			local reached = cheated[key]
			-- Past an older one, what it stood at was earned.
			if not reached or from > reached then cheated[AchievementsCore.TRUE_RECORD .. key] = from end
			cheated[key] = to
			return
		end
		local aside = (cheated[key] or 0) + to - from
		cheated[key] = if aside > 0 then aside else nil
	end

	for key, count in after do
		move(key, before[key] or 0, count)
	end
	for key, count in before do
		if after[key] == nil then move(key, count, 0) end
	end

	return hasMoved
end

-- `profile` without what console commands added to it: itself for whoever never used one, else a copy of the parts a
-- goal reads with those counts taken off, a thing left with nothing gone from it.
function AchievementsCore.Clean(profile: TProfile.TProfile): TProfile.TProfile
	local cheated = profile.Cheated
	if not cheated then return profile end
	local function left(key: string, count: number): number
		return math.max(count - (cheated[key] or 0), 0)
	end
	-- Whether anything is left of a thing: one no command touched always is (a monster met and not killed counts 0).
	local function isKept(key: string, count: number): boolean
		return cheated[key] == nil or left(key, count) > 0
	end

	local clean = table.clone(profile) :: any
	local index, fights, events, relics = {}, {}, {}, {}
	for name, entry in profile.Index or {} do
		local key = `Kill:{name}`
		if isKept(key, entry.Kills) then index[name] = { Kills = left(key, entry.Kills) } end
	end
	for name, times in profile.BossFights or {} do
		fights[name] = left(`Boss:{name}`, times)
	end
	for name, entry in profile.Events or {} do
		events[name] = { Met = entry.Met, Completed = left(`Event:{name}`, entry.Completed or 0) }
	end
	for name, entry in profile.Relics or {} do
		local key = `Relic:{name}`
		if isKept(key, entry.Found) then relics[name] = { Found = left(key, entry.Found) } end
	end
	clean.Index, clean.BossFights, clean.Events, clean.Relics = index, fights, events, relics

	local records = {}
	for name, record in profile.Records do
		local key = AchievementsCore.RECORD .. name
		local reached = cheated[key]
		records[name] = if reached and record.HighestReached <= reached
			then { HighestReached = cheated[AchievementsCore.TRUE_RECORD .. key] or 0, HighestCompleted = 0 }
			else record
	end
	clean.Records = records

	local guns, levels, classes = {}, {}, {}
	for name, level in profile.Loadout.Owned do
		local key = `Gun:{name}`
		if isKept(key, level) then guns[name] = left(key, level) end
	end
	for key, level in profile.AbilityLevels or {} do
		levels[key] = math.max(left(`Ability:{key}`, level), 1)
	end
	for _, classId in profile.OwnedClasses do
		if isKept(`Class:{classId}`, 1) then table.insert(classes, classId) end
	end
	clean.Loadout = table.clone(profile.Loadout)
	clean.Loadout.Owned = guns
	clean.AbilityLevels = levels
	clean.OwnedClasses = classes

	local equipment = profile.Equipment
	if equipment then
		local pieces = {}
		for name in equipment.Owned do
			if isKept(`Piece:{name}`, 1) then pieces[name] = true end
		end
		clean.Equipment = table.clone(equipment)
		clean.Equipment.Owned = pieces
	end

	return clean
end

-- What `entry`'s count must reach.
function AchievementsCore.TargetOf(entry: TAchievement): number
	if entry.Goal.Kind == "Achievements" then return AchievementsCore.COUNT - 1 end
	return TitlesCore.TargetOf(entry)
end

-- How far a profile has got toward `entry`, held to its target. `clean` is the profile's Clean.
function AchievementsCore.ProgressOf(clean: TProfile.TProfile, entry: TAchievement): number
	if entry.Goal.Kind == "Achievements" then
		local finished = 0
		for _, other in AchievementsCore.LIST do
			-- One a console command gave is 0, and counts for nothing.
			if other ~= entry and (clean.Achievements[other.Name] or 0) > 0 then
				finished += 1
			end
		end
		return finished
	end
	return TitlesCore.ProgressOf(clean, entry)
end

-- Every achievement `profile` has met the goal of and was never paid for, in LIST's order.
function AchievementsCore.ReadyOf(profile: TProfile.TProfile): { TAchievement }
	local clean = AchievementsCore.Clean(profile)
	local ready = {}
	for _, entry in AchievementsCore.LIST do
		-- 0 is one a console command gave, which the real thing still finishes (and pays its badge).
		if (profile.Achievements[entry.Name] or 0) > 0 then continue end
		if AchievementsCore.ProgressOf(clean, entry) >= AchievementsCore.TargetOf(entry) then
			table.insert(ready, entry)
		end
	end

	return ready
end

-- The Gems every achievement pays in all.
function AchievementsCore.TotalGems(): number
	local total = 0
	for _, entry in AchievementsCore.LIST do
		total += PrizesCore.AmountOf(entry.Prizes, "Gems")
	end

	return total
end

return table.freeze(AchievementsCore)
