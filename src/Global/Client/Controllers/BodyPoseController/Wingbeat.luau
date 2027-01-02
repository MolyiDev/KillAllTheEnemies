-- The beat of a body that flies on wings instead of walking (Glide's wings: Gargoyle Flight), read off the root's motion
-- as the glide is: one clock every client runs for every such body, which the body bobs on (Glide) and the worn wings
-- are posed by (EquipmentWearController/Wings). It never stops beating, no two beats are the same, and what a stroke
-- is heard and seen by is told ON its way down (Animations.md 46). Requires nothing, so a film can run it on a
-- stand-in.
local Wingbeat = {}

local TAU = math.pi * 2

-- Rates a second; a beat's Phase is in beats, its fraction 0 the top of a stroke and DOWN the foot of it.
local Tune = table.freeze({
	-- Beats a second hovering, at full speed and in the air (rising or falling faster than AIR_SPEED studs a second),
	-- eased toward at RATE_EASE: a little slower than the awake statue's clips (every 0.75 s hovering, 0.6 s flying:
	-- GargoyleCore.FLAPS), its stroke swinging the wing through a far greater arc.
	HOVER_RATE = 1.2,
	FLY_RATE = 1.5,
	CLIMB_RATE = 1.9,
	AIR_SPEED = 8,
	RATE_EASE = 3,
	-- Where in a beat the stroke's foot is (EquipmentWearController/Wings' curves put it there: the arm hangs at the top
	-- until HANG, then comes down faster than it goes back up). A hop or a push later in a beat than KICK_AFTER past the
	-- foot starts the next stroke at once.
	DOWN = 0.45,
	HANG = 0.04,
	KICK_AFTER = 0.1,
	-- The rate and the stroke's size wander by these shares, each on two slow waves (a second, never a whole number of
	-- beats) from the beat's own seed: effort shows in a stroke's size far more than in its tempo.
	RATE_WANDER = 0.03,
	POWER_WANDER = 0.09,
	WANDER_RATES = { 0.23, 0.61, 0.17, 0.43 },
	-- How big a stroke is (1 the keys' own: Wings) hovering, at full speed and in the air, eased toward at POWER_EASE; a
	-- hop, a push, a stop or a landing throws it up by KICK more (by its strength), fading by KICK_FADE of itself a
	-- second.
	HOVER_POWER = 0.85,
	FLY_POWER = 1,
	CLIMB_POWER = 1.12,
	POWER_EASE = 4,
	KICK = 0.45,
	KICK_FADE = 3.5,
	-- How far it goes is eased at GOING_EASE. A stop: from over STOP_FROM studs a second to under STOP_TO within
	-- STOP_WINDOW seconds (a turn back passes through one), as hard as the speed it stopped from over STOP_FULL. A
	-- flare (a stop's, a landing's) is thrown open over FLARE_RISE and let go by FLARE_SECONDS; the wings go on beating
	-- under it (held still, they read as the wings stopping).
	STOP_FROM = 12,
	STOP_TO = 4,
	STOP_WINDOW = 0.35,
	STOP_FULL = 22,
	GOING_EASE = 4,
	FLARE_RISE = 0.08,
	FLARE_SECONDS = 0.55,
	-- The body hauled up by each downstroke: LIFT studs either way at a stroke of 1 (an avatar's size), highest LIFT_LAG
	-- of a beat after the foot of the stroke; a flare lifts it FLARE_LIFT and leans it back FLARE_LEAN radians.
	LIFT = 0.22,
	LIFT_LAG = 0.1,
	FLARE_LIFT = 0.25,
	FLARE_LEAN = 0.12,
	-- A stroke's sound: the wings are fastest FAST of a beat in and are drawn SHOWN_LAG seconds behind the beat (Wings'
	-- springs), and every flap's sound peaks FLAP_LEAD seconds in, so Flap is told that long before they are fastest
	-- AS DRAWN (told as the stroke began, it peaked while they were still rising). Never two closer than FLAP_GAP (a
	-- kick that starts a stroke at once can cross the top twice).
	FAST = 0.24,
	SHOWN_LAG = 0.05,
	FLAP_LEAD = 0.1,
	FLAP_GAP = 0.25,
	-- A hop's or a push's hard stroke is told as Surge in its Flap's place if that Flap comes within SURGE_WAIT seconds,
	-- and at once if its Flap is already told (the wings on their way down: the kick makes that stroke the hard one).
	-- A stroke a kick starts at once is drawn up to JUMP_LAG seconds later still, by how much of the beat the kick
	-- skipped (the wings have the top to reach first). A stop's and a landing's own sound covers the Flaps of the next
	-- QUIET seconds.
	SURGE_WAIT = 0.5,
	JUMP_LAG = 0.09,
	QUIET = 0.3,
	-- A stroke's dust: Gust is told as the DRAWN wings are GUST of their way down (their air reaches the floor as the
	-- stroke ends). Read off a stand-in for the arm (0 at the top, 1 at the foot) on the arm's own spring (Wings'
	-- WING_SPRING and WING_DAMPING, stepped SUBSTEP at a time), since a restarted stroke, a bigger one and a faster beat
	-- are each drawn later by another amount. Owed again once the stand-in is back above REARM.
	GUST = 0.9,
	REARM = 0.35,
	ARM_SPRING = 30,
	ARM_DAMPING = 0.8,
	SUBSTEP = 1 / 120,
})

export type TCue = "Flap" | "Surge" | "Gust" | "Brake"

export type TWingbeat = {
	-- Beats since it began (its fraction is where the stroke is), its rate and its stroke's size.
	Phase: number,
	Rate: number,
	Power: number,
	Kick: number,
	-- The stroke's size this frame: Power, wandering, and Kick (what the wings are posed by).
	Size: number,
	-- The last beat whose Flap was told and whose stroke began (Stroke).
	Told: number,
	Begun: number,
	-- The stand-in for the drawn arm (0 at the top, 1 at the foot) and its speed, and whether its next way down is
	-- owed a Gust.
	Drawn: number,
	DrawnVelocity: number,
	IsGustArmed: boolean,
	-- This frame a stroke began: its size (0: none began). The body is hauled by it (Glide).
	Stroke: number,
	-- Seconds run, for the wander.
	Clock: number,
	Seed: number,
	-- A flare: when, and how big (0 to 1); how far it is drawn now.
	FlareAt: number,
	FlareSize: number,
	Flare: number,
	-- The fastest it went lately and when (a stop is read off it), when the last Flap and Gust were told, and until
	-- when Flaps go untold.
	TopSpeed: number,
	TopAt: number,
	FlapAt: number,
	GustAt: number,
	QuietUntil: number,
	-- A hard stroke owed its Surge: until when, and how hard.
	SurgeUntil: number,
	SurgeStrength: number,
	-- The beat a kick started at once, and how much later than the beat it is drawn (seconds).
	JumpedBeat: number,
	JumpLag: number,
	-- What the body draws this frame: its lift (studs at an avatar's size) and lean (radians, + back).
	Lift: number,
	Lean: number,
	-- How far it goes (0 to 1 of full speed), smoothed: the wings sweep back with it.
	Going: number,
	-- The cues told this frame, cleared at its start.
	Cues: { TCue },
	Strengths: { number },
}

-- How far a hovering beat hauls the body under where it flies at most, at an avatar's own size (studs).
function Wingbeat.HoverDip(): number
	return Tune.LIFT * Tune.HOVER_POWER * (1 + Tune.POWER_WANDER)
end

function Wingbeat.New(seed: number): TWingbeat
	return {
		Phase = seed % 1,
		Rate = Tune.HOVER_RATE,
		Power = Tune.HOVER_POWER,
		Kick = 0,
		Size = Tune.HOVER_POWER,
		Told = 0,
		Begun = 0,
		Drawn = 0,
		DrawnVelocity = 0,
		IsGustArmed = true,
		Stroke = 0,
		Clock = 0,
		Seed = seed,
		FlareAt = -math.huge,
		FlareSize = 0,
		Flare = 0,
		TopSpeed = 0,
		TopAt = -math.huge,
		FlapAt = -math.huge,
		GustAt = -math.huge,
		QuietUntil = -math.huge,
		SurgeUntil = -math.huge,
		SurgeStrength = 0,
		JumpedBeat = -1,
		JumpLag = 0,
		Lift = 0,
		Lean = 0,
		Going = 0,
		Cues = {},
		Strengths = {},
	}
end

local function tell(beat: TWingbeat, cue: TCue, strength: number)
	table.insert(beat.Cues, cue)
	table.insert(beat.Strengths, strength)
end

-- A flare thrown open from where the last one is drawn, never shut first.
local function flare(beat: TWingbeat, now: number, size: number)
	beat.FlareSize = math.max(size, beat.Flare)
	beat.FlareAt = now
end

local function smooth(u: number): number
	return u * u * (3 - 2 * u)
end

local function eased(rate: number, dt: number): number
	return 1 - math.exp(-rate * dt)
end

-- A hop off the floor or a push off from a stand (Glide's cues): a hard stroke, at once if the wings are on their way
-- up. Its Surge is told with that stroke (Step).
function Wingbeat.Kick(beat: TWingbeat, now: number, strength: number)
	beat.Kick = math.max(beat.Kick, Tune.KICK * (0.5 + 0.5 * strength))
	local into = beat.Phase % 1
	if into > Tune.DOWN + Tune.KICK_AFTER then
		beat.Phase += 1 - into
		beat.JumpedBeat = math.round(beat.Phase)
		beat.JumpLag = Tune.JUMP_LAG * (1 - into) / (1 - Tune.DOWN - Tune.KICK_AFTER)
	end
	beat.SurgeUntil = now + Tune.SURGE_WAIT
	beat.SurgeStrength = strength
end

-- A landing worth `strength` (0 to 1): flared over a hard stroke, its own sound covering the next downstroke.
function Wingbeat.Land(beat: TWingbeat, now: number, strength: number)
	flare(beat, now, 0.45 + 0.55 * strength)
	beat.Kick = math.max(beat.Kick, Tune.KICK * (0.4 + 0.6 * strength))
	beat.QuietUntil = math.max(beat.QuietUntil, now + Tune.QUIET)
end

-- A stop told: fast lately and now all but still. Flared over a hard stroke, its own sound covering the next Flap.
local function stepStop(beat: TWingbeat, now: number, speed: number, isAirborne: boolean)
	if speed > beat.TopSpeed or now - beat.TopAt > Tune.STOP_WINDOW then
		beat.TopSpeed = speed
		beat.TopAt = now
	end
	if isAirborne or beat.TopSpeed <= Tune.STOP_FROM or speed >= Tune.STOP_TO then return end

	local strength = math.clamp(beat.TopSpeed / Tune.STOP_FULL, 0.5, 1)
	tell(beat, "Brake", strength)
	flare(beat, now, strength)
	beat.Kick = math.max(beat.Kick, Tune.KICK * strength)
	beat.TopSpeed = speed
	beat.QuietUntil = math.max(beat.QuietUntil, now + Tune.QUIET)
end

-- This stroke's sound, told once: Flap, or Surge for the hard stroke a hop or a push is owed.
local function tellSound(beat: TWingbeat, now: number, rate: number, stroke: number)
	local phase = beat.Phase
	local shownLag = Tune.SHOWN_LAG + (if math.floor(phase) == beat.JumpedBeat then beat.JumpLag else 0)
	local flapAt = Tune.FAST + (shownLag - Tune.FLAP_LEAD) * rate
	local told = math.floor(phase - flapAt)
	local isSurging = now < beat.SurgeUntil
	local into = phase % 1
	if told > beat.Told then
		beat.Told = told
		if isSurging then
			beat.SurgeUntil = -math.huge
			beat.FlapAt = now
			tell(beat, "Surge", beat.SurgeStrength)
		elseif now >= beat.QuietUntil and now - beat.FlapAt >= Tune.FLAP_GAP then
			beat.FlapAt = now
			tell(beat, "Flap", math.clamp(stroke, 0, 1.4))
		end
	elseif isSurging and into > flapAt and into < Tune.DOWN + Tune.KICK_AFTER then
		-- Its Flap is told already and the wings are still coming down: this is the hard stroke.
		beat.SurgeUntil = -math.huge
		beat.FlapAt = now
		tell(beat, "Surge", beat.SurgeStrength)
	end
end

-- This stroke's dust, told once: the drawn arm's stand-in, sprung as the arm is, passing GUST of its way down.
local function tellGust(beat: TWingbeat, dt: number, now: number, stroke: number)
	local into = beat.Phase % 1
	local down = if into < Tune.HANG
		then 0
		elseif into < Tune.DOWN then smooth((into - Tune.HANG) / (Tune.DOWN - Tune.HANG))
		else 1 - smooth((into - Tune.DOWN) / (1 - Tune.DOWN))
	local steps = math.max(1, math.ceil(dt / Tune.SUBSTEP))
	local step = dt / steps
	local omega, damping = Tune.ARM_SPRING, Tune.ARM_DAMPING
	local drawn, velocity = beat.Drawn, beat.DrawnVelocity

	for _ = 1, steps do
		velocity += (omega * omega * (down - drawn) - 2 * damping * omega * velocity) * step
		drawn += velocity * step
	end
	beat.Drawn, beat.DrawnVelocity = drawn, velocity

	if drawn < Tune.REARM then
		beat.IsGustArmed = true
		return
	end
	if not beat.IsGustArmed or drawn < Tune.GUST or velocity <= 0 then return end
	beat.IsGustArmed = false
	if now - beat.GustAt < Tune.FLAP_GAP then return end
	beat.GustAt = now
	tell(beat, "Gust", math.clamp(stroke, 0, 1.4))
end

-- The beat one frame over `dt` seconds at `now` (os.clock): the body going `speed` studs a second across the floor
-- (`speedShare` of full speed) and `rise` up, in the air or not.
function Wingbeat.Step(
	beat: TWingbeat,
	dt: number,
	now: number,
	speed: number,
	speedShare: number,
	rise: number,
	isAirborne: boolean
)
	table.clear(beat.Cues)
	table.clear(beat.Strengths)
	beat.Going += (speedShare - beat.Going) * eased(Tune.GOING_EASE, dt)
	stepStop(beat, now, speed, isAirborne)

	local isAloft = isAirborne and math.abs(rise) > Tune.AIR_SPEED
	local wantRate = if isAloft
		then Tune.CLIMB_RATE
		else Tune.HOVER_RATE + (Tune.FLY_RATE - Tune.HOVER_RATE) * speedShare
	local wantPower = if isAloft
		then Tune.CLIMB_POWER
		else Tune.HOVER_POWER + (Tune.FLY_POWER - Tune.HOVER_POWER) * speedShare
	beat.Rate += (wantRate - beat.Rate) * eased(Tune.RATE_EASE, dt)
	beat.Power += (wantPower - beat.Power) * eased(Tune.POWER_EASE, dt)
	beat.Kick *= math.exp(-Tune.KICK_FADE * dt)

	-- The wander: two slow waves each, never a step at the top of a stroke (a size that steps there pops).
	beat.Clock += dt
	local t = (beat.Clock + beat.Seed) * TAU
	local rates = Tune.WANDER_RATES
	local rate = beat.Rate * (1 + Tune.RATE_WANDER * 0.5 * (math.sin(t * rates[1]) + math.sin(t * rates[2] + 1.9)))
	local wander = 1 + Tune.POWER_WANDER * 0.5 * (math.sin(t * rates[3] + 0.7) + math.sin(t * rates[4] + 4.1))
	local stroke = beat.Power * wander + beat.Kick
	beat.Size = stroke

	beat.Phase += rate * dt
	local begun = math.floor(beat.Phase - Tune.HANG)
	beat.Stroke = if begun > beat.Begun then stroke else 0
	beat.Begun = begun
	tellSound(beat, now, rate, stroke)
	tellGust(beat, dt, now, stroke)

	local flareAge = now - beat.FlareAt
	local flareShape = if flareAge < Tune.FLARE_RISE
		then flareAge / Tune.FLARE_RISE
		else math.clamp(1 - (flareAge - Tune.FLARE_RISE) / (Tune.FLARE_SECONDS - Tune.FLARE_RISE), 0, 1)
	beat.Flare = beat.FlareSize * smooth(flareShape)

	local into = beat.Phase % 1
	beat.Lift = math.cos(TAU * (into - Tune.DOWN - Tune.LIFT_LAG)) * Tune.LIFT * stroke + Tune.FLARE_LIFT * beat.Flare
	beat.Lean = Tune.FLARE_LEAN * beat.Flare
end

return Wingbeat
