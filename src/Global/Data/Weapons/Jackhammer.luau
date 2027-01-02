local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.Jackhammer,
	Name = "Jackhammer",
	Enabled = true,
	ModelName = "Jackhammer",
	Icon = EIcons.WeaponJackhammer,
	Rarity = "Epic",
	Tier = 4,
	Price = 17500,
	Achievement = "DemolitionCrew",
	IsBlackMarket = true,
	Kinds = { "Melee" },
	-- One pound, on everything on the broken patch (MeleeRules/Jackhammer); every 8th breaks through for twice that.
	Damage = 150,
	Spell = "Special",
	FireInterval = 0.15,
	Pellets = 1,
	SpreadDeg = 0,
	-- How far the aim assist and auto-fire look for a body: past the first patch's far edge, so an
	-- auto-fire keeps pounding (and its patch growing) as the near ones die.
	Range = 16,
	Pierce = 0,
	Knockback = 0,
	HitRadius = 0.5,
	Length = 5.615,
	IsPixelArt = true,
	Hold = "Special",
	-- Its point down to the right in its pictures, as it is used (the user, 2026-12-30). The cards lean every weapon 18 back up.
	PictureTiltDeg = -50,
	-- Both fists on the bar across its top, a hand either side of the middle.
	Hands = { Right = Vector2.new(0.091, 0.5), Left = Vector2.new(0.091, 0.5) },
	Barrel = 0.5,
	HasCasing = false,
	-- A pound's own kick jolts the view (MeleeController), not the shot.
	RecoilDeg = 0,
	Shake = 0,
}

return table.freeze(data)
