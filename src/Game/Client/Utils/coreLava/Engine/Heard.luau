-- What the ground says as it changes (Sounds.Deep, Assets/sounds/Review/CoreGiant and DeepGiants): the eruption, the later stages, a giant's tide and its
-- platforms, the lava thrown up under who stands dry, and the floods of The Core's fight (his own group). Beats are the stage's clock.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local coreTide = require(ReplicatedStorage.Shared.Utils.coreTide)
local Tune = require(script.Parent.Tune)

local Heard = {}

type TCue = { At: number, Name: string, Where: Vector3, Until: number?, Group: string?, Volume: number? }

local GROUP = "Deep"
-- Seconds one plays before its beat, as baked: it ends on it.
local GOES_OUT, CRACKS = 2.4, 1
-- After the burst: the lava on its way and how long it is let run, and the ground coming up.
local RUNS, RUNS_TILL, HEAVES = 0.25, 5.4, 0.8
local LETS_GO = 0.4
-- Two at once are one sound: so long between them.
local GAPS: { [string]: number } = {
	CrystalRises = 0.2,
	ArchRises = 0.3,
	PlateGives = 0.4,
	SkyLifts = 0.25,
	GiantLeans = 1,
	GiantFalls = 0.4,
	BoltStrikes = 0.5,
	BurstTold = 0.1,
	Well = 0.12,
	PlatformUp = 0.09,
	PlatformComes = 0.09,
	PlatformShakes = 0.1,
	PlatformSinks = 0.1,
}
-- Seconds one of the later ones plays before its beat.
local LEANS, TOLD_BURST = 1.4, 1.3
-- What the lava's going back is held to (Heard.Hush), from where, since when and over how long.
local hush = { From = 1, To = 1, At = 0, Seconds = 0 }
-- What falls lands this long into its sound.
local LANDS = 1
-- The platforms that come up are heard so many at a time, and those near the eye alone.
local PLATFORMS, PLATFORMS_NEAR = 4, 55
-- A flood's own warning, as baked, the first one's longer: it ends on the lava. The posts are up this long after theirs is told, on this level. With the last
-- everything goes.
local FLOOD_TOLD, FIRST_TOLD, POSTS_AFTER, POSTS_LEVEL, LAST_LEVEL = 6, 11, 1, 4, 6
-- The loose bricks tremble from here in Told until the front has taken the floor round the pool.
local BRICKS_FROM, BRICKS_AFTER, BRICKS_OUT = 0.5, 0.8, 0.3
-- Started again by a scene, from here in it: at its full, with as much left as the lava needs to come.
local BRICKS_AGAIN = 10.4
-- The lava on the steps, one voice at the nearest flight it covers: in and out as it is covered and drains, and from one flight to another, which has to be
-- so much nearer. Asked so often.
local STEPS_IN, STEPS_OUT, STEPS_MOVES, STEPS_NEARER, STEPS_EVERY = 1, 1.5, 0.5, 10, 0.25
local CORE, CRYSTAL = "Bosses.TheCore", "Bosses.CrystalGiant"
-- The Core comes down on the floor as his tide begins: it is the wave after that blow, so much later and quieter.
local AFTER_BLOW, UNDER_BLOW, THE_CORE = 0.25, 0.71, 5
-- One this late is not played at all: somebody who comes in after it, or a long frame.
local LATE = 0.3

local cues: { TCue } = {}
-- What is let go of before its end, or has none: `Until`, a second of the stage's clock. Its fades are in real time, for an entrance holds the clock.
type TVoice = {
	Sound: Sound,
	Name: string,
	Volume: number,
	Until: number?,
	BornAt: number,
	In: number,
	GoesAt: number?,
	Out: number,
}
local voices: { TVoice } = {}
-- The flight that is heard, and when that was asked last.
local stepsAt: Vector3? = nil
local stepsAskedAt = 0
local playedAt: { [string]: number } = {}
local now = 0
local pool = Vector3.zero
-- The tide as it was a frame ago, and which platforms it has been heard with.
local tide = { Phase = 0, Seconds = 0 }
local risen: { [number]: boolean } = {}
local risenCount = 0

local function add(clock: number, at: number, name: string, where: Vector3, till: number?, group: string?)
	if at > clock - LATE then
		table.insert(cues, { At = at, Name = name, Where = where, Until = till, Group = group })
	end
end

local function middleOf(at: { number }): Vector3
	return Vector3.new(at[1], at[2], at[3])
end

-- A later stage's: what lay there before it has its beats long gone by.
local function addLater(field: coreField.TField, clock: number)
	local first = math.huge
	for _, box in field.Lava do
		if box.At >= coreField.LATER then first = math.min(first, box.At) end
	end
	if first < math.huge then add(clock, first, "LavaWidens", pool) end
	for _, row in field.Fall do
		local at, goes = row.at, row.at + (row.hang or 0)
		local lands = row.lands + (row.at - (row.first or row.at))
		local where = middleOf(row.pivot)
		if row.thing == "crane" then
			add(clock, at, "CraneLeans", where)
			add(clock, goes, "CraneFalls", where)
		elseif not string.find(row.thing or "", "crane", 1, true) then
			add(clock, goes - LEANS, "GiantLeans", where)
			add(clock, lands - LANDS, "GiantFalls", where)
		end
	end
	for _, row in field.Arches do
		add(clock, row.at, "ArchRises", middleOf(row.from):Lerp(middleOf(row.to), 0.5))
	end
	for _, plate in field.Plates do
		add(clock, plate.At + coreField.JARS, "PlateGives", plate.Middle)
	end
	for _, row in field.Lifted do
		add(clock, row.at, "SkyLifts", middleOf(row.rest))
	end
end

function Heard.Start(field: coreField.TField, clock: number)
	pool, now = field.Origin, clock
	if Tune.Stage > 1 then
		addLater(field, clock)
		return
	end
	for index, knock in Tune.KNOCKS do
		add(clock, knock[1], `Knock{index}`, pool)
	end
	add(clock, Tune.DRAIN_TO - GOES_OUT, "CrystalsGoOut", pool)
	add(clock, Tune.BURST - CRACKS, "FloorCracks", pool)
	add(clock, Tune.BURST, "BreaksOut", pool)
	add(clock, Tune.BURST + RUNS, "LavaRuns", pool, Tune.BURST + RUNS_TILL)
	add(clock, Tune.BURST + HEAVES, "GroundHeaves", pool)
	for _, row in field.Falls do
		add(clock, row.at, "LavaFalls", Vector3.new(row.x, row.foot, row.z))
	end
	for _, row in field.Crystals do
		add(clock, row.at, "CrystalRises", Vector3.new(row.x, row.y, row.z))
	end
end

-- Cut short it never ends, so its holder goes with it here.
local function drop(sound: Sound)
	local holder = sound.Parent
	if holder then holder:Destroy() end
end

local function keep(sound: Sound, name: string, till: number?, fadesIn: number?)
	local voice: TVoice = {
		Sound = sound,
		Name = name,
		Volume = sound.Volume,
		Until = till,
		BornAt = os.clock(),
		In = fadesIn or 0,
		GoesAt = nil,
		Out = LETS_GO,
	}
	if voice.In > 0 then sound.Volume = 0 end
	table.insert(voices, voice)
end

local function letGo(name: string, seconds: number)
	for _, voice in voices do
		if voice.Name == name and not voice.GoesAt then
			voice.GoesAt, voice.Out = os.clock(), seconds
		end
	end
end

local function hushed(): number
	local u = if hush.Seconds > 0 then math.min((os.clock() - hush.At) / hush.Seconds, 1) else 1
	return hush.From + (hush.To - hush.From) * u
end

-- The lava's going back at `share` of itself from here on, there in `seconds`: under a scene that has more to say.
function Heard.Hush(share: number, seconds: number)
	hush.From, hush.To, hush.At, hush.Seconds = hushed(), share, os.clock(), seconds
end

local function stepVoices(clock: number)
	local real = os.clock()
	for index = #voices, 1, -1 do
		local voice = voices[index]
		if voice.Until and clock >= voice.Until and not voice.GoesAt then voice.GoesAt = real end
		local goesAt = voice.GoesAt
		local left = if goesAt then 1 - (real - goesAt) / voice.Out else 1
		if left <= 0 or not voice.Sound.Parent then
			table.remove(voices, index)
			drop(voice.Sound)
			continue
		end
		local come = if voice.In > 0 then math.min((real - voice.BornAt) / voice.In, 1) else 1
		local isTide = voice.Name == "TideFalls"
		if not goesAt and voice.In == 0 and not isTide then continue end
		local volume = voice.Volume * left * left * come * (if isTide then hushed() else 1)
		if math.abs(voice.Sound.Volume - volume) > 1e-4 then voice.Sound.Volume = volume end
		if come == 1 and not goesAt then voice.In = 0 end
	end
end

-- A bolt of the living crystal's lightning, down at `at`.
function Heard.Bolt(at: Vector3)
	add(now, now, "BoltStrikes", at)
end

-- Lava is thrown up at `at` in `seconds`.
function Heard.Burst(at: Vector3, seconds: number)
	if seconds < 0 then return end
	add(now, now + math.max(seconds - TOLD_BURST, 0), "BurstTold", at)
	add(now, now + seconds, "Well", at, nil, CRYSTAL)
end

-- The great lava at `seconds` of `phase` (coreTide's) of giant `boss`, every frame of it.
function Heard.Tide(phase: number, seconds: number, boss: number)
	local EPhases, times = coreTide.EPhases, coreTide.Tune
	local isNew = phase ~= tide.Phase
	local was = if isNew then -math.huge else tide.Seconds
	tide.Phase, tide.Seconds = phase, seconds
	if isNew then
		table.clear(risen)
		risenCount = 0
		if phase ~= EPhases.Told and phase ~= EPhases.Rise then letGo("LooseBricks", BRICKS_OUT) end
	end
	if phase == EPhases.Told and was < BRICKS_FROM and seconds >= BRICKS_FROM then
		local _, sound = SoundsCore.PlayWorldNamed(GROUP, "LooseBricks", pool)
		if sound then
			-- Who comes in meanwhile hears the rest of it.
			sound.TimePosition = seconds - BRICKS_FROM
			keep(sound, "LooseBricks")
		end
	end
	local at, name = 0, "TideTold"
	if phase == EPhases.Rise then
		at, name = times.RISES_AT[boss] or 0, "TideRises"
		if seconds >= at + BRICKS_AFTER then letGo("LooseBricks", BRICKS_OUT) end
		if boss == THE_CORE then
			at += AFTER_BLOW
		end
	elseif phase == EPhases.Fall then
		-- The Core's ending has its own (LavaEbbs).
		if boss == THE_CORE then return end
		at, name = times.FALLS_AT[boss] or 0, "TideFalls"
	elseif phase ~= EPhases.Told then
		return
	end
	if was >= at or seconds < at or seconds >= at + LATE then return end
	add(now, now, name, pool)
	if name == "TideRises" and boss == THE_CORE then cues[#cues].Volume = UNDER_BLOW end
end

-- A scene's: the bricks lie still, gone in `seconds`; or they tremble again, there in `seconds`, till the lava takes them.
function Heard.Bricks(isOn: boolean, seconds: number)
	letGo("LooseBricks", if isOn then BRICKS_OUT else seconds)
	local EPhases = coreTide.EPhases
	if not isOn or (tide.Phase ~= EPhases.Told and tide.Phase ~= EPhases.Rise) then return end
	local _, sound = SoundsCore.PlayWorldNamed(GROUP, "LooseBricks", pool)
	if not sound then return end
	sound.TimePosition = BRICKS_AGAIN
	keep(sound, "LooseBricks", nil, seconds)
end

-- None of it is left, at once.
function Heard.TideEnd()
	letGo("LooseBricks", BRICKS_OUT)
	letGo("LavaSteps", STEPS_MOVES)
	stepsAt, tide.Phase, tide.Seconds = nil, 0, 0
end

-- The flights of steps the great lava runs down now, by their middles, every frame it is there.
function Heard.Steps(covered: { Vector3 }, eye: Vector3)
	local real = os.clock()
	if real - stepsAskedAt < STEPS_EVERY then return end
	stepsAskedAt = real
	local best: Vector3?, nearest = nil, math.huge
	for _, at in covered do
		local off = (at - eye).Magnitude - (if at == stepsAt then STEPS_NEARER else 0)
		if off < nearest then
			best, nearest = at, off
		end
	end
	if best == stepsAt then return end
	local isMove = best ~= nil and stepsAt ~= nil
	stepsAt = best
	letGo("LavaSteps", if isMove then STEPS_MOVES else STEPS_OUT)
	if not best then return end
	local _, sound = SoundsCore.PlayWorldNamed(GROUP, "LavaSteps", best)
	if sound then keep(sound, "LavaSteps", nil, if isMove then STEPS_MOVES else STEPS_IN) end
end

-- Platform `number` comes up at `at`: out of the floor before the lava comes (`isTold`), or as it falls back.
function Heard.PlatformUp(number: number, at: Vector3, isTold: boolean?)
	local camera = Workspace.CurrentCamera
	if risen[number] or risenCount >= PLATFORMS or not camera then return end
	if (camera.CFrame.Position - at).Magnitude > PLATFORMS_NEAR then return end
	risen[number] = true
	risenCount += 1
	add(now, now + (risenCount - 1) * GAPS.PlatformUp, if isTold then "PlatformComes" else "PlatformUp", at)
end

-- One that sinks is told, `since` seconds ago: it shakes, goes under, and is back.
function Heard.PlatformSinks(at: Vector3, since: number)
	local times = coreTide.Tune
	add(now, now - since, "PlatformShakes", at)
	add(now, now - since + times.SINKS_WARNS, "PlatformSinks", at)
	add(now, now - since + times.SINKS_WARNS + times.SINKS_UNDER - times.SINKS_MOVES, "PlatformUp", at)
end

-- The Core's lava takes `level` of the floor in `seconds`.
function Heard.Flood(level: number, seconds: number)
	if level == 1 then
		add(now, now + seconds - FIRST_TOLD, "FirstFlood", pool, nil, CORE)
	else
		add(now, now + seconds - FLOOD_TOLD, "FloodTold", pool, nil, CORE)
	end
	add(now, now + seconds, if level >= LAST_LEVEL then "LavaClimbs" else "PlatformsGo", pool, nil, CORE)
	if level == POSTS_LEVEL then add(now, now + POSTS_AFTER, "PostsRise", pool, nil, CORE) end
end

-- They run back: what was still to come does not.
function Heard.Ebb()
	for index = #cues, 1, -1 do
		if cues[index].Group == CORE then table.remove(cues, index) end
	end
	letGo("LavaClimbs", LETS_GO)
end

function Heard.Step(clock: number)
	now = clock
	for index = #cues, 1, -1 do
		local cue = cues[index]
		if clock < cue.At then continue end
		cues[index] = cues[#cues]
		cues[#cues] = nil
		if clock > cue.At + LATE then continue end
		local gap = GAPS[cue.Name]
		if gap then
			if clock - (playedAt[cue.Name] or -math.huge) < gap then continue end
			playedAt[cue.Name] = clock
		end
		local _, sound = SoundsCore.PlayWorldNamed(cue.Group or GROUP, cue.Name, cue.Where, cue.Volume)
		if sound and (cue.Until or cue.Name == "LavaClimbs" or cue.Name == "TideFalls") then
			keep(sound, cue.Name, cue.Until)
		end
	end
	stepVoices(clock)
end

function Heard.Clear()
	table.clear(cues)
	for _, voice in voices do
		drop(voice.Sound)
	end
	table.clear(voices)
	table.clear(playedAt)
	table.clear(risen)
	hush.From, hush.To = 1, 1
	stepsAt = nil
	risenCount, tide.Phase, tide.Seconds = 0, 0, 0
end

return Heard
