--!nonstrict
-- A party's invite, as the player it was sent to sees it, on the right of the lobby over whatever is up (the HUD's rail
-- has the left, and its sibling the surprise gift's toast stands on the right too), in the announcements' family
-- (UI/BurstCard, UI/ToastParts): a pink card slides in from the right edge, the inviter falls onto its left end and
-- stands out of their frame over the light, and PARTY INVITE, their name, the party's mission, difficulty and room, and
-- DECLINE | JOIN follow. The time left drains along its foot, and the light crosses JOIN while it waits. JOIN sends it
-- off with a flash, swelling as it fades (the server then puts the player on the pad); DECLINE and running out slide it
-- back out. Nothing is decided here: JOIN asks the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BurstCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BurstCard)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Sentence = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Sentence)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local ToastParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ToastParts)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Parent.Types)
local TData = require(ReplicatedStorage.Types.TData)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Label = Parts.Label

-- Px at 1080: the card's right edge from the screen's right and its top (the lobby's rail has the left); the rest from
-- the card's top left. Its picture, header and words stand where an offer's do (ToastParts.Offer).
local Layout = table.freeze({
	CARD = Vector2.new(38, 420),
	SIZE = Vector2.new(460, 212),
	PICTURE_AT = Vector2.new(62, 60),
	WASH = 380,
	HEADER_AT = Vector2.new(156, 1),
	WORDS_X = 152,
	WORDS_RIGHT = 18,
	NAME_Y = 42,
	NAME_TEXT = 38,
	SAYS_Y = 74,
	SAYS_LEAST = 20,
	CHIPS_Y = 108,
	CHIP_HEIGHT = 30,
	CHIP_TEXT = 21,
	CHIP_PAD = 11,
	CHIP_GAP = 7,
	-- DECLINE | JOIN, under the picture and the words: the row's middle, its height, and each one's width.
	ROW_Y = 169,
	ROW_LEFT = 18,
	ROW_GAP = 14,
	BUTTON_HEIGHT = 52,
	DECLINE_WIDTH = 162,
	BUTTON_TEXT = 26,
	-- How far round a slab a press still counts.
	REACH = 7,
})
local WORDS_ROOM = Layout.SIZE.X - Layout.WORDS_X - Layout.WORDS_RIGHT
local PICTURE = ToastParts.OFFER_PICTURE

-- The inviter lands at the offers' strike; the chips and the buttons grow in after it, STEP apart.
local Gesture = table.freeze({
	CHIPS = 0.12,
	BUTTONS = 0.14,
	STEP = 0.05,
	-- The last seconds warm the bar to pink.
	HURRY_SECONDS = 5,
	CALL = 0.7,
})
local STRIKE = ToastParts.OFFER_STRIKE

local SAYS = "invited you to their party"

local Invitation = {}

-- One fact about the party on his dark plaque, in `color`.
local function chip(order: number, color: any, text: () -> string, dealt: () -> number): Frame
	return create("Frame")({
		Name = `Chip{order}`,
		LayoutOrder = order,
		Size = function()
			local width = TextFit.Width(Translate.T(text()), Layout.CHIP_TEXT)
			return UDim2.fromOffset(math.ceil(width) + 2 * Layout.CHIP_PAD, Layout.CHIP_HEIGHT)
		end,
		BackgroundTransparency = 1,
		ZIndex = 5,
		Parts.Plaque({
			Name = "Plaque",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			ZIndex = 5,
			create("UIScale")({
				Scale = function()
					return math.max(dealt(), 0.01)
				end,
			}),
			Label({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				TextSize = Layout.CHIP_TEXT,
				TextColor3 = color,
				ZIndex = 7,
				Text = text,
				create("UIPadding")({ PaddingTop = UDim.new(0, 2) }),
			}),
		}),
	})
end

function Invitation.Build(state: Types.TLobbyState, actions: Types.TLobbyActions): ScreenGui
	-- A toast's own state, of this one's sources.
	local toast = {
		Scale = state.PageScale,
		Now = state.Now,
		ShownAt = state.InvitationAt,
		GoneAt = state.InvitationGoneAt,
		Answer = state.InvitationAnswer,
		RightMargin = state.RightMargin,
	}
	local motion = ToastParts.MotionOf(toast, "Join")
	local pad = function(): Types.TPadView?
		local current = state.Invitation()
		return if current then state.Pads[current.Pad] else nil
	end
	local mission = derive(function(): TData.TMission
		local current = pad()
		return if current then Parts.MissionOf(current) else MissionsCore.LIST[1]
	end)
	local difficulty = derive(function(): string
		local current = pad()
		return (if current then MapsCore.DIFFICULTIES[current.Difficulty()] else nil) or MapsCore.DIFFICULTIES[1]
	end)
	local room = function(): string
		local current = pad()
		return if current then `{current.Count()}/{current.MaxPlayers()}` else ""
	end
	local seconds = derive(function(): number
		return state.InvitationSeconds()
	end)
	local share = Hand.Spring(function(): number
		return math.clamp(seconds() / PadsCore.INVITE_SECONDS, 0, 1)
	end, Parts.Timing.BAR_PERIOD)
	local call = Parts.Since(state, state.InvitationCallAt, Gesture.CALL)
	local size = Layout.SIZE
	local accent = function(): Color3
		return Palette.Pink
	end

	local margin = BurstCard.RoomOf(PICTURE)
	-- Somebody asking for you is worth more light than an offer.
	local burst = ToastParts.BurstOf(toast, accent, ERarities.Epic, PICTURE, Layout.PICTURE_AT)
	-- Struck, or JOIN going through.
	local heat = derive(function(): number
		local taken = 1 - motion.TakenFlash()
		return math.max(BurstCard.Struck(motion.Elapsed(), STRIKE, BurstCard.Timing.HEAT), 0.7 * taken * taken)
	end)
	local nameSlide, nameFade = BurstCard.Slid(burst, 0)
	local saysSlide, saysFade = BurstCard.Slid(burst, 1)
	local function dealt(after: number): () -> number
		return ToastParts.Dealt(motion.Elapsed, STRIKE + after)
	end
	local says = derive(function(): string
		return Translate.T(SAYS)
	end)

	local chipTexts = {
		function(): string
			return mission().Short
		end,
		function(): string
			return string.upper(difficulty())
		end,
		room,
	}
	-- A long mission on NIGHTMARE is wider than the words' room: the row is drawn smaller.
	local chipsFit = derive(function(): number
		local wide = (#chipTexts - 1) * Layout.CHIP_GAP
		for _, text in chipTexts do
			wide += math.ceil(TextFit.Width(Translate.T(text()), Layout.CHIP_TEXT)) + 2 * Layout.CHIP_PAD
		end
		return math.min(1, WORDS_ROOM / wide)
	end)

	local joinLeft = Layout.ROW_LEFT + Layout.DECLINE_WIDTH + Layout.ROW_GAP
	local joinWidth = size.X - joinLeft - Layout.ROW_LEFT

	local stage = create("Frame")({
		Name = "Stage",
		Position = function()
			return UDim2.fromOffset(margin, margin + math.round(BurstCard.Dip(burst)))
		end,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Components.Card({
			Accent = accent,
			Tint = 0.3,
			GlowTransparency = function()
				return 0.6 - 0.25 * Motion.Bump(call()) - 0.4 * heat()
			end,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 2,
			BurstCard.Wash(accent, Layout.WASH),
		}),
		BurstCard.Behind(burst),
		-- A layer of its own over the rays and the chips, which would streak the words.
		create("Frame")({
			Name = "Words",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 6,
			Lettered.Words({
				Name = "Name",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = function()
					return UDim2.fromOffset(Layout.WORDS_X + nameSlide(), Layout.NAME_Y)
				end,
				Size = Layout.NAME_TEXT,
				MaxWidth = WORDS_ROOM,
				Color = Palette.Pink,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTransparency = nameFade,
				ZIndex = 4,
				-- A display name, never translated.
				IsVerbatim = true,
				Text = function()
					local current = state.Invitation()
					return if current then current.DisplayName else ""
				end,
			}),
			create("TextLabel")({
				Name = "Says",
				Sentence.Props,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = function()
					return UDim2.fromOffset(Layout.WORDS_X + saysSlide(), Layout.SAYS_Y)
				end,
				Size = UDim2.fromOffset(WORDS_ROOM, Sentence.SIZE + 6),
				TextYAlignment = Enum.TextYAlignment.Center,
				TextSize = derive(function(): number
					return Sentence.Size(says(), WORDS_ROOM, 1, Layout.SAYS_LEAST, state.PageScale())
				end),
				TextTransparency = saysFade,
				ZIndex = 4,
				Text = says,
			}),
			create("Frame")({
				Name = "Chips",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Layout.WORDS_X, Layout.CHIPS_Y),
				Size = UDim2.fromOffset(WORDS_ROOM, Layout.CHIP_HEIGHT),
				BackgroundTransparency = 1,
				ZIndex = 5,
				create("UIScale")({ Scale = chipsFit }),
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, Layout.CHIP_GAP),
				}),
				chip(1, function()
					return mission().Accent
				end, chipTexts[1], dealt(Gesture.CHIPS)),
				chip(2, function()
					return Parts.DIFFICULTY_COLORS[difficulty()] or Palette.Green
				end, chipTexts[2], dealt(Gesture.CHIPS + Gesture.STEP)),
				chip(3, Palette.White, chipTexts[3], dealt(Gesture.CHIPS + 2 * Gesture.STEP)),
			}),
			ToastParts.Button({
				Name = "Decline",
				Text = "DECLINE",
				Kind = "Red",
				Center = Vector2.new(Layout.ROW_LEFT + Layout.DECLINE_WIDTH / 2, Layout.ROW_Y),
				Size = Vector2.new(Layout.DECLINE_WIDTH, Layout.BUTTON_HEIGHT),
				TextSize = Layout.BUTTON_TEXT,
				Dealt = dealt(Gesture.BUTTONS),
				Call = function(): number
					return 1
				end,
				IsUp = motion.IsUp,
				Press = function()
					actions.AnswerInvitation(false)
				end,
				Reach = Layout.REACH,
				HasNoKey = true,
			}),
			ToastParts.Button({
				Name = "Join",
				Text = "JOIN",
				Center = Vector2.new(joinLeft + joinWidth / 2, Layout.ROW_Y),
				Size = Vector2.new(joinWidth, Layout.BUTTON_HEIGHT),
				TextSize = Layout.BUTTON_TEXT,
				Dealt = dealt(Gesture.BUTTONS + Gesture.STEP),
				Call = function(): number
					local t = call()
					return if t > 0 and t < 1 then t else 1
				end,
				IsUp = motion.IsUp,
				Press = function()
					actions.AnswerInvitation(true)
				end,
				HasArrow = true,
				Reach = Layout.REACH,
				HasNoKey = true,
			}),
			ToastParts.TimeBar(size, motion.Elapsed, {
				Left = share,
				Color = derive(function(): Color3
					local left = seconds()
					if left > Gesture.HURRY_SECONDS then return Palette.Gold end
					return Palette.Pink:Lerp(Palette.Gold, math.max(left, 0) / Gesture.HURRY_SECONDS)
				end),
			}),
			BurstCard.Heat(accent, heat, 12),
		}),
		BurstCard.Front(burst),
		BurstCard.Picture(burst, function(fade: () -> number)
			return ToastParts.Portrait({
				UserId = function(): number?
					local current = state.Invitation()
					return if current then current.UserId else nil
				end,
				Accent = Palette.Pink,
				Fade = fade,
			})
		end),
		BurstCard.Header({
			Text = function(): string
				return "PARTY INVITE"
			end,
			Accent = accent,
			IsInk = function(): boolean
				return false
			end,
		}, BurstCard.HeaderOf(burst), Layout.HEADER_AT),
	})

	return ToastParts.Screen({
		Name = "Invitation",
		State = toast,
		Motion = motion,
		At = Layout.CARD,
		CardSize = size,
		Margin = margin,
		Card = stage,
		-- Over every lobby screen (5) and its dim, beside the Gems counter (7): it is the one thing that cannot wait.
		DisplayOrder = 8,
	})
end

-- Seconds every gesture of its arrival takes, and its leaving: the controller keeps the clock ticking this long.
Invitation.ARRIVE_SECONDS = ToastParts.OFFER_ARRIVE
Invitation.LEAVE_SECONDS = ToastParts.LEAVE_SECONDS
Invitation.CALL_SECONDS = Gesture.CALL
-- The highest it reaches on the 1080 page (its rays), for what shares the right of the screen with it (the player list).
Invitation.TOP = Layout.CARD.Y + Layout.PICTURE_AT.Y - math.ceil(0.94 * PICTURE)

return Invitation
