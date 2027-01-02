-- The sounds of the Twin Pistols, SMGs and Miniguns (Sounds.Guns.<ModelName>, Assets/sounds/Review/PairGuns) but their shots, which are
-- WeaponController's (<Sound>Right and <Sound>Left): coming to hand, what they do after a long burst, the barrels' run and the cores'
-- heat. Told of the motion's own beats by PairController. A cue the bank lacks is silent.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local pairSounds = {}

pairSounds.Tune = table.freeze({
	-- A shot fades what the last flourish has ringing this fast.
	FADE = 0.12,
	-- The cores (SoundsCore's Core loop): their level over the heat, and as the streams close (decibels under the clip's own).
	CORE_LOW = -16,
	CORE_HEAT = 13.5,
	CORE_HEAT_POWER = 0.7,
	CORE_CLOSE = 2.5,
})
local Tune = pairSounds.Tune
local FADE_INFO = TweenInfo.new(Tune.FADE, Enum.EasingStyle.Linear)

export type TVoices = {
	Group: string,
	Host: BasePart,
	-- The flourish, the wind up, and the two loops with their own volumes.
	Flourish: Sound?,
	Start: Sound?,
	Spin: Sound?,
	Core: Sound?,
	CoreVolume: number,
	HasFired: boolean,
	-- Driven now, and its core asked for since (the bank may have none).
	IsDriven: boolean,
	HasCore: boolean,
}

function pairSounds.New(modelName: string, host: BasePart): TVoices
	return {
		Group = `Guns.{modelName}`,
		Host = host,
		CoreVolume = 0,
		HasFired = false,
		IsDriven = false,
		HasCore = false,
	}
end

function pairSounds.Fade(sound: Sound?)
	if not sound or not sound.Parent then return end
	local tween = TweenService:Create(sound, FADE_INFO, { Volume = 0 })
	tween.Completed:Once(function()
		sound:Destroy()
	end)
	tween:Play()
end

-- A take of the cue `node` on the weapon; nil with none in the bank.
function pairSounds.Play(voices: TVoices, node: string): Sound?
	local source = SoundsCore.FindRandom(voices.Group, node)
	return if source then SoundsCore.PlaySoundOnPart(source, voices.Host) else nil
end

local function loop(voices: TVoices, node: string): Sound?
	local source = SoundsCore.FindRandom(voices.Group, node)
	if not source then return nil end
	local sound = source:Clone()
	sound.Looped = true
	sound.Parent = voices.Host
	sound:Play()
	return sound
end

function pairSounds.Raise(voices: TVoices)
	pairSounds.Play(voices, "Raise")
end

-- After a long burst: `node` is the kind's (Spin, Smoke, Sag).
function pairSounds.Flourish(voices: TVoices, node: string)
	pairSounds.Fade(voices.Flourish)
	voices.Flourish = pairSounds.Play(voices, node)
end

-- A shot: it cuts the flourish, and `isCaught` (it cut a spin in the air) slaps the guns home.
function pairSounds.Shot(voices: TVoices, isCaught: boolean)
	pairSounds.Fade(voices.Flourish)
	voices.Flourish = nil
	voices.HasFired = true
	if isCaught then pairSounds.Play(voices, "Catch") end
end

-- The barrels are driven, or let go: wound up and turning until they are. Let go before a round, the wind up dies and nothing stops.
function pairSounds.Drive(voices: TVoices, isOn: boolean)
	if voices.IsDriven == isOn then return end
	voices.IsDriven = isOn
	if isOn then
		voices.HasFired, voices.HasCore = false, false
		voices.Start = pairSounds.Play(voices, "Start")
		voices.Spin = loop(voices, "Spin")
		return
	end
	pairSounds.Fade(voices.Start)
	pairSounds.Fade(voices.Spin)
	pairSounds.Fade(voices.Core)
	voices.Start, voices.Spin, voices.Core = nil, nil, nil
	if voices.HasFired then pairSounds.Play(voices, "Stop") end
end

-- The cores as hot as `heat` (0 to 1), the streams `open` apart (1: wide, 0: closed on the aim).
function pairSounds.Heat(voices: TVoices, heat: number, open: number)
	if not voices.IsDriven or not voices.HasFired then return end
	if not voices.Core then
		if voices.HasCore then return end
		voices.HasCore = true
		local made = loop(voices, "Core")
		if not made then return end
		voices.Core, voices.CoreVolume = made, made.Volume
	end
	local core = voices.Core :: Sound
	local level = Tune.CORE_LOW + Tune.CORE_HEAT * heat ^ Tune.CORE_HEAT_POWER + Tune.CORE_CLOSE * (1 - open)
	local volume = math.round(voices.CoreVolume * 10 ^ (level / 20) * 50) / 50
	if core.Volume ~= volume then core.Volume = volume end
end

-- Put away: everything it has going stops.
function pairSounds.Stop(voices: TVoices)
	pairSounds.Fade(voices.Flourish)
	pairSounds.Fade(voices.Start)
	pairSounds.Fade(voices.Spin)
	pairSounds.Fade(voices.Core)
	voices.Flourish, voices.Start, voices.Spin, voices.Core = nil, nil, nil, nil
	voices.IsDriven = false
end

return pairSounds
