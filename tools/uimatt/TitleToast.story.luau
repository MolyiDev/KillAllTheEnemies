-- The toast a title just won comes in on (TitleToastController/Toast), with a fixed state, for rur:
--   rur-native sequence --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/TitleToast.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 \
--     --from 0 --to 3 --fps 30 --controls '{"Moment": "Enter"}' --dir <out>
-- Moment: Enter (Legend, with two more, comes in 0.2 s in), Mythic (Riptide alone), Long (Quartermaster, shrunk to
-- fit), Wear (Hexmaster comes in, WEAR pressed 1.8 s in: it lifts away), Close (Survivor comes in, the X 1.8 s in).
-- Size: Desk, Phone (the page scale a phone held sideways draws it at, a third).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Toast = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.TitleToastController.Toast)

local source = vide.source

local SHOW_AT = 0.2
local ANSWER_AT = 1.8
local SWAPS = {
	[Icons.MEDAL] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/hud/Medal.png",
	[Icons.SHOWCASE] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/hud/Showcase.png",
	[Icons.Pictures.AuraLichWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures8.png",
	[Icons.Pictures.ClassLich.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures7.png",
	[Icons.Pictures.BossSigil.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures6.png",
	[Icons.IMAGE] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/hud/Icons.png",
}
for page, image in BakedLooks.Pages do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage{page}.png`
end

local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
			local path = SWAPS[instance.Image]
			if path then instance.Image = path end
		end
	end
	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

local TITLE = { Enter = 25, Mythic = 37, Long = 31, Wear = 32, Close = 3, Hardest = 42 }

return {
	vide = vide,
	controls = {
		Moment = { "Enter", "Mythic", "Long", "Wear", "Close", "Hardest" },
		-- Phone: the page scale a phone held sideways draws it at (360 of 1080), on this canvas.
		Size = { "Desk", "Phone" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local start = UiClock.Now()
		local state = {
			Scale = source(if props.controls.Size() == "Phone" then 1 / 3 else 1),
			Now = source(start),
			Title = source(TITLE[moment]),
			More = source(if moment == "Enter" then 2 else 0),
			ShownAt = source(-math.huge),
			GoneAt = source(-math.huge),
			Answer = source(""),
			RightMargin = source(nil),
		}
		local phase = 0
		local connection = RunService.Heartbeat:Connect(function()
			local now = UiClock.Now()
			state.Now(now)
			if phase == 0 and now >= start + SHOW_AT then
				phase = 1
				state.ShownAt(now)
			elseif phase == 1 and now >= start + ANSWER_AT and (moment == "Wear" or moment == "Close") then
				phase = 2
				vide.batch(function()
					state.Answer(moment)
					state.GoneAt(now)
				end)
			end
		end)
		local gui = Toast.Build(state, {
			Wear = function() end,
			Close = function() end,
		})
		local root = vide.create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
		})
		for _, child in gui:GetChildren() do
			child.Parent = root
		end
		gui:Destroy()
		root.Destroying:Connect(function()
			connection:Disconnect()
		end)
		swapImages(root)
		return root
	end,
}
