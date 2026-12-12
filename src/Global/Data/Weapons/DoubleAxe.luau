local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.DoubleAxe,
	Name = "Double Axe",
	Enabled = true,
	ModelName = "DoubleAxe",
	Icon = EIcons.WeaponDoubleAxe,
	Rarity = "Mythic",
	Tier = 4,
	-- Its worth in the tier's order: the Minotaur bundle is the only way to get it (PlanEquipment.md section 6).
	Price = 27000,
	Bundle = "Minotaur",
	Kinds = { "Melee" },
	-- Every shot is one swing of the combo (AxeCore): sweeps to the left and the right in turn, every body in the arc
	-- taking Damage times its holder's rage (1.5 times at a fifth of their health) and shoved away by Knockback, and
	-- every 5th the slam, SLAM_SCALE times as hard. Each kill gives the holder a little health back. Balance.md section
	-- 3 (2026-12-06): 6.63 at full health, over the Eye Book's 6.60, 616 a second into a boss (924 in full rage).
	Damage = 200,
	Spell = "Chop",
	FireInterval = 0.5,
	Pellets = 1,
	SpreadDeg = 0,
	-- How far the aim assist and auto-fire look for a body: a sweep's reach and its grace (AxeCore).
	Range = 35.5,
	Pierce = 0,
	Knockback = 2.5,
	HitRadius = 0.5,
	Length = 8,
	IsPixelArt = true,
	Hold = "Axe",
	-- Diagonal in its pictures, the head up.
	PictureTiltDeg = 35,
	-- The right hand on the upper grip and the left on the lower, either side of the middle band (BlockyPack/bake.py):
	-- carried in both hands, posed by axeMotion.
	Hands = { Right = Vector2.new(0.386, 0.5), Left = Vector2.new(0.213, 0.5) },
	Barrel = 0.5,
	HasCasing = false,
	-- A swing jolts the view a little; what it cleaves and the slam shake it more (AxeController).
	RecoilDeg = 0.6,
	Shake = 0,
}

return table.freeze(data)
