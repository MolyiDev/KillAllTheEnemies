--!nonstrict
-- The mission on the map's panel: its picture standing out over the panel's top, its map, name and its chapter of the
-- story (TMission.Story), and what it pays at the picked difficulty: Gems, XP, and the pieces of armor any mission may
-- give, each with its chance or its tick (PieceCard). Another picked, its page slides in from the right as the old one's
-- words go, the panel's colour turns to it, the prizes roll from what they were and a light runs along the armor.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local PieceCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PieceCard)
local Switched = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Switched)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Parent.Types)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Label = Parts.Label
local Progress = Motion.Progress

-- Px at 1080, from the panel's top left.
local Layout = table.freeze({
	WIDTH = 788,
	PAD = 30,
	HERO = 258,
	TAGS_Y = 24,
	TAG = 32,
	TAG_TEXT = 21,
	NAME_Y = 62,
	NAME_STEP = 57,
	NAME_TEXT = 60,
	NAME_WIDTH = 460,
	-- The story under the name, wrapped in its column left of the picture: STORY_LINES as written, and room for one
	-- more at TextFit's least.
	STORY_Y = 184,
	STORY_TEXT = 21,
	STORY_WIDTH = 450,
	STORY_LINES = 3,
	STORY_HEIGHT = 72,
	PRIZES_Y = 268,
	PRIZES_HEIGHT = 96,
	-- The well's left: its word over the Gems and the XP. Its right: a card a piece of armor.
	PRIZES_WORD = Vector2.new(20, 24),
	PRIZE_X = 14,
	PRIZE_MIDDLE = 63,
	PRIZE_STEP = 154,
	PRIZE_PICTURE = 46,
	PRIZE_TEXT = 36,
	PRIZES_TEXT = 21,
	PIECE = Vector2.new(74, 82),
	PIECE_GAP = 10,
	PIECES_RIGHT = 9,
})
local Timing = table.freeze({
	-- The old page's words are gone before the new ones come: crossfaded, two names were read over each other.
	OUT = 0.12,
	IN_DELAY = 0.1,
	IN = 0.46,
	FADE = 0.2,
	LINE = 0.34,
	LINE_STAGGER = 0.035,
	LINE_SLIDE = 34,
	SLIDE = 210,
	TURN = 9,
	ACCENT_PERIOD = 0.4,
	ROLL = 0.5,
	ROLL_DELAY = 0.15,
	ROLL_STAGGER = 0.07,
	SHEEN_DELAY = 0.28,
	SHEEN = 0.6,
	HERO_ROW = 1,
	PRIZES_ROW = 2,
	-- The armor pops in a card after another once its well has landed, and the light crosses one after another.
	PIECES_IN = 0.34,
	PIECE_STEP = 0.06,
	PIECE = 0.34,
	PIECE_SHEEN = 0.4,
	PIECE_SHEEN_DELAY = 0.45,
})

local Page = {}

local function pageOf(state: Types.TLobbyState, elapsed: () -> number, mission: TData.TMission): { any }
	local isShown = derive(function(): boolean
		return state.PickMission() == mission.Id
	end)
	local isLast = derive(function(): boolean
		return state.MissionFrom() == mission.Id and not isShown()
	end)
	local since = derive(function(): number
		return state.Now() - state.MissionAt()
	end)
	-- How far across it is, 1 (still to come) to 0, below 0 as it goes; how much of it shows.
	local across = derive(function(): number
		if isShown() then return 1 - Motion.Decelerate(Progress(since(), Timing.IN_DELAY, Timing.IN)) end
		return if isLast() then -Progress(since(), 0, Timing.OUT) else 1
	end)
	local seen = derive(function(): number
		if isShown() then return Motion.Out(Progress(since(), Timing.IN_DELAY, Timing.FADE)) end
		return if isLast() then 1 - Progress(since(), 0, Timing.OUT) else 0
	end)
	local isDrawn = derive(function(): boolean
		return seen() > 0
	end)
	local faded = derive(function(): number
		return 1 - seen()
	end)
	local dealt = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0.05, Timing.HERO_ROW))
	local isOpen = derive(function(): boolean
		return Parts.IsMissionOpen(state, mission.Id)
	end)
	local hero = mission.Hero
	-- The map the run is played on, the one the pad's token sends it to.
	local map = MapsCore.MAPS[mission.MapName]
	local mapWord = string.upper(if map then map.DisplayName else mission.MapName)
	-- A piece's X off its place: in with the screen, or with its page.
	local function slide(order: number): () -> number
		return derive(function(): number
			local opening = ScreenMotion.Title(state.IsChoosing(), elapsed(), 0.08 + 0.03 * order)
			local turning = 0
			if isShown() then
				local t = Progress(since(), Timing.IN_DELAY + Timing.LINE_STAGGER * order, Timing.LINE)
				turning = -Timing.LINE_SLIDE * (1 - Motion.Decelerate(t))
			elseif isLast() then
				turning = 24 * across()
			end
			return math.round(opening + turning)
		end)
	end
	local tagsSlide, storySlide = slide(0), slide(3)

	local names = {}
	local nameMiddle = Layout.NAME_Y + (Layout.NAME_TEXT + Lettered.DeepOf(Layout.NAME_TEXT)) / 2
	for row, words in mission.Title do
		local nameSlide = slide(row)
		names[row] = Lettered.Words({
			Name = `Name{row}`,
			-- A long name shrinks to fit about its left middle.
			AnchorPoint = Vector2.new(0, 0.5),
			Position = function()
				return UDim2.fromOffset(Layout.PAD - 3 + nameSlide(), nameMiddle + Layout.NAME_STEP * (row - 1))
			end,
			Text = words,
			Size = Layout.NAME_TEXT,
			Color = mission.Accent,
			MaxWidth = Layout.NAME_WIDTH,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTransparency = faded,
			Visible = isDrawn,
			ZIndex = 8,
		})
	end

	return {
		create("ImageLabel")({
			Name = "Light",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(1, hero.X + 90 * across(), 0, hero.Y + 30)
			end,
			Size = UDim2.fromOffset(560, 560),
			BackgroundTransparency = 1,
			Image = Parts.SOFT,
			ImageColor3 = mission.Accent,
			ImageTransparency = function()
				return 1 - 0.42 * seen() * dealt()
			end,
			Visible = isDrawn,
			ZIndex = 4,
		}),
		create("ImageLabel")({
			Name = "Subject",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(1, hero.X + Timing.SLIDE * across(), 0, hero.Y - 14)
			end,
			Size = UDim2.fromOffset(hero.Size, hero.Size),
			Rotation = function()
				return Timing.TURN * across()
			end,
			BackgroundTransparency = 1,
			Image = mission.Picture,
			ImageTransparency = faded,
			ImageColor3 = function()
				return if isOpen() then Palette.White else Parts.LOCKED
			end,
			Visible = isDrawn,
			ZIndex = 6,
			create("UIScale")({
				Scale = function()
					local strike = math.max(0, 1 - since() / 0.5)
					return math.max(dealt() * (1 - 0.1 * strike * strike), 0)
				end,
			}),
			-- A trooper is drawn from the waist: the foot of the picture goes into the panel rather than ending on a line.
			if mission.Name == "Bravo"
				then create("UIGradient")({
					Rotation = 90,
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0),
						NumberSequenceKeypoint.new(0.6, 0),
						NumberSequenceKeypoint.new(0.86, 1),
						NumberSequenceKeypoint.new(1, 1),
					}),
				})
				else nil,
		}),
		create("Frame")({
			Name = "Tags",
			Position = function()
				return UDim2.fromOffset(Layout.PAD + tagsSlide(), Layout.TAGS_Y)
			end,
			Size = UDim2.fromOffset(460, Layout.TAG),
			BackgroundTransparency = 1,
			Visible = isDrawn,
			ZIndex = 7,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, 10),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Components.Tag({
				Accent = mission.Accent,
				IsQuiet = true,
				Text = mapWord,
				Height = Layout.TAG,
				TextSize = Layout.TAG_TEXT,
				Transparency = faded,
			}, { LayoutOrder = 1, ZIndex = 7 }),
			Components.Tag({
				Accent = Palette.Gold,
				IsInk = true,
				Icon = EIcons.Lock,
				Text = function()
					if not mission.Enabled then return Translate.T("COMING SOON") end
					return Translate.F("LEVEL {level}", { level = mission.Level })
				end,
				AutoLocalize = false,
				Height = Layout.TAG,
				TextSize = Layout.TAG_TEXT,
				Transparency = faded,
			}, {
				LayoutOrder = 2,
				ZIndex = 7,
				Visible = function()
					return not isOpen()
				end,
			}),
		}),
		names,
		Label({
			Name = "Story",
			Position = function()
				return UDim2.fromOffset(Layout.PAD + storySlide(), Layout.STORY_Y)
			end,
			Size = UDim2.fromOffset(Layout.STORY_WIDTH, Layout.STORY_HEIGHT),
			FontFace = Font.DisplayBold,
			-- TextFit measures in a wider face than this one, which makes up for what a wrapped line wastes.
			TextSize = TextFit.Fit(mission.Story, Layout.STORY_TEXT, Layout.STORY_WIDTH * Layout.STORY_LINES),
			TextWrapped = true,
			Text = mission.Story,
			TextColor3 = Color3.fromRGB(226, 216, 255),
			TextTransparency = faded,
			Visible = isDrawn,
			ZIndex = 8,
			create("UIStroke")({
				Color = Color3.fromRGB(16, 10, 34),
				Thickness = 2,
				Transparency = function()
					return math.min(1, 0.35 + faded())
				end,
			}),
		}),
	}
end

-- The armor any mission may give, a card a piece at the well's right end; and the piece under the hand (nil for none).
local function armor(state: Types.TLobbyState, elapsed: () -> number): (() -> TData.TEquipment?, { Instance })
	local named = source(nil :: TData.TEquipment?)
	local list = EquipmentCore.MISSION_PIECES
	local size = Layout.PIECE
	local cards = table.create(#list)
	for index, piece in list do
		-- Pressed, it only answers the hand (a finger's way to read its name).
		local hand = Hand.React("Take")
		local popped = derive(function(): number
			if not state.IsChoosing() then return 1 end
			local t = Progress(elapsed(), Timing.PIECES_IN + Timing.PIECE_STEP * (index - 1), Timing.PIECE)
			return if t <= 0 then 0 else Motion.OutBack(t)
		end)
		local sheen = derive(function(): number
			local late = Timing.PIECE_STEP * 1.5 * (index - 1)
			local opening = Progress(elapsed(), Timing.PIECES_IN + Timing.PIECE + late, Timing.PIECE_SHEEN)
			if state.IsChoosing() and opening > 0 and opening < 1 then return opening end
			return Progress(state.Now(), state.MissionAt(), Timing.PIECE_SHEEN, Timing.PIECE_SHEEN_DELAY + late)
		end)
		vide.effect(function()
			if hand.IsHovered() then
				named(piece)
			elseif vide.untrack(named) == piece then
				named(nil)
			end
		end)
		local left = Layout.WIDTH - 2 * Layout.PAD - Layout.PIECES_RIGHT
		left -= (#list - index + 1) * size.X + (#list - index) * Layout.PIECE_GAP

		cards[index] = Components.Button({
			Name = piece.ModelName,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(left + size.X / 2, Layout.PRIZES_HEIGHT / 2),
			Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundTransparency = 1,
			Visible = function()
				return Switched.IsOn("Equipment", piece.Name)
			end,
			ZIndex = 9,
			Activated = hand.Commit,
			hand.Events,
			create("UIScale")({
				Scale = function()
					return popped() * hand.Scale()
				end,
			}),
			PieceCard.Build({
				Piece = piece,
				Size = size,
				IsOwned = function()
					return state.OwnsPiece(piece.Id)
				end,
				PictureScale = function()
					return 1 + 0.07 * hand.Rise()
				end,
				Sheen = Hand.Sheen(hand, sheen),
			}, {}),
		})
	end

	return named, cards
end

-- What it pays: each number rolls from what it was to what it is, for another mission or a harder one.
local function prizes(state: Types.TLobbyState, elapsed: () -> number): Frame
	local words = { "GEMS", "XP" }
	local changedAt = derive(function(): number
		return math.max(state.MissionAt(), state.DifficultyAt())
	end)
	local function worth(slot: number, id: number, difficulty: string): number
		local mission = MissionsCore.Of(id) or MissionsCore.LIST[1]
		local gems, xp = MissionsCore.PrizeOf(mission, table.find(MapsCore.DIFFICULTIES, difficulty) or 1)
		return if slot == 1 then gems else xp
	end
	local band = {}
	for slot, picture in Parts.PRIZE_PICTURES do
		local value = derive(function(): number
			local to = worth(slot, state.PickMission(), state.PickDifficulty())
			local isHeat = state.DifficultyAt() > state.MissionAt()
			local from = if isHeat
				then worth(slot, state.PickMission(), state.DifficultyFrom())
				else worth(slot, state.MissionFrom(), state.PickDifficulty())
			local t = Progress(state.Now(), changedAt(), Timing.ROLL, Timing.ROLL_DELAY + Timing.ROLL_STAGGER * slot)
			local opening = ScreenMotion.Count(state.IsChoosing(), elapsed(), 0.2 + 0.05 * slot)
			return math.floor((from + (to - from) * Motion.Out(t)) * opening + 0.5)
		end)
		local lift = derive(function(): number
			return Motion.Bump(Progress(state.Now(), changedAt(), 0.42, 0.3 + Timing.ROLL_STAGGER * slot))
		end)
		band[slot] = create("Frame")({
			Name = words[slot],
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(Layout.PRIZE_X + (slot - 1) * Layout.PRIZE_STEP, Layout.PRIZE_MIDDLE),
			Size = UDim2.fromOffset(Layout.PRIZE_STEP, Layout.PRIZE_PICTURE),
			BackgroundTransparency = 1,
			ZIndex = 5,
			Lettered.Picture({
				Picture = picture,
				Longest = Layout.PRIZE_PICTURE,
				LetterSize = Layout.PRIZE_TEXT,
				Color = Parts.PRIZE_COLORS[slot],
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, 26, 0.5, 0),
				ZIndex = 5,
				create("UIScale")({
					Scale = function()
						return 1 + (if state.DifficultyAt() > state.MissionAt() then 0.34 else 0.16) * lift()
					end,
				}),
			}),
			-- Lettered in its prize's colour; a change slams it in, cooling from white.
			Lettered.Words({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 60, 0.5, 0),
				Text = function()
					if slot == 1 then return `+{Components.Commas(value())}` end
					return Translate.F("+{xp} XP", { xp = value() })
				end,
				IsVerbatim = true,
				Size = Layout.PRIZE_TEXT,
				Color = Parts.PRIZE_COLORS[slot],
				Clock = state.Now,
				SlamAt = function(): number
					return changedAt() + Timing.ROLL_DELAY + Timing.ROLL_STAGGER * slot
				end,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 5,
			}),
		})
	end

	local named, pieces = armor(state, elapsed)

	return Components.Well({}, {
		Name = "Prizes",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.WIDTH / 2, Layout.PRIZES_Y + Layout.PRIZES_HEIGHT / 2),
		Size = UDim2.fromOffset(Layout.WIDTH - 2 * Layout.PAD, Layout.PRIZES_HEIGHT),
		ZIndex = 4,
		create("UIScale")({ Scale = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0.05, Timing.PRIZES_ROW)) }),
		Lettered.Words({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(Layout.PRIZES_WORD.X, Layout.PRIZES_WORD.Y),
			-- The armor under the hand says its name here.
			Text = function()
				local piece = named()
				return if piece then string.upper(piece.Name) else "PRIZES"
			end,
			Size = Layout.PRIZES_TEXT,
			Color = function()
				local piece = named()
				return if piece then Theme.Rarities[piece.Rarity].Accent else Palette.Gold
			end,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 5,
		}),
		band,
		pieces,
	})
end

function Page.Build(state: Types.TLobbyState, _: Types.TLobbyActions, elapsed: () -> number): { any }
	local accent = Parts.ColorSpring(function(): Color3
		return Parts.PickedMission(state).Accent
	end, Timing.ACCENT_PERIOD)
	-- The light crosses it as the screen lands and as each page does.
	local sheen = derive(function(): number
		local opening = ScreenMotion.Landed(state.IsChoosing(), elapsed())
		if opening > 0 and opening < 1 then return opening end
		return Progress(state.Now(), state.MissionAt(), Timing.SHEEN, Timing.SHEEN_DELAY)
	end)
	local pages = {}
	for index, mission in MissionsCore.LIST do
		pages[index] = pageOf(state, elapsed, mission)
	end
	local size = UDim2.fromOffset(Layout.WIDTH - 8, Layout.HERO - 4)

	return {
		create("Frame")({
			Name = "Hero",
			Position = UDim2.fromOffset(4, 4),
			Size = size,
			BackgroundColor3 = accent,
			BorderSizePixel = 0,
			ZIndex = 3,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
			create("UIGradient")({
				Rotation = 158,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.9),
					NumberSequenceKeypoint.new(0.3, 0.55),
					NumberSequenceKeypoint.new(0.62, 0.82),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		}),
		create("Frame")({
			Name = "HeroSheen",
			Position = UDim2.fromOffset(4, 4),
			Size = size,
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 4,
			Components.Sheen(sheen, 4, 3),
		}),
		pages,
		prizes(state, elapsed),
	}
end

return Page
