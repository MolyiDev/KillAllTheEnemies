-- The tutorial's two calls on the screen, for rur: the goal under the top bar (TutorialController/Screens.Goal: GOAL
-- over FIND BRAVO, slammed in at 0.2 s) and the spotlight's word under a lit button (UI/Spotlight, as
-- Utils/tutorialPrompt lights the Decoy's card in the dark pod: THROW THE DECOY in its pink, focused at 0.2 s). Each
-- screen's pieces are moved into the story's own tree, over a stand-in night arena and the abilities column's card:
--   ./render.sh <tree> TutorialCalls game 1920x1080 1.5 '{"Moment": "Goal"}' <out.png>
-- Moment: Goal, Spotlight.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Spotlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Spotlight)
local Screens = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.TutorialController.Screens)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create

local DECOY_PINK = Color3.fromRGB(255, 120, 196)

-- This run fetches no sounds: a cue's failed load would stop the call that plays it.
for _, root in { StarterPlayer.StarterPlayerScripts, Players.LocalPlayer:FindFirstChild("PlayerScripts") } do
	local found = root:FindFirstChild("GlobalClient")
	local utils = if found then found:FindFirstChild("Utils") else nil
	local module = if utils then utils:FindFirstChild("uiSounds") else nil
	if module then
		local uiSounds = require(module) :: any
		uiSounds.Play = function() end
		uiSounds.Reward = function() end
	end
end
Players.LocalPlayer:WaitForChild("PlayerGui")

-- Group-owned pictures and gloss pages 403 offline: each from its file.
local ASSETS = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local PAGE_IDS = {
	"121967489305929",
	"96140807370315",
	"120452785674769",
	"97937910191948",
	"136796484204697",
	"84093583395783",
	"124492245905449",
	"110939464584434",
	"123382832179720",
	"106001678436389",
	"94213135048917",
	"73715466579800",
	"80030088780804",
	"72418632004776",
	"94728833857317",
	"121447225157294",
	"122625634773757",
	"73951815601084",
	"134861248750456",
	"87763500382864",
	"108850650796149",
	"74542517321175",
	"70483376711172",
	"114028088743584",
	"90769743281169",
	"77396872679025",
	"87894777857842",
	"109484001618429",
	"81971047642332",
	"131435511215708",
	"74353764744934",
}
local SWAPS = { [Icons.IMAGE] = ASSETS .. "hud/Icons.png" }
for index, id in PAGE_IDS do
	SWAPS["rbxassetid://" .. id] = `{ASSETS}rendered/Pictures{index}.png`
end
for page, image in BakedLooks.Pages do
	SWAPS[image] = `{ASSETS}baked/BakedPage{page}.png`
end

local function swapOne(instance: Instance)
	if not instance:IsA("ImageLabel") then return end
	local function fix()
		local to = SWAPS[instance.Image]
		if to then instance.Image = to end
	end
	fix()
	instance:GetPropertyChangedSignal("Image"):Connect(fix)
end

local function swapAll(root: Instance)
	for _, instance in root:GetDescendants() do
		swapOne(instance)
	end
	root.DescendantAdded:Connect(swapOne)
end

-- A ScreenGui's pieces laid over the stage, in its px (rur draws the story's own tree only).
local function moveOver(stage: Frame, name: string)
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild(name) :: ScreenGui
	local overlay = Instance.new("Frame")
	overlay.Name = name
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundTransparency = 1
	overlay.ZIndex = 50
	overlay.Parent = stage
	for _, child in gui:GetChildren() do
		child.Parent = overlay
	end
	gui.ChildAdded:Connect(function(child)
		child.Parent = overlay
	end)
end

return {
	vide = vide,
	controls = {
		Moment = { "Goal", "Spotlight" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local stage = create("Frame")({
			Name = "Stage",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(46, 58, 74),
			create("Frame")({
				Name = "Floor",
				Position = UDim2.fromScale(0, 0.55),
				Size = UDim2.fromScale(1, 0.45),
				BackgroundColor3 = Color3.fromRGB(92, 84, 70),
				BorderSizePixel = 0,
			}),
		})
		swapAll(stage)

		if moment == "Goal" then
			local goal = Screens.Goal()
			moveOver(stage, "TutorialGoal")
			task.delay(0.2, function()
				goal.Set("FIND BRAVO")
			end)
			return stage
		end

		-- The abilities column's first card, where the HUD keeps the Decoy's.
		local card = Components.Card({ Accent = DECOY_PINK, Band = 35 }, {
			Name = "Decoy",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -40, 0, 560),
			Size = UDim2.fromOffset(150, 150),
			ZIndex = 5,
			Components.Picture(EIcons.AbilityDecoy, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.45),
				Size = Components.PictureBox(100),
				ZIndex = 6,
			}),
		})
		card.Parent = stage
		local spotlight = Spotlight.New(52)
		moveOver(stage, "Spotlight")
		task.delay(0.2, function()
			spotlight.Focus(card, DECOY_PINK, "THROW THE DECOY")
		end)
		return stage
	end,
}
