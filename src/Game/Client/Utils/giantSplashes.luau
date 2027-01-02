-- The lava as it is heard when something of a giant goes into it, tears out of it, drips or wades (lavaTouch sees it, giantSounds hands it on): Sounds.Deep's
-- Lava cues. One thing happening is one sound: a body whose stones go in together is one great plunge, as heavy as all of them, where the first of them
-- went in; a loose stone is its own. The clock is giantSounds' own, the enemies'.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local trexSounds = require(script.Parent.trexSounds)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local giantSplashes = {}

export type TWhat = "In" | "Out" | "Runs" | "Wades"
export type TTouch = {
	What: TWhat,
	At: Vector3,
	-- Studs its crown stands (lavaTouch's own number), how far round the stone is, and how fast it went.
	High: number,
	Reach: number,
	Speed: number,
	-- Of a body in one piece: the rest of it follows through the same lava.
	IsBody: boolean,
	-- It was in it already and goes on down.
	IsSinking: boolean?,
	-- A loose hand's.
	IsHand: boolean?,
}
-- What his own cues leave of a touch: how much of its Volume (0: they tell of it), and no more than what size.
export type TSpoken = (touch: TTouch, isHeard: boolean) -> (number, number)
-- Gap: the least time between two; AtOnce: how many may sound together; Size: a bigger one is heard in a smaller one's place; Volume: of its own.
type TCue = { Name: string, Gap: number, AtOnce: number, Size: number, Volume: number }
type TVoice = { Cue: TCue, Sound: Sound, At: Vector3 }
type TPlunge = {
	Touch: TTouch,
	Born: number,
	-- The squares of its crowns, added up.
	Mass: number,
	-- What was heard of it.
	Voice: TVoice?,
	IsNew: boolean,
}

local GROUP = "Deep"
local FLAT = Vector3.new(1, 0, 1)
local CUES = table.freeze({
	PlungeBig = { Name = "LavaPlungeBig", Gap = 0.45, AtOnce = 2, Size = 3, Volume = 1 },
	PlungeMid = { Name = "LavaPlungeMid", Gap = 0.18, AtOnce = 3, Size = 2, Volume = 1 },
	PlungeSmall = { Name = "LavaPlungeSmall", Gap = 0.12, AtOnce = 3, Size = 1, Volume = 1 },
	TearsOutBig = { Name = "LavaTearsOutBig", Gap = 0.45, AtOnce = 2, Size = 3, Volume = 1 },
	TearsOutSmall = { Name = "LavaTearsOutSmall", Gap = 0.25, AtOnce = 2, Size = 2, Volume = 1 },
	RunsOff = { Name = "LavaRunsOff", Gap = 1.5, AtOnce = 1, Size = 0, Volume = 1.41 },
	Wades = { Name = "LavaWades", Gap = 1.2, AtOnce = 1, Size = 0, Volume = 1.41 },
})
local Tune = table.freeze({
	-- Touches this close in time are one plunge: of a body, and of loose stones.
	JOINS = 0.45,
	JOINS_LOOSE = 0.1,
	-- So far from its place, past both their widths, a stone is still of the same plunge.
	NEAR = 10,
	-- Slower than this it is pushed into the lava or lifted off it, never thrown.
	SLOW_IN = 16,
	-- As wide as his waist it is heard to go in slower than that.
	WIDE = 8,
	SLOW_IN_WIDE = 12,
	SLOW_OUT = 18,
	-- And slower than this neither is a great one.
	BIG_IN = 24,
	BIG_OUT = 28,
	-- The least width of what is heard to run or to wade.
	RUNS = 3,
	WADES = 3.5,
	-- Drops begin this long after he tore out.
	DRIPS_AFTER = 0.25,
	-- A smaller one this soon after a bigger is lost in it, and anything after a great one.
	DROWNED = 0.15,
	DROWNED_BIG = 0.25,
	-- Pushed slowly is only heard so long after anything louder of the lava.
	WADES_AFTER = 0.8,
	-- So many within a second, and the smaller ones after them are not heard.
	MANY = 3,
	-- What gives its place to a bigger or a nearer one goes over this long.
	YIELDS = 0.12,
})

local clock = 0
local plunges: { TPlunge } = {}
local voices: { TVoice } = {}
local saidAt: { [string]: number } = {}
local biggest, biggestAt = 0, -math.huge
local toreAt, heardAt = -math.huge, -math.huge
-- How many plunges were heard in the second that began then.
local count, countedAt = 0, -math.huge

local function farFromEar(at: Vector3): number
	return (at - Workspace.CurrentCamera.CFrame.Position).Magnitude
end

local function yield(voice: TVoice)
	local index = table.find(voices, voice)
	if index then table.remove(voices, index) end
	if voice.Sound.Parent then trexSounds.Fade(voice.Sound, Tune.YIELDS) end
end

-- Whether there is room for one more of `cue`, at `at`: the furthest of too many goes for a nearer one.
local function makeRoom(cue: TCue, at: Vector3): boolean
	local others = 0
	local furthest: TVoice? = nil
	local far = farFromEar(at)
	for _, voice in voices do
		if voice.Cue ~= cue then continue end
		others += 1
		local own = farFromEar(voice.At)
		if own > far then
			furthest, far = voice, own
		end
	end
	if others < cue.AtOnce then return true end
	if not furthest then return false end
	yield(furthest)
	return true
end

-- The cue of a plunge as heavy as `high`, by its stone: a crown alone says nothing of how big it is.
local function cueOf(touch: TTouch, high: number): TCue?
	local what, reach, speed = touch.What, touch.Reach, touch.Speed
	if what == "Runs" then
		return if reach >= Tune.RUNS and clock - toreAt >= Tune.DRIPS_AFTER then CUES.RunsOff else nil
	elseif
		what == "Wades" or (what == "In" and speed < (if reach >= Tune.WIDE then Tune.SLOW_IN_WIDE else Tune.SLOW_IN))
	then
		return if reach >= Tune.WADES then CUES.Wades else nil
	elseif what == "In" then
		if
			high >= 8
			and speed >= Tune.BIG_IN
			and not touch.IsSinking
			and (reach >= 4.8 or (reach >= 3 and speed >= 90))
		then
			return CUES.PlungeBig
		end
		if high >= 4 and reach >= 2.5 then return CUES.PlungeMid end
		return if high >= 1.2 then CUES.PlungeSmall else nil
	end
	if speed < Tune.SLOW_OUT then return if reach >= Tune.RUNS then CUES.RunsOff else nil end
	if high >= 5 and reach >= 4.5 and speed >= Tune.BIG_OUT and not touch.IsHand then return CUES.TearsOutBig end
	return if high >= 1.5 then CUES.TearsOutSmall else nil
end

function giantSplashes.Touch(touch: TTouch)
	for _, plunge in plunges do
		local first = plunge.Touch
		if first.What ~= touch.What then continue end
		if clock - plunge.Born > (if touch.IsBody then Tune.JOINS else Tune.JOINS_LOOSE) then continue end
		if ((first.At - touch.At) * FLAT).Magnitude > first.Reach + touch.Reach + Tune.NEAR then continue end
		plunge.Mass += touch.High * touch.High
		first.Reach = math.max(first.Reach, touch.Reach)
		first.Speed = math.max(first.Speed, touch.Speed)
		first.IsSinking = first.IsSinking and touch.IsSinking
		plunge.IsNew = true
		return
	end
	table.insert(plunges, { Touch = touch, Born = clock, Mass = touch.High * touch.High, Voice = nil, IsNew = true })
end

local function voice(plunge: TPlunge, cue: TCue, spoken: TSpoken)
	local touch = plunge.Touch
	local before = plunge.Voice
	if before and before.Cue.Size >= cue.Size then return end
	local since = clock - biggestAt
	if cue.Size < biggest and since < Tune.DROWNED or biggest == 3 and since < Tune.DROWNED_BIG then return end
	if cue == CUES.Wades and clock - heardAt < Tune.WADES_AFTER then return end
	if clock - (saidAt[cue.Name] or -math.huge) < cue.Gap then return end
	local share, most = spoken(touch, false)
	if cue.Size > most then
		cue = if touch.What == "In" then CUES.PlungeMid else CUES.TearsOutSmall
		if clock - (saidAt[cue.Name] or -math.huge) < cue.Gap then return end
	end
	if cue.Size < 3 and clock - countedAt < 1 and count >= Tune.MANY then return end
	if share <= 0 or not makeRoom(cue, touch.At) then return end
	if clock - countedAt > 1 then
		count, countedAt = 0, clock
	end
	count += 1
	local _, sound = SoundsCore.PlayWorldNamed(GROUP, cue.Name, touch.At, share * cue.Volume)
	if not sound then return end
	spoken(touch, true)
	saidAt[cue.Name], heardAt = clock, clock
	if cue.Size > 0 then
		biggest, biggestAt = cue.Size, clock
	end
	if touch.What == "Out" then toreAt = clock end
	-- Heavier than its first stone was: the great one is heard in the small one's place.
	if before then yield(before) end
	local now = { Cue = cue, Sound = sound, At = touch.At }
	plunge.Voice = now
	table.insert(voices, now)
end

-- Once a frame, after its touches.
function giantSplashes.Step(dt: number, spoken: TSpoken)
	-- The great ones first: a small one of the same frame is lost in them.
	for size = 3, 0, -1 do
		for _, plunge in plunges do
			if not plunge.IsNew then continue end
			local cue = cueOf(plunge.Touch, math.sqrt(plunge.Mass))
			if cue and cue.Size == size then voice(plunge, cue, spoken) end
		end
	end
	clock += dt
	for index = #plunges, 1, -1 do
		plunges[index].IsNew = false
		if clock - plunges[index].Born > Tune.JOINS then table.remove(plunges, index) end
	end
	for index = #voices, 1, -1 do
		if not voices[index].Sound.Parent then table.remove(voices, index) end
	end
end

-- What still rings is let go of over `seconds`: a scene is skipped, he is gone.
function giantSplashes.Fade(seconds: number)
	for _, one in voices do
		if one.Sound.Parent then trexSounds.Fade(one.Sound, seconds) end
	end
	table.clear(voices)
	table.clear(plunges)
end

return giantSplashes
