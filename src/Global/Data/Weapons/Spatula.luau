local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.Spatula,
	Name = "Spatula",
	Enabled = true,
	ModelName = "Spatula",
	Icon = EIcons.WeaponSpatula,
	Rarity = "Mythic",
	Tier = 1,
	Price = 2000,
	IsBlackMarket = true,
	Kinds = { "Melee" },
	-- Balance.md section 3 (2026-12-02): 1.43, between the Multi Pistol's 1.00 and the Double Barrel's 1.59, 74 a second
	-- into a boss. What a smack does to the body it meets; the bowling, the flip and the landing are shares of it
	-- (SpatulaCore). 34 still puts a wave 1 Basic (33) down in one.
	Damage = 34,
	Spell = "Smack",
	FireInterval = 0.6,
	Pellets = 1,
	SpreadDeg = 0,
	-- How far the aim assist and auto-fire look for a body: the flip's reach, so a held swing waits for one.
	Range = 16,
	Pierce = 0,
	-- Each survivor of a smack is shoved this far out of the swing (SpatulaCore's FLIP_SHOVE on a flip).
	Knockback = 3,
	HitRadius = 0.5,
	Length = 3.8,
	IsPixelArt = true,
	Hold = "Melee",
	-- Diagonal in its pictures, not lying flat.
	PictureTiltDeg = 25,
	-- Both on the handle's middle (BlockyPack/bake.py): held in one hand, posed by spatulaMotion.
	Hands = { Right = Vector2.new(0.25, 0.5), Left = Vector2.new(0.25, 0.5) },
	Barrel = 0.5,
	-- A swing jolts the view a little; its hits shake it by what they catch (SpatulaController).
	RecoilDeg = 0.5,
	Shake = 0,
}

return table.freeze(data)
