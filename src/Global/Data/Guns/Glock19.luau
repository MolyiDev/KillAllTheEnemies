local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EGunsIds = require(ReplicatedStorage.Types.Enums.Data.EGunsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EGunsIds.Glock19,
	Name = "Pistol",
	ModelName = "Glock19",
	Rarity = "Common",
	Tier = 1,
	Price = 0,
	Kinds = { "Bullet" },
	Damage = 12,
	FireInterval = 0.4,
	Pellets = 1,
	SpreadDeg = 0.8,
	Range = 300,
	HitRadius = 0.35,
	Length = 1.9,
	IsPixelArt = true,
	Hold = "Pistol",
	Hands = { Right = Vector2.new(0.2, 0.412), Left = Vector2.new(0.191, 0.319) },
	Barrel = 0.728,
	Sound = "Starter",
}

return table.freeze(data)
