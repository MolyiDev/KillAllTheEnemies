-- SKIP THE TUTORIAL? (LessonSkipController): the shared dialog, KEEP GOING its answer and the way out held on its left, so
-- nobody leaves a lesson for good by a stray press. Plain: the controller hands its sources; a story hands stand-ins.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Dialog = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Dialog)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local HoldButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HoldButton)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

local create = vide.create
local Palette = Theme.Palette

export type TView = {
	IsOpen: () -> boolean,
	ToggledAt: () -> number,
	Now: () -> number,
	-- What is skipped shows as this (an EIcons name), and what skipping it means.
	Picture: () -> string,
	Body: () -> string,
	Hold: HoldButton.TClock,
	OnBack: () -> (),
}

local Layout = table.freeze({
	TILE = 124,
	TILE_SHARE = 0.86,
	WORDS = 24,
	TRACKING = 1,
	KEEP_SIZE = Vector2.new(270, 74),
	-- Under two or three lines of words, about what stands over the title.
	BUTTONS_GAP = 32,
})

local Question = {}

-- The pad's key that is held: A is KEEP GOING's.
Question.HOLD_KEY = Enum.KeyCode.ButtonX

local function skipButton(view: TView, props: { [any]: any }): TextButton
	local hand = Hand.React("Operate")
	local words = HoldButton.Words({
		Text = Translate.Mark("HOLD {key} TO SKIP"),
		Plain = Translate.Mark("HOLD TO SKIP"),
		Key = nil,
		PadKey = Question.HOLD_KEY,
		Size = Layout.WORDS,
		Tracking = Layout.TRACKING,
		Color = Palette.Lavender,
		ZIndex = 5,
	})
	return Components.Button({
		Name = "Skip",
		-- A pad holds its key, from anywhere.
		Selectable = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		HoldButton.Pointer(view.Hold),
		hand.Events,
		create("UIScale")({ Scale = hand.Scale }),
		Components.DarkPlate({ Brackets = hand.Rise }, {
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			HoldButton.Face(view.Hold, view.Now, Palette.Lavender, 4),
			words,
		}),
		HoldButton.Ring(view.Hold, view.Now, Palette.Lavender),
		props,
	}) :: TextButton
end

function Question.Build(view: TView): Frame
	return Dialog.Build({
		Name = "SkipTutorial",
		IsOpen = view.IsOpen,
		ToggledAt = view.ToggledAt,
		Now = view.Now,
		Tile = {
			Picture = view.Picture,
			Accent = Palette.Gold,
			Edge = Palette.Gold,
			Size = Layout.TILE,
			Share = Layout.TILE_SHARE,
		},
		Title = "SKIP THE TUTORIAL?",
		Body = view.Body,
		ButtonsGap = Layout.BUTTONS_GAP,
		Back = function(props)
			return skipButton(view, props)
		end,
		OnBack = view.OnBack,
		Answer = function(props)
			return Dialog.Slab(nil, "KEEP GOING", "Go", view.OnBack, view.IsOpen, view.Now, {
				Size = UDim2.fromOffset(Layout.KEEP_SIZE.X, Layout.KEEP_SIZE.Y),
				props,
			})
		end,
	})
end

return Question
