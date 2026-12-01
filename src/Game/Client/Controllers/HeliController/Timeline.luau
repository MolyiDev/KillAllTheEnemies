-- The aircraft's scenes on their clocks: each beat's time, and where the aircraft is and what it is doing at any moment
-- of the arrival, the extraction and the leaving after the arrival, written onto a heliRig's numbers. Everything is in
-- the landing frame (HeliCore). The preview (Assets/models/Heli/preview) plays the same.
local Timeline = {}

Timeline.Tune = table.freeze({
	-- The way down: in from this high and this far behind its spot (toward the ramp side), slowing as it comes, the last
	-- of it near straight down, nose up into the flare, a bounce on its treads as it touches.
	DROP_HEIGHT = 70,
	DROP_BEHIND = 220,
	FLARE_DEGREES = 7,
	SWAY_DEGREES = 2,
	BOUNCE = 0.45,
	BOUNCE_SECONDS = 0.6,
	-- Its nacelles turn up from forward flight into VTOL from this far into the way down, over this long.
	TILT_FROM = 0.5,
	TILT_SECONDS = 2.4,
	-- Its rotors ticking over on the pad.
	IDLE_POWER = 0.55,
	-- After the arrival it closes up, lifts and leaves over this long, fading out over the last of it: quickly, as the
	-- run has begun and every frame it flies moves every part of it.
	DEPART_SECONDS = 5,
	DEPART_FADE = 1.5,
	DEPART_ACCEL = 48,
})
local Tune = Timeline.Tune

-- The arrival's beats on its clock (it runs HeliCore.ARRIVAL_SECONDS).
Timeline.ARRIVAL = table.freeze({
	TOUCH = 4.2,
	RAMP_DOWN = 4.9,
	RAMP_SWING = 1.5,
	RAMP_SLIDE = 0.6,
	GET_UP = 7.7,
	WALK = 8.3,
	-- On the line: hands come together low, then every body draws at once, the real ones taking over from the copies.
	LOW = 12.35,
	DRAW = 12.7,
	-- The shots' ends.
	SHOT_DOOR = 4.9,
	SHOT_INSIDE = 7.6,
	SHOT_RAMP = 9,
	SHOT_FOLLOW = 12.4,
	HAND_BACK = 14.3,
	LINES = table.freeze({
		{ 0.9, "PILOT", "Touching down on the pad. Get ready back there!" },
		{ 8.2, "PILOT", "Ramp's down. Good hunting, squad!" },
	}),
})
local ARRIVAL = Timeline.ARRIVAL

-- The extraction's beats on its clock (it runs HeliCore.EXTRACTION_SECONDS).
Timeline.EXTRACTION = table.freeze({
	TOUCH = 4.4,
	RAMP_DOWN = 4.7,
	RAMP_SWING = 1.4,
	RAMP_SLIDE = 0.6,
	WALK = 6.9,
	TURN = 11.9,
	WAVE = 12.2,
	WAVE_SECONDS = 1.8,
	-- Braced in a crouch for the lift.
	BRACE = 14,
	RAMP_IN = 12.5,
	RAMP_SHUT = 13,
	SEALED = 14.2,
	SPIN_UP = 14.4,
	LIFT = 19,
	LIFT_SECONDS = 4,
	LIFT_HEIGHT = 40,
	-- Away: accelerating along its nose and climbing.
	AWAY = 23,
	AWAY_ACCEL = 30,
	AWAY_CLIMB = 6,
	FLYBY = 25,
	FADE_OUT = 26,
	SHOT_DOOR = 5.2,
	SHOT_RAMP = 7.6,
	SHOT_REAR = 10,
	SHOT_ROTOR = 14.4,
	SHOT_GROUND = 16.8,
	SHOT_LIFT = 19,
	LINES = table.freeze({
		{ 1.2, "PILOT", "Nighthawk inbound for evac. Hold that pad!" },
		{ 6.6, "PILOT", "Ramp's down. Go, go, go!" },
		{ 12.2, "PILOT", "Everyone's aboard. Sealing her up." },
		{ 19.8, "PILOT", "Wheels up. Next stop: home." },
	}),
})
local EXTRACTION = Timeline.EXTRACTION

-- The rig's numbers a scene writes (a heliRig.TRig has them all).
export type TRigState = {
	Pivot: CFrame,
	Landing: CFrame,
	Tilt: number,
	Ramp: number,
	Slide: number,
	Power: number,
}

function Timeline.Ease(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end
local ease = Timeline.Ease

function Timeline.EaseOut(u: number): number
	u = math.clamp(u, 0, 1)
	return 1 - (1 - u) * (1 - u)
end
local easeOut = Timeline.EaseOut

function Timeline.EaseIn(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u
end
local easeIn = Timeline.EaseIn

-- How far `clock` is through the stretch `seconds` long from `from`, 0 to 1.
function Timeline.Span(clock: number, from: number, seconds: number): number
	return math.clamp((clock - from) / seconds, 0, 1)
end
local span = Timeline.Span

-- Where the aircraft is on its way down onto `landing`, `clock` seconds in, touching at `touch`.
local function descent(landing: CFrame, clock: number, touch: number): CFrame
	if clock >= touch then
		local u = (clock - touch) / Tune.BOUNCE_SECONDS
		if u >= 1 then return landing end
		return landing * CFrame.new(0, -Tune.BOUNCE * math.sin(u * math.pi) * (1 - u), 0)
	end
	local u = clock / touch
	local left = 1 - u
	local height = Tune.DROP_HEIGHT * left ^ 1.6
	local behind = Tune.DROP_BEHIND * left * left * left
	local flare = math.rad(Tune.FLARE_DEGREES) * math.sin(u * math.pi) * u
	local sway = math.rad(Tune.SWAY_DEGREES) * math.sin(u * math.pi * 2) * left
	return landing * CFrame.new(0, height, behind) * CFrame.Angles(flare, 0, sway)
end

-- How far the nacelles have turned up into VTOL on the way down.
local function tiltDown(clock: number): number
	return ease(span(clock, Tune.TILT_FROM, Tune.TILT_SECONDS))
end

-- The ramp coming down: (swing, slide) at `clock` for a ramp that starts down at `at`.
local function rampDown(clock: number, at: number, swing: number, slide: number): (number, number)
	return ease(span(clock, at, swing)), easeOut(span(clock, at + swing, slide))
end

-- The arrival at `clock`: in, down onto the pad, its rotors easing off, its ramp coming down.
function Timeline.Arrival(rig: TRigState, clock: number)
	rig.Pivot = descent(rig.Landing, clock, ARRIVAL.TOUCH)
	rig.Tilt = tiltDown(clock)
	rig.Power = if clock < ARRIVAL.TOUCH then 1 else 1 - (1 - Tune.IDLE_POWER) * ease(span(clock, ARRIVAL.TOUCH, 2))
	rig.Ramp, rig.Slide = rampDown(clock, ARRIVAL.RAMP_DOWN, ARRIVAL.RAMP_SWING, ARRIVAL.RAMP_SLIDE)
end

-- The extraction at `clock`: down, on the pad, up, then away along its nose and climbing, its nacelles turned up for
-- the way down, the lift and the hover, and forward again as it accelerates away.
function Timeline.Extraction(rig: TRigState, clock: number)
	local landing = rig.Landing
	if clock < EXTRACTION.LIFT then
		rig.Pivot = descent(landing, clock, EXTRACTION.TOUCH)
	elseif clock < EXTRACTION.AWAY then
		local u = span(clock, EXTRACTION.LIFT, EXTRACTION.LIFT_SECONDS)
		local height = EXTRACTION.LIFT_HEIGHT * ease(u) + math.sin(u * math.pi * 3) * 0.5 * u
		local sway = CFrame.Angles(math.rad(2) * math.sin(u * math.pi), 0, math.rad(1.5) * math.sin(u * math.pi * 2))
		rig.Pivot = landing * CFrame.new(0, height, 0) * sway
	else
		local e = clock - EXTRACTION.AWAY
		local forward = 0.5 * EXTRACTION.AWAY_ACCEL * e * e
		local climb = EXTRACTION.LIFT_HEIGHT + EXTRACTION.AWAY_CLIMB * e * e
		local pitch = -math.rad(10) * math.min(e / 0.8, 1)
		rig.Pivot = landing * CFrame.new(0, climb, -forward) * CFrame.Angles(pitch, 0, math.rad(4) * math.sin(e))
	end
	rig.Tilt = if clock < EXTRACTION.AWAY
		then tiltDown(clock)
		else 1 - ease(span(clock, EXTRACTION.AWAY, Tune.TILT_SECONDS * 0.8))

	local power = 1
	if clock >= EXTRACTION.TOUCH and clock < EXTRACTION.SPIN_UP then
		power = 1 - (1 - Tune.IDLE_POWER) * ease(span(clock, EXTRACTION.TOUCH, 1.6))
	elseif clock >= EXTRACTION.SPIN_UP then
		power = Tune.IDLE_POWER + (1 - Tune.IDLE_POWER) * easeIn(span(clock, EXTRACTION.SPIN_UP, 2.4))
	end
	rig.Power = power

	if clock < EXTRACTION.RAMP_IN then
		rig.Ramp, rig.Slide = rampDown(clock, EXTRACTION.RAMP_DOWN, EXTRACTION.RAMP_SWING, EXTRACTION.RAMP_SLIDE)
	else
		rig.Slide = 1 - ease(span(clock, EXTRACTION.RAMP_IN, EXTRACTION.RAMP_SHUT - EXTRACTION.RAMP_IN))
		rig.Ramp = 1 - easeIn(span(clock, EXTRACTION.RAMP_SHUT, EXTRACTION.SEALED - EXTRACTION.RAMP_SHUT))
	end
end

-- `t` seconds after the arrival: the ramp up, the rotors spooled, up, then away along its nose with its nacelles
-- turning forward.
function Timeline.Departure(rig: TRigState, t: number)
	rig.Slide = 1 - ease(t / 0.4)
	rig.Ramp = 1 - easeIn(span(t, 0.3, 0.8))
	rig.Power = Tune.IDLE_POWER + (1 - Tune.IDLE_POWER) * easeIn(span(t, 0.1, 0.9))
	rig.Tilt = 1 - ease(span(t, 1.4, Tune.TILT_SECONDS * 0.7))
	local rise = EXTRACTION.LIFT_HEIGHT * ease(span(t, 0.7, 2))
	local e = math.max(t - 1.6, 0)
	local forward = 0.5 * Tune.DEPART_ACCEL * e * e
	local pitch = -math.rad(10) * math.min(e / 0.8, 1)
	rig.Pivot = rig.Landing * CFrame.new(0, rise + EXTRACTION.AWAY_CLIMB * e * e, -forward) * CFrame.Angles(pitch, 0, 0)
end

return Timeline
