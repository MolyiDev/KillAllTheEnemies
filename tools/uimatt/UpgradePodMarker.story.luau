-- The upgrade pod's marker (UpgradePickController's BillboardGui over the pod) for rur: its content drawn in a Frame of
-- the billboard's pixel size (240 x 84) over a stand-in of the pod's top, twice: hot (x2, HOT 12) and cooled (x1, 12s).
-- A copy of the controller's marker as this tree has it (the controller cannot be required offline), whole: the frame
-- that folds it away while something covers it is left out:
--   ./render.sh <tree> UpgradePodMarker game 900x400 1 '' <out.png>
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local upgradePodPieces = require(StarterPlayer.StarterPlayerScripts.Client.Utils.upgradePodPieces)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)

local create = vide.create
local source = vide.source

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
-- Every rendered picture page by its number (the lettered pictures' baked under-layers are on the late ones).
for index, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures{index}.png`
end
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
local function content(marker): { any }
	local now = source(UiClock.Now())
	local slamAt = source(-math.huge)
	return {
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
		}),
		Lettered.Words({
			Text = function()
				return `x{marker.Owed()} UPGRADES`
			end,
			Size = 30,
			Color = Theme.Palette.Gold,
			IsLeaning = true,
			LayoutOrder = 1,
		}),
		create("Frame")({
			Name = "Hot",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(0, 30),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			Visible = marker.IsHot,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 4),
			}),
			Lettered.Picture({
				Picture = EIcons.Hot,
				Longest = 30,
				LetterSize = 26,
				Color = upgradePodPieces.Palette.Hot,
				IsLeaning = true,
				IsLetter = true,
				LayoutOrder = 1,
			}),
			Lettered.Words({
				Text = function()
					return `HOT {marker.Seconds()}`
				end,
				Size = 26,
				Color = upgradePodPieces.Palette.Hot,
				IsLeaning = true,
				Clock = now,
				SlamAt = slamAt,
				LayoutOrder = 2,
			}),
		}),
		Lettered.Words({
			Text = function()
				return `{marker.Seconds()}s`
			end,
			Size = 26,
			Color = Theme.Palette.Grey,
			IsLeaning = true,
			LayoutOrder = 3,
			Visible = function()
				return not marker.IsHot()
			end,
		}),
	}
end

return {
	vide = vide,
	story = function()
		local stage = create("Frame")({
			Name = "Stage",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(96, 118, 140),
		})
		swapAll(stage)
		for index, spec in { { 2, true }, { 1, false } } do
			local marker = {
				Owed = source(spec[1]),
				IsHot = source(spec[2]),
				Seconds = source(12),
				Punch = source(0),
			}
			local x = 90 + (index - 1) * 420
			-- The pod's top under it, as far below as the billboard's 3.2 studs put it at a middle distance.
			create("Frame")({
				Name = "Pod",
				Position = UDim2.fromOffset(x + 60, 230),
				Size = UDim2.fromOffset(120, 170),
				BackgroundColor3 = Color3.fromRGB(226, 230, 238),
				BorderSizePixel = 0,
				Parent = stage,
				create("Frame")({
					Position = UDim2.fromOffset(0, 26),
					Size = UDim2.new(1, 0, 0, 14),
					BackgroundColor3 = Color3.fromRGB(245, 162, 24),
					BorderSizePixel = 0,
				}),
			})
			vide.mount(function()
				return create("Frame")({
					Name = "UpgradePodMarker",
					Position = UDim2.fromOffset(x, 130),
					Size = UDim2.fromOffset(240, 84),
					BackgroundTransparency = 1,
					ZIndex = 5,
					content(marker),
				})
			end, stage)
		end
		return stage
	end,
}
