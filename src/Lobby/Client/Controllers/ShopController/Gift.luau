--!nonstrict
-- The gift list over the shop, the offer card or the black market (the reference's GIFT PLAYER): his dark panel with the
-- offer it gives in its header, then two sections in one scroll, every other player in this server and the friends who
-- have played wherever they are, each a row (their head, their name, SELECT). It grows in from 0.6 while it fades, and
-- the EXIT over its dim or a click on the dim shuts it. While it leaves it takes no presses, so the screen under it
-- answers at once. A row picked says so while the server checks it, and then why it was refused.
--
-- Friends can be a hundred: only the rows near the window are built, a few a frame, and drawn (Kept.InTurn), so their
-- heads are never all asked of Roblox at once.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)
local EGiftResult = require(ReplicatedStorage.Types.Enums.EGiftResult)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Label = Parts.Label

local Layout = table.freeze({
	PANEL = Vector2.new(640, 760),
	HEADER = 96,
	ROW = Vector2.new(560, 88),
	ROW_GAP = 14,
	LIST_PADDING = 8,
	-- A section: its title's middle and its rule from its top, where its rows start, the room after its last one, and
	-- the line it says instead of rows.
	SECTION_TITLE_Y = 20,
	SECTION_RULE_Y = 44,
	SECTION_HEAD = 60,
	SECTION_GAP = 26,
	NOTE = 72,
	NAME_WIDTH = 296,
	DOT = 20,
	HEAD = 68,
	SELECT = Vector2.new(150, 54),
	SELECT_TEXT = 24,
})

local Timing = table.freeze({
	IN = 0.3,
	OUT = 0.18,
	FROM = 0.6,
	DIM = 0.35,
	ROW_DELAY = 0.08,
	ROW_STAGGER = 0.04,
	-- A row refused shakes this far, this long.
	SHAKE = 0.4,
	SHAKE_PX = 8,
})

-- Where a friend is, as their row's second line says it, and its dot's colour (the invite list's).
local WHERE: { [string]: { Word: string, Color: Color3 } } = table.freeze({
	Lobby = { Word = "IN THE LOBBY", Color = Palette.Green },
	Match = { Word = "IN A MATCH", Color = Palette.Gold },
	Online = { Word = "ONLINE", Color = Color3.fromRGB(89, 191, 255) },
	Offline = { Word = "OFFLINE", Color = Palette.Lavender },
})

-- What a row's slab says: to pick, being checked, and each refusal (EGiftResult). Only one worth another press is live.
type TLook = { Kind: string, Word: string, IsLive: boolean }
local SELECT: TLook = table.freeze({ Kind = "Go", Word = "SELECT", IsLive = true })
local CHECKING: TLook = table.freeze({ Kind = "Steel", Word = "WAIT", IsLive = false })
local ANSWERS: { [number]: TLook } = table.freeze({
	[EGiftResult.HasIt] = { Kind = "Off", Word = "OWNED", IsLive = false },
	[EGiftResult.Left] = { Kind = "Off", Word = "LEFT", IsLive = false },
	[EGiftResult.NotAllowed] = { Kind = "Off", Word = "CAN'T GIFT", IsLive = false },
	[EGiftResult.NeverPlayed] = { Kind = "Off", Word = "TOO NEW", IsLive = false },
	[EGiftResult.Failed] = { Kind = "Red", Word = "TRY AGAIN", IsLive = true },
})
local NOBODY: { Types.TGiftPlayer } = table.freeze({})

local Gift = {}

-- How far in it is: 0 gone, 1 up.
local function shownOf(state: Types.TShopState): () -> number
	return derive(function(): number
		local t = state.Now() - state.GiftToggledAt()
		if state.GiftOffer() then return Motion.Decelerate(math.clamp(t / Timing.IN, 0, 1)) end
		return 1 - Motion.Accelerate(math.clamp(t / Timing.OUT, 0, 1))
	end)
end

-- Whether the list is up or still leaving. Reads vide sources.
function Gift.IsDrawn(state: Types.TShopState): boolean
	return state.GiftOffer() ~= nil or state.Now() - state.GiftToggledAt() < Timing.OUT
end

local function rowsHeight(count: number): number
	if count == 0 then return Layout.NOTE end
	return count * Layout.ROW.Y + (count - 1) * Layout.ROW_GAP
end

-- One player's row filled in: their head (Roblox's own thumbnail, no request to wait on), their display name, their user
-- name or where a friend is, SELECT. `dealt`: how far it has grown into its slot.
local function rowPanel(
	state: Types.TShopState,
	actions: Types.TShopActions,
	player: Types.TGiftPlayer,
	dealt: () -> number
): Frame
	local where = WHERE[player.Where]
	local look = derive(function(): TLook
		if state.GiftPick() == player.UserId then return CHECKING end
		local answer = state.GiftAnswers()[player.UserId]
		return if answer then ANSWERS[answer.Result] or SELECT else SELECT
	end)
	local hand = Hand.React("Operate", function(): boolean
		return look().IsLive
	end)
	local kind = function(): string
		return look().Kind
	end
	local shake = derive(function(): number
		local answer = state.GiftAnswers()[player.UserId]
		if not answer then return 0 end
		local t = Motion.Progress(state.Now(), answer.At, Timing.SHAKE)
		return math.round(Timing.SHAKE_PX * Motion.Shake(t, answer.At))
	end)

	return Components.Panel({ Stroke = Color3.fromRGB(70, 60, 100) }, {
		Name = "Row",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.new(0.5, shake(), 0.5, 0)
		end,
		Size = UDim2.fromScale(1, 1),
		create("UIScale")({
			Scale = function()
				return 0.94 + 0.06 * dealt()
			end,
		}),
		create("Frame")({
			Name = "Head",
			Position = UDim2.fromOffset(10, (Layout.ROW.Y - Layout.HEAD) / 2),
			Size = UDim2.fromOffset(Layout.HEAD, Layout.HEAD),
			BackgroundColor3 = Palette.Ink,
			BorderSizePixel = 0,
			ZIndex = 3,
			create("UIStroke")({
				Color = Heading.RULE,
				Transparency = Heading.RULE_TRANSPARENCY,
				Thickness = 1.5,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
			create("ImageLabel")({
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Image = `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=150&h=150`,
				ZIndex = 4,
			}),
			-- On the corner, ringed in the row's ink so it reads on any head.
			if where
				then create("Frame")({
					Name = "Where",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(1, -4, 1, -4),
					Size = UDim2.fromOffset(Layout.DOT, Layout.DOT),
					BackgroundColor3 = where.Color,
					BorderSizePixel = 0,
					ZIndex = 5,
					create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
					create("UIStroke")({
						Color = Palette.Ink,
						Thickness = 3,
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					}),
				})
				else nil,
		}),
		Label({
			Name = "DisplayName",
			Position = UDim2.fromOffset(Layout.HEAD + 26, 18),
			Size = UDim2.fromOffset(Layout.NAME_WIDTH, 28),
			TextSize = 28,
			TextTruncate = Enum.TextTruncate.AtEnd,
			AutoLocalize = false,
			Text = player.DisplayName,
		}),
		Label({
			Name = "Line",
			Position = UDim2.fromOffset(Layout.HEAD + 26, 52),
			Size = UDim2.fromOffset(Layout.NAME_WIDTH, 20),
			FontFace = Font.DisplayBold,
			TextSize = 20,
			TextColor3 = if where then where.Color else Palette.Lavender,
			TextTruncate = Enum.TextTruncate.AtEnd,
			AutoLocalize = where ~= nil,
			Text = if where then where.Word else `@{player.Name}`,
		}),
		Components.Button({
			Name = "Select",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -18 - Layout.SELECT.X / 2, 0.5, 0),
			Size = UDim2.fromOffset(Layout.SELECT.X, Layout.SELECT.Y),
			BackgroundTransparency = 1,
			ZIndex = 5,
			Activated = function()
				if not look().IsLive then return end
				hand.Commit()
				actions.SendGift(player.UserId)
			end,
			hand.Events,
			create("UIScale")({ Scale = hand.Scale }),
			Components.Slab({ Kind = kind, Brackets = hand.Rise }, {
				Name = "Slab",
				Size = UDim2.fromScale(1, 1),
				Hand.WashLayer(hand, 3, 3),
				Components.Sheen(hand.Glint, 3),
				Lettered.Words({
					Text = function(): string
						return look().Word
					end,
					Size = Layout.SELECT_TEXT,
					MaxWidth = Layout.SELECT.X - 16,
					Color = function(): Color3
						return Components.SlabColor(kind())
					end,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					ZIndex = 4,
				}),
			}),
		}),
	})
end

-- A section's title and rule at `top`, and the line it says while it has no rows.
local function section(
	name: string,
	title: string,
	glyph: string,
	top: () -> number,
	note: () -> string,
	info: string?
): Frame
	return create("Frame")({
		Name = name,
		Position = function()
			return UDim2.fromOffset((Layout.PANEL.X - Layout.ROW.X) / 2, top())
		end,
		Size = UDim2.fromOffset(Layout.ROW.X, Layout.SECTION_HEAD + Layout.NOTE),
		BackgroundTransparency = 1,
		Heading.Title("Section", { Text = title, Glyph = glyph }, {
			Position = UDim2.fromOffset(0, Layout.SECTION_TITLE_Y),
		}),
		if info
			then Heading.Info({ Text = info }, { Position = UDim2.fromOffset(Layout.ROW.X, Layout.SECTION_TITLE_Y) })
			else nil,
		Heading.Rule({ Width = Layout.ROW.X }, { Position = UDim2.fromOffset(0, Layout.SECTION_RULE_Y) }),
		Label({
			Name = "Empty",
			Position = UDim2.fromOffset(0, Layout.SECTION_HEAD),
			Size = UDim2.fromOffset(Layout.ROW.X, Layout.NOTE),
			FontFace = Font.DisplayBold,
			TextSize = 20,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextColor3 = Palette.Lavender,
			Visible = function()
				return note() ~= ""
			end,
			Text = note,
		}),
	})
end

-- `isOn`: whether this is the copy on show (the shop has one, the card over other screens another): the other builds no
-- rows.
function Gift.Build(state: Types.TShopState, actions: Types.TShopActions, isOn: () -> boolean): { Instance }
	local shown = shownOf(state)
	local isUp = derive(function(): boolean
		return shown() > 0
	end)
	-- The offer last gifted: shut, GiftOffer is nil at once, and the title keeps its name while the list fades out (a
	-- derive is handed its last value).
	local shownOffer = derive(function(last: string?): string
		return state.GiftOffer() or last or ""
	end)
	local offerTitle = function(): string
		local offer = ShopCore.ByName[shownOffer()]
		if not offer then return "" end
		if offer.Section == "Gems" or not offer.Subtitle then return Translate.T(offer.Title) end
		return Translate.F("{title} {subtitle}", {
			title = Translate.T(offer.Title),
			subtitle = Translate.T(offer.Subtitle),
		})
	end

	local here = derive(function(): { Types.TGiftPlayer }
		return if isOn() then state.GiftPlayers() else NOBODY
	end)
	local friends = derive(function(): { Types.TGiftPlayer }
		if not isOn() then return NOBODY end
		return state.GiftFriends() or NOBODY
	end)
	local hereTop = Layout.LIST_PADDING
	local friendsTop = derive(function(): number
		return hereTop + Layout.SECTION_HEAD + rowsHeight(#here()) + Layout.SECTION_GAP
	end)

	local listHeight = Layout.PANEL.Y - Layout.HEADER - 24
	local list: ScrollingFrame
	local isSeen = Scrollbar.Seen(function()
		return list
	end, function(): number
		return listHeight
	end, state.GiftToggledAt)
	local scrollTop = source(0)

	-- A player's slot, `first` the top of its section's rows: a row grows into it from its middle as it deals in.
	local function slot(player: Types.TGiftPlayer, index: () -> number, first: () -> number): Frame
		local top = derive(function(): number
			return first() + (index() - 1) * (Layout.ROW.Y + Layout.ROW_GAP)
		end)
		-- In the window, or a window's half from it.
		local isNear = derive(function(): boolean
			local from = scrollTop() - listHeight / 2
			return top() + Layout.ROW.Y > from and top() < from + 2 * listHeight
		end)
		-- One out of the window as it opens stands at 1 and reads no clock.
		local order = vide.untrack(index)
		local dealt = derive(function(): number
			if not state.GiftOffer() or not isSeen(top(), top() + Layout.ROW.Y) then return 1 end
			local t = state.Now()
				- state.GiftToggledAt()
				- Timing.ROW_DELAY
				- Timing.ROW_STAGGER * math.min(order - 1, 6)
			return Motion.Decelerate(math.clamp(t / Timing.IN, 0, 1))
		end)
		return create("Frame")({
			Name = player.Name,
			Position = function()
				return UDim2.fromOffset((Layout.PANEL.X - Layout.ROW.X) / 2, top())
			end,
			Size = UDim2.fromOffset(Layout.ROW.X, Layout.ROW.Y),
			BackgroundTransparency = 1,
			Visible = isNear,
			vide.show(Kept.InTurn(isNear), function(): Frame
				return rowPanel(state, actions, player, dealt)
			end),
		})
	end

	-- Its canvas is sized from the rows rather than automatically: the scrollbar reads it in the canvas's own px.
	list = create("ScrollingFrame")({
		Name = "List",
		Position = UDim2.fromOffset(0, Layout.HEADER + 12),
		Size = UDim2.fromOffset(Layout.PANEL.X, listHeight),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = function()
			local rows = rowsHeight(#friends())
			return UDim2.fromOffset(0, friendsTop() + Layout.SECTION_HEAD + rows + Layout.LIST_PADDING)
		end,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Scrollbar.EngineBarHidden,
		ZIndex = 3,
		section("Here", "IN THIS SERVER", EIcons.Squad, function(): number
			return hereTop
		end, function(): string
			return if #state.GiftPlayers() == 0 then "Nobody else is in this server yet." else ""
		end),
		vide.values(here, function(player: Types.TGiftPlayer, index: () -> number)
			return slot(player, index, function(): number
				return hereTop + Layout.SECTION_HEAD
			end)
		end),
		section("Friends", "FRIENDS", EIcons.Friends, friendsTop, function(): string
			local read = state.GiftFriends()
			if not read then return "Looking for your friends..." end
			return if #read == 0 then "Friends who have played show up here, even while they are away." else ""
		end, "THEY GET IT IN THE LOBBY"),
		vide.values(friends, function(player: Types.TGiftPlayer, index: () -> number)
			return slot(player, index, function(): number
				return friendsTop() + Layout.SECTION_HEAD
			end)
		end),
	}) :: ScrollingFrame
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		scrollTop(list.CanvasPosition.Y / math.max(Scrollbar.Units(list), 0.01))
	end)
	-- Another offer's list starts at its top.
	vide.effect(function()
		if state.GiftOffer() then list.CanvasPosition = Vector2.zero end
	end)

	return {
		create("TextButton")({
			Name = "GiftDim",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(4, 4),
			BackgroundColor3 = Color3.new(),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			ZIndex = 20,
			Visible = isUp,
			-- Leaving it is only a picture: it stops taking presses the moment it starts to go.
			Interactable = function()
				return state.GiftOffer() ~= nil
			end,
			BackgroundTransparency = function()
				return 1 - Timing.DIM * shown()
			end,
			Activated = actions.CloseGift,
		}),
		-- A CanvasGroup only while it fades (Components.FadeGroup): at rest a hover on a row would redraw it whole.
		create("Frame")({
			Name = "GiftPanel",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(960, 540),
			Size = UDim2.fromOffset(Layout.PANEL.X + 80, Layout.PANEL.Y + 80),
			BackgroundTransparency = 1,
			ZIndex = 21,
			Visible = isUp,
			Interactable = function()
				return state.GiftOffer() ~= nil
			end,
			create("UIScale")({
				Scale = function()
					return Timing.FROM + (1 - Timing.FROM) * shown()
				end,
			}),
			Components.FadeGroup("Content", shown, { Size = UDim2.fromScale(1, 1), ZIndex = 21 }, {
				Components.Panel({ Brackets = true, Tall = true }, {
					Name = "Panel",
					Position = UDim2.fromOffset(40, 40),
					Size = UDim2.fromOffset(Layout.PANEL.X, Layout.PANEL.Y),
					Components.Picture(EIcons.GiftBox, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromOffset(44, 46),
						Size = Components.PictureBox(36),
						ZIndex = 4,
					}),
					Label({
						Position = UDim2.fromOffset(74, 24),
						Size = UDim2.fromOffset(420, 32),
						TextSize = 32,
						Text = "GIFT A PLAYER",
					}),
					Label({
						Position = UDim2.fromOffset(76, 62),
						Size = UDim2.fromOffset(440, 17),
						FontFace = Font.DisplayBold,
						TextSize = 20,
						TextColor3 = Palette.Gold,
						TextTruncate = Enum.TextTruncate.AtEnd,
						AutoLocalize = false,
						Text = function()
							return Translate.F("GIVES {offer}", { offer = offerTitle() })
						end,
					}),
					Heading.Rule({ Width = Layout.PANEL.X - 48 }, {
						Position = UDim2.fromOffset(24, Layout.HEADER),
					}),
					list,
					Scrollbar.Build(list, { Length = Layout.PANEL.Y - Layout.HEADER - 40 }, {
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.fromOffset(Layout.PANEL.X - 15, Layout.HEADER + 20),
						ZIndex = 4,
					}),
				}),
			}),
		}),
	}
end

-- Seconds the list takes to leave: the controller keeps the clock ticking this long.
Gift.LEAVE_SECONDS = Timing.OUT

return Gift
