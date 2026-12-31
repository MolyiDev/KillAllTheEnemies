--!nonstrict
-- The buttons under something just got: AWESOME!, and with something to put on EQUIP in green on its left, over the line
-- that says where it is changed (nothing got is put on by itself). A Robux purchase's receipt (ShopController/Receipt)
-- and a reveal that waits for an answer (UI/RevealScreen). Drawing only: its owner says when they are in, when they go
-- and what a press does.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Hand = require(script.Parent.Hand)
local Lettered = require(script.Parent.Lettered)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)

local create = vide.create
local derive = vide.derive
local accelerate = Motion.Accelerate

-- Px of the frame they are parented to.
local SIZE = Vector2.new(340, 84)
local TEXT = 34
local TRACKING = 3
-- Room round one in its fading group, which clips: its glow reaches about 40 px.
local MARGIN = 44
-- One comes in over IN_SECONDS, growing from this share; on the way out it shrinks this much as it fades.
local IN_SECONDS = 0.25
local FROM = 0.6
local LEAVE_SHRINK = 0.1
-- Its glow lifts under the hand, as the lobby's slabs' do.
local GLOW = 0.6
local GLOW_LIGHT = 0.3
local NOTE_TEXT = 26
local NOTE_WIDTH = 1100

export type TPlace = UDim2 | () -> UDim2

-- Both 0 to 1: how far they are in, and how far on their way out.
export type TView = {
	Appear: () -> number,
	Leave: () -> number,
	-- Whether a press is heard now.
	IsLive: () -> boolean,
	ZIndex: number,
}

-- Name is its Instance's, Word its slab's, Kind its gloss, At its middle.
export type TButton = { Name: string, Word: string, Kind: string, At: TPlace, Press: () -> () }

-- Each by its middle. Word is AWESOME!'s own; Note says where what was got is changed, marked by its owner.
export type TChoice = {
	EquipAt: TPlace,
	ContinueAt: TPlace,
	NoteAt: TPlace,
	Word: string,
	Note: string,
	Equip: () -> (),
	Continue: () -> (),
}

local PrizeButtons = {}

PrizeButtons.SIZE = SIZE
-- EQUIP and AWESOME! side by side: from one's middle to the other's.
PrizeButtons.SPREAD = 380

-- TView's Appear at `now`, for buttons that come in at `at`.
function PrizeButtons.AppearAt(now: number, at: number): number
	return Motion.Decelerate(Motion.Progress(now, at, IN_SECONDS))
end

function PrizeButtons.Button(view: TView, spec: TButton): TextButton
	local appear, leave = view.Appear, view.Leave
	local hand = Hand.React("Operate")
	local shown = derive(function(): number
		return appear() * (1 - leave())
	end)

	return Components.Button({
		Name = spec.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = spec.At,
		Size = UDim2.fromOffset(SIZE.X + 2 * MARGIN, SIZE.Y + 2 * MARGIN),
		BackgroundTransparency = 1,
		ZIndex = view.ZIndex,
		Visible = function()
			return shown() > 0
		end,
		Interactable = view.IsLive,
		Activated = function()
			hand.Commit()
			spec.Press()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				local grown = FROM + (1 - FROM) * appear()
				return math.max(grown * hand.Scale() * (1 - LEAVE_SHRINK * accelerate(leave())), 0.01)
			end,
		}),
		Components.FadeGroup(spec.Name, shown, { Size = UDim2.fromScale(1, 1) }, {
			Components.Slab({
				Kind = spec.Kind,
				Brackets = hand.Rise,
				GlowTransparency = function()
					return GLOW - GLOW_LIGHT * hand.Light()
				end,
			}, {
				Name = "Slab",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(SIZE.X, SIZE.Y),
				Hand.WashLayer(hand, 3, 3),
				Components.Sheen(hand.Glint, 3),
				Lettered.Tracked({
					Text = spec.Word,
					Size = TEXT,
					Tracking = TRACKING,
					Color = Components.SlabColor(spec.Kind),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					ZIndex = 4,
				}),
			}),
		}),
	}) :: TextButton
end

-- EQUIP, AWESOME! and the line under them.
function PrizeButtons.Choice(view: TView, spec: TChoice): { Instance }
	return {
		PrizeButtons.Button(view, {
			Name = "Equip",
			Word = "EQUIP",
			Kind = "Go",
			At = spec.EquipAt,
			Press = spec.Equip,
		}),
		PrizeButtons.Button(view, {
			Name = "Continue",
			Word = spec.Word,
			Kind = "Violet",
			At = spec.ContinueAt,
			Press = spec.Continue,
		}),
		-- Lettered, as it stands on the dimmed screen with nothing behind it.
		Lettered.Words({
			Name = "Where",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = spec.NoteAt,
			Size = NOTE_TEXT,
			MaxWidth = NOTE_WIDTH,
			Color = Theme.Palette.Gold,
			Text = spec.Note,
			TextTransparency = function(): number
				return 1 - view.Appear() * (1 - view.Leave())
			end,
			ZIndex = view.ZIndex,
		}),
	}
end

return PrizeButtons
