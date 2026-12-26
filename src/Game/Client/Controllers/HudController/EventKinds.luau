-- What the HUD says of each of a run's events and its mission, by the kind its announcement goes by (State.Announce.Kind):
-- as it comes on (Announce's banner) and how it went for this player (EventCard).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local Palette = Theme.Palette

local GEM_ACCENT = Theme.Color.Gem
-- The Hot Potato's bomb: its hot orange (PotatoPanel's).
local POTATO_ACCENT = Color3.fromRGB(255, 92, 48)
-- The Boulder Run's molten core (BoulderPanel's).
local BOULDER_ACCENT = Color3.fromRGB(255, 150, 54)

-- The Crystal T-Rex's green (Data/Missions/TRex's Accent).
local REX_ACCENT = Color3.fromRGB(74, 235, 120)

export type TCount = "Gold" | "Gems" | "Killed"

export type TKind = {
	Icon: string,
	Accent: Color3,
	Words: string,
	-- The sentence the name stands in (a body's: "{name} DOWN"), translated whole.
	Named: string?,
	-- How it went (nil: it is coming on), and how much a win throws, as an ERarities number.
	End: ("Won" | "Lost")?,
	Power: number?,
	-- What the announcement's Count and Second are of. One at 0 is left out.
	Counts: { TCount }?,
}

local EventKinds: { [string]: TKind } = table.freeze({
	-- The run's mission (MissionsController): what it is for as it starts, and once it is done the way home, or the boss
	-- that stands before it (the kinds named BossNext, which HudController picks while none has fallen).
	MissionOn = table.freeze({
		Icon = EIcons.MeteorCrystal,
		Accent = Color3.fromRGB(226, 110, 255),
		Words = Translate.Mark("BREAK THE CRYSTALS"),
	}),
	-- What it asks, said as each of its stages comes on (MissionPanel.GoalKind).
	GoalCrystals = table.freeze({
		Icon = EIcons.MeteorCrystal,
		Accent = Color3.fromRGB(226, 110, 255),
		Words = Translate.Mark("SHOOT THE CRYSTALS"),
	}),
	GoalDrill = table.freeze({
		Icon = EIcons.MegaDrill,
		Accent = Palette.Gold,
		Words = Translate.Mark("STAY IN THE DRILL'S RING"),
	}),
	GoalBravo = table.freeze({
		Icon = EIcons.BravoHead,
		Accent = Color3.fromRGB(89, 191, 255),
		Words = Translate.Mark("KILL THE BLUE ONES"),
	}),
	MissionDone = table.freeze({
		Icon = EIcons.MeteorCrystal,
		Accent = Palette.Green,
		Words = Translate.Mark("PODS ARE COMING!"),
		End = "Won",
		Power = ERarities.Mythic,
	}),
	MissionBossNext = table.freeze({
		Icon = EIcons.MeteorCrystal,
		Accent = Palette.Green,
		Words = Translate.Mark("NOW DEFEAT THE BOSS!"),
		End = "Won",
		Power = ERarities.Mythic,
	}),
	-- The same for the drill's (Data/Missions/Drill's Accent).
	MissionDrillOn = table.freeze({
		Icon = EIcons.MegaDrill,
		Accent = Palette.Gold,
		Words = Translate.Mark("GUARD THE DRILL"),
	}),
	MissionDrillDone = table.freeze({
		Icon = EIcons.MegaDrill,
		Accent = Palette.Green,
		Words = Translate.Mark("PODS ARE COMING!"),
		End = "Won",
		Power = ERarities.Mythic,
	}),
	MissionDrillBossNext = table.freeze({
		Icon = EIcons.MegaDrill,
		Accent = Palette.Green,
		Words = Translate.Mark("NOW DEFEAT THE BOSS!"),
		End = "Won",
		Power = ERarities.Mythic,
	}),
	-- The same for Bravo's (Data/Missions/Bravo's Accent).
	MissionBravoOn = table.freeze({
		Icon = EIcons.BravoHead,
		Accent = Color3.fromRGB(89, 191, 255),
		Words = Translate.Mark("RESCUE BRAVO"),
	}),
	MissionBravoDone = table.freeze({
		Icon = EIcons.BravoHead,
		Accent = Palette.Green,
		Words = Translate.Mark("PODS ARE COMING!"),
		End = "Won",
		Power = ERarities.Mythic,
	}),
	MissionBravoBossNext = table.freeze({
		Icon = EIcons.BravoHead,
		Accent = Palette.Green,
		Words = Translate.Mark("NOW DEFEAT THE BOSS!"),
		End = "Won",
		Power = ERarities.Mythic,
	}),
	-- The same for the T-Rex's, and a piece of his armor cracked in an ambush.
	MissionTRexOn = table.freeze({
		Icon = EIcons.CrystalTRex,
		Accent = REX_ACCENT,
		Words = Translate.Mark("BREAK ITS ARMOR"),
	}),
	MissionTRexDone = table.freeze({
		Icon = EIcons.CrystalTRex,
		Accent = Palette.Green,
		Words = Translate.Mark("PODS ARE COMING!"),
		End = "Won",
		Power = ERarities.Mythic,
	}),
	TRexCracked = table.freeze({
		Icon = EIcons.CrystalTRex,
		Accent = REX_ACCENT,
		Words = Translate.Mark("IT WILL BE BACK"),
		End = "Won",
		Power = ERarities.Epic,
	}),
	-- A treasure body (EventsController.Treasure): it came on, it fell with this player's loot, or it got away.
	GoldOn = table.freeze({
		Icon = EIcons.GoldZombie,
		Accent = Palette.Gold,
		Words = Translate.Mark("KILL IT BEFORE IT DIGS AWAY"),
		Named = Translate.Mark("{name}!"),
	}),
	GemOn = table.freeze({
		Icon = EIcons.GemZombie,
		Accent = GEM_ACCENT,
		Words = Translate.Mark("KILL IT BEFORE IT DIGS AWAY"),
		Named = Translate.Mark("{name}!"),
	}),
	GoldDown = table.freeze({
		Icon = EIcons.GoldZombie,
		Accent = Palette.Gold,
		Words = Translate.Mark("JACKPOT!"),
		Named = Translate.Mark("{name} DOWN"),
		End = "Won",
		Power = ERarities.Legendary,
		Counts = { "Gold" },
	}),
	GemDown = table.freeze({
		Icon = EIcons.GemZombie,
		Accent = GEM_ACCENT,
		Words = Translate.Mark("JACKPOT!"),
		Named = Translate.Mark("{name} DOWN"),
		End = "Won",
		Power = ERarities.Mythic,
		Counts = { "Gems" },
	}),
	-- It fell, but this player never hit it: the loot is split by damage.
	GoldNone = table.freeze({
		Icon = EIcons.GoldZombie,
		Accent = Palette.Grey,
		Words = Translate.Mark("NO HITS, NO LOOT"),
		Named = Translate.Mark("{name} DOWN"),
		End = "Lost",
	}),
	GemNone = table.freeze({
		Icon = EIcons.GemZombie,
		Accent = Palette.Grey,
		Words = Translate.Mark("NO HITS, NO LOOT"),
		Named = Translate.Mark("{name} DOWN"),
		End = "Lost",
	}),
	GoldAway = table.freeze({
		Icon = EIcons.GoldZombie,
		Accent = Palette.Grey,
		Words = Translate.Mark("GOT AWAY"),
		End = "Lost",
	}),
	GemAway = table.freeze({
		Icon = EIcons.GemZombie,
		Accent = Palette.Grey,
		Words = Translate.Mark("GOT AWAY"),
		End = "Lost",
	}),
	-- The Cursed Totem (EventsController.Totem): falling, broken (its prize counted up, or nothing for a player who
	-- never hit it), or sunk with its time.
	TotemOn = table.freeze({
		Icon = EIcons.CursedTotem,
		Accent = Theme.Color.Curse,
		Words = Translate.Mark("BREAK IT FOR ITS LOOT"),
	}),
	TotemDown = table.freeze({
		Icon = EIcons.CursedTotem,
		Accent = Theme.Color.Curse,
		Words = Translate.Mark("CURSE BROKEN"),
		End = "Won",
		Power = ERarities.Epic,
		Counts = { "Gold" },
	}),
	TotemNone = table.freeze({
		Icon = EIcons.CursedTotem,
		Accent = Palette.Grey,
		Words = Translate.Mark("NO HITS, NO LOOT"),
		End = "Lost",
	}),
	TotemGone = table.freeze({
		Icon = EIcons.CursedTotem,
		Accent = Palette.Grey,
		Words = Translate.Mark("THE CURSE FADED"),
		End = "Lost",
	}),
	-- The treasure hunt (EventsController.Hunt), landing where its panel (HuntPanel) stood: over with this player's
	-- Gold and Gems from its chests counted up, over with none for them, or its time up with nothing dug for them.
	HuntDone = table.freeze({
		Icon = EIcons.TreasureHunt,
		Accent = Palette.Gold,
		Words = Translate.Mark("TREASURE FOUND!"),
		End = "Won",
		Power = ERarities.Legendary,
		Counts = { "Gold", "Gems" },
	}),
	HuntNone = table.freeze({
		Icon = EIcons.TreasureHunt,
		Accent = Palette.Grey,
		Words = Translate.Mark("NO DIGGING, NO LOOT"),
		End = "Lost",
	}),
	HuntGone = table.freeze({
		Icon = EIcons.TreasureHunt,
		Accent = Palette.Grey,
		Words = Translate.Mark("TIME UP"),
		End = "Lost",
	}),
	-- The meteor shower (EventsController.Meteor), landing where its panel (MeteorPanel) stood: over with this player's
	-- Gold and Gems from its crystals counted up, or over with none mined by them.
	MeteorDone = table.freeze({
		Icon = EIcons.MeteorShower,
		Accent = Palette.Violet,
		Words = Translate.Mark("CRYSTALS MINED!"),
		End = "Won",
		Power = ERarities.Epic,
		Counts = { "Gold", "Gems" },
	}),
	MeteorNone = table.freeze({
		Icon = EIcons.MeteorShower,
		Accent = Palette.Grey,
		Words = Translate.Mark("NO MINING, NO LOOT"),
		End = "Lost",
	}),
	-- The same under a rock roof, where crystals fall.
	RainDone = table.freeze({
		Icon = EIcons.MeteorCrystal,
		Accent = Palette.Violet,
		Words = Translate.Mark("CRYSTALS MINED!"),
		End = "Won",
		Power = ERarities.Epic,
		Counts = { "Gold", "Gems" },
	}),
	RainNone = table.freeze({
		Icon = EIcons.MeteorCrystal,
		Accent = Palette.Grey,
		Words = Translate.Mark("NO MINING, NO LOOT"),
		End = "Lost",
	}),
	-- The Gem Drill (EventsController.Drill), landing where its panel (DrillPanel) stood: dug to its jackpot with this
	-- player's Gold and Gems counted up, broken with what it paid before or with nothing, or recalled as a boss came.
	DrillDone = table.freeze({
		Icon = EIcons.GemDrill,
		Accent = GEM_ACCENT,
		Words = Translate.Mark("JACKPOT STRUCK!"),
		End = "Won",
		Power = ERarities.Mythic,
		Counts = { "Gold", "Gems" },
	}),
	DrillBroken = table.freeze({
		Icon = EIcons.GemDrill,
		Accent = Theme.Color.HealthLow,
		Words = Translate.Mark("DRILL DESTROYED"),
		End = "Lost",
		Counts = { "Gold", "Gems" },
	}),
	DrillNone = table.freeze({
		Icon = EIcons.GemDrill,
		Accent = Palette.Grey,
		Words = Translate.Mark("DRILL DESTROYED"),
		End = "Lost",
	}),
	DrillGone = table.freeze({
		Icon = EIcons.GemDrill,
		Accent = Palette.Grey,
		Words = Translate.Mark("DRILL RECALLED"),
		End = "Lost",
	}),
	-- The Crystal Siege (EventsController.Siege), landing where its panel (SiegePanel) stood: held to the end with this
	-- player's prize Gold and Gems counted up, shattered by the crowd (every player the first step), or called off as a boss came.
	SiegeDone = table.freeze({
		Icon = EIcons.SiegeCrystal,
		Accent = Color3.fromRGB(60, 255, 205),
		Words = Translate.Mark("CRYSTAL HELD!"),
		End = "Won",
		Power = ERarities.Legendary,
		Counts = { "Gold", "Gems" },
	}),
	SiegeBroken = table.freeze({
		Icon = EIcons.SiegeCrystal,
		Accent = Theme.Color.HealthLow,
		Words = Translate.Mark("CRYSTAL SHATTERED"),
		End = "Lost",
		Counts = { "Gold", "Gems" },
	}),
	SiegeGone = table.freeze({
		Icon = EIcons.SiegeCrystal,
		Accent = Palette.Grey,
		Words = Translate.Mark("SIEGE CALLED OFF"),
		End = "Lost",
		Counts = { "Gold", "Gems" },
	}),
	-- The Crusher (EventsController.Crusher), landing where its panel (CrusherPanel) stood: its slams done with this
	-- player's Gold and Gems from them counted up, done with nothing crushed, or recalled as a boss came.
	CrusherDone = table.freeze({
		Icon = EIcons.Crusher,
		Accent = Palette.Gold,
		Words = Translate.Mark("CRUSHED IT!"),
		End = "Won",
		Power = ERarities.Legendary,
		Counts = { "Gold", "Gems" },
	}),
	CrusherNone = table.freeze({
		Icon = EIcons.Crusher,
		Accent = Palette.Grey,
		Words = Translate.Mark("NOTHING CRUSHED"),
		End = "Lost",
	}),
	CrusherGone = table.freeze({
		Icon = EIcons.Crusher,
		Accent = Palette.Grey,
		Words = Translate.Mark("CRUSHER RECALLED"),
		End = "Lost",
	}),
	-- The Hot Potato (EventsController.Potato), landing where its panel (PotatoPanel) stood: its holder's SACRIFICE with
	-- their Gold and Gems counted up, the blast's kills and Gold counted up for the rest (or for a holder it spared), or defused as a
	-- boss came.
	PotatoSacrifice = table.freeze({
		Icon = EIcons.HotPotato,
		Accent = POTATO_ACCENT,
		Words = Translate.Mark("SACRIFICE!"),
		End = "Won",
		Power = ERarities.Mythic,
		Counts = { "Gold", "Gems" },
	}),
	PotatoBoom = table.freeze({
		Icon = EIcons.HotPotato,
		Accent = POTATO_ACCENT,
		Words = Translate.Mark("BOOM!"),
		End = "Won",
		Power = ERarities.Epic,
		Counts = { "Killed", "Gold" },
	}),
	PotatoSpared = table.freeze({
		Icon = EIcons.HotPotato,
		Accent = Palette.Gold,
		Words = Translate.Mark("SPARED!"),
		End = "Won",
		Power = ERarities.Epic,
		Counts = { "Killed", "Gold" },
	}),
	PotatoDefused = table.freeze({
		Icon = EIcons.HotPotato,
		Accent = Palette.Grey,
		Words = Translate.Mark("BOMB DEFUSED"),
		End = "Lost",
	}),
	-- The Boulder Run (EventsController.Boulder), landing where its panel (BoulderPanel) stood: burst with this player's
	-- Gold and Gems counted up, or crumbled as a boss came.
	BoulderBurst = table.freeze({
		Icon = EIcons.Boulder,
		Accent = BOULDER_ACCENT,
		Words = Translate.Mark("THE BOULDER BURST!"),
		End = "Won",
		Power = ERarities.Epic,
		Counts = { "Gold", "Gems" },
	}),
	BoulderCrumbled = table.freeze({
		Icon = EIcons.Boulder,
		Accent = Palette.Grey,
		Words = Translate.Mark("THE BOULDER CRUMBLED"),
		End = "Lost",
	}),
})

return EventKinds
