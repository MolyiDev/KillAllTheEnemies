-- WorldWords' four layers apart: the same word five times, the first four showing one layer each (the blocks' ink,
-- the blocks, the faces' ink, the faces), the last all four as the game draws them. On a mid grey, so the ink layers
-- show. For rur:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/WorldWordsLayers.story.luau --viewport 2400x520 --scale 1 --time 2 --dir <out>
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local WorldWords = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldWords)

local create = vide.create

local WORD = "$1,250"
local SIZE = 84
local CELL = Vector2.new(440, 380)
local PANELS = {
	{ "1  BLOCK INK", { BlocksInk = true } },
	{ "2  BLOCK", { Blocks = true } },
	{ "3  FACE INK", { FacesInk = true } },
	{ "4  FACE", { Faces = true } },
	{ "ALL FOUR", { BlocksInk = true, Blocks = true, FacesInk = true, Faces = true } },
}

return {
	vide = vide,
	story = function()
		local stage = create("Frame")({
			Name = "Stage",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(24, 22, 32),
		})
		for index, panel in PANELS do
			local title, shown = panel[1], panel[2]
			local cell = create("Frame")({
				Name = title,
				Position = UDim2.fromOffset(40 + (index - 1) * (CELL.X + 30), 40),
				Size = UDim2.fromOffset(CELL.X, CELL.Y),
				BackgroundColor3 = Color3.fromRGB(128, 132, 150),
				BorderSizePixel = 0,
				Parent = stage,
			})
			create("TextLabel")({
				Name = "Title",
				Position = UDim2.fromOffset(0, CELL.Y + 14),
				Size = UDim2.fromOffset(CELL.X, 36),
				BackgroundTransparency = 1,
				FontFace = Theme.Font.Display,
				TextSize = 30,
				TextColor3 = Color3.new(1, 1, 1),
				Text = title,
				Parent = cell,
			})
			local words = WorldWords.new({ Name = "Words", Size = SIZE })
			words.Root.AnchorPoint = Vector2.new(0.5, 0.5)
			words.Root.Position = UDim2.fromScale(0.5, 0.5)
			words.Root.Parent = cell
			words.Accent(Theme.Palette.Gold)
			words.Set(WORD)
			words.Show()
			for _, layer in words.Root:GetChildren() do
				if layer:IsA("GuiObject") then layer.Visible = shown[layer.Name] == true end
			end
		end
		return stage
	end,
}
