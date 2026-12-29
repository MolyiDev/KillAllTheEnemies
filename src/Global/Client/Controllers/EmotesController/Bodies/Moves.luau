-- What each emote is, as data: poses (Acting's channels), the seconds they are passed at, and what goes with them. A pair's
-- keys are on the hands meeting (0), a solo's and a held out hand's on their start. Plain module.
-- The dap is Kane and Doc's, pose for pose (bravoHome/Kane; the players' own cast of it, Assets/cinematics/dap_tiers),
-- with LEFT hands: a gun is in the right one. 67 and Gangnam Style are the Decoy's (decoyPose). Rock, paper, scissors
-- is their game (StationController/AtEase).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Acting = require(script.Parent.Acting)
local Dances = require(script.Parent.Dances)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local decoyPose = require(ReplicatedStorage.GlobalShared.Utils.decoyPose)

local pose = Acting.Pose
local CH = Acting.CHANNELS

local Moves = {}

-- The parts an emote on the move has (the rest is the walk's, or the gun's): each 0 or 1.
export type TShares = { Torso: number, Head: number, ArmR: number, ArmL: number, Legs: number }
export type TMove = {
	Keys: Acting.TKeys,
	-- { from, rate, damping }: how stiffly the body is on its keys.
	Springs: { { any } },
	-- { at, channel, speed }, in order.
	Kicks: { { any } },
}

-- ============================== On its own ==============================

-- Hanging, as the arm of a body that walks does: what an arm is let back to.
Moves.REST = pose({ ArmR = { 0.05, 0, 0.06 }, ArmL = { 0.05, 0, -0.06 } })

-- WAVE: the left arm thrown up past its place, swung wide from the shoulder three times, each a little less, and let fall.
-- It stays out of the head's outline: straight up beside it an R6 arm hides the face.
local function waving(out: number, roll: number): Acting.TPose
	return pose({
		Torso = { 0, 0, 0, 0.03, -0.12, roll },
		Head = { 0.06, 0, -roll * 1.6 },
		ArmL = { 2.85, 0, out },
		Raise = { 0.28, 0 },
	})
end
Moves.Wave = {
	Keys = {
		{ 0, Moves.REST },
		{ 0.08, pose({ Torso = { 0, 0, 0, -0.03, 0.08, 0 }, ArmL = { -0.15, 0, -0.16 } }) },
		{ 0.34, waving(-0.95, 0.09) },
		{ 0.54, waving(-0.12, -0.05) },
		{ 0.75, waving(-1, 0.09) },
		{ 0.95, waving(-0.16, -0.05) },
		{ 1.16, waving(-0.9, 0.07) },
		{ 1.36, waving(-0.3, -0.03) },
		{ 1.56, waving(-0.6, 0.02) },
		{ 1.86, pose({ ArmL = { 0.9, 0, -0.3 } }) },
		{ 2.02, Moves.REST },
		{ 9, Moves.REST },
	},
	Springs = { { 0, 22, 0.75 } },
	Kicks = {},
} :: TMove

-- ============================== A hand held out ==============================

-- The hand up for whoever comes, asking with it now and then; and nobody came: it sinks, goes up once more at a last hope,
-- and falls, the head after it. EMPTY is when it begins to.
local EMPTY = EmotesCore.OFFER_SECONDS - 1.95
local function offered(arm: number, nod: number): Acting.TPose
	return pose({
		Torso = { 0, 0, 0, 0.05, -0.16, 0.04 },
		Head = { 0.1 + nod, 0.14, 0 },
		-- Out past the head: straight up before it, the hand hid the face of whoever asks.
		ArmL = { arm + 0.15, 0, -0.52 },
		Raise = { 0.2, 0 },
	})
end
Moves.DapOffer = {
	Keys = {
		{ 0, Moves.REST },
		{ 0.24, offered(2.5, 0.06) },
		{ 1.4, offered(2.42, 0) },
		{ 1.6, offered(2.68, 0.1) },
		{ 1.8, offered(2.38, 0) },
		{ 2, offered(2.62, 0.06) },
		{ 2.25, offered(2.45, 0) },
		{ 4, offered(2.42, 0) },
		{ 4.2, offered(2.7, 0.1) },
		{ 4.4, offered(2.38, 0) },
		{ 4.62, offered(2.6, 0.04) },
		{ 4.9, offered(2.42, 0) },
		{ EMPTY, offered(2.42, 0) },
		{ EMPTY + 0.34, offered(1.85, -0.16) },
		{ EMPTY + 0.56, offered(2.5, 0.12) },
		{ EMPTY + 0.86, offered(2.46, 0.06) },
		{
			EMPTY + 1.16,
			pose({ Torso = { 0, 0, 0, -0.06, -0.12, 0 }, Head = { -0.2, 0.1, 0 }, ArmL = { 1.5, 0, -0.12 } }),
		},
		{
			EMPTY + 1.34,
			pose({ Torso = { 0, 0, 0, -0.17, 0, 0.03 }, Head = { -0.42, 0, 0.06 }, ArmL = { 0.02, 0, -0.04 } }),
		},
		{
			EMPTY + 1.7,
			pose({ Torso = { 0, 0, 0, -0.15, 0, 0.03 }, Head = { -0.4, 0, 0.06 }, ArmL = { 0, 0, -0.05 } }),
		},
		{ EMPTY + 1.95, Moves.REST },
		{ 20, Moves.REST },
	},
	Springs = { { 0, 18, 0.7 }, { EMPTY, 14, 0.8 }, { EMPTY + 1.1, 16, 0.5 } },
	Kicks = {},
} :: TMove

-- A fist out before the chest, shaken twice at whoever is near; left there, looked at, and dropped.
local function fisted(arm: number, nod: number): Acting.TPose
	return pose({
		Torso = { 0, 0, 0, -0.03, -0.25, 0 },
		Head = { 0.04 + nod, 0.2, 0 },
		ArmL = { arm, 0, 0.12 },
	})
end
Moves.RpsOffer = {
	Keys = {
		{ 0, Moves.REST },
		{ 0.22, fisted(1.7, 0.05) },
		{ 0.42, fisted(1.2, 0) },
		{ 0.62, fisted(1.7, 0.05) },
		{ 0.84, fisted(1.32, 0) },
		{ 2.3, fisted(1.32, 0) },
		{ 2.5, fisted(1.74, 0.06) },
		{ 2.7, fisted(1.18, -0.03) },
		{ 2.9, fisted(1.7, 0.05) },
		{ 3.14, fisted(1.32, 0) },
		{ 4.6, fisted(1.32, 0) },
		{ 4.8, fisted(1.7, 0.05) },
		{ 5, fisted(1.2, 0) },
		{ 5.24, fisted(1.32, 0) },
		{ EMPTY, fisted(1.32, 0) },
		{ EMPTY + 0.4, fisted(1.36, -0.34) },
		{ EMPTY + 0.95, fisted(1.3, -0.36) },
		{ EMPTY + 1.12, fisted(1.42, -0.3) },
		{
			EMPTY + 1.34,
			pose({ Torso = { 0, 0, 0, -0.16, 0, 0.03 }, Head = { -0.4, 0, 0.06 }, ArmL = { 0, 0, -0.04 } }),
		},
		{
			EMPTY + 1.7,
			pose({ Torso = { 0, 0, 0, -0.14, 0, 0.03 }, Head = { -0.36, 0, 0.06 }, ArmL = { 0, 0, -0.05 } }),
		},
		{ EMPTY + 1.95, Moves.REST },
		{ 20, Moves.REST },
	},
	Springs = { { 0, 20, 0.7 }, { EMPTY, 13, 0.85 }, { EMPTY + 1.1, 17, 0.5 } },
	Kicks = {},
} :: TMove

-- ============================== The dap ==============================

local LEGS = { FootR = { 0.68, 0.72, -0.3 }, FootL = { -0.6, -0.4, 0.3 } }
local RUN = pose({ Torso = { 0, 0, 0, -0.14, 0, 0 }, ArmR = { 0.9, 0, 0.2 }, ArmL = { -0.4, 0, -0.35 } })
local OFFER = pose({
	Torso = { 0, -0.04, -0.06, 0.05, -0.35, 0 },
	Head = { 0.12, 0.3, 0 },
	ArmR = { 0.15, 0, 0.35 },
	ArmL = { 2.45, 0, -0.18 },
	LegR = { -0.2, 0, 0.16 },
	LegL = { 0.2, 0, -0.16 },
})
local IDLE = pose({ ArmR = { 0.1, 0, 0.1 }, ArmL = { 0.1, 0, -0.1 } })
-- The whole left side drawn back behind them, low and wide, the other shoulder leading; and round and up out of it.
local WIND = pose({
	Torso = { 0, -0.15, -0.16, -0.28, 0.78, 0.1 },
	Head = { 0.25, -0.6, 0 },
	ArmR = { 0.8, 0, 0.5 },
	ArmL = { -1.05, 0, -0.92 },
	LegR = { 0.55, 0, 0.15 },
	LegL = { -0.55, 0, -0.15 },
})
local DEEP = pose({
	Torso = { 0, -0.32, -0.25, -0.36, 1.08, 0.16 },
	Head = { 0.33, -0.8, 0 },
	ArmR = { 1.2, 0, 0.5 },
	ArmL = { -1.6, 0, -0.68 },
	LegR = { 0.75, 0, 0.15 },
	LegL = { -0.75, 0, -0.15 },
})
local SWING = pose({
	Torso = { 0, -0.14, -0.2, -0.18, 0.1, 0 },
	Head = { 0.15, -0.1, 0 },
	ArmR = { 0.25, 0, 0.72 },
	ArmL = { 0.72, 0, -1.28 },
	LegR = { -0.35, 0, 0.15 },
	LegL = { 0.55, 0, -0.15 },
})
-- The palms: all of them behind it, the left foot planted ahead; locked, the weight sat back against the other's; one pull.
local SLAP = pose({
	Torso = { 0, -0.2, -0.32, -0.13, -0.58, 0 },
	Head = { 0.08, 0.43, 0 },
	ArmR = { -0.5, 0, 0.75 },
	ArmL = { 1.57, 0, 0.1 },
	FootR = LEGS.FootR,
	FootL = LEGS.FootL,
	LegR = { -0.55, 0, 0.16 },
	LegL = { 0.45, 0, -0.16 },
})
local GRIP = pose({
	Torso = { 0, -0.08, -0.13, -0.1, -0.82, 0.01 },
	Head = { 0.2, 0.64, 0 },
	ArmR = { 0, 0, 0.6 },
	ArmL = { 1.97, 0, 0.1 },
	FootR = LEGS.FootR,
	FootL = LEGS.FootL,
	LegR = { -0.45, 0, 0.16 },
	LegL = { 0.45, 0, -0.16 },
})
local PULL = pose({
	Torso = { 0, -0.24, -0.03, 0.04, -0.74, 0.02 },
	Head = { 0.17, 0.58, 0 },
	ArmR = { 0.18, 0, 0.7 },
	ArmL = { 1.82, 0, 0.1 },
	FootR = LEGS.FootR,
	FootL = LEGS.FootL,
	LegR = { -0.45, 0, 0.16 },
	LegL = { 0.45, 0, -0.16 },
})
-- Let go, and nothing made of it: the hand comes down and they stand (a cheer after it was taken out, 2026-12-25).
local OFF = pose({
	Torso = { 0, -0.05, 0.04, 0.03, -0.24, 0 },
	Head = { 0.06, 0.2, 0 },
	ArmR = { 0.12, 0, 0.3 },
	ArmL = { 1.05, 0, -0.22 },
	LegR = { 0.05, 0, 0.12 },
	LegL = { -0.05, 0, -0.12 },
})

-- Both are stopped dead on the slap this long (the pair's own seconds: the drawn frames, and a breath after them); every
-- time below is theirs, without it. The hands lock, and let go.
Moves.STOP = 0.12
local GRIP_AT = 0.24
Moves.FREE = 1

-- The two come apart a step as they let go, over this long, and the players have their bodies back after it.
Moves.APART = { Studs = 1.1, Seconds = 0.45 }

local function dapKeys(first: { { any } }): Acting.TKeys
	local free = Moves.FREE
	local keys = table.clone(first)
	for _, key in
		{
			{ -0.2, DEEP },
			{ -0.09, SWING },
			{ 0, SLAP },
			{ 0.04, SLAP },
			{ GRIP_AT, GRIP },
			{ GRIP_AT + 0.14, GRIP },
			{ GRIP_AT + 0.34, PULL },
			{ GRIP_AT + 0.54, GRIP },
			{ free - 0.04, GRIP },
			{ free + 0.2, OFF },
			{ free + 0.6, IDLE },
			{ 20, IDLE },
		}
	do
		table.insert(keys, key)
	end

	return keys
end
local DAP_SPRINGS =
	{ { -9, 14, 0.8 }, { -0.45, 17, 0.7 }, { -0.2, 27, 0.8 }, { 0.02, 17, 0.52 }, { Moves.FREE - 0.02, 14, 0.7 } }
local DAP_KICKS = { { 0.01, CH.TORSO + 3, 3.7 }, { 0.01, CH.HEAD, 3.2 }, { GRIP_AT + 0.3, CH.TORSO + 1, -1.7 } }
local HELD_OUT, RAN =
	{ { -9, OFFER }, { -0.7, OFFER }, { -0.4, WIND } }, { { -9, RUN }, { -0.8, RUN }, { -0.45, WIND } }

-- The dap of who held the hand out (`isFirst`) or answered it.
local DAPS = {
	[true] = { Keys = dapKeys(HELD_OUT), Springs = DAP_SPRINGS, Kicks = DAP_KICKS } :: TMove,
	[false] = { Keys = dapKeys(RAN), Springs = DAP_SPRINGS, Kicks = DAP_KICKS } :: TMove,
}
function Moves.DapOf(isFirst: boolean): TMove
	return DAPS[isFirst]
end

-- How high over the floor the palms are, theirs: the slap at the chest between them, up into the grip, one pull down
-- against each other and back.
local PALM_HIGH = {
	{ -0.2, 4 },
	{ 0, 4.15 },
	{ 0.03, 4.15 },
	{ GRIP_AT, 4.6 },
	{ GRIP_AT + 0.12, 4.55 },
	{ GRIP_AT + 0.32, 4 },
	{ GRIP_AT + 0.5, 4.6 },
	{ Moves.FREE, 4.6 },
	{ Moves.FREE + 0.2, 4.2 },
}
Moves.PALM_AT_SLAP = 4.15
-- How much of a step in for one who is far: into the slap, and back out as they come apart.
Moves.STEP_IN = { { -0.24, 0 }, { -0.02, 1 }, { Moves.FREE, 1 }, { Moves.FREE + 0.4, 0 } }
-- Before the slap the hand is swung on a path, from behind them out wide on their left and round to it, faster and faster:
-- an arm turned from pose to pose there goes over in a frame.
local SWING_SECONDS = 0.17
local BEHIND, WIDE = Vector3.new(-2.1, 0.35, 1.9), Vector3.new(-3.6, 1, -0.6)
local PALM_SHARE =
	{ { -SWING_SECONDS - 0.16, 0 }, { -SWING_SECONDS, 1 }, { Moves.FREE + 0.04, 1 }, { Moves.FREE + 0.24, 0 } }
-- Each from their own left: the two arms lie against each other, palm to palm, never through.
local PALM_ASIDE = 0.42
-- Let go, each hand is taken off to its own side and back to its own body before it is the pose's again: straight to
-- the pose the two arms went through each other.
local PART_FROM, PART_SECONDS, PART_ASIDE, PART_BACK = Moves.FREE - 0.05, 0.22, 1.1, 1.2

-- Where the left palm is at `t`, and how much of the arm is that point's: the body at `frame`, the palms meeting over the
-- floor point `middle` (`high` times as high as two avatars' own size), `aside` the way to this body's left.
function Moves.Palm(t: number, frame: CFrame, middle: Vector3, aside: Vector3, high: number): (Vector3?, number)
	local share = Acting.At(PALM_SHARE, t)
	if share <= 0 then return nil, 0 end
	local parted = Acting.Ease((t - PART_FROM) / PART_SECONDS)
	local off = aside * (PALM_ASIDE + PART_ASIDE * parted) - frame.LookVector * PART_BACK * parted
	local meet = middle + (Vector3.yAxis * Acting.At(PALM_HIGH, math.max(t, 0)) + off) * high
	local u = math.clamp((t + SWING_SECONDS) / SWING_SECONDS, 0, 1) ^ 1.5
	if u >= 1 then return meet, share end
	local from, wide = frame * BEHIND, frame * WIDE
	return from:Lerp(wide, u):Lerp(wide:Lerp(meet, u), u), share
end

-- ============================== A dap that misses ==============================

-- Kept too far apart to touch (a wall between them), both swing all the same: nothing there, the arm goes on round and
-- takes the chest with it; then the hand is looked at, and what was that.
local WHIFF = pose({
	Torso = { 0, -0.24, -0.34, -0.24, -0.95, -0.06 },
	Head = { 0, 0.5, 0 },
	ArmR = { -0.55, 0, 0.75 },
	ArmL = { 1.5, 0, 0.42 },
	FootR = { 0.75, 0.35, 0.14 },
	FootL = { -0.72, -0.6, 0 },
})
local ROUND = pose({
	Torso = { 0, -0.3, -0.28, -0.3, -1.3, -0.1 },
	Head = { -0.12, 0.62, 0 },
	ArmR = { -0.7, 0, 0.85 },
	ArmL = { 1.5, 0, 0.5 },
	FootR = { 0.75, 0.35, 0.14 },
	FootL = { -0.72, -0.6, 0 },
})
local PALM_SEEN = pose({
	Torso = { 0, -0.06, 0.02, 0.02, -0.3, 0.02 },
	Head = { -0.3, 0.2, 0.05 },
	ArmR = { 0.1, 0, 0.25 },
	ArmL = { 1.5, 0, 0.12 },
})
local WHAT = pose({
	Torso = { 0, 0, 0.04, 0.08, -0.05, 0 },
	Head = { 0.1, 0, 0.16 },
	ArmR = { 0.55, 0, 0.8 },
	ArmL = { 0.55, 0, -0.8 },
})
local function missKeys(first: { { any } }): Acting.TKeys
	local keys = table.clone(first)
	for _, key in
		{
			{ -0.2, DEEP },
			{ -0.09, SWING },
			{ 0.03, WHIFF },
			{ 0.2, ROUND },
			{ 0.62, PALM_SEEN },
			{ 0.98, PALM_SEEN },
			{ 1.26, WHAT },
			{ 1.6, WHAT },
			{ 1.95, IDLE },
			{ 20, IDLE },
		}
	do
		table.insert(keys, key)
	end

	return keys
end
local MISS_SPRINGS = { { -9, 14, 0.8 }, { -0.45, 17, 0.7 }, { -0.2, 27, 0.8 }, { 0.1, 13, 0.75 } }
local MISSES = {
	[true] = { Keys = missKeys(HELD_OUT), Springs = MISS_SPRINGS, Kicks = {} } :: TMove,
	[false] = { Keys = missKeys(RAN), Springs = MISS_SPRINGS, Kicks = {} } :: TMove,
}
function Moves.MissOf(isFirst: boolean): TMove
	return MISSES[isFirst]
end
-- The eyes are on their own hand between these, and the players have their bodies back at MISS_FREE.
Moves.MISS_LOOK = { 0.12, 1.02 }
Moves.MISS_FREE = 1.2

-- The palm of one that misses: the same swing, at the air an arm's length ahead, and the arm is the pose's as it goes by.
local AHEAD = Vector3.new(-0.3, 1.15, -2.35)
function Moves.PalmMissed(t: number, frame: CFrame): (Vector3?, number)
	local share = Acting.At(PALM_SHARE, math.min(t, 0)) * (1 - Acting.Ease(t / 0.14))
	if share <= 0 then return nil, 0 end
	local u = math.clamp((t + SWING_SECONDS) / SWING_SECONDS, 0, 1) ^ 1.5
	local from, wide, to = frame * BEHIND, frame * WIDE, frame * AHEAD
	return from:Lerp(wide, u):Lerp(wide:Lerp(to, u), u), share
end

-- ============================== Rock, paper, scissors ==============================

local FEET = { FootR = { 0.7, -0.4, 0.14 }, FootL = { -0.62, 0.35, 0 } }
local FIST_UP = pose({
	Torso = { 0, 0, 0, -0.02, -0.38, 0.03 },
	Head = { 0.02, 0.3, 0 },
	ArmR = { 0.02, 0, 0.3 },
	ArmL = { 1.95, 0, 0.3 },
	FootR = FEET.FootR,
	FootL = FEET.FootL,
})
local FIST_DOWN = pose({
	Torso = { 0, -0.2, -0.12, -0.17, -0.46, 0 },
	Head = { 0.12, 0.34, 0 },
	ArmR = { -0.22, 0, 0.36 },
	ArmL = { 1.08, 0, 0.22 },
	FootR = FEET.FootR,
	FootL = FEET.FootL,
})
-- Before it is thrown: the arm drawn back up beside the head, the chest wound round after it and the weight on the back foot.
local COCKED = pose({
	Torso = { 0, 0.02, 0.1, 0.1, 0.34, 0.05 },
	Head = { 0.02, -0.26, 0 },
	ArmR = { 0.7, 0, 0.34 },
	ArmL = { 2.75, 0, -0.2 },
	FootR = FEET.FootR,
	FootL = FEET.FootL,
})
-- Shown high and out past the shoulder: at the chest, a player's own back hid their throw from their own camera.
local THROW = pose({
	Torso = { 0, -0.12, -0.2, -0.08, -0.28, 0.02 },
	Head = { 0.08, 0.22, 0 },
	ArmR = { -0.62, 0, 0.5 },
	ArmL = { 2.42, 0, -0.86 },
	FootR = FEET.FootR,
	FootL = FEET.FootL,
})
-- The same again: a start back from it.
local DRAW = pose({
	Torso = { 0, -0.02, 0.06, 0.1, -0.3, 0 },
	Head = { 0.2, 0.24, 0.12 },
	ArmR = { 0.1, 0, 0.5 },
	ArmL = { 2.5, 0, -0.66 },
	FootR = FEET.FootR,
	FootL = FEET.FootL,
})
-- Won: the fist and the other arm up at the sky and the chest under them, and the laugh.
local WINNER = pose({
	Torso = { 0.06, 0.03, 0.16, 0.26, 0.05, -0.06 },
	Head = { 0.3, -0.05, 0.05 },
	ArmR = { 2.75, 0, 0.42 },
	ArmL = { 2.7, 0, -0.5 },
	FootR = { 0.74, -0.3, 0.1 },
	FootL = { -0.7, 0.2, 0 },
})
local LAUGH = pose({
	Torso = { 0.04, -0.1, 0.1, 0.12, 0.1, -0.04 },
	Head = { 0.42, 0, 0.08 },
	ArmR = { 2.45, 0, 0.6 },
	ArmL = { 2.3, 0, -0.75 },
	FootR = { 0.74, -0.3, 0.1 },
	FootL = { -0.7, 0.2, 0 },
})
-- Lost: the playing hand up to the head, the rest of them going down round it; then the head shaken over it.
local LOSER = pose({
	Torso = { 0, -0.3, 0.08, -0.38, 0.12, -0.1 },
	Head = { -0.32, -0.1, 0.12 },
	ArmR = { 0.3, 0, 0.2 },
	ArmL = { 2.75, 0, 0.02 },
	FootR = { 0.48, -0.4, 0.2 },
	FootL = { -0.48, 0.3, 0.02 },
})
local function sorry(turn: number): Acting.TPose
	return pose({
		Torso = { 0, -0.26, 0.04, -0.34, 0.1, -0.06 },
		Head = { -0.4, turn, 0.04 },
		ArmR = { 0.2, 0, 0.14 },
		ArmL = { 0.35, 0, -0.1 },
		FootR = { 0.48, -0.4, 0.2 },
		FootL = { -0.48, 0.3, 0.02 },
	})
end

-- Seconds into a go that the hand opens into its throw, and that it is held out for all to see.
Moves.OPENS_AT = 1
Moves.SHOWN_AT = 1.12
-- The two dap this far apart: the slap leans both chests in, and they are never to be nearer than 3.3 studs.
Moves.DAP_APART = EmotesCore.APART + 0.16
-- They play this far apart: at a dap's distance the hands held out would be in each other's chests.
Moves.RPS_APART = 5.7
Moves.SHAPES = { [EmotesCore.ROCK] = "Rock", [EmotesCore.PAPER] = "Open", [EmotesCore.SCISSORS] = "Scissors" }

-- The playing hand's beats (fingerHands.TBeat). The fist is held upright, its fingers to the side
-- (the user, 2026-12-26: never with the palm turned down). Paper and scissors roll the arm as they open: the palm is the
-- arm's own end, so it looks at the other, and the fingers stand up off its top edge, seen by both players.
Moves.HAND_OUT = { 0, "Rock", 26, 0, 0, 0.7 }
-- Held out to whoever is near: clenched on every shake, loosened and closed again finger by finger while it waits, then
-- turned over to beckon twice; with nobody come, opened, palm up, looked into, and let go limp.
Moves.HAND_OFFER = {
	Moves.HAND_OUT,
	{ 0.14, "Loose", 20, 0.08, 0, 0.8 },
	{ 0.32, "Rock", 34, 0, 0, 0.7 },
	{ 0.53, "Loose", 20, 0.08, 0, 0.8 },
	{ 0.73, "Rock", 34, 0, 0, 0.6 },
	{ 1.3, "Loose", 13, 0.12, 0, 0.8 },
	{ 1.6, "Rock", 17, 0, 0, 0.7 },
	{ 2.38, "Loose", 20, 0.08, 0, 0.8 },
	{ 2.58, "Rock", 34, 0, 0, 0.7 },
	{ 2.8, "Loose", 20, 0.08, 0, 0.8 },
	{ 3.02, "Rock", 34, 0, 0, 0.6 },
	{ 3.42, "Cup", 20, 1.35, 0.3, 0.65 },
	{ 3.7, "Loose", 24, 1.35, 0, 0.75 },
	{ 3.88, "Cup", 22, 1.35, 0.3, 0.65 },
	{ 4.08, "Loose", 24, 1.35, 0, 0.75 },
	{ 4.3, "Rock", 24, 0, 0, 0.7 },
	{ 4.7, "Loose", 20, 0.08, 0, 0.8 },
	{ 4.88, "Rock", 34, 0, 0, 0.6 },
	{ EMPTY + 0.12, "Open", 20, 1.35, 0.85, 0.6 },
	{ EMPTY + 0.62, "Cup", 14, 1.35, 0.3, 0.8 },
	{ EMPTY + 0.86, "Open", 18, 1.35, 0.85, 0.6 },
	{ EMPTY + 1.1, "Relaxed", 14, 0, 0, 0.8 },
}
-- Clenched on the way down into each blow and let loose over it; wound the other way before it is thrown.
Moves.HAND_COUNT = {
	{ 0, "Rock", 34, 0, 0, 0.7 },
	{ 0.1, "Loose", 20, 0.08, 0, 0.8 },
	{ 0.26, "Rock", 34, 0, 0, 0.7 },
	{ 0.46, "Loose", 20, 0.08, 0, 0.8 },
	{ 0.63, "Rock", 34, 0, 0, 0.7 },
	{ 0.83, "Rock", 30, 0.42, 0, 0.8 },
}
Moves.HAND_SIGNS = {
	Rock = { 0, "Rock", 40, 0, 0, 0.6 },
	Open = { 0, "Open", 30, -1.55, -0.12, 0.55 },
	Scissors = { 0, "Scissors", 32, -1.55, -0.5, 0.55 },
}
-- After the last throw. Won: up over the head, straight on along the arm, and used: the scissors snip, the open hand
-- ripples, the fist clenches on each pump. Lost: it goes limp.
Moves.HAND_AFTER = {
	Rock = {
		{ 0.1, "Rock", 34, 0, 0, 0.7 },
		{ 0.4, "Loose", 20, 0, 0, 0.8 },
		{ 0.52, "Rock", 36, 0, 0, 0.6 },
		{ 0.78, "Loose", 20, 0, 0, 0.8 },
		{ 0.9, "Rock", 36, 0, 0, 0.6 },
		{ 1.18, "Loose", 20, 0, 0, 0.8 },
		{ 1.3, "Rock", 36, 0, 0, 0.6 },
	},
	Open = {
		{ 0.12, "Open", 18, -1.55, 0.42, 0.7 },
		{ 0.46, "Cup", 15, -1.55, 0.1, 0.8 },
		{ 0.66, "Open", 17, -1.55, 0.42, 0.6 },
		{ 0.88, "Cup", 15, -1.55, 0.1, 0.8 },
		{ 1.08, "Open", 17, -1.55, 0.42, 0.6 },
		{ 1.42, "Rock", 13, 0, 0, 0.9 },
	},
	Scissors = {
		{ 0.12, "Scissors", 18, -1.55, 0.2, 0.7 },
		{ 0.46, "Snip", 44, -1.55, 0.2, 0.7 },
		{ 0.57, "Scissors", 30, -1.55, 0.2, 0.6 },
		{ 0.74, "Snip", 44, -1.55, 0.2, 0.7 },
		{ 0.85, "Scissors", 30, -1.55, 0.2, 0.6 },
		{ 1.02, "Snip", 44, -1.55, 0.2, 0.7 },
		{ 1.13, "Scissors", 30, -1.55, 0.2, 0.6 },
		{ 1.42, "Rock", 13, 0, 0, 0.9 },
	},
	Lost = {
		{ 0.16, "Relaxed", 11, -0.5, 0, 0.9 },
		{ 1.4, "Rock", 12, 0, 0, 0.9 },
	},
}

-- A whole game of `goes`, won by this body or lost.
function Moves.Rps(goes: number, isWinner: boolean, isFirst: boolean): TMove
	local keys: Acting.TKeys =
		{ { -9, if isFirst then FIST_DOWN else RUN }, { -0.62, if isFirst then FIST_DOWN else RUN } }
	table.insert(keys, { -0.2, FIST_UP })
	local each = EmotesCore.THROW_SECONDS
	for go = 1, goes do
		local at = (go - 1) * each
		for _, key in
			{
				{ at, FIST_DOWN },
				{ at + 0.17, FIST_UP },
				{ at + 0.36, FIST_DOWN },
				{ at + 0.54, FIST_UP },
				{ at + 0.73, FIST_DOWN },
				{ at + 0.94, COCKED },
				{ at + Moves.SHOWN_AT, THROW },
			}
		do
			table.insert(keys, key)
		end
		if go < goes then
			table.insert(keys, { at + 1.26, THROW })
			table.insert(keys, { at + 1.38, DRAW })
		end
	end
	local over = goes * each
	table.insert(keys, { over + 0.08, THROW })
	local after = if isWinner
		then {
			{ 0.36, WINNER },
			{ 0.56, LAUGH },
			{ 0.76, WINNER },
			{ 0.96, LAUGH },
			{ 1.16, WINNER },
			{ 1.4, LAUGH },
			{ 1.85, IDLE },
		}
		else {
			{ 0.4, LOSER },
			{ 0.8, LOSER },
			{ 1.04, sorry(0.35) },
			{ 1.24, sorry(-0.35) },
			{ 1.44, sorry(0.25) },
			{ 1.62, sorry(-0.1) },
			{ 2, IDLE },
		}
	for _, key in after do
		table.insert(keys, { over + key[1], key[2] })
	end
	table.insert(keys, { over + 20, IDLE })

	return {
		Keys = keys,
		Springs = { { -9, 14, 0.8 }, { -0.3, 24, 1 }, { over + 0.1, 15, 0.7 }, { over + 0.9, 13, 0.8 } },
		Kicks = if isWinner then {} else { { over + 0.12, CH.HEAD, -2.4 } },
	}
end

-- ============================== The Decoy's dances ==============================

-- 67 goes from slow to a blur over a whole number of trades and drops back to slow: this many seconds (23 of them, by
-- decoyPose's own speeds). Gangnam Style is round again after its three moves, twice over its steps.
Moves.SIX_SEVEN_SECONDS = 23 / 3.36667
Moves.ROUNDS = table.freeze({
	SixSeven = Moves.SIX_SEVEN_SECONDS,
	Gangnam = 24 * decoyPose.BEAT_SECONDS,
	Dab = 99,
	Floss = Dances.ROUNDS.Floss,
	Huss = Dances.ROUNDS.Huss,
	Aura = Dances.ROUNDS.Aura,
	CopyMe = Dances.ROUNDS.CopyMe,
	CopyThem = Dances.ROUNDS.CopyThem,
}) :: { [string]: number }

-- The Dab is one held pose: how much of it there is, drawn back the other way first, thrown past it and held. Once.
local DAB = { { 0, 0 }, { 0.11, -0.2 }, { 0.24, 1.09 }, { 0.36, 0.97 }, { 0.48, 1 }, { 99, 1 } }

-- Half of each part's size, and where its middle is from its pivot.
local HALVES = table.freeze({
	Vector3.new(1, 1, 0.5),
	Vector3.new(0.6, 0.6, 0.6),
	Vector3.new(0.5, 1, 0.5),
	Vector3.new(0.5, 1, 0.5),
	Vector3.new(0.5, 1, 0.5),
	Vector3.new(0.5, 1, 0.5),
})
local MIDDLES = table.freeze({
	Vector3.zero,
	Vector3.new(0, 0.6, 0),
	Vector3.new(0.5, -0.5, 0),
	Vector3.new(-0.5, -0.5, 0),
	Vector3.new(0, -1, 0),
	Vector3.new(0, -1, 0),
})

-- How high the lowest corner of the whole body in `turns` is (studs, off its middle: -3 is the floor).
local function lowestOf(turns: { CFrame }): number
	local low = math.huge
	for part, pivot in Acting.PIVOTS do
		local held = if part == 1 then turns[1] else turns[1] * CFrame.new(pivot) * turns[part]
		local half = HALVES[part]
		local reach = math.abs(held.XVector.Y) * half.X
			+ math.abs(held.YVector.Y) * half.Y
			+ math.abs(held.ZVector.Y) * half.Z
		low = math.min(low, (held * MIDDLES[part]).Y - reach)
	end

	return low
end

-- Each part of a body doing `dance` at `t` (its own seconds, round and round), about its pivot as Joints writes them, into
-- `turns`. `rows` is scratch, a table a part. `left` is how much of it is still there, 1 till it is let go of: every slide and turn
-- goes home by its own number, so an arm comes down before the body, where the shortest turn took it round behind.
function Moves.Danced(
	dance: decoyPose.TPose,
	t: number,
	left: number,
	rows: decoyPose.TRows,
	turns: { CFrame },
	facing: number?
)
	for part, row in dance.Rows do
		if not rows[part] then continue end
		table.move(row, 1, #row, 1, rows[part])
	end
	local move = dance.Move
	if move then
		local round = Moves.ROUNDS[dance.Name]
		move(rows, t % round, round)
		if facing and rows[7] then rows[7][5] = facing end
	end
	local share = if move then left else Acting.At(DAB, t) * left
	if share ~= 1 then
		for _, row in rows do
			for channel, value in row do
				row[channel] = value * share
			end
		end
	end
	for part, pivot in Acting.PIVOTS do
		local row, joint = rows[part], decoyPose.JOINTS[part]
		turns[part] = CFrame.new(joint.X + row[1] - pivot.X, joint.Y + row[2] - pivot.Y, joint.Z + row[3] - pivot.Z)
			* CFrame.Angles(row[4], row[5], row[6])
			* CFrame.new(pivot - joint)
	end
	if move then
		-- A dance that hops, floats or turns round does it whole (the seventh row).
		local whole = rows[7]
		if whole and (whole[2] ~= 0 or whole[3] ~= 0 or whole[5] ~= 0) then
			turns[1] = CFrame.new(0, whole[2], 0)
				* CFrame.Angles(0, whole[5], 0)
				* CFrame.new(0, 0, whole[3])
				* turns[1]
		end
		if left == 1 then return end
	end

	-- A held pose is stood on its lowest corner, as the doll is; a dance on its way out is kept out of the floor.
	local low = lowestOf(turns)
	if not move or low < -3 then
		turns[1] += Vector3.new(0, -3 - low, 0)
	end
end

return Moves
