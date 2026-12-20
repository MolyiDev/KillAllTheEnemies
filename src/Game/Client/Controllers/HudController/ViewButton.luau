--!nonstrict
-- The touch screen's view button, between the wave plate and SKIP WAVE: first person or third, as the pad's R3 and a
-- pinch go (CameraController.ToggleFirstPerson). It shows the view the camera is in, so its picture swaps when the
-- view does, whatever changed it. A mouse has its wheel and a pad its R3: on neither is it drawn.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette

-- In px at 1080. The face is a square as tall as the room Wave gives it (SKIP WAVE's band), in its middle.
local Layout = table.freeze({
	ICON = 46,
	-- What a press lands on, round the face: a phone draws 1080 px as 394 points, and a finger wants 44. A room narrower
	-- than this (a 4:3 tablet's) has no button.
	HIT = 120,
})

-- The new picture grows in from this share as the old one shrinks out to it, over SWAP seconds.
local SWAP = 0.22
local SWAP_FROM = 0.6

local ViewButton = {}

-- One view's picture: on show while `isShown`, faded and grown across the swap (0 to 1).
local function picture(name: string, isShown: () -> boolean, swap: () -> number): ImageLabel
	local share = function(): number
		return if isShown() then swap() else 1 - swap()
	end

	return Components.Picture(name, {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = Components.PictureBox(Layout.ICON),
		ZIndex = 5,
		ImageTransparency = function()
			return 1 - share()
		end,
		create("UIScale")({
			Scale = function()
				return SWAP_FROM + (1 - SWAP_FROM) * share()
			end,
		}),
	})
end

-- `room` is the band it stands in, in px from the screen's top left (Wave's, between the plate and SKIP WAVE).
function ViewButton.Build(state: Types.THudState, actions: Types.TActions, room: () -> Rect): TextButton
	local hand = Hand.React("Operate")
	local isFirstPerson = state.IsFirstPerson
	local isThirdPerson = function()
		return not isFirstPerson()
	end
	local isShown = derive(function(): boolean
		if room().Width < Layout.HIT then return false end
		local phase = state.Phase()
		return Pad.IsTouch() and not state.IsDown() and phase ~= "Waiting" and phase ~= "Ended"
	end)
	-- Both pictures' one clock, read only while the button is on show: hidden (a mouse, a pad) it never ticks.
	local swap = derive(function(): number
		if not isShown() then return 1 end
		return Motion.Out(Motion.Progress(state.Now(), state.ViewSwappedAt(), SWAP))
	end)

	-- Placed by its middle, so it grows from there.
	return create("TextButton")({
		Name = "View",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local band = room()
			local middle = (band.Min + band.Max) / 2
			return UDim2.fromOffset(math.round(middle.X), math.round(middle.Y))
		end,
		Size = UDim2.fromOffset(Layout.HIT, Layout.HIT),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		Visible = isShown,
		Activated = function()
			hand.Commit()
			actions.ToggleView()
		end,
		hand.Events,
		Components.ButtonSounds,
		create("Frame")({
			Name = "Face",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local side = room().Height
				return UDim2.fromOffset(side, side)
			end,
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = hand.Scale }),
			-- AUTO-SKIP's face, field for field: the HUD's other toggle, and one baked picture for both.
			Components.Panel({
				Stroke = function()
					return Palette.EdgePink:Lerp(Palette.Pink, hand.Light())
				end,
				Glow = function()
					return Color3.new():Lerp(Palette.Pink, hand.Light())
				end,
				GlowTransparency = function()
					return 0.6 - 0.15 * hand.Light()
				end,
				HasInsetLine = false,
			}, {
				Size = UDim2.fromScale(1, 1),
				Hand.WashLayer(hand, 3, 3),
				Components.Sheen(hand.Glint, 3),
			}),
			picture(EIcons.ViewFirst, isFirstPerson, swap),
			picture(EIcons.ViewThird, isThirdPerson, swap),
		}),
	}) :: TextButton
end

return ViewButton
