-- Every title's words, plain white at 100 px on black, two a row, for tools/uimatt/title_ink.py to measure each one's
-- ink (TitleInk.luau). Its rects are the script's: change both together.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local TitleText = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TitleText)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local create = vide.create
return {
	vide = vide,
	story = function()
		local labels = {}
		for index, entry in TitlesCore.TITLES do
			local column = (index - 1) % 2
			local row = (index - 1) // 2
			labels[index] = create("TextLabel")({
				Position = UDim2.fromOffset(20 + column * 1500, 10 + row * 150),
				Size = UDim2.fromOffset(1460, 140),
				BackgroundTransparency = 1,
				FontFace = TitleText.FontOf(entry.Look),
				TextSize = 100,
				TextColor3 = Color3.new(1, 1, 1),
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = TitleText.Words(entry),
			})
		end
		return create("Frame")({ BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), labels })
	end,
}
