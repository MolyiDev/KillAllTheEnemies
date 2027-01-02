--!strict
-- A Bravo trooper's face over time: what Draw is told at a moment (its TLook), from the mood it was given, the line it
-- is saying (timed at the voice's pace, GOOBER's pace) and its own clocks. A pure function of its state and the time,
-- so the radio's portrait and the head in the world, sampled at one time, show the one face.
--
-- How it moves (Assets/models/Bravo/faces/README.md, round 3): a glance is the pupil a pixel inside the eye; a blink is
-- the lid in two steps; a mood change blinks through and the head hops a pixel, its face a frame behind; a fright
-- overshoots the brows a row, then settles; a "!" lifts the brows; a shout shakes the head.
local Data = require(script.Parent.Data)
local Draw = require(script.Parent.Draw)

local Clock = {}

export type TState = {
	Seed: number,
	Mood: string,
	Was: string,
	MoodAt: number,
	-- The line being said: its letters and when each is voiced (seconds from LineAt), the end last.
	Letters: { string },
	Times: { number },
	LineAt: number,
	-- When the voice was cut off (math.huge: it was not).
	CutAt: number,
	-- Held still (in the crystal): no blinks, glances, breath or extras.
	IsStill: boolean,
	-- Acting with no voice (a stage's): the mouth is the mood's own, a laugh's open.
	IsActing: boolean,
	-- Glasses catch the visor's glint (a face without them is never drawn again for it).
	HasGlasses: boolean,
}

local Tune = table.freeze({
	-- A change blinking through: the old face half shut, then shut as the new one comes in, the new half open.
	THROUGH = { 0.035, 0.07, 0.105, 0.14 },
	HOP = { 0.02, 0.14 },
	-- A startle's brows a row over their place, from and to (seconds after the change).
	OVERSHOOT = { 0.07, 0.3 },
	SHAKE_SECONDS = 0.3,
	SHAKE_STEP = 0.05,
	-- Blinks, as GOOBER's: one in about BLINK_EVERY seconds, give or take half BLINK_SPREAD, a second now and then.
	BLINK_EVERY = 3.6,
	BLINK_SPREAD = 1.6,
	DOUBLE_CHANCE = 0.25,
	DOUBLE_AFTER = 0.22,
	BLINK = { 0.04, 0.11, 0.16 },
	-- Glances: how long one is held, quicker in a fright.
	GAZE_EVERY = 2.2,
	GAZE_EVERY_AFRAID = 0.8,
	-- The voice: GOOBER's pace.
	LETTER = 0.055,
	CLAUSE = 0.14,
	SENTENCE = 0.28,
	MOUTH_STEP = 0.09,
	LIFT_SECONDS = 0.35,
	-- A shout's shake and a fright's tremble, a step this long.
	SHOUT_STEP = 0.06,
	TREMBLE_STEP = 0.12,
	-- The visor's glint: across it in GLINT_SECONDS once every GLINT_EVERY; the shoulders' breath.
	GLINT_EVERY = 3.7,
	GLINT_SECONDS = 0.55,
	BREATH = 1.7,
	-- A mouth cut off mid-word stays open this long, well past its portrait going dark: left open until they next spoke,
	-- it was on their faces in the crystals, minutes later.
	CUT_HELD = 6,
	-- The face a frame behind the head.
	LAG = 0.045,
})

local STARTLES = table.freeze({ Alarmed = true, Scared = true, Surprised = true, Shout = true })
local AFRAID = table.freeze({ Alarmed = true, Scared = true })
local CUT_WIDE = table.freeze({ Shout = true, Scared = true, Alarmed = true })
local GAZES = table.freeze({ 0, 1, 0, -1, 1, 0, -1 })
local SENTENCE_MARKS = table.freeze({ ["."] = true, ["!"] = true, ["?"] = true })
local CLAUSE_MARKS = table.freeze({ [","] = true, [";"] = true, [":"] = true, ["-"] = true })
local VOWELS = table.freeze({ a = 3, o = 3, e = 2, i = 2, u = 2 })
local CLOSED = table.freeze({ m = true, b = true, p = true })

function Clock.New(seed: number, hasGlasses: boolean): TState
	return {
		Seed = seed,
		Mood = "Neutral",
		Was = "Neutral",
		MoodAt = -math.huge,
		Letters = {},
		Times = {},
		LineAt = -math.huge,
		CutAt = math.huge,
		IsStill = false,
		IsActing = false,
		HasGlasses = hasGlasses,
	}
end

function Clock.SetMood(state: TState, mood: string, now: number)
	if mood == state.Mood then return end
	state.Was, state.Mood, state.MoodAt = state.Mood, mood, now
end

-- Says `text` from `now` (rich text: its tags are not voiced).
function Clock.Say(state: TState, text: string, now: number)
	local plain = string.gsub(text, "<[^>]*>", "")
	local letters, times = {}, {}
	local at = 0
	for index = 1, #plain do
		local letter = string.sub(plain, index, index)
		letters[index], times[index] = letter, at
		at += Tune.LETTER
		local nextLetter = string.sub(plain, index + 1, index + 1)
		if SENTENCE_MARKS[nextLetter] or CLAUSE_MARKS[nextLetter] then continue end
		if SENTENCE_MARKS[letter] then
			at += Tune.SENTENCE
		elseif CLAUSE_MARKS[letter] then
			at += Tune.CLAUSE
		end
	end
	times[#plain + 1] = at
	state.Letters, state.Times, state.LineAt, state.CutAt = letters, times, now, math.huge
end

function Clock.Cut(state: TState, now: number)
	if state.CutAt > now then state.CutAt = now end
end

-- Seconds since the voice was cut at `now`, nil while it was not.
function Clock.CutSince(state: TState, now: number): number?
	return if now >= state.CutAt then now - state.CutAt else nil
end

function Clock.SetStill(state: TState, isStill: boolean)
	state.IsStill = isStill
end

local function hash(seed: number, n: number): number
	local x = math.sin(seed * 12.9898 + n * 78.233) * 43758.5453
	return x - math.floor(x)
end

-- The lid `age` seconds into a blink: 0 none, 1 half, 2 shut.
local function lidAt(age: number): number
	if age < 0 or age >= Tune.BLINK[3] then return 0 end
	return if age >= Tune.BLINK[1] and age < Tune.BLINK[2] then 2 else 1
end

-- The blink under way at `now`: one a slot of BLINK_EVERY, now and then a second one after it.
local function blinkOf(state: TState, now: number): number
	local k = math.floor(now / Tune.BLINK_EVERY)
	for n = k, k - 1, -1 do
		local at = (n + 0.5) * Tune.BLINK_EVERY + (hash(state.Seed, n) - 0.5) * Tune.BLINK_SPREAD
		local lid = lidAt(now - at)
		if lid == 0 and hash(state.Seed + 7, n) < Tune.DOUBLE_CHANCE then lid = lidAt(now - at - Tune.DOUBLE_AFTER) end
		if lid > 0 then return lid end
	end
	return 0
end

-- The letter being voiced at `now` (nil: not talking).
local function voiced(state: TState, now: number): number?
	local times = state.Times
	local t = now - state.LineAt
	if t < 0 or #times == 0 or t >= times[#times] or now >= state.CutAt then return nil end
	local lo, hi = 1, #times - 1
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if times[mid] <= t then
			lo = mid
		else
			hi = mid - 1
		end
	end
	return lo
end

-- Whether the head is up a pixel at `now` (a change's hop, a "!").
local function hopOf(state: TState, now: number): number
	local since = now - state.MoodAt
	if since >= Tune.HOP[1] and since < Tune.HOP[2] then return 1 end
	local letter = voiced(state, now)
	if not letter then return 0 end
	for index = letter, 1, -1 do
		local age = now - state.LineAt - state.Times[index]
		if age > Tune.LIFT_SECONDS then break end
		if state.Letters[index] == "!" and age >= 0.06 and age < 0.2 then return 1 end
	end
	return 0
end

-- The face at `now`, written into `into` (the caller's, reused).
function Clock.Sample(state: TState, now: number, into: Draw.TLook)
	local mood = state.Mood
	local since = now - state.MoodAt
	local blink = if state.IsStill then 0 else blinkOf(state, now)
	local through = Tune.THROUGH
	if since >= 0 and since < through[4] then
		if since < through[2] then mood = state.Was end
		blink = if since < through[1] or since >= through[3] then 1 else 2
	end

	-- The voice.
	local letter = voiced(state, now)
	local open, lift = 0, 0
	if letter then
		local said = string.lower(state.Letters[letter])
		local roll = hash(state.Seed + 3, math.floor(now / Tune.MOUTH_STEP))
		local vowel = VOWELS[said]
		if vowel then
			open = if roll < 0.45 then 3 else vowel
		elseif CLOSED[said] or not string.match(said, "%w") then
			open = 0
		else
			open = if roll < 0.6 then 1 else 2
		end
		for index = letter, 1, -1 do
			if now - state.LineAt - state.Times[index] > Tune.LIFT_SECONDS then break end
			if state.Letters[index] == "!" then lift = 1 end
		end
	end
	if state.IsActing and not letter then
		local own = Data.MOODS[mood]
		open = if own then own.Open else 0
	end
	local cutSince = Clock.CutSince(state, now)
	if cutSince and cutSince < Tune.CUT_HELD then open = if CUT_WIDE[mood] then 3 else 2 end
	if STARTLES[mood] and since >= Tune.OVERSHOOT[1] and since < Tune.OVERSHOOT[2] then lift = 1 end

	-- Glances: held, quicker in a fright; at the listener while talking.
	local gaze = 0
	if not letter and not state.IsStill then
		local every = if AFRAID[mood] then Tune.GAZE_EVERY_AFRAID else Tune.GAZE_EVERY
		local slot = math.floor((now + state.Seed * 0.37) / every)
		gaze = GAZES[1 + math.floor(hash(state.Seed + 11, slot) * #GAZES)]
	end

	-- The visor's glint, and Doc's glasses catching it.
	local glint = (now + state.Seed * 0.9) % Tune.GLINT_EVERY
	local isGlinting = glint < Tune.GLINT_SECONDS
	local across = glint / Tune.GLINT_SECONDS

	into.Mood = mood
	into.Gaze = gaze
	into.Blink = blink
	into.Open = open
	into.Lift = lift
	-- The drop's step, only where there is a drop (any other face would be drawn again six times a second for it).
	local extras = Data.MOODS[mood]
	local hasDrop = extras ~= nil and (extras.Sweat or extras.Tear)
	into.Phase = if hasDrop and not state.IsStill then math.floor(now * 6) else 0
	into.Visor = if isGlinting then 7 + math.floor(across * 18) else Draw.NONE
	into.Shine = if isGlinting and state.HasGlasses then 3 + math.floor(across * 14) else Draw.NONE
	into.FaceDy = hopOf(state, now - Tune.LAG) - hopOf(state, now)
	into.Breath = if state.IsStill then 0 else math.floor((now + state.Seed * 0.4) / Tune.BREATH) % 2
end

-- The head's whole-pixel move at `now`: x (a shake: -1, 0, 1) and y (-1 a hop up).
function Clock.Move(state: TState, now: number): (number, number)
	local mood = state.Mood
	local since = now - state.MoodAt
	local dx = 0
	if STARTLES[mood] and since >= 0 and since < Tune.SHAKE_SECONDS then
		dx = if math.floor(since / Tune.SHAKE_STEP) % 2 == 0 then 1 else -1
	elseif mood == "Shout" and voiced(state, now) then
		dx = if math.floor(now / Tune.SHOUT_STEP) % 2 == 0 then 1 else -1
	elseif mood == "Scared" and not state.IsStill and math.floor(now / Tune.TREMBLE_STEP) % 3 == 0 then
		dx = if math.floor(now / Tune.TREMBLE_STEP) % 2 == 0 then 1 else -1
	end
	return dx, -hopOf(state, now)
end

return Clock
