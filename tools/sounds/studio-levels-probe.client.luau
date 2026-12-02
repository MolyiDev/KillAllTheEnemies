-- What the game really plays, for a sound that was judged on a video and sounds wrong in the game (Sounds.md section
-- 8, "A video's level is the game's level"). A throwaway probe: create a LocalScript with this source in
-- StarterPlayer.StarterPlayerScripts through the Studio MCP, playtest, read `get_console_output` for the LEVELS lines,
-- stop, and delete it (CLAUDE.md, "Before Calling It Done"). Never left in the place.
--
-- One token a world cue under FILTER, as it is played: seconds since the probe started, its name, its Volume, how
-- loud the engine has it (the most `PlaybackLoudness` reads in its first 0.7 s, which is the clip before Volume,
-- times Volume: a T-Rex step is about 400, its quiet moves 90-110), studs from the camera over its
-- RollOffMinDistance (past 1 it is turned down), and its bus's Volume and mid gain (-15 is a muffle).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

-- A module required before GlobalClient is there fails, and the failed load is cached for the game's controllers.
Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("GlobalClient")
local SoundsCore =
	require(ReplicatedStorage:WaitForChild("GlobalShared"):WaitForChild("Core"):WaitForChild("SoundsCore"))

-- The cues to report (a piece of their path under ReplicatedStorage.Sounds), the bags to leave out, how many
-- tokens a line and in all: a boss's steps alone fill a whole `get_playtest_output`.
local FILTER = "Bosses.TRex"
local SKIPPED = { Step = true, SpineLand = true, SpineLaunch = true }
local PER_LINE = 6
local MOST = 240
local LISTEN_SECONDS = 0.7

local started = os.clock()
local tokens: { string } = {}
local total = 0

local function flush()
	if #tokens == 0 then return end
	print("LEVELS " .. table.concat(tokens, " | "))
	table.clear(tokens)
end

local function report(sound: Sound, name: string, at: number, distance: number)
	local loudest = 0
	local began = os.clock()
	while os.clock() - began < LISTEN_SECONDS and sound.Parent do
		loudest = math.max(loudest, sound.PlaybackLoudness)
		RunService.Heartbeat:Wait()
	end

	local bus = sound.SoundGroup
	local muffle = if bus then bus:FindFirstChildWhichIsA("EqualizerSoundEffect") else nil
	tokens[#tokens + 1] = string.format(
		"%.1f %s vol %.3f loud %.0f reach %.2f bus %.2f mid %.0f",
		at,
		name,
		sound.Volume,
		loudest * sound.Volume,
		distance / sound.RollOffMinDistance,
		if bus then bus.Volume else 1,
		if muffle then muffle.MidGain else 0
	)
	if #tokens >= PER_LINE then flush() end
end

-- Module tables are shared and callers look the field up as they call, so this catches every world cue.
local play = SoundsCore.PlayWorldSound
SoundsCore.PlayWorldSound = function(source: Sound, position: Vector3, volumeScale: number?): Sound
	local sound = play(source, position, volumeScale)
	local path = source:GetFullName()
	local _, to = string.find(path, FILTER, 1, true)
	if total >= MOST or not to then return sound end
	-- The cue is the first name under FILTER: a bag's take reports as its bag.
	local name = string.match(string.sub(path, to + 2), "^[^.]+") or source.Name
	if SKIPPED[name] then return sound end

	total += 1
	local distance = (Workspace.CurrentCamera.CFrame.Position - position).Magnitude
	task.spawn(report, sound, name, os.clock() - started, distance)
	return sound
end

-- What is left of a line when the cues stop coming.
task.spawn(function()
	while true do
		task.wait(6)
		flush()
	end
end)
