-- The station scene's sounds (Sounds.Station: the films' own cues, each mixed into one file by
-- Assets/sounds/Station/render.py), heard flat as a scene's are: a cue played once and let go, a bed (Looped) kept until
-- the scene stops it or fades it, and everything cut dead with the scene.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local spaceSounds = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.spaceSounds)

local Cues = {}

-- The commander's tread is the Minotaur's (FootstepsController's bull): the floor's step this much slower and louder,
-- a hoof's stomp under it.
local HEAVY = table.freeze({ PITCH = 0.72, VOLUME = 1.45, STOMP = 1 })

type TFade = { Voice: Sound, From: number, Age: number, For: number }
export type TCues = { Voices: { [string]: { Sound } }, Fading: { TFade } }

function Cues.New(): TCues
	-- The fall's meteors fetched now, a minute before the drop: fetched as it opened, none had loaded by the first landing.
	spaceSounds.Warm({ "Void", "MeteorLand", "MeteorPass" })
	return { Voices = {}, Fading = {} }
end

-- The bank's Sound for a scene's cue name: the commander's footsteps are the game's own, the rest under Station.
local function find(name: string): Sound?
	if name == "Footsteps/Stone/Walk" then return SoundsCore.FindRandom("Footsteps.Stone", "Walk") end
	local path = string.split("Station/" .. name, "/")
	local leaf = table.remove(path) :: string
	local group = table.concat(path, ".")
	-- One clip, or a bag of takes.
	return SoundsCore.FindNamed(group, leaf) or SoundsCore.FindRandom(group, leaf)
end

local function forget(cues: TCues, name: string, voice: Sound)
	local list = cues.Voices[name]
	local at = if list then table.find(list, voice) else nil
	if at then table.remove(list :: { Sound }, at) end
	voice:Destroy()
end

-- One take played once and let go, `pitch` and `volume` times its own.
local function once(source: Sound, volume: number, pitch: number)
	local voice = source:Clone()
	voice.Volume = source.Volume * volume
	voice.PlaybackSpeed = source.PlaybackSpeed * pitch
	voice.Parent = SoundService
	voice:Play()
	voice.Ended:Once(function()
		voice:Destroy()
	end)
end

-- `Cut/All` cuts every sound playing dead; `Footsteps/Heavy` is the commander's tread.
function Cues.Play(cues: TCues, name: string, volume: number?)
	if name == "Cut/All" then
		Cues.StopAll(cues)
		return
	end
	if name == "Footsteps/Heavy" then
		local step = SoundsCore.FindRandom("Footsteps.Stone", "Walk")
		local stomp = SoundsCore.FindRandom("Footsteps.Hoof", "Stomp")
		local jitter = 0.95 + math.random() * 0.1
		if step then once(step, HEAVY.VOLUME * (volume or 1), HEAVY.PITCH * jitter) end
		if stomp then once(stomp, HEAVY.STOMP * (volume or 1), jitter) end
		return
	end
	local source = find(name)
	if not source then return end
	local voice = source:Clone()
	voice.Volume = source.Volume * (volume or 1)
	voice.Parent = SoundService
	voice:Play()
	local list = cues.Voices[name]
	if not list then
		list = {}
		cues.Voices[name] = list
	end
	table.insert(list, voice)
	if voice.Looped then return end
	voice.Ended:Once(function()
		forget(cues, name, voice)
	end)
end

-- Every voice of `name` faded out over `fade` seconds and let go.
function Cues.Stop(cues: TCues, name: string, fade: number?)
	local list = cues.Voices[name]
	if not list then return end
	for _, voice in list do
		table.insert(cues.Fading, { Voice = voice, From = voice.Volume, Age = 0, For = fade or 0.3 })
	end
	cues.Voices[name] = nil
end

function Cues.StopAll(cues: TCues)
	spaceSounds.StopAll()
	for _, list in cues.Voices do
		for _, voice in list do
			voice:Destroy()
		end
	end
	for _, fade in cues.Fading do
		fade.Voice:Destroy()
	end
	table.clear(cues.Voices)
	table.clear(cues.Fading)
end

function Cues.Step(cues: TCues, dt: number)
	for i = #cues.Fading, 1, -1 do
		local fade = cues.Fading[i]
		fade.Age += dt
		local left = 1 - fade.Age / fade.For
		if left <= 0 then
			fade.Voice:Destroy()
			table.remove(cues.Fading, i)
		else
			fade.Voice.Volume = fade.From * left
		end
	end
end

return Cues
