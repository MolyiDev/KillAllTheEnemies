--!nonstrict
-- The mission on the map's panel: its picture standing out over the panel's top, its map, name and its chapter of the
-- story (TMission.Story), and what it pays at the picked difficulty: Gems, XP, and the pieces of armor any mission may
-- give, each with its chance or its tick (PieceCard). Another picked, its page slides in from the right as the old one's
-- words go, the panel's colour turns to it, the prizes roll from what they were and a light runs along the armor.
-- One still shut stands in the dark behind its padlock, its tag saying what it asks. Unlocked on the page
-- (Parts.MissionLock), the padlock strains and gives, the picture bursts out of the dark in its own light and throws
-- chips of it, its name lands again and UNLOCKED! falls where the tag was.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local PieceCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PieceCard)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local Switched = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Switched)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local Parts = require(script.Parent.Parts)
local drawnHeight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.drawnHeight)
local padlock = require(script.Parent.Parent.Parent.Parent.Utils.padlock)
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
	HERO = 247,
	TAGS_Y = 19,
	TAG = 32,
	TAG_TEXT = 21,
	NAME_Y = 54,
	NAME_STEP = 57,
	NAME_TEXT = 60,
	NAME_WIDTH = 460,
	-- The story under the name, wrapped in its column left of the picture: room for three lines, and four at TextFit's
	-- least.
	STORY_Y = 174,
	STORY_TEXT = 21,
	STORY_WIDTH = 450,
	STORY_HEIGHT = 72,
	PRIZES_Y = 256,
	PRIZES_HEIGHT = 112,
	-- The well's left: its word over the Gems and the XP, over what the run pays besides. Its right: a card a piece of
	-- armor.
	PRIZES_WORD = Vector2.new(20, 18),
	PRIZE_X = 14,
	PRIZE_MIDDLE = 52,
	PRIZE_STEP = 154,
	PRIZE_PICTURE = 40,
	PRIZE_TEXT = 36,
	PRIZES_TEXT = 21,
	-- What the waves and the bosses pay too: a strip along the well's foot in the Gems' blue, faded out before the first
	-- piece of armor (393).
	RUN = Vector2.new(380, 32),
	RUN_GLYPH = 24,
	RUN_TEXT = 20,
	RUN_WORDS = 48,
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
	-- The amounts come with their page: from this far left of their place, short of their pictures.
	AMOUNT_SLIDE = 10,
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
-- The mission unlocking on the page, seconds from its padlock going unless said otherwise.
local Opened = table.freeze({
	PADLOCK = 110,
	-- The picture draws in from the padlock's click until it goes, then swells out of the dark.
	WIND = 0.07,
	BURST = 0.3,
	SETTLE = 0.55,
	-- Its own light behind it gathers from the click (CHARGE more of it), and is this much bigger and brighter as the
	-- padlock goes, with a white glare over the picture.
	CHARGE = 0.38,
	LIGHT_GROW = 0.55,
	LIGHT = 0.9,
	GLARE = 0.34,
	GLARE_SIZE = 620,
	-- Its name lands again, a line after another, and the light crosses the panel.
	NAME_AT = 0.05,
	NAME_STEP = 0.08,
	SHEEN_AT = 0.12,
	SHEEN = 0.7,
	STAMP_WIDTH = 170,
})
-- Chips of its colour thrown off its picture (px, px a second).
local Chip = table.freeze({
	COUNT = 26,
	SIZE_MIN = 9,
	SIZE_MAX = 20,
	SPEED = 1150,
	LIFE = 1.15,
	-- The share of the picture they leave from.
	FROM = 0.55,
})

local Page = {}

-- 1 as `lock`'s padlock goes, dying away over `seconds`; 0 while it is shut and long after.
local function burstOf(lock: Parts.TMissionLock, seconds: number): number
	local since = lock.Since()
	return if since < 0 then 0 else 1 - Motion.Decelerate(Progress(since, 0, seconds))
end

-- Over a mission's picture: its padlock, the glare as that goes and the chips that fly off it, sliding with its page
-- (`across`) and as big as its picture is there (`scale`).
local function lockOver(
	lock: Parts.TMissionLock,
	mission: TData.TMission,
	across: () -> number,
	scale: () -> number
): Frame
	local hero = mission.Hero
	return create("Frame")({
		Name = "Lock",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.new(1, hero.X + Timing.SLIDE * across(), 0, hero.Y - 14)
		end,
		BackgroundTransparency = 1,
		Visible = derive(function(): boolean
			return scale() > 0 and lock.Since() < Chip.LIFE
		end),
		ZIndex = 7,
		create("UIScale")({ Scale = scale }),
		create("ImageLabel")({
			Name = "Glare",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = function()
				local side = math.round(Opened.GLARE_SIZE * (1 - 0.6 * burstOf(lock, Opened.GLARE)))
				return UDim2.fromOffset(side, side)
			end,
			BackgroundTransparency = 1,
			Image = Parts.SOFT,
			ImageTransparency = function()
				return 1 - 0.95 * burstOf(lock, Opened.GLARE)
			end,
			Visible = derive(function(): boolean
				return lock.HasPopped() and lock.Since() < Opened.GLARE
			end),
			ZIndex = 1,
		}),
		create("Frame")({
			Name = "Chips",
			BackgroundTransparency = 1,
			ZIndex = 2,
			vide.show(
				derive(function(): boolean
					return lock.HasPopped() and lock.Since() < Chip.LIFE
				end),
				function()
					return Parts.Chips({
						Count = Chip.COUNT,
						Color = mission.Accent,
						From = Vector2.one * hero.Size * Chip.FROM,
						Since = lock.Since,
						SizeMin = Chip.SIZE_MIN,
						SizeMax = Chip.SIZE_MAX,
						Speed = Chip.SPEED,
						Life = Chip.LIFE,
					})
				end
			),
		}),
		padlock.Build({
			Unlocking = lock.Unlocking,
			At = Vector2.zero,
			Longest = Opened.PADLOCK,
			ZIndex = 3,
		}),
	})
end

-- The size that keeps a mission's story whole in its box, measured as it is drawn at the page's `scale` and in the
-- player's language, again as either changes: letters do not shrink evenly, so one fitted at 1080's px took a line more
-- on a phone and lost its last words. The least, which always fits, until the measure is in.
local function storySize(story: string, scale: () -> number): () -> number
	local size = source(TextFit.LEAST)
	local asked = 0
	vide.effect(function()
		local words = Translate.T(story)
		local drawnAt = scale()
		asked += 1
		local mine = asked
		-- Deferred: a source is never set inside the effect. A measure yields, so a newer one may be in already.
		task.defer(function()
			local fitted = TextFit.LEAST
			for tried = Layout.STORY_TEXT, TextFit.LEAST + 1, -1 do
				local height = drawnHeight(words, Font.DisplayBold, tried, Layout.STORY_WIDTH, drawnAt)
				if height and height <= Layout.STORY_HEIGHT then
					fitted = tried
					break
				end
			end
			if mine == asked then size(fitted) end
		end)
	end)
	return size
end

local function pageOf(
	state: Types.TLobbyState,
	actions: Types.TLobbyActions,
	elapsed: () -> number,
	mission: TData.TMission
): { any }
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
	local lock = Parts.MissionLock(state, function(): number
		return mission.Id
	end)
	local isLocked, opened = lock.IsLocked, lock.Since
	Parts.OnChange(lock.HasPopped, function(hasPopped: boolean)
		if not hasPopped then return end
		-- A whole chapter: the small Unlock would be lost under all this.
		uiSounds.Reward("Epic")
		actions.MissionShown()
	end)
	-- How far its padlock is from its click to going, 0 to 1: the light gathers behind the picture as it draws in. 0
	-- once it has gone.
	local giving = derive(function(): number
		if not isLocked() then return 0 end
		return Progress(lock.Unlocking(), padlock.CLICK_SECONDS, padlock.OPEN_SECONDS - padlock.CLICK_SECONDS)
	end)
	-- When line `row` of its name lands again: at rest until that moment, or it would hang big waiting for it.
	local function namedAt(row: number): () -> number
		return derive(function(): number
			local after = Opened.NAME_AT + Opened.NAME_STEP * (row - 1)
			if not lock.HasPopped() or opened() < after then return -math.huge end
			return lock.PoppedAt() + after
		end)
	end
	-- UNLOCKED! over the tag's place, for as long as the page stays up.
	local fall, struck = Stamp.FromMoment(state.Now, function(): number?
		return if lock.HasPopped() then lock.PoppedAt() + Parts.MissionUnlock.STAMP_AT else nil
	end)
	Parts.OnChange(
		derive(function(): boolean
			return lock.HasPopped() and opened() >= Parts.MissionUnlock.STAMP_AT + Stamp.LANDS_AFTER
		end),
		function(hasLanded: boolean)
			if hasLanded then uiSounds.Play("Stamp") end
		end
	)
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
		local landsAt = namedAt(row)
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
			Clock = Parts.LandingClock(state, landsAt),
			SlamAt = landsAt,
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
			Size = function()
				-- Drawn in as it gathers, thrown wide as it goes.
				local side =
					math.round(560 * (1 - 0.2 * giving() ^ 2 + Opened.LIGHT_GROW * burstOf(lock, Opened.LIGHT)))
				return UDim2.fromOffset(side, side)
			end,
			BackgroundTransparency = 1,
			Image = Parts.SOFT,
			ImageColor3 = mission.Accent,
			ImageTransparency = function()
				local light = 0.42 + Opened.CHARGE * giving() ^ 2 + 0.55 * burstOf(lock, Opened.LIGHT)
				return 1 - math.min(light, 1) * seen() * dealt()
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
				return if isLocked() then Parts.LOCKED else Palette.White
			end,
			Visible = isDrawn,
			ZIndex = 6,
			create("UIScale")({
				Scale = function()
					local strike = math.max(0, 1 - since() / 0.5)
					local wind = Opened.WIND * Motion.Out(giving())
					local swell = 1 - wind + Opened.BURST * burstOf(lock, Opened.SETTLE)
					return math.max(dealt() * (1 - 0.1 * strike * strike) * swell, 0)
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
		lockOver(lock, mission, across, function(): number
			return math.max(dealt() * seen(), 0)
		end),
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
					local shut = MissionsCore.LockOf(mission, Parts.Standing(state))
					if shut == "Soon" then return Parts.ShutWord(mission) end
					if shut == "Story" then return Translate.T("LOCKED") end
					return Translate.F("LEVEL {level}", { level = mission.Level })
				end,
				AutoLocalize = false,
				Height = Layout.TAG,
				TextSize = Layout.TAG_TEXT,
				Transparency = faded,
			}, {
				LayoutOrder = 2,
				ZIndex = 7,
				Visible = isLocked,
			}),
			create("Frame")({
				Name = "Unlocked",
				Size = UDim2.fromOffset(Opened.STAMP_WIDTH, Layout.TAG),
				BackgroundTransparency = 1,
				LayoutOrder = 3,
				Visible = function()
					return not isLocked()
				end,
				ZIndex = 9,
				Stamp.Build({
					Text = "UNLOCKED!",
					IsHeader = true,
					Accent = Palette.Green,
					IsInk = true,
					Fall = fall,
					Struck = struck,
					ZIndex = 9,
				}, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5) }),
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
			TextSize = storySize(mission.Story, state.PageScale),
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

-- How the strip under the mission's prizes and its lit edge fade toward the armor.
local RUN_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.5, 0.2),
	NumberSequenceKeypoint.new(1, 1),
})

-- That the mission's prizes are not all a run pays: its waves and bosses pay Gems of their own. Read as the whole pay,
-- the mission's 100 made a class 40 runs away where it is about 12.
local function runPay(): Frame
	local edge = Components.WELL_EDGE
	local corner = Components.WELL_CORNER - edge
	return create("Frame")({
		Name = "RunPay",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, edge, 1, -edge),
		Size = UDim2.fromOffset(Layout.RUN.X, Layout.RUN.Y),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 5,
		-- Taller than the strip by its corners, which are cut off at the top: round only in the well's own corner.
		create("Frame")({
			Name = "Light",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 1, corner),
			BackgroundColor3 = Theme.Color.Gem,
			BackgroundTransparency = 0.7,
			BorderSizePixel = 0,
			ZIndex = 5,
			create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
			create("UIGradient")({ Transparency = RUN_FADE }),
		}),
		Components.Hairline(1, Theme.Color.Gem, 0.45, { Size = UDim2.new(1, 0, 0, 1), ZIndex = 6 }, false, RUN_FADE),
		Lettered.Picture({
			Picture = EIcons.Gem,
			Longest = Layout.RUN_GLYPH,
			LetterSize = Layout.RUN_TEXT,
			Weight = Lettered.GLYPH_WEIGHT,
			Color = Theme.Color.Gem,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, 29, 0.5, -1),
			ZIndex = 6,
		}),
		Lettered.Words({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, Layout.RUN_WORDS, 0.5, -1),
			Text = "WAVES AND BOSSES PAY TOO",
			Size = Layout.RUN_TEXT,
			Color = Theme.Color.Gem,
			MaxWidth = Layout.RUN.X - Layout.RUN_WORDS,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 6,
		}),
	})
end

-- What it pays. A harder pick rolls each number on from what it was; another mission's come as the rest of its page
-- does, the old ones gone first, counting up from nothing. Never bigger than their place: a slam ran them under the
-- next prize's picture and the armor.
local function prizes(state: Types.TLobbyState, elapsed: () -> number): Frame
	local words = { "GEMS", "XP" }
	local changedAt = derive(function(): number
		return math.max(state.MissionAt(), state.DifficultyAt())
	end)
	local isHeat = derive(function(): boolean
		return state.DifficultyAt() > state.MissionAt()
	end)
	local function worth(slot: number, id: number, difficulty: string): number
		local mission = MissionsCore.Of(id) or MissionsCore.LIST[1]
		local gems, xp = MissionsCore.PrizeOf(mission, table.find(MapsCore.DIFFICULTIES, difficulty) or 1)
		return if slot == 1 then gems else xp
	end
	local band = {}
	for slot, picture in Parts.PRIZE_PICTURES do
		local cameAfter = Timing.OUT + Timing.ROLL_STAGGER * (slot - 1)
		local since = derive(function(): number
			return state.Now() - state.MissionAt()
		end)
		local value = derive(function(): number
			local to = worth(slot, state.PickMission(), state.PickDifficulty())
			local opening = ScreenMotion.Count(state.IsChoosing(), elapsed(), 0.2 + 0.05 * slot)
			if isHeat() then
				local from = worth(slot, state.PickMission(), state.DifficultyFrom())
				local t =
					Progress(state.Now(), changedAt(), Timing.ROLL, Timing.ROLL_DELAY + Timing.ROLL_STAGGER * slot)
				return math.floor((from + (to - from) * Motion.Out(t)) * opening + 0.5)
			end
			if since() < cameAfter then return worth(slot, state.MissionFrom(), state.PickDifficulty()) end
			return math.floor(to * ScreenMotion.Count(true, since(), cameAfter) * opening + 0.5)
		end)
		local faded = derive(function(): number
			if isHeat() then return 0 end
			if since() < cameAfter then return Progress(since(), 0, Timing.OUT) end
			return 1 - Motion.Out(Progress(since(), cameAfter, Timing.FADE))
		end)
		local slide = derive(function(): number
			if isHeat() or since() < cameAfter then return 0 end
			local t = Progress(since(), cameAfter, Timing.LINE)
			return -math.round(Timing.AMOUNT_SLIDE * (1 - Motion.Decelerate(t)))
		end)
		local lift = derive(function(): number
			local after = if isHeat() then 0.3 + Timing.ROLL_STAGGER * slot else cameAfter
			return Motion.Bump(Progress(state.Now(), changedAt(), 0.42, after))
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
						return 1 + 0.16 * lift()
					end,
				}),
			}),
			-- Lettered in its prize's colour; a harder pick lights it white, cooling as it rolls.
			Lettered.Words({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = function()
					return UDim2.new(0, 60 + slide(), 0.5, 0)
				end,
				Text = function()
					if slot == 1 then return `+{Components.Commas(value())}` end
					return Translate.F("+{xp} XP", { xp = value() })
				end,
				IsVerbatim = true,
				Size = Layout.PRIZE_TEXT,
				Color = Parts.PRIZE_COLORS[slot],
				Clock = state.Now,
				SlamAt = state.DifficultyAt,
				IsHeld = true,
				TextTransparency = faded,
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
				return if piece then string.upper(piece.Name) else "MISSION BONUS"
			end,
			Size = Layout.PRIZES_TEXT,
			Color = function()
				local piece = named()
				return if piece then Theme.Rarities[piece.Rarity].Accent else Palette.Gold
			end,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 5,
		}),
		runPay(),
		band,
		pieces,
	})
end

-- `lock` is the picked mission's (Parts.MissionLock).
function Page.Build(
	state: Types.TLobbyState,
	actions: Types.TLobbyActions,
	elapsed: () -> number,
	lock: Parts.TMissionLock
): { any }
	local accent = Parts.ColorSpring(function(): Color3
		return Parts.PickedMission(state).Accent
	end, Timing.ACCENT_PERIOD)
	-- The light crosses it as the screen lands, as each page does, and as its mission unlocks.
	local sheen = derive(function(): number
		local opening = ScreenMotion.Landed(state.IsChoosing(), elapsed())
		if opening > 0 and opening < 1 then return opening end
		if lock.HasPopped() then return Progress(lock.Since(), Opened.SHEEN_AT, Opened.SHEEN) end
		return Progress(state.Now(), state.MissionAt(), Timing.SHEEN, Timing.SHEEN_DELAY)
	end)
	local pages = {}
	for index, mission in MissionsCore.LIST do
		pages[index] = pageOf(state, actions, elapsed, mission)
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
