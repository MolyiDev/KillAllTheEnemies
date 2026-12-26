--!nonstrict
-- The lobby's toasts on the right (the surprise gift's, a title won's, an emote's, a free trial's: one up at a time), built from one
-- set of parts so they move and read as one: how a toast slides in, lands, is taken and leaves, its X, the time
-- draining along its foot, its green button, its flash and ring, and the screen that holds it off the right edge.
local ContentProvider = game:GetService("ContentProvider")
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
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
-- The party invite card's bar track.
local BAR_TRACK = Color3.fromRGB(58, 50, 86)

-- Px at 1080, from the card's top left.
local Layout = table.freeze({
	-- Its time, draining along the foot of the face from one side to the other, inside the card's edge (its rim and
	-- edge, 4 px), its ends rounded as the face's corners are.
	BAR_INSET = 4,
	BAR_HEIGHT = 4,
	-- The X inside the card's top right corner: its slab's side, its middle in from the corner, how far round it a press
	-- still counts, and each bar's length and weight.
	CLOSE = 36,
	CLOSE_IN = 29,
	CLOSE_REACH = 8,
	CLOSE_BAR = Vector2.new(15, 3),
	PAD_KEY = 26,
	-- The arrow after a button's word, at the size its lettered outline is baked for beside the buttons' letters
	-- (Assets/ui/rendered/build.py), and the room it leans on into under the hand.
	ARROW = 21,
	ARROW_LEAN = 5,
})

-- An offer's card (ToastParts.Offer), px at 1080 from the card's top left: its picture breaks out of the left end.
local OfferLayout = table.freeze({
	CARD = Vector2.new(38, 520),
	-- As wide as its row (its button and what it pays) or its sentence needs, between these; its right end stands still.
	-- (Near the 392 it was before: wider took too much of the lobby's right side.)
	LEAST = 380,
	WIDEST = 470,
	HEIGHT = 150,
	PICTURE = 168,
	PICTURE_AT = Vector2.new(60, 60),
	-- The light the picture throws along the face, from its left end.
	WASH = 380,
	-- The header's left end, clear of the picture as it pops, on the card's top edge.
	HEADER_AT = Vector2.new(156, 1),
	-- The sentence, one line or two, in the middle of its box; it ends before the X.
	WORDS_X = 150,
	LINE_Y = 20,
	LINE_HEIGHT = 58,
	LINE_CLEAR = 10,
	-- The button's row: its middle's height, its slab's height, and how far round the slab a finger still presses it.
	ROW_Y = 107,
	BUTTON_HEIGHT = 48,
	BUTTON_TEXT = 26,
	REACH = 12,
	-- After the button, what it pays: its picture's longest side and its words.
	PAY_GAP = 14,
	PAY_ICON = 36,
	PAY_WORDS_GAP = 6,
	PAY_TEXT = 26,
	RIGHT = 14,
})

export type TState = {
	Scale: () -> number,
	-- UiClock time, written while the toast is up or moving.
	Now: () -> number,
	-- When it came in and when it last left: it is up while ShownAt is the later. Answer: how it left.
	ShownAt: () -> number,
	GoneAt: () -> number,
	Answer: () -> string,
	-- Page px from the screen's right edge to where a card on the right ends (LobbyController's), nil until laid out.
	RightMargin: () -> number?,
	[any]: any,
}

-- A toast's moment, read by its pieces: seconds since it came in, whether it is up, how far in it is (0 to 1), how far
-- out past its place it stands, how much it has swelled leaving by its button, and that button's flash as it is taken (0
-- to 1, 1 at rest).
export type TMotion = {
	Elapsed: () -> number,
	IsUp: () -> boolean,
	Shown: () -> number,
	Away: () -> number,
	Swell: () -> number,
	TakenFlash: () -> number,
}

export type TButton = {
	Name: string,
	Text: string,
	Center: Vector2,
	Size: Vector2,
	TextSize: number,
	-- How far it has been dealt onto the card (0 to 1), and its light's call (0 to 1 crossing, 1 at rest).
	Dealt: () -> number,
	Call: () -> number,
	IsUp: () -> boolean,
	Press: () -> (),
	-- An arrow after the word, lettered as it is (the button goes somewhere: INVITE, TRY).
	HasArrow: boolean?,
	-- How far round the slab a press still counts.
	Reach: number?,
	-- Its slab's kind (Components.Slab; nil: Go), and whether it stands without the pad's button (its owner's screen gives
	-- the pad its own way in).
	Kind: string?,
	HasNoKey: boolean?,
}

-- A time bar that is not the toast's own LAPSE: how much is left (0 to 1) and its colour.
export type TTimeLook = { Left: () -> number, Color: () -> Color3 }

export type TPortrait = {
	UserId: () -> number?,
	Accent: Color3,
	-- Online now: a green dot on the frame's corner (nil: never).
	IsOnline: (() -> boolean)?,
	-- The transparency of all of it.
	Fade: () -> number,
}

export type TOffer = {
	-- The ScreenGui's name.
	Name: string,
	State: TState,
	-- How it leaves by its button (State.Answer), and the press.
	Taken: string,
	Press: () -> (),
	Close: () -> (),
	-- When the light last set out across the button, and how long it takes.
	CallAt: () -> number,
	CallSeconds: number,
	Accent: () -> Color3,
	-- How hard its picture strikes (an ERarities number); nil: a Common thing's, an offer's.
	Power: (() -> number)?,
	-- The header's word and its colour, with ink letters.
	Header: string,
	HeaderAccent: Color3,
	-- The picture's own pieces, filling its frame (PICTURE px a side), `fade` their transparency.
	Content: (fade: () -> number) -> any,
	-- The sentence, in the player's language.
	Line: () -> string,
	Button: string,
	ButtonWidth: number,
	-- What it pays, or how long it lasts: its picture, then its words (in the player's language) in their colour. Nil:
	-- its button stands alone.
	PayIcon: string?,
	PayText: (() -> string)?,
	PayColor: Color3?,
}

export type TScreen = {
	Name: string,
	State: TState,
	Motion: TMotion,
	-- The card's right edge in from the screen's (unless the lobby says where cards on the right end) and its top, its
	-- size, and the room round it in its holder for its light (the card is placed that far in).
	At: Vector2,
	CardSize: Vector2,
	Margin: number,
	Card: Instance,
	-- Over the lobby's HUD and under its screens when not given.
	DisplayOrder: number?,
}

local ToastParts = {}

ToastParts.Timing = table.freeze({
	-- In: from TRAVEL px out to the right, decelerating; its buttons grow in over DEAL.
	IN = 0.42,
	TRAVEL = 140,
	DEAL = 0.32,
	-- Out: its button swells it as it fades; the X, its time running out and standing aside slide it back out.
	FLASH = 0.2,
	FLASH_PEAK = 0.6,
	TAKEN = 0.3,
	TAKEN_SWELL = 0.08,
	OUT = 0.24,
	-- It is up this long, then goes by itself: an offer that is not always there is one to take while it is. Its bar
	-- warms from gold to pink over the last HURRY seconds.
	LAPSE = 8,
	HURRY = 3,
})
local Timing = ToastParts.Timing

-- An offer's moment, seconds after it starts sliding in: its picture falls onto it as it reaches its place and is down
-- at OFFER_STRIKE, the one blow of it. The rest follows quietly, each this long after the strike: the words
-- (BurstCard.Slid), the button and the X growing in, the header unrolling.
local OFFER_STRIKE = 0.34
local OFFER_BUTTON = 0.1

ToastParts.LEAVE_SECONDS = math.max(Timing.OUT, Timing.TAKEN, Timing.FLASH)
-- The pad's button for a toast's own button while it is up: one the lobby's HUD leaves free, and only one is up.
ToastParts.PAD_KEY = Enum.KeyCode.ButtonL2

-- The moment of a toast on `state`, whose button leaves with Answer `taken`.
function ToastParts.MotionOf(state: TState, taken: string): TMotion
	local elapsed = derive(function(): number
		return state.Now() - state.ShownAt()
	end)
	local left = derive(function(): number
		return state.Now() - state.GoneAt()
	end)
	local isTaken = derive(function(): boolean
		return state.Answer() == taken
	end)
	local isUp = derive(function(): boolean
		return state.GoneAt() < state.ShownAt()
	end)

	return {
		Elapsed = elapsed,
		IsUp = isUp,
		Shown = derive(function(): number
			if isUp() then return Motion.Out(Progress(elapsed(), 0, Timing.IN)) end
			return 1 - Progress(left(), 0, if isTaken() then Timing.TAKEN else Timing.OUT)
		end),
		Away = derive(function(): number
			if isUp() then return 1 - Motion.Decelerate(Progress(elapsed(), 0, Timing.IN)) end
			if isTaken() then return 0 end
			return Motion.Accelerate(Progress(left(), 0, Timing.OUT))
		end),
		Swell = derive(function(): number
			if isUp() or not isTaken() then return 0 end
			return Timing.TAKEN_SWELL * Motion.Decelerate(Progress(left(), 0, Timing.TAKEN))
		end),
		TakenFlash = derive(function(): number
			if not isTaken() then return 1 end
			return Progress(state.Now(), state.GoneAt(), Timing.FLASH)
		end),
	}
end

-- How far a piece has come onto the card, 0 to 1, `delay` after the toast started sliding in.
function ToastParts.Dealt(elapsed: () -> number, delay: number): () -> number
	return derive(function(): number
		return Motion.Decelerate(Progress(elapsed(), delay, Timing.DEAL))
	end)
end

-- The toast's own button: the green slab with its word (and arrow, leaning on under the hand), its pad button on its
-- top right corner, the light crossing it on each call.
function ToastParts.Button(props: TButton): TextButton
	local hand = Hand.React("Operate")
	local size = props.Size
	local kind = props.Kind or "Go"
	local color = Components.SlabColor(kind)
	local dealt = props.Dealt
	local call = props.Call
	local reach = props.Reach or 0

	return Components.Button({
		Name = props.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(props.Center.X, props.Center.Y),
		Size = UDim2.fromOffset(size.X + 2 * reach, size.Y + 2 * reach),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Interactable = props.IsUp,
		Activated = function()
			hand.Commit()
			props.Press()
		end,
		hand.Events,
		if props.HasNoKey
			then nil
			else Components.PadGlyph(ToastParts.PAD_KEY, Layout.PAD_KEY, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(1, -reach, 0, reach),
				ZIndex = 8,
			}),
		create("UIScale")({
			Scale = function()
				return math.max(dealt() * hand.Scale(), 0.01)
			end,
		}),
		Components.Slab({
			Kind = kind,
			GlowTransparency = function()
				return 0.6 - 0.3 * math.max(hand.Light(), Motion.Bump(call()))
			end,
		}, {
			Name = "Slab",
			Position = UDim2.fromOffset(reach, reach),
			Size = UDim2.new(1, -2 * reach, 1, -2 * reach),
			ZIndex = 5,
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(Hand.Sheen(hand, call), 3, size.X / size.Y),
			create("Frame")({
				Name = "Word",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, props.TextSize),
				BackgroundTransparency = 1,
				ZIndex = 6,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 8),
				}),
				Lettered.Tracked({
					Text = props.Text,
					Size = props.TextSize,
					Tracking = 2,
					Color = color,
					LayoutOrder = 1,
					ZIndex = 6,
				}),
				if props.HasArrow
					then create("Frame")({
						LayoutOrder = 2,
						Size = UDim2.fromOffset(Layout.ARROW + Layout.ARROW_LEAN, Layout.ARROW),
						BackgroundTransparency = 1,
						Lettered.Picture({
							Picture = EIcons.Arrow,
							Longest = Layout.ARROW,
							LetterSize = props.TextSize,
							Color = color,
							IsLetter = true,
							AnchorPoint = Vector2.new(0, 0.5),
							Position = function()
								return UDim2.new(0, math.round(Layout.ARROW_LEAN * hand.Rise()), 0.5, 0)
							end,
							ZIndex = 6,
						}),
					})
					else nil,
			}),
		}),
	}) :: TextButton
end

-- The X inside the top right corner of a card `cardWidth` wide: his pink slab with a thin white X that turns a quarter
-- under the hand, the slab growing a little and dipping on a press.
function ToastParts.Close(cardWidth: number, dealt: () -> number, isUp: () -> boolean, press: () -> ()): TextButton
	local hand = Hand.React("Operate")
	local reach = Layout.CLOSE_REACH
	local size = Layout.CLOSE + 2 * reach
	local inset = Layout.CLOSE_IN

	local function bar(rotation: number): Frame
		return create("Frame")({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(Layout.CLOSE_BAR.X, Layout.CLOSE_BAR.Y),
			Rotation = function()
				return rotation + 90 * hand.Rise()
			end,
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 11,
		})
	end

	return Components.Button({
		Name = "Close",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(cardWidth - inset, inset),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Interactable = isUp,
		Activated = function()
			hand.Commit()
			press()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return math.max(dealt() * hand.Scale(), 0.01)
			end,
		}),
		Components.Slab({
			Kind = "Pink",
			GlowTransparency = function()
				return 0.6 - 0.2 * hand.Light()
			end,
		}, {
			Name = "Face",
			Position = UDim2.fromOffset(reach, reach),
			Size = UDim2.new(1, -2 * reach, 1, -2 * reach),
			ZIndex = 10,
			bar(45),
			bar(-45),
		}),
	}) :: TextButton
end

-- Its time left, draining along the foot of a card `cardSize`: the party invite card's bar, gold warming to pink at
-- the end.
function ToastParts.TimeBar(cardSize: Vector2 | () -> Vector2, elapsed: () -> number, look: TTimeLook?): Frame
	local inset = Layout.BAR_INSET
	local height = Layout.BAR_HEIGHT
	local function card(): Vector2
		return if type(cardSize) == "function" then cardSize() else cardSize
	end
	local left = if look
		then look.Left
		else derive(function(): number
			return math.clamp(1 - elapsed() / Timing.LAPSE, 0, 1)
		end)

	return create("Frame")({
		Name = "Track",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, inset, 1, -inset),
		Size = UDim2.new(1, -2 * inset, 0, height),
		BackgroundColor3 = BAR_TRACK,
		BorderSizePixel = 0,
		ZIndex = 4,
		create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		create("Frame")({
			Name = "Fill",
			Size = function()
				return UDim2.fromOffset(math.round((card().X - 2 * inset) * left()), height)
			end,
			BackgroundColor3 = if look
				then look.Color
				else function()
					local hurry = Timing.HURRY / Timing.LAPSE
					return Palette.Pink:Lerp(Palette.Gold, math.min(left() / hurry, 1))
				end,
			BorderSizePixel = 0,
			ZIndex = 5,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		}),
	})
end

-- The toast's ScreenGui: his 1920 x 1080 held to the screen's right edge, so on a wide screen the card keeps its place
-- off that edge, as the HUD's rail keeps its own off the left, and the card sliding in on it.
function ToastParts.Screen(props: TScreen): ScreenGui
	local state = props.State
	local motion = props.Motion
	local at = props.At
	local cardSize = props.CardSize
	local margin = props.Margin

	return create("ScreenGui")({
		Name = props.Name,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		-- Over the lobby's HUD, under its screens (5): it stands aside while one is up.
		DisplayOrder = props.DisplayOrder or 4,
		Enabled = function()
			return motion.Shown() > 0
		end,
		create("Frame")({
			Name = "Root",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromScale(1, 0.5),
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = state.Scale }),
			create("Frame")({
				Name = "Holder",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.fromOffset(
						1920
							- (state.RightMargin() or at.X)
							- cardSize.X / 2
							+ math.round(Timing.TRAVEL * motion.Away()),
						at.Y + cardSize.Y / 2
					)
				end,
				Size = UDim2.fromOffset(cardSize.X + 2 * margin, cardSize.Y + 2 * margin),
				BackgroundTransparency = 1,
				Interactable = motion.IsUp,
				create("UIScale")({
					Scale = function()
						return 1 + motion.Swell()
					end,
				}),
				Components.FadeGroup("Content", motion.Shown, { Size = UDim2.fromScale(1, 1) }, { props.Card }),
			}),
		}),
	})
end

-- When an offer's picture lands (the sound of it is its controller's), when all of its way in is over, and the highest
-- it reaches on the 1080 page: its rays and its ring, over the picture's middle.
ToastParts.OFFER_STRIKE = OFFER_STRIKE
ToastParts.OFFER_ARRIVE = OFFER_STRIKE + BurstCard.Timing.CHIPS + 0.1
ToastParts.OFFER_TOP = OfferLayout.CARD.Y + OfferLayout.PICTURE_AT.Y - math.ceil(0.94 * OfferLayout.PICTURE)
ToastParts.OFFER_PICTURE = OfferLayout.PICTURE

-- A toast's burst: its picture, `side` px about `middle`, lands at OFFER_STRIKE of its way in.
function ToastParts.BurstOf(
	state: TState,
	accent: () -> Color3,
	power: number | () -> number,
	side: number,
	middle: Vector2
): BurstCard.TBurst
	local fall = BurstCard.Timing.FALL
	-- Never shown it stands at -infinity, which would turn the rays by it and leave NaN places.
	local strikeAt = derive(function(): number
		return math.max(state.ShownAt(), -1e6) + OFFER_STRIKE
	end)

	return {
		Clock = state.Now,
		At = function(): number
			return strikeAt() - fall
		end,
		Fall = function(): number
			return fall
		end,
		StrikeAt = strikeAt,
		Accent = accent,
		Power = power,
		Picture = side,
		PictureAt = middle,
	}
end

-- A person standing out of a dark frame in `Accent`, for a picture's frame OFFER_PICTURE px a side. Roblox cuts a headshot
-- out of its background, so the head breaks out over the frame's top edge while its foot, where the shoulders are cut,
-- stays on the frame's.
local Portrait = table.freeze({
	FRAME = Vector2.new(146, 96),
	AT = Vector2.new(5, 62),
	EDGE = 3,
	CORNER = 5,
	HEAD = 140,
	SHADOW = 7,
	ONLINE = 24,
})

-- A player's face: what a controller fetches (FetchFace) before the toast comes in, or it falls onto it empty.
function ToastParts.FaceOf(userId: number): string
	return `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150`
end

-- Fetches a player's face, `seconds` at the most. Yields.
function ToastParts.FetchFace(userId: number, seconds: number)
	local label = Instance.new("ImageLabel")
	label.Image = ToastParts.FaceOf(userId)
	local isDone = false
	task.spawn(function()
		pcall(ContentProvider.PreloadAsync, ContentProvider, { label })
		isDone = true
		label:Destroy()
	end)
	local giveUpAt = os.clock() + seconds
	while not isDone and os.clock() < giveUpAt do
		task.wait()
	end
end

function ToastParts.Portrait(props: TPortrait): Frame
	local size, at, fade = Portrait.FRAME, Portrait.AT, props.Fade
	local corner = UDim.new(0, Portrait.CORNER)

	return create("Frame")({
		Name = "Friend",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = function()
			return props.UserId() ~= nil
		end,
		create("Frame")({
			Name = "Shadow",
			Position = UDim2.fromOffset(at.X, at.Y + Portrait.SHADOW),
			Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundColor3 = Color3.new(),
			BackgroundTransparency = function()
				return 0.55 + 0.45 * fade()
			end,
			BorderSizePixel = 0,
			create("UICorner")({ CornerRadius = corner }),
		}),
		create("Frame")({
			Name = "Frame",
			Position = UDim2.fromOffset(at.X, at.Y),
			Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundColor3 = Palette.White,
			BackgroundTransparency = fade,
			BorderSizePixel = 0,
			ZIndex = 2,
			create("UICorner")({ CornerRadius = corner }),
			create("UIGradient")({
				Rotation = 90,
				Color = ColorSequence.new(Palette.Ink, Palette.Ink:Lerp(props.Accent, 0.45)),
			}),
			Components.Border(Portrait.CORNER, {
				{ Name = "Edge", Px = Portrait.EDGE, Color = props.Accent, Transparency = fade },
			}),
		}),
		create("ImageLabel")({
			Name = "Headshot",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromOffset(at.X + size.X / 2, at.Y + size.Y - Portrait.EDGE),
			Size = UDim2.fromOffset(Portrait.HEAD, Portrait.HEAD),
			BackgroundTransparency = 1,
			ImageTransparency = fade,
			ZIndex = 3,
			Image = function()
				return ToastParts.FaceOf(props.UserId() or 0)
			end,
		}),
		if props.IsOnline
			then create("Frame")({
				Name = "Online",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(at.X + size.X - 4, at.Y + size.Y - 8),
				Size = UDim2.fromOffset(Portrait.ONLINE, Portrait.ONLINE),
				BackgroundColor3 = Palette.Green,
				BackgroundTransparency = fade,
				BorderSizePixel = 0,
				ZIndex = 4,
				Visible = props.IsOnline,
				create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
				create("UIStroke")({ Color = Palette.Ink, Thickness = 3, Transparency = fade }),
			})
			else nil,
	})
end

-- What an offer pays or how long it lasts, after its button, sliding in with the words.
local function pay(props: TOffer, burst: BurstCard.TBurst): { Instance }
	if not props.PayText then return {} end
	local slide, fade = BurstCard.Slid(burst, 2)
	local iconX = OfferLayout.WORDS_X + props.ButtonWidth + OfferLayout.PAY_GAP + OfferLayout.PAY_ICON / 2
	local wordsX = iconX + OfferLayout.PAY_ICON / 2 + OfferLayout.PAY_WORDS_GAP

	return {
		Lettered.Picture({
			Name = "PayIcon",
			Picture = props.PayIcon,
			Longest = OfferLayout.PAY_ICON,
			LetterSize = OfferLayout.PAY_TEXT,
			Weight = Lettered.GLYPH_WEIGHT,
			Color = Palette.Gold,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromOffset(iconX + slide(), OfferLayout.ROW_Y)
			end,
			ImageTransparency = fade,
			ZIndex = 4,
		}),
		Lettered.Words({
			Name = "Pay",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = function()
				return UDim2.fromOffset(wordsX + slide(), OfferLayout.ROW_Y)
			end,
			Size = OfferLayout.PAY_TEXT,
			MaxWidth = OfferLayout.WIDEST - wordsX - OfferLayout.RIGHT,
			TextXAlignment = Enum.TextXAlignment.Left,
			-- Through Translate already, or a number alone.
			IsVerbatim = true,
			Color = props.PayColor,
			TextTransparency = fade,
			ZIndex = 4,
			Text = props.PayText,
		}),
	}
end

-- A sentence's look, but a friend's name in it is plain words.
local LINE_LOOK = table.clone(Sentence.Props)
LINE_LOOK.RichText = false

-- An offer nobody asked for (the surprise gift, a free trial), one card for all of them: it slides in from the right as
-- every toast does, its picture falls onto its left end and breaks out of it over its rays (UI/BurstCard, thrown as a
-- Common thing's: it is an offer, not a prize), and its words, its button and its header follow. Then it is calm: the
-- rays turn, the time drains, and the light crosses the button on each call.
function ToastParts.Offer(props: TOffer): ScreenGui
	local state = props.State
	local motion = ToastParts.MotionOf(state, props.Taken)
	local lineRight = Layout.CLOSE_IN + Layout.CLOSE / 2 + OfferLayout.LINE_CLEAR
	local size = derive(function(): Vector2
		local row = OfferLayout.WORDS_X + props.ButtonWidth + OfferLayout.RIGHT
		if props.PayText then
			row += OfferLayout.PAY_GAP + OfferLayout.PAY_ICON + OfferLayout.PAY_WORDS_GAP
			row += TextFit.Width(props.PayText(), OfferLayout.PAY_TEXT)
		end
		-- Its sentence ends before the X.
		local most = OfferLayout.WIDEST - OfferLayout.WORDS_X - lineRight
		local beside = row - OfferLayout.WORDS_X - lineRight
		local line = OfferLayout.WORDS_X + Sentence.Width(props.Line(), most, state.Scale(), beside) + lineRight
		return Vector2.new(
			math.clamp(math.ceil(math.max(row, line)), OfferLayout.LEAST, OfferLayout.WIDEST),
			OfferLayout.HEIGHT
		)
	end)
	local accent = props.Accent
	local margin = BurstCard.RoomOf(OfferLayout.PICTURE)

	local burst =
		ToastParts.BurstOf(state, accent, props.Power or ERarities.Common, OfferLayout.PICTURE, OfferLayout.PICTURE_AT)
	local call = derive(function(): number
		return Progress(state.Now(), props.CallAt(), props.CallSeconds)
	end)
	local heat = derive(function(): number
		return BurstCard.Struck(state.Now(), burst.StrikeAt(), BurstCard.Timing.HEAT)
	end)
	-- Struck, or its button going through.
	local flash = derive(function(): number
		local taken = 1 - motion.TakenFlash()
		return math.max(0.8 * heat() ^ 0.75, Timing.FLASH_PEAK * taken * taken)
	end)
	local buttonDealt = ToastParts.Dealt(motion.Elapsed, OFFER_STRIKE + OFFER_BUTTON)
	local lineSlide, lineFade = BurstCard.Slid(burst, 0)
	local lineWidth = derive(function(): number
		return size().X - OfferLayout.WORDS_X - lineRight
	end)

	local stage = create("Frame")({
		Name = "Stage",
		Position = function()
			local x = margin + OfferLayout.WIDEST - size().X
			return UDim2.fromOffset(x, margin + math.round(BurstCard.Dip(burst)))
		end,
		Size = function()
			return UDim2.fromOffset(size().X, size().Y)
		end,
		BackgroundTransparency = 1,
		ZIndex = 3,
		Components.Card({
			Accent = accent,
			Tint = 0.3,
			Wide = true,
			GlowTransparency = function()
				return 0.6 - 0.25 * Motion.Bump(call()) - 0.4 * heat()
			end,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 2,
			BurstCard.Wash(accent, OfferLayout.WASH),
		}),
		-- A layer of its own over the rays and the chips, which would streak the words.
		create("Frame")({
			Name = "Words",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 6,
			create("TextLabel")({
				Name = "Line",
				LINE_LOOK,
				TextYAlignment = Enum.TextYAlignment.Center,
				Position = function()
					return UDim2.fromOffset(OfferLayout.WORDS_X + lineSlide(), OfferLayout.LINE_Y)
				end,
				Size = function()
					return UDim2.fromOffset(lineWidth(), OfferLayout.LINE_HEIGHT)
				end,
				-- Two lines of it, drawn smaller for a long name; past that it is cut short.
				TextSize = derive(function(): number
					return Sentence.Size(props.Line(), lineWidth(), 2, 20, state.Scale())
				end),
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextTransparency = lineFade,
				ZIndex = 4,
				Text = props.Line,
			}),
			ToastParts.Button({
				Name = props.Taken,
				Text = props.Button,
				Center = Vector2.new(OfferLayout.WORDS_X + props.ButtonWidth / 2, OfferLayout.ROW_Y),
				Size = Vector2.new(props.ButtonWidth, OfferLayout.BUTTON_HEIGHT),
				TextSize = OfferLayout.BUTTON_TEXT,
				Dealt = buttonDealt,
				Call = function(): number
					local t = call()
					return if t > 0 and t < 1 then t else 1
				end,
				IsUp = motion.IsUp,
				Press = props.Press,
				HasArrow = true,
				Reach = OfferLayout.REACH,
			}),
			pay(props, burst),
			ToastParts.TimeBar(size, motion.Elapsed),
			-- Held by the card's right end, whatever its width.
			create("Frame")({
				Name = "CloseHolder",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromScale(1, 0),
				Size = UDim2.new(0, OfferLayout.WIDEST, 1, 0),
				BackgroundTransparency = 1,
				ZIndex = 10,
				ToastParts.Close(OfferLayout.WIDEST, buttonDealt, motion.IsUp, props.Close),
			}),
			create("Frame")({
				Name = "Heat",
				Size = UDim2.fromScale(1, 1),
				-- Cooling through its own colour: white alone fading over the dark face went grey.
				BackgroundColor3 = function()
					return accent():Lerp(Palette.White, math.max(heat() ^ 0.7, 1 - motion.TakenFlash()))
				end,
				BorderSizePixel = 0,
				BackgroundTransparency = function()
					return 1 - flash()
				end,
				Visible = function()
					return flash() > 0
				end,
				ZIndex = 12,
				create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			}),
		}),
		BurstCard.Behind(burst),
		BurstCard.Front(burst),
		BurstCard.Picture(burst, props.Content),
		BurstCard.Header({
			Text = function()
				return props.Header
			end,
			Accent = function()
				return props.HeaderAccent
			end,
			IsInk = function()
				return true
			end,
		}, BurstCard.HeaderOf(burst), OfferLayout.HEADER_AT),
	})

	return ToastParts.Screen({
		Name = props.Name,
		State = state,
		Motion = motion,
		At = OfferLayout.CARD,
		CardSize = Vector2.new(OfferLayout.WIDEST, OfferLayout.HEIGHT),
		Margin = margin,
		Card = stage,
	})
end

return table.freeze(ToastParts)
