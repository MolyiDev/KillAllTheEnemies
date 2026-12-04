-- The Boombox's carry and its beat in code, sampled each frame (Animations.md 15 and 22: keys and springs, nothing
-- snaps): the box rides the right shoulder, its base on the shoulder and on the right forearm held out level under it.
-- Every beat pumps it: the box thrusts up as the speakers punch (BoomboxCore RELEASE, when the ring leaves), the woofers'
-- cones and the end radiators punch out of their rings, the antenna whips, the lamps flash and the head nods. With the
-- drop's charge full the box is hoisted and trembles, the cones buzzing, the lamps strobing (the build before a drop);
-- the drop slams it down onto the shoulder, everything at its hardest. Pure: it owns no instance, so the game's body,
-- the viewmodel and a preview pose the same numbers.
--
-- Spaces: torso space is the torso part's own CFrame (-Z ahead, +X right, +Y up), its middle the origin. The held frame
-- sits on the palm under the box's base: -Z along the box to its front end, +Y up, +X out of the woofers' face (the
-- model's own: buildGunTool's Handle). View space is the camera's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BoomboxCore = require(ReplicatedStorage.GlobalShared.Core.BoomboxCore)
local TData = require(ReplicatedStorage.Types.TData)

local boomboxMotion = {}

local RELEASE = BoomboxCore.Tune.RELEASE

local Tune = table.freeze({
	-- At rest the palm (under the base, a little ahead of its middle) sits on the right forearm held out level: over the
	-- arm's line, on its top (the shoulder's height), this far ahead of the shoulder.
	REST_PALM = Vector3.new(1.5, 1.0, -1.1),
	-- The forearm's line turns about the shoulder here (torso space: the R6 arm's pivot), its hand end ARM_REACH past
	-- it, and the base rests on its top face, ARM_HALF over its line.
	SHOULDER = Vector3.new(1.5, 0.5, 0),
	ARM_HALF = 0.5,
	-- The box's breath at rest: a bob to an imagined beat, studs and seconds.
	BOB = 0.025,
	BOB_RATE = 2,
	-- The box's spring (rate, radians a second; damping ratio): fast enough that a pump lands on its beat.
	BOX_RATE = 34,
	BOX_DAMPING = 0.45,
	-- A beat's pump (keys below) and the drop's slam are scaled by these.
	-- The build: with the drop's charge full the box is hoisted this high, its front up, over BUILD_SECONDS, trembling,
	-- for at most BUILD_HOLD after the last beat (the trigger let go, it settles back).
	BUILD_LIFT = 0.32,
	BUILD_PITCH = 0.12,
	BUILD_ROLL = -0.05,
	BUILD_SECONDS = 0.4,
	BUILD_HOLD = 1.4,
	BUILD_SHIVER = 0.018,
	BUILD_SHIVER_RATE = 9,
	-- Each piece's punch out of its ring, in the model's units (make_boombox.py's CONE_BEAT, CONE_DROP, BASS_BEAT,
	-- BASS_DROP), at UNIT studs a unit; the cones buzz BUILD_BUZZ while the build holds.
	UNIT = 0.1993,
	CONE_BEAT = 0.5,
	CONE_DROP = 0.75,
	BASS_BEAT = 0.25,
	BASS_DROP = 0.75,
	BUILD_BUZZ = 0.15,
	BUILD_BUZZ_RATE = 13,
	-- A punch peaks at RELEASE and is home PUNCH_HOME later (an ease, never past its rest: a cone behind its ring's
	-- face shows the case through its dish).
	PUNCH_HOME = 0.2,
	DROP_HOME = 0.32,
	-- The antenna's whip about its foot: a spring (rate, damping), kicked a beat's and a drop's speed (radians a
	-- second), held to the turn its sunk foot allows (Models.md 32: 9 degrees).
	ANTENNA_RATE = 30,
	ANTENNA_DAMPING = 0.16,
	ANTENNA_BEAT = 2.4,
	ANTENNA_DROP = 6,
	ANTENNA_MOST = math.rad(9),
	-- The lights (the mask's EmissiveStrength): a breath at rest, a flash a beat fading at FLASH_RATE (a share a
	-- second, exponential), the drop's longer, and a strobe through the build.
	GLOW = 0.7,
	GLOW_BREATH = 0.2,
	BEAT_GLOW = 2.2,
	DROP_GLOW = 5,
	FLASH_RATE = 9,
	DROP_FLASH_RATE = 3.5,
	BUILD_GLOW = 1.6,
	BUILD_STROBE_RATE = 10,
	-- The full meter blinks this often while the drop is due.
	METER_BLINK_RATE = 6,
	-- The head's nod (radians, down), a beat's and a drop's, and its tip back through the build.
	NOD_BEAT = 0.11,
	NOD_DROP = 0.3,
	NOD_BUILD = -0.08,
	-- First person: the palm's place in view space, low on the right; the box turned end for end and toward the eye
	-- (YAW, radians about up) and its top toward the eye (TIP), so the eye sees the woofers' face pump, which looks away
	-- from the head on the body. Drawn at full size (its parts ride the held tool's Welds), so kept small by distance.
	FIRST_PERSON_PALM = Vector3.new(2.2, -3.0, -5.6),
	FIRST_PERSON_YAW = math.rad(205),
	FIRST_PERSON_TIP = math.rad(12),
	-- First person's pump and build are these shares of the body's: the eye is close.
	FIRST_PERSON_SHARE = 0.7,
	-- First person's right hand under the base, this far under the palm (the arm's half at that depth).
	FIRST_PERSON_HAND_DROP = 0.45,
})
boomboxMotion.Tune = Tune

-- One key of a beat's pump: when (seconds after the beat), how high the box is, its pitch (front up) and roll (out).
type TKey = { At: number, Lift: number, Pitch: number, Roll: number }

local BEAT_KEYS: { TKey } = table.freeze({
	{ At = 0, Lift = 0, Pitch = 0, Roll = 0 },
	{ At = RELEASE, Lift = 0.11, Pitch = 0.035, Roll = -0.03 },
	{ At = 0.17, Lift = -0.03, Pitch = -0.01, Roll = 0.01 },
	{ At = 0.32, Lift = 0, Pitch = 0, Roll = 0 },
})
-- The drop slams the box down from wherever the build had it, then it bounces once.
local DROP_KEYS: { TKey } = table.freeze({
	{ At = 0, Lift = 0, Pitch = 0, Roll = 0 },
	{ At = RELEASE, Lift = -0.2, Pitch = -0.1, Roll = 0.07 },
	{ At = 0.18, Lift = 0.07, Pitch = 0.03, Roll = -0.02 },
	{ At = 0.42, Lift = 0, Pitch = 0, Roll = 0 },
})

export type TState = {
	Clock: number,
	-- When the last beat was (-inf before any), whether it was the drop, and how many beats of the next drop's charge
	-- are in (BoomboxCore.Charge).
	BeatAt: number,
	IsDrop: boolean,
	Charge: number,
	-- How far the build has gone (0 to 1), eased toward 1 while the drop is due and the trigger held.
	Build: number,
	-- The box's offset where its spring has it (lift studs, pitch and roll radians) and its speed.
	Offset: Vector3,
	OffsetSpeed: Vector3,
	-- The antenna's turn about its foot (radians) and its speed.
	Antenna: number,
	AntennaSpeed: number,
	-- The flash on the lights, and when the last drop was.
	Flash: number,
	DropFlash: number,
}

function boomboxMotion.New(): TState
	return {
		Clock = 0,
		BeatAt = -math.huge,
		IsDrop = false,
		Charge = 0,
		Build = 0,
		Offset = Vector3.zero,
		OffsetSpeed = Vector3.zero,
		Antenna = 0,
		AntennaSpeed = 0,
		Flash = 0,
		DropFlash = 0,
	}
end

-- Beat number `count` of `gun` (as its holder has it): its pump begins now.
function boomboxMotion.Beat(state: TState, count: number, gun: TData.TGun?)
	local isDrop = BoomboxCore.IsDrop(count, gun)
	state.BeatAt = state.Clock
	state.IsDrop = isDrop
	state.Charge = BoomboxCore.Charge(count, gun)
	state.AntennaSpeed += if isDrop then Tune.ANTENNA_DROP else Tune.ANTENNA_BEAT
end

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

-- The pump's keyed offset `age` seconds after a beat (lift, pitch, roll), eased between keys.
local function keyed(keys: { TKey }, age: number): Vector3
	local last = keys[#keys]
	if age >= last.At then return Vector3.zero end
	for index = 2, #keys do
		local key = keys[index]
		if age > key.At then continue end
		local before = keys[index - 1]
		local t = smooth((age - before.At) / (key.At - before.At))
		return Vector3.new(
			before.Lift + (key.Lift - before.Lift) * t,
			before.Pitch + (key.Pitch - before.Pitch) * t,
			before.Roll + (key.Roll - before.Roll) * t
		)
	end
	return Vector3.zero
end

-- Whether the drop is due and the trigger still held (a beat came lately): the build plays.
local function isBuilding(state: TState): boolean
	return state.Charge == BoomboxCore.Tune.DROP_EVERY - 1 and state.Clock - state.BeatAt < Tune.BUILD_HOLD
end

-- One frame on. Returns nothing: read the pose with the functions below.
function boomboxMotion.Step(state: TState, dt: number)
	state.Clock += dt
	local clock = state.Clock
	local age = clock - state.BeatAt

	local building = isBuilding(state)
	local buildTarget = if building then 1 else 0
	local buildRate = dt / Tune.BUILD_SECONDS
	state.Build = if state.Build < buildTarget
		then math.min(buildTarget, state.Build + buildRate)
		else math.max(buildTarget, state.Build - buildRate * 2)

	local build = smooth(state.Build)
	local target = keyed(if state.IsDrop then DROP_KEYS else BEAT_KEYS, age)
		+ Vector3.new(Tune.BUILD_LIFT, Tune.BUILD_PITCH, Tune.BUILD_ROLL) * build
		+ Vector3.new(math.sin(clock * math.pi * 2 * Tune.BOB_RATE) * Tune.BOB, 0, 0)
	if build > 0 then
		local shiver = math.sin(clock * math.pi * 2 * Tune.BUILD_SHIVER_RATE) * Tune.BUILD_SHIVER * build
		target += Vector3.new(shiver, shiver * 0.5, -shiver)
	end
	-- A slam is no spring's lag: the drop's keys are followed stiffer.
	local rate = if state.IsDrop and age < 0.2 then Tune.BOX_RATE * 1.6 else Tune.BOX_RATE
	local accel = (target - state.Offset) * rate * rate - state.OffsetSpeed * 2 * Tune.BOX_DAMPING * rate
	state.OffsetSpeed += accel * dt
	state.Offset += state.OffsetSpeed * dt

	local antennaRate = Tune.ANTENNA_RATE
	state.AntennaSpeed += (-state.Antenna * antennaRate * antennaRate - state.AntennaSpeed * 2 * Tune.ANTENNA_DAMPING * antennaRate) * dt
	state.Antenna = math.clamp(state.Antenna + state.AntennaSpeed * dt, -Tune.ANTENNA_MOST, Tune.ANTENNA_MOST)

	-- A flash is set at the punch, not the press: the light hits with the sound.
	if age >= RELEASE and age - dt < RELEASE then
		if state.IsDrop then
			state.DropFlash = Tune.DROP_GLOW
		else
			state.Flash = Tune.BEAT_GLOW
		end
	end
	state.Flash *= math.exp(-Tune.FLASH_RATE * dt)
	state.DropFlash *= math.exp(-Tune.DROP_FLASH_RATE * dt)
end

-- The palm's frame in torso space, where the box's Handle is placed from (Handle = palm * CFrame.new(-palmOffset)).
function boomboxMotion.Held(state: TState): CFrame
	local offset = state.Offset
	return CFrame.new(Tune.REST_PALM + Vector3.yAxis * offset.X) * CFrame.Angles(offset.Y, 0, offset.Z)
end

-- The right forearm's pitch about the shoulder (radians up from hanging) so its top face is under `palm` (torso space).
function boomboxMotion.ArmPitch(palm: Vector3): number
	local below = palm - Vector3.yAxis * Tune.ARM_HALF - Tune.SHOULDER
	return math.atan2(-below.Z, -below.Y)
end

-- The right arm part's frame in torso space for a pitch: turned about the shoulder's line, its middle half a stud down
-- it (an R6 arm turns about a point half a stud under its top).
function boomboxMotion.ArmFrame(pitch: number): CFrame
	return CFrame.new(Tune.SHOULDER) * CFrame.Angles(pitch, 0, 0) * CFrame.new(0, -0.5, 0)
end

-- First person: the palm's frame in view space.
function boomboxMotion.HeldFirstPerson(state: TState): CFrame
	local offset = state.Offset * Tune.FIRST_PERSON_SHARE
	return CFrame.new(Tune.FIRST_PERSON_PALM + Vector3.yAxis * offset.X)
		* CFrame.Angles(0, Tune.FIRST_PERSON_YAW, 0)
		* CFrame.Angles(offset.Y, 0, offset.Z - Tune.FIRST_PERSON_TIP)
end

-- First person's right hand under the palm.
function boomboxMotion.HandFirstPerson(palm: CFrame): Vector3
	return palm.Position - palm.UpVector * Tune.FIRST_PERSON_HAND_DROP
end

-- How far each piece stands out of its ring this frame, in studs: the cones, the front and the back radiator; and the
-- antenna's turn about its foot (radians).
function boomboxMotion.Pieces(state: TState): (number, number, number, number)
	local age = state.Clock - state.BeatAt
	local home = if state.IsDrop then Tune.DROP_HOME else Tune.PUNCH_HOME
	local punch = 0
	if age < RELEASE then
		punch = smooth(math.max(age, 0) / RELEASE)
	elseif age < RELEASE + home then
		punch = 1 - smooth((age - RELEASE) / home)
	end
	local cone = punch * (if state.IsDrop then Tune.CONE_DROP else Tune.CONE_BEAT)
	local bass = punch * (if state.IsDrop then Tune.BASS_DROP else Tune.BASS_BEAT)
	local build = smooth(state.Build)
	if build > 0 then
		cone += (0.5 + 0.5 * math.sin(state.Clock * math.pi * 2 * Tune.BUILD_BUZZ_RATE)) * Tune.BUILD_BUZZ * build
	end
	return cone * Tune.UNIT, bass * Tune.UNIT, bass * Tune.UNIT, state.Antenna
end

-- The lights' strength this frame (the mask's EmissiveStrength).
function boomboxMotion.Glow(state: TState): number
	local clock = state.Clock
	local breath = Tune.GLOW + Tune.GLOW_BREATH * math.sin(clock * math.pi * 2 * Tune.BOB_RATE)
	local build = smooth(state.Build)
	local strobe = if build > 0
		then Tune.BUILD_GLOW * build * (if math.sin(clock * math.pi * 2 * Tune.BUILD_STROBE_RATE) > 0 then 1 else 0.2)
		else 0
	return breath + state.Flash + state.DropFlash + strobe
end

-- How many of the drop's charge cells are lit this frame (rows 1 to that): the beats in, the full meter blinking while
-- the drop is due.
function boomboxMotion.Lit(state: TState): number
	local charge = state.Charge
	if charge < BoomboxCore.Tune.DROP_EVERY - 1 then return charge end
	return if math.sin(state.Clock * math.pi * 2 * Tune.METER_BLINK_RATE) > -0.5 then charge else 0
end

-- The head's nod this frame (radians, down).
function boomboxMotion.Nod(state: TState): number
	local age = state.Clock - state.BeatAt
	local most = if state.IsDrop then Tune.NOD_DROP else Tune.NOD_BEAT
	local nod = 0
	if age < RELEASE then
		nod = smooth(math.max(age, 0) / RELEASE) * most
	elseif age < RELEASE + 0.3 then
		nod = (1 - smooth((age - RELEASE) / 0.3)) * most
	end
	return nod + Tune.NOD_BUILD * smooth(state.Build)
end

return boomboxMotion
