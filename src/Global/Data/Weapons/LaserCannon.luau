local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.LaserCannon,
	Name = "Laser Cannon",
	Enabled = true,
	ModelName = "LaserCannon",
	Icon = EIcons.WeaponLaserCannon,
	Rarity = "Legendary",
	Tier = 4,
	Price = 21000,
	IsBlackMarket = true,
	Kinds = { "Beam" },
	-- Balance.md section 3 (2026-12-02): 6.48 between the Rocket Launcher's 6.42 and the Eye Book's 6.60, 594 a second
	-- into a boss. A tick every 0.1 s down the whole line, each body behind the first taking 40% of the one before:
	-- at full strength down the line (Pierce 99 alone) 30 a tick scored 7.91 and dealt a boss 330.
	Damage = 54,
	FireInterval = 0.1,
	Pellets = 1,
	SpreadDeg = 0,
	Range = 160,
	Pierce = 99,
	PierceKeep = 0.4,
	HitRadius = 0.9,
	IsBeam = true,
	Length = 4.4,
	IsPixelArt = true,
	Hold = "Cannon",
	Hands = { Right = Vector2.new(0.304, 0.247), Left = Vector2.new(0.585, 0.278) },
	Barrel = 0.618,
	-- A beam leaves nothing behind.
	HasCasing = false,
	RecoilDeg = 0.2,
}

return table.freeze(data)
