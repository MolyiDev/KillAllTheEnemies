--!nonstrict
-- The locker's rail at the page's far left (PlanCosmetics.md section 4): a line a section, by place on the body, each
-- with its mark and its word beside it, the picked one pink with its brackets closed and its mark lifted. The cards deal in
-- down the rail as the locker comes up; a card picked pops; one wears "!" while something won
-- in its section has not been shown.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
-- By the PlayerScripts path: a second copy of a controller would register twice.
local EmotesController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EmotesController)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local ItemCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ItemCard)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Notice = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Notice)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local pageSpread = require(script.Parent.Parent.Parent.Parent.Utils.pageSpread)
local Bits = require(script.Parent.Bits)
local Parts = require(script.Parent.Parent.Parts)
local Sections = require(script.Parent.Sections)
local Types = require(script.Parent.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Layout = Bits.Layout

local Timing = table.freeze({
	-- The cards come down the rail one after another.
	STAGGER = 0.045,
})

-- How far past the cards the rail's fade reaches: a picked card's glow and its brackets at a press.
local MARGIN = 30

local Rail = {}

local function card(state: Types.TEquipmentState, actions: Types.TEquipmentActions, index: number): TextButton
	local section = Sections.Of(Sections.RAIL[index])
	local isPicked = derive(function(): boolean
		return state.Section() == section.Key
	end)
	local dealt = Parts.Dealt(state, Timing.STAGGER * (index - 1), Bits.Timing.DEAL, state.ModeAt)
	local lifted = Hand.Spring(function(): number
		return if isPicked() then 1 else 0
	end, 0.3)

	-- Something of the section's won and not shown yet: with it picked, on a tab that does not show it.
	local hasUnseen = derive(function(): boolean
		if section.Key == "Emotes" then return not isPicked() and next(EmotesController.New()) ~= nil end
		if isPicked() and state.Tab() == "Items" then return false end
		return Parts.HasUnseen(state, function(look): boolean
			return look.Cosmetic ~= nil and table.find(section.Slots, EquipmentCore.SlotsOf[look.Place][1]) ~= nil
		end)
	end)

	local accent = function(): Color3
		return if isPicked() then Palette.Pink else Palette.Violet
	end

	return ItemCard.Build({
		Name = section.Key,
		Size = Layout.RAIL_CARD,
		Position = UDim2.fromOffset(
			MARGIN + Layout.RAIL_CARD.X / 2,
			MARGIN + (index - 1) * Layout.RAIL_STEP + Layout.RAIL_CARD.Y / 2
		),
		Hand = Hand.React("Take", function(): boolean
			return not isPicked()
		end),
		Accent = accent,
		Title = section.Word,
		IsWide = true,
		IsSelected = isPicked,
		Grown = function()
			return Motion.Decelerate(dealt())
		end,
		Sheen = dealt,
		-- Lettered as a letter of its title: the pictures are white pieces, and take the words' face.
		Picture = Lettered.Picture({
			Picture = section.Glyph,
			Longest = Layout.RAIL_GLYPH,
			LetterSize = ItemCard.Look.WIDE_TITLE_TEXT,
			Weight = Lettered.GLYPH_WEIGHT,
			Color = accent,
			IsLetter = true,
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			ZIndex = 5,
			create("UIScale")({
				Scale = function()
					return 1 + 0.12 * lifted()
				end,
			}),
		}),
		-- On its corner, as every card's (Notice).
		Children = if Sections.IsOwnPanel(section.Key) and section.Key ~= "Emotes"
			then nil
			else {
				Notice.Build({
					Kind = "New",
					Size = Layout.RAIL_NOTICE,
					IsShown = function(): boolean
						return dealt() >= 1 and hasUnseen()
					end,
				}, {
					Position = UDim2.fromOffset(0, 0),
					ZIndex = 7,
				}),
			},
		-- Picked by a press only: on a pad, walking down the rail to another section changes nothing on the way.
		Activated = function()
			actions.Section(section.Key)
		end,
	})
end

function Rail.Build(state: Types.TEquipmentState, actions: Types.TEquipmentActions): Frame
	local cards = table.create(#Sections.RAIL)
	for index in Sections.RAIL do
		cards[index] = card(state, actions, index)
	end
	local arePanelsUp = Parts.ArePanelsUp(state)
	local fade, drop = Parts.ModeShown(state, "Cosmetics")
	local height = (#Sections.RAIL - 1) * Layout.RAIL_STEP + Layout.RAIL_CARD.Y
	local top = Layout.RAIL_TOP + (Layout.RAIL_SPAN - height) / 2

	return create("Frame")({
		Name = "RailPanel",
		BackgroundTransparency = 1,
		Visible = function()
			return arePanelsUp() and fade() > 0
		end,
		Position = function()
			return UDim2.fromOffset(Layout.RAIL_X - MARGIN - pageSpread.Spread(), top - MARGIN + drop())
		end,
		Size = UDim2.fromOffset(Layout.RAIL_CARD.X + 2 * MARGIN, height + 2 * MARGIN),
		ZIndex = 4,
		create("CanvasGroup")({
			Name = "Fade",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			GroupTransparency = function()
				return 1 - fade()
			end,
			-- The pad walks its cards by this name (LobbyController's List).
			create("Frame")({
				Name = "Rail",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				cards,
			}),
		}),
	})
end

return Rail
