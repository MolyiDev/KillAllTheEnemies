-- Every title (TitlesCore) as TitleText draws it, on the locker panel's dark, its clock running, for rur:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Titles.story.luau --viewport 1920x1080 --scale 1 --background 20,16,36 --time 1.5 --dir <out>
-- Moment: All (every title at the list's size, three columns), Big (a big size, the Epic and better), Still (All with
-- the clock standing, as a still tier draws them), Stop (Big, stopped 1 s in as a head tag the camera leaves is: the
-- light and the particles fade out where they stand), Hardest (the hardest achievements' six, as a head tag draws them),
-- Donors (the donation tiers' six, the same).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local TitleText = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TitleText)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)

local create = vide.create
local source = vide.source

local RARITY_ORDER = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6 }

-- The group-owned images 403 offline: the crests' pictures and the medal, from what they were made of.
local RENDERED = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/"
local SWAPS = { [Icons.MEDAL] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/hud/Medal.png" }
for page, name in
	{ "Gem", "Potion", "Pointer", "UpArrow", "SurvivorVest", "BossSigil", "ClassLich", "AuraLichWhite", "WaveTally" }
do
	SWAPS[Icons.Pictures[name].Image] = `{RENDERED}Pictures{page}.png`
end
local function swapped(root: Instance): Instance
	for _, instance in root:GetDescendants() do
		local path = if instance:IsA("ImageLabel") then SWAPS[instance.Image] else nil
		if path then (instance :: ImageLabel).Image = path end
	end
	return root
end

return {
	vide = vide,
	controls = {
		Moment = { "All", "Big", "Still", "Stop", "Hardest", "Donors" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local clock = source(0)
		local isAnimated = source(true)
		local start = os.clock()
		local connection = if moment ~= "Still"
			then RunService.Heartbeat:Connect(function()
				local t = os.clock() - start
				if moment == "Stop" and t >= 1 then
					isAnimated(false)
					return
				end
				clock(t)
			end)
			else nil

		local isDonors = moment == "Donors"
		local isHardest = moment == "Hardest" or isDonors
		local isBig = moment == "Big" or moment == "Stop"
		local size = if isHardest then 78 elseif isBig then 54 else 34
		local columns = if isBig or isHardest then 2 else 3
		local step = if isHardest
			then Vector2.new(900, 300)
			elseif isBig then Vector2.new(900, 112)
			else Vector2.new(620, 76)
		local entries = {}
		for _, entry in TitlesCore.TITLES do
			if isDonors and entry.Goal.Kind ~= "Donated" then continue end
			if moment == "Hardest" and not entry.Look.Crest then continue end
			if not isBig or RARITY_ORDER[entry.Rarity] >= 4 then table.insert(entries, entry) end
		end

		local labels = {}
		for index, entry in entries do
			local column = (index - 1) % columns
			local row = (index - 1) // columns
			labels[index] = create("Frame")({
				Name = entry.Name,
				Position = UDim2.fromOffset(60 + column * step.X, 40 + row * step.Y),
				Size = UDim2.fromOffset(step.X - 20, step.Y - 12),
				BackgroundColor3 = Color3.fromRGB(28, 22, 50),
				BorderSizePixel = 0,
				create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
				TitleText.Build({
					Title = entry,
					TextSize = size,
					Clock = clock,
					IsAnimated = isAnimated,
				}, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
				}),
			})
		end

		return swapped(create("Frame")({
			Name = "Titles",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			labels,
			vide.cleanup(function()
				if connection then connection:Disconnect() end
			end),
		}))
	end,
}
