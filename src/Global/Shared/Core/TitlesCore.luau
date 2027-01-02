-- The titles (the cosmetics locker's TITLES, worn over the name on the lobby's head tags), the same on both sides:
-- each one's words, look and goal, and how far a profile has got toward it. A title is owned once its goal is met
-- (worked out from what the profile already keeps: kills by enemy, best waves, bosses fought, events completed, relics,
-- ability levels, a bundle's pass, the Robux donated), or once it was given by hand (TProfile.Titles.Granted). Nothing counts toward a
-- title on its own, so a title added later is owned at once by everybody who already met it.
--
-- Saved by Name (the worn one, the seen ones): changing a Name renames it in every save. Id is the wire's, never
-- reused.
--
-- The achievements (AchievementsCore) are met by the same goals: a goal is counted here, once, for both.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local BlackMarketCore = require(ReplicatedStorage.GlobalShared.Core.BlackMarketCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local DonationsCore = require(ReplicatedStorage.GlobalShared.Core.DonationsCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local IndexCore = require(ReplicatedStorage.GlobalShared.Core.IndexCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EFeats = require(ReplicatedStorage.Types.Enums.EFeats)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

-- What a goal counts. Of names the boss (Boss), the class (ClassMax), the shop offer (Bundle) or the feat (Feat:
-- TProfile.Feats, what a run did that nothing else keeps). Page counts what is discovered of a page of the lobby's
-- index (Of: IndexCore.TPageName), Index of all of it. Events counts every event completed; Guns the weapons got (never
-- the free starters), GunLevel the most levels bought for one; AnyClassMax the ability levels of the class that has the
-- most; MarketGuns the weapons only the black market sells; Armory the weapons Gems buy and those the other
-- achievements give (TGun.Achievement; Of: the one that asks); Brews the potions brewed; Set the pieces held of the boss's
-- set nearest whole; Donated the Robux given to the game in all (TProfile.Donations); Mission is
-- the mission named Of with its goal done; FinalBoss wave 100's boss beaten in each mission that has him, on each
-- difficulty (MissionsCore.FINALS); Story the missions finished, goal and boss; Daily the last day of the daily rewards
-- claimed. Achievements is the achievements
-- finished besides Of, the one that asks for them, and whole for good once Of itself is.
export type TGoalKind =
	"Level"
	| "Kills"
	| "Wave"
	| "Boss"
	| "Bosses"
	| "Events"
	| "Index"
	| "ClassMax"
	| "Trophies"
	| "Deaths"
	| "Friends"
	| "Equipment"
	| "Bundle"
	| "Page"
	| "Guns"
	| "GunLevel"
	| "Classes"
	| "AnyClassMax"
	| "Set"
	| "Market"
	| "MarketGuns"
	| "Armory"
	| "Brews"
	| "Feat"
	| "Achievements"
	| "Donated"
	| "Mission"
	| "FinalBoss"
	| "Story"
	| "Daily"

export type TGoal = {
	Kind: TGoalKind,
	-- Nil for a kind whose target is worked out (TitlesCore.TargetOf).
	Target: number?,
	Of: string?,
	-- The Name of the achievement whose finish keeps the goal met for good: for a list that grows (the index's pages).
	KeptBy: string?,
	-- The shop offer (ShopCore's Name) that gives it as well, its goal met or not.
	OrBundle: string?,
}

-- Anything with a goal: a title, an achievement.
export type TWithGoal = { Goal: TGoal }

-- How the words are drawn (GlobalClient/UI/TitleText). Colors: one is a flat colour, more a ramp left to right.
-- Flow: seconds the ramp takes to travel once across the word (nil: it stands). Shine: a light runs through the
-- letters now and then. Glow: a soft light round the letters, breathing with Pulse. Wave: the letters bob one after
-- another; Flicker: they stutter like a failing sign (both draw each letter on its own, its colour off the ramp).
-- Glitch: the word tears into slices now and then, its colours pulled apart. ShineEvery: seconds between two lights
-- through the letters. Crest: a picture (EIcons) on a medal of the title's rarity, worn before the word: the hardest
-- achievements' alone, their own medal, so a head tag shows what it took.
-- Particles: what drifts round the word (Cash: banknotes and coins turning over as they fall, the donors' own). Ink: the line round each letter (a dark of the first colour if nil).
-- IsTitleCase: written as its Name is, never in capitals (a blackletter face cannot be read in capitals).
export type TParticles = "Sparkle" | "Embers" | "Bubbles" | "Wisps" | "Flames" | "Snow" | "Orbit" | "Confetti" | "Cash"

export type TLook = {
	Font: string,
	-- An Enum.FontWeight's name, Bold if nil.
	Weight: string?,
	Colors: { Color3 },
	Ink: Color3?,
	Flow: number?,
	Shine: boolean?,
	Glow: Color3?,
	Pulse: boolean?,
	Wave: boolean?,
	Flicker: boolean?,
	Glitch: boolean?,
	ShineEvery: number?,
	Crest: string?,
	Particles: TParticles?,
	IsTitleCase: boolean?,
}

export type TTitle = {
	Id: number,
	Name: string,
	Rarity: TData.TRarity,
	Goal: TGoal,
	Look: TLook,
	-- What the locker's row says it takes, worked out from the goal (TitlesCore.DescriptionOf) unless written here.
	Description: string?,
}

local TitlesCore = {}

local rgb = Color3.fromRGB
-- Enum.FontWeight's names: a Core makes no engine object at load (the headless tools load it with no engine).
local heavy = "Heavy"
local bold = "Bold"

-- The achievements (AchievementsCore's Names) that ask for one boss, by its data Id. One whose boss no mission's map
-- has yet is out of 100%'s count, and back in it by itself once a map has the boss (tools/lune/achievements.luau checks
-- the list).
TitlesCore.ASKS_FOR_BOSS = table.freeze({
	BoneToPick = EEnemiesIds.BrokenTRex,
	Extinct = EEnemiesIds.CrystalTRex,
	Checkmate = EEnemiesIds.RedQueen,
	BugSpray = EEnemiesIds.SpiderQueen,
	GlassJaw = EEnemiesIds.CrystalGiant,
	CoolDown = EEnemiesIds.MoltenGiant,
	PickUpThePieces = EEnemiesIds.ShatteredGiant,
	Hardcore = EEnemiesIds.TheCore,
} :: { [string]: number })
local isWaiting: { [string]: true } = {}
local waitingCount = 0
-- The names of the bosses that are another version of one (TEnemy.VersionOf): their fights are counted under their own
-- name too (TProfile.BossFights), so a count of every boss passes them by.
local isVersion: { [string]: true } = {}
for _, enemy in DataCore.Enemies.Every do
	if enemy.VersionOf then isVersion[enemy.Name] = true end
end
for name, bossId in TitlesCore.ASKS_FOR_BOSS do
	if IndexCore.IsBossPlayed(bossId) then continue end
	isWaiting[name] = true
	waitingCount += 1
end
-- Wave 100's boss everywhere (MissionsCore.FINALS).
TitlesCore.FINAL = "FinalBoss"
-- The achievements of the giants, and the titles two of them give: in no list at all where the waves past 20 are not
-- (MapsCore.HasDeep), and there by themselves once they are.
TitlesCore.DEEP_ONLY = table.freeze({
	GlassJaw = true,
	CoolDown = true,
	PickUpThePieces = true,
	Hardcore = true,
	FinalBoss = true,
} :: { [string]: true })
local DEEP_TITLES: { [string]: true } = table.freeze({ Hardcore = true, ["Final Boss"] = true })
if not MapsCore.HasDeep() then
	isWaiting[TitlesCore.FINAL] = true
	waitingCount += 1
end

local function title(
	id: number,
	name: string,
	rarity: TData.TRarity,
	goal: TGoal,
	look: TLook,
	description: string?
): TTitle
	return table.freeze({
		Id = id,
		Name = name,
		Rarity = rarity,
		Goal = table.freeze(goal),
		Look = table.freeze(look),
		Description = description,
	})
end

-- In the order the locker lists them: by rarity, the bundles' last. Ids are the wire's: append, never reuse.
local every = {
	-- COMMON: one flat colour.
	title(1, "Fresh Meat", "Common", { Kind = "Level", Target = 5 }, {
		Font = "Montserrat",
		Weight = heavy,
		Colors = { rgb(214, 224, 240) },
	}),
	title(2, "Exterminator", "Common", { Kind = "Kills", Target = 1000 }, {
		Font = "Oswald",
		Weight = bold,
		Colors = { rgb(140, 230, 120) },
	}),
	title(3, "Survivor", "Common", { Kind = "Wave", Target = 10 }, {
		Font = "Montserrat",
		Weight = heavy,
		Colors = { rgb(244, 216, 156) },
	}),
	title(4, "Cannon Fodder", "Common", { Kind = "Deaths", Target = 50 }, {
		Font = "Bangers",
		Colors = { rgb(255, 156, 92) },
	}),
	-- UNCOMMON: a ramp that stands.
	title(5, "Seasoned", "Uncommon", { Kind = "Level", Target = 25 }, {
		Font = "Michroma",
		Colors = { rgb(255, 255, 255), rgb(140, 182, 232) },
	}),
	title(6, "Horde Breaker", "Uncommon", { Kind = "Kills", Target = 10000 }, {
		Font = "Oswald",
		Weight = bold,
		Colors = { rgb(214, 255, 110), rgb(52, 196, 104) },
	}),
	title(7, "Diehard", "Uncommon", { Kind = "Wave", Target = 25 }, {
		Font = "TitilliumWeb",
		Weight = bold,
		Colors = { rgb(255, 222, 92), rgb(255, 128, 48) },
	}),
	title(8, "Recruiter", "Uncommon", { Kind = "Friends", Target = 3 }, {
		Font = "FredokaOne",
		Colors = { rgb(120, 220, 255), rgb(60, 220, 190) },
	}),
	title(9, "Thrill Seeker", "Uncommon", { Kind = "Events", Target = 25 }, {
		Font = "Montserrat",
		Weight = heavy,
		Colors = { rgb(255, 120, 196), rgb(255, 196, 92) },
	}),
	title(10, "Collector", "Uncommon", { Kind = "Equipment", Target = 6 }, {
		Font = "JosefinSans",
		Weight = bold,
		Colors = { rgb(196, 168, 255), rgb(120, 156, 255) },
	}),
	-- RARE: a ramp with a glow.
	title(11, "Monster Hunter", "Rare", { Kind = "Kills", Target = 50000 }, {
		Font = "Sarpanch",
		Weight = heavy,
		Colors = { rgb(186, 120, 255), rgb(255, 92, 176) },
		Glow = rgb(170, 90, 255),
	}),
	title(12, "Last Line", "Rare", { Kind = "Wave", Target = 50 }, {
		Font = "Michroma",
		Colors = { rgb(140, 246, 255), rgb(64, 132, 255) },
		Glow = rgb(60, 170, 255),
	}),
	title(13, "Big Game Hunter", "Rare", { Kind = "Bosses", Target = 10 }, {
		Font = "Oswald",
		Weight = bold,
		Colors = { rgb(255, 196, 96), rgb(232, 64, 56) },
		Glow = rgb(255, 96, 48),
	}),
	title(14, "Record Breaker", "Rare", { Kind = "Trophies", Target = 25 }, {
		Font = "Jura",
		Weight = bold,
		Colors = { rgb(255, 255, 255), rgb(255, 200, 70) },
		Glow = rgb(255, 190, 60),
	}),
	title(15, "Relic Hunter", "Rare", { Kind = "Page", Of = "Relics", KeptBy = "RelicHunter" }, {
		Font = "Fondamento",
		Colors = { rgb(120, 240, 214), rgb(255, 214, 110) },
		Glow = rgb(90, 220, 190),
	}),
	title(50, "Monster Expert", "Rare", { Kind = "Page", Of = "Monsters", KeptBy = "MonsterExpert" }, {
		Font = "Bangers",
		Colors = { rgb(196, 255, 130), rgb(40, 190, 120) },
		Glow = rgb(90, 230, 120),
	}),
	-- EPIC: a ramp that travels, a glow and a light through the letters.
	title(51, "Potion Master", "Epic", { Kind = "Page", Of = "Potions", KeptBy = "PotionMaster" }, {
		Font = "Kalam",
		Weight = bold,
		Colors = { rgb(255, 150, 220), rgb(170, 90, 255), rgb(110, 240, 200) },
		Glow = rgb(210, 100, 255),
		Flow = 3,
		Shine = true,
	}),
	title(16, "Curator", "Epic", { Kind = "Index", KeptBy = "Curator" }, {
		Font = "Merriweather",
		Weight = bold,
		Colors = { rgb(255, 236, 196), rgb(214, 160, 96), rgb(255, 236, 196) },
		Glow = rgb(230, 170, 90),
		Flow = 3.5,
		Shine = true,
	}),
	title(17, "Commando", "Epic", { Kind = "ClassMax", Of = "Human" }, {
		Font = "Oswald",
		Weight = bold,
		Colors = { rgb(196, 230, 140), rgb(96, 150, 72), rgb(214, 196, 120) },
		Glow = rgb(140, 200, 90),
		Flow = 4,
		Shine = true,
	}),
	title(18, "Spellbinder", "Epic", { Kind = "ClassMax", Of = "Witch" }, {
		Font = "Fondamento",
		Colors = { rgb(214, 140, 255), rgb(255, 120, 214), rgb(140, 120, 255) },
		Glow = rgb(190, 100, 255),
		Flow = 3,
		Shine = true,
	}),
	title(19, "Green Thumb", "Epic", { Kind = "ClassMax", Of = "Mandrake" }, {
		Font = "Kalam",
		Weight = bold,
		Colors = { rgb(190, 255, 120), rgb(60, 196, 96), rgb(255, 214, 120) },
		Glow = rgb(110, 230, 100),
		Flow = 3.5,
		Shine = true,
	}),
	title(20, "Granite", "Epic", { Kind = "ClassMax", Of = "Gargoyle" }, {
		Font = "RomanAntique",
		Colors = { rgb(214, 214, 226), rgb(130, 136, 156), rgb(255, 186, 96) },
		Glow = rgb(255, 170, 80),
		Flow = 4,
		Shine = true,
	}),
	title(21, "Bulldozer", "Epic", { Kind = "ClassMax", Of = "Minotaur" }, {
		Font = "LuckiestGuy",
		Colors = { rgb(255, 196, 120), rgb(214, 92, 48), rgb(255, 150, 80) },
		Glow = rgb(255, 110, 50),
		Flow = 2.5,
		Shine = true,
	}),
	title(22, "Necromancer", "Epic", { Kind = "ClassMax", Of = "Lich" }, {
		Font = "GrenzeGotisch",
		Weight = heavy,
		IsTitleCase = true,
		Colors = { rgb(170, 255, 196), rgb(60, 214, 150), rgb(120, 140, 255) },
		Glow = rgb(80, 255, 170),
		Flow = 3,
		Shine = true,
	}),
	title(52, "Splatmaster", "Epic", { Kind = "ClassMax", Of = "Slime", OrBundle = "SlimeBundle" }, {
		Font = "FredokaOne",
		Colors = { rgb(190, 255, 236), rgb(64, 186, 255), rgb(150, 124, 255) },
		Glow = rgb(80, 210, 255),
		Flow = 3,
		Shine = true,
	}),
	title(56, "Berserker", "Epic", { Kind = "Feat", Of = EFeats.WaveMelee, Target = 20 }, {
		Font = "GrenzeGotisch",
		Weight = heavy,
		IsTitleCase = true,
		Colors = { rgb(255, 226, 190), rgb(226, 120, 70), rgb(160, 52, 44) },
		Glow = rgb(226, 96, 60),
		Flow = 3,
		Shine = true,
	}, "Clear wave 20 with only melee weapons"),
	title(57, "Perfect Attendance", "Epic", { Kind = "Daily", Target = 28, KeptBy = "PerfectAttendance" }, {
		Font = "FredokaOne",
		Colors = { rgb(190, 255, 170), rgb(80, 220, 140), rgb(255, 224, 110) },
		Glow = rgb(110, 230, 130),
		Flow = 3.4,
		Shine = true,
	}, "Claim all 28 daily rewards"),
	title(53, "Firestarter", "Epic", { Kind = "ClassMax", Of = "Dragon", OrBundle = "DragonBundle" }, {
		Font = "Bangers",
		Colors = { rgb(255, 236, 140), rgb(255, 122, 40), rgb(214, 40, 48) },
		Glow = rgb(255, 104, 44),
		Flow = 2.5,
		Shine = true,
	}),
	title(23, "Fossil Hunter", "Epic", { Kind = "Boss", Of = "Skeleton T-Rex", Target = 25 }, {
		Font = "LuckiestGuy",
		Colors = { rgb(255, 248, 228), rgb(232, 196, 140), rgb(255, 150, 70) },
		Glow = rgb(255, 160, 80),
		Flow = 3,
		Shine = true,
		-- The Skeleton one is the tutorial's alone: each version counts as him.
	}, "Defeat any T-Rex 25 times"),
	title(24, "Queenslayer", "Epic", { Kind = "Boss", Of = "Spider Queen", Target = 25 }, {
		Font = "GrenzeGotisch",
		Weight = heavy,
		IsTitleCase = true,
		Colors = { rgb(255, 120, 200), rgb(150, 70, 255), rgb(255, 80, 120) },
		Glow = rgb(230, 70, 200),
		Flow = 3,
		Shine = true,
	}),
	-- LEGENDARY: travelling, a breathing glow, the light and something in the air.
	title(25, "Legend", "Legendary", { Kind = "Level", Target = 100 }, {
		Font = "Montserrat",
		Weight = heavy,
		Colors = { rgb(255, 246, 196), rgb(255, 196, 56), rgb(255, 150, 40), rgb(255, 230, 140) },
		Glow = rgb(255, 190, 60),
		Flow = 2.5,
		Shine = true,
		Pulse = true,
		Particles = "Sparkle",
	}),
	title(26, "Army Of One", "Legendary", { Kind = "Kills", Target = 250000 }, {
		Font = "Oswald",
		Weight = bold,
		Colors = { rgb(255, 230, 120), rgb(255, 96, 48), rgb(200, 30, 60) },
		Glow = rgb(255, 80, 40),
		Flow = 2,
		Shine = true,
		Pulse = true,
		Particles = "Embers",
	}),
	title(27, "Unbreakable", "Legendary", { Kind = "Wave", Target = 100 }, {
		Font = "Michroma",
		Colors = { rgb(255, 255, 255), rgb(150, 230, 255), rgb(90, 150, 255), rgb(200, 245, 255) },
		Glow = rgb(110, 200, 255),
		Flow = 2.5,
		Shine = true,
		Pulse = true,
		Particles = "Sparkle",
	}),
	title(28, "Titan Slayer", "Legendary", { Kind = "Bosses", Target = 100 }, {
		Font = "GrenzeGotisch",
		Weight = heavy,
		IsTitleCase = true,
		Colors = { rgb(255, 214, 120), rgb(220, 40, 60), rgb(255, 170, 70) },
		Glow = rgb(255, 70, 50),
		Flow = 2.5,
		Shine = true,
		Pulse = true,
		Particles = "Embers",
	}),
	-- The hardest achievements' own (AchievementsCore.IsHardest): each wears its medal, and an effect no other title has.
	title(38, "Not A Scratch", "Legendary", { Kind = "Feat", Of = EFeats.CleanBosses, Target = 1 }, {
		Font = "Sarpanch",
		Weight = heavy,
		Colors = { rgb(255, 255, 255), rgb(150, 186, 224), rgb(255, 214, 120), rgb(214, 232, 255) },
		Glow = rgb(150, 200, 255),
		Flow = 2.6,
		Shine = true,
		ShineEvery = 1.5,
		Pulse = true,
		Particles = "Sparkle",
		Crest = EIcons.UpgradeArmor,
	}, "Beat a boss alone without getting hit"),
	title(39, "Lone Wolf", "Legendary", { Kind = "Feat", Of = EFeats.WaveAlone, Target = 50 }, {
		Font = "DenkOne",
		Colors = { rgb(255, 255, 255), rgb(156, 196, 255), rgb(84, 112, 200), rgb(190, 220, 255) },
		Ink = rgb(8, 14, 40),
		Glow = rgb(96, 150, 255),
		Flow = 3.4,
		Shine = true,
		Pulse = true,
		Particles = "Snow",
		Crest = EIcons.Helmet,
	}, "Clear wave 50 alone"),
	title(58, "Dap God", "Legendary", { Kind = "Feat", Of = EFeats.MegaDaps, Target = 1 }, {
		Font = "Bangers",
		Colors = { rgb(255, 250, 210), rgb(255, 214, 80), rgb(255, 140, 190), rgb(140, 210, 255) },
		Glow = rgb(255, 210, 90),
		Flow = 2,
		Shine = true,
		Pulse = true,
		Wave = true,
		Particles = "Confetti",
	}, "Land a mega dap"),
	-- MYTHIC: every letter its own, alive.
	title(29, "Apocalypse", "Mythic", { Kind = "Kills", Target = 1000000 }, {
		Font = "Creepster",
		Colors = { rgb(255, 240, 150), rgb(255, 140, 40), rgb(230, 30, 40), rgb(255, 90, 30) },
		Ink = rgb(40, 6, 10),
		Glow = rgb(255, 70, 30),
		Flow = 1.6,
		Shine = true,
		Pulse = true,
		Flicker = true,
		Particles = "Embers",
	}),
	title(30, "Endless", "Mythic", { Kind = "Wave", Target = 150 }, {
		Font = "Michroma",
		Colors = {
			rgb(255, 110, 140),
			rgb(255, 210, 110),
			rgb(120, 255, 170),
			rgb(110, 200, 255),
			rgb(200, 130, 255),
		},
		Glow = rgb(200, 160, 255),
		Flow = 2.2,
		Shine = true,
		Pulse = true,
		Wave = true,
		Particles = "Sparkle",
	}),
	title(40, "Flawless", "Mythic", { Kind = "Feat", Of = EFeats.WaveUnhit, Target = 20 }, {
		Font = "JosefinSans",
		Weight = bold,
		Colors = {
			rgb(255, 255, 255),
			rgb(170, 240, 255),
			rgb(255, 255, 255),
			rgb(255, 190, 236),
			rgb(255, 255, 255),
			rgb(255, 236, 170),
		},
		Ink = rgb(30, 22, 74),
		Glow = rgb(170, 200, 255),
		Flow = 3,
		Shine = true,
		ShineEvery = 2.2,
		Pulse = true,
		Particles = "Orbit",
		Crest = EIcons.PrismCore,
	}, "Clear wave 20 alone without getting hit"),
	title(41, "King Of Hell", "Mythic", { Kind = "Feat", Of = EFeats.WaveHellUnbought, Target = 50 }, {
		Font = "GrenzeGotisch",
		Weight = heavy,
		IsTitleCase = true,
		Colors = { rgb(255, 246, 180), rgb(255, 176, 50), rgb(255, 96, 30), rgb(255, 210, 90) },
		Ink = rgb(52, 6, 4),
		Glow = rgb(255, 80, 20),
		Flow = 1.8,
		Pulse = true,
		Particles = "Flames",
		Crest = EIcons.Crown,
	}, "Clear wave 50 on Hell"),
	title(42, "Impossible", "Mythic", { Kind = "Feat", Of = EFeats.WaveHellUnhit, Target = 20 }, {
		Font = "Michroma",
		Colors = { rgb(255, 255, 255), rgb(214, 150, 255), rgb(150, 60, 255), rgb(255, 90, 214) },
		Ink = rgb(20, 4, 46),
		Glow = rgb(170, 60, 255),
		Flow = 1.8,
		Pulse = true,
		Glitch = true,
		Particles = "Wisps",
		Crest = EIcons.GrandCrest,
	}, "Clear wave 20 on Hell alone, with no hits"),
	title(43, "100%", "Mythic", { Kind = "Achievements", Of = "HundredPercent", Target = 70 }, {
		Font = "Montserrat",
		Weight = heavy,
		Colors = { rgb(255, 250, 214), rgb(255, 206, 70), rgb(255, 160, 30), rgb(255, 232, 140) },
		Ink = rgb(70, 30, 0),
		Glow = rgb(255, 196, 60),
		Flow = 1.6,
		Shine = true,
		ShineEvery = 1.8,
		Pulse = true,
		Wave = true,
		Particles = "Confetti",
		Crest = EIcons.Star,
	}, "Finish every other achievement"),
	title(54, "Final Boss", "Mythic", { Kind = "FinalBoss", KeptBy = "FinalBoss" }, {
		Font = "Sarpanch",
		Weight = heavy,
		Colors = { rgb(255, 250, 226), rgb(206, 130, 255), rgb(132, 60, 255), rgb(255, 150, 60) },
		Ink = rgb(28, 8, 48),
		Glow = rgb(176, 84, 255),
		Flow = 1.7,
		Shine = true,
		ShineEvery = 2,
		Pulse = true,
		Particles = "Embers",
		Crest = EIcons.TheCore,
	}, "Beat The Core on every mission and difficulty"),
	title(55, "Hardcore", "Mythic", { Kind = "Boss", Of = "The Core", Target = 1 }, {
		Font = "Sarpanch",
		Weight = heavy,
		Colors = { rgb(255, 244, 196), rgb(255, 176, 60), rgb(255, 92, 40), rgb(178, 96, 255) },
		Ink = rgb(44, 12, 8),
		Glow = rgb(255, 120, 40),
		Flow = 1.9,
		Shine = true,
		Pulse = true,
		Particles = "Embers",
	}, "Beat The Core, wave 100's boss"),
	-- The bundles' (ShopCore.OFFERS): owned with the offer, so whoever bought it before has it too.
	title(31, "Quartermaster", "Epic", { Kind = "Bundle", Of = "ArsenalBundle" }, {
		Font = "Michroma",
		Colors = { rgb(214, 226, 240), rgb(255, 200, 80), rgb(150, 170, 196) },
		Glow = rgb(255, 196, 80),
		Flow = 3,
		Shine = true,
	}),
	title(32, "Hexmaster", "Legendary", { Kind = "Bundle", Of = "WitchBundle" }, {
		Font = "Fondamento",
		Weight = bold,
		Colors = { rgb(255, 150, 230), rgb(170, 90, 255), rgb(110, 255, 200), rgb(200, 120, 255) },
		Glow = rgb(190, 90, 255),
		Flow = 2.2,
		Shine = true,
		Pulse = true,
		Particles = "Sparkle",
	}),
	title(33, "Swamp King", "Legendary", { Kind = "Bundle", Of = "BogMonsterBundle" }, {
		Font = "Kalam",
		Weight = bold,
		Colors = { rgb(214, 255, 110), rgb(70, 170, 70), rgb(150, 110, 60), rgb(160, 240, 90) },
		Glow = rgb(140, 230, 70),
		Flow = 2.6,
		Shine = true,
		Pulse = true,
		Particles = "Bubbles",
	}),
	title(34, "Stoneheart", "Legendary", { Kind = "Bundle", Of = "GargoyleBundle" }, {
		Font = "RomanAntique",
		Colors = { rgb(230, 230, 240), rgb(140, 146, 166), rgb(255, 170, 70), rgb(200, 204, 220) },
		Glow = rgb(255, 160, 60),
		Flow = 2.8,
		Shine = true,
		Pulse = true,
		Particles = "Sparkle",
	}),
	title(35, "Warlord", "Legendary", { Kind = "Bundle", Of = "MinotaurBundle" }, {
		Font = "GrenzeGotisch",
		Weight = heavy,
		IsTitleCase = true,
		Colors = { rgb(255, 214, 140), rgb(196, 110, 50), rgb(220, 40, 40), rgb(255, 180, 90) },
		Glow = rgb(255, 90, 40),
		Flow = 2.2,
		Shine = true,
		Pulse = true,
		Particles = "Embers",
	}),
	title(36, "Deathless", "Mythic", { Kind = "Bundle", Of = "LichBundle" }, {
		Font = "GrenzeGotisch",
		Weight = heavy,
		IsTitleCase = true,
		Colors = { rgb(200, 255, 220), rgb(60, 255, 160), rgb(40, 150, 140), rgb(150, 255, 120) },
		Ink = rgb(4, 28, 22),
		Glow = rgb(60, 255, 150),
		Flow = 1.8,
		Shine = true,
		Pulse = true,
		Flicker = true,
		Particles = "Wisps",
	}),
	title(37, "Riptide", "Mythic", { Kind = "Bundle", Of = "SharkLauncher" }, {
		Font = "LuckiestGuy",
		Colors = { rgb(200, 250, 255), rgb(60, 200, 255), rgb(30, 90, 220), rgb(120, 230, 255) },
		Ink = rgb(4, 18, 50),
		Glow = rgb(60, 180, 255),
		Flow = 1.8,
		Shine = true,
		Pulse = true,
		Wave = true,
		Particles = "Bubbles",
	}),
	-- The donors' (DonationsCore.TIERS, one a tier): owned with the Robux given, so whoever gave before has it too. Money
	-- green and gold, climbing as every rarity does; the top two rain banknotes and coins (Cash), as the Money Aura does.
	title(44, "Supporter", "Common", { Kind = "Donated", Target = DonationsCore.TIERS[1].Robux }, {
		Font = "Montserrat",
		Weight = heavy,
		Colors = { rgb(150, 236, 130) },
	}),
	title(45, "Big Fan", "Uncommon", { Kind = "Donated", Target = DonationsCore.TIERS[2].Robux }, {
		Font = "Bangers",
		Colors = { rgb(220, 255, 170), rgb(70, 204, 100) },
	}),
	title(46, "Patron", "Rare", { Kind = "Donated", Target = DonationsCore.TIERS[3].Robux }, {
		Font = "RomanAntique",
		Colors = { rgb(255, 240, 160), rgb(255, 186, 50) },
		Glow = rgb(255, 190, 60),
	}),
	title(47, "High Roller", "Epic", { Kind = "Donated", Target = DonationsCore.TIERS[4].Robux }, {
		Font = "Sarpanch",
		Weight = heavy,
		Colors = { rgb(210, 255, 180), rgb(84, 214, 96), rgb(255, 214, 90) },
		Glow = rgb(110, 230, 100),
		Flow = 3,
		Shine = true,
	}),
	title(48, "Tycoon", "Legendary", { Kind = "Donated", Target = DonationsCore.TIERS[5].Robux }, {
		Font = "Oswald",
		Weight = bold,
		Colors = { rgb(255, 248, 200), rgb(255, 200, 56), rgb(110, 226, 116), rgb(255, 226, 120) },
		Ink = rgb(44, 30, 4),
		Glow = rgb(255, 196, 60),
		Flow = 2.4,
		Shine = true,
		Pulse = true,
		Particles = "Cash",
	}),
	title(49, "Billionaire", "Mythic", { Kind = "Donated", Target = DonationsCore.TIERS[6].Robux }, {
		Font = "LuckiestGuy",
		Colors = {
			rgb(255, 255, 230),
			rgb(255, 214, 70),
			rgb(130, 255, 150),
			rgb(255, 176, 40),
			rgb(200, 255, 170),
		},
		Ink = rgb(30, 36, 6),
		Glow = rgb(255, 206, 70),
		Flow = 1.6,
		Shine = true,
		ShineEvery = 1.6,
		Pulse = true,
		Wave = true,
		Particles = "Cash",
	}),
} :: { TTitle }

TitlesCore.ById = {} :: { [number]: TTitle }
TitlesCore.ByName = {} :: { [string]: TTitle }
for _, entry in every do
	assert(not TitlesCore.ById[entry.Id], `TitlesCore: two titles with Id {entry.Id}`)
	assert(not TitlesCore.ByName[entry.Name], `TitlesCore: two titles named {entry.Name}`)
	TitlesCore.ById[entry.Id] = entry
	TitlesCore.ByName[entry.Name] = entry
end
table.freeze(TitlesCore.ById)
table.freeze(TitlesCore.ByName)
-- Listed nowhere while they cannot be won.
if not MapsCore.HasDeep() then
	for index = #every, 1, -1 do
		if DEEP_TITLES[every[index].Name] then table.remove(every, index) end
	end
end
TitlesCore.TITLES = table.freeze(every)

-- What a page of the index asks for, by its name.
local PAGE_WORDS: { [string]: string } = table.freeze({
	Monsters = "Discover every monster",
	Potions = "Brew every potion",
	Relics = "Find every relic",
})

local classesByName: { [string]: TData.TClass } = {}
for _, class in DataCore.Classes.Every do
	classesByName[class.Name] = class
end

-- What owning every class counts: all but a level's prize (TClass.LevelPrize), months away for whoever has the rest.
local soldClasses: { TData.TClass } = {}
for _, class in DataCore.Classes.All do
	if not class.LevelPrize then table.insert(soldClasses, class) end
end

-- What an Armory goal counts, by the achievement that asks: every gun Gems buy and every one another achievement gives.
local armories: { [string]: { TData.TGun } } = {}
local function armoryOf(asking: string): { TData.TGun }
	local armory = armories[asking]
	if armory then return armory end
	armory = {}
	for _, guns in LoadoutCore.ByTier do
		for _, gun in guns do
			-- FINAL BOSS's is months past the rest: ARMED TO THE TEETH never waits for it.
			local isGiven = gun.Achievement ~= nil and gun.Achievement ~= asking and gun.Achievement ~= TitlesCore.FINAL
			if isGiven or LoadoutCore.IsForGems(gun) then table.insert(armory, gun) end
		end
	end
	armories[asking] = armory

	return armory
end

-- The ability levels past the first a class can be given in all.
local function levelsOf(class: TData.TClass): number
	return (#class.Abilities + 1) * (AbilitiesCore.MAX_LEVEL - 1)
end

local function commas(value: number): string
	local text = tostring(math.floor(value))
	while true do
		local next, count = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1,%2")
		text = next
		if count == 0 then return text end
	end
end

-- The title shop offer `offerName` comes with, nil for none.
function TitlesCore.OfBundle(offerName: string): TTitle?
	for _, entry in TitlesCore.TITLES do
		local goal = entry.Goal
		if goal.OrBundle == offerName or (goal.Kind == "Bundle" and goal.Of == offerName) then return entry end
	end

	return nil
end

-- What a goal's count must reach.
function TitlesCore.TargetOf(entry: TWithGoal): number
	local goal = entry.Goal
	if goal.Kind == "Achievements" and goal.Target then return goal.Target - waitingCount end
	if goal.Target then return goal.Target end
	if goal.Kind == "Index" then return IndexCore.TOTAL end
	if goal.Kind == "Page" then return #IndexCore.ByName[goal.Of or ""].Entries end
	if goal.Kind == "ClassMax" then
		local class = classesByName[goal.Of or ""]
		return if class then levelsOf(class) else 1
	end
	if goal.Kind == "AnyClassMax" then return levelsOf(DataCore.Classes.All[1]) end
	if goal.Kind == "GunLevel" then return LoadoutCore.MAX_LEVEL - 1 end
	if goal.Kind == "Classes" then return #soldClasses end
	if goal.Kind == "MarketGuns" then return #BlackMarketCore.Exclusive end
	if goal.Kind == "FinalBoss" then return MissionsCore.FINAL_COUNT end
	if goal.Kind == "Story" then return MissionsCore.PLAYED_COUNT end
	if goal.Kind == "Armory" then return #armoryOf(goal.Of or "") end
	if goal.Kind == "Set" then return #EquipmentCore.SET_SLOTS end

	return 1
end

-- What the locker's row says the title takes.
function TitlesCore.DescriptionOf(entry: TTitle): string
	if entry.Description then return entry.Description end
	local goal = entry.Goal
	local kind = goal.Kind
	local target = commas(TitlesCore.TargetOf(entry))
	if kind == "Level" then return `Reach level {target}` end
	if kind == "Kills" then return `Defeat {target} monsters` end
	if kind == "Wave" then return `Reach wave {target} on any map` end
	if kind == "Boss" then return `Defeat the {goal.Of} {target} times` end
	if kind == "Bosses" then return `Defeat {target} bosses` end
	if kind == "Events" then return `Complete {target} run events` end
	if kind == "Index" then return "Discover everything in the Index" end
	if kind == "Page" then return PAGE_WORDS[goal.Of or ""] end
	if kind == "ClassMax" then return `Max out the {goal.Of}'s abilities` end
	if kind == "Trophies" then return `Set {target} new best waves` end
	if kind == "Deaths" then return `Go down {target} times` end
	if kind == "Friends" then return `Invite {target} friends who join` end
	if kind == "Equipment" then return `Own {target} pieces of equipment` end
	if kind == "Donated" then return `Donate {target} Robux to the game` end
	-- A bundle: its card's words (MANDRAKE BUNDLE), each word capitalised.
	local offer = ShopCore.ByName[goal.Of or ""]
	local words = if offer then string.lower(ShopCore.FullTitle(offer)) else "a bundle"
	-- Each word's first letter (the frontier where a letter follows a non-letter) in capitals.
	local capitalised = string.gsub(words, "%f[%a]%a", string.upper)
	return `Comes with the {capitalised}`
end

local function sum(entries: { [string]: any }?, field: string): number
	if not entries then return 0 end
	local total = 0
	for _, entry in entries do
		total += entry[field] or 0
	end

	return total
end

local function count(entries: { [string]: any }?): number
	if not entries then return 0 end
	local total = 0
	for _ in entries do
		total += 1
	end

	return total
end

-- Every monster `profile` has killed (the index's count of each kind).
function TitlesCore.TotalKills(profile: TProfile.TProfile): number
	return sum(profile.Index, "Kills")
end

-- The highest wave `profile` has reached on any map.
function TitlesCore.BestWave(profile: TProfile.TProfile): number
	local best = 0
	for _, record in profile.Records do
		best = math.max(best, record.HighestReached)
	end

	return best
end

-- How far `profile` has got toward `entry`'s goal, held to its target (a bundle's: 1 once bought).
function TitlesCore.ProgressOf(profile: TProfile.TProfile, entry: TWithGoal): number
	local goal = entry.Goal
	local kind = goal.Kind
	local value = 0
	if goal.KeptBy and (profile.Achievements[goal.KeptBy] or 0) > 0 then return TitlesCore.TargetOf(entry) end
	if goal.OrBundle and profile.Entitlements[goal.OrBundle] then return TitlesCore.TargetOf(entry) end
	if kind == "Level" then
		value = profile.Level
	elseif kind == "Kills" then
		value = TitlesCore.TotalKills(profile)
	elseif kind == "Wave" then
		value = TitlesCore.BestWave(profile)
	elseif kind == "Boss" then
		local fights = profile.BossFights
		value = if fights then fights[goal.Of or ""] or 0 else 0
	elseif kind == "Bosses" then
		local fights = profile.BossFights
		if fights then
			for name, times in fights do
				if isVersion[name] then continue end
				value += times
			end
		end
	elseif kind == "Events" then
		value = sum(profile.Events, "Completed")
	elseif kind == "Index" then
		value = IndexCore.TotalFound(profile)
	elseif kind == "Page" then
		value = IndexCore.FoundCount(profile, IndexCore.ByName[goal.Of or ""])
	elseif kind == "ClassMax" then
		local class = classesByName[goal.Of or ""]
		if class then
			for _, level in AbilitiesCore.SlotLevels(profile.AbilityLevels, class) do
				value += level - 1
			end
		end
	elseif kind == "Trophies" then
		value = if profile.Stats then profile.Stats.Trophies else 0
	elseif kind == "Deaths" then
		value = if profile.Stats then profile.Stats.Deaths else 0
	elseif kind == "Friends" then
		value = if profile.InvitedFriends then #profile.InvitedFriends else 0
	elseif kind == "Equipment" then
		value = if profile.Equipment then count(profile.Equipment.Owned) else 0
	elseif kind == "Bundle" then
		value = if profile.Entitlements[goal.Of or ""] then 1 else 0
	elseif kind == "Guns" then
		for name in profile.Loadout.Owned do
			local gun = LoadoutCore.ByName[name]
			if gun and gun.Price > 0 then
				value += 1
			end
		end
	elseif kind == "GunLevel" then
		for _, level in profile.Loadout.Owned do
			value = math.max(value, level - 1)
		end
	elseif kind == "Classes" then
		for _, class in soldClasses do
			if table.find(profile.OwnedClasses, class.Id) then
				value += 1
			end
		end
	elseif kind == "AnyClassMax" then
		for _, class in DataCore.Classes.All do
			local levels = 0
			for _, level in AbilitiesCore.SlotLevels(profile.AbilityLevels, class) do
				levels += level - 1
			end
			value = math.max(value, levels)
		end
	elseif kind == "Set" then
		local owned = if profile.Equipment then profile.Equipment.Owned else nil
		if owned then
			local bySet = {}
			for _, piece in EquipmentCore.All do
				if piece.Set and owned[piece.Name] then
					bySet[piece.Set] = (bySet[piece.Set] or 0) + 1
					value = math.max(value, bySet[piece.Set])
				end
			end
		end
	elseif kind == "Market" then
		value = if profile.HasMetQueen then 1 else 0
	elseif kind == "MarketGuns" then
		for _, gun in BlackMarketCore.Exclusive do
			if profile.Loadout.Owned[gun.Name] then
				value += 1
			end
		end
	elseif kind == "Armory" then
		for _, gun in armoryOf(goal.Of or "") do
			if profile.Loadout.Owned[gun.Name] then
				value += 1
			end
		end
	elseif kind == "Brews" then
		value = if profile.Mutation then sum(profile.Mutation.Found, "Brewed") else 0
	elseif kind == "Achievements" then
		local finished = profile.Achievements
		for name, finishedAt in finished do
			-- One a console command gave is 0, and counts for nothing.
			if name ~= goal.Of and finishedAt > 0 and not isWaiting[name] then
				value += 1
			end
		end
		if (finished[goal.Of or ""] or 0) > 0 then value = math.huge end
	elseif kind == "Feat" then
		local feats = profile.Feats
		value = if feats then feats[goal.Of or ""] or 0 else 0
	elseif kind == "Mission" then
		value = if MissionsCore.Has(profile, goal.Of or "", "IsDone") then 1 else 0
	elseif kind == "FinalBoss" then
		for _, isBeaten in MissionsCore.FinalsOf(profile) do
			if isBeaten then
				value += 1
			end
		end
	elseif kind == "Story" then
		value = MissionsCore.FinishedCount(profile)
	elseif kind == "Daily" then
		value = if profile.Daily then profile.Daily.Day else 0
	elseif kind == "Donated" then
		value = if profile.Donations then profile.Donations.Robux else 0
	end

	return math.clamp(value, 0, TitlesCore.TargetOf(entry))
end

-- Its word in the console and on the admin panel: its Name without capitals or spaces ("armyofone").
function TitlesCore.WordOf(entry: TTitle): string
	return (string.gsub(string.lower(entry.Name), "%s", ""))
end

-- Whether `profile` owns `entry`: its goal met, or given by hand. One an achievement gives comes with the rest of its
-- prizes: not while they wait in ORDERS (TProfile.Waiting). `progress` is its ProgressOf where already worked out.
function TitlesCore.Owns(profile: TProfile.TProfile, entry: TTitle, progress: number?): boolean
	local titles = profile.Titles
	if titles and titles.Granted and titles.Granted[entry.Name] then return true end
	local waiting = profile.Waiting
	for _, prize in if waiting then waiting.Achievements or {} else {} do
		if prize.Title == entry.Name then return false end
	end
	return (progress or TitlesCore.ProgressOf(profile, entry)) >= TitlesCore.TargetOf(entry)
end

-- The title `profile` wears, nil for none or one no longer owned.
function TitlesCore.WornOf(profile: TProfile.TProfile): TTitle?
	local titles = profile.Titles
	local entry = if titles and titles.Worn then TitlesCore.ByName[titles.Worn] else nil
	if not entry or not TitlesCore.Owns(profile, entry) then return nil end
	return entry
end

return table.freeze(TitlesCore)
