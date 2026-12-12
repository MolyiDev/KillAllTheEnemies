local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Cursed Totem's event (EventsService/Kinds/Totem).
local data: TData.TEvent = {
	Id = EEventsIds.CursedTotem,
	Name = "Cursed Totem",
	Enabled = true,
	Description = "Falls from the sky and raises stronger monsters until it is broken. Breaking it pays its prize.",
	IndexTags = { "RAISES MONSTERS", "PRIZE" },
	Icon = EIcons.CursedTotem,
	Picture = {
		Pieces = { { Model = "CursedTotem" } },
		YawDeg = 30,
		PitchDeg = 10,
	},
	Accent = Color3.fromRGB(255, 47, 98),
	Pays = { "Gold" },
	Rarity = "Common",
	Sounds = { Group = "Events", Poke = "TotemHit", Reveal = "TotemBreak" },
}

return table.freeze(data)
