local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.StarterSmg,
	Name = "Minigun",
	Enabled = true,
	ModelName = "4",
	Icon = EIcons.WeaponStarterSmg,
	Rarity = "Common",
	Tier = 4,
	Price = 0,
	Kinds = { "Bullet" },
	Damage = 14,
	FireInterval = 0.05,
	Pellets = 1,
	SpreadDeg = 2.2,
	Range = 300,
	Pierce = 1,
	HitRadius = 0.45,
	Length = 4.5,
	IsPixelArt = true,
	Hold = "Heavy",
	Hands = { Right = Vector2.new(0.06, 0.81), Left = Vector2.new(0.26, 0.89) },
	Barrel = 0.546,
	Sound = "StarterMinigun",
	ReleaseSound = "StarterMinigunRelease",
	SpinSound = "StarterMinigunSpin",
	-- The flash on the spin axis, under the top barrel the shot leaves from; the casing out of the feed window on the
	-- housing's right (Assets/models/GunSources/StarterMinigun, at Length).
	FlashOffset = Vector3.new(0, -0.31, 0),
	CasingPort = Vector3.new(0.6, -0.28, 3.12),
	RecoilDeg = 0.25,
	Skins = {
		-- The same gun in the hand-painted pack's style (Assets/models/GunSources/HeavyMinigun, Models.md section 19).
		{
			Name = "Stylized",
			ModelName = "HeavyMinigun",
			Icon = EIcons.WeaponHeavyMinigun,
			Hands = { Right = Vector2.new(0.054, 0.767), Left = Vector2.new(0.245, 0.888) },
			Barrel = 0.52,
			-- Its barrels' ring is smaller and its feeder's outer face further in (HeavyMinigun/roblox/bake.json,
			-- Models.md section 19).
			FlashOffset = Vector3.new(0, -0.19, 0),
			CasingPort = Vector3.new(0.62, -0.12, 2.69),
		},
	},
}

return table.freeze(data)
