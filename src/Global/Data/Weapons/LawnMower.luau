local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.LawnMower,
	Name = "Lawn Mower",
	Enabled = true,
	ModelName = "LawnMower",
	Icon = EIcons.WeaponLawnMower,
	Rarity = "Rare",
	Tier = 4,
	Price = 15500,
	Achievement = "MowedDown",
	Kinds = { "Melee" },
	-- A tick's at a walk or so: 0.7 of it standing still, 1.3 at a run (MeleeRules/LawnMower).
	Damage = 135,
	Spell = "Special",
	FireInterval = 0.1,
	Pellets = 1,
	SpreadDeg = 0,
	-- How far the aim assist and auto-fire look for a body: the lane it mows and its grace.
	Range = 8.2,
	Pierce = 0,
	Knockback = 0.4,
	HitRadius = 0.5,
	Length = 6.066,
	IsPixelArt = true,
	-- From its front corner and a little over it, never flat side on (the user, 2026-12-30); turned back half of what the cards lean it.
	PictureView = { YawDeg = 215, PitchDeg = 22 },
	PictureTiltDeg = -9,
	Hold = "Special",
	Hands = { Right = Vector2.new(0.027, 0.950), Left = Vector2.new(0.027, 0.950) },
	Barrel = 0,
	HasCasing = false,
	-- What it eats jolts the view (meleeFx/LawnMower), not the shot.
	RecoilDeg = 0,
	Shake = 0,
}

return table.freeze(data)
