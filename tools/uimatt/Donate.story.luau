-- The donate screen (LeaderboardController's Donate) for rur, over a dim lobby:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Donate.story.luau --viewport 1920x1080 --scale 1 --time 2 --controls '{"Moment": "Rest"}' --dir <out>
-- Moment: Rest (open and settled, 1,250 Robux given, #4), Asking (PATRON's dialog up 0.2 s in), Thanked (HERO thanked
-- 0.2 s in), New (nothing given yet), Shut (shut 1 s in), for `rur-native sequence`.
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
-- Every icon page in order (Assets/ui/rendered/asset_ids.json): copy it again after a re-upload.
local ATLASES = {
	"rbxassetid://121967489305929",
	"rbxassetid://96140807370315",
	"rbxassetid://120452785674769",
	"rbxassetid://97937910191948",
	"rbxassetid://136796484204697",
	"rbxassetid://84093583395783",
	"rbxassetid://124492245905449",
	"rbxassetid://110939464584434",
	"rbxassetid://123382832179720",
	"rbxassetid://106001678436389",
	"rbxassetid://94213135048917",
	"rbxassetid://73715466579800",
	"rbxassetid://80030088780804",
	"rbxassetid://72418632004776",
	"rbxassetid://94728833857317",
	"rbxassetid://121447225157294",
	"rbxassetid://122625634773757",
	"rbxassetid://73951815601084",
	"rbxassetid://134861248750456",
	"rbxassetid://87763500382864",
	"rbxassetid://108850650796149",
	"rbxassetid://74542517321175",
	"rbxassetid://70483376711172",
	"rbxassetid://114028088743584",
	"rbxassetid://90769743281169",
	"rbxassetid://77396872679025",
	"rbxassetid://87894777857842",
	"rbxassetid://109484001618429",
	"rbxassetid://81971047642332",
	"rbxassetid://131435511215708",
	"rbxassetid://74353764744934",
}
local SWAPS = {
	[Icons.IMAGE] = ROOT .. "hud/Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "hud/PanelTexture.png",
	[BakedLooks.Pages[1]] = ROOT .. "baked/BakedPage1.png",
}
for index, image in ATLASES do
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
		Moment = { "Rest", "Asking", "Thanked", "New", "Shut" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local start = os.clock()
		local state: Donate.TState = {
			Scale = source(1),
			Now = source(start),
			IsOpen = source(true),
			ToggledAt = source(if moment == "Rest" or moment == "New" then start else start - 10),
			Asking = source(0),
			AskedAt = source(-math.huge),
			Thanked = source(0),
			ThankedAt = source(-math.huge),
			Total = source(if moment == "New" then 0 else 1250),
			Rank = source(if moment == "New" then 0 else 4),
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
