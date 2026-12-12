local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Gem Drill (EventsService/Kinds/Drill). Its icon is its picture rendered (Assets/ui/rendered/events).
local data: TData.TEvent = {
	Id = EEventsIds.GemDrill,
	Name = "Gem Drill",
	Enabled = true,
	Description = "A drill crashes down and digs for Gems. Its noise draws every monster to bite it.",
	IndexTags = { "DEFEND", "GEM VEINS" },
	Icon = EIcons.GemDrill,
	Picture = {
		Pieces = { { Model = "GemDrill", Glows = { ["Vein%d"] = 0.8, Lamp = 0.9 } } },
		YawDeg = 30,
		PitchDeg = 10,
	},
	Accent = Color3.fromRGB(80, 205, 255),
	Pays = { "Gems", "Gold" },
	Rarity = "Uncommon",
	Sounds = { Group = "Events", Poke = "PodUnlatch", Reveal = "CrystalMined" },
}

return table.freeze(data)
