--!strict
-- GOOBER's face over time (PlanTutorial.md section 1): which cell each layer shows at a moment and where, from the mood
-- it was given, the line it is saying (timed at the voice's pace, not the typing's) and its own clocks (blinks,
-- glances, a drop of sweat), and which sign floats beside it (Signs draws it). A pure function of its state and the
-- time, with no engine in it, so a film run in lune and the game show the same face.
local Clock = {}

export type TMood =
	"Neutral"
	| "Content"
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
	| "Surprised"
	| "Confused"
	| "Tender"
	| "Scanning"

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
	-- Held still (a stunned beat): no blinks, glances or extras.
	IsStill: boolean,
	-- The sign beside the face: the one there before, the one now, when it came and when it goes.
	SignWas: string,
	Sign: string,
	SignAt: number,
	SignUntil: number,
}

type TGaze = { { number } }

type TMoodLook = {
	-- The mouth: the family its voice opens (Smile, Frown, Shout, Wave) and the cell it rests on.
	Talk: string,
	Rest: string,
	-- Another mood's eyes, and one's brows, drawn for its own (nil: it has cells of its own).
	Eyes: string?,
	Brows: string?,
	-- How a change blinks through into it (nil: Tune.THROUGH).
	Through: { number }?,
	-- A change to it pops in at once (a startle, a joy) instead of blinking through.
	Pops: boolean,
	Blinks: boolean,
	-- The face hops a pixel up (-1) as it comes in, or not (0).
	Hop: number,
	Page: number,
	-- Where the eyes look between glances, and how often they move.
	Gaze: TGaze,
	GazeEvery: number,
	-- The sign it raises as it comes in ("" none; Signs.SHAPES).
	Sign: string,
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
		Sign = "",
	},
	-- At rest and pleased: his face at his stall between two acts. Out of a laugh only the eyes open, slowly, and the smile stays:
	-- Neutral's flat mouth there was a drop to a poker face in a blink.
	Content = {
		Talk = "Smile",
		Rest = "Smile.rest",
		Eyes = "Neutral",
		Brows = "Glad",
		Through = { 0.08, 0.2, 0.32 },
		Pops = false,
		Blinks = true,
		Hop = 0,
		Page = 0,
		Gaze = { { 0, 0 }, { 1, 0 }, { 0, 0 }, { -1, 0 }, { 1, -1 } },
		GazeEvery = 2.3,
		Sign = "",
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
		Sign = "",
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
		Sign = "",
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
		Sign = "",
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
		Sign = "",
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
		Sign = "Alarm",
	},
	Sad = {
		Talk = "Frown",
		Rest = "Frown.rest",
		Pops = false,
		Blinks = true,
		Hop = 0,
		Page = 0,
		Gaze = { { 0, 1 }, { 0, 1 }, { -1, 1 } },
		GazeEvery = 2.6,
		Sign = "",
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
		Sign = "",
	},
	Thinking = {
		Talk = "Wave",
		Rest = "Side",
		Pops = false,
		Blinks = true,
		Hop = 0,
		Page = 0,
		Gaze = { { 1, -1 }, { 1, -1 }, { 0, -1 } },
		GazeEvery = 2.8,
		Sign = "Dots",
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
		Sign = "Coin",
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
		Sign = "Star",
	},
	Surprised = {
		Talk = "Shout",
		Rest = "Shout.rest",
		Pops = true,
		Blinks = true,
		Hop = -1,
		Page = 0,
		Gaze = { { 0, 0 } },
		GazeEvery = 9,
		Sign = "Bang",
	},
	Confused = {
		Talk = "Wave",
		Rest = "Side",
		Pops = false,
		Blinks = true,
		Hop = 0,
		Page = 0,
		Gaze = { { -1, 0 }, { 1, 0 }, { -1, 0 } },
		GazeEvery = 1.4,
		Sign = "Question",
	},
	Tender = {
		Talk = "Smile",
		Rest = "Smile.rest",
		Pops = false,
		Blinks = true,
		Hop = 0,
		Page = 0,
		Gaze = { { 0, 1 }, { 0, 0 } },
		GazeEvery = 3.2,
		Sign = "",
	},
	Scanning = {
		Talk = "Wave",
		Rest = "Line",
		Pops = false,
		Blinks = false,
		Hop = 0,
		Page = 0,
		Gaze = { { -1, 0 }, { 1, 0 } },
		GazeEvery = 0.6,
		Sign = "",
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
	-- A sign stays SIGN_HOLD seconds (the thinking dots while it thinks), never a bubble left up.
	SIGN_HOLD = 1.7,
	-- The scan's line, a step this often, and the pause before it sweeps again.
	SCAN_STEP = 0.07,
	SCAN_EVERY = 1.1,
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
local SPARKS = table.freeze({ "Extra.Spark0", "Extra.Spark1", "Extra.Spark2" })
local SWEATS = table.freeze({ "Extra.Sweat0", "Extra.Sweat1", "Extra.Sweat2" })
local TEARS = table.freeze({ "Extra.Tear0", "Extra.Tear1", "Extra.Tear2" })
local SCANS = table.freeze({ "Extra.Scan0", "Extra.Scan1", "Extra.Scan2", "Extra.Scan3", "Extra.Scan4", "Extra.Scan5" })
local STATICS = table.freeze({ "Extra.Static0", "Extra.Static1", "Extra.Static2" })

-- Every cell a mood draws, named once: a frame picks names, never builds them. Eyes by lid (open, half, shut);
-- Sold's coins and Wow's stars have no lids. Talk by how far the voice opens the mouth.
type TNames = { Brows: string, Eyes: { string }, Rest: string, Talk: { string } }
local NAMES: { [string]: TNames } = {}
for mood, look in MOODS do
	local eyes = look.Eyes or mood
	local open = `Eyes.{eyes}.0`
	local hasLids = mood ~= "Sold" and mood ~= "Wow"
	NAMES[mood] = table.freeze({
		Brows = `Brows.{look.Brows or mood}`,
		Eyes = table.freeze({
			open,
			if hasLids then `Eyes.{eyes}.1` else open,
			if hasLids then `Eyes.{eyes}.2` else open,
		}),
		Rest = `Mouth.{look.Rest}`,
		Talk = table.freeze({ `Mouth.{look.Talk}.1`, `Mouth.{look.Talk}.2`, `Mouth.{look.Talk}.3` }),
	})
end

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
		IsStill = false,
		SignWas = "",
		Sign = "",
		SignAt = -1e4,
		SignUntil = -1e4,
	}
end

-- The sign showing at `now`: the last one raised, until it leaves.
function Clock.SignShown(state: TState, now: number): string
	return if now < state.SignUntil then state.Sign else ""
end

-- Raises `sign` beside the face for `hold` seconds (a beat of its own: a check as something sells), "" to put it away.
function Clock.Sign(state: TState, sign: string, now: number, hold: number?)
	state.SignWas = Clock.SignShown(state, now)
	state.Sign = sign
	state.SignAt = now
	state.SignUntil = if sign == "" then now else now + (hold or Tune.SIGN_HOLD)
end

-- Holds the face still (a stunned beat) or lets it live again.
function Clock.SetStill(state: TState, isStill: boolean)
	state.IsStill = isStill
end

function Clock.SetMood(state: TState, mood: TMood, now: number)
	if mood == state.Mood then return end
	state.Was = state.Mood
	state.Mood = mood
	state.MoodAt = now
	local sign = MOODS[mood].Sign
	if sign ~= "" then
		-- Thinking keeps its dots up as long as it thinks.
		Clock.Sign(state, sign, now, if mood == "Thinking" then math.huge else nil)
	elseif Clock.SignShown(state, now) ~= "" then
		Clock.Sign(state, "", now)
	end
end

-- Says `text` (rich text: a `<font>` word is lit), from `now`.
function Clock.Say(state: TState, text: string, now: number)
	local letters, lit, times = {}, {}, {}
	local count = 0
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
		count += 1
		letters[count], lit[count], times[count] = letter, isLit, at
		at += Tune.LETTER
		local nextLetter = string.match(text, "^[^<]", index)
		if nextLetter and (SENTENCE_MARKS[nextLetter] or CLAUSE_MARKS[nextLetter]) then continue end
		if SENTENCE_MARKS[letter] then
			at += Tune.SENTENCE
		elseif CLAUSE_MARKS[letter] then
			at += Tune.CLAUSE
		end
	end
	times[count + 1] = at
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
	return if age >= ends[1] and age < ends[2] then 2 else 1
end

-- The letter being voiced at `now` (nil: not talking), and how long it has been.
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

local function mouthOf(names: TNames, seed: number, now: number, letter: string?): string
	if not letter or not string.match(letter, "%w") then return names.Rest end
	local roll = hash(seed + 3, math.floor(now / Tune.MOUTH_STEP))
	local level = if VOWELS[letter] then (if roll < 0.45 then 3 else 2) else (if roll < 0.6 then 1 else 2)
	return names.Talk[level]
end

local function extraOf(mood: string, now: number, since: number): string
	if mood == "Glad" then
		local p = if since < 0.54 then since else (since - 0.54) % 3.2
		if p < 0.54 then return SPARKS[1 + math.floor(p / 0.18)] end
	elseif mood == "Wow" then
		return SPARKS[1 + math.floor(now / 0.16) % 3]
	elseif mood == "Sold" then
		local p = if since < 0.72 then since else (since - 0.72) % 2.6
		if p < 0.72 then return SPARKS[1 + math.floor(p / 0.12) % 3] end
	elseif mood == "Worried" or mood == "Scared" then
		local p = (since + 0.4) % (if mood == "Scared" then 1.2 else 2.2)
		if p < 0.75 then return SWEATS[1 + math.floor(p / 0.25)] end
	elseif mood == "Sad" then
		local p = (since - 0.4) % 3.4
		if since > 0.4 and p < 1.1 then return TEARS[if p < 0.7 then 1 elseif p < 0.9 then 2 else 3] end
	elseif mood == "Scanning" then
		local step = math.floor((since % Tune.SCAN_EVERY) / Tune.SCAN_STEP)
		if step < #SCANS then return SCANS[1 + step] end
	end
	return ""
end

-- The face at `now`, written into `out` (a table of the caller's, reused every frame) or a new one.
function Clock.Sample(state: TState, now: number, out: TLook?): TLook
	local mood: string = state.Mood
	local look = MOODS[mood]
	local names = NAMES[mood]
	local into: TLook = out
		or {
			Page = 0,
			Brows = "",
			Eyes = "",
			Mouth = "",
			Extra = "",
			BrowsY = 0,
			EyesX = 0,
			EyesY = 0,
			FaceX = 0,
			FaceY = 0,
			Glow = 0,
		}
	into.Page, into.Brows, into.Eyes, into.Mouth, into.Extra = look.Page, names.Brows, names.Eyes[1], "", ""
	into.BrowsY, into.EyesX, into.EyesY, into.FaceX, into.FaceY = 0, 0, 0, 0, 0
	into.Glow = Tune.GLOW

	-- Coming on, or off: the boot's line and nothing else.
	local boot = now - state.BootAt
	if boot >= 0 and boot < Tune.BOOT[#Tune.BOOT] then
		for index, ends in Tune.BOOT do
			if boot >= ends then continue end
			into.Brows, into.Eyes, into.Extra, into.Glow = "", "", BOOT_CELLS[index], 1
			return into
		end
	end
	local off = now - state.OffAt
	if off >= 0 then
		into.Brows, into.Eyes = "", ""
		for index, ends in Tune.OFF do
			if off >= ends then continue end
			into.Extra = BOOT_CELLS[#Tune.OFF + 1 - index]
			return into
		end
		return into
	end

	local since = now - state.MoodAt
	local index, letterAge = voiced(state, now)
	local letter = if index then state.Letters[index] else nil
	local isTalking = index ~= nil or now - state.LineAt - Clock.LineSeconds(state) < Tune.LOOK_AT_LISTENER
	into.Mouth = mouthOf(names, state.Seed, now, letter)

	-- The change: blinked through (the old face closing, the new one opening) or popped in with a hop.
	local through = look.Through or Tune.THROUGH
	if since >= 0 and since < through[3] and not look.Pops and state.Was ~= mood then
		if since < through[1] then
			local was = NAMES[state.Was]
			into.Brows, into.Eyes = was.Brows, was.Eyes[2]
			into.Mouth = mouthOf(was, state.Seed, now, letter)
			into.Page = MOODS[state.Was].Page
		else
			into.Eyes = names.Eyes[if since < through[2] then 3 else 2]
		end
	end
	if since >= 0 then
		local flash = if look.Pops then Tune.FLASH_POP else Tune.FLASH_THROUGH
		into.Glow += flash * math.max(0, 1 - since / Tune.FLASH_SECONDS)
		local hopAt = if look.Pops then 0 else through[3]
		if since >= hopAt and since < hopAt + Tune.HOP_SECONDS then into.FaceY = look.Hop end
		if (mood == "Alarmed" or mood == "Scared") and since < Tune.SHAKE_SECONDS then
			into.FaceX = if math.floor(since / Tune.SHAKE_STEP) % 2 == 0 then 1 else -1
		end
	end

	-- Held still: the face as it is, nothing alive in it.
	if state.IsStill then return into end

	-- Its own life: blinks, glances, the moods' own moves.
	if since >= through[3] and look.Blinks then
		local age = blinkAge(state, state.MoodAt + Tune.BLINK_FROM, now)
		if age then into.Eyes = names.Eyes[1 + lidOf(age, Tune.BLINK)] end
	end
	local gaze = look.Gaze[1]
	if not isTalking or mood == "Thinking" then
		local slot = math.max(0, math.floor(since / look.GazeEvery))
		if slot > 0 then gaze = look.Gaze[1 + math.floor(hash(state.Seed + 11, slot) * #look.Gaze)] end
		into.EyesX, into.EyesY = gaze[1], gaze[2]
	else
		-- Talking, it looks at whoever it talks to (down still, if it looks down).
		into.EyesY = math.max(0, gaze[2])
	end
	if mood == "Scared" then
		into.EyesX += math.floor(now / Tune.TREMBLE_STEP) % 2
	end
	if mood == "Wow" and math.floor(now / 0.22) % 2 == 1 then into.Eyes = "Eyes.Wow.Twinkle" end
	if mood == "Sold" then
		local p = if since < 0.72 then since else (since - 0.72) % 2.6
		if p < 0.72 then into.Eyes = SPIN[1 + math.floor(p / 0.06) % #SPIN] end
	end
	into.Extra = extraOf(mood, now, since)

	-- Its voice: the brows lift through a lit word, the face hops on a shout.
	if index then
		if state.Lit[index] then into.BrowsY = -1 end
		if letter and SHOUTS[letter] and letterAge < Tune.SHOUT_SECONDS then
			into.FaceY, into.BrowsY = -1, -1
		end
	end

	-- The signal breaking up.
	local glitch = now - state.GlitchAt
	if glitch >= 0 and glitch < Tune.GLITCH_SECONDS then
		local step = math.floor(glitch / Tune.GLITCH_STEP)
		into.Extra = STATICS[1 + step % 3]
		into.FaceX = math.floor(hash(state.Seed + 5, step) * 5) - 2
		if step % 3 == 1 then into.Eyes = "" end
		into.Glow = 0.9
	end

	return into
end

return Clock
