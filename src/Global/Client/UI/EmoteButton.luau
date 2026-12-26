--!nonstrict
-- The touch screen's hand button, which opens the emote wheel: each place's HUD stands it where it has room, and
-- EmotesController/Wheel hears it. A mouse and a pad hold a key instead: on neither is it drawn.
-- Required by the StarterPlayer path everywhere: each path is a copy of its own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Signal = require(ReplicatedStorage.Packages.Signal)
local vide = require(ReplicatedStorage.Packages.vide)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Switched = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Switched)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)

local create = vide.create
local Palette = Theme.Palette

export type TPlace = {
	-- Its middle, and whether its place shows it now (on touch, with the emotes on, is asked here).
	Position: () -> UDim2,
	IsShown: () -> boolean,
}

local EmoteButton = {}

-- The view button's face and its reach for a finger (HudController/ViewButton): px at 1080.
EmoteButton.SIDE = 74
EmoteButton.HIT = 120
local PICTURE = 52

-- (the button) it was tapped.
EmoteButton.OnPressed = Signal.new() :: Signal.Signal<GuiObject>

-- Its face, `lit` (0 to 1) while the wheel is up, answering `hand` when it is a button's.
function EmoteButton.Face(lit: () -> number, hand: any?): { any }
	local function light(): number
		return math.max(lit(), if hand then hand.Light() else 0)
	end

	return {
		Components.Panel({
			Stroke = Palette.EdgePink,
			LitStroke = Palette.Pink,
			Lit = light,
			Glow = function(): Color3
				return Color3.new():Lerp(Palette.Pink, light())
			end,
			GlowTransparency = function(): number
				return 0.6 - 0.5 * lit() - 0.15 * (if hand then hand.Light() else 0)
			end,
			HasInsetLine = false,
		}, {
			Size = UDim2.fromScale(1, 1),
			if hand then Hand.WashLayer(hand, 3, 3) else nil,
			if hand then Components.Sheen(hand.Glint, 3) else nil,
		}),
		Components.Picture(DataCore.Emotes.ById[EEmotesIds.Wave].Icon, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = Components.PictureBox(PICTURE),
			ZIndex = 5,
		}),
	}
end

local function never(): number
	return 0
end

function EmoteButton.Build(place: TPlace): TextButton
	local hand = Hand.React("Operate")
	local button: TextButton
	button = create("TextButton")({
		Name = "Emotes",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = place.Position,
		Size = UDim2.fromOffset(EmoteButton.HIT, EmoteButton.HIT),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		Visible = vide.derive(function(): boolean
			return Pad.IsTouch() and Switched.IsSystemOn(ESystems.Emotes) and place.IsShown()
		end),
		Activated = function()
			hand.Commit()
			EmoteButton.OnPressed:Fire(button)
		end,
		hand.Events,
		Components.ButtonSounds,
		create("Frame")({
			Name = "Face",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(EmoteButton.SIDE, EmoteButton.SIDE),
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = hand.Scale }),
			EmoteButton.Face(never, hand),
		}),
	}) :: TextButton

	return button
end

return table.freeze(EmoteButton)
