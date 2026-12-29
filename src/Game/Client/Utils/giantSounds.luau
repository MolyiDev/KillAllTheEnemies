-- The giants of the great pool as they are heard, one line a moment: Sounds.Bosses.<Name>Giant by the moment's own name
-- (Assets/sounds/Review/CoreGiant). BossController's Giant tells which clip begins and what of a move is not in a clip; the
-- clock is his effects' own, the enemies'. The two of the later stages have hands that are in clips of their own: each says its own, beside his
-- body (Hand). A giant with no lines here, and a moment not in the bank, are silent.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local giantCues = require(script.Parent.giantCues)
local trexSounds = require(script.Parent.trexSounds)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local giantSounds = {}

type TCue = giantCues.TCue
type TGiant = giantCues.TGiant

export type TPlaces = { [string]: Vector3 }
-- What a clip is of: his body, or one of his hands.
type TLane = "Body" | "L" | "R"
type TCall = { At: number, Run: () -> (), Lane: TLane? }
type THeld = { Sound: Sound, Cue: TCue, Lane: TLane }

local OUT = 0.3
-- One who comes in late is told all that lies there at once: none of it is heard.
local QUIET = 1
-- A hand told of so long after a cue of its clip: that one is over.
local GONE = 0.12

local giant: TGiant? = nil
local owner = 0
local whereIs: ((name: string) -> Vector3?)? = nil
local clock = 0
local hostedAt = 0
-- What each lane's clip begun last calls its places by.
local places: { [string]: TPlaces } = {}
local owed: { TCall } = {}
local followed: { { Sound: Sound, Where: string, Lane: TLane } } = {}
-- What goes on until the next clip begins.
local held: { THeld } = {}
local playedAt: { [string]: number } = {}
local playing: { [string]: Sound } = {}

local function placeOf(where: string, lane: TLane): Vector3?
	local said = places[lane]
	if said and said[where] then return said[where] end
	-- A hand's own bones are told by its side.
	return if whereIs then whereIs(if lane == "Body" then where else where .. lane) else nil
end

-- Of several in one breath one is heard, from the place nearest to who listens: the lava under his own feet, not under another's.
local function come(name: string, at: Vector3)
	local sound = playing[name]
	local holder = if sound then sound.Parent else nil
	if not holder or not holder:IsA("Attachment") then return end
	local ear = Workspace.CurrentCamera.CFrame.Position
	if (at - ear).Magnitude < (holder.WorldPosition - ear).Magnitude then holder.WorldPosition = at end
end

local function sing(of: TGiant, name: string, at: Vector3?, skipped: number, volume: number?): Sound?
	if not at then return nil end
	local gap = of.Gap[name]
	if gap then
		if clock - (playedAt[name] or -math.huge) < gap then
			come(name, at)
			return nil
		end
		playedAt[name] = clock
	end
	local _, sound = SoundsCore.PlayWorldNamed((of.Lent and of.Lent[name]) or of.Group, name, at, volume)
	if not sound then return nil end
	if skipped > 0 then sound.TimePosition = skipped * sound.PlaybackSpeed end
	if gap then playing[name] = sound end
	-- His death lets go of it with every boss's.
	trexSounds.Ring(owner, sound)
	return sound
end

-- `run` in `seconds`, with how much of a cue's build is gone by then.
local function owe(seconds: number, lane: TLane?, run: () -> ())
	table.insert(owed, { At = clock + seconds, Run = run, Lane = lane })
end

-- What `lane` still holds, but for what goes on into its clip `into`.
local function letGo(lane: TLane, into: string?)
	for index = #held, 1, -1 do
		local one = held[index]
		if one.Lane ~= lane or (into and one.Cue.Into == into) then continue end
		table.remove(held, index)
		if not one.Sound.Parent then continue end
		trexSounds.Fade(one.Sound, one.Cue.Out or OUT)
		local after, of = one.Cue.Then, giant
		if after and of and into and into ~= "HandBreak" then sing(of, after, placeOf(one.Cue.Where, lane), 0) end
	end
end

local function holds(lane: TLane, name: string): boolean
	for _, one in held do
		if one.Lane == lane and one.Cue.Name == name and one.Sound.Parent then return true end
	end
	return false
end

local function dropClip(lane: TLane)
	for index = #owed, 1, -1 do
		if owed[index].Lane == lane then table.remove(owed, index) end
	end
end

local function begin(of: TGiant, cue: TCue, seconds: number, pace: number, lane: TLane)
	local build = of.Build[cue.Name] or 0
	owe(math.max(seconds - build, 0), lane, function()
		local sound = sing(of, cue.Name, placeOf(cue.Where, lane), math.max(build - seconds, 0), cue.Volume)
		if cue.Every then begin(of, cue, cue.Every / pace, pace, lane) end
		if not sound then return end
		if cue.IsFollowed then table.insert(followed, { Sound = sound, Where = cue.Where, Lane = lane }) end
		if not cue.Every and not cue.To and not cue.IsHeld then return end
		table.insert(held, { Sound = sound, Cue = cue, Lane = lane })
		if not cue.To then return end
		owe((cue.To - cue.At) / pace, lane, function()
			letGo(lane)
		end)
	end)
end

-- Whose sounds they are from here on: `name` a giant's (GiantTypes.TKind.Name), `id` his body's, `at` where a bone of his or his pool is.
function giantSounds.Host(name: string, id: number, at: (name: string) -> Vector3?)
	giantSounds.Clear()
	giant, owner, whereIs = giantCues[name], id, at
	hostedAt = clock
end

-- His clip `clip` begins now, `pace` times as fast. `said`: places only this move has.
function giantSounds.Clip(clip: string, pace: number, said: TPlaces?)
	dropClip("Body")
	letGo("Body")
	places.Body = said or {}
	local of = giant
	local cues = if of then of.Clips[clip] else nil
	if not of or not cues then return end
	for _, cue in cues do
		begin(of, cue, cue.At / pace, pace, "Body")
	end
end

-- His hand `side` begins its own clip `clip`, `since` seconds into it (less than 0: it waits so long), on `mark`, its clip's root. What it says
-- before that is not heard any more.
function giantSounds.Hand(side: "L" | "R", clip: string, since: number, mark: Vector3?)
	dropClip(side)
	letGo(side, clip)
	places[side] = if mark then { Mark = mark } else {}
	local of = giant
	local cues = if of and of.Hands then of.Hands[clip] else nil
	if not of or not cues then return end
	for _, cue in cues do
		if cue.At < since - GONE or holds(side, cue.Name) then continue end
		begin(of, cue, cue.At - since, 1, side)
	end
end

-- What hand `side` holds is let go of: its clip goes on without it.
function giantSounds.LetGo(side: "L" | "R")
	letGo(side)
end

-- The clip he is in is broken off: what it had still to say is gone, and what rings is let go. His hands are told of on their own, one broken by
-- the same blow too, unless it is over with him (`isOver`).
function giantSounds.Cut(isOver: boolean?)
	dropClip("Body")
	if isOver then
		dropClip("L")
		dropClip("R")
	end
	table.clear(held)
	trexSounds.FadeOut(owner, OUT)
end

-- `name` at `at`, its beat in `seconds`: what no clip of his has. `isClip`: it goes with the clip he is in. What it gives back takes it off
-- again (Drop).
function giantSounds.At(name: string, at: Vector3, seconds: number, isClip: boolean?): any
	local of = giant
	if not of or clock - hostedAt < QUIET then return nil end
	local build = of.Build[name] or 0
	owe(math.max(seconds - build, 0), if isClip then "Body" else nil, function()
		sing(of, name, at, math.max(build - seconds, 0), if of.Volume then of.Volume[name] else nil)
	end)
	return owed[#owed]
end

function giantSounds.Drop(call: any)
	local index = table.find(owed, call)
	if index then table.remove(owed, index) end
end

-- What `call` was to say later is said now.
function giantSounds.Hasten(call: any)
	if table.find(owed, call) then call.At = clock end
end

-- Once a frame, `dt` of the clock his effects are on.
function giantSounds.Step(dt: number)
	clock += dt
	for index = #owed, 1, -1 do
		local call = owed[index]
		if not call or call.At > clock then continue end
		table.remove(owed, index)
		call.Run()
	end
	for index = #followed, 1, -1 do
		local one = followed[index]
		local holder = one.Sound.Parent
		local at = if holder then placeOf(one.Where, one.Lane) else nil
		if holder and at then
			(holder :: Attachment).WorldPosition = at
			continue
		end
		-- Ended, or what it was on is gone: it stays where it was last.
		table.remove(followed, index)
	end
end

function giantSounds.Clear()
	letGo("Body")
	letGo("L")
	letGo("R")
	table.clear(owed)
	table.clear(followed)
	table.clear(places)
	giant, whereIs = nil, nil
end

return giantSounds
