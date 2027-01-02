-- The Red Queen's own fight as this client plays it (BossController routes it here; what she shares with the bone Queen
-- stays Spider's): her silk in its red, the show at each quarter of her health (her eggs, her thread, her swings down one
-- lane after another, the thread giving, her daze), and the Haul. Where she is on her thread is BossesCore's, the same as
-- the server's, so her blades are over a lane as its warning lands. Her eggs are Utils/redQueenEggs, the webs she drags in
-- redQueenHaul, the rest of what is drawn redQueenFx, what is heard redQueenSounds. A body is hers by its data (TEnemyBoss.Swings).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local EnemiesController = require(script.Parent.Parent.EnemiesController)
local Spider = require(script.Parent.Spider)
local spiderFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.spiderFx)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)
local creatureFx = require(script.Parent.Parent.Parent.Utils.creatureFx)
local redQueenEggs = require(script.Parent.Parent.Parent.Utils.redQueenEggs)
local redQueenFx = require(script.Parent.Parent.Parent.Utils.redQueenFx)
local redQueenHaul = require(script.Parent.Parent.Parent.Utils.redQueenHaul)
local redQueenSounds = require(script.Parent.Parent.Parent.Utils.redQueenSounds)
local spiderLegs = require(script.Parent.Parent.Parent.Utils.spiderLegs)
local spiderSounds = require(script.Parent.Parent.Parent.Utils.spiderSounds)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EBossMoves = require(ReplicatedStorage.Types.Enums.EBossMoves)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Types)

local RedQueen = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local floorUnder = trexFx.FloorUnder

-- Her silk: her own red light in it, a little (spiderFx.SetSilk). Strength is the one number to change how much.
local SILK: spiderFx.TSilk = table.freeze({ Color = Color3.fromRGB(214, 20, 12), Strength = 0.6 })

-- Her clips' beats, in their own seconds (Assets/models/Bosses/Spider/story/fight/clips.json).
local BURST = table.freeze({ LENGTH = 1.9, SINK = 0.4 })
local THREAD = table.freeze({
	-- The high end; the clip goes on from it over the start of the first pass.
	TOP = 1.3,
	SHOOT = 0.35,
	TAUT = 0.52,
	LEAVES = 0.75,
	-- Her blades pulled out of the floor one after another, the last as she leaves it.
	FEET = table.freeze({
		{ Leg = "4_R", At = 0.585 },
		{ Leg = "4_L", At = 0.61 },
		{ Leg = "3_L", At = 0.64 },
		{ Leg = "3_R", At = 0.665 },
		{ Leg = "2_R", At = 0.69 },
		{ Leg = "2_L", At = 0.71 },
		{ Leg = "1_R", At = 0.725 },
	}),
})
-- A pass takes what its lane makes it (BossesCore.SwingSeconds) and her clip is stretched over it: its beats are shares.
local PASS = table.freeze({ LENGTH = 1.5556, RAKE_FROM = 0.25, RAKE_TO = 0.655, HOLLOWS_TO = 0.6 })
-- The shares of a pass her two tips may bite at, and how far under her lane's floor they are held there.
local BITES_AT = table.freeze({ 0.25, 0.3, 0.36, 0.42, 0.5 })
local TIPS_DEEP = 0.6
-- They touch it this share of the pass before they are that deep.
local TIPS_TOUCH = 0.018
-- A turn over the high end, its beats as shares of its clip, and its clips by how far round she goes (degrees).
local TURN =
	table.freeze({ LENGTH = 0.7, SHOOT = 0.18, TAKES = 0.38, FALLS = 0.7, NARROW = 90, WIDE = 150, WIDE_FROM = 120 })
local FALL = table.freeze({
	LENGTH = 1.75,
	-- After her left shoulder has hit: her belly, and the legs of her right side as she rolls back over them.
	BELLY = 0.11,
	SLAPS = table.freeze({
		{ Leg = "1_R", After = 0.22 },
		{ Leg = "2_R", After = 0.25 },
		{ Leg = "3_R", After = 0.29 },
		{ Leg = "4_R", After = 0.4 },
	}),
})
-- Lying dazed she draws a leg up under her, and it slips flat again this far into each loop.
local DAZED = table.freeze({ LENGTH = 1.9, LEG = "2_R", SLIPS = 1.4 })
local GET_UP = table.freeze({ LENGTH = 1.1, SPRINGS = 0.55, LANDS = 0.9 })

local Tune = table.freeze({
	-- Shakes (magnitude, seconds[, kick]), as BossController's.
	SINK = { 0.8, 0.3, 0.1 },
	CAUGHT = { 1.8, 0.35, 0.25 },
	BITE = { 2.4, 0.35, 0.35 },
	RAKING = { 1.1, 0.25 },
	OUT = { 1.6, 0.35, 0.2 },
	GIVES = { 1.6, 0.25, 0.2 },
	CRASH = { 5.5, 0.75, 0.9 },
	BELLY = { 2.4, 0.35, 0.3 },
	SKID = { 1.3, 0.3 },
	SETTLE = { 1.6, 0.4, 0.2 },
	STEP = { 0.9, 0.25, 0.08 },
	-- Gone by somebody within MISS_FAR of her way: felt by them alone, the more the nearer she went.
	MISS = { 3, 0.4, 0.5 },
	MISS_FAR = 20,
	-- Each pass throws this much more than the last, up to MOST passes on.
	GROWS = 0.16,
	MOST = 4,
	-- Workspace.Gravity, for how many of her own weights her thread carries, and her top speed on it.
	GRAVITY = 196.2,
	FASTEST = 82,
	-- Raking or skidding, the floor is felt every so often (seconds).
	SHAKE_EVERY = 0.12,
	-- Her clips fade in over this: each starts as the last one ends. Played a hair slower than the server's word for it, so
	-- the next is always here before one runs out.
	FADE = 0.08,
	SPARE = 0.05,
	CLIP_END = 0.002,
	-- A pass told of a little off this client's own count of it is made one with it over this long; off by more than
	-- SLIP_MOST, she is put where it says.
	SLIP_SECONDS = 0.35,
	SLIP_MOST = 0.2,
	-- The thread she climbs is held this far over the floor under the high end; the one she will swing on is shot as her
	-- feet leave the floor, and has her weight this long before the top.
	CLIMB_HIGH = 70,
	CLIMB_TAKES = 0.16,
	-- A thread let go of springs off her this fast (studs a second).
	LET_GO = 24,
	-- Where the server has her as she falls and where she is drawn are made one over this long.
	SETTLE_IN = 0.45,
	-- Down, she is held on her spot this long after she stops: the stream of where she is starts again as she does.
	HOLD = 0.6,
	-- A blade is in the floor with its tip under this (studs over it), and each stretch of its cut is this long at least.
	IN_FLOOR = 0.4,
	FURROW = 2.6,
	STEP_OVER = 0.07,
	-- A blade bites only when she goes this fast (studs a second).
	BITES = 35,
	-- Skidding, her head ploughs the floor this far before Root.
	PLOUGH_AHEAD = 13,
	-- The shield round her: how far back its middle is from her thorax to her abdomen, and how big.
	SHIELD_BACK = 0.6,
	SHIELD_SIZE = 33,
	-- What is heard of each pass: this much of its Volume the first time, and all of it by the MOST-th on. How much of it a
	-- miss keeps at MISS_FAR.
	HEARD = 0.76,
	MISS_KEEPS = 0.4,
	-- How soon her rake is let go of as her blades leave the floor; out of it for no longer than this in the middle of a
	-- lane, over a hollow, they are heard as never out.
	RAKE_FADE = 0.1,
	HOLLOW = 0.12,
	-- The chest of one of her young, over its feet.
	YOUNG_CHEST = 1.5,
	-- Told of a fall further than this from where she is drawn, it is not the same moment told late: she was shown only now.
	FAR_OFF = 12,
	-- With none of her there, what she threw is stepped until nothing has been held or in the air for this long (seconds):
	-- longer than any piece of it lies or rings.
	QUIET = 6,
})

-- Every clip of her fight, loaded onto her as she comes (EnemiesController.LoadClip), one a frame.
local CLIPS = table.freeze({
	"EggBurst1",
	"ThreadUp",
	"SwingPass",
	"SwingTurnL90",
	"SwingTurnL150",
	"SwingTurnR90",
	"SwingTurnR150",
	"SwingFall",
	"Dazed",
	"GetUp",
	"Haul",
	"ScytheCross",
	"WebVolley",
	"WebVolley5",
	"WebStorm",
	"PounceCrouch",
	"PounceAir",
	"PounceLand",
	"ScytheFlurry",
	"EggBurst2",
	"EggBurst3",
})

-- The two blades she rakes with.
local BLADES = table.freeze({ "1_L", "1_R" })

type TLane = { From: Vector3, To: Vector3, Way: Vector3, Yaw: number }
-- The high end between two passes: the lane she comes off, the one she goes onto, when she is at the top (enemy clock), and
-- the clip over it.
type TTurn = { Last: TLane, Next: TLane, TopAt: number, Clip: string }
-- Her way up her thread to the first of them: off the floor at `LeavesAt`, at the high end at `TopAt`, turned from `Yaw`
-- by `Turn` over what is left of the climb from `TurnsFrom` (a share of it); and the seconds of the pass it runs into.
type TClimb = {
	LeavesAt: number,
	TopAt: number,
	Yaw: number,
	Turn: number,
	TurnsFrom: number,
	PassSeconds: number,
	-- The thread of the pass itself is shot already.
	IsAimed: boolean,
}
-- `OffAt`: since when it has touched nothing, over a step in the floor or on its way out of it.
type TBlade = { IsIn: boolean, From: Vector3?, OffAt: number? }
type TQueen = {
	-- How she is carried now (Drive), and where she was drawn last.
	Pose: ((now: number) -> CFrame)?,
	Drawn: CFrame,
	-- The place of it, for a sound that goes with her (redQueenSounds' Follow).
	Where: () -> Vector3,
	-- Her clip now, looped so that it never runs out into her Idle: the next one stops it.
	Clip: string?,
	-- How far into it she is at a moment, where that is not a steady run (nil: it is).
	ClipAt: ((now: number) -> number)?,
	-- Which of her shows this is (1 to 3).
	Quarter: number,
	-- The lane she is on, or was last.
	Lane: TLane?,
	-- When her pass began and how long it takes, while she is on one.
	PassFrom: number?,
	PassSeconds: number,
	-- When the next pass is to begin, by this client's own count: she goes over the top without waiting for the word of it.
	NextAt: number?,
	-- How much before the word she began this one (seconds; under 0 after it): made up as she drops.
	Slip: number,
	Turn: TTurn?,
	Climb: TClimb?,
	-- How many passes she has made in this show, and whether this one has gone by whoever watches.
	Passes: number,
	HasPassed: boolean,
	-- The push of this pass on them is heard already; her blades in the floor and the wind after it, as they sound.
	IsMissHeard: boolean,
	IsRaking: boolean,
	RakeLeftAt: number?,
	Raking: Sound?,
	Rising: Sound?,
	Blades: { [string]: TBlade },
	Wind: redQueenFx.TWind,
	LastAt: Vector3?,
	ShookAt: number,
	-- Skidding: from when until when, and the studs since the last heap.
	SkidFrom: number?,
	SkidTo: number,
	-- The way she is flung: not quite her lane's.
	SkidWay: Vector3,
	HeapOwed: number,
}

local queens: { [number]: TQueen } = {}
-- How many of CLIPS each has on her.
local clipsOn: { [number]: number } = {}
-- How long the last frame was, of the enemies' time.
local lastDt = 0
-- How long nothing of hers has been left to step (Tune.QUIET); she has not been here yet.
local quietFor = math.huge

local function queenOf(boss: Types.TBoss): TQueen
	local queen = queens[boss.InstanceId]
	if queen then return queen end
	local made: TQueen
	made = {
		Pose = nil,
		Drawn = EnemiesController.GetCFrame(boss.InstanceId) or CFrame.identity,
		Where = function()
			return made.Drawn.Position
		end,
		Clip = nil,
		ClipAt = nil,
		Quarter = 1,
		Lane = nil,
		PassFrom = nil,
		PassSeconds = 1,
		NextAt = nil,
		Slip = 0,
		Turn = nil,
		Climb = nil,
		Passes = 0,
		HasPassed = false,
		IsMissHeard = false,
		IsRaking = false,
		RakeLeftAt = nil,
		Raking = nil,
		Rising = nil,
		Blades = {
			["1_L"] = { IsIn = false, From = nil, OffAt = nil },
			["1_R"] = { IsIn = false, From = nil, OffAt = nil },
		},
		Wind = { Dust = 0, Air = 0, Hop = 0 },
		LastAt = nil,
		ShookAt = 0,
		SkidFrom = nil,
		SkidTo = 0,
		SkidWay = Vector3.zAxis,
		HeapOwed = 0,
	}
	queens[boss.InstanceId] = made
	return made
end

-- ============================== Helpers ==============================

local function smooth(u: number): number
	local t = math.clamp(u, 0, 1)
	return t * t * (3 - 2 * t)
end

local function bodyFrame(at: Vector3, yaw: number, pitch: number): CFrame
	return CFrame.new(at) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-pitch, 0, 0)
end

local function laneOf(from: Vector3, to: Vector3): TLane
	local flat = (to - from) * FLAT
	local way = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
	return { From = from, To = to, Way = way, Yaw = math.atan2(way.X, way.Z) }
end

local function swingFrame(lane: TLane, share: number): CFrame
	local at, pitch = BossesCore.SwingPoint(lane.From :: any, lane.To :: any, share)
	return bodyFrame(at :: any, lane.Yaw, pitch)
end

-- Over the high end between two passes, `seconds` from the top of it (under 0 before), or anywhere on either; and how far
-- through its clip she is.
local function turnFrame(turn: TTurn, quarter: number, seconds: number): (CFrame, number)
	local at, ahead, up, _, clock =
		BossesCore.SwingTurn(turn.Last.From :: any, turn.Last.To :: any, turn.Next.To :: any, quarter, seconds)
	local back, forward = up :: any, ahead :: any
	return CFrame.fromMatrix(at :: any, back:Cross(forward), back, forward), clock
end

-- When her pass began, as she is drawn at `now`.
local function passBegan(queen: TQueen, now: number): number
	local from = queen.PassFrom or now
	return from + queen.Slip * (1 - smooth((now - from) / Tune.SLIP_SECONDS))
end

local function sinceTop(queen: TQueen, turn: TTurn, now: number): number
	-- Told of already, it is the start of the pass she is on.
	return now - (if turn.TopAt == queen.PassFrom then passBegan(queen, now) else turn.TopAt)
end

-- Where she is on her swings at `now`.
local function swinging(queen: TQueen, now: number): CFrame
	local turn = queen.Turn
	if turn then
		local frame = turnFrame(turn, queen.Quarter, sinceTop(queen, turn, now))
		return frame
	end
	local lane = queen.Lane
	if not lane or not queen.PassFrom then return queen.Drawn end
	return swingFrame(lane, (now - passBegan(queen, now)) / queen.PassSeconds)
end

-- When `turn`'s clip is `share` of the way through: it keeps the pace of the pass before it and of the one after.
local function whenIn(turn: TTurn, quarter: number, share: number): number
	local low, high = -1, 1
	for _ = 1, 10 do
		local middle = (low + high) / 2
		local _, clock = turnFrame(turn, quarter, middle)
		if clock < share then
			low = middle
		else
			high = middle
		end
	end
	return turn.TopAt + high
end

-- Her spinnerets: where her thread leaves her; nil once she is dead.
local function spinnerets(api: Types.TApi, boss: Types.TBoss): Vector3?
	if boss.IsDead then return nil end
	local tail = api.BoneFrame(boss, "Tail")
	return if tail then tail:PointToWorldSpace(boss.Kit.Spinnerets or Vector3.zero) else nil
end

-- Cue `name` from where she is, wherever she flies: its beat, or its end, at `at` (the enemy clock).
local function cue(api: Types.TApi, boss: Types.TBoss, queen: TQueen, name: string, at: number, volume: number?)
	local starts = at - redQueenSounds.Build(name)
	local late = math.max(TimeCore.EnemyClock - starts, 0)
	api.Schedule(boss, math.max(starts, TimeCore.EnemyClock), function()
		redQueenSounds.Play(name, queen.Drawn.Position, boss.InstanceId, {
			Skipped = late,
			Volume = volume,
			Follow = queen.Where,
		})
	end)
end

-- A thread of hers leaving her spinnerets.
local function hiss(api: Types.TApi, boss: Types.TBoss)
	local at = spinnerets(api, boss)
	if at then redQueenSounds.Play("ThreadShot", at, boss.InstanceId) end
end

local function threadTo(api: Types.TApi, boss: Types.TBoss, lane: TLane, isUp: boolean?)
	if not isUp then hiss(api, boss) end
	redQueenFx.Shoot(function()
		return spinnerets(api, boss)
	end, BossesCore.SwingAnchor(lane.From :: any, lane.To :: any) :: any, isUp)
end

-- How far up her climb she is at `now` (0 to 1), and how far round she has turned on it.
local function climbed(climb: TClimb, now: number): (number, number)
	local u = math.clamp((now - climb.LeavesAt) / (climb.TopAt - climb.LeavesAt), 0, 1)
	return u, climb.Yaw + climb.Turn * smooth((u - climb.TurnsFrom) / (1 - climb.TurnsFrom))
end

local function turnBetween(from: number, to: number): number
	return math.atan2(math.sin(to - from), math.cos(to - from))
end

-- Carried by `pose` from now on, off the floor for `seconds` (no floor under her legs to reach for).
local function carry(boss: Types.TBoss, queen: TQueen, seconds: number, pose: (now: number) -> CFrame)
	local id = boss.InstanceId
	local legs = EnemiesController.GetLegs(id)
	if legs then spiderLegs.Fly(legs, seconds) end
	local wasCarried = queen.Pose ~= nil
	queen.Pose = pose
	if wasCarried then return end
	EnemiesController.Drive(id, function(now: number): CFrame?
		local own = queen.Pose
		if not own or boss.IsDead then return nil end
		queen.Drawn = own(now)
		return queen.Drawn
	end)
end

-- `clip` of `length` from now over `seconds`, until the next one or stopClip.
local function play(boss: Types.TBoss, queen: TQueen, clip: string, length: number, seconds: number)
	local id = boss.InstanceId
	if queen.Clip then EnemiesController.StopClip(id, queen.Clip, Tune.FADE) end
	queen.Clip = clip
	queen.ClipAt = nil
	EnemiesController.PlayClip(id, clip, {
		Fade = Tune.FADE,
		Speed = length / (seconds + Tune.SPARE),
		IsLooped = true,
	})
end

-- `clip` put where `at` says it is at each moment, for one laid over motions of different paces; it never runs on by
-- itself, or it goes past its last frame and round to its first before the next has her. `isMet`: it takes over just where
-- the last one leaves off, with nothing to blend.
local function lay(boss: Types.TBoss, queen: TQueen, clip: string, isMet: boolean, at: (now: number) -> number)
	local id = boss.InstanceId
	local fade = if isMet then 0 else Tune.FADE
	if queen.Clip then EnemiesController.StopClip(id, queen.Clip, fade) end
	queen.Clip = clip
	queen.ClipAt = at
	local track = EnemiesController.PlayClip(id, clip, { Fade = fade, Speed = 0, IsLooped = true })
	if track then track.TimePosition = math.max(at(TimeCore.EnemyClock), 0) end
end

local function stopClip(boss: Types.TBoss, queen: TQueen, fade: number)
	if queen.Clip then EnemiesController.StopClip(boss.InstanceId, queen.Clip, fade) end
	queen.Clip = nil
	queen.ClipAt = nil
end

-- What her foot `leg` does to the floor as it leaves it or slaps down on it.
local function footOn(api: Types.TApi, boss: Types.TBoss, leg: string)
	local tip = api.BonePosition(boss, `Tip{leg}`)
	if not tip then return end
	local floor = floorUnder(tip + UP * 3)
	if floor then redQueenFx.Foot(floor) end
end

-- ============================== Her show ==============================

-- How much this pass throws: each a little more than the last.
local function powerOf(queen: TQueen): number
	return 1 + Tune.GROWS * math.clamp(queen.Passes - 1, 0, Tune.MOST)
end

-- How much of a pass's sounds is heard, `passes` made before it.
local function heardOf(passes: number): number
	return Tune.HEARD + (1 - Tune.HEARD) * math.clamp(passes / Tune.MOST, 0, 1)
end

-- The share of a pass down `lane` at which her blades find its floor: not every one has any where they first come down.
local function biteShare(lane: TLane): number
	for _, share in BITES_AT do
		local at = BossesCore.SwingPoint(lane.From :: any, lane.To :: any, share) :: any
		local spot = at + lane.Way * BossesCore.SwingTips(share)
		local floor = floorUnder(Vector3.new(spot.X, lane.To.Y + 4, spot.Z))
		if floor and lane.To.Y - TIPS_DEEP - floor.Y <= Tune.IN_FLOOR then return share - TIPS_TOUCH end
	end

	return PASS.RAKE_FROM - TIPS_TOUCH
end

-- Her thread has her weight: each cracks taut harder than the last (ThreadTaut1 to 5).
local function heardTaut(boss: Types.TBoss, queen: TQueen)
	local at = queen.Drawn.Position
	redQueenSounds.Play(`ThreadTaut{math.min(queen.Passes, Tune.MOST) + 1}`, at, boss.InstanceId, {
		Follow = queen.Where,
	})
end

-- The wind of her going up out of a pass, and into the next thread's hiss.
local function hearRise(boss: Types.TBoss, queen: TQueen)
	queen.Rising = redQueenSounds.Play("SwingAway", queen.Drawn.Position, boss.InstanceId, {
		Volume = heardOf(queen.Passes - 1),
		Follow = queen.Where,
	})
end

-- The air she pushes before her, down the lane she drops into, gone by as her blades get to the floor.
local function gustDown(lane: TLane, seconds: number)
	local floor = Vector3.new(lane.From.X, lane.To.Y, lane.From.Z)
	redQueenFx.Gust(floor, lane.Way, ((lane.To - lane.From) * FLAT).Magnitude, seconds * PASS.RAKE_FROM)
end

-- Her eggs of `quarter` (1 to 3) burst: she sinks onto her legs and throws her abdomen up.
local function onEggBurst(api: Types.TApi, boss: Types.TBoss, quarter: number, from: Vector3, tempo: number)
	local queen = queenOf(boss)
	queen.Quarter = math.clamp(quarter, 1, #BossesCore.SWING_PULL)
	local clip = `EggBurst{quarter}`
	play(boss, queen, clip, BURST.LENGTH, BURST.LENGTH * tempo)
	-- Her thread takes the pose over; with no room for a lane she never shoots one, and fights on from the floor.
	api.Schedule(boss, TimeCore.EnemyClock + BURST.LENGTH * tempo + Tune.SPARE, function()
		if queen.Clip == clip then stopClip(boss, queen, 0.25) end
	end)
	redQueenEggs.Burst(boss.InstanceId, quarter, tempo)
	redQueenSounds.Play("EggsRear", api.BonePosition(boss, "Head") or from, boss.InstanceId)
	api.Schedule(boss, TimeCore.EnemyClock + BURST.SINK * tempo, function()
		local floor = floorUnder(from)
		if floor then redQueenFx.Settle(floor) end
		api.Shake(from, Tune.SINK)
	end)
end

-- Up her thread from `from` to the high end over `to`, turned onto her first lane by then: down `yaw`, `length` long.
local function onThreadUp(
	api: Types.TApi,
	boss: Types.TBoss,
	from: Vector3,
	to: Vector3,
	yaw: number,
	length: number,
	seconds: number
)
	local queen = queenOf(boss)
	local first = laneOf(to, to + Vector3.new(math.sin(yaw), 0, math.cos(yaw)) * length)
	queen.Lane = first
	queen.Turn = nil
	queen.Passes = 0
	redQueenFx.SetPower(1)
	local now = TimeCore.EnemyClock
	local swings = boss.Kit.Swings
	local leaves = seconds * (if swings then swings.ThreadLeaves else THREAD.LEAVES / THREAD.TOP)
	-- What she does with her feet down, stretched over the time she has for it.
	local scale = leaves / THREAD.LEAVES
	local here = EnemiesController.GetCFrame(boss.InstanceId)
	local startYaw = if here then math.atan2(here.ZVector.X, here.ZVector.Z) else yaw
	local _, highPitch = BossesCore.SwingPoint(first.From :: any, first.To :: any, 0)
	local topAt = now + seconds
	queen.PassFrom, queen.NextAt = nil, topAt
	local climb: TClimb = {
		LeavesAt = now + leaves,
		TopAt = topAt,
		Yaw = startYaw,
		Turn = turnBetween(startYaw, yaw),
		TurnsFrom = 0,
		PassSeconds = BossesCore.SwingSeconds(first.From :: any, first.To :: any, queen.Quarter),
		IsAimed = false,
	}
	queen.Climb = climb
	-- How far into her first pass she is, told of it yet or not.
	local function fallen(clock: number): number
		if queen.PassFrom then return (clock - passBegan(queen, clock)) / queen.PassSeconds end
		return math.min(clock - topAt, Tune.SLIP_MOST) / climb.PassSeconds
	end
	lay(boss, queen, "ThreadUp", false, function(clock: number): number
		if clock < climb.LeavesAt then return (clock - now) / scale end
		if clock < topAt then return THREAD.LEAVES + (THREAD.TOP - THREAD.LEAVES) * climbed(climb, clock) end
		-- Over the top and on into the first pass, until the pass's own clip has her.
		return THREAD.TOP + PASS.LENGTH * math.clamp(fallen(clock), 0, BossesCore.SWING_TOP)
	end)
	carry(boss, queen, seconds + PASS.LENGTH, function(clock: number): CFrame
		if clock > topAt then return swingFrame(queen.Lane or first, fallen(clock)) end
		local u, turned = climbed(climb, clock)
		local at = BossesCore.ThreadPoint(from :: any, to :: any, u) :: any
		return bodyFrame(at, turned, highPitch * smooth(u))
	end)

	-- Straight up over the high end: the way she will swing is settled only as her feet leave the floor.
	api.Schedule(boss, now + THREAD.SHOOT * scale, function()
		hiss(api, boss)
		redQueenFx.Shoot(function()
			return spinnerets(api, boss)
		end, to + UP * Tune.CLIMB_HIGH)
	end)
	api.Schedule(boss, now + THREAD.TAUT * scale, function()
		redQueenFx.Catch(0.8)
		redQueenSounds.Play("ThreadHoist", queen.Drawn.Position, boss.InstanceId)
		api.Shake(from, Tune.CAUGHT)
	end)
	cue(api, boss, queen, "Snatched", now + leaves)
	for _, foot in THREAD.FEET do
		api.Schedule(boss, now + foot.At * scale, function()
			footOn(api, boss, foot.Leg)
		end)
	end
	api.Schedule(boss, now + leaves, function()
		local floor = floorUnder(from)
		if floor then redQueenFx.Leave(floor) end
	end)
end

-- One pass of `seconds` down the lane from `from` to `to`, told as she passes its high end, `gone` seconds ago.
local function onSwing(api: Types.TApi, boss: Types.TBoss, from: Vector3, to: Vector3, seconds: number, gone: number)
	local queen = queenOf(boss)
	local lane = laneOf(from, to)
	local now = TimeCore.EnemyClock - gone
	queen.Lane = lane
	queen.PassFrom, queen.PassSeconds = now, seconds
	local slip = (queen.NextAt or now) - now
	queen.Slip = if math.abs(slip) < Tune.SLIP_MOST then slip else 0
	queen.NextAt = nil
	queen.HasPassed, queen.IsMissHeard = false, false
	queen.Passes += 1
	redQueenFx.SetPower(powerOf(queen))
	local turn = queen.Turn
	if turn then
		turn.Next, turn.TopAt = lane, now
	else
		-- Straight off her climb; shown to somebody only now, in the middle of her swings, or climbing still on the thread
		-- she went up by, this pass's own is up already.
		local climb, isHeld = queen.Climb, redQueenFx.IsHeld()
		if not isHeld or (climb and not climb.IsAimed) then
			threadTo(api, boss, lane, true)
			if isHeld then redQueenFx.Drop(Tune.LET_GO) end
		end
		queen.Climb = nil
		gustDown(lane, seconds)
	end
	carry(boss, queen, seconds * 1.5, function(clock: number): CFrame
		return swinging(queen, clock)
	end)

	queen.Rising = nil
	-- Up out of a lane that gave her blades no floor.
	api.Schedule(boss, now + seconds * PASS.RAKE_TO, function()
		if queen.PassFrom == now and not queen.IsRaking and not queen.Rising then hearRise(boss, queen) end
	end)

	-- What brought her over the top has her until she falls.
	api.Schedule(boss, now + seconds * BossesCore.SWING_TOP, function()
		if queen.PassFrom ~= now then return end
		queen.Turn = nil
		lay(boss, queen, "SwingPass", true, function(clock: number): number
			return PASS.LENGTH * math.min((clock - passBegan(queen, clock)) / seconds, 1)
		end)
	end)
end

-- Still on her way up when her first lane is settled, `lane`: she turns onto it from as she is now, and shoots its thread.
local function aimClimb(api: Types.TApi, boss: Types.TBoss, queen: TQueen, climb: TClimb, lane: TLane)
	local now = TimeCore.EnemyClock
	local u, yaw = climbed(climb, now)
	queen.Lane = lane
	climb.Yaw, climb.Turn, climb.TurnsFrom = yaw, turnBetween(yaw, lane.Yaw), math.min(u, 0.9)
	climb.PassSeconds = BossesCore.SwingSeconds(lane.From :: any, lane.To :: any, queen.Quarter)
	climb.IsAimed = true
	threadTo(api, boss, lane)
	api.Schedule(boss, math.max(climb.TopAt - Tune.CLIMB_TAKES, now), function()
		redQueenFx.Catch(0.8)
		heardTaut(boss, queen)
		api.Shake(queen.Drawn.Position, Tune.CAUGHT, 0.6)
	end)
	api.Schedule(boss, climb.TopAt, function()
		redQueenFx.Drop(Tune.LET_GO)
		redQueenSounds.Play("ThreadSlack", queen.Drawn.Position, boss.InstanceId)
	end)
	cue(api, boss, queen, "SwingWind", climb.TopAt + climb.PassSeconds * biteShare(lane), heardOf(0))
end

-- Her next lane is chosen, from the high end over `from` to `to`: she takes its thread while the last one still holds her,
-- lets that go at the very top, and is round onto the new one, by the shorter way, as she falls into it.
local function onSwingAim(api: Types.TApi, boss: Types.TBoss, from: Vector3, to: Vector3)
	local queen = queenOf(boss)
	local climb = queen.Climb
	if climb and not queen.PassFrom then
		aimClimb(api, boss, queen, climb, laneOf(from, to))
		return
	end
	local last, passFrom = queen.Lane, queen.PassFrom
	-- Shown her only now: the pass she comes to tells the rest.
	if not last or not passFrom then return end
	local lane = laneOf(from, to)
	local round = math.deg(turnBetween(last.Yaw, lane.Yaw))
	local size = if math.abs(round) < TURN.WIDE_FROM then TURN.NARROW else TURN.WIDE
	local turn: TTurn = {
		Last = last,
		Next = lane,
		TopAt = passFrom + queen.PassSeconds,
		Clip = `SwingTurn{if round >= 0 then "L" else "R"}{size}`,
	}
	local quarter = queen.Quarter
	queen.Turn = turn
	queen.NextAt = turn.TopAt

	api.Schedule(boss, turn.TopAt - queen.PassSeconds * BossesCore.SWING_TOP, function()
		if queen.Turn ~= turn then return end
		lay(boss, queen, turn.Clip, true, function(clock: number): number
			local _, share = turnFrame(turn, quarter, sinceTop(queen, turn, clock))
			return TURN.LENGTH * share
		end)
	end)
	api.Schedule(boss, whenIn(turn, quarter, TURN.SHOOT), function()
		threadTo(api, boss, lane)
	end)
	api.Schedule(boss, whenIn(turn, quarter, TURN.TAKES), function()
		redQueenFx.Catch(1)
		heardTaut(boss, queen)
		api.Shake(queen.Drawn.Position, Tune.CAUGHT, 0.7 * powerOf(queen))
	end)
	api.Schedule(boss, turn.TopAt, function()
		redQueenFx.Drop(Tune.LET_GO)
		redQueenSounds.Play("ThreadSlack", queen.Drawn.Position, boss.InstanceId)
	end)
	local nextSeconds = BossesCore.SwingSeconds(from :: any, to :: any, quarter)
	cue(api, boss, queen, "SwingWind", turn.TopAt + nextSeconds * biteShare(lane), heardOf(queen.Passes))
	api.Schedule(boss, whenIn(turn, quarter, TURN.FALLS), function()
		gustDown(lane, queen.PassSeconds)
	end)
end

-- Up off the floor at `to`, from `upAt` on.
local function getUp(api: Types.TApi, boss: Types.TBoss, queen: TQueen, to: Vector3, upAt: number)
	api.Schedule(boss, upAt, function()
		stopClip(boss, queen, Tune.FADE)
		EnemiesController.PlayClip(boss.InstanceId, "GetUp", { Fade = Tune.FADE })
		redQueenSounds.Play("GetsUp", api.BonePosition(boss, "Thorax") or to, boss.InstanceId)
	end)
	api.Schedule(boss, upAt + GET_UP.SPRINGS, function()
		local floor = floorUnder(to)
		if floor then redQueenFx.Settle(floor) end
	end)
	api.Schedule(boss, upAt + GET_UP.LANDS, function()
		for _, leg in BLADES do
			footOn(api, boss, leg)
		end
		api.Shake(to, Tune.STEP)
	end)
end

-- Her thread gives with her Root at `from`: down onto her belly, along the floor to `to` in `seconds`, and dazed there
-- for `daze` before she gets up.
local function onSwingFall(
	api: Types.TApi,
	boss: Types.TBoss,
	from: Vector3,
	to: Vector3,
	seconds: number,
	daze: number
)
	local queen = queenOf(boss)
	local now = TimeCore.EnemyClock
	local lane = queen.Lane or laneOf(from, to)
	local flung = (to - from) * FLAT
	local way = if flung.Magnitude > 1e-3 then flung.Unit else lane.Way
	queen.SkidWay = way
	-- From where her thread has her this instant: from where she was last drawn, she hung still for a frame.
	local off = swinging(queen, now).Position - from
	if off.Magnitude > Tune.FAR_OFF then off = Vector3.zero end
	queen.PassFrom = nil
	queen.Turn = nil
	local scale = seconds / BossesCore.FALL_REST
	play(boss, queen, "SwingFall", FALL.LENGTH, FALL.LENGTH * scale)
	carry(boss, queen, BossesCore.FALL_CRASH * scale, function(clock: number): CFrame
		local age = clock - now
		-- Turned round to her left as she goes: she lies, and gets up, so.
		local at, pitch, turn = BossesCore.SwingFallPoint(from :: any, to :: any, math.min(age, seconds) / scale)
		return bodyFrame((at :: any) + off * (1 - smooth(age / Tune.SETTLE_IN)), lane.Yaw + turn, pitch)
	end)
	redQueenFx.Part(spinnerets(api, boss) or from, function()
		return spinnerets(api, boss)
	end)
	api.Shake(from, Tune.GIVES)
	redQueenSounds.Fade(queen.Raking, Tune.RAKE_FADE)
	redQueenSounds.Fade(queen.Rising, Tune.RAKE_FADE)
	queen.Raking, queen.Rising, queen.IsRaking, queen.RakeLeftAt = nil, nil, false, nil
	redQueenSounds.Play("ThreadGives", from, boss.InstanceId)

	local crashAt, restAt = now + BossesCore.FALL_CRASH * scale, now + seconds
	cue(api, boss, queen, "Falls", crashAt)
	api.Schedule(boss, crashAt, function()
		-- Her left shoulder first.
		local root = api.BonePosition(boss, "Coxa1_L") or queen.Drawn.Position
		api.Shake(root, Tune.CRASH)
		redQueenSounds.Play("Crash", root, boss.InstanceId)
		redQueenSounds.Play("Skid", root, boss.InstanceId, {
			Follow = queen.Where,
		})
		queen.SkidFrom, queen.SkidTo = crashAt, restAt
		queen.HeapOwed = 0
		queen.LastAt = nil
		local floor, normal, color = floorUnder(root + UP * 2)
		if floor then redQueenFx.Crash(floor, normal, color, way) end
	end)
	api.Schedule(boss, crashAt + FALL.BELLY * scale, function()
		local belly = queen.Drawn.Position
		local floor = floorUnder(belly + UP * 2)
		if floor then redQueenFx.Belly(floor) end
		api.Shake(belly, Tune.BELLY)
	end)
	for _, slap in FALL.SLAPS do
		api.Schedule(boss, crashAt + slap.After * scale, function()
			footOn(api, boss, slap.Leg)
			api.Shake(queen.Drawn.Position, Tune.STEP)
		end)
	end
	api.Schedule(boss, restAt, function()
		queen.SkidFrom = nil
		redQueenFx.Settle(to + way * Tune.PLOUGH_AHEAD)
		api.Shake(to, Tune.SETTLE)
		spiderSounds.Play("Daze", api.BonePosition(boss, "Head") or to, boss.InstanceId)
		spiderFx.Daze(function()
			return if boss.IsDead then nil else api.BonePosition(boss, "Head")
		end, daze)
	end)
	local dazedAt = now + FALL.LENGTH * scale
	for slipsAt = dazedAt + DAZED.SLIPS, restAt + daze, DAZED.LENGTH do
		api.Schedule(boss, slipsAt, function()
			footOn(api, boss, DAZED.LEG)
			redQueenSounds.Play("DazeSlip", api.BonePosition(boss, `Tip{DAZED.LEG}`) or to, boss.InstanceId)
		end)
	end
	api.Schedule(boss, dazedAt, function()
		stopClip(boss, queen, 0.15)
		queen.Clip = "Dazed"
		EnemiesController.PlayClip(boss.InstanceId, "Dazed", { Fade = 0.15, IsLooped = true })
	end)
	api.Schedule(boss, restAt + Tune.HOLD, function()
		queen.Pose = nil
		redQueenFx.Shadow(nil, 0)
	end)

	getUp(api, boss, queen, to, restAt + daze)
end

-- Shot down to her next line as she lies: up now, whatever was left of her daze.
local function onWake(api: Types.TApi, boss: Types.TBoss, at: Vector3)
	local queen = queenOf(boss)
	table.clear(boss.Timeline)
	-- (The stars go with it.)
	spiderFx.LetGo()
	queen.Pose, queen.SkidFrom = nil, nil
	redQueenFx.Shadow(nil, 0)
	getUp(api, boss, queen, at, TimeCore.EnemyClock)
end

-- ============================== Each frame ==============================

-- Going by whoever this client watches at `speed`: the push of her on them, once a pass, heard coming.
local function passBy(api: Types.TApi, boss: Types.TBoss, queen: TQueen, lane: TLane, at: Vector3, speed: number)
	if queen.HasPassed then return end
	local focus = Workspace.CurrentCamera.Focus.Position
	local off = (focus - at) * FLAT
	local along = off:Dot(lane.Way)
	local aside = off - lane.Way * along
	local isNear = math.abs(along) < speed * redQueenSounds.Build("Miss") and aside.Magnitude < Tune.MISS_FAR
	if isNear and not queen.IsMissHeard then
		queen.IsMissHeard = true
		redQueenSounds.Play("Miss", at, boss.InstanceId, {
			Volume = 1 - (1 - Tune.MISS_KEEPS) * aside.Magnitude / Tune.MISS_FAR,
			Follow = queen.Where,
		})
	end
	if along > 0 then return end
	queen.HasPassed = true
	-- Behind her from the start of the pass, she never went by them.
	if along < -8 or aside.Magnitude > Tune.MISS_FAR then return end
	local floor = floorUnder(focus + UP * 2)
	if floor and aside.Magnitude > 1 then redQueenFx.Miss(floor, aside.Unit, lane.Way) end
	api.Shake(focus, Tune.MISS, (1 - aside.Magnitude / Tune.MISS_FAR) * powerOf(queen))
end

-- How fast she goes this frame, on what is drawn with her: the load on her thread and her blades' streaks.
local function drawSpeed(api: Types.TApi, boss: Types.TBoss, lane: TLane, at: Vector3, speed: number, dt: number)
	local anchor = BossesCore.SwingAnchor(lane.From :: any, lane.To :: any) :: any
	local pull = 1 + speed * speed / math.max((anchor - at).Magnitude, 1) / Tune.GRAVITY
	redQueenFx.Load(lane.Way * -math.min(speed / Tune.FASTEST, 1), pull, dt)
	local isFast = speed >= redQueenFx.STREAK
	for index, name in BLADES do
		local root = if isFast then api.BonePosition(boss, `Tarsus{name}`) else nil
		redQueenFx.Streak(index, root, if root then api.BonePosition(boss, `Tip{name}`) else nil)
	end
end

-- Both her blades are one sound: a bite as the first goes in, the rake for as long as either is in, a tearing as the last
-- comes out.
local function hearBlades(boss: Types.TBoss, queen: TQueen)
	local isIn = queen.Blades["1_L"].IsIn or queen.Blades["1_R"].IsIn
	if isIn then queen.RakeLeftAt = nil end
	if isIn == queen.IsRaking then return end
	local now = TimeCore.EnemyClock
	if not isIn and now - passBegan(queen, now) < PASS.HOLLOWS_TO * queen.PassSeconds then
		queen.RakeLeftAt = queen.RakeLeftAt or now
		if now - (queen.RakeLeftAt or now) < Tune.HOLLOW then return end
	end
	queen.IsRaking, queen.RakeLeftAt = isIn, nil
	local id, at, heard = boss.InstanceId, queen.Drawn.Position, heardOf(queen.Passes - 1)
	if not isIn then
		redQueenSounds.Fade(queen.Raking, Tune.RAKE_FADE)
		queen.Raking = nil
		redQueenSounds.Play("RakeOut", at, id, { Volume = heard })
		hearRise(boss, queen)
		return
	end
	redQueenSounds.Play("BladesBite", at, id, { Volume = heard })
	queen.Raking = redQueenSounds.Play("Rake", at, id, {
		Volume = heard,
		Follow = queen.Where,
	})
end

-- Her blades through the floor this frame, each stretch of a cut laid as it is long enough.
local function rake(api: Types.TApi, boss: Types.TBoss, queen: TQueen, lane: TLane, speed: number)
	local now = TimeCore.EnemyClock
	for _, name in BLADES do
		local tip = api.BonePosition(boss, `Tip{name}`)
		if not tip then continue end
		local blade = queen.Blades[name]
		-- Looked for from over it: a blade in the floor is under it.
		local floor, normal, color = floorUnder(tip + UP * 4)
		if not floor or tip.Y - floor.Y > Tune.IN_FLOOR then
			-- Over a step down it is off the floor for a frame or two, and not out of it.
			if blade.IsIn and now - (blade.OffAt or now) < Tune.STEP_OVER then
				blade.OffAt = blade.OffAt or now
				continue
			end
			if blade.IsIn then
				redQueenFx.Bite(blade.From or tip, lane.Way, true)
				api.Shake(tip, Tune.OUT, powerOf(queen))
			end
			blade.IsIn, blade.From, blade.OffAt = false, nil, nil
			continue
		end
		blade.OffAt = nil

		local from = blade.From
		if not blade.IsIn or not from then
			-- Hanging by a ledge at her high end she only touches it.
			if speed < Tune.BITES then continue end
			blade.IsIn, blade.From = true, floor
			redQueenFx.Bite(floor, lane.Way, false)
			api.Shake(floor, Tune.BITE, powerOf(queen))
			continue
		end
		redQueenFx.Grind(floor, lane.Way)
		if (floor - from).Magnitude < Tune.FURROW then continue end
		spiderFx.Furrow(from, floor, normal, color)
		blade.From = floor
		if now - queen.ShookAt < Tune.SHAKE_EVERY then continue end
		queen.ShookAt = now
		api.Shake(floor, Tune.RAKING, powerOf(queen))
	end
end

local function skid(api: Types.TApi, queen: TQueen, travelled: number)
	local from = queen.SkidFrom
	if not from then return end
	local now = TimeCore.EnemyClock
	local share = math.clamp((now - from) / math.max(queen.SkidTo - from, 1e-3), 0, 1)
	queen.HeapOwed += travelled
	local floor, _, color = floorUnder(queen.Drawn.Position + queen.SkidWay * Tune.PLOUGH_AHEAD + UP * 4)
	if not floor then return end
	queen.HeapOwed = redQueenFx.Plough(floor, color, queen.SkidWay, share, queen.HeapOwed)
	if now - queen.ShookAt < Tune.SHAKE_EVERY then return end
	queen.ShookAt = now
	api.Shake(floor, Tune.SKID, 1 - share * 0.6)
end

-- ============================== What BossController asks ==============================

function RedQueen.Is(boss: Types.TBoss): boolean
	return boss.Kit.Swings ~= nil
end

-- An attack of hers begun (its clip already playing): at the end of the Haul her blades come down as the Scythe Cross's
-- do. False: it is one she shares.
function RedQueen.OnAttack(
	api: Types.TApi,
	boss: Types.TBoss,
	attack: TData.TEnemyAttack,
	from: Vector3,
	yaw: number,
	tempo: number
): boolean
	if attack.AnimationName ~= "Haul" then return false end
	Spider.Blades(api, boss, attack, from, yaw, tempo)
	return true
end

-- One of her own moves (EBossMoves 28 to 36).
function RedQueen.OnMove(
	api: Types.TApi,
	boss: Types.TBoss,
	move: number,
	index: number,
	from: Vector3,
	to: Vector3,
	value: number,
	tempo: number
)
	local id = boss.InstanceId
	if move == EBossMoves.EggBurst then
		onEggBurst(api, boss, index, from, tempo)
	elseif move == EBossMoves.EggThrown then
		redQueenEggs.Throw(id, index, from, to, value, math.round(tempo))
	elseif move == EBossMoves.EggsGrown then
		redQueenEggs.Grow(id, value)
	elseif move == EBossMoves.ThreadUp then
		onThreadUp(api, boss, from, to, tempo, index, value)
	elseif move == EBossMoves.SwingAim then
		onSwingAim(api, boss, from, to)
	elseif move == EBossMoves.Swing then
		onSwing(api, boss, from, to, value, tempo)
	elseif move == EBossMoves.SwingFall then
		onSwingFall(api, boss, from, to, value, tempo)
	elseif move == EBossMoves.Wake then
		onWake(api, boss, from)
	elseif move == EBossMoves.HaulTaut then
		redQueenHaul.Taut(id, math.round(tempo), to, value)
	elseif move == EBossMoves.Hauled then
		redQueenHaul.Haul(id, index, math.round(tempo), from, to, value)
	end
end

-- She broke off the move she was in: the webs she had taken up let go of, and whoever she was dragging.
function RedQueen.BreakOff(boss: Types.TBoss)
	redQueenHaul.Clear(boss.InstanceId)
	local queen = queens[boss.InstanceId]
	if not queen then return end
	queen.Clip, queen.ClipAt, queen.Pose = nil, nil, nil
end

-- One of the young holding her shield is gone, `at` its feet: what it held goes out of it.
function RedQueen.OnYoungGone(at: Vector3)
	local chest = at + UP * Tune.YOUNG_CHEST
	creatureFx.Burst("Glow", 1, chest)
	creatureFx.Burst("Bone", 10, chest)
end

-- What is knocked off her: her brass, her plum shell and her steel (she has no bone to lose, and no red comes off her).
RedQueen.SHELL =
	table.freeze({ Color3.fromRGB(226, 176, 74), Color3.fromRGB(122, 88, 112), Color3.fromRGB(150, 160, 184) }) :: any
RedQueen.SHIELD_SIZE = Tune.SHIELD_SIZE
-- How big the bursts of its coming and breaking are, of the kit's own; bare, too (trexFx.SetBare): the rings were a red
-- board across the view, and their light on the floor a pink warning.
RedQueen.SHIELD_BURST = 0.7

-- The middle of her shield, round all of her on the floor and in the air.
function RedQueen.ShieldCenter(api: Types.TApi, boss: Types.TBoss): Vector3?
	local thorax, abdomen = api.BonePosition(boss, "Thorax"), api.BonePosition(boss, "Abdomen")
	return if thorax and abdomen then thorax:Lerp(abdomen, Tune.SHIELD_BACK) else thorax
end

-- Once a frame while she is there, `dt` of the enemies' time since the last, after her bones are posed.
function RedQueen.Step(api: Types.TApi, boss: Types.TBoss, dt: number)
	-- What the next frame will be: after one long hitch, no longer than those before it, or her pose runs on and steps back.
	local nextDt = math.min(dt, if lastDt > 0 then lastDt * 1.5 else dt)
	lastDt = dt
	quietFor = 0
	spiderFx.SetSilk(SILK)
	spiderFx.Warm()
	local id = boss.InstanceId
	local loaded = clipsOn[id] or 0
	if loaded < #CLIPS and EnemiesController.LoadClip(id, CLIPS[loaded + 1]) then clipsOn[id] = loaded + 1 end
	redQueenEggs.Step(id, EnemiesController.GetModel(id), api.HealthShare(boss), dt)
	redQueenHaul.Step(id, dt)
	redQueenFx.Step(dt)
	redQueenSounds.Step()
	local queen = queens[id]
	redQueenFx.Lamp(api.BonePosition(boss, "Abdomen"), dt)
	if not queen or not queen.Pose or dt <= 0 then return end

	local clipAt = queen.ClipAt
	local track = if clipAt and queen.Clip then EnemiesController.GetTrack(id, queen.Clip) else nil
	-- Her bones are posed by it in the next frame, so it is put where she will be then; at its very end a loop is back at
	-- its start.
	if clipAt and track then
		track.TimePosition = math.clamp(clipAt(TimeCore.EnemyClock + nextDt), 0, track.Length - Tune.CLIP_END)
	end

	local lane = queen.Lane
	local at, last = queen.Drawn.Position, queen.LastAt
	queen.LastAt = at
	local under = floorUnder(at + UP * 2)
	local isUp = queen.SkidFrom == nil and under ~= nil and at.Y - under.Y > 1
	redQueenFx.Shadow(if isUp then under else nil, if under then at.Y - under.Y else 0)
	if not lane or not last then return end
	local travelled = ((at - last) * FLAT).Magnitude
	skid(api, queen, travelled)
	if not queen.PassFrom then return end

	local speed = (at - last).Magnitude / dt
	drawSpeed(api, boss, lane, at, speed, dt)
	rake(api, boss, queen, lane, speed)
	hearBlades(boss, queen)
	passBy(api, boss, queen, lane, at, speed)
	if not under then return end
	redQueenFx.Wind(queen.Wind, at + UP * 4, under, lane.Way, travelled / dt, travelled)
end

-- Once a frame with none of her there: what she let go of falls to its end, then the kit has its white silk back. Nothing at
-- all in a match without her.
function RedQueen.StepAfter(dt: number)
	if quietFor >= Tune.QUIET then return end
	redQueenFx.Step(dt)
	redQueenSounds.Step()
	redQueenFx.Lamp(nil, dt)
	local isHauling, isFlying = redQueenHaul.StepAfter(dt), redQueenEggs.StepAfter(dt)
	if isHauling or isFlying or redQueenFx.IsBusy() then
		quietFor = 0
		return
	end
	spiderFx.SetSilk(nil)
	quietFor += dt
end

-- Dead, taken by a story scene, or gone: her thread, her eggs and whoever she held are let go of.
function RedQueen.Release(boss: Types.TBoss)
	local id = boss.InstanceId
	redQueenFx.LetGo()
	redQueenEggs.Clear(id)
	redQueenHaul.Clear(id)
	queens[id] = nil
	clipsOn[id] = nil
end

-- What she throws built a few pieces a call while the way leads to her (`isHere`: spiderFx.WarmAhead): true once it is.
function RedQueen.Warm(isHere: boolean): boolean
	spiderFx.SetSilk(SILK)
	local hasSilk = spiderFx.WarmAhead(isHere)
	-- Another Queen may be in the arena while this one is built.
	spiderFx.SetSilk(nil)
	return hasSilk and spiderFx.WarmFloor() and creatureFx.WarmFloor() and redQueenEggs.Warm()
end

return RedQueen
