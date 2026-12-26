-- Where Gold, Gems and shards come from and go to, as the analytics name it (AnalyticsEventsService, Analytics.md). The
-- value is what the dashboard shows and groups by: renaming one splits its history in two.
return table.freeze({
	-- Earned.
	Kill = "Kill",
	Wave = "Wave",
	Event = "Event",
	-- A boss's chest pays; one for sale on the map is paid for.
	Chest = "Chest",
	Relic = "Relic",
	-- What a worn piece's trick hands its wearer (the Mini GOOBER's bag).
	Equipment = "Equipment",
	Extract = "Extract",
	-- A daily or weekly order; and the mission a run was for.
	Order = "Order",
	RunMission = "RunMission",
	Achievement = "Achievement",
	-- A discovery paid in the lobby's index.
	Index = "Index",
	LevelReward = "LevelReward",
	Dissolve = "Dissolve",
	DailyReward = "DailyReward",
	-- The gift for coming back after days away.
	Comeback = "Comeback",
	Spin = "Spin",
	Afk = "Afk",
	FreeReward = "FreeReward",
	Invite = "Invite",
	Code = "Code",
	-- The shards GOOBER hands over for the first brew (MutationService).
	BrewGuide = "BrewGuide",
	-- The tutorial's first session (TutorialService).
	Tutorial = "Tutorial",
	-- Paid for with Robux: an offer of one's own, one given by another player, and the results' doubling (its rewarded
	-- ad pays through the same receipt).
	Robux = "Robux",
	Gift = "Gift",
	DoubleGems = "DoubleGems",
	-- A run's product that never reached its run, paid as Gems in the lobby.
	Undelivered = "Undelivered",

	-- Spent.
	Weapon = "Weapon",
	WeaponLevel = "WeaponLevel",
	MarketWeapon = "MarketWeapon",
	Class = "Class",
	AbilityLevel = "AbilityLevel",
	-- A cosmetic box: its price, less what the pieces already owned paid back.
	Box = "Box",
	PotionSlot = "PotionSlot",
	PotionBag = "PotionBag",
	Brew = "Brew",
	Health = "Health",
	Ability = "Ability",
	Reroll = "Reroll",
	-- The trader robot's stall: what is bought there, its dice, and (earned) a relic sold into its shredder.
	Stall = "Stall",
	StallDice = "StallDice",
	StallSale = "StallSale",

	-- A console command: never logged.
	Console = "Console",
	-- A change whose code names no source (AnalyticsEventsService.SetSource): a gap to fill, seen on the dashboard.
	Unknown = "Unknown",
})
