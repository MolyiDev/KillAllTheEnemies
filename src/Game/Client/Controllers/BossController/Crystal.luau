-- The Crystal T-Rex's fight as this client plays it (BossController routes it here): his own moves (the club's swing, the
-- rain, the breath, the pull) thrown off his body at their clips' own beats, his ambushes in and out of the floor, his
-- armor cracking and breaking off him, his crystals standing in the floor and dragged home, and his heart, which beats
-- from the first and, bare, times him. His bite, charge, dive and executions are the T-Rex's (init, Execution). Every
-- spot is the server's, so the effect lands on the warning. His look is Utils/crystalRexLook, his loose crystals
-- crystalRexStones, his effects crystalRexFx, his voice crystalRexSounds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EnemiesController = require(script.Parent.Parent.EnemiesController)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)
local creatureFx = require(script.Parent.Parent.Parent.Utils.creatureFx)
local crystalRexFx = require(script.Parent.Parent.Parent.Utils.crystalRexFx)
local crystalRexLook = require(script.Parent.Parent.Parent.Utils.crystalRexLook)
local crystalRexSounds = require(script.Parent.Parent.Parent.Utils.crystalRexSounds)
local crystalRexStones = require(script.Parent.Parent.Parent.Utils.crystalRexStones)
local trexSounds = require(script.Parent.Parent.Parent.Utils.trexSounds)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EBossMoves = require(ReplicatedStorage.Types.Enums.EBossMoves)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Types)

local Crystal = {}

local UP = Vector3.yAxis
local floorUnder = trexFx.FloorUnder

-- Seconds into HeartWalk each foot lands (left, right).
Crystal.HEART_STEPS = table.freeze({ 0, 0.4 })

-- His clips' beats (Assets/models/Bosses/TRex/story/STATUS.md), in their own seconds.
local SWING = table.freeze({
	LENGTH = 3.8,
	WIND = 1.5,
	IMPACT = 1.7,
	ARC_END = 1.9,
	THUD = 2.27,
	-- The club held up shaking: crystals rattled off it.
	RATTLES = table.freeze({ 0.95, 1.18, 1.38 }),
	STEPS = table.freeze({
		{ Side = "l", At = 0.52 },
		{ Side = "r", At = 0.9 },
		{ Side = "l", At = 1.22 },
		{ Side = "r", At = 2.05 },
		{ Side = "l", At = 2.4 },
		{ Side = "r", At = 2.76 },
		{ Side = "l", At = 3.1 },
	}),
})
local RAIN = table.freeze({ LIFT = 0.3, SLAM = 1.35, THROW = 1.44, RATTLES = table.freeze({ 0.7, 0.92, 1.1 }) })
local BREATH = table.freeze({
	STEP = 0.46,
	BRACE = 0.8,
	DRAW = 0.88,
	START = 1.55,
	END = 3.2,
	SNAP = 3.3,
	SAG = 3.55,
	HOME = table.freeze({ { Side = "l", At = 4.02 }, { Side = "r", At = 4.36 } }),
})
local PULL = table.freeze({
	BEATS = table.freeze({ 0.8, 1.62, 2.34, 2.96 }),
	-- How hard each throws his heart, the standing crystals, and how much further out of the floor they stand after.
	SWELLS = table.freeze({ 0.12, 0.14, 0.15, 0.15 }),
	KNOCKS = table.freeze({ 0.35, 0.55, 0.8, 1.15 }),
	RISEN = table.freeze({ 0.13, 0.2, 0.3, 0.42 }),
	HAUL = 3.48,
	HIT = 3.92,
	ROAR = 4.62,
	STEPS = table.freeze({
		{ Side = "l", At = 0.38 },
		{ Side = "r", At = 0.68 },
		{ Side = "r", At = 4.24 },
		{ Side = "l", At = 5.52 },
		{ Side = "r", At = 5.82 },
	}),
})
local AMBUSH = table.freeze({
	STIRS = table.freeze({ { Before = 0.7, Size = 0.3 }, { Before = 0.32, Size = 0.4 } }),
	TELLS = table.freeze({ { At = 0.02, Size = 0.65 }, { At = 0.2, Size = 0.85 }, { At = 0.4, Size = 1.1 } }),
	LAND = 1.02,
	HOME = table.freeze({ { Side = "l", At = 2.28 }, { Side = "r", At = 2.64 } }),
	ROAR = 1.8,
	-- The sand running off him as he comes up, and shaken off his back after.
	SHEDS = table.freeze({ 0.68, 0.82, 0.98, 1.15, 1.95, 2.12, 2.28 }),
	-- Going: his crown driven in like a pick, his legs raking him after it, the club last, straight up over the hole.
	BITE = 0.74,
	RAKES = table.freeze({ { Side = "ToeR", At = 1.14 }, { Side = "ToeL", At = 1.34 } }),
	DIGS = table.freeze({ { At = 1, Size = 0.7 }, { At = 1.35, Size = 0.9 }, { At = 1.7, Size = 0.8 } }),
	POURS = table.freeze({ 1.62, 1.8, 1.98, 2.16 }),
})
local STAGGER = table.freeze({
	BREAK = 0.05,
	-- The slip as he tries to rise too soon: the strain, and down again.
	SLIP_FROM = 1.65,
	SLIP = 2.19,
	UP_FROM = 2.6,
	SHAKE = 3.46,
	-- He runs after his own weight before he falls (heard in StaggerFall), and stands up on his feet one at a time.
	STUMBLES = table.freeze({
		Tail = table.freeze({ { Side = "ToeL", At = 0.34 }, { Side = "ToeR", At = 0.6 } }),
		Back = table.freeze({ { Side = "ToeL", At = 0.48 }, { Side = "ToeR", At = 0.7 } }),
		Head = table.freeze({ { Side = "ToeR", At = 0.38 }, { Side = "ToeL", At = 0.66 } }),
	}) :: { [string]: { { Side: string, At: number } } },
	STEPS = table.freeze({ { Side = "r", At = 3.2 }, { Side = "l", At = 3.5 } }),
	-- Caught in a run he is carried on this long.
	CARRY = 0.5,
})

local Tune = table.freeze({
	-- Shakes (magnitude, seconds[, kick]), as BossController's.
	SWING = { 2.4, 0.45, 0.4 },
	THUD = { 1.8, 0.4, 0.25 },
	SLAM = { 3.4, 0.5, 0.5 },
	BRACE = { 1.6, 0.35, 0.2 },
	POUR = { 2.6, 0.45, 0.35 },
	POURING = { 0.8, 0.3 },
	STEP = { 0.8, 0.3, 0.05 },
	LAND = { 3.2, 0.5, 0.45 },
	RISE = { 4.6, 0.6, 0.7 },
	TELL = { 1.4, 0.3, 0.15 },
	CRACK = { 2.2, 0.4, 0.3 },
	BREAK = { 4.8, 0.65, 0.7 },
	FALL = { 4, 0.6, 0.6 },
	SLIP = { 1.6, 0.4, 0.2 },
	ROAR = { 3.4, 1, 0.4 },
	BEAT = { 0.9, 0.25, 0.08 },
	OPEN = { 3, 0.6, 0.4 },
	TAKEN = { 1.2, 0.25, 0.12 },
	STONE = { 0.8, 0.22, 0.08 },
	-- The swing's crystals leave the club's arc this far out and this high.
	FAN_FROM = 18,
	FAN_UP = 3,
	-- What his crystals fall at: the club's are flung flat, the rain's go up and over, a broken piece's in between.
	FLAT_FALL = 77,
	RAIN_FALL = 131,
	BURST_FALL = 100,
	-- The turn onto his aim before a swing, and onto the way he falls.
	AIM_TURN = 0.22,
	FALL_TURN = 0.18,
	-- The stream meets the floor this far out (the server's rows are at 27, its warning ends at 30), this long after it
	-- leaves his throat, and never nearer the warning's sides than this (degrees off his facing).
	POUR_REACH = 26,
	POUR_FLIGHT = 0.25,
	POUR_EDGE = 43,
	-- His roar's breath out of a mouth this far ahead of the jaw bone.
	MOUTH_AHEAD = 2,
	-- What the server says he wears is put on this long after it changes: the move that shows it comes with it.
	DRESS_AFTER = 0.12,
	-- The armored heart's own two-stroke beat: every REST_BEAT seconds.
	REST_BEAT = 1.1,
	-- The bare heart's beat as its clips have it, and how much of a change of pace is worth a write.
	CLIP_BEAT = 0.8,
	PACE_STEP = 0.03,
	-- The club dragged on, this long before each foot lands, and his breath, this far into his Idle.
	DRAGS = table.freeze({ 0.38, 1.18 }),
	BREATHES_AT = 0.7,
	-- The charge's crystals are only at its end: their cue, made for a whole run of them, from this second on.
	SPIKES_FROM = 1.1,
	-- His roar's size over a floor of circles: at the T-Rex's own its light covers them all.
	ROAR_SIZE = 0.6,
	-- The pull's crystals get to him this much closer together than the server's word has it: they cross their lines as
	-- those land, never over a floor whose warning is gone.
	TAKEN_CLOSER = 0.45,
	-- The pull's crystals leave the floor over this long.
	TEARS_OVER = 0.08,
	-- The breath's stop is not a cut.
	POUR_FADE = 0.12,
})

-- Spots on him, in a bone's frame at the size he is played (moves/kit.py): the club's middle and its two edges as it is
-- swung, his throat between palate and tongue, the crystals of each piece.
local CLUB = { Bone = "Tail3", At = Vector3.new(-0.578, 1.299, -4.776) }
local CLUB_NEAR = Vector3.new(-0.578, 1, -0.6)
local CLUB_FAR = Vector3.new(-0.578, 1.6, -8.6)
local THROAT_HEAD = Vector3.new(-0.578, -3.958, 1.024)
local THROAT_JAW = Vector3.new(-0.578, 0.062, 0.563)
type TSpot = { Bone: string, At: Vector3 }
local PIECE_SPOTS: { [string]: { TSpot } } = table.freeze({
	Tail = table.freeze({ CLUB, { Bone = "Tail2", At = Vector3.new(-0.578, 2, -1) } }),
	Back = table.freeze({
		{ Bone = "Belly", At = Vector3.new(-0.578, 6.44, 2.5) },
		{ Bone = "Hips", At = Vector3.new(-0.578, 4.44, -1.875) },
		{ Bone = "Chest", At = Vector3.new(-0.578, 6.834, 2.831) },
	}),
	Head = table.freeze({
		{ Bone = "Head", At = Vector3.new(-0.578, 1.417, 0.274) },
		{ Bone = "Head", At = Vector3.new(-0.578, 0.667, 3.399) },
	}),
}) :: any

-- What this client keeps of him past BossController's own.
type TRex = {
	-- What he was last dressed as, and when what the server says began to differ.
	Worn: number,
	DiffersFrom: number,
	-- His rig, kept past his row (a corpse's heart rides it still), and the one the bare heart's gait was last given to.
	Model: Model?,
	GaitOf: Model?,
	-- His move now, its clip's start and how many times as long as authored it runs.
	Move: string?,
	MoveAt: number,
	Tempo: number,
	-- On the floor, his armor just broken, until then.
	DownUntil: number,
	-- The bare heart: the last beat that threw a ring, how long one takes, and how many this client has shown since.
	BeatFrom: number,
	BeatEvery: number,
	BeatsShown: number,
	-- Where it is this frame.
	HeartAt: Vector3?,
	-- Beats of its own a move throws: when, and how much bigger it is at its height.
	Swells: { { At: number, Size: number } },
	-- Going under for good: he is not drawn once he is.
	IsGone: boolean,
	-- Wanted on a rig that is not here yet: his ambush's clip, from when.
	BurstAt: number?,
	Clocks: { [string]: number },
	Pouring: Sound?,
	TakenAt: number,
	-- Crystals thrown off him so far, to take his spots in turn.
	Thrown: number,
}

local rexes: { [number]: TRex } = {}
-- Rigs he has died in, their hearts dark, until each is gone.
local fallen: { Model } = {}
local random = Random.new()
local stonesClock = 0

local function rexOf(boss: Types.TBoss): TRex
	local rex = rexes[boss.InstanceId]
	if rex then return rex end
	local made: TRex = {
		Worn = -1,
		DiffersFrom = 0,
		Model = nil,
		GaitOf = nil,
		Move = nil,
		MoveAt = 0,
		Tempo = 1,
		DownUntil = -math.huge,
		BeatFrom = TimeCore.EnemyClock,
		BeatEvery = Tune.CLIP_BEAT,
		BeatsShown = 0,
		HeartAt = nil,
		Swells = {},
		IsGone = false,
		BurstAt = nil,
		Clocks = {},
		Pouring = nil,
		TakenAt = -math.huge,
		Thrown = 0,
	}
	rexes[boss.InstanceId] = made
	return made
end

-- ============================== Helpers ==============================

local function stateOf(boss: Types.TBoss): number
	return EnemiesController.BossStates[boss.InstanceId] or 0
end

local function isBare(boss: Types.TBoss): boolean
	return stateOf(boss) >= BossesCore.HEART_OPEN
end

local function hasClub(boss: Types.TBoss): boolean
	return BossesCore.ArmorOf(stateOf(boss), 1) ~= BossesCore.ARMOR_STUMP
end

local function spotOf(api: Types.TApi, boss: Types.TBoss, spot: TSpot): Vector3?
	local frame = api.BoneFrame(boss, spot.Bone)
	return if frame then frame:PointToWorldSpace(spot.At) else nil
end

local function spotsOf(api: Types.TApi, boss: Types.TBoss, piece: number): { Vector3 }
	local found = {}
	for _, spot in PIECE_SPOTS[BossesCore.ARMOR[piece]] do
		local at = spotOf(api, boss, spot)
		if at then found[#found + 1] = at end
	end
	return found
end

-- His heart, or his chest before it has been placed.
local function heartOf(api: Types.TApi, boss: Types.TBoss): Vector3?
	return rexOf(boss).HeartAt or api.BonePosition(boss, "Chest")
end

local function groundOf(boss: Types.TBoss, from: Vector3): Vector3
	local here = EnemiesController.GetCFrame(boss.InstanceId)
	return if here then here.Position else from
end

local function yawOf(cframe: CFrame): number
	return math.atan2(cframe.ZVector.X, cframe.ZVector.Z)
end

local function bodyFrame(at: Vector3, yaw: number): CFrame
	return CFrame.new(at) * CFrame.Angles(0, yaw, 0)
end

local function wrapped(angle: number): number
	return math.atan2(math.sin(angle), math.cos(angle))
end

local function easeOut(u: number): number
	return 1 - (1 - math.clamp(u, 0, 1)) ^ 3
end

local function onFloor(at: Vector3): Vector3?
	local floor = floorUnder(at)
	return floor
end

-- `name` played so its own beat, or its end, falls on `at` (the enemy clock), where `where` says he makes it then.
local function cue(
	api: Types.TApi,
	boss: Types.TBoss,
	name: string,
	at: number,
	where: () -> Vector3?,
	fallback: Vector3
)
	local starts = at - crystalRexSounds.Lead(name)
	local late = math.max(TimeCore.EnemyClock - starts, 0)
	api.Schedule(boss, math.max(starts, TimeCore.EnemyClock), function()
		crystalRexSounds.Play(name, where() or fallback, boss.InstanceId, late)
	end)
end

-- Where the stream leaves him and which way: out of his throat, at the spot on the floor it will be crossing as it gets
-- there (BossesCore.BreathAngle), which is where it hurts and where the rows stand.
local function mouthOf(
	api: Types.TApi,
	boss: Types.TBoss,
	from: Vector3,
	yaw: number,
	clipNow: () -> number,
	tempo: number
): () -> (Vector3?, Vector3?)
	local edge = math.rad(Tune.POUR_EDGE)
	return function()
		local head, jaw = api.BoneFrame(boss, "Head"), api.BoneFrame(boss, "Jaw")
		if not head or not jaw then return nil, nil end
		local at = head:PointToWorldSpace(THROAT_HEAD):Lerp(jaw:PointToWorldSpace(THROAT_JAW), 0.5)
		local angle = math.clamp(BossesCore.BreathAngle(clipNow() + Tune.POUR_FLIGHT / tempo), -edge, edge)
		local way = Vector3.new(math.sin(yaw + angle), 0, math.cos(yaw + angle))
		return at, (from + way * Tune.POUR_REACH - at).Unit
	end
end

-- His open mouth, for a roar.
local function jawsOf(api: Types.TApi, boss: Types.TBoss): () -> (Vector3?, Vector3?)
	return function()
		local head, jaw = api.BonePosition(boss, "Head"), api.BonePosition(boss, "Jaw")
		if not head or not jaw then return nil, nil end
		local ahead = api.Facing(boss)
		return jaw + ahead * Tune.MOUTH_AHEAD, (ahead * 2 + (jaw - head).Unit).Unit
	end
end

local function begin(boss: Types.TBoss, name: string, tempo: number): TRex
	local rex = rexOf(boss)
	rex.Move = name
	rex.MoveAt = TimeCore.EnemyClock
	rex.Tempo = tempo
	return rex
end

-- The move he is in stops where it is: its clip, what it still had coming, what it pours and its cues.
local function cut(boss: Types.TBoss)
	local rex = rexOf(boss)
	local id = boss.InstanceId
	table.clear(boss.Timeline)
	table.clear(rex.Swells)
	for _, clip in { "ChargeTurn", "ChargeTurnR", "Charge", "Skid", "Chomp", "ChargeWindup" } do
		EnemiesController.StopClip(id, clip, 0.08)
	end
	if rex.Move then EnemiesController.StopClip(id, rex.Move, 0.08) end
	rex.Move = nil
	rex.Pouring = nil
	trexSounds.FadeOut(id, 0.2)
	trexFx.LetGo()
	crystalRexFx.LetGo()
	crystalRexStones.StopPour()
end

-- The feet of a move, each landing with its weight.
local function steps(
	api: Types.TApi,
	boss: Types.TBoss,
	list: { { Side: string, At: number } },
	at: (seconds: number) -> number,
	strength: number
)
	for _, step in list do
		api.Schedule(boss, at(step.At), function()
			api.Footfall(boss, step.Side, strength, Tune.STEP)
		end)
	end
end

-- The club, or what is left of it, on the floor now: `size` how hard.
local function clubDown(api: Types.TApi, boss: Types.TBoss, size: number, sound: string, preset: { number })
	local club = spotOf(api, boss, CLUB)
	if not club then return end
	local floor, normal, color = floorUnder(club)
	if not floor then return end
	crystalRexFx.Slam(floor, normal, color, size)
	crystalRexSounds.Play(sound, floor, boss.InstanceId)
	api.Shake(floor, preset)
end

-- ============================== His own moves ==============================

-- He turns his back, winds the club up and whips it round his front, and it carries him on round: one whole turn to
-- his left, by the server's own curve (BossesCore.SwingYaw).
local function swing(api: Types.TApi, boss: Types.TBoss, from: Vector3, yaw: number, tempo: number)
	local id = boss.InstanceId
	local startedAt = TimeCore.EnemyClock
	local here = EnemiesController.GetCFrame(id) or bodyFrame(from, yaw)
	local off = wrapped(yawOf(here) - yaw)
	local startAt = here.Position
	EnemiesController.Drive(id, function(now: number): CFrame?
		local elapsed = now - startedAt
		if elapsed >= SWING.LENGTH * tempo then return nil end
		local settled = easeOut(elapsed / Tune.AIM_TURN)
		return bodyFrame(startAt:Lerp(from, settled), yaw + off * (1 - settled) + BossesCore.SwingYaw(elapsed / tempo))
	end)

	local function at(seconds: number): number
		return startedAt + seconds * tempo
	end
	local function club(): Vector3?
		return spotOf(api, boss, CLUB)
	end
	steps(api, boss, SWING.STEPS, at, 1.1)
	cue(api, boss, "SwingWind", at(SWING.WIND), club, from)
	for _, seconds in SWING.RATTLES do
		api.Schedule(boss, at(seconds), function()
			local spot = club()
			if spot then crystalRexFx.Crumble(spot) end
		end)
	end
	cue(api, boss, "SwingWhip", at(SWING.WIND), club, from)
	api.Schedule(boss, at(SWING.WIND), function()
		local seconds = (SWING.ARC_END - SWING.WIND) * tempo
		crystalRexFx.Arc(function()
			local frame = api.BoneFrame(boss, "Tail3")
			if not frame then return nil, nil end
			return frame:PointToWorldSpace(CLUB_NEAR), frame:PointToWorldSpace(CLUB_FAR)
		end, seconds)
		trexFx.Sweep(club, seconds)
	end)
	api.Schedule(boss, at(SWING.IMPACT), function()
		api.Shake(club() or from, Tune.SWING)
	end)
	api.Schedule(boss, at(SWING.THUD), function()
		clubDown(api, boss, 0.75, "SwingThud", Tune.THUD)
	end)
end

-- The club up over him like a scorpion's, slammed down behind him, and the blow bucks his back: his crystals go up
-- (OnRain, one a circle).
local function rain(api: Types.TApi, boss: Types.TBoss, from: Vector3, tempo: number)
	local startedAt = TimeCore.EnemyClock
	local function at(seconds: number): number
		return startedAt + seconds * tempo
	end
	local function back(): Vector3?
		return spotOf(api, boss, PIECE_SPOTS.Back[1])
	end
	cue(api, boss, "RainLift", at(RAIN.SLAM), function()
		return spotOf(api, boss, CLUB)
	end, from)
	api.Schedule(boss, at(RAIN.LIFT), function()
		local club = spotOf(api, boss, CLUB)
		local floor = if club then floorUnder(club) else nil
		if floor then crystalRexFx.Crumble(floor) end
	end)
	-- Every stone of him rattles under the weight of it.
	for i, seconds in RAIN.RATTLES do
		api.Schedule(boss, at(seconds), function()
			local spot = spotOf(api, boss, PIECE_SPOTS.Back[(i - 1) % #PIECE_SPOTS.Back + 1])
			if spot then crystalRexFx.Crumble(spot) end
			api.Shake(from, Tune.POURING, 0.6)
		end)
	end
	api.Schedule(boss, at(RAIN.SLAM), function()
		clubDown(api, boss, 1.3, "RainSlam", Tune.SLAM)
	end)
	api.Schedule(boss, at(RAIN.THROW), function()
		local spot = back()
		if not spot then return end
		trexFx.Launch(spot)
		crystalRexFx.Buck(spotsOf(api, boss, 2))
		crystalRexSounds.Play("RainThrow", spot, boss.InstanceId)
	end)
end

-- One of the rain's crystals off his back onto `to`, landing in `seconds` as its circle resolves.
function Crystal.OnRain(api: Types.TApi, boss: Types.TBoss, attack: TData.TEnemyAttack, to: Vector3, seconds: number)
	local rex = rexOf(boss)
	local flight = math.min(attack.Flight or seconds, seconds)
	api.Schedule(boss, TimeCore.EnemyClock + math.max(seconds - flight, 0), function()
		local spots = PIECE_SPOTS.Back
		rex.Thrown += 1
		local from = spotOf(api, boss, spots[rex.Thrown % #spots + 1]) or groundOf(boss, to) + UP * 16
		crystalRexFx.Loose(from, UP)
		crystalRexStones.Throw({
			Number = 0,
			From = from,
			To = onFloor(to) or to,
			Seconds = flight,
			Fall = Tune.RAIN_FALL,
			Landed = function(landed: Vector3)
				crystalRexFx.Land(landed)
				crystalRexSounds.Play("CrystalLand", landed, boss.InstanceId)
				api.Shake(landed, Tune.STONE)
			end,
		})
	end)
end

-- He digs in, draws it up out of his heart, and pours it along the floor from his right to his left; the rows it
-- leaves are the server's (EBossMoves.Row).
local function breath(api: Types.TApi, boss: Types.TBoss, from: Vector3, yaw: number, tempo: number)
	local rex = rexOf(boss)
	local startedAt = TimeCore.EnemyClock
	local function at(seconds: number): number
		return startedAt + seconds * tempo
	end
	local function mouth(): Vector3?
		return api.BonePosition(boss, "Jaw")
	end
	api.Schedule(boss, at(BREATH.STEP), function()
		api.Footfall(boss, "l", 1.3, Tune.STEP)
	end)
	api.Schedule(boss, at(BREATH.BRACE), function()
		api.Footfall(boss, "r", 1.3, Tune.STEP)
		if hasClub(boss) then clubDown(api, boss, 0.55, "SwingThud", Tune.BRACE) end
	end)
	cue(api, boss, "BreathDraw", at(BREATH.START), mouth, from)
	api.Schedule(boss, at(BREATH.DRAW), function()
		local floor, _, color = floorUnder(from + api.Facing(boss) * 18)
		trexFx.Inhale(jawsOf(api, boss), (BREATH.START - BREATH.DRAW) * tempo, floor, color)
	end)

	api.Schedule(boss, at(BREATH.START), function()
		local seconds = (BREATH.END - BREATH.START) * tempo
		local floor = floorUnder(from + api.Facing(boss) * 24) or from
		local throat = mouthOf(api, boss, from, yaw, function(): number
			return (TimeCore.EnemyClock - startedAt) / tempo
		end, tempo)
		crystalRexFx.Pour(throat, seconds)
		crystalRexStones.Pour(throat, seconds, floor.Y, crystalRexFx.PourLands)
		api.Shake(floor, Tune.POUR)
		rex.Pouring = crystalRexSounds.Play("BreathPour", mouth() or from, boss.InstanceId)
	end)
	for seconds = BREATH.START + 0.35, BREATH.END, 0.3 do
		api.Schedule(boss, at(seconds), function()
			api.Shake(from, Tune.POURING)
		end)
	end
	-- His jaw shuts on the last of it, and he hangs over it, spent.
	api.Schedule(boss, at(BREATH.SNAP), function()
		local pouring = rex.Pouring
		rex.Pouring = nil
		if pouring and pouring.Parent then trexSounds.Fade(pouring, Tune.POUR_FADE) end
		local jaw = mouth()
		if not jaw then return end
		trexFx.Click(jaw, api.Facing(boss))
		crystalRexSounds.Play("BreathSnap", jaw, boss.InstanceId)
	end)
	api.Schedule(boss, at(BREATH.SAG), function()
		local jaw = mouth()
		if not jaw then return end
		trexFx.Snort(jaw + api.Facing(boss) * Tune.MOUTH_AHEAD, api.Facing(boss))
		if not crystalRexSounds.IsOwn("BreathSnap") then crystalRexSounds.Play("BareBreath", jaw, boss.InstanceId) end
	end)
	steps(api, boss, BREATH.HOME, at, 0.9)
end

-- Four beats, each harder, then he hauls every crystal out of the floor into himself (EBossMoves.ShardPulled) and throws
-- it all back out as he roars. The beats' rings are Beat's.
local function pull(api: Types.TApi, boss: Types.TBoss, from: Vector3, tempo: number)
	local rex = rexOf(boss)
	local startedAt = TimeCore.EnemyClock
	local function at(seconds: number): number
		return startedAt + seconds * tempo
	end
	local function chest(): Vector3?
		return api.BonePosition(boss, "Chest")
	end
	for i, seconds in PULL.BEATS do
		table.insert(rex.Swells, { At = at(seconds), Size = PULL.SWELLS[i] })
	end
	steps(api, boss, PULL.STEPS, at, 1.1)
	-- One ragged breath as he sets himself, at the clip's second 0.
	crystalRexSounds.Play("BareBreath", api.BonePosition(boss, "Jaw") or from, boss.InstanceId)
	cue(api, boss, "PullHaul", at(PULL.HIT), chest, from)
	-- His heels plough back against the weight of all of them.
	for _, seconds in { PULL.HAUL, PULL.HAUL + 0.14, PULL.HAUL + 0.28 } do
		api.Schedule(boss, at(seconds), function()
			local back = -api.Facing(boss)
			api.Scrape(boss, "ToeL", back)
			api.Scrape(boss, "ToeR", back)
			api.Shake(from, Tune.POURING)
		end)
	end
	cue(api, boss, "RoarShort", at(PULL.ROAR), function()
		return api.BonePosition(boss, "Head")
	end, from)
	api.Schedule(boss, at(PULL.ROAR), function()
		local floor, _, color = floorUnder(from)
		trexFx.Roar(jawsOf(api, boss), 0.6, floor, color, 30, Tune.ROAR_SIZE)
		local heart = heartOf(api, boss) or from
		crystalRexFx.Open(heart)
		crystalRexSounds.Play("RainThrow", heart, boss.InstanceId)
		api.Shake(heart, Tune.ROAR)
		table.insert(rex.Swells, { At = TimeCore.EnemyClock, Size = 0.15 })
	end)
end

-- One of his attacks begun (its clip already playing, BossController): true when it is his own and played here, false
-- for one the T-Rex has too.
function Crystal.OnAttack(
	api: Types.TApi,
	boss: Types.TBoss,
	attack: TData.TEnemyAttack,
	from: Vector3,
	yaw: number,
	tempo: number
): boolean
	local name = attack.AnimationName or ""
	begin(boss, name, tempo)
	if name == "ClubSwing" then
		swing(api, boss, from, yaw, tempo)
	elseif name == "CrystalRain" then
		rain(api, boss, from, tempo)
	elseif name == "CrystalBreath" then
		breath(api, boss, from, yaw, tempo)
	elseif name == "CrystalPull" then
		pull(api, boss, from, tempo)
	else
		return false
	end

	return true
end

-- A turn on the spot begun: with the club still on him, hauled round after him over the floor.
function Crystal.OnSpotTurn(api: Types.TApi, boss: Types.TBoss, angle: number, turn: number, set: string)
	if set ~= "CrystalTRex" or not hasClub(boss) then return end
	local at = spotOf(api, boss, CLUB)
	if at then crystalRexSounds.Play(`Turn{angle}`, at, boss.InstanceId) end
	local startedAt = TimeCore.EnemyClock
	local here = EnemiesController.GetCFrame(boss.InstanceId)
	if not here then return end
	local along = if turn >= 0 then -here.RightVector else here.RightVector
	for _, step in BossesCore.TURNS[set][angle].Steps do
		api.Schedule(boss, startedAt + (step.Lift + step.At) / 2, function()
			api.Scrape(boss, "Tail3", along)
		end)
	end
end

function Crystal.DiveBurstLead(): number
	return crystalRexSounds.Lead("DiveBurst")
end

function Crystal.DiveBurst(boss: Types.TBoss, at: Vector3)
	crystalRexSounds.Play("DiveBurst", at, boss.InstanceId)
end

function Crystal.StepSound(boss: Types.TBoss, floor: Vector3)
	crystalRexSounds.Play(if isBare(boss) then "LightStep" else "Step", floor, boss.InstanceId)
end

-- On the floor from a broken piece: no other blow moves him.
function Crystal.IsDown(boss: Types.TBoss): boolean
	return TimeCore.EnemyClock < rexOf(boss).DownUntil
end

-- ============================== His ambushes ==============================

local function shed(api: Types.TApi, boss: Types.TBoss, index: number)
	local spots = PIECE_SPOTS.Back
	local at = spotOf(api, boss, spots[index % #spots + 1])
	if at then crystalRexFx.Shed(at) end
end

-- He is under `at` and breaks the floor in `seconds`: out of sight until then (onBurst), the floor stirring over him.
local function onSurface(api: Types.TApi, boss: Types.TBoss, at: Vector3, seconds: number)
	local kit = boss.Kit.Armor
	if not kit then return end
	EnemiesController.Hide(boss.InstanceId, true)
	local clipAt = TimeCore.EnemyClock + math.max(seconds - kit.BurstOut, 0)
	for _, stir in AMBUSH.STIRS do
		api.Schedule(boss, clipAt - stir.Before, function()
			local floor = floorUnder(at)
			if not floor then return end
			crystalRexFx.Heave(floor, stir.Size)
			api.Shake(floor, Tune.TELL, stir.Size)
		end)
	end
end

-- Out of the floor under a wave: the points of his back shaking up through it, all of him, down on both feet, and the
-- club torn out after him and slammed.
local function onBurst(api: Types.TApi, boss: Types.TBoss, to: Vector3, yaw: number)
	local kit = boss.Kit.Armor
	if not kit then return end
	local id = boss.InstanceId
	local startedAt = TimeCore.EnemyClock
	local frame = bodyFrame(to, yaw)
	local rex = begin(boss, "AmbushIn", 1)
	-- Out of sight until the clip has him under the floor: his rig may still be on its way.
	rex.BurstAt = startedAt
	EnemiesController.Hide(id, true)
	EnemiesController.Drive(id, function(now: number): CFrame?
		return if now - startedAt < kit.BurstLength then frame else nil
	end)

	cue(api, boss, "AmbushTell", startedAt + kit.BurstOut, function()
		return to
	end, to)
	for _, tell in AMBUSH.TELLS do
		api.Schedule(boss, startedAt + tell.At, function()
			local floor = floorUnder(to)
			if not floor then return end
			crystalRexFx.Heave(floor, tell.Size)
			api.Shake(floor, Tune.TELL, tell.Size)
		end)
	end
	cue(api, boss, "AmbushBurst", startedAt + kit.BurstOut, function()
		return to
	end, to)
	api.Schedule(boss, startedAt + kit.BurstOut, function()
		local floor, normal, color = floorUnder(to)
		if not floor then return end
		trexFx.Rise(floor, normal, color)
		api.Shake(floor, Tune.RISE)
	end)
	for i, seconds in AMBUSH.SHEDS do
		api.Schedule(boss, startedAt + seconds, function()
			shed(api, boss, i)
		end)
	end
	api.Schedule(boss, startedAt + AMBUSH.LAND, function()
		api.Footfall(boss, "l", 1.6, Tune.LAND)
		api.Footfall(boss, "r", 1.6, Tune.STEP)
	end)
	api.Schedule(boss, startedAt + kit.BurstSlam, function()
		clubDown(api, boss, 0.75, "AmbushClub", Tune.SLAM)
	end)
	steps(api, boss, AMBUSH.HOME, function(seconds: number): number
		return startedAt + seconds
	end, 1.1)
	cue(api, boss, "RoarShort", startedAt + AMBUSH.ROAR, function()
		return api.BonePosition(boss, "Head")
	end, to)
	api.Schedule(boss, startedAt + AMBUSH.ROAR, function()
		trexFx.Roar(jawsOf(api, boss), 0.35, nil, nil, 0)
	end)
end

-- Back into the floor where he stands, crown first, the club the last of him.
local function onGoUnder(api: Types.TApi, boss: Types.TBoss)
	local kit = boss.Kit.Armor
	local id = boss.InstanceId
	local here = EnemiesController.GetCFrame(id)
	if not kit or not here then return end
	cut(boss)
	local rex = begin(boss, "AmbushOut", 1)
	local startedAt = TimeCore.EnemyClock
	EnemiesController.PlayClip(id, "AmbushOut", { Fade = 0.15 })
	EnemiesController.Drive(id, function(): CFrame?
		return here
	end)
	crystalRexSounds.Play("GoUnder", here.Position, id)

	local ahead = here.ZVector
	local hole = here.Position + ahead * 15
	api.Schedule(boss, startedAt + AMBUSH.BITE, function()
		local floor, normal, color = floorUnder(api.BonePosition(boss, "Head") or hole)
		if not floor then return end
		crystalRexFx.Slam(floor, normal, color, 0.8)
		api.Shake(floor, Tune.SLAM, 0.8)
	end)
	for _, rake in AMBUSH.RAKES do
		api.Schedule(boss, startedAt + rake.At, function()
			api.Scrape(boss, rake.Side, -ahead)
		end)
	end
	for _, dig in AMBUSH.DIGS do
		api.Schedule(boss, startedAt + dig.At, function()
			local floor = floorUnder(hole)
			if not floor then return end
			crystalRexFx.Heave(floor, dig.Size)
			api.Shake(floor, Tune.TELL, dig.Size)
		end)
	end
	-- The sand pours off the club as it stands over the hole.
	for _, seconds in AMBUSH.POURS do
		api.Schedule(boss, startedAt + seconds, function()
			local club = spotOf(api, boss, CLUB)
			if club then crystalRexFx.Shed(club) end
		end)
	end
	api.Schedule(boss, startedAt + kit.UnderAt, function()
		local floor = floorUnder(hole)
		if floor then
			crystalRexFx.Heave(floor, 1.1)
			api.Shake(floor, Tune.LAND, 0.7)
		end
		EnemiesController.SetBuried(id, true)
		boss.IsBuried = true
		rex.IsGone = true
	end)
	-- Before his clip runs out and stands him up over it.
	api.Schedule(boss, startedAt + kit.UnderLength - 0.08, function()
		EnemiesController.Hide(id, true)
	end)
	crystalRexStones.Clear(false)
end

-- ============================== His armor ==============================

-- Dressed now with `piece` at `look`, ahead of or with the server's word on it.
local function dress(boss: Types.TBoss, piece: number, look: number)
	local rex = rexOf(boss)
	local model = EnemiesController.GetModel(boss.InstanceId)
	local worn = if rex.Worn >= 0 then rex.Worn else stateOf(boss)
	rex.Worn = BossesCore.WithArmor(worn, piece, look)
	if model then crystalRexLook.SetArmor(model, rex.Worn) end
end

-- Which way is off him at `spots`.
local function outOf(api: Types.TApi, boss: Types.TBoss, spots: { Vector3 }): Vector3
	local trunk = api.BonePosition(boss, "Belly")
	local spot = spots[1]
	if not trunk or not spot then return UP end
	local out = spot - trunk
	return if out.Magnitude > 1e-3 then out.Unit else UP
end

local function onCrack(api: Types.TApi, boss: Types.TBoss, piece: number)
	dress(boss, piece, BossesCore.ARMOR_CRACKED)
	local spots = spotsOf(api, boss, piece)
	if #spots == 0 then return end
	EnemiesController.Flash(boss.InstanceId)
	crystalRexFx.Crack(spots, outOf(api, boss, spots))
	crystalRexSounds.Play("ArmorCrack", spots[1], boss.InstanceId)
	api.Shake(spots[1], Tune.CRACK)
end

-- A piece bursts off him and he goes down with it, whatever he was in: thrown on by his own run to `to`, falling the
-- way `yaw` faces, `length` seconds until he is up.
local function onBreak(
	api: Types.TApi,
	boss: Types.TBoss,
	piece: number,
	from: Vector3,
	to: Vector3,
	length: number,
	yaw: number
)
	local name = BossesCore.ARMOR[piece]
	local kit = boss.Kit.Armor
	if not name or not kit then return end
	local id = boss.InstanceId
	cut(boss)
	crystalRexStones.SinkRows()
	local clip = `Stagger{name}`
	local rex = begin(boss, clip, 1)
	local startedAt = TimeCore.EnemyClock
	rex.DownUntil = startedAt + length
	local here = EnemiesController.GetCFrame(id) or bodyFrame(from, yaw)
	local off = wrapped(yawOf(here) - yaw)
	local whole = BossesCore.SkidDistance(1, STAGGER.CARRY, STAGGER.CARRY)
	EnemiesController.PlayClip(id, clip, { Fade = 0.08 })
	EnemiesController.Drive(id, function(now: number): CFrame?
		local elapsed = now - startedAt
		if elapsed >= length then return nil end
		local carried = BossesCore.SkidDistance(1, STAGGER.CARRY, elapsed) / whole
		local settled = easeOut(elapsed / Tune.FALL_TURN)
		-- From where he is drawn, which is a little off where the server has him.
		return bodyFrame(here.Position:Lerp(to, math.max(carried, settled * 0.2)), yaw + off * (1 - settled))
	end)

	api.Schedule(boss, startedAt + STAGGER.BREAK, function()
		local spots = spotsOf(api, boss, piece)
		dress(boss, piece, BossesCore.ARMOR_STUMP)
		if #spots == 0 then return end
		local out = outOf(api, boss, spots)
		local floor = floorUnder(spots[1])
		EnemiesController.Flash(id)
		crystalRexFx.Break(spots, out)
		crystalRexStones.BreakOff(name, spots, out, if floor then floor.Y else to.Y, 12)
		crystalRexSounds.Play(`ArmorBreak{name}`, spots[1], id)
		api.Shake(spots[1], Tune.BREAK)
	end)

	local function belly(): Vector3?
		return api.BonePosition(boss, "Chest")
	end
	local function down(size: number, preset: { number })
		local floor, normal, color = floorUnder(belly() or to)
		if not floor then return end
		crystalRexFx.Fall(floor, normal, color, size)
		api.Shake(floor, preset)
	end
	api.Schedule(boss, startedAt + 0.1 - crystalRexSounds.Lead("StaggerFall"), function()
		crystalRexSounds.Play("StaggerFall", belly() or to, id)
	end)
	for _, stumble in STAGGER.STUMBLES[name] do
		api.Schedule(boss, startedAt + stumble.At, function()
			local foot = api.BonePosition(boss, stumble.Side)
			if not foot then return end
			local floor, normal, color = floorUnder(foot)
			if not floor then return end
			trexFx.Footfall(floor, normal, color, 1.3)
			api.Shake(floor, Tune.STEP)
		end)
	end
	api.Schedule(boss, startedAt + kit.StaggerDown, function()
		down(1.25, Tune.FALL)
	end)
	api.Schedule(boss, startedAt + STAGGER.SLIP_FROM, function()
		crystalRexSounds.Play("StaggerSlip", belly() or to, id)
	end)
	api.Schedule(boss, startedAt + STAGGER.SLIP, function()
		down(0.6, Tune.SLIP)
	end)
	api.Schedule(boss, startedAt + STAGGER.UP_FROM, function()
		crystalRexSounds.Play("StaggerUp", belly() or to, id)
	end)
	steps(api, boss, STAGGER.STEPS, function(seconds: number): number
		return startedAt + seconds
	end, 1.1)
	-- The splinters shaken off him.
	for i = 0, 2 do
		api.Schedule(boss, startedAt + STAGGER.SHAKE + i * 0.17, function()
			shed(api, boss, i)
		end)
	end
end

-- ============================== His crystals in the floor ==============================

-- Where a crystal thrown now leaves him: off the club he swings, out of the piece that broke, or out of his chest. The
-- server says only where he stands (`from`).
local function offHim(api: Types.TApi, boss: Types.TBoss, rex: TRex, from: Vector3): Vector3
	local move = rex.Move or ""
	local piece = if move == "ClubSwing" then "Tail" else string.match(move, "^Stagger(%a+)$")
	local spots = if piece then PIECE_SPOTS[piece] else nil
	rex.Thrown += 1
	local spot = if move == "ClubSwing" then CLUB elseif spots then spots[rex.Thrown % #spots + 1] else nil
	local at = if spot then spotOf(api, boss, spot) else api.BonePosition(boss, "Chest")
	return at or from + UP * 9
end

local function onShard(api: Types.TApi, boss: Types.TBoss, number: number, from: Vector3, to: Vector3, seconds: number)
	local rex = rexOf(boss)
	local leaves = offHim(api, boss, rex, from)
	if rex.Move == "ClubSwing" then
		-- Each off the club's arc where its own line crosses it, so it flies down the middle of its warning.
		local way = (to - from) * Vector3.new(1, 0, 1)
		if way.Magnitude > 1e-3 then leaves = from + way.Unit * Tune.FAN_FROM + UP * Tune.FAN_UP end
	end
	crystalRexFx.Loose(leaves, to - leaves)
	crystalRexStones.Throw({
		Number = number,
		From = leaves,
		To = onFloor(to) or to,
		Seconds = seconds,
		Fall = if rex.Move == "ClubSwing" then Tune.FLAT_FALL else Tune.BURST_FALL,
		Landed = function(landed: Vector3)
			crystalRexFx.Land(landed)
			crystalRexSounds.Play("CrystalLand", landed, boss.InstanceId)
			api.Shake(landed, Tune.STONE)
		end,
	})
end

local function onPulled(api: Types.TApi, boss: Types.TBoss, number: number, from: Vector3, to: Vector3, seconds: number)
	local rex = rexOf(boss)
	local stood = onFloor(from) or from
	local way = to - stood
	-- They all go on one word: a hair apart, or most of their bursts share an emitter and are lost.
	creatureFx.Later(random:NextNumber(0, Tune.TEARS_OVER), function()
		crystalRexFx.Tear(stood, if way.Magnitude > 1e-3 then way.Unit else UP)
	end)
	crystalRexSounds.Play("ShardTear", stood, boss.InstanceId)
	local first = (PULL.HIT - PULL.HAUL) * rex.Tempo
	local reaches = if seconds > first then first + (seconds - first) * Tune.TAKEN_CLOSER else seconds
	crystalRexStones.Pull(
		number,
		stood,
		function(): Vector3?
			return heartOf(api, boss) or to
		end,
		reaches,
		function(home: Vector3)
			crystalRexFx.Taken(home, stood)
			api.Shake(home, Tune.TAKEN)
			local now = TimeCore.EnemyClock
			table.insert(rex.Swells, { At = now, Size = 0.09 })
			-- One cue takes them all.
			if now - rex.TakenAt > 2 then
				rex.TakenAt = now
				crystalRexSounds.Play("PullTaken", home, boss.InstanceId)
			end
		end
	)
end

local function onRow(boss: Types.TBoss, from: Vector3, to: Vector3, seconds: number, stay: number)
	local rex = rexOf(boss)
	local middle = from:Lerp(to, 0.5)
	local count = crystalRexStones.Row(
		from,
		to,
		seconds,
		stay,
		groundOf(boss, middle),
		onFloor,
		function(at, index, delay)
			-- Off his timeline: what breaks his move leaves the crystals coming.
			creatureFx.Later(delay, function()
				crystalRexFx.RowUp(at, index)
			end)
		end
	)
	if count == 0 then return end
	crystalRexSounds.Play("RowRise", from)
	if rex.Move == "ChargeWindup" then
		crystalRexSounds.Play("ChargeSpikes", from, boss.InstanceId, Tune.SPIKES_FROM)
	end
	creatureFx.Later(seconds + stay, function()
		crystalRexSounds.Play("RowSink", middle)
	end)
end

-- ============================== His heart ==============================

local function onOpen(api: Types.TApi, boss: Types.TBoss)
	local rex = rexOf(boss)
	rex.BeatFrom = TimeCore.EnemyClock
	rex.BeatsShown = 0
	table.insert(rex.Swells, { At = TimeCore.EnemyClock, Size = 0.15 })
	local heart = heartOf(api, boss)
	if not heart then return end
	crystalRexFx.Open(heart)
	crystalRexSounds.Play("HeartOpen", heart, boss.InstanceId)
	api.Shake(heart, Tune.OPEN)
end

-- A beat that throws a ring out from `from` at `speed`, dying at `reach`: the pull's four, or the bare heart's own.
local function onBeat(api: Types.TApi, boss: Types.TBoss, from: Vector3, speed: number, reach: number)
	local rex = rexOf(boss)
	local now = TimeCore.EnemyClock
	local heart = heartOf(api, boss) or from + UP * 9
	local strength = 0.5
	if rex.Move == "CrystalPull" and now - rex.MoveAt < PULL.HAUL * rex.Tempo then
		-- Which of the four it is, by its clip: a beat's word can come a frame to either side.
		local seconds = (now - rex.MoveAt) / rex.Tempo
		local beat = 1
		for i, at in PULL.BEATS do
			if math.abs(seconds - at) < math.abs(seconds - PULL.BEATS[beat]) then beat = i end
		end
		strength = beat / #PULL.BEATS
		local nearest, wait = crystalRexStones.Loosen(from, speed, PULL.KNOCKS[beat], PULL.RISEN[beat])
		if nearest then
			api.Schedule(boss, now + wait, function()
				crystalRexSounds.Play("PullLoosen", nearest, boss.InstanceId)
			end)
		end
	else
		rex.BeatFrom = now
		rex.BeatsShown = 0
		-- His loops beat with it (their beats are every CLIP_BEAT): the walk's too.
		for _, name in { "HeartIdle", "HeartWalk" } do
			local track = EnemiesController.GetTrack(boss.InstanceId, name)
			if not track or not track.IsPlaying or track.Length <= 0 then continue end
			local off = track.TimePosition % Tune.CLIP_BEAT
			-- The walk's feet hold the floor: only the standing loop is put on the beat, and only a hair at a time.
			if name == "HeartIdle" and math.min(off, Tune.CLIP_BEAT - off) < 0.2 then
				track.TimePosition = math.round(track.TimePosition / Tune.CLIP_BEAT) * Tune.CLIP_BEAT % track.Length
			end
		end
	end

	local floor = floorUnder(from)
	crystalRexFx.Beat(heart, floor, strength, true)
	crystalRexSounds.Play("BeatRing", heart, boss.InstanceId)
	api.Shake(from, Tune.BEAT, 1 + strength)
	-- The sand jumps where the ring is: at its own speed, as far, so the two are one.
	if floor then crystalRexFx.RingSand(floor, speed, reach) end
end

-- How big his heart is now, how bright, and how hard it beats (0 to 1).
local function heartNow(boss: Types.TBoss, rex: TRex, now: number): (number, number, number)
	local size, more = 0, 0
	if isBare(boss) then
		local since = (now - rex.BeatFrom) % rex.BeatEvery
		size = 0.13 * (if since < 0.05 then since / 0.05 else math.exp(-((since - 0.05) / 0.12)))
	else
		-- Two strokes, the second the harder.
		local since = now % Tune.REST_BEAT
		size = 0.05 * math.exp(-(((since - 0.1) / 0.05) ^ 2)) + 0.07 * math.exp(-(((since - 0.3) / 0.07) ^ 2))
	end
	for i = #rex.Swells, 1, -1 do
		local swell = rex.Swells[i]
		local since = now - swell.At
		if since > 1 then
			table.remove(rex.Swells, i)
		elseif since > 0 then
			size =
				math.max(size, swell.Size * (if since < 0.05 then since / 0.05 else math.exp(-((since - 0.05) / 0.16))))
		end
	end

	-- It feeds the breath: swelling as he draws, burning through the stream.
	local seconds = (now - rex.MoveAt) / rex.Tempo
	if rex.Move == "CrystalBreath" and seconds < 3.4 then
		more = if seconds < BREATH.START
			then math.clamp((seconds - 0.3) / (BREATH.START - 0.3), 0, 1)
			else math.clamp((3.4 - seconds) / 0.3, 0, 1)
		size = size * (1 - more) + more * (0.06 + 0.03 * math.sin(2 * math.pi * 5 * seconds))
	elseif rex.Move == "CrystalPull" and seconds > PULL.HAUL and seconds < 5.6 then
		more = math.clamp((seconds - PULL.HAUL) / 0.6, 0, 1) * math.clamp((5.6 - seconds) / 0.6, 0, 1)
	end
	return 1 + size, 1 + 4 * size + 1.2 * more, math.min(size / 0.13 + more * 0.6, 1)
end

-- The bare heart's pace by his health, his loops with it, and each beat of it that throws no ring.
local function stepBeats(api: Types.TApi, boss: Types.TBoss, rex: TRex, now: number)
	local share = api.HealthShare(boss)
	local every = if share then BossesCore.HeartBeat(boss.Kit, share) else Tune.CLIP_BEAT
	if math.abs(every - rex.BeatEvery) > Tune.PACE_STEP * rex.BeatEvery then
		-- The beat it is in carries on where it is.
		local through = (now - rex.BeatFrom) / rex.BeatEvery
		rex.BeatEvery = every
		rex.BeatFrom = now - through * every
		EnemiesController.PaceClip(boss.InstanceId, "HeartIdle", Tune.CLIP_BEAT / every)
	end

	local beats = math.floor((now - rex.BeatFrom) / rex.BeatEvery)
	if beats <= rex.BeatsShown then return end
	rex.BeatsShown = beats
	if rex.Move == "CrystalPull" and now - rex.MoveAt < 6 * rex.Tempo then return end
	local heart = heartOf(api, boss)
	if not heart then return end
	crystalRexFx.Beat(heart, nil, 0, false)
	crystalRexSounds.Play("Beat", heart, boss.InstanceId)
end

-- ============================== Frames ==============================

-- Whether loop `clip` passed `at` (its seconds) since last asked.
local function passed(boss: Types.TBoss, rex: TRex, clip: string, at: number): boolean
	local key = `{clip}{at}`
	local track = EnemiesController.GetTrack(boss.InstanceId, clip)
	if not track or not track.IsPlaying or track.WeightCurrent < 0.5 then
		rex.Clocks[key] = nil
		return false
	end
	local position = track.TimePosition
	local last = rex.Clocks[key]
	rex.Clocks[key] = position
	if not last then return false end
	return if position >= last then at > last and at <= position else at > last or at <= position
end

-- His rig is here: the ambush's clip put on it where it would be by now.
local function stepBurst(boss: Types.TBoss, rex: TRex, now: number)
	local burstAt = rex.BurstAt
	if not burstAt then return end
	local id = boss.InstanceId
	local track = EnemiesController.PlayClip(id, "AmbushIn", { Fade = 0 })
	if not track then return end
	rex.BurstAt = nil
	local late = now - burstAt
	if late > 0.05 then track.TimePosition = late end
	EnemiesController.Hide(id, false)
end

local function stepLook(boss: Types.TBoss, rex: TRex, model: Model, now: number)
	local state = stateOf(boss)
	if rex.Worn < 0 then
		-- Shown to this client as he is: nothing broke just now.
		rex.Worn = state
	elseif rex.Worn % BossesCore.HEART_OPEN ~= state % BossesCore.HEART_OPEN then
		if rex.DiffersFrom == 0 then rex.DiffersFrom = now end
		if now - rex.DiffersFrom >= Tune.DRESS_AFTER then rex.Worn = state end
	else
		rex.DiffersFrom = 0
	end
	-- Every frame, for the rig that has just come: it writes only what differs.
	crystalRexLook.SetArmor(model, rex.Worn)

	local armor = boss.Kit.Armor
	if state < BossesCore.HEART_OPEN or rex.GaitOf == model or not armor then return end
	rex.GaitOf = model
	EnemiesController.SetGait(boss.InstanceId, "HeartIdle", "HeartWalk", armor.HeartWalkSpeed)
end

-- A frame of him, his clips posed.
function Crystal.Step(api: Types.TApi, boss: Types.TBoss)
	local rex = rexOf(boss)
	local now = TimeCore.EnemyClock
	stepBurst(boss, rex, now)
	local model = EnemiesController.GetModel(boss.InstanceId)
	if not model then return end
	rex.Model = model
	crystalRexLook.Warm(model)
	stepLook(boss, rex, model, now)

	local isHere = EnemiesController.GetCFrame(boss.InstanceId) ~= nil and not rex.IsGone
	local size, glow, beat = heartNow(boss, rex, now)
	local heart = crystalRexLook.SetHeart(model, size, glow)
	rex.HeartAt = heart
	local isOpen = isBare(boss)
	crystalRexFx.HeartLight(if isHere and not boss.IsBuried then heart else nil, isOpen, beat)
	if not isHere then return end
	if isOpen then stepBeats(api, boss, rex, now) end

	-- The club wrenched on over the floor before each step, and his breath as he stands.
	if hasClub(boss) then
		for _, at in Tune.DRAGS do
			if not passed(boss, rex, "Walk", at) then continue end
			api.Scrape(boss, "Tail3", api.Facing(boss))
			local club = spotOf(api, boss, CLUB)
			if club then crystalRexSounds.Play("Drag", club, boss.InstanceId) end
		end
	end
	-- His Idle runs on under every move: he breathes by it only between them.
	local move = if rex.Move then EnemiesController.GetTrack(boss.InstanceId, rex.Move) else nil
	local isMoving = (move ~= nil and move.IsPlaying) or boss.IsBuried
	if passed(boss, rex, if isOpen then "HeartIdle" else "Idle", Tune.BREATHES_AT) and not isMoving then
		local jaw = api.BonePosition(boss, "Jaw")
		if jaw then crystalRexSounds.Play(if isOpen then "BareBreath" else "Breath", jaw, boss.InstanceId) end
	end
end

local isBuilt = false

-- His crystals and effects built ahead of him, a few a call: true once all are.
function Crystal.Warm(): boolean
	if isBuilt then return true end
	isBuilt = crystalRexStones.Warm()
	if isBuilt then crystalRexFx.Warm() end
	return isBuilt
end

-- Once a frame, he here or not: his crystals and effects on the enemies' clock, and a few built ahead once he is.
function Crystal.StepShared()
	local now = TimeCore.EnemyClock
	for i = #fallen, 1, -1 do
		local model = fallen[i]
		if model.Parent then
			crystalRexLook.SetHeart(model, 1, 0)
		else
			crystalRexLook.HideHeart(model)
			table.remove(fallen, i)
		end
	end
	if next(rexes) then Crystal.Warm() end
	crystalRexStones.Step(now, math.max(now - stonesClock, 0))
	stonesClock = now
	crystalRexFx.Step()
end

-- Dead, or gone: his moves let go, his heart out, his crystals crumbling where they are; or all of it with the picture,
-- when a scene has cut away.
function Crystal.Release(boss: Types.TBoss, isAtOnce: boolean)
	local rex = rexes[boss.InstanceId]
	local model = if rex then rex.Model else nil
	crystalRexFx.LetGo()
	crystalRexFx.HeartLight(nil, false, 0)
	crystalRexStones.Clear(isAtOnce)
	if model and isAtOnce then
		crystalRexLook.HideHeart(model)
	elseif model then
		crystalRexLook.SetHeartDark(model, true)
		fallen[#fallen + 1] = model
	end
	rexes[boss.InstanceId] = nil
end

-- His crystals out now, for the debug readout.
function Crystal.Count(): number
	return crystalRexStones.Count()
end

-- ============================== The server's word ==============================

-- EBossMoves 19 on, and the floor stirring over an ambush (a Surface of no attack).
function Crystal.OnMove(
	api: Types.TApi,
	boss: Types.TBoss,
	move: number,
	index: number,
	from: Vector3,
	to: Vector3,
	value: number,
	tempo: number
)
	if move == EBossMoves.Surface then
		onSurface(api, boss, to, value)
	elseif move == EBossMoves.Burst then
		onBurst(api, boss, to, value)
	elseif move == EBossMoves.GoUnder then
		onGoUnder(api, boss)
	elseif move == EBossMoves.ArmorCrack then
		onCrack(api, boss, index)
	elseif move == EBossMoves.ArmorBreak then
		onBreak(api, boss, index, from, to, value, tempo)
	elseif move == EBossMoves.Shard then
		onShard(api, boss, math.round(tempo), from, to, value)
	elseif move == EBossMoves.ShardPulled then
		onPulled(api, boss, math.round(tempo), from, to, value)
	elseif move == EBossMoves.Row then
		onRow(boss, from, to, value, tempo)
	elseif move == EBossMoves.HeartOpen then
		onOpen(api, boss)
	elseif move == EBossMoves.Beat then
		onBeat(api, boss, from, value, tempo)
	end
end

return Crystal
