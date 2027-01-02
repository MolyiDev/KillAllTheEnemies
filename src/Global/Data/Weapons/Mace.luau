local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.Mace,
	Name = "Mace",
	Enabled = true,
	ModelName = "Mace",
	Icon = EIcons.WeaponMace,
	Rarity = "Uncommon",
	Tier = 2,
	Price = 2200,
	Achievement = "HeavyHitter",
	Kinds = { "Melee" },
	-- Every blow falls on a circle ahead (MeleeCore), from over each shoulder in turn.
	Damage = 160,
	Spell = "Swing",
	Swing = { Shape = "Circle", Reach = 5.8, Width = 5.8, HitAfter = 0.42 },
	FireInterval = 0.95,
	Pellets = 1,
	SpreadDeg = 0,
	-- How far the aim assist and auto-fire look for a body: the swing's reach and its grace (MeleeCore).
	Range = 13.1,
	Pierce = 0,
	Knockback = 2,
	HitRadius = 0.5,
	Length = 4.4,
	IsPixelArt = true,
	Hold = "Swing",
	-- Diagonal in its pictures, the head up.
	PictureTiltDeg = 35,
	Hands = { Right = Vector2.new(0.159, 0.5), Left = Vector2.new(0.159, 0.5) },
	Barrel = 0.5,
	HasCasing = false,
	-- A swing's own kick and what it hits jolt the view (MeleeController), not the shot.
	RecoilDeg = 0,
	Shake = 0,
}

return table.freeze(data)
