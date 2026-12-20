-- An upgrade card's face (Utils/upgradeCard's Front, on the upgrade pod's faces and the stall) while its pod is hot:
-- HOT +1 at its top left, the fuse along its foot. Each card's canvas is drawn at its SurfaceGui's pixel size:
--   ./render.sh <tree> UpgradeCardHot game 1300x700 1 '' <out.png>
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local upgradeCard = require(StarterPlayer.StarterPlayerScripts.Client.Utils.upgradeCard)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)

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

return {
	vide = vide,
	story = function()
		local stage = create("Frame")({
			Name = "Stage",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(40, 44, 60),
		})
		swapAll(stage)
		local upgrades = DataCore.Upgrades.All
		for index, rarity in { 3, 4 } do
			local upgrade = upgrades[index]
			local state = {
				Id = source(upgrade.Id),
				Level = source(1),
				Rarity = source(rarity),
				IsRevealed = source(true),
				Hover = source(0),
				GlareAt = source(0),
				Shade = source(0),
				Flash = source(0),
				IsPadHeld = source(false),
				Heat = source(0.6),
				HotSeconds = source(20),
			}
			vide.mount(function()
				return create("Frame")({
					Name = `Card{index}`,
					Position = UDim2.fromOffset(40 + (index - 1) * (upgradeCard.CANVAS.X + 40), 40),
					Size = UDim2.fromOffset(upgradeCard.CANVAS.X, upgradeCard.CANVAS.Y),
					BackgroundTransparency = 1,
					upgradeCard.Front(state),
				})
			end, stage)
		end
		return stage
	end,
}
