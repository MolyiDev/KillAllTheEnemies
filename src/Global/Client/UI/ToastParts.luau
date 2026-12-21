--!nonstrict
-- The lobby's toasts on the right (the surprise gift's, a title won's, a free trial's: one up at a time), built from one
-- set of parts so they move and read as one: how a toast slides in, lands, is taken and leaves, its X, the time
-- draining along its foot, its green button, its flash and ring, and the screen that holds it off the right edge.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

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
	-- The X inside the card's top right corner, the squad screen's at the toast's size: its middle in from the card's
	-- right edge and down from its top, each bar's length and weight.
	CLOSE_IN = 24,
	CLOSE_SIZE = 28,
	CLOSE_BAR = Vector2.new(11, 2),
	PAD_KEY = 20,
	-- The arrow after a button's word, and the room it leans on into under the hand.
	ARROW = 14,
	ARROW_LEAN = 5,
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
-- out past its place it stands, how much it has swelled leaving by its button, its landing's flash and ring (each 0 to
-- 1, 1 at rest) and its button's flash as it is taken.
export type TMotion = {
	Elapsed: () -> number,
	IsUp: () -> boolean,
	Shown: () -> number,
	Away: () -> number,
	Swell: () -> number,
	Landed: () -> number,
	Ringed: () -> number,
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
}

export type TScreen = {
	Name: string,
	State: TState,
	Motion: TMotion,
	-- The card's right edge in from the screen's (unless the lobby says where cards on the right end) and its top, its
	-- size, and the room round it in its holder for its glow, brackets and ring (the card is placed that far in).
	At: Vector2,
	CardSize: Vector2,
	Margin: number,
	-- The ring's colour, a colour or a source.
	Accent: any,
	Card: Instance,
}

local ToastParts = {}

ToastParts.Timing = table.freeze({
	-- In: from TRAVEL px out to the right, decelerating, then one flash and one ring as it lands; its pieces dealt onto
	-- it over DEAL, growing from FROM or sliding SLIDE px.
	IN = 0.42,
	TRAVEL = 140,
	LAND = 0.3,
	FLASH = 0.2,
	FLASH_PEAK = 0.6,
	RING = 0.5,
	RING_GROW = 26,
	DEAL = 0.32,
	FROM = 0.6,
	SLIDE = 18,
	-- Out: its button swells it as it fades; the X, its time running out and standing aside slide it back out.
	TAKEN = 0.3,
	TAKEN_SWELL = 0.08,
	OUT = 0.24,
	-- It is up this long, then goes by itself: an offer that is not always there is one to take while it is. Its bar
	-- warms from gold to pink over the last HURRY seconds.
	LAPSE = 8,
	HURRY = 3,
})
local Timing = ToastParts.Timing

ToastParts.LEAVE_SECONDS = math.max(Timing.OUT, Timing.TAKEN, Timing.FLASH)
-- Its header stamp lands with the card, its flash and ring.
ToastParts.TAG_DELAY = Timing.LAND - Stamp.LANDS_AFTER
-- The pad's button for a toast's own button while it is up: one the lobby's HUD leaves free, and only one is up.
ToastParts.PAD_KEY = Enum.KeyCode.ButtonL2

-- The highest a toast whose card's top is `cardY` reaches on the 1080 page (its ring as it lands, its header stamp at
-- `tagY` over its top), for what shares the right of the screen with it.
function ToastParts.TopOf(cardY: number, tagY: number): number
	return cardY - math.max(Timing.RING_GROW, Stamp.Timing.FROM * Stamp.HeaderLook.HEIGHT / 2 - tagY)
end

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
		-- 1 (no flash) until it lands: Progress reads 0 before its start, which would flash the whole slide in.
		Landed = derive(function(): number
			local t = elapsed()
			return if t < Timing.LAND then 1 else Progress(t, Timing.LAND, Timing.FLASH)
		end),
		Ringed = derive(function(): number
			return Progress(elapsed(), Timing.LAND, Timing.RING)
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
	local color = Components.SlabColor("Go")
	local dealt = props.Dealt
	local call = props.Call

	return Components.Button({
		Name = props.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(props.Center.X, props.Center.Y),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Interactable = props.IsUp,
		Activated = function()
			hand.Commit()
			props.Press()
		end,
		hand.Events,
		Components.PadGlyph(ToastParts.PAD_KEY, Layout.PAD_KEY, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(1, 0),
			ZIndex = 8,
		}),
		create("UIScale")({
			Scale = function()
				return (Timing.FROM + (1 - Timing.FROM) * dealt()) * hand.Scale()
			end,
		}),
		Components.Slab({
			Kind = "Go",
			GlowTransparency = function()
				return 0.6 - 0.3 * math.max(hand.Light(), Motion.Bump(call()))
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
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
	local size = Layout.CLOSE_SIZE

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
		Position = UDim2.fromOffset(cardWidth - Layout.CLOSE_IN, Layout.CLOSE_IN),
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
			Size = UDim2.fromScale(1, 1),
			ZIndex = 10,
			bar(45),
			bar(-45),
		}),
	}) :: TextButton
end

-- Where the X's left edge stands in a card `cardWidth` wide, for words that end before it.
function ToastParts.CloseLeft(cardWidth: number): number
	return cardWidth - Layout.CLOSE_IN - Layout.CLOSE_SIZE / 2
end

-- Its time left, draining along the foot of a card `cardSize`: the party invite card's bar, gold warming to pink at
-- the end.
function ToastParts.TimeBar(cardSize: Vector2, elapsed: () -> number): Frame
	local inset = Layout.BAR_INSET
	local size = Vector2.new(cardSize.X - 2 * inset, Layout.BAR_HEIGHT)
	local left = derive(function(): number
		return math.clamp(1 - elapsed() / Timing.LAPSE, 0, 1)
	end)

	return create("Frame")({
		Name = "Track",
		Position = UDim2.fromOffset(inset, cardSize.Y - inset - size.Y),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = BAR_TRACK,
		BorderSizePixel = 0,
		ZIndex = 4,
		create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		create("Frame")({
			Name = "Fill",
			Size = function()
				return UDim2.fromOffset(math.round(size.X * left()), size.Y)
			end,
			BackgroundColor3 = function()
				local hurry = Timing.HURRY / Timing.LAPSE
				return Palette.Pink:Lerp(Palette.Gold, math.min(left() / hurry, 1))
			end,
			BorderSizePixel = 0,
			ZIndex = 5,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		}),
	})
end

-- Landing, and its button going through: one white flash over the whole card.
function ToastParts.Flash(motion: TMotion): Frame
	return create("Frame")({
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Palette.White,
		BorderSizePixel = 0,
		Visible = function()
			return motion.Landed() < 1 or motion.TakenFlash() < 1
		end,
		BackgroundTransparency = function()
			local t = math.min(motion.Landed(), motion.TakenFlash())
			return 1 - Timing.FLASH_PEAK * (1 - t) * (1 - t)
		end,
		ZIndex = 9,
		create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
	})
end

-- One ring as it lands, growing off the card by pixels at one weight.
local function ring(motion: TMotion, cardSize: Vector2, accent: any): Frame
	local ringed = motion.Ringed

	return create("Frame")({
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = function()
			local grow = math.round(Timing.RING_GROW * Motion.Decelerate(ringed()))
			return UDim2.fromOffset(cardSize.X + 2 * grow, cardSize.Y + 2 * grow)
		end,
		BackgroundTransparency = 1,
		Visible = function()
			return ringed() > 0 and ringed() < 1
		end,
		ZIndex = 2,
		create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
		create("UIStroke")({ Color = accent, Thickness = 2, Transparency = ringed }),
	})
end

-- The toast's ScreenGui: his 1920 x 1080 held to the screen's right edge, so on a wide screen the card keeps its place
-- off that edge, as the HUD's rail keeps its own off the left, and the card sliding in on it with its ring.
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
		DisplayOrder = 4,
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
				Components.FadeGroup("Content", motion.Shown, { Size = UDim2.fromScale(1, 1) }, {
					props.Card,
					ring(motion, cardSize, props.Accent),
				}),
			}),
		}),
	})
end

return table.freeze(ToastParts)
