--!nonstrict
-- The lobby's notice at the top: why a press did nothing, or what changed (state.Notice, LobbyController.ShowToast). A
-- card in the match's announcements' look (HudController/Toast): its kind's picture (CardIcon), its kind's word in its
-- colour and the line under it. It drops in, lit white once as it lands; asked for again while it is up, it stays and
-- shakes its picture's head; it lifts away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local CardIcon = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.CardIcon)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local HudScreen = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HudScreen)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Hud = require(script.Parent.Hud)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local screenTop = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.screenTop)

local action = vide.action
local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

-- Px at 1080. The card is as wide as its words.
local Layout = table.freeze({
	-- Under Roblox's top bar, and ROW_GAP (both sets of brackets in it) under the row the Gems counter stands in: the bar
	-- keeps its px on every screen while the row grows with it, so on a PC the row reaches lower. The same gap under the
	-- AFK world's panel, and off the rail and the emotes' hand on a tablet.
	TOP = 22,
	ROW_GAP = 26,
	-- From the screen's top while the counter is away (a party being picked, whose panel starts right under a phone's top
	-- bar): in the counter's own place, between Roblox's buttons and ours, with SIDE off each.
	ALONE_TOP = 10,
	SIDE = 16,
	HEIGHT = 92,
	LEAST = 360,
	-- Between the picture and the words.
	GAP = 14,
	WORD_Y = 18,
	WORD_TEXT = 21,
	LINE_Y = 43,
	LINE_TEXT = 27,
	RIGHT = 28,
	-- Room round the card inside the group that fades it, for its glow and brackets.
	MARGIN = 50,
})
local Timing =
	table.freeze({ IN = 0.3, RISE = 46, LAND = 0.16, FLASH = 0.3, FLASH_PEAK = 0.5, SHAKE = 0.42, NOD = 9, OUT = 0.22 })

-- What each kind of notice wears: its word, its picture and its colour.
local KINDS: { [Types.TNoticeKind]: { Word: string, Icon: string, Accent: Color3 } } = table.freeze({
	Locked = { Word = "LOCKED", Icon = EIcons.Lock, Accent = Palette.Gold },
	PadsFull = { Word = "EVERY PAD IS BUSY", Icon = EIcons.Stopwatch, Accent = Palette.Gold },
	FriendsOnly = { Word = "FRIENDS ONLY", Icon = EIcons.Friends, Accent = Palette.Pink },
	Vote = { Word = "THE HOST PICKS", Icon = EIcons.Crown, Accent = Palette.Gold },
	TimeUp = { Word = "TIME'S UP", Icon = EIcons.Stopwatch, Accent = Palette.Pink },
	Closed = { Word = "CLOSED", Icon = EIcons.Warning, Accent = Palette.Gold },
	Note = { Word = "HEADS UP", Icon = EIcons.Warning, Accent = Palette.Gold },
	-- Two players' lucky daps (the match has a card for them: HudController/Announce).
	DapSuper = { Word = "SUPER DAP", Icon = (EIcons :: any).DapSuper or EIcons.DapUp, Accent = Palette.Gold },
	DapMega = {
		Word = "SUPER MEGA INCREDIBLE DAP",
		Icon = (EIcons :: any).DapMega or EIcons.DapUp,
		Accent = Theme.Rarities.Mythic.Accent,
	},
})

-- As what stands over it comes and goes.
local FOLLOW = 0.3

local TopNotice = {}

-- How long it moves as it comes in or is asked for again, and as it goes.
TopNotice.IN_SECONDS = Timing.LAND + math.max(Timing.FLASH, Timing.SHAKE)
TopNotice.OUT_SECONDS = Timing.OUT

-- `under`: how far down the AFK world's panel reaches, in the HUD's px from the screen's top (0 with none).
function TopNotice.Build(state: Types.TLobbyState, under: () -> number): Frame
	local kind = derive(function()
		return KINDS[state.Notice().Kind]
	end)
	local accent = derive(function(): Color3
		return kind().Accent
	end)
	local isUp = derive(function(): boolean
		return state.NoticeAt() > state.NoticeGoneAt()
	end)
	local landed = derive(function(): number
		return Progress(state.Now(), state.NoticeAt(), Timing.IN)
	end)
	local left = derive(function(): number
		return Progress(state.Now(), state.NoticeGoneAt(), Timing.OUT)
	end)
	local shown = derive(function(): number
		return if isUp() then math.min(landed() * 2.5, 1) else 1 - left()
	end)
	local lift = derive(function(): number
		local away = if isUp() then 1 - Motion.Decelerate(landed()) else Motion.Accelerate(left())
		return -math.round(Timing.RISE * away)
	end)
	local flash = derive(function(): number
		return Progress(state.Now(), state.NoticeAt(), Timing.FLASH, Timing.LAND)
	end)
	-- It shakes its head as it lands, and again each time it is asked for while up.
	local nod = derive(function(): number
		local at = math.max(state.NoticeAt() + Timing.LAND, state.NoticeAskedAt())
		local t = Progress(state.Now(), at, Timing.SHAKE)
		return if t > 0 and t < 1 then math.sin(t * math.pi * 5) * (1 - t) else 0
	end)
	-- The words' own widths, in this page's px: the card is cut to the longer.
	local widths = { source(0), source(0) }
	local function measured(slot: number)
		return action(function(label: TextLabel)
			local function measure()
				widths[slot](math.ceil(label.AbsoluteSize.X / math.max(state.Scale(), 0.01)))
			end
			label:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)
			measure()
		end)
	end
	local wordsX = CardIcon.Right(Layout.HEIGHT) + Layout.GAP
	local width = derive(function(): number
		return math.max(wordsX + math.max(widths[1](), widths[2]()) + Layout.RIGHT, Layout.LEAST)
	end)

	-- Where the card stands: its middle off the screen's, and its top on the HUD's page.
	local isAlone = derive(function(): boolean
		local room = math.min(state.TopbarRoom(), state.TopbarRoomRight())
		return state.IsBare() and width() / 2 + Layout.SIDE <= room
	end)
	local hasRail = derive(function(): boolean
		return Pad.IsTouch() and not state.IsCovered() and not isAlone()
	end)
	local leftEdge = derive(function(): number
		return (HudScreen.Size().X - width()) / 2
	end)
	local aside = derive(function(): number
		return if hasRail() then math.max(0, math.round(Hud.RAIL_RIGHT + Layout.ROW_GAP - leftEdge())) else 0
	end)
	local top = derive(function(): number
		local bar = Hud.TopBar(state)
		if isAlone() then return math.round(Layout.ALONE_TOP - bar) end
		local over = math.max(Hud.TOP_ROW_BOTTOM, under()) - bar
		if hasRail() and leftEdge() < Hud.HAND_RIGHT + Layout.ROW_GAP then
			over = math.max(over, Hud.HandBottom(state))
		end

		return math.round(math.max(Layout.TOP, over + Layout.ROW_GAP))
	end)
	-- Put there at once while it is away or coming in, eased after.
	local followed = Hand.Spring(top, FOLLOW)
	vide.effect(function()
		local to = top()
		state.NoticeAt()
		vide.untrack(function()
			local isSettled = if isUp() then landed() >= 1 else left() < 1
			if not isSettled then followed(to) end
		end)
	end)
	-- Derived in whole px, so the spring's steps under one write nothing.
	local drawnTop = derive(function(): number
		return math.round(followed()) + lift()
	end)
	-- The admin banner stands under what is in the middle at the top, as it does under the match's HUD.
	screenTop.Follow(function(): number
		local bottom = if isUp() then Hud.TopBar(state) + top() + Layout.HEIGHT else 0
		return state.Scale() * math.max(Hud.TOP_ROW_BOTTOM, under(), bottom)
	end)

	return create("CanvasGroup")({
		Name = "Notice",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = function()
			return UDim2.new(0.5, aside(), 0, drawnTop() - Layout.MARGIN)
		end,
		Size = function()
			return UDim2.fromOffset(width() + 2 * Layout.MARGIN, Layout.HEIGHT + 2 * Layout.MARGIN)
		end,
		BackgroundTransparency = 1,
		GroupTransparency = function()
			return 1 - shown()
		end,
		Visible = function()
			return shown() > 0.01
		end,
		ZIndex = 20,
		Components.Panel({
			Stroke = accent,
			Glow = accent,
			GlowTransparency = 0.5,
			Brackets = true,
			-- No notice at the top draws the line inset round the face, as no match banner does (the user's, 2026-12-20).
			HasInsetLine = false,
		}, {
			Name = "Card",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				return UDim2.fromOffset(width(), Layout.HEIGHT)
			end,
			CardIcon.Light({ Accent = accent, Height = Layout.HEIGHT }),
			Components.Picture(function(): string?
				return kind().Icon
			end, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return CardIcon.Place(Layout.HEIGHT) + UDim2.fromOffset(0, math.round(Timing.NOD * 0.5 * nod()))
				end,
				Size = Components.PictureBox(CardIcon.Longest(Layout.HEIGHT)),
				Rotation = function()
					return Timing.NOD * nod()
				end,
				ZIndex = 5,
			}),
			create("TextLabel")({
				Name = "Word",
				Position = UDim2.fromOffset(wordsX, Layout.WORD_Y),
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Layout.WORD_TEXT),
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				TextSize = Layout.WORD_TEXT,
				TextColor3 = accent,
				Text = function()
					return kind().Word
				end,
				ZIndex = 4,
				measured(1),
			}),
			create("TextLabel")({
				Name = "Line",
				Position = UDim2.fromOffset(wordsX, Layout.LINE_Y),
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Layout.LINE_TEXT + 4),
				BackgroundTransparency = 1,
				FontFace = Font.DisplayBold,
				TextSize = Layout.LINE_TEXT,
				TextColor3 = Palette.White,
				-- Every line comes in English (a sentence with a value already through F): translated here.
				AutoLocalize = false,
				Text = function()
					return Translate.T(state.Notice().Text)
				end,
				ZIndex = 4,
				measured(2),
			}),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				Visible = function()
					return flash() > 0 and flash() < 1
				end,
				BackgroundTransparency = function()
					return 1 - Timing.FLASH_PEAK * (1 - Motion.Out(flash()))
				end,
				ZIndex = 6,
				create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			}),
		}),
	})
end

return TopNotice
