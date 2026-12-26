-- HOLD [SPACE] TO SKIP on a scene's bottom bar (CutsceneController, the real one), for rur:
--   rur-native render --headless --offline --rojo <game.project.json without its comments> \
--     --story tools/uimatt/CutsceneSkip.story.luau --viewport 1920x1080 --scale 1 --background 70,50,25 --time 3 \
--     --controls '{"Moment":"Rest"}' --dir <out>
-- Moment: Rest (in and still by --time 2), Pseudo (in the pseudo-language, 40% longer), Pad (a pad's button), Touch (no
-- key to name), Squad (one of three has held), Waiting (this player has held, from 2 s), NoBar (a scene with no bar: the
-- plate stands whole over the bottom edge), BarLeaves (the bar slides away from 2 s to 3 s and carries the plate out
-- with it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local HoldButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HoldButton)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

-- The server's count, caught as the controller asks to hear it.
local countVotes: ((count: number, total: number) -> ())? = nil
Network.Server.Cutscenes.SkipVotes.On = function(listener)
	countVotes = listener
	return function() end
end
-- Its hold, caught as it is made: rur presses no key.
local hold: HoldButton.TClock
local makeClock = HoldButton.Clock
HoldButton.Clock = function(spec)
	hold = makeClock(spec)
	return hold
end
local CutsceneController = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.CutsceneController)

local create = vide.create
local BAR = 0.1
local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"

-- The baked faces as local files: rur cannot fetch the group's images.
local function swapFaces(root: Instance)
	for _, instance in root:GetDescendants() do
		if not instance:IsA("ImageLabel") then continue end
		for page, image in BakedLooks.Pages do
			if instance.Image == image then instance.Image = `{ROOT}baked/BakedPage{page}.png` end
		end
	end
end

return {
	vide = vide,
	controls = {
		Moment = { "Rest", "Pseudo", "Pad", "Touch", "Squad", "Waiting", "NoBar", "BarLeaves" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		Translate.SetPseudo(moment == "Pseudo")
		Pad.IsActive(moment == "Pad")
		Pad.IsTouch(moment == "Touch")
		local bar = vide.source(if moment == "NoBar" then 0 else BAR)
		if moment == "BarLeaves" then
			local from = os.clock() + 2
			local sliding = RunService.Heartbeat:Connect(function()
				bar(BAR * (1 - math.clamp(os.clock() - from, 0, 1)))
			end)
			vide.cleanup(function()
				sliding:Disconnect()
			end)
		end
		CutsceneController.OnStart()
		CutsceneController.Begin(function()
			return bar()
		end, "Squad")
		if countVotes and (moment == "Squad" or moment == "Waiting") then countVotes(1, 3) end
		if moment == "Waiting" then task.delay(1, hold.Hold, true) end
		local gui = Players.LocalPlayer.PlayerGui:WaitForChild("CutsceneSkip")
		swapFaces(gui)
		return create("Frame")({
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			create("Frame")({
				Name = "Bar",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = function()
					return UDim2.fromScale(1, bar())
				end,
				BackgroundColor3 = Color3.new(),
				BorderSizePixel = 0,
				ZIndex = 0,
			}),
			gui:FindFirstChild("Root"),
		})
	end,
}
