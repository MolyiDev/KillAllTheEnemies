-- What a boss's piece is revealed as over a match (UI/RevealScreen): where it stands and what it says of itself.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local PieceCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PieceCard)
local RevealScreen = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.RevealScreen)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local TData = require(ReplicatedStorage.Types.TData)

-- Everything stands between the boss bar and the crosshair (540): the squad may still be shooting. With no card on the
-- bar to come out of (the console's), it comes from under the wave plate.
local LAYOUT: RevealScreen.TLayout = table.freeze({
	MIDDLE_Y = 258,
	SIZE = 350,
	CAPTION_Y = 156,
	CAPTION_SIZE = 26,
	NAME_Y = 198,
	NAME_SIZE = 58,
	LINE_Y = 246,
	LINE_SIZE = 25,
	MAX_WIDTH = 900,
	NO_CARD_Y = 150,
})
-- Seconds the bar's own strike of the card (WON) is given before the piece leaves it.
local LEAD = 0.6
-- How big the piece is on its card, and as it goes into the body (px).
local CARD, BODY = 50, 40
local SHADE = 0.75

local DropReveal = {}

-- `cardAt`: the piece's card on the boss bar, nil with none up; `bodyAt`: the player's body (both AbsolutePositions).
function DropReveal.SpecOf(piece: TData.TEquipment, cardAt: () -> Vector2?, bodyAt: () -> Vector2?): RevealScreen.TSpec
	-- What it does, on one line: its numbers, then its trick's name.
	local words = table.create(#piece.Stats + 1)
	for index, bonus in piece.Stats do
		local number, stat = EquipmentCore.StatText(bonus)
		words[index] = `{number} {Translate.T(stat)}`
	end
	if piece.Trick then
		local name = TricksCore.Text(piece.Trick, function(text: string): string
			return text
		end, Translate.T)
		table.insert(words, string.upper(name))
	end

	return {
		Layout = LAYOUT,
		Lead = LEAD,
		Rarity = piece.Rarity,
		Material = piece.Material,
		Picture = piece.Icon,
		White = PieceCard.WhiteOf(piece),
		Caption = Translate.Mark("NEW EQUIPMENT"),
		Name = Translate.T(string.upper(piece.Name)),
		Lines = { { Text = table.concat(words, "   "), Color = Theme.Palette.Green } },
		CardAt = cardAt,
		HomeAt = bodyAt,
		CardSize = CARD,
		HomeSize = BODY,
		Dark = "Shade",
		DarkAlpha = SHADE,
	}
end

return DropReveal
