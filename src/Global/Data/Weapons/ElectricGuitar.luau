local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.ElectricGuitar,
	Name = "Electric Guitar",
	Enabled = true,
	ModelName = "ElectricGuitar",
	Icon = EIcons.WeaponElectricGuitar,
	Rarity = "Mythic",
	Tier = 3,
	Price = 14000,
	IsBlackMarket = true,
	Kinds = { "Sound", "Fire" },
	-- Every shot is one strum (GuitarCore): a wave of sound in a cone down the aim (28 studs, 40 degrees either side),
	-- each body it passes taking Damage and shoved back by Knockback (less at its reach); every 8th the pyro, an arc of
	-- fire rolling out over the same cone behind it for 5 times the strum.
	-- Balance.md section 3 (2026-12-03, round 2): 4.71 between the Lightning Staff's 4.65 and the Minigun's 4.75, 304 a
	-- second into a boss (under the Minigun's 308: GuitarCore's BOSS_SCALE). A cone hits every body in it, so it is weak
	-- on a few bodies (1.34 kills a second into 6, the staff's 1.79) and strong on a crowd (8.4 into 45). Damage 34 kills
	-- a round 1 Basic (33) with one strum; the cone's size is what the score is held by, so a strum every 0.44 s.
	Damage = 34,
	Spell = "Strum",
	FireInterval = 0.44,
	Pellets = 1,
	SpreadDeg = 0,
	Range = 60,
	Pierce = 0,
	HitRadius = 0.5,
	Knockback = 2,
	Length = 5.5,
	IsPixelArt = true,
	-- The strings' middle under the strumming hand is behind the middle of its box (Models.md section 33).
	IsFlipped = true,
	Hold = "Guitar",
	-- Diagonal in its pictures, its neck raised as it is carried.
	PictureTiltDeg = 25,
	-- The right hand over the strings between the pickups, the left on the neck (BlockyPack/bake.py): posed by
	-- guitarMotion.
	Hands = { Right = Vector2.new(0.277, 0.545), Left = Vector2.new(0.712, 0.545) },
	Barrel = 0.545,
	HasCasing = false,
	-- A strum thumps the view; the pyro shakes it (GuitarController).
	RecoilDeg = 0.4,
	Shake = 0,
}

return table.freeze(data)
