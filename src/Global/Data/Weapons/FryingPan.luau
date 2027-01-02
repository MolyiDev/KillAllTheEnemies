local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.FryingPan,
	Name = "Frying Pan",
	Enabled = true,
	ModelName = "FryingPan",
	Icon = EIcons.WeaponFryingPan,
	Rarity = "Rare",
	Tier = 2,
	Price = 2400,
	Achievement = "Checkmate",
	Kinds = { "Melee" },
	-- The smack's; the spray off each body it meets is a share of it (MeleeRules/FryingPan).
	Damage = 102,
	Spell = "Special",
	FireInterval = 0.66,
	Pellets = 1,
	SpreadDeg = 0,
	-- How far the aim assist and auto-fire look for a body: the smack's reach and its grace.
	Range = 8,
	Pierce = 0,
	Knockback = 3,
	HitRadius = 0.5,
	Length = 4.6,
	IsPixelArt = true,
	Hold = "Special",
	-- Diagonal in its pictures, the pan up.
	PictureTiltDeg = 35,
	Hands = { Right = Vector2.new(0.230, 0.500), Left = Vector2.new(0.230, 0.500) },
	Barrel = 0.5,
	HasCasing = false,
	-- A swing's own kick and what it hits jolt the view (MeleeController), not the shot.
	RecoilDeg = 0,
	Shake = 0,
}

return table.freeze(data)
