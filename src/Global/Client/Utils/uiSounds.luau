-- What happens on a screen, heard the same on every screen (Sounds.md, "One thing happening, one sound"): stamped, a
-- number going up, a card dealt, won, a rarity climbed. A screen asks here for the thing that happens, by name
-- (Sounds.UI.Shared), never for another screen's cue. `db` is how much louder or quieter one place plays it.
--
-- A button's press has its click already (Components.Button): only what follows the press asks for a sound.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)

-- What Play takes. What has a size, a step or a material has a function of its own below.
export type TCue =
	"Back"
	| "Bought"
	| "Brew"
	| "CountLand"
	| "Deal"
	-- The upgrade pod's card coming up keeps the first deal (the user's, 2026-12-19); every other card or line is Deal.
	| "DealPod"
	| "Dissolve"
	| "GemBurst"
	| "Heart"
	| "Open"
	| "OpenInvite"
	| "OpenLastRun"
	| "OpenReceipt"
	| "OpenResults"
	| "PotionIn"
	| "Radio"
	| "ReelStart"
	| "ReelTick"
	| "ReelTickSlow"
	| "ShaftPass"
	| "SquadLand"
	| "SquadLandMvp"
	| "Stamp"
	| "Throw"
	| "Type"
	| "TypeDelete"
-- A rarity by its name or its ERarities number.
type TRarity = string | number

-- A screen's sounds in time, each played once as the clock passes it.
export type TScore = {
	-- `at` is a moment, or a function of one that can still move (math.huge: not known yet).
	Add: (at: number | () -> number, play: () -> ()) -> (),
	Clear: () -> (),
	Step: (now: number) -> (),
}

local GROUP = "UI.Shared"
local NAMES: { [number]: string } = {}
for name, number in ERarities :: { [string]: number } do
	NAMES[number] = name
end

local Tune = table.freeze({
	-- A climb in rarity: semitones over Common by rarity, Common's own speed, and the volume each rarity adds.
	STEP_SCALE = { 0, 2, 4, 5, 7, 9 },
	STEP_BASE = 0.9,
	STEP_VOLUME = 0.06,
	-- A count climbs a semitone a tick from here, COUNT_RISE at most over the whole run.
	COUNT_BASE = 0.88,
	COUNT_RISE = 6,
	-- A count rolled over some seconds ticks this often at most, and this many times.
	COUNT_GAP = 0.045,
	COUNT_TICKS = 14,
	-- Things unlocked by one purchase climb by this much each, up to this many.
	UNLOCK_STEP = 1.07,
	UNLOCK_STEPS = 6,
	-- What lands in a stream climbs by this much each, up to this many.
	STREAM_STEP = 0.03,
	STREAM_STEPS = 14,
	-- Reveals this close together are one moment: only a rarer one is heard after the first.
	REVEAL_GAP = 0.5,
	-- A piece put on lands this long after its press.
	EQUIP_DELAY = 0.18,
	-- A beat of a score this far behind (a hitch, a screen not stepped) is past: it is dropped.
	LATE = 0.3,
})

local uiSounds = {}

local function scaleOf(db: number?): number?
	return if db then 10 ^ (db / 20) else nil
end

local function nameOf(rarity: TRarity): string
	return if type(rarity) == "number" then NAMES[rarity] else rarity
end

local function numberOf(rarity: TRarity): number
	return if type(rarity) == "number" then rarity else (ERarities :: { [string]: number })[rarity]
end

function uiSounds.Play(cue: TCue, db: number?)
	SoundsCore.PlayUINamed(GROUP, cue, nil, scaleOf(db))
end

-- Something is yours, by how good it is: a card taken, a purchase, a prize, where the wheel stops, LEVEL UP.
function uiSounds.Reward(rarity: TRarity, db: number?)
	SoundsCore.PlayUINamed(GROUP, `Reward{nameOf(rarity)}`, nil, scaleOf(db))
end

-- Something opened for good: a line of the receipt, a slot, a class. `order` is how many of the same purchase came before
-- it. A bought gun has a sound of its own (Bought).
function uiSounds.Unlock(order: number?)
	SoundsCore.PlayUINamed(GROUP, "Unlock", Tune.UNLOCK_STEP ^ math.min(order or 0, Tune.UNLOCK_STEPS))
end

local revealedAt = -math.huge
local revealedTier = 0

-- A rare thing shows up, not yours yet. Silent under Epic, and so is one no rarer than the last within REVEAL_GAP.
function uiSounds.Reveal(rarity: TRarity)
	local tier = numberOf(rarity)
	if tier < ERarities.Epic then return end
	local now = os.clock()
	if now - revealedAt < Tune.REVEAL_GAP and tier <= revealedTier then return end
	revealedAt, revealedTier = now, tier
	SoundsCore.PlayUINamed(GROUP, `Reveal{nameOf(rarity)}`)
end

-- One step of a climb in rarity: the one short sound, higher and a little louder at each, cutting the step before it.
function uiSounds.RarityStep(rarity: TRarity)
	local tier = numberOf(rarity)
	local speed = Tune.STEP_BASE * 2 ^ (Tune.STEP_SCALE[tier] / 12)
	SoundsCore.PlayUICut(GROUP, "RarityStep", speed, 1 + Tune.STEP_VOLUME * tier)
end

-- Tick `step` (from 0) of a number going up, or of a hold filling, out of `steps` (nil while that is not known).
function uiSounds.Count(step: number, steps: number?, db: number?)
	local climbed = math.min(step, Tune.COUNT_RISE)
	if steps then climbed = math.min(step, Tune.COUNT_RISE * step / math.max(steps - 1, 1)) end
	SoundsCore.PlayUIClimb(GROUP, "Count", Tune.COUNT_BASE * 2 ^ (climbed / 12), scaleOf(db))
end

-- A tick of a run whose climb is its own (a combo, a list coming in), at `speed` times the number's tick.
function uiSounds.Tick(speed: number)
	SoundsCore.PlayUIClimb(GROUP, "Count", speed)
end

-- One of a stream landing, `index` of them in (from 0): a Gem in the pill, a piece of XP in the bar, a potion on its tab.
function uiSounds.Land(cue: "GemLand" | "XpLand" | "PotionIn", index: number, db: number?)
	local speed = 1 + Tune.STREAM_STEP * math.min(index, Tune.STREAM_STEPS)
	SoundsCore.PlayUIClimb(GROUP, cue, speed, scaleOf(db))
end

-- A thing of `material` landing on the body, now.
function uiSounds.Landed(material: TData.TWornMaterial)
	SoundsCore.PlayUINamed(GROUP, `Equip{material}`)
end

local equipAsk = 0

-- A piece put on, by what it is made of (nil for one with no model: an aura, a movement), heard as it lands. Taking it
-- off before then takes the sound with it.
function uiSounds.Equip(material: TData.TWornMaterial?)
	equipAsk += 1
	if not material then
		uiSounds.Play("Deal")
		return
	end
	local ask = equipAsk
	task.delay(Tune.EQUIP_DELAY, function()
		if ask == equipAsk then uiSounds.Landed(material) end
	end)
end

function uiSounds.Unequip()
	equipAsk += 1
	SoundsCore.PlayUINamed(GROUP, "Unequip")
end

function uiSounds.NewScore(): TScore
	local beats: { { At: number | () -> number, Play: () -> () } } = {}

	return {
		Add = function(at: number | () -> number, play: () -> ())
			table.insert(beats, { At = at, Play = play })
		end,
		Clear = function()
			table.clear(beats)
		end,
		Step = function(now: number)
			for index = #beats, 1, -1 do
				local beat = beats[index]
				local at = beat.At
				local moment = if type(at) == "function" then at() else at
				if now < moment then continue end
				table.remove(beats, index)
				if now - moment < Tune.LATE then beat.Play() end
			end
		end,
	}
end

-- Adds to `score` the ticks of `value` counted up from `at` over `seconds`, slowing to its stop on Motion.Out's curve.
function uiSounds.AddCount(score: TScore, at: number, seconds: number, value: number)
	local most = math.min(math.floor(value), Tune.COUNT_TICKS)
	local last = -math.huge
	for index = 1, most do
		local moment = seconds * (1 - math.sqrt(1 - index / most))
		-- The number landing has a sound of its own.
		if index == most or moment - last < Tune.COUNT_GAP then continue end
		last = moment
		score.Add(at + moment, function()
			uiSounds.Count(index - 1, most)
		end)
	end
end

return uiSounds
