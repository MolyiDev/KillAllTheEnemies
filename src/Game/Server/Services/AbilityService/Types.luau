-- What AbilityService hands an ability kind (Kinds/), and what a kind answers to. A kind is the code behind one
-- TAbilityKind: any class, or a mode dealing abilities at random, plays it from its data alone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local TData = require(ReplicatedStorage.Types.TData)

export type TCaster = {
	Player: Player,
	CharacterEntity: jecs.Entity<any>,
	-- The character's id on the wire.
	InstanceId: number,
	Root: BasePart,
}

export type TKind = {
	-- A cast already allowed and paid for. `aimPoint` is the client's: clamp it to the ability's reach.
	Cast: (caster: TCaster, ability: TData.TAbility, aimPoint: Vector3) -> (),
	-- Each frame the match runs: the game clock, and the game and real seconds since the last step.
	Step: ((now: number, dt: number, realDt: number) -> ())?,
	-- `player`'s last cast of it is still out: it cannot be cast again yet, and as an ultimate its meter does not fill.
	IsOut: ((player: Player) -> boolean)?,
	-- A new run: everything still out goes, harming nothing.
	Clear: (() -> ())?,
	-- `player` left: whatever of theirs is out goes, harming nothing.
	PlayerLeft: ((player: Player) -> ())?,
}

return nil
