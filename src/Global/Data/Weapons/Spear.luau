local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.Spear,
	Name = "Spear",
	Enabled = true,
	ModelName = "Spear",
	Icon = EIcons.WeaponSpear,
	Rarity = "Uncommon",
	Tier = 3,
	Price = 4300,
	Kinds = { "Melee" },
	-- Every stab goes through the whole line ahead (MeleeCore), from the right and the left in turn.
	Damage = 210,
	Spell = "Swing",
	Swing = { Shape = "Line", Reach = 18, Width = 2, HitAfter = 0.2 },
	FireInterval = 0.6,
	Pellets = 1,
	SpreadDeg = 0,
	-- How far the aim assist and auto-fire look for a body: the swing's reach and its grace (MeleeCore).
	Range = 19.5,
	Pierce = 0,
	Knockback = 2,
	HitRadius = 0.5,
	Length = 9,
	IsPixelArt = true,
	Hold = "Swing",
	-- Diagonal in its pictures, the head up.
	PictureTiltDeg = 35,
	Hands = { Right = Vector2.new(0.4, 0.5), Left = Vector2.new(0.22, 0.5) },
	Barrel = 0.5,
	HasCasing = false,
	-- A swing's own kick and what it hits jolt the view (MeleeController), not the shot.
	RecoilDeg = 0,
	Shake = 0,
}

return table.freeze(data)
