-- The fox ears, a piece of the Nine Tails' prize: laid back in the wind and by a blow, up at a boss, and now and then one turns to a
-- sound. Each is a spring, its tip another one a beat later.
local Rig = require(script.Parent.Parent.Rig)

local Motion = {}

local SIDES = { { "Ear_L", "Ear_L.2", 1 }, { "Ear_R", "Ear_R.2", -1 } }

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

function Motion.New(rig, stage)
	return {
		Rig = rig,
		Stage = stage,
		Random = Random.new(stage.Seed + 9),
		-- The left's, the right's, then their tips'.
		At = { 0, 0, 0, 0 },
		Speed = { 0, 0, 0, 0 },
		Flick = { 0, 0 },
		FlickAt = 0.9,
		FlatUntil = 0,
		HitAt = 0,
	}
end

function Motion.Step(state, now)
	local clock, dt = now.Clock, now.Dt
	if now.WasHit then
		state.Speed[1] += 9
		state.Speed[2] += 9
		if clock >= state.HitAt then
			state.HitAt, state.FlatUntil = clock + state.Random:NextNumber(4, 6), clock + 0.34
		end
	end
	if clock >= state.FlickAt then
		state.FlickAt = clock + state.Random:NextNumber(1.6, 4.5)
		state.Flick[state.Random:NextInteger(1, 2)] = 1
	end
	local steps = math.max(1, math.ceil(dt * 120))
	local h = dt / steps
	local rising = if now.InAir then now.Rise else 0
	local laid = 0.3 * now.Run + (if clock < state.FlatUntil then 0.5 else 0) - 0.12 * now.Boss
	local at, speed = state.At, state.Speed
	for ear, names in SIDES do
		state.Flick[ear] = math.max(0, state.Flick[ear] - dt * 3.2)
		local flick = state.Flick[ear]
		local turnedOut = if flick > 0 then 0.55 * smooth(math.min(1, (1 - flick) * 4)) * smooth(flick * 3) else 0
		for _ = 1, steps do
			speed[ear] += (420 * (laid - rising * 0.012 - at[ear]) - 17 * speed[ear]) * h
			at[ear] = math.clamp(at[ear] + speed[ear] * h, -0.4, 0.85)
			speed[ear + 2] += (190 * (at[ear] - at[ear + 2]) - 9 * speed[ear + 2]) * h
			at[ear + 2] = math.clamp(at[ear + 2] + speed[ear + 2] * h, -0.6, 1)
		end
		local side = names[3]
		Rig.Set(
			state.Rig,
			names[1],
			CFrame.Angles(at[ear], turnedOut * side, (0.12 * now.Boss - turnedOut * 0.2) * side)
		)
		Rig.Set(state.Rig, names[2], CFrame.Angles((at[ear + 2] - at[ear]) * 0.9, 0, 0))
	end
end

return Motion
