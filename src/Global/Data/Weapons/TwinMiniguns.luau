local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.TwinMiniguns,
	Name = "Twin Miniguns",
	Enabled = true,
	ModelName = "TwinMiniguns",
	Icon = EIcons.WeaponTwinMiniguns,
	Rarity = "Legendary",
	Tier = 4,
	Price = 20000,
	Achievement = "ArmedToTheTeeth",
	IsBlackMarket = true,
	Kinds = { "Bullet" },
	-- Two streams that open and close on the aim like scissors (pairKinds' Sweep), both on a boss. The Minigun's shots a second in
	-- all, each harder.
	Pair = { WindUp = 0.28, SweepDeg = 15, SweepSeconds = 1.5 },
	Damage = 90,
	FireInterval = 0.05,
	Pellets = 1,
	SpreadDeg = 1.5,
	Range = 300,
	Pierce = 8,
	HitRadius = 0.45,
	Length = 5.305,
	RecoilDeg = 0.3,
	-- From behind and a little over them: side on, one hid in the other.
	PictureView = { YawDeg = 155, PitchDeg = 15 },
	Sound = "TwinMiniguns",
	IsPixelArt = true,
	Hold = "Pair",
	-- Each hand's own place is its kind's (Client/Utils/pairKinds): these are the unseen Frame's.
	Hands = { Right = Vector2.new(0.2, 0.5), Left = Vector2.new(0.2, 0.5) },
	Barrel = 0.5,
}

return table.freeze(data)
