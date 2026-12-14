-- The rest after a boss (RestController's Panel) over a stand-in arena, two of a squad of three picked.
--   rur-native render --headless --offline --rojo .game.plain.project.json --story tools/uimatt/Rest.story.luau \
--     --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1 --dir <out>
-- Moment: Open (dropping in), Rest (settled, nothing picked), Picked (EXTRACT picked here), Paused. REST and its
-- countdown are the HUD's wave plate: Hud.story's Rest* moments.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Panel = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.RestController.Panel)
local RestCore = require(ReplicatedStorage.Shared.Core.RestCore)

local create = vide.create
local source = vide.source
local EChoices = RestCore.EChoices

-- Group-owned pictures 403 offline: each atlas page from its file.
local RENDERED = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/"
local PAGES = {
	["rbxassetid://121967489305929"] = "Pictures1.png",
	["rbxassetid://103977304531430"] = "Pictures2.png",
	["rbxassetid://120452785674769"] = "Pictures3.png",
	["rbxassetid://97937910191948"] = "Pictures4.png",
	["rbxassetid://91545896495335"] = "Pictures5.png",
	["rbxassetid://84093583395783"] = "Pictures6.png",
	["rbxassetid://87745576291229"] = "Pictures7.png",
	["rbxassetid://110939464584434"] = "Pictures8.png",
	["rbxassetid://114057637707271"] = "Pictures9.png",
	["rbxassetid://129454919232236"] = "Pictures10.png",
	["rbxassetid://81714222981777"] = "Pictures11.png",
	["rbxassetid://74447050121436"] = "Pictures12.png",
	["rbxassetid://134556293931407"] = "Pictures18.png",
	["rbxassetid://85129695341717"] = "Pictures19.png",
}

local function swap(root: Instance)
	for _, instance in root:GetDescendants() do
		if instance:IsA("ImageLabel") and PAGES[instance.Image] then
			instance.Image = RENDERED .. PAGES[instance.Image]
		end
	end
end

return {
	vide = vide,
	controls = {
		Moment = { "Open", "Rest", "Picked", "Paused" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local t = os.clock()
		local isOpen = moment == "Open"
		local isPicked = moment == "Picked" or moment == "Paused"
		local state: Panel.TState = {
			Now = source(t),
			IsUp = source(true),
			UpAt = source(if isOpen then t - 0.18 else t - 5),
			DownAt = source(-math.huge),
			IsPaused = source(moment == "Paused"),
			CanPause = source(true),
			Bosses = source(1),
			MyChoice = source(if isPicked then EChoices.Extract else EChoices.None),
			PickedAt = source(if moment == "Picked" then t - 0.12 else t - 5),
			Counts = source(
				if isPicked then { [EChoices.Extract] = 1, [EChoices.Continue] = 1 } else { [EChoices.Continue] = 1 }
			),
			CountedAt = source({}),
			Squad = source(3),
		}
		local actions: Panel.TActions = {
			Pick = function() end,
			Pause = function() end,
		}
		local scale = create("UIScale")({ Scale = 1 })
		local root = Panel.Build(state, actions, scale)
		local bench = create("Frame")({
			Name = "Bench",
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundColor3 = Color3.fromRGB(59, 66, 87),
			root,
		})
		swap(bench)
		return bench
	end,
}
