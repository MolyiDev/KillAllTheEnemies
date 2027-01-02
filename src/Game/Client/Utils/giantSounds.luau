-- The giants of the great pool as they are heard, one line a moment: Sounds.Bosses.<Name>Giant by the moment's own name
-- (Assets/sounds/Review/CoreGiant). BossController's Giant tells which clip begins and what of a move is not in a clip; the
-- clock is his effects' own, the enemies'. The two of the later stages have hands that are in clips of their own: each says its own, beside his
-- body (Hand). A giant with no lines here, and a moment not in the bank, are silent.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local giantCues = require(script.Parent.giantCues)
local giantSplashes = require(script.Parent.giantSplashes)
local trexSounds = require(script.Parent.trexSounds)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local giantSounds = {}

type TCue = giantCues.TCue
type TGiant = giantCues.TGiant

export type TPlaces = { [string]: Vector3 }
-- What a clip is of: his body, or one of his hands; Call: what he calls up beside his clips (the floods).
type TLane = "Body" | "L" | "R" | "Call"
type TCall = { At: number, Run: () -> (), Lane: TLane? }
-- A cue of his that tells of the lava too, by its beat: where, or his place by name in its lane.
type TTeller = {
	Tells: giantCues.TTells,
	Beat: number,
	At: Vector3?,
	Where: string,
	Lane: TLane?,
	-- One touch was heard beside it.
	IsSaid: boolean?,
}
type THeld = { Sound: Sound, Cue: TCue, Lane: TLane }

local OUT = 0.3
-- One who comes in late is told all that lies there at once: none of it is heard.
local QUIET = 1
local FLAT = Vector3.new(1, 0, 1)
-- A hand told of so long after a cue of its clip: that one is over.
local GONE = 0.12
-- A touch of the lava this long before the beat that tells of it is that beat's.
local AHEAD = 0.25
-- One too many of a cue: the oldest goes over this long.
local YIELDS = 0.12
-- With so many takes they are dealt (play), with fewer rolled.
local DECK = 3
-- Two of one within so long are one: both his hands struck by one blow.
local MERGES = 0.035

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
-- Those of a cue there may be only so many of at once (AtOnce), the oldest first.
local crowds: { [string]: { Sound } } = {}
local tellers: { TTeller } = {}
-- The takes of each bag, the one that has rested longest first.
local decks: { [string]: { Sound } } = {}
local dealtAt: { [string]: number } = {}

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

-- Room for one more of `name`, of which only so many sound at once.
local function crowd(name: string, most: number): { Sound }
	local list = crowds[name]
	if not list then
		list = {}
		crowds[name] = list
	end
	for index = #list, 1, -1 do
		if not list[index].Parent then table.remove(list, index) end
	end
	if #list >= most then trexSounds.Fade(table.remove(list, 1) :: Sound, YIELDS) end
	return list
end

-- Whether `at` is in the picture.
local function isSeen(at: Vector3): boolean
	local camera = Workspace.CurrentCamera
	local there = camera.CFrame:PointToObjectSpace(at)
	if there.Z >= 0 then return false end
	local high = -there.Z * math.tan(math.rad(camera.FieldOfView) / 2)
	local view = camera.ViewportSize
	return math.abs(there.Y) < high and math.abs(there.X) < high * view.X / math.max(view.Y, 1)
end

-- `name` at `at`, of a bag of three takes or more one of the half that has rested longest: what he does again within seconds is not heard twice.
local function play(group: string, name: string, at: Vector3, volume: number?): Sound?
	local path = `{group}.{name}`
	local deck = decks[path]
	if not deck then
		local takes = SoundsCore.FindTakes(group, name)
		if not takes or #takes < DECK then
			local _, sound = SoundsCore.PlayWorldNamed(group, name, at, volume)
			return sound
		end
		deck = table.clone(takes)
		decks[path] = deck
	end
	if clock - (dealtAt[path] or -math.huge) < MERGES then return nil end
	dealtAt[path] = clock
	local take = table.remove(deck, math.random(math.ceil(#deck / 2))) :: Sound
	table.insert(deck, take)
	return SoundsCore.PlayWorldSound(take, at, volume)
end

local function sing(of: TGiant, name: string, at: Vector3?, skipped: number, volume: number?, lane: TLane?): Sound?
	if not at then return nil end
	local gap = of.Gap[name]
	if gap then
		if clock - (playedAt[name] or -math.huge) < gap then
			come(name, at)
			return nil
		end
		playedAt[name] = clock
	end
	local take = name
	if of.Sided and of.Sided[name] and (lane == "L" or lane == "R") then
		take = name .. (if lane == "R" then "R" else "L")
	end
	local sound = play((of.Lent and of.Lent[name]) or of.Group, take, at, volume)
	if not sound then return nil end
	local most = if of.AtOnce then of.AtOnce[name] else nil
	if most then table.insert(crowd(name, most), sound) end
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

-- `one` is let go of, as clip `into` begins if one does.
local function drop(one: THeld, into: string?)
	local of, cue, lane = giant, one.Cue, one.Lane
	if not one.Sound.Parent then return end
	trexSounds.Fade(one.Sound, cue.Out or OUT)
	if not of then return end
	if cue.Dies then sing(of, cue.Dies, placeOf(cue.Where, lane), 0, nil, lane) end
	if cue.Then and into and into ~= "HandBreak" then sing(of, cue.Then, placeOf(cue.Where, lane), 0, nil, lane) end
end

-- What `lane` still holds, but for what goes on into its clip `into`.
local function letGo(lane: TLane, into: string?)
	for index = #held, 1, -1 do
		local one = held[index]
		if one.Lane ~= lane or (into and one.Cue.Into and table.find(one.Cue.Into, into)) then continue end
		table.remove(held, index)
		drop(one, into)
	end
end

-- The one named `name` alone, over `out` seconds.
local function stop(lane: TLane, name: string, out: number?)
	for index = #held, 1, -1 do
		local one = held[index]
		if one.Lane ~= lane or one.Cue.Name ~= name then continue end
		table.remove(held, index)
		if one.Sound.Parent then trexSounds.Fade(one.Sound, out or OUT) end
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
	-- What it had still to tell of; what is on its way goes on being told.
	for index = #tellers, 1, -1 do
		if tellers[index].Lane == lane and tellers[index].Beat > clock then table.remove(tellers, index) end
	end
end

-- How much of the lava is heard at `touch` beside his own cues, and how big at most: nothing where one of them tells of that very thing. `isHeard`: it
-- was heard now.
local function spoken(touch: giantSplashes.TTouch, isHeard: boolean): (number, number)
	local share, most = 1, 3
	for _, teller in tellers do
		local tells = teller.Tells
		if clock < teller.Beat - (tells.Before or AHEAD) or clock > teller.Beat + tells.Seconds then continue end
		if tells.What and tells.What ~= touch.What then continue end
		local where = teller.At or placeOf(teller.Where, teller.Lane or "Body")
		if not where or ((where - touch.At) * FLAT).Magnitude > tells.Reach + touch.Reach then continue end
		if isHeard then
			teller.IsSaid = true
			continue
		end
		share = math.min(share, if tells.IsOnce and teller.IsSaid then 0 else tells.Leaves or 0)
		most = math.min(most, tells.Most or 3)
	end
	return share, most
end

local function begin(of: TGiant, cue: TCue, seconds: number, pace: number, lane: TLane)
	if cue.Stops then
		owe(seconds, lane, function()
			stop(lane, cue.Name, cue.Out)
		end)
		return
	end
	local build = of.Build[cue.Name] or 0
	local tells = of.Tells[cue.Name]
	if tells then
		table.insert(tellers, { Tells = tells, Beat = clock + seconds, At = nil, Where = cue.Where, Lane = lane })
	end
	owe(math.max(seconds - build, 0), lane, function()
		local at = placeOf(cue.Where, lane)
		if cue.IsSeen and at and not isSeen(at) then return end
		local from = if cue.Loop then math.random() * cue.Loop else cue.From or 0
		local sound = sing(of, cue.Name, at, math.max(build - seconds, 0) + from, cue.Volume, lane)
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
	letGo("Body", clip)
	places.Body = said or {}
	local of = giant
	for _, dry in (of and of.Dry and of.Dry[clip]) or {} do
		table.insert(tellers, {
			Tells = { Seconds = (dry[2] - dry[1]) / pace, Reach = math.huge, Before = 0 },
			Beat = clock + dry[1] / pace,
			At = Vector3.zero,
			Where = "",
			Lane = "Body",
		})
	end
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
	dropClip("Call")
	if isOver then
		dropClip("L")
		dropClip("R")
		giantSplashes.Fade(OUT)
	end
	local of = giant
	local dies: { THeld } = {}
	for _, one in held do
		if one.Cue.Dies and one.Sound.Parent then table.insert(dies, one) end
	end
	table.clear(held)
	trexSounds.FadeOut(owner, OUT)
	if isOver or not of then return end
	for _, one in dies do
		sing(of, one.Cue.Dies :: string, placeOf(one.Cue.Where, one.Lane), 0, nil, one.Lane)
	end
end

local function plan(name: string, at: Vector3, seconds: number, lane: TLane?): any
	local of = giant
	if not of or clock - hostedAt < QUIET then return nil end
	local build = of.Build[name] or 0
	local tells = of.Tells[name]
	if tells then
		table.insert(tellers, { Tells = tells, Beat = clock + seconds, At = at, Where = name, Lane = lane })
	end
	owe(math.max(seconds - build, 0), lane, function()
		sing(of, name, at, math.max(build - seconds, 0), if of.Volume then of.Volume[name] else nil)
	end)
	return owed[#owed]
end

-- `name` at `at`, its beat in `seconds`: what no clip of his has. `isClip`: it goes with the clip he is in. What it gives back takes it off
-- again (Drop).
function giantSounds.At(name: string, at: Vector3, seconds: number, isClip: boolean?): any
	return plan(name, at, seconds, if isClip then "Body" else nil)
end

-- As At, for what he calls up himself beside whatever clip he is in: his next clip leaves it, a move broken off takes it back.
function giantSounds.Call(name: string, at: Vector3, seconds: number): any
	return plan(name, at, seconds, "Call")
end

-- The lava has answered to a stone of his (lavaTouch): heard as big as it was, unless one of his own cues tells of it (giantCues' TELLS).
function giantSounds.Lava(touch: giantSplashes.TTouch)
	if giant and clock - hostedAt >= QUIET then giantSplashes.Touch(touch) end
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
	giantSplashes.Step(dt, spoken)
	for index = #tellers, 1, -1 do
		if clock > tellers[index].Beat + tellers[index].Tells.Seconds then table.remove(tellers, index) end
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
	giant = nil
	letGo("Body")
	letGo("L")
	letGo("R")
	giantSplashes.Fade(OUT)
	table.clear(owed)
	table.clear(tellers)
	table.clear(followed)
	table.clear(places)
	giant, whereIs = nil, nil
end

return giantSounds
