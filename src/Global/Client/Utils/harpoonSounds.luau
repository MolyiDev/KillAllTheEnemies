-- The Harpoon Gun's sounds (Sounds.Guns.HarpoonGun, Assets/sounds/Review/HarpoonGun): the air letting go, the line paying
-- out, a thunk through every body, the pile dragged, the head biting in, the slam by its pile, the rip, the reel and the
-- seat. harpoonFx stays silent so its previews run with no bank: HarpoonController sets these as its hooks. The hits are
-- pooled, flat as a gun's shot and hits are; what runs while something lasts (the line to the bite, the drag to the
-- bite, the reel to home) is a Sound of its own, cut there with a short fade as the review's film cut it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local harpoonFx = require(script.Parent.harpoonFx)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)

local harpoonSounds = {}

harpoonSounds.Tune = table.freeze({
	VOICES = 3,
	-- A cue that runs is cut with this fade (the Rocket Launcher's flight: 0.05 s).
	CUT_SECONDS = 0.04,
	-- What still runs when a harpoon is gone (the reel, past its seat) is cut this much later.
	REEL_PAST = 0.06,
})
local Tune = harpoonSounds.Tune

local SOUND_GROUP = "Guns.HarpoonGun"
-- The slam's bag by the pile on the shaft: none, 1-2, 3-5, 6-8 (HarpoonCore.Most is 8).
local SLAM_BAGS = table.freeze({ "Slam0", "Slam1", "Slam1", "Slam2", "Slam2", "Slam2", "Slam3", "Slam3", "Slam3" })
local CUT = TweenInfo.new(Tune.CUT_SECONDS, Enum.EasingStyle.Sine)

-- A Sound that runs and what goes with it when it is cut (its throwaway Attachment, or itself).
type TRunning = { Sound: Sound, Holder: Instance }
-- Per harpoon: what of it is running, and when anything left is cut.
type TCues = { Line: TRunning?, Drag: TRunning?, Reel: TRunning?, CutAt: number? }
type THandle = harpoonFx.THandle

-- Pooled voices by bag, made on first play; an empty answer is asked again.
local pools: { [string]: { SoundsCore.TSoundPool } } = {}
local cues: { [THandle]: TCues } = {}

local function poolsOf(bag: string): { SoundsCore.TSoundPool }
	local found = pools[bag]
	if found then return found end
	local made = SoundsCore.CreateVariantPools(SOUND_GROUP, bag, Tune.VOICES)
	if #made > 0 then pools[bag] = made end
	return made
end

local function cueOf(harpoon: THandle): TCues
	local found = cues[harpoon]
	if found then return found end
	local made: TCues = {}
	cues[harpoon] = made
	return made
end

local function cut(running: TRunning?)
	if not running then return end
	local sound = running.Sound
	if not sound.Parent then return end
	local tween = TweenService:Create(sound, CUT, { Volume = 0 })
	tween.Completed:Once(function()
		running.Holder:Destroy()
	end)
	tween:Play()
end

-- A take of `bag` riding the body that fired `harpoon` (its line and reel are the gun's), or nil when that body is not
-- loaded or the bag has no take.
local function onBody(bag: string, harpoon: THandle): TRunning?
	local player = Players:GetPlayerFromCharacter(harpoon.Holder)
	local entity = if player then getCharacterEntityFromPlayer(player) else nil
	local root = if entity then World:get(entity, Components.HumanoidRootPart) else nil
	local source = SoundsCore.FindRandom(SOUND_GROUP, bag)
	if not root or not source then return nil end
	local sound = SoundsCore.PlaySoundOnPart(source, root)
	return { Sound = sound, Holder = sound }
end

-- Fired from the muzzle at `at`: the shot, and the line paying out until the head bites.
function harpoonSounds.Launch(harpoon: THandle, at: Vector3)
	SoundsCore.PlayPooledRandom(poolsOf("Shot"), at)
	cueOf(harpoon).Line = onBody("Line", harpoon)
end

-- Through a body, at its chest.
function harpoonSounds.Thunk(at: Vector3)
	SoundsCore.PlayPooledRandom(poolsOf("Thunk"), at)
end

-- The first body taken onto the shaft at `at`: the pile dragged until the head bites.
function harpoonSounds.Drag(harpoon: THandle, at: Vector3)
	local _, sound = SoundsCore.PlayWorldNamed(SOUND_GROUP, "Drag", at)
	if sound and sound.Parent then cueOf(harpoon).Drag = { Sound = sound, Holder = sound.Parent } end
end

-- The head stuck in the wall or the floor at `at`: the line and the drag stop.
function harpoonSounds.Bite(harpoon: THandle, at: Vector3)
	local found = cues[harpoon]
	if found then
		cut(found.Line)
		cut(found.Drag)
		found.Line, found.Drag = nil, nil
	end
	SoundsCore.PlayPooledRandom(poolsOf("Bite"), at)
end

-- The pile of `carried` crushed onto it, at the floor at `at`.
function harpoonSounds.Slam(at: Vector3, carried: number)
	SoundsCore.PlayPooledRandom(poolsOf(SLAM_BAGS[math.clamp(carried + 1, 1, #SLAM_BAGS)]), at)
end

-- Torn out at `at`, and the line wound home until it is (Finish).
function harpoonSounds.Rip(harpoon: THandle, at: Vector3)
	SoundsCore.PlayPooledRandom(poolsOf("Rip"), at)
	cueOf(harpoon).Reel = onBody("Reel", harpoon)
end

-- Home in the muzzle at `at`.
function harpoonSounds.Seat(_: THandle, at: Vector3)
	SoundsCore.PlayPooledRandom(poolsOf("Seat"), at)
end

-- The harpoon gone (home, or dropped with its holder): whatever of it still runs is cut REEL_PAST from now.
function harpoonSounds.Finish(harpoon: THandle)
	local found = cues[harpoon]
	if found then found.CutAt = os.clock() + Tune.REEL_PAST end
end

function harpoonSounds.Step(now: number)
	for harpoon, found in cues do
		local cutAt = found.CutAt
		if not cutAt or now < cutAt then continue end
		cut(found.Line)
		cut(found.Drag)
		cut(found.Reel)
		cues[harpoon] = nil
	end
end

return harpoonSounds
