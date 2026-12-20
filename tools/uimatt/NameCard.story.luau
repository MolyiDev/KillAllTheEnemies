-- The name card a boss's intro and the tutorial's station present a name with (UI/NameCard), for rur, over a frame of
-- the scene it plays over, in its letterbox: each look comes in at 0.3 s and goes at 3.0 s.
--   rur-native sequence --headless --offline --rojo <game.project.json without its comments> \
--     --story tools/uimatt/NameCard.story.luau --viewport 1920x1080 --scale 1 --from 0 --to 3.6 --fps 60 \
--     --controls '{"Look": "Impact", "Who": "TRex"}' --dir <out>
-- Look: NameCard.LOOKS (Impact every boss's and the commander's, Split the Spider Queen's: BossIntroController's
-- STYLES). Who: TRex, Spider (their intros' names and colours), Commander (the station's: the player's name, gold).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local NameCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.NameCard)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)

local create = vide.create

local SHOW_AT = 0.3
local OUT_AT = 3.0
local BACKDROPS = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/name_card/backdrops/"

local WHO = {
	TRex = {
		Name = "Skeleton T-Rex",
		Role = "The Bone Tyrant",
		Color = Color3.fromRGB(90, 255, 140),
		Backdrop = "TRex.png",
		Bars = 0.125,
		CentreY = 0.68,
	},
	Spider = {
		Name = "Spider Queen",
		Role = "Mother of the Hollow Nest",
		Color = Color3.fromRGB(255, 58, 42),
		Backdrop = "Spider.png",
		Bars = 0.125,
		CentreY = 0.68,
	},
	Commander = {
		Name = "Molyi",
		Role = "Commander",
		Color = Color3.fromRGB(255, 190, 70),
		Backdrop = "Station.png",
		Bars = 0.1,
		CentreY = 0.58,
	},
}

return {
	vide = vide,
	controls = {
		Look = NameCard.LOOKS,
		Who = { "TRex", "Spider", "Commander" },
	},
	story = function(props)
		local look = props.controls.Look()
		local who = WHO[props.controls.Who()]
		local start = UiClock.Now()

		local root = create("Frame")({
			Name = "Stage",
			BackgroundColor3 = Color3.new(0, 0, 0),
			Size = UDim2.fromScale(1, 1),
			create("ImageLabel")({
				Name = "Scene",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				Image = BACKDROPS .. who.Backdrop,
				ScaleType = Enum.ScaleType.Crop,
				ZIndex = 0,
			}),
			create("Frame")({
				Name = "Top",
				BackgroundColor3 = Color3.new(0, 0, 0),
				BorderSizePixel = 0,
				Size = UDim2.fromScale(1, who.Bars),
				ZIndex = 30,
			}),
			create("Frame")({
				Name = "Bottom",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				BackgroundColor3 = Color3.new(0, 0, 0),
				BorderSizePixel = 0,
				Size = UDim2.fromScale(1, who.Bars),
				ZIndex = 30,
			}),
		})

		local card = NameCard.new(look, 5, who.CentreY)
		card.Set(who.Name, who.Role, who.Color)
		card.Root.Parent = root

		local connection = RunService.Heartbeat:Connect(function()
			local elapsed = UiClock.Now() - start
			card.Step(elapsed - SHOW_AT, if elapsed >= OUT_AT then elapsed - OUT_AT else nil)
		end)
		root.Destroying:Connect(function()
			connection:Disconnect()
		end)
		return root
	end,
}
