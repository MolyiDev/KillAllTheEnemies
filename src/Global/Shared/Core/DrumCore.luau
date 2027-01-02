-- The Drum Sticks' rules, the same on both sides (PlanWeapons.md, The pairs): which drum of the unseen kit each shot strikes, how
-- long the next one waits, and the wave that leaves it. Seven strokes and a rest are a bar: a low drum, right then left, a tom,
-- right then left, a crash, right then left, then both sticks on the skull of the bass drum. Dealt by WeaponService's
-- Spells/Drum and the lobby's rangeDrums, drawn by DrumController. Makes no engine object at load: tools/lune loads it bare.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local SpatulaCore = require(ReplicatedStorage.GlobalShared.Core.SpatulaCore)
local TData = require(ReplicatedStorage.Types.TData)

-- A wave: how far it runs from its drum, how wide either side of the aim (degrees; 180: all round), in how long and how it slows.
-- The rest is its picture (drumFx): Wide and Tall, a swell over the floor; High and Thick, a line in the air.
export type TWaveKind = {
	Reach: number,
	Half: number,
	Seconds: number,
	Ease: number,
	Wide: number?,
	Tall: number?,
	High: number?,
	Thick: number?,
}

-- What a server keeps of a holder's strokes: how many, and when the next skull may be dealt at the soonest.
export type TStruck = { ShotCount: number, SkullDueAt: number }

local DrumCore = {}

DrumCore.Tune = table.freeze({
	-- The strokes of a bar, the last the skull, and how many intervals more the next shot then waits (the eighth beat rests).
	BEATS = 7,
	REST = 1,
	-- A stick meets its drum this long after the shot, and the wave leaves it then.
	HIT = 0.05,
	-- The drums stand this far ahead of the holder (flat studs): a wave's front is START and its run.
	START = 3.5,
	-- The blow's front runs GRACE studs ahead of the drawn one and past its edge, GRACE_DEG wider either way (GuitarCore's rule).
	GRACE = 1.5,
	GRACE_DEG = 4,
	-- A body whose feet are further than this above or below the holder's is on another floor.
	HEIGHT = 8,
	-- The skull hits this many times a stroke; a boss takes BOSS_SCALE times any of them, as a wave's blow is small for one body.
	SKULL = 3,
	BOSS_SCALE = 4.7,
	-- A survivor is shoved TGun.Knockback, this share of it at the reach; off the skull's ring SKULL_SHOVE.
	SHOVE_EDGE = 0.4,
	SKULL_SHOVE = 9,
	WAVES = table.freeze({
		Low = table.freeze({ Reach = 25, Half = 66, Seconds = 0.56, Ease = 1.9, Wide = 9, Tall = 1.7 }),
		Mid = table.freeze({ Reach = 26, Half = 54, Seconds = 0.43, Ease = 1.9, Wide = 6.6, Tall = 1.9 }),
		Air = table.freeze({ Reach = 33, Half = 88, Seconds = 0.33, Ease = 1.7, High = 3.1, Thick = 3.4 }),
		Round = table.freeze({ Reach = 34, Half = 180, Seconds = 0.52, Ease = 2.2, Wide = 11, Tall = 5 }),
	} :: { [string]: TWaveKind }),
	-- Which of them each beat's drum lets go.
	OF_BEAT = table.freeze({ "Low", "Low", "Mid", "Mid", "Air", "Air", "Round" }),
})
local Tune = DrumCore.Tune

local COS_HALF: { number } = table.create(Tune.BEATS)
for beat, name in Tune.OF_BEAT do
	COS_HALF[beat] = math.cos(math.rad(math.min(Tune.WAVES[name].Half + Tune.GRACE_DEG, 180)))
end

function DrumCore.Wave(beat: number): TWaveKind
	return Tune.WAVES[Tune.OF_BEAT[beat]]
end

-- The strokes of a bar for `gun`'s holder: a passive that brings the big move sooner leaves the first ones out.
function DrumCore.Every(gun: TData.TGun?): number
	return PassivesCore.Every(Tune.BEATS, gun)
end

-- The beat shot number `count` (1 the first since the sticks were handed over) strikes, the bar's first beat for this holder, and
-- which bar of the two it is (1 or 2: the second answers the first).
function DrumCore.BeatOf(count: number, gun: TData.TGun?): (number, number, number)
	local every = DrumCore.Every(gun)
	local first = Tune.BEATS - every + 1
	return first + (count - 1) % every, first, (count - 1) // every % 2 + 1
end

-- How many of its FireIntervals `gun` waits after shot number `count`: one, and the rest after the skull. Any other gun: one.
function DrumCore.Waits(count: number, gun: TData.TGun): number
	if gun.Spell ~= "Drum" then return 1 end
	return if DrumCore.BeatOf(count, gun) == Tune.BEATS then 1 + Tune.REST else 1
end

-- Seconds from one skull to the next with `interval` between two shots.
function DrumCore.BarSeconds(interval: number, gun: TData.TGun?): number
	return (DrumCore.Every(gun) + Tune.REST) * interval
end

-- The number WeaponService goes by for shot number `count`, which its client says is the skull or is not (`isSkull`). A shot too soon
-- after the last one is passed over, so after a lag the server's count is behind what the player strikes, and would stay so: the skull
-- sets it right, once it is due (`isDue`: a whole bar's time since the last one), so saying it more often gives nothing. A due skull is
-- never passed over itself. One the client does not strike is not dealt.
function DrumCore.Settle(count: number, isSkull: boolean, isDue: boolean, gun: TData.TGun?): number
	local beat = DrumCore.BeatOf(count, gun)
	if beat == Tune.BEATS then return if isSkull then count else count + 1 end
	return if isSkull and isDue then count + Tune.BEATS - beat else count
end

-- Whether a stroke said to be the skull (`isSkull`) is one whose bar has gone by since the last: it is let through however close the
-- stroke before it came in.
function DrumCore.IsSkullDue(entry: TStruck, gun: TData.TGun, isSkull: boolean, now: number): boolean
	return gun.Spell == "Drum" and isSkull and now >= entry.SkullDueAt
end

-- A stroke the server takes at `now`, `interval` seconds between two and `slack` the share of its time it has to wait: `entry` is set
-- right (Settle) and knows when its next skull is due. The seconds to the next stroke.
function DrumCore.Take(
	entry: TStruck,
	gun: TData.TGun,
	isSkull: boolean,
	now: number,
	interval: number,
	slack: number
): number
	entry.ShotCount = DrumCore.Settle(entry.ShotCount, isSkull, now >= entry.SkullDueAt, gun)
	local waits = DrumCore.Waits(entry.ShotCount, gun)
	if waits > 1 then entry.SkullDueAt = now + DrumCore.BarSeconds(interval, gun) * slack end
	return interval * waits
end

-- How far from its drum `beat`'s drawn wave is, `age` seconds after the shot.
function DrumCore.Run(beat: number, age: number, gun: TData.TGun?): number
	local kind = DrumCore.Wave(beat)
	local u = math.clamp((age - Tune.HIT) / kind.Seconds, 0, 1)
	return kind.Reach * PassivesCore.Area(gun) * (1 - (1 - u) ^ kind.Ease)
end

-- How far from the holder's feet `beat`'s blow reaches `age` seconds after the shot (0 before the stick lands).
function DrumCore.HitFront(beat: number, age: number, gun: TData.TGun?): number
	if age < Tune.HIT then return 0 end
	return Tune.START + DrumCore.Run(beat, age, gun) + Tune.GRACE
end

function DrumCore.IsOut(beat: number, age: number): boolean
	return age >= Tune.HIT + DrumCore.Wave(beat).Seconds
end

-- The furthest any wave of `gun` reaches from its holder.
function DrumCore.Reach(gun: TData.TGun?): number
	return Tune.START + Tune.WAVES.Round.Reach * PassivesCore.Area(gun)
end

function DrumCore.Way(origin: Vector3, aimPoint: Vector3, fallback: Vector3): Vector3
	return SpatulaCore.Away(origin, aimPoint, fallback)
end

-- Whether a body `bodyRadius` wide with its feet (dx, dz) flat studs from the holder is within `front` in `beat`'s wave, along the
-- flat unit (wayX, wayZ).
function DrumCore.InWave(
	beat: number,
	dx: number,
	dz: number,
	bodyRadius: number,
	wayX: number,
	wayZ: number,
	front: number
): boolean
	if beat == Tune.BEATS then return dx * dx + dz * dz <= (front + bodyRadius) ^ 2 end
	return SpatulaCore.InSector(dx, dz, bodyRadius, wayX, wayZ, front, COS_HALF[beat])
end

-- What `beat` deals of a stroke's damage.
function DrumCore.Share(beat: number): number
	return if beat == Tune.BEATS then Tune.SKULL else 1
end

-- How hard a survivor `distance` flat studs off is shoved by `beat` of `gun`.
function DrumCore.Shove(beat: number, distance: number, gun: TData.TGun): number
	if beat == Tune.BEATS then return Tune.SKULL_SHOVE * PassivesCore.Shove(gun) end
	local u = math.clamp(distance / DrumCore.Reach(gun), 0, 1)
	return (gun.Knockback or 0) * (1 - (1 - Tune.SHOVE_EDGE) * u)
end

return DrumCore
