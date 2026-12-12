local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.MultiPistol,
	Name = "Multi Pistol",
	Enabled = true,
	ModelName = "MultiPistol",
	Icon = EIcons.WeaponMultiPistol,
	Rarity = "Rare",
	Tier = 1,
	Price = 1200,
	Kinds = { "Bullet" },
	Damage = 36,
	FireInterval = 0.6,
	Pellets = 3,
	SpreadDeg = 0.6,
	FanDeg = 5,
	Range = 250,
	Pierce = 1,
	HitRadius = 0.4,
	Length = 2.4,
	IsPixelArt = true,
	Hold = "Pistol",
	Hands = { Right = Vector2.new(0.282, 0.473), Left = Vector2.new(0.277, 0.398) },
	Barrel = 0.726,
	-- Each take is the whole shot: the flint, the priming, three barrels a hair apart and the cock drawn back as it
	-- comes home on screen (Assets/sounds/Review/MultiPistol).
	Sound = "MultiPistol",
	HasCasing = false,
	-- A black-powder blast out of three barrels: a shotgun's kick and arm jolt on a pistol.
	RecoilDeg = 1.8,
	PoseKick = 2.6,
}

return table.freeze(data)
