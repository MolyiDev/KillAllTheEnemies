-- The Potion Flask as both sides keep it (PlanWeapons.md, the Witch's tier 1 Mythic): thrown from the hand on its lob
-- (TGun.Lob, GunsCore.Lob), it breaks on the first thing it meets, splashes what is round it and leaves a puddle on the
-- floor under it (TGun.Puddle) that hurts whatever stands in it. Each throw is one of five potions (PotionOf: a bag of
-- the five shuffled by the thrower, so every side knows the same), each its own damage kind (ShotRecord) laying its own
-- debuff (POTION_MARKS) with its break and again from its puddle; every BIG_EVERY-th is the big potion, wider, harder
-- and laying more (Throw). The server deals on these numbers (WeaponService/Spells/Flask, RangeService), the clients
-- draw them (FlaskController, flaskFx) and the balance tools score them (tools/lune/crowd.luau, guns.luau), so a change
-- here moves all three. Reaches grow by the holder's Area and the big potion comes sooner by Charge
-- (PassivesCore.Shape), so each function taking `gun` takes the record as its holder has it shaped, but ShotRecord.
-- No engine object at load: the headless tools read it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local TData = require(ReplicatedStorage.Types.TData)

local FlaskCore = {}

FlaskCore.Tune = table.freeze({
	-- The flask leaves the hand this long after the throw is asked (flaskMotion's release key): its flight starts
	-- then on every side, from the head the server shoots from.
	RELEASE = 0.15,
	-- Every puddle deals on one beat, this many seconds apart, so a body standing in two takes one.
	TICK = 0.25,
	-- The floor under a break is looked for from this far over it down to this far under; off a wall, from this far
	-- back out of it. A surface this upright is no floor.
	FLOOR_LOOK_UP = 1.5,
	FLOOR_SEARCH = 24,
	WALL_STEP_OUT = 0.6,
	FLOOR_NORMAL_Y = 0.6,
	-- A body whose feet are this far above or below a puddle is on another floor: it does not stand in it, and its
	-- break does not splash it.
	RISE = 3,
	-- Every BIG_EVERY-th throw (sooner by Charge) is the big potion: its splash BIG_REACH times as wide and its break
	-- BIG_DAMAGE times as hard, its puddle BIG_PUDDLE_REACH times as wide and its ticks BIG_TICK times as hard, its flask
	-- BIG_SIZE times as big. The puddle is most of a flask's worth, so it grows least (and lies no longer).
	BIG_EVERY = 8,
	BIG_REACH = 1.5,
	BIG_DAMAGE = 2,
	BIG_PUDDLE_REACH = 1.3,
	BIG_TICK = 1.5,
	BIG_SIZE = 1.45,
	-- A puddle lays its potion's puddle marks on what stands in it every MARK_EVERY-th tick (the first on its first).
	MARK_EVERY = 2,
})

local Tune = FlaskCore.Tune
local UP = Vector3.yAxis

-- The five potions, in the order a bag is shuffled from.
export type TPotion = "Poison" | "Frost" | "Fire" | "Shock" | "Curse"
local POTIONS: { TPotion } = { "Poison", "Frost", "Fire", "Shock", "Curse" }
table.freeze(POTIONS)

-- What each potion lays (TData.TDebuffMark): `Break` on what its splash hits, `Puddle` every MARK_EVERY-th tick of its
-- puddle on what stands in it (as a blow of what those ticks dealt: TThrow.PuddleBlow), and the big potion's `Big` on
-- what its splash hits instead of `Break` (its puddle lays `Puddle`). A mark listed twice is laid twice: a poison stack
-- each.
type TPotionMarks = { Break: { TData.TDebuffMark }, Puddle: { TData.TDebuffMark }, Big: { TData.TDebuffMark } }

local function marks(list: { TData.TDebuffMark }): { TData.TDebuffMark }
	for _, mark in list do
		table.freeze(mark)
	end
	return table.freeze(list)
end

local POISON = { Debuff = "Poison" :: TData.TDebuff, Strength = 0.005, Seconds = 4 }
local POTION_MARKS: { [TPotion]: TPotionMarks } = {
	-- Eats at a share of the body's max health a second a stack, so it keeps up with the waves' health.
	Poison = table.freeze({
		Break = marks({ table.clone(POISON) }),
		Puddle = marks({ table.clone(POISON) }),
		Big = marks({ table.clone(POISON), table.clone(POISON), table.clone(POISON) }),
	}),
	-- Slows what stands in it more the longer it stands, until it is frozen through (brittle: it shatters).
	Frost = table.freeze({
		Break = marks({ { Debuff = "Chill", Strength = 0.15 } }),
		Puddle = marks({ { Debuff = "Chill", Strength = 0.04 } }),
		Big = marks({ { Debuff = "Chill", Strength = 0.6 } }),
	}),
	-- Sets it burning; the big one's fire travels through the crowd as the Flare Gun's does.
	Fire = table.freeze({
		Break = marks({ { Debuff = "Burn", Strength = 0.6 } }),
		Puddle = marks({ { Debuff = "Burn", Strength = 0.25 } }),
		Big = marks({ { Debuff = "Burn", Strength = 0.5, Catch = 2, Spread = 8 } }),
	}),
	-- Charges it until a strike branches off it.
	Shock = table.freeze({
		Break = marks({ { Debuff = "Shock", Strength = 0.08, Seconds = 2 } }),
		Puddle = marks({ { Debuff = "Shock", Strength = 0.03, Seconds = 2 } }),
		Big = marks({ { Debuff = "Shock", Strength = 0.4, Seconds = 2 } }),
	}),
	-- Every blow on it hurts more, everybody's.
	Curse = table.freeze({
		Break = marks({ { Debuff = "Curse", Strength = 2 } }),
		Puddle = marks({ { Debuff = "Curse", Strength = 1 } }),
		Big = marks({ { Debuff = "Curse", Strength = 6 } }),
	}),
}
table.freeze(POTION_MARKS)

-- Each potion's damage kind (TData.TDamageKind): what a worn piece favouring that kind adds to its throw, and the marks
-- it lays on that kind (PassivesCore.Shape). The data's own Kinds is the poison's.
local KINDS: { [TPotion]: TData.TDamageKind } = {
	Poison = "Poison",
	Frost = "Ice",
	Fire = "Fire",
	Shock = "Lightning",
	Curse = "Arcane",
}
table.freeze(KINDS)

-- Scratch for the bags PotionOf shuffles.
local bagScratch = table.create(5)
local lastScratch = table.create(5)

-- Each plain record's potion records, made once.
local potionGuns: { [TData.TGun]: { [TPotion]: TData.TGun } } = setmetatable({}, { __mode = "k" }) :: any

-- Marked's records by record and list: with the record's own marks, and alone.
local markedCache: { [TData.TGun]: { [{ TData.TDebuffMark }]: TData.TGun } } = setmetatable({}, { __mode = "k" }) :: any
local aloneCache: { [TData.TGun]: { [{ TData.TDebuffMark }]: TData.TGun } } = setmetatable({}, { __mode = "k" }) :: any

-- One throw's numbers, its holder's passives laid on: the potion, whether it is the big one, its break's damage and
-- splash reach, its puddle, what its break lays, what its puddle lays and the blow its puddle lays them as (the ticks'
-- damage since its last mark tick, so a burn or a shock built in a puddle is the puddle's, never the break's again).
export type TThrow = {
	Potion: TPotion,
	IsBig: boolean,
	Damage: number,
	Splash: number,
	Puddle: TData.TGunPuddle?,
	Marks: { TData.TDebuffMark },
	PuddleMarks: { TData.TDebuffMark },
	PuddleBlow: number,
}

-- A downward cast for the floor: what it meets and how far, as sightCast answers.
export type TFloorCast = (origin: Vector3, direction: Vector3) -> (RaycastResult?, number)

-- A 32-bit xorshift step (no engine Random: the headless tools read this).
local function xorshift(x: number): number
	x = bit32.bxor(x, bit32.lshift(x, 13))
	x = bit32.bxor(x, bit32.rshift(x, 17))
	return bit32.bxor(x, bit32.lshift(x, 5))
end

-- Bag `bag` of the thrower `seed`'s potions: the five in a shuffled order, the same on every side.
local function bagOf(seed: number, bag: number, into: { number }): { number }
	local x = bit32.bxor(seed % 4294967296, (bag * 73244475 + 0x2545F491) % 4294967296)
	if x == 0 then x = 0x9E3779B9 end
	for _ = 1, 3 do
		x = xorshift(x)
	end
	for index = 1, 5 do
		into[index] = index
	end
	for index = 5, 2, -1 do
		x = xorshift(x)
		local pick = x % index + 1
		into[index], into[pick] = into[pick], into[index]
	end
	return into
end

-- The potion of throw number `count` (1 the first since the flask was handed over, as WeaponService counts) by the
-- thrower `seed` (their character's InstanceId): each run of five throws is all five in a shuffled order, and never the
-- same potion twice running across two runs.
function FlaskCore.PotionOf(count: number, seed: number): TPotion
	local index = math.max(count, 1) - 1
	local bag, slot = index // 5, index % 5 + 1
	local order = bagOf(seed, bag, bagScratch)
	if bag > 0 and order[1] == bagOf(seed, bag - 1, lastScratch)[5] then
		order[1], order[2] = order[2], order[1]
	end
	return POTIONS[order[slot]]
end

-- Every how many throws of `gun` the big potion comes (sooner by its holder's Charge).
function FlaskCore.BigEvery(gun: TData.TGun?): number
	return PassivesCore.Every(Tune.BIG_EVERY, gun)
end

-- Whether throw number `count` is the big potion.
function FlaskCore.IsBig(count: number, gun: TData.TGun?): boolean
	return count > 0 and count % FlaskCore.BigEvery(gun) == 0
end

-- Throw number `count` of `gun` (as its holder holds it) by the thrower `seed`: its potion and its numbers.
function FlaskCore.Throw(gun: TData.TGun, count: number, seed: number): TThrow
	local potion = FlaskCore.PotionOf(count, seed)
	local isBig = FlaskCore.IsBig(count, gun)
	local potionMarks = POTION_MARKS[potion]
	local puddle = gun.Puddle
	if puddle and isBig then
		local more = table.clone(puddle)
		more.Radius = puddle.Radius * Tune.BIG_PUDDLE_REACH
		more.Damage = puddle.Damage * Tune.BIG_TICK
		puddle = more
	end
	return {
		Potion = potion,
		IsBig = isBig,
		Damage = gun.Damage * (if isBig then Tune.BIG_DAMAGE else 1),
		Splash = (gun.SplashRadius or 0) * (if isBig then Tune.BIG_REACH else 1),
		Puddle = puddle,
		Marks = if isBig then potionMarks.Big else potionMarks.Break,
		PuddleMarks = potionMarks.Puddle,
		PuddleBlow = if puddle then puddle.Damage * Tune.MARK_EVERY else 0,
	}
end

-- The record throw number `count` of `gun` (the plain data record, before its holder's passives) by the thrower `seed`
-- is shaped from: its potion's kind for a Potion Flask, `gun` itself for anything else. One record a potion, kept, so
-- the passives' caches keyed by record still hold.
function FlaskCore.ShotRecord(gun: TData.TGun, count: number, seed: number): TData.TGun
	if gun.Spell ~= "Flask" then return gun end
	local potion = FlaskCore.PotionOf(count, seed)
	local kind = KINDS[potion]
	if gun.Kinds[1] == kind then return gun end
	local byPotion = potionGuns[gun] or {}
	potionGuns[gun] = byPotion
	local found = byPotion[potion]
	if found then return found end

	local record = table.clone(gun)
	record.Kinds = table.freeze({ kind })
	local made: TData.TGun = table.freeze(record)
	byPotion[potion] = made
	return made
end

-- `gun` with `extra` marks laid on its own (a worn piece's, PassivesCore.Shape), or with `extra` alone when `isAlone`:
-- the record a break (Hit.Multiple, the range's payOut) or a puddle's mark tick (alone: a tick never lays a worn
-- piece's marks) deals through, kept per record and list so a throw makes none.
function FlaskCore.Marked(gun: TData.TGun, extra: { TData.TDebuffMark }, isAlone: boolean?): TData.TGun
	local cache = if isAlone then aloneCache else markedCache
	local byList = cache[gun] or {}
	cache[gun] = byList
	local found = byList[extra]
	if found then return found end

	local all = table.clone(extra)
	if not isAlone and gun.Marks then
		for _, mark in gun.Marks do
			all[#all + 1] = mark
		end
	end
	local record = table.clone(gun)
	record.Marks = table.freeze(all)
	local made: TData.TGun = table.freeze(record)
	byList[extra] = made
	return made
end

-- Where flask `path` (GunsCore.Lob) breaks: the floor its puddle lies on and that floor's up, or nil over nothing (a
-- throw into the sky, a break over a drop). On a floor it is where it landed; on a body or a wall, the floor under it.
function FlaskCore.Floor(path: GunsCore.TLobPath, cast: TFloorCast): (Vector3?, Vector3?)
	local surface = path.Surface
	if surface and surface.Normal.Y >= Tune.FLOOR_NORMAL_Y then return path.At, surface.Normal end

	local out = if surface then surface.Normal * Tune.WALL_STEP_OUT else Vector3.zero
	local floor = cast(path.At + out + UP * Tune.FLOOR_LOOK_UP, -UP * (Tune.FLOOR_LOOK_UP + Tune.FLOOR_SEARCH))
	if not floor or floor.Normal.Y < Tune.FLOOR_NORMAL_Y then return nil, nil end
	return floor.Position, floor.Normal
end

-- Whether `feet` stand within `radius` flat studs of `center` on its floor.
function FlaskCore.Stands(center: Vector3, radius: number, feet: Vector3): boolean
	if math.abs(feet.Y - center.Y) > Tune.RISE then return false end
	local dx, dz = feet.X - center.X, feet.Z - center.Z
	return dx * dx + dz * dz <= radius * radius
end

return FlaskCore
