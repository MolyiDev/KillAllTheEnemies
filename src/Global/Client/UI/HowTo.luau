--!nonstrict
-- HOW TO ..., what the ? beside a screen's tabs opens: what the screen is for in a few pictures, each dealt in a beat after
-- the one before and playing its own step once, and GOT IT. One look for every screen that has one; the pictures are the
-- screen's own. Drawing only, laid out on 1920 x 1080: whoever opens it says when it is up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Hand = require(script.Parent.Hand)
local Lettered = require(script.Parent.Lettered)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local CENTRE = Vector2.new(0.5, 0.5)

local Layout = table.freeze({
	MIDDLE = Vector2.new(960, 520),
	PANEL = Vector2.new(1320, 668),
	TITLE_Y = 52,
	TITLE_TEXT = 50,
	CARD = Vector2.new(390, 420),
	CARD_GAP = 28,
	CARD_Y = 314,
	NUMBER_AT = Vector2.new(34, 36),
	NUMBER_TEXT = 44,
	WORD_Y = 314,
	WORD_TEXT = 32,
	LINE_Y = 340,
	LINE_SIZE = Vector2.new(354, 60),
	LINE_TEXT = 23,
	DONE_Y = -62,
	DONE = Vector2.new(340, 72),
	DONE_TEXT = 34,
	-- As tall as a tab beside it (TabBar), its brackets the tabs' distance off the last one's.
	BUTTON = Vector2.new(58, 56),
	BUTTON_TEXT = 34,
	READ = Color3.fromRGB(236, 232, 250),
})
local Timing = table.freeze({
	OPEN = 0.26,
	CLOSE = 0.16,
	-- The first card lands this long after the opening, each after it STEP later; its picture plays ACT after its card.
	FIRST = 0.18,
	STEP = 0.44,
	DEAL = 0.32,
	ACT = 0.3,
})

local HowTo = {}

HowTo.BUTTON = Layout.BUTTON
-- Where a card's picture stands on it.
HowTo.PICTURE_AT = Vector2.new(Layout.CARD.X / 2, 168)
-- How long the clock is needed: from the opening until every picture has played, and out again.
HowTo.OPEN_SECONDS = Timing.FIRST + 2 * Timing.STEP + Timing.ACT + 1.6
HowTo.CLOSE_SECONDS = Timing.CLOSE

-- When card `index`'s picture plays, from the opening.
function HowTo.ActAt(index: number): number
	return Timing.FIRST + Timing.STEP * (index - 1) + Timing.ACT
end

export type TStep = {
	Accent: Color3,
	-- Both marked by its owner (Translate.Mark).
	Word: string,
	Line: string,
	-- What its picture is made of, laid on the card about PICTURE_AT.
	Picture: any,
}

-- The ? itself: a tab's own plate. `at` is its middle, `grown` 0 to 1; `name`, its own on a screen with another ? ("Help").
function HowTo.Button(onPress: () -> (), grown: () -> number, at: () -> Vector2, name: string?): TextButton
	local hand = Hand.React("Operate")
	-- Once a tick for both that read it, and only as it changes.
	local size = derive(grown)
	return Components.Button({
		Name = name or "Help",
		AnchorPoint = CENTRE,
		Position = function()
			local middle = at()
			return UDim2.fromOffset(math.round(middle.X), math.round(middle.Y))
		end,
		Size = UDim2.fromOffset(Layout.BUTTON.X, Layout.BUTTON.Y),
		BackgroundTransparency = 1,
		Visible = derive(function(): boolean
			return size() > 0
		end),
		ZIndex = 5,
		Activated = function()
			hand.Commit()
			onPress()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return size() * hand.Scale()
			end,
		}),
		Components.DarkPlate({ Brackets = hand.Rise }, {
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Lettered.Words({
				AnchorPoint = CENTRE,
				Position = UDim2.fromScale(0.5, 0.5),
				Text = "?",
				IsVerbatim = true,
				Size = Layout.BUTTON_TEXT,
				Color = Palette.Green,
				ZIndex = 4,
			}),
		}),
	}) :: TextButton
end

local function card(step: TStep, index: number, count: number, since: () -> number): Frame
	local x = (index - (count + 1) / 2) * (Layout.CARD.X + Layout.CARD_GAP)
	local dealt = derive(function(): number
		return Progress(since(), Timing.FIRST + Timing.STEP * (index - 1), Timing.DEAL)
	end)
	return create("Frame")({
		Name = `Step{index}`,
		AnchorPoint = CENTRE,
		Position = function()
			return UDim2.new(0.5, x, 0, math.round(Layout.CARD_Y + 40 * (1 - Motion.Decelerate(dealt()))))
		end,
		Size = UDim2.fromOffset(Layout.CARD.X, Layout.CARD.Y),
		BackgroundTransparency = 1,
		Visible = function()
			return dealt() > 0
		end,
		ZIndex = 4,
		create("UIScale")({
			Scale = function()
				return 0.6 + 0.4 * Motion.OutBack(dealt())
			end,
		}),
		Components.Card({ Accent = step.Accent, Tint = 0.24, Tall = true, Brackets = true, GlowTransparency = 0.72 }, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			create("Frame")({
				Name = "Picture",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 3,
				step.Picture,
			}),
		}),
		Lettered.Words({
			AnchorPoint = CENTRE,
			Position = UDim2.fromOffset(Layout.NUMBER_AT.X, Layout.NUMBER_AT.Y),
			Text = tostring(index),
			IsVerbatim = true,
			Size = Layout.NUMBER_TEXT,
			Color = step.Accent,
			ZIndex = 9,
		}),
		Lettered.Words({
			AnchorPoint = CENTRE,
			Position = UDim2.fromOffset(Layout.CARD.X / 2, Layout.WORD_Y),
			Text = step.Word,
			Size = Layout.WORD_TEXT,
			MaxWidth = Layout.LINE_SIZE.X,
			Color = step.Accent,
			ZIndex = 9,
		}),
		create("TextLabel")({
			Name = "Line",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(Layout.CARD.X / 2, Layout.LINE_Y),
			Size = UDim2.fromOffset(Layout.LINE_SIZE.X, Layout.LINE_SIZE.Y),
			BackgroundTransparency = 1,
			FontFace = Theme.Font.DisplayBold,
			TextSize = Layout.LINE_TEXT,
			TextWrapped = true,
			TextColor3 = Layout.READ,
			Text = step.Line,
			ZIndex = 9,
		}),
	})
end

-- The card, `title` over `steps`. `isOpen` and the UI clock stamp `changedAt` say when it came up or went; GOT IT, and a
-- press outside it, ask to be shut (`close`).
function HowTo.Build(spec: {
	Title: string,
	Steps: { TStep },
	Now: () -> number,
	IsOpen: () -> boolean,
	ChangedAt: () -> number,
	Close: () -> (),
}): Frame
	local since = HowTo.Since(spec.Now, spec.IsOpen, spec.ChangedAt)
	local shown = derive(function(): number
		if spec.IsOpen() then return Progress(spec.Now(), spec.ChangedAt(), Timing.OPEN) end
		return 1 - Progress(spec.Now(), spec.ChangedAt(), Timing.CLOSE)
	end)
	local hand = Hand.React("Operate")
	local cards = table.create(#spec.Steps)
	for index, step in spec.Steps do
		cards[index] = card(step, index, #spec.Steps, since)
	end

	return create("Frame")({
		Name = "HowTo",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 40,
		Visible = derive(function(): boolean
			return shown() > 0
		end),
		create("TextButton")({
			Name = "Dim",
			AnchorPoint = CENTRE,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(4, 4),
			BackgroundColor3 = Color3.fromRGB(8, 5, 20),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Selectable = false,
			Text = "",
			BackgroundTransparency = function()
				return 1 - 0.72 * shown()
			end,
			Activated = spec.Close,
		}),
		create("Frame")({
			Name = "Window",
			AnchorPoint = CENTRE,
			Position = UDim2.fromOffset(Layout.MIDDLE.X, Layout.MIDDLE.Y),
			Size = UDim2.fromOffset(Layout.PANEL.X, Layout.PANEL.Y),
			BackgroundTransparency = 1,
			-- A press on the card itself is not one outside it.
			Active = true,
			ZIndex = 2,
			create("UIScale")({
				Scale = function()
					local t = shown()
					if spec.IsOpen() then return 0.82 + 0.18 * Motion.OutBack(t) end
					return math.max(0.01, Motion.Out(t))
				end,
			}),
			Components.Panel(
				{ Brackets = true, Tall = true },
				{ Name = "Panel", Size = UDim2.fromScale(1, 1), ZIndex = 1 }
			),
			Lettered.Words({
				AnchorPoint = CENTRE,
				Position = UDim2.new(0.5, 0, 0, Layout.TITLE_Y),
				Text = spec.Title,
				Size = Layout.TITLE_TEXT,
				MaxWidth = Layout.PANEL.X - 120,
				Color = Palette.Gold,
				ZIndex = 5,
			}),
			cards,
			Components.Button({
				Name = "GotIt",
				AnchorPoint = CENTRE,
				Position = UDim2.new(0.5, 0, 1, Layout.DONE_Y),
				Size = UDim2.fromOffset(Layout.DONE.X, Layout.DONE.Y),
				BackgroundTransparency = 1,
				ZIndex = 5,
				Activated = function()
					hand.Commit()
					spec.Close()
				end,
				hand.Events,
				create("UIScale")({ Scale = hand.Scale }),
				Components.Slab({ Kind = "Go", Brackets = hand.Rise, GlowTransparency = 0.5 }, {
					Size = UDim2.fromScale(1, 1),
					Hand.WashLayer(hand, 3, 3),
					Lettered.Words({
						AnchorPoint = CENTRE,
						Position = UDim2.fromScale(0.5, 0.5),
						Text = "GOT IT",
						Size = Layout.DONE_TEXT,
						MaxWidth = Layout.DONE.X - 40,
						Color = Components.SlabColor("Go"),
						ZIndex = 4,
					}),
				}),
			}),
		}),
	})
end

-- Seconds since it opened, for its pictures: past everything while it is on its way out, so nothing plays backwards.
function HowTo.Since(now: () -> number, isOpen: () -> boolean, changedAt: () -> number): () -> number
	return derive(function(): number
		return if isOpen() then now() - changedAt() else math.huge
	end)
end

return HowTo
