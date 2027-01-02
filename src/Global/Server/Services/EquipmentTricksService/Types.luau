-- What EquipmentTricksService hands a trick (Tricks/), what a trick answers to, and the field a place plays them on.
-- A trick is the code behind one TEquipmentTrick: any piece naming it plays it from its data alone (its numbers are
-- TricksCore's), in a match or in the lobby's shooting range alike.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local TData = require(ReplicatedStorage.Types.TData)

-- A character wearing at least one piece with a trick, while it stands where tricks play.
export type TWearer = {
	Player: Player,
	CharacterEntity: jecs.Entity<any>,
	-- The character's id on the wire.
	InstanceId: number,
	Root: BasePart,
	Tricks: { TData.TEquipmentTrick },
}

-- Where the tricks play, the place's own (EquipmentTricksService.SetField): the match's arena (its enemies, the game
-- clock), or the lobby's shooting range (its dummies and zombie, real time). Until one is set, nothing plays.
export type TField = {
	-- The clock tricks recharge on, and whether it is stopped.
	Clock: () -> number,
	IsPaused: () -> boolean,
	-- `player`'s character while tricks play for it (standing, and where they play): its entity, root and id.
	Standing: (player: Player) -> (jecs.Entity<any>?, BasePart?, number?),
	-- Whether the standing character can act now (not picking a card).
	CanAct: (player: Player) -> boolean,
	-- What the gun `player` holds deals a second, as they hold it; 0 with none. A trick's blow is so many seconds of it
	-- (never of one shot: a rocket is twenty of a minigun's).
	GunDamage: (player: Player) -> number,
	-- Everything within `radius` (the grace already in) of `center` on its floor takes `damage` from the wearer, and
	-- what is left standing is shoved `shove` studs straight away from `center`.
	Strike: (wearer: TWearer, center: Vector3, radius: number, damage: number, shove: number) -> (),
	-- A ray for sight on this field (sightCast's, with the place's floor).
	Sight: (origin: Vector3, direction: Vector3) -> RaycastResult?,
	-- The standing body whose near side is nearest `center` within `radius` across its floor (the field's own handle
	-- for it), where its feet are, and its shape (EnemiesCore.AimShape: chest height, height, half width); nil when
	-- none. The bodies in `except` are passed over.
	Nearest: (center: Vector3, radius: number, except: { [any]: any }?) -> (any, Vector3?, vector?),
	-- Where the body `target` (Nearest's handle) has its feet while it stands, and its id on the wire.
	FeetOf: (target: any) -> Vector3?,
	IdOf: (target: any) -> number,
	-- Every standing body whose near side is within `reach` of the way from `from` to `to` across its floor, and not in
	-- `struck` yet, takes `damage` from the wearer as one blow and goes in `struck`.
	StrikeAlong: (
		wearer: TWearer,
		from: Vector3,
		to: Vector3,
		reach: number,
		damage: number,
		struck: { [any]: any }
	) -> (),
	-- The body `target` (Nearest's handle) takes `damage` from the wearer as one blow, and `mark` on it when given.
	StrikeOne: (wearer: TWearer, target: any, damage: number, mark: TData.TDebuffMark?) -> (),
	-- Everything within `radius` of `center` on its floor walks at `share` of its speed for `seconds` (never a boss).
	Slow: (center: Vector3, radius: number, share: number, seconds: number) -> (),
	-- How many standing bodies are within `radius` of `center` across its floor, and the middle of them (nil for none).
	Crowd: (center: Vector3, radius: number) -> (number, Vector3?),
	-- `player`'s health and its most.
	HealthOf: (player: Player) -> (number, number),
	-- `player` is paid the Gold of `kills` ordinary kills, its coins thrown out of `at`. Nothing where no Gold is made.
	Pay: (player: Player, kills: number, at: Vector3) -> (),
	-- `player`'s body gets `amount` health back.
	Heal: (player: Player, amount: number) -> (),
	-- `player`'s blows deal `share` more for as long as it is set (0 takes it off): a trick's stack of damage.
	Boost: (player: Player, share: number) -> (),
	-- `player` attacks `share` faster for as long as it is set (0 takes it off).
	Rate: (player: Player, share: number) -> (),
	-- Every standing body whose middle is within `radius` (the grace already in) of `center` on its floor and not in `struck`
	-- yet is shoved straight away from it, `shoveOf(its distance)` studs over its Mass, tossed up at `hop` studs a second over
	-- its Mass, and goes in `struck` (never a boss).
	Wave: (
		wearer: TWearer,
		center: Vector3,
		radius: number,
		shoveOf: (away: number) -> number,
		hop: number,
		struck: { [any]: any }
	) -> (),
	-- The body `target` (Nearest's handle), if it still stands, is shoved `shove` studs along `away` and hopped up at `hop` studs a second,
	-- both over its Mass (never a boss).
	Jolt: (target: any, away: Vector3, shove: number, hop: number) -> (),
}

export type TTrick = {
	-- The wearer starts wearing it (a body standing up, coming where tricks play, or the piece put on).
	Begin: (wearer: TWearer, now: number) -> (),
	-- The wearer no longer has it on (downed, gone, out of the range, or the piece taken off).
	End: (wearer: TWearer) -> (),
	-- Each frame the field runs, on its clock.
	Step: ((wearer: TWearer, now: number) -> ())?,
	-- A blow landing on the wearer, before their armour: what is left of it (0: taken whole). `from` is where it came
	-- from, if anywhere.
	Guard: ((wearer: TWearer, amount: number, from: Vector3?, now: number) -> number)?,
	-- A blow landed and the wearer stands, on `share` of their health.
	Hurt: ((wearer: TWearer, share: number, now: number) -> ())?,
	-- A body went down with its feet at `at`, `isOwn` when the wearer's blow put it down. Called from inside the blow:
	-- only noted here, and anything it sets off dealt in Step (a blow dealt now would land inside the one landing).
	Killed: ((wearer: TWearer, at: Vector3, isOwn: boolean, now: number) -> ())?,
	-- A body that went down with its feet at `at` paid the wearer Gold (`isJackpot`: a jackpot). Called from inside the blow as Killed is.
	Paid: ((wearer: TWearer, at: Vector3, isJackpot: boolean) -> ())?,
}

return nil
