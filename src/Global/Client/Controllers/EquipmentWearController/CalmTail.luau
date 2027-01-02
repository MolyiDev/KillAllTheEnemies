-- The Dragon's worn tail's mind (Animations.md 90, "The worn tail"; written and filmed in
-- Assets/models/Abilities/Dragon/anim/tail_calm.py): one calm thing behind all of it, no lash, no twitch, no flinch, in any
-- state. It answers its body and nothing else. A joint's yaw about Y and pitch about X (up curls it away from the legs),
-- root first, radians, on the eight links of DragonTail.
local COUNT = 8

local function joints(degrees: { number }): { number }
	local out = table.create(#degrees)
	for index, value in degrees do
		out[index] = math.rad(value)
	end
	return table.freeze(out)
end

local Tune = table.freeze({
	-- make_dragon_tail.py JOINT_LIMITS.
	LIFT = joints({ 20, 24, 20, 18, 20, 22, 22, 30 }),
	TUCK = joints({ 4, 5, 7, 10, 14, 18, 22, 30 }),
	SWING = joints({ 16, 20, 24, 26, 28, 30, 32, 34 }),
	-- Radians a second, root to blade: the tip is always the last to arrive, and nothing goes past where it is going
	-- (damping 1). A joint turns no faster than SPEED_MOST (a second), and that speed changes no faster than PUSH_MOST.
	SPRING = table.freeze({ 5.2, 5, 4.8, 4.5, 4.2, 3.9, 3.6, 3.4 }),
	SPEED_MOST = joints({ 14, 16, 18, 20, 22, 25, 28, 30 }),
	PUSH_MOST = math.rad(90),
	-- Standing: one long S from side to side, each joint S_LAG radians of it behind the one before; and a breath.
	S_CURVE = joints({ 2.2, 3.2, 4.4, 5.6, 6.8, 8, 9.2, 10 }),
	S_SECONDS = 7.5,
	S_LAG = 0.62,
	S_MOVING = 0.4,
	BREATH = joints({ 0.4, 0.7, 1.1, 1.5, 1.9, 2.3, 2.7, 3 }),
	BREATH_SECONDS = 6.5,
	BREATH_LAG = 0.4,
	-- Still for CURL_AFTER seconds it curls in a little.
	CURL = joints({ 0, 1, 2, 3, 4, 5, 6, 6 }),
	CURL_AFTER = 1,
	CURL_EASE = 0.9,
	-- Running: let out behind, with a slow swing, never one a step.
	TRAIL = joints({ 4, 5, 5, 3, 0, -3, -5, -6 }),
	GAIT = joints({ 1.2, 1.5, 1.8, 2.1, 2.4, 2.7, 3, 3.3 }),
	GAIT_SECONDS = 1.6,
	GAIT_LAG = 0.5,
	WALK_SPEED = 16,
	WALK_EASE = 2.5,
	AIRBORNE = 7,
	-- A turn: it stays behind and comes round after (a counterweight, all of it at TURN_FULL radians a second).
	TURN = joints({ 6, 7.5, 9, 10, 11, 12, 12.5, 12.5 }),
	TURN_FULL = math.rad(200),
	TURN_EASE = 3.5,
	-- Falling floats it, rising holds it down; as they land it lifts and settles, once.
	AIR = joints({ 1, 1.5, 2, 2.5, 3, 3, 3, 3 }),
	AIR_SPEED = 35,
	AIR_EASE = 5,
	LAND = joints({ 4, 5.5, 7, 7, 6, 4.5, 3, 2 }),
	LAND_SECONDS = 1.3,
	LAND_LAG = 0.05,
	LAND_SPEED = 12,
	LAND_FULL = 45,
	LAND_LEAST = 0.35,
	-- Flying: streamed out, the wingbeat only felt, bent into the turn.
	FLIGHT = joints({ 9, 11, 9, 5, 0, -7, -11, -13 }),
	WAVE = joints({ 0.5, 0.7, 0.9, 1.1, 1.3, 1.5, 1.7, 1.9 }),
	WAVE_LAG = 0.08,
	RUDDER = joints({ 3, 3.6, 4.4, 5.2, 6, 6.8, 7.4, 8 }),
	FLY_EASE = 2.5,
	-- Shooting, a kill, a blow taken: it only goes quieter.
	SHOOT_STILL = 0.55,
	SHOOT_EASE = 3,
	-- A hitch is taken as this; a long frame is cut into steps of STEP (the spring's push is held, so it is stepped by hand).
	MAX_DT = 1 / 20,
	STEP = 1 / 60,
})

export type TCalm = {
	-- What to show, radians, root first: already eased inside the limits.
	ShownYaw: { number },
	ShownPitch: { number },
	Yaw: { number },
	Pitch: { number },
	YawVelocity: { number },
	PitchVelocity: { number },
	Clock: number,
	Gait: number,
	Walk: number,
	Fly: number,
	Turn: number,
	Air: number,
	Quiet: number,
	Curl: number,
	Still: number,
	FallSpeed: number,
	LandedAt: number,
	LandSize: number,
	-- Not stepped yet: its first step puts every joint where it is going, so it never swings in from rest.
	IsFresh: boolean,
}

local CalmTail = { Tune = Tune }

-- `clock` where in its slow S it starts (seconds; a random one, so two players' tails never sway as one).
function CalmTail.New(clock: number): TCalm
	return {
		ShownYaw = table.create(COUNT, 0),
		ShownPitch = table.create(COUNT, 0),
		Yaw = table.create(COUNT, 0),
		Pitch = table.create(COUNT, 0),
		YawVelocity = table.create(COUNT, 0),
		PitchVelocity = table.create(COUNT, 0),
		Clock = clock,
		Gait = 0,
		Walk = 0,
		Fly = 0,
		Turn = 0,
		Air = 0,
		Quiet = 0,
		Curl = 0,
		Still = 0,
		FallSpeed = 0,
		LandedAt = -math.huge,
		LandSize = 0,
		IsFresh = true,
	}
end

local function soft(angle: number, low: number, high: number): number
	if angle >= 0 then return high * math.tanh(angle / high) end
	return low * math.tanh(angle / low)
end

local function step(
	calm: TCalm,
	dt: number,
	velocity: Vector3,
	turning: number,
	flying: number,
	beat: number,
	isShooting: boolean
)
	calm.Clock += dt
	local now = calm.Clock
	local up = velocity.Y
	local speed = math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
	local isAirborne = flying < 0.5 and math.abs(up) > Tune.AIRBORNE
	local walkTarget = if isAirborne then 0 else math.min(speed / Tune.WALK_SPEED, 1) * (1 - flying)
	calm.Walk += (walkTarget - calm.Walk) * (1 - math.exp(-Tune.WALK_EASE * dt))
	calm.Fly += (flying - calm.Fly) * (1 - math.exp(-Tune.FLY_EASE * dt))
	calm.Turn += (math.clamp(turning / Tune.TURN_FULL, -1, 1) - calm.Turn) * (1 - math.exp(-Tune.TURN_EASE * dt))
	local airTarget = math.clamp(-up / Tune.AIR_SPEED, -1, 1) * (1 - flying)
	calm.Air += (airTarget - calm.Air) * (1 - math.exp(-Tune.AIR_EASE * dt))
	calm.Quiet += ((if isShooting then 1 else 0) - calm.Quiet) * (1 - math.exp(-Tune.SHOOT_EASE * dt))
	calm.Gait += 2 * math.pi * dt / Tune.GAIT_SECONDS
	local walk, fly, turn = calm.Walk, calm.Fly, calm.Turn
	local isStill = walk < 0.1 and fly < 0.1 and math.abs(turn) < 0.1 and not isAirborne
	calm.Still = if isStill then calm.Still + dt else 0
	local curlTarget = if calm.Still > Tune.CURL_AFTER then 1 else 0
	calm.Curl += (curlTarget - calm.Curl) * (1 - math.exp(-Tune.CURL_EASE * dt))

	if calm.FallSpeed > Tune.LAND_SPEED and up > -1 then
		calm.LandedAt = now
		calm.LandSize = math.clamp(calm.FallSpeed / Tune.LAND_FULL, Tune.LAND_LEAST, 1)
	end
	calm.FallSpeed = math.max(-up, 0)

	local stand = (1 - walk) * (1 - fly)
	local size = 1 - (1 - Tune.SHOOT_STILL) * calm.Quiet
	local sway = stand + Tune.S_MOVING * (1 - stand)
	for index = 1, COUNT do
		local behind = index - 1
		local landed = math.clamp((now - calm.LandedAt - Tune.LAND_LAG * behind) / Tune.LAND_SECONDS, 0, 1)
		local rise = math.sin(math.pi * landed)
		local yawTarget = size
				* (Tune.S_CURVE[index] * math.sin(2 * math.pi * now / Tune.S_SECONDS - Tune.S_LAG * behind) * sway + Tune.GAIT[index] * math.sin(
					calm.Gait - Tune.GAIT_LAG * behind
				) * walk)
			- Tune.TURN[index] * turn * (1 - fly)
			+ Tune.RUDDER[index] * turn * fly
		local pitchTarget = size
				* Tune.BREATH[index]
				* math.sin(2 * math.pi * now / Tune.BREATH_SECONDS - Tune.BREATH_LAG * behind)
			+ Tune.CURL[index] * calm.Curl * stand
			+ Tune.TRAIL[index] * walk
			+ Tune.AIR[index] * calm.Air
			+ Tune.LAND[index] * rise * rise * calm.LandSize
			+ (Tune.FLIGHT[index] - Tune.WAVE[index] * math.sin(2 * math.pi * (beat - Tune.WAVE_LAG * behind)))
				* fly
		if calm.IsFresh then
			calm.Yaw[index] = yawTarget
			calm.Pitch[index] = pitchTarget
		end

		local omega, most = Tune.SPRING[index], Tune.SPEED_MOST[index]
		local pull, drag = omega * omega, 2 * omega
		local yaw, yawVelocity = calm.Yaw[index], calm.YawVelocity[index]
		yawVelocity += math.clamp(pull * (yawTarget - yaw) - drag * yawVelocity, -Tune.PUSH_MOST, Tune.PUSH_MOST) * dt
		yawVelocity = math.clamp(yawVelocity, -most, most)
		calm.Yaw[index] = yaw + yawVelocity * dt
		calm.YawVelocity[index] = yawVelocity
		local pitch, pitchVelocity = calm.Pitch[index], calm.PitchVelocity[index]
		pitchVelocity += math.clamp(
			pull * (pitchTarget - pitch) - drag * pitchVelocity,
			-Tune.PUSH_MOST,
			Tune.PUSH_MOST
		) * dt
		pitchVelocity = math.clamp(pitchVelocity, -most, most)
		calm.Pitch[index] = pitch + pitchVelocity * dt
		calm.PitchVelocity[index] = pitchVelocity
	end
	calm.IsFresh = false
end

-- One frame: the body's `velocity` (the world's, eased as GargoyleTail does: a frame's own is mostly jitter), how fast it
-- turns (radians a second about up, a left turn positive, as GargoyleTail's heading), how far it flies (0 to 1) on which
-- `beat` (TBeat.Phase, 0 with none), and whether it shoots. Then ShownYaw and ShownPitch are what to lay.
function CalmTail.Step(
	calm: TCalm,
	dt: number,
	velocity: Vector3,
	turning: number,
	flying: number,
	beat: number,
	isShooting: boolean
)
	dt = math.min(dt, Tune.MAX_DT)
	if dt <= 0 then return end
	local steps = math.max(math.ceil(dt / Tune.STEP - 0.01), 1)
	for _ = 1, steps do
		step(calm, dt / steps, velocity, turning, flying, beat, isShooting)
	end

	for index = 1, COUNT do
		local swing = Tune.SWING[index]
		calm.ShownYaw[index] = soft(calm.Yaw[index], swing, swing)
		calm.ShownPitch[index] = soft(calm.Pitch[index], Tune.TUCK[index], Tune.LIFT[index])
	end
end

return CalmTail
