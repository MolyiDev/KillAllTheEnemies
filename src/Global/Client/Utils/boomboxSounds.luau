-- The Boombox's sounds (Sounds.Guns.Boombox*, Assets/sounds/Review/Boombox): a beat's kick with the backbeat's clap
-- over beats 1 and 3 of each four (the bar's 2 and 4, the drop being its 1), the drop, the build rising into it, and
-- the idle music a resting box plays. boomboxFx stays silent so its previews run with no bank: BoomboxController plays
-- these for a box in hand, the lobby's BackGunController the idle music for one on the back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BoomboxCore = require(ReplicatedStorage.GlobalShared.Core.BoomboxCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TData = require(ReplicatedStorage.Types.TData)

local boomboxSounds = {}

local Tune = table.freeze({
	-- Voices a take of each pooled bag (a beat every half second, the drop's ringing a second).
	VOICES = 2,
	-- The idle music fades out this fast as a beat comes, and in this slowly as the box comes to rest.
	IDLE_OUT = 0.08,
	IDLE_IN = 0.6,
})

-- A box playing its idle music: the loop's Sound riding the box, its bank Volume, and how far it is faded in.
type TIdle = { Sound: Sound, Volume: number, Level: number }

-- The charge a beat leaves when the next one is the drop.
local BUILD_CHARGE = BoomboxCore.Tune.DROP_EVERY - 1

local pools: { [string]: { any } } = {}
local idles: { [any]: TIdle } = {}

-- The pools of `node` under Sounds.Guns, made on first use (the sound tree may load after this module).
local function poolsOf(node: string): { any }
	local found = pools[node]
	if found and #found > 0 then return found end
	local made = SoundsCore.CreateVariantPools("Guns", node, Tune.VOICES)
	pools[node] = made
	return made
end

-- Beat number `count` of the box `box` lands (its speakers punch), `gun` as its holder has it: the drop on every 4th
-- (sooner with Charge), else the kick, with the clap over beats 1 and 3 of each four, pooled as a gun's shot. The beat
-- that fills the drop's charge also starts the build on the box, rising into the drop one beat later (its loudest
-- moment just before it); let go, it dies away.
function boomboxSounds.Punch(count: number, box: BasePart, gun: TData.TGun?)
	local at = box.Position
	if BoomboxCore.IsDrop(count, gun) then
		SoundsCore.PlayPooledRandom(poolsOf("BoomboxDrop"), at)
		return
	end

	SoundsCore.PlayPooledRandom(poolsOf("BoomboxBeat"), at)
	if count % 2 == 1 then SoundsCore.PlayPooledRandom(poolsOf("BoomboxBackbeat"), at) end
	if BoomboxCore.Charge(count, gun) == BUILD_CHARGE then SoundsCore.PlayRandomOnPart("Guns", "BoomboxBuild", box) end
end

-- One frame of the idle music of the box `key` (a character, a back), riding `box` (the same part for as long as the
-- key lives): playing while `isResting`, rolled afresh each time it comes to rest (rarely the loop just played), faded
-- in and out over `dt` seconds.
function boomboxSounds.Idle(key: any, box: BasePart, isResting: boolean, dt: number)
	local idle = idles[key]
	if not idle then
		if not isResting then return end
		local takes = SoundsCore.FindTakes("Guns", "BoomboxIdle")
		if not takes then return end
		local source = SoundsCore.RollTake(takes)
		local sound = source:Clone()
		sound.Looped = true
		sound.Volume = 0
		sound.Parent = box
		sound:Play()
		idle = { Sound = sound, Volume = source.Volume, Level = 0 }
		idles[key] = idle
	end

	local level = if isResting
		then math.min(1, idle.Level + dt / Tune.IDLE_IN)
		else math.max(0, idle.Level - dt / Tune.IDLE_OUT)
	if level <= 0 then
		boomboxSounds.Stop(key)
		return
	end
	if level == idle.Level then return end
	idle.Level = level
	idle.Sound.Volume = idle.Volume * level
end

-- The box `key` is gone: its idle music stops.
function boomboxSounds.Stop(key: any)
	local idle = idles[key]
	if not idle then return end
	idles[key] = nil
	idle.Sound:Destroy()
end

return boomboxSounds
