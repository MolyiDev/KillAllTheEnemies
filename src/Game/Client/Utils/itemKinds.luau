-- The three kinds of thing a player gets in a run, each told apart by one mark, one word and one colour wherever it is
-- drawn: on the squad screen's cards (HudController/Relics) and over it in the world, out of a chest or lying on the
-- floor (kindMark). Each kind's Mark is lettered (a gem, chevrons, a bolt: Assets/ui/item_kinds/corner.py); its Icon,
-- the rendered white-plastic picture, is what a spot with no lettering falls back to. The colours keep clear of the rarities' (Theme.Rarities: grey, green, violet, pink, gold, red), which still colour
-- the thing itself. The squad cards' lettered marks are drawn in these colours (Assets/ui/item_kinds/corner.py's KINDS):
-- change both together.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

export type TKind = "Relic" | "Upgrade" | "Ability"

export type TLook = {
	Icon: string,
	Word: string,
	Color: Color3,
	-- Its lettered mark on the squad cards, and that mark's white twin for its flash.
	Mark: string,
	MarkHot: string,
}

local itemKinds = {}

itemKinds.LOOKS = table.freeze({
	Relic = table.freeze({
		Icon = EIcons.Amulet,
		Word = "RELIC",
		Color = Color3.fromRGB(236, 196, 128),
		Mark = EIcons.KindRelic,
		MarkHot = EIcons.KindRelicHot,
	}),
	Upgrade = table.freeze({
		Icon = EIcons.ArrowUp,
		Word = "UPGRADE",
		Color = Color3.fromRGB(70, 212, 255),
		Mark = EIcons.KindUpgrade,
		MarkHot = EIcons.KindUpgradeHot,
	}),
	Ability = table.freeze({
		Icon = EIcons.EnergyBolt,
		Word = "ABILITY",
		Color = Color3.fromRGB(255, 132, 46),
		Mark = EIcons.KindAbility,
		MarkHot = EIcons.KindAbilityHot,
	}),
}) :: { [TKind]: TLook }

return table.freeze(itemKinds)
