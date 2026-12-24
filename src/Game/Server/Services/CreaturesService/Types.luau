-- The contract every creature with moves of its own answers on the server (Kinds/*, picked by init.luau from its KINDS
-- table by enemy id). A kind owns what it keeps of its bodies; init.luau owns the lifecycles, the frame step and who is
-- told what. A kind steps only the bodies it keeps, never the crowd. What it shows, its twin in CreaturesController draws.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

export type TCreatureKind = {
	-- A body of its came on: its place, health and wave's scale are set, nobody has been told of it yet, so a state given
	-- here (EnemiesService.SetState) goes with it.
	Spawned: ((entity: any, enemyData: TData.TEnemy) -> ())?,
	-- Whether body `entity` may start its own move (its attack `index`, of Kind "Own") on target `targetId` (over 0 a
	-- character's id or a lure's, under 0 minus a barricade's) now, its Range and MinRange already met. Unset: always.
	MayStart: ((entity: any, index: number, attack: TData.TEnemyAttack, targetId: number) -> boolean)?,
	-- It began: the body is held for the attack's Delay, then walks again through its Cooldown. Warning of it
	-- (EnemyAttacksService.Telegraph), landing it and holding the body longer (EnemyMovementService.Lock) are the kind's.
	-- `center` is where it was aimed: its target's spot with AtTarget, its own feet without.
	Started: ((entity: any, index: number, attack: TData.TEnemyAttack, center: vector, targetId: number) -> ())?,
	-- A blow landed for `landed` and left it standing.
	Hurt: ((entity: any, inflictorEntity: any?, landed: number) -> ())?,
	-- A blow would kill it: true keeps it standing at 1 health (a mine it sets off). Called in the middle of a volley:
	-- note it and act on it in Step, never deal a blow from here.
	Dying: ((entity: any, inflictorEntity: any?) -> boolean)?,
	-- Its row is about to go: `isKilled` when a blow put it down.
	Removing: ((entity: any, isKilled: boolean) -> ())?,
	-- Once a frame while the match runs and enemies move: the enemy clock (TimeCore.EnemyClock) and its dt.
	Step: ((now: number, dt: number) -> ())?,
}

return nil
