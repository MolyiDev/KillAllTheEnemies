local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EGunsIds = require(ReplicatedStorage.Types.Enums.Data.EGunsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EGunsIds.Spas12,
	Name = "Pump Shotgun",
	ModelName = "Spas12",
	Rarity = "Uncommon",
	Tier = 2,
	Price = 2600,
	Kinds = { "Bullet" },
	Damage = 96,
	FireInterval = 0.7,
	Pellets = 8,
	SpreadDeg = 7,
	Range = 100,
	Pierce = 2,
	Knockback = 7,
	HitRadius = 0.3,
	Length = 3.6,
	IsPixelArt = true,
	Hold = "Rifle",
	Hands = { Right = Vector2.new(0.092, 0.404), Left = Vector2.new(0.657, 0.502) },
	LeftHandOn = "Pump",
	Barrel = 0.691,
	Sound = "PumpShotgun",
	CycleSound = "PumpShotgunPump",
	RecoilDeg = 1.8,
	PoseKick = 3.2,
}

return table.freeze(data)
