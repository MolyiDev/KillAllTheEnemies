local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Gold Zombie's event (EventsService/Kinds/Treasure): its body is the enemy record of the same name.
local data: TData.TEvent = {
	Id = EEventsIds.GoldZombie,
	Name = "Gold Enemy",
	Enabled = true,
	Description = "Stuffed with gold. It runs from you, spills coins with every hit and digs away if you are too slow.",
	IndexTags = { "RUNS AWAY", "DROPS GOLD" },
	Icon = EIcons.GoldZombie,
	Accent = Color3.fromRGB(255, 193, 59),
	Pays = { "Gold" },
	Rarity = "Common",
	Sounds = { Group = "Treasure", Poke = "GoldSpill", Reveal = "GoldJackpot" },
}

return table.freeze(data)
