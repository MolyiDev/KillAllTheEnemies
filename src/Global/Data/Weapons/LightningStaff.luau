local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.LightningStaff,
	Name = "Lightning Staff",
	Enabled = true,
	ModelName = "LightningStaff",
	Icon = EIcons.WeaponLightningStaff,
	Rarity = "Legendary",
	Tier = 3,
	Price = 12000,
	IsBlackMarket = true,
	Kinds = { "Lightning" },
	-- Balance.md section 3 (2026-12-02): 4.65 between the Freeze Ray's 4.62 and the Minigun's 4.75, 296 a second
	-- into a boss (under the Minigun's 308). Its worth is the crowd: four jumps at 60% of the bolt and every 6th cast a
	-- thunder strike (7.2 kills a second into 45 bodies, the Sniper's 5.5).
	Damage = 95,
	FireInterval = 0.5,
	Pellets = 1,
	SpreadDeg = 0.3,
	Range = 220,
	Pierce = 0,
	HitRadius = 0.8,
	Chain = { Jumps = 4, Radius = 13, Share = 0.6, Sound = "LightningStaffJump" },
	-- Called down where the bolt stopped as the staff is raised: 0.3 s from the cast to the strike (staffMotion's raise).
	Strike = {
		Every = 6,
		Delay = 0.3,
		Radius = 10,
		Share = 2.5,
		Knockback = 3,
		Sound = "LightningStaffThunder",
		CallSound = "LightningStaffCall",
		ReadySound = "LightningStaffReady",
	},
	Length = 5.6,
	IsPixelArt = true,
	Hold = "Staff",
	-- Diagonal in its pictures, not lying flat.
	PictureTiltDeg = 25,
	Hands = { Right = Vector2.new(0.283, 0.5), Left = Vector2.new(0.512, 0.5) },
	Barrel = 0.5,
	-- A bolt leaves nothing behind.
	HasCasing = false,
	Sound = "LightningStaff",
	RecoilDeg = 1.6,
}

return table.freeze(data)
