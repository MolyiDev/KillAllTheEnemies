-- When each beat of a cosmetic box's opening falls, in seconds from the press (PlanCosmeticBoxes.md 7): the box fed its
-- Gems, its gulp, a hiccup a rarity, the held breath of the big ones and the prize spat out; or ten spat one after
-- another, the best held for last. Read by the box's own show (boxShow) and by the screen over it (tools/uimatt), so
-- the two never drift.
local boxTimes = {}

boxTimes.CLIMB = table.freeze({ "Common", "Rare", "Epic", "Legendary", "Mythic" })
-- The bites on the Gems, and the gulp after them.
local BITES = table.freeze({ 0.42, 0.74, 1.04, 1.32, 1.56 })
local GULP = 1.84
-- The first hiccup, and from one to the next: each a little sooner.
local FIRST = 2.4
local STEPS = table.freeze({ 0.76, 0.7, 0.62 })
-- From the last hiccup to the spit, by how high it went: the big two are held in first.
local AFTER = table.freeze({ 0.72, 0.76, 1.55, 2.05 })
-- The breath held: from this long after the last hiccup until HUSH before the spit, when it is swallowed back.
local HOLD_AFTER = 0.2
local HUSH = 0.3
-- A Mythic is a Legendary to the last frame of its silence; and then nothing comes but a puff. From there: relieved,
-- until its stone turns red; the fifth hiccup; what it can not hold; a silence of its own; and out.
local LEGENDARY = 4
local MYTHIC = table.freeze({
	TurnAt = 0.75,
	HicAt = 1.3,
	HoldAt = 1.62,
	Beats = { 2.25, 2.75, 3.12, 3.4 },
	HushAt = 3.62,
	SpitAt = 4.02,
})
-- The prize flies this long after the spit: with it, the dark behind it put the burst out in a tenth of a second.
local OUT = 0.17
-- Many at once: from one spit to the next, a little sooner each, and the best one's hiccup this long after the last of
-- them.
local VOLLEY = 0.42
local VOLLEY_LAST = 0.27
local BEST_AFTER = 0.62
-- The skip pass: one bite, and all of them out at once.
local SKIP_BITES = table.freeze({ 0.22 })
local SKIP_GULP = 0.3
local SKIP_FIRST = 0.42
local SKIP_STEP = 0.035
-- SKIP pressed half way: how long after the press the first of what is left comes out, and the best after the last of
-- them.
local CUT_FIRST = 0.08
local CUT_BEST = 0.13

-- Many BOX SNACKS: its mouth is thrown open once and stays open while they drop in one after another, sooner and
-- sooner; then it is shut on all of them, swallowed in one, and the clean bones burst back out. When the first is in,
-- from one to the next (each FASTER times the last, never under LEAST), and from the last in to the mouth shut, to the
-- gulp, to the bones, and from the gulp to the first prize.
local FEAST = table.freeze({
	FIRST = 0.5,
	GAP = 0.23,
	FASTER = 0.89,
	LEAST = 0.1,
	SHUT = 0.17,
	GULP = 0.4,
	BONES = 0.24,
	START = 0.78,
	-- With the skip pass they pour in: the first, and from one to the next.
	POUR = 0.09,
	POUR_STEP = 0.018,
})

export type TBeats = {
	-- Many snacks' (nil for one, and for Gems): when each is in, the mouth shut on them, the bones out (nil: none
	-- come).
	Feast: { Ins: { number }, ShutAt: number, BonesAt: number? }?,
	Bites: { number },
	Gulp: number,
	-- The first thing out of it after the gulp.
	StartAt: number,
	-- Each hiccup, and which rarity's light it is (an index into CLIMB).
	Hiccups: { number },
	Tiers: { number },
	-- Many at once: each of them but the last.
	Spits: { number },
	HoldAt: number?,
	HushAt: number?,
	SpitAt: number,
	OutAt: number,
	-- A Mythic's own, past where the Legendary would have come: the puff, the stone turning, the last hiccup, all it
	-- can not hold (and the four thumps inside it), and the silence before it. Nil for the others.
	Mythic: {
		PuffAt: number,
		TurnAt: number,
		HicAt: number,
		HoldAt: number,
		Thumps: { number },
		HushAt: number,
	}?,
}

local function tierOf(rarity: string): number
	return table.find(boxTimes.CLIMB, rarity) :: number
end

-- A Legendary's beats gone on into a Mythic's.
local function gone(beats: TBeats): TBeats
	local puffAt = beats.SpitAt
	local thumps = {}
	for index, at in MYTHIC.Beats do
		thumps[index] = puffAt + at
	end
	beats.Mythic = {
		PuffAt = puffAt,
		TurnAt = puffAt + MYTHIC.TurnAt,
		HicAt = puffAt + MYTHIC.HicAt,
		HoldAt = puffAt + MYTHIC.HoldAt,
		Thumps = thumps,
		HushAt = puffAt + MYTHIC.HushAt,
	}
	beats.SpitAt = puffAt + MYTHIC.SpitAt
	beats.OutAt = beats.SpitAt + 0.3
	return beats
end

-- One of `rarity`.
function boxTimes.Of(rarity: string): TBeats
	local tier = tierOf(rarity)
	if tier > LEGENDARY then return gone(boxTimes.Of("Legendary")) end
	local hiccups, tiers = table.create(tier), table.create(tier)
	local at = FIRST
	for index = 1, tier do
		hiccups[index] = at
		tiers[index] = index
		at += STEPS[index] or 0
	end
	local spitAt = hiccups[tier] + AFTER[tier]
	local isHeld = tier >= 3
	return {
		Bites = BITES,
		Gulp = GULP,
		StartAt = FIRST,
		Hiccups = hiccups,
		Tiers = tiers,
		Spits = {},
		HoldAt = if isHeld then hiccups[tier] + HOLD_AFTER else nil,
		HushAt = if isHeld then spitAt - HUSH else nil,
		SpitAt = spitAt,
		OutAt = spitAt + OUT,
	}
end

-- As many as `rarities` lists, the lowest first. The best is held in when it is an Epic or better; `isSkipped`: the
-- skip pass, all of them at once.
function boxTimes.OfMany(rarities: { string }, isSkipped: boolean?): TBeats
	local count = #rarities
	local isMythic = tierOf(rarities[count]) > LEGENDARY
	local tier = math.min(tierOf(rarities[count]), LEGENDARY)
	local spits = table.create(count - 1)
	local at = if isSkipped then SKIP_FIRST else FIRST
	for index = 1, count - 1 do
		spits[index] = at
		at += if isSkipped then SKIP_STEP else VOLLEY + (VOLLEY_LAST - VOLLEY) * index / count
	end
	local isHeld = tier >= 3 and not isSkipped
	local hiccupAt = at + BEST_AFTER
	local spitAt = if isHeld then hiccupAt + AFTER[tier] else at
	local beats: TBeats = {
		Bites = if isSkipped then SKIP_BITES else BITES,
		Gulp = if isSkipped then SKIP_GULP else GULP,
		StartAt = if isSkipped then SKIP_FIRST else FIRST,
		Hiccups = if isHeld then { hiccupAt } else {},
		Tiers = if isHeld then { tier } else {},
		Spits = spits,
		HoldAt = if isHeld then hiccupAt + HOLD_AFTER else nil,
		HushAt = if isHeld then spitAt - HUSH else nil,
		SpitAt = spitAt,
		OutAt = spitAt + if isHeld then OUT else 0,
	}
	return if isMythic and not isSkipped then gone(beats) else beats
end

-- `beats` fed `count` snacks in place of Gems: everything after the gulp comes as much later as eating them takes.
function boxTimes.Fed(beats: TBeats, count: number, isSkipped: boolean?): TBeats
	if count < 2 then return beats end
	local ins = table.create(count)
	local at, gap = if isSkipped then FEAST.POUR else FEAST.FIRST, FEAST.GAP
	for index = 1, count do
		ins[index] = at
		at += if isSkipped then FEAST.POUR_STEP else gap
		gap = math.max(FEAST.LEAST, gap * FEAST.FASTER)
	end
	if isSkipped then
		beats.Bites = ins
		beats.Feast = { Ins = ins, ShutAt = beats.Gulp - 0.02, BonesAt = nil }
		return beats
	end
	local shutAt = ins[count] + FEAST.SHUT
	local gulp = shutAt + FEAST.GULP
	local later = gulp + FEAST.START - beats.StartAt
	local function moved(list: { number }): { number }
		local out = table.create(#list)
		for index, one in list do
			out[index] = one + later
		end
		return out
	end
	local mythic = beats.Mythic
	return {
		Feast = { Ins = ins, ShutAt = shutAt, BonesAt = gulp + FEAST.BONES },
		Bites = ins,
		Gulp = gulp,
		StartAt = beats.StartAt + later,
		Hiccups = moved(beats.Hiccups),
		Tiers = beats.Tiers,
		Spits = moved(beats.Spits),
		HoldAt = if beats.HoldAt then beats.HoldAt + later else nil,
		HushAt = if beats.HushAt then beats.HushAt + later else nil,
		SpitAt = beats.SpitAt + later,
		OutAt = beats.OutAt + later,
		Mythic = if mythic
			then {
				PuffAt = mythic.PuffAt + later,
				TurnAt = mythic.TurnAt + later,
				HicAt = mythic.HicAt + later,
				HoldAt = mythic.HoldAt + later,
				Thumps = moved(mythic.Thumps),
				HushAt = mythic.HushAt + later,
			}
			else nil,
	}
end

-- SKIP pressed `at` seconds in: what is out stays out, what is left comes at once with nothing held in, and the best
-- last.
function boxTimes.Cut(beats: TBeats, at: number): TBeats
	if beats.SpitAt <= at + CUT_BEST then return beats end
	local bites, spits, hiccups, tiers = {}, {}, {}, {}
	for _, bite in beats.Bites do
		if bite <= at or #bites == 0 then table.insert(bites, math.min(bite, at)) end
	end
	local nextAt = at + CUT_FIRST
	local feast = beats.Feast
	if feast and beats.Gulp > at then
		-- What is in the air is in at once, and no bones come.
		feast = { Ins = bites, ShutAt = at + 0.01, BonesAt = nil }
	end
	for index, spit in beats.Spits do
		if spit > at then
			spit = nextAt
			nextAt += SKIP_STEP
		end
		spits[index] = spit
	end
	for index, hiccup in beats.Hiccups do
		if hiccup > at then break end
		hiccups[index], tiers[index] = hiccup, beats.Tiers[index]
	end
	local spitAt = nextAt - CUT_FIRST + CUT_BEST
	return {
		Feast = feast,
		Bites = bites,
		Gulp = math.min(beats.Gulp, at + 0.02),
		StartAt = math.min(beats.StartAt, at + 0.05),
		Hiccups = hiccups,
		Tiers = tiers,
		Spits = spits,
		HoldAt = nil,
		HushAt = nil,
		Mythic = nil,
		SpitAt = spitAt,
		OutAt = spitAt + OUT,
	}
end

return boxTimes
