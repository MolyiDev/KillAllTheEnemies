local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Boulder Run (EventsService/Kinds/Boulder). Its icon is its picture rendered (Assets/ui/rendered/events), its
-- sounds on the index the drill's until its own ship.
local data: TData.TEvent = {
	Id = EEventsIds.BoulderRun,
	Name = "Boulder Run",
	Enabled = true,
	Description = "A living boulder bursts out of the floor and hunts the squad, flattening every monster in its way.",
	IndexTags = { "RUN!", "FLATTENS MONSTERS" },
	Icon = EIcons.Boulder,
	Picture = {
		Pieces = {
			{ Model = "BoulderRun", Glows = { Heart = 1, Maw = 1, ["Stone%d+"] = 1, ["Eye[LR]"] = 1.2 } },
		},
		YawDeg = 30,
		PitchDeg = 8,
	},
	Accent = Color3.fromRGB(255, 150, 54),
	Pays = { "Gold", "Gems" },
	Rarity = "Uncommon",
	Sounds = { Group = "Events", Poke = "DrillLand", Reveal = "DrillWreck" },
}

return table.freeze(data)
