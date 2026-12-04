-- The Electric Guitar's carry and its strum in code, sampled each frame (Animations.md 15 and 22: keys and springs,
-- nothing snaps): slung across the front of the body, its neck raised to the left and swung forward, the right hand
-- over the strings between the pickups and the left on the neck. Every strum is a stroke of the pick across the strings,
-- down and up in turn, crossing them on GuitarCore STRUM_RELEASE (when the wave leaves): the guitar jolts, the strings
-- shiver, the outline flashes, the fretting hand moves to the next chord and the head bangs. With the pyro due the
-- neck rises and trembles and the strings buzz; the pyro is a windmill, the neck thrust up and out as the jets go. Pure:
-- it owns no instance, so the game's body, the viewmodel and a preview pose the same numbers.
--
-- Spaces: torso space is the torso part's own CFrame (-Z ahead, +X right, +Y up), its middle the origin. The guitar's
-- frame is its Handle's (buildGunTool): -Z down the neck to the headstock, +X out of the strings' face, +Y across the
-- strings. The strum point (the palm) is the data's right hand (gunGrips), on the strings between the pickups. View
-- space is the camera's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuitarCore = require(ReplicatedStorage.GlobalShared.Core.GuitarCore)
local TData = require(ReplicatedStorage.Types.TData)

local guitarMotion = {}

local RELEASE = GuitarCore.Tune.STRUM_RELEASE

local Tune = table.freeze({
	-- The carry (hold/pose.py's): the strum point at STRUM in torso space, the neck along NECK (raised 25 degrees to
	-- the left, swung 25 forward off the chest), the strings' face toward FACE (ahead, tipped a little up and out).
	STRUM = Vector3.new(0.65, -0.75, -0.95),
	NECK = Vector3.new(-0.821, 0.423, -0.383),
	FACE = Vector3.new(0.2, 0.25, -1),
	-- Each arm's line starts here (torso space: the R6 arm's middle at the shoulder's height); its hand end is
	-- ARM_REACH down it, a hand's end lies HAND_INSET past the point it closes on, and it slides out of the shoulder at
	-- most SLIDE_OUT (in at most SLIDE_IN) to reach.
	RIGHT_SHOULDER = Vector3.new(1.5, 0.5, 0),
	LEFT_SHOULDER = Vector3.new(-1.5, 0.5, 0),
	ARM_REACH = 1.5,
	HAND_INSET = 0.12,
	SLIDE_OUT = 0.5,
	SLIDE_IN = 0.15,
	-- The fretting hand closes under the neck and behind it (the guitar's frame: down, back), as hold/pose.py's.
	FRET_UNDER = 0.2,
	FRET_BEHIND = 0.3,
	-- The strumming hand hovers this far out of the strings' face and this far up them at rest.
	STRUM_OUT = 0.18,
	STRUM_REST = 0.12,
	-- The springs (rate, radians a second; damping ratio): the hand stiff so a stroke lands on its beat, the guitar a
	-- little looser so it rocks after.
	HAND_RATE = 55,
	HAND_DAMPING = 0.7,
	BODY_RATE = 30,
	BODY_DAMPING = 0.45,
	-- Its breath at rest: a sway to an imagined beat (radians and seconds).
	SWAY = 0.025,
	SWAY_RATE = 1.1,
	-- The chords the fretting hand moves through, studs up the neck from its rest (toward the body is +), one each
	-- CHORD_EVERY strums, and the pyro's slide toward the body.
	CHORDS = { 0, 0.4, 0.15, 0.6 },
	CHORD_EVERY = 2,
	PYRO_SLIDE = 1.1,
	-- The pyro due: the neck raised this much more, trembling, eased in over BUILD_SECONDS while a strum came within
	-- BUILD_HOLD.
	BUILD_RAISE = 0.12,
	BUILD_SECONDS = 0.35,
	BUILD_HOLD = 1.2,
	BUILD_SHIVER = 0.012,
	BUILD_SHIVER_RATE = 11,
	-- The strings' shiver after a strum (studs across them, decaying at SHIVER_FALL a second, at SHIVER_RATE a
	-- second), the pyro's harder, a buzz while it is due.
	SHIVER = 0.025,
	PYRO_SHIVER = 0.045,
	BUILD_SHIVER_STRINGS = 0.01,
	SHIVER_RATE = 27,
	SHIVER_FALL = 9,
	-- The outline's light (the mask's EmissiveStrength): a breath at rest, a flash a strum fading at FLASH_RATE (a
	-- share a second, exponential), the pyro's longer, a strobe while it is due.
	GLOW = 0.55,
	GLOW_BREATH = 0.15,
	STRUM_GLOW = 2.2,
	PYRO_GLOW = 6,
	FLASH_RATE = 10,
	PYRO_FLASH_RATE = 3,
	BUILD_GLOW = 1.4,
	BUILD_STROBE_RATE = 9,
	-- The full meter blinks this often while the pyro is due.
	METER_BLINK_RATE = 7,
	-- The head's bang (radians, down), a strum's and the pyro's.
	NOD_STRUM = 0.09,
	NOD_PYRO = 0.32,
	-- First person: carried as third person carries it, seen from behind and above. The strum point in view space low on
	-- the right, the neck rising across the screen to the left and away, the strings' face ahead and tipped 15 degrees
	-- up, so the eye sees the guitar's back and its yellow edge, the strumming forearm over the body and the fretting
	-- hand round the neck. Its face turned to the eye (round 1) read as the guitar looking at the player, and turned up
	-- (round 2) as a guitar lying on its back: both sent back, 2026-12-03. Drawn at full size (its parts ride the held
	-- tool's Welds), so kept small by distance. hold/fp_candidates.sh draws candidates side by side.
	FIRST_PERSON_STRUM = Vector3.new(1.5, -1.55, -3.6),
	FIRST_PERSON_NECK = Vector3.new(-0.88, 0.28, -0.38),
	FIRST_PERSON_FACE = Vector3.new(0.429, 0.135, -0.893),
	-- First person's fist stands this much further out of the strings, in front of them: a fist is a block 1.08 studs
	-- across there (an arm's width at the hold's depth), and at third person's distance it sank through the body.
	FIRST_PERSON_OUT = 0.57,
	-- First person's jolt and pose are these shares of the body's: the eye is close.
	FIRST_PERSON_SHARE = 0.6,
	-- Its neck's raise is this share: faced ahead, the raise swings the neck up the screen, and the pyro's thrust at the
	-- jolt's share put the headstock on the crosshair.
	FIRST_PERSON_RAISE = 0.25,
})
guitarMotion.Tune = Tune

-- One key of a stroke: when (seconds after the strum), the strumming hand's place across the strings (+ up them) and
-- out of their face, and the guitar's jolt: raise (radians, headstock up), push (studs, out of the face) and lift.
type TKey = { At: number, Across: number, Out: number, Raise: number, Push: number, Lift: number }

local function key(at: number, across: number, out: number, raise: number, push: number, lift: number): TKey
	return table.freeze({ At = at, Across = across, Out = out, Raise = raise, Push = push, Lift = lift })
end

-- A downstroke: the hand cocked up over the strings, through them on RELEASE, on past them, and home.
local DOWN_KEYS: { TKey } = table.freeze({
	key(0, 0, 0, 0, 0, 0),
	key(0.035, 0.42, 0.06, -0.02, 0, 0),
	key(RELEASE, 0, 0, 0.05, -0.05, 0.02),
	key(0.11, -0.5, 0.12, 0.03, 0.02, 0),
	key(0.3, 0, 0, 0, 0, 0),
})
-- An upstroke: the same the other way.
local UP_KEYS: { TKey } = table.freeze({
	key(0, 0, 0, 0, 0, 0),
	key(0.035, -0.42, 0.06, -0.02, 0, 0),
	key(RELEASE, 0, 0, 0.05, -0.05, 0.02),
	key(0.11, 0.5, 0.12, 0.03, 0.02, 0),
	key(0.3, 0, 0, 0, 0, 0),
})
-- The pyro: a windmill, the hand thrown high over the strings and slammed through them on RELEASE, the neck thrust up
-- and out as the jets go, held, and back.
local PYRO_KEYS: { TKey } = table.freeze({
	key(0, 0, 0, 0, 0, 0),
	key(0.05, 1.1, 0.45, -0.05, 0.02, 0),
	key(RELEASE, 0, 0.05, 0.25, -0.1, 0.06),
	key(0.14, -0.9, 0.35, 0.5, 0.12, 0.14),
	key(0.5, -0.6, 0.25, 0.45, 0.1, 0.12),
	key(0.8, 0, 0, 0, 0, 0),
})

export type TState = {
	Clock: number,
	-- When the last strum was (-inf before any), its count, whether it was the pyro, and how many of the pyro's charge
	-- cells are in.
	StrumAt: number,
	Count: number,
	IsPyro: boolean,
	Charge: number,
	-- How far the pyro's build has gone (0 to 1).
	Build: number,
	-- The strumming hand's place where its spring has it (across, out) and its speed.
	Hand: Vector2,
	HandSpeed: Vector2,
	-- The guitar's jolt where its spring has it (raise, push, lift) and its speed.
	Body: Vector3,
	BodySpeed: Vector3,
	-- The fretting hand up the neck (studs) and its speed.
	Fret: number,
	FretSpeed: number,
	-- The outline's flash and the pyro's.
	Flash: number,
	PyroFlash: number,
}

function guitarMotion.New(): TState
	return {
		Clock = 0,
		StrumAt = -math.huge,
		Count = 0,
		IsPyro = false,
		Charge = 0,
		Build = 0,
		Hand = Vector2.zero,
		HandSpeed = Vector2.zero,
		Body = Vector3.zero,
		BodySpeed = Vector3.zero,
		Fret = 0,
		FretSpeed = 0,
		Flash = 0,
		PyroFlash = 0,
	}
end

-- Strum number `count` of `gun` (as its holder has it): its stroke begins now.
function guitarMotion.Strum(state: TState, count: number, gun: TData.TGun?)
	state.StrumAt = state.Clock
	state.Count = count
	state.IsPyro = count > 0 and GuitarCore.IsPyro(count, gun)
	state.Charge = GuitarCore.Charge(count, gun)
end

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

-- The stroke's keyed targets `age` seconds after a strum: the hand (across, out) and the jolt (raise, push, lift).
local function keyed(keys: { TKey }, age: number): (Vector2, Vector3)
	local last = keys[#keys]
	if age >= last.At then return Vector2.zero, Vector3.zero end
	for index = 2, #keys do
		local after = keys[index]
		if age > after.At then continue end
		local before = keys[index - 1]
		local t = smooth(math.max(age - before.At, 0) / (after.At - before.At))
		return Vector2.new(
			before.Across + (after.Across - before.Across) * t,
			before.Out + (after.Out - before.Out) * t
		),
			Vector3.new(
				before.Raise + (after.Raise - before.Raise) * t,
				before.Push + (after.Push - before.Push) * t,
				before.Lift + (after.Lift - before.Lift) * t
			)
	end
	return Vector2.zero, Vector3.zero
end

local function isPyro(state: TState): boolean
	return state.IsPyro
end

-- Whether the pyro is due and the trigger still held (a strum came lately): the build plays.
function guitarMotion.IsPyroDue(state: TState): boolean
	return state.Charge == GuitarCore.Tune.PYRO_EVERY - 1 and state.Clock - state.StrumAt < Tune.BUILD_HOLD
end

local function keysOf(state: TState): { TKey }
	if isPyro(state) then return PYRO_KEYS end
	return if state.Count % 2 == 1 then DOWN_KEYS else UP_KEYS
end

-- One frame on. Returns nothing: read the pose with the functions below.
function guitarMotion.Step(state: TState, dt: number)
	state.Clock += dt
	local clock = state.Clock
	local age = clock - state.StrumAt

	local buildTarget = if guitarMotion.IsPyroDue(state) then 1 else 0
	local buildRate = dt / Tune.BUILD_SECONDS
	state.Build = if state.Build < buildTarget
		then math.min(buildTarget, state.Build + buildRate)
		else math.max(buildTarget, state.Build - buildRate * 2)
	local build = smooth(state.Build)

	local hand, body = keyed(keysOf(state), age)
	hand += Vector2.new(Tune.STRUM_REST, Tune.STRUM_OUT)
	local shiver = math.sin(clock * math.pi * 2 * Tune.BUILD_SHIVER_RATE) * Tune.BUILD_SHIVER * build
	body += Vector3.new(
		Tune.BUILD_RAISE * build + Tune.SWAY * math.sin(clock * math.pi * 2 * Tune.SWAY_RATE) + shiver,
		shiver,
		shiver * 0.5
	)

	local handRate = Tune.HAND_RATE
	local handAccel = (hand - state.Hand) * handRate * handRate - state.HandSpeed * 2 * Tune.HAND_DAMPING * handRate
	state.HandSpeed += handAccel * dt
	state.Hand += state.HandSpeed * dt
	-- The pyro's thrust is no spring's lag: its keys are followed stiffer.
	local bodyRate = if isPyro(state) and age < 0.2 then Tune.BODY_RATE * 1.6 else Tune.BODY_RATE
	local bodyAccel = (body - state.Body) * bodyRate * bodyRate - state.BodySpeed * 2 * Tune.BODY_DAMPING * bodyRate
	state.BodySpeed += bodyAccel * dt
	state.Body += state.BodySpeed * dt

	-- The chord changes on the stroke's release, the pyro slides to the body and back.
	local count = state.Count
	local chord = Tune.CHORDS[(count // Tune.CHORD_EVERY) % #Tune.CHORDS + 1]
	local fret = if isPyro(state) and age < 0.6
		then Tune.PYRO_SLIDE
		elseif age >= RELEASE * 0.5 then chord
		else state.Fret
	local fretAccel = (fret - state.Fret) * handRate * handRate - state.FretSpeed * 2 * Tune.HAND_DAMPING * handRate
	state.FretSpeed += fretAccel * dt
	state.Fret += state.FretSpeed * dt

	-- A flash is set as the pick crosses, not on the press: the light hits with the sound.
	if age >= RELEASE and age - dt < RELEASE then
		if isPyro(state) then
			state.PyroFlash = Tune.PYRO_GLOW
		else
			state.Flash = Tune.STRUM_GLOW
		end
	end
	state.Flash *= math.exp(-Tune.FLASH_RATE * dt)
	state.PyroFlash *= math.exp(-Tune.PYRO_FLASH_RATE * dt)
end

-- The guitar's turn for a neck along `neck` and a face toward `face` (any frame's space): -Z down the neck, +X out
-- of the face.
local function turnOf(neck: Vector3, face: Vector3): CFrame
	local back = -neck.Unit
	local out = (face - back * face:Dot(back)).Unit
	return CFrame.fromMatrix(Vector3.zero, out, back:Cross(out))
end

local REST_TURN = turnOf(Tune.NECK, Tune.FACE)
local FIRST_PERSON_TURN = turnOf(Tune.FIRST_PERSON_NECK, Tune.FIRST_PERSON_FACE)

-- The strum point's frame with the jolt `body` (raise, push, lift) laid on, `share` of it.
local function jolted(at: Vector3, turn: CFrame, body: Vector3, share: number, raise: number): CFrame
	local frame = CFrame.new(at) * turn
	return frame * CFrame.new(body.Y * share, body.Z * share, 0) * CFrame.Angles(body.X * raise, 0, 0)
end

-- The strum point's frame in torso space (the guitar's turn, its origin on the strings under the hand): the Handle is
-- this * CFrame.new(-palm), palm the data's right hand in the Handle's space.
function guitarMotion.Held(state: TState): CFrame
	return jolted(Tune.STRUM, REST_TURN, state.Body, 1, 1)
end

-- First person: the strum point's frame in view space.
function guitarMotion.HeldFirstPerson(state: TState): CFrame
	return jolted(
		Tune.FIRST_PERSON_STRUM,
		FIRST_PERSON_TURN,
		state.Body,
		Tune.FIRST_PERSON_SHARE,
		Tune.FIRST_PERSON_RAISE
	)
end

-- Where the strumming hand closes, from the strum point's frame `strum`: across the strings and out of their face.
function guitarMotion.StrumHand(state: TState, strum: CFrame): Vector3
	return strum * Vector3.new(state.Hand.Y, state.Hand.X, 0)
end

-- First person's strumming hand: StrumHand's, its fist in front of the strings (FIRST_PERSON_OUT).
function guitarMotion.StrumHandFirstPerson(state: TState, strum: CFrame): Vector3
	return strum * Vector3.new(state.Hand.Y + Tune.FIRST_PERSON_OUT, state.Hand.X, 0)
end

-- Where the fretting hand closes, from the strum point's frame `strum` and the data's left hand `fret` in it (the
-- left grip less the right: gunGrips' points in the Handle's space): moved down the neck by the chord, under it and
-- behind it.
function guitarMotion.FretHand(state: TState, strum: CFrame, fret: Vector3): Vector3
	return strum * (fret + Vector3.new(-Tune.FRET_BEHIND, -Tune.FRET_UNDER, state.Fret))
end

-- An arm part's frame (torso space) from its line's top `shoulder` to the point its hand closes on `hand`: its hand
-- end HAND_INSET past the point, slid along itself to reach (at most SLIDE_OUT out of the shoulder, SLIDE_IN into it),
-- its front face ahead.
function guitarMotion.ArmFrame(shoulder: Vector3, hand: Vector3): CFrame
	local reach = hand - shoulder
	local distance = reach.Magnitude
	local down = if distance > 1e-3 then reach / distance else -Vector3.yAxis
	local slide = math.clamp(distance + Tune.HAND_INSET - Tune.ARM_REACH, -Tune.SLIDE_IN, Tune.SLIDE_OUT)
	local middle = shoulder + down * (0.5 + slide)
	local up = -down
	local side = Vector3.xAxis - up * Vector3.xAxis:Dot(up)
	if side.Magnitude < 1e-3 then side = Vector3.zAxis end
	return CFrame.fromMatrix(middle, side.Unit, up)
end

-- How far the strings shiver across themselves this frame (studs, the guitar's +Y).
function guitarMotion.Strings(state: TState): number
	local age = state.Clock - state.StrumAt
	local most = if isPyro(state) then Tune.PYRO_SHIVER else Tune.SHIVER
	local shiver = 0
	if age >= RELEASE then
		local since = age - RELEASE
		shiver = most * math.exp(-since * Tune.SHIVER_FALL) * math.sin(since * math.pi * 2 * Tune.SHIVER_RATE)
	end
	local build = smooth(state.Build)
	return shiver + Tune.BUILD_SHIVER_STRINGS * build * math.sin(state.Clock * math.pi * 2 * Tune.SHIVER_RATE * 1.3)
end

-- The outline's light this frame (the mask's EmissiveStrength).
function guitarMotion.Glow(state: TState): number
	local clock = state.Clock
	local breath = Tune.GLOW + Tune.GLOW_BREATH * math.sin(clock * math.pi * 2 * Tune.SWAY_RATE)
	local build = smooth(state.Build)
	local strobe = if build > 0
		then Tune.BUILD_GLOW * build * (if math.sin(clock * math.pi * 2 * Tune.BUILD_STROBE_RATE) > 0 then 1 else 0.2)
		else 0
	return breath + state.Flash + state.PyroFlash + strobe
end

-- How many of the pyro's charge cells are lit this frame (inlays 1 to that, from the body up the neck): the strums in,
-- the full meter blinking while the pyro is due.
function guitarMotion.Lit(state: TState): number
	local charge = state.Charge
	if charge < GuitarCore.Tune.PYRO_EVERY - 1 then return charge end
	return if math.sin(state.Clock * math.pi * 2 * Tune.METER_BLINK_RATE) > -0.5 then charge else 0
end

-- The head's bang this frame (radians, down).
function guitarMotion.Nod(state: TState): number
	local age = state.Clock - state.StrumAt
	local most = if isPyro(state) then Tune.NOD_PYRO else Tune.NOD_STRUM
	if age < RELEASE then return smooth(math.max(age, 0) / RELEASE) * most end
	local home = if isPyro(state) then 0.5 else 0.25
	if age < RELEASE + home then return (1 - smooth((age - RELEASE) / home)) * most end
	return 0
end

return guitarMotion
