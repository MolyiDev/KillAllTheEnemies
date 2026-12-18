--!strict
-- ECHO's face over time (PlanTutorial.md section 1): which cell each layer shows at a moment and where, from the mood
-- it was given, the line it is saying (timed at the voice's pace, not the typing's) and its own clocks (blinks, glances, a drop of sweat). A pure function of
-- its state and the time, with no engine in it, so a film run in lune and the game show the same face.
local Clock = {}

export type TMood =
	"Neutral"
	| "Glad"
	| "Wink"
	| "Worried"
	| "Scared"
	| "Alarmed"
	| "Sad"
	| "Determined"
	| "Thinking"
	| "Sold"
	| "Wow"

-- What the screen shows: a cell name a layer ("" draws nothing), whole-pixel moves, the glow round the pixels.
export type TLook = {
	Page: number,
	Brows: string,
	Eyes: string,
	Mouth: string,
	Extra: string,
	BrowsY: number,
	EyesX: number,
	EyesY: number,
	FaceX: number,
	FaceY: number,
	Glow: number,
}

export type TState = {
	Seed: number,
	Mood: TMood,
	Was: TMood,
	MoodAt: number,
	-- The line being said: its letters, which are lit, when each is voiced (seconds from LineAt).
	Letters: { string },
	Lit: { boolean },
	Times: { number },
	LineAt: number,
	BootAt: number,
	OffAt: number,
	GlitchAt: number,
}

type TGaze = { { number } }

type TMoodLook = {
	-- The mouth: the family its voice opens (Smile, Frown, Shout, Wave) and the cell it rests on.
	Talk: string,
	Rest: string,
	-- A change to it pops in at once (a startle, a joy) instead of blinking through.
	Pops: boolean,
	Blinks: boolean,
	-- Whole pixels the face hops (-1 up) as it comes in.
	Hop: number,
	Page: number,
	-- Where the eyes look between glances, and how often they move.
	Gaze: TGaze,
	GazeEvery: number,
}

local MOODS: { [string]: TMoodLook } = table.freeze({
	Neutral = {
		Talk = "Wave",
		Rest = "Line",
		Pops = false,
		Blinks = true,
		Hop = 0,
		Page = 0,
		Gaze = { { 0, 0 }, { 1, 0 }, { 0, 0 }, { -1, 0 }, { 1, -1 } },
		GazeEvery = 2.3,
	},
	Glad = {
		Talk = "Smile",
		Rest = "Smile.rest",
		Pops = false,
		Blinks = true,
		Hop = -1,
		Page = 0,
		Gaze = { { 0, 0 }, { 1, 0 }, { -1, 0 } },
		GazeEvery = 2.6,
	},
	Wink = {
		Talk = "Smile",
		Rest = "Smile.rest",
		Pops = true,
		Blinks = false,
		Hop = -1,
		Page = 0,
		Gaze = { { 0, 0 } },
		GazeEvery = 9,
	},
	Worried = {
		Talk = "Frown",
		Rest = "Frown.rest",
		Pops = false,
		Blinks = true,
		Hop = 0,
		Page = 0,
		Gaze = { { -1, 0 }, { 1, 0 }, { 0, 1 }, { 1, 0 } },
		GazeEvery = 1.1,
	},
	Scared = {
		Talk = "Frown",
		Rest = "Wavy",
		Pops = true,
		Blinks = true,
		Hop = 0,
		Page = 0,
		Gaze = { { -1, 0 }, { 1, 0 } },
		GazeEvery = 0.45,
	},
	Alarmed = {
		Talk = "Shout",
		Rest = "Shout.rest",
		Pops = true,
		Blinks = false,
		Hop = -1,
		Page = 1,
		Gaze = { { 0, 0 } },
		GazeEvery = 9,
	},
	Sad = {
		Talk = "Frown",
		Rest = "Frown.rest",
		Pops = false,
		Blinks = true,
		Hop = 1,
		Page = 0,
		Gaze = { { 0, 1 }, { 0, 1 }, { -1, 1 } },
		GazeEvery = 2.6,
	},
	Determined = {
		Talk = "Wave",
		Rest = "Line",
		Pops = false,
		Blinks = true,
		Hop = 0,
		Page = 0,
		Gaze = { { 0, 0 } },
		GazeEvery = 9,
	},
	Thinking = {
		Talk = "Wave",
		Rest = "None",
		Pops = false,
		Blinks = true,
		Hop = 0,
		Page = 0,
		Gaze = { { 1, -1 }, { 1, -1 }, { 0, -1 } },
		GazeEvery = 2.8,
	},
	Sold = {
		Talk = "Smile",
		Rest = "Smile.rest",
		Pops = true,
		Blinks = false,
		Hop = -1,
		Page = 0,
		Gaze = { { 0, 0 } },
		GazeEvery = 9,
	},
	Wow = {
		Talk = "Shout",
		Rest = "Shout.rest",
		Pops = true,
		Blinks = false,
		Hop = -1,
		Page = 0,
		Gaze = { { 0, 0 } },
		GazeEvery = 9,
	},
} :: any)

local Tune = table.freeze({
	-- A change blinking through: the old face half shut, shut (the new brows and mouth come in), the new half open.
	THROUGH = { 0.04, 0.09, 0.14 },
	-- A pop's hop and the startled moods' shake.
	HOP_SECONDS = 0.12,
	SHAKE_SECONDS = 0.3,
	SHAKE_STEP = 0.05,
	-- The glow round the pixels: at rest, and how far a change lifts it (a pop more) and how fast it falls back.
	GLOW = 0.55,
	FLASH_THROUGH = 0.25,
	FLASH_POP = 0.45,
	FLASH_SECONDS = 0.35,
	-- Blinks: one in about BLINK_EVERY seconds, give or take half BLINK_SPREAD, a second one after DOUBLE_AFTER now and
	-- then; its three cells' ends.
	BLINK_FROM = 0.6,
	BLINK_EVERY = 3.6,
	BLINK_SPREAD = 1.6,
	DOUBLE_CHANCE = 0.25,
	DOUBLE_AFTER = 0.22,
	BLINK = { 0.04, 0.1, 0.15 },
	-- The voice: a letter every LETTER seconds (about the pace of speech), a breath after a clause and a sentence; the
	-- mouth steps this often (11 a second).
	LETTER = 0.055,
	CLAUSE = 0.14,
	SENTENCE = 0.28,
	MOUTH_STEP = 0.09,
	-- Talking, it looks at whoever it talks to (and a little after); the brows lift through a lit word, the face hops
	-- on a shout.
	LOOK_AT_LISTENER = 0.6,
	SHOUT_SECONDS = 0.12,
	TREMBLE_STEP = 0.07,
	-- The boot: a dot, its line drawn out, the screen lit whole, then the face; the power going off, the reverse.
	BOOT = { 0.1, 0.16, 0.22, 0.28, 0.36 },
	OFF = { 0.06, 0.12, 0.18, 0.24 },
	GLITCH_SECONDS = 0.32,
	GLITCH_STEP = 0.05,
})

local VOWELS =
	table.freeze({ a = true, e = true, i = true, o = true, u = true, A = true, E = true, I = true, O = true, U = true })
local SHOUTS = table.freeze({ ["!"] = true, ["?"] = true })
local SENTENCE_MARKS = table.freeze({ ["."] = true, ["!"] = true, ["?"] = true })
local CLAUSE_MARKS = table.freeze({ [","] = true, [";"] = true, [":"] = true, ["-"] = true })
local SPIN = table.freeze({
	"Eyes.Sold.0",
	"Eyes.Sold.Spin5",
	"Eyes.Sold.Spin3",
	"Eyes.Sold.Spin1",
	"Eyes.Sold.Spin3",
	"Eyes.Sold.Spin5",
})
local BOOT_CELLS = table.freeze({ "Extra.Boot0", "Extra.Boot1", "Extra.Boot2", "Extra.Boot3", "Extra.Flash" })

Clock.MOODS = MOODS
Clock.Tune = Tune

function Clock.New(seed: number?): TState
	return {
		Seed = seed or 1,
		Mood = "Neutral",
		Was = "Neutral",
		-- Long ago, never minus infinity: every clock counts from it.
		MoodAt = -1e4,
		Letters = {},
		Lit = {},
		Times = {},
		LineAt = -math.huge,
		BootAt = -math.huge,
		-- Dark until it is powered on.
		OffAt = -1e4,
		GlitchAt = -math.huge,
	}
end

function Clock.SetMood(state: TState, mood: TMood, now: number)
	if mood == state.Mood then return end
	state.Was = state.Mood
	state.Mood = mood
	state.MoodAt = now
end

-- Says `text` (rich text: a `<font>` word is lit), from `now`.
function Clock.Say(state: TState, text: string, now: number)
	local letters, lit, times = {}, {}, {}
	local isLit = false
	local at = 0
	local index = 1
	while index <= #text do
		local tag = string.match(text, "^<[^>]*>", index)
		if tag then
			isLit = string.sub(tag, 2, 2) ~= "/"
			index += #tag
			continue
		end
		local letter = string.sub(text, index, index)
		index += 1
		table.insert(letters, letter)
		table.insert(lit, isLit)
		table.insert(times, at)
		at += Tune.LETTER
		local nextLetter = string.match(text, "^[^<]", index)
		if nextLetter and (SENTENCE_MARKS[nextLetter] or CLAUSE_MARKS[nextLetter]) then continue end
		if SENTENCE_MARKS[letter] then
			at += Tune.SENTENCE
		elseif CLAUSE_MARKS[letter] then
			at += Tune.CLAUSE
		end
	end
	table.insert(times, at)
	state.Letters, state.Lit, state.Times = letters, lit, times
	state.LineAt = now
end

-- Seconds the line takes to say.
function Clock.LineSeconds(state: TState): number
	local times = state.Times
	return if #times > 0 then times[#times] else 0
end

function Clock.PowerOn(state: TState, now: number)
	state.BootAt = now
	state.OffAt = math.huge
	state.MoodAt = now + Tune.BOOT[#Tune.BOOT]
	state.Was = state.Mood
end

function Clock.PowerOff(state: TState, now: number)
	state.OffAt = now
end

-- The signal breaking up: static over the face, the face thrown about a pixel or two.
function Clock.Glitch(state: TState, now: number)
	state.GlitchAt = now
end

local function hash(seed: number, n: number): number
	local x = math.sin(seed * 12.9898 + n * 78.233) * 43758.5453
	return x - math.floor(x)
end

-- Seconds into the blink under way at `now` (nil: none), blinks counted from `from`.
local function blinkAge(state: TState, from: number, now: number): number?
	local since = now - from
	if since < 0 then return nil end
	local k = math.floor(since / Tune.BLINK_EVERY)
	for n = k, k - 1, -1 do
		if n < 0 then continue end
		local at = from + (n + 0.5) * Tune.BLINK_EVERY + (hash(state.Seed, n) - 0.5) * Tune.BLINK_SPREAD
		local age = now - at
		if age >= 0 and age < Tune.BLINK[3] then return age end
		if hash(state.Seed + 7, n) < Tune.DOUBLE_CHANCE then
			age -= Tune.DOUBLE_AFTER
			if age >= 0 and age < Tune.BLINK[3] then return age end
		end
	end
	return nil
end

local function lidOf(age: number, ends: { number }): number
	if age < ends[1] then return 1 end
	if age < ends[2] then return 2 end
	return 1
end

local function eyesOf(mood: string, lid: number): string
	if lid > 0 and not MOODS[mood].Blinks and mood ~= "Wink" then lid = 0 end
	return `Eyes.{mood}.{lid}`
end

-- The letter being voiced at `now` (nil: not talking), and when it began.
local function voiced(state: TState, now: number): (number?, number)
	local times = state.Times
	local t = now - state.LineAt
	if t < 0 or #times == 0 or t >= times[#times] then return nil, 0 end
	local lo, hi = 1, #times - 1
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if times[mid] <= t then
			lo = mid
		else
			hi = mid - 1
		end
	end
	return lo, t - times[lo]
end

local function mouthOf(mood: string, state: TState, now: number, letter: string?): string
	local look = MOODS[mood]
	local rest = if look.Rest == "None" then "" else `Mouth.{look.Rest}`
	if not letter or not string.match(letter, "%w") then return rest end
	local step = math.floor(now / Tune.MOUTH_STEP)
	local roll = hash(state.Seed + 3, step)
	local level = if VOWELS[letter] then (if roll < 0.45 then 3 else 2) else (if roll < 0.6 then 1 else 2)
	return `Mouth.{look.Talk}.{level}`
end

local function extraOf(mood: string, state: TState, now: number, since: number, isTalking: boolean): string
	if mood == "Glad" then
		local p = if since < 0.54 then since else (since - 0.54) % 3.2
		if p < 0.54 then return `Extra.Spark{math.floor(p / 0.18)}` end
	elseif mood == "Wow" then
		return `Extra.Spark{math.floor(now / 0.16) % 3}`
	elseif mood == "Sold" then
		local p = if since < 0.72 then since else (since - 0.72) % 2.6
		if p < 0.72 then return `Extra.Spark{math.floor(p / 0.12) % 3}` end
	elseif mood == "Worried" or mood == "Scared" then
		local every = if mood == "Scared" then 1.2 else 2.2
		local p = (since + 0.4) % every
		if p < 0.75 then return `Extra.Sweat{math.floor(p / 0.25)}` end
	elseif mood == "Sad" then
		local p = (since - 0.4) % 3.4
		if since > 0.4 and p < 1.1 then
			return if p < 0.7 then "Extra.Tear0" elseif p < 0.9 then "Extra.Tear1" else "Extra.Tear2"
		end
	elseif mood == "Alarmed" then
		if now % 0.36 < 0.22 then return "Extra.Bang" end
	elseif mood == "Thinking" and not isTalking then
		local dots = math.floor(since / 0.32) % 4
		if dots < 3 then return `Extra.Dots{dots}` end
	end
	return ""
end

function Clock.Sample(state: TState, now: number): TLook
	local mood: string = state.Mood
	local look = MOODS[mood]
	local out: TLook = {
		Page = look.Page,
		Brows = `Brows.{mood}`,
		Eyes = eyesOf(mood, 0),
		Mouth = "",
		Extra = "",
		BrowsY = 0,
		EyesX = 0,
		EyesY = 0,
		FaceX = 0,
		FaceY = 0,
		Glow = Tune.GLOW,
	}

	-- Off, or coming on: the boot's line and nothing else.
	local boot = now - state.BootAt
	local bootEnd = Tune.BOOT[#Tune.BOOT]
	local off = now - state.OffAt
	if boot >= 0 and boot < bootEnd then
		for index, ends in Tune.BOOT do
			if boot < ends then
				out.Brows, out.Eyes, out.Extra = "", "", BOOT_CELLS[index]
				out.Glow = 1
				return out
			end
		end
	end
	if off >= 0 then
		out.Brows, out.Eyes = "", ""
		for index, ends in Tune.OFF do
			if off < ends then
				out.Extra = BOOT_CELLS[#Tune.OFF + 1 - index]
				return out
			end
		end
		return out
	end

	local since = now - state.MoodAt
	local index, letterAge = voiced(state, now)
	local letter = if index then state.Letters[index] else nil
	local isTalking = index ~= nil or now - state.LineAt - Clock.LineSeconds(state) < Tune.LOOK_AT_LISTENER
	out.Mouth = mouthOf(mood, state, now, letter)

	-- The change: blinked through (the old face closing, the new one opening) or popped in with a hop.
	local through = Tune.THROUGH
	if since >= 0 and since < through[3] and not look.Pops and state.Was ~= mood then
		if since < through[1] then
			out.Brows = `Brows.{state.Was}`
			out.Eyes = eyesOf(state.Was, 1)
			out.Mouth = mouthOf(state.Was, state, now, letter)
			out.Page = MOODS[state.Was].Page
		else
			out.Eyes = eyesOf(mood, if since < through[2] then 2 else 1)
		end
	end
	if since >= 0 then
		local flash = if look.Pops then Tune.FLASH_POP else Tune.FLASH_THROUGH
		out.Glow += flash * math.max(0, 1 - since / Tune.FLASH_SECONDS)
		local hopAt = if look.Pops then 0 else through[3]
		if look.Hop < 0 and since >= hopAt and since < hopAt + Tune.HOP_SECONDS then out.FaceY = look.Hop end
		if (mood == "Alarmed" or mood == "Scared") and since < Tune.SHAKE_SECONDS then
			out.FaceX = if math.floor(since / Tune.SHAKE_STEP) % 2 == 0 then 1 else -1
		end
	end

	-- Its own life: blinks, glances, the moods' own moves.
	local isSettled = since >= through[3]
	if isSettled and look.Blinks then
		local age = blinkAge(state, state.MoodAt + Tune.BLINK_FROM, now)
		if age then out.Eyes = eyesOf(mood, lidOf(age, Tune.BLINK)) end
	end
	local gaze = look.Gaze[1]
	if not isTalking or mood == "Thinking" then
		local slot = math.max(0, math.floor(since / look.GazeEvery))
		gaze = if slot == 0 then look.Gaze[1] else look.Gaze[1 + math.floor(hash(state.Seed + 11, slot) * #look.Gaze)]
	elseif look.Gaze[1][2] > 0 then
		gaze = { 0, look.Gaze[1][2] }
	else
		gaze = { 0, 0 }
	end
	out.EyesX, out.EyesY = gaze[1], gaze[2]
	if mood == "Scared" then
		out.EyesX += math.floor(now / Tune.TREMBLE_STEP) % 2
	end
	if mood == "Wow" and math.floor(now / 0.22) % 2 == 1 then out.Eyes = "Eyes.Wow.Twinkle" end
	if mood == "Sold" then
		local p = if since < 0.72 then since else (since - 0.72) % 2.6
		if p < 0.72 then out.Eyes = SPIN[1 + math.floor(p / 0.06) % #SPIN] end
	end
	out.Extra = extraOf(mood, state, now, since, isTalking)

	-- Its voice: the brows lift through a lit word, the face hops on a shout.
	if index then
		if state.Lit[index] then out.BrowsY = -1 end
		if letter and SHOUTS[letter] and letterAge < Tune.SHOUT_SECONDS then
			out.FaceY = -1
			out.BrowsY = -1
		end
	end

	-- The signal breaking up.
	local glitch = now - state.GlitchAt
	if glitch >= 0 and glitch < Tune.GLITCH_SECONDS then
		local step = math.floor(glitch / Tune.GLITCH_STEP)
		out.Extra = `Extra.Static{step % 3}`
		out.FaceX = math.floor(hash(state.Seed + 5, step) * 5) - 2
		if step % 3 == 1 then out.Eyes = "" end
		out.Glow = 0.9
	end

	return out
end

return Clock
