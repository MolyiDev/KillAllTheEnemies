-- The Electric Guitar as every side keeps it (PlanWeapons.md, the tier 3 Mythic): every strum sends a wave of sound
-- in a cone down the aim from the holder's feet. Its front leaves STRUM_RELEASE after the strum (the pick crossing the
-- strings) and runs out at WAVE_SPEED to its reach: each body it passes on the holder's floor, in sight of the head,
-- takes the strum's Damage as the front reaches it and is shoved back off the holder (TGun.Knockback, less at the
-- reach). Every PYRO_EVERY-th strum is also the pyro: an arc of fire rolls out over the same cone behind the wave,
-- slower, jets of fire bursting up from the floor along it row by row, and each body it reaches takes FIRE_SCALE times
-- the strum and is thrown back. The server deals on these numbers (WeaponService/Spells/Strum, RangeService), the
-- clients draw them (GuitarController, guitarFx) and the balance tools score them (tools/lune/crowd.luau), so a change
-- here moves all three. No engine object at load: the headless tools read it. The cone's reach and the pyro's count
-- follow the holder's passives (PassivesCore: Area, Charge), so each function taking `gun` takes the record as the
-- holder has it shaped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local SpatulaCore = require(ReplicatedStorage.GlobalShared.Core.SpatulaCore)
local TData = require(ReplicatedStorage.Types.TData)

local GuitarCore = {}

GuitarCore.Tune = table.freeze({
	-- The wave leaves this long after the strum is asked: the pick crosses the strings then (guitarMotion's strum).
	STRUM_RELEASE = 0.07,
	-- Studs a second the front runs out: the cone is filled in about a third of a second, a wave the eye follows.
	WAVE_SPEED = 90,
	-- The cone: REACH flat studs from the holder, HALF_ANGLE_DEG either side of the aim.
	REACH = 28,
	HALF_ANGLE_DEG = 40,
	-- The blow's front runs GRACE studs ahead of the drawn wave and reaches GRACE past its edge (BoomboxCore's rule:
	-- a body the player sees the wave touch is always hit), and the cone is GRACE_DEG wider either way than drawn.
	GRACE = 1.5,
	GRACE_DEG = 4,
	-- A body whose feet are further than this above or below the holder's is on another floor: the wave passes it by.
	HEIGHT = 8,
	-- A survivor at the reach is shoved this share of one at the holder's feet.
	SHOVE_EDGE = 0.4,
	-- A boss takes this many times the strum: the cone hits every body in it, so its blow is small, and one body alone
	-- would get only that (Balance.md section 3).
	BOSS_SCALE = 2.2,
	-- Every PYRO_EVERY-th strum (the count since the gun was handed over, as WeaponService counts) is the pyro.
	PYRO_EVERY = 8,
	-- The pyro's arc of fire: it leaves FIRE_START after the strum and rolls out over the cone at FIRE_SPEED, behind the
	-- wave and slow enough to watch; each body it reaches (as the wave's, GRACE ahead) takes FIRE_SCALE times the strum
	-- and is thrown FIRE_SHOVE studs back off the holder.
	FIRE_START = 0.1,
	FIRE_SPEED = 40,
	FIRE_SCALE = 5,
	FIRE_SHOVE = 9,
	-- Its jets burst up as it passes, in rows across the cone: the first JET_FIRST flat studs out, each JET_STEP further
	-- to the reach, about JET_SPACING studs apart along a row, every other row's set half a gap across, each moved up to
	-- JET_JITTER studs along its row so no two rows line up. The jets are its picture: the arc deals.
	JET_FIRST = 4.5,
	JET_STEP = 4.6,
	JET_SPACING = 5,
	JET_JITTER = 0.9,
	-- Where a jet's floor is looked for: a cast from this far over the line's own height, this far down.
	JET_PROBE_UP = 5,
	JET_PROBE_DOWN = 14,
	-- The wall a jet stops short of is looked for this high over the holder's feet, and a jet this close before it is
	-- not drawn.
	WALL_HEIGHT = 2.5,
	WALL_GAP = 1.2,
})
local Tune = GuitarCore.Tune

local COS_HALF = math.cos(math.rad(Tune.HALF_ANGLE_DEG + Tune.GRACE_DEG))

-- A downward or sideways cast for the arena: what it meets and how far, as sightCast answers.
export type TCast = (origin: Vector3, direction: Vector3) -> (any, number)

-- One of the pyro's jets: the floor it bursts from, seconds after the strum it bursts (the arc reaching it), its row
-- (1 the nearest) and whether it leads its row (the middle one, which carries the row's light and shake).
export type TJet = { At: Vector3, Time: number, Row: number, IsLead: boolean }

-- Whether strum number `count` (1 the first since the gun was handed over) of `gun` is the pyro.
function GuitarCore.IsPyro(count: number, gun: TData.TGun?): boolean
	return count % PassivesCore.Every(Tune.PYRO_EVERY, gun) == 0
end

-- How many of the pyro's charge cells are lit after strum `count` of `gun`: 0 just after a pyro, PYRO_EVERY - 1 (every
-- inlay) when the next strum is the pyro, whatever the holder's Charge brings it down to.
function GuitarCore.Charge(count: number, gun: TData.TGun?): number
	local every = PassivesCore.Every(Tune.PYRO_EVERY, gun)
	return math.round((count % every) * (Tune.PYRO_EVERY - 1) / (every - 1))
end

-- The cone's reach (REACH) for `gun` as its holder has it.
function GuitarCore.Reach(gun: TData.TGun?): number
	return Tune.REACH * PassivesCore.Area(gun)
end

-- The cone's reach and the cosine of its half angle as dealt (the drawn one is Reach and HALF_ANGLE_DEG).
function GuitarCore.Cone(gun: TData.TGun?): (number, number)
	return GuitarCore.Reach(gun), COS_HALF
end

-- The flat unit way a strum from `origin` at `aimPoint` goes; `fallback` (the body's look) when it aims straight down.
function GuitarCore.Way(origin: Vector3, aimPoint: Vector3, fallback: Vector3): Vector3
	return SpatulaCore.Away(origin, aimPoint, fallback)
end

-- Whether a body `bodyRadius` wide with its feet (dx, dz) flat studs from the holder is in the cone along the flat
-- unit (wayX, wayZ), within `reach`.
function GuitarCore.InCone(
	dx: number,
	dz: number,
	bodyRadius: number,
	wayX: number,
	wayZ: number,
	reach: number
): boolean
	return SpatulaCore.InSector(dx, dz, bodyRadius, wayX, wayZ, reach, COS_HALF)
end

-- Seconds from the strum to its front reaching `distance` studs out.
function GuitarCore.Seconds(distance: number): number
	return Tune.STRUM_RELEASE + distance / Tune.WAVE_SPEED
end

-- How far out the drawn front is `age` seconds after the strum (0 before it leaves).
function GuitarCore.Front(age: number): number
	return math.max(0, age - Tune.STRUM_RELEASE) * Tune.WAVE_SPEED
end

-- How far out the blow's front is `age` seconds after a strum of `gun`: GRACE ahead of the drawn front once it leaves,
-- out to GRACE past the reach.
function GuitarCore.HitFront(age: number, gun: TData.TGun?): number
	if age < Tune.STRUM_RELEASE then return 0 end
	return math.min(GuitarCore.Front(age) + Tune.GRACE, GuitarCore.Reach(gun) + Tune.GRACE)
end

-- How hard a survivor `distance` flat studs from the holder is shoved, of a strum of `gun` shoving `knockback` at its
-- feet.
function GuitarCore.Shove(knockback: number, distance: number, gun: TData.TGun?): number
	return knockback * (1 - (1 - Tune.SHOVE_EDGE) * math.clamp(distance / GuitarCore.Reach(gun), 0, 1))
end

-- Seconds from the strum to the arc of fire reaching `distance` studs out.
function GuitarCore.FireSeconds(distance: number): number
	return Tune.FIRE_START + distance / Tune.FIRE_SPEED
end

-- How far out the drawn arc of fire is `age` seconds after the strum (0 before it leaves).
function GuitarCore.FireFront(age: number): number
	return math.max(0, age - Tune.FIRE_START) * Tune.FIRE_SPEED
end

-- How far out the fire's blow is `age` seconds after a strum of `gun`: GRACE ahead of the drawn arc once it leaves,
-- out to GRACE past the reach.
function GuitarCore.FireHitFront(age: number, gun: TData.TGun?): number
	if age < Tune.FIRE_START then return 0 end
	return math.min(GuitarCore.FireFront(age) + Tune.GRACE, GuitarCore.Reach(gun) + Tune.GRACE)
end

-- The pyro's jets of a strum of `gun` from feet `feet` along the flat unit `way`, row by row across the cone out to its
-- reach, each on the floor under its place (`cast` finds the arena, sightCast's way): one past a wall from the feet is
-- left out, and one over nothing too. Every client traces the same rows from the same feet and way.
function GuitarCore.Jets(feet: Vector3, way: Vector3, cast: TCast, gun: TData.TGun?): { TJet }
	local jets = {}
	local eye = feet + Vector3.yAxis * Tune.WALL_HEIGHT
	local yaw = math.atan2(way.X, way.Z)
	local half = math.rad(Tune.HALF_ANGLE_DEG)
	local count = 0
	local row = 0
	local along = Tune.JET_FIRST
	local reach = GuitarCore.Reach(gun)
	while along <= reach do
		row += 1
		local inRow = math.max(2, math.floor(2 * half * along / Tune.JET_SPACING) + 1)
		local gap = 2 / inRow
		local shift = if row % 2 == 0 then 0.25 else -0.25
		local lead = math.ceil(inRow / 2)
		for index = 1, inRow do
			local hash = math.sin(row * 12.9898 + index * 78.233) * 43758.5453
			local jitter = ((hash - math.floor(hash)) * 2 - 1) * Tune.JET_JITTER / (half * along)
			local share = math.clamp(-1 + gap * (index - 0.5 + shift) + jitter, -1, 1)
			local angle = yaw + share * half
			local out = Vector3.new(math.sin(angle), 0, math.cos(angle))
			local wall, wallDistance = cast(eye, out * (along + Tune.WALL_GAP))
			if wall and wallDistance < along + Tune.WALL_GAP then continue end
			local over = feet + out * along + Vector3.yAxis * Tune.JET_PROBE_UP
			local floor, down = cast(over, Vector3.yAxis * -Tune.JET_PROBE_DOWN)
			if not floor then continue end
			count += 1
			jets[count] = {
				At = over - Vector3.yAxis * down,
				Time = GuitarCore.FireSeconds(along),
				Row = row,
				IsLead = index == lead,
			}
		end
		along += Tune.JET_STEP
	end

	return jets
end

return GuitarCore
