--!nonstrict
-- BOX SNACKS on the box's screen (PlanCosmeticBoxes.md 5b), for BoxFeed: the snacks held beside the Gems, the button that says what an opening
-- eats (snacks while there are any, then Gems). Nothing here is in the game.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local UI = StarterPlayer.StarterPlayerScripts.GlobalClient.UI
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(UI.Components)
local Hand = require(UI.Hand)
local Lettered = require(UI.Lettered)
local Theme = require(UI.Theme)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local Palette = Theme.Palette
local CENTRE = Vector2.new(0.5, 0.5)
local FOLDER = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/CosmeticBoxes/BoxSnack/preview/"

local BoxSnacks = {}

-- The ham's glaze.
BoxSnacks.COLOR = Color3.fromRGB(255, 176, 66)
-- Each counter as the lobby's own (LobbyController/Hud): its pill, and its + square beside it, PLUS_GAP off; the two counters GAP apart, the
-- four of them centred.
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
BoxSnacks.GEMS_SHIFT = -ROW / 2 + PILL.WIDTH / 2
BoxSnacks.SHIFT = ROW / 2 - PLUS_OUT - PILL.SNACKS / 2

function BoxSnacks.Picture(name: string, props: { [any]: any }): ImageLabel
	return create("ImageLabel")({
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Image = `{FOLDER}{name}.png`,
		props,
	})
end

-- The + beside the snacks' pill, or the Gems': the lobby's own, a green slab with a white cross. It opens the shop, the
-- Gems' on GEMS and the snacks' on SNACKS, over the box's screen; EXIT there comes back here.
function BoxSnacks.Plus(isSnacks: boolean): TextButton
	local hand = Hand.React("Operate")
	-- The pill's right edge.
	local at = 960 + (if isSnacks then BoxSnacks.SHIFT + PILL.SNACKS / 2 else BoxSnacks.GEMS_SHIFT + PILL.WIDTH / 2)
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
		Name = "Add",
		AnchorPoint = CENTRE,
		Position = UDim2.fromOffset(at + PILL.PLUS_GAP + PILL.PLUS / 2, 50),
		Size = UDim2.fromOffset(PILL.PLUS, PILL.PLUS),
		BackgroundTransparency = 1,
		ZIndex = 20,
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

-- The snacks held.
function BoxSnacks.Pill(held: () -> number, fed: () -> number): Frame
	return create("Frame")({
		Name = "Snacks",
		AnchorPoint = CENTRE,
		Position = UDim2.fromOffset(960 + BoxSnacks.SHIFT, 50),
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
			BoxSnacks.Picture("icon_bone_plain", {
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
				Color = BoxSnacks.COLOR,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 4,
			}),
		}),
	})
end

-- What the press eats, after FEED IT: never both (the user, 2026-12-25: "just like in Ballarc"). While any snack is held it is snacks, as many as
-- were asked for or as there are; with none left it is the Gems of the whole number asked for, and that takes a press of its own.
function BoxSnacks.Price(count: () -> number, held: () -> number, price: number, size: number): { Instance }
	local function hasSnacks(): boolean
		return held() > 0
	end
	local function hasNone(): boolean
		return held() <= 0
	end
	return {
		BoxSnacks.Picture("icon_bone_plain", {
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
			Color = BoxSnacks.COLOR,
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

return BoxSnacks
