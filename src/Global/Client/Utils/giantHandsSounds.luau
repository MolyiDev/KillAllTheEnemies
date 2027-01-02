-- The Giant Hands as they are heard (Sounds.Guns.GiantHands, Assets/sounds/Review/GiantHands): GiantHandsController hangs
-- Beat on giantHandsFx.OnBeat and calls Held each frame, so giantHandsFx stays silent and its films run with no bank.
-- Everything is pooled, flat as a gun's shot and hits are: no Sound is made while it fires. A cue the bank has not got
-- yet is silent.
--
-- What a hand does second (falls, shuts, claps) is heard coming: its file starts on "Open", and its blow is as far in as
-- giantHandsPose.Beats has Open before it (Slam 0.14 s, Grab 0.12, Clap 0.24). Those move together or not at all.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local GiantHandsCore = require(ReplicatedStorage.GlobalShared.Core.GiantHandsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local ESoundGroups = require(ReplicatedStorage.Types.Enums.Sounds.ESoundGroups)

local giantHandsSounds = {}

local Tune = table.freeze({
	-- Of each take: the longest (the clap) rings 1.5 s, and comes every five seconds.
	VOICES = 2,
	-- The holder's own hands are heard from this share of the way to them: a pooled cue fades with distance, and the blow
	-- they aimed across the map is still theirs.
	OWN_NEAR = 0.45,
	-- A squadmate's, on Crowd beside that bus's own duck; one of a kind never within the gap of the last, four holders or not.
	OTHERS_DB = -6,
	OTHERS_GAP = 0.09,
	-- The heart beats every BEAT_SLOW seconds empty and BEAT_QUICK full, and its thump and hum come up with the charge.
	BEAT_SLOW = 1.15,
	BEAT_QUICK = 0.55,
	BEAT_DB = -4,
	HUM_DB = -4,
	HUM_IN = 0.4,
	-- The charge is full with a shot's press; it is heard once that shot's palm has landed: its catch is 0.21 s in, as the
	-- heart is drawn flaring (giantHandsMotion's FILLS_AT).
	FULL_AFTER = 0.52,
	FADE = TweenInfo.new(0.15, Enum.EasingStyle.Sine),
})

local SOUND_GROUP = "Guns.GiantHands"
-- The second move's cue, by the shot's kind, and the beat it lands on.
local BLOWS: { [GiantHandsCore.TKind]: string } = table.freeze({ Slam = "Fall", Grab = "Shut", Clap = "Meet" }) :: any

type TPools = { SoundsCore.TSoundPool }
-- A heart in a hand: how far it is into this beat (0 to 1), whether and for how long it is full (nil: heard, or not), and
-- when it was last asked about.
type THeart = { Beat: number, IsFull: boolean, FullFor: number?, At: number }

-- Pooled voices by bag, the holder's own and the squad's; an empty answer is asked again.
local ownPools: { [string]: TPools } = {}
local othersPools: { [string]: TPools } = {}
local othersAt: { [string]: number } = {}
local opened: { [GiantHandsCore.TPlan]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local hearts: { [Model]: THeart } = {}

-- The own heart's hum: one Sound for good, its bank Volume, what was last written, and its fade in or out.
local hum: Sound? = nil
local humVolume = 0
local humWritten = -1
local humLevel = 0
local humFade: Tween? = nil
local humHolder: Model? = nil

local function gain(decibels: number): number
	return 10 ^ (decibels / 20)
end

local OTHERS_VOLUME = gain(Tune.OTHERS_DB)

local function poolsOf(from: { [string]: TPools }, bag: string, bus: string?): TPools
	local found = from[bag]
	if found then return found end
	local made = SoundsCore.CreateVariantPools(SOUND_GROUP, bag, Tune.VOICES, bus)
	if #made > 0 then from[bag] = made end
	return made
end

local function playOwn(bag: string, at: Vector3, volume: number?)
	local eye = Workspace.CurrentCamera.CFrame.Position
	SoundsCore.PlayPooledRandom(poolsOf(ownPools, bag), eye:Lerp(at, Tune.OWN_NEAR), nil, volume)
end

local function playOthers(bag: string, at: Vector3)
	local now = os.clock()
	if now - (othersAt[bag] or -math.huge) < Tune.OTHERS_GAP then return end
	othersAt[bag] = now
	SoundsCore.PlayPooledRandom(poolsOf(othersPools, bag, ESoundGroups.Crowd), at, nil, OTHERS_VOLUME)
end

-- The cue of a plan's beat (giantHandsFx.OnBeat), nil where it has none or has been heard.
local function cueOf(plan: GiantHandsCore.TPlan, beat: string): string?
	if beat == "Crack" or beat == "Sink" then return beat end
	if beat == "Rise" then return if plan.Kind == "Clap" then "ClapRise" else "Rise" end
	local blow = BLOWS[plan.Kind]
	if beat ~= "Open" and beat ~= blow or opened[plan] then return nil end
	opened[plan] = true
	return blow
end

-- Beat `beat` of `plan` at `at`. A Clap is heard from between its two hands, so the two of them are one sound.
function giantHandsSounds.Beat(plan: GiantHandsCore.TPlan, beat: string, at: Vector3, isOwn: boolean)
	local cue = cueOf(plan, beat)
	if not cue then return end
	local hands = plan.Hands
	local from = if hands[2] then hands[1].At:Lerp(hands[2].At, 0.5) else at
	if isOwn then
		playOwn(cue, from)
	else
		playOthers(cue, from)
	end
end

local function setHum(holder: Model, charge: number, dt: number)
	local sound = hum
	if not sound then
		local source = SoundsCore.FindNamed(SOUND_GROUP, "Heart")
		if not source then return end
		sound = source:Clone()
		sound.Name = "GiantHandsHeart"
		sound.Looped = true
		sound.Volume = 0
		sound.Parent = SoundService
		hum, humVolume = sound, source.Volume
	end
	if humHolder ~= holder then
		if humFade then humFade:Cancel() end
		humFade, humHolder, humLevel, humWritten = nil, holder, 0, 0
		sound.Volume = 0
		sound:Play()
	end

	humLevel = math.min(humLevel + dt / Tune.HUM_IN, 1)
	local volume = humVolume * humLevel * gain(Tune.HUM_DB * (1 - charge))
	if math.abs(volume - humWritten) < 0.001 then return end
	humWritten = volume
	sound.Volume = volume
end

local function stopHum(holder: Model)
	local sound = hum
	if not sound or humHolder ~= holder then return end
	humHolder = nil
	local fade = TweenService:Create(sound, Tune.FADE, { Volume = 0 })
	humFade = fade
	fade.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed then sound:Stop() end
	end)
	fade:Play()
end

-- Each frame `shooter` has a heart: how far it is into its beat, 0 (the thump) to 1, for whoever draws it.
-- Only one's own is heard (flat: it is at one's own hand); `isFresh` is the first frame after it was really taken out,
-- and left out when it was there already, so nothing sounds on load. `charge` is as it is drawn; `isFull` is whether the
-- last shot filled it, from its press on.
function giantHandsSounds.Held(shooter: Model, charge: number, isFresh: boolean, isFull: boolean): number
	local now = os.clock()
	local heart = hearts[shooter]
	if not heart then
		heart = { Beat = 0.5, IsFull = isFull, FullFor = nil, At = now }
		hearts[shooter] = heart
	end
	local dt = math.clamp(now - heart.At, 0, 0.1)
	heart.At = now

	local beat = heart.Beat + dt / (Tune.BEAT_SLOW + (Tune.BEAT_QUICK - Tune.BEAT_SLOW) * charge)
	local isThump = beat >= 1
	heart.Beat = beat % 1
	if isFull and not heart.IsFull then heart.FullFor = 0 end
	if not isFull then heart.FullFor = nil end
	heart.IsFull = isFull

	if shooter ~= Players.LocalPlayer.Character then return heart.Beat end
	local eye = Workspace.CurrentCamera.CFrame.Position
	setHum(shooter, charge, dt)
	if isFresh then playOwn("Equip", eye) end
	if isThump then playOwn("Beat", eye, gain(Tune.BEAT_DB * (1 - charge))) end
	local fullFor = heart.FullFor
	if fullFor then
		fullFor += dt
		heart.FullFor = if fullFor < Tune.FULL_AFTER then fullFor else nil
		if fullFor >= Tune.FULL_AFTER then playOwn("Full", eye) end
	end
	return heart.Beat
end

-- Put away, dropped or gone with its holder.
function giantHandsSounds.Drop(shooter: Model)
	hearts[shooter] = nil
	stopHum(shooter)
end

return giantHandsSounds
