-- GOOBER's loaners (PlanLoaner.md; LoanerService, LoanerController, HudController/Loaner): every few waves he drops each
-- player a weapon they do not have, far stronger than theirs for as long as its charge lasts, then it runs dry and
-- their own is back in hand. Its beats are timed here for both sides. Makes no engine object at load: tools/lune loads
-- it bare.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)

local LoanerCore = {}

-- Whether the live game has them: the one place it is turned on, on the user's word. Off, they are still on in Studio and in
-- the test places.
LoanerCore.IS_LIVE = true

-- The waves they come on: the first (a third of new players are gone before wave 5), then one every so many.
LoanerCore.FIRST_WAVE = 3
LoanerCore.EVERY_WAVES = 5
-- The plainest rarity lent.
LoanerCore.LEAST_RARITY = ERarities.Epic

-- Seconds of the match's clock (TimeCore.GameClock), in the order they pass. The capsule is told of and falls; it is down
-- and bursts open; the weapon flies to the hands and is theirs.
LoanerCore.FALL_SECONDS = 1.6
LoanerCore.OPEN_SECONDS = 0.35
LoanerCore.FLY_SECONDS = 0.75
-- How far from where it lands its slam throws the monsters back, studs across the floor: as far as its wave is drawn.
LoanerCore.PUSH_REACH = 14
-- What a full charge lasts, from the first shot, or from GRACE_SECONDS after it is in hand with none fired.
LoanerCore.CHARGE_SECONDS = 15
LoanerCore.GRACE_SECONDS = 6
-- The last of it warns that it is running out.
LoanerCore.LOW_SECONDS = 4
-- Dry: it clicks and is thrown away for this long before their own weapon is back in hand.
LoanerCore.DRY_SECONDS = 0.7

-- The passives a loan may add to its weapon, in the order they are sent (Loaners.Dropped).
LoanerCore.BOOSTED =
	table.freeze({ "Area", "Pierce", "Pellets", "Shove", "ShotSpeed", "Duration", "Charge", "FireRate" })

-- Why one ended (Loaners.Ended).
LoanerCore.EEnds = table.freeze({ Dry = 1, Down = 2, Over = 3 })

-- How many countdowns between waves a round of loans does away with: the first waves are a dozen monsters, gone in seconds,
-- and a charge that runs out over an empty map is no gift. The next wave comes on the last one's heels instead.
LoanerCore.RUSHED_WAVES = 2

-- What each weapon is worth, measured by tools/lune/loaners.luau (its `rows` writes these: copy them in after a weapon, the
-- crowd or the passives below change). Own: how hard it hits as somebody's own gun, on few monsters, many and one tough one.
-- Lent: the same with its passives on, against what a loan must do (LIFT times the kills). Passives: what a loan adds to
-- it besides damage, so that it has the reach and the rate to use it. One with no Lent is never lent, nor one under
-- LEAST_RARITY: its row is there for whoever holds it as their own.
type TWorth = { Few: number, Many: number, Tough: number }
export type TRow = { Own: TWorth, Lent: TWorth?, Passives: { [TData.TPassive]: number } }

local function row(own: { number }, lent: { number }?, passives: { [TData.TPassive]: number }?): TRow
	return table.freeze({
		Own = table.freeze({ Few = own[1], Many = own[2], Tough = own[3] }),
		Lent = if lent then table.freeze({ Few = lent[1], Many = lent[2], Tough = lent[3] }) else nil,
		Passives = table.freeze(passives or {}),
	})
end

LoanerCore.ROWS = table.freeze({
	Pistol = row({ 0.085, 0.042, 33 }, { 0.129, 0.102, 25 }, { Area = 0.5, Pierce = 4, FireRate = 1 }),
	["Knight Sword"] = row({ 0.384, 0.239, 48 }),
	["Yo-Yo"] = row({ 0.342, 0.217, 95 }),
	UZI = row({ 0.146, 0.076, 53 }, { 0.107, 0.067, 20 }, { Area = 0.5, Pierce = 3 }),
	Revolver = row({ 0.200, 0.087, 80 }, { 0.330, 0.275, 62 }, { Area = 1, Pierce = 5, FireRate = 1 }),
	Fireball = row({ 0.267, 0.160, 50 }, { 0.172, 0.174, 29 }, { Area = 1, FireRate = 0.5 }),
	["Twin Pistols"] = row({ 0.208, 0.110, 78 }),
	["Twin SMGs"] = row({ 0.752, 0.383, 264 }, { 0.468, 0.303, 101 }, { Pierce = 3 }),
	["Twin Miniguns"] = row({ 13.454, 13.390, 1980 }, { 3.128, 3.631, 762 }, { Pierce = 2 }),
	["Drum Sticks"] = row({ 10.330, 20.376, 1858 }, { 2.596, 6.195, 715 }, { Area = 0.3 }),
	["Flare Gun"] = row({ 0.207, 0.112, 69 }, { 0.164, 0.068, 75 }, { ShotSpeed = 1, FireRate = 2.5 }),
	["Hand Crossbow"] = row({ 0.559, 0.323, 81 }, { 0.466, 0.696, 78 }, { Area = 1.5, FireRate = 1.5 }),
	Spatula = row({ 0.321, 0.302, 56 }, { 0.176, 0.246, 30 }, { Area = 1, FireRate = 0.4 }),
	["Potion Flask"] = row({ 0.442, 0.207, 75 }, { 0.196, 0.259, 41 }, { Area = 1, Duration = 0.5, FireRate = 0.5 }),
	["Slime Blaster"] = row({ 0.913, 0.592, 75 }, { 0.269, 0.444, 42 }, { Area = 1.6, FireRate = 0.5 }),
	["Frying Pan"] = row({ 1.490, 1.151, 172 }),
	-- One body a punch: no crowd falls to it however hard it hits, so it is never lent.
	["Boxing Gloves"] = row({ 0.432, 0.205, 172 }),
	Mace = row({ 2.411, 1.499, 185 }),
	["Double Barrel"] = row({ 1.009, 0.547, 150 }, { 0.647, 0.648, 162 }, { Pierce = 4, Pellets = 8, FireRate = 0.4 }),
	SMG = row({ 0.817, 0.441, 154 }, { 0.297, 0.238, 59 }, { Pierce = 3 }),
	["Pump Shotgun"] = row({ 1.360, 0.719, 159 }, { 0.619, 0.614, 150 }, { Pierce = 3, Pellets = 6, FireRate = 0.4 }),
	["Auto Shotgun"] = row({ 1.297, 0.825, 167 }, { 0.469, 0.488, 113 }, { Pierce = 3, Pellets = 6 }),
	Whip = row({ 1.155, 0.776, 304 }, { 0.930, 0.729, 234 }, { Area = 2.2, FireRate = 1 }),
	Boombox = row({ 1.904, 1.974, 292 }, { 0.516, 1.381, 157 }, { Area = 1.2, FireRate = 0.4 }),
	["Dice Cup"] = row({ 2.502, 1.937, 264 }, { 1.055, 1.861, 142 }, { Area = 1, FireRate = 0.4 }),
	["Frog Launcher"] = row({ 1.590, 1.414, 253 }, { 0.510, 1.079, 136 }, { Area = 1, FireRate = 0.4 }),
	Spear = row({ 4.542, 3.520, 550 }),
	-- Neither is lent: how fast they cut and swallow holds them, not how hard, and beside a big weapon neither is a gift.
	Katana = row({ 6.727, 5.060, 378 }),
	Vacuum = row({ 6.954, 14.913, 688 }),
	["Assault Rifle"] = row({ 2.214, 1.372, 315 }, { 0.652, 0.560, 121 }, { Pierce = 3 }),
	["AK-47"] = row({ 2.537, 1.532, 371 }, { 0.748, 0.638, 143 }, { Pierce = 3 }),
	Sniper = row({ 3.128, 1.978, 370 }, { 1.358, 1.429, 227 }, { Area = 1, Pierce = 5, FireRate = 0.6 }),
	SCAR = row({ 3.101, 1.932, 440 }, { 0.901, 0.789, 169 }, { Pierce = 3 }),
	["Grenade Launcher"] = row({ 4.473, 3.566, 322 }, { 1.381, 2.308, 173 }, { Area = 0.5, FireRate = 0.4 }),
	["Freeze Ray"] = row({ 5.398, 5.177, 352 }, { 1.657, 2.757, 176 }, { Area = 1, Pierce = 4, FireRate = 0.3 }),
	["Lightning Staff"] = row({ 6.376, 3.423, 573 }, { 2.736, 2.082, 309 }, { Area = 0.5, Pierce = 4, FireRate = 0.4 }),
	["Electric Guitar"] = row({ 3.505, 4.473, 438 }, { 1.213, 2.279, 236 }, { Area = 0.5, FireRate = 0.4 }),
	Boulder = row({ 5.951, 8.268, 322 }, { 1.682, 3.416, 156 }, { Area = 0.5, FireRate = 0.3 }),
	["Lawn Mower"] = row({ 14.704, 16.593, 1490 }),
	-- As the Katana: its pounds hold it.
	Jackhammer = row({ 28.537, 27.343, 1243 }),
	Minigun = row({ 6.786, 5.963, 968 }, { 1.925, 1.879, 372 }, { Pierce = 2 }),
	["Heavy Sniper"] = row({ 12.935, 8.431, 1137 }, { 4.986, 4.733, 656 }, { Area = 0.8, Pierce = 4, FireRate = 0.5 }),
	["Machine Gun"] = row({ 11.189, 8.046, 1496 }, { 3.009, 2.586, 575 }, { Pierce = 2 }),
	["Rocket Launcher"] = row({ 17.891, 18.261, 1100 }, { 5.625, 9.656, 592 }, { Area = 0.4, FireRate = 0.4 }),
	["Harpoon Gun"] = row({ 24.450, 19.771, 1647 }, { 5.532, 8.054, 704 }, { Area = 0.5, Pierce = 4, ShotSpeed = 0.5 }),
	["Laser Cannon"] = row({ 14.368, 11.693, 1870 }, { 3.805, 3.109, 719 }, { Area = 0.6 }),
	["Eye Book"] = row({ 34.556, 118.813, 2092 }, { 5.911, 28.258, 804 }, { Area = 0.4 }),
	["Double Axe"] = row({ 16.567, 22.249, 970 }, { 4.557, 8.548, 373 }, { Area = 0.3 }),
	["Skull Staff"] = row({ 23.053, 15.365, 2017 }, { 7.728, 4.244, 776 }, { Area = 0.4 }),
	Scythe = row({ 28.311, 43.268, 974 }, { 5.657, 11.332, 375 }),
	["Dragon Claw"] = row({ 19.439, 31.774, 1663 }, { 5.558, 10.996, 639 }, { Area = 0.3 }),
	-- Never lent: it is what FINAL BOSS is for.
	["Giant Hands"] = row({ 52.703, 61.386, 2066 }),
	["Shark Launcher"] = row({ 31.218, 35.551, 1796 }, { 6.242, 13.365, 691 }, { Area = 0.4 }),
} :: { [string]: TRow })

-- One that sweeps a crowd up is worth many times on many what it is on few: of that, a loan matches this many times the rest.
local MANY_MOST = 3

-- Whether `gun` is ever lent: from LEAST_RARITY up. A pistol or a plain rifle does not look like a gift, however hard a loan
-- makes it hit (the user, sent a Pistol, 2026-12-29: "its supposed to come good weapons").
function LoanerCore.IsLent(gun: TData.TGun): boolean
	local own = LoanerCore.ROWS[gun.Name]
	return own ~= nil and own.Lent ~= nil and ERarities[gun.Rarity] >= LoanerCore.LEAST_RARITY
end

-- Whether GOOBER may draw `gun` for somebody now: lent, not switched off, and no bundle's that is not made yet. The console
-- lends what IsLent says.
function LoanerCore.IsDrawn(gun: TData.TGun): boolean
	return gun.Enabled
		and LoanerCore.IsLent(gun)
		and SwitchesCore.IsOn("Weapons", gun.Name)
		and not ShopCore.IsGunHeldBack(gun.Name)
end

-- What a loan adds to `gun`'s passives (lentGuns).
function LoanerCore.PassivesOf(gun: TData.TGun): { [TData.TPassive]: number }
	local own = LoanerCore.ROWS[gun.Name]
	return if own then own.Passives else {}
end

-- How many times its own damage `gun` deals on loan in place of `own`, whose every blow is times `scale` (its loadout level and
-- the run's). Never less than it does by itself: a big weapon lent early is that weapon.
function LoanerCore.DamageOf(gun: TData.TGun, own: TData.TGun, scale: number): number
	local theirs, lent = LoanerCore.ROWS[own.Name], LoanerCore.ROWS[gun.Name]
	if not theirs or not lent or not lent.Lent then return 1 end
	local few = math.max(theirs.Own.Few / lent.Lent.Few, theirs.Own.Tough / lent.Lent.Tough)
	local many = theirs.Own.Many / lent.Lent.Many
	return math.max(math.max(few, math.min(many, few * MANY_MOST)) * scale, 1)
end

-- What a loan adds to each passive as the wire carries it: thousandths, in BOOSTED's order.
function LoanerCore.Wire(gun: TData.TGun): { number }
	local passives = LoanerCore.PassivesOf(gun)
	local list = table.create(#LoanerCore.BOOSTED)
	for index, name in LoanerCore.BOOSTED do
		list[index] = math.floor((passives[name :: any] or 0) * 1000 + 0.5)
	end
	return list
end

-- Whether this server or client has them at all: the same for as long as it runs. The live switch is ESystems.Loaners'.
function LoanerCore.IsOut(): boolean
	return LoanerCore.IS_LIVE or EPlaceIds.IsTest or RunService:IsStudio()
end

-- The wave the next one comes on, `round` being the wave the last came on.
function LoanerCore.NextWave(round: number): number
	return round + LoanerCore.EVERY_WAVES
end

-- The first wave they come on from `round` on, in a run that starts there (the console's `wave`).
function LoanerCore.FirstFrom(round: number): number
	local past = math.max(math.ceil((round - LoanerCore.FIRST_WAVE) / LoanerCore.EVERY_WAVES), 0)
	return LoanerCore.FIRST_WAVE + past * LoanerCore.EVERY_WAVES
end

return table.freeze(LoanerCore)
