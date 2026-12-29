-- The lobby's notice at the top (LobbyController/TopNotice), every kind, for rur:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> --story tools/uimatt/TopNotice.story.luau \
--     --viewport 1920x1080 --scale 1 --background 14,14,34 --time 1.5 --controls '{"Moment":"Locked"}' --dir <out>
-- Moment: a kind (it drops in at 0.2 s), Again (Locked, asked for again at 1 s: it shakes), Leave (gone at 1 s), All (every
-- kind down the page, at rest), for `rur-native sequence`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local TopNotice = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.TopNotice)

local source, create = vide.source, vide.create
local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local LINES = {
	{ "Locked", "Defeat the second boss on Nightmare to play Hell" },
	{ "PadsFull", "Try again in a moment." },
	{ "FriendsOnly", "Only the host's friends can join this party." },
	{ "Vote", "Press a mission to vote for it." },
	{ "TimeUp", "The pad is free again." },
	{ "Closed", "The Web of Fortune is closed for now." },
	{ "Note", "Someone is setting up this party." },
}
local SWAPS = {}
local PAGES = { Gem = 1, Potion = 2, Pointer = 3, UpArrow = 4, SurvivorVest = 5 }
for name, page in PAGES do
	SWAPS[Icons.Pictures[name].Image] = `{ROOT}rendered/Pictures{page}.png`
end
for page, image in BakedLooks.Pages do
	SWAPS[image] = `{ROOT}baked/BakedPage{page}.png`
end

local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if not (instance:IsA("ImageLabel") or instance:IsA("ImageButton")) then return end
		local image = instance :: ImageLabel
		local function apply()
			local path = SWAPS[image.Image]
			if path then image.Image = path end
		end
		apply()
		image:GetPropertyChangedSignal("Image"):Connect(apply)
	end
	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

return {
	vide = vide,
	controls = {
		Moment = { "Locked", "PadsFull", "FriendsOnly", "Vote", "TimeUp", "Closed", "Note", "Again", "Leave", "All" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local start = os.clock()
		local now = source(start)
		local states = {}
		local function stateOf(kind: string, text: string)
			local state = {
				Now = now,
				Scale = source(1),
				-- A phone's top bar, lower than the Gems counter's row: the card at its least top.
				TopInset = source(159),
				IsBare = source(false),
				IsCovered = source(false),
				TopbarRoom = source(0),
				TopbarRoomRight = source(0),
				Notice = source({ Kind = kind, Text = text }),
				NoticeAt = source(if moment == "All" then start - 10 else start + 0.2),
				NoticeAskedAt = source(if moment == "Again" then start + 1 else -math.huge),
				NoticeGoneAt = source(0),
			}
			table.insert(states, state)
			return state
		end
		local cards = {}
		for index, line in LINES do
			if
				moment ~= "All"
				and line[1] ~= moment
				and not (index == 1 and (moment == "Again" or moment == "Leave"))
			then
				continue
			end
			table.insert(
				cards,
				create("Frame")({
					Position = UDim2.fromOffset(0, if moment == "All" then 20 + (index - 1) * 140 else 58),
					Size = UDim2.new(1, 0, 0, 140),
					BackgroundTransparency = 1,
					TopNotice.Build(stateOf(line[1], line[2]), function(): number
						return 0
					end),
				})
			)
		end
		local root = create("Frame")({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, cards })
		swapImages(root)
		local connection = RunService.Heartbeat:Connect(function()
			local clock = os.clock()
			if moment == "Leave" and clock >= start + 1 then states[1].NoticeGoneAt(start + 1) end
			now(clock)
		end)
		vide.cleanup(function()
			connection:Disconnect()
		end)
		return root
	end,
}
