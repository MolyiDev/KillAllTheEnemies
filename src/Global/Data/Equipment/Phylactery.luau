local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Lich bundle's accessory (PlanEquipment.md section 6, no bundle in the shop yet): the jar a lich keeps its soul
-- in, a lantern floating beside the wearer with the lich's skull in it over a pool of soul fire. No Drop: no boss has
-- it.
local data: TData.TEquipment = {
	Id = EEquipmentIds.Phylactery,
	Name = "Phylactery",
	Enabled = true,
	Slot = "Accessory",
	Rarity = "Mythic",
	Description = "A lich's soul, locked in a lantern. It drinks the souls of everything that dies near you, and when it is full it lets them loose.",
	Stats = { { Stat = "ArcaneDamage", Value = 0.1 } },
	Trick = "SoulJar",
	ModelName = "Phylactery",
	Material = "Metal",
	Icon = EIcons.LookPhylactery,
	Colors = { "Frame", "Bars", "Skull", "Soul" },
	Glow = "Soul",
}

return table.freeze(data)
