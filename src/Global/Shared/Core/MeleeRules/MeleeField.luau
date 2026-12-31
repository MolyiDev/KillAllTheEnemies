-- What a special melee weapon's rule (MeleeRules/<ModelName>) is dealt on: the match, the lobby's range, the balance tools
-- and the films each hand it a field of their own bodies, so what a weapon does is written once and is the same in all four.
-- A rule is plain Luau with no engine object at load (the headless tools read it). It says who is hit, when and how hard;
-- the field says who stands where, takes the blows and tells the clients.
--
-- A rule module:
--   Pick(gun, count, isAsked) -> kind     which of its swings shot number `count` is. Pure: every side works out the same.
--   Reach(gun) -> studs                   how near a body must be for a swing to be worth throwing (auto-fire, the tools).
--   Wait(gun) -> seconds?                 (optional) the least between two shots whatever quickens it (one yo-yo out at a time).
--   Asks(gun, told) -> boolean            (optional) whether its holder's next shot asks for its big move, from the last
--                                         number the rule told (a full blade). The field hands it back as `isAsked`.
--   New(gun) -> self                      one a holder, for as long as they hold it.
--   Cast(self, field, gun, cast)          a shot the server has taken.
--   Step(self, field, gun)                every frame while it is held or anything of it is still on its way.
-- `gun` is the record as its holder has it (PassivesCore.Shape): reaches grow with PassivesCore.Area(gun), shoves with Shove.
local MeleeField = {}

-- A body as the field sees it now. Good until the next Near: keep the Id, never the table.
export type TSeen = {
	Id: any,
	Feet: Vector3,
	Chest: Vector3,
	Radius: number,
	Health: number,
	MaxHealth: number,
	IsBoss: boolean,
}

export type TCast = {
	-- Since the weapon was handed over, 1 the first.
	Count: number,
	Kind: string,
	-- Where the crosshair is.
	Aim: Vector3,
	IsAsked: boolean,
}

export type TField = {
	-- The match's seconds (slowed with it).
	Now: number,
	Dt: number,
	-- The holder now: their feet, the flat way they face, and how fast they walk (flat studs a second).
	Feet: Vector3,
	Way: Vector3,
	Speed: number,
	-- Every living body whose edge is within `radius` of `at` over the floor, on the same storey, none through a wall from
	-- the holder's head unless `isThrough`. The list is the field's own scratch.
	Near: (at: Vector3, radius: number, isThrough: boolean?) -> { TSeen },
	-- One body by its Id, or nil once it is dead or gone.
	Find: (id: any) -> TSeen?,
	-- Each of `ids` takes `damage` (already gun.Damage times your share; a crit is rolled by the field for each call).
	-- `died`, when given, is filled with what each one killed looked like just before (Id, Feet, Chest, Radius, MaxHealth).
	Deal: (ids: { any }, damage: number, died: { TSeen }?) -> (),
	-- Moved `studs` along `way` (a light body more than a heavy one, a boss never). A shove, a gather: never a hold.
	Push: (id: any, way: Vector3, studs: number) -> (),
	-- Bounced up off its feet at `speed` studs a second.
	Hop: (id: any, speed: number) -> (),
	-- Said to every client's effects (`Fx.Told(code, value, spot)`), the holder's own too, at most a few a second.
	Tell: (code: number, value: number, spot: Vector3?) -> (),
}

-- ================================================================ Shapes (flat, from `feet` along the unit `way`)

-- How far ahead and how far to the left of `way` a point is.
function MeleeField.Split(feet: Vector3, way: Vector3, at: Vector3): (number, number)
	local dx, dz = at.X - feet.X, at.Z - feet.Z
	return dx * way.X + dz * way.Z, dx * way.Z - dz * way.X
end

-- Whether a body `radius` wide at `at` is in the sector `halfDegrees` either side of `way`, `reach` studs out.
function MeleeField.InSector(
	feet: Vector3,
	way: Vector3,
	at: Vector3,
	radius: number,
	reach: number,
	halfDegrees: number
)
	local ahead, across = MeleeField.Split(feet, way, at)
	local distance = math.sqrt(ahead * ahead + across * across)
	if distance > reach + radius then return false end
	if distance <= radius or halfDegrees >= 180 then return true end
	return math.abs(math.atan2(across, ahead)) <= math.rad(halfDegrees) + math.asin(math.min(radius / distance, 1))
end

-- Whether it is in the lane from `near` to `far` studs ahead and `half` studs either side.
function MeleeField.InLane(
	feet: Vector3,
	way: Vector3,
	at: Vector3,
	radius: number,
	near: number,
	far: number,
	half: number
)
	local ahead, across = MeleeField.Split(feet, way, at)
	return ahead >= near - radius and ahead <= far + radius and math.abs(across) <= half + radius
end

-- The flat unit way from `from` to `to`; `fallback` when they stand on each other.
function MeleeField.Toward(from: Vector3, to: Vector3, fallback: Vector3): Vector3
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	return if flat.Magnitude > 0.05 then flat.Unit else fallback
end

return table.freeze(MeleeField)
