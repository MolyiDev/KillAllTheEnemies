local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EGunsIds = require(ReplicatedStorage.Types.Enums.Data.EGunsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EGunsIds.Scar,
	Name = "SCAR",
	ModelName = "Scar",
	Rarity = "Uncommon",
	Tier = 3,
	Price = 6500,
	Kinds = { "Bullet" },
	Damage = 29,
	FireInterval = 0.12,
	Pellets = 1,
	SpreadDeg = 0.6,
	Range = 300,
	Pierce = 1,
	HitRadius = 0.45,
	Length = 3.9,
	IsPixelArt = true,
	Hold = "Rifle",
	Hands = { Right = Vector2.new(0.235, 0.392), Left = Vector2.new(0.635, 0.653) },
	Barrel = 0.724,
	Sound = "Scar",
	ReleaseSound = "ScarRelease",
	ReleaseDelay = 0.15,
	RecoilDeg = 0.95,
}

return table.freeze(data)
