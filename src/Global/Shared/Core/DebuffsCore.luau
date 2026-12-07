-- The debuffs' numbers, the same on both sides (TData.TDebuff says what each does): how long each lasts when its mark
-- names no time, their caps, the shock's strike and the chill's shatter, each one's number on the wire and its tint.
-- DebuffsService deals them; DebuffsController tints the bodies. The lobby range's dummies take every one of them too
-- (RangeService; RangeController tints them).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

local DebuffsCore = {}

DebuffsCore.Tune = table.freeze({
	-- Seconds between two ticks of a burn or a poison, on the enemy clock.
	TICK = 0.25,
	BURN_SECONDS = 3,
	POISON_SECONDS = 6,
	POISON_MAX_STACKS = 10,
	-- A boss's health is a crowd's: its poison takes this share of what a stack takes a body.
	POISON_BOSS_SHARE = 0.1,
	-- A chill lasts this long with no hit to keep it up, and walks a body at this share of its speed just before it is
	-- chilled through.
	CHILL_SECONDS = 3,
	CHILL_SLOW_AT_FULL = 0.5,
	-- Chilled through: what every blow on it is multiplied by, for how long, and how long after before it can be
	-- chilled again (so nothing keeps one body brittle for good).
	BRITTLE_SCALE = 1.25,
	BRITTLE_SECONDS = 2,
	CHILL_RESPITE = 2,
	-- A body killed while chilled through shatters: the bodies within this many studs take this share of its max
	-- health, the nearest SHATTER_MOST of them.
	SHATTER_RADIUS = 8,
	SHATTER_SHARE = 0.5,
	SHATTER_MOST = 6,
	-- A shock's build lasts this long with no hit to keep it up. Full, it strikes the SHOCK_MOST nearest bodies within
	-- SHOCK_RADIUS, each for SHOCK_SHARE of every blow that built it.
	SHOCK_SECONDS = 4,
	SHOCK_RADIUS = 10,
	SHOCK_MOST = 4,
	SHOCK_SHARE = 1,
	CURSE_SECONDS = 4,
	CURSE_PER_STACK = 0.05,
	CURSE_MAX_STACKS = 10,
})

-- Each debuff's number on the wire (Enemies.Debuffed, DebuffBurst): never reused.
DebuffsCore.IDS = table.freeze({
	Burn = 1,
	Poison = 2,
	Chill = 3,
	Shock = 4,
	Curse = 5,
	Execute = 6,
} :: { [TData.TDebuff]: number })

DebuffsCore.NAMES = {} :: { [number]: TData.TDebuff }
for name, id in DebuffsCore.IDS do
	DebuffsCore.NAMES[id] = name
end
table.freeze(DebuffsCore.NAMES)

-- The tint a debuffed body's own Highlight takes (no new Highlight: EnemiesCore.MAX_ALIVE), and the fill it rests at.
-- Several at once show the first in this order.
DebuffsCore.TINTS = table.freeze({
	{ Debuff = "Chill", Color = Color3.fromRGB(150, 215, 255) },
	{ Debuff = "Burn", Color = Color3.fromRGB(255, 120, 40) },
	{ Debuff = "Poison", Color = Color3.fromRGB(120, 230, 60) },
	{ Debuff = "Shock", Color = Color3.fromRGB(180, 140, 255) },
	{ Debuff = "Curse", Color = Color3.fromRGB(150, 40, 170) },
} :: { { Debuff: TData.TDebuff, Color: Color3 } })
DebuffsCore.TINT_TRANSPARENCY = 0.7

-- How long `mark` lasts once laid, its own time or its debuff's.
function DebuffsCore.Seconds(mark: TData.TDebuffMark): number
	if mark.Seconds then return mark.Seconds end
	local debuff = mark.Debuff
	local Tune = DebuffsCore.Tune
	return if debuff == "Burn"
		then Tune.BURN_SECONDS
		elseif debuff == "Poison" then Tune.POISON_SECONDS
		elseif debuff == "Chill" then Tune.CHILL_SECONDS
		elseif debuff == "Shock" then Tune.SHOCK_SECONDS
		elseif debuff == "Curse" then Tune.CURSE_SECONDS
		else 0
end

-- What every blow on a body with `curseStacks` and, chilled through, `isBrittle` is multiplied by.
function DebuffsCore.Vulnerable(curseStacks: number, isBrittle: boolean): number
	local Tune = DebuffsCore.Tune
	local curse = 1 + Tune.CURSE_PER_STACK * math.min(curseStacks, Tune.CURSE_MAX_STACKS)
	return curse * (if isBrittle then Tune.BRITTLE_SCALE else 1)
end

-- The share of its speed a body chilled `build` of the way through walks at.
function DebuffsCore.ChillSlow(build: number): number
	return 1 - (1 - DebuffsCore.Tune.CHILL_SLOW_AT_FULL) * math.clamp(build, 0, 1)
end

return table.freeze(DebuffsCore)
