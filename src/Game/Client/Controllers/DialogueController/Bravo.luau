-- A Bravo trooper as a speaker in the radio line: their pixel portrait in the meter's place (bravoFace, the same face
-- their head wears in the world), in the line's mood, the mouth at the voice's pace, torn into static and dark when
-- the voice is cut.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Radio = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio)
local bravoFace = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bravoFace)

local Bravo = {}

-- Trooper `index`'s portrait (1 Reyes to 4 Doc) the radio draws.
function Bravo.New(index: number): Radio.TPortrait
	local holder = Instance.new("Frame")
	holder.Name = "BravoPortrait"
	holder.BackgroundTransparency = 1
	local portrait = bravoFace.Portrait(index)
	-- The picture is the head with a pixel round it to hop and shake in: as big again past the box on every side.
	local canvas = bravoFace.CANVAS
	local label = portrait.Label
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(canvas.X / (canvas.X - 2), canvas.Y / (canvas.Y - 2))
	label.Parent = holder

	return {
		Frame = holder,
		Arrive = function(text: string, mood: string?, _isSlam: boolean)
			bravoFace.Say(index, text, mood)
		end,
		Leave = function() end,
		Cut = function()
			bravoFace.Cut(index)
		end,
		Step = portrait.Step,
	}
end

return Bravo
