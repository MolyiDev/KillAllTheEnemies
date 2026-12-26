-- What the screen draws of a box's prizes (Types.TItem), off its data and its looks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local Items = {}

-- What a new one is called on its reveal, and where a set's piece is worn, by its place.
local KINDS = table.freeze({ Movement = "MOVEMENT", Aura = "AURA" } :: { [string]: string })
local PLACES = table.freeze({ Head = "HEAD", Movement = "MOVEMENT", Aura = "AURA" } :: { [string]: string })

-- `prize` as it is drawn: named `look`, one of its looks, where one of several was given.
function Items.Of(prize: TData.TBoxPrize, look: string?): Types.TItem
	local first = EquipmentCore.LookByName[look or prize.Looks[1]].Cosmetic :: TData.TCosmetic
	local isSet = #prize.Looks > 1 and not prize.IsOneLook
	return {
		Name = string.upper(look or prize.Name),
		Kind = if isSet then "SET" else KINDS[first.Place] or "LOOK",
		Rarity = prize.Rarity,
		Picture = (if look then nil else prize.Picture) or first.Picture or EIcons.Hanger,
		Line = prize.Line,
	}
end

-- The whole box, and its Mythic's pieces.
function Items.View(shown: TData.TBox): Types.TBoxView
	local items, pieces = {}, {}
	for index, prize in shown.Prizes do
		items[index] = Items.Of(prize)
		if prize.Rarity ~= "Mythic" then continue end
		for _, name in prize.Looks do
			local cosmetic = EquipmentCore.LookByName[name].Cosmetic :: TData.TCosmetic
			table.insert(pieces, {
				Name = string.upper(name),
				Kind = PLACES[cosmetic.Place] or "EXTRA",
				Rarity = prize.Rarity,
				Picture = cosmetic.Picture or EIcons.Hanger,
				Line = "",
			})
		end
	end
	return { Box = shown, Items = items, Pieces = pieces }
end

return table.freeze(Items)
