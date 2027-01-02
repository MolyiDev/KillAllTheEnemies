local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.DrumSticks,
	Name = "Drum Sticks",
	Enabled = true,
	ModelName = "DrumSticks",
	Icon = EIcons.WeaponDrumSticks,
	Rarity = "Legendary",
	Tier = 4,
	Price = 23000,
	IsBlackMarket = true,
	Kinds = { "Sound" },
	-- Every shot strikes the next drum of an unseen kit and a wave leaves it (DrumCore); the bar's 7th is the skull, all round, and
	-- the next shot waits a beat more.
	Damage = 115,
	Spell = "Drum",
	FireInterval = 0.36,
	Pellets = 1,
	SpreadDeg = 0,
	Range = 60,
	Pierce = 0,
	HitRadius = 0.5,
	Knockback = 2,
	Length = 5.1,
	HasCasing = false,
	-- From over them, climbing: two sticks with air between, not one flat bar.
	PictureView = { YawDeg = 180, PitchDeg = 50 },
	PictureTiltDeg = 40,
	-- Each drum jolts the view itself (DrumController).
	RecoilDeg = 0,
	Shake = 0,
	IsPixelArt = true,
	Hold = "Pair",
	-- Each hand's own place is its kind's (Client/Utils/pairKinds): these are the unseen Frame's.
	Hands = { Right = Vector2.new(0.2, 0.5), Left = Vector2.new(0.2, 0.5) },
	Barrel = 0.5,
}

return table.freeze(data)
