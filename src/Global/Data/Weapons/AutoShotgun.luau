local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.AutoShotgun,
	Name = "Auto Shotgun",
	Enabled = true,
	ModelName = "AutoShotgun",
	Icon = EIcons.WeaponAutoShotgun,
	Rarity = "Rare",
	Tier = 2,
	Price = 3400,
	Kinds = { "Bullet" },
	-- Balance.md section 3 (2026-12-01): 2.70 between the Pump Shotgun's 2.44 and the Assault Rifle's 2.82, 132 a second
	-- into a boss. A pump shotgun's pierce at more than twice its rate: 52 damage and pierce 1 scored 2.48 and dealt a
	-- boss 171, over the next tier's free gun.
	Damage = 40,
	FireInterval = 0.3,
	Pellets = 8,
	SpreadDeg = 7,
	Range = 100,
	Pierce = 2,
	-- Less than the pump's 7: a shove every 0.3 s spreads the crowd the next shot meets.
	Knockback = 3,
	HitRadius = 0.3,
	Length = 4.3,
	IsPixelArt = true,
	Hold = "Rifle",
	Hands = { Right = Vector2.new(0.305, 0.466), Left = Vector2.new(0.633, 0.592) },
	Barrel = 0.729,
	-- The bolt's clack is in the shot: a CycleSound would also hold the shell back to the pump's moment.
	Sound = "AutoShotgun",
	RecoilDeg = 1.4,
	PoseKick = 2.4,
}

return table.freeze(data)
