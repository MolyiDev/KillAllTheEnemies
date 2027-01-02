-- The plates over the places of a party's bay (PartyBotsController/Plates), laid where the camera's shot has the places on a
-- 16:9 screen, over a picture of the bay when there is one (BACK), for rur. Moment: Host (two free places, a bot), Guest (the
-- same, seen by one who is not the host), Alone (three free places).
local StarterPlayer = game:GetService("StarterPlayer")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Plates = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyBotsController.Plates)

local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)

local SWAPS = {}
for page, image in BakedLooks.Pages do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage{page}.png`
end

local MOMENTS = {
	Host = { "None", "Remove", "Add", "Add" },
	Guest = { "None", "Tag", "None", "Tag" },
	Alone = { "None", "Add", "Add", "Add" },
	Full = { "None", "Remove", "Remove", "Remove" },
}
local CLASSES = { "", "Witch", "Gargoyle", "Human" }
-- Each place's middle across the screen (PadsCore.PODS under Shot.Frame), and a plate's foot down it.
local ACROSS = { 763, 1157, 369, 1551 }
local FOOT = 534

return {
	vide = vide,
	controls = { Moment = "Host" },
	story = function(props)
		local stage = Instance.new("Frame")
		stage.Size = UDim2.fromScale(1, 1)
		stage.BackgroundTransparency = 1
		local height = workspace.CurrentCamera.ViewportSize.Y
		local gui, plates = Plates.Make(function()
			return height / 1080
		end, 4, function() end)
		for spot, kind in MOMENTS[props.controls.Moment()] do
			local across = workspace.CurrentCamera.ViewportSize.X / 2 + (ACROSS[spot] - 960) * height / 1080
			Plates.Show(
				plates[spot],
				kind :: any,
				Vector2.new(across, FOOT * height / 1080),
				770 * height / 1080,
				CLASSES[spot]
			)
		end
		for _, child in gui:GetChildren() do
			child.Parent = stage
		end
		for _, image in stage:GetDescendants() do
			if image:IsA("ImageLabel") and SWAPS[image.Image] then image.Image = SWAPS[image.Image] end
		end
		return stage
	end,
}
