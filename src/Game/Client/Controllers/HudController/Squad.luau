--!nonstrict
-- The squad screen (UIMatt.md, In-Game HUD - Squad Open), opened from SQUAD on the top bar: the run's scoreboard, one
-- row a player, the local player first. The world dims, the panel drops into place, the header catches the light, and
-- the rows deal in one after another, each counting its numbers up as it lands. While it is up a kill pops its number,
-- a death stings it, the Gold rolls, and a row lights up under the hand; a friend who comes in deals in a row of their
-- own. Under the rows, while there is room, an open place invites a Roblox friend into the run; under the panel,
-- RETURN TO LOBBY is held to leave it. Closed by its X, by a click on the dim, or by the top bar icon. His CONTRABAND
-- column is the run's RELICS (PlanRelics.md), the only place they are drawn: each player's as cards, a row growing a
-- line for each line of them. A card under the hand (or tapped, or pressed: it stays) shows what it does, and on one
-- of the local player's own, DROP throws a copy on the floor for the squad to pick up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local HudScreen = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HudScreen)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Sentence = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Sentence)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local Relics = require(script.Parent.Relics)
local StallCore = require(ReplicatedStorage.Shared.Core.StallCore)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local spring = vide.spring
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Lerp = Motion.Lerp

-- His drawn rects in px at 1080, from the panel's top left corner unless said otherwise. The panel's height follows
-- the rows (a party is four at most, PadsCore), and his four make his 560.
local Layout = table.freeze({
	WIDTH = 1560,
	-- The screen's share down which the panel's middle sits.
	CENTER_Y = 0.4168,
	HEADER = Vector2.new(23, 23),
	HEADER_SIZE = Vector2.new(1434, 75),
	CLOSE = Vector2.new(1467, 27),
	CLOSE_SIZE = 66,
	-- The X: each bar's length and weight.
	CLOSE_BAR = Vector2.new(23, 2),
	-- From the header's corner: the glyph's middle and longer side, then each line's corner and letter height.
	ICON = Vector2.new(43.5, 37),
	ICON_SIZE = 35,
	TITLE = Vector2.new(73, 17),
	TITLE_SIZE = 41,
	INFO = Vector2.new(224, 27),
	INFO_SIZE = 24,
	COLUMNS_Y = 116,
	COLUMNS_SIZE = 23,
	-- Where each column's words and numbers start: the numbers close up on the name so the relics have room for eight
	-- cards a line (his contraband's place). The relics' room stops this far short of a row's right end.
	PLAYER_X = 40,
	KILLS_X = 420,
	DEATHS_X = 525,
	CASH_X = 640,
	RELICS_X = 830,
	RELICS_RIGHT = 14,
	RELICS_COLUMN = 680,
	ROWS = Vector2.new(24, 150),
	-- Rows stand 16 apart: a row's brackets open to 8 px out under the hand.
	ROW_SIZE = Vector2.new(1511, 100),
	ROW_PITCH = 116,
	ROW_GAP = 16,
	ROWS_BOTTOM = 38,
	-- The panel's top is never over TOP, nor over Roblox's buttons where its corner would be under them, and one too tall
	-- for what is left (four players all with two lines of items) has the whole screen drawn smaller, so RETURN TO LOBBY
	-- and FOOT under it stay on the shortest one.
	TOP = 16,
	FOOT = 16,
	-- Drawn smaller too on a screen narrower than it (a tablet's), this far off each side.
	SIDE = 16,
	-- From a row's corner.
	AVATAR = Vector2.new(15, 14),
	AVATAR_SIZE = 72,
	NAME = Vector2.new(106, 20),
	NAME_SIZE = 30,
	TAG = Vector2.new(106, 57),
	TAG_HEIGHT = 26,
	TAG_SIZE = 21,
	NUMBER_Y = 31,
	NUMBER_SIZE = 38,
	CASH_Y = 32,
	CASH_SIZE = 35,
	RELICS_Y = 38,
	RELICS_SIZE = 24,
	-- The relics' sideways scrollbar's middle this far over a row's foot, in the room a row that scrolls keeps under its
	-- cards (Relics.Height), clear of the row's edge and the shade along its bottom.
	RELICS_BAR_UP = 13,
	-- The local player's row wears a bar this wide down its left edge.
	OWN_BAR = 5,
	-- The room round the panel and round a row inside the group that fades it, for the glow and the brackets (a
	-- CanvasGroup clips).
	MARGIN = 48,
	-- A row's glow reaches about 34 px under it in Studio, and its INVITE slab's 40: at 28 it was cut off flat.
	ROW_MARGIN = 44,
	-- The open place's words (from its corner, as a player's name and tag) and its INVITE slab, from its right end.
	INVITE_PICTURE = 64,
	INVITE_SUB_SIZE = 23,
	INVITE_BUTTON = Vector2.new(196, 56),
	INVITE_BUTTON_RIGHT = 14,
	INVITE_TEXT = 24,
	-- RETURN TO LOBBY, centred under the panel: its gap under the panel, size, picture and word.
	LEAVE_GAP = 22,
	LEAVE_SIZE = Vector2.new(420, 72),
	LEAVE_PICTURE = 46,
	LEAVE_PICTURE_X = 44,
	LEAVE_TEXT = 28,
	LEAVE_TEXT_X = 236,
})

-- The open and shut is every screen's (ScreenMotion); only the dim is deeper, over a fight.
local Shared = ScreenMotion.Timing
local Timing = table.freeze({
	DIM = 0.5,
	-- The header's words slide out from behind its left end as every title does (ScreenMotion.Title), and
	-- the light crosses it; the column labels are the panel's first row, a title row of their own.
	TITLE_DELAY = Shared.TITLE_DELAY,
	SHEEN_DELAY = 0.14,
	SHEEN = 0.7,
	COLUMNS_AT = Shared.DEAL_DELAY,
	-- Each row is dealt in from the right a beat after the one above it, on every screen's deal (ScreenMotion), the
	-- light crosses it as it lands, and its numbers count up from nothing.
	ROW = Shared.DEAL,
	ROW_FADE = Shared.FADE,
	ROW_SLIDE = 44,
	ROW_SHEEN_DELAY = 0.2,
	ROW_SHEEN = 0.6,
	COUNT_DELAY = 0.12,
	COUNT = 0.55,
	-- A row's relic cards grow in after it lands, a diagonal wave along them, the last no later than RELIC_WAVE_CAP.
	RELIC_DELAY = 0.16,
	RELIC_STEP = 0.025,
	RELIC_WAVE_CAP = 0.45,
	RELIC_DEAL = 0.3,
	-- The relic tip comes and goes on a spring this quick.
	TIP = 0.12,
	-- From one relic to the next the tip stays up (the hand crosses the gap between cards in this long) and follows on
	-- a spring of this period, as the run's inventory card does in Last Wave.
	TIP_LINGER = 0.12,
	TIP_FOLLOW = 0.1,
	-- Every gesture of an open or a shut is over by now, four rows, their counts and their relic cards included.
	SETTLED = 1.25,
	-- A kill: the number swells and falls straight back, and the row's glow flares.
	KILL = 0.26,
	KILL_SCALE = 0.2,
	KILL_GLOW = 0.4,
	-- A death: the number goes white and falls back to its pink. A colour, not a kick.
	DEATH = 0.55,
	-- Under the hand a row's glow comes up and its brackets open.
	HOVER_GLOW = 0.45,
	-- A friend coming in: their row is dealt in as on an open, born white, with a green flare and the light across it.
	JOIN_FLASH = 0.45,
	JOIN_GLOW = 0.3,
	JOIN_SETTLED = 1.2,
	-- The open place comes and goes, and steps down a row as somebody takes one, on springs.
	INVITE_PERIOD = 0.3,
	-- Sent: its slab flashes and throws one ring this far, in px, and the picture pops this much. At rest its glow is
	-- fainter than a player's row.
	INVITED = 0.5,
	INVITED_RING = 30,
	INVITED_POP = 0.3,
	INVITED_POP_SCALE = 0.25,
	INVITE_GLOW = 0.85,
	-- RETURN TO LOBBY drops in last, after the rows, and goes with the panel. Full, it flashes, throws one ring and
	-- closes its brackets; its words cross-fade.
	LEAVE_DELAY = Shared.EXIT_DELAY,
	LEAVE_DROP = Shared.PIECE_DROP,
	LEAVE_FLASH = 0.5,
	LEAVE_RING = 0.6,
	LEAVE_RING_GROWTH = 36,
	LEAVE_WORD_PERIOD = 0.12,
	-- A word coming in drops this many px into place. Held, the button swells this much and the house grows this much;
	-- full, the house pops this much.
	LEAVE_WORD_DROP = 6,
	LEAVE_HOLD_SWELL = 0.03,
	LEAVE_HOLD_GROW = 0.14,
	LEAVE_POP_SCALE = 0.2,
	-- Let go too soon, it shakes its head: it has to be held.
	LEAVE_SHAKE = 0.36,
	LEAVE_SHAKE_PX = 5,
})

-- Each row's colour in party order, as his four, and how far its face warms toward it at the bottom.
local ACCENTS = table.freeze({
	table.freeze({ Color = Palette.Pink, Tint = 0.38 }),
	table.freeze({ Color = Palette.Green, Tint = 0.17 }),
	table.freeze({ Color = Palette.Gold, Tint = 0.17 }),
	table.freeze({ Color = Palette.Steel, Tint = 0.2 }),
})
-- A class's tag and the frame round its player's face: his SURVIVOR grey, the only class there is.
local TAG_COLOR = Color3.fromRGB(153, 153, 173)
local ROW_GLOW = 0.7

local Squad = {}

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 2,
		props,
	})
end

-- A player's face in his frame: the class colour round an ink square that warms toward it at the bottom, and four
-- small brackets standing off it.
local function avatar(member: () -> Types.TSquadMember): Frame
	return create("Frame")({
		Name = "Avatar",
		Position = UDim2.fromOffset(Layout.AVATAR.X, Layout.AVATAR.Y),
		Size = UDim2.fromOffset(Layout.AVATAR_SIZE, Layout.AVATAR_SIZE),
		BackgroundColor3 = TAG_COLOR,
		BorderSizePixel = 0,
		ZIndex = 2,
		create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		create("Frame")({
			Name = "Face",
			Position = UDim2.fromOffset(2, 2),
			Size = UDim2.new(1, -4, 1, -4),
			BorderSizePixel = 0,
			create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
			Components.Gradient({
				{ 0, Palette.Ink },
				{ 0.4, Palette.Ink:Lerp(TAG_COLOR, 0.1) },
				{ 0.6, Palette.Ink:Lerp(TAG_COLOR, 0.2) },
				{ 1, Palette.Ink:Lerp(TAG_COLOR, 0.55) },
			}),
			create("ImageLabel")({
				Name = "Head",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Image = function()
					return `rbxthumb://type=AvatarHeadShot&id={member().UserId}&w=150&h=150`
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
			}),
		}),
		Components.Brackets(nil, 0.7, 22),
	})
end

local function classTag(member: () -> Types.TSquadMember): Frame
	return Components.Tag({
		Accent = TAG_COLOR,
		Text = function()
			return string.upper(member().ClassName())
		end,
		IsInk = true,
		Height = Layout.TAG_HEIGHT,
		TextSize = Layout.TAG_SIZE,
		Pad = 12,
	}, {
		Name = "Class",
		Position = UDim2.fromOffset(Layout.TAG.X, Layout.TAG.Y),
		ZIndex = 2,
	})
end

-- The relics' room on a row: from the row's left, and its width.
local RELICS_LEFT = Layout.RELICS_X - Layout.ROWS.X
local RELICS_WIDTH = Layout.ROW_SIZE.X - RELICS_LEFT - Layout.RELICS_RIGHT
-- The scroll window reaches this far past the room each side, so the cards' glow fades before it is cut off (a glow cut
-- flat at the window's end read as a hard line).
local RELICS_GLOW = 9
local CLIP_LEFT = RELICS_LEFT - RELICS_GLOW
local CLIP_WIDTH = RELICS_WIDTH + 2 * RELICS_GLOW

-- How tall `member`'s row is: one line of relic cards in his 80, and a line more for every line more they hold.
local function rowHeight(member: Types.TSquadMember): number
	return Relics.Height(#member.Relics(), RELICS_WIDTH, Layout.ROW_SIZE.Y)
end

-- A relic card the tip can be on: its card, its holder, and where its card stands in the window (top left).
type TTipKey = {
	Slot: Types.TRelicSlot,
	Member: () -> Types.TSquadMember,
	At: () -> Vector2,
}

-- The relic tip's state: the card under the hand, the card pinned by a press (a tap on a phone), whether the hand is
-- on the tip itself, and the card it shows (kept while it goes).
type TTip = {
	Hovered: (TTipKey?) -> TTipKey?,
	Pinned: (TTipKey?) -> TTipKey?,
	IsOver: (boolean?) -> boolean,
	Last: (TTipKey?) -> TTipKey?,
}

-- A story's tip pinned from the start: on card `Card` of row `Row`.
type TPin = { Row: number, Card: number }

-- One player's row. `elapsed` is the seconds since the screen was opened or shut, `shown` how much of the screen is
-- there (0 to 1), `top` where its row stands under the first's top, `relicClock` the relic cards' clock (held while
-- the screen is not drawn).
local function row(
	state: Types.THudState,
	elapsed: () -> number,
	shown: () -> number,
	tops: () -> { number },
	tip: TTip,
	relicClock: () -> number,
	pin: TPin?
): (() -> Types.TSquadMember, number) -> Frame
	return function(member: () -> Types.TSquadMember, index: number): Frame
		local accent = ACCENTS[(index - 1) % #ACCENTS + 1]
		local delay = ScreenMotion.Deal(0, index)
		local isHovered = source(false)
		local hover = Hand.Spring(function()
			return if isHovered() then 1 else 0
		end, 0.2, 0.9)
		-- Where it stands and how tall it is, sprung as a relic's line comes or goes.
		local top = Hand.Spring(function(): number
			return tops()[index] or 0
		end, 0.3, 0.85)
		local tall = Hand.Spring(function(): number
			return rowHeight(member())
		end, 0.3, 0.85)
		local relics = function(): { Types.TRelicSlot }
			return member().Relics()
		end

		-- 0 to 1 as the row's own gestures run after the screen opens; all done while it shuts.
		local function since(after: number, seconds: number): number
			if not state.IsSquadOpen() then return 1 end
			return Progress(elapsed(), delay + after, seconds)
		end

		local counted = function(): number
			return Motion.Out(since(Timing.COUNT_DELAY, Timing.COUNT))
		end
		-- 1 falling to 0 after a kill and after a death. Derived, so that once they are back at 0 the HUD's clock,
		-- which ticks for every coin that lands, redraws nothing here.
		local killed = derive(function(): number
			return Motion.Fade(state.Now(), member().KilledAt(), Timing.KILL)
		end)
		local stung = derive(function(): number
			return Motion.Fade(state.Now(), member().DiedAt(), Timing.DEATH)
		end)
		-- Seconds since they came into the run, held once their row has landed.
		local joined = derive(function(): number
			return math.min(state.Now() - member().JoinedAt(), Timing.JOIN_SETTLED)
		end)
		local flashed = function(): number
			return Motion.Fade(joined(), 0, Timing.JOIN_FLASH)
		end
		local slide = function(): number
			local dealt = math.min(since(0, Timing.ROW), Progress(joined(), 0, Timing.ROW))
			return Timing.ROW_SLIDE * (1 - Motion.Decelerate(dealt))
		end
		-- How faded the row is (its group's).
		local fade = function(): number
			if not state.IsSquadOpen() then return 1 - shown() end
			return 1 - Motion.Out(math.min(since(0, Timing.ROW_FADE), Progress(joined(), 0, Timing.ROW_FADE)))
		end
		-- Its words and numbers stand in his 80 px band, in the middle of a taller row.
		local bandY = function(): number
			return math.round((tall() - Layout.ROW_SIZE.Y) / 2)
		end

		-- Past two lines the cards run on sideways in a ScrollingFrame; the tip follows the scroll (design px).
		local span = derive(function(): number
			return Relics.Span(#relics(), RELICS_WIDTH)
		end)
		local scrolled = source(0)

		local function relicCard(slot: Types.TRelicSlot): TextButton
			local place = derive(function(): number
				return table.find(relics(), slot) or 1
			end)
			local count = derive(function(): number
				return #relics()
			end)
			local target = derive(function(): Vector2
				return Relics.At(place(), count(), RELICS_WIDTH)
			end)
			local x = Hand.Spring(function(): number
				return target().X
			end, 0.3, 0.8)
			local y = Hand.Spring(function(): number
				return target().Y
			end, 0.3, 0.8)
			local key: TTipKey = {
				Slot = slot,
				Member = member,
				At = function(): Vector2
					return Vector2.new(
						Layout.ROWS.X + slide() + RELICS_LEFT + x() - scrolled(),
						Layout.ROWS.Y + top() + y()
					)
				end,
			}

			local card = Relics.Card({
				Slot = slot,
				Clock = relicClock,
				BoostUntil = function(): number
					return member().BoostUntil()
				end,
				Position = function(): Vector2
					return Vector2.new(RELICS_GLOW + x(), y())
				end,
				Dealt = function(): number
					local wave = math.min(place() - 1, Timing.RELIC_WAVE_CAP / Timing.RELIC_STEP)
					return since(Timing.RELIC_DELAY + wave * Timing.RELIC_STEP, Timing.RELIC_DEAL)
				end,
				IsPicked = function(): boolean
					return tip.Pinned() == key
				end,
				OnHover = function(isOn: boolean)
					if isOn then
						-- A frame later: a card under the tip hears the hand too, and the tip keeps it.
						task.defer(function()
							if tip.IsOver() then return end
							tip.Hovered(key)
						end)
					elseif tip.Hovered() == key then
						tip.Hovered(nil)
					end
				end,
				OnPress = function()
					if tip.Pinned() == key then
						tip.Pinned(nil)
						return
					end
					tip.Pinned(key)
				end,
			})
			if pin and pin.Row == index and pin.Card == place() then
				tip.Pinned(key)
				tip.Last(key)
			end
			vide.cleanup(function()
				if tip.Hovered() == key then tip.Hovered(nil) end
				if tip.Pinned() == key then tip.Pinned(nil) end
			end)

			return card
		end

		local scroller = create("ScrollingFrame")({
			Name = "Relics",
			Position = UDim2.fromOffset(CLIP_LEFT, 0),
			Size = UDim2.new(0, CLIP_WIDTH, 1, 0),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollingDirection = Enum.ScrollingDirection.X,
			ElasticBehavior = Enum.ElasticBehavior.Never,
			CanvasSize = function()
				return UDim2.fromOffset(span() + 2 * RELICS_GLOW, 0)
			end,
			ScrollingEnabled = function()
				return span() > RELICS_WIDTH
			end,
			Selectable = false,
			ZIndex = 3,
			Scrollbar.EngineBarHidden,
			vide.values(relics, relicCard),
		}) :: ScrollingFrame
		-- CanvasPosition is in screen px: design px are the window's width over its drawn width (the window is
		-- sized in offset across, not up, so Scrollbar.Units, which reads its height, would read 1 and overshoot).
		scroller:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			local drawn = scroller.AbsoluteWindowSize.X
			local units = if drawn > 0 then drawn / CLIP_WIDTH else 1
			scrolled(scroller.CanvasPosition.X / units)
		end)

		local group = create("CanvasGroup")({
			Name = "Group",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			GroupTransparency = fade,
			Components.Card({
				Accent = accent.Color,
				Tint = accent.Tint,
				Edge = 2,
				Wide = true,
				Glow = function()
					return accent.Color:Lerp(Palette.Green, flashed())
				end,
				GlowTransparency = function()
					local lit = killed()
					local glow = Lerp(Lerp(ROW_GLOW, Timing.HOVER_GLOW, hover()), Timing.KILL_GLOW, lit * lit)
					return Lerp(glow, Timing.JOIN_GLOW, flashed())
				end,
			}, {
				Name = "Face",
				Position = UDim2.fromOffset(Layout.ROW_MARGIN, Layout.ROW_MARGIN),
				Size = function()
					return UDim2.fromOffset(Layout.ROW_SIZE.X, math.round(tall()))
				end,
				MouseEnter = function()
					isHovered(true)
				end,
				MouseLeave = function()
					isHovered(false)
				end,
				Components.Brackets(hover, 0.65, 20),
				if index == 1
					then create("Frame")({
						Name = "Own",
						Size = UDim2.new(0, Layout.OWN_BAR, 1, 0),
						BackgroundTransparency = 1,
						ClipsDescendants = true,
						ZIndex = 2,
						create("Frame")({
							Size = UDim2.new(0, Layout.OWN_BAR * 2, 1, 0),
							BackgroundColor3 = accent.Color,
							BorderSizePixel = 0,
							create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
						}),
					})
					else nil,
				create("Frame")({
					Name = "Band",
					Position = function()
						return UDim2.fromOffset(0, bandY())
					end,
					Size = UDim2.new(1, 0, 0, Layout.ROW_SIZE.Y),
					BackgroundTransparency = 1,
					ZIndex = 2,
					avatar(member),
					label({
						Name = "Name",
						Position = UDim2.fromOffset(Layout.NAME.X, Layout.NAME.Y),
						Size = UDim2.fromOffset(Layout.KILLS_X - Layout.ROWS.X - Layout.NAME.X - 24, Layout.NAME_SIZE),
						TextSize = Layout.NAME_SIZE,
						TextTruncate = Enum.TextTruncate.AtEnd,
						-- A player's name.
						AutoLocalize = false,
						Text = function()
							return string.upper(member().Name)
						end,
					}),
					classTag(member),
					label({
						Name = "Kills",
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.fromOffset(
							Layout.KILLS_X - Layout.ROWS.X,
							Layout.NUMBER_Y + Layout.NUMBER_SIZE / 2
						),
						Size = UDim2.fromOffset(90, Layout.NUMBER_SIZE),
						TextSize = Layout.NUMBER_SIZE,
						AutoLocalize = false,
						Text = function()
							return Components.Commas(math.round(member().Kills() * counted()))
						end,
						create("UIScale")({
							Scale = function()
								local swell = killed()
								return 1 + Timing.KILL_SCALE * swell * swell
							end,
						}),
					}),
					label({
						Name = "Deaths",
						Position = UDim2.fromOffset(Layout.DEATHS_X - Layout.ROWS.X, Layout.NUMBER_Y),
						Size = UDim2.fromOffset(80, Layout.NUMBER_SIZE),
						TextSize = Layout.NUMBER_SIZE,
						TextColor3 = function()
							local sting = stung()
							return Palette.Pink:Lerp(Palette.White, sting * sting)
						end,
						AutoLocalize = false,
						Text = function()
							return tostring(math.round(member().Deaths() * counted()))
						end,
					}),
					label({
						Name = "Cash",
						Position = UDim2.fromOffset(Layout.CASH_X - Layout.ROWS.X, Layout.CASH_Y),
						Size = UDim2.fromOffset(Layout.RELICS_X - Layout.CASH_X - 8, Layout.CASH_SIZE),
						-- A long run's Gold has six digits: smaller, never into the items.
						TextSize = TextFit.Fit(function(): string
							return `${Components.Commas(member().Cash())}`
						end, Layout.CASH_SIZE, Layout.RELICS_X - Layout.CASH_X - 16),
						TextColor3 = Palette.Gold,
						AutoLocalize = false,
						Text = function()
							return `${Components.Commas(math.round(member().Cash() * counted()))}`
						end,
					}),
					-- His lavender where nothing is held yet.
					label({
						Name = "NoRelics",
						Position = UDim2.fromOffset(RELICS_LEFT, Layout.RELICS_Y),
						Size = UDim2.fromOffset(RELICS_WIDTH, Layout.RELICS_SIZE),
						TextSize = Layout.RELICS_SIZE,
						TextColor3 = Sentence.Color,
						TextTransparency = 0.35,
						Visible = function()
							return #relics() == 0
						end,
						Text = "NONE YET",
					}),
				}),
				scroller,
				Scrollbar.Build(scroller, {
					Length = RELICS_WIDTH,
					IsAcross = true,
					Accent = accent.Color,
					Shown = function(): number
						return 1 - fade()
					end,
				}, {
					Name = "RelicsBar",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = function()
						return UDim2.fromOffset(RELICS_LEFT, math.round(tall()) - Layout.RELICS_BAR_UP)
					end,
					ZIndex = 4,
				}),
				create("Frame")({
					Name = "SheenWindow",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ClipsDescendants = true,
					ZIndex = 5,
					Components.Sheen(function()
						return math.min(
							since(Timing.ROW_SHEEN_DELAY, Timing.ROW_SHEEN),
							Progress(joined(), Timing.ROW_SHEEN_DELAY, Timing.ROW_SHEEN)
						)
					end, 3),
				}),
				-- Born white as they come in.
				create("Frame")({
					Name = "JoinFlash",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Palette.White,
					BorderSizePixel = 0,
					ZIndex = 6,
					Visible = function()
						return flashed() > 0
					end,
					BackgroundTransparency = function()
						local left = flashed()
						return 1 - 0.8 * left * left
					end,
					create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
				}),
			}),
		})

		return create("Frame")({
			Name = `Row{index}`,
			Position = function()
				return UDim2.fromOffset(math.round(slide()) - Layout.ROW_MARGIN, math.round(top()) - Layout.ROW_MARGIN)
			end,
			Size = function()
				return UDim2.fromOffset(
					Layout.ROW_SIZE.X + Layout.ROW_MARGIN * 2,
					math.round(tall()) + Layout.ROW_MARGIN * 2
				)
			end,
			BackgroundTransparency = 1,
			group,
		})
	end
end

-- The open place under the rows: the add-a-friend picture where a face would be, the words where a name would be, and
-- a green INVITE at the right end. The whole row is one button. It deals in after the last row, and moves down as
-- somebody takes a row or a row grows. `present` is how much of it there is (it comes and goes with the room in the run).
local function inviteRow(
	state: Types.THudState,
	actions: Types.TActions,
	elapsed: () -> number,
	shown: () -> number,
	present: () -> number,
	tops: () -> { number }
): CanvasGroup
	local hand = Hand.React("Operate")
	local slot = Hand.Spring(function(): number
		local list = tops()
		return list[#list] or 0
	end, Timing.INVITE_PERIOD)
	-- 0 to 1 as it is dealt in after the screen opens, after the rows above it; all done while it shuts.
	local function since(after: number, seconds: number): number
		if not state.IsSquadOpen() then return 1 end
		local delay = ScreenMotion.Deal(0, #state.Squad() + 1)
		return Progress(elapsed(), delay + after, seconds)
	end
	-- Seconds since an invite went out, held once its answer is over.
	local invited = derive(function(): number
		return math.min(state.Now() - state.InvitedAt(), Timing.INVITED)
	end)
	local slab = Layout.INVITE_BUTTON

	return create("CanvasGroup")({
		Name = "Invite",
		Position = function()
			local slide = Timing.ROW_SLIDE * (1 - Motion.Decelerate(since(0, Timing.ROW)))
			return UDim2.fromOffset(math.round(slide) - Layout.ROW_MARGIN, math.round(slot()) - Layout.ROW_MARGIN)
		end,
		Size = UDim2.fromOffset(Layout.ROW_SIZE.X + Layout.ROW_MARGIN * 2, Layout.ROW_SIZE.Y + Layout.ROW_MARGIN * 2),
		BackgroundTransparency = 1,
		Visible = function()
			return present() > 0.01
		end,
		GroupTransparency = function()
			local dealt = if state.IsSquadOpen() then Motion.Out(since(0, Timing.ROW_FADE)) else shown()
			return 1 - dealt * present()
		end,
		Components.Button({
			Name = "Face",
			Position = UDim2.fromOffset(Layout.ROW_MARGIN, Layout.ROW_MARGIN),
			Size = UDim2.fromOffset(Layout.ROW_SIZE.X, Layout.ROW_SIZE.Y),
			BackgroundTransparency = 1,
			Activated = function()
				hand.Commit()
				actions.InviteFriend()
			end,
			hand.Events,
			-- A quiet steel edge: the rows' green is a player's colour, and the open place is nobody yet. Its colour is
			-- its INVITE.
			Components.Card({
				Accent = Palette.Steel,
				Tint = 0.06,
				Edge = 2,
				Wide = true,
				GlowTransparency = function()
					return Lerp(Timing.INVITE_GLOW, Timing.HOVER_GLOW, hand.Light())
				end,
			}, {
				Name = "Card",
				Size = UDim2.fromScale(1, 1),
				Components.Brackets(hand.Rise, 0.65, 20),
				Hand.WashLayer(hand, 2, 2),
				Components.Picture(EIcons.AddFriend, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(
						Layout.AVATAR.X + Layout.AVATAR_SIZE / 2,
						Layout.AVATAR.Y + Layout.AVATAR_SIZE / 2
					),
					Size = Components.PictureBox(Layout.INVITE_PICTURE),
					ZIndex = 3,
					create("UIScale")({
						Scale = function()
							local pop = Motion.Bump(Progress(invited(), 0, Timing.INVITED_POP))
							return 1 + 0.08 * hand.Rise() + Timing.INVITED_POP_SCALE * pop
						end,
					}),
				}),
				label({
					Name = "Title",
					Position = UDim2.fromOffset(Layout.NAME.X, Layout.NAME.Y),
					Size = UDim2.fromOffset(600, Layout.NAME_SIZE),
					TextSize = Layout.NAME_SIZE,
					ZIndex = 3,
					Text = "INVITE A FRIEND",
				}),
				label({
					Name = "Sub",
					Position = UDim2.fromOffset(Layout.NAME.X, Layout.TAG.Y + 3),
					Size = UDim2.fromOffset(600, Layout.INVITE_SUB_SIZE),
					FontFace = Sentence.Font,
					TextSize = Layout.INVITE_SUB_SIZE,
					TextColor3 = Sentence.Color,
					ZIndex = 3,
					Text = "Bring a Roblox friend into this run.",
				}),
				create("Frame")({
					Name = "Send",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -Layout.INVITE_BUTTON_RIGHT, 0.5, 0),
					Size = UDim2.fromOffset(slab.X, slab.Y),
					BackgroundTransparency = 1,
					ZIndex = 3,
					create("UIScale")({ Scale = hand.Scale }),
					Components.Slab({
						Kind = "Go",
						GlowTransparency = function()
							return 0.6 - 0.3 * hand.Light()
						end,
					}, {
						Name = "Slab",
						Size = UDim2.fromScale(1, 1),
						Components.Sheen(hand.Glint, 3, slab.X / slab.Y),
						Lettered.Tracked({
							Text = Translate.Mark("INVITE"),
							Size = Layout.INVITE_TEXT,
							Tracking = 2,
							Color = Components.SlabColor("Go"),
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(0.5, 0.5),
							ZIndex = 4,
						}),
						create("Frame")({
							Name = "Flash",
							Size = UDim2.fromScale(1, 1),
							BackgroundColor3 = Palette.White,
							BorderSizePixel = 0,
							ZIndex = 5,
							Visible = function()
								return invited() < Timing.INVITED
							end,
							BackgroundTransparency = function()
								local left = Motion.Fade(invited(), 0, Timing.INVITED)
								return 1 - 0.85 * left * left
							end,
							create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
						}),
					}),
					create("Frame")({
						Name = "Ring",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						BackgroundTransparency = 1,
						Visible = function()
							return invited() < Timing.INVITED
						end,
						Size = function()
							local grown =
								math.round(Timing.INVITED_RING * Motion.Out(Progress(invited(), 0, Timing.INVITED)))
							return UDim2.new(1, grown * 2, 1, grown * 2)
						end,
						create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
						create("UIStroke")({
							Thickness = 2,
							Color = Palette.Green,
							Transparency = function()
								return 1 - 0.9 * Motion.Fade(invited(), 0, Timing.INVITED)
							end,
						}),
					}),
				}),
			}),
		}),
	})
end

-- RETURN TO LOBBY, held to leave: the house, the words, and a white fill that sweeps across the slab while it is held.
-- Full, it flashes, throws one ring and closes its brackets, and the server sends the player off. `top` is where it
-- stands under the panel, `gone` how far it still has to come (1 to 0).
local function leaveButton(
	state: Types.THudState,
	actions: Types.TActions,
	top: () -> number,
	gone: () -> number
): TextButton
	local leave = state.Leave
	local hand = Hand.React("Operate")
	local size = Layout.LEAVE_SIZE
	-- Seconds since the hold filled, held once its answer is over.
	local sent = derive(function(): number
		return math.min(state.Now() - leave.SentAt(), Timing.LEAVE_RING)
	end)
	local isSent = derive(function(): boolean
		return leave.Word() == "Sent"
	end)
	-- Seconds since a press let go too soon, held once its shake is over.
	local tapped = derive(function(): number
		return math.min(state.Now() - leave.TappedAt(), Timing.LEAVE_SHAKE)
	end)

	-- Held, the hand says so: it fills the button.
	vide.effect(function()
		local isPressed = hand.IsPressed()
		vide.untrack(function()
			actions.HoldLeave(isPressed)
		end)
	end)

	-- `text`: its source words (Lettered translates them).
	local function word(name: string, text: string): Frame
		local present = Hand.Spring(function(): number
			return if leave.Word() == name then 1 else 0
		end, Timing.LEAVE_WORD_PERIOD)
		return Lettered.Tracked({
			Text = text,
			Size = Layout.LEAVE_TEXT,
			Tracking = 2,
			Color = Components.SlabColor("Pink"),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(0, Layout.LEAVE_TEXT_X, 0.5, -math.round(Timing.LEAVE_WORD_DROP * (1 - present())))
			end,
			TextTransparency = function()
				return 1 - present()
			end,
			ZIndex = 4,
		})
	end

	return Components.Button({
		Name = "ReturnToLobby",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local shake = Timing.LEAVE_SHAKE_PX
				* Motion.Shake(Progress(tapped(), 0, Timing.LEAVE_SHAKE), leave.TappedAt())
			return UDim2.new(0.5, math.round(shake), 0, top() + size.Y / 2 - math.round(Timing.LEAVE_DROP * gone()))
		end,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Visible = function()
			return gone() < 0.999
		end,
		Activated = function()
			hand.Commit()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return (1 - gone()) * (hand.Scale() + Timing.LEAVE_HOLD_SWELL * leave.Fill())
			end,
		}),
		Components.Slab({
			Kind = "Pink",
			Brackets = hand.Rise,
			BracketsClosed = isSent,
			GlowTransparency = function()
				return 0.6 - 0.3 * math.max(hand.Light(), leave.Fill())
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(hand.Glint, 3, size.X / size.Y),
			create("Frame")({
				Name = "FillWindow",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				ZIndex = 3,
				Visible = function()
					return leave.Fill() > 0
				end,
				create("Frame")({
					Name = "Fill",
					Size = function()
						return UDim2.fromScale(leave.Fill(), 1)
					end,
					BackgroundColor3 = Palette.White,
					BackgroundTransparency = 0.72,
					BorderSizePixel = 0,
					create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
				}),
			}),
			Components.Picture(EIcons.Home, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, Layout.LEAVE_PICTURE_X, 0.5, 0),
				Size = Components.PictureBox(Layout.LEAVE_PICTURE),
				ZIndex = 4,
				create("UIScale")({
					Scale = function()
						local pop = Motion.Bump(Progress(sent(), 0, Timing.LEAVE_FLASH))
						return 1
							+ 0.06 * hand.Rise()
							+ Timing.LEAVE_HOLD_GROW * leave.Fill()
							+ Timing.LEAVE_POP_SCALE * pop
					end,
				}),
			}),
			word("Rest", Translate.Mark("RETURN TO LOBBY")),
			word("Hold", Translate.Mark("HOLD TO LEAVE")),
			word("Sent", Translate.Mark("LEAVING...")),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 5,
				Visible = function()
					return sent() < Timing.LEAVE_FLASH
				end,
				BackgroundTransparency = function()
					local left = Motion.Fade(sent(), 0, Timing.LEAVE_FLASH)
					return 1 - 0.9 * left * left
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
		}),
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
			Visible = function()
				return sent() < Timing.LEAVE_RING
			end,
			Size = function()
				local grown = math.round(Timing.LEAVE_RING_GROWTH * Motion.Out(Progress(sent(), 0, Timing.LEAVE_RING)))
				return UDim2.new(1, grown * 2, 1, grown * 2)
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
			create("UIStroke")({
				Thickness = 2,
				Color = Palette.Pink,
				Transparency = function()
					return 1 - 0.9 * Motion.Fade(sent(), 0, Timing.LEAVE_RING)
				end,
			}),
		}),
	}) :: TextButton
end

-- His pink square with a thin white X. Under the hand it grows a little and the X turns a quarter; pressed, it dips.
local function closeButton(actions: Types.TActions): TextButton
	local isHovered = source(false)
	local isPressed = source(false)
	local hover = Hand.Spring(function()
		return if isHovered() then 1 else 0
	end, 0.22, 0.85)
	local scale = spring(function()
		return if isPressed() then 0.93 elseif isHovered() then 1.06 else 1
	end, 0.16, 0.85)

	local function bar(rotation: number): Frame
		return create("Frame")({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(Layout.CLOSE_BAR.X, Layout.CLOSE_BAR.Y),
			Rotation = function()
				return rotation + 90 * hover()
			end,
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 2,
		})
	end

	return Components.Button({
		Name = "Close",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.CLOSE.X + Layout.CLOSE_SIZE / 2, Layout.CLOSE.Y + Layout.CLOSE_SIZE / 2),
		Size = UDim2.fromOffset(Layout.CLOSE_SIZE, Layout.CLOSE_SIZE),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Activated = actions.CloseSquad,
		MouseEnter = function()
			isHovered(true)
		end,
		MouseLeave = function()
			isHovered(false)
			isPressed(false)
		end,
		MouseButton1Down = function()
			isPressed(true)
		end,
		MouseButton1Up = function()
			isPressed(false)
		end,
		create("UIScale")({ Scale = scale }),
		Components.Slab({
			Kind = "Pink",
			GlowTransparency = function()
				return Lerp(0.6, 0.4, hover())
			end,
		}, {
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			bar(45),
			bar(-45),
		}),
	}) :: TextButton
end

-- His pink bar across the top: the glyph, SQUAD, the wave and the run's clock.
local function header(state: Types.THudState, elapsed: () -> number): Frame
	-- Px left of their place the words are as they arrive; 0 while the screen shuts.
	local slide = function(): number
		return math.round(ScreenMotion.Title(state.IsSquadOpen(), elapsed(), Timing.TITLE_DELAY))
	end
	-- The words fade up on their own clock as they slide; shutting, they leave with the panel.
	local hidden = function(): number
		if not state.IsSquadOpen() then return 0 end
		return 1 - ScreenMotion.Shown(true, elapsed(), Timing.TITLE_DELAY)
	end

	return Components.Slab({ Kind = "Pink", GlowTransparency = 0.45 }, {
		Name = "Header",
		Position = UDim2.fromOffset(Layout.HEADER.X, Layout.HEADER.Y),
		Size = UDim2.fromOffset(Layout.HEADER_SIZE.X, Layout.HEADER_SIZE.Y),
		ZIndex = 2,
		create("Frame")({
			Name = "Words",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 2,
			create("Frame")({
				Name = "Title",
				Position = function()
					return UDim2.fromOffset(slide(), 0)
				end,
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Components.Picture(EIcons.Squad, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.ICON.X, Layout.ICON.Y),
					Size = Components.PictureBox(Layout.ICON_SIZE),
					ImageTransparency = hidden,
				}),
				label({
					Position = UDim2.fromOffset(Layout.TITLE.X, Layout.TITLE.Y),
					Size = UDim2.fromOffset(150, Layout.TITLE_SIZE),
					-- Fitted to its translation, short of the line beside it.
					TextSize = TextFit.Fit("SQUAD", Layout.TITLE_SIZE, Layout.INFO.X - Layout.TITLE.X - 4),
					TextTransparency = hidden,
					AutoLocalize = false,
					Text = function()
						return Translate.T("SQUAD")
					end,
				}),
				label({
					Position = UDim2.fromOffset(Layout.INFO.X, Layout.INFO.Y),
					Size = UDim2.fromOffset(400, Layout.INFO_SIZE),
					TextSize = Layout.INFO_SIZE,
					TextTransparency = hidden,
					AutoLocalize = false,
					Text = function()
						local seconds = state.RunSeconds()
						return Translate.F("WAVE {wave}  ·  {time}", {
							wave = state.Round(),
							time = `{seconds // 60}:{string.format("%02d", seconds % 60)}`,
						})
					end,
				}),
			}),
			Components.Sheen(function()
				if not state.IsSquadOpen() then return 1 end
				return Progress(elapsed(), Timing.SHEEN_DELAY, Timing.SHEEN)
			end, 3),
		}),
	})
end

-- The items column's words: ITEMS, how many the local player holds (relics, upgrades and one-use abilities), and how to
-- drop a relic with the hand they use once they hold one.
local function relicsWords(state: Types.THudState): string
	local own = state.Squad()[1]
	local count, relics = 0, 0
	if own and own.IsSelf then
		for _, slot in own.Relics() do
			count += slot.Copies()
			-- An upgrade's or an ability's card is no relic to drop.
			if not slot.Info then
				relics += slot.Copies()
			end
		end
	end
	if count == 0 then return Translate.T("ITEMS") end
	if relics == 0 then return Translate.F("ITEMS {count}", { count = count }) end
	-- The count in the word's own lavender, the hint well apart from it (the user: one colour for the word and its count).
	local values = { count = count, color = Palette.Green:ToHex() }
	if Pad.IsTouch() then
		return Translate.F('ITEMS {count}    ·    <font color="#{color}">TAP A RELIC TO DROP</font>', values)
	end
	if Pad.IsActive() then
		return Translate.F('ITEMS {count}    ·    <font color="#{color}">SELECT A RELIC TO DROP</font>', values)
	end
	return Translate.F('ITEMS {count}    ·    <font color="#{color}">HOVER A RELIC TO DROP</font>', values)
end

-- The squad screen. `pin` is a story's: its relic tip pinned on a card from the start.
function Squad.Build(state: Types.THudState, actions: Types.TActions, pin: TPin?): Frame
	-- Seconds since the screen was opened or shut, held once every gesture is over: the HUD's clock ticks for other
	-- pieces too, and held, nothing below is worked out again for them.
	local elapsed = derive(function(): number
		return math.min(state.Now() - state.SquadToggledAt(), Timing.SETTLED)
	end)
	-- How much of the screen is there, 0 to 1: its fade, on the clock both ways.
	local shown = function(): number
		return ScreenMotion.Shown(state.IsSquadOpen(), elapsed())
	end
	local isDrawn = derive(function(): boolean
		return shown() > 0.001
	end)
	-- How far under its place the panel is, in px.
	local drop = function(): number
		return ScreenMotion.Drop(state.IsSquadOpen(), elapsed())
	end
	-- How much of the open place there is: it comes and goes with the room in the run.
	local invitePresent = Hand.Spring(function(): number
		return if state.CanInvite() then 1 else 0
	end, Timing.INVITE_PERIOD)
	-- Each row's top under the first's, and last, where the open place stands: each row as tall as its relics make it.
	local tops = derive(function(): { number }
		local list = {}
		local y = 0
		for index, member in state.Squad() do
			list[index] = y
			y += rowHeight(member) + Layout.ROW_GAP
		end
		list[#list + 1] = math.max(y, Layout.ROW_PITCH)
		return list
	end)
	local rowsTall = Hand.Spring(function(): number
		local list = tops()
		return list[#list]
	end, 0.3, 0.85)
	-- The rows and the open place; whole px, so a glide writes the size only as it crosses one.
	local height = derive(function(): number
		return math.round(
			Layout.ROWS.Y + rowsTall() + invitePresent() * Layout.ROW_PITCH - Layout.ROW_GAP + Layout.ROWS_BOTTOM
		)
	end)
	local highest = derive(function(): number
		return HudScreen.Top((HudScreen.Size().X - Layout.WIDTH) / 2, Layout.TOP)
	end)
	local fit = derive(function(): number
		local tallest = HudScreen.Size().Y - highest() - Layout.LEAVE_GAP - Layout.LEAVE_SIZE.Y - Layout.FOOT
		-- 0 until the HUD has measured it.
		local screen = state.ScreenWidth()
		local across = if screen > 0 then (screen - 2 * Layout.SIDE) / Layout.WIDTH else 1
		return math.min(1, across, tallest / height())
	end)
	-- How far a tall panel stands under its usual middle, for its top to clear the screen's or Roblox's buttons.
	local lowered = derive(function(): number
		local over = highest() + fit() * height() / 2 - Layout.CENTER_Y * HudScreen.Size().Y
		return math.max(0, math.round(over))
	end)
	-- RETURN TO LOBBY: 1 to 0 as it drops in, last, after the rows, and shrinks away as every screen's EXIT does.
	local leaveGone = function(): number
		return ScreenMotion.Gone(state.IsSquadOpen(), elapsed(), Timing.LEAVE_DELAY)
	end
	-- The relic cards' clock, held while the screen is not drawn: nothing on it moves for nobody.
	local heldClock = 0
	local relicClock = derive(function(): number
		if isDrawn() then heldClock = state.Relics.Clock() end
		return heldClock
	end)

	-- The relic tip: on the card under the hand, or the one pressed (a tap), kept while the hand is on the tip itself,
	-- gone with its card or the screen.
	local tip: TTip = {
		Hovered = source(nil :: TTipKey?),
		Pinned = source(nil :: TTipKey?),
		IsOver = source(false),
		Last = source(nil :: TTipKey?),
	}
	local function isHeld(key: TTipKey): boolean
		return table.find(key.Member().Relics(), key.Slot) ~= nil
	end
	local tipKey = derive(function(): TTipKey?
		if not state.IsSquadOpen() then return nil end
		local key = tip.Hovered() or tip.Pinned() or (if tip.IsOver() then tip.Last() else nil)
		return if key and isHeld(key) then key else nil
	end)
	-- The tip shows and stands under the card it is on, and keeps it while it goes.
	vide.effect(function()
		local key = tipKey()
		if not key then return end
		vide.untrack(function()
			tip.Last(key)
		end)
	end)
	-- Up while it is on a card, and TIP_LINGER after it leaves one, so crossing to the next card never drops it.
	local isTipUp = source(false)
	local tipGoes = 0
	vide.effect(function()
		local isOn = tipKey() ~= nil
		vide.untrack(function()
			tipGoes += 1
			if isOn then
				isTipUp(true)
				return
			end
			local goes = tipGoes
			task.delay(Timing.TIP_LINGER, function()
				if goes == tipGoes then isTipUp(false) end
			end)
		end)
	end)
	local tipShown = Hand.Spring(function(): number
		return if isTipUp() then 1 else 0
	end, Timing.TIP, 1)
	vide.effect(function()
		if state.IsSquadOpen() then return end
		vide.untrack(function()
			tip.Pinned(nil)
			tip.Hovered(nil)
			tip.IsOver(false)
		end)
	end)
	-- Where the tip stands: under its card, centred on it, kept inside the panel's width.
	local tipTarget = function(): UDim2
		local key = tip.Last()
		if not key then return UDim2.new() end
		local at = key.At()
		local side = Relics.SIZE
		local pad = Relics.TIP_PAD
		local wide = Relics.TIP_WIDTH + 2 * pad
		local x = math.clamp(at.X + side / 2 - wide / 2, -pad, Layout.WIDTH + pad - wide)
		return UDim2.fromOffset(math.round(x), math.round(at.Y + side + Relics.TIP_GAP - pad))
	end
	-- It follows the hand from card to card on springs; arriving from nothing, it stands there at once.
	local tipX = Hand.Spring(function(): number
		return tipTarget().X.Offset
	end, Timing.TIP_FOLLOW, 0.85)
	local tipY = Hand.Spring(function(): number
		return tipTarget().Y.Offset
	end, Timing.TIP_FOLLOW, 0.85)
	local wasTipUp = false
	vide.effect(function()
		local isUp = isTipUp()
		vide.untrack(function()
			if isUp and not wasTipUp then
				local at = tipTarget()
				tipX(at.X.Offset)
				tipY(at.Y.Offset)
			end
			wasTipUp = isUp
		end)
	end)
	local tipAt = function(): UDim2
		return UDim2.fromOffset(math.round(tipX()), math.round(tipY()))
	end

	-- A copy thrown out of the local player's card falls out of where its card stood as the server says it went.
	local ghostFrom = { Relic = nil :: any, At = Vector2.zero }
	local ghost = source(nil :: any)
	local ghostAt = source(Vector2.zero)
	vide.effect(function()
		local relic = state.Relics.Dropped()
		state.Relics.DroppedAt()
		vide.untrack(function()
			if not relic or ghostFrom.Relic ~= relic then return end
			ghostAt(ghostFrom.At)
			ghost(relic)
		end)
	end)

	local function column(text: string | () -> string, x: number, width: number?): TextLabel
		return label({
			Position = function()
				local slide = ScreenMotion.Title(state.IsSquadOpen(), elapsed(), Timing.COLUMNS_AT)
				return UDim2.fromOffset(x + math.round(slide), Layout.COLUMNS_Y)
			end,
			Size = UDim2.fromOffset(width or 160, Layout.COLUMNS_SIZE),
			-- Fitted to its translation, its colour's tags left out of the measure.
			TextSize = TextFit.Fit(function(): string
				local words = if type(text) == "function" then text() else text
				return (string.gsub(words, "<[^>]*>", ""))
			end, Layout.COLUMNS_SIZE, width or 160),
			TextColor3 = Palette.Lavender,
			TextTransparency = function()
				if not state.IsSquadOpen() then return 0 end
				return 1 - ScreenMotion.Shown(true, elapsed(), Timing.COLUMNS_AT)
			end,
			RichText = true,
			AutoLocalize = false,
			Text = function(): string
				return if type(text) == "function" then text() else Translate.T(text)
			end,
		})
	end

	return create("Frame")({
		Name = "Squad",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 8,
		Visible = isDrawn,
		create("TextButton")({
			Name = "Dim",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			BackgroundTransparency = function()
				return 1 - Timing.DIM * shown()
			end,
			Activated = actions.CloseSquad,
		}),
		create("Frame")({
			Name = "Window",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(0.5, 0, Layout.CENTER_Y, lowered() + math.round(drop()))
			end,
			create("UIScale")({ Scale = fit }),
			Size = function()
				return UDim2.fromOffset(Layout.WIDTH, height())
			end,
			BackgroundTransparency = 1,
			ZIndex = 2,
			-- A press on the panel stops here. A Frame lets it through to the dim, which would shut the screen. A press
			-- anywhere off the cards lets go of a pinned tip.
			create("TextButton")({
				Name = "Sink",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				AutoButtonColor = false,
				Selectable = false,
				Text = "",
				Activated = function()
					tip.Pinned(nil)
				end,
			}),
			create("CanvasGroup")({
				Name = "Chrome",
				Position = UDim2.fromOffset(-Layout.MARGIN, -Layout.MARGIN),
				Size = UDim2.new(1, Layout.MARGIN * 2, 1, Layout.MARGIN * 2),
				BackgroundTransparency = 1,
				GroupTransparency = function()
					return 1 - shown()
				end,
				Components.Panel({ Brackets = true, Tall = true }, {
					Name = "Panel",
					Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
					Size = UDim2.new(1, -Layout.MARGIN * 2, 1, -Layout.MARGIN * 2),
					header(state, elapsed),
					closeButton(actions),
					column(Translate.Mark("PLAYER"), Layout.PLAYER_X),
					column(Translate.Mark("KILLS"), Layout.KILLS_X),
					column(Translate.Mark("DEATHS"), Layout.DEATHS_X),
					column(Translate.Mark("CASH"), Layout.CASH_X),
					column(function(): string
						return relicsWords(state)
					end, Layout.RELICS_X, Layout.RELICS_COLUMN),
				}),
			}),
			create("Frame")({
				Name = "Rows",
				Position = UDim2.fromOffset(Layout.ROWS.X, Layout.ROWS.Y),
				Size = UDim2.fromOffset(Layout.ROW_SIZE.X, 0),
				BackgroundTransparency = 1,
				ZIndex = 2,
				vide.indexes(state.Squad, row(state, elapsed, shown, tops, tip, relicClock, pin)),
				inviteRow(state, actions, elapsed, shown, invitePresent, tops),
			}),
			leaveButton(state, actions, function(): number
				return height() + Layout.LEAVE_GAP
			end, leaveGone),
			Relics.Ghost(ghost, ghostAt, function(): number
				return relicClock() - state.Relics.DroppedAt()
			end),
			Relics.Tip({
				Relic = function()
					local key = tip.Last()
					return if key then key.Slot.Relic else nil
				end,
				-- An upgrade's or an ability's card says its own words, a relic's are its relic's.
				Info = function(): Types.TTipInfo?
					local key = tip.Last()
					return if key then key.Slot.Info else nil
				end,
				Copies = function(): number
					local key = tip.Last()
					return if key then key.Slot.Copies() else 1
				end,
				Foot = function(): string
					local key = tip.Last()
					if not key then return "" end
					local info = key.Slot.Info
					return if info then info.Foot else Translate.F("STACK x{copies}", { copies = key.Slot.Copies() })
				end,
				CanDrop = function(): boolean
					local key = tip.Last()
					return key ~= nil and key.Member().IsSelf and not key.Slot.Info
				end,
				Shown = tipShown,
				Scale = function(): number
					return state.Scale() * fit()
				end,
				OnDrop = function()
					local key = tip.Last()
					if not key or not key.Member().IsSelf or key.Slot.Info or not isHeld(key) then return end
					ghostFrom.Relic = key.Slot.Relic
					ghostFrom.At = key.At()
					actions.DropRelic(key.Slot.Relic.Id)
				end,
				SellPrice = function(): number?
					local key = tip.Last()
					local round = state.Sell.Round()
					if not key or round <= 0 or not key.Member().IsSelf or key.Slot.Info then return nil end
					return StallCore.SellPrice(round, key.Slot.Relic)
				end,
				OnSell = function()
					local key = tip.Last()
					if not key or not key.Member().IsSelf or key.Slot.Info or not isHeld(key) then return end
					state.Sell.Press(key.Slot.Relic.Id)
				end,
				OnHover = function(isOn: boolean)
					tip.IsOver(isOn)
				end,
			}, {
				Position = tipAt,
				ZIndex = 6,
			}),
		}),
	})
end

return Squad
