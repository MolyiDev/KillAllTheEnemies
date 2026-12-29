-- The donate screen (LeaderboardController's Donate) for rur, over a dim lobby:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Donate.story.luau --viewport 1920x1080 --scale 1 --time 2 --controls '{"Moment": "Rest"}' --dir <out>
-- Moment: Rest (open and settled, 1,250 Robux given, #4), Asking (PATRON's dialog up 0.2 s in), Thanked (HIGH ROLLER
-- thanked 0.2 s in), New (nothing given yet), Shut (shut 1 s in), Top (the #1 donor, every tier reached), Open (opening:
-- the pillars rise, the rewards come in, the shades drop), for `rur-native sequence`. Hover: a pillar's index (0 none),
-- its title and bill put on the tag as the hand would.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Donate = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LeaderboardController.Donate)

local source = vide.source
local create = vide.create

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local SWAPS = {
	[Icons.IMAGE] = ROOT .. "hud/Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "hud/PanelTexture.png",
	[BakedLooks.Pages[1]] = ROOT .. "baked/BakedPage1.png",
}
-- The rendered pages as the game has them now (a list copied here went stale as pages were added).
for index, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `{ROOT}rendered/Pictures{index}.png`
end
local MOMENT_AT = 0.2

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

return {
	vide = vide,
	controls = {
		Moment = { "Rest", "Asking", "Thanked", "New", "Shut", "Top", "Open" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local start = os.clock()
		local state: Donate.TState = {
			Scale = source(1),
			Now = source(start),
			IsOpen = source(true),
			ToggledAt = source(if moment == "Rest" or moment == "New" or moment == "Open" then start else start - 10),
			Asking = source(0),
			AskedAt = source(-math.huge),
			Thanked = source(0),
			ThankedAt = source(-math.huge),
			Total = source(if moment == "New" then 0 elseif moment == "Top" then 1250000 else 1250),
			Rank = source(if moment == "New" then 0 elseif moment == "Top" then 1 else 4),
			Name = "Molyi",
			Public = source({ Level = 37, ClassId = 1, Kills = 18240, BestWave = 64, Gems = 0, Title = 0 }),
			IsVip = source(true),
			Mark = source(nil),
		}
		local isDone = false
		RunService.Heartbeat:Connect(function()
			local now = os.clock()
			state.Now(now)
			if isDone or now < start + MOMENT_AT then return end
			isDone = true
			if moment == "Asking" then
				state.Asking(4)
				state.AskedAt(now)
			elseif moment == "Thanked" then
				state.Thanked(5)
				state.ThankedAt(now)
			elseif moment == "Shut" then
				state.IsOpen(false)
				state.ToggledAt(start + 1)
			end
		end)

		local root = create("Frame")({
			Name = "Root",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(46, 50, 66),
			Donate.Build(state, { Close = function() end, Ask = function() end }),
		})
		swapImages(root)
		return root
	end,
}
