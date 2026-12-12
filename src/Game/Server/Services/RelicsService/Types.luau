-- The contract a relic's kind answers (Kinds/*, one module a TData.TRelicKind): every hook optional, each handed the
-- holder, the relic and its copies as they count now (a Blood Moon's extra one included). init.luau calls a hook only
-- for players holding a relic of that kind, so a hook nobody holds costs nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local TData = require(ReplicatedStorage.Types.TData)

type TEntity = jecs.Entity<any>
type TRelic = TData.TRelic

export type TKind = {
	-- `player`'s copies of `relic` are `copies` now (0: it is gone, the run reset or the player left).
	Changed: ((player: Player, relic: TRelic, copies: number) -> ())?,
	-- A blow of `player`'s weapon or ability landed on `enemyEntities` (the dead still in it: check EnemyWorld) for
	-- `damage` each before their passives. Never a tick, a debuff's burst, an equipment trick or a relic's own blow.
	Hit: ((
		player: Player,
		relic: TRelic,
		copies: number,
		caster: TEntity,
		enemyEntities: { TEntity },
		damage: number
	) -> ())?,
	-- `player` put down a body that pays (no Tags.Cursed), any way at all, a relic's blow included.
	Killed: ((player: Player, relic: TRelic, copies: number, at: vector, enemyData: TData.TEnemy) -> ())?,
	-- A blow of `amount` lands on `player` (past the hurt window, before armour): what is left of it (0 takes it whole).
	Guard: ((player: Player, relic: TRelic, copies: number, characterEntity: TEntity, amount: number) -> number)?,
	-- Where its Guard meets a blow among its holder's, lowest first: one that eats a blow before one that answers it,
	-- and one that saves a life last, seeing only what is left.
	GuardOrder: number?,
	-- `player` cast an ability (`isUltimate` their ultimate) from `root`. A kind that answers a number makes every other
	-- relic of theirs count one more copy for that many game seconds (a Blood Moon Idol's).
	Cast: ((player: Player, relic: TRelic, copies: number, isUltimate: boolean, root: BasePart) -> number?)?,
	-- A wave was cleared and paid.
	WaveCleared: ((player: Player, relic: TRelic, copies: number) -> ())?,
	-- `player` laid `debuff` on `enemyEntities` (a reused list: copy what is kept) with a blow of `blow`.
	Laid: ((
		player: Player,
		relic: TRelic,
		copies: number,
		caster: TEntity,
		debuff: TData.TDebuff,
		enemyEntities: { TEntity },
		blow: number
	) -> ())?,
	-- A body `player`'s `debuff` (Burn or Poison) was on died at `at`; `strength` is the fire's damage a second or the
	-- poison's share. Fired as the body is removed: deal on a later step.
	Afflicted: ((
		player: Player,
		relic: TRelic,
		copies: number,
		at: vector,
		debuff: TData.TDebuff,
		strength: number
	) -> ())?,
	-- An explosion of `player`'s went off at `at` with `radius` and `damage` (a Blast weapon's hit, a relic's burst).
	Exploded: ((player: Player, relic: TRelic, copies: number, at: vector, radius: number, damage: number) -> ())?,
	-- Every step the match runs (never while it is stopped), for each holder.
	Step: ((player: Player, relic: TRelic, copies: number) -> ())?,
	-- A new run: every holder's state let go.
	Clear: (() -> ())?,
}

return nil
