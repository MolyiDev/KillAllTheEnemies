-- The Flare Gun's flare as it is heard (Sounds.Guns.Flare, Assets/sounds/Review/FlareGun): its flight riding it, the
-- thunk where it stops, its burn riding it until it goes out, the spent case and a dropped flare landing, each leap and
-- ignite of its fire, and one fire loop on the burning body nearest the camera. flareFx stays silent so its previews
-- run with no bank: WeaponController sets these as its hooks. The shot and its cycle are the gun's data (Sound,
-- CycleSound). The hits are pooled, flat as a gun's shot and hits are; what runs while something lasts is a Sound of
-- its own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local flareSounds = {}

flareSounds.Tune = table.freeze({
	VOICES = 3,
	-- A flight is cut with this fade where the flare stops (the Rocket Launcher's flight: 0.05 s).
	CUT_SECONDS = 0.04,
	-- Burns heard at once, the newest: every stuck flare is a loop, and a squad's flares would stack a wall of them.
	BURN_VOICES = 4,
	-- A burn's Volume is written again only past this share of its own.
	BURN_STEP = 0.02,
	-- Fire is many at once (a crowd catching): a leap or an ignite never plays within this of the last (the user's rule
	-- for a cue repeated fast, crossbowSounds' TICK_GAP).
	FIRE_GAP = 0.083,
	-- A fire caught from a body pressed against a burning one plays this much of one passed on (-4 dB).
	CATCH_SCALE = 0.63,
	-- The leap's takes peak this far in: each is played so its peak lands with the ball of flame, or at once when the
	-- leap is shorter (Assets/sounds/Review/FlareGun, Leap).
	LEAP_PEAK = 0.12,
	-- The flames loop comes in and goes over these (seconds from nothing to full and back).
	FLAMES_IN = 0.12,
	FLAMES_OUT = 0.25,
})
local Tune = flareSounds.Tune

local SOUND_GROUP = "Guns.Flare"
local CUT = TweenInfo.new(Tune.CUT_SECONDS, Enum.EasingStyle.Sine)

-- A stuck flare's burn: its Sound, its own Volume, and the Volume last written.
type TBurn = { Sound: Sound, Base: number, Written: number }
type TLeap = { At: number, To: Vector3, Scale: number }

-- Pooled voices by bag, made on first play; an empty answer is asked again.
local pools: { [string]: { SoundsCore.TSoundPool } } = {}
local flights: { [BasePart]: Sound } = {}
local burns: { [BasePart]: TBurn } = {}
-- The burns in the order they started, oldest first.
local burnOrder: { BasePart } = {}
local pendingLeaps: { TLeap } = {}
local lastLeapAt = -math.huge
local lastIgniteAt = -math.huge
-- The flames loop: its Sound on an Attachment moved to the nearest burning body, its own Volume and where it is
-- between nothing and that (0 to 1).
local flames: Sound? = nil
local flamesAt: Attachment? = nil
local flamesBase = 0
local flamesLevel = 0
local flamesWritten = 0
local isFlamesPlaying = false
local lastStepAt = os.clock()

local function poolsOf(bag: string): { SoundsCore.TSoundPool }
	local found = pools[bag]
	if found then return found end
	local made = SoundsCore.CreateVariantPools(SOUND_GROUP, bag, Tune.VOICES)
	if #made > 0 then pools[bag] = made end
	return made
end

local function fadeOut(sound: Sound)
	if not sound.Parent then return end
	local tween = TweenService:Create(sound, CUT, { Volume = 0 })
	tween.Completed:Once(function()
		sound:Destroy()
	end)
	tween:Play()
end

local function stopBurn(part: BasePart)
	local burn = burns[part]
	if not burn then return end
	burns[part] = nil
	burn.Sound:Destroy()
	local index = table.find(burnOrder, part)
	if index then table.remove(burnOrder, index) end
end

-- A flare leaves the muzzle: its flight rides its part until it stops.
function flareSounds.Launch(part: BasePart)
	local source = SoundsCore.FindRandom(SOUND_GROUP, "Flight")
	if not source then return end
	flights[part] = SoundsCore.PlaySoundOnPart(source, part)
end

-- It stops at `at` (in a body, the floor or a wall): the flight is cut, the thunk plays, and its burn starts on its
-- part.
function flareSounds.Land(part: BasePart, at: Vector3)
	local flight = flights[part]
	if flight then
		flights[part] = nil
		fadeOut(flight)
	end
	SoundsCore.PlayPooledRandom(poolsOf("Thunk"), at)

	local source = SoundsCore.FindRandom(SOUND_GROUP, "Burn")
	if not source then return end
	local base = source.Volume
	burns[part] = { Sound = SoundsCore.PlaySoundOnPart(source, part), Base = base, Written = base }
	burnOrder[#burnOrder + 1] = part
	if #burnOrder > Tune.BURN_VOICES then stopBurn(burnOrder[1]) end
end

-- Its fire's level this frame while it dies down (flareFx's `lit`): the burn falls as its square, which reaches nothing
-- with no step (a straight fade was heard as a snap at its end).
function flareSounds.Lit(part: BasePart, lit: number)
	local burn = burns[part]
	if not burn then return end
	local volume = burn.Base * lit * lit
	if math.abs(volume - burn.Written) < burn.Base * Tune.BURN_STEP and volume > 0 then return end
	burn.Written = volume
	burn.Sound.Volume = volume
end

-- Burnt out at `at`.
function flareSounds.Out(at: Vector3)
	SoundsCore.PlayPooledRandom(poolsOf("Out"), at)
end

-- The flare's part let go (out, spent, a new run, or the oldest dropped for a new one): whatever rides it stops.
function flareSounds.Release(part: BasePart)
	local flight = flights[part]
	if flight then
		flights[part] = nil
		flight:Destroy()
	end
	stopBurn(part)
end

-- A burning flare fallen out of its dead body, on the floor at `at`.
function flareSounds.Rest(at: Vector3)
	SoundsCore.PlayPooledRandom(poolsOf("Drop"), at)
end

-- A spent case on the floor at `at`.
function flareSounds.CaseLand(at: Vector3)
	SoundsCore.PlayPooledRandom(poolsOf("Case"), at)
end

-- A ball of flame leaving for `to`, there in `seconds`: its whoosh lands with it.
function flareSounds.Leap(to: Vector3, seconds: number, isCatch: boolean)
	local now = os.clock()
	if now - lastLeapAt < Tune.FIRE_GAP then return end
	lastLeapAt = now
	pendingLeaps[#pendingLeaps + 1] = {
		At = now + math.max(0, seconds - Tune.LEAP_PEAK),
		To = to,
		Scale = if isCatch then Tune.CATCH_SCALE else 1,
	}
end

-- A body set alight at `at`: by a fire caught from a body pressed against it (`isCatch`), or passed on to it.
function flareSounds.Ignite(at: Vector3, isCatch: boolean)
	local now = os.clock()
	if now - lastIgniteAt < Tune.FIRE_GAP then return end
	lastIgniteAt = now
	SoundsCore.PlayPooledRandom(poolsOf("Ignite"), at, nil, if isCatch then Tune.CATCH_SCALE else nil)
end

-- The flames loop, made on the first burning body (nil while its bag is not in the place).
local function flamesSound(): Sound?
	if flames then return flames end
	local source = SoundsCore.FindRandom(SOUND_GROUP, "Flames")
	if not source then return nil end
	local attachment = Instance.new("Attachment")
	attachment.Name = "FlareFlames"
	attachment.Parent = Workspace.Terrain
	local sound = source:Clone()
	flamesBase = source.Volume
	sound.Volume = 0
	sound.Parent = attachment
	flames, flamesAt = sound, attachment
	return sound
end

-- Each frame (flareFx's Step): the leaps due, and the flames loop on the burning body nearest the camera (`nearest`),
-- coming in while one burns and going when none does.
function flareSounds.Step(now: number, nearest: Vector3?)
	local dt = math.min(now - lastStepAt, 0.1)
	lastStepAt = now
	for index = #pendingLeaps, 1, -1 do
		local leap = pendingLeaps[index]
		if now < leap.At then continue end
		SoundsCore.PlayPooledRandom(poolsOf("Leap"), leap.To, nil, leap.Scale)
		pendingLeaps[index] = pendingLeaps[#pendingLeaps]
		pendingLeaps[#pendingLeaps] = nil
	end

	if not nearest and flamesLevel <= 0 then return end
	local sound = flamesSound()
	if not sound then return end
	local attachment = flamesAt :: Attachment
	if nearest then
		attachment.WorldPosition = nearest
		if not isFlamesPlaying then
			isFlamesPlaying = true
			sound:Play()
		end
		flamesLevel = math.min(1, flamesLevel + dt / Tune.FLAMES_IN)
	else
		flamesLevel = math.max(0, flamesLevel - dt / Tune.FLAMES_OUT)
	end
	local volume = flamesBase * flamesLevel
	if volume ~= flamesWritten then
		flamesWritten = volume
		sound.Volume = volume
	end
	if flamesLevel <= 0 then
		isFlamesPlaying = false
		sound:Stop()
	end
end

return flareSounds
