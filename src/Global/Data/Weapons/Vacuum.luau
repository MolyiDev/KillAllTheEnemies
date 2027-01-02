local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.Vacuum,
	Name = "Vacuum",
	Enabled = true,
	ModelName = "Vacuum",
	Icon = EIcons.WeaponVacuum,
	Rarity = "Legendary",
	Tier = 3,
	Price = 8200,
	IsBlackMarket = true,
	Kinds = { "Melee" },
	-- A tick of the pull at its strongest (Core/MeleeRules/Vacuum: near the mouth), eight a second on everything in its
	-- cone; the Blast is 14 of it.
	Damage = 70,
	Spell = "Special",
	FireInterval = 0.12,
	Pellets = 1,
	SpreadDeg = 0,
	-- How far the aim assist and auto-fire look for a body: the pull's cone and its grace.
	Range = 18.5,
	Pierce = 0,
	Knockback = 0,
	HitRadius = 0.5,
	Length = 4.536,
	IsPixelArt = true,
	Hold = "Special",
	PictureTiltDeg = 20,
	Hands = { Right = Vector2.new(0.070, 0.250), Left = Vector2.new(0.361, 0.143) },
	Barrel = 0.522,
	HasCasing = false,
	-- Its gulps and its Blast jolt the view themselves (the spec, vacuumFx), not the shot.
	RecoilDeg = 0,
	Shake = 0,
}

return table.freeze(data)
