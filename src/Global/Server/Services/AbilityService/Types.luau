-- What AbilityService hands an ability kind (Kinds/), what a kind answers to, and the field a place plays them on. A
-- kind is the code behind one TAbilityKind: any class, or a mode dealing abilities at random, plays it from its data
-- alone, in a match or in the lobby's shooting range alike.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local TData = require(ReplicatedStorage.Types.TData)

-- A body an ability reaches, as the field names it (the match's enemy entity, the range's dummy index).
export type TBody = any

-- Where abilities play, the place's own (AbilityService.SetField): the match's arena (its enemies, the game clock, run
-- Gold and cards), or the lobby's shooting range (its dummies, real time, every cast free and back a moment after it
-- is over). Until one is set, nothing casts.
export type TField = {
	-- The clock casts are timed on, and whether it is stopped.
	Clock: () -> number,
	IsPaused: () -> boolean,
	-- `player`'s character while it can cast (standing where abilities play, not picking a card): entity, root and id.
	Caster: (player: Player) -> (jecs.Entity<any>?, BasePart?, number?),
	-- The root of a character while it stands where abilities play, or nil: what is out of a caster gone goes too.
	Root: (characterEntity: jecs.Entity<any>) -> BasePart?,
	-- Takes `gold` of `player`'s run Gold for the ability `name`, or says no when it is short.
	Pay: (player: Player, gold: number, name: string) -> boolean,
	-- What `player`'s run cards and equipment add up to for one passive.
	Stat: (player: Player, name: TData.TPassive) -> number,
	-- A cast counted toward the player's orders.
	Count: (player: Player, metric: OrdersCore.TMetric) -> (),
	-- Seconds every slot, the ultimate's too, comes back in once its last cast is done, free (Abilities.Cooling, the
	-- range's); nil for each ability's own cooldown and price, and kills filling the ultimate.
	QuickSeconds: number?,
	-- How much tougher a boss is for the party in the place: what a share of its health is divided by.
	BossScale: () -> number,
	-- How much harder the monsters' blows land now than in the first wave: what a thing they bite stands with is
	-- grown by it, so it lasts as long in every wave.
	WaveScale: () -> number,
	-- What an ability's damage is times now: it keeps up with the monsters' health as a gun's steps do. Damage lays it
	-- on by itself; only what reckons with a blow before dealing it asks.
	Power: () -> number,
	-- A blow that bursts a body rather than downs it is this many times its health.
	OverkillRatio: number,

	-- The floor under (x, z), looked for down from `fromY`; nil over none.
	FloorY: (x: number, z: number, fromY: number) -> number?,
	-- Where a thing thrown from `feet` at `target` comes down: a floor bodies can get to, or `feet`.
	Landing: (feet: vector, target: Vector3) -> vector,
	-- A ray for sight on this field (sightCast's, with the place's floor and walls).
	Sight: (origin: Vector3, direction: Vector3) -> (RaycastResult?, number),

	-- Every body whose middle is within `radius` of `center` across the floor, into `out` (cleared), which is returned.
	Bodies: (center: Vector3, radius: number, out: { TBody }, isBlow: boolean?) -> { TBody },
	-- Every boss there is, into `out` (cleared), which is returned.
	Bosses: (out: { TBody }) -> { TBody },
	-- Where a body's feet are and its shape (chest height, height, half width), nil once it is gone; its id on the wire.
	Feet: (body: TBody) -> vector?,
	Shape: (body: TBody) -> vector?,
	Id: (body: TBody) -> number?,
	IsLiving: (body: TBody) -> boolean,
	IsBoss: (body: TBody) -> boolean,
	-- Whether its type never walks (a crystal, a nest, a mound), whatever holds a walker still now; and whether nothing can
	-- ever fling it (Fling), where one refused for now (in the air, climbing out of the floor) can be later.
	IsFixed: (body: TBody) -> boolean,
	IsGrounded: (body: TBody) -> boolean,
	MaxHealth: (body: TBody) -> number,
	-- The health it has left (its max where the place keeps none).
	Health: (body: TBody) -> number,
	-- How it walks now (studs a second), nil when it is not walking.
	Velocity: (body: TBody) -> vector?,

	-- One blow of `damage` on each of `bodies` from the character, scaled as its blows are and by Power; DamageOne is
	-- one body's, unscaled (a share of a boss's own health). `isTick`: a burn's, which staggers nothing.
	Damage: (characterEntity: jecs.Entity<any>?, bodies: { TBody }, damage: number, isTick: boolean?) -> (),
	DamageOne: (characterEntity: jecs.Entity<any>?, body: TBody, damage: number) -> (),
	-- Thrown up at `speed` studs a second; shoved `studs` along `way`; slowed to `share` of its walk for `seconds`.
	Toss: (bodies: { TBody }, speed: number) -> (),
	Push: (bodies: { TBody }, way: Vector3, studs: number) -> (),
	Slow: (bodies: { TBody }, share: number, seconds: number) -> (),
	-- Flung up `height` studs to come down at `to` in `seconds`, starting nothing meanwhile; `onDown` told as it lands
	-- (never of one gone by then). False for one too heavy for it, or in the air already. Falls.Fling is what deals the
	-- fall. Reach: how far a body at `from` can be sent along `way` (a flat unit) with floor under it, up to `longest`; 0
	-- where bodies are held to their spots (the range), which come down where they stood.
	Fling: (body: TBody, to: vector, height: number, seconds: number, onDown: () -> ()) -> boolean,
	Reach: (from: vector, way: Vector3, longest: number) -> number,
	-- Carried toward `to` each step instead of walking (nil lets it go).
	Carry: (body: TBody, to: vector?) -> (),
	-- Its walk speed (nil for a body that has none of its own here), and set to `speed`.
	Speed: (body: TBody) -> number?,
	SetSpeed: (body: TBody, speed: number) -> (),
	-- Every blow on it lands `share` times as hard while set (nil takes it off).
	SetBrittle: (body: TBody, share: number?) -> (),
	-- A curse of `stacks` (DebuffsCore's: each is more damage from every blow) held on each for `seconds` more: set,
	-- never added to, so a mark held look after look does not climb.
	Curse: (bodies: { TBody }, stacks: number, seconds: number) -> (),
	-- It starts no attack for `seconds`, dropping one it is winding up.
	Calm: (body: TBody, seconds: number) -> (),
	-- A boss slowed for `seconds`; false when it shrugs it off.
	SlowBoss: (body: TBody, seconds: number) -> boolean,
	-- A spot bodies within `radius` go for instead of any player (a decoy), `onStruck` told of each blow on it and the
	-- boss that crushed it, if one did, and `onSeen` once of the bodies that go for it as it is stood; and taken away.
	SetLure: (
		id: number,
		feet: vector,
		radius: number,
		onStruck: (crusher: TBody?) -> (),
		onSeen: ((takers: { TBody }) -> ())?
	) -> (),
	ClearLure: (id: number) -> (),
	-- The bosses in the reach of a spot stood for `seconds` that go on ignoring it, into `out` (cleared), which is
	-- returned.
	Unfooled: (feet: vector, radius: number, seconds: number, out: { TBody }) -> { TBody },
	-- Where a wall aimed at `at` (on the floor) stands, its plinth `half` studs each way and `shape` its outline seen
	-- from above (its corners in its own space, wound from +X toward +Z: GargoyleCore.OUTLINE) turned by `yaw`: the
	-- spot nearest the aim where nothing else (a wall, a held spot) stands under its outline (on the
	-- corners of the nav grid's cells in a match, so its plinth is whole cells), on the aim's floor and in sight of
	-- it; nil where there is none near.
	WardSpot: (at: Vector3, half: number, shape: { Vector3 }, yaw: number) -> Vector3?,
	-- That spot held for a wall still to come (one falling onto it), so nothing else is put under its outline
	-- meanwhile: its id, or nil where a wall could not stand; and let go.
	HoldWard: (at: Vector3, half: number, shape: { Vector3 }, yaw: number) -> number?,
	FreeHold: (id: number) -> (),
	-- A wall standing on the spot held as `holdId`, `height` tall, with `health`: bodies route round it
	-- and bite it, each bite told to `onBitten` with the biter (it answers how much of the bite lands), and `onBroken`
	-- once its health is gone. It takes the hold over: its id, or nil when the hold is gone. The match's barricades;
	-- the range's biters bite it too (RangeTricksService).
	PlaceWard: (
		holdId: number,
		height: number,
		health: number,
		onBitten: (biter: TBody, damage: number) -> number,
		onBroken: () -> ()
	) -> number?,
	RemoveWard: (id: number) -> (),
	-- Its health back to what it stood with; `amount` of it given back, never past that.
	RestoreWard: (id: number) -> (),
	HealWard: (id: number, amount: number) -> (),

	-- The character's max health raised by `amount` (lowered with a negative one).
	AddMaxHealth: (characterEntity: jecs.Entity<any>, amount: number) -> (),
	-- No blow lands on the character for `seconds` of the field's clock (a longer one still running is kept): the
	-- moments an ability commits its caster to (an ultimate's charge, a leap and its landing).
	Shield: (characterEntity: jecs.Entity<any>, seconds: number) -> (),
	-- Every player standing where abilities play, the caster too, as casters, into `out` (cleared), which is returned:
	-- who a heal can reach. Each record is new, never reused: a kind may keep one (a bottle in the air its teammate).
	Standing: (out: { TCaster }) -> { TCaster },
	-- `player`'s health and max health as the place keeps them (the range's own), and `amount` of it given back.
	HealthOf: (player: Player) -> (number, number),
	-- `healer`: whose ability heals a teammate (counted for them under a boss).
	Heal: (player: Player, amount: number, healer: Player?) -> (),
}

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
	-- The slot pressed again while its last cast is still out (the Ghost Axe brought down early): nothing is paid.
	Recast: ((caster: TCaster, ability: TData.TAbility, aimPoint: Vector3) -> ())?,
	-- Each frame the match runs: the game clock, and the game and real seconds since the last step.
	Step: ((now: number, dt: number, realDt: number) -> ())?,
	-- `player`'s last cast of it is still out: it cannot be cast again yet, and as an ultimate its meter does not fill.
	IsOut: ((player: Player) -> boolean)?,
	-- A new run: everything still out goes, harming nothing.
	Clear: (() -> ())?,
	-- `player` left: whatever of theirs is out goes, harming nothing.
	PlayerLeft: ((player: Player) -> ())?,
	-- `player` is still here but off the field or another class now (AbilityService.Withdraw): what they placed on it
	-- (a statue, a pod) breaks, harming nothing. Their other casts run out on their own.
	Withdraw: ((player: Player) -> ())?,
	-- `player`'s last cast of it is still at work though a new one could be cast (a doll standing, foam holding): on a
	-- quick field (TField.QuickSeconds) the slot comes back only once it is done. IsOut counts as well.
	IsBusy: ((player: Player) -> boolean)?,
	-- A body is leaving the field: anything kept on it goes.
	BodyRemoving: ((body: TBody) -> ())?,
	-- A story sets `player`'s last cast of it off now, its whole effect as at its end (the tutorial's Decoy popping in
	-- the shot that watches it), or puts it out before its time (its Orbital Cannon).
	Detonate: ((player: Player) -> ())?,
	-- A story has `player`'s next cast of it stand `seconds`, whatever lands on it, reaching `reach` studs where it has
	-- a reach (nil keeps its own); nil seconds takes that back.
	Keep: ((player: Player, seconds: number?, reach: number?) -> ())?,
	-- A blow landing on the character of `player`: what is left of it.
	Guard: ((player: Player, amount: number) -> number)?,
	-- What this cast costs instead of the ability's own price, or nil for that (a Spitter Pod aimed at one of its own
	-- feeds it a level for that level's Gold). Paid even while an ultimate makes the ability free, and it is not a cast
	-- that raises the next one's price.
	Price: ((player: Player, ability: TData.TAbility, aimPoint: Vector3) -> number?)?,
}

-- The code behind one TPassiveKind (Passives/): a class's passive, always on for every standing player whose class has
-- it.
export type TPassive = {
	-- Each frame the match runs, with the standing players who have it.
	Step: (now: number, dt: number, holders: { TCaster }) -> (),
	Clear: (() -> ())?,
	PlayerLeft: ((player: Player) -> ())?,
	BodyRemoving: ((body: TBody) -> ())?,
	-- Monster `body` struck `player`'s character (AbilityService.Struck), whether or not they hold it.
	Struck: ((player: Player, body: TBody) -> ())?,
}

return nil
