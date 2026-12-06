-- The Grasp of the Grave as it is seen (lichFx's kit, the hand of Assets/models/Abilities/SkeletonHand as a rig of
-- rigid pieces posed by code: lichRigs' Claw, Reach and Smash): a giant skeleton forearm clawing up out of the floor,
-- fingers flung wide, sliding on (slow, then faster) and steering as it goes, its elbow ploughing a furrow (rock stood
-- up either side of it, bricks thrown off it), leaning into its way and its turns and its fingers clawing the air;
-- then toppling over as it slides on, one motion that never stops, its fingers reaching and its way held, palm first
-- onto what it was sent at: the palm's blow, the floor broken round it, and the hand lying there a moment before it
-- sinks. Its elbow stays in its hole the whole way: every pose leans about it.
-- One rig a caster, twenty pieces moved in one call a frame.
local lichFx = require(script.Parent.lichFx)
local lichRigs = require(script.Parent.lichRigs)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LichCore = require(ReplicatedStorage.GlobalShared.Core.LichCore)

local graspFx = {}

-- Called as a hand claws out (its caster, where, its size), as it starts down (where its palm will land, its reach,
-- seconds until it does) and as it lands (the palm's middle, its reach).
graspFx.OnBurst = nil :: ((casterId: number, at: Vector3, size: number) -> ())?
graspFx.OnFalling = nil :: ((casterId: number, palm: Vector3, radius: number, seconds: number) -> ())?
graspFx.OnLanded = nil :: ((casterId: number, palm: Vector3, radius: number) -> ())?
-- Called each time the sliding hand tears the floor (where).
graspFx.OnTorn = nil :: ((casterId: number, at: Vector3) -> ())?

local UP = Vector3.yAxis
local Hand = lichRigs.Hand
local GraspTune = LichCore.Grasp

local Tune = table.freeze({
	BURST = {
		Core = NumberRange.new(1, 1),
		Slit = NumberRange.new(4, 5),
		DarkSlit = NumberRange.new(1, 2),
		Shell = NumberRange.new(10, 14),
		Shade = NumberRange.new(5, 7),
		Scorch = NumberRange.new(1, 1),
		Puffs = NumberRange.new(8, 11),
		Chips = NumberRange.new(18, 26),
		Geyser = NumberRange.new(10, 14),
		Pixels = NumberRange.new(8, 12),
		Pool = NumberRange.new(1, 1),
	},
	DUST = {
		Puffs = NumberRange.new(2, 3),
		Chips = NumberRange.new(3, 5),
		Heat = NumberRange.new(1, 1),
		Motes = NumberRange.new(2, 3),
		Shade = NumberRange.new(1, 2),
	},
	SINK = { Puffs = NumberRange.new(6, 9), Chips = NumberRange.new(8, 12), Pixels = NumberRange.new(6, 9) },
	-- Clawing out: from all of it under the floor, up past where it stands and back (RISE_OVERSHOOT), its fingers flung
	-- wide (Reach) and closing to the claw over the last CLOSE of the burst; it comes up turned TWIST radians and
	-- unwinds. The floor round its hole is broken HOLE studs out (times its size), BRICKS of it thrown.
	RISE_OVERSHOOT = 1.5,
	CLOSE = 0.45,
	TWIST = 0.9,
	HOLE = 3.2,
	BRICKS = 12,
	-- Sliding: it follows the server's word carried on at the speed and turn of the last two words (never more than
	-- AHEAD_MOST seconds past the last), on a spring (FOLLOW a second, its facing at TURN); leans LEAN radians into
	-- its way and ROLL radians into a turn a radian a second (ROLL_MOST at the most), sways SWAY at SWAY_RATE, and its
	-- fingers claw the air: CLAW of the way to Reach and back at CLAW_RATE, each finger a beat behind the last.
	AHEAD_MOST = 0.2,
	FOLLOW = 16,
	TURN = 16,
	LEAN = 0.2,
	ROLL = 0.09,
	ROLL_MOST = 0.38,
	SWAY = 0.05,
	SWAY_RATE = 7,
	CLAW = 0.34,
	CLAW_RATE = 11,
	-- The floor is ploughed as its hole slides (every GraspTune.CRACK_EVERY): dust, a glowing square PRINT studs across
	-- where the hole was, rock stood up on each side WAKE_IN studs out and, OUTER of the time, WAKE_OUT (all times its
	-- size), WAKE_WIDTH of the way from the narrowest chunk to the widest, standing WAKE_HOLD seconds, and
	-- THROWN bricks thrown off each side within THROW_FAN degrees of straight out, BOW more ahead of it.
	WAKE_IN = 1.7,
	WAKE_OUT = 3.1,
	WAKE_WIDTH = NumberRange.new(0.45, 1),
	WAKE_HOLD = NumberRange.new(1.2, 1.8),
	OUTER = 0.5,
	THROWN = 2,
	THROW_FAN = 35,
	BOW = 1,
	PRINT = 2.4,
	-- Coming down as it slides on: from its slide's lean over to the palm's pose (Smash) tipped SLAM_TILT_DEG further
	-- so the palm is on the floor, as a thing toppling goes, slow and then faster (FALL_POWER), its fingers reaching
	-- wide over the first REACH_SHARE of it and closing onto the floor after.
	SLAM_TILT_DEG = 26,
	FALL_POWER = 1.5,
	REACH_SHARE = 0.45,
	-- Landed: the floor broken CRATER of its reach out, SLAM_BRICKS of it thrown; the hand jolts JOLT radians back up
	-- and settles over JOLT_SECONDS; then it sinks SINK_DEPTH studs (times its size), turning a little.
	CRATER = 0.9,
	SLAM_BRICKS = 16,
	JOLT = 0.07,
	JOLT_SECONDS = 0.3,
	SINK_DEPTH = 9,
	-- Soul light off its claws a second: sliding, and at rest.
	GLOW_RATE = 14,
	-- Gone with nothing dealt, it drops back into its hole this fast.
	DROP_SECONDS = 0.35,
})

type THand = {
	CasterId: number,
	Rig: lichFx.TRig?,
	Size: number,
	-- The elbow's hole and the flat way the palm looks, as drawn; as the server last said (carried on since); and how
	-- fast that moved and turned between its last two words (studs a second, radians a second), at what age.
	At: Vector3,
	Way: Vector3,
	WantAt: Vector3,
	WantWay: Vector3,
	Velocity: Vector3,
	Spin: number,
	Told: Vector3,
	ToldWay: Vector3,
	ToldAt: number,
	Ahead: number,
	-- How hard it is turning, as drawn (radians a second, eased).
	Turning: number,
	-- Coming down, it slides on from GlideFrom this far along its way, from a lean of FallLean.
	GlideFrom: Vector3,
	Glide: number,
	FallLean: number,
	-- The match's seconds since it clawed out, since it started down (nil while it stands) and how long that takes.
	Age: number,
	FallAge: number?,
	FallSeconds: number,
	Palm: Vector3,
	Radius: number,
	HasLanded: boolean,
	-- Dropped with nothing dealt: the age it was.
	DroppedAt: number?,
	-- How far its hole has slid since the floor was last torn.
	Slid: number,
	Glow: lichFx.TRider?,
	HasSunk: boolean,
}

local hands: { [number]: THand } = {}
local random = Random.new()
local turns: { CFrame } = table.create(#Hand.Bones, CFrame.identity)

local FOREARM = 0
-- Each bone's finger (0 for none), so the fingers can claw one after another.
local fingers: { number } = table.create(#Hand.Bones, 0)
for index, bone in Hand.Bones do
	if bone.Name == "Forearm" then FOREARM = index end
	local name = bone.Name
	fingers[index] = if string.sub(name, 1, 5) == "Index"
		then 1
		elseif string.sub(name, 1, 6) == "Middle" then 2
		elseif string.sub(name, 1, 4) == "Ring" then 3
		elseif string.sub(name, 1, 6) == "Little" then 4
		elseif string.sub(name, 1, 5) == "Thumb" then 5
		else 0
end

-- 0 to 1 past 1 and back: `overshoot` is how hard.
local function backOut(share: number, overshoot: number): number
	local t = share - 1
	return 1 + (overshoot + 1) * t * t * t + overshoot * t * t
end

-- The flat unit `way` turned `share` of its angle onto the flat unit `want`: by its angle, so a hand whipped half
-- round never passes through nothing as a blend of two opposite ways does.
local function turnOnto(way: Vector3, want: Vector3, share: number): Vector3
	local angle = math.atan2(way:Cross(want).Y, way:Dot(want))
	return CFrame.Angles(0, angle * math.clamp(share, 0, 1), 0) * way
end

local function smooth(share: number): number
	local t = math.clamp(share, 0, 1)
	return t * t * (3 - 2 * t)
end

-- The pose `share` of the way from `from` to `to` into `turns`, the fingers' own share by `fingerShare` when given.
local function blend(from: { CFrame }, to: { CFrame }, share: number, fingerShare: ((finger: number) -> number)?)
	for index = 1, #turns do
		local finger = fingers[index]
		local own = if finger ~= 0 and fingerShare then fingerShare(finger) else share
		turns[index] = from[index]:Lerp(to[index], own)
	end
end

-- A hand claws out of the floor at `at` for Lich `casterId`, its palm looking along the flat unit `way`, `size` times
-- the model.
function graspFx.Burst(casterId: number, at: Vector3, way: Vector3, size: number)
	graspFx.Drop(casterId)
	local floor = lichFx.Floor(at)
	local rig = lichFx.NewRig("SkeletonHand", Hand.Bones)
	local hand: THand = {
		CasterId = casterId,
		Rig = rig,
		Size = size,
		At = floor,
		Way = way,
		WantAt = floor,
		WantWay = way,
		Velocity = Vector3.zero,
		Spin = 0,
		Told = floor,
		ToldWay = way,
		ToldAt = -1,
		Ahead = 0,
		Turning = 0,
		GlideFrom = floor,
		Glide = 0,
		FallLean = 0,
		Age = 0,
		FallAge = nil,
		FallSeconds = GraspTune.FALL,
		Palm = floor,
		Radius = 0,
		HasLanded = false,
		DroppedAt = nil,
		Slid = 0,
		Glow = nil,
		HasSunk = false,
	}
	local piece = if rig then lichFx.Piece(rig, "Hand") else nil
	if piece then
		hand.Glow = lichFx.Ride("HandGlow", piece, Vector3.new(8, 9, 4) * size, CFrame.new(0, 4 * size, 0))
	end
	hands[casterId] = hand

	lichFx.Burst("HandBurst", Tune.BURST, floor, UP, lichFx.Sized(size))
	lichFx.Crater(floor, Tune.HOLE * size, nil, GraspTune.BURST + 0.4)
	lichFx.Bricks(floor, Tune.BRICKS)
	lichFx.Flash(floor, 0.9, lichFx.SOUL)
	local onBurst = graspFx.OnBurst
	if onBurst then onBurst(casterId, floor, size) end
end

-- Where `casterId`'s sliding hand is and faces now, as the server says.
function graspFx.Move(casterId: number, at: Vector3, way: Vector3)
	local hand = hands[casterId]
	if not hand or hand.FallAge then return end
	-- What it did between this word and the last, to carry it on until the next.
	local since = hand.Age - hand.ToldAt
	if hand.ToldAt >= 0 and since > 1e-3 then
		local last, lastWay = hand.Told, hand.ToldWay
		hand.Velocity = (at - last) / since * Vector3.new(1, 0, 1)
		hand.Spin = math.atan2(lastWay.Z * way.X - lastWay.X * way.Z, lastWay.X * way.X + lastWay.Z * way.Z) / since
	end
	hand.ToldAt = hand.Age
	hand.Told = at
	hand.ToldWay = way
	hand.Ahead = 0
	hand.WantAt = at
	hand.WantWay = way
end

-- `casterId`'s hand comes down: from its hole at `at` along the flat unit `way`, its palm landing at `palm` with a
-- reach of `radius` in `seconds`.
function graspFx.Slam(casterId: number, at: Vector3, way: Vector3, palm: Vector3, radius: number, seconds: number)
	local hand = hands[casterId]
	if not hand or hand.FallAge then return end
	hand.WantAt = at
	hand.WantWay = way
	hand.FallAge = hand.Age
	hand.FallSeconds = seconds
	hand.Palm = lichFx.Floor(palm)
	-- It glides on as it rears: whatever its palm lands past its reach.
	local flat = (palm - at) * Vector3.new(1, 0, 1)
	hand.GlideFrom = at
	hand.Glide = math.max(flat:Dot(way) - GraspTune.PALM_AHEAD * hand.Size, 0)
	hand.Radius = radius
	local onFalling = graspFx.OnFalling
	if onFalling then onFalling(casterId, hand.Palm, radius, seconds) end
end

local function release(hand: THand)
	if hand.Rig then lichFx.DropRig(hand.Rig) end
	if hand.Glow then lichFx.Unride(hand.Glow, 0) end
end

-- Gone at once.
function graspFx.Drop(casterId: number)
	local hand = hands[casterId]
	if not hand then return end
	hands[casterId] = nil
	release(hand)
end

-- Gone with nothing dealt: it drops back into its hole.
function graspFx.Gone(casterId: number)
	local hand = hands[casterId]
	if hand and not hand.DroppedAt then hand.DroppedAt = hand.Age end
end

-- The hand's hole `casterId` has out, or nil.
function graspFx.HoleOf(casterId: number): Vector3?
	local hand = hands[casterId]
	return if hand then hand.At else nil
end

-- The floor ploughed where the hole has slid to: dust, rock stood up either side of the furrow, bricks thrown off it.
local function tear(hand: THand)
	local size = hand.Size
	local way = hand.Way
	local side = Vector3.new(-way.Z, 0, way.X)
	lichFx.Burst("HandDust", Tune.DUST, hand.At, UP, lichFx.Sized(size))
	lichFx.Print(hand.At, Tune.PRINT * size)
	for sign = -1, 1, 2 do
		local out = side * sign
		local width, range = Tune.WAKE_WIDTH, Tune.WAKE_HOLD
		local hold = random:NextNumber(range.Min, range.Max)
		-- Leant back off the furrow, as a crater's chunks lean off its middle: their studs face it and up.
		local facing = (UP * 0.6 - out).Unit
		lichFx.PushSlab(hand.At + out * (Tune.WAKE_IN * size), facing, random:NextNumber(width.Min, width.Max), 0, hold)
		lichFx.Bricks(hand.At + out * size, Tune.THROWN, out, Tune.THROW_FAN)
		if random:NextNumber() > Tune.OUTER then continue end
		lichFx.PushSlab(
			hand.At + out * (Tune.WAKE_OUT * size) - way * size,
			facing,
			random:NextNumber(width.Min, (width.Min + width.Max) / 2),
			0.04,
			hold * 0.8
		)
	end
	lichFx.Bricks(hand.At + way * (2 * size), Tune.BOW, way, Tune.THROW_FAN)
	local onTorn = graspFx.OnTorn
	if onTorn then onTorn(hand.CasterId, hand.At) end
end

-- One hand's frame. False once it is gone.
local function stepHand(hand: THand, dt: number): boolean
	hand.Age += dt
	local age = hand.Age
	local size = hand.Size
	local poses = Hand.Poses
	local lean = 0
	local roll = 0
	local sunk = 0
	local twist = 0

	local droppedAt = hand.DroppedAt
	local fallAge = hand.FallAge
	if droppedAt then
		local gone = (age - droppedAt) / Tune.DROP_SECONDS
		if gone >= 1 then return false end
		blend(poses.Claw, poses.Reach, 0.3)
		sunk = Hand.Height * size * gone * gone
	elseif age < GraspTune.BURST then
		-- Up out of the floor, turned, its fingers flung wide and closing.
		local share = age / GraspTune.BURST
		local up = backOut(math.clamp(share / 0.7, 0, 1), Tune.RISE_OVERSHOOT)
		sunk = Hand.Height * size * (1 - up)
		twist = Tune.TWIST * (1 - smooth(share / 0.8))
		blend(poses.Reach, poses.Claw, smooth((share - (1 - Tune.CLOSE)) / Tune.CLOSE))
		lean = -0.12 * math.sin(share * math.pi)
	elseif not fallAge then
		-- Sliding: after the server's word carried on as it was going, on a spring, leaning into its way and its turn,
		-- its fingers clawing one after another.
		if hand.ToldAt >= 0 and hand.Ahead < Tune.AHEAD_MOST then
			local carry = math.min(dt, Tune.AHEAD_MOST - hand.Ahead)
			hand.Ahead += carry
			hand.WantAt += hand.Velocity * carry
			hand.WantWay = CFrame.Angles(0, hand.Spin * carry, 0) * hand.WantWay
		end
		local follow = 1 - math.exp(-Tune.FOLLOW * dt)
		local before = hand.At
		local beforeWay = hand.Way
		hand.At = hand.At:Lerp(hand.WantAt, follow)
		hand.Way = turnOnto(hand.Way, hand.WantWay, 1 - math.exp(-Tune.TURN * dt))
		local turned = math.atan2(beforeWay.Z * hand.Way.X - beforeWay.X * hand.Way.Z, beforeWay:Dot(hand.Way))
		hand.Turning += (turned / math.max(dt, 1e-3) - hand.Turning) * (1 - math.exp(-8 * dt))
		local moved = (hand.At - before).Magnitude
		hand.Slid += moved
		if hand.Slid >= GraspTune.CRACK_EVERY * size then
			hand.Slid = 0
			tear(hand)
		end

		local slide = age - GraspTune.BURST
		local going = math.clamp(moved / math.max(dt, 1e-3) / 12, 0, 1) * smooth(slide / 0.25)
		lean = Tune.LEAN * going + math.sin(slide * Tune.SWAY_RATE) * Tune.SWAY
		roll = math.clamp(hand.Turning * Tune.ROLL, -Tune.ROLL_MOST, Tune.ROLL_MOST)
		hand.FallLean = lean
		blend(poses.Claw, poses.Reach, 0, function(finger: number): number
			return Tune.CLAW * (0.5 + 0.5 * math.sin(slide * Tune.CLAW_RATE - finger * 0.9))
		end)
		local glow = hand.Glow
		if glow then lichFx.Feed(glow, "Motes", Tune.GLOW_RATE, dt) end
	else
		-- Coming down as it slides on: one motion from the slide, over onto its palm, never a stop. Its hole slides on
		-- as the server's does (LichCore.GraspFallShare), its way held; what little it was off the server's word it is
		-- brought onto within a few frames, never in one.
		local since = age - fallAge
		local share = math.clamp(since / hand.FallSeconds, 0, 1)
		local before = hand.At
		local slid = hand.Glide * LichCore.GraspFallShare(share)
		hand.At = hand.At:Lerp(hand.GlideFrom + hand.WantWay * slid, 1 - math.exp(-Tune.FOLLOW * 2 * dt))
		hand.Way = turnOnto(hand.Way, hand.WantWay, 1 - math.exp(-Tune.TURN * 2 * dt))
		hand.Turning *= math.exp(-10 * dt)
		roll = math.clamp(hand.Turning * Tune.ROLL, -Tune.ROLL_MOST, Tune.ROLL_MOST)
		hand.Slid += (hand.At - before).Magnitude
		if hand.Slid >= GraspTune.CRACK_EVERY * size then
			hand.Slid = 0
			tear(hand)
		end
		if since < hand.FallSeconds then
			local over = share ^ Tune.FALL_POWER
			lean = hand.FallLean + (math.rad(Tune.SLAM_TILT_DEG) - hand.FallLean) * over
			if share < Tune.REACH_SHARE then
				blend(poses.Claw, poses.Reach, smooth(share / Tune.REACH_SHARE))
			else
				blend(poses.Reach, poses.Smash, smooth((share - Tune.REACH_SHARE) / (1 - Tune.REACH_SHARE)) ^ 1.5)
			end
		else
			if not hand.HasLanded then
				hand.HasLanded = true
				local radius = hand.Radius
				lichFx.Blow(hand.Palm, radius, radius * Tune.CRATER, Tune.SLAM_BRICKS)
				local onLanded = graspFx.OnLanded
				if onLanded then onLanded(hand.CasterId, hand.Palm, radius) end
			end
			local lying = since - hand.FallSeconds
			local jolt = Tune.JOLT * math.exp(-lying / Tune.JOLT_SECONDS * 4) * math.cos(lying * 30)
			lean = math.rad(Tune.SLAM_TILT_DEG) - math.abs(jolt)
			blend(poses.Smash, poses.Smash, 1)
			local sinking = (lying - GraspTune.LIE) / GraspTune.SINK
			if sinking >= 1 then return false end
			if sinking > 0 then
				if not hand.HasSunk then
					hand.HasSunk = true
					lichFx.Burst("Sink", Tune.SINK, hand.Palm, UP, lichFx.Sized(size))
				end
				sunk = Tune.SINK_DEPTH * size * sinking * sinking
			end
		end
	end

	local rig = hand.Rig
	if not rig then return true end
	-- The model's palm looks along its +Z; its elbow is the pivot every pose leans about, so the lean is laid on the
	-- forearm's own turn, and the elbow is what stands in the hole.
	turns[FOREARM] = CFrame.Angles(lean, 0, roll) * turns[FOREARM]
	local hole = hand.At - UP * sunk
	local root = CFrame.lookAt(hole, hole - hand.Way) * CFrame.Angles(0, twist, 0) * CFrame.new(-Hand.Elbow * size)
	lichFx.PoseRig(rig, root, size, turns)
	return true
end

-- `dt`: the match's seconds since the last frame.
function graspFx.Step(dt: number, timeScale: number)
	for casterId, hand in hands do
		if stepHand(hand, dt) then continue end
		hands[casterId] = nil
		release(hand)
	end
	lichFx.Step(timeScale)
end

return graspFx
