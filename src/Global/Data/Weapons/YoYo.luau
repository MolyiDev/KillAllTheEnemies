local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.YoYo,
	Name = "Yo-Yo",
	Enabled = true,
	ModelName = "YoYo",
	Icon = EIcons.WeaponYoYo,
	Rarity = "Rare",
	Tier = 1,
	Price = 1600,
	Achievement = "CrowdControl",
	Kinds = { "Melee" },
	-- A throw right through the lane, four bites far in it and the lane again on the way home (MeleeRules/YoYo, whose Tune has
	-- the shares): 1.5 of it to whoever it goes through both ways, 2.7 to a body where it spins.
	Damage = 30,
	Spell = "Special",
	-- One out at a time: the rule's Wait (0.82) is the least whatever quickens it.
	FireInterval = 0.95,
	Pellets = 1,
	SpreadDeg = 0,
	-- How far the aim assist and auto-fire look for a body: the lane's length (MeleeRules/YoYo).
	Range = 16,
	Pierce = 0,
	Knockback = 0,
	HitRadius = 0.5,
	Length = 2.628,
	IsPixelArt = true,
	Hold = "Special",
	-- Its face to the eye in its pictures, the loop hanging down behind it: side on it was two plates and a stick.
	PictureView = { YawDeg = 150, PitchDeg = 55 },
	PictureTiltDeg = 18,
	Hands = { Right = Vector2.new(0.304, 0.500), Left = Vector2.new(0.304, 0.500) },
	Barrel = 0.5,
	HasCasing = false,
	-- The throw, the bites and the catch jolt the view (meleeFx/YoYo), not the shot.
	RecoilDeg = 0,
	Shake = 0,
}

return table.freeze(data)
