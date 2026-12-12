-- Each chest model's shape (ReplicatedStorage.Models.Events, Assets/models/Events/<Name>), both sides: its scale (the
-- generator's SIZE, which the loot's lift grows with), its open mouth over its foot (what flies out of it leaves from
-- there; never its bounds' share: the Rare's horns, the Epic's crystals and the Legendary's crown stand over its heap)
-- and where its bounds' middle stands off its own foot along z (an upload comes in pivoted at its bounds' middle).
-- Measured off each export's manifest (the mouth the Wooden Chest's over its seam, at every seam).
export type TChestShape = { Size: number, Mouth: number, CenterZ: number }

-- The Wooden Chest's bounds' middle stands 0.05 off: left at 0, as the treasure hunt has always drawn it.
local WOODEN: TChestShape = table.freeze({ Size = 1.25, Mouth = 2.7, CenterZ = 0 })

local SHAPES: { [string]: TChestShape } = table.freeze({
	WoodenChest = WOODEN,
	RareChest = table.freeze({ Size = 1.4, Mouth = 3.02, CenterZ = -0.26 }),
	EpicChest = table.freeze({ Size = 1.55, Mouth = 3.35, CenterZ = -0.48 }),
	LegendaryChest = table.freeze({ Size = 1.7, Mouth = 3.67, CenterZ = -0.07 }),
})

-- The shape of chest `name` (the Wooden Chest's for one not listed).
return function(name: string): TChestShape
	return SHAPES[name] or WOODEN
end
