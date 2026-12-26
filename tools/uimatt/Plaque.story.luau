-- Stand-in: the champions' plinth plaques (LeaderboardController's Statue), each SurfaceGui's content laid out flat at
-- its canvas, for rur. Kills, Wave, #1 ON BOTH (the Kills side in the grand look) and the #1 donor.
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Plaque.story.luau --viewport 1300x420 --scale 1 --time 1 --dir <out>
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
local Statue = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LeaderboardController.Statue)

local create = vide.create

local MARKS = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/hud/Icons.png"
local PLAQUES = {
	{ Kind = "Kills", Name = "TowerHearts", Value = 17889514 },
	{ Kind = "Wave", Name = "ForgiveMyParanoia", Value = 530 },
	{ Kind = "Kills", Look = "Both", Name = "KillerQueen99", Value = 9120400, Detail = "9,120,400 KILLS  WAVE 412" },
	{ Kind = "Donations", Name = "BerZuf", Value = 25000 },
}

local function pedestal(): Model
	local model = Instance.new("Model")
	for _, name in { "Stand", "Plate" } do
		local part = Instance.new("Part")
		part.Name = name
		part.Size = Vector3.new(6, 1.8, 0.2)
		part.Parent = model
	end
	return model
end

return {
	vide = vide,
	story = function()
		local pieces = {}
		for index, spec in PLAQUES do
			local statue =
				Statue.New(spec.Kind, LeaderboardsCore.ACCENTS[spec.Kind], Instance.new("Folder"), pedestal())
			if not statue or not statue.Plate then continue end
			if spec.Look then Statue.SetLook(statue, spec.Look, false) end
			Statue.Show(statue, { UserId = 1000 + index, Name = spec.Name, Value = spec.Value }, spec.Detail)
			local gui = statue.Plate
			local flat = create("Frame")({
				Name = `Plaque{index}`,
				Position = UDim2.fromOffset(40 + ((index - 1) % 2) * 620, 20 + math.floor((index - 1) / 2) * 197),
				Size = UDim2.fromOffset(gui.CanvasSize.X, gui.CanvasSize.Y),
				BackgroundColor3 = Color3.fromRGB(30, 28, 36),
			})
			for _, child in gui:GetChildren() do
				child.Parent = flat
			end
			-- Group-owned, so it 403s offline: from its file.
			for _, one in flat:GetDescendants() do
				if one:IsA("ImageLabel") and one.Image == Icons.IMAGE then one.Image = MARKS end
			end
			table.insert(pieces, flat)
		end
		return create("Frame")({
			Name = "Root",
			BackgroundColor3 = Color3.fromRGB(16, 16, 20),
			Size = UDim2.fromOffset(1300, 420),
			pieces,
		})
	end,
}
