-- The panel a trip home ends on (Utils/extractedPanel) for rur, over the black it stands on, played from its start:
-- Extracted (800 run Gems, +30% 240, a mission's 200 and its armor roll missed, a squad of two), ArmorWon (the roll
-- gives the Bravo Vest, the pack owned before it), ArmorLast (it gives the last piece), NoMission (no mission done), MissionLeft (home
-- with the run's mission not done, its prize left behind), Voted (this player voted PLAY AGAIN), Tutorial (the
-- tutorial's results).
--   Assets/ui/extracted/render.sh [Moment ...]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local escapeWords = require(StarterPlayer.StarterPlayerScripts.Client.Utils.escapeWords)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local extractedPanel = require(StarterPlayer.StarterPlayerScripts.Client.Utils.extractedPanel)

-- Group-owned pictures and gloss pages 403 offline: each from its file.
local ASSETS = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local PAGE_IDS = {
	"85673167496481",
	"96140807370315",
	"81313763264652",
	"97937910191948",
	"136796484204697",
	"84093583395783",
	"124492245905449",
	"110939464584434",
	"71967892150721",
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
local SWAPS = {
	[Icons.IMAGE] = ASSETS .. "hud/Icons.png",
	[Icons.SHOWCASE] = ASSETS .. "hud/Showcase.png",
	[Icons.SHOWCASE_FLOOR] = ASSETS .. "hud/ShowcaseFloor.png",
	["rbxassetid://131076345923453"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/effects/pistol/soft.png",
}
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
	controls = {
		Moment = {
			"Extracted",
			"Escaped",
			"ArmorWon",
			"ArmorLast",
			"NoMission",
			"MissionLeft",
			"Voted",
			"Friends",
			"FirstTime",
			"Tutorial",
		},
	},
	story = function(props)
		local stage = Instance.new("Frame")
		stage.Name = "Stage"
		stage.Size = UDim2.fromScale(1, 1)
		stage.BackgroundColor3 = Color3.new(0, 0, 0)
		stage.BorderSizePixel = 0
		swapAll(stage)
		extractedPanel.Host = stage
		local moment = props.controls.Moment()
		-- The same where a run goes on past wave 20 (Utils/escapeWords).
		escapeWords.IsOn = moment == "Escaped"
		local close
		if moment == "Tutorial" then
			-- Data/Missions/Crystals' fields the panel reads (a story cannot require DataCore), its picture from its file.
			close = extractedPanel.Tutorial(
				{ "REYES", "KANE", "MIRA", "DOC" },
				{
					Title = { "BREAK THE", "CRYSTALS" },
					Accent = Color3.fromRGB(226, 110, 255),
					Count = 6,
				} :: any,
				70,
				5
			)
		else
			local panel
			local hasVoted = moment == "Voted"
			local function tell()
				panel.Set(os.clock() + 20, if hasVoted then 1 else 0, 2, hasVoted)
			end
			panel = extractedPanel.Extracted(
				{
					RunGems = 800,
					FriendGems = if moment == "Friends" then 73 else 0,
					Bonus = 240,
					Share = 0.3,
					Mission = if moment == "NoMission" or moment == "MissionLeft" then 0 else 200,
					Snacks = if moment == "FirstTime" then 1 else 0,
					IsMissionLeft = moment == "MissionLeft",
					Wave = 21,
					Kills = 1384,
					Seconds = 820,
					Bosses = 2,
					TotalGems = 16365,
					Armor = if moment == "NoMission" or moment == "MissionLeft"
						then nil
						else {
							Pieces = EquipmentCore.MISSION_PIECES,
							Owned = if moment == "ArmorLast"
								then {
									[EEquipmentIds.BravoHelmet] = true,
									[EEquipmentIds.BravoVest] = true,
									[EEquipmentIds.BravoPack] = true,
								}
								else { [EEquipmentIds.BravoPack] = true },
							Won = if moment == "ArmorWon"
								then DataCore.Equipment.ById[EEquipmentIds.BravoVest]
								elseif moment == "ArmorLast" then DataCore.Equipment.ById[EEquipmentIds.BravoBoots]
								else nil,
						},
				},
				55,
				{
					PlayAgain = function()
						hasVoted = true
						tell()
					end,
					Lobby = function() end,
				}
			)
			tell()
			close = panel.Close
		end
		stage.Destroying:Connect(function()
			close()
			extractedPanel.Host = nil
		end)
		return stage
	end,
}
