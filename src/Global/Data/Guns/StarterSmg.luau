local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EGunsIds = require(ReplicatedStorage.Types.Enums.Data.EGunsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EGunsIds.StarterSmg,
	Name = "Starter Minigun",
	ModelName = "4",
	Rarity = "Common",
	Tier = 4,
	Price = 0,
	Damage = 14,
	FireInterval = 0.05,
	Pellets = 1,
	SpreadDeg = 2.2,
	Range = 300,
	Pierce = 1,
	HitRadius = 0.45,
	Length = 3.6,
	Hold = "Heavy",
	Hands = { Right = Vector2.new(0.06, 0.84), Left = Vector2.new(0.27, 0.93) },
	Barrel = 0.554,
	Sound = "StarterMinigun",
	ReleaseSound = "StarterMinigunRelease",
	Fx = "MinigunFx",
	RecoilDeg = 0.25,
}

return table.freeze(data)
