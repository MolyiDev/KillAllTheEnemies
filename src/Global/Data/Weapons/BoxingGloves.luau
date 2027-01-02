local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.BoxingGloves,
	Name = "Boxing Gloves",
	Enabled = true,
	ModelName = "BoxingGloves",
	Icon = EIcons.WeaponBoxingGloves,
	Rarity = "Epic",
	Tier = 1,
	Price = 2600,
	Achievement = "HordeBreaker",
	IsBlackMarket = true,
	Kinds = { "Melee" },
	-- One body a punch, all of it (MeleeRules/BoxingGloves): its worth is on a big body or a boss.
	Damage = 50,
	Spell = "Special",
	FireInterval = 0.32,
	Pellets = 1,
	SpreadDeg = 0,
	-- How far the aim assist and auto-fire look for a body: how far the coil throws a glove.
	Range = 8.5,
	Pierce = 0,
	Knockback = 6,
	HitRadius = 0.5,
	Length = 5.042,
	IsPixelArt = true,
	Hold = "Special",
	Hands = { Right = Vector2.new(0.159, 0.734), Left = Vector2.new(0.159, 0.734) },
	Barrel = 0.535,
	HasCasing = false,
	-- A punch's own kick and what it hits jolt the view (MeleeController), not the shot.
	RecoilDeg = 0,
	Shake = 0,
}

return table.freeze(data)
