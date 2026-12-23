-- The gift's prizes as the WELCOME BACK screen's cards draw them, in the colours PrizeParts gives each kind.
local StarterPlayer = game:GetService("StarterPlayer")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PrizeParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PrizeParts)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local KINDS = PrizeParts.KINDS
-- The daily rewards' gem blue, for a count of Gems.
local GEM_BLUE = Color3.fromRGB(89, 191, 255)

local Prizes = {}

function Prizes.Of(gems: number, spins: number, brews: number): { Types.TPrizeCard }
	local cards: { Types.TPrizeCard } = {}
	if gems > 0 then
		table.insert(cards, {
			Kind = "Gems",
			Amount = gems,
			Picture = EIcons.GemPile,
			Word = Translate.Mark("GEMS"),
			Accent = KINDS.Gems.Color,
			Color = GEM_BLUE,
			Share = 1,
		})
	end
	if spins > 0 then
		table.insert(cards, {
			Kind = "Spins",
			Amount = spins,
			Picture = KINDS.Spins.Picture,
			Word = if spins == 1 then Translate.Mark("SPIN") else Translate.Mark("SPINS"),
			Accent = KINDS.Spins.Color,
			Color = KINDS.Spins.Color,
			Share = 0.92,
		})
	end
	if brews > 0 then
		table.insert(cards, {
			Kind = "Brews",
			Amount = brews,
			Picture = KINDS.Brews.Picture,
			Word = if brews == 1 then Translate.Mark("BREW") else Translate.Mark("BREWS"),
			Accent = KINDS.Brews.Color,
			Color = KINDS.Brews.Color,
			Share = 0.96,
		})
	end

	return cards
end

return table.freeze(Prizes)
