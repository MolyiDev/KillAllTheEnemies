--!nonstrict
-- The one way out of every lobby screen, in one place on all of them (UI.md, "One way out, in one place"): his pink
-- EXIT, its word lettered as the billboards' are. Apart from Components, which Lettered requires.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)

local create = vide.create

local ExitButton = {}

-- His pink EXIT on his 1920 x 1080: its middle, size and word, and how far above its place it starts. Grown from his
-- 302 x 72 and 32: on a phone his word drew 12 pt, a third of Survive a Million Monkeys' EXIT on the same screen. Its
-- top stays 23 px under the screens' panels (their bottoms at 940) for its brackets under the hand.
local EXIT = table.freeze({
	MIDDLE = Vector2.new(960, 1005),
	SIZE = Vector2.new(380, 84),
	TEXT = 46,
	TRACKING = 2,
	RISE = 24,
})

local NO_PROPS = table.freeze({})

-- For a parent laid out on his 1920 x 1080. `gone` is how far it still has to come, 1 to 0: it drops in from above
-- its place as it grows, as every screen's pieces do (ScreenMotion), and shrinks away lifting. It grows rather than
-- fading under a group: it moves under the hand, and a group redraws its whole canvas for every frame of that.
function ExitButton.Build(gone: () -> number, onPress: () -> (), props: { [any]: any }?): TextButton
	local hand = Hand.React("Operate")

	return Components.Button({
		Name = "Exit",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(EXIT.MIDDLE.X, EXIT.MIDDLE.Y - math.round(EXIT.RISE * gone()))
		end,
		Size = UDim2.fromOffset(EXIT.SIZE.X, EXIT.SIZE.Y),
		BackgroundTransparency = 1,
		-- At scale 0 its edges still draw a pixel. Derived, so it is written only as it comes and goes.
		Visible = vide.derive(function(): boolean
			return gone() < 1
		end),
		ZIndex = 3,
		Activated = function()
			hand.Commit()
			onPress()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return (1 - gone()) * hand.Scale()
			end,
		}),
		Components.Slab({
			Kind = "Pink",
			Brackets = hand.Rise,
			GlowTransparency = function()
				return 0.6 - 0.3 * hand.Light()
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(hand.Glint, 3, EXIT.SIZE.X / EXIT.SIZE.Y),
			Lettered.Tracked({
				Text = "EXIT",
				Size = EXIT.TEXT,
				Tracking = EXIT.TRACKING,
				Color = Theme.Palette.Pink,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				ZIndex = 4,
			}),
		}),
		props or NO_PROPS,
	}) :: TextButton
end

return ExitButton
