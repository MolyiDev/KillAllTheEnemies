local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.Katana,
	Name = "Katana",
	Enabled = true,
	ModelName = "Katana",
	Icon = EIcons.WeaponKatana,
	Rarity = "Epic",
	Tier = 3,
	Price = 6500,
	IsBlackMarket = true,
	Kinds = { "Melee" },
	-- Five quick cuts, each leaving a mark on all it goes through, and a sixth that cuts every mark again (MeleeRules/Katana):
	-- on a body met by all of them, 9.5 of these in six presses.
	Damage = 88,
	Spell = "Special",
	FireInterval = 0.4,
	Pellets = 1,
	SpreadDeg = 0,
	-- How far the aim assist and auto-fire look for a body: the flying slash's own reach.
	Range = 17,
	Pierce = 0,
	Knockback = 0.8,
	HitRadius = 0.5,
	Length = 6.5,
	IsPixelArt = true,
	Hold = "Special",
	PictureTiltDeg = 35,
	Hands = { Right = Vector2.new(0.198, 0.469), Left = Vector2.new(0.072, 0.665) },
	Barrel = 0.5,
	HasCasing = false,
	-- A swing's own kick and what it hits jolt the view (MeleeController), not the shot.
	RecoilDeg = 0,
	Shake = 0,
}

return table.freeze(data)
