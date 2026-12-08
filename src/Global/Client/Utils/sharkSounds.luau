-- The Shark Launcher as it is heard (Sounds.Guns.Shark, Assets/sounds/Review/SharkLauncher): SharkController plays these
-- on sharkFx's beats, and sharkFx stays silent so its previews run with no bank. The launches, the bites on its way and
-- the reload are pooled, flat as a gun's shot and its hits are; a dive is heard from where it goes in; the flight's loop
-- and the giant's snarl ride each shark; a normal shark has no voice. A dive and a bite follow how big the shark has
-- grown (SharkCore.Power), as the review played them (make_round1's POWER tables).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local sharkSounds = {}

sharkSounds.Tune = table.freeze({
	VOICES = 3,
	-- A row of bodies is bitten in 33 ms: a bite never plays within this of the last (the user's rule for a cue repeated
	-- fast, crossbowSounds' TICK_GAP).
	MANY_GAP = 0.083,
	-- A bite's power (SharkCore.Power: point-blank, even, full grown) and what each does to a dive and a bite: dB on its
	-- Volume and a factor on its PlaybackSpeed, read between the three; and the share of the depth layer under a dive.
	POWER = { 0.6, 1.0, 1.3 },
	DIVE_DB = { -4, 0, 2 },
	DIVE_SPEED = { 1.06, 1, 0.94 },
	PASS_DB = { -2, 0, 1 },
	PASS_SPEED = { 1.03, 1, 0.97 },
	DEPTH_SHARE = { 0, 0, 1 },
	-- The giant is the same shark grown: its flight loop played this fast and this much louder, and the dive's depth
	-- layer under its own dive this much louder (its dive's level over the shark's).
	GIANT_SPEED = 0.8,
	GIANT_FLY_DB = 3,
	GIANT_DEPTH_DB = 3.5,
	-- The flight's loop fades in over FLY_IN from the launch and out over FLY_OUT at the dive.
	FLY_IN = 0.05,
	FLY_OUT = 0.04,
	-- What rides a shark is let go this long after its dive at the latest (a snarl that never loaded never ends).
	RING_MAX = 3,
})
local Tune = sharkSounds.Tune

local SOUND_GROUP = "Guns.Shark"

type TFlight = {
	Holder: Attachment,
	GetAt: () -> Vector3?,
	Loop: Sound?,
	-- Its full Volume, and the Volume last written (a property read each frame costs an engine call).
	LoopVolume: number,
	LoopWritten: number,
	Voice: Sound?,
	StartedAt: number,
	EndedAt: number?,
}

-- Pooled voices by bag, made on first play; an empty answer is asked again.
local pools: { [string]: { SoundsCore.TSoundPool } } = {}
-- Each shark in flight (its key from SharkController) and what rides it.
local flights: { [any]: TFlight } = {}
local lastPassAt = -math.huge

local function poolsOf(bag: string): { SoundsCore.TSoundPool }
	local found = pools[bag]
	if found then return found end
	local made = SoundsCore.CreateVariantPools(SOUND_GROUP, bag, Tune.VOICES)
	if #made > 0 then pools[bag] = made end
	return made
end

local function gain(db: number): number
	return 10 ^ (db / 20)
end

-- `values` read at `power` between Tune.POWER's three, held past either end.
local function byPower(values: { number }, power: number): number
	local points = Tune.POWER
	if power <= points[1] then return values[1] end
	if power >= points[3] then return values[3] end
	local i = if power < points[2] then 1 else 2
	local share = (power - points[i]) / (points[i + 1] - points[i])
	return values[i] + (values[i + 1] - values[i]) * share
end

-- A clone of `source` playing under `holder` (it rides whatever moves the holder), gone when it ends.
local function ride(source: Sound, holder: Attachment): Sound
	local sound = source:Clone()
	sound.Parent = holder
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
	return sound
end

-- The ram punching the shark out over the ramp, at the muzzle.
function sharkSounds.Launch(at: Vector3, isGiant: boolean)
	SoundsCore.PlayPooledRandom(poolsOf(if isGiant then "GiantLaunch" else "Launch"), at)
end

-- Its flight: the loop from a random point of it, and the giant's snarl, riding `getAt` (nil once it is gone) until
-- FlyEnd with the same key.
function sharkSounds.Fly(key: any, getAt: () -> Vector3?, isGiant: boolean)
	local at = getAt()
	if not at or flights[key] then return end
	local holder = Instance.new("Attachment")
	holder.Name = "SharkSound"
	holder.Parent = Workspace.Terrain
	holder.WorldPosition = at

	local flight: TFlight = {
		Holder = holder,
		GetAt = getAt,
		LoopVolume = 0,
		LoopWritten = 0,
		StartedAt = os.clock(),
	}
	local source = SoundsCore.FindRandom(SOUND_GROUP, "Fly")
	if source then
		local loop = source:Clone()
		loop.Looped = true
		loop.Volume = 0
		loop.PlaybackSpeed = source.PlaybackSpeed * (if isGiant then Tune.GIANT_SPEED else 1)
		loop.Parent = holder
		if loop.TimeLength > 0 then loop.TimePosition = math.random() * loop.TimeLength end
		loop:Play()
		flight.Loop = loop
		flight.LoopVolume = source.Volume * (if isGiant then gain(Tune.GIANT_FLY_DB) else 1)
	end
	local voice = if isGiant then SoundsCore.FindRandom(SOUND_GROUP, "GiantSnarl") else nil
	if voice then flight.Voice = ride(voice, holder) end
	flights[key] = flight
end

-- It dove in (or was dropped): its loop fades out; the giant's snarl rings on where it went in.
function sharkSounds.FlyEnd(key: any)
	local flight = flights[key]
	if flight and not flight.EndedAt then flight.EndedAt = os.clock() end
end

-- It biting a body it flies through, as big as it has grown.
function sharkSounds.Pass(at: Vector3, _isGiant: boolean, power: number)
	local now = os.clock()
	if now - lastPassAt < Tune.MANY_GAP then return end
	lastPassAt = now
	SoundsCore.PlayPooledRandom(
		poolsOf("Pass"),
		at,
		byPower(Tune.PASS_SPEED, power),
		gain(byPower(Tune.PASS_DB, power))
	)
end

-- It diving nose first into the ground: louder and lower the bigger it has grown, and past a power of 1 the depth
-- layer swelling in under it.
function sharkSounds.Dive(at: Vector3, isGiant: boolean, power: number)
	local source = SoundsCore.FindRandom(SOUND_GROUP, if isGiant then "GiantDive" else "Dive")
	if source then
		local sound = SoundsCore.PlayWorldSound(source, at, gain(byPower(Tune.DIVE_DB, power)))
		sound.PlaybackSpeed = source.PlaybackSpeed * byPower(Tune.DIVE_SPEED, power)
	end

	local share = byPower(Tune.DEPTH_SHARE, power)
	if share <= 0 then return end
	local depth = SoundsCore.FindRandom(SOUND_GROUP, "DiveDepth")
	if not depth then return end
	local layer = SoundsCore.PlayWorldSound(depth, at, share * (if isGiant then gain(Tune.GIANT_DEPTH_DB) else 1))
	if isGiant then layer.PlaybackSpeed = depth.PlaybackSpeed * Tune.GIANT_SPEED end
end

-- The launcher's next shark coming up out of its water, at the holder's gun.
function sharkSounds.Reload(at: Vector3)
	SoundsCore.PlayPooledRandom(poolsOf("Reload"), at)
end

-- Each frame: what rides each shark follows it, its loop fades, and a flight with nothing left playing goes.
function sharkSounds.Step(now: number)
	for key, flight in flights do
		local at = flight.GetAt()
		if at then
			flight.Holder.WorldPosition = at
		elseif not flight.EndedAt then
			flight.EndedAt = now
		end

		local loop = flight.Loop
		if loop then
			local endedAt = flight.EndedAt
			local share = if endedAt
				then 1 - (now - endedAt) / Tune.FLY_OUT
				else math.min((now - flight.StartedAt) / Tune.FLY_IN, 1)
			if endedAt and share <= 0 then
				loop:Destroy()
				flight.Loop = nil
			else
				local volume = flight.LoopVolume * math.max(share, 0)
				if volume ~= flight.LoopWritten then
					flight.LoopWritten = volume
					loop.Volume = volume
				end
			end
		end

		local voice = flight.Voice
		if voice and not voice.Parent then flight.Voice = nil end
		local isOver = flight.EndedAt ~= nil and now - flight.EndedAt > Tune.RING_MAX
		if (flight.Loop or flight.Voice) and not isOver then continue end
		flight.Holder:Destroy()
		flights[key] = nil
	end
end

return sharkSounds
