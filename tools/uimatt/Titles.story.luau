-- Every title (TitlesCore) as TitleText draws it, on the locker panel's dark, its clock running, for rur:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Titles.story.luau --viewport 1920x1080 --scale 1 --background 20,16,36 --time 1.5 --dir <out>
-- Moment: All (every title at the list's size, three columns), Big (a big size, the Epic and better), Still (All with
-- the clock standing, as a still tier draws them), Stop (Big, stopped 1 s in as a head tag the camera leaves is: the
-- light and the particles fade out where they stand).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local TitleText = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TitleText)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)

local create = vide.create
local source = vide.source

local RARITY_ORDER = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6 }

return {
	vide = vide,
	controls = {
		Moment = { "All", "Big", "Still", "Stop" },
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

		local isBig = moment == "Big" or moment == "Stop"
		local size = if isBig then 54 else 34
		local columns = if isBig then 2 else 3
		local step = if isBig then Vector2.new(900, 112) else Vector2.new(620, 76)
		local entries = {}
		for _, entry in TitlesCore.TITLES do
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

		return create("Frame")({
			Name = "Titles",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			labels,
			vide.cleanup(function()
				if connection then connection:Disconnect() end
			end),
		})
	end,
}
