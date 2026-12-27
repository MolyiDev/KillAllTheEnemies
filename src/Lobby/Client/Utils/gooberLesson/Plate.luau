--!nonstrict
-- The way out of a lesson of GOOBER's: a dark plate with one word (SKIP TUTORIAL, KEEP IT ON, GOT IT), with the pad's key that
-- presses it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)

local create = vide.create
local CENTRE = Vector2.new(0.5, 0.5)
local ZINDEX = 60
-- One beside him, unless said.
local SIZE = Vector2.new(260, 60)
local TEXT_SIZE = 26
-- Room either side of the word.
local WORD_INSET = 10
-- What a covering plate's brackets hang past it, kept in its curtain.
local HANG = 12

local Plate = {}

-- What the one that skips a lesson for good says, which asks first (LessonSkipController): the same in every lesson.
Plate.SKIP = "SKIP TUTORIAL"

-- `At` its middle and `Shown`, 0 to 1, are sources: pressed only once it is all there. `IsCover`: it stands over a button
-- of the screen's, so it opens from its middle like a curtain, and one word or the other shows, never both.
function Plate.Build(
	spec: {
		Name: string,
		Word: string,
		At: () -> Vector2,
		Size: Vector2?,
		TextSize: number?,
		-- Lavender unless said.
		Color: Color3?,
		Shown: () -> number,
		IsCover: boolean?,
		-- B unless said.
		PadKey: Enum.KeyCode?,
		Press: () -> (),
	}
): TextButton
	local hand = Hand.React("Operate")
	local size = spec.Size or SIZE
	local face = Components.DarkPlate({ Brackets = hand.Rise }, {
		AnchorPoint = CENTRE,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		Hand.WashLayer(hand, 3, 3),
		Lettered.Words({
			AnchorPoint = CENTRE,
			Position = UDim2.fromScale(0.5, 0.5),
			Text = spec.Word,
			Size = spec.TextSize or TEXT_SIZE,
			MaxWidth = size.X - 2 * WORD_INSET,
			Color = spec.Color or Theme.Palette.Lavender,
			ZIndex = 4,
		}),
	})
	if spec.IsCover then
		face = create("Frame")({
			Name = "Curtain",
			AnchorPoint = CENTRE,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				return UDim2.fromOffset(math.round((size.X + 2 * HANG) * spec.Shown()), size.Y + 2 * HANG)
			end,
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			face,
		})
	end

	return Components.Button({
		Name = spec.Name,
		AnchorPoint = CENTRE,
		Position = function()
			local at = spec.At()
			return UDim2.fromOffset(at.X, at.Y)
		end,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = ZINDEX,
		Visible = vide.derive(function(): boolean
			return spec.Shown() > 0
		end),
		Activated = function()
			if vide.untrack(spec.Shown) < 1 then return end
			hand.Commit()
			spec.Press()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return (if spec.IsCover then 1 else spec.Shown()) * hand.Scale()
			end,
		}),
		face,
		Components.PadGlyph(function(): Enum.KeyCode?
			return if Pad.IsActive() and spec.Shown() >= 1 then spec.PadKey or Enum.KeyCode.ButtonB else nil
		end, 36, { AnchorPoint = CENTRE, Position = UDim2.fromScale(1, 0), ZIndex = 8 }),
	}) :: TextButton
end

return Plate
