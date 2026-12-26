-- The contract every creature with moves of its own answers on this client (Kinds/*, the twins of CreaturesService's,
-- picked by init.luau from its KINDS table by enemy id). A kind owns its drawing and what it keeps of its bodies, and
-- moves its body only by its set's clips (EnemiesController.PlayClip), never by its bones; init.luau hands it everything
-- and steps it. Every body told of is let go with Removed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

export type TCreatureKind = {
	-- A body of its is on this client, in `state` (EnemiesService.SetState's; 0 its plain self), `isArriving` as it spawns.
	Added: ((id: number, enemyData: TData.TEnemy, at: Vector3, state: number, isArriving: boolean) -> ())?,
	-- It is gone: `isKilled` by a blow (its Death clip plays or it burst; `at` is where), else only out of view or taken.
	Removed: ((id: number, at: Vector3?, isKilled: boolean) -> ())?,
	-- It began to be posed by its clips again (it came into view or near enough): its Idle was just started, and a state
	-- with a clip of its own starts it again here.
	Posed: ((id: number) -> ())?,
	-- It is in state `state` now, from `old`.
	State: ((id: number, state: number, old: number) -> ())?,
	-- It began the wind-up of its attack `index`: its clip (AnimationName) is playing, stretched to land at Delay.
	AttackStarted: ((id: number, index: number, attack: TData.TEnemyAttack) -> ())?,
	-- A ground warning of its is up (TelegraphController draws it).
	Shown: ((id: number, warning: TWarning) -> ())?,
	-- That warning (its Id) is taken back before it landed: it was thrown off its blow. Not told of a body already gone.
	Cancelled: ((id: number, warningId: number) -> ())?,
	-- It did `act` (ECreatureActs, the kind's own): what the rest say is the act's. `id` may be a body this client was
	-- never shown when the server told everybody.
	Acted: ((id: number, act: number, at: Vector3, to: Vector3, seconds: number, other: number) -> ())?,
	-- A blow landed on it and left it standing; `from` is where who dealt it stands. True: the kind drew the blow itself,
	-- and the usual burst and jolt are left out.
	Hurt: ((id: number, at: Vector3, from: Vector3?, damage: number) -> boolean)?,
	-- The clip of its set it falls by, killed now, when not its Death. Asked just before Removed.
	FallOf: ((id: number) -> string?)?,
	-- What its effects are made of built ahead of its first body, one piece a call: true once all of it is.
	Warm: (() -> boolean)?,
	-- Once a frame, after every body is placed and posed: the enemies' dt (0 while the match is held) and their clock.
	Step: ((dt: number, clock: number) -> ())?,
}

export type TWarning = {
	Id: number,
	-- ETelegraphs' shape, its middle (a line's near end), its way, its size (a line's length) and width.
	Kind: number,
	Center: Vector3,
	Yaw: number,
	Size: number,
	Width: number,
	Seconds: number,
}

return nil
