local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The treasure hunt (EventsService/Kinds/Hunt).
local data: TData.TEvent = {
	Id = EEventsIds.TreasureHunt,
	Name = "Treasure Hunt",
	Enabled = true,
	Description = "Dirt mounds pop up all over the map. Dig them from up close: some hide a chest of Gold and Gems.",
	IndexTags = { "DIGGING", "CHESTS" },
	Icon = EIcons.TreasureHunt,
	Picture = {
		Pieces = { { Model = "WoodenChest", Pose = "ChestOpen" } },
		YawDeg = 30,
		PitchDeg = 22,
	},
	Accent = Color3.fromRGB(255, 193, 59),
	Pays = { "Gold", "Gems", "Relics" },
	Rarity = "Uncommon",
	Sounds = { Group = "Events", Poke = "HuntDig", Reveal = "HuntChestOpen" },
}

return table.freeze(data)
