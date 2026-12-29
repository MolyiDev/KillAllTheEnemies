--!nonstrict
-- One leaderboard's screen, drawn on the board's Screen part (a SurfaceGui the controller mounts): the glass panel, the
-- tab bar of ALL TIME | WEEKLY | DAILY over its width, the column words with the period's clock among them, the rows in
-- a scroll and this player's own row pinned under them. Laid out on CANVAS design px.
--
-- Waking (a player walks up) and every pick deal the rows in from the right one after another, the numbers counting up
-- as each lands and the podium's three landing with a pop; a row whose player or number changes while it is watched
-- is struck with a flash and counts from its old number. The pinned row glides the list to the player's own row.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Players = game:GetService("Players")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local TabBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TabBar)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
local formatCountdown = require(ReplicatedStorage.GlobalShared.Utils.Functions.formatCountdown)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

local LocalPlayer = Players.LocalPlayer

local Board = {}

-- A screen's canvas is its Screen part's front face at PX_PER_STUD design px a stud (a side board's is 15 x 11 studs,
-- the donations board's 11.6 x 11), drawn at RESOLUTION times that.
Board.PX_PER_STUD = 1040 / 15.6
Board.RESOLUTION = 1.5

local Layout = table.freeze({
	PANEL_INSET = 8,
	HEADS_Y = 118,
	HEADS_TEXT = 22,
	WINDOW_TOP = 150,
	-- Rows read from across the room (the user, 2026-12-06, beside Survive a Million Monkeys' board): big words, dark
	-- on light, about eight in view.
	ROW_H = 58,
	ROW_STEP = 64,
	ROW_LEFT = 24,
	-- The first row's top on the list's canvas.
	ROWS_TOP = 6,
	-- How much further the list is built each time it is scrolled near the end of what is.
	REACH_STEP = 64 * 8,
	-- The pinned row: its height, and its gap over the panel's bottom, where the small print stands.
	OWN_H = 58,
	OWN_BOTTOM = 46,
	NOTE_TEXT = 19,
	OWN_GAP = 14,
	RANK_W = 70,
	HEAD = 50,
	NAME_X = 150,
	NAME_TEXT = 32,
	VALUE_TEXT = 34,
	VALUE_RIGHT = 22,
	CROWN = 40,
	-- The donations board's DONATE under its pinned row, in the room the others' small print has, made taller.
	DONATE_H = 70,
	-- Room for both its brackets and the pinned row's, opened by the hand, with neither crossing the other; and under
	-- it, room for its brackets clear of the panel's inner line (Components' PANEL_INSET, 7 px in from its edge).
	DONATE_GAP = 26,
	DONATE_BOTTOM = 34,
	-- The slabs under the list stand this far in from the panel's sides: their brackets (8 px out once opened) and the
	-- hand's few px stay clear of the panel's inner line.
	SLAB_SIDE = 40,
	-- A wide slab under the hand grows by about this many px a side, whatever its width: the hand's own growth is a
	-- share of the size, and across a whole board it carried the brackets over the panel's edge and the next slab's.
	HOVER_PX = 4,
	DONATE_GLYPH = 46,
	DONATE_TEXT = 34,
	DONATE_TRACKING = 4,
})

local Timing = table.freeze({
	-- A row slides in from past the window's right edge over DEAL, DEAL_STEP after the one over it (capped, so the
	-- fiftieth is not kept waiting), its number counting up over COUNT once it is in.
	DEAL_DELAY = 0.18,
	DEAL_STEP = 0.045,
	DEAL_CAP = 0.7,
	DEAL = 0.42,
	DEAL_TRAVEL = 1100,
	-- It runs OVERSHOOT px past its place over the last of its way and settles back (a fixed few px: a share of the
	-- travel threw rows a tenth of the board past and cut off their ranks).
	OVERSHOOT = 16,
	SETTLE_FROM = 0.5,
	COUNT = 0.55,
	-- The podium's three land bigger and settle (POP of their size, over POP_SECONDS): a few px on a row this wide.
	POP = 0.035,
	POP_SECONDS = 0.45,
	-- A changed row's flash and the struck own row's.
	FLASH = 0.7,
	FOUND = 0.9,
	-- DONATE's bill thumps as the board's Beat (the controller's) thumps, swelling by BEAT of its size.
	BEAT = 0.16,
})

-- The podium: gold, silver and bronze slabs, words in ink.
local MEDALS = table.freeze({
	Palette.Gold,
	Color3.fromRGB(196, 212, 232),
	Color3.fromRGB(226, 142, 78),
})
-- Past the podium: light rows, alternating; the player's own a light pink. Their words are lettered in violet (a rank
-- on the podium in its medal's colour).
local ROW_FACE = Color3.fromRGB(240, 237, 250)
local ROW_FACE_ALT = Color3.fromRGB(222, 217, 240)
local OWN_FACE = Color3.fromRGB(255, 214, 232)
local ROW_WORDS = Palette.Violet

local TABS = table.freeze({
	{ Word = LeaderboardsCore.PERIOD_WORDS.AllTime, Glyph = EIcons.Trophy, Gesture = "Turn" },
	{ Word = LeaderboardsCore.PERIOD_WORDS.Weekly, Glyph = EIcons.Star, Gesture = "Turn" },
	{ Word = LeaderboardsCore.PERIOD_WORDS.Daily, Glyph = EIcons.Stopwatch, Gesture = "Hop" },
})

local VALUE_WORDS = table.freeze({
	Kills = Translate.Mark("KILLS"),
	Wave = Translate.Mark("WAVE"),
	Donations = Translate.Mark("ROBUX"),
})

local EMPTY = table.freeze({
	Kills = { Translate.Mark("NO KILLS YET"), Translate.Mark("PLAY A RUN AND TOP THE BOARD") },
	Wave = { Translate.Mark("NO WAVES YET"), Translate.Mark("SURVIVE A RUN AND TOP THE BOARD") },
	Donations = { Translate.Mark("NO DONATIONS YET"), Translate.Mark("BE THE FIRST TO SUPPORT THE GAME") },
})

-- The canvas, in design px, of a board drawn on `screen`.
function Board.CanvasOf(screen: BasePart): Vector2
	return Vector2.new(math.round(screen.Size.X * Board.PX_PER_STUD), math.round(screen.Size.Y * Board.PX_PER_STUD))
end

-- How far each kind of button grows at a press's peak, as a share of its size (Hand's KINDS: Lift and Pop past 1).
local PRESS_PEAKS = table.freeze({ Take = 0.085, Operate = 0.05 })

-- The hand's growth on a slab `width` px wide of `kind`, held to HOVER_PX a side at a press's peak.
local function hoverScale(hand: Hand.TReaction, kind: Hand.TKind, width: number): () -> number
	local share = 2 * Layout.HOVER_PX / (width * PRESS_PEAKS[kind])
	return function(): number
		return 1 + (hand.Scale() - 1) * share
	end
end

-- When slot `index` starts sliding in, from the deal's stamp.
function Board.DealAt(dealtAt: number, index: number): number
	return dealtAt + Timing.DEAL_DELAY + math.min((index - 1) * Timing.DEAL_STEP, Timing.DEAL_CAP)
end

-- When slot `index` reads as landed (most of its slide done): its number starts counting and its tick sounds.
function Board.LandedAt(dealtAt: number, index: number): number
	return Board.DealAt(dealtAt, index) + Timing.DEAL * 0.6
end

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		TextXAlignment = Enum.TextXAlignment.Left,
		AutoLocalize = false,
		props,
	})
end

local function headshot(userId: () -> number, size: number, props: { [any]: any }): Frame
	return create("Frame")({
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = Palette.Ink,
		BackgroundTransparency = 0.35,
		create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
		create("ImageLabel")({
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = function()
				local id = userId()
				if id <= 0 then return "" end
				return `rbxthumb://type=AvatarHeadShot&id={id}&w=48&h=48`
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
		}),
		props,
	})
end

-- The number shown in a slot at `now`: counting up as it deals in (`isDealt`), from its old number after a change.
local function shownValue(board: Types.TBoard, slot: Types.TSlot, index: number, isDealt: boolean): () -> number
	return derive(function(): number
		local row = slot.Row()
		if not row then return 0 end
		local now = board.Now()
		local counted = if isDealt
			then Motion.Out(Progress(now, Board.LandedAt(board.DealtAt(), index), Timing.COUNT))
			else 1
		local changed = Motion.Out(Progress(now, slot.ChangedAt(), Timing.COUNT))
		local from = slot.From()
		local value = from + (row.Value - from) * changed
		return math.floor(value * counted + 0.5)
	end)
end

-- `isDealt`: whether it stands in the window as a deal starts (always at the list's top). The rest stand at rest and
-- read no clock while those come in (Scrollbar.Seen).
local function slotRow(board: Types.TBoard, slot: Types.TSlot, index: number, width: number, isDealt: boolean): Frame
	local medal = MEDALS[index]
	local isOwn = derive(function(): boolean
		local row = slot.Row()
		return row ~= nil and row.UserId == LocalPlayer.UserId
	end)
	local slide = derive(function(): number
		if not isDealt then return 0 end
		local t = Progress(board.Now(), Board.DealAt(board.DealtAt(), index), Timing.DEAL)
		local settle = Motion.Bump(math.clamp((t - Timing.SETTLE_FROM) / (1 - Timing.SETTLE_FROM), 0, 1))
		return math.round(Timing.DEAL_TRAVEL * (1 - Motion.Decelerate(t)) - Timing.OVERSHOOT * settle)
	end)
	local pop = derive(function(): number
		if not medal or not isDealt then return 1 end
		local landed = Board.DealAt(board.DealtAt(), index) + Timing.DEAL * 0.7
		local t = Progress(board.Now(), landed, Timing.POP_SECONDS)
		return 1 + Timing.POP * Motion.Bump(t)
	end)
	local flash = derive(function(): number
		local now = board.Now()
		local changed = Motion.Fade(now, slot.ChangedAt(), Timing.FLASH)
		local found = if isOwn() then Motion.Fade(now, board.FoundAt(), Timing.FOUND) else 0
		return math.max(changed, found)
	end)
	local value = shownValue(board, slot, index, isDealt)

	local face
	if medal then
		face = Components.FlatSlab({ Face = medal }, { Name = "Face", Size = UDim2.fromScale(1, 1) })
	else
		face = create("Frame")({
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = function()
				if isOwn() then return OWN_FACE end
				return if index % 2 == 0 then ROW_FACE_ALT else ROW_FACE
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
			create("UIStroke")({
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Thickness = 2,
				Color = Palette.White,
				Transparency = 0.3,
			}),
		})
	end

	return create("Frame")({
		Name = `Row{index}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(width / 2 + slide(), (index - 1) * Layout.ROW_STEP + Layout.ROW_H / 2)
		end,
		Size = UDim2.fromOffset(width, Layout.ROW_H),
		BackgroundTransparency = 1,
		Visible = function()
			return slot.Row() ~= nil
		end,
		ZIndex = 2,
		create("UIScale")({ Scale = pop }),
		face,
		-- The player's own row, wherever it is, the podium too: ringed in the pinned row's pink.
		create("Frame")({
			Name = "OwnEdge",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = isOwn,
			ZIndex = 5,
			create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
			create("UIStroke")({
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Thickness = 3,
				Color = Palette.Pink,
			}),
		}),
		-- The flash: white over the face, gone in FLASH.
		create("Frame")({
			Name = "Flash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BackgroundTransparency = function()
				return 1 - 0.65 * flash()
			end,
			Visible = function()
				return flash() > 0
			end,
			ZIndex = 6,
			create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
		}),
		Lettered.Words({
			Name = "Rank",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.RANK_W / 2, Layout.ROW_H / 2),
			IsVerbatim = true,
			Text = tostring(index),
			Size = if medal then 38 else 32,
			Color = medal or ROW_WORDS,
			ZIndex = 4,
		}),
		if index == 1
			then Components.Picture(EIcons.Crown, {
				Name = "Crown",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(12, 4),
				Size = UDim2.fromOffset(Layout.CROWN, Layout.CROWN),
				-- The picture leans by itself (about 13 degrees).
				Rotation = -5,
				ZIndex = 5,
			})
			else nil,
		headshot(
			function()
				local row = slot.Row()
				return if row then row.UserId else 0
			end,
			Layout.HEAD,
			{
				Name = "Head",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, Layout.RANK_W + 14, 0.5, 0),
				ZIndex = 4,
			}
		),
		Lettered.Words({
			Name = "Name",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(Layout.NAME_X, Layout.ROW_H / 2),
			MaxWidth = width - Layout.NAME_X - 200,
			TextXAlignment = Enum.TextXAlignment.Left,
			IsVerbatim = true,
			Text = function()
				local row = slot.Row()
				return if row then row.Name else ""
			end,
			Size = Layout.NAME_TEXT,
			Color = ROW_WORDS,
			ZIndex = 4,
		}),
		Lettered.Words({
			Name = "Value",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -Layout.VALUE_RIGHT, 0, Layout.ROW_H / 2),
			TextXAlignment = Enum.TextXAlignment.Right,
			IsVerbatim = true,
			Text = function()
				return Components.Commas(value())
			end,
			Size = Layout.VALUE_TEXT,
			Color = ROW_WORDS,
			ZIndex = 4,
		}),
	})
end

-- Words in the middle of the window while the period has no rows: what to do, or that it is still being read.
local function emptyWords(board: Types.TBoard, width: number, height: number): Frame
	local rows = derive(function()
		return board.Rows[board.Period()]()
	end)
	return create("Frame")({
		Name = "Empty",
		Size = UDim2.fromOffset(width, height),
		BackgroundTransparency = 1,
		Visible = function()
			local shown = rows()
			return shown == nil or #shown == 0
		end,
		ZIndex = 3,
		label({
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 0.5, -4),
			Size = UDim2.fromOffset(width, 44),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 38,
			Text = function()
				return if rows() == nil then Translate.T("LOADING") else Translate.T(EMPTY[board.Stat][1])
			end,
			ZIndex = 3,
		}),
		label({
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.5, 6),
			Size = UDim2.fromOffset(width, 30),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 22,
			FontFace = Font.DisplayBold,
			TextColor3 = Palette.Lavender,
			Text = function()
				return if rows() == nil then "" else Translate.T(EMPTY[board.Stat][2])
			end,
			ZIndex = 3,
		}),
	})
end

-- The pinned row: YOU, your place on this period's board (or 100+, or none yet), your head, name and number.
local function ownRow(board: Types.TBoard, actions: Types.TActions, width: number, top: number): TextButton
	local hand = Hand.React("Operate")
	local grown = hoverScale(hand, "Operate", width)
	local own = derive(function()
		return board.Own[board.Period()]()
	end)
	-- The pinned row's slab, which its words take their colour from.
	local ownKind = "Pink"
	local ownColor = Components.SlabColor(ownKind)

	return create("TextButton")({
		Name = "Own",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.PANEL_INSET + Layout.SLAB_SIDE + width / 2, top + Layout.OWN_H / 2),
		Size = UDim2.fromOffset(width, Layout.OWN_H),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 4,
		Components.ButtonSounds,
		Activated = function()
			hand.Commit()
			actions.FindMe(board)
		end,
		hand.Events,
		create("UIScale")({ Scale = grown }),
		Components.Slab({ Kind = ownKind, Brackets = hand.Rise }, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
			Hand.WashLayer(hand, 6, 8),
			Components.Sheen(hand.Glint, 6, width / Layout.OWN_H),
		}),
		Lettered.Words({
			Name = "You",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(18, Layout.OWN_H / 2),
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "YOU",
			Size = 26,
			MaxWidth = 72,
			Color = ownColor,
			ZIndex = 7,
		}),
		Lettered.Words({
			Name = "Rank",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(92, Layout.OWN_H / 2),
			TextXAlignment = Enum.TextXAlignment.Left,
			IsVerbatim = true,
			Color = ownColor,
			Text = function()
				local stand = own()
				if not stand then return "#-" end
				if stand.Rank > 0 then return `#{stand.Rank}` end
				return if stand.Value > 0 then `#{LeaderboardsCore.FETCH}+` else "#-"
			end,
			Size = 30,
			ZIndex = 7,
		}),
		headshot(
			function()
				return LocalPlayer.UserId
			end,
			Layout.HEAD + 4,
			{
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 206, 0.5, 0),
				ZIndex = 7,
			}
		),
		Lettered.Words({
			Name = "Name",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(276, Layout.OWN_H / 2),
			MaxWidth = width - 276 - 180,
			TextXAlignment = Enum.TextXAlignment.Left,
			IsVerbatim = true,
			Text = LocalPlayer.Name,
			Size = Layout.NAME_TEXT,
			Color = ownColor,
			ZIndex = 7,
		}),
		Lettered.Words({
			Name = "Value",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -Layout.VALUE_RIGHT, 0, Layout.OWN_H / 2),
			TextXAlignment = Enum.TextXAlignment.Right,
			IsVerbatim = true,
			Text = function()
				local stand = own()
				return Components.Commas(if stand then stand.Value else 0)
			end,
			Size = 30,
			Color = ownColor,
			ZIndex = 7,
		}),
	}) :: TextButton
end

-- DONATE, the donations board's way to the donate screen: the gold slab with the thumping bill, growing under the hand
-- as something to take.
local function donateButton(board: Types.TBoard, actions: Types.TActions, width: number, top: number): TextButton
	local hand = Hand.React("Take")
	local grown = hoverScale(hand, "Take", width)
	return create("TextButton")({
		Name = "Donate",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.PANEL_INSET + Layout.SLAB_SIDE + width / 2, top + Layout.DONATE_H / 2),
		Size = UDim2.fromOffset(width, Layout.DONATE_H),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 4,
		Components.ButtonSounds,
		Activated = function()
			hand.Commit()
			actions.Donate()
		end,
		hand.Events,
		create("UIScale")({ Scale = grown }),
		Components.Slab({ Kind = "Gold", Brackets = hand.Rise }, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
			Hand.WashLayer(hand, 6, 8),
			Components.Sheen(hand.Glint, 6, width / Layout.DONATE_H),
			create("Frame")({
				Name = "Content",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 7,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, 16),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				-- The bill in a box of its own, so its beat swells it from its middle and moves nothing round it.
				create("Frame")({
					Name = "BillBox",
					LayoutOrder = 1,
					Size = UDim2.fromOffset(Layout.DONATE_GLYPH, Layout.DONATE_GLYPH),
					BackgroundTransparency = 1,
					ZIndex = 7,
					Components.Picture(EIcons.DonateBill, {
						Name = "Bill",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = Components.PictureBox(Layout.DONATE_GLYPH),
						ZIndex = 7,
						create("UIScale")({
							Scale = function()
								return 1 + Timing.BEAT * board.Beat()
							end,
						}),
					}),
				}),
				Lettered.Tracked({
					Text = "DONATE",
					Size = Layout.DONATE_TEXT,
					Tracking = Layout.DONATE_TRACKING,
					Color = Components.SlabColor("Gold"),
					Name = "Word",
					LayoutOrder = 2,
					ZIndex = 7,
				}),
			}),
		}),
	}) :: TextButton
end

-- The board is open from before it is drawn, so its tabs never come in: walking up to it played its entrance and
-- sounds on every pass (the user's, 2026-12-08). Only a pick moves it.
local function isOpen(): boolean
	return true
end

local function openedAt(): number
	return -math.huge
end

local function elapsed(): number
	return math.huge
end

-- The board's screen, for the root of its SurfaceGui (a frame `canvas` big, Board.CanvasOf). Returns it and the list's
-- ScrollingFrame.
function Board.Build(board: Types.TBoard, actions: Types.TActions, canvas: Vector2): (Frame, ScrollingFrame)
	local inset = Layout.PANEL_INSET
	local panelSize = canvas - Vector2.new(2 * inset, 2 * inset)
	local isDonations = board.Stat == "Donations"
	local bottom = if isDonations then Layout.DONATE_H + Layout.DONATE_GAP + Layout.DONATE_BOTTOM else Layout.OWN_BOTTOM
	local ownTop = canvas.Y - inset - bottom - Layout.OWN_H
	local windowHeight = ownTop - Layout.OWN_GAP - Layout.WINDOW_TOP
	local rowWidth = panelSize.X - Layout.ROW_LEFT - Scrollbar.Room.CONTENT_FROM_RIGHT
	-- The slabs under the list (the pinned row, DONATE) stand clear of the scrollbar, which never reaches them: as far
	-- in from the panel's right as from its left.
	local slabWidth = panelSize.X - 2 * Layout.SLAB_SIDE

	-- A row is built once somebody stands on it and the list has come near it, a few a frame: all 50 of the three boards
	-- were three freezes of 0.4 s on a phone as the lobby came into view.
	local reach = source(windowHeight)
	local rows = {}
	for index, slot in board.Slots do
		local top = Board.RowSpan(index)
		rows[index] = vide.show(
			Kept.InTurn(function(): boolean
				return slot.Row() ~= nil and top < reach()
			end),
			function(): Frame
				return slotRow(board, slot, index, rowWidth, top < windowHeight)
			end
		)
	end

	local holder, window = Scrollbar.Window({
		Name = "List",
		Width = panelSize.X,
		Top = Layout.WINDOW_TOP - inset,
		Height = function(): number
			return windowHeight
		end,
		Canvas = function(): number
			local shown = board.Rows[board.Period()]()
			local count = if shown then math.min(#shown, LeaderboardsCore.ROWS) else 0
			return count * Layout.ROW_STEP + Scrollbar.Room.UNDER
		end,
		Accent = board.Accent,
		ZIndex = 2,
	}, {
		create("Frame")({
			Name = "Rows",
			Position = UDim2.fromOffset(Layout.ROW_LEFT, Layout.ROWS_TOP),
			Size = UDim2.new(1, -Layout.ROW_LEFT, 1, 0),
			BackgroundTransparency = 1,
			ZIndex = 2,
			rows,
		}),
	})
	window:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		local seenTo = window.CanvasPosition.Y / Scrollbar.Units(window) + windowHeight
		if seenTo + Layout.REACH_STEP / 2 > vide.untrack(reach) then reach(seenTo + Layout.REACH_STEP) end
	end)

	local heads = create("Frame")({
		Name = "Heads",
		Position = UDim2.fromOffset(Layout.ROW_LEFT, Layout.HEADS_Y - inset),
		Size = UDim2.fromOffset(rowWidth, 28),
		BackgroundTransparency = 1,
		ZIndex = 3,
		label({
			Size = UDim2.fromOffset(Layout.RANK_W, 24),
			TextXAlignment = Enum.TextXAlignment.Center,
			Text = "#",
			TextSize = Layout.HEADS_TEXT,
			TextColor3 = Palette.Lavender,
			ZIndex = 3,
		}),
		label({
			Position = UDim2.fromOffset(Layout.NAME_X, 0),
			Size = UDim2.fromOffset(300, 24),
			Text = function()
				return Translate.T("PLAYER")
			end,
			TextSize = Layout.HEADS_TEXT,
			TextColor3 = Palette.Lavender,
			ZIndex = 3,
		}),
		-- The period's clock, where a weekly or daily board says when it starts over.
		label({
			Name = "Resets",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.fromOffset(360, 24),
			TextXAlignment = Enum.TextXAlignment.Center,
			Text = function()
				if board.Period() == 1 then return "" end
				return Translate.F("RESETS IN {time}", { time = formatCountdown(board.SecondsLeft()) })
			end,
			TextSize = Layout.HEADS_TEXT,
			TextColor3 = Palette.Gold,
			ZIndex = 3,
		}),
		label({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -Layout.VALUE_RIGHT, 0, 0),
			Size = UDim2.fromOffset(200, 24),
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = function()
				return Translate.T(VALUE_WORDS[board.Stat])
			end,
			TextSize = Layout.HEADS_TEXT,
			TextColor3 = Palette.Lavender,
			ZIndex = 3,
		}),
	})

	local root = create("Frame")({
		Name = "Board",
		Size = UDim2.fromOffset(canvas.X, canvas.Y),
		BackgroundTransparency = 1,
		Components.Panel({ Glow = board.Accent, Stroke = board.Accent, Tall = true }, {
			Name = "Panel",
			Position = UDim2.fromOffset(inset, inset),
			Size = UDim2.fromOffset(panelSize.X, panelSize.Y),
			TabBar.Build({
				Tabs = TABS,
				Picked = board.Period,
				PickedAt = board.PickedAt,
				Pick = function(index: number)
					actions.Pick(board, index)
				end,
				IsOpen = isOpen,
				OpenedAt = openedAt,
				Now = board.Now,
				Elapsed = elapsed,
				Origin = function(): Vector2
					return Vector2.zero
				end,
				Width = panelSize.X,
				Fill = true,
				HasRule = true,
			}),
			heads,
			holder,
			create("Frame")({
				Name = "EmptyHolder",
				Position = UDim2.fromOffset(0, Layout.WINDOW_TOP - inset),
				Size = UDim2.fromOffset(panelSize.X, windowHeight),
				BackgroundTransparency = 1,
				ZIndex = 3,
				emptyWords(board, panelSize.X, windowHeight),
			}),
		}),
		ownRow(board, actions, slabWidth, ownTop),
		if isDonations then donateButton(board, actions, slabWidth, ownTop + Layout.OWN_H + Layout.DONATE_GAP) else nil,
		-- Said here, where the boards are read, never as something is bought (LeaderboardService: from a purchase on,
		-- the run posts nothing).
		if isDonations
			then nil
			else label({
				Name = "Note",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(canvas.X / 2, canvas.Y - inset - Layout.OWN_BOTTOM / 2),
				Size = UDim2.fromOffset(panelSize.X, Layout.NOTE_TEXT),
				TextXAlignment = Enum.TextXAlignment.Center,
				Text = function()
					return Translate.T("RUNS WITH ROBUX ITEMS BOUGHT IN THEM DON'T COUNT")
				end,
				TextSize = TextFit.Fit(
					"RUNS WITH ROBUX ITEMS BOUGHT IN THEM DON'T COUNT",
					Layout.NOTE_TEXT,
					panelSize.X - 24
				),
				TextColor3 = Palette.Lavender,
				TextTransparency = 0.25,
				ZIndex = 3,
			}),
	})

	return root, window
end

-- Where slot `index`'s row lies on the list's canvas, top and bottom, in design px.
function Board.RowSpan(index: number): (number, number)
	local top = Layout.ROWS_TOP + (index - 1) * Layout.ROW_STEP
	return top, top + Layout.ROW_H
end

return Board
