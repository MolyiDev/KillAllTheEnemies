--!nonstrict
-- The counters over the box, the Gems' and the BOX SNACKS' (BoxesCore), each with its + as the lobby's own, and what a
-- press takes: snacks while there are any, then Gems.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local Palette = Theme.Palette
local CENTRE = Vector2.new(0.5, 0.5)

local Snacks = {}

-- The ham's glaze.
Snacks.COLOR = Color3.fromRGB(255, 176, 66)
-- Each counter as the lobby's own (LobbyController/Hud): its pill, and its + square beside it, PLUS_GAP off; the two
-- counters GAP apart, the four of them centred.
local PILL = table.freeze({
	WIDTH = 298,
	SNACKS = 196,
	HEIGHT = 78,
	PLUS_GAP = 18,
	PLUS = 78,
	CROSS = 28,
	CROSS_THICK = 9,
	GAP = 44,
})
local PLUS_OUT = PILL.PLUS_GAP + PILL.PLUS
local ROW = PILL.WIDTH + PILL.SNACKS + 2 * PLUS_OUT + PILL.GAP
-- How far off the screen's middle each pill's own middle stands.
Snacks.GEMS_SHIFT = -ROW / 2 + PILL.WIDTH / 2
Snacks.SHIFT = ROW / 2 - PLUS_OUT - PILL.SNACKS / 2

-- The + beside the snacks' pill, or the Gems': the lobby's own, a green slab with a white cross. It opens the shop, the
-- Gems' on GEMS and the snacks' on SNACKS, over the box's screen; EXIT there comes back here.
function Snacks.Plus(isSnacks: boolean, activated: () -> ()): TextButton
	local hand = Hand.React("Operate")
	-- The pill's right edge.
	local at = 960 + (if isSnacks then Snacks.SHIFT + PILL.SNACKS / 2 else Snacks.GEMS_SHIFT + PILL.WIDTH / 2)
	local function bar(size: UDim2): Frame
		return create("Frame")({
			AnchorPoint = CENTRE,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = size,
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 6,
		})
	end
	return Components.Button({
		Name = if isSnacks then "AddSnacks" else "AddGems",
		AnchorPoint = CENTRE,
		Position = UDim2.fromOffset(at + PILL.PLUS_GAP + PILL.PLUS / 2, 50),
		Size = UDim2.fromOffset(PILL.PLUS, PILL.PLUS),
		BackgroundTransparency = 1,
		ZIndex = 20,
		Activated = function()
			hand.Commit()
			activated()
		end,
		hand.Events,
		create("UIScale")({ Scale = hand.Scale }),
		Components.Slab({ Kind = "Go", GlowTransparency = 0.6 }, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			bar(UDim2.fromOffset(PILL.CROSS, PILL.CROSS_THICK)),
			bar(UDim2.fromOffset(PILL.CROSS_THICK, PILL.CROSS)),
		}),
	}) :: TextButton
end

-- The Gems, as the HUD's own pill. `fed` (1 falling to 0): Gems leave it.
function Snacks.Gems(gems: () -> number, fed: () -> number): Frame
	return create("Frame")({
		Name = "Gems",
		AnchorPoint = CENTRE,
		Position = UDim2.fromOffset(960 + Snacks.GEMS_SHIFT, 50),
		Size = UDim2.fromOffset(PILL.WIDTH, PILL.HEIGHT),
		BackgroundTransparency = 1,
		ZIndex = 20,
		create("UIScale")({
			Scale = function()
				return 1 - 0.06 * fed()
			end,
		}),
		Components.Slab({
			Kind = "Gold",
			Brackets = true,
			GlowTransparency = function()
				return 0.6 - 0.4 * fed()
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Lettered.Picture({
				AnchorPoint = CENTRE,
				Position = UDim2.fromOffset(68, PILL.HEIGHT / 2),
				Picture = EIcons.Gem,
				Longest = 60,
				LetterSize = 40,
				Color = Theme.Color.Gem,
				ZIndex = 5,
			}),
			Lettered.Words({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 116, 0.5, 0),
				Text = function()
					return Components.Commas(gems())
				end,
				IsVerbatim = true,
				Size = 40,
				Color = Theme.Color.Gem,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 4,
			}),
		}),
	})
end

-- The snacks held.
function Snacks.Pill(held: () -> number, fed: () -> number): Frame
	return create("Frame")({
		Name = "Snacks",
		AnchorPoint = CENTRE,
		Position = UDim2.fromOffset(960 + Snacks.SHIFT, 50),
		Size = UDim2.fromOffset(PILL.SNACKS, PILL.HEIGHT),
		BackgroundTransparency = 1,
		ZIndex = 20,
		create("UIScale")({
			Scale = function()
				return 1 - 0.06 * fed()
			end,
		}),
		Components.Slab({ Kind = "Gold", Brackets = true, GlowTransparency = 0.6 }, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Components.Picture(EIcons.BoxSnack, {
				AnchorPoint = CENTRE,
				Position = UDim2.fromOffset(58, PILL.HEIGHT / 2),
				Size = UDim2.fromOffset(70, 70),
				ZIndex = 5,
			}),
			Lettered.Words({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 108, 0.5, 0),
				Text = function()
					return tostring(held())
				end,
				IsVerbatim = true,
				Size = 40,
				Color = Snacks.COLOR,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 4,
			}),
		}),
	})
end

-- What the press eats, after FEED IT: never both. While any snack is held it is snacks, as many as were asked for or as
-- there are; with none left it is the Gems of the whole number asked for, and that takes a press of its own.
function Snacks.Price(spec: {
	Count: () -> number,
	Held: () -> number,
	Price: number,
	Size: number,
	IsShown: () -> boolean,
}): { Instance }
	local count, held, price, size = spec.Count, spec.Held, spec.Price, spec.Size
	local function hasSnacks(): boolean
		return spec.IsShown() and held() > 0
	end
	local function hasNone(): boolean
		return spec.IsShown() and held() <= 0
	end
	return {
		Components.Picture(EIcons.BoxSnack, {
			Name = "Snack",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(size * 1.55, size * 1.55),
			ZIndex = 4,
			Visible = hasSnacks,
		}),
		Lettered.Words({
			Name = "Eaten",
			LayoutOrder = 3,
			Text = function()
				return tostring(math.min(count(), held()))
			end,
			IsVerbatim = true,
			Size = size,
			Color = Snacks.COLOR,
			ZIndex = 4,
			Visible = hasSnacks,
		}),
		Lettered.Picture({
			Picture = EIcons.Gem,
			LayoutOrder = 4,
			Longest = math.round(size * 1.05),
			LetterSize = size,
			Weight = Lettered.GLYPH_WEIGHT,
			Color = Theme.Color.Gem,
			ZIndex = 4,
			Visible = hasNone,
		}),
		Lettered.Words({
			Name = "Gems",
			LayoutOrder = 5,
			Text = function()
				return Components.Commas(count() * price)
			end,
			IsVerbatim = true,
			Size = size,
			Color = Theme.Color.Gem,
			ZIndex = 4,
			Visible = hasNone,
		}),
	}
end

return table.freeze(Snacks)
