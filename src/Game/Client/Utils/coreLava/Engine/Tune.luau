-- The eruption's beats (seconds from its start, every client's own clock of it) and what is shared between its pieces.
-- The field's `at`s count from the same start: its first lava is at BURST.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = require(script.Parent.Parent.Images)
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)

local Tune = {}

Tune.IMAGES = Images
-- A map's pictures of one kind as they are at the stage in play: its own there, or the first's.
function Tune.PicturesOf(kind: string, mapName: string): any
	local byMap = (Tune.IMAGES :: any)[kind]
	for stage = Tune.Stage, 2, -1 do
		local images = byMap[`{mapName}_{stage}`]
		if images then return images end
	end
	return byMap[mapName]
end

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
Tune.SPRITES = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	PUFF = "rbxassetid://137289777881204",
})

-- Blows from under, each harder and sooner than the last: when, and how hard (0 to 1).
Tune.KNOCKS = table.freeze({
	table.freeze({ 0.9, 0.35 }),
	table.freeze({ 1.65, 0.5 }),
	table.freeze({ 2.2, 0.65 }),
	table.freeze({ 2.6, 0.8 }),
	table.freeze({ 2.88, 1 }),
})
-- The blue crystals go out from DRAIN_FROM to DRAIN_TO, the far ones first: their light is drawn in to where it breaks out.
Tune.DRAIN_FROM = 0.35
Tune.DRAIN_TO = 2.75
-- It breaks out.
Tune.BURST = 3.2
-- The floor cracks ahead of the lava, from CRACK, this many times as fast.
Tune.CRACK = 2.2
Tune.CRACK_PACE = 0.42
-- And of a later stage's this long before it.
Tune.CRACK_AHEAD = 1.15
-- The map's light goes over between these.
Tune.LIGHT_FROM = 3.2
Tune.LIGHT_SECONDS = 4.6
-- Past this much of a later stage nothing of the one before is laid under it any more (who comes in late has none of it).
Tune.LEFT = 6
-- Everything has come to rest.
Tune.OVER = 13

-- Fresh lava, lava, and the cooled rock.
Tune.FRESH = Color3.fromRGB(255, 111, 17)
Tune.HOT = Color3.fromRGB(255, 98, 14)
Tune.WARM = Color3.fromRGB(255, 78, 6)
Tune.EMBER = Color3.fromRGB(150, 22, 0)
-- The core shows (stage 4): the lava goes to white gold.
local HEATS: { [number]: { Fresh: Color3, Hot: Color3, Warm: Color3 } } = {
	[1] = { Fresh = Tune.FRESH, Hot = Tune.HOT, Warm = Tune.WARM },
	[4] = {
		Fresh = Color3.fromRGB(255, 214, 176),
		Hot = Color3.fromRGB(255, 178, 118),
		Warm = Color3.fromRGB(255, 118, 40),
	},
}
-- What is left alight in the cracks of lava shut under a warning.
Tune.SHUT = Color3.fromRGB(58, 8, 0)
Tune.CRUST = Color3.fromRGB(62, 52, 62)

-- A later stage plays on the same clock, LATER seconds on, so all of the first one lies long done under it (its rows of the field that stood before are
-- at 0, coreField.Read). What each has of its own: its blows, when the light goes over and for how long, how dark it goes before that, and when it is over.
Tune.LATER = coreField.LATER
export type TBeats = {
	Knocks: { { number } },
	LightFrom: number,
	LightSeconds: number,
	Over: number,
}
local LATER = coreField.LATER
local STAGES: { TBeats } = {
	{ Knocks = Tune.KNOCKS :: any, LightFrom = Tune.LIGHT_FROM, LightSeconds = Tune.LIGHT_SECONDS, Over = Tune.OVER },
	{
		Knocks = { { 0.8, 0.4 }, { 1.7, 0.6 } },
		LightFrom = 2.5,
		LightSeconds = 6,
		Over = 14,
	},
	{
		Knocks = { { 0.7, 0.4 }, { 1.5, 0.55 }, { 2.1, 0.7 }, { 2.5, 0.85 } },
		LightFrom = 2.4,
		LightSeconds = 6,
		Over = 14,
	},
	{
		Knocks = { { 0.9, 0.5 }, { 1.8, 0.65 }, { 2.4, 0.8 } },
		LightFrom = 2.2,
		LightSeconds = 5,
		Over = 14,
	},
	{ Knocks = {}, LightFrom = 0.6, LightSeconds = 7, Over = 12 },
}
Tune.Stage = 1
Tune.WAS = nil :: { Fresh: Color3, Hot: Color3, Warm: Color3 }?
Tune.Beats = STAGES[1]

-- The beats of `stage` from here on, in the clock's own seconds.
function Tune.Play(stage: number)
	local beats = STAGES[stage] or STAGES[1]
	Tune.Stage = stage
	-- Dead lava goes out from what it was.
	local heat = HEATS[math.min(stage, 4)] or HEATS[1]
	Tune.FRESH, Tune.HOT, Tune.WARM = heat.Fresh, heat.Hot, heat.Warm
	-- What the lava that lay there before is as hot as till this stage's own heat gets to it (Pour's kindle); nil where that is the same.
	Tune.WAS = if stage == 4 then HEATS[1] else nil
	local from = if stage > 1 then LATER else 0
	local knocks = {}
	for index, knock in beats.Knocks do
		knocks[index] = { knock[1] + from, knock[2] }
	end
	Tune.Beats = {
		Knocks = knocks,
		LightFrom = beats.LightFrom + from,
		LightSeconds = beats.LightSeconds,
		Over = beats.Over + from,
	}
end

-- When the floor cracks where the lava comes at `at`.
function Tune.CrackAt(at: number): number
	if at >= LATER then return at - Tune.CRACK_AHEAD end
	return Tune.CRACK + (at - Tune.BURST) * Tune.CRACK_PACE
end

return Tune
