-- How a giant goes from one clip into the next (BossController's Giant plays them all through this): never a snap. His clips begin and end
-- on his Idle's first frame, so what is told in its own time needs no more than a short blend. What is cut short, or told while he is
-- far off his rest, goes on by a move of its own: a clip made for it (Assets/models/Bosses/*/moves/v6), or the one he is in played on
-- to where it comes home. A blend longer than usual is what is left for the few that have neither.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EnemiesController = require(script.Parent.Parent.EnemiesController)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local GiantTypes = require(script.Parent.GiantTypes)
local Types = require(script.Parent.Types)

type TBoss = Types.TBoss
type TApi = Types.TApi
type TGiant = GiantTypes.TGiant

local GiantClips = {}

local Tune = table.freeze({
	FADE = 0.12,
	-- A clip that goes on into another is left this long before its own end: past that he starts back to his Idle.
	LEAD_CUT = 0.05,
	-- With no move for it, a clip is blended into over a second for each this many studs that he is off his rest, no quicker than
	-- EnemiesController's own (a move broken off, slower), and this long at most.
	BLEND_SPEED = 32,
	BLEND = 0.35,
	BLEND_BROKEN = 0.55,
	BLEND_MOST = 2,
	-- What follows a break in its own frame is told within this.
	SAME_FRAME = 0.1,
	-- The Core's pieces let go of on their way round him: a CoreBare of its own for each so many seconds of the wheel, the first of them
	-- there (they fall another way each time, and lie elsewhere).
	DROPS_FROM = 1.5,
	DROPS_EVERY = 0.4,
	DROPS = 11,
	DROP_LENGTH = 6.6,
	-- Struck by a blow that was on its way, he goes from what he was in to it over this long: thrown at once.
	STRUCK = 0.34,
	-- And that clip runs this much ahead of the blow: two frames go by between the word and the drawn body (measured: three late without it, one with it).
	AHEAD = 0.034,
})

-- What each leads into, and how he lets go of a loop by himself: a clip that lifts him out of it and goes on as the dive he lets go for.
local LEADS: { [string]: string } = table.freeze({ DrinkIn = "Drink", OverloadIn = "Overload" })
local LETS_GO: { [string]: { Clip: string, Into: string } } =
	table.freeze({ Drink = table.freeze({ Clip = "DrinkOut", Into = "Under" }) })

type TThrough = {
	-- For as long as the clip he is in is between these.
	From: number,
	To: number,
	-- Played in the next one's place, its own frames from where it comes home on; nil: he goes on with the one he is in, till `Till`.
	Clip: string?,
	Till: number?,
	Drops: boolean?,
}
-- By the clip he is in, and the one told.
local THROUGH: { [string]: { [string]: { TThrough } } } = {
	-- Told to lock while he lies in pieces: they come up and shut on him before the ring grips. On their way up already, they get there.
	Bare = { Lock = { { From = 0.9, To = 4.7, Clip = "LockUp" }, { From = 4.7, To = 5.9, Till = 5.95 } } },
	CoreCollapse = {
		-- The wheel lets go of them where they are.
		CoreBare = { { From = 1.1, To = 5.5, Drops = true } },
		-- Shut again, they are nearly home: they get there.
		CoreRay = { { From = 4.55, To = 5.8, Till = 5.85 } },
	},
}

type TDeath = { From: number, To: number, Clip: string }
-- Killed with his club up it drops beside him, with it down in the floor ahead he drags it home; and it is his Death from there on.
local CLUB: { TDeath } = { { From = 0.6, To = 1.62, Clip = "DeathHigh" }, { From = 1.62, To = 2.9, Clip = "DeathLow" } }
local HAMMER: { TDeath } =
	{ { From = 0.55, To = 1.5, Clip = "DeathHigh" }, { From = 1.5, To = 2.4, Clip = "DeathLow" } }
local DEATHS: { [string]: { TDeath } } = table.freeze({
	Slam = CLUB,
	SlamL = CLUB,
	SlamR = CLUB,
	Hammer = HAMMER,
	HammerL = HAMMER,
	HammerR = HAMMER,
})

-- Where his bones are at rest, in his frame (his Idle's first frame, on which his clips begin and end; Assets/effects/core/style/moves).
local RESTS: { [string]: { [string]: Vector3 } } = table.freeze({
	Crystal = table.freeze({
		Head = Vector3.new(-0.8, 17.7, 10.4),
		Chest = Vector3.new(-0.1, 11, 1.9),
		HandL = Vector3.new(16, 4.6, 9.4),
		HandR = Vector3.new(-17, 5.8, 8.6),
	}),
	Molten = table.freeze({
		Head = Vector3.new(-0.8, 17.7, 10.4),
		Chest = Vector3.new(-0.1, 11, 1.9),
		HandL = Vector3.new(16, 4.2, 9.4),
		HandR = Vector3.new(-17, 4.8, 8.6),
	}),
	Shattered = table.freeze({
		HeadL = Vector3.new(2.5, 33.8, 6.6),
		HeadR = Vector3.new(-1.7, 34.8, 6.6),
		ChestL = Vector3.new(8.2, 20.6, 5.3),
		ChestR = Vector3.new(-6.6, 21.4, 4.8),
		ShoulderL = Vector3.new(19.2, 27.5, 1.5),
		ShoulderR = Vector3.new(-19.7, 25.7, 0.2),
		CrownL = Vector3.new(7.8, 32.3, -7.5),
	}),
	Core = table.freeze({
		HeadL = Vector3.new(6, 26.8, 2.3),
		HeadR = Vector3.new(-4.8, 27.8, 2),
		ChestL = Vector3.new(19.9, 33.3, 3.2),
		ChestR = Vector3.new(-16.7, 33, 2.1),
		ShoulderL = Vector3.new(19.1, 20.2, -1.5),
		ShoulderR = Vector3.new(-20.4, 19.7, -0.7),
		UpperArmL = Vector3.new(12.2, 11.7, 0.2),
		UpperArmR = Vector3.new(-11.8, 10.5, 0.9),
		CrownL = Vector3.new(6.9, 39.4, -0.7),
		CrownR = Vector3.new(-6.6, 38.5, -0.8),
	}),
})

type TNow = { Id: number, Clip: string, Track: AnimationTrack, Tempo: number }
-- The clip his body is in, and what is still to follow it: one giant stands at a time.
local now: TNow? = nil
local follows: {}? = nil
-- What he was in as his move was broken off, how far, and when (real time).
local broken: { Clip: string, At: number, Tempo: number }? = nil
local brokeAt = 0
-- The blow still on its way to him, and the clip he is in till then.
local struck: { Blow: GiantTypes.TStruck, From: string, Due: number, IsNow: boolean }? = nil
-- He is dying by a clip made for where he was.
local hasOwnDeath = false

local boneOf: (giant: TGiant, name: string) -> CFrame?
local groundOf: (giant: TGiant) -> CFrame

-- Seconds a clip of his takes to come in over what he does now.
local function blendIn(giant: TGiant): number
	local ground = groundOf(giant)
	local far = 0
	for name, rest in RESTS[giant.Kind.Name] or {} do
		local bone = boneOf(giant, name)
		if bone then far = math.max(far, (ground:PointToObjectSpace(bone.Position) - rest).Magnitude) end
	end
	local least = if os.clock() - brokeAt < Tune.SAME_FRAME then Tune.BLEND_BROKEN else Tune.BLEND
	return math.clamp(far / Tune.BLEND_SPEED, least, Tune.BLEND_MOST)
end

-- `clip` is on him, and ends on his Idle's first frame: the Idle, which has gone on under it all along, comes round to that frame just then.
function GiantClips.MeetIdle(id: number, track: AnimationTrack)
	local idle = EnemiesController.GetTrack(id, "Idle")
	if not idle or idle.Length <= 0 or track.Length <= 0 or track.Speed <= 0 then return end
	idle.TimePosition = -(track.Length - track.TimePosition) / track.Speed * idle.Speed % idle.Length
end

-- `clip` from `at` seconds into it, as one that goes on from the pose he is in.
local function goOn(id: number, clip: string, at: number, tempo: number, blend: number?): AnimationTrack?
	local track =
		EnemiesController.PlayClip(id, clip, { Fade = Tune.FADE, Speed = 1 / tempo, Blend = blend or Tune.BLEND })
	if not track then return nil end
	if at > 0 then track.TimePosition = at end
	now = { Id = id, Clip = clip, Track = track, Tempo = tempo }
	GiantClips.MeetIdle(id, track)
	return track
end

-- `clip` begun on him, over what he does now.
function GiantClips.Begin(id: number, giant: TGiant, clip: string, tempo: number): AnimationTrack?
	-- Up out of the lava he starts on its own first frame.
	local fade = if clip == "Up" then 0 else Tune.FADE
	local track = EnemiesController.PlayClip(id, clip, { Fade = fade, Speed = 1 / tempo, Blend = blendIn(giant) })
	-- (The Core has no clip for a turn or a hand sent: he goes on with what he is in.)
	if not track then return nil end
	follows = nil
	now = { Id = id, Clip = clip, Track = track, Tempo = tempo }
	GiantClips.MeetIdle(id, track)
	return track
end

-- `run` once `seconds` of his own time are over, told how late it is, unless he has begun something else by then.
local function after(api: TApi, boss: TBoss, seconds: number, run: (late: number) -> ())
	local due = TimeCore.EnemyClock + seconds
	local mine = follows
	api.Schedule(boss, due, function()
		if follows == mine then run(math.max(TimeCore.EnemyClock - due, 0)) end
	end)
end

local function startLoop(id: number, giant: TGiant, clip: string, tempo: number)
	EnemiesController.PlayClip(id, clip, { Fade = Tune.FADE, Speed = 1 / tempo, IsLooped = true })
	giant.Looped = clip
	now = nil
end

-- The clip he is in, or was in till this frame, and how far.
local function doing(id: number): (string?, number, number)
	local was = broken
	if was and os.clock() - brokeAt < Tune.SAME_FRAME then return was.Clip, was.At, was.Tempo end
	local is = now
	if not is or is.Id ~= id or not is.Track.IsPlaying then return nil, 0, 1 end
	return is.Clip, is.Track.TimePosition, is.Tempo
end

-- `clip` come to by a move of its own; false where there is none for where he is.
local function goThrough(api: TApi, boss: TBoss, clip: string, tempo: number): boolean
	local id = boss.InstanceId
	local from, at, was = doing(id)
	local ways = if from and THROUGH[from] then THROUGH[from][clip] else nil
	if not from or not ways then return false end
	local through: TThrough? = nil
	for _, way in ways do
		if at >= way.From and at < way.To then through = way end
	end
	if not through then return false end

	follows = {}
	local own = through.Clip
	if own then return goOn(id, own, 0, tempo) ~= nil end
	local till, drop = through.Till or 0, nil
	if through.Drops then
		local step = math.clamp(math.ceil((at - Tune.DROPS_FROM) / Tune.DROPS_EVERY), 0, Tune.DROPS - 1)
		till, drop = Tune.DROPS_FROM + step * Tune.DROPS_EVERY, `CoreDrop{step + 1}`
		if not EnemiesController.LoadClip(id, drop) then return false end
	end
	-- (A break has just stopped it.)
	local is = now
	if (not is or is.Clip ~= from or not is.Track.IsPlaying) and not goOn(id, from, at, was) then return false end
	local wait = (till - at) * was
	after(api, boss, wait, function(late: number)
		if not drop then
			goOn(id, clip, (wait + late) / tempo, tempo)
			return
		end
		-- Begun this much after the server's word, it goes as much quicker: they are home as it says.
		goOn(id, drop, late / tempo, tempo * math.max(1 - (wait + late) / tempo / Tune.DROP_LENGTH, 0.8))
	end)
	return true
end

-- `clip` told: played at `tempo` times its own length.
function GiantClips.Play(api: TApi, boss: TBoss, giant: TGiant, clip: string, tempo: number)
	local id = boss.InstanceId
	local blow = struck
	struck = nil
	if blow and blow.IsNow then
		EnemiesController.StopClip(id, blow.From, Tune.FADE)
		if goOn(id, blow.Blow.Clip, Tune.AHEAD / tempo, tempo, Tune.STRUCK) then return end
	elseif blow then
		follows = {}
		after(api, boss, blow.Due - Tune.AHEAD - TimeCore.EnemyClock, function(late: number)
			EnemiesController.StopClip(id, blow.From, Tune.FADE)
			if goOn(id, blow.Blow.Clip, (blow.Blow.In + late) / tempo, tempo, Tune.STRUCK) then return end
			GiantClips.Begin(id, giant, clip, tempo)
		end)
		return
	end
	-- He let go for this one, and is in it already.
	local lets = LETS_GO[giant.Kind.Loop or ""]
	if lets and lets.Into == clip then
		local out = EnemiesController.GetTrack(id, lets.Clip)
		if out and out.IsPlaying then
			EnemiesController.PaceClip(id, lets.Clip, 1 / tempo)
			return
		end
	end
	if clip == giant.Kind.Loop then
		startLoop(id, giant, clip, tempo)
		return
	end
	if goThrough(api, boss, clip, tempo) then return end
	local track = GiantClips.Begin(id, giant, clip, tempo)
	local loop = LEADS[clip]
	if not track or not loop then return end
	EnemiesController.LoadClip(id, loop)
	local letsGo = LETS_GO[loop]
	if letsGo then EnemiesController.LoadClip(id, letsGo.Clip) end
	-- Not loaded yet, the server's word starts it. It comes a moment after his lead-in's end, and by then he had started back to his Idle.
	if track.Length <= 0 then return end
	follows = {}
	after(api, boss, (track.Length - Tune.LEAD_CUT) * tempo, function()
		if track.IsPlaying and not giant.Looped then startLoop(id, giant, loop, tempo) end
	end)
end

-- His move is broken off. Out of a loop nobody broke (nothing follows in this frame) he gets up by a clip of his own; what does follow
-- in it is played over that before a frame of it is seen. With `blow` still on its way to him he goes on with what he is in, slower, till it lands.
function GiantClips.BreakOff(id: number, giant: TGiant, blow: GiantTypes.TStruck?)
	local clip, at, tempo = doing(id)
	broken = if clip then { Clip = clip, At = at, Tempo = tempo } else nil
	brokeAt = os.clock()
	now, follows, struck = nil, nil, nil
	local isIn = giant.Looped or clip
	if blow and isIn and EnemiesController.LoadClip(id, blow.Clip) then
		-- (Past `Till` he is too far into it for a clip that begins before it.)
		local isNow = blow.IsWhole and not giant.Looped and at < blow.Till
		struck = { Blow = blow, From = isIn, Due = TimeCore.EnemyClock + blow.In, IsNow = isNow }
		if isNow then return end
		local left = (blow.Till - at) / blow.In
		-- One that goes round has no end to be kept from.
		if giant.Looped then
			giant.Looped = nil
		elseif left > 0 then
			EnemiesController.PaceClip(id, isIn, math.min(1 / tempo, left))
		end
		return
	end
	local lets = if giant.Looped then LETS_GO[giant.Looped] else nil
	giant.Looped = nil
	EnemiesController.StopMoves(id)
	if lets then EnemiesController.PlayClip(id, lets.Clip, { Fade = Tune.FADE, Blend = Tune.BLEND }) end
end

-- His Death has begun, in this same frame, from whatever he was at.
function GiantClips.SoftenDeath(giant: TGiant)
	follows, struck = nil, nil
	local model = giant.Model
	if model and not hasOwnDeath then EnemiesController.SoftenBlend(model :: any, blendIn(giant)) end
end

-- `find`: the giant a body is, while he lives.
function GiantClips.Bind(
	bone: (giant: TGiant, name: string) -> CFrame?,
	ground: (giant: TGiant) -> CFrame,
	find: (id: number) -> TGiant?
)
	boneOf, groundOf = bone, ground
	EnemiesController.DeathOf = function(id: number): string?
		hasOwnDeath = false
		if not find(id) then return nil end
		local clip, at = doing(id)
		for _, death in (if clip then DEATHS[clip] else nil) or {} do
			if at < death.From or at >= death.To then continue end
			hasOwnDeath = true
			return death.Clip
		end
		return nil
	end
end

return GiantClips
