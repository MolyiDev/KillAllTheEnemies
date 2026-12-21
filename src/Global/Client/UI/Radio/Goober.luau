-- GOOBER as a speaker in the radio line (PlanTutorial.md section 1: one face for every place): its face in the meter's
-- place, booting on with a line after silence, its mood and mouth set as the words come in, glitching when the voice is
-- cut and switching off as the last line falls out.
local StarterPlayer = game:GetService("StarterPlayer")
local GooberFace = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GooberFace)
local Radio = require(script.Parent)

local Goober = {}

Goober.NAME = "GOOBER"
Goober.COLOR = Color3.fromRGB(92, 222, 255)

-- The portrait the radio draws, on `clock` (UiClock.Now in the game); `options` the face's own (a story's local
-- sheets).
function Goober.New(clock: () -> number, options: GooberFace.TOptions?): Radio.TPortrait
	local holder = Instance.new("Frame")
	holder.Name = "GooberPortrait"
	holder.BackgroundTransparency = 1
	local given: GooberFace.TOptions = if options then table.clone(options) else { Clock = clock }
	given.IsPortrait = true
	given.Clock = clock
	local face = GooberFace.New(holder, given)

	return {
		Frame = holder,
		Arrive = function(text: string, mood: string?, isSlam: boolean)
			face.SetMood((mood or "Neutral") :: GooberFace.TMood)
			-- After the mood: a boot shows the mood it was given once the screen is lit, with no change played.
			if isSlam then face.PowerOn() end
			face.Say(text)
		end,
		SetInBar = face.SetSignBeside,
		Leave = function()
			face.PowerOff()
		end,
		Cut = function()
			face.Glitch()
		end,
		Step = face.Step,
	}
end

return Goober
