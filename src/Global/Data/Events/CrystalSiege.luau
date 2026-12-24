local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Crystal Siege (EventsService/Kinds/Siege). Its icon is its picture rendered (Assets/ui/rendered/events).
local data: TData.TEvent = {
	Id = EEventsIds.CrystalSiege,
	Name = "Crystal Siege",
	Enabled = true,
	Description = "A crystal crashes down with a turret for each player. Hold your slice against the rush: every kill feeds the crystal your prize.",
	IndexTags = { "DEFEND", "TURRETS" },
	Icon = EIcons.SiegeCrystal,
	Picture = {
		Pieces = {
			{
				Model = "CrystalSiege/SiegeCrystal",
				Glows = { Body = 1, Collar = 1, Well = 1.6, Gem = 1, ["Spur%d"] = 1, Shard = 1, ["Claw%dFill%d"] = 1 },
			},
		},
		YawDeg = 30,
		PitchDeg = 14,
	},
	Accent = Color3.fromRGB(60, 255, 205),
	Pays = { "Gold", "Gems", "Relics" },
	Rarity = "Uncommon",
	-- Its dome stands 56 studs tall and its rush rises 60 to 95 off: past a cave's roof and its walls.
	NeedsSky = true,
	Sounds = { Group = "Events", Poke = "CrystalHit", Reveal = "CrystalMined" },
}

return table.freeze(data)
