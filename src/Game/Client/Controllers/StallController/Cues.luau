-- The stall's sounds (Sounds.Stall; Assets/sounds/Review/Stall), on its clips' own clock: each clip's cues as the clip
-- passes them (CueTimes: a cue starts its lead before the clip's event, as it was reviewed), GOOBER's arm servo one
-- track a clip (let go when the clip is cut), its thruster's hum while it hovers, and a cue the game plays on a beat of
-- its own (a buy, a refusal). Plain functions over a state its show keeps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Clips = require(script.Parent.Clips)
local CueTimes = require(script.Parent.CueTimes)

local Cues = {}

local GROUP = "Stall"
local Tune = table.freeze({
	-- An arm track whose clip was cut fades out over this long (never a click at the cut).
	CUT_FADE = 0.12,
	-- The hum comes up and dies away over this long.
	HUM_FADE = 0.6,
})
-- Heard where it was played, not riding the body: what GOOBER does as it flies off (its model goes soon after).
local FIXED = table.freeze({ Charge = true, Launch = true })

type TFade = { Sound: Sound, Volume: number }

export type TState = {
	-- The arm servo's track of the clip playing.
	Track: Sound?,
	Fading: { TFade },
	Hum: Sound?,
	HumVolume: number,
	HumLevel: number,
}

function Cues.New(): TState
	return { Track = nil, Fading = {}, Hum = nil, HumVolume = 0, HumLevel = 0 }
end

-- `name` (a bag of Sounds.Stall) at `place` (riding a part, or at a point), `db` against its line, at `speed` times its
-- own, `skip` seconds into the take; nil when it is not in the tree.
local function start(name: string, place: BasePart | Vector3, db: number, speed: number, skip: number): Sound?
	local takes = SoundsCore.FindTakes(GROUP, name)
	if not takes then return nil end
	local source = SoundsCore.RollTake(takes)
	local scale = 10 ^ (db / 20)
	local sound
	if typeof(place) == "Instance" then
		sound = SoundsCore.PlaySoundOnPart(source, place :: BasePart, scale, speed)
	else
		sound = SoundsCore.PlayWorldSound(source, place :: Vector3, scale)
		if speed ~= 1 then
			sound.PlaybackSpeed *= speed
		end
	end
	-- A frame's lateness is not skipped: only a lead longer than the time into the clip.
	if skip > 0.01 then sound.TimePosition = skip * speed end

	return sound
end

-- A cue the game plays on its own beat (a buy, a refusal): its take started as far in as its beat comes (CueTimes.Leads).
function Cues.Play(name: string, at: Vector3)
	start(name, at, 0, 1, (CueTimes.Leads :: { [string]: number })[name] or 0)
end

-- The clip playing changed: the last one's arm track is let go.
function Cues.Cut(state: TState)
	local track = state.Track
	if not track then return end
	state.Track = nil
	table.insert(state.Fading, { Sound = track, Volume = track.Volume })
end

-- `kind`'s clip `clip` passed from `last` to `at` seconds into it (Rig.Passed's way: a loop's cues again each time round):
-- every cue due is started at `place` (a part rides, a point stays), as far into its take as the clip is past it. `run`
-- counts a run the caller keeps (the chest's spits), each step `Climb` higher.
function Cues.Passed(
	state: TState,
	kind: string,
	clip: string,
	last: number,
	at: number,
	place: BasePart | Vector3,
	run: number?
)
	if at <= last then return end
	local cues = (CueTimes :: any)[kind][clip] :: { CueTimes.TCue }?
	local meta = (Clips :: any)[kind][clip] :: Clips.TClip?
	if not cues or not meta then return end
	local seconds = meta.Seconds
	local isLooped = meta.IsLooped
	local turns = if isLooped then math.floor(at / seconds) - math.floor(math.max(last, 0) / seconds) else 0
	local from = if isLooped and last >= 0 then last % seconds else last
	local to = if isLooped then at % seconds else at
	local isFirst = last < 0
	for _, cue in cues do
		local when = cue.At
		local isDue = if turns == 0
			then (when > from or (isFirst and when <= 0)) and when <= to
			else when > from or when <= to or turns > 1
		if not isDue then continue end
		local speed = (cue.Speed or 1) * (1 + (cue.Climb or 0)) ^ math.max(0, (run or 1) - 1)
		local skip = if isLooped then 0 else math.max(0, at - when)
		local here: BasePart | Vector3 = place
		if FIXED[cue.Cue] and typeof(place) == "Instance" then here = (place :: BasePart).Position end
		local sound = start(cue.Cue, here, cue.Db or 0, speed, skip)
		if sound and string.sub(cue.Cue, 1, 4) == "Arms" then
			Cues.Cut(state)
			state.Track = sound
		end
	end
end

-- GOOBER's hum on `part` while `isOn` (it hovers), coming up and dying away over HUM_FADE.
function Cues.Hum(state: TState, part: BasePart?, isOn: boolean, dt: number)
	local want = if isOn and part then 1 else 0
	if want == state.HumLevel and (want == 0 or state.Hum) then return end
	if want == 1 and not state.Hum and part then
		local takes = SoundsCore.FindTakes(GROUP, "Hum")
		if not takes then return end
		local source = SoundsCore.RollTake(takes)
		state.HumVolume = source.Volume
		local hum = SoundsCore.PlaySoundOnPart(source, part, 0)
		hum.Looped = true
		state.Hum = hum
	end
	local step = if dt > 0 then dt / Tune.HUM_FADE else 0
	state.HumLevel = if want > state.HumLevel
		then math.min(1, state.HumLevel + step)
		else math.max(0, state.HumLevel - step)
	local hum = state.Hum
	if not hum then return end
	hum.Volume = state.HumVolume * state.HumLevel
	if state.HumLevel <= 0 then
		hum:Destroy()
		state.Hum = nil
	end
end

-- One frame: the cut arm tracks fading out.
function Cues.Step(state: TState, dt: number)
	local fading = state.Fading
	if #fading == 0 or dt <= 0 then return end
	for i = #fading, 1, -1 do
		local fade = fading[i]
		local sound = fade.Sound
		local volume = sound.Volume - fade.Volume * dt / Tune.CUT_FADE
		if volume <= 0 or not sound.Parent then
			sound:Destroy()
			table.remove(fading, i)
		else
			sound.Volume = volume
		end
	end
end

-- Everything it still plays, stopped (the stall is gone).
function Cues.Clear(state: TState)
	Cues.Cut(state)
	for _, fade in state.Fading do
		fade.Sound:Destroy()
	end
	table.clear(state.Fading)
	local hum = state.Hum
	if hum then hum:Destroy() end
	state.Hum, state.HumLevel = nil, 0
end

return Cues
