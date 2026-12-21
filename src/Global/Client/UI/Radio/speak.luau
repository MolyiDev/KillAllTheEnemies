-- A spoken line's voice (Voices: a line's file by its words): one at a time, a new line taking the last one's place, a
-- skip stopping it. A cut line's file holds its own cut (the radio's static burst at the word it breaks on), so a
-- scene's Cut lets it play out. Required by `StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.speak`
-- everywhere: each path is a copy of its own, and one would never hush the other's line.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Voices = require(script.Parent.Voices)

local speak = {}

local voice: Sound? = nil

-- The line playing stops.
function speak.Hush()
	local current = voice
	if not current then return end
	voice = nil
	current:Destroy()
end

-- `speaker`'s voice (Voices' key: Bravo, Goober) for the line `text` (rich text), if it has one.
function speak.Say(speaker: string, text: string)
	speak.Hush()
	local name = (Voices :: any)[speaker][(string.gsub(text, "<[^>]*>", ""))]
	local source = if name then SoundsCore.FindNamed("Voices." .. speaker, name) else nil
	if not source then return end
	local made = source:Clone()
	made.Parent = SoundService
	made:Play()
	voice = made
	made.Ended:Once(function()
		if voice == made then voice = nil end
		made:Destroy()
	end)
end

return speak
