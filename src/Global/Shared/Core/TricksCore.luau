-- The equipment's tricks (TEquipment.Trick), the same on both sides: each one's numbers, what a set that ties tricks
-- together changes in them, and how the equipment screen says each. A trick's damage is a share of the shot of the gun
-- its wearer holds, as that wearer holds it (PassivesCore.Shape), so it grows with the run as the guns do.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

type TTrick = TData.TEquipmentTrick
-- What the Mini GOOBER throws its wearer (Service).
export type TGood = "MedKit" | "Bomb" | "GoldBag"

local TricksCore = {}

-- Each trick's number on the wire (Tricks.Charged), in this order.
TricksCore.ORDER = table.freeze({
	"Roar",
	"BoneShield",
	"Stomp",
	"Impale",
	"Bite",
	"SilkTrail",
	"SoulJar",
	"Trophies",
	"Service",
	"CrystalPull",
	"Hatch",
	"WarCall",
	"Hoard",
} :: { TTrick })
-- What happened, on the wire (Tricks.Fired), and what its point is.
TricksCore.FIRED = table.freeze({
	Roar = 1,
	ShieldGrown = 2,
	ShieldBurst = 3,
	Stomp = 4,
	ShieldGone = 5,
	-- A leg stabs the body at the point (the near side of its chest): the blow lands Impale.STRIKE later.
	Stab = 6,
	-- The legs impaled everything round the feet at the point.
	Impale = 7,
	-- A body that went down with its feet at the point is taken to be eaten: the fangs snap Bite.SNAP later.
	Bite = 8,
	-- The legs' hunger: the point's X is the share of the way to the next impale (0 just after one, 1 ready).
	Hunger = 9,
	-- A web laid on the floor at the point, as wide as it slows (SilkTrail.WEB_RADIUS).
	Web = 10,
	-- The Phylactery caught the soul of a body whose feet are at the point (SoulTwice: an arcane kill's two).
	Soul = 11,
	SoulTwice = 12,
	-- The jar is full and opens over its wearer, who stands at the point: its rays follow.
	Release = 13,
	-- A soul ray struck the body whose feet are at the point.
	SoulRay = 14,
	-- How full the jar is: the point's X, 0 to 1 (under 0: not in play, drawn full and calm).
	SoulFill = 15,
	-- A skull was taken from the body whose feet are at the point and hung on the belt.
	TrophyTaken = 16,
	-- A skull broke taking half of a blow that came from the point.
	TrophyBroke = 17,
	-- The belt's skulls: the point's X how many (under 0: not in play, every one shown), its Y the share of the way to
	-- the next.
	Trophies = 18,
	-- The Mini GOOBER starts throwing one of its goods (SERVED says which): the point is where a bomb will land, moved
	-- along with its wearer; nothing for the others.
	ServeMedKit = 19,
	ServeBomb = 20,
	ServeGoldBag = 21,
	-- The kills toward its next throw: the point's X the share of the way (under 0: not in play, drawn calm), its Y 1
	-- while its wearer is hurt enough for a med kit.
	ServiceFill = 22,
	-- The Crystal Heart left a crystal standing in the floor at the point.
	CrystalStood = 23,
	-- The one standing at the point sinks: its wearer has left it behind.
	CrystalSank = 24,
	-- Every one standing is torn out and flies home: the blow follows them (CrystalPull.WINDUP later).
	CrystalPull = 25,
	-- How many of its crystals stand: the point's X the share of MOST (under 0: not in play, drawn calm, none
	-- standing).
	CrystalFill = 26,
	-- The Egg Sac's kills toward its hatching: the point's X the share of the way (under 0: not in play, drawn full).
	SacFill = 27,
	-- Its eggs hatch, one after another from Hatch.WINDUP on.
	SacHatch = 28,
	-- One of its hatchlings, the first from this number on and the rest after it (COUNT of them): it runs at the body
	-- told (Fired's last) and is on it LeapSeconds later: the point is where on that body, from its feet. The first
	-- word of each hatchling is its birth.
	HatchlingRuns = 29,
	-- It has nothing to hunt, and stays by its wearer.
	HatchlingStays = 33,
	-- It swells, and bursts Hatch.POP later.
	HatchlingPops = 37,
	-- All of them are gone with their wearer.
	HatchlingsGone = 41,
	-- How full the War Horn is: the point's X, 0 to 1 in FILL_STEPS steps (under 0: not in play, drawn lit and calm).
	HornFill = 42,
	-- It draws its breath, and blows WarCall.WINDUP later round where its wearer stands then.
	HornBlow = 43,
	-- How full Dragon's Hoard is: the point's X, 0 to 1 (under 0: not in play, drawn full and calm). One still open drops shut.
	HoardFill = 44,
	-- The body whose feet were at the point paid the wearer: its coin flies into the chest (HoardJackpot: Hoard.JACKPOT of them).
	HoardCoin = 45,
	HoardJackpot = 46,
	-- It is full and draws its breath, and bursts Hoard.GATHER later.
	HoardGather = 47,
	HoardBurst = 48,
	-- It throws a coin, down Hoard.FLIGHT later on the body told (Fired's last), whose feet are at the point; on the floor there with none.
	HoardThrow = 49,
})
-- What happened (FIRED), by what is thrown.
TricksCore.SERVED = table.freeze({
	MedKit = TricksCore.FIRED.ServeMedKit,
	Bomb = TricksCore.FIRED.ServeBomb,
	GoldBag = TricksCore.FIRED.ServeGoldBag,
} :: { [TGood]: number })
-- Tricks.Charged's seconds for a trick no longer worn.
TricksCore.NOT_WORN = 255

-- Seconds of the game clock.
-- A trick's blow is so many seconds of the held gun's damage (GUN_SECONDS), never a share of one shot: by the shot the
-- same stomp was worth eighteen times as much with a Rocket Launcher as with a Minigun (2026-12-16).
TricksCore.TRICKS = table.freeze({
	-- A blow that leaves its wearer under UNDER of their health (and standing) lets out a roar: every body within
	-- RADIUS studs is shoved SHOVE studs away, and for SECONDS every blow takes TAKEN of itself. Then RECHARGE.
	Roar = table.freeze({
		Name = "Roar",
		UNDER = 0.3,
		RADIUS = 20,
		SHOVE = 12,
		SECONDS = 3,
		TAKEN = 0.5,
		RECHARGE = 60,
	}),
	-- A plate of bone grows over the back GROW seconds after the last one went (and once at the match's start): the
	-- next blow that lands is taken whole, and the plate bursts into shards that hit every body within RADIUS for
	-- GUN_SECONDS of the held gun's damage.
	BoneShield = table.freeze({
		Name = "Bone Shield",
		GROW = 10,
		FIRST_GROW = 3,
		RADIUS = 10,
		GUN_SECONDS = 0.75,
	}),
	-- Landing after at least AIR seconds off the floor shakes it: every body within RADIUS takes GUN_SECONDS of the held
	-- gun's damage and the living are shoved SHOVE studs away. Then RECHARGE.
	Stomp = table.freeze({
		Name = "Stomp",
		AIR = 0.3,
		RADIUS = 14,
		GUN_SECONDS = 1.5,
		SHOVE = 9,
		RECHARGE = 3.5,
	}),
	-- The Spider Legs: every STAB_EVERY a leg stabs the nearest body whose near side is within STAB_RADIUS of the
	-- wearer's middle (as far as a blade reaches: make_brood.py's reach map), for STAB_GUN_SECONDS of the gun's
	-- damage, landing STRIKE seconds after it starts; every KILLS of the wearer's kills they impale every body within
	-- RADIUS for GUN_SECONDS of it. Both and the poison's strength were placed by the whole run (Balance.md section 11).
	-- STAB_RADIUS was 4.5 on legs 1.35 times their first length (2026-12-04, the user: "the legs range is too low, make
	-- them more longer"); at 1.8 the reach map holds 6 ahead and 8 to the sides and behind.
	Impale = table.freeze({
		Name = "Impale",
		STAB_EVERY = 0.4,
		STAB_RADIUS = 6.5,
		STAB_GUN_SECONDS = 0.1,
		STRIKE = 0.11,
		-- The stab aims at the head, this high up the body at most (studs over its feet): the head of a body a little
		-- taller than a player's.
		STAB_HIGH = 4.8,
		KILLS = 20,
		RADIUS = 12,
		GUN_SECONDS = 0.2,
		-- Seconds from the legs rearing (Fired) to their slam, when the blow lands: what every client draws first.
		WINDUP = 0.42,
		-- The hunger is told to everybody each time it passes another of these shares (the legs fill on every client).
		HUNGER_STEPS = 5,
	}),
	-- The Queen's Fangs: a body going down within RADIUS of the wearer (by anybody's blow) has its head speared off by
	-- the Spider Legs and brought to the fangs (without the legs, only one going down within RADIUS_ALONE, right at the
	-- fangs), one at a time: EAT seconds a head (EAT_ALONE without legs), a body going down meanwhile let be, the fangs
	-- shutting SNAP after it went down (SNAP_ALONE), when HEAL health comes back and STACK more damage for SECONDS, at
	-- most MOST together.
	-- Every hit poisons (the piece's Marks).
	Bite = table.freeze({
		Name = "Bite",
		RADIUS = 6.5,
		RADIUS_ALONE = 2.5,
		EAT = 1.1,
		EAT_ALONE = 0.45,
		SNAP = 0.85,
		SNAP_ALONE = 0.3,
		HEAL = 8,
		STACK = 0.03,
		SECONDS = 5,
		MOST = 0.18,
	}),
	-- The Silk Boots: running faster than MOVING (studs a second, across the floor) lays a web every WEB_EVERY studs run,
	-- WEB_RADIUS wide; it lasts SECONDS, and a body on it walks at 1 - SLOW for SLOW_SECONDS (never a boss), looked at
	-- every CATCH_EVERY. A web is drawn exactly as wide as it slows. The pieces' Duration lengthens both. SECONDS was 4
	-- (2026-12-04, the user: the webs "stay there for too long"; a run left about 19 behind it).
	SilkTrail = table.freeze({
		Name = "Silk Trail",
		MOVING = 6,
		WEB_EVERY = 4,
		WEB_RADIUS = 2.5,
		SECONDS = 1.5,
		SLOW = 0.4,
		SLOW_SECONDS = 1.5,
		CATCH_EVERY = 0.2,
	}),
	-- The Phylactery: a body going down within RADIUS of the wearer (by anybody's blow, on their floor) sends its soul
	-- into the jar, TWICE for the wearer's own arcane kill. FULL souls fill it: it opens, and OPEN seconds later for
	-- SECONDS a ray flies from it every RAY_EVERY at the nearest body within RAY_RADIUS, for RAY_GUN_SECONDS of
	-- the held gun's damage. Souls are not caught while it is open.
	SoulJar = table.freeze({
		Name = "Soul Jar",
		RADIUS = 15,
		TWICE = 2,
		FULL = 20,
		OPEN = 0.5,
		SECONDS = 4,
		RAY_EVERY = 0.25,
		RAY_RADIUS = 24,
		RAY_GUN_SECONDS = 0.1,
	}),
	-- The Trophy Belt: every KILLS of the wearer's kills with a melee weapon in hand hang a skull on the belt, at most
	-- MOST. A blow that lands with a skull on breaks it: the wearer takes TAKEN of the blow, and the skull bursts,
	-- every body within RADIUS taking GUN_SECONDS of the held gun's damage and the living shoved SHOVE studs away (a
	-- little one, the user's, 2026-12-04: the belt was a plain halving next to the Phylactery's rays).
	Trophies = table.freeze({
		Name = "Trophies",
		KILLS = 5,
		MOST = 6,
		TAKEN = 0.5,
		RADIUS = 10,
		GUN_SECONDS = 0.1,
		SHOVE = 10,
	}),
	-- The Mini GOOBER: every KILLS of the wearer's kills it throws them what they need most, REST apart at least: a med
	-- kit of HEAL of their health under HURT of it, a bomb with CROWD monsters or more within CROWD_RADIUS (every body
	-- within RADIUS of it takes GUN_SECONDS of the held gun's damage, and what stands within RADIUS of the wearer is
	-- shoved SHOVE away from them), else a bag of the Gold of GOLD_KILLS kills. It leaves his head THROW after he starts
	-- (EquipmentWearController/MiniGoober's act) and lands its FLIGHT later: only then does it count, on both sides. The
	-- wearer hears the kills toward the next in FILL_STEPS steps.
	-- A bomb is worth twice the Spider Legs' impales, kill for kill. The bag alone would be a fifth more Gold: a wave
	-- mostly crowds its wearer, so few throws are bags, and the piece stays under the Hip Pack.
	Service = table.freeze({
		Name = "At Your Service",
		KILLS = 40,
		REST = 8,
		HURT = 0.5,
		HEAL = 0.4,
		CROWD = 5,
		CROWD_RADIUS = 14,
		RADIUS = 12,
		GUN_SECONDS = 0.8,
		SHOVE = 12,
		GOLD_KILLS = 8,
		THROW = 0.72,
		FLIGHT = table.freeze({ MedKit = 0.5, Bomb = 0.55, GoldBag = 0.42 } :: { [TGood]: number }),
		FILL_STEPS = 8,
	}),
	-- The Crystal Heart: every KILLS of the wearer's kills leave a crystal in the floor where one of them fell, at most
	-- MOST. With the last one up they are torn out over WINDUP and fly home, one STAGGER after another in the order
	-- they stood, each in FLY and FLY_PER_STUD more a stud, FLY_MOST at the longest (PullEase says where it is on the
	-- way, on both sides): every body within WIDTH of the way of one takes GUN_SECONDS of the held gun's damage, once a
	-- pull however many cross it. A crystal standing hurts nobody, nothing is dragged, and no crystal is left until
	-- REST after the last one is home: a nuke's kills would set it off over and over. One FAR from its wearer sinks,
	-- and comes up again at a kill of theirs, so walking on loses none.
	CrystalPull = table.freeze({
		Name = "Crystal Pull",
		KILLS = 2,
		MOST = 10,
		GUN_SECONDS = 1.5,
		WIDTH = 2.5,
		WINDUP = 0.6,
		STAGGER = 0.035,
		FLY = 0.3,
		FLY_PER_STUD = 0.012,
		FLY_MOST = 0.75,
		REST = 4,
		FAR = 40,
	}),
	-- The Egg Sac: KILLS of the wearer's kills fill it, and with a monster within HUNT it hatches: COUNT spiderlings,
	-- the first WINDUP after it is told and the rest EGG_EVERY apart, each living LIFE seconds. One runs at the nearest
	-- body no other is on at SPEED (LEAP seconds at least), holds on to it and bites every BITE_EVERY for
	-- BITE_GUN_SECONDS of the held gun's damage, then goes to the next. At the end it swells for POP and bursts:
	-- GUN_SECONDS to every body within RADIUS. The sac fills again only once all are gone, so a player never has more
	-- than COUNT.
	Hatch = table.freeze({
		Name = "Hatch",
		KILLS = 30,
		COUNT = 4,
		LIFE = 10,
		HUNT = 28,
		-- A hatchling this far from its wearer hunts round them again.
		LEASH = 45,
		SPEED = 34,
		LEAP = 0.3,
		BITE_EVERY = 0.55,
		BITE_GUN_SECONDS = 0.08,
		RADIUS = 6,
		GUN_SECONDS = 0.4,
		POP = 0.45,
		WINDUP = 0.5,
		EGG_EVERY = 0.16,
		FILL_STEPS = 12,
	}),
	-- The War Horn: KILLS of the wearer's kills fill it, and with a monster within NEAR it blows, WINDUP after it is told: a
	-- front runs out from the wearer's feet at SPEED to RADIUS and shoves each body as it gets to it, SHOVE studs right by
	-- them down to SHOVE_EDGE at its reach (over its Mass, never a boss), off its feet at HOP studs a second (over its Mass
	-- too); and from the blow the wearer attacks RATE faster for SECONDS, the horn's five marks going out one by one as the
	-- clock. Nothing fills it from its breath to its last mark. HornCore has the curves. RATE stays under 0.43: past it a Freeze
	-- Ray's charge no longer fits between two of its shots.
	WarCall = table.freeze({
		Name = "War Call",
		KILLS = 30,
		NEAR = 15,
		WINDUP = 0.5,
		RADIUS = 22,
		SPEED = 56,
		SHOVE = 17,
		SHOVE_EDGE = 10,
		HOP = 17,
		RATE = 0.4,
		SECONDS = 6,
		FILL_STEPS = 10,
	}),
	-- Dragon's Hoard: every monster that pays its wearer Gold throws a coin into the chest too, JACKPOT of them for a jackpot. FULL
	-- coins fill it: it draws its breath for GATHER, bursts, and throws COINS, the first two GAP apart and each gap GAP_GROWS times the
	-- last. Each is down FLIGHT later on a body within RADIUS of the wearer (the one nearest a spot picked at random there, within
	-- REACH of it; nobody twice before everybody has had one) for GUN_SECONDS of the held gun's damage, and leaves a burn of BURN of
	-- that a second for BURN_SECONDS. What still stands is shoved SHOVE studs and hopped at SHOVE_HOP studs a second, over its Mass.
	-- One in AHEAD falls where the wearer looks: AHEAD_LEAST to AHEAD_MOST studs out, AHEAD_OFF_LEAST to AHEAD_OFF_MOST radians off
	-- the middle of their view (seen in first person, never in the sights). SPENT after the last it shuts. Nothing fills it meanwhile.
	Hoard = table.freeze({
		Name = "Burning Coins",
		FULL = 25,
		JACKPOT = 6,
		GATHER = 0.42,
		COINS = 24,
		GAP = 0.048,
		GAP_GROWS = 1.06,
		FLIGHT = 1.15,
		SPENT = 0.55,
		RADIUS = 20,
		REACH = 7,
		AHEAD = 3,
		AHEAD_LEAST = 8,
		AHEAD_MOST = 17,
		AHEAD_OFF_LEAST = 0.16,
		AHEAD_OFF_MOST = 0.6,
		SHOVE = 2.2,
		SHOVE_HOP = 14,
		GUN_SECONDS = 0.055,
		BURN = 0.25,
		BURN_SECONDS = 2,
	}),
})

-- The bodies a trick reaches past what is drawn of it, never short of it (a player's area blow).
TricksCore.GRACE = 1.5

-- The share of its way home a pulled crystal has flown `share` of its time in: slow out of the floor, then all at once.
function TricksCore.PullEase(share: number): number
	return share * share * (0.35 + 0.65 * share)
end

-- The seconds a crystal `studs` from its wearer flies home in.
function TricksCore.PullSeconds(studs: number): number
	local pull = TricksCore.TRICKS.CrystalPull
	return math.min(pull.FLY + studs * pull.FLY_PER_STUD, pull.FLY_MOST)
end

-- The seconds a hatchling `studs` from the body it hunts is on it in.
function TricksCore.LeapSeconds(studs: number): number
	local hatch = TricksCore.TRICKS.Hatch
	return math.max(studs / hatch.SPEED, hatch.LEAP)
end

-- Seconds `trick` takes to come back.
function TricksCore.Recharge(trick: TTrick): number
	if trick == "Roar" then return TricksCore.TRICKS.Roar.RECHARGE end
	if trick == "Stomp" then return TricksCore.TRICKS.Stomp.RECHARGE end

	return TricksCore.TRICKS.BoneShield.GROW
end

local function percent(share: number): string
	return `{math.round(share * 100)}%`
end

-- `trick` as the equipment screen says it: its name, then a sentence with every number passed through `accent` (the
-- screen colours them). `translate` (the client's Translate.T) puts each template in the player's language before its
-- gaps are filled; nil, English.
function TricksCore.Text(trick: TTrick, accent: (string) -> string, translate: ((string) -> string)?): (string, string)
	local function T(text: string): string
		return if translate then translate(text) else text
	end
	local function F(template: string, values: { [string]: string | number }): string
		return (string.gsub(T(template), "{(%w+)}", values :: any))
	end
	local function seconds(value: number): string
		return accent(F("{n} s", { n = value }))
	end
	local function studs(value: number): string
		return accent(F("{n} studs", { n = value }))
	end

	if trick == "Roar" then
		local roar = TricksCore.TRICKS.Roar
		return roar.Name,
			F(
				"Hurt under {under} health, you roar: every monster within {radius} is shoved back and every blow takes {half} for {seconds}. Every {recharge}.",
				{
					under = accent(percent(roar.UNDER)),
					radius = studs(roar.RADIUS),
					half = accent(T("half")),
					seconds = seconds(roar.SECONDS),
					recharge = seconds(roar.RECHARGE),
				}
			)
	end
	if trick == "Impale" then
		local impale = TricksCore.TRICKS.Impale
		return impale.Name,
			F(
				"The legs stab the monsters within their reach on their own for {stab} of your gun's damage. Every {kills} they impale every monster within {radius} for {seconds} of it.",
				{
					stab = seconds(impale.STAB_GUN_SECONDS),
					kills = accent(F("{n} kills", { n = impale.KILLS })),
					radius = studs(impale.RADIUS),
					seconds = seconds(impale.GUN_SECONDS),
				}
			)
	end
	if trick == "Bite" then
		local bite = TricksCore.TRICKS.Bite
		return bite.Name,
			F(
				"The legs bring the monsters that fall within their reach to your fangs: each one eaten gives {heal} back and {stack} damage for {seconds}, up to {most}. Everything you hit is poisoned.",
				{
					heal = accent(F("{n} health", { n = bite.HEAL })),
					stack = accent(`+{percent(bite.STACK)}`),
					seconds = seconds(bite.SECONDS),
					most = accent(`+{percent(bite.MOST)}`),
				}
			)
	end
	if trick == "SilkTrail" then
		local silk = TricksCore.TRICKS.SilkTrail
		return silk.Name,
			F(
				"Running lays webs behind you for {seconds}: monsters that cross them are slowed {slow} for {slowSeconds}.",
				{
					seconds = seconds(silk.SECONDS),
					slow = accent(percent(silk.SLOW)),
					slowSeconds = seconds(silk.SLOW_SECONDS),
				}
			)
	end
	if trick == "SoulJar" then
		local jar = TricksCore.TRICKS.SoulJar
		return jar.Name,
			F(
				"Every monster that dies within {radius} sends its soul into the jar ({twice} for your arcane kills). At {full} it opens: for {seconds} its rays strike the monsters round you, {rate}, each dealing {ray} of your gun's damage.",
				{
					radius = studs(jar.RADIUS),
					twice = accent(tostring(jar.TWICE)),
					full = accent(F("{n} souls", { n = jar.FULL })),
					seconds = seconds(jar.SECONDS),
					rate = accent(F("{n} a second", { n = math.round(1 / jar.RAY_EVERY) })),
					ray = seconds(jar.RAY_GUN_SECONDS),
				}
			)
	end
	if trick == "Service" then
		local service = TricksCore.TRICKS.Service
		return service.Name,
			F(
				"Every {kills} he throws you what you need most: a med kit for {heal} of your health when you're hurt, a bomb dealing {seconds} of your gun's damage and throwing back the monsters round you when they crowd you, or a bag of Gold.",
				{
					kills = accent(F("{n} kills", { n = service.KILLS })),
					heal = accent(percent(service.HEAL)),
					seconds = seconds(service.GUN_SECONDS),
				}
			)
	end
	if trick == "CrystalPull" then
		local pull = TricksCore.TRICKS.CrystalPull
		return pull.Name,
			F(
				"Every {kills} leave a crystal in the ground. At {most} they all fly home to you through the monsters, dealing {seconds} of your gun's damage to every one in their way.",
				{
					kills = accent(F("{n} kills", { n = pull.KILLS })),
					most = accent(tostring(pull.MOST)),
					seconds = seconds(pull.GUN_SECONDS),
				}
			)
	end
	if trick == "Hatch" then
		local hatch = TricksCore.TRICKS.Hatch
		return hatch.Name,
			F(
				"Every {kills} the sac hatches: {count} spiderlings leap at the monsters round you and bite for {bite} of your gun's damage. After {life} each one bursts for {burst} of it.",
				{
					kills = accent(F("{n} kills", { n = hatch.KILLS })),
					count = accent(tostring(hatch.COUNT)),
					bite = seconds(hatch.BITE_GUN_SECONDS),
					life = seconds(hatch.LIFE),
					burst = seconds(hatch.GUN_SECONDS),
				}
			)
	end
	if trick == "WarCall" then
		local call = TricksCore.TRICKS.WarCall
		return call.Name,
			F(
				"Every {kills} the horn blows by itself: every monster within {radius} is thrown back, and you attack {rate} faster for {seconds}.",
				{
					kills = accent(F("{n} kills", { n = call.KILLS })),
					radius = studs(call.RADIUS),
					rate = accent(percent(call.RATE)),
					seconds = seconds(call.SECONDS),
				}
			)
	end
	if trick == "Hoard" then
		local hoard = TricksCore.TRICKS.Hoard
		return hoard.Name,
			F(
				"Every monster that pays you Gold also throws a coin into the chest ({jackpot} for a jackpot). At {full} it bursts: {count} burning coins fall on the monsters within {radius}, each dealing {blow} of your gun's damage and setting what it hits on fire.",
				{
					jackpot = accent(tostring(hoard.JACKPOT)),
					full = accent(F("{n} coins", { n = hoard.FULL })),
					count = accent(tostring(hoard.COINS)),
					radius = studs(hoard.RADIUS),
					blow = seconds(hoard.GUN_SECONDS),
				}
			)
	end
	if trick == "Trophies" then
		local trophies = TricksCore.TRICKS.Trophies
		return trophies.Name,
			F(
				"Every {kills} hang a skull on your belt, up to {most}. A blow breaks one: the skull takes {taken} of it and bursts, dealing {seconds} of your gun's damage to every monster within {radius} and throwing them back.",
				{
					kills = accent(F("{n} melee kills", { n = trophies.KILLS })),
					most = accent(tostring(trophies.MOST)),
					taken = accent(percent(1 - trophies.TAKEN)),
					seconds = seconds(trophies.GUN_SECONDS),
					radius = studs(trophies.RADIUS),
				}
			)
	end
	if trick == "Stomp" then
		local stomp = TricksCore.TRICKS.Stomp
		return stomp.Name,
			F(
				"Land a jump to shake the ground: monsters within {radius} take {seconds} of your gun's damage and are thrown back. Every {recharge}.",
				{
					radius = studs(stomp.RADIUS),
					seconds = seconds(stomp.GUN_SECONDS),
					recharge = seconds(stomp.RECHARGE),
				}
			)
	end

	local shield = TricksCore.TRICKS.BoneShield
	return shield.Name,
		F(
			"Every {grow} a plate of bone grows on your back and takes the next blow whole, then bursts: monsters within {radius} take {seconds} of your gun's damage.",
			{
				grow = seconds(shield.GROW),
				radius = studs(shield.RADIUS),
				seconds = seconds(shield.GUN_SECONDS),
			}
		)
end

return table.freeze(TricksCore)
