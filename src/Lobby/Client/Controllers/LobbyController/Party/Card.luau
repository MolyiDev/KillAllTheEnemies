--!nonstrict
-- A party's mission as the queue shows it, over the pods: its picture, place, name, goal and what it pays at the party's
-- difficulty, on its colour.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local Parts = require(script.Parent.Parts)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Label = Parts.Label

-- Px at 1080, from the card's top left.
local Layout = table.freeze({
	SIZE = Vector2.new(640, 262),
	TAG = 32,
	TAG_TEXT = 21,
	NAME_Y = 60,
	NAME_STEP = 44,
	NAME_TEXT = 46,
	GOAL_Y = 158,
	GOAL_TEXT = 22,
	PICTURE = 266,
	PICTURE_X = -122,
	PICTURE_Y = 92,
	PRIZES_Y = 198,
	PRIZES_HEIGHT = 46,
	PRIZE_X = 132,
	PRIZE_STEP = 170,
})

local Card = {}

Card.SIZE = Layout.SIZE

-- `mission` and `difficulty` (a MapsCore.DIFFICULTIES index) are sources, as is whether it is for friends only; `slide`
-- and `hidden` bring its words in as every title comes (ScreenMotion.Title), and `sheen` is the light crossing it.
function Card.Build(
	spec: {
		Mission: () -> TData.TMission,
		Difficulty: () -> number,
		IsFriendsOnly: () -> boolean,
		Slide: () -> number,
		Hidden: () -> number,
		Sheen: () -> number,
	},
	props: { [any]: any }
): Frame
	local mission = spec.Mission
	local size = Layout.SIZE
	local difficulty = derive(function(): string
		return MapsCore.DIFFICULTIES[spec.Difficulty()] or MapsCore.DIFFICULTIES[1]
	end)
	local accent = derive(function(): Color3
		return mission().Accent
	end)
	local function line(
		name: string,
		y: number,
		textSize: number,
		text: () -> string,
		extra: { [any]: any }?
	): TextLabel
		return Label({
			Name = name,
			Position = function()
				return UDim2.fromOffset(22 + math.round(spec.Slide()), y)
			end,
			Size = UDim2.fromOffset(440, textSize + 4),
			TextSize = textSize,
			TextTransparency = spec.Hidden,
			Text = text,
			ZIndex = 8,
			extra or {},
		})
	end
	local prizes = {}
	for slot, picture in Parts.PRIZE_PICTURES do
		prizes[slot] = create("Frame")({
			Name = `Prize{slot}`,
			Position = UDim2.fromOffset(Layout.PRIZE_X + Layout.PRIZE_STEP * (slot - 1), 0),
			Size = UDim2.new(0, Layout.PRIZE_STEP - 10, 1, 0),
			BackgroundTransparency = 1,
			ZIndex = 7,
			Components.Picture(picture, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, 20, 0.5, 0),
				Size = Components.PictureBox(34),
				ZIndex = 7,
			}),
			Label({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 44, 0.5, 0),
				Size = UDim2.fromOffset(120, 26),
				TextYAlignment = Enum.TextYAlignment.Center,
				TextSize = 26,
				AutoLocalize = false,
				Text = function()
					local gems, xp = Parts.PrizeWords(mission(), spec.Difficulty())
					return if slot == 1 then gems else `{xp} XP`
				end,
				ZIndex = 7,
			}),
		})
	end

	return Components.Panel({
		Brackets = true,
		Stroke = function()
			return Palette.EdgePink:Lerp(accent(), 0.6)
		end,
		Glow = accent,
		GlowTransparency = 0.62,
	}, {
		Name = "Mission",
		Size = UDim2.fromOffset(size.X, size.Y),
		props,
		create("Frame")({
			Name = "Hero",
			Position = UDim2.fromOffset(4, 4),
			Size = UDim2.fromOffset(size.X - 8, size.Y - 8),
			BackgroundColor3 = accent,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			ZIndex = 4,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
			create("UIGradient")({
				Rotation = 158,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.88),
					NumberSequenceKeypoint.new(0.45, 0.5),
					NumberSequenceKeypoint.new(1, 0.95),
				}),
			}),
			Components.Sheen(spec.Sheen, 5, size.X / size.Y),
		}),
		Parts.MissionPicture(mission, Layout.PICTURE_X, function(): number
			return Layout.PICTURE_Y
		end, Layout.PICTURE),
		create("Frame")({
			Name = "Tags",
			Position = UDim2.fromOffset(24, 20),
			Size = UDim2.fromOffset(420, Layout.TAG),
			BackgroundTransparency = 1,
			ZIndex = 7,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, 10),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Components.Tag({
				Accent = function()
					return Parts.DIFFICULTY_COLORS[difficulty()]
				end,
				IsInk = true,
				Text = function()
					return string.upper(difficulty())
				end,
				Height = Layout.TAG,
				TextSize = Layout.TAG_TEXT,
			}, { LayoutOrder = 1, ZIndex = 7 }),
			Components.Tag({
				Accent = accent,
				IsQuiet = true,
				Text = function()
					local map = MapsCore.MAPS[mission().MapName]
					return string.upper(if map then map.DisplayName else mission().MapName)
				end,
				Height = Layout.TAG,
				TextSize = Layout.TAG_TEXT,
			}, { LayoutOrder = 2, ZIndex = 7 }),
			Components.Tag({
				Accent = Palette.White,
				IsQuiet = true,
				Icon = EIcons.Friends,
				Text = "FRIENDS",
				Height = Layout.TAG,
				TextSize = Layout.TAG_TEXT,
			}, { LayoutOrder = 3, Visible = spec.IsFriendsOnly, ZIndex = 7 }),
		}),
		line("NameTop", Layout.NAME_Y, Layout.NAME_TEXT, function()
			return mission().Title[1] or ""
		end),
		line("NameLow", Layout.NAME_Y + Layout.NAME_STEP, Layout.NAME_TEXT, function()
			return mission().Title[2] or ""
		end),
		line("Goal", Layout.GOAL_Y, Layout.GOAL_TEXT, function()
			return mission().Goal
		end, { FontFace = Font.DisplayBold, TextColor3 = Color3.fromRGB(226, 216, 255) }),
		Components.Well({}, {
			Name = "Prizes",
			Position = UDim2.fromOffset(20, Layout.PRIZES_Y),
			Size = UDim2.fromOffset(size.X - 40, Layout.PRIZES_HEIGHT),
			ZIndex = 6,
			Label({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 16, 0.5, 0),
				Size = UDim2.fromOffset(100, 22),
				TextYAlignment = Enum.TextYAlignment.Center,
				TextSize = 20,
				TextColor3 = Palette.Gold,
				Text = "PRIZES",
				ZIndex = 7,
			}),
			prizes,
		}),
	})
end

return Card
