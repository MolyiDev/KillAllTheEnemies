-- The passives, the same on both sides: every stat a player's match reads, how a row writes it, which kind of weapon
-- each damage passive favours, and a weapon's record with its holder's passives and marks laid on (Shape). Every source
-- adds into one sum a passive (the server's Utils/passives: run cards, potions, equipment and sets), so "+10% damage"
-- means one thing wherever it comes from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TData = require(ReplicatedStorage.Types.TData)

type TGun = TData.TGun
type TPassive = TData.TPassive

export type TPassiveInfo = {
	Name: TPassive,
	-- A share shown as a percentage, or a number shown as it is.
	IsShare: boolean,
	-- The words after its number on a stat row.
	Words: string,
	-- Written "-x%" (less of something), not "+x%".
	IsLess: boolean?,
}

-- What sums a player's passive: the passive's name to its total, 0 for none.
export type TSum = (TPassive) -> number

local PassivesCore = {}

local function share(name: TPassive, words: string, isLess: boolean?): TPassiveInfo
	return table.freeze({ Name = name, IsShare = true, Words = words, IsLess = isLess })
end

local function count(name: TPassive, words: string): TPassiveInfo
	return table.freeze({ Name = name, IsShare = false, Words = words })
end

-- In the order a piece's rows are written.
PassivesCore.PASSIVES = table.freeze({
	count("MaxHealth", "MAX HP"),
	share("Armor", "DAMAGE TAKEN", true),
	count("Regeneration", "HP A SECOND"),
	count("Lifesteal", "HP A KILL"),
	share("WalkSpeed", "WALK SPEED"),
	share("Damage", "DAMAGE"),
	share("FireRate", "FIRE RATE"),
	share("CritChance", "CRIT CHANCE"),
	share("CritDamage", "CRIT DAMAGE"),
	share("BossDamage", "DAMAGE TO BOSSES"),
	share("BulletDamage", "BULLET DAMAGE"),
	share("BlastDamage", "BLAST DAMAGE"),
	share("FireDamage", "FIRE DAMAGE"),
	share("PoisonDamage", "POISON DAMAGE"),
	share("LightningDamage", "LIGHTNING DAMAGE"),
	share("SoundDamage", "SOUND DAMAGE"),
	share("MeleeDamage", "MELEE DAMAGE"),
	share("BeamDamage", "BEAM DAMAGE"),
	share("ArcaneDamage", "ARCANE DAMAGE"),
	share("IceDamage", "ICE DAMAGE"),
	share("Area", "AREA"),
	count("Pierce", "PIERCE"),
	count("Pellets", "PELLETS"),
	share("Shove", "SHOVE"),
	share("ShotSpeed", "SHOT SPEED"),
	share("Duration", "DURATION"),
	count("Charge", "SHOTS SOONER BIG MOVE"),
	share("Haste", "FASTER ABILITIES"),
	share("UltimateCharge", "FASTER ULTIMATE"),
	share("Discount", "CHEAPER ABILITIES"),
	share("KillGold", "GOLD FROM KILLS"),
	share("Gems", "GEMS A RUN"),
	share("JackpotChance", "JACKPOTS"),
	share("DropLuck", "BOSS DROP CHANCE"),
	share("DefenseHealth", "DEFENSE HEALTH"),
	share("FreshDamage", "DAMAGE TO UNHURT MONSTERS"),
	share("PoisonRamp", "POISON GROWTH"),
} :: { TPassiveInfo })

PassivesCore.ByName = {} :: { [TPassive]: TPassiveInfo }
for _, info in PassivesCore.PASSIVES do
	PassivesCore.ByName[info.Name] = info
end
table.freeze(PassivesCore.ByName)

-- The damage passive that favours each kind of weapon.
PassivesCore.KIND_DAMAGE = table.freeze({
	Bullet = "BulletDamage",
	Blast = "BlastDamage",
	Fire = "FireDamage",
	Poison = "PoisonDamage",
	Lightning = "LightningDamage",
	Sound = "SoundDamage",
	Melee = "MeleeDamage",
	Beam = "BeamDamage",
	Arcane = "ArcaneDamage",
	Ice = "IceDamage",
} :: { [TData.TDamageKind]: TPassive })

-- A run card's upgrade id to the passive it adds to (Data/Upgrades, EUpgradesIds): the cards and the potions drunk
-- are summed by upgrade id (the server's Utils/upgradeStats), and read through this.
PassivesCore.CARDS = table.freeze({
	Damage = EUpgradesIds.Damage,
	FireRate = EUpgradesIds.FireRate,
	Armor = EUpgradesIds.Armor,
	Regeneration = EUpgradesIds.Regeneration,
	Lifesteal = EUpgradesIds.Lifesteal,
	KillGold = EUpgradesIds.Greed,
	Haste = EUpgradesIds.Haste,
	Discount = EUpgradesIds.Discount,
	WalkSpeed = EUpgradesIds.Speed,
	UltimateCharge = EUpgradesIds.Overcharge,
} :: { [TPassive]: number })

-- What a beam keeps past each body more for each point of Pierce (TGun.PierceKeep), up to all of it.
local BEAM_KEEP_PER_PIERCE = 0.1
-- Every area a gun's shot catches the crowd in (a blast, a chain's jump, a stuck bolt's, a puddle, and AreaScale: every
-- spell gun's reaches and radii, its Core's) is this much bigger with no passive at all: the crowd stands spaced (enemiesUpdate's CROWD_GAP, 2026-12-14), about a third
-- as thick as when these radii were set, and a blast this size catches about what the old one did against it
-- (tools/lune/guns.luau, which grows its guns by it too). A bullet's own hit radius is not an area.
PassivesCore.CROWD_AREA = 1.25
-- The fewest shots a big move can come every, however much Charge.
local LEAST_EVERY = 2

-- A row's number and words for `value` of `name`.
function PassivesCore.Text(name: TPassive, value: number): (string, string)
	local info = PassivesCore.ByName[name]
	if not info then return tostring(value), string.upper(name) end
	if not info.IsShare then return `+{math.round(value)}`, info.Words end
	return `{if info.IsLess then "-" else "+"}{math.round(value * 100)}%`, info.Words
end

local function sooner(every: number, charge: number): number
	if charge <= 0 then return every end
	return math.max(every - charge, LEAST_EVERY)
end

-- `every` shots, `charge` sooner (TGun.ChargeShots): never fewer than LEAST_EVERY. Every Core with a big move every few
-- shots counts through this, on both sides.
function PassivesCore.Every(every: number, gun: TGun?): number
	return sooner(every, if gun then gun.ChargeShots or 0 else 0)
end

-- What a spell's own reaches, shoves and slows (its Core's numbers) are multiplied by for `gun`'s holder: 1 for a
-- plain record or none.
function PassivesCore.Area(gun: TGun?): number
	return if gun then gun.AreaScale or 1 else 1
end

function PassivesCore.Shove(gun: TGun?): number
	return if gun then gun.ShoveScale or 1 else 1
end

function PassivesCore.Duration(gun: TGun?): number
	return if gun then gun.DurationScale or 1 else 1
end

-- Whether a plain bullet goes through bodies: no spell, nothing that flies or blows, no jumps.
local function isPlainBullet(gun: TGun): boolean
	return gun.Spell == nil
		and gun.ProjectileSpeed == nil
		and gun.SplashRadius == nil
		and gun.Chain == nil
		and gun.Stick == nil
end

-- `gun` with its holder's passives (`sum`) and the marks of the pieces they wear (`marks`) laid on: its kind's damage,
-- its area, pierce, pellets, shove, shot speed, durations, big moves and crits, and the debuffs its hits leave. The
-- record itself when nothing changes it. A passive a weapon has nothing for does nothing (Pellets on a rifle). Both
-- sides shape with the same sum, so what is drawn is what is dealt. `levelScale`: what its loadout level makes of every
-- blow (LoadoutCore.DamageScale), the server's alone, as nothing drawn reads the damage.
function PassivesCore.Shape(gun: TGun, sum: TSum, marks: { TData.TEquipmentMark }?, levelScale: number?): TGun
	local kinds = gun.Kinds
	local level = levelScale or 1
	local main = (1 + sum(PassivesCore.KIND_DAMAGE[kinds[1]])) * level
	local second = if kinds[2] then (1 + sum(PassivesCore.KIND_DAMAGE[kinds[2]])) * level else main
	local area = 1 + sum("Area")
	local pierce = math.floor(sum("Pierce") + 0.5)
	local pellets = if gun.Pellets > 1 then math.floor(sum("Pellets") + 0.5) else 0
	local shove = 1 + sum("Shove")
	local speed = 1 + sum("ShotSpeed")
	local duration = 1 + sum("Duration")
	local charge = math.floor(sum("Charge") + 0.5)
	local critChance = sum("CritChance")
	local critDamage = sum("CritDamage")

	local added: { TData.TDebuffMark }? = nil
	if marks then
		for _, mark in marks do
			if not table.find(kinds, mark.Kind) then continue end
			-- One debuff a piece marks every kind with (the Queen's Fangs') is laid once on a weapon of two kinds.
			if added and table.find(added, mark.Debuff) then continue end
			added = added or table.clone(gun.Marks or {})
			table.insert(added :: { TData.TDebuffMark }, mark.Debuff)
		end
	end

	local hasArea = gun.SplashRadius ~= nil
		or gun.Chain ~= nil
		or gun.Strike ~= nil
		or gun.Stick ~= nil
		or gun.Puddle ~= nil
		or gun.Harpoon ~= nil
		or gun.Spell ~= nil
	local isPlain = main == 1
		and second == 1
		and area == 1
		and not hasArea
		and pierce == 0
		and pellets == 0
		and shove == 1
		and speed == 1
		and duration == 1
		and charge == 0
		and critChance == 0
		and critDamage == 0
		and added == nil
	if isPlain then return gun end

	local isBullet = isPlainBullet(gun)
	local blast = area * PassivesCore.CROWD_AREA
	local shaped = table.clone(gun)
	-- More pellets keep each pellet's share of the shot: the shot grows with them.
	shaped.Damage = gun.Damage * main * (gun.Pellets + pellets) / gun.Pellets
	shaped.Pellets = gun.Pellets + pellets
	shaped.PartScale = second / main
	if gun.HoleDamage then shaped.HoleDamage = gun.HoleDamage * main end
	if gun.SplashRadius then shaped.SplashRadius = gun.SplashRadius * blast end
	if isBullet then shaped.HitRadius = gun.HitRadius * area end
	if gun.Knockback then shaped.Knockback = gun.Knockback * shove end
	if gun.ProjectileSpeed then shaped.ProjectileSpeed = gun.ProjectileSpeed * speed end
	if gun.IsBeam then
		shaped.PierceKeep = math.min((gun.PierceKeep or 1) + BEAM_KEEP_PER_PIERCE * pierce, 1)
	elseif isBullet and pierce > 0 then
		shaped.Pierce = (gun.Pierce or 0) + pierce
	end
	local chain = gun.Chain
	if chain then
		local more = table.clone(chain)
		more.Jumps = chain.Jumps + pierce
		more.Radius = chain.Radius * blast
		shaped.Chain = table.freeze(more)
	end
	local strike = gun.Strike
	if strike then
		local more = table.clone(strike)
		more.Radius = strike.Radius * blast
		more.Knockback = strike.Knockback * shove
		more.Every = sooner(strike.Every, charge)
		shaped.Strike = table.freeze(more)
	end
	local stick = gun.Stick
	if stick then
		local more = table.clone(stick)
		more.Damage = stick.Damage * second
		more.Radius = stick.Radius * blast
		more.RadiusPerBolt = stick.RadiusPerBolt * blast
		more.Knockback = stick.Knockback * shove
		shaped.Stick = table.freeze(more)
	end
	-- The slam's reach grows by AreaScale (HarpoonCore.Slam); a point of Pierce carries one more body.
	local harpoon = gun.Harpoon
	if harpoon then
		local more = table.clone(harpoon)
		more.Most = harpoon.Most + pierce
		more.Speed = harpoon.Speed * speed
		shaped.Harpoon = table.freeze(more)
	end
	-- The bite and the fin grow by AreaScale and the toss by ShoveScale (SharkCore); the swim by ShotSpeed.
	local shark = gun.Shark
	if shark then
		local more = table.clone(shark)
		more.Speed = shark.Speed * speed
		shaped.Shark = table.freeze(more)
	end
	local puddle = gun.Puddle
	if puddle then
		local more = table.clone(puddle)
		more.Radius = puddle.Radius * blast
		more.Seconds = puddle.Seconds * duration
		more.Damage = puddle.Damage * main
		shaped.Puddle = table.freeze(more)
	end
	shaped.AreaScale = if hasArea then blast else area
	shaped.ShoveScale = shove
	shaped.DurationScale = duration
	shaped.ChargeShots = charge
	shaped.MoreCritChance = critChance
	shaped.MoreCritDamage = critDamage
	if added then shaped.Marks = table.freeze(added) end

	return table.freeze(shaped)
end

return table.freeze(PassivesCore)
