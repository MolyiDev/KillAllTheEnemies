-- The meteors heard from space (Sounds.Space; Assets/sounds/Review/SpaceMeteors): the tutorial's drop and the mission
-- map's planet, flat and in stereo, each take on voices kept and played again (a fresh clone loads its audio again on a
-- phone). A swell that ends on its landing starts as far into its take as the meteor already is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local spaceSounds = {}

-- Voices a take keeps: past them, the oldest starts over (a rain plays one at most every 0.11 s, each ringing 3.4 s).
local VOICES = 4

local voicesOf: { [Sound]: { Sound } } = {}

local function voiceOf(source: Sound): Sound
	local voices = voicesOf[source]
	if not voices then
		voices = {}
		voicesOf[source] = voices
	end
	for _, voice in voices do
		if not voice.IsPlaying then return voice end
	end
	if #voices >= VOICES then
		local oldest = table.remove(voices, 1) :: Sound
		table.insert(voices, oldest)
		return oldest
	end

	local voice = source:Clone()
	voice.Parent = SoundService
	table.insert(voices, voice)
	return voice
end

-- Their audio fetched ahead of the first play: as the drop's scene or the map opens.
function spaceSounds.Warm(nodes: { string })
	for _, node in nodes do
		SoundsCore.FindTakes("Space", node)
	end
end

-- A take of bag `node`, `db` over its own level, at `speed` times its pitch, from `from` seconds into it.
function spaceSounds.Play(node: string, db: number, speed: number, from: number?)
	local takes = SoundsCore.FindTakes("Space", node)
	if not takes then return end
	local source = SoundsCore.RollTake(takes)
	if from and from >= source.TimeLength and source.TimeLength > 0 then return end

	local voice = voiceOf(source)
	voice.Volume = source.Volume * 10 ^ (db / 20)
	voice.PlaybackSpeed = source.PlaybackSpeed * speed
	voice.TimePosition = from or 0
	voice:Play()
end

-- Everything playing stopped dead: the scene cut, or the map shut.
function spaceSounds.StopAll()
	for _, voices in voicesOf do
		for _, voice in voices do
			if voice.IsPlaying then voice:Stop() end
		end
	end
end

return spaceSounds
