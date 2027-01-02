-- What the giants' modules hand each other (Server/Utils/coreGiant).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

-- A standing player as he reads them. Feet is on the floor under them, High how high they themselves are.
export type TWatched = {
	Entity: any,
	Id: number,
	Feet: vector,
	High: number,
	-- The enemy clock a blow last landed where they stood at, and one was last laid at them.
	LandedAt: number,
	LaidAt: number,
	-- Where they have been these 2 s, the way they last went, and when they last turned back (two at most).
	Been: { vector },
	Way: vector,
	Turned: { number },
	SeenAt: number,
	-- Has stood dry off the platforms for long (a rock, a wall's top): aimed at first, and no blow leaves them a way out.
	IsOut: boolean?,
}

export type TWatch = { By: { [any]: TWatched }, List: { TWatched }, KeptAt: number }

-- Something that stands in his swing's way (DeepCore's pool): the way it is, and what each clip may not be begun from.
export type TRock = { Turn: number, Wide: number, Out: number, Over: number }

-- Lava lying where a blow left it: a disc (To nil), or a strip Size wide.
export type TPatch = { Number: number, At: vector, To: vector?, Size: number, From: number, Until: number }

-- His pool over its edge: from the edge to Reach studs out, going out at Speed until To.
export type TRing = { Reach: number, Speed: number, To: number, Until: number }

export type TLava = { Patches: { TPatch }, Ring: TRing?, Number: number, Most: number }

-- As much of BossService's TBoss as the giants read.
export type TBody = {
	Entity: any,
	InstanceId: number,
	Data: TData.TEnemy,
	Kit: TData.TEnemyBoss,
	BusyUntil: number,
	Forced: string?,
	Giant: TGiant?,
}

export type TTurning = { From: number, Degrees: number, StartedAt: number, Run: () -> () }

-- What is kept of one giant (TBoss.Giant), whatever his kind; State is his kind's own.
export type TGiant = {
	Kind: TKind,
	Root: vector,
	-- Where he looks, in degrees on the map.
	Facing: number,
	Rocks: { TRock },
	-- The squad he came at, 1 to 4 (who is standing now: Pick.Squad).
	Party: number,
	Watch: TWatch,
	Lava: TLava,
	Turning: TTurning?,
	-- Until when he is in a move or resting after it.
	BusyUntil: number,
	-- How many of his health lines are answered, and the one he is held at now (nil: none).
	Lines: number,
	StopAt: number,
	-- The moves he has made since a line of his was last answered, or both his hands last went down.
	Moves: number,
	-- Until when his Heart is bare; 0 when it is not.
	BareUntil: number,
	State: any,
}

-- One of the giants (Kinds): what it keeps, and a step each frame its body is up. Free says he may begin a move.
export type TKind = {
	-- What BossService lends him, and what every giant does (coreGiant itself, which a kind never requires).
	Bind: (tools: TTools, core: TCore) -> (),
	-- The ground past wave 20's, for one whose fight asks more of it than its burn.
	BindField: ((field: TField) -> ())?,
	New: (body: TBody, giant: TGiant, now: number) -> any,
	Step: (body: TBody, giant: TGiant, now: number) -> (),
	Choose: (body: TBody, giant: TGiant, now: number) -> (),
	-- The console's move by its clip's name, lower case. False when it is not one of his.
	Force: (body: TBody, giant: TGiant, now: number, name: string) -> boolean,
	-- The health shares he is held at, and the move that answers one.
	Lines: { number },
	-- Moves he makes at least between one line's answer and the next: whoever breaks his health fast gets his fight all the same.
	Between: number,
	-- What a blow of his takes of a player's whole health, where it is not GiantCore.BLOW.
	Blow: number?,
	-- How many times the health a squad of so many brings any boss (WaveHealthCore.Party) he has against 1 to 4 of them; nil: as it is.
	Heads: { number }?,
	-- Patches of his lava at once, at most.
	Patches: number,
	Answer: (body: TBody, giant: TGiant, now: number, line: number) -> (),
	-- A body of his was hurt (`taken` off its health) or, with isKilled, broken.
	Hurt: ((body: TBody, giant: TGiant, struck: any, inflictor: any, taken: number, isKilled: boolean) -> ())?,
	Tell: (body: TBody, giant: TGiant, now: number, player: Player) -> (),
	-- He is gone, or off to his ending: whatever else of his stands goes.
	Clear: (body: TBody, giant: TGiant) -> (),
}

-- What BossService lends (Bind).
export type TTools = {
	FireMove: (boss: any, move: number, index: number, from: vector, to: vector, value: number, tempo: number?) -> (),
	TellMove: (
		player: Player,
		boss: any,
		move: number,
		index: number,
		from: vector,
		to: vector,
		value: number,
		tempo: number
	) -> (),
	Schedule: (boss: any, time: number, run: () -> ()) -> (),
	Place: (boss: any, position: vector, yaw: number?) -> (),
	-- Takes him off whatever he is doing: what he had yet to land and his warnings.
	Cancel: (boss: any) -> (),
	TraceLine: (from: vector, direction: vector, limit: number, isOverDrops: boolean?) -> (number, number),
	FloorAt: (x: number, z: number, y: number) -> number,
	AheadOf: (characterId: number, feet: vector, seconds: number) -> vector,
}

-- As much of coreGiant as its kinds call.
export type TCore = {
	StandPart: (body: TBody, dataId: number, at: vector, health: number) -> (any, number?),
	TakePart: (entity: any) -> (),
	SetPartHealth: (entity: any, health: number) -> (),
	SetPhase: (body: TBody, phase: number) -> (),
	Play: (body: TBody, giant: TGiant, name: string, to: vector?) -> (),
	Face: (body: TBody, giant: TGiant, degrees: number) -> (),
	Turn: (body: TBody, giant: TGiant, now: number, degrees: number, run: () -> ()) -> (),
	Sink: (body: TBody, giant: TGiant, isUnder: boolean) -> (),
	Bare: (body: TBody, giant: TGiant, now: number, seconds: number) -> (),
	BreakOff: (body: TBody, giant: TGiant) -> (),
}

-- A block of the floor he is fought on (PlanDeep.md section 8), top up: a platform is one or more, of one Number. Near: the
-- platforms a jump away.
export type TPlatform = { Number: number, Frame: CFrame, Size: Vector3, Near: { number }? }

-- What the ground past wave 20 lends (DeepService, coreGiant.BindField).
export type TField = {
	Burn: (characterEntity: any) -> boolean?,
	Flood: (level: number, warnSeconds: number) -> (),
	EndFlood: () -> (),
	-- How long the floor at (x, z) stays dry, nearest height `nearY`: 0 in lava, seconds until something told takes it, math.huge
	-- when nothing will; and its height.
	DryFor: (x: number, z: number, nearY: number) -> (number, number?),
	-- Strip `number` of DeepCore.Tears is lava after `warnSeconds`, then floor again. False when it is out already.
	Tear: (number: number, warnSeconds: number) -> boolean,
	-- The platforms that stand in the lava now, another table when it is another set; empty with the map's own floor round him.
	Platforms: (() -> { TPlatform })?,
	-- How long a player has stood dry off the platforms: 0 on one, and in the lava.
	OutFor: ((characterEntity: any) -> number)?,
	-- None of them begins to sink for so long: he pulls.
	Hold: ((seconds: number) -> ())?,
}

return nil
