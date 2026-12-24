local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The meteor shower (EventsService/Kinds/Meteor); under a rock roof it is a rain of crystals, and the HUD says CRYSTAL RAIN.
local data: TData.TEvent = {
	Id = EEventsIds.MeteorShower,
	Name = "Meteor Shower",
	Enabled = true,
	Description = "Meteors, or crystals off a cave's roof, crash down where the floor glows. Mine the ones that stand for Gold and Gems before they burst.",
	IndexTags = { "FALLING ROCKS", "CRYSTALS" },
	Icon = EIcons.MeteorShower,
	Picture = {
		Pieces = {
			{ Model = "MeteorCrystal", Pose = "MeteorCrystal" },
			{ Model = "Meteor", Pose = "Meteor", At = CFrame.new(5.5, 10.5, 3) * CFrame.Angles(0.4, 0.8, 0.2) },
		},
		YawDeg = 30,
		PitchDeg = 12,
	},
	Accent = Color3.fromRGB(140, 90, 255),
	Pays = { "Gold", "Gems" },
	Rarity = "Uncommon",
	Sounds = { Group = "Events", Poke = "CrystalHit", Reveal = "CrystalMined" },
}

return table.freeze(data)
