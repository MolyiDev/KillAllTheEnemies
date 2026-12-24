local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Crusher (EventsService/Kinds/Crusher). Its icon is its picture rendered (Assets/ui/rendered/events).
local data: TData.TEvent = {
	Id = EEventsIds.Crusher,
	Name = "Crusher",
	Enabled = true,
	Description = "A giant press drops from space. Shoot its button to slam it: the more monsters under it, the more it pays.",
	IndexTags = { "SLAM", "LURE THE CROWD" },
	Icon = EIcons.Crusher,
	Picture = {
		Pieces = {
			{ Model = "Crusher", Glows = { ["Gauge%d"] = 0.9, ["Lamp%d"] = 1, Button = 0.6, Thrust = 1 } },
		},
		YawDeg = 30,
		PitchDeg = 14,
	},
	Accent = Color3.fromRGB(255, 190, 60),
	Pays = { "Gold", "Gems" },
	Rarity = "Uncommon",
	-- It hovers with its button 104 studs over the floor: higher than a cave's roof.
	NeedsSky = true,
	Sounds = { Group = "Events", Poke = "CrusherButtonHit", Reveal = "CrusherSlam" },
}

return table.freeze(data)
