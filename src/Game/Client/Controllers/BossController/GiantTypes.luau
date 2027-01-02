-- What BossController's Giant and its kinds (GiantCrystal, GiantMolten, ...) share: a giant as this client follows him, and what each kind
-- answers for him.
local coreGiantCrack = require(script.Parent.Parent.Parent.Utils.coreGiantCrack)
local coreGiantPool = require(script.Parent.Parent.Parent.Utils.coreGiantPool)
local coreGiantShow = require(script.Parent.Parent.Parent.Utils.coreGiantShow)
local Types = require(script.Parent.Types)

type TBoss = Types.TBoss
type TApi = Types.TApi

export type TGiant = {
	Kind: TKind,
	-- The bones and parts he is drawn by, kept past his death: his corpse is the same rig.
	Model: Model?,
	Bones: { [string]: Bone },
	Root: Vector3,
	Yaw: number,
	-- What stands him in the world (EnemiesController.Drive).
	Driver: (now: number) -> CFrame?,
	Turn: { At: number, By: number, Degrees: number, Tempo: number }?,
	Pool: coreGiantPool.TPool,
	-- What the server still says of the move he is in, read by its beats as they come.
	Order: any,
	Looped: string?,
	IsHidden: boolean,
	-- Real time he was first seen, whether he has been stood or begun, and how far his entrance has gone.
	SeenAt: number,
	IsShown: boolean,
	RiseClock: number?,
	-- The lava lying, by the server's number for it.
	Lava: { [number]: coreGiantCrack.THot? },
	DeadAt: number?,
}

-- A blow that reaches him `In` seconds after the word of it: `Clip` is then played from that far into it, in the place of the one told. What he was in
-- never gets as far as `Till`.
-- `IsWhole`: the clip begins with that wait itself, so it is played at the word.
export type TStruck = { In: number, Clip: string, Till: number, IsWhole: boolean }

-- One giant's own: who draws him, and the moves only he has. The common ones (a clip begun, a turn, a move broken off, lava that lies)
-- are Giant's.
export type TKind = {
	-- As TEnemyBoss.Giant has it.
	Name: string,
	-- His Rise and Death clips' seconds.
	Rise: number,
	Death: number,
	-- The meshes of his that go dark together, by the name the effects have for them, and how see-through one is when lit.
	Looks: { [string]: { string } },
	Glass: { [string]: number },
	-- Where a cue of his is that is on no bone (giantCues), as the move in hand has it: false, nowhere now; nil, the name is a bone's.
	Where: ((giant: TGiant, name: string) -> (Vector3 | false)?)?,
	-- The one a clip loops on until another is told.
	Loop: string?,
	Host: (host: coreGiantShow.THost, pool: coreGiantPool.TPool) -> (),
	Play: (clip: string, pace: number?, order: any?) -> (),
	Stand: () -> (),
	Step: (dt: number) -> (),
	Clear: () -> (),
	Warm: () -> boolean,
	-- Broken off, his own blow is still on its way to him: what he is in goes on till it lands.
	Struck: (() -> TStruck?)?,
	-- What a clip needs of the server's word of it: fills `order`, before Play.
	Attack: (
		api: TApi,
		boss: TBoss,
		giant: TGiant,
		clip: string,
		from: Vector3,
		to: Vector3,
		yaw: number,
		tempo: number,
		order: any
	) -> (),
	Move: (
		api: TApi,
		boss: TBoss,
		giant: TGiant,
		move: number,
		index: number,
		from: Vector3,
		to: Vector3,
		value: number,
		tempo: number
	) -> (),
	-- Lava number `number` lies round `at` (as `giant.Lava`), or it cooled.
	OnWell: ((giant: TGiant, number: number, at: Vector3?) -> ())?,
	-- Radians his move has him round at `now`, over his own yaw (the Molten's Lighthouse).
	Turned: ((now: number) -> number)?,
	-- He is dead or taken away; killed, Play("Death") follows in this same frame.
	Gone: (() -> ())?,
	-- Every frame while he lives, after his body's own.
	StepBody: ((api: TApi, boss: TBoss, giant: TGiant, dt: number) -> ())?,
}

return {}
