-- The drop pods' scenes on their clocks (PodController): each beat's time in the arrival and the lift-off. A scene's
-- clock is real seconds since it began; PodCore has how long each holds the match.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local podClips = require(ReplicatedStorage.GlobalShared.Utils.podClips)

local Timeline = {}

-- A lift-off's beats (EXTRACTION says what each is).
export type TExtraction = {
	LIFT: number,
	STAGGER: number,
	LIFT_ACCEL: number,
	-- How long the shot over the hole takes to get there (a rock roof's alone).
	OVER: number,
	BRACE: number,
	SHOT_WINDOW: number,
	SHOT_AWAY: number,
	FADE_OUT: number,
	LINES: { { any } },
}

-- The arrival's beats on its clock (it runs PodCore.ARRIVAL_SECONDS).
local ARRIVAL = {
	-- The last pod touches down at LAST_LAND, each one before it STAGGER sooner, so a squad of any size ends together.
	LAST_LAND = 3.7,
	STAGGER = 0.36,
	-- After its own touchdown a pod opens, and its rider gets up once the ramp is down.
	OPEN_AFTER = 1.05,
	OUT_AFTER = 1.6,
	-- Every body draws at once, the real ones taking over from the copies; then the pods shut and leave behind them.
	DRAW = 0,
	SHUT = 0,
	LIFT = 0,
	-- The turn from the front round to each player's own view begins.
	HAND_BACK = 0,
	-- A skip cuts to here, the pods down and shut just before they lift off.
	SKIP_TO = 0,
	-- GOOBER's, with its face's mood. Rich text: a word in a `<font color>` is lit and bobs (DialogueController).
	LINES = table.freeze({
		{ 0.5, "Determined", Translate.Mark("Pods away. Brace for the <font color='#FFC13B'>ground</font>!") },
		{ 5.3, "Glad", Translate.Mark("Doors open. <font color='#FFC13B'>Good hunting</font>, squad!") },
	}),
}
ARRIVAL.DRAW = ARRIVAL.LAST_LAND + ARRIVAL.OUT_AFTER + podClips.CLIPS.GetOut.Seconds + 0.1
ARRIVAL.SHUT = ARRIVAL.DRAW + 0.05
ARRIVAL.LIFT = ARRIVAL.DRAW + 0.4
-- After every pod has left the floor: the turn comes round to where they stood.
ARRIVAL.HAND_BACK = ARRIVAL.DRAW + 1.2
-- Just before the pods lift (LIFT - 0.2), as PodCore holds the match for after a skip.
ARRIVAL.SKIP_TO = PodCore.ARRIVAL_SECONDS - PodCore.ARRIVAL_SKIP_TAIL_SECONDS
Timeline.ARRIVAL = table.freeze(ARRIVAL)

-- The lift-off's beats on its clock (it runs PodCore.EXTRACTION_SECONDS).
Timeline.EXTRACTION = table.freeze({
	-- The bells light, then each pod leaves the floor STAGGER after the one before, climbing at LIFT_ACCEL.
	LIFT = 1.5,
	STAGGER = 0.22,
	LIFT_ACCEL = 17,
	OVER = 0,
	BRACE = 1.2,
	-- The cut to the window of the pod this player rides (or the first), then to the pods leaving from the floor.
	SHOT_WINDOW = 3.7,
	SHOT_AWAY = 6.3,
	FADE_OUT = 8,
	LINES = table.freeze({
		{ 0.3, "Tender", Translate.Mark("Pods sealed. Bringing you <font color='#FFC13B'>home</font>!") },
		{ 4.3, "Wink", Translate.Mark("Clean lift. Next stop: <font color='#FFC13B'>orbit</font>.") },
	}),
})

-- The same on a map with a rock roof, where the pods leave down through the floor (dropPodShow's dive): their drills come up
-- to speed at LIFT, the last is under UNDER_AFTER later, and OVER_BEFORE that the shot begins to rise over the hole of this
-- player's (or the first), there OVER seconds later, and looks down it into the black.
local CAVE = {
	LIFT = 1.2,
	STAGGER = 0.22,
	UNDER_AFTER = 2.25,
	OVER_BEFORE = 0.95,
	OVER = 2.3,
	BRACE = 0.9,
	FADE_OUT = 8,
	LINES = table.freeze({
		{ 0.3, "Tender", Translate.Mark("Pods sealed. Bringing you <font color='#FFC13B'>home</font>!") },
		{ 5.2, "Wink", Translate.Mark("Clean dig. Next stop: <font color='#FFC13B'>home</font>.") },
	}),
}

-- With Bravo's four going home too (Farewell; bravoHome's Home has the beats): its own seconds after the black it is
-- built in, the last of them the way back into it. The words are its own.
Timeline.HOME = table.freeze({
	LIFT = 0,
	STAGGER = 0,
	LIFT_ACCEL = 0,
	OVER = 0,
	BRACE = 0,
	SHOT_WINDOW = 0,
	SHOT_AWAY = math.huge,
	FADE_OUT = PodCore.HOME_LEAD_SECONDS + PodCore.HOME_SECONDS - 1,
	LINES = table.freeze({}),
}) :: TExtraction

-- With the four seeing off whoever goes (bravoHome's SeeOff has the beats, 0 its first): the whole of it is seen from
-- beside the seat, the four through the glass until they are small on the floor, then the pods from the floor as ever.
Timeline.SEE_OFF = table.freeze({
	LIFT = PodCore.SEE_OFF_LEAD_SECONDS + 3.15,
	STAGGER = 0,
	LIFT_ACCEL = 0,
	OVER = 0,
	BRACE = 0,
	SHOT_WINDOW = 0,
	SHOT_AWAY = PodCore.SEE_OFF_LEAD_SECONDS + 5.3,
	FADE_OUT = 8,
	LINES = table.freeze({
		{ 0.3, "Tender", Translate.Mark("Pods sealed. Bringing you <font color='#FFC13B'>home</font>!") },
	}),
}) :: TExtraction

-- The lift-off's beats for `count` pods, on a map with a rock roof (`isCave`) or a sky.
function Timeline.ExtractionFor(count: number, isCave: boolean): TExtraction
	if not isCave then return Timeline.EXTRACTION end
	return {
		LIFT = CAVE.LIFT,
		STAGGER = CAVE.STAGGER,
		LIFT_ACCEL = 0,
		OVER = CAVE.OVER,
		BRACE = CAVE.BRACE,
		SHOT_WINDOW = CAVE.LIFT + (count - 1) * CAVE.STAGGER + CAVE.UNDER_AFTER - CAVE.OVER_BEFORE,
		-- Never: it stays over the hole into the black.
		SHOT_AWAY = PodCore.EXTRACTION_SECONDS + 1,
		FADE_OUT = CAVE.FADE_OUT,
		LINES = CAVE.LINES,
	}
end

-- When slot `index` of `count` touches down in the arrival.
function Timeline.LandAt(index: number, count: number): number
	return ARRIVAL.LAST_LAND - (count - index) * ARRIVAL.STAGGER
end

function Timeline.Ease(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- How far `clock` is through the stretch `seconds` long from `from`, 0 to 1.
function Timeline.Span(clock: number, from: number, seconds: number): number
	return math.clamp((clock - from) / seconds, 0, 1)
end

return Timeline
