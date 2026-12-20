--!nonstrict
-- The results' pieces, one look on every screen that ends a run (HudController/Results, Utils/extractedPanel): his
-- brackets round a card, the light crossing a face, a glyph and a word set in a button, his glossy buttons that answer
-- the hand, and LOBBY's dark panel.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local source = vide.source
local spring = vide.spring
local Palette = Theme.Palette
local Lerp = Motion.Lerp

local resultParts = {}

-- A button under the hand, and one pressed; the glow it lifts to under the hand.
local Look = table.freeze({
	HOVER_SCALE = 1.03,
	PRESS_SCALE = 0.96,
	HOVER_GLOW = 0.38,
})

-- His brackets round a card, fainter than a button's.
function resultParts.CardBrackets(): Frame
	return Components.Brackets(nil, 0.65, 22)
end

-- A light crossing its parent's face as `travel` runs 0 to 1, cut to the face.
function resultParts.Sheen(travel: () -> number): Frame
	return create("Frame")({
		Name = "SheenWindow",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 3,
		Components.Sheen(travel, 3),
	})
end

-- A glyph and a word side by side in the middle of a button, as he sets them.
function resultParts.Caption(spec: { [string]: any }): Frame
	-- Lettered in its slab's colour (Kind), or Color where it names one, or lavender on a dark panel.
	local kind = spec.Kind
	local color = if spec.Color
		then spec.Color
		elseif type(kind) == "function" then function(): Color3
			return Components.SlabColor(kind())
		end
		elseif kind then Components.SlabColor(kind)
		else Palette.Lavender

	return create("Frame")({
		Name = "Caption",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 4,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, spec.Gap),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		-- In a holder of its own, so a picture that swells (IconChild, a UIScale) does not push the word about. Robux
		-- is the flat glyph (Glyph), as Roblox draws it.
		if spec.Icon
			then create("Frame")({
				LayoutOrder = 1,
				Size = Components.PictureBox(spec.IconSize),
				BackgroundTransparency = 1,
				Visible = spec.IsIconShown,
				Lettered.Picture({
					Picture = spec.Icon,
					Longest = spec.IconSize,
					LetterSize = spec.TextSize,
					Color = color,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					spec.IconChild,
				}),
			})
			elseif spec.Glyph then create("Frame")({
				LayoutOrder = 1,
				Size = Components.GlyphBox(spec.IconSize),
				BackgroundTransparency = 1,
				Visible = spec.IsIconShown,
				Components.Icon(spec.Glyph, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(1, 1),
					ImageColor3 = Palette.White,
				}),
			})
			else nil,
		Lettered.Words({
			LayoutOrder = 2,
			Text = spec.Text,
			Size = spec.TextSize,
			Color = color,
			ZIndex = 4,
		}),
	})
end

-- One of his glossy buttons at `at` of what holds it. `spec`: Name, At (may be a source), IsShown (a source, or nil
-- for always), Size, Kind (may be a source), Icon, IconSize,
-- IconChild, IsIconShown, Text (may be a source), TextSize, Gap, Activated (nil for one that does nothing), IsLive (a
-- source: it answers the hand), Light (a source of a sheen's travel, or nil).
function resultParts.SlabButton(spec: { [string]: any }): TextButton
	local isLive = spec.IsLive or function()
		return spec.Activated ~= nil
	end
	local hand = Hand.React("Operate", isLive)

	return Components.Button({
		Name = spec.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local at = if type(spec.At) == "function" then spec.At() else spec.At
			return UDim2.fromOffset(at.X + spec.Size.X / 2, at.Y + spec.Size.Y / 2)
		end,
		Size = UDim2.fromOffset(spec.Size.X, spec.Size.Y),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Visible = spec.IsShown,
		Active = isLive,
		Activated = function()
			if not spec.Activated or not isLive() then return end
			hand.Commit()
			spec.Activated()
		end,
		hand.Events,
		create("UIScale")({ Scale = hand.Scale }),
		Components.Slab({
			Kind = spec.Kind,
			Brackets = hand.Rise,
			GlowTransparency = function()
				return Lerp(0.6, Look.HOVER_GLOW, hand.Light())
			end,
		}, {
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			resultParts.Caption(spec),
			Hand.WashLayer(hand, 3, 4),
			resultParts.Sheen(if spec.Light then Hand.Sheen(hand, spec.Light) else hand.Glint),
		}),
	}) :: TextButton
end

-- LOBBY: his dark panel. Under the hand it swells as the slabs do and its edge lights.
function resultParts.LobbyButton(activated: () -> ()): TextButton
	local isHovered = source(false)
	local isPressed = source(false)
	local hover = Hand.Spring(function()
		return if isHovered() then 1 else 0
	end, 0.2, 0.9)
	local scale = spring(function()
		return if isPressed() then Look.PRESS_SCALE elseif isHovered() then Look.HOVER_SCALE else 1
	end, 0.16, 0.9)

	return Components.Button({
		Name = "Lobby",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Activated = activated,
		MouseEnter = function()
			isHovered(true)
		end,
		MouseLeave = function()
			isHovered(false)
			isPressed(false)
		end,
		MouseButton1Down = function()
			isPressed(true)
		end,
		MouseButton1Up = function()
			isPressed(false)
		end,
		create("UIScale")({ Scale = scale }),
		Components.Panel({
			Brackets = true,
			HasInsetLine = false,
			Stroke = function()
				return Palette.EdgePink:Lerp(Palette.Pink, 0.7 * hover())
			end,
		}, {
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			resultParts.Caption({
				Icon = EIcons.Arrow,
				IconSize = 22,
				Text = Translate.Mark("LOBBY"),
				TextSize = 32,
				Gap = 18,
			}),
		}),
	}) :: TextButton
end

return resultParts
