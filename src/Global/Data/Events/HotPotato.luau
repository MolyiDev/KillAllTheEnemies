local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Hot Potato (EventsService/Kinds/Potato). Its icon is its bomb, rendered from the model (Models.md 89).
local data: TData.TEvent = {
	Id = EEventsIds.HotPotato,
	Name = "Hot Potato",
	Enabled = true,
	Description = "A ticking bomb lands on a player's head. Walk into a teammate to pass it before it blows.",
	IndexTags = { "PASS IT", "SQUAD ONLY" },
	Icon = EIcons.HotPotato,
	Picture = {
		Pieces = { { Model = "HotPotato", Glows = { ["Belt[AB]"] = 1.2 } } },
		YawDeg = 30,
		PitchDeg = 12,
	},
	Accent = Color3.fromRGB(255, 92, 48),
	Pays = { "Gems", "Gold" },
	Rarity = "Uncommon",
	Sounds = { Group = "Events", Poke = "CrystalTick", Reveal = "CrystalBurst" },
}

return table.freeze(data)
