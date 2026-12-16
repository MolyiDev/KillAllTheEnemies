-- Admin abuse, the same on both sides and in both places: the things an admin can set loose on players for a while
-- (AbuseService starts and ends them, AbuseController draws them). Each is short, shows who did it and ends by itself:
-- what players like is the surprise, and one that never ends only makes a normal run feel like nothing.
export type TKind = {
	-- Its id on the wire and its word in the console. Never reused.
	Id: number,
	Name: string,
	-- The banner's words as it starts.
	Title: string,
	Subtitle: string,
	-- For the players picked rather than everybody.
	IsPersonal: boolean?,
	-- Only in a match.
	IsMatchOnly: boolean?,
	-- It is over as it starts: it takes no seconds.
	IsInstant: boolean?,
	-- It pays each player a sum in place of lasting the seconds asked: what it pays, and it lasts RAIN_SECONDS.
	Pays: ("Gems" | "Gold")?,
}

local AbuseCore = {}

AbuseCore.MAX_SECONDS = 300
-- A rain lasts this long and pays in this many equal parts.
AbuseCore.RAIN_SECONDS = 12
AbuseCore.RAIN_PARTS = 6
AbuseCore.MAX_RAIN = table.freeze({ Gems = 10000, Gold = 1000000 })
-- The disco doubles the Gold a kill pays.
AbuseCore.DISCO_GOLD = 2
-- A beat of the disco, in seconds (its music's), which its lights change on.
AbuseCore.DISCO_BEAT = 0.5
AbuseCore.MOON_GRAVITY = 0.28
AbuseCore.GIANT_SIZE = 2.4
AbuseCore.TINY_SIZE = 0.45
AbuseCore.SPEED = 2.2
-- Studs a second straight up: about 230 studs at the top.
AbuseCore.LAUNCH_SPEED = 300
-- What OVERPOWERED adds to a player's passives.
AbuseCore.POWER = table.freeze({ Damage = 9, FireRate = 1, Haste = 4, UltimateCharge = 4, Armor = 0.75 })
-- An announcement's most letters, and the seconds between two of one admin's (Roblox's rule for text players write that
-- everybody reads).
AbuseCore.MAX_LETTERS = 120
AbuseCore.ANNOUNCE_SPACING = 60

AbuseCore.KINDS = table.freeze({
	{
		Id = 1,
		Name = "Disco",
		Title = "DISCO TIME",
		Subtitle = "Everybody dance",
	},
	{
		Id = 2,
		Name = "Moon",
		Title = "MOON GRAVITY",
		Subtitle = "Jump as high as you can",
	},
	{
		Id = 3,
		Name = "GemRain",
		Title = "IT'S RAINING GEMS",
		Subtitle = "They're all yours",
		Pays = "Gems",
	},
	{
		Id = 4,
		Name = "GoldRain",
		Title = "IT'S RAINING GOLD",
		Subtitle = "Go and spend it",
		Pays = "Gold",
		IsMatchOnly = true,
	},
	{ Id = 5, Name = "Giant", Title = "YOU'RE A GIANT", Subtitle = "Mind your head", IsPersonal = true },
	{ Id = 6, Name = "Tiny", Title = "YOU'RE TINY", Subtitle = "Don't get stepped on", IsPersonal = true },
	{ Id = 7, Name = "Speed", Title = "SUPER SPEED", Subtitle = "Run", IsPersonal = true },
	{
		Id = 8,
		Name = "Power",
		Title = "OVERPOWERED",
		Subtitle = "10x damage, double fire rate",
		IsPersonal = true,
		IsMatchOnly = true,
	},
	{
		Id = 9,
		Name = "Launch",
		Title = "LIFT OFF",
		Subtitle = "See you up there",
		IsPersonal = true,
		IsInstant = true,
	},
} :: { TKind })

AbuseCore.ById = {} :: { [number]: TKind }
-- By its word in the console: its Name, lowercased.
AbuseCore.ByWord = {} :: { [string]: TKind }
for _, kind in AbuseCore.KINDS do
	AbuseCore.ById[kind.Id] = kind
	AbuseCore.ByWord[string.lower(kind.Name)] = kind
end
table.freeze(AbuseCore.ById)
table.freeze(AbuseCore.ByWord)

-- Giant and tiny are one thing done two ways: starting one ends the other.
AbuseCore.OPPOSITES = table.freeze({ [5] = 6, [6] = 5 }) :: { [number]: number }

return table.freeze(AbuseCore)
