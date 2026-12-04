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
	-- The set its pieces make whole (EquipmentCore.WholeSet), nil for none.
	SetName: string?,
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
	-- What one shot of the gun `player` holds deals, as they hold it; 0 with none.
	ShotDamage: (player: Player) -> number,
	-- Everything within `radius` (the grace already in) of `center` on its floor takes `damage` from the wearer, and
	-- what is left standing is shoved `shove` studs straight away from `center`.
	Strike: (wearer: TWearer, center: Vector3, radius: number, damage: number, shove: number) -> (),
	-- A ray for sight on this field (sightCast's, with the place's floor).
	Sight: (origin: Vector3, direction: Vector3) -> RaycastResult?,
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
}

return nil
