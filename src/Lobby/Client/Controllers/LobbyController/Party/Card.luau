--!nonstrict
-- A party's mission as the queue shows it, over the pods: its picture, place, name, goal and what it pays at the party's
-- difficulty, on its colour.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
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
	NAME_WIDTH = 440,
	GOAL_Y = 158,
	GOAL_TEXT = 22,
	PICTURE = 266,
	PICTURE_X = -122,
	PICTURE_Y = 92,
	PRIZES_Y = 198,
	PRIZES_HEIGHT = 46,
	PRIZE_X = 208,
	PRIZE_STEP = 158,
	PRIZE_PICTURE = 34,
	PRIZE_TEXT = 26,
	PRIZES_TEXT = 20,
	-- The most MISSION BONUS may take in a longer language.
	PRIZES_WIDTH = 180,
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
	local nameMiddle = Layout.NAME_Y + (Layout.NAME_TEXT + Lettered.DeepOf(Layout.NAME_TEXT)) / 2
	-- A name row, lettered in the mission's colour; a long one shrinks to fit about its left middle.
	local function name(row: number): Frame
		return Lettered.Words({
			Name = `Name{row}`,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = function()
				return UDim2.fromOffset(22 + math.round(spec.Slide()), nameMiddle + Layout.NAME_STEP * (row - 1))
			end,
			Text = function()
				return mission().Title[row] or ""
			end,
			Size = Layout.NAME_TEXT,
			Color = accent,
			MaxWidth = Layout.NAME_WIDTH,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTransparency = spec.Hidden,
			ZIndex = 8,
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
			Lettered.Picture({
				Picture = picture,
				Longest = Layout.PRIZE_PICTURE,
				LetterSize = Layout.PRIZE_TEXT,
				Color = Parts.PRIZE_COLORS[slot],
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, 20, 0.5, 0),
				ZIndex = 7,
			}),
			Lettered.Words({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 44, 0.5, 0),
				Text = function()
					local gems, xp = Parts.PrizeWords(mission(), spec.Difficulty())
					return if slot == 1 then gems else Translate.F("{xp} XP", { xp = xp })
				end,
				IsVerbatim = true,
				Size = Layout.PRIZE_TEXT,
				Color = Parts.PRIZE_COLORS[slot],
				TextXAlignment = Enum.TextXAlignment.Left,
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
		name(1),
		name(2),
		Label({
			Name = "Goal",
			Position = function()
				return UDim2.fromOffset(22 + math.round(spec.Slide()), Layout.GOAL_Y)
			end,
			Size = UDim2.fromOffset(Layout.NAME_WIDTH, Layout.GOAL_TEXT + 4),
			TextSize = TextFit.Fit(function()
				return mission().Goal
			end, Layout.GOAL_TEXT, Layout.NAME_WIDTH),
			TextTransparency = spec.Hidden,
			Text = function()
				return mission().Goal
			end,
			FontFace = Font.DisplayBold,
			TextColor3 = Color3.fromRGB(226, 216, 255),
			ZIndex = 8,
		}),
		Components.Well({}, {
			Name = "Prizes",
			Position = UDim2.fromOffset(20, Layout.PRIZES_Y),
			Size = UDim2.fromOffset(size.X - 40, Layout.PRIZES_HEIGHT),
			ZIndex = 6,
			Lettered.Words({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 16, 0.5, 0),
				Text = "MISSION BONUS",
				Size = Layout.PRIZES_TEXT,
				MaxWidth = Layout.PRIZES_WIDTH,
				Color = Palette.Gold,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 7,
			}),
			prizes,
		}),
	})
end

return Card
