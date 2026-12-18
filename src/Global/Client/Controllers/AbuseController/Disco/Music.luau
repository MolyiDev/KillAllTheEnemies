-- What the disco plays in place of the place's own music, from its start to its stop: the sound of its fall, then one of
-- its grooves (Sounds.Music.Disco), whose bars start on the drop.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local MusicController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.MusicController)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local Music = {}

local Tune = table.freeze({
	-- A sound this far off its moment (seconds) is put back on it.
	DRIFT = 0.05,
	-- The groove goes as the lights do; the place's music leaves and comes back this fast.
	GROOVE_OUT = 0.56,
	PLACE_OUT = 0.7,
	PLACE_BACK = 2.5,
	-- Every client of a server rolls the same groove, a new one this often.
	ROLL_SECONDS = 60,
})

export type TMusic = {
	-- The fall's sound until its audio is in.
	Falling: Sound?,
	Groove: Sound?,
}

-- The ball starts to fall, over `at`.
function Music.Start(at: Vector3): TMusic
	warmAssets.Abuse("Disco")
	MusicController.Duck(0, Tune.PLACE_OUT)
	local source = SoundsCore.FindRandom("Events", "DiscoFall")

	return { Falling = if source then SoundsCore.PlayWorldSound(source, at) else nil, Groove = nil }
end

function Music.Stop(music: TMusic)
	MusicController.Duck(1, Tune.PLACE_BACK)
	warmAssets.ForgetAbuse("Disco")
	local groove = music.Groove
	if not groove then return end

	local tween = TweenService:Create(groove, TweenInfo.new(Tune.GROOVE_OUT), { Volume = 0 })
	tween.Completed:Once(function()
		groove:Destroy()
	end)
	tween:Play()
end

-- Every frame, `elapsed` into the fall. Its sound plays the moment the event is heard of: where its audio comes late it
-- starts that far in, so it still ends on the landing (after it, with nothing left to hear).
function Music.KeepFall(music: TMusic, elapsed: number)
	local sound = music.Falling
	if not sound or not sound.IsLoaded then return end
	music.Falling = nil
	if elapsed > Tune.DRIFT then sound.TimePosition = math.min(elapsed, sound.TimeLength - 0.01) end
end

-- One of the grooves from its top. A looped Sound of its own, as MusicController's tracks are: it has to be put back on the
-- beat, and stopped.
local function startGroove(): Sound?
	local takes = SoundsCore.FindTakes("Music", "Disco")
	if not takes then return nil end
	local groove = takes[Workspace:GetServerTimeNow() // Tune.ROLL_SECONDS % #takes + 1]:Clone()
	groove.Parent = SoundService
	groove:Play()
	return groove
end

-- On every beat, `since` the first drop: the groove plays, and is where it should be. Its first play waits for its audio,
-- and a freeze stops the beats but not the music, or swallows the drop it starts on.
function Music.KeepGroove(music: TMusic, since: number)
	local groove = music.Groove or startGroove()
	if not groove then return end
	music.Groove = groove

	local length = groove.TimeLength
	if not groove.IsLoaded or length <= 0 then return end
	local off = (groove.TimePosition - since + length / 2) % length - length / 2
	if math.abs(off) > Tune.DRIFT then groove.TimePosition = since % length end
end

return Music
