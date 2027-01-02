-- The locker's rail (PlanCosmetics.md section 4): its sections by place on the body, never by system, each with its
-- look slots (EquipmentCore.SlotsOf), the panel tabs it has (a section with nothing to paint or adjust has none) and
-- its word and mark. A new kind of look is a card in HEAD or EXTRAS, never a new section; EMOTES, TITLES and OUTFITS are
-- not looks on the body, and have panels of their own (IsOwnPanel).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)
local Parts = require(script.Parent.Parent.Parts)
local Types = require(script.Parent.Parent.Types)

export type TSection = {
	Key: Types.TSection,
	Word: string,
	Glyph: string,
	Slots: { string },
	Tabs: { Types.TTab },
	-- What NONE is called on its grid (WALK, the movement with no look).
	None: string,
}

local SLOTS = EquipmentCore.SlotsOf

local Sections = {}

Sections.RAIL =
	table.freeze({ "Head", "Body", "Extras", "Aura", "Movement", "Emotes", "Titles", "Outfits" } :: { Types.TSection })

local SECTIONS: { [string]: TSection } = table.freeze({
	Head = table.freeze({
		Key = "Head",
		Word = "HEAD",
		Glyph = EIcons.OpenHelmet,
		Slots = SLOTS.Head,
		Tabs = table.freeze({ "Items", "Colors", "Adjust" }),
		None = "NONE",
	}),
	Body = table.freeze({
		Key = "Body",
		Word = "BODY",
		Glyph = EIcons.Chestplate,
		Slots = table.freeze({ SLOTS.Torso[1], SLOTS.Legs[1] }),
		Tabs = table.freeze({ "Items", "Colors" }),
		None = "NONE",
	}),
	Extras = table.freeze({
		Key = "Extras",
		Word = "EXTRAS",
		Glyph = EIcons.Amulet,
		Slots = SLOTS.Extra,
		Tabs = table.freeze({ "Items", "Colors", "Adjust" }),
		None = "NONE",
	}),
	Aura = table.freeze({
		Key = "Aura",
		Word = "AURA",
		Glyph = EIcons.Soul,
		Slots = SLOTS.Aura,
		Tabs = table.freeze({ "Items", "Colors" }),
		None = "NONE",
	}),
	Movement = table.freeze({
		Key = "Movement",
		Word = "MOVEMENT",
		Glyph = EIcons.Footprints,
		Slots = SLOTS.Movement,
		Tabs = table.freeze({}),
		None = "WALK",
	}),
	Emotes = table.freeze({
		Key = "Emotes",
		Word = "EMOTES",
		Glyph = EIcons.Emotes,
		Slots = table.freeze({}),
		Tabs = table.freeze({}),
		None = "",
	}),
	Titles = table.freeze({
		Key = "Titles",
		Word = "TITLES",
		Glyph = EIcons.TitleBanner,
		Slots = table.freeze({}),
		Tabs = table.freeze({}),
		None = "",
	}),
	Outfits = table.freeze({
		Key = "Outfits",
		Word = "OUTFITS",
		Glyph = EIcons.Hanger,
		Slots = table.freeze({}),
		Tabs = table.freeze({}),
		None = "",
	}),
} :: any)

local classesByName: { [string]: TData.TClass } = {}
for _, class in DataCore.Classes.Every do
	classesByName[class.Name] = class
end

function Sections.Of(key: Types.TSection): TSection
	return SECTIONS[key]
end

-- Whether section `key` holds no looks and draws its panel itself, foot and all.
function Sections.IsOwnPanel(key: Types.TSection): boolean
	return #SECTIONS[key].Slots == 0
end

-- The section look slot `slot` is in.
function Sections.OfSlot(slot: string): TSection
	for _, key in Sections.RAIL do
		if table.find(SECTIONS[key].Slots, slot) then return SECTIONS[key] end
	end

	return SECTIONS.Head
end

-- What a grid of look slot `slot` deals: every look of its place, the owned ones not shown yet first, then the other
-- owned (each part in the locker's order: by rarity, then by Id), `owns` and `isNew` (nil: none is) saying which.
function Sections.LooksFor(
	slot: string,
	owns: (EquipmentCore.TLook) -> boolean,
	isNew: ((EquipmentCore.TLook) -> boolean)?
): { EquipmentCore.TLook }
	local place = EquipmentCore.PlaceOf[slot]
	local new, owned, locked = {}, {}, {}
	for _, look in EquipmentCore.HeldLooks do
		if look.Place ~= place then continue end
		-- One kept from players is there only for who holds it (the console's, a box tried out).
		if look.Cosmetic and not look.Cosmetic.Enabled and not owns(look) then continue end
		-- One switched off live, or whose bundle is not made yet, is shown only to who owns it.
		if not owns(look) and (Parts.IsOff(look) or Parts.IsHeldBack(look)) then continue end
		table.insert(if not owns(look) then locked elseif isNew and isNew(look) then new else owned, look)
	end
	table.move(owned, 1, #owned, #new + 1, new)
	table.move(locked, 1, #locked, #new + 1, new)

	return new
end

-- The class of Name `name` (a class's own look's TCosmetic.Class), nil for none.
function Sections.ClassNamed(name: string): TData.TClass?
	return classesByName[name]
end

return table.freeze(Sections)
