-- The stall's name plates (StallController/Goods' newName): each good's name lettered on its tag's board, a 2 x 0.62
-- stud canvas at 110 px a stud, over the tag's face as the stands paint it (Assets/models/TraderRobot/Stands/stands.py:
-- a gold frame, the cream field one pixel under its top and two over its foot, its first row the frame's shade). Old is
-- the first sizing (by an advance guessed a letter, centred on the board), New the game's now (Goods.NameFit). For rur:
--   rur-native render --headless --offline --rojo <game.project.json without its comments> \
--     --story tools/uimatt/StallPlates.story.luau --viewport 1500x1000 --scale 1 --time 1.5 \
--     --controls '{"Moment": "New"}' --dir <out>
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local WorldWords = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldWords)
local NameFit = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.StallController.NameFit)

local create = vide.create

local CANVAS = Vector2.new(2, 0.62) * 110
local SHOWN = 3
local NAMES = {
	{ "GOBLIN BOOT", Theme.Rarities.Rare.Accent },
	{ "FLEA JAR", Theme.Rarities.Epic.Accent },
	{ "IMP BOMB", Theme.Rarities.Common.Accent },
	{ "POTION TOSS", Theme.Rarities.Rare.Accent },
	{ "MIDNIGHT RIDE", Theme.Rarities.Legendary.Accent },
	{ "DICE", Theme.Rarities.Epic.Accent },
	{ "CORPSE LANCE", Theme.Rarities.Mythic.Accent },
	{ "HUNTER'S TALLY", Theme.Rarities.Uncommon.Accent },
}

-- The tag's face as painted, in the board's px: the field (its shaded first row apart) inside the gold frame.
local function face(parent: Instance)
	local px = 110 / 8
	local fieldTop = math.round(CANVAS.Y / 2 - (0.575 - 0.32) * 110)
	local fieldFoot = math.round(CANVAS.Y / 2 + (0.32 - 0.13) * 110)
	local side = math.round((CANVAS.X - 1.69 * 110) / 2)
	create("Frame")({
		Name = "Gold",
		Position = UDim2.fromOffset(side - math.round(px), fieldTop - math.round(px)),
		Size = UDim2.fromOffset(CANVAS.X - 2 * side + 2 * math.round(px), fieldFoot - fieldTop + 3 * math.round(px)),
		BackgroundColor3 = Color3.fromRGB(232, 170, 40),
		BorderSizePixel = 0,
		Parent = parent,
	})
	create("Frame")({
		Name = "Field",
		Position = UDim2.fromOffset(side, fieldTop),
		Size = UDim2.fromOffset(CANVAS.X - 2 * side, fieldFoot - fieldTop),
		BackgroundColor3 = Color3.fromRGB(238, 236, 228),
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = parent,
	})
	create("Frame")({
		Name = "Shade",
		Position = UDim2.fromOffset(side, fieldTop),
		Size = UDim2.fromOffset(CANVAS.X - 2 * side, math.round(px)),
		BackgroundColor3 = Color3.fromRGB(205, 200, 188),
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = parent,
	})
end

return {
	vide = vide,
	controls = {
		Moment = { "New", "Old" },
	},
	story = function(props)
		local isNew = props.controls.Moment() == "New"
		local stage = create("Frame")({
			Name = "Stage",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(40, 44, 60),
		})
		for index, entry in NAMES do
			local name, accent = entry[1], entry[2]
			local column, row = (index - 1) % 2, (index - 1) // 2
			local board = create("Frame")({
				Name = name,
				Position = UDim2.fromOffset(40 + column * (CANVAS.X * SHOWN + 40), 30 + row * (CANVAS.Y * SHOWN + 30)),
				Size = UDim2.fromOffset(CANVAS.X, CANVAS.Y),
				BackgroundColor3 = Color3.fromRGB(30, 30, 40),
				BorderSizePixel = 0,
				create("UIScale")({ Scale = SHOWN }),
				Parent = stage,
			})
			face(board)
			local size, lift
			if isNew then
				size, lift = NameFit.Fit(name)
			else
				local room = CANVAS.X * 0.9
				size, lift = math.min(34, math.floor(room / (#name * 0.62))), 0
			end
			local words = WorldWords.new({ Name = "Name", Size = size, MaxWidth = CANVAS.X * NameFit.ROOM, ZIndex = 5 })
			words.Root.AnchorPoint = Vector2.new(0.5, 0.5)
			words.Root.Position = UDim2.new(0.5, 0, 0.5, -lift)
			words.Root.ZIndex = 10
			words.Root.Parent = board
			words.Accent(accent)
			words.Set(name)
			words.Show()
		end
		return stage
	end,
}
