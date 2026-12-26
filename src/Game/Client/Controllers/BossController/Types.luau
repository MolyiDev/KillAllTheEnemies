-- What BossController and its children share: a boss as this client follows it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local bossShield = require(script.Parent.Parent.Parent.Utils.bossShield)
local TData = require(ReplicatedStorage.Types.TData)

export type TBoss = {
	InstanceId: number,
	Data: TData.TEnemy,
	Kit: TData.TEnemyBoss,
	-- Effects due on the enemy clock, in order.
	Timeline: { { At: number, Run: () -> () } },
	-- Last place each step clip was read at, to see a footfall pass.
	StepClock: { [string]: number },
	Shield: bossShield.TShield?,
	ShieldAlpha: number,
	ShieldHitAt: number,
	ShieldSoundAt: number,
	ShieldTarget: boolean,
	-- The floor under the bubble's middle, looked up once as it rises.
	ShieldFloor: Vector3?,
	-- Where it last stood over the floor; whether a dive has it under, and how far that has gone (0 to 1).
	ShieldAt: CFrame?,
	IsShieldUnder: boolean,
	ShieldUnder: number,
	-- Each guard's beam, its own phase (so beams do not pulse together), the motes it owes, and for a spider's sac the
	-- enemy clock its line was shot at it and where the sac last stood (its body is gone before the shield's word).
	Beams: { [number]: { Beam: Beam, From: Attachment, Phase: number, Owed: number, LaidAt: number, At: Vector3? } },
	Anchor: Attachment?,
	Guards: { number },
	LastCFrame: CFrame?,
	-- The dive's crack, drawn leg by leg as the server steers it: studs to its next step, steps drawn, and when it was
	-- last heard.
	CrackOwed: number,
	CrackSteps: number,
	CrackHeardAt: number,
	-- The enemy clock its last dart lands at: the floor under its circle heaves from then.
	DartLandsAt: number,
	-- Under the floor (its dive): nothing of it is seen, so nothing of it reacts.
	IsBuried: boolean,
	-- The enemy clock its last chained charge's turn began, to tell a skid that ends the run from one a turn cuts.
	TurnedAt: number,
	-- Quarters of its health still standing, 0 until the server has said; and its last recoil (Tune.HURT_*): the
	-- enemy clock it started, which way it turns (1 its front toward its left, away from shots from its right; -1 the
	-- other way), and per bone the pose its clip gave and what was written over it, to tell a clip's write from this
	-- one's.
	Quarters: number,
	HurtAt: number,
	HurtSide: number,
	HurtBase: { [Bone]: CFrame },
	HurtWritten: { [Bone]: CFrame },
	-- A spider's (BossController/Spider): its silk line is up (from its brood's shot to its drop), and how many times
	-- its legs' groups had landed when last looked (a footfall for each new one).
	IsThreaded: boolean,
	-- The Red Queen's young holding her shield, by instance id, and where each last stood.
	Young: { [number]: Vector3 },
	LegLandings: number,
	-- Killed or cleared: its moves are let go (BossController's release) and no new one plays.
	IsDead: boolean,
	-- A story scene has its place (EnemiesController.TakeBody): its end is told there, its kill draws nothing.
	IsTaken: boolean,
}

-- What a child is handed of BossController's own: the timeline, the rig's bones, the shake, `Later` (a call `seconds`
-- on, on the game's clock: what follows a death, when the boss's own timeline is gone), a foot landing with its weight,
-- a foot dragged, and the share of its health the bar shows (nil for a body with none).
export type TApi = {
	Schedule: (boss: TBoss, at: number, run: () -> ()) -> (),
	BoneFrame: (boss: TBoss, name: string) -> CFrame?,
	BonePosition: (boss: TBoss, name: string) -> Vector3?,
	Shake: (at: Vector3, preset: { number }, scale: number?) -> (),
	Facing: (boss: TBoss) -> Vector3,
	Later: (seconds: number, run: () -> ()) -> (),
	Footfall: (boss: TBoss, side: string, strength: number, preset: { number }) -> (),
	Scrape: (boss: TBoss, bone: string, along: Vector3) -> (),
	HealthShare: (boss: TBoss) -> number?,
}

return {}
