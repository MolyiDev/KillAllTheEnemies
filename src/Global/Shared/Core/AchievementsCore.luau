-- The achievements (the ORDERS screen's ACHIEVEMENTS), the same on both sides: each one's words, picture, goal and
-- prizes, how far a profile has got, and which are done. Finished once and for good, wherever that happens
-- (AchievementsService), its prizes waiting for its player's next look at the tab (waitingPrizes), each with a Roblox
-- badge (EBadges, BadgesService).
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
	-- One for whoever collects hard badges: its moment is the biggest there is (AchievementsController).
	IsHardest: boolean,
}

local AchievementsCore = {}

-- What each rarity pays. The whole list comes to 341,050 Gems (Balance.md section 17, where a change is
-- argued).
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
	-- Its rarity's (XP) where nil.
	Xp: number?,
	Goal: TitlesCore.TGoal?,
	GivesTitle: string?,
	Hint: string?,
	IsHardest: boolean?,
	-- A cosmetic (its Name) given with the Gems and XP, and an emote.
	Cosmetic: string?,
	Emote: string?,
}

local function achievement(spec: TSpec): TAchievement
	local title = if spec.GivesTitle then TitlesCore.ByName[spec.GivesTitle] else nil
	assert(title or spec.Goal, `AchievementsCore: {spec.Name} has no goal`)
	assert(title or spec.Description, `AchievementsCore: {spec.Name} says nothing to do`)
	-- A title's is frozen already.
	local goal = if title then title.Goal else table.freeze(spec.Goal :: TitlesCore.TGoal)
	assert(goal.KeptBy == nil or goal.KeptBy == spec.Name, `AchievementsCore: {spec.Name}'s goal is kept by another`)
	local prizes = { PrizesCore.Gems(spec.Gems), PrizesCore.Xp(spec.Xp or XP[spec.Rarity]) }
	if spec.Cosmetic then table.insert(prizes, PrizesCore.Cosmetic(spec.Cosmetic)) end
	if spec.Emote then table.insert(prizes, PrizesCore.Emote(spec.Emote)) end

	return table.freeze({
		Id = spec.Id,
		Name = spec.Name,
		Title = spec.Title,
		Description = spec.Description or TitlesCore.DescriptionOf(title :: TitlesCore.TTitle),
		Note = spec.Note,
		Picture = spec.Picture,
		Rarity = spec.Rarity,
		Goal = goal,
		Prizes = table.freeze(prizes),
		GivesTitle = spec.GivesTitle,
		Hint = spec.Hint,
		IsHardest = spec.IsHardest == true,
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
		Picture = EIcons.AchievementBabySteps,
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
		Goal = { Kind = "Page", Of = "Relics", Target = 1 },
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
	achievement({
		Id = 37,
		Name = "MissionAccomplished",
		Title = "MISSION ACCOMPLISHED",
		Description = "Finish a mission",
		Note = "The commander almost smiled.",
		Picture = EIcons.AchievementMissionAccomplished,
		Rarity = "Common",
		Gems = 100,
		Goal = { Kind = "Feat", Of = EFeats.Missions, Target = 1 },
	}),
	-- The Decoy picks its own pose (decoyPose): what it dances is the player's to dance from then on.
	achievement({
		Id = 48,
		Name = "SixSeven",
		Title = "SIX SEVEN",
		Description = "Get your Decoy to do the 67",
		Note = "It picks its own moves. Keep throwing.",
		Picture = EIcons.AchievementSixSeven,
		Rarity = "Common",
		Gems = 100,
		Goal = { Kind = "Feat", Of = EFeats.DecoySixSeven, Target = 1 },
		Emote = "67",
	}),
	achievement({
		Id = 49,
		Name = "GangnamStyle",
		Title = "GANGNAM STYLE",
		Description = "Get your Decoy to dance Gangnam Style",
		Note = "It learned from the best.",
		Picture = EIcons.AchievementGangnam,
		Rarity = "Common",
		Gems = 100,
		Goal = { Kind = "Feat", Of = EFeats.DecoyGangnam, Target = 1 },
		Emote = "Gangnam Style",
	}),
	achievement({
		Id = 51,
		Name = "Dab",
		Title = "DAB ON THEM",
		Description = "Get your Decoy to dab",
		Note = "The monsters did not see it coming.",
		Picture = EIcons.AchievementDab,
		Rarity = "Common",
		Gems = 100,
		Goal = { Kind = "Feat", Of = EFeats.DecoyDab, Target = 1 },
		Emote = "Dab",
	}),
	-- UNCOMMON: the first days.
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
	achievement({
		Id = 38,
		Name = "HomeSafe",
		Title = "HOME SAFE",
		Description = "Ride a drop pod home",
		Note = "You can stay longer next time.",
		Picture = EIcons.AchievementHomeSafe,
		Rarity = "Uncommon",
		Gems = 200,
		Goal = { Kind = "Feat", Of = EFeats.Extractions, Target = 1 },
	}),
	achievement({
		Id = 39,
		Name = "MadScientist",
		Title = "MAD SCIENTIST",
		Description = "Brew 25 potions",
		Note = "Do not drink the green one.",
		Picture = EIcons.AchievementMadScientist,
		Rarity = "Uncommon",
		Gems = 300,
		Goal = { Kind = "Brews", Target = 25 },
	}),
	achievement({
		Id = 46,
		Name = "PoweredUp",
		Title = "POWERED UP",
		Description = "Pick every passive",
		Note = "Try them all, then pick a favorite.",
		Picture = EIcons.UpgradeOvercharge,
		Rarity = "Uncommon",
		Gems = 250,
		Goal = { Kind = "Page", Of = "Passives", KeptBy = "PoweredUp" },
	}),
	-- RARE: the first weeks.
	achievement({
		Id = 13,
		Name = "BugSpray",
		Title = "BUG SPRAY",
		Description = "Defeat the Spider Queen",
		Note = "Shoot the egg sacs first.",
		Picture = EIcons.SpiderQueen,
		Rarity = "Rare",
		Gems = 400,
		Goal = { Kind = "Boss", Of = "Spider Queen", Target = 1 },
	}),
	-- The T-Rex has two: this one gets away, and the Crystal one's death is EXTINCT.
	achievement({
		Id = 47,
		Name = "BoneToPick",
		Title = "BONE TO PICK",
		Description = "Defeat the Broken T-Rex",
		Note = "It got away. It will be back.",
		Picture = EIcons.BrokenTRex,
		Rarity = "Rare",
		Gems = 400,
		Goal = { Kind = "Boss", Of = "Broken T-Rex", Target = 1 },
	}),
	achievement({
		Id = 14,
		Name = "SquadGoals",
		Title = "SQUAD GOALS",
		Description = "Beat a boss with a squad of 4",
		Note = "Bring friends. Or make some.",
		Picture = EIcons.AchievementSquadGoals,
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
		Picture = EIcons.AchievementNobody,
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
		Id = 40,
		Name = "WellOiled",
		Title = "NOT ONE BOLT LOST",
		Description = "Guard the Drill without it breaking down",
		Note = "It runs like new.",
		Picture = EIcons.MegaDrill,
		Rarity = "Rare",
		Gems = 400,
		Goal = { Kind = "Feat", Of = EFeats.CleanDrills, Target = 1 },
	}),
	achievement({
		Id = 50,
		Name = "RescueBravo",
		Title = "RESCUE BRAVO",
		Description = "Free all four of squad Bravo",
		Note = "Kane owes you one. He pays in daps.",
		Picture = EIcons.EmoteDap,
		Rarity = "Rare",
		Gems = 500,
		Goal = { Kind = "Mission", Of = "Bravo", Target = 1 },
		Emote = "Dap",
	}),
	achievement({
		Id = 19,
		Name = "RelicHunter",
		Title = "RELIC HUNTER",
		Note = "Every chest could be the last one.",
		Picture = EIcons.RelicBloodMoonIdol,
		Rarity = "Rare",
		Gems = 3000,
		GivesTitle = "Relic Hunter",
	}),
	achievement({
		Id = 44,
		Name = "MonsterExpert",
		Title = "MONSTER EXPERT",
		Note = "You know them by their bite.",
		Picture = EIcons.EnemyEmbalmer,
		Rarity = "Rare",
		Gems = 500,
		GivesTitle = "Monster Expert",
	}),
	-- EPIC: what a good player works toward.
	achievement({
		Id = 6,
		Name = "Extinct",
		Title = "EXTINCT",
		-- He gets away as the Broken one: only the Crystal one dies.
		Description = "Defeat the Crystal T-Rex",
		Note = "Again.",
		Picture = EIcons.CrystalTRex,
		Rarity = "Epic",
		Gems = 1000,
		Goal = { Kind = "Boss", Of = "Crystal T-Rex", Target = 1 },
	}),
	achievement({
		Id = 20,
		Name = "SeenItAll",
		Title = "SEEN IT ALL",
		Description = "See every run event",
		Note = "The Index keeps the list.",
		Picture = EIcons.AchievementSeenItAll,
		Rarity = "Epic",
		Gems = 1000,
		Goal = { Kind = "Page", Of = "Events", KeptBy = "SeenItAll" },
	}),
	achievement({
		Id = 21,
		Name = "Untouchable",
		Title = "UNTOUCHABLE",
		Description = "Kill 150 monsters in a row without getting hit",
		Note = "One scratch and the count starts over.",
		Picture = EIcons.UpgradeSpeed,
		Rarity = "Epic",
		Gems = 1500,
		Goal = { Kind = "Feat", Of = EFeats.Streak, Target = 150 },
	}),
	achievement({
		Id = 22,
		Name = "DressedToKill",
		Title = "DRESSED TO KILL",
		Description = "Own a boss's whole set",
		Note = "Each boss drops its own set, piece by piece.",
		Picture = EIcons.AchievementDressedToKill,
		Rarity = "Epic",
		Gems = 3000,
		Goal = { Kind = "Set" },
	}),
	achievement({
		Id = 23,
		Name = "MasterClass",
		Title = "MASTER CLASS",
		Description = "Max out every ability of a class",
		Note = "Any class. Even Human.",
		Picture = EIcons.AchievementMasterClass,
		Rarity = "Epic",
		Gems = 1000,
		Goal = { Kind = "AnyClassMax" },
	}),
	achievement({
		Id = 24,
		Name = "ToughCookie",
		Title = "TOUGH COOKIE",
		Description = "Clear wave 20 on Hard",
		Note = "Defeat the first boss on Normal to open Hard.",
		Picture = EIcons.SkullHorned,
		Rarity = "Epic",
		Gems = 1500,
		Goal = { Kind = "Feat", Of = EFeats.WaveHard, Target = 20 },
	}),
	achievement({
		Id = 41,
		Name = "OldSchool",
		Title = "OLD SCHOOL",
		Description = "Clear wave 10 alone with only the Pistol",
		Note = "No Robux items. Aim well.",
		Picture = EIcons.WeaponGlock19,
		Rarity = "Epic",
		Gems = 1500,
		Goal = { Kind = "Feat", Of = EFeats.WavePistol, Target = 10 },
	}),
	achievement({
		Id = 45,
		Name = "PotionMaster",
		Title = "POTION MASTER",
		Note = "One of each. Label the bottles.",
		Picture = EIcons.AchievementPotionMaster,
		Rarity = "Epic",
		Gems = 1000,
		GivesTitle = "Potion Master",
	}),
	-- An emote each, for what is hard enough to show off.
	achievement({
		Id = 52,
		Name = "WhileTheyPartied",
		Title = "WHILE THEY PARTIED",
		Description = "Clear 5 waves in a row without getting hit, on Hard or harder",
		Note = "You were in the gym.",
		Picture = EIcons.AchievementHuss,
		Rarity = "Epic",
		Gems = 1500,
		Goal = { Kind = "Feat", Of = EFeats.CleanWaves, Target = 5 },
		Emote = "Huss",
	}),
	achievement({
		Id = 53,
		Name = "InfiniteAura",
		Title = "INFINITE AURA",
		Description = "Beat a boss without getting hit once, on Hard or harder",
		Note = "It never even touched you.",
		Picture = EIcons.AchievementAura,
		Rarity = "Epic",
		Gems = 1500,
		Goal = { Kind = "Feat", Of = EFeats.UnhitBosses, Target = 1 },
		Emote = "Aura",
	}),
	achievement({
		Id = 54,
		Name = "MonkeySee",
		Title = "MONKEY SEE",
		Description = "Clear wave 20 with a squad of 4 and nobody going down",
		Note = "Everybody did what the good one did.",
		Picture = EIcons.AchievementCopyMe,
		Rarity = "Epic",
		Gems = 1500,
		Goal = { Kind = "Feat", Of = EFeats.WaveTogether, Target = 20 },
		Emote = "Copy Me",
	}),
	-- The whole index (IndexCore.WHOLE), and the look nobody can get another way.
	achievement({
		Id = 25,
		Name = "Curator",
		Title = "CURATOR",
		Note = "Somebody had to write it all down.",
		Picture = EIcons.AchievementCurator,
		Rarity = "Epic",
		Gems = 5000,
		GivesTitle = "Curator",
		Cosmetic = "Collector Aura",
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
		Gems = 7500,
		Xp = 300,
		Goal = { Kind = "Feat", Of = EFeats.WaveNightmare, Target = 20 },
	}),
	achievement({
		Id = 27,
		Name = "Unbreakable",
		Title = "UNBREAKABLE",
		Note = "A hundred waves. Drink some water.",
		Picture = EIcons.AchievementUnbreakable,
		Rarity = "Legendary",
		Gems = 10000,
		Xp = 500,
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
		Gems = 7500,
		Xp = 300,
		Goal = { Kind = "Classes" },
	}),
	achievement({
		Id = 42,
		Name = "WebCollector",
		Title = "WEB COLLECTOR",
		Description = "Own every weapon only the Web of Fortune sells",
		Note = "The Queen knows your name now.",
		Picture = EIcons.WeaponEyeBook,
		Rarity = "Legendary",
		Gems = 10000,
		Xp = 300,
		Goal = { Kind = "MarketGuns" },
	}),
	achievement({
		Id = 43,
		Name = "InAHurry",
		Title = "IN A HURRY",
		Description = "Defeat the first boss in 6 minutes on Hard or harder",
		Note = "No Robux items. Skip everything.",
		Picture = EIcons.AchievementInAHurry,
		Rarity = "Legendary",
		Gems = 5000,
		Xp = 300,
		Goal = { Kind = "Feat", Of = EFeats.FastBosses, Target = 1 },
	}),
	achievement({
		Id = 31,
		Name = "NotAScratch",
		Title = "NOT A SCRATCH",
		Note = "No Robux items. Just you and it.",
		Picture = EIcons.UpgradeArmor,
		Rarity = "Legendary",
		Gems = 5000,
		Xp = 300,
		GivesTitle = "Not A Scratch",
		IsHardest = true,
	}),
	achievement({
		Id = 32,
		Name = "LoneWolf",
		Title = "LONE WOLF",
		Note = "No Robux items. One life. Good luck.",
		Picture = EIcons.AchievementLoneWolf,
		Rarity = "Legendary",
		Gems = 10000,
		Xp = 500,
		GivesTitle = "Lone Wolf",
		IsHardest = true,
	}),
	achievement({
		Id = 29,
		Name = "HellAndBack",
		Title = "HELL AND BACK",
		Description = "Clear wave 20 on Hell",
		Note = "Nobody will believe you.",
		Picture = EIcons.SkullBurning,
		Rarity = "Mythic",
		Gems = 15000,
		Xp = 800,
		Goal = { Kind = "Feat", Of = EFeats.WaveHell, Target = 20 },
	}),
	achievement({
		Id = 30,
		Name = "Apocalypse",
		Title = "APOCALYPSE",
		Description = "Kill 1,000,000 monsters",
		Note = "You are what the monsters fear.",
		Picture = EIcons.AchievementApocalypse,
		Rarity = "Mythic",
		Gems = 50000,
		Xp = 1500,
		GivesTitle = "Apocalypse",
	}),
	-- The hardest there is, with the two over them, for whoever collects hard badges: each a skill, so nothing bought in
	-- the run helps (EFeats), and each gives a title that wears its medal.
	achievement({
		Id = 33,
		Name = "Flawless",
		Title = "FLAWLESS",
		Note = "No Robux items. One scratch ends it.",
		Picture = EIcons.AchievementFlawless,
		Rarity = "Mythic",
		Gems = 15000,
		Xp = 800,
		GivesTitle = "Flawless",
		IsHardest = true,
	}),
	achievement({
		Id = 34,
		Name = "KingOfHell",
		Title = "KING OF HELL",
		Note = "No Robux items. Bring your best squad.",
		Picture = EIcons.AchievementKingOfHell,
		Rarity = "Mythic",
		Gems = 30000,
		Xp = 1000,
		GivesTitle = "King Of Hell",
		IsHardest = true,
	}),
	achievement({
		Id = 35,
		Name = "Impossible",
		Title = "IMPOSSIBLE",
		Note = "No Robux items. Prove the name wrong.",
		Picture = EIcons.AchievementImpossible,
		Rarity = "Mythic",
		Gems = 50000,
		Xp = 1500,
		GivesTitle = "Impossible",
		IsHardest = true,
	}),
	achievement({
		Id = 36,
		Name = "HundredPercent",
		Title = "100%",
		Note = "All of them. Yes, that one too.",
		Picture = EIcons.AchievementHundredPercent,
		Rarity = "Mythic",
		Gems = 100000,
		Xp = 2000,
		GivesTitle = "100%",
		IsHardest = true,
	}),
} :: { TAchievement })
AchievementsCore.COUNT = #AchievementsCore.LIST
assert(
	TitlesCore.ByName["100%"].Goal.Target == AchievementsCore.COUNT - 1,
	"AchievementsCore: the 100% title asks for every other achievement: write their number in TitlesCore"
)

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

-- Each count of `profile` a console command can raise, flat and by key: kills by enemy, bosses, events met and
-- completed, relics and passives found, weapon and ability levels, classes, equipment, brews, and the best waves
-- (RECORD). The service compares two of these to learn what a command added (TProfile.Cheated).
function AchievementsCore.CountsOf(profile: TProfile.TProfile): { [string]: number }
	local counts = {}
	for name, entry in profile.Index or {} do
		counts[`Kill:{name}`] = entry.Kills
	end
	for name, times in profile.BossFights or {} do
		counts[`Boss:{name}`] = times
	end
	for name, mission in profile.Missions or {} do
		counts[`Mission:{name}`] = if mission.IsDone then 1 else 0
	end
	for name, entry in profile.Events or {} do
		counts[`Event:{name}`] = entry.Completed or 0
		counts[`Met:{name}`] = entry.Met
	end
	for name, entry in profile.Relics or {} do
		counts[`Relic:{name}`] = entry.Found
	end
	for name, entry in profile.Passives or {} do
		counts[`Passive:{name}`] = entry.Found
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
	for name, entry in if profile.Mutation then profile.Mutation.Found else {} do
		counts[`Brew:{name}`] = entry.Brewed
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
	local index, fights, events, relics, passives = {}, {}, {}, {}, {}
	for name, entry in profile.Index or {} do
		local key = `Kill:{name}`
		if isKept(key, entry.Kills) then index[name] = { Kills = left(key, entry.Kills) } end
	end
	for name, times in profile.BossFights or {} do
		fights[name] = left(`Boss:{name}`, times)
	end
	for name, entry in profile.Events or {} do
		local key = `Met:{name}`
		if not isKept(key, entry.Met) then continue end
		events[name] = { Met = left(key, entry.Met), Completed = left(`Event:{name}`, entry.Completed or 0) }
	end
	for name, entry in profile.Relics or {} do
		local key = `Relic:{name}`
		if isKept(key, entry.Found) then relics[name] = { Found = left(key, entry.Found) } end
	end
	for name, entry in profile.Passives or {} do
		local key = `Passive:{name}`
		if isKept(key, entry.Found) then passives[name] = { Found = left(key, entry.Found) } end
	end
	clean.Index, clean.BossFights, clean.Events, clean.Relics = index, fights, events, relics
	if profile.Missions then
		local missions = table.clone(profile.Missions) :: any
		for name, mission in profile.Missions do
			if not mission.IsDone or left(`Mission:{name}`, 1) > 0 then continue end
			missions[name] = table.clone(mission)
			missions[name].IsDone = nil
		end
		clean.Missions = missions
	end
	clean.Passives = passives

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

	local mutation = profile.Mutation
	if mutation then
		local found = {}
		for name, entry in mutation.Found do
			local key = `Brew:{name}`
			if isKept(key, entry.Brewed) then found[name] = { Brewed = left(key, entry.Brewed) } end
		end
		clean.Mutation = table.clone(mutation)
		clean.Mutation.Found = found
	end

	return clean
end

-- What `entry`'s count must reach.
function AchievementsCore.TargetOf(entry: TAchievement): number
	return TitlesCore.TargetOf(entry)
end

-- How far a profile has got toward `entry`, held to its target. `clean` is the profile's Clean.
function AchievementsCore.ProgressOf(clean: TProfile.TProfile, entry: TAchievement): number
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
