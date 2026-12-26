--!nonstrict
-- WELCOME BACK on the 1920 x 1080 page: GOOBER, what he says, the streak he kept (or, for somebody with none to keep,
-- the gift bigger and what comes next in its place), the gift, and the one button, THANKS, GOOBER!, which takes it and
-- shuts the screen. A press anywhere while it is still coming in lands it all at once (ComebackController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local GooberFace = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GooberFace)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Goober = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.Goober)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local ComebackGoober = require(script.Parent.Goober)
local Gift = require(script.Parent.Gift)
local Goal = require(script.Parent.Goal)
local Pieces = require(script.Parent.Pieces)
local Streak = require(script.Parent.Streak)
local Timing = require(script.Parent.Timing)
local burstPieces = require(script.Parent.Parent.Parent.Utils.burstPieces)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local Open = Timing.Open
local Taken = Timing.Taken
local CENTRE = Vector2.new(0.5, 0.5)
local MIDDLE = UDim2.fromScale(0.5, 0.5)

local Layout = table.freeze({
	PAGE = Vector2.new(1920, 1080),
	-- The right column's middle; the title over it, as his signs float over his head's right corner, on the left.
	RIGHT_X = 1225,
	TITLE_Y = 156,
	TITLE_TEXT = 88,
	TITLE_REACH = 420,
	BUBBLE_Y = 309,
	HEAD = Vector2.new(415, 426),
	NAME_DROP = 198,
	NAME_TEXT = 34,
	STREAK_Y = 536,
	GIFT_Y = 799,
	CARD = Vector2.new(324, 236),
	PICTURE = 104,
	GOAL_X = 415,
	GOAL = Vector2.new(490, 236),
	-- With no streak: his head lower, the gift taller, what comes next across the column under it.
	BARE_HEAD = Vector2.new(415, 540),
	BARE_GIFT_Y = 562,
	BARE_CARD = Vector2.new(324, 280),
	BARE_PICTURE = 136,
	BARE_GOAL_Y = 826,
	BARE_GOAL = Vector2.new(1050, 160),
	BUTTON = Vector2.new(960, 992),
	BUTTON_SIZE = Vector2.new(560, 96),
	BUTTON_TEXT = 50,
	DIM = 0.6,
	RAYS = 860,
	LIFT = 14,
	-- Where a prize goes when the lobby has no place for it on show: the Gems counter's.
	PILL = Vector2.new(960, 50),
})
-- The light crosses the button this often while it waits, as today's daily card.
local CALL_EVERY = 2.6
local CALL_SECONDS = 0.65

export type TScreen = {
	Pieces: { any },
	-- The Gems' picture, for them to fly out of.
	Gems: () -> GuiObject?,
	Step: (now: number) -> (),
}

local Screen = {}

local function thanks(state: Types.TState, open: () -> number, taken: () -> number, press: () -> ()): TextButton
	local hand = Hand.React("Operate")
	local call = derive(function(): number
		if state.PressedAt() < math.huge then return 0 end
		-- Off the clock itself: the opening's stops once it has settled.
		local since = state.Now() - state.OpenedAt() - Open.BUTTON - 0.25
		if since < 0 then return 0 end
		return math.min((since % CALL_EVERY) / CALL_SECONDS, 1)
	end)
	local gone = derive(function(): number
		return Motion.Accelerate(Progress(taken(), 0.2, 0.18))
	end)
	local dip = derive(function(): number
		return Motion.Bump(Progress(state.Now(), state.PressedAt(), 0.2))
	end)

	return Components.Button({
		Name = "Thanks",
		AnchorPoint = CENTRE,
		Position = UDim2.fromOffset(Layout.BUTTON.X, Layout.BUTTON.Y),
		Size = UDim2.fromOffset(Layout.BUTTON_SIZE.X, Layout.BUTTON_SIZE.Y),
		BackgroundTransparency = 1,
		ZIndex = 8,
		Visible = derive(function(): boolean
			return open() > Open.BUTTON and gone() < 1
		end),
		Activated = function()
			hand.Commit()
			press()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				local grown = Timing.Pop(open(), Open.BUTTON, 0.32)
				return math.max(0.01, grown * (1 - gone()) * hand.Scale() * (1 - 0.1 * dip()))
			end,
		}),
		Components.Slab({
			Kind = "Go",
			Brackets = hand.Rise,
			GlowTransparency = function()
				return 0.45 - 0.2 * Motion.Bump(call())
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(Hand.Sheen(hand, call), 3, Layout.BUTTON_SIZE.X / Layout.BUTTON_SIZE.Y),
			Lettered.Words({
				Text = "THANKS, GOOBER!",
				Size = Layout.BUTTON_TEXT,
				Color = Components.SlabColor("Go"),
				MaxWidth = Layout.BUTTON_SIZE.X - 40,
				AnchorPoint = CENTRE,
				Position = MIDDLE,
				ZIndex = 4,
			}),
		}),
	}) :: TextButton
end

-- `view` is what it opens with: built again for each opening. `face`: a story's own sheets for his face.
function Screen.Build(
	state: Types.TState,
	view: Types.TView,
	actions: Types.TActions,
	face: GooberFace.TOptions?
): TScreen
	local hasStreak = view.Slipped > 0
	-- Both stand still while the screen waits for its press: the one held at its end, the other before its start.
	local open = derive(function(): number
		return math.min(state.Now() - state.OpenedAt(), Open.SETTLED)
	end)
	local taken = derive(function(): number
		return state.Now() - state.TakenAt()
	end)
	local left = derive(function(): number
		return Progress(taken(), Taken.LEAVE, Taken.LEAVE_SECONDS)
	end)
	-- The page jolted down as the flame lands and as a press lands it all.
	local jolt = derive(function(): number
		local hurried = 12 * Motion.Bump(Progress(state.Now(), state.HurriedAt(), 0.18))
		if not hasStreak then return hurried end
		return hurried + 10 * Motion.Bump(Progress(open(), Timing.LANDS, 0.14))
	end)
	local headAt = if hasStreak then Layout.HEAD else Layout.BARE_HEAD
	local gemsPicture: GuiObject? = nil

	local goober = ComebackGoober.Build({
		Open = open,
		Taken = taken,
		Now = state.Now,
		HasStreak = hasStreak,
		Prizes = #view.Prizes,
		At = headAt,
		BubbleAt = Vector2.new(Layout.RIGHT_X, Layout.BUBBLE_Y),
		Face = face,
	})
	local gift, leaving = Gift.Build({
		Prizes = view.Prizes,
		Open = open,
		Taken = taken,
		Center = Vector2.new(Layout.RIGHT_X, if hasStreak then Layout.GIFT_Y else Layout.BARE_GIFT_Y),
		Size = if hasStreak then Layout.CARD else Layout.BARE_CARD,
		Picture = if hasStreak then Layout.PICTURE else Layout.BARE_PICTURE,
		From = headAt + Vector2.new(0, 60),
		KeptAt = function(kind: string): Vector2
			return actions.KeptAt(kind) or Layout.PILL
		end,
		MarkGems = function(picture: GuiObject)
			gemsPicture = picture
		end,
	})

	local rays, motes = Showcase.Build({
		Look = "Rays",
		Diameter = Layout.RAYS,
		Floor = 0,
		FloorSize = nil,
		Accent = function(): Color3
			return Goober.COLOR
		end,
		Shown = function(): number
			return 0.8 * Motion.Out(Progress(open(), Open.POWER + 0.3, 0.4))
		end,
		CheeredAt = function(): number
			local at = state.TakenAt()
			return if at < math.huge then at else -math.huge
		end,
		-- Not once it is shut with the gift still owed, when it never leaves (`left` stays 0) and would idle on unseen.
		IsActive = derive(function(): boolean
			return left() < 1 and (state.IsOpen() or state.TakenAt() < math.huge)
		end),
	}, { Position = UDim2.fromOffset(headAt.X, headAt.Y), ZIndex = 1 }, {
		Position = UDim2.fromOffset(headAt.X, headAt.Y),
		ZIndex = 2,
	})

	local body = {
		rays,
		motes,
		Pieces.Title({
			Text = "WELCOME BACK!",
			Center = Vector2.new(Layout.RIGHT_X, Layout.TITLE_Y),
			Size = Layout.TITLE_TEXT,
			Since = open,
			At = Open.TITLE,
			Color = Palette.Gold,
			Reach = Layout.TITLE_REACH,
			ZIndex = 8,
		}),
		burstPieces.Burst({
			Since = open,
			At = Open.HEAD + Open.HEAD_FALL,
			Center = headAt,
			Size = 420,
			Color = Goober.COLOR,
			Chips = 18,
			Glow = 0.4,
			ZIndex = 3,
		}),
		Lettered.Words({
			Name = "Name",
			AnchorPoint = CENTRE,
			Position = UDim2.fromOffset(headAt.X, headAt.Y + Layout.NAME_DROP),
			Text = Goober.NAME,
			IsVerbatim = true,
			Size = Layout.NAME_TEXT,
			Color = Goober.COLOR,
			TextTransparency = function()
				return 1 - Progress(open(), Open.BUBBLE, 0.2)
			end,
			ZIndex = 6,
		}),
		goober.Bubble,
		-- What comes in after him, each on a turn of its own: all of it in the frame it opened held a phone 0.4 s.
		if hasStreak
			then Kept.Part(function()
				return Streak.Build(open, view.Slipped, view.Day, Vector2.new(Layout.RIGHT_X, Layout.STREAK_Y))
			end)
			else nil,
		Kept.Part(function()
			return Goal.Build(
				view,
				open,
				taken,
				if hasStreak
					then Vector2.new(Layout.GOAL_X, Layout.GIFT_Y)
					else Vector2.new(Layout.RIGHT_X, Layout.BARE_GOAL_Y),
				if hasStreak then Layout.GOAL else Layout.BARE_GOAL,
				hasStreak
			)
		end),
		gift,
		Kept.Part(function()
			return thanks(state, open, taken, actions.Press)
		end),
		-- A press anywhere while it comes in.
		create("TextButton")({
			Name = "Catcher",
			AnchorPoint = CENTRE,
			Position = MIDDLE,
			Size = function()
				return UDim2.fromOffset(state.Screen().X, state.Screen().Y)
			end,
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			Visible = derive(function(): boolean
				return open() < Open.BUTTON
			end),
			ZIndex = 20,
			Activated = actions.Press,
		}),
	}

	return {
		Pieces = {
			-- Holds the lobby's buttons under it while it is up.
			create("TextButton")({
				Name = "Dim",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Color3.fromRGB(6, 3, 16),
				BorderSizePixel = 0,
				Text = "",
				AutoButtonColor = false,
				Selectable = false,
				Visible = derive(function(): boolean
					return left() < 1
				end),
				BackgroundTransparency = function()
					return 1 - Layout.DIM * Motion.Out(Progress(open(), 0, Open.DIM)) * (1 - left())
				end,
			}),
			create("Frame")({
				Name = "Page",
				AnchorPoint = CENTRE,
				Position = function()
					return UDim2.new(0.5, 0, 0.5, math.round(jolt() * state.Scale()))
				end,
				Size = UDim2.fromOffset(Layout.PAGE.X, Layout.PAGE.Y),
				BackgroundTransparency = 1,
				ZIndex = 2,
				create("UIScale")({ Scale = state.Scale }),
				Components.FadeGroup("Body", function(): number
					return 1 - left()
				end, {
					Position = function()
						return UDim2.fromOffset(0, math.round(-Layout.LIFT * Motion.Accelerate(left())))
					end,
					Size = UDim2.fromScale(1, 1),
				}, body),
				goober.Head,
				leaving,
			}),
		},
		Gems = function(): GuiObject?
			return gemsPicture
		end,
		Step = goober.Step,
	}
end

return table.freeze(Screen)
