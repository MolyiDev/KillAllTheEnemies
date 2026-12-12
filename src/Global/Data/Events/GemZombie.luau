local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Gem Zombie's event (EventsService/Kinds/Treasure, a share of the treasure events): its body is the enemy record
-- of the same name.
local data: TData.TEvent = {
	Id = EEventsIds.GemZombie,
	Name = "Gem Enemy",
	Enabled = true,
	Description = "Grown out of gems. It runs from you, sheds Gems with every hit and digs away if you are too slow.",
	IndexTags = { "RUNS AWAY", "DROPS GEMS" },
	Icon = EIcons.GemZombie,
	Accent = Color3.fromRGB(80, 205, 255),
	Pays = { "Gems" },
	Rarity = "Rare",
	Sounds = { Group = "Treasure", Poke = "GemSpill", Reveal = "GemJackpot" },
}

return table.freeze(data)
